--!strict
--[[
	MapQuery — finds the tagged pieces of one map model (spawn pads, kill volumes, bounds, objective
	markers, bot nodes, paint surfaces) without CollectionService:GetTagged, so it works the same on
	Workspace.ActiveMap, on ServerStorage.Maps templates and on unparented fixtures.

	Results are sorted by full name so every caller sees a deterministic order. Intended users:
	MapService / SpawnService / ObjectiveService / BotService / tactical map, and the map tools.
	Owner: Chat 16.

	(audit 2026-11-12, shared#13) getTagged (and every getter built on it) is cached per map and tag while the map is
	inside the DataModel (Workspace.ActiveMap, ServerStorage.Maps templates): a repeat query checks its few results
	instead of walking every descendant and sorting. An entry is used only while the tag's count in the place
	(CollectionService) is unchanged and every cached instance still carries the tag inside the map; a descendant added
	to the map clears the map's entries (that signal is deferred: a tagged instance moved in from elsewhere in the place
	shows from the next resumption on), and a map that left the DataModel is dropped. Maps outside the DataModel
	(unparented fixtures) are walked every time, as before. Callers always get a new array. A rename inside a cached
	map does not re-sort it.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local MapConventions = require(script.Parent.MapConventions)

local TAGS = Keys.Tags
local MARKER = Keys.MarkerAttributes

local MapQuery = {}

export type Rect = {
	MinX: number,
	MaxX: number,
	MinY: number,
	MaxY: number,
	MinZ: number,
	MaxZ: number,
	Center: Vector3,
	Size: Vector3,
}

local function byFullName(a: Instance, b: Instance): boolean
	return a:GetFullName() < b:GetFullName()
end

local function expectInstance(value: any, functionName: string, label: string)
	if typeof(value) ~= "Instance" then
		error(string.format("MapQuery.%s: %s must be an Instance", functionName, label), 3)
	end
end

-- (audit 2026-11-12, shared#13) the cache: per map (in the DataModel) and tag
local CACHE_MAPS = 16 -- more cached maps than this at once: the cache starts over (templates + the active map are fewer)
type TagEntry = { List: { Instance }, Count: number }
type MapEntry = { Tags: { [string]: TagEntry }, Added: RBXScriptConnection }
local cache: { [Instance]: MapEntry } = {}
local cacheStats: { [string]: number } = { Maps = 0, Walks = 0, Hits = 0 }

local function walkTagged(map: Instance, tag: string): { Instance }
	cacheStats.Walks += 1
	local found: { Instance } = {}
	for _, descendant in map:GetDescendants() do
		if descendant:HasTag(tag) then
			table.insert(found, descendant)
		end
	end
	table.sort(found, byFullName)
	return found
end

local function dropMap(map: Instance)
	local entry = cache[map]
	if entry ~= nil then
		cache[map] = nil
		cacheStats.Maps -= 1
		entry.Added:Disconnect()
	end
end

local function mapEntry(map: Instance): MapEntry
	local entry = cache[map]
	if entry ~= nil then
		return entry
	end
	for other in cache do
		if not other:IsDescendantOf(game) then
			dropMap(other) -- a map that left the DataModel (an old ActiveMap)
		end
	end
	if cacheStats.Maps >= CACHE_MAPS then
		for other in cache do
			dropMap(other)
		end
	end
	local tags: { [string]: TagEntry } = {}
	local created: MapEntry = {
		Tags = tags,
		Added = map.DescendantAdded:Connect(function()
			table.clear(tags)
		end),
	}
	cache[map] = created
	cacheStats.Maps += 1
	return created
end

local function stillTagged(list: { Instance }, map: Instance, tag: string): boolean
	for _, instance in list do
		if instance.Parent == nil or not instance:HasTag(tag) or not instance:IsDescendantOf(map) then
			return false
		end
	end
	return true
end

--[[
	Every descendant of `map` carrying `tag`, sorted by full name (a new array each call).
]]
function MapQuery.getTagged(map: Instance, tag: string): { Instance }
	expectInstance(map, "getTagged", "map")
	if type(tag) ~= "string" then
		error("MapQuery.getTagged: tag must be a string", 2)
	end
	if not map:IsDescendantOf(game) then
		dropMap(map)
		return walkTagged(map, tag)
	end
	local count = #CollectionService:GetTagged(tag)
	local entry = mapEntry(map)
	local known = entry.Tags[tag]
	if known ~= nil and known.Count == count and stillTagged(known.List, map, tag) then
		cacheStats.Hits += 1
		return table.clone(known.List)
	end
	local found = walkTagged(map, tag)
	entry.Tags[tag] = { List = table.clone(found), Count = count }
	return found
end

-- (audit 2026-11-12) specs and tools: the cache's counters ({ Maps, Walks, Hits }) and a way to empty it
function MapQuery._cacheStats(): { [string]: number }
	return table.clone(cacheStats)
end
function MapQuery._clearCache()
	for map in cache do
		dropMap(map)
	end
end

--[[
	Every BasePart descendant of `map` carrying `tag`, sorted by full name.
]]
function MapQuery.getTaggedParts(map: Instance, tag: string): { BasePart }
	local parts: { BasePart } = {}
	for _, instance in MapQuery.getTagged(map, tag) do
		if instance:IsA("BasePart") then
			table.insert(parts, instance)
		end
	end
	return parts
end

--[[
	A marker's world position: BasePart.Position or Attachment.WorldPosition.
]]
function MapQuery.getMarkerPosition(marker: Instance): Vector3?
	expectInstance(marker, "getMarkerPosition", "marker")
	if marker:IsA("BasePart") then
		return marker.Position
	elseif marker:IsA("Attachment") then
		return marker.WorldPosition
	end
	return nil
end

--[[
	A marker's integer TeamId attribute (0 when absent or not a whole number >= 0).
]]
function MapQuery.getTeamId(marker: Instance): number
	expectInstance(marker, "getTeamId", "marker")
	local value = marker:GetAttribute(MARKER.TeamId)
	if type(value) == "number" and value >= 0 and value == math.floor(value) then
		return value
	end
	return 0
end

--[[
	SpawnPoint pads grouped by TeamId (0 = any team / free-for-all).
]]
function MapQuery.getSpawnPads(map: Instance): { [number]: { BasePart } }
	local byTeam: { [number]: { BasePart } } = {}
	for _, pad in MapQuery.getTaggedParts(map, TAGS.SpawnPoint) do
		local teamId = MapQuery.getTeamId(pad)
		local list = byTeam[teamId]
		if list == nil then
			list = {}
			byTeam[teamId] = list
		end
		table.insert(list, pad)
	end
	return byTeam
end

--[[
	The team's spawn pad (the first by name when a map has several).
]]
function MapQuery.getSpawnPad(map: Instance, teamId: number): BasePart?
	local list = MapQuery.getSpawnPads(map)[teamId]
	return if list then list[1] else nil
end

--[[
	The point a combatant stands on: the centre of the pad's top face.
]]
function MapQuery.getPadTop(pad: BasePart): Vector3
	if typeof(pad) ~= "Instance" or not pad:IsA("BasePart") then
		error("MapQuery.getPadTop: pad must be a BasePart", 2)
	end
	return pad.Position + pad.CFrame.UpVector * (pad.Size.Y / 2)
end

--[[
	The MapBounds part (the first by name if a map has several).
]]
function MapQuery.getBoundsPart(map: Instance): BasePart?
	return MapQuery.getTaggedParts(map, TAGS.MapBounds)[1]
end

--[[
	The world AABB of the MapBounds part: the playable volume.
]]
function MapQuery.getBounds(map: Instance): Rect?
	local part = MapQuery.getBoundsPart(map)
	if part == nil then
		return nil
	end
	local cf, size = part.CFrame, part.Size
	local minV = Vector3.new(math.huge, math.huge, math.huge)
	local maxV = -minV
	for _, sx in { -0.5, 0.5 } do
		for _, sy in { -0.5, 0.5 } do
			for _, sz in { -0.5, 0.5 } do
				local corner = cf:PointToWorldSpace(size * Vector3.new(sx, sy, sz))
				minV = minV:Min(corner)
				maxV = maxV:Max(corner)
			end
		end
	end
	return {
		MinX = minV.X,
		MaxX = maxV.X,
		MinY = minV.Y,
		MaxY = maxV.Y,
		MinZ = minV.Z,
		MaxZ = maxV.Z,
		Center = (minV + maxV) / 2,
		Size = maxV - minV,
	}
end

--[[
	Every KillVolume part in the map.
]]
function MapQuery.getKillVolumes(map: Instance): { BasePart }
	return MapQuery.getTaggedParts(map, TAGS.KillVolume)
end

--[[
	True when `position` is inside one of the given kill volumes (oriented box test).
]]
function MapQuery.isInKillVolume(volumes: { BasePart }, position: Vector3): boolean
	if typeof(position) ~= "Vector3" then
		error("MapQuery.isInKillVolume: position must be a Vector3", 2)
	end
	for _, volume in volumes do
		local offset = volume.CFrame:PointToObjectSpace(position)
		local half = volume.Size / 2
		if math.abs(offset.X) <= half.X and math.abs(offset.Y) <= half.Y and math.abs(offset.Z) <= half.Z then
			return true
		end
	end
	return false
end

--[[
	ObjectiveMarker instances (BaseParts or Attachments).
]]
function MapQuery.getObjectiveMarkers(map: Instance): { Instance }
	return MapQuery.getTagged(map, TAGS.ObjectiveMarker)
end

--[[
	BotNode instances (BaseParts or Attachments).
]]
function MapQuery.getBotNodes(map: Instance): { Instance }
	return MapQuery.getTagged(map, TAGS.BotNode)
end

--[[
	A direct child folder of the map by its convention name (MapConventions.Folders).
]]
function MapQuery.getFolder(map: Instance, folderName: string): Instance?
	expectInstance(map, "getFolder", "map")
	return map:FindFirstChild(folderName)
end

--[[
	The map's collidable level pieces: every BasePart under the Geometry folder.
]]
function MapQuery.getGeometryParts(map: Instance): { BasePart }
	expectInstance(map, "getGeometryParts", "map")
	local parts: { BasePart } = {}
	local folder = map:FindFirstChild(MapConventions.Folders.Geometry)
	if folder then
		for _, descendant in folder:GetDescendants() do
			if descendant:IsA("BasePart") then
				table.insert(parts, descendant)
			end
		end
	end
	table.sort(parts, byFullName)
	return parts
end

return MapQuery
