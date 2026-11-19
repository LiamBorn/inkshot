--!strict
--[[
	BaseFields — the team base forcefields of a map (2026-10-11, user request: "make forcefields for each base to
	actually do protect the players and also to stop bullets always ... so u cannot base camp and also not to get
	spawn killed and other team members cannot go inside your base through it"). Shared by the server and the client.
	Tunables and the map convention: Shared/Config/BaseFieldConfig.

	Map data: <map>.TeamForcefields.<TeamId>/ holds block parts (CanCollide / CanQuery / CanTouch off in the template):
	  * panels (tag BaseForcefield; any other BasePart in a team folder too): the visible field walls;
	  * zones (tag BaseZone, or named BaseZone): the protected inside of that team's base.
	The team is the part's TeamId attribute, else its team folder's TeamId attribute, else the folder's name.

	Pure geometry (specs pass their own boxes):
	  box(cframe, size, teamId, part?, blocksMovement?) -> Box      fromPart(part, teamId) -> Box
	  Collect(map) -> Fields                                        { Panels, Zones } of a map model, sorted by name
	  castBoxes(boxes, origin, displacement) -> Hit?                nearest panel crossed by the segment (a segment that
	                                                                starts inside a panel stops at once: Fraction 0)
	  contains(box, point, inset?) -> boolean                       zoneAt / teamZoneAt / enemyZoneAt(zones, ...)
	  isEnemy(fieldTeam, teamId) -> boolean                         both teams > 0 and different (FFA: never)
	  sheltered(zones, attackerTeam, victimTeam, victimPoint?, sourcePoint?) -> boolean   the damage rule
	  splatReach(spec) -> number, clipSplat(zones, teamId, spec) -> SplatSpec?            the paint rule
	The live fields of Workspace.ActiveMap (cached: re-read when the map instance changes and every RescanInterval):
	  Active() -> Fields, CastPanels(origin, displacement) -> Hit?, IsEnemyZone(teamId, point) -> boolean,
	  ZoneTeamAt(point) -> number, SetOverride(fields?) (specs: replaces the live fields; nil restores them).
	  (audit 2026-11-12, shared#14) A part added under the map's forcefield folder later (a client's streaming join)
	  re-reads them at once too.
	Everything answers "no field" while BaseFieldConfig.Enabled is false.
	Owner: base forcefields helper (2026-10-11; notes in reference/base_forcefields/CHANGES.md).
]]

local Workspace = game:GetService("Workspace")

local BaseFieldConfig = require(script.Parent.Parent.Config.BaseFieldConfig)
local PaintConfig = require(script.Parent.Parent.Config.PaintConfig)

local CONFIG = BaseFieldConfig
local ATTR = CONFIG.Attributes
local ACTIVE_MAP = "ActiveMap" -- Keys.Instances.ActiveMap
local EPSILON = 1e-9
local CLIP_MARGIN = 0.5 -- studs added to a splat's reach (record quantisation, cell centres)

export type Box = {
	Part: BasePart?,
	TeamId: number,
	CFrame: CFrame,
	Half: Vector3,
	Min: Vector3, -- world AABB (broadphase)
	Max: Vector3,
	BlocksMovement: boolean, -- panels: enemies collide with it (false: it only stops shots)
}

export type Fields = { Panels: { Box }, Zones: { Box } }

export type Hit = {
	Position: Vector3,
	Normal: Vector3,
	Instance: Instance?,
	Fraction: number, -- 0..1 along the queried segment
	TeamId: number,
}

-- A paint request (Types/Paint.SplatSpec; only the fields the clip reads).
export type SplatLike = {
	Position: Vector3,
	Radius: number,
	Stretch: number?,
	Shape: string?,
	Length: number?,
}

local BaseFields = {}

BaseFields.Config = CONFIG

local EMPTY: Fields = table.freeze({ Panels = table.freeze({}) :: { Box }, Zones = table.freeze({}) :: { Box } })
BaseFields.Empty = EMPTY

------------------------------------------------------------------------------------------------
-- Boxes
------------------------------------------------------------------------------------------------

function BaseFields.box(cframe: CFrame, size: Vector3, teamId: number, part: BasePart?, blocksMovement: boolean?): Box
	local half = size / 2
	local minV = Vector3.new(math.huge, math.huge, math.huge)
	local maxV = -minV
	for _, sx in { -1, 1 } do
		for _, sy in { -1, 1 } do
			for _, sz in { -1, 1 } do
				local corner = cframe:PointToWorldSpace(Vector3.new(sx * half.X, sy * half.Y, sz * half.Z))
				minV = minV:Min(corner)
				maxV = maxV:Max(corner)
			end
		end
	end
	return {
		Part = part,
		TeamId = teamId,
		CFrame = cframe,
		Half = half,
		Min = minV,
		Max = maxV,
		BlocksMovement = blocksMovement ~= false,
	}
end

local function wholeTeam(value: any): number?
	if type(value) == "number" and value >= 0 and value == math.floor(value) then
		return value
	end
	return nil
end

-- The team a field part belongs to: its TeamId attribute, its team folder's, else the folder's name (0 = none).
function BaseFields.teamOf(part: Instance, folder: Instance?): number
	local own = wholeTeam(part:GetAttribute(ATTR.TeamId))
	if own ~= nil then
		return own
	end
	local holder = folder or part.Parent
	if holder ~= nil then
		local folderTeam = wholeTeam(holder:GetAttribute(ATTR.TeamId))
		if folderTeam ~= nil then
			return folderTeam
		end
		local named = wholeTeam(tonumber(holder.Name))
		if named ~= nil then
			return named
		end
	end
	return 0
end

function BaseFields.isZonePart(part: Instance): boolean
	return part:HasTag(CONFIG.Tags.Zone) or part.Name == CONFIG.ZoneName
end

function BaseFields.fromPart(part: BasePart, teamId: number): Box
	return BaseFields.box(part.CFrame, part.Size, teamId, part, part:GetAttribute(ATTR.BlocksMovement) ~= false)
end

local function byName(a: Box, b: Box): boolean
	local pa, pb = a.Part, b.Part
	if pa == nil or pb == nil then
		return pa ~= nil
	end
	return pa:GetFullName() < pb:GetFullName()
end

--[[
	The panels and zones of a map model (Workspace.ActiveMap, a template or a fixture): the BaseParts under its
	TeamForcefields folder whose team is > 0. Sorted by full name.
]]
function BaseFields.Collect(map: Instance): Fields
	local folder = map:FindFirstChild(CONFIG.FolderName)
	if folder == nil then
		return EMPTY
	end
	local panels: { Box } = {}
	local zones: { Box } = {}
	local function add(part: BasePart, teamFolder: Instance?)
		local team = BaseFields.teamOf(part, teamFolder)
		if team <= 0 then
			return
		end
		if BaseFields.isZonePart(part) then
			table.insert(zones, BaseFields.fromPart(part, team))
		else
			table.insert(panels, BaseFields.fromPart(part, team))
		end
	end
	for _, child in folder:GetChildren() do
		if child:IsA("BasePart") then
			add(child, nil)
		end
		-- the team folder is the direct child of TeamForcefields (its TeamId attribute or its name)
		local teamFolder: Instance? = if child:IsA("BasePart") then nil else child
		for _, descendant in child:GetDescendants() do
			if descendant:IsA("BasePart") then
				add(descendant, teamFolder)
			end
		end
	end
	table.sort(panels, byName)
	table.sort(zones, byName)
	return { Panels = panels, Zones = zones }
end

------------------------------------------------------------------------------------------------
-- Geometry
------------------------------------------------------------------------------------------------

--[[
	Where the segment origin -> origin + displacement first enters `box`: the fraction 0..1 and the world normal of the
	face it crosses (a segment starting inside: 0 and -direction). nil when it misses.
]]
function BaseFields.segmentBox(box: Box, origin: Vector3, displacement: Vector3): (number?, Vector3?)
	local cf = box.CFrame
	local o = cf:PointToObjectSpace(origin)
	local d = cf:VectorToObjectSpace(displacement)
	local half = box.Half
	local tEnter, tExit = 0, 1
	local axis, sign = 0, 0

	local ox, dx, hx = o.X, d.X, half.X
	if math.abs(dx) < EPSILON then
		if ox < -hx or ox > hx then
			return nil, nil
		end
	else
		local t1, t2, s = (-hx - ox) / dx, (hx - ox) / dx, -1
		if t1 > t2 then
			t1, t2, s = t2, t1, 1
		end
		if t1 > tEnter then
			tEnter, axis, sign = t1, 1, s
		end
		if t2 < tExit then
			tExit = t2
		end
		if tEnter > tExit then
			return nil, nil
		end
	end

	local oy, dy, hy = o.Y, d.Y, half.Y
	if math.abs(dy) < EPSILON then
		if oy < -hy or oy > hy then
			return nil, nil
		end
	else
		local t1, t2, s = (-hy - oy) / dy, (hy - oy) / dy, -1
		if t1 > t2 then
			t1, t2, s = t2, t1, 1
		end
		if t1 > tEnter then
			tEnter, axis, sign = t1, 2, s
		end
		if t2 < tExit then
			tExit = t2
		end
		if tEnter > tExit then
			return nil, nil
		end
	end

	local oz, dz, hz = o.Z, d.Z, half.Z
	if math.abs(dz) < EPSILON then
		if oz < -hz or oz > hz then
			return nil, nil
		end
	else
		local t1, t2, s = (-hz - oz) / dz, (hz - oz) / dz, -1
		if t1 > t2 then
			t1, t2, s = t2, t1, 1
		end
		if t1 > tEnter then
			tEnter, axis, sign = t1, 3, s
		end
		if t2 < tExit then
			tExit = t2
		end
		if tEnter > tExit then
			return nil, nil
		end
	end

	if axis == 0 then
		local length = displacement.Magnitude
		return 0, if length > EPSILON then -displacement / length else Vector3.yAxis
	end
	local localNormal = if axis == 1
		then Vector3.new(sign, 0, 0)
		elseif axis == 2 then Vector3.new(0, sign, 0)
		else Vector3.new(0, 0, sign)
	return tEnter, cf:VectorToWorldSpace(localNormal)
end

--[[
	The nearest box the segment crosses (its entry point, face normal, part and team), or nil. A world-AABB test
	skips the boxes the segment's own AABB misses.
]]
function BaseFields.castBoxes(boxes: { Box }, origin: Vector3, displacement: Vector3): Hit?
	if #boxes == 0 then
		return nil
	end
	local finish = origin + displacement
	local lowX, highX = math.min(origin.X, finish.X), math.max(origin.X, finish.X)
	local lowY, highY = math.min(origin.Y, finish.Y), math.max(origin.Y, finish.Y)
	local lowZ, highZ = math.min(origin.Z, finish.Z), math.max(origin.Z, finish.Z)
	local best: Box? = nil
	local bestT = math.huge
	local bestNormal = Vector3.yAxis
	for _, box in boxes do
		local minV, maxV = box.Min, box.Max
		if highX >= minV.X and lowX <= maxV.X and highY >= minV.Y and lowY <= maxV.Y and highZ >= minV.Z and lowZ <= maxV.Z then
			local t, normal = BaseFields.segmentBox(box, origin, displacement)
			if t ~= nil and t < bestT then
				best, bestT, bestNormal = box, t, normal :: Vector3
			end
		end
	end
	if best == nil then
		return nil
	end
	local found = best :: Box
	return {
		Position = origin + displacement * bestT,
		Normal = bestNormal,
		Instance = found.Part,
		Fraction = bestT,
		TeamId = found.TeamId,
	}
end

-- Whether `point` is inside `box` shrunk by `inset` studs on every side (negative grows it).
function BaseFields.contains(box: Box, point: Vector3, inset: number?): boolean
	local p = box.CFrame:PointToObjectSpace(point)
	local half = box.Half
	local pad = inset or 0
	return math.abs(p.X) <= half.X - pad and math.abs(p.Y) <= half.Y - pad and math.abs(p.Z) <= half.Z - pad
end

-- Distance from `point` to `box` (0 inside).
function BaseFields.distanceTo(box: Box, point: Vector3): number
	local p = box.CFrame:PointToObjectSpace(point)
	local half = box.Half
	local cx = math.clamp(p.X, -half.X, half.X)
	local cy = math.clamp(p.Y, -half.Y, half.Y)
	local cz = math.clamp(p.Z, -half.Z, half.Z)
	return (p - Vector3.new(cx, cy, cz)).Magnitude
end

-- Both teams real (> 0) and different: free-for-all combatants (TeamId 0) are nobody's enemy here.
function BaseFields.isEnemy(fieldTeam: number, teamId: number): boolean
	return fieldTeam > 0 and teamId > 0 and fieldTeam ~= teamId
end

function BaseFields.zoneAt(zones: { Box }, point: Vector3, inset: number?): Box?
	for _, zone in zones do
		if BaseFields.contains(zone, point, inset) then
			return zone
		end
	end
	return nil
end

-- A zone of team `teamId` (> 0) holding `point`.
function BaseFields.teamZoneAt(zones: { Box }, teamId: number, point: Vector3, inset: number?): Box?
	if teamId <= 0 then
		return nil
	end
	for _, zone in zones do
		if zone.TeamId == teamId and BaseFields.contains(zone, point, inset) then
			return zone
		end
	end
	return nil
end

-- A zone of another team than `teamId` holding `point` (nil for teamId 0: free-for-all).
function BaseFields.enemyZoneAt(zones: { Box }, teamId: number, point: Vector3, inset: number?): Box?
	if teamId <= 0 then
		return nil
	end
	for _, zone in zones do
		if BaseFields.isEnemy(zone.TeamId, teamId) and BaseFields.contains(zone, point, inset) then
			return zone
		end
	end
	return nil
end

--[[
	The damage rule (DamageService): a hit from another team is blocked when the victim stands in a zone of its own
	team (ShelterVictims), or when its source (round origin, blast centre) lies in a zone of the attacker's own team
	and the victim is not in that same zone (ShelterShooters). Teammates and free-for-all (team 0) are never sheltered.
]]
function BaseFields.sheltered(zones: { Box }, attackerTeam: number, victimTeam: number, victimPoint: Vector3?, sourcePoint: Vector3?): boolean
	if attackerTeam <= 0 or victimTeam <= 0 or attackerTeam == victimTeam or #zones == 0 then
		return false
	end
	local damage = CONFIG.Damage
	if damage.ShelterVictims and victimPoint ~= nil and BaseFields.teamZoneAt(zones, victimTeam, victimPoint) ~= nil then
		return true
	end
	if damage.ShelterShooters and sourcePoint ~= nil then
		local zone = BaseFields.teamZoneAt(zones, attackerTeam, sourcePoint)
		if zone ~= nil and not (victimPoint ~= nil and BaseFields.contains(zone, victimPoint)) then
			return true
		end
	end
	return false
end

--[[
	How far from its centre a splat can claim a cell (TurfGrid's footprint reach, PAINT_API §3), as a 3-D distance: the
	footprint is measured on a face up to Radius from the centre.
]]
function BaseFields.splatReach(spec: SplatLike): number
	local radius = spec.Radius
	local reach: number
	if spec.Shape == "Stripe" then
		local length = spec.Length
		local halfLength = if type(length) == "number" then length * 0.5 else PaintConfig.StripeHalfLength * radius
		local halfWidth = PaintConfig.StripeHalfWidth * radius
		reach = math.sqrt(halfLength * halfLength + halfWidth * halfWidth)
			+ (PaintConfig.StripeCorner + PaintConfig.StripeExtentMargin) * radius
	else
		reach = radius * (1 + math.max(0, spec.Stretch or 0)) * PaintConfig.WobbleClip
	end
	reach = math.max(reach, radius) + 0.01
	return math.sqrt(reach * reach + radius * radius) + CLIP_MARGIN
end

--[[
	The paint rule (PaintService): `spec` painted by team `teamId` with every zone of another team out of its reach.
	Returns `spec` itself when no zone is near, a scaled copy (Radius and Length x the room left) when one is, and nil
	when nothing is left (the centre is inside the zone, or the copy is smaller than Paint.MinRadius).
]]
function BaseFields.clipSplat(zones: { Box }, teamId: number, spec: SplatLike): SplatLike?
	if teamId <= 0 or #zones == 0 then
		return spec
	end
	local reach = BaseFields.splatReach(spec)
	local room = math.huge
	for _, zone in zones do
		if BaseFields.isEnemy(zone.TeamId, teamId) then
			room = math.min(room, BaseFields.distanceTo(zone, spec.Position))
		end
	end
	if room >= reach then
		return spec
	end
	-- The reach grows linearly with the radius plus a fixed margin: scale the linear part into the room, then check
	-- (the 3-D bound is not exactly linear) and shrink a little more while it does not fit.
	local fixed = CLIP_MARGIN + 0.01
	local scale = math.max(0, room - fixed) / math.max(reach - fixed, 1e-6)
	local clipped = table.clone(spec)
	for _ = 1, 4 do
		local radius = spec.Radius * scale
		if radius < CONFIG.Paint.MinRadius then
			return nil
		end
		clipped.Radius = radius
		if type(spec.Length) == "number" then
			clipped.Length = spec.Length * scale
		end
		local fits = BaseFields.splatReach(clipped)
		if fits <= room then
			return clipped
		end
		scale *= math.max(0, room - fixed) / math.max(fits - fixed, 1e-6) * 0.98
	end
	return nil
end

------------------------------------------------------------------------------------------------
-- The live fields (Workspace.ActiveMap)
------------------------------------------------------------------------------------------------

local cache: { Map: Instance?, Fields: Fields, ReadAt: number } = { Map = nil, Fields = EMPTY, ReadAt = -math.huge }
local override: Fields? = nil
local watching = false

-- A new / removed ActiveMap is read at once (not after the rescan interval).
local function watch()
	if watching then
		return
	end
	watching = true
	-- (audit 2026-11-12, shared#14) a forcefield part that arrives after the map (streaming) re-reads the fields
	local function watchParts(map: Instance)
		map.DescendantAdded:Connect(function(descendant: Instance)
			if descendant:IsA("BasePart") then
				local folder = map:FindFirstChild(CONFIG.FolderName)
				if folder ~= nil and descendant:IsDescendantOf(folder) then
					cache.ReadAt = -math.huge
				end
			end
		end)
	end
	local function onChild(child: Instance)
		if child.Name == ACTIVE_MAP then
			cache.ReadAt = -math.huge
			if child.Parent == Workspace then
				watchParts(child)
			end
		end
	end
	Workspace.ChildAdded:Connect(onChild)
	Workspace.ChildRemoved:Connect(onChild)
	local current = Workspace:FindFirstChild(ACTIVE_MAP)
	if current ~= nil then
		watchParts(current)
	end
end

--[[
	The fields of Workspace.ActiveMap (EMPTY without a map or while BaseFieldConfig.Enabled is false; the override
	in specs), re-read when the map changes and every RescanInterval seconds (`now`: os.clock()).
]]
function BaseFields.Active(now: number?): Fields
	local forced = override
	if forced ~= nil then
		return forced
	end
	if not CONFIG.Enabled then
		return EMPTY
	end
	watch()
	local time = now or os.clock()
	local map = cache.Map
	if (map ~= nil and map.Parent ~= Workspace) or time - cache.ReadAt >= CONFIG.RescanInterval or time < cache.ReadAt then
		local found = Workspace:FindFirstChild(ACTIVE_MAP)
		cache.Map = found
		cache.ReadAt = time
		cache.Fields = if found ~= nil then BaseFields.Collect(found) else EMPTY
	end
	return cache.Fields
end

-- Specs / tools: replace the live fields (nil restores Workspace.ActiveMap's).
function BaseFields.SetOverride(fields: Fields?)
	override = fields
	cache.ReadAt = -math.huge
end

-- The nearest live panel the segment crosses (shot rule; nil while Shots.Enabled is false).
function BaseFields.CastPanels(origin: Vector3, displacement: Vector3): Hit?
	if not CONFIG.Shots.Enabled then
		return nil
	end
	local panels = BaseFields.Active().Panels
	if #panels == 0 then
		return nil
	end
	return BaseFields.castBoxes(panels, origin, displacement)
end

-- Whether `point` lies in a live zone of another team than `teamId` (shrunk by `inset`).
function BaseFields.IsEnemyZone(teamId: number, point: Vector3, inset: number?): boolean
	if teamId <= 0 then
		return false
	end
	return BaseFields.enemyZoneAt(BaseFields.Active().Zones, teamId, point, inset) ~= nil
end

-- The team of the live zone holding `point` (0 = none).
function BaseFields.ZoneTeamAt(point: Vector3): number
	local zone = BaseFields.zoneAt(BaseFields.Active().Zones, point)
	return if zone ~= nil then zone.TeamId else 0
end

return BaseFields
