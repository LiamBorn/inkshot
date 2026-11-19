-- audit-server rollback part 10 of 17 (2026-11-12): stores reverse jobs only, changes no script
local SS = game:GetService("ServerStorage")
local holder = SS.DevTools:FindFirstChild("AuditServerRollback")
if holder == nil then
	holder = Instance.new("Folder")
	holder.Name = "AuditServerRollback"
	holder.Archivable = false
	holder.Parent = SS.DevTools
end
local part = holder:FindFirstChild("Part10") or Instance.new("StringValue")
part.Name = "Part10"
part.Archivable = false
part.Value = [======[
return {
{ "ServerScriptService.Server.Services.BotService", 118444804, 4177584493, {
	{ [==[function BotService:_SetGoal(combatantId: CombatantId, position: Vector3, hold: number?)
⇥assert(RunService:IsStudio(), "BotService:_SetGoal is a spec hook (Studio only)") -- (audit 2026-11-12, server_match#54)
]==], [==[function BotService:_SetGoal(combatantId: CombatantId, position: Vector3, hold: number?)
]==] },
	{ [==[⇥⇥if fill == nil or currentFill ~= fill or not MatchPhases.IsLive(matchPhase()) then
⇥⇥⇥return
⇥⇥end
⇥⇥-- (audit 2026-11-12, server_match#11) a human may have taken the slot during the delay: re-count the match (the
⇥⇥-- count and capacity onCombatantAdded uses) and add no bot when it is full again
⇥⇥local settings = MatchService:GetMatchSettings()
⇥⇥if settings ~= nil then
⇥⇥⇥local capacity = capacityFor(settings)
⇥⇥⇥local participants = 0
⇥⇥⇥for _, other in CharacterService:GetCombatants() do
⇥⇥⇥⇥if MatchService:IsInMatch(other.Id) then
⇥⇥⇥⇥⇥participants += 1
⇥⇥⇥⇥end
⇥⇥⇥end
⇥⇥⇥if participants >= capacity then
⇥⇥⇥⇥log:Info("backfill skipped: the match is full again (%d of %d)", participants, capacity)
⇥⇥⇥⇥return
⇥⇥⇥end
⇥⇥end
⇥⇥spawnManaged(teamId, fill.Difficulty, true)]==], [==[⇥⇥if fill == nil or currentFill ~= fill or not MatchPhases.IsLive(matchPhase()) then
⇥⇥⇥return
⇥⇥end
⇥⇥spawnManaged(teamId, fill.Difficulty, true)]==] },
} },
{ "ServerScriptService.Server.Services.MatchmakingService.MatchReconnect", 1917953974, 3177349269, {
	{ [==[⇥function registry.ForgetAsync(_self: MatchReconnect, userIds: { number }, matchId: string?)
⇥⇥for _, userId in userIds do
⇥⇥⇥pcall(function()
⇥⇥⇥⇥-- (audit 2026-11-12, server_match#3) with a matchId only that match's record goes: a player who moved on to
⇥⇥⇥⇥-- another match keeps the record that sends them back to it
⇥⇥⇥⇥if matchId ~= nil then
⇥⇥⇥⇥⇥local value = map():GetAsync(tostring(userId))
⇥⇥⇥⇥⇥if type(value) ~= "table" or value.MatchId ~= matchId then
⇥⇥⇥⇥⇥⇥return
⇥⇥⇥⇥⇥end
⇥⇥⇥⇥end
⇥⇥⇥⇥map():RemoveAsync(tostring(userId))
⇥⇥⇥end)
⇥⇥end
⇥end]==], [==[⇥function registry.ForgetAsync(_self: MatchReconnect, userIds: { number })
⇥⇥for _, userId in userIds do
⇥⇥⇥pcall(function()
⇥⇥⇥⇥map():RemoveAsync(tostring(userId))
⇥⇥⇥end)
⇥⇥end
⇥end]==] },
	{ [==[⇥ForgetAsync: (self: MatchReconnect, userIds: { number }, matchId: string?) -> (),]==], [==[⇥ForgetAsync: (self: MatchReconnect, userIds: { number }) -> (),]==] },
} },
{ "ServerStorage.Tests.Social.Teleport.spec", 271478674, 2729925417, {
	{ [==[⇥⇥⇥-- (audit 2026-11-12, server_match#3) records of this match (M14): the end clean-up only removes those
⇥⇥⇥reconnect2:RememberAsync({ 1, 2, 3 }, { MatchId = "M14", PlaceId = MATCH_PLACE, AccessCode = "mock-access-1" })]==], [==[⇥⇥⇥reconnect2:RememberAsync({ 1, 2, 3 }, info)]==] },
} },
{ "ServerScriptService.Server.Services.RankedService.ResultResolver", 2682823554, 2365902931, {
	{ [==[⇥⇥⇥GainFactor = if flaggedTeams[teamId] or flaggedSelf then 0 else 1,]==], [==[⇥⇥⇥GainFactor = if flaggedTeams[teamId] then 0 else 1,]==] },
	{ [==[⇥⇥-- (audit 2026-11-12, server_match#16) a flagged player is rated too: no gain (below), a full loss
⇥⇥local flaggedSelf = tracker.Flagged[userId] ~= nil
⇥⇥local teamId = member.TeamId
⇥⇥local outcome: RankedRecord.Outcome = if winner.Kind == "Draw" then "Draw" elseif winnerTeam == teamId then "Win" else "Loss"
⇥⇥local ownMean, oppMean, oppRd = sides(tracker, teamId, bots, cfg)
⇥⇥local lossFactor = 1
⇥⇥if (tracker.AbandonTeams[teamId] or 0) > 0 and forgiven(tracker, userId, teamId) then
⇥⇥⇥lossFactor = cfg.Abandon.TeammateLossForgiveness
⇥⇥end
⇥⇥if flaggedWinner and winnerTeam ~= teamId then
⇥⇥⇥lossFactor = 0
⇥⇥end
⇥⇥if flaggedSelf then
⇥⇥⇥lossFactor = 1
⇥⇥end]==], [==[⇥⇥if tracker.Flagged[userId] ~= nil then
⇥⇥⇥skipped[userId] = "Excluded"
⇥⇥⇥continue
⇥⇥end
⇥⇥local teamId = member.TeamId
⇥⇥local outcome: RankedRecord.Outcome = if winner.Kind == "Draw" then "Draw" elseif winnerTeam == teamId then "Win" else "Loss"
⇥⇥local ownMean, oppMean, oppRd = sides(tracker, teamId, bots, cfg)
⇥⇥local lossFactor = 1
⇥⇥if (tracker.AbandonTeams[teamId] or 0) > 0 then
⇥⇥⇥lossFactor = cfg.Abandon.TeammateLossForgiveness
⇥⇥end
⇥⇥if flaggedWinner and winnerTeam ~= teamId then
⇥⇥⇥lossFactor = 0
⇥⇥end]==] },
	{ [==[-- (audit 2026-11-12, server_match#15) Whether `userId`'s loss is forgiven for an abandoning teammate: one of the
-- team's abandoners must be outside this player's party (no party on either side counts as outside).
local function forgiven(tracker: MatchTracker.MatchTracker, userId: number, teamId: number): boolean
⇥local party = tracker.Roster[userId].PartyId
⇥for _, otherId in tracker:GetUserIds() do
⇥⇥local other = tracker.Roster[otherId]
⇥⇥if otherId ~= userId and other.TeamId == teamId and tracker:GetPresence(otherId) == "Abandoned" then
⇥⇥⇥if party == nil or other.PartyId ~= party then
⇥⇥⇥⇥return true
⇥⇥⇥end
⇥⇥end
⇥end
⇥return false
end

local function unrated(tracker: MatchTracker.MatchTracker, reason: string): Resolution]==], [==[local function unrated(tracker: MatchTracker.MatchTracker, reason: string): Resolution]==] },
	{ [==[⇥  * players SecurityService put at an excluded level (Ignore/Kick) during the match gain nothing but
⇥    still take a full loss (audit 2026-11-12, server_match#16: raising one's own suspicion must not dodge
⇥    a defeat); their team gains nothing and, if their team won, the other team loses nothing;
⇥  * abandoners were already rated (loss + penalty) when their grace ran out and are skipped;
⇥    their teammates' losses are reduced by Abandon.TeammateLossForgiveness (audit 2026-11-12,
⇥    server_match#15: only teammates outside the abandoner's party: a premade can't rotate a quitter).]==], [==[⇥  * players SecurityService put at an excluded level (Ignore/Kick) during the match get no
⇥    change; their team gains nothing and, if their team won, the other team loses nothing;
⇥  * abandoners were already rated (loss + penalty) when their grace ran out and are skipped;
⇥    their teammates' losses are reduced by Abandon.TeammateLossForgiveness.]==] },
} },
{ "ServerStorage.Tests.Ranked.MatchResolution.spec", 213944365, 1635669927, {
	{ [==[⇥⇥⇥t.expect(ResultResolver.abandonSummary(match, 99)).toBeNil()
⇥⇥end)

⇥⇥-- (audit 2026-11-12, server_match#15) a premade can't rotate a quitter to halve its losses
⇥⇥t.it("forgives only teammates outside the abandoner's party", function()
⇥⇥⇥local roster = {}
⇥⇥⇥for userId = 1, 8 do
⇥⇥⇥⇥table.insert(roster, {
⇥⇥⇥⇥⇥UserId = userId,
⇥⇥⇥⇥⇥TeamId = if userId <= 4 then 1 else 2,
⇥⇥⇥⇥⇥Rating = if userId <= 4 then 1600 else 1400,
⇥⇥⇥⇥⇥Rd = 100,
⇥⇥⇥⇥⇥PartyId = if userId == 5 or userId == 6 then "P1" else nil,
⇥⇥⇥⇥})
⇥⇥⇥end
⇥⇥⇥local match = MatchTracker.new({
⇥⇥⇥⇥MatchId = "M1",
⇥⇥⇥⇥QueueId = "RankedTurfWar",
⇥⇥⇥⇥ModeId = "TurfWar",
⇥⇥⇥⇥SeasonId = 1,
⇥⇥⇥⇥Dev = false,
⇥⇥⇥⇥Roster = roster,
⇥⇥⇥⇥LaunchedAt = 0,
⇥⇥⇥⇥ReconnectGrace = GRACE,
⇥⇥⇥⇥RemakeWindow = REMAKE,
⇥⇥⇥})
⇥⇥⇥match:MarkPlaying(0)
⇥⇥⇥t.expect(match:Quit(6, REMAKE + 5)).toBe(true)
⇥⇥⇥local resolution = ResultResolver.resolve(match, results(1), NO_BOTS)
⇥⇥⇥t.expect(resolution.Summaries[5].LossFactor).toBe(1) -- the quitter's party mate
⇥⇥⇥t.expect(resolution.Summaries[7].LossFactor).toBe(RankedConfig.Abandon.TeammateLossForgiveness)
⇥⇥⇥t.expect(resolution.Summaries[8].LossFactor).toBe(RankedConfig.Abandon.TeammateLossForgiveness)
⇥⇥end)
]==], [==[⇥⇥⇥t.expect(ResultResolver.abandonSummary(match, 99)).toBeNil()
⇥⇥end)
]==] },
	{ [==[⇥⇥t.it("rates flagged players without gains (a loss still counts), zeroes their team's gains and forgives their victims", function()
⇥⇥⇥local match = tracker()
⇥⇥⇥match:Flag(2, "Ignore")
⇥⇥⇥local resolution = ResultResolver.resolve(match, results(1), NO_BOTS)
⇥⇥⇥-- (audit 2026-11-12, server_match#16) the flagged player is rated, not skipped: a win gains nothing ...
⇥⇥⇥t.expect(resolution.Unrated[2]).toBeNil()
⇥⇥⇥t.expect(resolution.Summaries[2].Outcome).toBe("Win")
⇥⇥⇥t.expect(resolution.Summaries[2].GainFactor).toBe(0)
⇥⇥⇥t.expect(resolution.Summaries[1].GainFactor).toBe(0)
⇥⇥⇥t.expect(resolution.Summaries[5].LossFactor).toBe(0)
⇥⇥⇥local lost = ResultResolver.resolve(match, results(2), NO_BOTS)
⇥⇥⇥t.expect(lost.Summaries[5].GainFactor).toBe(1)
⇥⇥⇥t.expect(lost.Summaries[1].LossFactor).toBe(1)
⇥⇥⇥-- ... and a loss counts in full
⇥⇥⇥t.expect(lost.Summaries[2].Outcome).toBe("Loss")
⇥⇥⇥t.expect(lost.Summaries[2].LossFactor).toBe(1)
⇥⇥end)]==], [==[⇥⇥t.it("excludes flagged players, zeroes their team's gains and forgives their victims", function()
⇥⇥⇥local match = tracker()
⇥⇥⇥match:Flag(2, "Ignore")
⇥⇥⇥local resolution = ResultResolver.resolve(match, results(1), NO_BOTS)
⇥⇥⇥t.expect(resolution.Summaries[2]).toBeNil()
⇥⇥⇥t.expect(resolution.Unrated[2]).toBe("Excluded")
⇥⇥⇥t.expect(resolution.Summaries[1].GainFactor).toBe(0)
⇥⇥⇥t.expect(resolution.Summaries[5].LossFactor).toBe(0)
⇥⇥⇥local lost = ResultResolver.resolve(match, results(2), NO_BOTS)
⇥⇥⇥t.expect(lost.Summaries[5].GainFactor).toBe(1)
⇥⇥⇥t.expect(lost.Summaries[1].LossFactor).toBe(1)
⇥⇥end)]==] },
} },
{ "ServerScriptService.Server.Services.ModeService", 2976193056, 477089332, {
	{ [==[⇥local count = registry:LoadFolder(modes, log)
⇥-- (audit 2026-11-12, server_match#26) the 30-second framework test mode (Dummy) is for Studio and the specs only:
⇥-- live servers never register it (MatchConfig.AutoRotationFallback is Turf War; its Dev queue is StudioOnly)
⇥if not RunService:IsStudio() and registry:Unregister("Dummy") then
⇥⇥count -= 1
⇥end
]==], [==[⇥local count = registry:LoadFolder(modes, log)
]==] },
	{ [==[local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
]==], [==[local ReplicatedStorage = game:GetService("ReplicatedStorage")
]==] },
} },
{ "ReplicatedStorage.Shared.Config.MatchConfig", 1667121803, 3266982362, {
	{ [==[⇥-- (audit 2026-11-12, server_match#26 / shared#40) a real mode: the Dummy test mode is Studio only (ModeService)
⇥AutoRotationFallback = { ModeId = "TurfWar", MapId = "TidewaterPlaza" },]==], [==[⇥AutoRotationFallback = { ModeId = "Dummy", MapId = "TidewaterPlaza" },]==] },
} },
{ "ServerScriptService.Server.Bootstrap", 1251568182, 545651548, {
	{ [==[⇥-- (audit 2026-11-13, round 4: shared#32) the same Stops in the same order, with a floor for DataService's profile saves: a slow
⇥-- Stop before them is no longer waited for once ShutdownChain.Config.BeforeSave s of the shutdown have passed.
⇥-- Style "Sequential", or a chain that fails to load or run, = Loader.Stop (the old chain)
⇥local chained, chain = pcall(require, serverRoot:FindFirstChild("ShutdownChain") :: any)
⇥if chained and type(chain) == "table" and chain.Config.Style == "SaveFloor" then
⇥⇥local ran, problem = pcall(chain.run, report, { Logger = loaderLogger })
⇥⇥if not ran then
⇥⇥⇥loaderLog:Warn("ShutdownChain failed (%s): the old chain stops the rest", tostring(problem))
⇥⇥⇥Loader.Stop(report, loaderLogger)
⇥⇥end
⇥else
⇥⇥Loader.Stop(report, loaderLogger)
⇥end
end)
]==], [==[⇥Loader.Stop(report, loaderLogger)
end)
]==] },
	{ [==[game:BindToClose(function(reason: any)
⇥-- (audit 2026-11-13, rules + scale / decision 11) update day: on a developer update or shutdown every player first gets
⇥-- the admin banner (AdminService/ShutdownNotice); then the services stop and DataService:Stop flushes the saves.
⇥pcall(function()
⇥⇥local notice = require(serverRoot.Services.AdminService.ShutdownNotice).payload(reason)
⇥⇥if notice ~= nil then
⇥⇥⇥Net.Server.FireAll("Notify", notice)
⇥⇥end
⇥end)
⇥Loader.Stop(report, loaderLogger)
end)]==], [==[game:BindToClose(function()
⇥Loader.Stop(report, loaderLogger)
end)]==] },
	{ [==[if not ok then
⇥serverRoot:SetAttribute(BOOT.BootState, "Failed")
⇥serverRoot:SetAttribute(BOOT.BootError, tostring(result))
⇥ReplicatedStorage:SetAttribute(BOOT.ServerBootState, "Failed")
⇥-- (audit 2026-11-12, shared#9) the services that did start keep running, so a failed boot would keep players on a
⇥-- half-working server (data loads, matches never start): on a live server everyone is sent off to rejoin a new one.
⇥-- Studio keeps them, to debug the failure.
⇥if not RunService:IsStudio() then
⇥⇥local Players = game:GetService("Players")
⇥⇥local message = "This server failed to start. Please rejoin to get a new server."
⇥⇥Players.PlayerAdded:Connect(function(player: Player)
⇥⇥⇥player:Kick(message)
⇥⇥end)
⇥⇥for _, player in Players:GetPlayers() do
⇥⇥⇥player:Kick(message)
⇥⇥end
⇥end
⇥error(result, 0)
end]==], [==[if not ok then
⇥serverRoot:SetAttribute(BOOT.BootState, "Failed")
⇥serverRoot:SetAttribute(BOOT.BootError, tostring(result))
⇥ReplicatedStorage:SetAttribute(BOOT.ServerBootState, "Failed")
⇥error(result, 0)
end]==] },
} },
{ "ServerScriptService.Server.Services.MatchmakingService.Launcher", 57581931, 2838620696, {
	{ [==[⇥⇥⇥PrivateServerId = privateServerId,
⇥⇥⇥ReservedServerId = reservedServerId, -- (audit 2026-11-13, round 4: server_match#7)
⇥⇥}
]==], [==[⇥⇥⇥PrivateServerId = privateServerId,
⇥⇥}
]==] },
	{ [==[⇥⇥⇥Parties = request.Parties, -- (PartyUI r2 2026-11-08, D9 / D10) MatchPlaceReceiver.parseRecord validates them
⇥⇥⇥-- (audit 2026-11-13, round 4: server_match#7) the key it is written under, in that flow: a match server takes a
⇥⇥⇥-- record found under an arrival's TeleportData key only when it names that key (MatchPlaceReceiver)
⇥⇥⇥ReservedServerId = reservedServerId,
⇥⇥}
]==], [==[⇥⇥⇥Parties = request.Parties, -- (PartyUI r2 2026-11-08, D9 / D10) MatchPlaceReceiver.parseRecord validates them
⇥⇥}
]==] },
	{ [==[⇥⇥-- (audit 2026-11-13, round 4: server_match#7) the "ReservedServerId" flow's 4th value: the GUID (the access code and
⇥⇥-- the private server id are it too there); nil in the "AccessCode" flow
⇥⇥local reserved, accessCode, privateServerId, reservedServerId = options.Teleport:ReserveServer(placeId)
]==], [==[⇥⇥local reserved, accessCode, privateServerId = options.Teleport:ReserveServer(placeId)
]==] },
	{ [==[⇥AccessCode: string?,
⇥PrivateServerId: string?,
⇥ReservedServerId: string?, -- (audit 2026-11-13, round 4: server_match#7) the "ReservedServerId" flow's GUID; nil otherwise
}
]==], [==[⇥AccessCode: string?,
⇥PrivateServerId: string?,
}
]==] },
	{ [==[⇥(audit 2026-11-13, round 4: server_match#7) QueueConfig.Matchmaking.ReserveFlow "ReservedServerId": the adapter's
⇥"reservation" is a new GUID (no Roblox call) that stands as the access code (the teleport handle) and the private server
⇥id (the record's key); the record and the result also name it ReservedServerId (nil in the "AccessCode" flow).
⇥Owner: Chat 21.
]]
]==], [==[⇥Owner: Chat 21.
]]
]==] },
	{ [==[⇥⇥-- (audit 2026-11-13, Lows: server_match#36) retried (RECORD_ATTEMPTS in all, a short wait between): one MemoryStore
⇥⇥-- hiccup no longer throws the reserved server and the formed match away (a repeated write stores the same record)
⇥⇥local stored: boolean, err: any = false, nil
⇥⇥for attempt = 1, Launcher.RECORD_ATTEMPTS do
⇥⇥⇥stored, err = pcall(function()
⇥⇥⇥⇥options.Store:GetSortedMap(mapName):SetAsync(privateServerId, record, options.RecordTtl)
⇥⇥⇥end)
⇥⇥⇥if stored then
⇥⇥⇥⇥break
⇥⇥⇥end
⇥⇥⇥local delay = options.RecordRetryDelay or RECORD_RETRY_DELAY
⇥⇥⇥if attempt < Launcher.RECORD_ATTEMPTS and delay > 0 then
⇥⇥⇥⇥task.wait(delay)
⇥⇥⇥end
⇥⇥end
⇥⇥if not stored then
⇥⇥⇥log:Warn("match record for %s could not be written (%d attempts): %s", request.MatchId, Launcher.RECORD_ATTEMPTS, tostring(err))
]==], [==[⇥⇥local stored, err = pcall(function()
⇥⇥⇥options.Store:GetSortedMap(mapName):SetAsync(privateServerId, record, options.RecordTtl)
⇥⇥end)
⇥⇥if not stored then
⇥⇥⇥log:Warn("match record for %s could not be written: %s", request.MatchId, tostring(err))
]==] },
	{ [==[Launcher.MATCH_RECORDS_MAP = "Inkwave_Matches"
-- (audit 2026-11-13, Lows: server_match#36) the match record write: attempts in all, and the default wait between two
Launcher.RECORD_ATTEMPTS = 3
local RECORD_RETRY_DELAY = 0.5
]==], [==[Launcher.MATCH_RECORDS_MAP = "Inkwave_Matches"
]==] },
	{ [==[⇥RecordMapName: string?,
⇥RecordRetryDelay: number?, -- (audit 2026-11-13, Lows: server_match#36) seconds between record writes (default 0.5; 0 in specs)
]==], [==[⇥RecordMapName: string?,
]==] },
	{ [==[⇥⇥if request.Kind == "Custom" and #request.Players > 0 then
⇥⇥⇥-- (audit 2026-11-12, server_match#9) only players still in the game (a real Player leaves the DataModel when it
⇥⇥⇥-- disconnects; spec fakes are plain tables): one who left while the launch yielded would fail the group teleport
⇥⇥⇥local present: { Player } = {}
⇥⇥⇥for _, player in request.Players do
⇥⇥⇥⇥if typeof(player) ~= "Instance" or player.Parent ~= nil then
⇥⇥⇥⇥⇥table.insert(present, player)
⇥⇥⇥⇥end
⇥⇥⇥end
⇥⇥⇥if #present == 0 then
⇥⇥⇥⇥return false, nil, "TeleportFailed"
⇥⇥⇥end
⇥⇥⇥local teleported = options.Teleport:TeleportToReserved(present, placeId, accessCode :: string, {]==], [==[⇥⇥if request.Kind == "Custom" and #request.Players > 0 then
⇥⇥⇥local teleported = options.Teleport:TeleportToReserved(request.Players, placeId, accessCode :: string, {]==] },
} },
{ "ServerScriptService.Server.Services.InventoryService.Inventory", 4272111688, 3738243974, {
	{ [==[⇥self._buying[player] = true
⇥-- (audit 2026-11-13, Lows: server_meta#33) the locked section runs in a pcall so the lock is always released: a raise
⇥-- from the serial counter or from DataService:Update itself kept it set (the player got "Busy" until rejoin). The raise
⇥-- is passed on after the release, as before; the normal path is unchanged.
⇥local taken: { Taken } = {}
⇥local refused: string? = nil
⇥local result: PurchaseResult? = nil
⇥local ran, ok, why = pcall(function(): (boolean, string?)
⇥⇥local exists = self._getExists()
⇥⇥if exists ~= nil then
⇥⇥⇥local needs: { [string]: number } = {}
⇥⇥⇥for _, grant in plan.Grants do
⇥⇥⇥⇥local key = ItemCatalog.KeyOf(grant.ItemId, grant.SkinId)
⇥⇥⇥⇥needs[key] = (needs[key] or 0) + 1
⇥⇥⇥end
⇥⇥⇥local ok, err = pcall(function()
⇥⇥⇥⇥exists:EnsureSerialsAsync(needs, self._reserveTimeout)
⇥⇥⇥end)
⇥⇥⇥if not ok and self._log ~= nil then
⇥⇥⇥⇥self._log:Warn("%s: serial reservation failed: %s", player.Name, tostring(err))
⇥⇥⇥end
⇥⇥end
⇥⇥local grants = plan.Grants
⇥⇥taken = self:_take(grants)
⇥⇥local now = self._now()
⇥⇥return self._data.Update(player, function(profile)
⇥⇥⇥refused = nil
⇥⇥⇥result = nil
⇥⇥⇥-- Re-checked on the stored profile: coins or copies may have changed while we waited.
⇥⇥⇥local again, againReason = Arsenal.purchasePlan(profile, itemId, skinId, self._skins)
⇥⇥⇥if again == nil or again.Price ~= plan.Price then
⇥⇥⇥⇥refused = againReason or "PriceChanged"
⇥⇥⇥⇥return
⇥⇥⇥end
⇥⇥⇥profile.Currency -= again.Price
⇥⇥⇥local boughtId: string? = nil
⇥⇥⇥for index, grant in grants do
⇥⇥⇥⇥if Arsenal.findCopy(profile, grant.ItemId, grant.SkinId) == nil then
⇥⇥⇥⇥⇥local id = Arsenal.addCopy(profile, grant, taken[index].Serial, now)
⇥⇥⇥⇥⇥taken[index].Used = true
⇥⇥⇥⇥⇥if index == 1 then
⇥⇥⇥⇥⇥⇥boughtId = id
⇥⇥⇥⇥⇥end
⇥⇥⇥⇥end
⇥⇥⇥end
⇥⇥⇥local id = boughtId :: string
⇥⇥⇥result = {
⇥⇥⇥⇥ItemId = again.ItemId,
⇥⇥⇥⇥SkinId = again.SkinId,
⇥⇥⇥⇥InstanceId = id,
⇥⇥⇥⇥Serial = profile.Inventory.Items[id].Serial,
⇥⇥⇥⇥Price = again.Price,
⇥⇥⇥⇥Coins = profile.Currency,
⇥⇥⇥}
⇥⇥end)
⇥end)
⇥self._buying[player] = nil
⇥if not ran then
⇥⇥error(ok, 0) -- (audit 2026-11-13, Lows: server_meta#33) the lock is released above; the raise goes on as it did
⇥end
⇥self:_settle(taken, ok and refused == nil)
]==], [==[⇥self._buying[player] = true
⇥local exists = self._getExists()
⇥if exists ~= nil then
⇥⇥local needs: { [string]: number } = {}
⇥⇥for _, grant in plan.Grants do
⇥⇥⇥local key = ItemCatalog.KeyOf(grant.ItemId, grant.SkinId)
⇥⇥⇥needs[key] = (needs[key] or 0) + 1
⇥⇥end
⇥⇥local ok, err = pcall(function()
⇥⇥⇥exists:EnsureSerialsAsync(needs, self._reserveTimeout)
⇥⇥end)
⇥⇥if not ok and self._log ~= nil then
⇥⇥⇥self._log:Warn("%s: serial reservation failed: %s", player.Name, tostring(err))
⇥⇥end
⇥end
⇥local grants = plan.Grants
⇥local taken = self:_take(grants)
⇥local now = self._now()
⇥local refused: string? = nil
⇥local result: PurchaseResult? = nil
⇥local ok, why = self._data.Update(player, function(profile)
⇥⇥refused = nil
⇥⇥result = nil
⇥⇥-- Re-checked on the stored profile: coins or copies may have changed while we waited.
⇥⇥local again, againReason = Arsenal.purchasePlan(profile, itemId, skinId, self._skins)
⇥⇥if again == nil or again.Price ~= plan.Price then
⇥⇥⇥refused = againReason or "PriceChanged"
⇥⇥⇥return
⇥⇥end
⇥⇥profile.Currency -= again.Price
⇥⇥local boughtId: string? = nil
⇥⇥for index, grant in grants do
⇥⇥⇥if Arsenal.findCopy(profile, grant.ItemId, grant.SkinId) == nil then
⇥⇥⇥⇥local id = Arsenal.addCopy(profile, grant, taken[index].Serial, now)
⇥⇥⇥⇥taken[index].Used = true
⇥⇥⇥⇥if index == 1 then
⇥⇥⇥⇥⇥boughtId = id
⇥⇥⇥⇥end
⇥⇥⇥end
⇥⇥end
⇥⇥local id = boughtId :: string
⇥⇥result = {
⇥⇥⇥ItemId = again.ItemId,
⇥⇥⇥SkinId = again.SkinId,
⇥⇥⇥InstanceId = id,
⇥⇥⇥Serial = profile.Inventory.Items[id].Serial,
⇥⇥⇥Price = again.Price,
⇥⇥⇥Coins = profile.Currency,
⇥⇥}
⇥end)
⇥self._buying[player] = nil
⇥self:_settle(taken, ok and refused == nil)
]==] },
	{ [==[⇥⇥profile.Loadouts[index].Random = if chosen.Random ~= nil then table.clone(chosen.Random :: { [string]: boolean }) else nil
⇥end)
⇥if not ok then
⇥⇥return false, "UpdateFailed", why
⇥end
⇥if index == data.SelectedLoadout then
⇥⇥self._rolls[player] = nil -- (audit 2026-11-12, server_meta#36) the next spawn / re-equip reads the saved slots
⇥end
⇥self:_fireChanged(player, before)]==], [==[⇥⇥profile.Loadouts[index].Random = if chosen.Random ~= nil then table.clone(chosen.Random :: { [string]: boolean }) else nil
⇥end)
⇥if not ok then
⇥⇥return false, "UpdateFailed", why
⇥end
⇥self:_fireChanged(player, before)]==] },
} },
{ "ServerStorage.Tests.Admin.AdminService.spec", 1281915627, 852759431, {
	{ [==[⇥⇥⇥h.Runtime:Dispatch(h.Admin, "say", {}) -- refused before Run: (audit 2026-11-12, server_meta#11) audited as Refused
⇥⇥⇥t.expect(#h.Runtime:GetAudit():List()).toBe(2)
⇥⇥⇥local entries: { any } = {}
⇥⇥⇥for _, entry in h.Runtime:GetAudit():List() do
⇥⇥⇥⇥if entry.Refused == true then
⇥⇥⇥⇥⇥t.expect(entry.Ok).toBe(false)
⇥⇥⇥⇥⇥t.expect(entry.Command).toBe("say")
⇥⇥⇥⇥else
⇥⇥⇥⇥⇥table.insert(entries, entry)
⇥⇥⇥⇥end
⇥⇥⇥end
⇥⇥⇥t.expect(#entries).toBe(1)]==], [==[⇥⇥⇥h.Runtime:Dispatch(h.Admin, "say", {}) -- refused before Run: not audited
⇥⇥⇥local entries = h.Runtime:GetAudit():List()
⇥⇥⇥t.expect(#entries).toBe(1)]==] },
	{ [==[⇥⇥⇥t.expect(reply.Data.Command).toBe("ping")
⇥⇥⇥-- (audit 2026-11-12, D3 / server_meta#11) the refused attempt is audited, marked Refused: nothing ran
⇥⇥⇥local audited = h.Runtime:GetAudit():List()
⇥⇥⇥t.expect(#audited).toBe(1)
⇥⇥⇥t.expect(audited[1].Refused).toBe(true)
⇥⇥⇥t.expect(audited[1].Ok).toBe(false)
⇥⇥end)]==], [==[⇥⇥⇥t.expect(reply.Data.Command).toBe("ping")
⇥⇥⇥t.expect(h.Runtime:GetAudit():Count()).toBe(0)
⇥⇥end)]==] },
} },
{ "ServerStorage.Tests.Admin.FailClosed.spec", 3049238714, 3359634606, {
	{ [==[⇥⇥⇥t.expect(s.Touched).toEqual({})
⇥⇥⇥-- (audit 2026-11-12, D3 / server_meta#11) every attempt is audited as refused: none ran
⇥⇥⇥for _, entry in s.Runtime:GetAudit():List() do
⇥⇥⇥⇥t.expect(entry.Refused).toBe(true)
⇥⇥⇥⇥t.expect(entry.Ok).toBe(false)
⇥⇥⇥end]==], [==[⇥⇥⇥t.expect(s.Touched).toEqual({})
⇥⇥⇥t.expect(s.Runtime:GetAudit():Count()).toBe(0)]==] },
} },
{ "ServerStorage.Tests.Admin.ForgedRequests.spec", 1741158019, 336547903, {
	{ [==[⇥⇥⇥end
⇥⇥⇥t.expect(w.Touched).toEqual({})
⇥⇥⇥-- (audit 2026-11-12, D3 / server_meta#11) the refused attempts are audited as refused: none ran
⇥⇥⇥for _, entry in w.Runtime:GetAudit():List() do
⇥⇥⇥⇥t.expect(entry.Refused).toBe(true)
⇥⇥⇥⇥t.expect(entry.Ok).toBe(false)
⇥⇥⇥end]==], [==[⇥⇥⇥end
⇥⇥⇥t.expect(w.Touched).toEqual({})
⇥⇥⇥t.expect(w.Runtime:GetAudit():Count()).toBe(0)]==] },
	{ [==[⇥⇥t.expect(w.Guest:GetAttribute("IsAdmin")).toBeNil()
⇥⇥t.expect(w.Touched).toEqual({})
⇥⇥-- (audit 2026-11-12, D3 / server_meta#11) every attempt that reached the admin check is audited as refused: none ran
⇥⇥for _, entry in w.Runtime:GetAudit():List() do
⇥⇥⇥t.expect(entry.Refused).toBe(true)
⇥⇥⇥t.expect(entry.Ok).toBe(false)
⇥⇥end]==], [==[⇥⇥t.expect(w.Guest:GetAttribute("IsAdmin")).toBeNil()
⇥⇥t.expect(w.Touched).toEqual({})
⇥⇥t.expect(w.Runtime:GetAudit():Count()).toBe(0)]==] },
} },
{ "ServerStorage.Tests.Admin.Hooks.spec", 3431242924, 1152390972, {
	{ [==[⇥⇥t.it("has the built-in hooks: admin check, target rule and ranked lock (BeforeRun), audit (AfterRun)", function()
⇥⇥⇥local runtime = build()
⇥⇥⇥t.expect(runtime.Hooks:Count("BeforeRun")).toBe(3) -- (audit 2026-11-12, D3 / server_meta#8) + the ranked lock]==], [==[⇥⇥t.it("has the built-in hooks: admin check and target rule (BeforeRun), audit (AfterRun)", function()
⇥⇥⇥local runtime = build()
⇥⇥⇥t.expect(runtime.Hooks:Count("BeforeRun")).toBe(2)]==] },
} },
{ "ServerStorage.Tests.Data.SessionLock.spec", 3840451429, 2197632050, {
	{ [==[⇥⇥⇥local config = { LockWaitMax = 5, LockRetryInterval = 5, LockRetryFastFor = 0, LockStealAge = 0 } -- (audit 2026-11-12) see above]==], [==[⇥⇥⇥local config = { LockWaitMax = 5, LockRetryInterval = 5, LockRetryFastFor = 0 }]==] },
	{ [==[⇥⇥⇥⇥LockRetryFastFor = 3,
⇥⇥⇥⇥SessionLockTimeout = 180,
⇥⇥⇥⇥LockStealAge = 0, -- (audit 2026-11-12, server_meta#3) this timing case keeps "steal after LockWaitMax"
⇥⇥⇥}]==], [==[⇥⇥⇥⇥LockRetryFastFor = 3,
⇥⇥⇥⇥SessionLockTimeout = 180,
⇥⇥⇥}]==] },
	{ [==[⇥⇥⇥-- (audit 2026-11-12, server_meta#3) LockStealAge 0: these timing cases keep "steal after LockWaitMax" (a healthy
⇥⇥⇥-- lock is never stolen on live settings: Audit/Server/ProfileLoad)
⇥⇥⇥local config = { LockWaitMax = 10, LockRetryInterval = 5, SessionLockTimeout = 180, LockRetryFastFor = 0, LockStealAge = 0 }]==], [==[⇥⇥⇥local config = { LockWaitMax = 10, LockRetryInterval = 5, SessionLockTimeout = 180, LockRetryFastFor = 0 }]==] },
} },
{ "ServerStorage.Tests.Inventory.ConsumableService.spec", 3781615503, 4020132461, {
	{ [==[⇥⇥⇥-- (audit 2026-11-13, Lows: server_meta#32) one Give is at most ConsumableConfig.MaxGive: the clamp is reached from 950
⇥⇥⇥stored(w).Consumables.QuestReroll = 950
⇥⇥⇥t.expect({ w.Core:Give(w.A, "QuestReroll", ConsumableConfig.MaxGive) }).toEqual({ true, 999, 49 })
]==], [==[⇥⇥⇥t.expect({ w.Core:Give(w.A, "QuestReroll", 5000) }).toEqual({ true, 999, 998 })
]==] },
	{ [==[⇥⇥⇥⇥-- (audit 2026-11-12, server_meta#1) an item id / boost kind this build doesn't know (a newer build's) is kept,
⇥⇥⇥⇥-- unseen: the view lists known ones only
⇥⇥⇥⇥fresh.Consumables = { Nope = 1 }
⇥⇥⇥⇥fresh.Boosts = { Speed = NOW }
⇥⇥⇥⇥t.expect((ProfileSchema.validate(fresh))).toBe(true)
⇥⇥⇥⇥local hidden: any = ProfileSchema.toView(fresh)
⇥⇥⇥⇥t.expect(hidden.Consumables).toEqual({})
⇥⇥⇥⇥t.expect(hidden.Boosts).toEqual({})
⇥⇥⇥⇥fresh.Boosts = { Xp = NOW + 60 }
⇥⇥⇥⇥for _, bad in { { XpBoost = -1 }, { XpBoost = 1000 }, { XpBoost = 1.5 } } do
⇥⇥⇥⇥⇥fresh.Consumables = bad
⇥⇥⇥⇥⇥t.expect((ProfileSchema.validate(fresh))).toBe(false)
⇥⇥⇥⇥end
⇥⇥⇥⇥fresh.Consumables = {}
⇥⇥⇥⇥for _, bad in { { Xp = -1 }, { Xp = 0.5 }, { Xp = "1" } } do]==], [==[⇥⇥⇥⇥for _, bad in { { Nope = 1 }, { XpBoost = -1 }, { XpBoost = 1000 }, { XpBoost = 1.5 } } do
⇥⇥⇥⇥⇥fresh.Consumables = bad
⇥⇥⇥⇥⇥t.expect((ProfileSchema.validate(fresh))).toBe(false)
⇥⇥⇥⇥end
⇥⇥⇥⇥fresh.Consumables = {}
⇥⇥⇥⇥for _, bad in { { Speed = NOW }, { Xp = -1 }, { Xp = 0.5 }, { Xp = "1" } } do]==] },
} },
{ "ServerStorage.Tests.Inventory.RequestOpenCrate.spec", 3688294393, 349843195, {
	{ [==[⇥⇥⇥⇥Busy = "Busy",
⇥⇥⇥⇥Error = "Error",
⇥⇥⇥⇥Restricted = "Restricted", -- (audit 2026-11-12, D5) a paid crate where paid random items are restricted
⇥⇥⇥})
⇥⇥end)
⇥end)

⇥t.describe("Open options.Lead", function()]==], [==[⇥⇥⇥⇥Busy = "Busy",
⇥⇥⇥⇥Error = "Error",
⇥⇥⇥})
⇥⇥end)
⇥end)

⇥t.describe("Open options.Lead", function()]==] },
} },
}
]======]
part.Parent = holder
assert(loadstring(part.Value) ~= nil, "part does not compile")
return "stored part 10 of 17: " .. #(loadstring(part.Value) :: any)() .. " jobs"
