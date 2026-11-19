-- shared#1 (High, audit fix 7): the full step looked the own spawn pad up (a whole-map walk) every frame
return "StarterPlayer.StarterPlayerScripts.Client.Controllers.MapController", 2380569689, {
{ [==[local function onRenderStep(dt: number)
    local now = os.clock()
]==], [==[-- (audit 2026-11-12, shared#1) the own team's spawn pad, kept per map and team: the full step looked it up every frame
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
]==] },
{ [==[    local ownPad = if map ~= nil and teamId ~= 0 then MapQuery.getSpawnPad(map, teamId) else nil
    local pendingNow = pending]==], [==[    local ownPad = ownSpawnPad(map, teamId, now) -- (audit 2026-11-12, shared#1) kept per map and team
    local pendingNow = pending]==] },
}
