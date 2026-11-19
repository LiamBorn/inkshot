--!strict
--[[
	MatchHud.MatchEndShow — the 3D side of the round-end show (match end build, helper C, 2026-10-09;
	reference/match_end/CONTRACT.md §8, PLAN.md §5 / §7 / §8): the stage spots in the round's map, the display puppets
	(the MVP, the top 5), the camera of each part, the MVP's depth of field, and the live puppets hidden while a part is
	on. RoundEnd owns one and drives it on the show's clock (CONTRACT.md §6).

	  MatchEndShow.new(options) -> MatchEndShow
	    options { Visuals: CharacterVisualController (CreateDisplayPuppet, SetLiveHidden),
	              Camera: CameraController (GetMode, SetMode(mode, instant?), GetCamera?),
	              Lighting: Instance? (default game.Lighting), Workspace: WorldRoot? (default game.Workspace),
	              GuiOrigin: (() -> Vector2)? (the viewport pixel of the GUI space's (0, 0); default measured),
	              RenderStep: boolean? (false = no render-step binding; default on a running client),
	              LowQuality: (() -> boolean)? (true = no depth of field) }
	  :SetMap(map?)                     the round's map (nil = Workspace.ActiveMap, looked up again when it goes)
	  :PrepareMvp(entry, color)         the MVP's display puppet is built at Enter("Mvp") at the latest
	  :PrepareLineup(entries, colors)   the top 5's puppets: built hidden, at most one per Step (none during the MVP
	                                    shot's reveal and push), the rest at Enter("Lineup"); the MVP's puppet is reused
	                                    for rank 1 when it is the same player with the same gun
	  :IsReady(kind) -> boolean         that part's puppets are built
	  :Enter("Mvp" | "Judge" | "Lineup", args?)   under a full cover. args { CardPoints: { Vector2 }? (GUI pixels),
	                                    Viewport: Vector2? }. Mvp / Lineup: CameraController "Scripted" (a cut), live
	                                    puppets hidden (SetLiveHidden), that part's puppets placed, depth of field on the
	                                    MVP shot. Judge: CameraController "Overview" (a cut), live puppets back, no depth
	                                    of field, stage puppets parked out of sight
	  :Step(kind, t, dt, reduced)       every frame of every part (t = the part's clock, 0 when its wipe opens): builds
	                                    one waiting puppet; for the entered Mvp / Lineup it writes the camera for t (pure
	                                    in t: a preview at a fixed t is exact) and poses the puppets
	  :Leave()                          the camera's mode and pose back (only while the show still owns it; a death cam
	                                    it took over gives back Follow), live puppets back, lighting exactly as before,
	                                    every puppet destroyed. Safe twice and without any Enter
	  :Inspect() -> { [string]: any }
	  MatchEndShow.Defaults             the optional MatchEndConfig keys this reads, with their fallbacks

	Stage spots: markers in map.Showcase (BaseParts or Attachments): MvpSpot (feet; the MVP faces its LookVector),
	MvpCamera (camera pose; attribute FieldOfView), LineupSpot (rank 1's feet; the players face its LookVector, toward
	the camera), LineupCamera (camera pose; FieldOfView). Without them the MVP's (rank 1's) team spawn pad: its top centre,
	facing the map centre (MapBounds), the camera in front of it (between it and the centre), turned to the first clear
	heading (±20° steps) when the map blocks the view. Feet are snapped to the floor by a ray from above.
	The MVP shot frames the character into MatchEndConfig.Mvp.Area (Models/Lineup.fitMvp), pushes in from
	Stage.PushFrom over PushTime, then drifts Stage.Drift studs/s sideways, re-aimed every frame so the MVP keeps its
	place on screen. The line-up places each player on the ray of their card point (Top5PlayersScreen:GetCardPoints,
	GUI pixels -> viewport pixels through the GUI origin) from the line-up camera's final pose, refined onto the real
	floor along that same ray (so the feet still project onto the card), then pulls back from Stage.PullBackFrom over
	PullBackTime and holds still. Reduced motion: no push, drift, pull-back or sway.
	Display puppets wait parked far above the world (culled, already in the Workspace) until their part, so a cut
	never pays a Workspace entry. The camera (CFrame, FieldOfView, and Focus on the stage, which the engine's render
	detail follows) is written in Step (RoundEnd steps on RenderStepped) and again by a render-step binding after the
	camera's (Camera + 2, like MapController and the showroom) while a part owns it; it stops writing as soon as someone
	else changes CameraController's mode.
	(Top 3 build, t3-stage, 2026-10-21; reference/top3_show/PLAN.md §5 / §9 / §10, build/CONTRACT.md "Stage") The Top 3
	mode of the line-up (MatchEndConfig.LineupStyle "Top3"; its numbers in MatchEndConfig.Top3, the maths in
	Models/Top3Stage):
	  :PrepareLineup(entries, colors, { Style = "Top3" })   the top 3's puppets (Top3.Count), built as the line-up's
	  :Enter("Lineup", { CardPoints, Viewport, Style = "Top3", Spot = showcase.Spot })   the stage is the named spot of
	                                    map.Showcase.Top3 (Shared.Maps.Top3Spots.find; its Fov attribute), else rank 1's
	                                    team pad facing the map centre with the Top 3 camera turned through Headings to
	                                    the first clear view. Each player stands on the ray of their plate's card point
	                                    from the END camera, refined onto the floor (as the line-up), so at the end pose
	                                    the plates sit on the Figma frame's spots; everyone faces the end camera
	  :Step("Lineup", l, dt, reduced)   the camera pushes in from its start pose (Top3.Camera; brought in when a wall
	                                    stands behind it), drifts round the spot, kicks on the 1st's landing; rank r is
	                                    parked until Land[r] - FallTime, falls FallHeight studs (KidAir), lands
	                                    (KidGround: the animator's landing squash) in the Super Jump landing marker,
	                                    flight trail and splash of its ink (Top3Stage.landingInk), then plays
	                                    Top3.Clips[r] from ClipDelay after the landing (emote kinds; "Inspect" = the gun
	                                    inspect, its gun turn through SetWeaponOffset) and holds gun-ready with Top3.Sway
	                                    (a Victory holds). Reduced motion: the end pose at once, no fall, drift, kick or
	                                    sway. Low quality: no camera kick, glob ring, ripples or goo, a smaller splat.
	                                    (lead's go, 2026-10-21) The map's team base forcefield panels (Shared/Maps/
	                                    BaseFields) are hidden on this client from Enter to Leave (LocalTransparencyModifier
	                                    1, never replicated; each panel's own value back at Leave or another Enter), and
	                                    the clearance checks look through them meanwhile: no stripes over a spot inside a
	                                    base, the push-in may fly through a panel
	  :FeetPoints() -> { Vector2? }     per rank, the GUI pixel of that player's feet for this frame's camera (nil while
	                                    parked before its fall): the screen's plates ride on them
	  options.Effects                   the landing ink (Top3Stage.Effects; false = none; default ProjectileRenderer's
	                                    ink API on a running client)
	Without Style "Top3" every call above is the 10-09 line-up's.
	Nothing here yields; requiring it has no side effects.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BaseFields = require(ReplicatedStorage.Shared.Maps.BaseFields)
local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local EmoteConfig = require(ReplicatedStorage.Shared.Config.EmoteConfig)
local InspectMotion = require(ReplicatedStorage.Shared.Characters.InspectMotion)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local MapQuery = require(ReplicatedStorage.Shared.Maps.MapQuery)
local MatchEndConfig = require(ReplicatedStorage.Shared.Config.MatchEndConfig)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local ShotVfxConfig = require(ReplicatedStorage.Shared.Config.ShotVfxConfig)

local Lineup = require(script.Parent.Models.Lineup)
local Top3Stage = require(script.Parent.Models.Top3Stage)

export type Kind = "Mvp" | "Judge" | "Lineup"

export type Options = {
	Visuals: any,
	Camera: any,
	Lighting: Instance?,
	Workspace: any?,
	GuiOrigin: (() -> Vector2)?,
	RenderStep: boolean?,
	LowQuality: (() -> boolean)?,
	Effects: any?, -- (Top 3) Top3Stage.Effects, or false for none (default: ProjectileRenderer's on a running client)
}

-- (Top 3) Style "Top3": the Top 3 mode; Spot: the Showcase's spot name (map.Showcase.Top3)
export type EnterArgs = { CardPoints: { Vector2 }?, Viewport: Vector2?, Style: string?, Spot: string? }
export type PrepareOptions = { Style: string? }

-- The ShowcaseEntry fields this reads (Shared.Types.Match, CONTRACT.md §2).
type Entry = { CombatantId: number, TeamId: number?, WeaponId: string?, Skin: string? }

type Puppet = {
	CombatantId: number,
	TeamId: number,
	WeaponId: string?,
	Skin: string?,
	Color: Color3,
	Park: CFrame,
	Handle: any?, -- the DisplayPuppet once built
	Built: boolean,
	Feet: CFrame?, -- where it stands while its part is on
	Emote: string?,
	-- (Top 3) its drop-in: Top3Stage.Phase, studs above its stand point while falling, the CharacterState last set,
	-- the gun inspect playing
	Phase: string?,
	Height: number,
	State: number?,
	Inspecting: boolean,
}

type MvpShot = {
	Final: CFrame, -- the camera after the push
	Fov: number,
	Pivot: Vector3, -- kept on Point while the camera moves
	Point: Vector2,
	Viewport: Vector2,
	Scale: number, -- < 1 when the map forced the camera closer
	Right: Vector3, -- the drift (the final camera's horizontal right)
	Chest: Vector3, -- the depth of field's focus
	Feet: CFrame,
	Source: string,
}

type LineupShot = {
	Final: CFrame,
	Fov: number,
	Pivot: Vector3, -- the pull-back runs along the line from here to the final camera
	Viewport: Vector2,
	Origin: Vector2,
	Cards: { Vector2 }, -- viewport pixels
	Feet: { CFrame? },
	Source: string,
}

-- (Top 3) the stage of the Top 3 mode
type Top3Shot = {
	Spot: CFrame, -- the 1st's feet, facing (LookVector) the way the three face
	SpotName: string?,
	Heading: number?, -- the fallback's turn off the pad's facing (degrees)
	Final: CFrame, -- the end camera
	Fov: number, -- its FOV
	StartScale: number, -- 0..1 of the push-in's start offsets (less: something stands behind the camera)
	Pivot: Vector3, -- the camera's Focus
	Viewport: Vector2,
	Origin: Vector2,
	Cards: { Vector2 }, -- viewport pixels
	Feet: { CFrame? }, -- per rank: where that player stands, facing the end camera
	Count: number,
	Times: { Top3Stage.Times },
	Clips: { { string } }, -- per rank: MatchEndConfig.Top3.Clips, names this plays
	Ink: { [number]: Top3Stage.Ink },
	KickAt: number?,
	Low: boolean,
	Source: string,
}

type CameraState = {
	Saved: boolean,
	Mode: string?, -- CameraController's mode before the first Enter
	CFrame: CFrame?,
	Fov: number?,
	Focus: CFrame?,
	Owned: string?, -- the mode the show set last
}

type LightState = {
	Effects: { Instance }, -- ours (destroyed on the way out)
	Disabled: { Instance }, -- theirs we switched off (back on on the way out)
	Focus: DepthOfFieldEffect?,
}

type Fields = {
	_destroyed: boolean?, -- (2026-11-14, audit client_ui_hud#10; DECISIONS_OVERNIGHT Round 8) Destroy ran
	_options: Options,
	_map: Instance?,
	_mapGiven: boolean,
	_mvp: Puppet?,
	_lineup: { Puppet },
	_queue: { Puppet },
	_stage: Kind?,
	_camera: CameraState,
	_liveHidden: boolean,
	_light: LightState,
	_mvpShot: MvpShot?,
	_lineupShot: LineupShot?,
	_pose: { CFrame: CFrame, Fov: number, Focus: Vector3 }?,
	_bound: boolean,
	_probe: ScreenGui?,
	_parked: number,
	_errors: { string },
	_warned: { [string]: boolean },
	_origin: Vector2?,
	_screens: { Map: Instance, Parts: { BasePart } }?,
	_style: string?, -- (Top 3) PrepareLineup's Style
	_top3: Top3Shot?,
	_effects: any?, -- (Top 3) the default landing ink, once looked up (false: none)
	_panels: { [BasePart]: number }?, -- (Top 3) base forcefield panels hidden here: part -> its own LocalTransparencyModifier
}

local MatchEndShow = {}
MatchEndShow.__index = MatchEndShow

export type MatchEndShow = typeof(setmetatable({} :: Fields, MatchEndShow))

local STAGE: any = MatchEndConfig.Stage
local LINEUP: any = MatchEndConfig.Lineup
local MVP_AREA: any = (MatchEndConfig :: any).Mvp and (MatchEndConfig :: any).Mvp.Area or nil

-- Optional MatchEndConfig keys (Stage / Lineup sections) and their fallbacks: tune them by adding the key there.
MatchEndShow.Defaults = table.freeze({
	FrameHeight = 6.0, -- Stage: studs above the MVP's feet the frame holds (an avatar is ~5.3 tall)
	EyeHeight = 2.6, -- Stage: the MVP camera's height above the feet (waist height, looking slightly up)
	MvpTurn = 25, -- Stage: degrees the MVP turns from the camera toward the screen's right (the gun shows)
	VictoryTime = 0.95, -- Stage: the MVP's Victory emote until this part time (two hops), then gun-ready
	Distance = 16, -- Lineup: studs from rank 1's feet to the fallback camera
	Height = 6.5, -- Lineup: the fallback camera's height above the floor
	Sway = 1.5, -- Lineup: degrees of idle sway (ranks 2-5)
	SwayHz = 0.22, -- Lineup
	-- (Top 3 build) MatchEndConfig.Top3's optional keys
	ClipDelay = 0.42, -- Top3: a rank clip starts this long after the landing (the landing squash plays first)
	ClipOverlap = 0.38, -- Top3: a clip followed by another emote hands over this long before its end, still in full
	-- (Cheer -> Victory: Cheer's 4th beat, both arms up, no hop: Victory's first frame)
	SwayIn = 0.6, -- Top3: the gun-ready sway eases in over this long
	BigLanding = 1.35, -- Top3: the 1st's landing marker, splash and glob ring are this much bigger (A3)
})

MatchEndShow.RenderName = "InkwaveMatchEndShow"
MatchEndShow.ProbeName = "MatchEndGuiProbe"
MatchEndShow.EffectName = "MatchEndDepthOfField"
MatchEndShow.ParkOrigin = Vector3.new(0, 6000, 0) -- display puppets wait here (way past the cull distance)
MatchEndShow.Headings = table.freeze({ 0, 20, -20, 40, -40, 60, -60, 90, -90, 120, -120, 150, -150, 180 })
MatchEndShow.QuietAfterPush = 0.3 -- no puppet builds from the MVP reveal until this long after its push
MatchEndShow.ChestHeight = 2.6

local UP = Vector3.yAxis

local function opt(section: any, key: string): any
	local value = if type(section) == "table" then section[key] else nil
	if value == nil then
		return (MatchEndShow.Defaults :: any)[key]
	end
	return value
end

local function flat(vector: Vector3): Vector3
	return Vector3.new(vector.X, 0, vector.Z)
end

local function unitOr(vector: Vector3, fallback: Vector3): Vector3
	return if vector.Magnitude > 1e-6 then vector.Unit else fallback
end

local function easeOutCubic(k: number): number
	local u = 1 - math.clamp(k, 0, 1)
	return 1 - u * u * u
end

local function rotateY(vector: Vector3, degrees: number): Vector3
	return CFrame.Angles(0, math.rad(degrees), 0):VectorToWorldSpace(vector)
end

function MatchEndShow.new(options: Options): MatchEndShow
	assert(type(options) == "table", "MatchEndShow.new: options must be a table")
	local fields: Fields = {
		_options = options,
		_map = nil,
		_mapGiven = false,
		_mvp = nil,
		_lineup = {},
		_queue = {},
		_stage = nil,
		_camera = { Saved = false },
		_liveHidden = false,
		_light = { Effects = {}, Disabled = {}, Focus = nil },
		_mvpShot = nil,
		_lineupShot = nil,
		_pose = nil,
		_bound = false,
		_probe = nil,
		_parked = 0,
		_errors = {},
		_warned = {},
		_origin = nil,
		_screens = nil,
		_style = nil,
		_top3 = nil,
		_effects = nil,
		_panels = nil,
		_destroyed = false,
	}
	return setmetatable(fields, MatchEndShow)
end

------------------------------------------------------------------------------------------------
-- Helpers
------------------------------------------------------------------------------------------------

local function noteError(self: MatchEndShow, what: string, problem: any)
	local message = what .. ": " .. tostring(problem)
	table.insert(self._errors, message)
	if #self._errors > 20 then
		table.remove(self._errors, 1)
	end
	if not self._warned[what] then
		self._warned[what] = true
		warn("[MatchEnd] " .. message)
	end
end

local function worldOf(self: MatchEndShow): any
	return self._options.Workspace or game:GetService("Workspace")
end

local function lightingOf(self: MatchEndShow): Instance
	return self._options.Lighting or game:GetService("Lighting")
end

local function cameraOf(self: MatchEndShow): Camera?
	local controller = self._options.Camera
	if controller ~= nil and type(controller.GetCamera) == "function" then
		local ok, found = pcall(controller.GetCamera, controller)
		if ok and typeof(found) == "Instance" and found:IsA("Camera") then
			return found
		end
	end
	local world = worldOf(self)
	local ok, current = pcall(function(): any
		return world.CurrentCamera
	end)
	return if ok and typeof(current) == "Instance" and current:IsA("Camera") then current else nil
end

local function cameraMode(self: MatchEndShow): string?
	local controller = self._options.Camera
	if controller == nil or type(controller.GetMode) ~= "function" then
		return nil
	end
	local ok, mode = pcall(controller.GetMode, controller)
	return if ok and type(mode) == "string" then mode else nil
end

local function setCameraMode(self: MatchEndShow, mode: string)
	local controller = self._options.Camera
	if controller == nil or type(controller.SetMode) ~= "function" then
		return
	end
	local ok, problem = pcall(controller.SetMode, controller, mode, true)
	if not ok then
		noteError(self, "Camera:SetMode(" .. mode .. ")", problem)
	end
end

local function viewportOf(self: MatchEndShow, given: Vector2?): Vector2
	if given ~= nil and given.X > 1 and given.Y > 1 then
		return given
	end
	local camera = cameraOf(self)
	if camera ~= nil and camera.ViewportSize.X > 1 and camera.ViewportSize.Y > 1 then
		return camera.ViewportSize
	end
	return Vector2.new(1920, 1080)
end

------------------------------------------------------------------------------------------------
-- The map, its markers and the floor
------------------------------------------------------------------------------------------------

local function mapOf(self: MatchEndShow): Instance?
	local map = self._map
	if map ~= nil and map.Parent ~= nil then
		return map
	end
	if self._mapGiven and map ~= nil then
		return nil -- the given map went away
	end
	local found = worldOf(self):FindFirstChild(Keys.Instances.ActiveMap)
	self._map = found
	return found
end

local function markerCFrame(map: Instance?, name: string): CFrame?
	local folder = if map ~= nil then map:FindFirstChild("Showcase") else nil
	local found = if folder ~= nil then folder:FindFirstChild(name) else nil
	if found == nil then
		return nil
	elseif found:IsA("BasePart") then
		return found.CFrame
	elseif found:IsA("Attachment") then
		return found.WorldCFrame
	end
	return nil
end

local function markerFov(map: Instance?, name: string): number?
	local folder = if map ~= nil then map:FindFirstChild("Showcase") else nil
	local found = if folder ~= nil then folder:FindFirstChild(name) else nil
	local value = if found ~= nil then found:GetAttribute("FieldOfView") else nil
	return if type(value) == "number" and value > 1 and value < 120 then value else nil
end

local function rayParams(map: Instance): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { map }
	return params
end

local function cast(self: MatchEndShow, map: Instance, origin: Vector3, direction: Vector3): RaycastResult?
	local ok, result = pcall(function(): RaycastResult?
		return worldOf(self):Raycast(origin, direction, rayParams(map))
	end)
	return if ok then result else nil
end

-- The floor under `position` (a ray from 3 studs above to 5 below), else the position itself.
local function snapFloor(self: MatchEndShow, map: Instance?, position: Vector3): Vector3
	if map == nil then
		return position
	end
	local hit = cast(self, map, position + UP * 3, -UP * 8)
	if hit ~= nil and hit.Normal.Y > 0.6 then
		return hit.Position
	end
	return position
end

-- The map's visible parts that rays cannot see (CanQuery false: decor, forcefields; volumes excluded): the camera
-- must not look through them either. Listed once per map.
local function screensOf(self: MatchEndShow, map: Instance): { BasePart }
	local cached = self._screens
	if cached ~= nil and cached.Map == map then
		return cached.Parts
	end
	local parts: { BasePart } = {}
	for _, item in map:GetDescendants() do
		if
			item:IsA("BasePart")
			and not item.CanQuery
			and item.Transparency < 0.9
			and not item:HasTag(Keys.Tags.KillVolume)
			and not item:HasTag(Keys.Tags.MapBounds)
		then
			table.insert(parts, item)
		end
	end
	self._screens = { Map = map, Parts = parts }
	return parts
end

-- Where along from -> to (0..1) the segment enters a part's box; 1 = never.
function MatchEndShow.segmentEntry(cframe: CFrame, size: Vector3, from: Vector3, to: Vector3): number
	local a = cframe:PointToObjectSpace(from)
	local d = cframe:PointToObjectSpace(to) - a
	local half = size / 2
	local low, high = 0, 1
	for axis = 1, 3 do
		local o = if axis == 1 then a.X elseif axis == 2 then a.Y else a.Z
		local v = if axis == 1 then d.X elseif axis == 2 then d.Y else d.Z
		local h = if axis == 1 then half.X elseif axis == 2 then half.Y else half.Z
		if math.abs(v) < 1e-9 then
			if o < -h or o > h then
				return 1
			end
		else
			local t1, t2 = (-h - o) / v, (h - o) / v
			if t1 > t2 then
				t1, t2 = t2, t1
			end
			low, high = math.max(low, t1), math.min(high, t2)
			if low > high then
				return 1
			end
		end
	end
	return low
end

--[[
	Whether the segment from `from` to `to` is free of the map (geometry and visible decor): 1 when clear, else the
	free fraction. `margin`: studs past `to` that must be clear as well (default 0.75: `to` is a camera, which needs
	room around it); a negative margin stops short of `to` (a sight line to a player, who may stand against a wall).
]]
local function freeFraction(self: MatchEndShow, map: Instance?, from: Vector3, to: Vector3, margin: number?): number
	if map == nil then
		return 1
	end
	local offset = to - from
	local length = offset.Magnitude
	if length < 1e-3 then
		return 1
	end
	local pad = if margin ~= nil then margin else 0.75
	local reach = math.max(length + pad, 0.01)
	local free = 1
	local hit = cast(self, map, from, offset.Unit * reach)
	if hit ~= nil then
		free = math.clamp((hit.Distance - pad) / length, 0, 1)
	end
	local beyond = from + offset.Unit * reach
	local hidden = self._panels -- (Top 3) base forcefield panels hidden on this client: see-through
	for _, part in screensOf(self, map) do
		if hidden ~= nil and hidden[part] ~= nil then
			continue
		end
		local entry = MatchEndShow.segmentEntry(part.CFrame, part.Size, from, beyond) * reach
		if entry < reach then
			free = math.min(free, math.clamp((entry - pad) / length, 0, 1))
		end
	end
	return free
end

local function mapCentre(map: Instance, fallback: Vector3): Vector3
	local ok, bounds = pcall(MapQuery.getBounds, map)
	if ok and bounds ~= nil then
		return bounds.Center
	end
	if map:IsA("Model") then
		return map:GetPivot().Position
	end
	return fallback
end

-- A team's spawn pad: its top centre and the way to the map centre (horizontal). Team 0 / any pad as a fallback.
local function padSpot(map: Instance?, teamId: number): (Vector3?, Vector3?)
	if map == nil then
		return nil, nil
	end
	local ok, pads = pcall(MapQuery.getSpawnPads, map)
	if not ok or pads == nil then
		return nil, nil
	end
	local list = pads[teamId] or pads[0]
	if list == nil then
		for _, other in pads do
			list = other
			break
		end
	end
	local pad = if list ~= nil then list[1] else nil
	if pad == nil then
		return nil, nil
	end
	local top = MapQuery.getPadTop(pad)
	local toCentre = flat(mapCentre(map, top) - top)
	local facing = if toCentre.Magnitude > 1 then toCentre.Unit else unitOr(flat(pad.CFrame.LookVector), Vector3.new(0, 0, 1))
	return top, facing
end

------------------------------------------------------------------------------------------------
-- Puppets
------------------------------------------------------------------------------------------------

local function newPuppet(self: MatchEndShow, entry: Entry, color: Color3?): Puppet
	self._parked += 1
	return {
		CombatantId = entry.CombatantId,
		TeamId = if type(entry.TeamId) == "number" then entry.TeamId else 0,
		WeaponId = entry.WeaponId,
		Skin = entry.Skin,
		Color = color or Color3.new(1, 1, 1),
		Park = CFrame.new(MatchEndShow.ParkOrigin + Vector3.new(self._parked * 12, 0, 0)),
		Handle = nil,
		Built = false,
		Feet = nil,
		Emote = nil,
		Phase = nil,
		Height = 0,
		State = nil,
		Inspecting = false,
	}
end

local function unqueue(self: MatchEndShow, puppet: Puppet)
	local index = table.find(self._queue, puppet)
	if index ~= nil then
		table.remove(self._queue, index)
	end
end

local function build(self: MatchEndShow, puppet: Puppet)
	if puppet.Built then
		return
	end
	puppet.Built = true
	unqueue(self, puppet)
	local visuals = self._options.Visuals
	if visuals == nil or type(visuals.CreateDisplayPuppet) ~= "function" then
		return
	end
	local ok, handle = pcall(visuals.CreateDisplayPuppet, visuals, {
		CFrame = puppet.Park,
		CombatantId = puppet.CombatantId,
		WeaponId = puppet.WeaponId,
		Skin = puppet.Skin,
		Color = puppet.Color,
		Emote = "None",
	})
	if ok and handle ~= nil then
		puppet.Handle = handle
		puppet.Emote = "None"
	else
		noteError(self, "CreateDisplayPuppet", handle)
	end
end

local function call(self: MatchEndShow, puppet: Puppet, method: string, ...: any)
	local handle = puppet.Handle
	if handle == nil or type(handle[method]) ~= "function" then
		return
	end
	local ok, problem = pcall(handle[method], handle, ...)
	if not ok then
		noteError(self, "DisplayPuppet:" .. method, problem)
	end
end

local function setEmote(self: MatchEndShow, puppet: Puppet, emote: string)
	if puppet.Emote ~= emote then
		puppet.Emote = emote
		call(self, puppet, "SetEmote", emote)
	end
end

local function park(self: MatchEndShow, puppet: Puppet)
	puppet.Feet = nil
	call(self, puppet, "SetCFrame", puppet.Park)
	setEmote(self, puppet, "None")
end

local function destroyPuppet(self: MatchEndShow, puppet: Puppet)
	unqueue(self, puppet)
	puppet.Built = true -- never built after this
	local handle = puppet.Handle
	puppet.Handle = nil
	puppet.Feet = nil
	if handle ~= nil and type(handle.Destroy) == "function" then
		local ok, problem = pcall(handle.Destroy, handle)
		if not ok then
			noteError(self, "DisplayPuppet:Destroy", problem)
		end
	end
end

------------------------------------------------------------------------------------------------
-- Camera, live puppets, lighting, the GUI probe
------------------------------------------------------------------------------------------------

local function applyPose(self: MatchEndShow)
	local pose = self._pose
	local camera = cameraOf(self)
	if pose == nil or camera == nil then
		return
	end
	local owned = self._camera.Owned
	local mode = cameraMode(self)
	if owned ~= "Scripted" or (mode ~= nil and mode ~= "Scripted") then
		return -- someone else has the camera now
	end
	if camera.CFrame ~= pose.CFrame then
		camera.CFrame = pose.CFrame
	end
	if math.abs(camera.FieldOfView - pose.Fov) > 1e-3 then
		camera.FieldOfView = pose.Fov
	end
	-- the engine's render detail follows Focus: the stage, not where the player stood
	if camera.Focus.Position ~= pose.Focus then
		camera.Focus = CFrame.new(pose.Focus)
	end
end

local function writePose(self: MatchEndShow, cframe: CFrame, fov: number, focus: Vector3)
	self._pose = { CFrame = cframe, Fov = fov, Focus = focus }
	applyPose(self)
end

local function bind(self: MatchEndShow)
	if self._bound then
		return
	end
	local wanted = self._options.RenderStep
	if wanted == nil then
		wanted = RunService:IsClient() and RunService:IsRunning()
	end
	if not wanted then
		return
	end
	local ok, problem = pcall(function()
		RunService:BindToRenderStep(MatchEndShow.RenderName, Enum.RenderPriority.Camera.Value + 2, function()
			applyPose(self)
		end)
	end)
	if ok then
		self._bound = true
	else
		noteError(self, "BindToRenderStep", problem)
	end
end

local function unbind(self: MatchEndShow)
	if not self._bound then
		return
	end
	self._bound = false
	pcall(function()
		RunService:UnbindFromRenderStep(MatchEndShow.RenderName)
	end)
end

-- The show takes the camera (a cut): the first take records what to give back.
local function takeCamera(self: MatchEndShow, mode: string)
	local state = self._camera
	if not state.Saved then
		state.Saved = true
		state.Mode = cameraMode(self)
		local camera = cameraOf(self)
		state.CFrame = if camera ~= nil then camera.CFrame else nil
		state.Fov = if camera ~= nil then camera.FieldOfView else nil
		state.Focus = if camera ~= nil then camera.Focus else nil
	end
	if cameraMode(self) ~= mode then
		setCameraMode(self, mode)
	end
	state.Owned = mode
	if mode == "Scripted" then
		bind(self)
	else
		unbind(self)
		self._pose = nil
	end
end

local function giveBackCamera(self: MatchEndShow)
	local state = self._camera
	self._camera = { Saved = false }
	self._pose = nil
	if not state.Saved or state.Owned == nil then
		return
	end
	local current = cameraMode(self)
	if current ~= nil and current ~= state.Owned then
		return -- someone else took it meanwhile: theirs now
	end
	local camera = cameraOf(self)
	if camera ~= nil then
		if state.CFrame ~= nil then
			camera.CFrame = state.CFrame
		end
		if state.Fov ~= nil then
			camera.FieldOfView = state.Fov
		end
		if state.Focus ~= nil then
			camera.Focus = state.Focus
		end
	end
	local back = state.Mode
	if back == "Spectate" then
		back = "Follow" -- the death cam gave up when the show took the camera: nobody steers a Spectate any more
	end
	if back ~= nil and back ~= current then
		setCameraMode(self, back)
	end
end

local function setLiveHidden(self: MatchEndShow, hidden: boolean)
	if self._liveHidden == hidden then
		return
	end
	local visuals = self._options.Visuals
	if visuals == nil or type(visuals.SetLiveHidden) ~= "function" then
		return
	end
	local ok, problem = pcall(visuals.SetLiveHidden, visuals, hidden)
	if ok then
		self._liveHidden = hidden
	else
		noteError(self, "SetLiveHidden", problem)
	end
end

local function lowQuality(self: MatchEndShow): boolean
	local check = self._options.LowQuality
	if check == nil then
		return false
	end
	local ok, low = pcall(check)
	return ok and low == true
end

-- The MVP's depth of field (and an optional Stage.ColorCorrection): our own effects; every enabled
-- DepthOfFieldEffect already in Lighting or on the camera is switched off meanwhile.
local function lightOn(self: MatchEndShow, focus: number)
	local light = self._light
	if #light.Effects > 0 or lowQuality(self) then
		return
	end
	local lighting = lightingOf(self)
	local holders: { Instance } = { lighting }
	local camera = cameraOf(self)
	if camera ~= nil then
		table.insert(holders, camera)
	end
	for _, holder in holders do
		for _, child in holder:GetChildren() do
			if child:IsA("DepthOfFieldEffect") and child.Enabled then
				child.Enabled = false
				table.insert(light.Disabled, child)
			end
		end
	end
	local settings = STAGE.DepthOfField or {}
	local effect = Instance.new("DepthOfFieldEffect")
	effect.Name = MatchEndShow.EffectName
	effect.Archivable = false
	effect.FarIntensity = settings.FarIntensity or 0.7
	effect.NearIntensity = settings.NearIntensity or 0
	effect.InFocusRadius = settings.InFocusRadius or 8
	effect.FocusDistance = math.max(focus, 0)
	effect.Parent = lighting
	table.insert(light.Effects, effect)
	light.Focus = effect
	local grade = STAGE.ColorCorrection
	if type(grade) == "table" then
		local correction = Instance.new("ColorCorrectionEffect")
		correction.Name = "MatchEndColorCorrection"
		correction.Archivable = false
		correction.Brightness = grade.Brightness or 0
		correction.Contrast = grade.Contrast or 0
		correction.Saturation = grade.Saturation or 0
		correction.TintColor = grade.TintColor or Color3.new(1, 1, 1)
		correction.Parent = lighting
		table.insert(light.Effects, correction)
	end
end

local function lightOff(self: MatchEndShow)
	local light = self._light
	self._light = { Effects = {}, Disabled = {}, Focus = nil }
	for _, effect in light.Effects do
		effect:Destroy()
	end
	for _, other in light.Disabled do
		if other.Parent ~= nil and other:IsA("PostEffect") and not other.Enabled then
			other.Enabled = true
		end
	end
end

local function ensureProbe(self: MatchEndShow)
	if self._options.GuiOrigin ~= nil or (self._probe ~= nil and self._probe.Parent ~= nil) then
		return
	end
	local player = Players.LocalPlayer
	local playerGui = if player ~= nil then player:FindFirstChildOfClass("PlayerGui") else nil
	if playerGui == nil then
		return
	end
	local probe = Instance.new("ScreenGui")
	probe.Name = MatchEndShow.ProbeName
	probe.ResetOnSpawn = false
	probe.ScreenInsets = Enum.ScreenInsets.None -- the whole window: its corner is viewport (0, 0)
	probe.DisplayOrder = -1000
	local corner = Instance.new("Frame")
	corner.Name = "Corner"
	corner.BackgroundTransparency = 1
	corner.BorderSizePixel = 0
	corner.Size = UDim2.fromScale(1, 1)
	corner.Parent = probe
	probe.Parent = playerGui
	self._probe = probe
end

--[[
	The viewport pixel of the GUI space's (0, 0): -(the AbsolutePosition of a frame filling a ScreenGui that ignores every
	inset) — right whether Roblox's GUI space starts at the window's corner or below its top bar. Before the probe is laid
	out: GuiService's top-left inset.
]]
local function guiOrigin(self: MatchEndShow): Vector2
	local custom = self._options.GuiOrigin
	if custom ~= nil then
		local ok, value = pcall(custom)
		if ok and typeof(value) == "Vector2" then
			return value
		end
	end
	local probe = self._probe
	local corner = if probe ~= nil and probe.Parent ~= nil then probe:FindFirstChild("Corner") else nil
	if corner ~= nil and corner:IsA("GuiObject") and corner.AbsoluteSize.X > 1 then
		return -corner.AbsolutePosition
	end
	local ok, inset = pcall(function(): Vector2
		return (GuiService:GetGuiInset())
	end)
	return if ok then inset else Vector2.zero
end

------------------------------------------------------------------------------------------------
-- The MVP shot
------------------------------------------------------------------------------------------------

local function mvpShot(self: MatchEndShow, puppet: Puppet, viewport: Vector2): MvpShot?
	local map = mapOf(self)
	if map == nil then
		return nil
	end
	local fov = STAGE.Fov or 40
	local turn = opt(STAGE, "MvpTurn")
	local height = opt(STAGE, "FrameHeight")
	local eye = opt(STAGE, "EyeHeight")
	local spot = markerCFrame(map, "MvpSpot")
	local cameraMarker = markerCFrame(map, "MvpCamera")
	local feet: Vector3
	local toward: Vector3 -- from the MVP toward the camera
	local source: string
	if spot ~= nil then
		feet = snapFloor(self, map, spot.Position)
		toward = rotateY(unitOr(flat(spot.LookVector), Vector3.new(0, 0, 1)), -turn)
		source = "Markers"
	else
		local top, facing = padSpot(map, puppet.TeamId)
		if top == nil or facing == nil then
			return nil
		end
		feet = snapFloor(self, map, top)
		toward = facing
		source = "Pad"
	end
	local pivot = feet + UP * (height / 2)
	local chest = feet + UP * MatchEndShow.ChestHeight
	local final: CFrame
	local point: Vector2
	local scale = 1
	local pushFrom = math.max(STAGE.PushFrom or 1, 1)
	if cameraMarker ~= nil then
		fov = markerFov(map, "MvpCamera") or fov
		final = cameraMarker
		point = Lineup.project(final, fov, viewport, pivot)
		toward = unitOr(flat(final.Position - feet), toward)
		source = "Markers"
	else
		-- the first heading whose camera path (the push starts PushFrom times further, the drift ends Drift x the
		-- part's length to the side) is clear of the map
		local best: Lineup.Fit? = nil
		local bestFree = -1
		local area = MVP_AREA
		local timeline: any = (MatchEndConfig :: any).Timeline
		local partLength = if type(timeline) == "table" and type(timeline.MvpLength) == "number" then timeline.MvpLength else 5.25
		local driftEnd = (STAGE.Drift or 0) * math.max(0, partLength - (STAGE.PushTime or 1))
		for _, degrees in MatchEndShow.Headings do
			local heading = rotateY(toward, degrees)
			local fit = Lineup.fitMvp({
				Feet = feet,
				Toward = heading,
				Height = height,
				EyeHeight = eye,
				Fov = fov,
				Viewport = viewport,
				Area = area,
			})
			local start = fit.Pivot + (fit.CFrame.Position - fit.Pivot) * pushFrom
			local drifted = fit.CFrame.Position + unitOr(flat(fit.CFrame.RightVector), Vector3.xAxis) * driftEnd
			local free = 1
			for _, from in { chest, feet + UP * (height - 0.3), feet + UP * 0.5 } do
				free = math.min(free, freeFraction(self, map, from, start), freeFraction(self, map, from, drifted))
			end
			if free > bestFree + 1e-3 then
				best, bestFree = fit, free
			end
			if free >= 1 then
				break
			end
		end
		local fit = best :: Lineup.Fit
		final = fit.CFrame
		point = fit.Point
		toward = unitOr(flat(final.Position - feet), toward)
		if bestFree < 1 then
			-- nowhere fully clear: the whole camera path comes in to its free part (the MVP comes out bigger)
			scale = math.clamp(bestFree, 0.3, 1)
			source ..= "+Closer"
		end
	end
	local facing = if spot ~= nil and cameraMarker ~= nil
		then unitOr(flat(spot.LookVector), toward)
		else rotateY(toward, turn)
	local right = unitOr(flat(final.RightVector), Vector3.new(1, 0, 0))
	return {
		Final = final,
		Fov = fov,
		Pivot = pivot,
		Point = point,
		Viewport = viewport,
		Scale = scale,
		Right = right,
		Chest = chest,
		Feet = CFrame.lookAt(feet, feet + facing),
		Source = source,
	}
end

local function mvpPose(shot: MvpShot, t: number, reduced: boolean): CFrame
	local s = 1
	local drift = 0
	if not reduced then
		local push = math.max(STAGE.PushTime or 1, 1e-3)
		local from = math.max(STAGE.PushFrom or 1, 1)
		s = from + (1 - from) * easeOutCubic(t / push)
		drift = (STAGE.Drift or 0) * math.max(0, t - push)
	end
	local position = shot.Pivot + (shot.Final.Position - shot.Pivot) * (s * shot.Scale) + shot.Right * drift
	return Lineup.aimAt(position, shot.Pivot, shot.Point, shot.Fov, shot.Viewport)
end

local function stepMvp(self: MatchEndShow, t: number, reduced: boolean)
	local shot = self._mvpShot
	if shot == nil then
		return
	end
	local cframe = mvpPose(shot, t, reduced)
	writePose(self, cframe, shot.Fov, shot.Pivot)
	local focus = self._light.Focus
	if focus ~= nil then
		focus.FocusDistance = (cframe.Position - shot.Chest).Magnitude
	end
	local puppet = self._mvp
	if puppet ~= nil then
		setEmote(self, puppet, if t < opt(STAGE, "VictoryTime") then "Victory" else "None")
	end
end

------------------------------------------------------------------------------------------------
-- The line-up
------------------------------------------------------------------------------------------------

--[[
	Where a card's player stands for a camera pose: on the card's own ray (so the feet project onto the card), at the
	first floor that ray meets (an up-facing surface within 1.5 studs of the stage's floor plane), else on the plane.
	`good` = a real floor was met and the player's head is in view from the camera (no geometry or decor between).
]]
local function standing(
	self: MatchEndShow,
	map: Instance,
	camera: CFrame,
	fov: number,
	viewport: Vector2,
	point: Vector2,
	plane: CFrame?
): (Vector3?, boolean)
	if plane == nil then
		return nil, false
	end
	local eye = camera.Position
	local onPlane = plane.Position
	local direction = Lineup.rayDirection(camera, fov, viewport, point)
	local hit = cast(self, map, eye, direction * ((onPlane - eye).Magnitude + 4))
	if hit ~= nil and hit.Normal.Y > 0.7 and math.abs(hit.Position.Y - onPlane.Y) <= 1.5 then
		local feet = hit.Position
		return feet, freeFraction(self, map, eye, feet + UP * 5, -0.25) >= 1
	end
	return onPlane, false
end

local function lineupShot(self: MatchEndShow, cards: { Vector2 }, viewport: Vector2, origin: Vector2): LineupShot?
	local map = mapOf(self)
	local first = self._lineup[1]
	if map == nil or first == nil then
		return nil
	end
	local count = #self._lineup
	local points: { Vector2 } = {}
	for rank = 1, count do
		points[rank] = cards[rank]
	end
	if #points < count then
		-- the screen gave too few points: the design's (viewport pixels) for all of them
		points = Lineup.defaultCards(viewport)
		origin = Vector2.zero
		for rank = count + 1, #points do
			points[rank] = nil
		end
	end
	local fov = STAGE.LineupFov or 50
	local turns = LINEUP.TurnIn
	local cameraMarker = markerCFrame(map, "LineupCamera")
	local spotMarker = markerCFrame(map, "LineupSpot")
	local spot: Vector3
	local facing: Vector3 -- the players face this way (toward the camera)
	local source: string
	if spotMarker ~= nil then
		spot = snapFloor(self, map, spotMarker.Position)
		facing = unitOr(flat(spotMarker.LookVector), Vector3.new(0, 0, 1))
		source = "Markers"
	else
		local top, toward = padSpot(map, first.TeamId)
		if top == nil or toward == nil then
			return nil
		end
		spot = snapFloor(self, map, top)
		facing = toward
		source = "Pad"
	end
	local final: CFrame
	local floorY = spot.Y
	if cameraMarker ~= nil then
		final = cameraMarker
		fov = markerFov(map, "LineupCamera") or fov
		source = "Markers"
	else
		local distance, height = opt(LINEUP, "Distance"), opt(LINEUP, "Height")
		local best: CFrame? = nil
		local bestScore = -math.huge
		for _, degrees in MatchEndShow.Headings do
			local toward = rotateY(facing, degrees)
			local position = spot + toward * distance + UP * height
			local candidate = Lineup.aimAt(position, spot, points[1] + origin, fov, viewport)
			local score = 0
			if freeFraction(self, map, spot + UP * MatchEndShow.ChestHeight, position) < 1 then
				score -= 100
			end
			local placed = Lineup.place({
				Camera = candidate,
				Fov = fov,
				Viewport = viewport,
				Origin = origin,
				Points = points,
				FloorY = floorY,
				TurnIn = turns,
			})
			for rank = 1, count do
				local _, good = standing(self, map, candidate, fov, viewport, points[rank] + origin, placed[rank])
				score += if good then 1 else -1
			end
			if score > bestScore then
				best, bestScore = candidate, score
			end
			if score >= count then
				break
			end
		end
		final = best :: CFrame
	end
	local placed = Lineup.place({
		Camera = final,
		Fov = fov,
		Viewport = viewport,
		Origin = origin,
		Points = points,
		FloorY = floorY,
		TurnIn = turns,
	})
	-- onto the real floor along each card's own ray (the feet still project onto the card)
	for rank = 1, count do
		local at = placed[rank]
		local feet = standing(self, map, final, fov, viewport, points[rank] + origin, at)
		if at ~= nil and feet ~= nil then
			placed[rank] = CFrame.lookAt(feet, feet + (at :: CFrame).LookVector)
		end
	end
	local sum = Vector3.zero
	local found = 0
	for rank = 1, count do
		local at = placed[rank]
		if at ~= nil then
			sum += (at :: CFrame).Position
			found += 1
		end
	end
	if found == 0 then
		return nil
	end
	local viewportCards: { Vector2 } = {}
	for rank, point in points do
		viewportCards[rank] = point + origin
	end
	return {
		Final = final,
		Fov = fov,
		Pivot = sum / found + UP * MatchEndShow.ChestHeight,
		Viewport = viewport,
		Origin = origin,
		Cards = viewportCards,
		Feet = placed,
		Source = source,
	}
end

local function lineupPose(shot: LineupShot, t: number, reduced: boolean): CFrame
	local s = 1
	local time = STAGE.PullBackTime or 0
	if not reduced and time > 0 and t < time then
		local from = math.clamp(STAGE.PullBackFrom or 1, 0.05, 1)
		s = from + (1 - from) * easeOutCubic(t / time)
	end
	local position = shot.Pivot + (shot.Final.Position - shot.Pivot) * s
	return shot.Final.Rotation + position
end

local function stepLineup(self: MatchEndShow, t: number, reduced: boolean)
	local shot = self._lineupShot
	if shot == nil then
		return
	end
	writePose(self, lineupPose(shot, t, reduced), shot.Fov, shot.Pivot)
	local sway = if reduced then 0 else opt(LINEUP, "Sway")
	local hz = opt(LINEUP, "SwayHz")
	for rank, puppet in self._lineup do
		local feet = puppet.Feet
		if feet == nil then
			continue
		end
		setEmote(self, puppet, if rank == 1 then "Victory" else "None")
		if rank > 1 and sway ~= 0 then
			local yaw = math.rad(sway) * math.sin(2 * math.pi * hz * t + rank * 1.7)
			call(self, puppet, "SetCFrame", feet * CFrame.Angles(0, yaw, 0))
		end
	end
end

------------------------------------------------------------------------------------------------
-- The Top 3 (Top 3 build, t3-stage, 2026-10-21; reference/top3_show/build/CONTRACT.md "Stage")
------------------------------------------------------------------------------------------------

local TOP3: any = (MatchEndConfig :: any).Top3
local ID = CharacterState.Id

-- How long each rank clip runs: the match emotes their Duration, Victory / Defeat loop (they hold to the end), the
-- gun inspect InspectMotion.Duration. Names not here are skipped.
local CLIP_LENGTHS: { [string]: number } = { None = 0, Victory = math.huge, Defeat = math.huge, Inspect = InspectMotion.Duration }
for _, emote in (EmoteConfig :: any).Emotes or {} do
	CLIP_LENGTHS[emote.Name] = emote.Duration
end

local inkSerial = 0

local function numberOf(section: any, key: string, fallback: number): number
	local value = if type(section) == "table" then section[key] else nil
	return if type(value) == "number" and value == value then value else fallback
end

local function top3Count(): number
	return math.max(1, math.floor(numberOf(TOP3, "Count", 3)))
end

-- Rank `rank`'s clips (MatchEndConfig.Top3.Clips), the names this can play.
local function clipsOf(rank: number): { string }
	local all = if type(TOP3) == "table" then TOP3.Clips else nil
	local list = if type(all) == "table" then all[rank] else nil
	local clips: { string } = {}
	if type(list) == "table" then
		for _, name in list do
			if type(name) == "string" and CLIP_LENGTHS[name] ~= nil then
				table.insert(clips, name)
			end
		end
	end
	return clips
end

-- The Super Jump ink's numbers (teleport VFX, 2026-10-09: ShotVfxConfig.SuperJump, PlayerConfig.SuperJump).
local function inkTuning(): Top3Stage.InkTuning
	local jump: any = (ShotVfxConfig :: any).SuperJump
	local pulse = if type(jump) == "table" then jump.PulseEvery else nil
	local landSize = numberOf(jump, "LandSize", 6.5)
	local function text(key: string, fallback: string): string
		local value = if type(jump) == "table" then jump[key] else nil
		return if type(value) == "string" then value else fallback
	end
	return {
		MarkerRadius = numberOf((PlayerConfig :: any).SuperJump, "MarkerRadius", 6.4),
		Field = text("Field", "JumpMarker"),
		PulseEvery = numberOf(pulse, "Launch", 0.3),
		PulseScale = numberOf(jump, "PulseScale", 1.8),
		Trail = text("Trail", "SuperJump"),
		Lift = numberOf(jump, "Lift", 1.2),
		DropsEvery = numberOf(jump, "DropsEvery", 1.6),
		GooEvery = numberOf(jump, "GooEvery", 6),
		GooWidth = numberOf(jump, "GooWidth", 1.5),
		LandSize = landSize,
		LowLandSize = math.min(landSize, numberOf((ShotVfxConfig :: any).Impact, "BigSize", 6) - 0.5),
		RippleScale = numberOf(jump, "RippleScale", 1.8),
		Range = numberOf(jump, "Range", 420),
	}
end

-- Shared.Maps.Top3Spots (t3-spots), when the place has it.
local function spotsModule(): any
	local shared = ReplicatedStorage:FindFirstChild("Shared")
	local maps = if shared ~= nil then shared:FindFirstChild("Maps") else nil
	local module = if maps ~= nil then maps:FindFirstChild("Top3Spots") else nil
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, found = pcall(require, module :: ModuleScript)
	return if ok and type(found) == "table" then found else nil
end

local function validFov(value: any): number?
	return if type(value) == "number" and value > 1 and value < 120 then value else nil
end

-- The enabled spot `name` of map.Showcase.Top3: Top3Spots.find, else the same lookup here (a BasePart; attributes
-- Enabled, Fov).
local function findSpot(map: Instance, name: string): { CFrame: CFrame, Fov: number? }?
	local spots = spotsModule()
	if spots ~= nil and type(spots.find) == "function" then
		local ok, spot = pcall(spots.find, map, name)
		if ok then
			if type(spot) == "table" and typeof(spot.CFrame) == "CFrame" then
				return { CFrame = spot.CFrame, Fov = validFov(spot.Fov) }
			end
			return nil
		end
	end
	local folder = map:FindFirstChild("Showcase")
	local list = if folder ~= nil then folder:FindFirstChild("Top3") else nil
	local part = if list ~= nil then list:FindFirstChild(name) else nil
	if part == nil or not part:IsA("BasePart") or part:GetAttribute("Enabled") == false then
		return nil
	end
	return { CFrame = part.CFrame, Fov = validFov(part:GetAttribute("Fov")) }
end

-- The landing ink: options.Effects (false = none), else ProjectileRenderer's ink API on a running client.
local function effectsOf(self: MatchEndShow): Top3Stage.Effects?
	local given = self._options.Effects
	if given ~= nil then
		return if given == false then nil else given
	end
	if self._effects == nil then
		self._effects = false
		if RunService:IsClient() and RunService:IsRunning() then
			local client = script:FindFirstAncestor("Client")
			local rendering = if client ~= nil then client:FindFirstChild("Rendering") else nil
			local module = if rendering ~= nil then rendering:FindFirstChild("ProjectileRenderer") else nil
			if module ~= nil and module:IsA("ModuleScript") then
				local ok, renderer = pcall(require, module :: ModuleScript)
				if ok and type(renderer) == "table" then
					self._effects = Top3Stage.fromRenderer(renderer)
				else
					noteError(self, "ProjectileRenderer", renderer)
				end
			end
		end
	end
	return if self._effects == false then nil else self._effects
end

-- (lead's go, 2026-10-21: finding 1 option d) The map's team base forcefield panels (Shared/Maps/BaseFields; zones
-- excluded) hidden on this client while the Top 3 is on: LocalTransparencyModifier 1 (never replicated). freeFraction
-- looks through them meanwhile. showPanels puts each panel's own value back.
local function hidePanels(self: MatchEndShow, map: Instance)
	if self._panels ~= nil then
		return
	end
	local hidden: { [BasePart]: number } = {}
	local ok, fields = pcall(BaseFields.Collect, map)
	if ok then
		for _, panel in fields.Panels do
			local part = panel.Part
			if part ~= nil and hidden[part] == nil then
				hidden[part] = part.LocalTransparencyModifier
				part.LocalTransparencyModifier = 1
			end
		end
	else
		noteError(self, "BaseFields.Collect", fields)
	end
	self._panels = hidden
end

local function showPanels(self: MatchEndShow)
	local hidden = self._panels
	self._panels = nil
	if hidden == nil then
		return
	end
	for part, before in hidden do
		if part.Parent ~= nil then
			part.LocalTransparencyModifier = before
		end
	end
end

-- The largest share of the push-in's start offsets (1, 0.7, 0.4, else 0) whose path keeps the stage in view with
-- room around the camera.
local function startScale(self: MatchEndShow, map: Instance, spot: CFrame, fov: number, stage: Vector3): number
	local camera = TOP3.Camera
	local push = numberOf(camera, "PushTime", 1.6)
	for _, scale in { 1, 0.7, 0.4 } do
		local clear = true
		for _, share in { 0, 0.35, 0.7 } do
			local pose = Top3Stage.cameraAt(spot, camera, share * push, { StartScale = scale, Fov = fov })
			if freeFraction(self, map, stage, pose.Position) < 1 then
				clear = false
				break
			end
		end
		if clear then
			return scale
		end
	end
	return 0
end

local function top3Shot(self: MatchEndShow, cards: { Vector2 }, viewport: Vector2, origin: Vector2, spotName: string?): Top3Shot?
	local map = mapOf(self)
	local first = self._lineup[1]
	if map == nil or first == nil or type(TOP3) ~= "table" then
		return nil
	end
	local camera = TOP3.Camera
	local count = math.min(#self._lineup, top3Count())
	local fov = numberOf(camera, "Fov", 50)
	local named = if type(spotName) == "string" and spotName ~= "" then findSpot(map, spotName) else nil
	if named ~= nil then
		fov = named.Fov or fov
	end
	local points: { Vector2 } = {}
	for rank = 1, count do
		local point = cards[rank]
		if typeof(point) ~= "Vector2" then
			points = {}
			break
		end
		points[rank] = point
	end
	if #points < count then
		-- the screen gave too few points: where the formation shows from the end camera (viewport pixels)
		local side = if type(camera) == "table" then camera.Side else nil
		points = Top3Stage.designCards(Top3Stage.formation(TOP3.Formation, count, TOP3.SecondSide, side), camera, viewport, fov)
		origin = Vector2.zero
		for rank = count + 1, #points do
			points[rank] = nil
		end
		if #points < count then
			return nil
		end
	end
	local spot: CFrame
	local heading: number? = nil
	local source: string
	if named ~= nil then
		spot = named.CFrame
		source = "Spot"
	else
		-- rank 1's team pad, facing the map centre; the first heading whose end camera sees the stage and every player
		local top, facing = padSpot(map, first.TeamId)
		if top == nil or facing == nil then
			return nil
		end
		local feet = snapFloor(self, map, top)
		local chest = feet + UP * MatchEndShow.ChestHeight
		local best: CFrame? = nil
		local bestScore = -math.huge
		for _, degrees in MatchEndShow.Headings do
			local candidate = CFrame.lookAt(feet, feet + rotateY(facing, degrees))
			local final = Top3Stage.endCamera(candidate, camera)
			local score = 0
			if freeFraction(self, map, chest, final.Position) < 1 then
				score -= 100
			end
			local placed = Lineup.place({
				Camera = final,
				Fov = fov,
				Viewport = viewport,
				Origin = origin,
				Points = points,
				FloorY = feet.Y,
			})
			for rank = 1, count do
				local _, good = standing(self, map, final, fov, viewport, points[rank] + origin, placed[rank])
				score += if good then 1 else -1
			end
			if score > bestScore then
				best, bestScore, heading = candidate, score, degrees
			end
			if score >= count then
				break
			end
		end
		spot = best :: CFrame
		source = "Pad"
	end
	local final = Top3Stage.endCamera(spot, camera)
	local placed = Lineup.place({
		Camera = final,
		Fov = fov,
		Viewport = viewport,
		Origin = origin,
		Points = points,
		FloorY = spot.Position.Y,
	})
	-- onto the real floor along each card's own ray (the feet still project onto the card)
	for rank = 1, count do
		local at = placed[rank]
		local feet = standing(self, map, final, fov, viewport, points[rank] + origin, at)
		if at ~= nil and feet ~= nil then
			placed[rank] = CFrame.lookAt(feet, feet + (at :: CFrame).LookVector)
		end
	end
	local sum = Vector3.zero
	local found = 0
	for rank = 1, count do
		local at = placed[rank]
		if at ~= nil then
			sum += (at :: CFrame).Position
			found += 1
		end
	end
	if found == 0 then
		return nil
	end
	local pivot = sum / found + UP * MatchEndShow.ChestHeight
	local scale = startScale(self, map, spot, fov, pivot)
	if scale < 1 then
		source ..= "+Closer"
	end
	local clipDelay = opt(TOP3, "ClipDelay")
	local times: { Top3Stage.Times } = {}
	local clips: { { string } } = {}
	for rank = 1, count do
		times[rank] = Top3Stage.times(TOP3, rank, clipDelay)
		clips[rank] = clipsOf(rank)
	end
	local low = lowQuality(self)
	local ink: { [number]: Top3Stage.Ink } = {}
	local effects = effectsOf(self)
	if effects ~= nil then
		inkSerial += 1
		local tuning = inkTuning()
		local height = numberOf(TOP3, "FallHeight", 34)
		for rank = 1, count do
			local at = placed[rank]
			if at ~= nil then
				ink[rank] = Top3Stage.landingInk(effects, {
					Key = "top3:" .. inkSerial .. ":" .. rank,
					Floor = (at :: CFrame).Position,
					Color = self._lineup[rank].Color,
					Times = times[rank],
					Height = height,
					Scale = if rank == 1 then opt(TOP3, "BigLanding") else 1,
					Low = low,
					Tuning = tuning,
				})
			end
		end
	end
	local viewportCards: { Vector2 } = {}
	for rank, point in points do
		viewportCards[rank] = point + origin
	end
	return {
		Spot = spot,
		SpotName = if named ~= nil then spotName else nil,
		Heading = heading,
		Final = final,
		Fov = fov,
		StartScale = scale,
		Pivot = pivot,
		Viewport = viewport,
		Origin = origin,
		Cards = viewportCards,
		Feet = placed,
		Count = count,
		Times = times,
		Clips = clips,
		Ink = ink,
		KickAt = if placed[1] ~= nil then times[1].Land else nil,
		Low = low,
		Source = source,
	}
end

local function setState(self: MatchEndShow, puppet: Puppet, state: number)
	if puppet.State ~= state then
		puppet.State = state
		call(self, puppet, "SetState", state)
	end
end

local function endInspect(self: MatchEndShow, puppet: Puppet)
	if puppet.Inspecting then
		puppet.Inspecting = false
		call(self, puppet, "PlayAction", "InspectEnd", { Snap = false })
		call(self, puppet, "SetWeaponOffset", nil)
	end
end

-- A rank clip `elapsed` s in: an emote kind (SetEmote; "None" = gun-ready) or "Inspect" (the gun inspect, re-sent
-- every frame on the part clock; a display puppet's gun turn goes through SetWeaponOffset, about the gun's middle).
local function playClip(self: MatchEndShow, puppet: Puppet, clip: string, elapsed: number)
	if clip == "Inspect" then
		setEmote(self, puppet, "None")
		puppet.Inspecting = true
		call(self, puppet, "PlayAction", "Inspect", { Elapsed = elapsed })
		call(self, puppet, "SetWeaponOffset", InspectMotion.sample(elapsed, puppet.WeaponId).Gun)
		return
	end
	endInspect(self, puppet)
	setEmote(self, puppet, clip)
end

-- One frame of the Top 3 at part time l (pure in l but for the animator's own emote clocks). `withInk` false: the
-- landing ink waits for the first real Step (a late start skips the moments already past).
local function stepTop3(self: MatchEndShow, l: number, reduced: boolean, withInk: boolean)
	local shot = self._top3
	if shot == nil then
		return
	end
	local cframe, fov = Top3Stage.cameraAt(shot.Spot, TOP3.Camera, l, {
		Reduced = reduced,
		Fov = shot.Fov,
		StartScale = shot.StartScale,
		KickAt = if shot.Low then nil else shot.KickAt,
	})
	writePose(self, cframe, fov, shot.Pivot)
	local height = numberOf(TOP3, "FallHeight", 34)
	local overlap = opt(TOP3, "ClipOverlap")
	for rank = 1, shot.Count do
		local puppet = self._lineup[rank]
		local feet = shot.Feet[rank]
		if puppet == nil or feet == nil then
			continue
		end
		local times = shot.Times[rank]
		local phase, above = Top3Stage.fall(l, times, height, reduced)
		if phase == "Hidden" then
			if puppet.Phase ~= "Hidden" then
				puppet.Phase = "Hidden"
				puppet.Height = 0
				puppet.Feet = nil
				endInspect(self, puppet)
				call(self, puppet, "SetCFrame", puppet.Park)
				setState(self, puppet, ID.KidGround)
				setEmote(self, puppet, "None")
			end
		elseif phase == "Falling" then
			puppet.Phase = "Falling"
			puppet.Height = above
			puppet.Feet = feet
			endInspect(self, puppet)
			setEmote(self, puppet, "None")
			setState(self, puppet, ID.KidAir)
			call(self, puppet, "SetCFrame", feet + UP * above)
		else
			puppet.Phase = "Landed"
			puppet.Height = 0
			puppet.Feet = feet
			setState(self, puppet, ID.KidGround)
			local clip, elapsed, holdFrom = Top3Stage.clipAt(shot.Clips[rank], times.Clip, l, CLIP_LENGTHS, overlap)
			playClip(self, puppet, clip, elapsed)
			local yaw = 0
			if holdFrom ~= nil and not reduced then
				yaw = Top3Stage.sway(l, rank, holdFrom, opt(TOP3, "Sway"), opt(TOP3, "SwayHz"), opt(TOP3, "SwayIn"))
			end
			call(self, puppet, "SetCFrame", if yaw ~= 0 then feet * CFrame.Angles(0, yaw, 0) else feet)
		end
		local ink = shot.Ink[rank]
		if withInk and ink ~= nil then
			ink.Step(l, reduced)
		end
	end
end

-- (2026-11-12, audit client_ui_hud#7) A line-up whose stage cannot be solved plays its screens over the live world: an
-- MVP shot before it is undone as enterJudge does (its puppet parked, the live puppets back, the camera to Overview
-- while the show still holds it as Scripted; Leave gives it back). Nothing changes when no part took the camera.
local function leaveMvpShot(self: MatchEndShow)
	local mvp = self._mvp
	if mvp ~= nil and mvp.Feet ~= nil then
		park(self, mvp)
	end
	setLiveHidden(self, false)
	local mode = cameraMode(self)
	if self._camera.Owned == "Scripted" and (mode == nil or mode == "Scripted") then
		takeCamera(self, "Overview")
	end
end
local function enterTop3(self: MatchEndShow, args: EnterArgs)
	for _, puppet in self._lineup do
		build(self, puppet)
	end
	local mvp = self._mvp
	if mvp ~= nil and table.find(self._lineup, mvp) == nil then
		destroyPuppet(self, mvp)
		self._mvp = nil
	end
	lightOff(self)
	local viewport = viewportOf(self, args.Viewport)
	local origin = guiOrigin(self)
	self._origin = origin
	local map = mapOf(self)
	if map ~= nil then
		hidePanels(self, map) -- before the stage is solved: its clearance checks look through them
	end
	local ok, shot = pcall(top3Shot, self, args.CardPoints or {}, viewport, origin, args.Spot)
	if not ok then
		noteError(self, "Top 3 stage", shot)
		shot = nil
	end
	self._top3 = shot
	if shot == nil then
		showPanels(self) -- no stage: the screens play over the live world
		leaveMvpShot(self) -- (2026-11-12, audit client_ui_hud#7) the MVP shot's camera and hidden world given back
		return
	end
	self._origin = shot.Origin
	takeCamera(self, "Scripted")
	setLiveHidden(self, true)
	for rank, puppet in self._lineup do
		if rank > shot.Count or shot.Feet[rank] == nil then
			park(self, puppet)
		end
	end
	stepTop3(self, 0, false, false)
end

------------------------------------------------------------------------------------------------
-- Public API
------------------------------------------------------------------------------------------------

function MatchEndShow.SetMap(self: MatchEndShow, map: Instance?)
	self._map = map
	self._mapGiven = map ~= nil
	if map == nil then
		mapOf(self)
	end
end

function MatchEndShow.PrepareMvp(self: MatchEndShow, entry: Entry, color: Color3)
	assert(type(entry) == "table" and type(entry.CombatantId) == "number", "MatchEndShow:PrepareMvp: entry.CombatantId must be a number")
	local old = self._mvp
	if old ~= nil and table.find(self._lineup, old) == nil then
		destroyPuppet(self, old)
	end
	local puppet = newPuppet(self, entry, color)
	self._mvp = puppet
	table.insert(self._queue, 1, puppet)
end

function MatchEndShow.PrepareLineup(self: MatchEndShow, entries: { Entry }, colors: { [number]: Color3 }, options: PrepareOptions?)
	assert(type(entries) == "table", "MatchEndShow:PrepareLineup: entries must be an array")
	for _, puppet in self._lineup do
		if puppet ~= self._mvp then
			destroyPuppet(self, puppet)
		end
	end
	table.clear(self._lineup)
	local limit = math.min(#entries, MatchEndConfig.TopCount or 5)
	-- (Top 3) the top 3's puppets only
	self._style = if options ~= nil and options.Style == "Top3" then "Top3" else nil
	if self._style == "Top3" then
		limit = math.min(#entries, top3Count())
	end
	local mvp = self._mvp
	for rank = 1, limit do
		local entry = entries[rank]
		local color = if type(colors) == "table" and type(entry.TeamId) == "number" then colors[entry.TeamId] else nil
		if rank == 1 and mvp ~= nil and mvp.CombatantId == entry.CombatantId and mvp.WeaponId == entry.WeaponId and mvp.Skin == entry.Skin then
			self._lineup[rank] = mvp -- the MVP's puppet stands as rank 1 too
		else
			local puppet = newPuppet(self, entry, color)
			self._lineup[rank] = puppet
			table.insert(self._queue, puppet)
		end
	end
	ensureProbe(self)
end

function MatchEndShow.IsReady(self: MatchEndShow, kind: Kind): boolean
	if kind == "Mvp" then
		return self._mvp ~= nil and (self._mvp :: Puppet).Built
	elseif kind == "Lineup" then
		if #self._lineup == 0 then
			return false
		end
		for _, puppet in self._lineup do
			if not puppet.Built then
				return false
			end
		end
		return true
	end
	return true
end

local function enterMvp(self: MatchEndShow, args: EnterArgs?)
	local puppet = self._mvp
	if puppet == nil then
		return
	end
	build(self, puppet)
	local viewport = viewportOf(self, if args ~= nil then args.Viewport else nil)
	local ok, shot = pcall(mvpShot, self, puppet, viewport)
	if not ok then
		noteError(self, "MVP stage", shot)
		shot = nil
	end
	self._mvpShot = shot
	if shot == nil then
		return -- no stage: the screens play over the live world
	end
	takeCamera(self, "Scripted")
	setLiveHidden(self, true)
	puppet.Feet = shot.Feet
	call(self, puppet, "SetCFrame", shot.Feet)
	puppet.Emote = nil
	setEmote(self, puppet, "Victory")
	lightOn(self, (shot.Final.Position - shot.Chest).Magnitude * (STAGE.PushFrom or 1))
	stepMvp(self, 0, false)
end

local function enterJudge(self: MatchEndShow)
	local mvp = self._mvp
	if mvp ~= nil then
		park(self, mvp)
	end
	for _, puppet in self._lineup do
		if puppet.Feet ~= nil then
			park(self, puppet)
		end
	end
	lightOff(self)
	setLiveHidden(self, false)
	takeCamera(self, "Overview") -- the live world behind the bars (a crane up from wherever the camera was)
end

local function enterLineup(self: MatchEndShow, args: EnterArgs?)
	for _, puppet in self._lineup do
		build(self, puppet)
	end
	local mvp = self._mvp
	if mvp ~= nil and table.find(self._lineup, mvp) == nil then
		destroyPuppet(self, mvp)
		self._mvp = nil
	end
	lightOff(self)
	local viewport = viewportOf(self, if args ~= nil then args.Viewport else nil)
	local cards = if args ~= nil and args.CardPoints ~= nil then args.CardPoints else nil
	local origin = guiOrigin(self)
	if cards == nil or #cards == 0 then
		cards = Lineup.defaultCards(viewport)
		origin = Vector2.zero
	end
	self._origin = origin
	local ok, shot = pcall(lineupShot, self, cards :: { Vector2 }, viewport, origin)
	if not ok then
		noteError(self, "Line-up stage", shot)
		shot = nil
	end
	self._lineupShot = shot
	if shot == nil then
		leaveMvpShot(self) -- (2026-11-12, audit client_ui_hud#7) no stage: the MVP shot's camera and world given back
		return
	end
	takeCamera(self, "Scripted")
	setLiveHidden(self, true)
	for rank, puppet in self._lineup do
		local feet = shot.Feet[rank]
		puppet.Feet = feet
		if feet ~= nil then
			call(self, puppet, "SetCFrame", feet)
			puppet.Emote = nil
			setEmote(self, puppet, if rank == 1 then "Victory" else "None")
		else
			park(self, puppet)
		end
	end
	stepLineup(self, 0, false)
end

function MatchEndShow.Enter(self: MatchEndShow, kind: Kind, args: EnterArgs?)
	if kind ~= "Mvp" and kind ~= "Judge" and kind ~= "Lineup" then
		error("MatchEndShow:Enter: unknown part " .. tostring(kind), 2)
	end
	if self._stage == kind then
		return
	end
	self._stage = kind
	if kind ~= "Lineup" then
		showPanels(self) -- (Top 3) the panels come back with any other part
	end
	if kind == "Mvp" then
		enterMvp(self, args)
	elseif kind == "Judge" then
		enterJudge(self)
	elseif args ~= nil and args.Style == "Top3" then
		enterTop3(self, args) -- (Top 3 build)
	else
		enterLineup(self, args)
	end
end

function MatchEndShow.Step(self: MatchEndShow, kind: Kind, t: number, _dt: number, reduced: boolean)
	-- one waiting puppet per frame, never during the MVP shot's reveal and push
	local waiting = self._queue[1]
	if waiting ~= nil then
		local quietUntil = (STAGE.PushTime or 1) + MatchEndShow.QuietAfterPush
		local quiet = kind == "Mvp" and self._stage == "Mvp" and t >= 0 and t < quietUntil
		if not quiet then
			build(self, waiting)
		end
	end
	if self._stage ~= kind then
		return
	end
	if kind == "Mvp" then
		stepMvp(self, t, reduced == true)
	elseif kind == "Lineup" then
		if self._top3 ~= nil then
			stepTop3(self, t, reduced == true, true) -- (Top 3 build)
		else
			stepLineup(self, t, reduced == true)
		end
	end
end

--[[
	(Top 3 build) Per rank, the GUI pixel of that player's feet for the camera the last Step wrote (the stand point, plus
	the height while falling); nil while it is parked before its fall, or behind the camera. Empty outside the Top 3.
]]
function MatchEndShow.FeetPoints(self: MatchEndShow): { Vector2? }
	local points: { Vector2? } = {}
	local shot = self._top3
	local pose = self._pose
	if shot == nil or pose == nil or self._stage ~= "Lineup" then
		return points
	end
	for rank = 1, shot.Count do
		local puppet = self._lineup[rank]
		local feet = shot.Feet[rank]
		if puppet ~= nil and feet ~= nil and (puppet.Phase == "Falling" or puppet.Phase == "Landed") then
			local point, depth = Lineup.project(pose.CFrame, pose.Fov, shot.Viewport, (feet :: CFrame).Position + UP * puppet.Height)
			if depth > 0 then
				points[rank] = point - shot.Origin
			end
		end
	end
	return points
end

function MatchEndShow.Leave(self: MatchEndShow)
	self._stage = nil
	unbind(self)
	-- (Top 3) a flight trail still in the air fades out where it is; the base forcefield panels come back
	local top3 = self._top3
	self._top3 = nil
	self._style = nil
	if top3 ~= nil then
		for _, ink in top3.Ink do
			ink.Stop()
		end
	end
	showPanels(self)
	local destroyed: { [Puppet]: boolean } = {}
	for _, puppet in self._lineup do
		if not destroyed[puppet] then
			destroyed[puppet] = true
			destroyPuppet(self, puppet)
		end
	end
	local mvp = self._mvp
	if mvp ~= nil and not destroyed[mvp] then
		destroyPuppet(self, mvp)
	end
	table.clear(self._lineup)
	table.clear(self._queue)
	self._mvp = nil
	self._mvpShot = nil
	self._lineupShot = nil
	if self._liveHidden then
		setLiveHidden(self, false)
	end
	lightOff(self)
	giveBackCamera(self)
	local probe = self._probe
	self._probe = nil
	if probe ~= nil then
		probe:Destroy()
	end
end

function MatchEndShow.Inspect(self: MatchEndShow): { [string]: any }
	local map = self._map
	local function describe(puppet: Puppet?): { [string]: any }?
		if puppet == nil then
			return nil
		end
		local feet = puppet.Feet
		return {
			CombatantId = puppet.CombatantId,
			TeamId = puppet.TeamId,
			Built = puppet.Built,
			Shown = puppet.Handle ~= nil,
			Feet = if feet ~= nil then feet.Position else nil,
			Facing = if feet ~= nil then feet.LookVector else nil,
			Emote = puppet.Emote,
		}
	end
	local lineup = {}
	for rank, puppet in self._lineup do
		lineup[rank] = describe(puppet)
	end
	local markers = {}
	for _, name in { "MvpSpot", "MvpCamera", "LineupSpot", "LineupCamera" } do
		markers[name] = markerCFrame(map, name) ~= nil
	end
	local pose = self._pose
	local mvpShot = self._mvpShot
	local lineupShot = self._lineupShot
	-- (Top 3 build) the Top 3's stage
	local top3 = self._top3
	local top3Info: { [string]: any }? = nil
	if top3 ~= nil then
		local stand: { Vector3? } = {}
		local phases: { string? } = {}
		local lands: { number } = {}
		for rank = 1, top3.Count do
			local feet = top3.Feet[rank]
			stand[rank] = if feet ~= nil then feet.Position else nil
			local puppet = self._lineup[rank]
			phases[rank] = if puppet ~= nil then puppet.Phase else nil
			lands[rank] = top3.Times[rank].Land
		end
		local panels = 0
		for _ in self._panels or {} do
			panels += 1
		end
		top3Info = {
			Source = top3.Source,
			Spot = top3.SpotName,
			SpotCFrame = top3.Spot,
			Heading = top3.Heading,
			Count = top3.Count,
			Stand = stand,
			Phases = phases,
			Lands = lands,
			EndCamera = top3.Final,
			EndFov = top3.Fov,
			StartScale = top3.StartScale,
			Cards = top3.Cards,
			Ink = next(top3.Ink) ~= nil,
			Panels = panels, -- base forcefield panels hidden on this client
		}
	end
	return {
		Stage = self._stage,
		Map = if map ~= nil then map:GetFullName() else nil,
		Markers = markers,
		Mvp = describe(self._mvp),
		MvpSource = if mvpShot ~= nil then mvpShot.Source else nil,
		Lineup = lineup,
		LineupSource = if lineupShot ~= nil then lineupShot.Source else nil,
		Cards = if lineupShot ~= nil then lineupShot.Cards else nil,
		Waiting = #self._queue,
		LiveHidden = self._liveHidden,
		CameraWas = self._camera.Mode,
		CameraOwned = self._camera.Owned,
		Pose = if pose ~= nil then pose.CFrame else nil,
		Fov = if pose ~= nil then pose.Fov else nil,
		DepthOfField = self._light.Focus ~= nil,
		GuiOrigin = self._origin,
		Bound = self._bound,
		Errors = table.clone(self._errors),
		Style = self._style, -- (Top 3 build)
		Top3 = top3Info,
	}
end

-- Exposed for specs and previews.
MatchEndShow.mvpPose = mvpPose
MatchEndShow.lineupPose = lineupPose

-- (2026-11-14, audit client_ui_hud#10; DECISIONS_OVERNIGHT Round 8) MatchHud's teardown: the stage comes down as Leave takes it
-- down (the puppets, the lights and post effects, the camera given back, the probe gui) and nothing of the show
-- outlives the HUD
function MatchEndShow.Destroy(self: MatchEndShow)
	if self._destroyed then
		return
	end
	self._destroyed = true
	local ok, problem = pcall(MatchEndShow.Leave, self)
	if not ok then
		noteError(self, "Destroy", problem)
	end
	table.clear(self._queue)
	self._map = nil
	self._screens = nil
end

return MatchEndShow
