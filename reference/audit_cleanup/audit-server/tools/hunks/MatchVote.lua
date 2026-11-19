-- path: ServerScriptService.Server.Services.MatchmakingService.MatchVote
-- High #6 (audit fix 10): the arcade vote's maps come from the configs' map lists, never from the Maps folder.
return {
	{ [==[-- The arcade pool: every quick-play map (Catalog.GetQuickPlayMaps: real maps before test maps) that hosts a vote mode.
function MatchVote.arcadeCandidates(catalog: any, mapService: any?, voteModes: { string }): { Candidate }
⇥local byMap: { [string]: Candidate } = {}
⇥local order: { string } = {}
⇥for _, modeId in voteModes do
⇥⇥if type(catalog.IsModeAllowed) == "function" and catalog.IsModeAllowed(modeId) ~= true then
⇥⇥⇥continue
⇥⇥end
⇥⇥local ok, maps = pcall(catalog.GetQuickPlayMaps, modeId)
⇥⇥if not ok or type(maps) ~= "table" then
⇥⇥⇥continue
⇥⇥end
⇥⇥for _, mapId in maps do]==], [==[--[[
⇥(audit 2026-11-12, fix 10) The maps the configs list for `modeId`: the mode's arcade playlist's MapPool when it has one
⇥(QuickFreeForAll: TestingMap), else every RotationConfig map that hosts the mode. Never "whatever is in
⇥ServerStorage.Maps": a test run's SpecArena (a test map hosting every mode) was offered as "SpecArena: Free For All".
]]
function MatchVote.listedMaps(modeId: string): { string }
⇥local list: { string } = {}
⇥local queueId = MatchVote.arcadePlaylistFor(modeId)
⇥local playlist = if queueId ~= nil then QueueConfig.Playlists[queueId] else nil
⇥local pool = if playlist ~= nil then playlist.MapPool else nil
⇥if type(pool) == "table" and #pool > 0 then
⇥⇥for _, mapId in pool do
⇥⇥⇥if type(mapId) == "string" and table.find(list, mapId) == nil then
⇥⇥⇥⇥table.insert(list, mapId)
⇥⇥⇥end
⇥⇥end
⇥⇥return list
⇥end
⇥for _, entry in RotationConfig.Maps do
⇥⇥if table.find(entry.Modes, modeId) ~= nil and table.find(list, entry.MapId) == nil then
⇥⇥⇥table.insert(list, entry.MapId)
⇥⇥end
⇥end
⇥return list
end

local function isTestMap(mapService: any?, mapId: string): boolean
⇥if mapService == nil or type(mapService.GetMapInfo) ~= "function" then
⇥⇥return false
⇥end
⇥local ok, info = pcall(mapService.GetMapInfo, mapService, mapId)
⇥return ok and type(info) == "table" and info.IsTestMap == true
end

-- The arcade pool, per vote mode: the maps the configs list for it (MatchVote.listedMaps) that the place has and that
-- support the mode (Catalog.GetMapsForMode), real maps before test maps (Catalog.GetQuickPlayMaps' rule: TestingMap, a
-- test map, still hosts free-for-all because no real map does). (audit 2026-11-12, fix 10: was every quick-play map in
-- ServerStorage.Maps.)
function MatchVote.arcadeCandidates(catalog: any, mapService: any?, voteModes: { string }): { Candidate }
⇥local byMap: { [string]: Candidate } = {}
⇥local order: { string } = {}
⇥for _, modeId in voteModes do
⇥⇥if type(catalog.IsModeAllowed) == "function" and catalog.IsModeAllowed(modeId) ~= true then
⇥⇥⇥continue
⇥⇥end
⇥⇥local ok, present = pcall(catalog.GetMapsForMode, modeId)
⇥⇥if not ok or type(present) ~= "table" then
⇥⇥⇥continue
⇥⇥end
⇥⇥local kept: { string } = {}
⇥⇥local real: { string } = {}
⇥⇥for _, mapId in MatchVote.listedMaps(modeId) do
⇥⇥⇥if table.find(present, mapId) ~= nil then
⇥⇥⇥⇥table.insert(kept, mapId)
⇥⇥⇥⇥if not isTestMap(mapService, mapId) then
⇥⇥⇥⇥⇥table.insert(real, mapId)
⇥⇥⇥⇥end
⇥⇥⇥end
⇥⇥end
⇥⇥local maps = if #real > 0 then real else kept
⇥⇥for _, mapId in maps do]==] },
}
