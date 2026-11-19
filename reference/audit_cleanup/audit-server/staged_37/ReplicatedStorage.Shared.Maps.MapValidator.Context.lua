--!strict
--[[
	MapValidator/Context — the shared state every rule group reads: the map's parts sorted into
	roles, their exact shapes, a spatial index over the collidable pieces, resolved options, the
	issue list and the statistics. Rule modules only append issues through Context.report.
	Owner: Chat 16.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local MapConventions = require(ReplicatedStorage.Shared.Maps.MapConventions) -- (audit 2026-11-13, round 4: shared#37) server only
local MapGeometry = require(ReplicatedStorage.Shared.Maps.MapGeometry) -- (audit 2026-11-13, round 4: shared#37) server only
local MapInfo = require(ReplicatedStorage.Shared.Maps.MapInfo) -- (audit 2026-11-13, round 4: shared#37) server only
local MapQuery = require(ReplicatedStorage.Shared.Maps.MapQuery) -- (audit 2026-11-13, round 4: shared#37) server only
local MapSpatialIndex = require(ReplicatedStorage.Shared.Maps.MapSpatialIndex) -- (audit 2026-11-13, round 4: shared#37) server only

type Shape = MapGeometry.Shape

local TAGS = Keys.Tags
local FOLDERS = MapConventions.Folders

local Context = {}

export type Severity = "Error" | "Warning"

export type Issue = {
	Rule: string,
	Severity: Severity,
	Message: string,
	Path: string?,
}

export type Options = {
	TeamCount: number?, -- teams that need a spawn pad (default 2; 0 = free-for-all map)
	RequireSymmetry: boolean?, -- default: TeamCount >= 2
	Strict: boolean?, -- design rules are errors (default: not IsTestMap)
	CheckReachability: boolean?, -- default true
	CountCells: boolean?, -- count live (non-dead) paint cells, default true
	GridStep: number?, -- reachability grid step override
	SymmetryCenter: Vector3?, -- default: centre of MapBounds (else the model's origin)
}

export type ResolvedOptions = {
	TeamCount: number,
	RequireSymmetry: boolean,
	Strict: boolean,
	CheckReachability: boolean,
	CountCells: boolean,
	GridStep: number?,
}

-- "Field" (2026-10-11, base forcefields): a part of the TeamForcefields folder (panels and zones; BaseFieldRules)
export type Role = "Geometry" | "Spawn" | "KillVolume" | "Bounds" | "Objective" | "BotNode" | "Decor" | "Field" | "Other"

export type PartInfo = {
	Part: BasePart,
	Path: string, -- path relative to the map ("Geometry.MainDeck")
	Role: Role,
	Shape: Shape,
	Solid: boolean, -- CanCollide: stands, blocks and buries paint
	SolidIndex: number, -- index in Context.Solids (0 when not solid)
}

export type Stats = {
	Parts: number,
	GeometryParts: number,
	SolidParts: number,
	DecorParts: number,
	PaintSurfaces: number,
	PaintFaces: number,
	PaintCells: number,
	TurfCells: number, -- scoreable cells (dead cells excluded when CountCells)
	WallCells: number,
	DeadCells: number,
	SpawnPads: number,
	KillVolumes: number,
	ObjectiveMarkers: number,
	BotNodes: number,
	BoundsSize: Vector3?,
	WalkableNodes: number,
	ReachableNodes: number,
	GrateParts: number, -- Chat 06B: parts tagged Grate or Rail
	DurationMs: number,
}

export type Context = {
	Map: Instance,
	Info: MapInfo.Info,
	InfoProblems: { MapInfo.Problem },
	Options: ResolvedOptions,
	Parts: { PartInfo },
	ByPart: { [BasePart]: PartInfo },
	Solids: { PartInfo },
	SolidIndex: MapSpatialIndex.Index,
	Geometry: { PartInfo },
	SpawnPads: { PartInfo },
	KillVolumes: { PartInfo },
	BoundsParts: { PartInfo },
	Bounds: MapQuery.Rect?,
	Center: Vector3,
	Issues: { Issue },
	Stats: Stats,
}

local function relativePath(map: Instance, instance: Instance): string
	local parts: { string } = {}
	local current: Instance? = instance
	while current and current ~= map do
		table.insert(parts, 1, current.Name)
		current = current.Parent
	end
	return table.concat(parts, ".")
end

local function roleOf(map: Instance, part: BasePart): Role
	if part:HasTag(TAGS.SpawnPoint) then
		return "Spawn"
	elseif part:HasTag(TAGS.KillVolume) then
		return "KillVolume"
	elseif part:HasTag(TAGS.MapBounds) then
		return "Bounds"
	elseif part:HasTag(TAGS.ObjectiveMarker) then
		return "Objective"
	elseif part:HasTag(TAGS.BotNode) then
		return "BotNode"
	end
	local geometry = map:FindFirstChild(FOLDERS.Geometry)
	if geometry and part:IsDescendantOf(geometry) then
		return "Geometry"
	end
	local decor = map:FindFirstChild(FOLDERS.Decor)
	if decor and part:IsDescendantOf(decor) then
		return "Decor"
	end
	local fields = map:FindFirstChild(FOLDERS.TeamForcefields)
	if fields and part:IsDescendantOf(fields) then
		return "Field"
	end
	return "Other"
end

--[[
	Appends an issue. `instance` (optional) is shown as a map-relative path.
]]
function Context.report(ctx: Context, rule: string, severity: Severity, message: string, instance: Instance?)
	table.insert(ctx.Issues, {
		Rule = rule,
		Severity = severity,
		Message = message,
		Path = if instance then relativePath(ctx.Map, instance) else nil,
	})
end

--[[
	Design-rule severity: an error on production maps (Strict), a warning on test maps.
]]
function Context.designSeverity(ctx: Context): Severity
	return if ctx.Options.Strict then "Error" else "Warning"
end

--[[
	The first solid (other than `exclude`) that strictly contains `point`, or nil.
]]
function Context.solidAt(ctx: Context, point: Vector3, exclude: BasePart?, pad: number?): PartInfo?
	local excludeIndex = 0
	if exclude then
		local info = ctx.ByPart[exclude]
		excludeIndex = if info then info.SolidIndex else 0
	end
	local found = MapSpatialIndex.findContaining(ctx.SolidIndex, point, pad or -0.01, excludeIndex)
	return if found ~= 0 then ctx.Solids[found] else nil
end

--[[
	Collects every BasePart of the map with its role and shape.
]]
function Context.new(map: Instance, options: Options?): Context
	local opts: Options = options or {}
	local info, infoProblems = MapInfo.read(map)
	local teamCount = opts.TeamCount or 2
	local resolved: ResolvedOptions = {
		TeamCount = teamCount,
		RequireSymmetry = if opts.RequireSymmetry == nil then teamCount >= 2 else opts.RequireSymmetry,
		Strict = if opts.Strict == nil then not info.IsTestMap else opts.Strict,
		CheckReachability = opts.CheckReachability ~= false,
		CountCells = opts.CountCells ~= false,
		GridStep = opts.GridStep,
	}

	local parts: { PartInfo } = {}
	local byPart: { [BasePart]: PartInfo } = {}
	local solids: { PartInfo } = {}
	local shapes: { Shape } = {}
	local descendants = map:GetDescendants()
	table.sort(descendants, function(a: Instance, b: Instance)
		return a:GetFullName() < b:GetFullName()
	end)
	for _, descendant in descendants do
		if not descendant:IsA("BasePart") then
			continue
		end
		local part = descendant :: BasePart
		local entry: PartInfo = {
			Part = part,
			Path = relativePath(map, part),
			Role = roleOf(map, part),
			Shape = MapGeometry.fromPart(part),
			Solid = part.CanCollide,
			SolidIndex = 0,
		}
		if entry.Solid then
			table.insert(solids, entry)
			table.insert(shapes, entry.Shape)
			entry.SolidIndex = #solids
		end
		table.insert(parts, entry)
		byPart[part] = entry
	end

	local function withRole(role: Role): { PartInfo }
		local list: { PartInfo } = {}
		for _, entry in parts do
			if entry.Role == role then
				table.insert(list, entry)
			end
		end
		return list
	end

	local bounds = MapQuery.getBounds(map)
	local center = opts.SymmetryCenter
		or (if bounds then Vector3.new(bounds.Center.X, 0, bounds.Center.Z) else Vector3.zero)

	return {
		Map = map,
		Info = info,
		InfoProblems = infoProblems,
		Options = resolved,
		Parts = parts,
		ByPart = byPart,
		Solids = solids,
		SolidIndex = MapSpatialIndex.new(shapes),
		Geometry = withRole("Geometry"),
		SpawnPads = withRole("Spawn"),
		KillVolumes = withRole("KillVolume"),
		BoundsParts = withRole("Bounds"),
		Bounds = bounds,
		Center = center,
		Issues = {},
		Stats = {
			Parts = #parts,
			GeometryParts = 0,
			SolidParts = #solids,
			DecorParts = 0,
			PaintSurfaces = 0,
			PaintFaces = 0,
			PaintCells = 0,
			TurfCells = 0,
			WallCells = 0,
			DeadCells = 0,
			SpawnPads = 0,
			KillVolumes = 0,
			ObjectiveMarkers = 0,
			BotNodes = 0,
			BoundsSize = if bounds then bounds.Size else nil,
			WalkableNodes = 0,
			ReachableNodes = 0,
			GrateParts = 0,
			DurationMs = 0,
		},
	}
end

return Context
