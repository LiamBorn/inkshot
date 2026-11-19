--!strict
--[[
	SpecArena — the specs' greybox arena, built from code on demand (DevTools only, NOT a map of the game).

	(2026-10-18, user request: "Remove the map Test Arena"; reference/remove_test_arena) This was
	MapBuilders/TestArena, whose output was saved as ServerStorage.Maps.TestArena and doubled as the boot map. That
	model is gone from the place. The same arena (same pieces, base forcefields and flag bases: checked part by part
	against the old model, 114 instances, 0 differences) is now made for test runs only, as ServerStorage.Maps.SpecArena:
	  * SpecArena.Hold() -> release: TestRunner holds it for every run (Edit and Play) and Bootstrap's DevBridge
	    "RunTests" for the whole run, where it is also MatchService's lobby map (MatchService:SetLobbyMapOverride),
	    so the live specs find it loaded when the paused rotation hands them an idle MatchService. Holders are
	    counted on the model (attribute SpecHolds), so FreshRequire copies and the live VM share the count; the last
	    release removes it. A copy installed by hand (Build, no SpecHolds) is never removed by a release.
	    (audit 2026-11-12, fix 10) A run whose thread dies never releases, and its count used to keep the arena (and the
	    map vote's "SpecArena: Free For All") in the saved place for good: every hold now also releases itself HoldMax s
	    later, and a Hold that finds holds older than HoldMax (or of unknown age) treats them as dead. Hold(options?) takes
	    { Folder, Now, Delay } for specs (default ServerStorage.Maps, os.time, task.delay).
	  * SpecArena.Make() -> Model: a fresh, unparented arena (PaintVisualHarness uses it directly).
	  * SpecArena.Build() -> string: installs it as ServerStorage.Maps.SpecArena by hand (replaces one there).

	Layout (map authoring conventions in Documentation/PAINT_API.md §Map authoring): floors/walls tagged
	PaintSurface, two SpawnPoint pads (TeamId 1 and 2), a KillVolume below and a MapBounds volume. The layout is one
	half plus its 180-degree rotation, so both teams get an identical field (the INKWAVE stage convention).
	Contains every surface the core chats need: open floor, climbable walls of several heights, a
	low wall for ledge pops, walkable ramps, a raised centre and raised base platforms.
	Chat 06B fixtures (both halves, NoPaint, floating so the floor's paint cells are untouched):
	a low gap (a slab 3 studs above the floor: squids slip under, kids are blocked), a grate platform
	(tag Grate, top 4 studs up: kids jump on and stand, squids fall through, shots and ink pass) and
	a rail (tag Rail, 0.6 wide, top 2 studs up: kids cannot walk through it but can balance on it).
	Capture the Flag bases (Chat 09B): SpecArena.AddFlagBases(model) (called by Make) and
	SpecArena.InstallFlagBases() (adds them to an installed copy in place). Base forcefields: MapBuilders/
	BaseForcefields plan "SpecArena" (called by Make).
	Owner: Chat 00 (fixture). Production maps are Chat 16's.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local BaseForcefields = require(script.Parent.BaseForcefields)
local FlagConfig = require(game:GetService("ServerScriptService").Server.Services.ObjectiveService.FlagConfig) -- (audit 2026-11-13, round 4: shared#37) server only

local TAGS = Keys.Tags
local PAINT = Keys.PaintAttributes
local MARKER = Keys.MarkerAttributes
local MAP = Keys.MapAttributes

local FLOOR_COLOR = Color3.fromRGB(206, 209, 216)
local WALL_COLOR = Color3.fromRGB(168, 174, 186)
local BLOCK_COLOR = Color3.fromRGB(186, 190, 200)
local PAD_COLOR = Color3.fromRGB(44, 42, 56)
local GRATE_COLOR = Color3.fromRGB(92, 98, 112)

type PieceSpec = {
	Name: string,
	Kind: "Block" | "Wedge",
	Size: Vector3,
	Position: Vector3,
	Yaw: number?, -- degrees
	Color: Color3,
	PaintFaces: string?, -- nil = every face except Bottom
	Paint: boolean?, -- default true (PaintSurface); false tags NoPaint (Chat 06B fixtures)
	Tag: string?, -- extra CollectionService tag (Keys.Tags.Grate / Rail)
	Material: Enum.Material?,
	Transparency: number?,
}

-- One half of the arena (south side, z < 0). The other half is its 180-degree rotation.
local HALF: { PieceSpec } = {
	{ Name = "EndWall", Kind = "Block", Size = Vector3.new(136, 24, 4), Position = Vector3.new(0, 12, -98), Color = WALL_COLOR, PaintFaces = "Back" },
	-- Both side walls are listed: the 180-degree copy of a west piece lands on the east side.
	{ Name = "SideWallWest", Kind = "Block", Size = Vector3.new(4, 24, 96), Position = Vector3.new(-66, 12, -48), Color = WALL_COLOR, PaintFaces = "Right" },
	{ Name = "SideWallEast", Kind = "Block", Size = Vector3.new(4, 24, 96), Position = Vector3.new(66, 12, -48), Color = WALL_COLOR, PaintFaces = "Left" },
	-- WedgePart slopes rise toward the part's +Z (Back); for wedges the "Top" face is the slope.
	{ Name = "CenterRamp", Kind = "Wedge", Size = Vector3.new(12, 16, 32), Position = Vector3.new(0, 8, -28), Color = BLOCK_COLOR, PaintFaces = "Top" },
	{ Name = "CoverBlock", Kind = "Block", Size = Vector3.new(8, 6, 8), Position = Vector3.new(-24, 3, -40), Color = BLOCK_COLOR },
	{ Name = "LongCover", Kind = "Block", Size = Vector3.new(16, 6, 4), Position = Vector3.new(22, 3, -52), Color = BLOCK_COLOR },
	{ Name = "ClimbWall", Kind = "Block", Size = Vector3.new(32, 20, 4), Position = Vector3.new(-36, 10, -70), Color = WALL_COLOR },
	{ Name = "LowWall", Kind = "Block", Size = Vector3.new(16, 4, 4), Position = Vector3.new(20, 2, -24), Color = BLOCK_COLOR },
	{ Name = "BasePlatform", Kind = "Block", Size = Vector3.new(24, 8, 16), Position = Vector3.new(40, 4, -76), Color = BLOCK_COLOR },
	{ Name = "BaseRamp", Kind = "Wedge", Size = Vector3.new(8, 8, 16), Position = Vector3.new(40, 4, -60), Yaw = 180, Color = BLOCK_COLOR, PaintFaces = "Top" },
	-- Chat 06B fixtures. LowGap: underside 3 studs above the floor (squid 2.2 fits, kid 5.8 does not).
	{ Name = "LowGap", Kind = "Block", Size = Vector3.new(12, 4, 8), Position = Vector3.new(-50, 5, -30), Color = BLOCK_COLOR, Paint = false },
	-- GratePlatform: top 4 studs up (a kid jumps on), 3.6 studs of clearance under it (squids only).
	{ Name = "GratePlatform", Kind = "Block", Size = Vector3.new(12, 0.4, 12), Position = Vector3.new(-50, 3.8, -52), Color = GRATE_COLOR, Paint = false, Tag = TAGS.Grate, Material = Enum.Material.DiamondPlate, Transparency = 0.35 },
	-- Rail: 0.6 wide, 1.5 .. 2 studs up (blocks a kid's body from 1.4 up; a kid can balance on its top).
	{ Name = "Rail", Kind = "Block", Size = Vector3.new(0.6, 0.5, 16), Position = Vector3.new(48, 1.75, -34), Color = GRATE_COLOR, Paint = false, Tag = TAGS.Rail, Material = Enum.Material.Metal },
}

-- Pieces that exist once (on the symmetry axis).
local SINGLES: { PieceSpec } = {
	{ Name = "Floor", Kind = "Block", Size = Vector3.new(128, 4, 192), Position = Vector3.new(0, -2, 0), Color = FLOOR_COLOR, PaintFaces = "Top" },
	{ Name = "CenterTower", Kind = "Block", Size = Vector3.new(24, 16, 24), Position = Vector3.new(0, 8, 0), Color = WALL_COLOR },
}

local function rotated180(spec: PieceSpec): PieceSpec
	return {
		Name = spec.Name,
		Kind = spec.Kind,
		Size = spec.Size,
		Position = Vector3.new(-spec.Position.X, spec.Position.Y, -spec.Position.Z),
		Yaw = (spec.Yaw or 0) + 180,
		Color = spec.Color,
		PaintFaces = spec.PaintFaces,
		Paint = spec.Paint,
		Tag = spec.Tag,
		Material = spec.Material,
		Transparency = spec.Transparency,
	}
end

local function makePart(spec: PieceSpec, suffix: string, parent: Instance): BasePart
	local part: BasePart = if spec.Kind == "Wedge" then Instance.new("WedgePart") else Instance.new("Part")
	part.Name = spec.Name .. suffix
	part.Size = spec.Size
	part.CFrame = CFrame.new(spec.Position) * CFrame.Angles(0, math.rad(spec.Yaw or 0), 0)
	part.Anchored = true
	part.Material = spec.Material or Enum.Material.SmoothPlastic
	part.Transparency = spec.Transparency or 0
	part.Color = spec.Color
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if spec.Paint == false then
		-- Grates/rails need no NoPaint (they are never inked), other fixtures are explicitly un-inkable.
		if spec.Tag == nil then
			CollectionService:AddTag(part, TAGS.NoPaint)
		end
	else
		part:SetAttribute(PAINT.PaintFaces, spec.PaintFaces or "Top,Front,Back,Left,Right")
		CollectionService:AddTag(part, TAGS.PaintSurface)
	end
	if spec.Tag ~= nil then
		CollectionService:AddTag(part, spec.Tag)
	end
	part.Parent = parent
	return part
end

local function makeMarker(name: string, size: Vector3, position: Vector3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = CFrame.new(position)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Parent = parent
	return part
end


local SpecArena = {}

--[[
	Chat 09B — Capture the Flag bases (MAP_AUTHORING.md §10): one FlagBase ObjectiveMarker per team
	in the Objectives folder, on the open floor 22 studs in front of each pad (the same point as
	ObjectiveService's spawn-pad fallback, so the Capture the Flag specs keep their numbers), mirrored
	with swapped TeamId. Kept apart from the fixture tables above; also usable on an installed map.
]]
local FLAG_BASES = table.freeze({
	{ ObjectiveId = "Flag1", TeamId = 1, Position = Vector3.new(0, 0.5, -62) },
	{ ObjectiveId = "Flag2", TeamId = 2, Position = Vector3.new(0, 0.5, 62) },
})
local FLAG_BASE_KIND = FlagConfig.MarkerKind -- "FlagBase"
local FLAG_BASE_SIZE = Vector3.new(4, 1, 4)

-- Adds (or replaces) the FlagBase markers of `model`; returns how many it placed.
function SpecArena.AddFlagBases(model: Model): number
	local folder = model:FindFirstChild(Keys.MapFolders.Objectives)
	if folder == nil then
		local created = Instance.new("Folder")
		created.Name = Keys.MapFolders.Objectives
		created.Parent = model
		folder = created
	end
	for _, child in (folder :: Instance):GetChildren() do
		if child:GetAttribute(MARKER.ObjectiveKind) == FLAG_BASE_KIND then
			child:Destroy()
		end
	end
	for _, base in FLAG_BASES do
		local marker = makeMarker(base.ObjectiveId, FLAG_BASE_SIZE, base.Position, folder :: Instance)
		marker:SetAttribute(MARKER.ObjectiveId, base.ObjectiveId)
		marker:SetAttribute(MARKER.ObjectiveKind, FLAG_BASE_KIND)
		marker:SetAttribute(MARKER.TeamId, base.TeamId)
		CollectionService:AddTag(marker, TAGS.ObjectiveMarker)
	end
	return #FLAG_BASES
end

local MAP_ID = "SpecArena"
local DISPLAY_NAME = "Spec Arena"
local HOLDS = "SpecHolds"
local HELD_AT = "SpecHeldAt" -- (audit 2026-11-12, fix 10) when the newest hold was taken (unix seconds)
SpecArena.HoldMax = 1800 -- (audit 2026-11-12, fix 10) s a hold lives at most (a full suite takes about 6 minutes)

export type HoldOptions = {
	Folder: Instance?, -- where the arena lives (default ServerStorage.Maps)
	Now: (() -> number)?, -- unix seconds (default os.time)
	Delay: ((seconds: number, fn: () -> ()) -> ())?, -- default task.delay
}

SpecArena.MapId = MAP_ID

local function mapsFolder(create: boolean): Instance?
	local maps = ServerStorage:FindFirstChild(Keys.Instances.MapsFolder)
	if maps == nil and create then
		local folder = Instance.new("Folder")
		folder.Name = Keys.Instances.MapsFolder
		folder.Parent = ServerStorage
		maps = folder
	end
	return maps
end

--[[
	Adds the FlagBase markers to the installed ServerStorage.Maps.SpecArena in place, without
	rebuilding it (other chats' fixtures stay untouched).
]]
function SpecArena.InstallFlagBases(): string
	local maps = mapsFolder(false)
	local map = if maps then maps:FindFirstChild(MAP_ID) else nil
	if map == nil or not map:IsA("Model") then
		return "SpecArena is not installed: run SpecArena.Build() first"
	end
	local count = SpecArena.AddFlagBases(map)
	return string.format("Added %d FlagBase marker(s) to %s", count, map:GetFullName())
end

-- A fresh arena, not parented anywhere: geometry, spawn pads, volumes, flag bases and the base forcefields.
function SpecArena.Make(): Model
	local model = Instance.new("Model")
	model.Name = MAP_ID
	model:SetAttribute(MAP.DisplayName, DISPLAY_NAME)
	model:SetAttribute(MAP.SupportedModes, "*")
	model:SetAttribute(MAP.MaxPlayers, 8)
	model:SetAttribute(MAP.IsTestMap, true)

	local geometry = Instance.new("Folder")
	geometry.Name = "Geometry"
	geometry.Parent = model

	for _, spec in SINGLES do
		makePart(spec, "", geometry)
	end
	for _, spec in HALF do
		makePart(spec, "_South", geometry)
		makePart(rotated180(spec), "_North", geometry)
	end

	local spawns = Instance.new("Folder")
	spawns.Name = "Spawns"
	spawns.Parent = model
	for teamId, z in { [1] = -84, [2] = 84 } do
		local pad = Instance.new("Part")
		pad.Name = "SpawnPad_Team" .. teamId
		pad.Size = Vector3.new(16, 1, 16)
		-- Pads face the arena centre (their LookVector points at z = 0): team 1 looks +Z, team 2 looks -Z.
		pad.CFrame = CFrame.new(0, 0.5, z) * CFrame.Angles(0, if teamId == 1 then math.pi else 0, 0)
		pad.Anchored = true
		pad.Material = Enum.Material.SmoothPlastic
		pad.Color = PAD_COLOR
		pad.TopSurface = Enum.SurfaceType.Smooth
		pad:SetAttribute(MARKER.TeamId, teamId)
		CollectionService:AddTag(pad, TAGS.SpawnPoint)
		pad.Parent = spawns
	end

	local volumes = Instance.new("Folder")
	volumes.Name = "Volumes"
	volumes.Parent = model
	CollectionService:AddTag(makeMarker("KillVolume", Vector3.new(512, 8, 512), Vector3.new(0, -40, 0), volumes), TAGS.KillVolume)
	CollectionService:AddTag(makeMarker("MapBounds", Vector3.new(136, 64, 200), Vector3.new(0, 28, 0), volumes), TAGS.MapBounds)
	SpecArena.AddFlagBases(model)
	BaseForcefields.Install(model, nil, { Replace = true })

	model.PrimaryPart = geometry:FindFirstChild("Floor") :: BasePart
	return model
end

-- Installs a fresh arena as ServerStorage.Maps.SpecArena by hand (replacing one there). Test runs use Hold.
function SpecArena.Build(): string
	local maps = mapsFolder(true) :: Instance
	local existing = maps:FindFirstChild(MAP_ID)
	if existing then
		existing:Destroy()
	end
	local model = SpecArena.Make()
	model.Parent = maps
	return string.format("Built %s with %d instances", model:GetFullName(), #model:GetDescendants())
end

--[[
	Makes sure ServerStorage.Maps.SpecArena exists until the returned function is called (idempotent). The holders
	are counted on the model (SpecHolds), so a FreshRequire copy and the live VM share them; the last release removes
	the arena. A copy that was there without SpecHolds (installed by hand) stays and is never counted.
]]
function SpecArena.Hold(options: HoldOptions?): () -> ()
	local opts: HoldOptions = options or {}
	local now = opts.Now or os.time
	local maps = opts.Folder or (mapsFolder(true) :: Instance)
	local model = maps:FindFirstChild(MAP_ID)
	if model ~= nil and model:GetAttribute(HOLDS) == nil then
		return function() end
	end
	if model ~= nil then
		-- (audit 2026-11-12, fix 10) holds older than HoldMax, or of unknown age (a copy saved before this rule), belong to
		-- runs that never released: they no longer count
		local heldAt = tonumber(model:GetAttribute(HELD_AT))
		if heldAt == nil or now() - heldAt > SpecArena.HoldMax then
			model:SetAttribute(HOLDS, 0)
		end
	end
	if model == nil then
		local made = SpecArena.Make()
		made:SetAttribute(HOLDS, 0)
		made.Parent = maps
		model = made
	end
	local held = model :: Instance
	held:SetAttribute(HOLDS, (tonumber(held:GetAttribute(HOLDS)) or 0) + 1)
	held:SetAttribute(HELD_AT, now())
	local released = false
	local function release()
		if released then
			return
		end
		released = true
		if held.Parent == nil then
			return
		end
		local holds = (tonumber(held:GetAttribute(HOLDS)) or 1) - 1
		if holds <= 0 then
			held:Destroy()
		else
			held:SetAttribute(HOLDS, holds)
		end
	end
	-- (audit 2026-11-12, fix 10) a run whose thread dies never calls release: this does, HoldMax later (a no-op after a
	-- normal release)
	local delay = opts.Delay
	if delay ~= nil then
		delay(SpecArena.HoldMax, release)
	else
		task.delay(SpecArena.HoldMax, release)
	end
	return release
end

return SpecArena
