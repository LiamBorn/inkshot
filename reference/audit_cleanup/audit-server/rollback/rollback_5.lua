-- audit-server rollback part 5 of 17 (2026-11-12): stores reverse jobs only, changes no script
local SS = game:GetService("ServerStorage")
local holder = SS.DevTools:FindFirstChild("AuditServerRollback")
if holder == nil then
	holder = Instance.new("Folder")
	holder.Name = "AuditServerRollback"
	holder.Archivable = false
	holder.Parent = SS.DevTools
end
local part = holder:FindFirstChild("Part5") or Instance.new("StringValue")
part.Name = "Part5"
part.Archivable = false
part.Value = [======[
return {
{ "ServerScriptService.Server.Services.RankedService", 3283511288, 701102858, {
	{ [==[⇥assertStudio("ResetSandbox")
⇥if not enabled then
⇥⇥error("RankedService:ResetSandbox: ranked is removed (RankedConfig.Enabled = false)", 2) -- (audit 2026-11-13, round 4: Remove Ranked)
⇥end
⇥if not sandbox then
]==], [==[⇥assertStudio("ResetSandbox")
⇥if not sandbox then
]==] },
	{ [==[function RankedService:RunFormationPass(): number
⇥if not enabled then
⇥⇥return 0 -- (audit 2026-11-13, round 4: Remove Ranked)
⇥end
⇥processQueue()
]==], [==[function RankedService:RunFormationPass(): number
⇥processQueue()
]==] },
	{ [==[function RankedService:LoadRecordAsync(userId: number): Record?
⇥if store == nil then
⇥⇥return nil -- (audit 2026-11-13, round 4: Remove Ranked) dormant: no store is opened
⇥end
⇥local ok, data = getStore():LoadAsync(userId)
]==], [==[function RankedService:LoadRecordAsync(userId: number): Record?
⇥local ok, data = getStore():LoadAsync(userId)
]==] },
	{ [==[function RankedService:Stop()
⇥running = false
⇥if not enabled then
⇥⇥return -- (audit 2026-11-13, round 4: Remove Ranked) dormant: nothing ran, nothing to write
⇥end
⇥local tracker = active
]==], [==[function RankedService:Stop()
⇥running = false
⇥local tracker = active
]==] },
	{ [==[function RankedService:Start()
⇥if not enabled then
⇥⇥return -- (audit 2026-11-13, round 4: Remove Ranked) dormant: no loops
⇥end
⇥running = true
]==], [==[function RankedService:Start()
⇥running = true
]==] },
	{ [==[function RankedService:Init()
⇥-- (audit 2026-11-13, round 4: Remove Ranked) removed: no store and no hooks (see the header)
⇥if not enabled then
⇥⇥log:Info("ranked is removed (RankedConfig.Enabled = false): no ranked store, queue, match or messages")
⇥⇥return
⇥end
⇥store, sandbox = createStore()
]==], [==[function RankedService:Init()
⇥store, sandbox = createStore()
]==] },
	{ [==[local function playerBlock(player: Player): string?
⇥if not enabled then
⇥⇥return REASONS.Unavailable -- (audit 2026-11-13, round 4: Remove Ranked)
⇥end
⇥local userId = player.UserId
]==], [==[local function playerBlock(player: Player): string?
⇥local userId = player.UserId
]==] },
	{ [==[local running = false
local enabled = RankedConfig.Enabled ~= false -- (audit 2026-11-13, round 4: Remove Ranked) false: dormant (see the header)
]==], [==[local running = false
]==] },
	{ [==[⇥for the ones in flight, at most RankedStop.WriteDeadline seconds, before DataService's profile saves.
⇥(audit 2026-11-13, round 4: Remove Ranked; the user: "Remove Ranked") RankedConfig.Enabled = false: dormant. Init opens no
⇥store (no sandbox, no DataStore, no profile reads) and hooks nothing (no queue join filter, no match, player or profile
⇥events), Start runs no loops and Stop has nothing to do, so no ranked session, RankedStatus or RankedLeaderboard exists;
⇥:CanQueue / :GetStatus answer RankedUnavailable, :LoadRecordAsync nil. Players' saved ranked records are not touched.
]]
]==], [==[⇥for the ones in flight, at most RankedStop.WriteDeadline seconds, before DataService's profile saves.
]]
]==] },
	{ [==[⇥⇥retryPendingWrites()
⇥end
⇥-- (audit 2026-11-13, round 4: server_match#17) the result writes still in flight, with a deadline
⇥local still = writes:Wait(RankedStop.WriteDeadline)
⇥if #still > 0 then
⇥⇥log:Warn(
⇥⇥⇥"server closing: %d ranked result write(s) still running after %s s, not waited for: %s",
⇥⇥⇥#still,
⇥⇥⇥tostring(RankedStop.WriteDeadline),
⇥⇥⇥table.concat(still, ", ")
⇥⇥)
⇥end
⇥if #pendingWrites > 0 then
⇥⇥local lost: { string } = {}
⇥⇥for _, write in pendingWrites do
⇥⇥⇥table.insert(lost, writeLabel(write))
⇥⇥end
⇥⇥log:Warn(
⇥⇥⇥"server closing: %d ranked result write(s) failed their last try and are lost: %s",
⇥⇥⇥#lost,
⇥⇥⇥table.concat(lost, ", ")
⇥⇥)
⇥end
⇥local board = ladder
]==], [==[⇥⇥retryPendingWrites()
⇥end
⇥local board = ladder
]==] },
	{ [==[-- Server shutdown. (audit 2026-11-13, round 4: server_match#17) The running ranked match is no longer dropped whole: its
-- rated players who are no longer in the server (and anyone whose reconnect grace already ran out) are rated as abandons
-- now, as when a grace runs out (RankedStop.abandonsAtStop: ResultResolver.abandonSummary, a loss with the abandon penalty,
-- written like every result). For the players still here the match is void, as before: no rating change, an unrated
-- result (Reason ServerShutdown). Failed result writes get one last try, then Stop waits for the result writes in flight,
-- at most RankedStop.WriteDeadline seconds (BindToClose's budget is shared with DataService's profile saves, which run
-- after this), and logs the ones still running or lost. Queued ladder writes get one last try. With nothing in flight
-- (ranked off: the sandbox writes at once) it does not wait.
function RankedService:Stop()
⇥running = false
⇥local tracker = active
⇥if tracker ~= nil then
⇥⇥local function isHere(userId: number): boolean
⇥⇥⇥return Players:GetPlayerByUserId(userId) ~= nil
⇥⇥end
⇥⇥local bots = if tracker.Dev then liveBots() else {}
⇥⇥for _, abandon in RankedStop.abandonsAtStop(tracker, isHere, os.clock(), bots) do
⇥⇥⇥log:Info("ranked match %s: %d left before the server closed: abandon", tracker.MatchId, abandon.UserId)
⇥⇥⇥queueWrite(abandon.UserId, abandon.Summary, infoOf(tracker))
⇥⇥end
⇥end
⇥voidActive("ServerShutdown")
]==], [==[-- Server shutdown: an unfinished ranked match is void (nobody is rated for it); queued ladder
-- writes and failed result writes get one last try. May yield briefly.
function RankedService:Stop()
⇥running = false
⇥voidActive("ServerShutdown")
]==] },
	{ [==[-- (audit 2026-11-13, round 4: server_match#17) How a result write is named in the shutdown logs: "<UserId>/<MatchId>".
local function writeLabel(write: PendingWrite): string
⇥return string.format("%d/%s", write.UserId, write.Info.MatchId)
end

-- (audit 2026-11-13, round 4: server_match#17) One attempt of a result write, in its own thread tracked in `writes`
-- until it returns: Stop waits for it, and maid:Cleanup never cancels it half-way (a retry used to run inside the retry
-- loop's thread, which Stop cancels). A failed attempt waits in pendingWrites; after 20 attempts the result is given up.
local function attemptWrite(write: PendingWrite)
⇥writes:Run(writeLabel(write), function()
⇥⇥write.Attempts += 1
⇥⇥if not writeSummary(write) then
⇥⇥⇥if write.Attempts < 20 then
⇥⇥⇥⇥table.insert(pendingWrites, write)
⇥⇥⇥else
⇥⇥⇥⇥log:Error("gave up on the ranked result of %d for match %s", write.UserId, write.Info.MatchId)
⇥⇥⇥end
⇥⇥end
⇥end)
end

local function queueWrite(userId: number, summary: RankedRecord.MatchSummary, info: MatchInfo)
⇥attemptWrite({ UserId = userId, Summary = summary, Info = info, Attempts = 0 })
end

local function retryPendingWrites()
⇥if #pendingWrites == 0 then
⇥⇥return
⇥end
⇥local batch = pendingWrites
⇥pendingWrites = {}
⇥for _, write in batch do
⇥⇥attemptWrite(write) -- (audit 2026-11-13, round 4: server_match#17) each in flight (was one after another)
⇥end
end
]==], [==[local function queueWrite(userId: number, summary: RankedRecord.MatchSummary, info: MatchInfo)
⇥local write: PendingWrite = { UserId = userId, Summary = summary, Info = info, Attempts = 0 }
⇥task.spawn(function()
⇥⇥write.Attempts += 1
⇥⇥if not writeSummary(write) then
⇥⇥⇥table.insert(pendingWrites, write)
⇥⇥end
⇥end)
end

local function retryPendingWrites()
⇥if #pendingWrites == 0 then
⇥⇥return
⇥end
⇥local batch = pendingWrites
⇥pendingWrites = {}
⇥for _, write in batch do
⇥⇥write.Attempts += 1
⇥⇥if not writeSummary(write) then
⇥⇥⇥if write.Attempts < 20 then
⇥⇥⇥⇥table.insert(pendingWrites, write)
⇥⇥⇥else
⇥⇥⇥⇥log:Error("gave up on the ranked result of %d for match %s", write.UserId, write.Info.MatchId)
⇥⇥⇥end
⇥⇥end
⇥end
end
]==] },
	{ [==[local pendingWrites: { PendingWrite } = {}
local writes = RankedStop.newWrites() -- (audit 2026-11-13, round 4: server_match#17) result writes in flight
]==], [==[local pendingWrites: { PendingWrite } = {}
]==] },
	{ [==[local RankedRecord = require(script.RankedRecord)
local RankedStop = require(script.RankedStop) -- (audit 2026-11-13, round 4: server_match#17) the shutdown logic
local RankedStore = require(script.RankedStore)
]==], [==[local RankedRecord = require(script.RankedRecord)
local RankedStore = require(script.RankedStore)
]==] },
	{ [==[⇥servers refuse ranked, exactly as before.
⇥(audit 2026-11-13, round 4: server_match#17) Server shutdown (:Stop): the running ranked match's rated players who are
⇥no longer in the server are rated as abandons, like a leave whose reconnect grace ran out (RankedService/RankedStop); for
⇥the players still here the match is void, as before. Every result write runs in its own tracked thread, and Stop waits
⇥for the ones in flight, at most RankedStop.WriteDeadline seconds, before DataService's profile saves.
]]
]==], [==[⇥servers refuse ranked, exactly as before.
]]
]==] },
	{ [==[⇥-- (audit 2026-11-13, decision 6) profile-backed: the record is read (and the ranked inbox claimed) once the profile loads
⇥maid:Add(DataService.ProfileLoaded:Connect(function(player: Player)
⇥⇥if profileBacked() ~= nil then
⇥⇥⇥loadRecord(player)
⇥⇥end
⇥end))
⇥maid:Add(PlayerUtil.onPlayerAdded(onPlayerAdded))
⇥maid:Add(PlayerUtil.onPlayerRemoving(onPlayerRemoving))
end
]==], [==[⇥maid:Add(PlayerUtil.onPlayerAdded(onPlayerAdded))
⇥maid:Add(PlayerUtil.onPlayerRemoving(onPlayerRemoving))
end
]==] },
	{ [==[⇥-- (audit 2026-11-13, decision 6) the one choice: RankedProfile.storeKind (Audit/Server/RankedProfile pins it)
⇥local kind = RankedProfile.storeKind(storage, isStudio())
⇥if kind == "Mock" then
⇥⇥-- (wave H, Chat 35) one DataStore (the profile store): ranked never opens its own stores.
⇥⇥return mock(if not storage.UseDataStores then "RankedConfig.Storage.UseDataStores is off" else "Studio: RankedConfig.Storage.StudioMode = Mock")
⇥end
⇥if kind == "Profile" then
⇥⇥-- (audit 2026-11-13, decision 6) the records live in the player profiles (profile schema v15 `Ranked`, written through
⇥⇥-- DataService:Update); no ranked DataStore is opened. One attempt per request: a profile that is not loaded here does
⇥⇥-- not load by waiting (writeSummary sends those results to the player's ranked inbox instead).
⇥⇥local access: RankedProfile.Access = {
⇥⇥⇥GetPlayer = function(userId: number): Player?
⇥⇥⇥⇥return Players:GetPlayerByUserId(userId)
⇥⇥⇥end,
⇥⇥⇥Data = DataService,
⇥⇥⇥-- the profile store DataService resolved (its global exists record and StoreService's gift inboxes live there too)
⇥⇥⇥GetStore = function(): any
⇥⇥⇥⇥local exists = DataService:GetItemExists()
⇥⇥⇥⇥return if exists ~= nil then (exists :: any):GetStore() else nil
⇥⇥⇥end,
⇥⇥⇥InboxPrefix = RankedStoreNames.ProfileInboxPrefix,
⇥⇥}
⇥⇥profileAccess = access
⇥⇥log:Info("ranked records live in the player profiles (DataService); no ranked DataStore is opened")
⇥⇥return RankedStore.new({
⇥⇥⇥Kind = "Profile",
⇥⇥⇥Backend = RankedProfile.newBackend(access),
⇥⇥⇥KeyPrefix = "", -- the key is the UserId (RankedProfile.newBackend)
⇥⇥⇥Attempts = 1,
⇥⇥⇥Log = log,
⇥⇥}),
⇥⇥⇥isStudio()
⇥end
]==], [==[⇥if not storage.UseDataStores then
⇥⇥-- (wave H, Chat 35) one DataStore (the profile store): ranked never opens its own stores.
⇥⇥return mock("RankedConfig.Storage.UseDataStores is off")
⇥end
⇥if isStudio() and storage.StudioMode == "Mock" then
⇥⇥return mock("Studio: RankedConfig.Storage.StudioMode = Mock")
⇥end
]==] },
	{ [==[local function onPlayerAdded(player: Player)
⇥-- (audit 2026-11-13, decision 6) profile-backed: a profile still loading is read on DataService.ProfileLoaded instead
⇥if profileBacked() == nil or DataService:IsLoaded(player) then
⇥⇥loadRecord(player)
⇥end
]==], [==[local function onPlayerAdded(player: Player)
⇥loadRecord(player)
]==] },
	{ [==[⇥local userId, summary, info = write.UserId, write.Summary, write.Info
⇥local seasonId = currentSeason().Id
⇥local now = unixNow()
⇥-- (audit 2026-11-13, decision 6) profile-backed: a player whose profile is not loaded and saveable on this server (they
⇥-- left, or play on another server) gets the summary in their ranked inbox, applied when their record is next loaded
⇥local backed = profileBacked()
⇥if backed ~= nil and RankedProfile.loadedPlayer(backed, userId) == nil then
⇥⇥local added, outcome = RankedProfile.addAsync(backed, userId, { At = now, Summary = summary })
⇥⇥if added then
⇥⇥⇥log:Info("ranked result of %d for match %s waits in their ranked inbox (%s)", userId, info.MatchId, outcome)
⇥⇥else
⇥⇥⇥log:Warn("ranked result of %d for match %s not put in their ranked inbox: %s (retried)", userId, info.MatchId, outcome)
⇥⇥end
⇥⇥return added
⇥end
]==], [==[⇥local userId, summary, info = write.UserId, write.Summary, write.Info
⇥local seasonId = currentSeason().Id
⇥local now = unixNow()
]==] },
	{ [==[⇥-- (audit 2026-11-13, decision 6) UseProfile opens no OrderedDataStore either (one DataStore): the ladder stays in this
⇥-- server's memory
⇥if sandbox or not RankedConfig.Storage.UseDataStores or RankedConfig.Storage.UseProfile then
]==], [==[⇥if sandbox or not RankedConfig.Storage.UseDataStores then
]==] },
	{ [==[local function ladderBudget(kind: Leaderboard.RequestKind): number
⇥if sandbox or RankedConfig.Storage.UseProfile then -- (audit 2026-11-13, decision 6) UseProfile: the ladder is in memory
]==], [==[local function ladderBudget(kind: Leaderboard.RequestKind): number
⇥if sandbox then
]==] },
	{ [==[⇥task.spawn(function()
⇥⇥local season = currentSeason()
⇥⇥-- (audit 2026-11-13, decision 6) profile-backed: results that waited in the player's ranked inbox are applied first,
⇥⇥-- each once (RankedRecord.applyMatch's MatchId check); then the record is read
⇥⇥local backed = profileBacked()
⇥⇥if backed ~= nil then
⇥⇥⇥local claimed, problem = pcall(RankedProfile.claimAsync, backed, userId, season.Id)
⇥⇥⇥if not claimed then
⇥⇥⇥⇥log:Warn("ranked inbox of %d not claimed: %s", userId, tostring(problem))
⇥⇥⇥end
⇥⇥end
⇥⇥local generation = writeGeneration[userId] or 0
]==], [==[⇥task.spawn(function()
⇥⇥local season = currentSeason()
⇥⇥local generation = writeGeneration[userId] or 0
]==] },
	{ [==[local function getStore(): RankedStore.RankedStore
⇥return store :: RankedStore.RankedStore
end

-- (audit 2026-11-13, decision 6) The profile access while the store is the profile-backed one; nil for the sandbox or the
-- ranked DataStore (also after :ResetSandbox).
local function profileBacked(): RankedProfile.Access?
⇥local current = store
⇥return if current ~= nil and current.Kind == "Profile" then profileAccess else nil
end
]==], [==[local function getStore(): RankedStore.RankedStore
⇥return store :: RankedStore.RankedStore
end
]==] },
	{ [==[local store: RankedStore.RankedStore? = nil
local sandbox = false
local profileAccess: RankedProfile.Access? = nil -- (audit 2026-11-13, decision 6) set when the store is the profile-backed one
]==], [==[local store: RankedStore.RankedStore? = nil
local sandbox = false
]==] },
	{ [==[local RankedFormer = require(script.RankedFormer)
local RankedProfile = require(script.RankedProfile) -- (audit 2026-11-13, decision 6) the profile-backed store and ranked inbox
]==], [==[local RankedFormer = require(script.RankedFormer)
]==] },
	{ [==[⇥Owner: Chat 22 (store access behind RankedConfig.Storage.UseDataStores: Chat 35).
⇥(audit 2026-11-13, decision 6, server_match#2: the proper fix) RankedConfig.Storage.UseProfile: with UseDataStores on, the
⇥records live in the player profiles (RankedService/RankedProfile: RankedStore Kind "Profile" over DataService:Update,
⇥profile schema v15 `Ranked`; no ranked DataStore, and the ladder stays in server memory). A result for a player whose
⇥profile is not loaded and saveable here (they left, or play on another server) waits in their ranked inbox (a key of the
⇥profile store, one entry per MatchId) and is applied with RankedRecord.applyMatch (MatchId check) the next time their
⇥record is loaded on any server (DataService.ProfileLoaded, the stale re-read before a ranked search). :LoadRecordAsync
⇥answers nil for a profile not loaded here. UseDataStores stays off: every server keeps the in-memory sandbox and live
⇥servers refuse ranked, exactly as before.
]]
]==], [==[⇥Owner: Chat 22 (store access behind RankedConfig.Storage.UseDataStores: Chat 35).
]]
]==] },
	{ [==[KeyPrefix = RankedStoreNames.StudioKeyPrefix, -- (audit 2026-11-12, shared#47) the Studio keys]==], [==[KeyPrefix = RankedConfig.Storage.StudioKeyPrefix,]==] },
	{ [==[KeyPrefix = if isStudio() then RankedStoreNames.StudioKeyPrefix else RankedStoreNames.KeyPrefix,]==], [==[KeyPrefix = if isStudio() then storage.StudioKeyPrefix else storage.KeyPrefix,]==] },
	{ [==[local name = if isStudio() then RankedStoreNames.StudioStoreName else RankedStoreNames.StoreName]==], [==[local name = if isStudio() then storage.StudioStoreName else storage.StoreName]==] },
	{ [==[⇥⇥⇥KeyPrefix = RankedStoreNames.StudioKeyPrefix, -- (audit 2026-11-12, shared#47) server only
]==], [==[⇥⇥⇥KeyPrefix = storage.StudioKeyPrefix,
]==] },
	{ [==[(if isStudio() then RankedStoreNames.StudioLadderPrefix else RankedStoreNames.LadderPrefix)]==], [==[(if isStudio() then config.StudioStorePrefix else config.StorePrefix)]==] },
	{ [==[local MatchTracker = require(script.MatchTracker)
local RankedStoreNames = require(script.RankedStoreNames) -- (audit 2026-11-12, shared#47) server only
]==], [==[local MatchTracker = require(script.MatchTracker)
]==] },
	{ [==[local function joinFilter(player: Player, playlist: Playlist, userIds: { number }): (boolean, string?)
⇥if playlist.Ranked ~= true then
⇥⇥return true, nil
⇥end
⇥-- (audit 2026-11-12, server_match#2) a live server whose ranked records live only in its memory (the sandbox store:
⇥-- RankedConfig.Storage.UseDataStores off) never opens a ranked search: its results could not be saved
⇥if sandbox and not isStudio() then
⇥⇥log:Info("ranked search by %d for %s refused: ranked results can't be saved on this server", player.UserId, playlist.Id)
⇥⇥return false, RankedConfig.Reasons.Unavailable
⇥end]==], [==[local function joinFilter(player: Player, playlist: Playlist, userIds: { number }): (boolean, string?)
⇥if playlist.Ranked ~= true then
⇥⇥return true, nil
⇥end]==] },
} },
{ "ServerScriptService.Server.Services.MatchmakingService.MatchVote", 2045323892, 1179794522, {
	{ [==[⇥⇥local data = current
⇥⇥if phase ~= "Voting" or data == nil or data.WinnerOptionId ~= nil then
⇥⇥⇥return false, if stopped then "Disabled" else "NotVoting"
⇥⇥end
⇥⇥-- (audit 2026-11-12, server_match#40) only the match's players vote (the state goes to them alone): a ballot from
⇥⇥-- anyone else on the server is refused
⇥⇥local listed, players = pcall(hooks.GetPlayers)
⇥⇥if not listed or type(players) ~= "table" or table.find(players, player) == nil then
⇥⇥⇥return false, "NotInMatch"
⇥⇥end
⇥⇥local resolved = MatchVote.resolve(data.Options, optionId, mapId, rules)
⇥⇥if resolved == nil then
⇥⇥⇥return false, "NotAnOption"
⇥⇥end
⇥⇥return self.SubmitVote(self :: any, player, resolved)]==], [==[⇥⇥local data = current
⇥⇥if phase ~= "Voting" or data == nil or data.WinnerOptionId ~= nil then
⇥⇥⇥return false, if stopped then "Disabled" else "NotVoting"
⇥⇥end
⇥⇥local resolved = MatchVote.resolve(data.Options, optionId, mapId, rules)
⇥⇥if resolved == nil then
⇥⇥⇥return false, "NotAnOption"
⇥⇥end
⇥⇥return self.SubmitVote(self :: any, player, resolved)]==] },
	{ [==[--[[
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
⇥⇥for _, mapId in maps do]==], [==[-- The arcade pool: every quick-play map (Catalog.GetQuickPlayMaps: real maps before test maps) that hosts a vote mode.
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
⇥⇥for _, mapId in maps do]==] },
} },
{ "ServerStorage.DevTools.MapBuilders.SpecArena", 2787940284, 3594315847, {
	{ [==[⇥⇥⇥held:SetAttribute(HOLDS, holds)
⇥⇥end
⇥end
⇥-- (audit 2026-11-12, fix 10) a run whose thread dies never calls release: this does, HoldMax later (a no-op after a
⇥-- normal release)
⇥local delay = opts.Delay
⇥if delay ~= nil then
⇥⇥delay(SpecArena.HoldMax, release)
⇥else
⇥⇥task.delay(SpecArena.HoldMax, release)
⇥end
⇥return release
end]==], [==[⇥⇥⇥held:SetAttribute(HOLDS, holds)
⇥⇥end
⇥end
end]==] },
	{ [==[⇥held:SetAttribute(HOLDS, (tonumber(held:GetAttribute(HOLDS)) or 0) + 1)
⇥held:SetAttribute(HELD_AT, now())
⇥local released = false
⇥local function release()
⇥⇥if released then]==], [==[⇥held:SetAttribute(HOLDS, (tonumber(held:GetAttribute(HOLDS)) or 0) + 1)
⇥local released = false
⇥return function()
⇥⇥if released then]==] },
	{ [==[function SpecArena.Hold(options: HoldOptions?): () -> ()
⇥local opts: HoldOptions = options or {}
⇥local now = opts.Now or os.time
⇥local maps = opts.Folder or (mapsFolder(true) :: Instance)
⇥local model = maps:FindFirstChild(MAP_ID)
⇥if model ~= nil and model:GetAttribute(HOLDS) == nil then
⇥⇥return function() end
⇥end
⇥if model ~= nil then
⇥⇥-- (audit 2026-11-12, fix 10) holds older than HoldMax, or of unknown age (a copy saved before this rule), belong to
⇥⇥-- runs that never released: they no longer count
⇥⇥local heldAt = tonumber(model:GetAttribute(HELD_AT))
⇥⇥if heldAt == nil or now() - heldAt > SpecArena.HoldMax then
⇥⇥⇥model:SetAttribute(HOLDS, 0)
⇥⇥end
⇥end
⇥if model == nil then]==], [==[function SpecArena.Hold(): () -> ()
⇥local maps = mapsFolder(true) :: Instance
⇥local model = maps:FindFirstChild(MAP_ID)
⇥if model ~= nil and model:GetAttribute(HOLDS) == nil then
⇥⇥return function() end
⇥end
⇥if model == nil then]==] },
	{ [==[local HOLDS = "SpecHolds"
local HELD_AT = "SpecHeldAt" -- (audit 2026-11-12, fix 10) when the newest hold was taken (unix seconds)
SpecArena.HoldMax = 1800 -- (audit 2026-11-12, fix 10) s a hold lives at most (a full suite takes about 6 minutes)

export type HoldOptions = {
⇥Folder: Instance?, -- where the arena lives (default ServerStorage.Maps)
⇥Now: (() -> number)?, -- unix seconds (default os.time)
⇥Delay: ((seconds: number, fn: () -> ()) -> ())?, -- default task.delay
}]==], [==[local HOLDS = "SpecHolds"]==] },
	{ [==[⇥    release removes it. A copy installed by hand (Build, no SpecHolds) is never removed by a release.
⇥    (audit 2026-11-12, fix 10) A run whose thread dies never releases, and its count used to keep the arena (and the
⇥    map vote's "SpecArena: Free For All") in the saved place for good: every hold now also releases itself HoldMax s
⇥    later, and a Hold that finds holds older than HoldMax (or of unknown age) treats them as dead. Hold(options?) takes
⇥    { Folder, Now, Delay } for specs (default ServerStorage.Maps, os.time, task.delay).]==], [==[⇥    release removes it. A copy installed by hand (Build, no SpecHolds) is never removed by a release.]==] },
} },
{ "ServerStorage.Tests.Social.MatchVote.spec", 2387793504, 3958399818, {
	{ [==[⇥⇥⇥local pool = MatchVote.arcadeCandidates(catalog, maps, MODES)
⇥⇥⇥-- CoralDocks is in the place but in no config's map list: never offered (Audit/Server/VoteMaps)
⇥⇥⇥t.expect(#pool).toBe(1)
⇥⇥⇥t.expect(pool[1].MapId).toBe("TidewaterPlaza")
⇥⇥⇥t.expect(pool[1].Modes).toEqual({ "CaptureTheFlag", "TeamDeathmatch" })
⇥⇥⇥t.expect(pool[1].DisplayName).toBe("Tidewater Plaza")]==], [==[⇥⇥⇥local pool = MatchVote.arcadeCandidates(catalog, maps, MODES)
⇥⇥⇥t.expect(#pool).toBe(2)
⇥⇥⇥t.expect(pool[1].MapId).toBe("CoralDocks")
⇥⇥⇥t.expect(pool[1].Modes).toEqual({ "TeamDeathmatch" })
⇥⇥⇥t.expect(pool[1].DisplayName).toBe("CoralDocks")
⇥⇥⇥t.expect(pool[2].Modes).toEqual({ "CaptureTheFlag", "TeamDeathmatch" })
⇥⇥⇥t.expect(pool[2].DisplayName).toBe("Tidewater Plaza")]==] },
	{ [==[⇥⇥t.it("the arcade pool: per vote mode the maps the configs list that the place has (audit 2026-11-12, fix 10)", function()
⇥⇥⇥local catalog = {
⇥⇥⇥⇥IsModeAllowed = function(modeId: string): boolean
⇥⇥⇥⇥⇥return modeId ~= "FreeForAll"
⇥⇥⇥⇥end,
⇥⇥⇥⇥GetMapsForMode = function(modeId: string): { string }]==], [==[⇥⇥t.it("the arcade pool comes from the quick-play maps of each vote mode", function()
⇥⇥⇥local catalog = {
⇥⇥⇥⇥IsModeAllowed = function(modeId: string): boolean
⇥⇥⇥⇥⇥return modeId ~= "FreeForAll"
⇥⇥⇥⇥end,
⇥⇥⇥⇥GetQuickPlayMaps = function(modeId: string): { string }]==] },
} },
}
]======]
part.Parent = holder
assert(loadstring(part.Value) ~= nil, "part does not compile")
return "stored part 5 of 17: " .. #(loadstring(part.Value) :: any)() .. " jobs"
