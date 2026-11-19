--!strict
--[[
	MinimapView — the corner minimap content mounted into the HUD slot with
	UIController:MountMinimap (INKWAVE 53b9aa3 src/game/minimap.js, src/ui/hud.js:1137-1158;
	Reference/INKWAVE_Systems.md §8.1): the shared turf raster (own base at the bottom, aspect kept),
	spawn pad discs, Super Jump landing marks, teammates, enemies that are not swimming (INKWAVE draws
	them), and the local player as an arrow turned to its facing. Splatted combatants are not drawn.
	(2026-10-06, user request) A root with the attribute Fill = true (the match HUD's map card) shows the whole
	map stretched over its slot instead of letterboxed at the map's aspect (Tidewater: 0.57 in a 0.62 screen).

	(2026-10-19, Trythis HUD; reference/gameplay_hud_trythis/PLAN.md §4 P2-P6, D9-D11, build/minimap/CHANGES.md)
	ROUND MODE, while the card the root is mounted under (the nearest ancestor with a MapStyle attribute: the HUD's
	Screen.Minimap) says MapStyle = "Round"; its MapClip is a circular CanvasGroup (the HUD ScreenGui must be
	ZIndexBehavior Sibling, or CanvasGroups draw like Frames and nothing is clipped). Without MapStyle the card mode
	above runs exactly as before.
	  * Player-centred, heading-up (D9 A): the circle shows RadiusStuds around you (the card's MapRadius attribute, else
	    36 % of the map's shorter side within 56..100 studs: TidewaterPlaza 72, TestingMap 98), panned so you sit in the
	    middle and turned so the camera's facing points up (eased, tau 0.12 s). Your arrow (Figma Player: a white dart
	    17.3 x 19.2 with a #0A0712 2 px outline) and the white 16 % view cone (61.4 x 42.2) stay fixed in the middle.
	  * The paint layer (TurfRaster's view, up to 3000 run Frames) sits in a nested CanvasGroup (World) that a Heading
	    frame turns about the middle (in TurnStep steps) and a Position pans. Edit bench (CHANGES.md): with the runs in
	    that nested group a marker move costs ~0.3 ms of render CPU per frame and a pan ~0.1 ms (its texture is reused),
	    a turn up to ~1 ms; with the runs in a plain Frame every change inside the MapClip redraws all 3000 (~1.2-2.2 ms).
	    Pads ride the World, Super Jump marks a plain layer beside it (they pulse every frame); all are round, so turning
	    them is invisible.
	  * Markers stay upright: teammates = 11.5 px dots in their ink with a white 2 px outline (off the circle they ride
	    the rim at 70 %); enemies = 13.4 px diamonds in their ink with a #0A0712 1.5 px outline, hidden beyond the rim
	    (swimming ones are not sent, as today); CTF flags (D11) in their team's ink, on the rim with a chevron when off
	    the circle.
	  * Motion, frame-stepped by the view's own RenderStepped while it is on screen (Update stays at MapController's
	    20 Hz): markers and you glide between updates; P3 a teammate that disappears (splatted) leaves an X (pop
	    1.4 -> 1 in 0.2 s, fades after 1.2 s over 0.8 s), one that comes back pops in (0 -> 1.25 -> 1) with a ring in
	    their ink (0.6 s); P4 an enemy that appears (surfaced) pings in (0 -> 1.3 -> 1 in 0.25 s + a ring), one that
	    disappears (dived) fades over 0.4 s; P6 a flag beats every 1.2 s (x1.12); taken: two ripples 0.18 s apart, a
	    x1.35 bump and the taker's ink. An update after FreshGap s without one only places markers (no events).
	  * The card's MapTurn = false: north-up (D9 B), you still in the middle; the arrow and the cone turn instead.
	  Identity across updates comes from Dot.Id (MapController sends the combatant id; without it nothing animates).
	  Flags: MinimapFrame.Flags, else the active map's ObjectiveRuntime flag models (ObjectiveService's FlagVisual: the
	  Pole is where the flag is) with InputController.FlagCarry's ObjectiveUpdated state (Status / CarrierId).
	Owner: Chat 13 (private helper of MapController); round mode: Trythis minimap session (2026-10-19).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local JumpMarkers = require(script.Parent.JumpMarkers)
local MapProjection = require(script.Parent.MapProjection)

type Projection = MapProjection.Projection
type Mark = JumpMarkers.Mark

local INK = Color3.fromRGB(24, 20, 34)
local WHITE = Color3.new(1, 1, 1)
local MAX_DOTS = 12 -- (audit 2026-11-12, client_gameplay#31) card mode: the dots made up front (more on demand)
local MAX_MARKS = 6
local PAD_DISC_FACTOR = 0.62

-- (2026-10-19) round mode: every size is in the Figma map frame's px (the round MapClip is DESIGN px across)
local DESIGN = 224.6
local OUTLINE = Color3.fromHex("0A0712")
local OBJECTIVE_FOLDER = "ObjectiveRuntime" -- ObjectiveService's folder under the active map (its RUNTIME_FOLDER)
local ROUND = table.freeze({
	Design = DESIGN,
	ZoomShare = 0.36, -- view radius = this share of the map's shorter side ...
	MinRadius = 56, -- ... within these studs
	MaxRadius = 100,
	HeadingTau = 0.12, -- s: the heading eases toward the camera's facing
	TurnStep = 0.25, -- degrees: the map turns in steps this fine (0.5 px at the rim), so an easing tail stops redrawing
	GlideTau = 0.06, -- s: markers and you ease between the 20 Hz updates
	SnapStuds = 40, -- a jump farther than this (respawn, landing) snaps instead of gliding
	FreshGap = 0.75, -- s without an update: the next one only places markers
	MateRim = 99 / DESIGN, -- radius (circle widths) where an off-circle teammate rides the rim (Figma preview 99 of 112.3)
	FlagRim = 96 / DESIGN,
	FoeCut = 104 / DESIGN, -- enemies farther out are not drawn
	RimAlpha = 0.7,
	SplatPop = 0.2, -- the X: 1.4 -> 1 over this, held to SplatHold, faded over SplatFade
	SplatFrom = 1.4,
	SplatHold = 1.2,
	SplatFade = 0.8,
	RespawnPop = 0.35, -- a teammate back: 0 -> RespawnPeak -> 1 over this, a ring over RespawnRing
	RespawnPeak = 1.25,
	RespawnRing = 0.6,
	SurfacePop = 0.25, -- an enemy surfacing: 0 -> SurfacePeak -> 1, a ring over SurfaceRing
	SurfacePeak = 1.3,
	SurfaceRing = 0.6,
	DiveFade = 0.4, -- an enemy diving fades over this
	FlagBeat = 1.2, -- s between a flag's beats
	FlagBeatScale = 0.12,
	FlagBump = 1.35, -- taken: a bump to this over FlagBumpTime and two ripples FlagRippleGap apart
	FlagBumpTime = 0.3,
	FlagRipple = 0.6,
	FlagRippleGap = 0.18,
	FlagRimInset = 11, -- px: an off-circle flag sits this far inside its chevron, at x0.8
})

export type Dot = {
	Position: Vector3,
	Color: Color3,
	Ally: boolean,
	Id: number?, -- (2026-10-19) the combatant id: the round map follows each marker across updates
}

export type PadInfo = { Position: Vector3, Color: Color3 }

-- (2026-10-19) a Capture the Flag flag on the round map
export type FlagInfo = {
	Id: string,
	TeamId: number,
	Position: Vector3,
	Status: string, -- "Home" | "Carried" | "Dropped"
	Color: Color3, -- the ink to draw: its team's, the taker's while it is carried
}

export type MinimapFrame = {
	Projection: Projection,
	SelfWorld: Vector3?,
	SelfFacing: Vector3?,
	TeamColor: Color3,
	Dots: { Dot },
	Pads: { PadInfo },
	Marks: { Mark },
	ServerNow: number,
	-- (2026-10-19, round mode; all optional)
	Flags: { FlagInfo }?, -- nil: the view reads the active map's flags itself
	CameraLook: Vector3?, -- nil: Workspace.CurrentCamera's look (specs and benches pass one)
	Now: number?, -- the view's clock for this update (os.clock() when nil)
}

export type MinimapView = {
	Root: Frame,
	SetRaster: (self: MinimapView, content: GuiObject?) -> (),
	Update: (self: MinimapView, frame: MinimapFrame) -> (),
	Step: (self: MinimapView, now: number?) -> (), -- (2026-10-19) round mode's frame step (live: its own RenderStepped)
	Inspect: (self: MinimapView) -> { [string]: any }, -- (2026-10-19)
	Destroy: (self: MinimapView) -> (),
}

local MinimapView = {}
MinimapView.Round = ROUND

local function new(className: string, props: { [string]: any }): any
	local instance = Instance.new(className)
	local parent = props.Parent
	for key, value in props do
		if key ~= "Parent" then
			(instance :: any)[key] = value
		end
	end
	if parent ~= nil then
		instance.Parent = parent
	end
	return instance
end

local function round(parent: Instance)
	new("UICorner", { CornerRadius = UDim.new(1, 0), Parent = parent })
end

------------------------------------------------------------------------------------------------------------------------
-- (2026-10-19) Round mode: pure helpers (specs)
------------------------------------------------------------------------------------------------------------------------

local function outQuart(u: number): number
	return 1 - (1 - u) ^ 4
end

local function outCubic(u: number): number
	return 1 - (1 - u) ^ 3
end

-- The view radius (studs) for a map of this size (studs).
function MinimapView.autoRadius(widthStuds: number, heightStuds: number): number
	return math.clamp(ROUND.ZoomShare * math.min(widthStuds, heightStuds), ROUND.MinRadius, ROUND.MaxRadius)
end

-- Degrees folded into (-180, 180].
function MinimapView.wrap(degrees: number): number
	local d = degrees % 360
	if d > 180 then
		d -= 360
	end
	return d
end

-- (x, y) turned clockwise on screen (y down) by `degrees`, the way GuiObject.Rotation turns.
function MinimapView.rotate(x: number, y: number, degrees: number): (number, number)
	local r = math.rad(degrees)
	local c, s = math.cos(r), math.sin(r)
	return x * c - y * s, x * s + y * c
end

-- A point (circle widths from the centre) held inside `radius`: the point, whether it was outside, its bearing
-- (degrees, clockwise from +x on screen).
function MinimapView.rim(x: number, y: number, radius: number): (number, number, boolean, number)
	local d = math.sqrt(x * x + y * y)
	local bearing = math.deg(math.atan2(y, x))
	if d <= radius then
		return x, y, false, bearing
	end
	return x / d * radius, y / d * radius, true, bearing
end

-- from -> peak -> 1 over dur (the Trythis preview's pop: up in 55 %, settle in 45 %).
function MinimapView.pop(t: number, dur: number, from: number, peak: number): number
	if t <= 0 then
		return from
	end
	local u = t / dur
	if u >= 1 then
		return 1
	end
	if u < 0.55 then
		return from + (peak - from) * outQuart(u / 0.55)
	end
	return peak + (1 - peak) * outCubic((u - 0.55) / 0.45)
end

-- 1 -> peak -> 1 over dur (a bump: up in 30 %).
function MinimapView.bump(t: number, dur: number, peak: number): number
	if t <= 0 or t >= dur then
		return 1
	end
	local u = t / dur
	if u < 0.3 then
		return 1 + (peak - 1) * outQuart(u / 0.3)
	end
	return peak + (1 - peak) * outCubic((u - 0.3) / 0.7)
end

-- Where a map point (u, v) lands in the circle (0..1 of its width; centre 0.5, 0.5): you at (su, sv) in the middle,
-- the map mapW x mapH circle widths, turned by `turn` degrees.
function MinimapView.toCircle(u: number, v: number, su: number, sv: number, mapW: number, mapH: number, turn: number): (number, number)
	local x, y = MinimapView.rotate((u - su) * mapW, (v - sv) * mapH, turn)
	return 0.5 + x, 0.5 + y
end

------------------------------------------------------------------------------------------------------------------------
-- (2026-10-19) Round mode: native shapes (no pictures)
------------------------------------------------------------------------------------------------------------------------

-- A UIGradient keeping the part of a w x h box (px) on `inside`'s side of the line a -> b; the edge is `soft` px wide.
-- UIGradient turns in the box's pixel space and spans the box's corners' projection onto its direction.
local function edgeGradient(w: number, h: number, a: Vector2, b: Vector2, inside: Vector2, soft: number): UIGradient
	local d = (b - a).Unit
	local n = Vector2.new(-d.Y, d.X)
	if (inside - a):Dot(n) < 0 then
		n = -n
	end
	local lo, hi = math.huge, -math.huge
	for _, corner in { Vector2.zero, Vector2.new(w, 0), Vector2.new(0, h), Vector2.new(w, h) } do
		local p = corner:Dot(n)
		lo, hi = math.min(lo, p), math.max(hi, p)
	end
	local t0 = (a:Dot(n) - lo) / (hi - lo)
	local e = soft / (hi - lo) / 2
	local t1, t2 = math.clamp(t0 - e, 0.001, 0.997), math.clamp(t0 + e, 0.002, 0.998)
	return new("UIGradient", {
		Rotation = math.deg(math.atan2(n.Y, n.X)),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(t1, 1),
			NumberSequenceKeypoint.new(t2, 0),
			NumberSequenceKeypoint.new(1, 0),
		}),
	})
end

-- A filled triangle (points in px of a `space` px square parent) whose third edge lies on its bounding box: a
-- CanvasGroup masked by one edge holding a Frame masked by the other. Returns the group and its fill.
local function triangle(parent: Instance, points: { Vector2 }, space: number, color: Color3, transparency: number, zIndex: number, soft: number): (CanvasGroup, Frame)
	local minX, minY = math.min(points[1].X, points[2].X, points[3].X), math.min(points[1].Y, points[2].Y, points[3].Y)
	local maxX, maxY = math.max(points[1].X, points[2].X, points[3].X), math.max(points[1].Y, points[2].Y, points[3].Y)
	local w, h = maxX - minX, maxY - minY
	local q: { Vector2 } = {}
	for i = 1, 3 do
		q[i] = points[i] - Vector2.new(minX, minY)
	end
	local centre = (q[1] + q[2] + q[3]) / 3
	local edges: { { Vector2 } } = {}
	for i = 1, 3 do
		local a, b = q[i], q[i % 3 + 1]
		local onSide = (math.abs(a.X - b.X) < 1e-3 and (math.abs(a.X) < 1e-3 or math.abs(a.X - w) < 1e-3))
			or (math.abs(a.Y - b.Y) < 1e-3 and (math.abs(a.Y) < 1e-3 or math.abs(a.Y - h) < 1e-3))
		if not onSide then
			table.insert(edges, { a, b })
		end
	end
	local group = new("CanvasGroup", {
		Name = "Tri",
		BackgroundTransparency = 1,
		Position = UDim2.fromScale(minX / space, minY / space),
		Size = UDim2.fromScale(w / space, h / space),
		ZIndex = zIndex,
		Parent = parent,
	}) :: CanvasGroup
	local fill = new("Frame", {
		Name = "Fill",
		BorderSizePixel = 0,
		BackgroundColor3 = color,
		BackgroundTransparency = transparency,
		Size = UDim2.fromScale(1, 1),
		ZIndex = zIndex,
		Parent = group,
	}) :: Frame
	if edges[1] ~= nil then
		edgeGradient(w, h, edges[1][1], edges[1][2], centre, soft).Parent = group
	end
	if edges[2] ~= nil then
		edgeGradient(w, h, edges[2][1], edges[2][2], centre, soft).Parent = fill
	end
	return group, fill
end

-- A closed polygon (clockwise on screen, y down) moved out (d > 0) or in (d < 0) by d px (mitred corners).
local function offsetPolygon(poly: { Vector2 }, d: number): { Vector2 }
	local count = #poly
	local out: { Vector2 } = {}
	for i = 1, count do
		local prev, cur, nxt = poly[(i - 2) % count + 1], poly[i], poly[i % count + 1]
		local e1, e2 = (cur - prev).Unit, (nxt - cur).Unit
		local n1, n2 = Vector2.new(e1.Y, -e1.X), Vector2.new(e2.Y, -e2.X)
		local p1, p2 = prev + n1 * d, cur + n2 * d
		local cross = e1.X * e2.Y - e1.Y * e2.X
		if math.abs(cross) < 1e-6 then
			out[i] = cur + n1 * d
		else
			local t = ((p2 - p1).X * e2.Y - (p2 - p1).Y * e2.X) / cross
			out[i] = p1 + e1 * t
		end
	end
	return out
end

-- A triangle with a 2-layer outline: the outline colour moved out by `stroke / 2`, the fill moved in by it. Returns the
-- fill layer's Frame (to recolour).
local function outlinedTriangle(parent: Instance, points: { Vector2 }, space: number, fillColor: Color3, stroke: number, zIndex: number): Frame
	triangle(parent, offsetPolygon(points, stroke / 2), space, OUTLINE, 0, zIndex, 0.9)
	local _, fill = triangle(parent, offsetPolygon(points, -stroke / 2), space, fillColor, 0, zIndex + 1, 0.9)
	return fill
end

------------------------------------------------------------------------------------------------------------------------
-- (2026-10-19) Round mode: flag and team data read from the place (client)
------------------------------------------------------------------------------------------------------------------------

local function teamInk(teamId: number): Color3?
	local owners = ReplicatedStorage:FindFirstChild(Keys.Instances.PaintOwnersFolder)
	local value = if owners ~= nil then owners:FindFirstChild(tostring(teamId)) else nil
	if value ~= nil and value:IsA("Color3Value") then
		return value.Value
	end
	local teams = ReplicatedStorage:FindFirstChild(Keys.Instances.TeamsFolder)
	local team = if teams ~= nil then teams:FindFirstChild(tostring(teamId)) else nil
	local color = if team ~= nil then team:GetAttribute(Keys.TeamAttributes.Color) else nil
	return if typeof(color) == "Color3" then color else nil
end

local function combatantTeam(id: number): number?
	local folder = ReplicatedStorage:FindFirstChild(Keys.Instances.CombatantsFolder)
	local record = if folder ~= nil then folder:FindFirstChild(tostring(id)) else nil
	local team = if record ~= nil then record:GetAttribute(Keys.CombatantAttributes.TeamId) else nil
	return if type(team) == "number" then team else nil
end

-- InputController.FlagCarry's folded ObjectiveUpdated state ({ [objectiveId] = { Status, CarrierId } }), required lazily
-- (only once a flag exists) and never fatally.
local flagCarry: any = nil
local flagCarryTried = false
local function flagStates(): { [string]: any }
	if not flagCarryTried then
		flagCarryTried = true
		local input = script.Parent.Parent:FindFirstChild("InputController")
		local module = if input ~= nil then input:FindFirstChild("FlagCarry") else nil
		if module ~= nil and module:IsA("ModuleScript") then
			local ok, result = pcall(require, module :: ModuleScript)
			if ok then
				flagCarry = result
			end
		end
	end
	if flagCarry ~= nil and type(flagCarry.Inspect) == "function" then
		local ok, info = pcall(flagCarry.Inspect)
		if ok and type(info) == "table" and type(info.Flags) == "table" then
			return info.Flags
		end
	end
	return {}
end

-- The flags in an ObjectiveRuntime folder (ObjectiveService's FlagVisual models: TeamId attribute, Pole = where the flag
-- is, Base = its stand): `states` is FlagCarry's { [objectiveId] = { Status, CarrierId } }, `inkOf(teamId)` a team's ink,
-- `teamOf(combatantId)` a combatant's team. A carried flag is drawn in the taker's ink (the carrier's team, else the
-- other team: only enemies take a flag). Pure (specs pass a detached folder).
function MinimapView.flagsFrom(folder: Instance, states: { [string]: any }, inkOf: (number) -> Color3?, teamOf: (number) -> number?): { FlagInfo }
	local list: { FlagInfo } = {}
	for _, model in folder:GetChildren() do
		local teamId = model:GetAttribute("TeamId")
		local found = model:FindFirstChild("Pole")
		if not model:IsA("Model") or type(teamId) ~= "number" or found == nil or not found:IsA("BasePart") then
			continue
		end
		local pole = found :: BasePart
		local state = states[model.Name]
		local status: string? = if type(state) == "table" and type(state.Status) == "string" then state.Status else nil
		if status == nil then
			-- no ObjectiveUpdated state yet: away from its stand = carried
			local base = model:FindFirstChild("Base")
			local home = if base ~= nil and base:IsA("BasePart") then (base :: BasePart).Position else pole.Position
			status = if Vector2.new(pole.Position.X - home.X, pole.Position.Z - home.Z).Magnitude > 3 then "Carried" else "Home"
		end
		local color = inkOf(teamId) or WHITE
		if status == "Carried" then
			local carrier = if type(state) == "table" and type(state.CarrierId) == "number" then state.CarrierId else nil
			local takerTeam = (if carrier ~= nil then teamOf(carrier) else nil) or (if teamId == 1 then 2 elseif teamId == 2 then 1 else nil)
			color = (if takerTeam ~= nil then inkOf(takerTeam) else nil) or color
		end
		table.insert(list, { Id = model.Name, TeamId = teamId, Position = pole.Position, Status = status :: string, Color = color })
	end
	table.sort(list, function(a: FlagInfo, b: FlagInfo): boolean
		return a.Id < b.Id
	end)
	return list
end

-- The active map's flags (nil when the match has none).
local function liveFlags(): { FlagInfo }?
	local map = Workspace:FindFirstChild(Keys.Instances.ActiveMap)
	local folder = if map ~= nil then map:FindFirstChild(OBJECTIVE_FOLDER) else nil
	if folder == nil then
		return nil
	end
	return MinimapView.flagsFrom(folder, flagStates(), teamInk, combatantTeam)
end

------------------------------------------------------------------------------------------------------------------------
-- The view
------------------------------------------------------------------------------------------------------------------------

function MinimapView.new(): MinimapView
	local root = new("Frame", {
		Name = "InkMinimap",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
	}) :: Frame
	-- the fitted map rect (aspect of the raster), centred in the slot. Scale units only: the HUD slot
	-- sits under a UIScale, so offsets computed from AbsoluteSize would be scaled twice.
	local fit = new("Frame", {
		Name = "Fit",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Parent = root,
	}) :: Frame
	local aspectConstraint = new("UIAspectRatioConstraint", {
		AspectRatio = 1,
		AspectType = Enum.AspectType.FitWithinMaxSize,
		DominantAxis = Enum.DominantAxis.Width,
		Parent = fit,
	}) :: UIAspectRatioConstraint
	local rasterHolder = new("Frame", {
		Name = "Turf",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 2,
		Parent = fit,
	}) :: Frame
	local pads: { Frame } = {}
	for i = 1, 4 do
		local disc = new("Frame", {
			Name = "Pad" .. i,
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 0.4,
			Visible = false,
			ZIndex = 3,
			Parent = fit,
		}) :: Frame
		round(disc)
		table.insert(pads, disc)
	end
	local marks: { Frame } = {}
	for i = 1, MAX_MARKS do
		local ring = new("Frame", {
			Name = "Mark" .. i,
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Visible = false,
			ZIndex = 4,
			Parent = fit,
		}) :: Frame
		round(ring)
		new("UIStroke", { Thickness = 2, Color = WHITE, Parent = ring })
		table.insert(marks, ring)
	end
	local dots: { Frame } = {}
	local function addDot(): Frame
		local dot = new("Frame", {
			Name = "Dot" .. (#dots + 1),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(9, 9),
			Visible = false,
			ZIndex = 5,
			Parent = fit,
		}) :: Frame
		round(dot)
		new("UIStroke", { Thickness = 1.5, Color = WHITE, Parent = dot })
		table.insert(dots, dot)
		return dot
	end
	for _ = 1, MAX_DOTS do
		addDot()
	end
	local arrow = new("Frame", {
		Name = "You",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(20, 20),
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 7,
		Parent = fit,
	}) :: Frame
	for _, side in { -1, 1 } do
		local arm = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, side * 3.5, 0, 2),
			Size = UDim2.fromOffset(4, 15),
			Rotation = -side * 28, -- "/\": the arrow points up at Rotation 0
			BackgroundColor3 = WHITE,
			BorderSizePixel = 0,
			ZIndex = 8,
			Parent = arrow,
		})
		new("UICorner", { CornerRadius = UDim.new(0, 2), Parent = arm })
		new("UIStroke", { Thickness = 1.5, Color = INK, Parent = arm })
	end

	local rasterContent: GuiObject? = nil

	-- The card mode (unchanged since 2026-10-06).
	local function cardUpdate(frame: MinimapFrame)
		local projection = frame.Projection
		local aspect = projection.Width / projection.Height
		if math.abs(aspectConstraint.AspectRatio - aspect) > 1e-4 then
			aspectConstraint.AspectRatio = aspect
		end
		-- (2026-10-06) Fill: no letterbox, the map covers the whole slot
		local holder: Instance? = if root:GetAttribute("Fill") == true then nil else fit
		if aspectConstraint.Parent ~= holder then
			aspectConstraint.Parent = holder
		end
		-- sizes as fractions of the fitted map (studs across / down)
		local studsWide = projection.Width / projection.PixelsPerStud
		local studsTall = projection.Height / projection.PixelsPerStud
		local function circle(radius: number): UDim2
			return UDim2.fromScale(2 * radius / studsWide, 2 * radius / studsTall)
		end

		for i, disc in pads do
			local pad = frame.Pads[i]
			if pad == nil then
				disc.Visible = false
				continue
			end
			local u, v = MapProjection.worldToUv(projection, pad.Position)
			disc.Position = UDim2.fromScale(u, v)
			disc.Size = circle(PlayerConfig.SpawnBarrierRadius * PAD_DISC_FACTOR)
			disc.BackgroundColor3 = pad.Color
			disc.Visible = true
		end

		for i, ring in marks do
			local mark = frame.Marks[i]
			if mark == nil then
				ring.Visible = false
				continue
			end
			local u, v = MapProjection.worldToUv(projection, mark.Position)
			local pulse = 0.5 + 0.5 * math.sin((frame.ServerNow - mark.StartTime) * 10)
			ring.Position = UDim2.fromScale(u, v)
			ring.Size = circle(PlayerConfig.SuperJump.MarkerRadius * (0.8 + 0.4 * pulse))
			local stroke = ring:FindFirstChildOfClass("UIStroke")
			if stroke ~= nil then
				stroke.Color = mark.Color
			end
			ring.Visible = true
		end

		-- (audit 2026-11-12, client_gameplay#31) a dot for every ally and enemy (10 v 10 has 19; more frames on
		-- demand), allies first
		local used = 0
		for pass = 1, 2 do
			for _, dot in frame.Dots do
				if dot.Ally ~= (pass == 1) then
					continue
				end
				used += 1
				local dotFrame = dots[used] or addDot()
				local u, v = MapProjection.worldToUv(projection, dot.Position)
				dotFrame.Position = UDim2.fromScale(u, v)
				dotFrame.BackgroundColor3 = dot.Color
				local size = if dot.Ally then 9 else 8
				dotFrame.Size = UDim2.fromOffset(size, size)
				local stroke = dotFrame:FindFirstChildOfClass("UIStroke")
				if stroke ~= nil then
					stroke.Color = if dot.Ally then WHITE else INK
				end
				dotFrame.Visible = u >= 0 and u <= 1 and v >= 0 and v <= 1
			end
		end
		for i = used + 1, #dots do
			dots[i].Visible = false
		end

		local selfWorld = frame.SelfWorld
		arrow.Visible = selfWorld ~= nil
		if selfWorld ~= nil then
			local u, v = MapProjection.worldToUv(projection, selfWorld)
			arrow.Position = UDim2.fromScale(u, v)
			local facing = frame.SelfFacing
			if facing ~= nil then
				arrow.Rotation = math.deg(MapProjection.directionAngle(projection, facing))
			end
		end
	end

	--------------------------------------------------------------------------------------------------------------------
	-- (2026-10-19) Round mode
	--------------------------------------------------------------------------------------------------------------------

	-- the card (nearest ancestor with a MapStyle attribute), re-found when the root moves (or every second while none)
	local cardState = { Card = nil :: Instance?, Parent = nil :: Instance?, ScannedAt = -math.huge }
	local function findCard(now: number): Instance?
		local parent = root.Parent
		if parent ~= cardState.Parent or (cardState.Card == nil and now - cardState.ScannedAt > 1) then
			cardState.Parent = parent
			cardState.ScannedAt = now
			cardState.Card = nil
			local node: Instance? = parent
			while node ~= nil and not node:IsA("LayerCollector") do
				if node:GetAttribute("MapStyle") ~= nil then
					cardState.Card = node
					break
				end
				node = node.Parent
			end
		end
		return cardState.Card
	end

	-- every round-mode instance and value lives in R (built on the first round update)
	local R: any = nil
	-- the round mode's live state
	local S = {
		On = false, -- round mode is showing
		Turn = true, -- heading-up (false: north-up)
		Projection = nil :: Projection?,
		Radius = 0,
		MapW = 1, -- the map, in circle widths
		MapH = 1,
		StudsW = 1,
		StudsH = 1,
		Heading = 0, -- eased camera heading (degrees, clockwise from the map's up)
		HeadingTarget = 0,
		SelfU = 0.5,
		SelfV = 0.5,
		SelfTU = 0.5,
		SelfTV = 0.5,
		SelfShown = false,
		HasSelf = false,
		CameraLook = nil :: Vector3?,
		SelfFacing = nil :: Vector3?,
		DataAt = -math.huge, -- the last update (view clock)
		StepAt = -math.huge, -- the last frame step
		ServerOffset = 0, -- ServerNow - view clock at the last update (Super Jump mark pulse)
		Marks = {} :: { Mark },
		Tracks = {} :: { [number]: any },
		Splats = {} :: { any },
		Flags = {} :: { [string]: any },
		StrokeScale = 1,
		IdBuffer = {} :: { number }, -- reused every frame step (no per-frame tables)
		FlagBuffer = {} :: { string },
		Counts = { Mates = 0, Foes = 0, Splats = 0, Flags = 0 }, -- markers drawn by the last frame step (Inspect)
		Stepping = nil :: RBXScriptConnection?,
		Warned = false,
	}

	local strokes: { { Stroke: UIStroke, Base: number } } = {}
	local function strokeOf(parent: Instance, color: Color3, base: number): UIStroke
		local stroke = new("UIStroke", { Color = color, Thickness = base * S.StrokeScale, Parent = parent }) :: UIStroke
		table.insert(strokes, { Stroke = stroke, Base = base })
		return stroke
	end

	-- a frame the size of its parent, its centre at (x, y) of it (turned about its centre)
	local function chainFrame(parent: Instance, name: string, x: number, y: number): Frame
		return new("Frame", {
			Name = name,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(x, y),
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ZIndex = 1,
			Parent = parent,
		}) :: Frame
	end

	local function marker(name: string, size: number, zIndex: number): (Frame, UIScale)
		local frame = new("Frame", {
			Name = name,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromScale(size / DESIGN, size / DESIGN),
			BackgroundTransparency = 1,
			Visible = false,
			ZIndex = zIndex,
			Parent = R.Markers,
		}) :: Frame
		local scale = new("UIScale", { Parent = frame }) :: UIScale
		return frame, scale
	end

	local function ringFrame(name: string, base: number, zIndex: number): (Frame, UIStroke)
		local ring = new("Frame", {
			Name = name,
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Visible = false,
			ZIndex = zIndex,
			Parent = R.Markers,
		}) :: Frame
		round(ring)
		return ring, strokeOf(ring, WHITE, base)
	end

	local function buildRound()
		R = {}
		R.Frame = new("Frame", {
			Name = "Round",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Visible = false,
			ZIndex = 1,
			Parent = root,
		})
		-- the map: Heading (turns about the middle) > World, a nested CanvasGroup holding the turf runs and the pads, so
		-- turning and panning it reuses its texture (the runs redraw only when the ink changes); the Super Jump marks
		-- pulse every frame, so they ride a plain Frame beside it (same size and pan)
		R.Map = new("Frame", { Name = "Map", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 1, Parent = R.Frame })
		R.Heading = chainFrame(R.Map, "Heading", 0.5, 0.5)
		R.World = new("CanvasGroup", { Name = "World", BackgroundTransparency = 1, ZIndex = 1, Parent = R.Heading })
		R.MarkLayer = new("Frame", { Name = "MarkLayer", BackgroundTransparency = 1, ZIndex = 2, Parent = R.Heading })
		R.Turf = new("Frame", { Name = "Turf", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 2, Parent = R.World })
		R.Pads = {}
		for i = 1, 4 do
			local disc = new("Frame", {
				Name = "Pad" .. i,
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 0.4,
				BorderSizePixel = 0,
				Visible = false,
				ZIndex = 3,
				Parent = R.World,
			})
			round(disc)
			table.insert(R.Pads, disc)
		end
		R.Marks = {}
		for i = 1, MAX_MARKS do
			local ring = new("Frame", {
				Name = "Mark" .. i,
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				Visible = false,
				ZIndex = 4,
				Parent = R.MarkLayer,
			})
			round(ring)
			table.insert(R.Marks, { Frame = ring, Stroke = strokeOf(ring, WHITE, 2) })
		end
		-- upright markers
		R.Markers = new("Frame", { Name = "Markers", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 5, Parent = R.Frame })
		R.Mates = {}
		for i = 1, MAX_DOTS do
			local frame, scale = marker("Mate" .. i, 24, 7)
			local dot = new("Frame", {
				Name = "Dot",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(7.5 / 24, 7.5 / 24),
				BorderSizePixel = 0,
				ZIndex = 7,
				Parent = frame,
			})
			round(dot)
			local ring, ringStroke = ringFrame("MateRing" .. i, 2.5, 6)
			table.insert(R.Mates, { Frame = frame, Scale = scale, Dot = dot, Stroke = strokeOf(dot, WHITE, 2), Ring = ring, RingStroke = ringStroke, Info = {} })
		end
		R.Foes = {}
		for i = 1, MAX_DOTS do
			local frame, scale = marker("Foe" .. i, 24, 7)
			local diamond = new("Frame", {
				Name = "Diamond",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(8 / 24, 8 / 24),
				Rotation = 45,
				BorderSizePixel = 0,
				ZIndex = 7,
				Parent = frame,
			})
			local ring, ringStroke = ringFrame("FoeRing" .. i, 2.5, 6)
			table.insert(R.Foes, { Frame = frame, Scale = scale, Diamond = diamond, Stroke = strokeOf(diamond, OUTLINE, 1.5), Ring = ring, RingStroke = ringStroke, Info = {} })
		end
		R.Splats = {}
		for i = 1, MAX_DOTS do
			local frame, scale = marker("Splat" .. i, 24, 8)
			local bars = {}
			for layer = 1, 2 do
				local length = if layer == 1 then 11.31 + 5 else 11.31 + 2.6
				local width = if layer == 1 then 5 else 2.6
				for _, angle in { 45, -45 } do
					local bar = new("Frame", {
						Name = if layer == 1 then "Edge" else "Bar",
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.5),
						Size = UDim2.fromScale(length / 24, width / 24),
						Rotation = angle,
						BackgroundColor3 = if layer == 1 then OUTLINE else WHITE,
						BorderSizePixel = 0,
						ZIndex = 8 + layer,
						Parent = frame,
					})
					round(bar)
					table.insert(bars, bar)
				end
			end
			table.insert(R.Splats, { Frame = frame, Scale = scale, Bars = bars, Info = {} })
		end
		R.Flags = {}
		for i = 1, 4 do
			-- the Trythis preview's flag (a 14 px pole and a pennant, 2 px outline) in a 28 px box round its point
			local frame, scale = marker("Flag" .. i, 28, 10)
			local pole = new("Frame", {
				Name = "Pole",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale((14 - 3) / 28, 0.5),
				Size = UDim2.fromScale(2 / 28, 16 / 28),
				BackgroundColor3 = OUTLINE,
				BorderSizePixel = 0,
				ZIndex = 10,
				Parent = frame,
			})
			round(pole)
			local pennant = { Vector2.new(14 - 3, 14 - 7), Vector2.new(14 + 7, 14 - 3.5), Vector2.new(14 - 3, 14) } -- clockwise
			local fill = outlinedTriangle(frame, pennant, 28, WHITE, 2, 11)
			local chevron = new("Frame", {
				Name = "Chevron" .. i,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Size = UDim2.fromScale(16 / DESIGN, 16 / DESIGN),
				BackgroundTransparency = 1,
				Visible = false,
				ZIndex = 10,
				Parent = R.Markers,
			})
			local arrowHead = { Vector2.new(8 + 5, 8), Vector2.new(8 - 3, 8 + 5.5), Vector2.new(8 - 3, 8 - 5.5) } -- clockwise
			local chevronFill = outlinedTriangle(chevron, arrowHead, 16, WHITE, 1.6, 11)
			local ripples = {}
			for k = 1, 2 do
				local ring, ringStroke = ringFrame("FlagRipple" .. i .. "_" .. k, 3, 9)
				table.insert(ripples, { Frame = ring, Stroke = ringStroke })
			end
			table.insert(R.Flags, { Frame = frame, Scale = scale, Fill = fill, Chevron = chevron, ChevronFill = chevronFill, Ripples = ripples, Info = {} })
		end
		-- the fixed middle: the view cone and your arrow (Figma View Cone 1059:2013, Player 1059:2014), in the map
		-- frame's px; turned only when the map is north-up
		R.Fixed = chainFrame(R.Frame, "Fixed", 0.5, 0.5)
		R.Fixed.ZIndex = 12
		R.Fixed.Visible = false
		triangle(R.Fixed, { Vector2.new(112.3, 110.4), Vector2.new(81.6, 68.2), Vector2.new(143, 68.2) }, DESIGN, WHITE, 0.84, 12, 1)
		local dart = { Vector2.new(112.3, 102.7), Vector2.new(120.94, 121.9), Vector2.new(112.3, 117.1), Vector2.new(103.66, 121.9) } -- clockwise
		local overlap = Vector2.new(0.3, 0)
		for layer, poly in { offsetPolygon(dart, 1), offsetPolygon(dart, -1) } do
			local color = if layer == 1 then OUTLINE else WHITE
			-- the halves share the centre line: each reaches 0.3 px over it, so no seam shows the outline through
			triangle(R.Fixed, { poly[1] - overlap, poly[2], poly[3] - overlap }, DESIGN, color, 0, 12 + layer, 0.9)
			triangle(R.Fixed, { poly[1] + overlap, poly[3] + overlap, poly[4] }, DESIGN, color, 0, 12 + layer, 0.9)
		end
	end

	-- the World's (and the mark layer's) size for this projection and radius; the frame step pans them
	local function layoutRound(projection: Projection, radius: number)
		local diameter = 2 * radius * projection.PixelsPerStud
		S.MapW, S.MapH = projection.Width / diameter, projection.Height / diameter
		S.StudsW, S.StudsH = projection.Width / projection.PixelsPerStud, projection.Height / projection.PixelsPerStud
		R.World.Size = UDim2.fromScale(S.MapW, S.MapH)
		R.MarkLayer.Size = R.World.Size
		S.Projection = projection
		S.Radius = radius
	end

	local function parentRaster()
		local content = rasterContent
		if content ~= nil then
			content.Parent = if S.On and R ~= nil then R.Turf else rasterHolder
		end
	end

	local function setRound(on: boolean)
		if on == S.On then
			return
		end
		S.On = on
		if on and R == nil then
			buildRound()
		end
		if R ~= nil then
			R.Frame.Visible = on
		end
		fit.Visible = not on
		-- the round MapClip (a CanvasGroup) clips to the circle; the root's own clip would only add a square one
		root.ClipsDescendants = not on
		S.DataAt = -math.huge -- the next update only places markers
		parentRaster()
	end

	-- UIStroke thickness is in pixels: scale the round strokes with the circle (design px -> screen px), net of UIScales
	-- above (they scale strokes themselves)
	local function refreshStrokes()
		local width = root.AbsoluteSize.X
		local k = 1
		if width > 0 then
			local uiScale = 1
			local node: Instance? = root.Parent
			while node ~= nil and not node:IsA("LayerCollector") do
				local scale = node:FindFirstChildOfClass("UIScale")
				if scale ~= nil and scale.Scale > 0 then
					uiScale *= scale.Scale
				end
				node = node.Parent
			end
			k = width / DESIGN / uiScale
		end
		if math.abs(k - S.StrokeScale) < 1e-3 then
			return
		end
		S.StrokeScale = k
		for _, entry in strokes do
			entry.Stroke.Thickness = entry.Base * k
		end
	end

	-- Writers that skip unchanged values: anything written inside the MapClip CanvasGroup makes it redraw every run, so a
	-- still scene must write nothing.
	local function place(object: GuiObject, x: number, y: number)
		local position = UDim2.fromScale(x, y)
		if object.Position ~= position then
			object.Position = position
		end
	end

	local function show(object: GuiObject, visible: boolean)
		if object.Visible ~= visible then
			object.Visible = visible
		end
	end

	local function setScale(scale: UIScale, value: number)
		if math.abs(scale.Scale - value) > 1e-4 then
			scale.Scale = value
		end
	end

	local function setRotation(object: GuiObject, degrees: number)
		if math.abs(object.Rotation - degrees) > 1e-4 then
			object.Rotation = degrees
		end
	end

	local function setFill(object: GuiObject, color: Color3, transparency: number)
		if object.BackgroundColor3 ~= color then
			object.BackgroundColor3 = color
		end
		if math.abs(object.BackgroundTransparency - transparency) > 1e-3 then
			object.BackgroundTransparency = transparency
		end
	end

	local function setStroke(stroke: UIStroke, color: Color3?, transparency: number)
		if color ~= nil and stroke.Color ~= color then
			stroke.Color = color
		end
		if math.abs(stroke.Transparency - transparency) > 1e-3 then
			stroke.Transparency = transparency
		end
	end

	local function setSize(object: GuiObject, size: UDim2)
		if object.Size ~= size then
			object.Size = size
		end
	end

	-- a ring growing from `from` to `from + grow` px and fading over `life` s (hidden outside 0..life)
	local function ring(frame: Frame, stroke: UIStroke, x: number, y: number, age: number, life: number, from: number, grow: number, color: Color3): boolean
		if age < 0 or age >= life then
			show(frame, false)
			return false
		end
		local u = age / life
		local r = from + grow * outCubic(u)
		setSize(frame, UDim2.fromScale(2 * r / DESIGN, 2 * r / DESIGN))
		place(frame, x, y)
		setStroke(stroke, color, u)
		show(frame, true)
		return true
	end

	-- a value easing toward its target that lands on it (no endless sub-pixel writes)
	local function glideTo(value: number, target: number, k: number): number
		local nextValue = value + (target - value) * k
		return if math.abs(target - nextValue) < 1e-6 then target else nextValue
	end

	-- the heading the map turns to: the camera's flat facing (the frame's CameraLook in specs), else your facing
	local function headingTarget(projection: Projection): number?
		local look = S.CameraLook
		if look == nil then
			local camera = Workspace.CurrentCamera
			look = if camera ~= nil then camera.CFrame.LookVector else nil
		end
		if look == nil or Vector2.new(look.X, look.Z).Magnitude < 1e-3 then
			look = S.SelfFacing
		end
		if look == nil or Vector2.new(look.X, look.Z).Magnitude < 1e-3 then
			return nil
		end
		return math.deg(MapProjection.directionAngle(projection, look))
	end

	local function stepRound(now: number)
		local projection = S.Projection
		if R == nil or projection == nil then
			return
		end
		local gap = now - S.StepAt
		local dt = math.clamp(gap, 0, 0.5) -- a hitch eases in real time (the ease is stable)
		local snap = gap > 0.5 -- back on screen after a while: no catch-up sweep
		S.StepAt = now
		refreshStrokes()
		-- heading
		local target = headingTarget(projection)
		if target ~= nil then
			S.HeadingTarget = target
		end
		local behind = MinimapView.wrap(S.HeadingTarget - S.Heading)
		if snap or math.abs(behind) < 1e-3 then
			S.Heading = S.HeadingTarget
		else
			S.Heading = MinimapView.wrap(S.Heading + behind * (1 - math.exp(-dt / ROUND.HeadingTau)))
		end
		local turn = if S.Turn then -math.round(S.Heading / ROUND.TurnStep) * ROUND.TurnStep else 0
		-- you glide toward the latest update
		local glide = if snap then 1 else 1 - math.exp(-dt / ROUND.GlideTau)
		S.SelfU = glideTo(S.SelfU, S.SelfTU, glide)
		S.SelfV = glideTo(S.SelfV, S.SelfTV, glide)
		local su, sv = S.SelfU, S.SelfV
		-- turn about the middle; pan so your map point sits there (the World's texture is reused, see the header)
		setRotation(R.Heading, turn)
		place(R.World, 0.5 - su * S.MapW, 0.5 - sv * S.MapH)
		place(R.MarkLayer, 0.5 - su * S.MapW, 0.5 - sv * S.MapH)
		setRotation(R.Fixed, if S.Turn then 0 else S.Heading)
		show(R.Fixed, S.HasSelf)
		-- Super Jump marks pulse (server clock, as the card)
		local serverNow = now + S.ServerOffset
		for i, entry in R.Marks do
			local mark = S.Marks[i]
			if mark ~= nil then
				local pulse = 0.5 + 0.5 * math.sin((serverNow - mark.StartTime) * 10)
				local r = PlayerConfig.SuperJump.MarkerRadius * (0.8 + 0.4 * pulse)
				setSize(entry.Frame, UDim2.fromScale(2 * r / S.StudsW, 2 * r / S.StudsH))
			end
		end

		local mapW, mapH = S.MapW, S.MapH
		local snapStuds2 = ROUND.SnapStuds * ROUND.SnapStuds
		local function follow(item: any)
			local du, dv = (item.TU - item.U) * S.StudsW, (item.TV - item.V) * S.StudsH
			if snap or du * du + dv * dv > snapStuds2 then
				item.U, item.V = item.TU, item.TV
			else
				item.U = glideTo(item.U, item.TU, glide)
				item.V = glideTo(item.V, item.TV, glide)
			end
		end
		-- teammates and enemies (by id: stable slots)
		local ids = S.IdBuffer
		table.clear(ids)
		for id in S.Tracks do
			table.insert(ids, id)
		end
		table.sort(ids)
		local mateSlot, foeSlot = 0, 0
		for _, id in ids do
			local track = S.Tracks[id]
			if not track.Present and now - track.GoneAt >= ROUND.DiveFade then
				S.Tracks[id] = nil
				continue
			end
			follow(track)
			local x, y = MinimapView.toCircle(track.U, track.V, su, sv, mapW, mapH, turn)
			local age = now - track.BornAt
			if track.Ally then
				if mateSlot >= #R.Mates then
					continue
				end
				mateSlot += 1
				local entry = R.Mates[mateSlot]
				local rx, ry, out = MinimapView.rim(x - 0.5, y - 0.5, ROUND.MateRim)
				local alpha = if out then ROUND.RimAlpha else 1
				local scale = if age >= 0 and age < ROUND.RespawnPop then MinimapView.pop(age, ROUND.RespawnPop, 0, ROUND.RespawnPeak) else 1
				place(entry.Frame, 0.5 + rx, 0.5 + ry)
				setScale(entry.Scale, scale)
				setFill(entry.Dot, track.Color, 1 - alpha)
				setStroke(entry.Stroke, nil, 1 - alpha)
				show(entry.Frame, true)
				local ringing = ring(entry.Ring, entry.RingStroke, 0.5 + rx, 0.5 + ry, if track.Ring then age else -1, ROUND.RespawnRing, 5, 14, track.Color)
				local info = entry.Info
				info.Id, info.X, info.Y, info.Scale, info.Alpha, info.Rim, info.Ring = id, 0.5 + rx, 0.5 + ry, scale, alpha, out, ringing
			else
				local rx, ry = x - 0.5, y - 0.5
				if rx * rx + ry * ry > ROUND.FoeCut * ROUND.FoeCut or foeSlot >= #R.Foes then
					continue -- beyond the rim: not drawn
				end
				foeSlot += 1
				local entry = R.Foes[foeSlot]
				local alpha = if track.Present then 1 else math.clamp(1 - (now - track.GoneAt) / ROUND.DiveFade, 0, 1)
				local scale = if age >= 0 and age < ROUND.SurfacePop then MinimapView.pop(age, ROUND.SurfacePop, 0, ROUND.SurfacePeak) else 1
				place(entry.Frame, x, y)
				setScale(entry.Scale, scale)
				setFill(entry.Diamond, track.Color, 1 - alpha)
				setStroke(entry.Stroke, nil, 1 - alpha)
				show(entry.Frame, true)
				local ringing = ring(entry.Ring, entry.RingStroke, x, y, if track.Ring and track.Present then age else -1, ROUND.SurfaceRing, 6, 16, track.Color)
				local info = entry.Info
				info.Id, info.X, info.Y, info.Scale, info.Alpha, info.Fading, info.Ring = id, x, y, scale, alpha, not track.Present, ringing
			end
		end
		for i = mateSlot + 1, #R.Mates do
			show(R.Mates[i].Frame, false)
			show(R.Mates[i].Ring, false)
		end
		for i = foeSlot + 1, #R.Foes do
			show(R.Foes[i].Frame, false)
			show(R.Foes[i].Ring, false)
		end
		-- splatted teammates: an X where they fell (P3), oldest dropped first
		local splats = S.Splats
		local kept = 0
		for i = 1, #splats do
			local splat = splats[i]
			if now - splat.At < ROUND.SplatHold + ROUND.SplatFade then
				kept += 1
				splats[kept] = splat
			end
		end
		for i = #splats, kept + 1, -1 do
			splats[i] = nil
		end
		local splatSlot = 0
		for _, splat in splats do
			if splatSlot >= #R.Splats then
				break
			end
			splatSlot += 1
			local entry = R.Splats[splatSlot]
			local age = now - splat.At
			local x, y = MinimapView.toCircle(splat.U, splat.V, su, sv, mapW, mapH, turn)
			local rx, ry = MinimapView.rim(x - 0.5, y - 0.5, ROUND.MateRim)
			local alpha = 1 - math.clamp((age - ROUND.SplatHold) / ROUND.SplatFade, 0, 1)
			local scale = MinimapView.pop(age, ROUND.SplatPop, ROUND.SplatFrom, 1)
			place(entry.Frame, 0.5 + rx, 0.5 + ry)
			setScale(entry.Scale, scale)
			for _, bar in entry.Bars do
				if math.abs(bar.BackgroundTransparency - (1 - alpha)) > 1e-3 then
					bar.BackgroundTransparency = 1 - alpha
				end
			end
			show(entry.Frame, true)
			local info = entry.Info
			info.X, info.Y, info.Scale, info.Alpha = 0.5 + rx, 0.5 + ry, scale, alpha
		end
		for i = splatSlot + 1, #R.Splats do
			show(R.Splats[i].Frame, false)
		end
		-- flags (P6, D11)
		local flagIds = S.FlagBuffer
		table.clear(flagIds)
		for id in S.Flags do
			table.insert(flagIds, id)
		end
		table.sort(flagIds)
		local flagSlot = 0
		for _, id in flagIds do
			if flagSlot >= #R.Flags then
				break
			end
			flagSlot += 1
			local entry = R.Flags[flagSlot]
			local flag = S.Flags[id]
			follow(flag)
			local x, y = MinimapView.toCircle(flag.U, flag.V, su, sv, mapW, mapH, turn)
			local rx, ry, out, bearing = MinimapView.rim(x - 0.5, y - 0.5, ROUND.FlagRim)
			local age, taken = now - flag.At, now - flag.TakenAt
			local beat = 1 + ROUND.FlagBeatScale * math.max(0, math.sin(2 * math.pi * age / ROUND.FlagBeat)) ^ 4
			local scale = MinimapView.pop(age, 0.3, 0, 1.2) * beat * MinimapView.bump(taken, ROUND.FlagBumpTime, ROUND.FlagBump)
			local fx, fy = 0.5 + rx, 0.5 + ry
			if out then
				-- off the circle: the chevron on the rim points at it, the flag (x0.8) sits just inside
				local b = math.rad(bearing)
				fx -= math.cos(b) * ROUND.FlagRimInset / DESIGN
				fy -= math.sin(b) * ROUND.FlagRimInset / DESIGN
				scale *= 0.8
				place(entry.Chevron, 0.5 + rx, 0.5 + ry)
				setRotation(entry.Chevron, bearing)
				setFill(entry.ChevronFill, flag.Color, 0)
			end
			show(entry.Chevron, out)
			place(entry.Frame, fx, fy)
			setScale(entry.Scale, scale)
			setFill(entry.Fill, flag.Color, 0)
			show(entry.Frame, true)
			local ripples = 0
			for k, ripple in entry.Ripples do
				if ring(ripple.Frame, ripple.Stroke, 0.5 + rx, 0.5 + ry, taken - (k - 1) * ROUND.FlagRippleGap, ROUND.FlagRipple, 6, 22, flag.Color) then
					ripples += 1
				end
			end
			local info = entry.Info
			info.Id, info.X, info.Y, info.Scale, info.Rim, info.Chevron = id, fx, fy, scale, out, if out then bearing else nil
			info.Ripples, info.Color, info.Status = ripples, flag.Color, flag.Status
		end
		for i = flagSlot + 1, #R.Flags do
			local entry = R.Flags[i]
			show(entry.Frame, false)
			show(entry.Chevron, false)
			for _, ripple in entry.Ripples do
				show(ripple.Frame, false)
			end
		end
		S.Counts.Mates, S.Counts.Foes, S.Counts.Splats, S.Counts.Flags = mateSlot, foeSlot, splatSlot, flagSlot
	end

	-- only while the HUD shows the card: its ScreenGui enabled and every frame up to it visible
	local function onScreen(): boolean
		local node: Instance? = root
		while node ~= nil do
			if node:IsA("LayerCollector") then
				return node.Enabled
			end
			if node:IsA("GuiObject") and not node.Visible then
				return false
			end
			node = node.Parent
		end
		return false
	end

	local function ensureStepping()
		if S.Stepping ~= nil or not (RunService:IsClient() and RunService:IsRunning()) then
			return
		end
		S.Stepping = RunService.RenderStepped:Connect(function()
			local now = os.clock()
			-- (an Update this frame already stepped: MapController's render step runs before RenderStepped)
			if not S.On or now - S.StepAt < 0.004 or not onScreen() then
				return
			end
			local ok, problem = pcall(stepRound, now)
			if not ok and not S.Warned then
				S.Warned = true
				warn("[MinimapView] round step failed: " .. tostring(problem))
			end
		end)
	end

	local function roundUpdate(frame: MinimapFrame, now: number)
		local projection = frame.Projection
		local card = cardState.Card
		local attribute = if card ~= nil then card:GetAttribute("MapRadius") else nil
		local radius = if type(attribute) == "number" and attribute > 0
			then attribute
			else MinimapView.autoRadius(projection.Width / projection.PixelsPerStud, projection.Height / projection.PixelsPerStud)
		local fresh = now - S.DataAt > ROUND.FreshGap
		if projection ~= S.Projection or radius ~= S.Radius then
			if projection ~= S.Projection then
				table.clear(S.Tracks)
				table.clear(S.Splats)
				table.clear(S.Flags)
				fresh = true
			end
			layoutRound(projection, radius)
		end
		S.DataAt = now
		S.ServerOffset = frame.ServerNow - now
		S.CameraLook = frame.CameraLook
		S.SelfFacing = frame.SelfFacing
		-- you
		local selfWorld = frame.SelfWorld
		S.HasSelf = selfWorld ~= nil
		if selfWorld ~= nil then
			S.SelfTU, S.SelfTV = MapProjection.worldToUv(projection, selfWorld)
			local du, dv = (S.SelfTU - S.SelfU) * S.StudsW, (S.SelfTV - S.SelfV) * S.StudsH
			if fresh or not S.SelfShown or du * du + dv * dv > ROUND.SnapStuds * ROUND.SnapStuds then
				S.SelfU, S.SelfV = S.SelfTU, S.SelfTV
			end
			S.SelfShown = true
		end
		-- pads and Super Jump marks ride the map (World px, as the card)
		local function circle(radiusStuds: number): UDim2
			return UDim2.fromScale(2 * radiusStuds / S.StudsW, 2 * radiusStuds / S.StudsH)
		end
		for i, disc in R.Pads do
			local pad = frame.Pads[i]
			if pad == nil then
				show(disc, false)
				continue
			end
			local u, v = MapProjection.worldToUv(projection, pad.Position)
			place(disc, u, v)
			setSize(disc, circle(PlayerConfig.SpawnBarrierRadius * PAD_DISC_FACTOR))
			setFill(disc, pad.Color, 0.4)
			show(disc, true)
		end
		S.Marks = frame.Marks
		for i, entry in R.Marks do
			local mark = frame.Marks[i]
			if mark == nil then
				show(entry.Frame, false)
				continue
			end
			local u, v = MapProjection.worldToUv(projection, mark.Position)
			place(entry.Frame, u, v)
			setStroke(entry.Stroke, mark.Color, 0)
			show(entry.Frame, true)
		end
		-- teammates / enemies: appear and disappear events by combatant id (P3 / P4)
		local seen: { [number]: boolean } = {}
		for index, dot in frame.Dots do
			local stable = dot.Id ~= nil
			local id: number = if dot.Id ~= nil then dot.Id else -index
			seen[id] = true
			local u, v = MapProjection.worldToUv(projection, dot.Position)
			local track = S.Tracks[id]
			if track == nil or not track.Present then
				if track == nil then
					track = { Id = id, U = u, V = v }
					S.Tracks[id] = track
				else
					track.U, track.V = u, v -- an enemy back from a dive starts where it surfaced
				end
				track.Present = true
				track.GoneAt = math.huge
				local event = stable and not fresh
				track.BornAt = if event then now else -math.huge
				track.Ring = event
			end
			track.Stable = stable
			track.Ally = dot.Ally
			track.Color = dot.Color
			track.TU, track.TV = u, v
		end
		for id, track in S.Tracks do
			if track.Present and not seen[id] then
				track.Present = false
				if fresh or not track.Stable then
					S.Tracks[id] = nil
				elseif track.Ally then
					-- splatted (the record is not alive any more): an X where the dot was
					table.insert(S.Splats, { U = track.U, V = track.V, At = now })
					if #S.Splats > MAX_DOTS then
						table.remove(S.Splats, 1)
					end
					S.Tracks[id] = nil
				else
					track.GoneAt = now -- dived (or splatted): fades out where it was
				end
			end
		end
		-- flags (D11)
		local flags = frame.Flags or liveFlags() or {}
		local flagSeen: { [string]: boolean } = {}
		for _, info in flags do
			local u, v = MapProjection.worldToUv(projection, info.Position)
			local flag = S.Flags[info.Id]
			flagSeen[info.Id] = true
			if flag == nil then
				flag = { Id = info.Id, U = u, V = v, At = if fresh then now - 1 else now, TakenAt = -math.huge, Status = info.Status }
				S.Flags[info.Id] = flag
			elseif info.Status == "Carried" and flag.Status ~= "Carried" and not fresh then
				flag.TakenAt = now
			end
			flag.Status = info.Status
			flag.TeamId = info.TeamId
			flag.Color = info.Color
			flag.TU, flag.TV = u, v
		end
		for id in S.Flags do
			if not flagSeen[id] then
				S.Flags[id] = nil
			end
		end
		stepRound(now)
	end

	local view: MinimapView
	view = {
		Root = root,
		SetRaster = function(_self: MinimapView, content: GuiObject?)
			for _, child in rasterHolder:GetChildren() do
				child.Parent = nil
			end
			if R ~= nil then
				for _, child in R.Turf:GetChildren() do
					child.Parent = nil
				end
			end
			rasterContent = content
			if content ~= nil then
				content.Size = UDim2.fromScale(1, 1)
				content.Position = UDim2.fromScale(0, 0)
				content.ZIndex = 2
				parentRaster()
			end
		end,

		Update = function(_self: MinimapView, frame: MinimapFrame)
			local now = if type(frame.Now) == "number" then frame.Now else os.clock()
			local card = findCard(now)
			setRound(card ~= nil and card:GetAttribute("MapStyle") == "Round")
			if not S.On then
				cardUpdate(frame)
				return
			end
			S.Turn = (card :: Instance):GetAttribute("MapTurn") ~= false
			roundUpdate(frame, now)
			ensureStepping()
		end,

		Step = function(_self: MinimapView, now: number?)
			if S.On then
				stepRound(if now ~= nil then now else os.clock())
			end
		end,

		Inspect = function(_self: MinimapView): { [string]: any }
			local info: { [string]: any } = { Style = if S.On then "Round" else "Card" }
			if not S.On or R == nil then
				return info
			end
			info.Turn = S.Turn
			info.RadiusStuds = S.Radius
			info.MapSize = { W = S.MapW, H = S.MapH }
			info.Heading = S.Heading
			info.HeadingTarget = S.HeadingTarget
			info.MapRotation = R.Heading.Rotation
			info.Pan = { X = R.World.Position.X.Scale, Y = R.World.Position.Y.Scale }
			info.Self = { U = S.SelfU, V = S.SelfV, Shown = S.HasSelf }
			info.FixedRotation = R.Fixed.Rotation
			info.Arrow = R.Fixed.Visible
			local function drawn(entries: { any }, count: number): { any }
				local list = {}
				for i = 1, count do
					table.insert(list, table.clone(entries[i].Info))
				end
				return list
			end
			info.Mates = drawn(R.Mates, S.Counts.Mates)
			info.Foes = drawn(R.Foes, S.Counts.Foes)
			info.Splats = drawn(R.Splats, S.Counts.Splats)
			info.Flags = drawn(R.Flags, S.Counts.Flags)
			info.StrokeScale = S.StrokeScale
			info.Stepping = S.Stepping ~= nil
			return info
		end,

		Destroy = function(_self: MinimapView)
			local stepping = S.Stepping
			if stepping ~= nil then
				stepping:Disconnect()
				S.Stepping = nil
			end
			root:Destroy()
		end,
	}
	return view
end

return MinimapView
