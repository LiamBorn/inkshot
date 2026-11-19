local H = loadstring(game.ServerStorage.DevTools.AuditServerEditLib.Value)()
local out = {}
local jobs = {
{ "ReplicatedStorage.Shared.Config.RankedConfig", 1827029298, 3419598432, {
	{ [==[return Immutable.deepFreeze({
⇥-- (audit 2026-11-13, round 4: Remove Ranked; the user: "Remove Ranked") false = ranked is removed for players, reversibly:
⇥-- QueueConfig's ranked playlists are not queueable (read at require time), MatchmakingService/QueueRules offers none
⇥-- (Studio included), RankedService opens no store and no session and sends no ranked message, and the menus hide every
⇥-- ranked section (the client gates read this). Players' saved ranked records stay untouched (no migration, nothing
⇥-- deleted). true = ranked as before (still closed on live servers while Storage.UseDataStores is off).
⇥Enabled = false,
⇥-- Hidden rating (Glicko scale: 1500 / 350 / 0.06 is a brand-new player).
]==], [==[return Immutable.deepFreeze({
⇥-- Hidden rating (Glicko scale: 1500 / 350 / 0.06 is a brand-new player).
]==] },
} },
{ "ReplicatedStorage.Shared.Config.QueueConfig", 2152188868, 2743267598, {
	{ [==[⇥⇥Kind = "Ranked",
⇥⇥Queueable = RankedConfig.Enabled ~= false, -- (audit 2026-11-13, round 4: Remove Ranked)
⇥⇥ModeId = "TurfWar",
]==], [==[⇥⇥Kind = "Ranked",
⇥⇥Queueable = true,
⇥⇥ModeId = "TurfWar",
]==] },
	{ [==[⇥⇥Kind = "Ranked",
⇥⇥Queueable = RankedConfig.Enabled ~= false, -- (audit 2026-11-13, round 4: Remove Ranked)
⇥⇥ModeId = modeId,
]==], [==[⇥⇥Kind = "Ranked",
⇥⇥Queueable = true,
⇥⇥ModeId = modeId,
]==] },
	{ [==[local BotConfig = require(script.Parent.BotConfig)
local RankedConfig = require(script.Parent.RankedConfig) -- (audit 2026-11-13, round 4: Remove Ranked) RankedConfig.Enabled
]==], [==[local BotConfig = require(script.Parent.BotConfig)
]==] },
	{ [==[⇥TripTtl / RejoinWait (D9); Matchmaking.PartyDropInTogether (D10).
⇥(audit 2026-11-13, round 4: Remove Ranked) the ranked playlists (RankedTurfWar, RankedTeamDeathmatch, Studio's DevRanked) are
⇥queueable only while RankedConfig.Enabled is on (false today: ranked is removed for players).
]]
]==], [==[⇥TripTtl / RejoinWait (D9); Matchmaking.PartyDropInTogether (D10).
]]
]==] },
} },
{ "ServerScriptService.Server.Services.MatchmakingService.QueueRules", 1714155867, 3736841389, {
	{ [==[⇥⇥return false, if rotation then "RotationRunning" else "PlaylistUnavailable"
⇥end
⇥-- (audit 2026-11-13, round 4: Remove Ranked) ranked is removed: no ranked playlist is offered anywhere, Studio included
⇥local rankedOn = if context.RankedEnabled ~= nil then context.RankedEnabled else RankedConfig.Enabled ~= false
⇥if playlist.Ranked == true and not rankedOn then
⇥⇥return false, "PlaylistUnavailable"
⇥end
]==], [==[⇥⇥return false, if rotation then "RotationRunning" else "PlaylistUnavailable"
⇥end
]==] },
	{ [==[⇥RankedSaves: boolean?, -- (audit 2026-11-12) ranked results can be saved (default RankedConfig.Storage.UseDataStores)
⇥RankedEnabled: boolean?, -- (audit 2026-11-13, round 4: Remove Ranked) ranked is on (default RankedConfig.Enabled ~= false)
]==], [==[⇥RankedSaves: boolean?, -- (audit 2026-11-12) ranked results can be saved (default RankedConfig.Storage.UseDataStores)
]==] },
	{ [==[⇥      switch for specs): "PlaylistUnavailable". Studio keeps ranked on its sandbox store, as before;
⇥    * (audit 2026-11-13, round 4: Remove Ranked) no ranked playlist while ranked is removed (RankedConfig.Enabled
⇥      false; Context.RankedEnabled overrides it for specs), Studio included: "PlaylistUnavailable";
]==], [==[⇥      switch for specs): "PlaylistUnavailable". Studio keeps ranked on its sandbox store, as before;
]==] },
} },
{ "ServerScriptService.Server.Services.RankedService", 3283511288, 1038178322, {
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
} },
{ "ServerStorage.Tests.Ranked.Structure.spec", 285651987, 3027427469, {
	{ [==[⇥⇥⇥⇥⇥t.expect(playlist.Queueable).toBe(RankedConfig.Enabled ~= false) -- (audit 2026-11-13, round 4: Remove Ranked) follows the switch
]==], [==[⇥⇥⇥⇥⇥t.expect(playlist.Queueable).toBe(true)
]==] },
} },
{ "ServerStorage.Tests.Social.Structure.spec", 411258024, 3977902898, {
	{ [==[⇥⇥⇥⇥⇥-- dev playlists are for exercising the queue; (audit 2026-11-13, round 4: Remove Ranked) DevRanked follows RankedConfig.Enabled
⇥⇥⇥⇥⇥t.expect(playlist.Queueable).toBe(playlist.Ranked ~= true or RankedConfig.Enabled ~= false)
]==], [==[⇥⇥⇥⇥⇥t.expect(playlist.Queueable).toBe(true) -- dev playlists are for exercising the queue
]==] },
	{ [==[local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local RankedConfig = require(ReplicatedStorage.Shared.Config.RankedConfig) -- (audit 2026-11-13, round 4: Remove Ranked)
]==], [==[local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
]==] },
} },
{ "ServerStorage.Tests.Audit.Server.RankedQueue.spec", 3638128862, 1030655645, {
	{ [==[⇥⇥t.it("Studio keeps ranked on its sandbox store (while ranked is on); other playlists are untouched", function()
⇥⇥⇥t.expect((QueueRules.availability(QueueConfig.Playlists.RankedTurfWar, context({ IsStudio = true, RankedEnabled = true })))).toBe(true)
⇥⇥⇥t.expect((QueueRules.availability(QueueConfig.Playlists.DevRanked, context({ IsStudio = true, RankedEnabled = true })))).toBe(true)
]==], [==[⇥⇥t.it("Studio keeps ranked on its sandbox store; other playlists are untouched", function()
⇥⇥⇥t.expect((QueueRules.availability(QueueConfig.Playlists.RankedTurfWar, context({ IsStudio = true })))).toBe(true)
⇥⇥⇥t.expect((QueueRules.availability(QueueConfig.Playlists.DevRanked, context({ IsStudio = true })))).toBe(true)
]==] },
	{ [==[context({ RankedSaves = true, RankedEnabled = true })]==], [==[context({ RankedSaves = true })]==] },
	{ [==[⇥⇥⇥⇥⇥-- (audit 2026-11-13, round 4: Remove Ranked) RankedEnabled = true: the storage rule alone (Audit/Server/RemoveRanked pins the rest)
⇥⇥⇥⇥⇥local ok, reason = QueueRules.availability(playlist, context({ RankedEnabled = true }))
]==], [==[⇥⇥⇥⇥⇥local ok, reason = QueueRules.availability(playlist, context())
]==] },
	{ [==[⇥⇥t.it("a live server never offers a ranked queue; with storage on it would (while ranked is on)", function()
]==], [==[⇥⇥t.it("a live server never offers a ranked queue; with storage on it would", function()
]==] },
} },
{ "ServerStorage.Tests.Ranked.Integration.RankedFlow.spec", 3874459062, 2298132988, {
	{ [==[return function(t: TestKit.Context)
⇥-- (audit 2026-11-13, round 4: Remove Ranked) no ranked queue while ranked is removed
⇥if RankedConfig.Enabled == false then
⇥⇥t.skip("Ranked integration (ranked is removed: RankedConfig.Enabled = false)", function() end)
⇥⇥return
⇥end
⇥if
⇥⇥not RunService:IsRunning()
]==], [==[return function(t: TestKit.Context)
⇥if
⇥⇥not RunService:IsRunning()
]==] },
} },
}
for _, j in jobs do
	local r = H.splice(j[1], j[2], j[4], false)
	local want = "-> " .. tostring(j[3])
	assert(string.sub(r, -#want) == want, "unexpected: " .. r)
end
for _, j in jobs do
	table.insert(out, H.splice(j[1], j[2], j[4], true))
end
table.insert(out, H.write("ServerStorage.Tests.Audit.Server", "RemoveRanked.spec", "ModuleScript", [=====[
--!strict
-- (audit-server undo) the fixes this spec pinned were reverted in the push window; kept as a skip (no deletions)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
return function(t: TestKit.Context)
⇥t.skip("RemoveRanked.spec: its fixes were reverted (audit-server undo)", function() end)
end
]=====], true))
return table.concat(out, "\n")
