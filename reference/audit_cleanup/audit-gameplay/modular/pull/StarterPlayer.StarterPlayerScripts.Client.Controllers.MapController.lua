--!strict
--[[
	MapController — the tactical map (TAB / View / the touch MAP corner), the corner minimap and the
	client side of Super Jump (CONTRACTS §7; INKWAVE 53b9aa3 src/ui/diorama.js, src/game/minimap.js,
	src/game/player.js:100-111; Reference/INKWAVE_Systems.md §8).

	  * Open while InputController:IsDown("Map") (hold; the touch MAP target toggles the virtual
	    action). The gameplay camera keeps running underneath; InputController's Map context blocks
	    fire, sub and look, frees the mouse, and enables SuperJump0..9. Open factor eased in 0.42 s,
	    out 0.34 s.
	  * Turf: TurfRaster renders the PaintController replica grid (team colours from
	    ReplicatedStorage.PaintOwners) over the map geometry outline, own base at the bottom, into the
	    big map and the minimap (mounted with UIController:MountMinimap).
	  * Pins (TargetPins): (2026-10-11, user request) EVERY teammate, players and bots (alive / splatted with countdown
	    / "↑"; it was the first three), BASE (pin 0), YOU (facing arrow); enemies are never pins. Cursor (MapCursor):
	    the free mouse pointer, the right stick, or none on touch; it snaps to the nearest pin; a hover sound plays
	    through AudioController once the map is more than 70 % open. Pick: click / gamepad A on the hovered pin, a tap
	    on a pin, or SuperJumpTargetPressed(index): keys 1-9 the teammates with a number key, 0 the base (the d-pad's
	    left / up / right teammates 1-3, down the base). Valid picks send RequestSuperJump and lock movement until the
	    server answers; invalid picks flash the pin and play an error sound. While splatted, a
	    teammate pick is a respawn plan (server: RespawnRules.SuperJumpOnRespawn).
	  * SuperJumpEvent (every client): JumpMarkers draws the public landing warning and pulses ((teleport,
	    2026-10-09) and the jump's ink through ProjectileRenderer: flight trail and goo, launch and landing
	    splashes, the marker's ink column); for the
	    local jumper: CameraController:SetFlightMode at launch, off + AddShake(0.35) at the landing,
	    lock released on Land / Cancel / leaving the SuperJump states.
	  * (2026-10-06, Figma "Teleporting") Diorama mode, while the StageMapScreen template carries the designer's
	    teammate marker (Screen.Marker1): opening the map swoops the RENDERED camera up into an overhead shot of
	    the whole stage from behind the own base (MapCamera: INKWAVE's diorama; the gameplay camera keeps running
	    underneath and takes over again as the map closes), only in CameraController's Follow / Spectate modes and
	    not during the local Super Jump's flight. MapView pins clones of that marker onto the stage through this
	    camera (names, key caps per device, avatar headshots); the designer screen shows the title, the mode and
	    the key bar, so the flat panel, its title and its hint stay hidden.
	  * (2026-10-16, InkShot Teleporting; reference/teleport_inkshot/PLAN.md §4 / §7, D2 D3 D13 D16) The Map action is a
	    tap-latch (InputConfig TapLatch, InputProcessor): a tap of M / View opens the map and it stays, a hold longer
	    than 0.3 s peeks (released: closed), another tap closes it. Close() closes it too: the template's Screen.Close
	    button (the X, connected whenever the screen is bound), damage taken while alive (not while splatted or
	    planning), the local Super Jump's launch; the Roblox menu and locked phases clear the latch (InputController).
	    The overhead camera looks toward the map cursor (MapCamera.Look "LookTo"; on touch a drag on the stage swings
	    it and it springs back on release, a tap still picks a pin), holds that look while a pick waits for the
	    server or charges, and the crane settles with a small orbit (MapCamera.craneOrbit). Rollback: MapCamera's
	    LookStyle attribute "Lean", InputConfig's MapLatch attribute false. (D6) While the diorama map is open the OS
	    arrow is hidden on keyboard/mouse (InputController:SetCursorIconHidden): MapView's ring is the cursor.
	  * (2026-10-16, motion v2; reference/teleport_inkshot/build/motion_v2/DESIGN.md, CHANGES.md) MapCamera.Look.Tuning
	    "V2", the default, tips the stage toward the cursor like the user's clip: a tray tilt (bank 17.4 degrees and
	    pitch 13 degrees per half-screen through a knee), a small screen-linear slide, no zoom, a one-pole into
	    critically damped springs, and MapCamera.lookRoom (cached with the fit) keeps the stage on screen. A touch drag
	    counts past the slop (MapCamera.dragTarget). The crane's open step is capped after a hitch (MapCamera.craneDt;
	    the close is not), and the settle runs on frame time. (polish) The mouse / stick target moves at most
	    Look.Slew per second (cameraAim, MapCamera.slewAim: a flick glides; a touch drag is not slewed), the pad's
	    stick cursor drives lighter springs (Look.Pad), and the crane turns once from the gameplay heading to the
	    stage's (MapCamera.blend's "Arc" path, craneTurn keeping its way mid-crane: no flip when facing the own base,
	    no late twist). (polish fix round 1) The "Arc" crane keeps the stage framed as it climbs (the look-at crane's
	    look point, taken round the lens), and a Super Jump launch seeds its close's way round toward where the flight
	    camera will be (MapCamera.closeTurn / flightTurn with CameraConfig.Flight, once per launch: craneLaunchSeeded;
	    polish fix round 2: only where the switch barely shows, MapCamera.seedTurn; mid-crane it keeps its way),
	    so it never spins the long way. (polish 2; motion_v2/CHANGES.md "Polish 2") The crane is MapCamera.blend's
	    "Framed" path: the look-at crane's framing with a continuous heading (craneTurn still fed back) and the roll
	    applied once; the mouse and the DevBridge cursor drive stiffer springs (MapCamera.lookFilter: Look.Mouse, about
	    60 ms behind the cursor; the pad Look.Pad, a touch drag Look's own) and the DevBridge cursor is not slewed
	    (MapCamera.aimFor), so Studio captures reach the look.
	    Rollbacks: MapCamera's LookTuning attribute "V1" = the first 2026-10-16 Look-to exactly (yaw,
	    ground pan, zoom, k 42 / c 12, absolute touch, the look-at crane); LookStyle "Lean" = the camera before
	    2026-10-16. Both are read at load (the next join / play).
	Public API (CONTRACTS §7): OpenChanged: Signal<(open: boolean)>, :IsOpen().
	Additive: :GetOpenFactor(), :GetHoveredPin(), :Close() (2026-10-16; MapController.Close() works too). Studio only:
	BindableFunction MapController.DevBridge (./TestHooks).
	Owner: Chat 13.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Core = require(ReplicatedStorage.Shared.Types.Core)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local NetTypes = require(ReplicatedStorage.Shared.Types.Net)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local CameraConfig = require(ReplicatedStorage.Shared.Config.CameraConfig) -- (polish fix round 1) the flight camera's turn
local TouchConfig = require(ReplicatedStorage.Shared.Config.TouchConfig) -- (2026-10-16) the move stick's side
local Glyphs = require(ReplicatedStorage.Shared.Input.Glyphs)
local MapQuery = require(ReplicatedStorage.Shared.Maps.MapQuery)
local CharacterRig = require(ReplicatedStorage.Shared.Movement.CharacterRig)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local Remotes = require(ReplicatedStorage.Shared.Networking.Remotes)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local PerfProbe = require(ReplicatedStorage.Shared.Diagnostics.PerfProbe)

local AudioController = require(script.Parent.AudioController)
local CameraController = require(script.Parent.CameraController)
local CharacterController = require(script.Parent.CharacterController)
local InputController = require(script.Parent.InputController)
local MovementController = require(script.Parent.MovementController)
local PaintController = require(script.Parent.PaintController)
local UIController = require(script.Parent.UIController)
local ProjectileRenderer = require(script.Parent.Parent.Rendering.ProjectileRenderer)

local JumpMarkers = require(script.JumpMarkers)
local MapCamera = require(script.MapCamera)
local MapCursor = require(script.MapCursor)
local MapProjection = require(script.MapProjection)
local MapView = require(script.MapView)
local MinimapView = require(script.MinimapView)
local TargetPins = require(script.TargetPins)
local TestHooks = require(script.TestHooks)
local TurfRaster = require(script.TurfRaster)

type Signal<T...> = Core.Signal<T...>
type SuperJumpEvent = NetTypes.SuperJumpEvent

local ATTR = Keys.CombatantAttributes
local STATE = CharacterState.Id
local CONFIG = PlayerConfig.SuperJump
local MAP = CONFIG.Map
local MESSAGE_REQUEST = "RequestSuperJump"
local MESSAGE_EVENT = "SuperJumpEvent"
-- Chat 24B (J1): picks are spaced by the request's rate-limit refill (2/s), so none is dropped.
local MIN_PICK_INTERVAL = 1 / (Remotes :: any)[MESSAGE_REQUEST].RateLimit.PerSecond
local LOCK_REASON = "SuperJump"
local RENDER_STEP_NAME = "InkMapController"
local PENDING_TIMEOUT = 2 -- seconds without a server answer before a request is forgotten
local ROOT_SCAN_INTERVAL = 0.5
local COLOR_POLL_INTERVAL = 1
-- (Chat 28, PERFORMANCE.md §7.1) pins, turf raster refresh and minimap run at ~20 Hz while the
-- tactical map is closed (every frame while it is open or opening, and while the raster builds).
-- (Chat 37) 1/20 -> 1/6: with no corner minimap in wave H nothing shows the closed map's pins; the first frame
-- after it starts opening runs the full step at once (openFactor > 0 / mapHeld)
local CLOSED_STEP_INTERVAL = 1 / 6
-- (2026-10-06) the HUD's map card shows the corner minimap again: Chat 28's ~20 Hz while it is on screen
local MINIMAP_STEP_INTERVAL = 1 / 20
local LAND_SHAKE = 0.35
local TACTICAL_VIEW = "TacticalTurf"
local MINIMAP_VIEW = "MinimapTurf"
local WHITE = Color3.new(1, 1, 1)
-- (2026-10-16, Teleporting D13) a finger that moved this far (px at 1080p, x MapCursor.pixelScale) drags the look; a
-- pin's tap within PIN_TAP_AFTER_DRAG s of a drag that began on a button is that drag's end, not a pick
local TOUCH_DRAG_SLOP = 14
local PIN_TAP_AFTER_DRAG = 0.2
local ICON_REASON = "StageMap" -- (2026-10-16, Teleporting D6) InputController:SetCursorIconHidden reason

local MapController = {
	Name = "MapController",
	Dependencies = {
		"InputController",
		"PaintController",
		"CharacterController",
		"UIController",
		"MovementController",
		"CameraController",
		"AudioController",
		"ProjectileRenderer", -- (teleport, 2026-10-09) the Super Jump's ink VFX
	},

	OpenChanged = (nil :: any) :: Signal<boolean>,
}

-- Controllers used through methods that may not exist yet (checked at runtime).
local AudioApi: any = AudioController

local log = Log.new("MapController")

type Pending = { SentAt: number, Index: number, TargetId: number? }
type LocalJump = { Phase: "Charge" | "Travel", To: Vector3?, LandTime: number? }

type Layout = {
	Key: string,
	Map: Instance?,
	Raster: TurfRaster.Raster?,
	Projection: MapProjection.Projection?,
	Title: string,
	Pads: { { TeamId: number, Position: Vector3 } },
	Stage: MapCamera.Stage?, -- (2026-10-06) the box the overhead camera fits: bounds x floors..rooftops
}

local mapView: MapView.MapView? = nil
local minimap: MinimapView.MinimapView? = nil
local markers: JumpMarkers.JumpMarkers? = nil
local bridge: TestHooks.Bridge? = nil

local layout: Layout = { Key = "", Map = nil, Raster = nil, Projection = nil, Title = "", Pads = {} }
local openFactor = 0
local devOpen: boolean? = nil
local devHover: number? = nil
local hover: number? = nil
local cursor: Vector2? = nil
local pinsResult: TargetPins.Result = { Pins = {}, CanJump = false, Planning = false, LocalTeam = 0 }
local pending: Pending? = nil
local localJump: LocalJump? = nil
local plannedTarget: number? = nil
local plannedAliveAt: number? = nil
local lockHeld = false
local lastVersion = -1
local roots: { [number]: BasePart } = {}
local lastRootScan = -math.huge
local lastColorPoll = -math.huge
local colorSignature = ""
local lastSelect = -math.huge
-- (2026-10-06) diorama mode: the overhead camera's own open factor (eases out during the local Super Jump's
-- flight), its fit for the current layout and screen shape, and the lean toward the map cursor
local cameraK = 0
local cameraFit: MapCamera.Fit? = nil
local cameraFitKey = ""
local cameraLean = Vector2.zero
-- (2026-10-16, Teleporting D3 / M1) the Look-to camera: its springs, the goal they head for (held while a pick waits or
-- charges), whether it rests, and when the crane arrived (the settle orbit)
local cameraLook: MapCamera.LookState = MapCamera.newLook()
local cameraGoal: MapCamera.LookPose = MapCamera.restLook()
local cameraAtRest = true
-- (2026-10-16, motion v2) how much of the look this fit takes (MapCamera.lookRoom, cached with the fit) and the
-- frame-time seconds since the crane arrived (the settle; nil before)
local cameraRoom: MapCamera.LookRoom = { Turn = 1, Pan = 1 }
local craneSince: number? = nil
-- (motion v2 polish) the look target the goal follows (MapCamera.slewAim), where it came from ("Mouse" / "Pad" /
-- "Touch" / "Dev"), and the heading turn the crane took last frame (MapCamera.blend; nil = start the short way)
local cameraAim = Vector2.zero
local cameraSource = "Mouse"
local craneTurn: number? = nil
-- (polish fix round 1) whether this Super Jump launch's close already has its way round seeded (MapCamera.closeTurn)
local craneLaunchSeeded = false
-- (polish fix round 2) whether that launch came mid-crane, so the crane kept its own way round (MapCamera.seedTurn)
local craneLaunchKept = false
-- (2026-10-16, Teleporting D13) touches on the open map (by InputObject): the one swinging the look, and when a drag
-- that began on a button (a pin) lifted
type TouchDrag = { Start: Vector2, Position: Vector2, Dragging: boolean, Look: boolean, OnGui: boolean }
local touchDrags: { [InputObject]: TouchDrag } = {}
local touchLook: TouchDrag? = nil
local pinDragEndedAt = -math.huge
local devCursor: Vector2? = nil -- (2026-10-16) DevBridge "Cursor": a forced map cursor (px, any device)
-- (2026-10-16, Teleporting D16) the local combatant's HP at the last full step (a drop closes the map)
local lastHp: number? = nil
-- (2026-10-16, Teleporting) the StageMapScreen's X (Screen.Close) this controller listens to
local closeButton: GuiButton? = nil
local closeConnection: RBXScriptConnection? = nil
local closeCheckedAt = -math.huge

--------------------------------------------------------------------------------------------------
-- World and record queries
--------------------------------------------------------------------------------------------------

local function activeMap(): Instance?
	return Workspace:FindFirstChild(Keys.Instances.ActiveMap)
end

local function ownerColor(ownerId: number): Color3?
	local folder = ReplicatedStorage:FindFirstChild(Keys.Instances.PaintOwnersFolder)
	local value = if folder ~= nil then folder:FindFirstChild(tostring(ownerId)) else nil
	if value ~= nil and value:IsA("Color3Value") then
		return value.Value
	end
	return nil
end

local function teamColor(teamId: number): Color3?
	local fromOwner = ownerColor(teamId)
	if fromOwner ~= nil then
		return fromOwner
	end
	local teams = ReplicatedStorage:FindFirstChild(Keys.Instances.TeamsFolder)
	local team = if teams ~= nil then teams:FindFirstChild(tostring(teamId)) else nil
	local color = if team ~= nil then team:GetAttribute(Keys.TeamAttributes.Color) else nil
	return if typeof(color) == "Color3" then color else nil
end

local function recordFolder(id: number): Instance?
	local folder = ReplicatedStorage:FindFirstChild(Keys.Instances.CombatantsFolder)
	return if folder ~= nil then folder:FindFirstChild(tostring(id)) else nil
end

local function combatantColor(id: number): Color3
	local record = recordFolder(id)
	if record ~= nil then
		local owner = record:GetAttribute(ATTR.PaintOwnerId)
		if type(owner) == "number" then
			local color = ownerColor(owner)
			if color ~= nil then
				return color
			end
		end
		local team = record:GetAttribute(ATTR.TeamId)
		if type(team) == "number" then
			return teamColor(team) or WHITE
		end
	end
	return WHITE
end

local function readRecords(): { TargetPins.Record }
	local list: { TargetPins.Record } = {}
	local folder = ReplicatedStorage:FindFirstChild(Keys.Instances.CombatantsFolder)
	if folder == nil then
		return list
	end
	for _, record in folder:GetChildren() do
		local id = record:GetAttribute(ATTR.Id)
		if type(id) ~= "number" then
			id = tonumber(record.Name)
		end
		if type(id) ~= "number" then
			continue
		end
		local state = record:GetAttribute(ATTR.State)
		local team = record:GetAttribute(ATTR.TeamId)
		local alive = record:GetAttribute(ATTR.Alive)
		local name = record:GetAttribute(ATTR.DisplayName)
		local respawnAt = record:GetAttribute(ATTR.RespawnAt)
		table.insert(list, {
			Id = id,
			TeamId = if type(team) == "number" then team else 0,
			State = if type(state) == "number" and CharacterState.IsValidId(state) then state else STATE.None,
			Alive = alive == true,
			DisplayName = if type(name) == "string" then name else record.Name,
			RespawnAt = if type(respawnAt) == "number" then respawnAt else nil,
		})
	end
	return list
end

-- CombatantId -> root part of every character in the world (players' and bots').
local function scanRoots(now: number)
	if now - lastRootScan < ROOT_SCAN_INTERVAL then
		return
	end
	lastRootScan = now
	table.clear(roots)
	local function consider(model: Instance?)
		if model == nil or not model:IsA("Model") then
			return
		end
		local id = model:GetAttribute(Keys.CharacterAttributes.CombatantId)
		local root = model:FindFirstChild(CharacterRig.RootName)
		if type(id) == "number" and root ~= nil and root:IsA("BasePart") then
			roots[id] = root
		end
	end
	for _, player in Players:GetPlayers() do
		consider(player.Character)
	end
	local bots = Workspace:FindFirstChild(Keys.Instances.BotCharacters)
	if bots ~= nil then
		for _, model in bots:GetChildren() do
			consider(model)
		end
	end
end

local function feetOf(id: number): Vector3?
	local root: BasePart? = roots[id]
	if root == nil or root.Parent == nil then
		return nil
	end
	return root.Position - Vector3.new(0, CharacterRig.GetFeetOffset(), 0)
end

local function flatFacing(root: BasePart): Vector3
	local look = root.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	return if flat.Magnitude > 1e-4 then flat.Unit else Vector3.new(0, 0, -1)
end

local function play(cue: string, position: Vector3?)
	local playFn = AudioApi.Play
	if type(playFn) == "function" then
		local ok, err = pcall(playFn, AudioApi, cue, position)
		if not ok then
			log:Debug("AudioController:Play(%s) failed: %s", cue, tostring(err))
		end
	end
end

local function setLock(locked: boolean)
	if lockHeld == locked then
		return
	end
	lockHeld = locked
	MovementController:SetControlLocked(locked, LOCK_REASON)
end

--------------------------------------------------------------------------------------------------
-- Layout (raster + projection) per map / viewer side
--------------------------------------------------------------------------------------------------

local function surfaceBounds(grid: any): MapProjection.Bounds?
	local minX, maxX, minZ, maxZ = math.huge, -math.huge, math.huge, -math.huge
	for _, surface in grid:GetSurfaces() do
		local frame: CFrame = surface.Frame
		for _, u in { 0, surface.SizeU } do
			for _, v in { 0, surface.SizeV } do
				local p = frame.Position + frame.RightVector * u + frame.UpVector * v
				minX, maxX = math.min(minX, p.X), math.max(maxX, p.X)
				minZ, maxZ = math.min(minZ, p.Z), math.max(maxZ, p.Z)
			end
		end
	end
	if minX >= maxX or minZ >= maxZ then
		return nil
	end
	return { MinX = minX - 4, MaxX = maxX + 4, MinZ = minZ - 4, MaxZ = maxZ + 4 }
end

local function destroyLayout()
	local raster = layout.Raster
	if raster ~= nil then
		raster:Destroy()
	end
	local view, mini = mapView, minimap
	if view ~= nil then
		view:SetRaster(nil)
	end
	if mini ~= nil then
		mini:SetRaster(nil)
	end
	layout = { Key = "", Map = nil, Raster = nil, Projection = nil, Title = "", Pads = {} }
end

local function ensureLayout()
	local map = activeMap()
	local grid: any = PaintController:GetGrid()
	if map == nil or grid == nil or grid:GetSurfaceCount() == 0 then
		if layout.Raster ~= nil then
			destroyLayout()
		end
		return
	end
	local bounds: MapProjection.Bounds? = nil
	local rect = MapQuery.getBounds(map)
	if rect ~= nil then
		bounds = { MinX = rect.MinX, MaxX = rect.MaxX, MinZ = rect.MinZ, MaxZ = rect.MaxZ }
	else
		bounds = surfaceBounds(grid)
	end
	if bounds == nil then
		return
	end
	local ownPad = if pinsResult.LocalTeam ~= 0 then MapQuery.getSpawnPad(map, pinsResult.LocalTeam) else nil
	local down = MapProjection.chooseDown(bounds, if ownPad ~= nil then ownPad.Position else nil)
	local key = string.format("%s|%d|%d|%d,%d", map:GetFullName(), grid:GetLayoutHash(), grid:GetTotalCells(), down.X, down.Z)
	if key == layout.Key and layout.Map == map then
		return
	end
	destroyLayout()
	local projection = MapProjection.new(bounds, down, MAP.PixelsPerStud)
	local parts = MapQuery.getGeometryParts(map)
	for _, pad in MapQuery.getTaggedParts(map, Keys.Tags.SpawnPoint) do
		table.insert(parts, pad)
	end
	local raster = TurfRaster.new({
		Grid = grid,
		Projection = projection,
		GeometryParts = parts,
		OwnerColor = ownerColor,
	})
	local pads = {}
	for teamId, list in MapQuery.getSpawnPads(map) do
		local pad: BasePart? = list[1]
		if pad ~= nil then
			table.insert(pads, { TeamId = teamId, Position = MapQuery.getPadTop(pad) })
		end
	end
	table.sort(pads, function(a, b)
		return a.TeamId < b.TeamId
	end)
	local title = map:GetAttribute(Keys.MapAttributes.DisplayName)
	if type(title) ~= "string" then
		local mapId = ReplicatedStorage:GetAttribute(Keys.MatchAttributes.MapId)
		title = if type(mapId) == "string" then mapId else "Stage"
	end
	-- (2026-10-06) the overhead camera's stage box: the bounds, from the floors to the rooftops (geometry tops)
	local tops: { number } = {}
	for _, part in parts do
		local size, frame = part.Size, part.CFrame
		local half = (math.abs(frame.RightVector.Y) * size.X + math.abs(frame.UpVector.Y) * size.Y + math.abs(frame.LookVector.Y) * size.Z) / 2
		table.insert(tops, part.Position.Y + half)
	end
	local floorY, roofY = MapCamera.heightRange(tops)
	local stage: MapCamera.Stage? = nil
	if floorY ~= nil and roofY ~= nil then
		stage = { MinX = bounds.MinX, MaxX = bounds.MaxX, MinZ = bounds.MinZ, MaxZ = bounds.MaxZ, FloorY = floorY, RoofY = roofY }
	end
	layout = {
		Key = key,
		Map = map,
		Raster = raster,
		Projection = projection,
		Title = string.upper(title :: string),
		Pads = pads,
		Stage = stage,
	}
	local view, mini = mapView, minimap
	if view ~= nil then
		view:SetRaster(raster:CreateView(TACTICAL_VIEW))
		raster:SetViewActive(TACTICAL_VIEW, openFactor > 0 and not view:IsDiorama())
	end
	if mini ~= nil then
		mini:SetRaster(raster:CreateView(MINIMAP_VIEW))
	end
	lastVersion = -1
	log:Info("map layout %s: %dx%d px (%s)", layout.Title, projection.Width, projection.Height, raster.Mode)
end

local function pollColors(now: number)
	if now - lastColorPoll < COLOR_POLL_INTERVAL then
		return
	end
	lastColorPoll = now
	local folder = ReplicatedStorage:FindFirstChild(Keys.Instances.PaintOwnersFolder)
	local parts: { string } = {}
	if folder ~= nil then
		for _, value in folder:GetChildren() do
			if value:IsA("Color3Value") then
				table.insert(parts, value.Name .. "=" .. tostring(value.Value))
			end
		end
	end
	table.sort(parts)
	local signature = table.concat(parts, ";")
	if signature ~= colorSignature then
		colorSignature = signature
		local raster = layout.Raster
		if raster ~= nil then
			raster:InvalidateColors()
		end
	end
end

--------------------------------------------------------------------------------------------------
-- Picking a pin
--------------------------------------------------------------------------------------------------

local function isTouch(): boolean
	return InputController:GetDevice() == "Touch"
end

--[[
	(2026-10-16, Teleporting; RULES contract) Closes the map: its latch, a held peek (that key / button counts again on
	its next press), the touch MAP toggle and a DevBridge Open(true). The StageMapScreen's X, damage taken and the local
	Super Jump's launch close it.
]]
local function closeMap()
	if devOpen == true then
		devOpen = nil
	end
	InputController:Release("Map")
	InputController:SetVirtualAction("Map", false)
end

local function trySelect(index: number): boolean
	local pin = TargetPins.find(pinsResult, index)
	local view = mapView
	if pin == nil or not pin.Valid then
		play("ui_error")
		if view ~= nil then
			view:Flash(index, false)
		end
		return false
	end
	local now = os.clock()
	if now - lastSelect < MIN_PICK_INTERVAL then
		-- One pick per press, and never faster than RequestSuperJump's rate limit refills (Chat 24B, J1:
		-- the planning UI re-picked at 4/s against a 2/s bucket, so honest picks were dropped and reported).
		return false
	end
	lastSelect = now
	local request: NetTypes.SuperJumpRequest = {
		TargetKind = pin.Kind,
		TargetCombatantId = pin.CombatantId,
	}
	Net.Client.Fire(MESSAGE_REQUEST, request)
	if pinsResult.Planning then
		plannedTarget = pin.CombatantId
		plannedAliveAt = nil
	else
		pending = { SentAt = now, Index = index, TargetId = pin.CombatantId }
		setLock(true) -- freeze now; the server holds the body once the charge starts
	end
	play("ui_confirm")
	if view ~= nil then
		view:Flash(index, true)
	end
	if isTouch() then
		InputController:SetVirtualAction("Map", false) -- the touch MAP toggle closes after a pick
	end
	return true
end

local function selectHovered()
	local index = hover
	if index ~= nil and openFactor > MAP.InteractiveAt then
		trySelect(index)
	end
end

--------------------------------------------------------------------------------------------------
-- Super Jump events
--------------------------------------------------------------------------------------------------

local function releaseLocalJump(landed: boolean, landing: Vector3?)
	local jump = localJump
	localJump = nil
	pending = nil
	setLock(false)
	if jump ~= nil and jump.Phase == "Travel" then
		CameraController:SetFlightMode(false)
	end
	if landed then
		CameraController:AddShake(LAND_SHAKE)
		play("super_jump_land", landing)
	end
end

local function onJumpEvent(payload: any)
	if type(payload) ~= "table" or type(payload.CombatantId) ~= "number" or type(payload.Phase) ~= "string" then
		return
	end
	local event = payload :: SuperJumpEvent
	local markerSet = markers
	if markerSet ~= nil then
		markerSet:OnEvent(event, combatantColor(event.CombatantId))
	end
	local hooks = bridge
	if hooks ~= nil then
		hooks:NoteEvent({ CombatantId = event.CombatantId, Phase = event.Phase, To = event.To, From = event.From })
	end
	if event.CombatantId ~= CharacterController:GetCombatantId() then
		if event.Phase == "Charge" then
			play("super_jump", event.From)
		end
		return
	end
	if event.Phase == "Charge" then
		pending = nil
		plannedTarget = nil
		plannedAliveAt = nil
		localJump = { Phase = "Charge", To = event.To, LandTime = nil }
		setLock(true)
		play("super_jump", nil)
	elseif event.Phase == "Launch" then
		localJump = { Phase = "Travel", To = event.To, LandTime = event.LandTime }
		local landTime = event.LandTime
		local remaining = if landTime ~= nil then landTime - Workspace:GetServerTimeNow() else 0
		CameraController:SetFlightMode(true, event.To, math.max(0, remaining))
		-- (2026-10-16, Teleporting D2) the latched map closes into the flight (it would crane back up after the landing)
		closeMap()
	elseif event.Phase == "Land" then
		releaseLocalJump(true, event.To)
	elseif event.Phase == "Cancel" then
		local refused = pending ~= nil or (plannedTarget ~= nil and localJump == nil)
		local charging = localJump ~= nil and localJump.Phase == "Charge"
		local plan = plannedTarget ~= nil
		releaseLocalJump(false, nil)
		plannedTarget = nil
		plannedAliveAt = nil
		if refused then
			play("ui_error")
			-- (Chat 28) the server says why (SuperJumpEvent.Reason); plans keep their generic note
			local text = JumpMarkers.reasonText(event.Reason)
			if plan then
				text = text or "Super Jump plan cancelled"
			end
			if text ~= nil then
				UIController:ShowCallout("Toast", { Text = text })
			end
		elseif charging and (event.Reason == "TargetLost" or event.Reason == "TargetUntrusted") then
			-- the charge ended without a flight: the teammate was lost at the end of the charge
			play("ui_error")
			UIController:ShowCallout("Toast", { Text = JumpMarkers.reasonText(event.Reason) or "Super Jump cancelled" })
		end
	end
end

-- The server state is authoritative: leaving the SuperJump states ends the local jump.
local function onServerState(state: number)
	if localJump ~= nil and not TargetPins.isJumpState(state) then
		releaseLocalJump(false, nil)
	end
end

--------------------------------------------------------------------------------------------------
-- Frame update
--------------------------------------------------------------------------------------------------

-- (2026-10-06) The corner minimap shows on the match HUD's map card (Figma Gameplay Polishing): it is drawn
-- (and the turf raster refreshed for it) only while that card is on screen: its ScreenGui enabled and every
-- frame up to it visible (the HUD hides for the death screen, menus and the lobby).
local function minimapOnScreen(root: GuiObject): boolean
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

local function mapHeld(): boolean
	if devOpen ~= nil then
		return devOpen
	end
	local context = InputController:GetContext()
	if context == "Menu" or context == "Disabled" or GuiService.MenuIsOpen then
		return false
	end
	if CharacterController:GetRecord() == nil then
		return false
	end
	return InputController:IsDown("Map")
end

-- (2026-10-16, Teleporting D2) A latched map that can't show (the Roblox menu, no record yet) lets go of its latch, so it
-- never pops open later or keeps Fire and Look off; menus and locked phases already clear it in InputProcessor.
local function dropStuckLatch()
	if devOpen == nil and (GuiService.MenuIsOpen or CharacterController:GetRecord() == nil) and InputController:IsDown("Map") then
		InputController:Unlatch("Map")
	end
end

-- (2026-10-16, Teleporting D16) Damage taken while alive closes the open map (Fire is off in the Map context); not while
-- splatted or planning a respawn jump.
local function closeOnDamage()
	local hp = CharacterController:GetRecordAttribute(ATTR.HP)
	local value: number? = if type(hp) == "number" then hp else nil
	local previous = lastHp
	lastHp = value
	if value == nil or previous == nil or value >= previous then
		return
	end
	if openFactor > 0 and CharacterController:IsAlive() and not pinsResult.Planning then
		closeMap()
	end
end

-- (2026-10-16, Teleporting) The StageMapScreen's X (its PlayerGui copy's Screen.Close, a GuiButton) closes the map.
-- Looked up once a second, so a screen bound late or bound again gets its button connected.
local function bindCloseButton(now: number)
	if now - closeCheckedAt < 1 then
		return
	end
	closeCheckedAt = now
	local player = Players.LocalPlayer
	local playerGui = if player ~= nil then player:FindFirstChildOfClass("PlayerGui") else nil
	local screen = if playerGui ~= nil then playerGui:FindFirstChild(Keys.UiScreens.StageMapScreen) else nil
	local root = if screen ~= nil then screen:FindFirstChild("Screen") else nil
	local found = if root ~= nil then root:FindFirstChild("Close") else nil
	local button: GuiButton? = if found ~= nil and found:IsA("GuiButton") then found else nil
	if button == closeButton then
		return
	end
	local connection = closeConnection
	if connection ~= nil then
		connection:Disconnect()
	end
	closeButton, closeConnection = button, nil
	if button ~= nil then
		closeConnection = button.Activated:Connect(closeMap)
	end
end

local function hintText(): string
	local device = InputController:GetDevice()
	if pinsResult.Planning then
		return if device == "Touch"
			then "Tap a teammate to Super Jump there after respawning"
			else "Pick a teammate: you Super Jump there after respawning"
	end
	if device == "Touch" then
		return "Tap a teammate or BASE to Super Jump · tap MAP to close"
	elseif device == "Gamepad" then
		local mapKey = Glyphs.Text("Map", "Gamepad")
		return string.format("Right stick to point · A or D-pad to Super Jump · release %s to close", mapKey)
	end
	-- (2026-10-11) every teammate is a pin: keys 1..9 for as many as there are ("[1-9]"), the base on 0
	local mates = 0
	for _, pin in pinsResult.Pins do
		if pin.Kind == "Combatant" then
			mates += 1
		end
	end
	local keyed = math.clamp(mates, 1, TargetPins.KeyedTeammates)
	local first = Glyphs.Text("SuperJump1", "KeyboardMouse")
	local teamKeys = if keyed > 1
		then string.format("[%s-%s]", first, Glyphs.Text("SuperJump" .. keyed, "KeyboardMouse"))
		else string.format("[%s]", first)
	return string.format(
		"%s Super Jump to a teammate   [%s] Base   ·   point + click a pin   ·   release [%s]",
		teamKeys,
		Glyphs.Text("SuperJump" .. TargetPins.BaseIndex, "KeyboardMouse"),
		Glyphs.Text("Map", "KeyboardMouse")
	)
end

-- (Chat 39, Chat 34's request) The wave H designer StageMapScreen shows the stage title itself (StageTitle):
-- while its template exists, the map's own "STAGE MAP" kicker and title stay hidden (no second title).
local designerStageMap = false
local designerCheckedAt = -math.huge
local function hasDesignerStageMap(now: number): boolean
	if designerStageMap or now - designerCheckedAt < 1 then
		return designerStageMap
	end
	designerCheckedAt = now
	local templates = ReplicatedStorage:FindFirstChild(Keys.Instances.UiTemplates)
	designerStageMap = templates ~= nil and templates:FindFirstChild(Keys.UiScreens.StageMapScreen) ~= nil
	return designerStageMap
end

local function viewportSize(): Vector2
	local view = mapView
	if view ~= nil and view.Gui.AbsoluteSize.X > 0 then
		return view.Gui.AbsoluteSize
	end
	local camera = Workspace.CurrentCamera
	return if camera ~= nil then camera.ViewportSize else Vector2.new(1920, 1080)
end

-- (2026-10-06) The Teleporting StageMapScreen's teammate marker (the template's Screen.Marker1): while it exists the
-- map runs in diorama mode with clones of it as the pins. Looked up once a second until found.
local dioramaMarker: GuiObject? = nil
local dioramaCheckedAt = -math.huge
local function findDioramaMarker(now: number): GuiObject?
	if dioramaMarker ~= nil or now - dioramaCheckedAt < 1 then
		return dioramaMarker
	end
	dioramaCheckedAt = now
	local templates = ReplicatedStorage:FindFirstChild(Keys.Instances.UiTemplates)
	local screen = if templates ~= nil then templates:FindFirstChild(Keys.UiScreens.StageMapScreen) else nil
	local root = if screen ~= nil then screen:FindFirstChild("Screen") else nil
	local marker = if root ~= nil then root:FindFirstChild("Marker1") else nil
	if marker ~= nil and marker:IsA("GuiObject") then
		dioramaMarker = marker
	end
	return dioramaMarker
end

-- (2026-10-06) the key cap on each diorama pin: the Super Jump binding (keyboard digits, d-pad arrows), none on touch.
-- (2026-10-11) Pins 0 (the base) and 1-9 (TargetPins.actionOf); "" (no cap) where the device has no binding: teammates
-- 4-9 on a pad, every teammate after 9 (the cursor or a tap picks those)
local PAD_ARROWS: { [string]: string } = { LEFT = "←", UP = "↑", RIGHT = "→", DOWN = "↓" }
local pinKeyCache: { [string]: { [number]: string } } = {}
local function pinKeys(device: string): { [number]: string }
	local cached = pinKeyCache[device]
	if cached ~= nil then
		return cached
	end
	local keys: { [number]: string } = {}
	for index = 0, TargetPins.KeyedTeammates do
		local action = TargetPins.actionOf(index)
		if device == "Touch" or action == nil then
			keys[index] = ""
		else
			local ok, text = pcall(Glyphs.Text, action, device)
			local key = if ok and type(text) == "string" then text else ""
			keys[index] = if device == "Gamepad" then PAD_ARROWS[string.upper(key)] or key else key
		end
	end
	pinKeyCache[device] = keys
	return keys
end

-- (2026-10-06) Whose headshot a combatant's diorama pin shows: its record's AvatarUserId, else its UserId; 0 = none.
local function avatarOf(id: number): number
	local record = recordFolder(id)
	if record == nil then
		return 0
	end
	for _, name in { ATTR.AvatarUserId, ATTR.UserId } do
		local value = record:GetAttribute(name)
		if type(value) == "number" and value > 0 then
			return value
		end
	end
	return 0
end

local function cameraModeAllows(): boolean
	local ok, mode = pcall(CameraController.GetMode, CameraController)
	return ok and (mode == "Follow" or mode == "Spectate")
end

-- (2026-10-16) Back to the rest look (the map closed or the overhead shot is off).
local function resetLook()
	cameraLean = Vector2.zero
	craneSince = nil
	cameraAim = Vector2.zero
	craneTurn = nil
	if not cameraAtRest then
		cameraAtRest = true
		cameraLook = MapCamera.newLook()
		cameraGoal = MapCamera.restLook()
	end
end

-- (2026-10-16, Teleporting D13) Screen pixels (with the top inset, like the mouse) of a touch.
local function touchPoint(input: InputObject): Vector2
	return Vector2.new(input.Position.X, input.Position.Y) + GuiService:GetGuiInset()
end

-- (2026-10-16, Teleporting D3 / D13; motion v2) The look target, -1..1 each way (y down): the DevBridge cursor; on touch
-- the stage drag (V2: the drag past the slop over Look.TouchRange x the screen height, so nothing jumps; V1: the
-- finger's place); else the map cursor (mouse, stick); zero without one (the look springs back to the middle).
-- (polish) Also where it came from: "Dev", "Touch", "Pad" (the stick cursor) or "Mouse".
local function lookTargetNow(viewport: Vector2): (Vector2, string)
	if devCursor ~= nil then
		return MapCamera.lookTarget(devCursor, viewport), "Dev"
	end
	if isTouch() then
		local drag = touchLook
		if drag == nil then
			return Vector2.zero, "Touch"
		end
		local range = MapCamera.Look.TouchRange
		if range <= 0 then
			return MapCamera.lookTarget(drag.Position, viewport), "Touch"
		end
		local slop = TOUCH_DRAG_SLOP * MapCursor.pixelScale(viewport.Y)
		return MapCamera.dragTarget(drag.Start, drag.Position, slop, range * viewport.Y), "Touch"
	end
	return MapCamera.lookTarget(cursor, viewport), if InputController:GetDevice() == "Gamepad" then "Pad" else "Mouse"
end

--[[
	(polish fix round 1) How far CameraController's flight camera will have turned toward the landing by the time the
	crane is down (MapCamera.flightTurn with CameraConfig.Flight over the rest of the close): the launch's seed.
]]
local function launchTurn(gameplay: CFrame): number
	local jump = localJump
	local landing = if jump ~= nil then jump.To else nil
	if landing == nil then
		return 0
	end
	local root = CharacterController:GetRootPart()
	local from = if root ~= nil then root.Position else gameplay.Position
	local flight = CameraConfig.Flight -- read only: how the flight camera turns toward the landing
	return MapCamera.flightTurn(gameplay, from, landing, flight.YawRate, flight.MinTurnDistance, cameraK * MAP.CloseTime)
end

--[[
	(2026-10-06) The diorama's overhead camera, after CameraController set this frame's gameplay pose (this render
	step runs at Camera + 2): eased in and out with the map (its own factor eases out during the local Super Jump's
	flight), fitted to the stage for the screen's shape, leaned a touch toward the map cursor. Only in Follow /
	Spectate (cut scenes and the judge's overview keep their camera).
]]
local function stepCamera(dt: number, camera: Camera?, diorama: boolean)
	if dt ~= dt or math.abs(dt) == math.huge then
		dt = 0 -- (motion v2 polish) a NaN / inf frame time never reaches the crane, the settle or the springs
	end
	local travelling = localJump ~= nil and (localJump :: LocalJump).Phase == "Travel"
	if not travelling then
		craneLaunchSeeded = false -- (polish fix round 1) the next launch seeds its close again
		craneLaunchKept = false
	end
	if camera == nil or not diorama or not cameraModeAllows() then
		cameraK = 0
		resetLook()
		return
	end
	-- (motion v2) a hitch delays the opening crane instead of jumping it (Crane.MaxDt; V1 / Lean: uncapped). (fix round 1)
	-- It closes on the whole frame, so cameraK never trails openFactor (throttledWhileClosed)
	local craneOpen = openFactor > 0 and mapHeld() and not travelling
	local craneShown = cameraK -- (polish fix round 2) the crane the player saw last frame (the launch seed's check)
	cameraK = MapCursor.stepOpen(cameraK, craneOpen, MapCamera.craneDt(dt, craneOpen))
	local stage, projection = layout.Stage, layout.Projection
	if cameraK <= 0 or stage == nil or projection == nil then
		resetLook()
		return
	end
	local viewport = camera.ViewportSize
	if viewport.X <= 0 or viewport.Y <= 0 then
		viewport = viewportSize()
	end
	local aspect = viewport.X / math.max(1, viewport.Y)
	local key = string.format("%s|%.4f", layout.Key, aspect)
	local fit = cameraFit
	if fit == nil or key ~= cameraFitKey then
		fit = MapCamera.fit(stage, projection.Down, aspect)
		cameraFit, cameraFitKey = fit, key
		cameraRoom = MapCamera.lookRoom(fit :: MapCamera.Fit, stage) -- (motion v2) once per layout and screen shape
	end
	local pose: CFrame, look: Vector3
	if MapCamera.Look.Style == "Lean" then
		-- (rollback) the lean before 2026-10-16
		cameraLean = MapCamera.stepLean(cameraLean, MapCamera.leanTarget(cursor, viewport), dt)
		pose, look = MapCamera.pose(fit :: MapCamera.Fit, cameraLean.X, cameraLean.Y)
	else
		-- (2026-10-16, Teleporting D3 / D13 / M1) look toward the cursor or the dragging finger, on springs; the goal holds
		-- while a pick waits for the server or charges (and through the flight's hand-over). (motion v2 polish) The mouse /
		-- stick target slews (Look.Slew: a flick glides; V1 none) and a touch drag follows as it was; the pad's stick
		-- cursor is already smooth, so it drives lighter springs (Look.Pad; V1 nil = the same springs). (polish 2) The
		-- DevBridge cursor is not slewed either, and the mouse / DevBridge cursor drive Look.Mouse (MapCamera.aimFor /
		-- lookFilter; V1: every source as before)
		local target, source = lookTargetNow(viewport)
		cameraSource = source
		if pending == nil and localJump == nil then
			cameraAim = MapCamera.aimFor(source, cameraAim, target, dt)
			cameraGoal = MapCamera.lookGoal(fit :: MapCamera.Fit, cameraAim, cameraRoom)
		end
		cameraLook = MapCamera.stepLook(cameraLook, cameraGoal, dt, MapCamera.lookFilter(source))
		cameraAtRest = false
		-- (motion v2) the settle runs on frame time (a hitch can't skip it)
		if craneSince ~= nil then
			craneSince = (craneSince :: number) + math.min(dt, 0.1)
		elseif cameraK >= 1 then
			craneSince = 0
		end
		local orbit = MapCamera.craneOrbit(cameraK, craneSince)
		pose, look = MapCamera.lookPose(fit :: MapCamera.Fit, cameraLook.Pose, orbit)
	end
	-- (polish fix round 1) the Super Jump's launch closes the crane while the flight camera swings toward the landing:
	-- seed the crane's way round once so it ends where that camera will be (it spun the long way, up to ~300 degrees).
	-- V2's crane only (the "Framed" path; blend ignores the turn on the V1 / Lean look-at crane)
	if travelling and not craneLaunchSeeded and MapCamera.Crane.Path ~= "LookAt" then
		craneLaunchSeeded = true
		-- (polish fix round 2) only where the switch moves the view no faster than MapCamera.SeedSpeed this frame (the
		-- crane at the top, just off it, or nearly down): a launch mid-crane (a peek let go during the charge, damage
		-- closing the map, a launch while it still opens) keeps the crane's own way round; fix round 1 swung the view up
		-- to 180 degrees in one frame there
		local seed = MapCamera.closeTurn(camera.CFrame, pose, launchTurn(camera.CFrame))
		local way = MapCamera.seedTurn(camera.CFrame, camera.FieldOfView, pose, look, MapCursor.ease(craneShown), craneTurn, seed, dt)
		craneLaunchKept = way ~= seed
		craneTurn = way
	end
	-- (motion v2 polish) V2's crane turns once and keeps its way mid-crane (craneTurn; nil in V1 / Lean)
	local cframe, fov, turn = MapCamera.blend(camera.CFrame, camera.FieldOfView, pose, look, MapCursor.ease(cameraK), nil, craneTurn)
	craneTurn = turn
	camera.CFrame = cframe
	camera.FieldOfView = fov
end

-- (Chat 41) The designer StageMapScreen's StageTitle and PlayerList while its clone is not laid out yet (it shows a
-- frame after the map): their authored 1920 x 1080 places (the map name runs past the title frame), as fractions
-- of the screen: min x, min y, max x, max y.
local DESIGNER_TITLE = { 0.0198, 0.0306, 0.40, 0.2222 }
local DESIGNER_LIST = { 0.795, 0.0231, 0.9844, 0.3018 }

local function fractionRect(viewport: Vector2, f: { number }): Rect
	return Rect.new(viewport.X * f[1], viewport.Y * f[2], viewport.X * f[3], viewport.Y * f[4])
end

-- The rect around `object` and every GuiObject below it, relative to `origin`; nil when nothing is laid out.
local function subtreeRect(object: Instance, origin: Vector2): Rect?
	local min, max = Vector2.new(math.huge, math.huge), Vector2.new(-math.huge, -math.huge)
	for _, node in { object, table.unpack(object:GetDescendants()) } do
		if node:IsA("GuiObject") and node.AbsoluteSize.X > 0 and node.AbsoluteSize.Y > 0 then
			local position = node.AbsolutePosition - origin
			min = Vector2.new(math.min(min.X, position.X), math.min(min.Y, position.Y))
			max = Vector2.new(math.max(max.X, position.X + node.AbsoluteSize.X), math.max(max.Y, position.Y + node.AbsoluteSize.Y))
		end
	end
	return if min.X <= max.X then Rect.new(min, max) else nil
end

-- (Chat 41) seconds between reads of the designer chrome while the map shows (cached between)
local CHROME_REFRESH = 0.25
local chromeCache: MapView.HintChrome? = nil
local chromeViewport = Vector2.zero
local chromeAt = -math.huge

local function readHintChrome(viewport: Vector2): MapView.HintChrome
	local title, list = fractionRect(viewport, DESIGNER_TITLE), fractionRect(viewport, DESIGNER_LIST)
	local view = mapView
	local player = Players.LocalPlayer
	local playerGui = if player ~= nil then player:FindFirstChildOfClass("PlayerGui") else nil
	local screen = if playerGui ~= nil then playerGui:FindFirstChild(Keys.UiScreens.StageMapScreen) else nil
	local root = if screen ~= nil and screen:IsA("ScreenGui") and screen.Enabled then screen:FindFirstChild("Screen") else nil
	if root ~= nil and view ~= nil then
		local origin = view.Gui.AbsolutePosition
		local titleFrame = root:FindFirstChild("StageTitle")
		local listFrame = root:FindFirstChild("PlayerList")
		title = (if titleFrame ~= nil then subtreeRect(titleFrame, origin) else nil) or title
		list = (if listFrame ~= nil then subtreeRect(listFrame, origin) else nil) or list
	end
	return { Title = title, List = list }
end

--[[
	(Chat 41) The designer StageMapScreen's StageTitle and PlayerList (each with everything below it, in the map
	gui's pixels): MapView puts the key hint beside or below them, above the panel, instead of the bottom line
	(the match HUD's loadout / health bar and the touch buttons are at the bottom). Nil without the designer
	screen (the hint keeps its bottom line).
]]
local function designerHintChrome(viewport: Vector2): MapView.HintChrome?
	local now = os.clock()
	if not hasDesignerStageMap(now) then
		return nil
	end
	local cached = chromeCache
	if cached == nil or viewport ~= chromeViewport or now - chromeAt >= CHROME_REFRESH then
		cached = readHintChrome(viewport)
		chromeCache, chromeViewport, chromeAt = cached, viewport, now
	end
	return cached
end

local function gamepadStick(): Vector2
	local ok, states = pcall(UserInputService.GetGamepadState, UserInputService, Enum.UserInputType.Gamepad1)
	if ok and type(states) == "table" then
		for _, input in states do
			if input.KeyCode == Enum.KeyCode.Thumbstick2 then
				return Vector2.new(input.Position.X, input.Position.Y)
			end
		end
	end
	return Vector2.zero
end

local function updateCursor(dt: number, justOpened: boolean)
	if openFactor <= 0 then
		cursor = nil
		hover = nil
		return
	end
	local viewport = viewportSize()
	local device = InputController:GetDevice()
	if devCursor ~= nil then
		cursor = devCursor -- (2026-10-16) DevBridge "Cursor"
	elseif device == "KeyboardMouse" then
		cursor = UserInputService:GetMouseLocation()
	elseif device == "Gamepad" then
		local current = cursor
		if current == nil or justOpened then
			local x, y = MapCursor.startPosition(viewport.X, viewport.Y)
			current = Vector2.new(x, y)
		end
		local position = current :: Vector2
		-- (audit 2026-11-12, client_gameplay#67) at most 0.1 s of stick per frame (a hitch never throws the cursor)
		local x, y = MapCursor.stepStick(position.X, position.Y, gamepadStick(), math.min(dt, 0.1), viewport.X, viewport.Y)
		cursor = Vector2.new(x, y)
	else
		cursor = nil
	end
	local previous = hover
	if devHover ~= nil then
		hover = devHover
	else
		local position = cursor
		local view = mapView
		if position ~= nil and view ~= nil then
			local points: { MapCursor.PinPoint } = {}
			-- (2026-10-11) every pin (every teammate and the base), where its marker is drawn
			for _, pin in pinsResult.Pins do
				local x, y, visible = view:GetPinScreen(pin.Index)
				table.insert(points, { Index = pin.Index, X = x, Y = y, Visible = visible })
			end
			-- (2026-10-06) the diorama's markers are grabbed by their well, higher above the ground point
			hover = MapCursor.snap(points, position.X, position.Y, MapCursor.pixelScale(viewport.Y), view:GetGrabLift())
		else
			hover = nil
		end
	end
	if hover ~= nil and hover ~= previous and openFactor > MAP.InteractiveAt then
		play("ui_hover")
	end
end

--[[
	(2026-10-16, Teleporting D13) Touch on the open map: a finger that moves TOUCH_DRAG_SLOP px swings the look and the look
	springs back when it lifts. Only fingers on the open stage (not on a button, a menu or Roblox's GUI) and, while alive,
	right of the move stick's side (TouchConfig.Stick.SplitX: MobileController's stick) swing it. A tap still picks a pin
	(its Hit button), but a drag that began on a button never does (pinTapAllowed).
]]
local function onTouchBegan(input: InputObject, processed: boolean)
	if openFactor <= 0 or not isTouch() then
		return
	end
	local point = touchPoint(input)
	local stickSide = CharacterController:IsAlive() and point.X < viewportSize().X * TouchConfig.Stick.SplitX
	touchDrags[input] = { Start = point, Position = point, Dragging = false, Look = not processed and not stickSide, OnGui = processed }
end

local function onTouchMoved(input: InputObject)
	local drag = touchDrags[input]
	if drag == nil then
		return
	end
	drag.Position = touchPoint(input)
	if not drag.Dragging and (drag.Position - drag.Start).Magnitude >= TOUCH_DRAG_SLOP * MapCursor.pixelScale(viewportSize().Y) then
		drag.Dragging = true
		if drag.Look and touchLook == nil then
			touchLook = drag
		end
	end
end

local function onTouchEnded(input: InputObject)
	local drag = touchDrags[input]
	if drag == nil then
		return
	end
	touchDrags[input] = nil
	if drag.Dragging and drag.OnGui then
		pinDragEndedAt = os.clock()
	end
	if touchLook == drag then
		touchLook = nil
	end
end

-- (2026-10-16) Touches whose end never arrived (cancelled by the OS) stop dragging.
local function sweepTouches()
	for input in touchDrags do
		local state = input.UserInputState
		if state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
			onTouchEnded(input)
		end
	end
end

-- (2026-10-16, Teleporting D13) A pin's tap picks unless a finger that began on a button is dragging or just lifted.
local function pinTapAllowed(): boolean
	if os.clock() - pinDragEndedAt < PIN_TAP_AFTER_DRAG then
		return false
	end
	for _, drag in touchDrags do
		if drag.OnGui and drag.Dragging then
			return false
		end
	end
	return true
end

local function localRecord(localId: number?): TargetPins.Record?
	if localId == nil then
		return nil
	end
	for _, record in readRecords() do
		if record.Id == localId then
			return record
		end
	end
	return nil
end

-- Every frame, even while the closed map is throttled: landing marks, the lock release, test hooks.
local function stepEveryFrame(serverNow: number)
	local markerSet = markers
	if markerSet ~= nil then
		markerSet:Step(serverNow)
	end
	if lockHeld and pending == nil and localJump == nil then
		setLock(false)
	end
	local hooks = bridge
	if hooks ~= nil then
		hooks:Record()
	end
end

local lastFullStep = -math.huge

-- (Chat 28) True while the closed map may skip this frame's pins / raster / minimap work.
local function throttledWhileClosed(now: number): boolean
	local mini = minimap
	local interval = if mini ~= nil and mini.Root.Parent ~= nil and minimapOnScreen(mini.Root)
		then MINIMAP_STEP_INTERVAL
		else CLOSED_STEP_INTERVAL
	-- (motion v2, fix round 1) never while the crane is still raised (cameraK > 0): skipped frames would show
	-- CameraController's gameplay pose between the crane's (a strobe)
	if openFactor > 0 or cameraK > 0 or now - lastFullStep >= interval then
		return false -- cheap checks first: mapHeld() reads input state
	end
	local raster = layout.Raster
	local built = raster == nil or raster.Stats.Built -- the layout build keeps its per-frame slices
	return MapCursor.skipClosedFrame(openFactor, mapHeld(), now - lastFullStep, interval, built)
end

-- (audit 2026-11-12, shared#1) the own team's spawn pad, kept per map and team: the full step looked it up every frame
-- (MapQuery walked the whole map for it). Looked up again when the map or the team changes, when the pad left the map
-- (streamed out) and, while there is none yet (a streaming join), at most every Retry s.
local padCache: { Map: Instance?, Team: number, Pad: BasePart?, At: number, Retry: number } =
	{ Map = nil, Team = 0, Pad = nil, At = -math.huge, Retry = 1 }
local function ownSpawnPad(map: Instance?, teamId: number, now: number): BasePart?
	if map == nil or teamId == 0 then
		return nil
	end
	local pad = padCache.Pad
	if padCache.Map ~= map or padCache.Team ~= teamId
		or (pad ~= nil and not pad:IsDescendantOf(map))
		or (pad == nil and now - padCache.At >= padCache.Retry)
	then
		padCache.Map = map
		padCache.Team = teamId
		padCache.At = now
		padCache.Pad = MapQuery.getSpawnPad(map, teamId)
	end
	return padCache.Pad
end
MapController._ownSpawnPad = ownSpawnPad -- specs

local function onRenderStep(dt: number)
	local now = os.clock()
	local serverNow = Workspace:GetServerTimeNow()
	if throttledWhileClosed(now) then
		stepEveryFrame(serverNow)
		return
	end
	if next(touchDrags) ~= nil then
		sweepTouches()
	end
	lastFullStep = now
	scanRoots(now)
	pollColors(now)
	-- (2026-10-16, Teleporting D2 / D16) the X, a latch that can't show, damage taken
	bindCloseButton(now)
	dropStuckLatch()
	closeOnDamage()

	-- pins (records -> TargetPins)
	local records = readRecords()
	local localId = CharacterController:GetCombatantId()
	local map = activeMap()
	local teamId = 0
	for _, record in records do
		if record.Id == localId then
			teamId = record.TeamId
		end
	end
	local ownPad = ownSpawnPad(map, teamId, now) -- (audit 2026-11-12, shared#1) kept per map and team
	local pendingNow = pending
	if pendingNow ~= nil and now - pendingNow.SentAt > PENDING_TIMEOUT then
		pending = nil
		if localJump == nil then
			setLock(false)
		end
	end
	pinsResult = TargetPins.build({
		LocalId = localId,
		Records = records,
		HasPad = ownPad ~= nil,
		ControlsLocked = InputController:IsControlsLocked(),
		Busy = pending ~= nil or localJump ~= nil,
		Now = serverNow,
	})
	-- a plan that never started after the respawn is forgotten (the server sends a Cancel anyway)
	if plannedTarget ~= nil then
		local me = localRecord(localId)
		if me ~= nil and me.Alive then
			plannedAliveAt = plannedAliveAt or now
			if now - (plannedAliveAt :: number) > CONFIG.RespawnPlanWindow + 1 then
				plannedTarget = nil
				plannedAliveAt = nil
			end
		end
	end

	-- turf raster
	ensureLayout()
	local raster = layout.Raster
	local mini = minimap
	-- (Chat 37) with the map closed and no minimap on screen nobody sees the turf raster, so its ink refreshes
	-- wait until the map opens (they ran at 20 Hz for nothing: ~0.7-0.9 ms per frame with 16 painting
	-- combatants). The layout build keeps its slices. (2026-10-06) The HUD's map card shows the minimap again.
	local minimapShown = mini ~= nil and mini.Root.Parent ~= nil and minimapOnScreen(mini.Root)
	if raster ~= nil then
		local version = PaintController:GetVersion()
		if version ~= lastVersion then
			lastVersion = version
			raster:RequestRefresh()
		end
		if openFactor > 0 or minimapShown or mapHeld() or not raster:IsBuilt() then
			raster:Step()
		end
	end

	-- (2026-10-06) diorama mode once the designer's marker is there
	local view = mapView
	local markerTemplate = findDioramaMarker(now)
	if view ~= nil and markerTemplate ~= nil and not view:IsDiorama() then
		view:SetDiorama(markerTemplate)
		if raster ~= nil then
			raster:SetViewActive(TACTICAL_VIEW, false)
		end
	end
	local diorama = view ~= nil and view:IsDiorama()

	-- open factor
	local wasOpen = openFactor > 0
	openFactor = MapCursor.stepOpen(openFactor, mapHeld(), dt)
	local isOpen = openFactor > 0
	-- (motion v2) the cursor first, so the look follows this frame's mouse / stick (hover snaps to last frame's pins)
	updateCursor(dt, isOpen and not wasOpen)
	stepCamera(dt, Workspace.CurrentCamera, diorama)
	-- (2026-10-16, Teleporting D6) no OS arrow while the diorama map is open: MapView's ring is the cursor (InputController
	-- applies it on keyboard/mouse only; the arrow is back once the map has closed)
	InputController:SetCursorIconHidden(ICON_REASON, isOpen and diorama)
	if isOpen ~= wasOpen then
		if raster ~= nil then
			raster:SetViewActive(TACTICAL_VIEW, isOpen and not diorama)
		end
		if isOpen then
			play("ui_toggle")
		else
			devHover = nil
			table.clear(touchDrags) -- (2026-10-16) touches on the closed map are not ours
			touchLook = nil
		end
		MapController.OpenChanged:Fire(isOpen)
	end

	-- local body
	local root = CharacterController:GetRootPart()
	local selfAlive = CharacterController:IsAlive()
	local selfWorld = if root ~= nil and selfAlive then root.Position - Vector3.new(0, CharacterRig.GetFeetOffset(), 0) else nil
	local selfFacing = if root ~= nil then flatFacing(root) else nil
	local ownColor = (if localId ~= nil then combatantColor(localId) else nil) or WHITE

	local pads: { { Position: Vector3, Color: Color3 } } = {}
	for _, pad in layout.Pads do
		table.insert(pads, { Position = pad.Position, Color = teamColor(pad.TeamId) or WHITE })
	end
	local marks = if markers ~= nil then (markers :: JumpMarkers.JumpMarkers):GetMarks() else {}
	local projection = layout.Projection

	if view ~= nil and projection ~= nil and (isOpen or wasOpen) then
		local pinWorld: { [number]: Vector3 } = {}
		local pinAvatar: { [number]: number } = {}
		local plannedIndex: number? = nil
		for _, pin in pinsResult.Pins do
			if pin.Kind == "Spawn" then
				if ownPad ~= nil then
					pinWorld[pin.Index] = MapQuery.getPadTop(ownPad)
				end
			elseif pin.CombatantId ~= nil then
				local feet = feetOf(pin.CombatantId)
				if feet ~= nil then
					pinWorld[pin.Index] = feet
				end
				if pin.CombatantId == plannedTarget then
					plannedIndex = pin.Index
				end
				if diorama then
					pinAvatar[pin.Index] = avatarOf(pin.CombatantId)
				end
			end
		end
		local hovered = if hover ~= nil then TargetPins.find(pinsResult, hover) else nil
		local viewport = viewportSize()
		-- (2026-10-06) diorama: pins through the rendered (overhead) camera, as the engine projects
		local project: ((Vector3) -> (number, number, boolean))? = nil
		local camera = Workspace.CurrentCamera
		if diorama and camera ~= nil then
			local cframe, fov = camera.CFrame, camera.FieldOfView
			project = function(world: Vector3): (number, number, boolean)
				return MapCamera.toScreen(cframe, fov, viewport, world)
			end
		end
		view:Update({
			K = openFactor,
			Viewport = viewport,
			Projection = projection,
			Pins = pinsResult.Pins,
			PinWorld = pinWorld,
			SelfWorld = selfWorld,
			SelfFacing = selfFacing,
			Hover = hover,
			Cursor = cursor,
			ShowArc = hovered ~= nil and hovered.Valid and not pinsResult.Planning,
			TeamColor = ownColor,
			Marks = marks,
			Pads = pads,
			Title = layout.Title,
			Hint = if diorama then "" else hintText(),
			ShowHeader = not hasDesignerStageMap(os.clock()),
			HintChrome = if diorama then nil else designerHintChrome(viewport),
			Planning = pinsResult.Planning,
			PlannedIndex = plannedIndex,
			ServerNow = serverNow,
			Project = project,
			PinAvatar = pinAvatar,
			-- (2026-10-11) the classic pins show them too ("" hides one)
			KeyText = pinKeys(InputController:GetDevice()),
		})
	end

	if mini ~= nil and projection ~= nil and minimapShown then
		local dots: { MinimapView.Dot } = {}
		for _, record in records do
			if record.Id == localId or not record.Alive then
				continue
			end
			local ally: boolean = record.TeamId ~= 0 and record.TeamId == teamId
			local info = CharacterState.GetInfo(record.State)
			if not ally and info.Submerged then
				continue -- INKWAVE: swimming enemies are hidden
			end
			local feet = feetOf(record.Id)
			if feet ~= nil then
				-- (2026-10-19, Trythis round map) Id: MinimapView follows each marker across updates (splat X, respawn
				-- and surface pings, dive fades)
				local dot: MinimapView.Dot = { Position = feet, Color = combatantColor(record.Id), Ally = ally, Id = record.Id }
				table.insert(dots, dot)
			end
		end
		mini:Update({
			Projection = projection,
			SelfWorld = selfWorld,
			SelfFacing = selfFacing,
			TeamColor = ownColor,
			Dots = dots,
			Pads = pads,
			Marks = marks,
			ServerNow = serverNow,
		})
	end

	stepEveryFrame(serverNow)
end

--------------------------------------------------------------------------------------------------
-- Studio test bridge
--------------------------------------------------------------------------------------------------

local function snapshotPins(): { { [string]: any } }
	local list = {}
	for _, pin in pinsResult.Pins do
		local view = mapView
		local x, y, visible = 0, 0, false
		if view ~= nil then
			x, y, visible = view:GetPinScreen(pin.Index)
		end
		table.insert(list, {
			Index = pin.Index,
			Kind = pin.Kind,
			CombatantId = pin.CombatantId,
			Label = pin.Label,
			Alive = pin.Alive,
			Jumping = pin.Jumping,
			Status = pin.Status,
			Valid = pin.Valid,
			ScreenX = x,
			ScreenY = y,
			Visible = visible,
		})
	end
	return list
end

local function snapshot(): { [string]: any }
	local raster = layout.Raster
	local stats = if raster ~= nil then raster.Stats else nil
	local jump = localJump
	local mark = if markers ~= nil then #(markers :: JumpMarkers.JumpMarkers):GetMarks() else 0
	return {
		Open = openFactor > 0,
		K = openFactor,
		Hover = hover,
		Cursor = cursor,
		CanJump = pinsResult.CanJump,
		Planning = pinsResult.Planning,
		PlannedTarget = plannedTarget,
		Pins = snapshotPins(),
		Pending = pending ~= nil,
		LocalJump = if jump ~= nil then jump.Phase else nil,
		LockHeld = lockHeld,
		Marks = mark,
		Title = layout.Title,
		Raster = if stats ~= nil
			then {
				Mode = stats.Mode,
				Width = stats.Width,
				Height = stats.Height,
				Built = stats.Built,
				Refreshes = stats.Refreshes,
				PaintedPixels = stats.PaintedPixels,
				FloorPixels = stats.FloorPixels,
				GeometryPixels = stats.GeometryPixels,
				BuildMs = stats.BuildMs,
				Runs = stats.Runs,
				RunStep = stats.RunStep,
			}
			else nil,
		MinimapMounted = minimap ~= nil and (minimap :: MinimapView.MinimapView).Root.Parent ~= nil,
		-- (2026-10-06) diorama mode and its overhead camera
		Diorama = mapView ~= nil and (mapView :: MapView.MapView):IsDiorama(),
		CameraK = cameraK,
		CameraFit = if cameraFit ~= nil
			then { Distance = (cameraFit :: MapCamera.Fit).Distance, Shift = (cameraFit :: MapCamera.Fit).Shift }
			else nil,
		-- (2026-10-16, Teleporting) the look, the latch, the X, touch drags
		Look = {
			Style = MapCamera.Look.Style,
			Tuning = MapCamera.Look.Tuning, -- (motion v2) "V2" / "V1" (rollback)
			Yaw = math.deg(cameraLook.Pose.Yaw),
			Bank = math.deg(cameraLook.Pose.Bank),
			Pitch = math.deg(cameraLook.Pose.Pitch),
			Pan = cameraLook.Pose.Pan,
			Scale = cameraLook.Pose.Scale,
			GoalYaw = math.deg(cameraGoal.Yaw),
			GoalBank = math.deg(cameraGoal.Bank),
			GoalPitch = math.deg(cameraGoal.Pitch),
			Room = { Turn = cameraRoom.Turn, Pan = cameraRoom.Pan },
			CraneOrbit = math.deg(MapCamera.craneOrbit(cameraK, craneSince)),
			TouchDragging = touchLook ~= nil,
			-- (motion v2 polish) the slewed look target, its source (Pad = the lighter springs, Touch = no slew) and the
			-- crane's heading turn (degrees; the short way once settled, nil while down or in V1 / Lean)
			Aim = cameraAim,
			Source = cameraSource,
			Slew = MapCamera.Look.Slew,
			-- (polish 2) the springs this source drives: "Mouse" (Look.Mouse: the mouse, the DevBridge cursor), "Pad", "Look"
			Filter = if MapCamera.lookFilter(cameraSource) == nil
				then "Look"
				elseif MapCamera.lookFilter(cameraSource) == MapCamera.Look.Pad then "Pad"
				else "Mouse",
			CraneTurn = if craneTurn ~= nil then math.deg(craneTurn :: number) else nil,
			LaunchSeeded = craneLaunchSeeded, -- (polish fix round 1) this launch's close has its way round seeded
			LaunchKept = craneLaunchKept, -- (polish fix round 2) it came mid-crane: the crane kept its own way round
		},
		MapDown = InputController:IsDown("Map"),
		CloseButton = if closeButton ~= nil then (closeButton :: GuiButton):GetFullName() else nil,
		DevCursor = devCursor,
	}
end

local function traceSample(): { [string]: any }
	local server = CharacterController:GetRecordAttribute(ATTR.State)
	local sample: { [string]: any } = {
		Server = if type(server) == "number" and CharacterState.IsValidId(server) then CharacterState.GetName(server) else "?",
		Predicted = CharacterState.GetName(MovementController:GetState()),
		Lock = lockHeld,
		Jump = if localJump ~= nil then (localJump :: LocalJump).Phase else nil,
	}
	local movementBridge = script.Parent:FindFirstChild("MovementController")
	local devBridge = if movementBridge ~= nil then movementBridge:FindFirstChild("DevBridge") else nil
	if devBridge ~= nil and devBridge:IsA("BindableFunction") then
		local ok, state = pcall(function()
			return devBridge:Invoke("State")
		end)
		if ok and type(state) == "table" then
			sample.Locked = state.Locked
			sample.Passive = state.Passive
		end
	end
	local root = CharacterController:GetRootPart()
	if root ~= nil then
		sample.Y = math.floor(root.Position.Y * 10 + 0.5) / 10
	end
	local invulnerable = CharacterController:GetRecordAttribute(ATTR.SpawnProtected)
	sample.SpawnProtected = invulnerable == true
	-- the movement debug overlay (shown while tracing) prints the motor's hard-landing weight
	local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local overlay = if playerGui ~= nil then playerGui:FindFirstChild("InkwaveMovementDebug") else nil
	local text = if overlay ~= nil then overlay:FindFirstChild("Text") else nil
	if text ~= nil and text:IsA("TextLabel") then
		sample.HardLand = tonumber(string.match(text.Text, "hardLand%s+([%d%.]+)"))
	end
	return sample
end

--------------------------------------------------------------------------------------------------
-- Lifecycle
--------------------------------------------------------------------------------------------------

function MapController:Init()
	self.OpenChanged = Signal.new()
	Net.Client.On(MESSAGE_EVENT, onJumpEvent)
	InputController.SuperJumpTargetPressed:Connect(function(index: number)
		trySelect(index)
	end)
	CharacterController.ServerStateChanged:Connect(onServerState)
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if openFactor <= 0 then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 and not processed then
			selectHovered()
		elseif input.KeyCode == Enum.KeyCode.ButtonA then
			selectHovered()
		elseif input.UserInputType == Enum.UserInputType.Touch then
			onTouchBegan(input, processed) -- (2026-10-16, Teleporting D13)
		end
	end)
	-- (2026-10-16, Teleporting D13) touch drags on the open map swing the look
	UserInputService.InputChanged:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch then
			onTouchMoved(input)
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch then
			onTouchEnded(input)
		end
	end)
end

function MapController:Start()
	-- (teleport, 2026-10-09) the Super Jump's ink (flight trail and goo, launch, landing marker, landing splash)
	-- through ProjectileRenderer's ink VFX
	local inkEffects: JumpMarkers.Effects = {
		Carry = function(key: string, position: Vector3, color: Color3, preset: string)
			ProjectileRenderer:CarryInk(key, position, color, preset)
		end,
		Drop = function(key: string)
			ProjectileRenderer:DropInk(key)
		end,
		Drip = function(position: Vector3, velocity: Vector3, color: Color3, width: number, style: string)
			ProjectileRenderer:DripInk(position, velocity, color, width, style)
		end,
		Splat = function(position: Vector3, normal: Vector3, color: Color3, size: number)
			ProjectileRenderer:PlayImpact(position, normal, color, size)
		end,
		Ring = function(center: Vector3, radius: number, color: Color3)
			ProjectileRenderer:PlayInkRing(center, radius, color)
		end,
		Spray = function(position: Vector3, direction: Vector3, color: Color3, set: string, scale: number, range: number?)
			ProjectileRenderer:PlayInkSet(position, direction, color, set, scale, range)
		end,
		Field = function(key: string, position: Vector3, radius: number, color: Color3, preset: string)
			ProjectileRenderer:FieldInk(key, position, radius, color, preset)
		end,
		Muzzle = function(position: Vector3, direction: Vector3, color: Color3, scale: number)
			ProjectileRenderer:PlayMuzzle(position, direction, color, 1, scale)
		end,
	}
	-- (Chat 28) charge markers follow the teammate
	markers = JumpMarkers.new(feetOf, inkEffects, function(): number?
		return CharacterController:GetCombatantId()
	end)
	local minimapView = MinimapView.new()
	minimap = minimapView
	UIController:MountMinimap(minimapView.Root)
	task.defer(function()
		local player = Players.LocalPlayer
		local playerGui = player:FindFirstChildOfClass("PlayerGui") or player:WaitForChild("PlayerGui")
		mapView = MapView.new(playerGui, function(index: number)
			-- (2026-10-16, Teleporting D13) not the end of a drag that began on the pin
			if openFactor > 0 and pinTapAllowed() then
				trySelect(index)
			end
		end)
		layout.Key = "" -- rebuild so the new view gets a raster
		bridge = TestHooks.new(script, {
			State = snapshot,
			Open = function(open: boolean?)
				devOpen = open
			end,
			Hover = function(index: number?)
				devHover = index
			end,
			Select = trySelect,
			Sample = traceSample,
			Tracing = function(active: boolean)
				MovementController:SetDebugOverlay(active)
			end,
			-- (2026-10-16, Teleporting) close like the X; force the map cursor (px, nil = the device's own)
			Close = closeMap,
			Cursor = function(position: Vector2?)
				devCursor = position
			end,
		})
	end)
	RunService:BindToRenderStep(RENDER_STEP_NAME, Enum.RenderPriority.Camera.Value + 2, PerfProbe.Wrap("MapController", onRenderStep))
end

function MapController:IsOpen(): boolean
	return openFactor > 0
end

-- (2026-10-16, Teleporting; RULES contract) Closes the map (the X does): its latch, a held peek, the touch MAP toggle.
-- MapController.Close() works too.
function MapController:Close()
	closeMap()
end

-- Additive: the eased-in open factor 0..1 (HUD / FX may fade with it).
function MapController:GetOpenFactor(): number
	return openFactor
end

-- Additive: the pin under the map cursor (a teammate's 1, 2, 3 ..., the base's 0), nil if none.
function MapController:GetHoveredPin(): number?
	return hover
end

return MapController
