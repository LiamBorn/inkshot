-- shared#13 (+ shared#1's server side): getTagged cached per map and tag while the map is in the DataModel
return "ReplicatedStorage.Shared.Maps.MapQuery", 3137896032, {
{ [==[    Results are sorted by full name so every caller sees a deterministic order. Intended users:
    MapService / SpawnService / ObjectiveService / BotService / tactical map, and the map tools.
    Owner: Chat 16.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
]==], [==[    Results are sorted by full name so every caller sees a deterministic order. Intended users:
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
]==] },
{ [==[local function expectInstance(value: any, functionName: string, label: string)
    if typeof(value) ~= "Instance" then
        error(string.format("MapQuery.%s: %s must be an Instance", functionName, label), 3)
    end
end

--[[
    Every descendant of `map` carrying `tag`, sorted by full name.
]]
function MapQuery.getTagged(map: Instance, tag: string): { Instance }
    expectInstance(map, "getTagged", "map")
    if type(tag) ~= "string" then
        error("MapQuery.getTagged: tag must be a string", 2)
    end
    local found: { Instance } = {}
    for _, descendant in map:GetDescendants() do
        if descendant:HasTag(tag) then
            table.insert(found, descendant)
        end
    end
    table.sort(found, byFullName)
    return found
end
]==], [==[local function expectInstance(value: any, functionName: string, label: string)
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
]==] },
}
