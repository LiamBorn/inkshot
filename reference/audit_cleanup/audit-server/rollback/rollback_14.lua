-- audit-server rollback part 14 of 17 (2026-11-12): stores reverse jobs only, changes no script
local SS = game:GetService("ServerStorage")
local holder = SS.DevTools:FindFirstChild("AuditServerRollback")
if holder == nil then
	holder = Instance.new("Folder")
	holder.Name = "AuditServerRollback"
	holder.Archivable = false
	holder.Parent = SS.DevTools
end
local part = holder:FindFirstChild("Part14") or Instance.new("StringValue")
part.Name = "Part14"
part.Archivable = false
part.Value = [======[
return {
{ "ServerScriptService.Server.Services.AvatarService", 2838181057, 1281278839, {
	{ [==[⇥⇥-- (audit 2026-11-13, Lows: server_meta#51) a friend whose avatar could not be fetched goes back to FriendSource (Fail):
⇥⇥-- handed out again after Friends.FailedRetryAfter instead of never again on this server
⇥⇥Fetch = function(userId: number): HumanoidDescription?
⇥⇥⇥local description = AvatarPool.fetchFromRoblox(userId)
⇥⇥⇥if description == nil then
⇥⇥⇥⇥source:Fail(userId)
⇥⇥⇥end
⇥⇥⇥return description
⇥⇥end,
⇥⇥NextId = function(): number?
⇥⇥⇥return source:NextCandidate()
⇥⇥end,
]==], [==[⇥⇥NextId = function(): number?
⇥⇥⇥return source:NextCandidate()
⇥⇥end,
]==] },
	{ [==[⇥⇥⇥CheckContent = VETTING.CheckContent,
⇥⇥⇥MissingSeconds = VETTING.MissingSeconds, -- (audit 2026-11-13, Lows: server_meta#52) a "Missing" answer expires
⇥⇥})
]==], [==[⇥⇥⇥CheckContent = VETTING.CheckContent,
⇥⇥})
]==] },
	{ [==[⇥⇥CacheSeconds = FRIENDS.CacheSeconds,
⇥⇥FailedRetryAfter = FRIENDS.FailedRetryAfter, -- (audit 2026-11-13, Lows: server_meta#51) a friend whose avatar failed is tried again
⇥})
]==], [==[⇥⇥CacheSeconds = FRIENDS.CacheSeconds,
⇥})
]==] },
	{ [==[local function onPlayerRemoving(player: Player)
⇥descriptions[player.UserId] = nil -- (audit 2026-11-13, Lows: server_meta#51) a rejoin fetches their current avatar; memory stays bounded
⇥local source = friendSource
]==], [==[local function onPlayerRemoving(player: Player)
⇥local source = friendSource
]==] },
	{ [==[⇥elseif result ~= nil then
⇥⇥-- (audit 2026-11-13, Lows: server_meta#52) publish runs protected too: an error there must not skip the lane release below
⇥⇥-- (a leaked build slot)
⇥⇥local published, problem = pcall(publish, job, result :: Model)
⇥⇥if not published then
⇥⇥⇥log:Error("avatar template for combatant %d could not be published: %s", job.Id, tostring(problem))
⇥⇥end
⇥end
]==], [==[⇥elseif result ~= nil then
⇥⇥publish(job, result :: Model)
⇥end
]==] },
	{ [==[⇥⇥log:Warn("avatar template for combatant %d (%s) attempt %d failed: %s", job.Id, info.Source, attempt, tostring(why))
⇥⇥-- (audit 2026-11-13, Lows: server_meta#52) a short backoff before the next attempt (transient asset failures)
⇥⇥if attempt < AvatarConfig.BuildAttempts and not stopping then
⇥⇥⇥task.wait(AvatarConfig.BuildRetryWait)
⇥⇥end
⇥end
⇥return nil
end
]==], [==[⇥⇥log:Warn("avatar template for combatant %d (%s) attempt %d failed: %s", job.Id, info.Source, attempt, tostring(why))
⇥end
⇥return nil
end
]==] },
	{ [==[⇥⇥⇥local description = result :: HumanoidDescription
⇥⇥⇥-- (audit 2026-11-13, Lows: server_meta#51) cached only while the player is in the server: their entry goes when they leave
⇥⇥⇥-- (onPlayerRemoving), and a fetch that finishes after that must not bring the old look back for a rejoin
⇥⇥⇥if Players:GetPlayerByUserId(userId) ~= nil then
⇥⇥⇥⇥descriptions[userId] = description
⇥⇥⇥end
⇥⇥⇥return description
]==], [==[⇥⇥⇥local description = result :: HumanoidDescription
⇥⇥⇥descriptions[userId] = description
⇥⇥⇥return description
]==] },
	{ [==[setAvatarUserId(id, pick.UserId, pick.Source)]==], [==[setAvatarUserId(id, pick.UserId)]==] },
	{ [==[setAvatarUserId(job.Id, if job.Pick then job.Pick.UserId else nil, if job.Pick then job.Pick.Source else nil)]==], [==[setAvatarUserId(job.Id, if job.Pick then job.Pick.UserId else nil)]==] },
	{ [==[-- (Chat 36) The bot's AvatarUserId record attribute: whose avatar it wears (nil: a made-up look). (audit 2026-11-13,
-- decision 3 / server_meta#14) a friend's look (source "Friend") leaves it unset while AvatarConfig.HideFriendIds is on.
local function setAvatarUserId(id: number, userId: number?, source: string?)
⇥local combatant = CharacterService:GetCombatant(id)
⇥if combatant ~= nil and combatant.Kind == "Bot" then
⇥⇥local shown = if source == "Friend" and AvatarConfig.HideFriendIds == true then nil else userId
⇥⇥combatant.Record:SetAttribute(Keys.CombatantAttributes.AvatarUserId, shown)
]==], [==[-- (Chat 36) The bot's AvatarUserId record attribute: whose avatar it wears (nil: a made-up look).
local function setAvatarUserId(id: number, userId: number?)
⇥local combatant = CharacterService:GetCombatant(id)
⇥if combatant ~= nil and combatant.Kind == "Bot" then
⇥⇥combatant.Record:SetAttribute(Keys.CombatantAttributes.AvatarUserId, userId)
]==] },
	{ [==[⇥local source = friendSource
⇥if source ~= nil then
⇥⇥source:Stop()
⇥end
⇥for _, watch in rigAccessWatch do -- (audit 2026-11-12, shared#47)
⇥⇥watch:Disconnect()
⇥end
⇥table.clear(rigAccessWatch)
end
]==], [==[⇥local source = friendSource
⇥if source ~= nil then
⇥⇥source:Stop()
⇥end
end
]==] },
	{ [==[-- (audit 2026-11-12, shared#47) Clients get a yes / no, never the R15 list: the player attribute CanPickR15 (FinalLayout
-- shows the AVATAR TYPE row from it), set at join and again whenever the player's IsAdmin changes.
local CAN_PICK_R15 = Keys.PlayerAttributes.CanPickR15
local rigAccessWatch: { [Player]: RBXScriptConnection } = {}

local function publishRigAccess(player: Player)
⇥local isAdmin = player:GetAttribute(Keys.PlayerAttributes.IsAdmin) == true
⇥player:SetAttribute(CAN_PICK_R15, RigChoice.canPickR15(player.UserId, isAdmin, RigAccess.Config))
end

local function onPlayerAdded(player: Player)
⇥local source = friendSource
⇥if source ~= nil then
⇥⇥source:AddHuman(player.UserId)
⇥end
⇥if rigAccessWatch[player] == nil then -- (audit 2026-11-12, shared#47)
⇥⇥rigAccessWatch[player] = player:GetAttributeChangedSignal(Keys.PlayerAttributes.IsAdmin):Connect(function()
⇥⇥⇥publishRigAccess(player)
⇥⇥end)
⇥⇥publishRigAccess(player)
⇥end
end

local function onPlayerRemoving(player: Player)
⇥local source = friendSource
⇥if source ~= nil then
⇥⇥source:RemoveHuman(player.UserId)
⇥end
⇥local watch = rigAccessWatch[player] -- (audit 2026-11-12, shared#47)
⇥if watch ~= nil then
⇥⇥watch:Disconnect()
⇥⇥rigAccessWatch[player] = nil
⇥end
end
]==], [==[local function onPlayerAdded(player: Player)
⇥local source = friendSource
⇥if source ~= nil then
⇥⇥source:AddHuman(player.UserId)
⇥end
end

local function onPlayerRemoving(player: Player)
⇥local source = friendSource
⇥if source ~= nil then
⇥⇥source:RemoveHuman(player.UserId)
⇥end
end
]==] },
	{ [==[⇥return RigChoice.forPlayer(setting, userId, isAdmin, RigAccess.Config) -- (audit 2026-11-12, shared#47) the server-only list
]==], [==[⇥return RigChoice.forPlayer(setting, userId, isAdmin)
]==] },
	{ [==[local Wardrobe = require(script.Wardrobe)
local RigAccess = require(script.RigAccess) -- (audit 2026-11-12, shared#47) who may pick R15: a server-only list
]==], [==[local Wardrobe = require(script.Wardrobe)
]==] },
} },
{ "ReplicatedStorage.Shared.Config.AvatarConfig", 4159887531, 3597220761, {
	{ [==[⇥⇥MaxPerLook = 16,
⇥⇥Timeout = 2,
⇥⇥-- (audit 2026-11-13, Lows: server_meta#52) a "Missing" answer (HTTP 400 / 404 / invalid) is trusted this long, then the
⇥⇥-- id is looked up again when a look has it; before, for the server's whole life
⇥⇥MissingSeconds = 600,
]==], [==[⇥⇥MaxPerLook = 16,
⇥⇥Timeout = 2,
]==] },
	{ [==[⇥⇥CacheSeconds = 600, -- a human's friend list is reused for this long (rejoins)
⇥⇥-- (audit 2026-11-13, Lows: server_meta#51) a friend whose avatar could not be fetched is handed out again after this
⇥⇥-- long (behind the friends no bot wore yet); before, never again on that server
⇥⇥FailedRetryAfter = 120,
]==], [==[⇥⇥CacheSeconds = 600, -- a human's friend list is reused for this long (rejoins)
]==] },
	{ [==[⇥BuildAttempts = 2,
⇥BuildRetryWait = 1, -- (audit 2026-11-13, Lows: server_meta#52) seconds between two attempts of one build (a short backoff)
]==], [==[⇥BuildAttempts = 2,
]==] },
	{ [==[⇥-- (audit 2026-11-13, decision 3 / server_meta#14) a bot dressed in a present player's friend's look keeps the LOOK (the
⇥-- 10-03 pick) but its AvatarUserId record attribute stays unset, so no client learns the friend's UserId (headshots
⇥-- show the placeholder). false = the old behaviour (the friend's id replicated).
⇥HideFriendIds = true,

⇥-- (2026-11-08, user request; reference/avatar_r6) Which body combatants wear.]==], [==[⇥-- (2026-11-08, user request; reference/avatar_r6) Which body combatants wear.]==] },
	{ [==[⇥⇥-- (audit 2026-11-12, shared#47) this list replicates to every client. The server reads AvatarService/RigAccess (which
⇥⇥-- includes these ids) and publishes CanPickR15; once FinalLayout reads that attribute, move ids there, keep this empty.
⇥⇥SpecialUserIds = {} :: { number }, -- beyond the admins: UserIds allowed to pick R15
]==], [==[⇥⇥SpecialUserIds = {} :: { number }, -- beyond the admins: UserIds allowed to pick R15
]==] },
} },
{ "ServerScriptService.Server.Services.QueueService", 3091900543, 1635677037, {
	{ [==[function QueueService:MarkFound(entryIds: { string }, info: FoundInfo): { QueueEntry }
⇥local found = getCore():MarkFound(entryIds, info)
⇥RobloxEvents.queueFound(found, serverNow()) -- (audit 2026-11-13, rules + scale) queue time, once per search
⇥return found
end
]==], [==[function QueueService:MarkFound(entryIds: { string }, info: FoundInfo): { QueueEntry }
⇥return getCore():MarkFound(entryIds, info)
end
]==] },
	{ [==[local QueueTypes = require(script.QueueTypes)
local RobloxEvents = require(game:GetService("ServerScriptService").Server.Services.AnalyticsService.RobloxEvents) -- (audit 2026-11-13, rules + scale) analytics
]==], [==[local QueueTypes = require(script.QueueTypes)
]==] },
} },
{ "ServerScriptService.Server.Services.MatchmakingService.TeleportWatch", 3324853829, 1961897988, {
	{ [==[⇥local kick: (player: Player, message: string) -> () = options.Kick or function(player: Player, message: string)
⇥⇥RobloxEvents.kick(player, "LobbyReturnFailed") -- (audit 2026-11-13, rules + scale)
⇥⇥player:Kick(message)
⇥end
]==], [==[⇥local kick: (player: Player, message: string) -> () = options.Kick or function(player: Player, message: string)
⇥⇥player:Kick(message)
⇥end
]==] },
	{ [==[local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local RobloxEvents = require(game:GetService("ServerScriptService").Server.Services.AnalyticsService.RobloxEvents) -- (audit 2026-11-13, rules + scale) analytics
]==], [==[local Log = require(ReplicatedStorage.Shared.Utilities.Log)
]==] },
} },
{ "ServerScriptService.Server.Services.PartyService.SocialKit.Deployment", 2741363491, 351702083, {
	{ [==[-- MemoryStoreService on live servers, the shared MockMemoryStore in Studio. (audit 2026-11-13, rules + scale) every map call counts in
-- AnalyticsService/RequestMeter (same methods, forwarded).
function Deployment.GetMemoryStore(): any
⇥if Deployment.UseMocks() then
⇥⇥return RequestMeter.wrapMemoryStore(MockMemoryStore.shared())
⇥end
⇥return RequestMeter.wrapMemoryStore(MemoryStoreService)
end
]==], [==[-- MemoryStoreService on live servers, the shared MockMemoryStore in Studio.
function Deployment.GetMemoryStore(): any
⇥if Deployment.UseMocks() then
⇥⇥return MockMemoryStore.shared()
⇥end
⇥return MemoryStoreService
end
]==] },
	{ [==[local MockMemoryStore = require(script.Parent.MockMemoryStore)
local RequestMeter = require(game:GetService("ServerScriptService").Server.Services.AnalyticsService.RequestMeter) -- (audit 2026-11-13, rules + scale) "Budgets"
]==], [==[local MockMemoryStore = require(script.Parent.MockMemoryStore)
]==] },
} },
{ "ServerScriptService.Server.Services.DataService.RobloxDataStore", 4160976360, 2861625264, {
	{ [==[function RobloxDataStore.UpdateAsync(self: RobloxDataStore, key: string, transform: (any) -> any, userIds: { number }?): any
⇥RequestMeter.count("DataStore.Read") -- (audit 2026-11-13, rules + scale) one read + one write
⇥RequestMeter.count("DataStore.Write")
]==], [==[function RobloxDataStore.UpdateAsync(self: RobloxDataStore, key: string, transform: (any) -> any, userIds: { number }?): any
]==] },
	{ [==[function RobloxDataStore.GetAsync(self: RobloxDataStore, key: string): any
⇥RequestMeter.count("DataStore.Read") -- (audit 2026-11-13, rules + scale)
⇥return (self._store:GetAsync(key))
end
]==], [==[function RobloxDataStore.GetAsync(self: RobloxDataStore, key: string): any
⇥return (self._store:GetAsync(key))
end
]==] },
	{ [==[local DataStoreService = game:GetService("DataStoreService")

local RequestMeter = require(game:GetService("ServerScriptService").Server.Services.AnalyticsService.RequestMeter) -- (audit 2026-11-13, rules + scale) "Budgets"
]==], [==[local DataStoreService = game:GetService("DataStoreService")
]==] },
} },
{ "ServerStorage.Tests.Avatars.Integration.AvatarService.spec", 482666493, 1905139, {
	{ [==[⇥⇥⇥⇥local avatarUserId = bot.Record:GetAttribute(Keys.CombatantAttributes.AvatarUserId)
⇥⇥⇥⇥-- (audit 2026-11-13, decision 3) a friend's look keeps its UserId server-side only (AvatarConfig.HideFriendIds)
⇥⇥⇥⇥if source == "Friend" and AvatarConfig.HideFriendIds == true then
⇥⇥⇥⇥⇥t.expect(avatarUserId).toBeNil()
⇥⇥⇥⇥⇥avatarUserId = (AvatarService:GetLook(bot.Id) :: any).UserId
⇥⇥⇥⇥end
]==], [==[⇥⇥⇥⇥local avatarUserId = bot.Record:GetAttribute(Keys.CombatantAttributes.AvatarUserId)
]==] },
} },
{ "ServerStorage.Tests.Identity.Integration.IdentityLive.spec", 2316834311, 3211987664, {
	{ [==[⇥⇥⇥⇥⇥t.expect(look.Source).toBe(source)
⇥⇥⇥⇥⇥-- (audit 2026-11-13, decision 3) a friend's look keeps its UserId server-side only (AvatarConfig.HideFriendIds)
⇥⇥⇥⇥⇥if source == "Friend" and AvatarConfig.HideFriendIds == true then
⇥⇥⇥⇥⇥⇥t.expect(avatarUserId).toBeNil()
⇥⇥⇥⇥⇥⇥avatarUserId = look.UserId
⇥⇥⇥⇥⇥end
]==], [==[⇥⇥⇥⇥⇥t.expect(look.Source).toBe(source)
]==] },
	{ [==[local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local AvatarConfig = require(ReplicatedStorage.Shared.Config.AvatarConfig) -- (audit 2026-11-13, decision 3)
]==], [==[local Keys = require(ReplicatedStorage.Shared.Types.Keys)
]==] },
} },
{ "ServerScriptService.Server.Services.ProgressionService.RewardPolicy", 3368404551, 3524495212, {
	{ [==[-- Chat 24B (L1): true when a match of `source` grants no rewards. (audit 2026-11-13, Lows: server_meta#35) Fails
-- closed: only a RewardedSources source is rewarded; Custom, Test and an unknown or missing source grant nothing (nil
-- and unknown names were rewarded as "Queue").
function RewardPolicy.isUnrewardedSource(source: string?): boolean
⇥return source == nil or RewardPolicy.UnrewardedSources[source] == true or RewardPolicy.RewardedSources[source] ~= true
]==], [==[-- Chat 24B (L1): true when a match of `source` grants no rewards.
function RewardPolicy.isUnrewardedSource(source: string?): boolean
⇥return source ~= nil and RewardPolicy.UnrewardedSources[source] == true
]==] },
	{ [==[⇥match's source when the ids match — or nil when unknown, which is never rewarded (audit 2026-11-13, Lows: server_meta#35:
⇥it was treated as "Queue").
]==], [==[⇥match's source when the ids match — or nil when unknown (treated as "Queue").
]==] },
	{ [==[RewardPolicy.UnrewardedSources = table.freeze({ Custom = true, Test = true })

-- (audit 2026-11-13, Lows: server_meta#35) the match sources that ARE rewarded: only these pay (isUnrewardedSource fails
-- closed). MatchService stamps every results' Source: "Queue", "Custom" or "Test".
RewardPolicy.RewardedSources = table.freeze({ Queue = true })
]==], [==[RewardPolicy.UnrewardedSources = table.freeze({ Custom = true, Test = true })
]==] },
	{ [==[⇥Source (MatchService tags it) or, for the running match, MatchService:GetMatchSource().
⇥(audit 2026-11-13, Lows: server_meta#35) Only a RewardedSources source ("Queue") is rewarded: an unknown or
⇥missing source grants nothing (it was paid as "Queue").
]==], [==[⇥Source (MatchService tags it) or, for the running match, MatchService:GetMatchSource(); unknown or
⇥missing = "Queue" (rewarded).
]==] },
	{ [==[function RewardPolicy.isNoRewardsMatch(results: any, currentMatchId: string?, currentSettings: any): boolean
⇥if RewardPolicy.isFailedMatch(results) then -- (audit 2026-11-13, decision 2) a failed match pays nothing
⇥⇥return true
⇥end
]==], [==[function RewardPolicy.isNoRewardsMatch(results: any, currentMatchId: string?, currentSettings: any): boolean
]==] },
	{ [==[RewardPolicy.UnrewardedSources = table.freeze({ Custom = true, Test = true })

-- (audit 2026-11-13, decision 2 / server_match#13) switches: a match that ended in an error pays nothing (true = the old
-- no-contest base), and under MinRewardSeconds of play a round pays no base, whole rounds included (0 = the old
-- Chat 49 rule: a whole round is never floored). Rewards.share and isNoRewardsMatch read them.
RewardPolicy.PayFailedMatches = false
RewardPolicy.MinRewardSeconds = 30

-- (audit 2026-11-13, decision 2) True when `results` come from a failed match (MatchMachine: an error end is a Draw with
-- Winner.Reason "Error") and failed matches do not pay.
function RewardPolicy.isFailedMatch(results: any): boolean
⇥return RewardPolicy.PayFailedMatches ~= true
⇥⇥and type(results) == "table"
⇥⇥and type(results.Winner) == "table"
⇥⇥and results.Winner.Reason == "Error"
end
]==], [==[RewardPolicy.UnrewardedSources = table.freeze({ Custom = true, Test = true })
]==] },
} },
{ "ServerScriptService.Server.Services.ProgressionService.Rewards", 3760280503, 4287882999, {
	{ [==[⇥local share = math.clamp(participation, 0, 1)
⇥if share >= 1 then
⇥⇥-- (audit 2026-11-13, decision 2 / server_match#13) a whole round under RewardPolicy.MinRewardSeconds of play pays no
⇥⇥-- base either (0 = off: as before, a whole round is never floored); partial rounds keep the config floor below
⇥⇥local playedFor = source.PlayedSeconds
⇥⇥if RewardPolicy.MinRewardSeconds > 0 and isFinite(playedFor) and playedFor < RewardPolicy.MinRewardSeconds then
⇥⇥⇥return 0
⇥⇥end
⇥⇥return 1
⇥end
]==], [==[⇥local share = math.clamp(participation, 0, 1)
⇥if share >= 1 then
⇥⇥return 1
⇥end
]==] },
	{ [==[local ProgressionConfig = require(ReplicatedStorage.Shared.Config.ProgressionConfig)
local RewardPolicy = require(script.Parent.RewardPolicy) -- (audit 2026-11-13, decision 2) MinRewardSeconds
]==], [==[local ProgressionConfig = require(ReplicatedStorage.Shared.Config.ProgressionConfig)
]==] },
} },
{ "ServerStorage.Tests.Data.Rewards.spec", 2011154889, 3219843833, {
	{ [==[⇥⇥-- (audit 2026-11-13, decision 2 / server_match#13) reversed behind RewardPolicy.MinRewardSeconds (30): under it a whole
⇥⇥-- round pays no base either (Chat 49 floored only partial rounds; MinRewardSeconds = 0 restores that)
⇥⇥t.it("a whole round under the minimum play time pays no base; at the minimum it pays it all", function()
⇥⇥⇥local short = Rewards.compute(played(1, 12), TEAM_ALPHA_WINS)
⇥⇥⇥t.expect(short.Share).toBe(0)
⇥⇥⇥t.expect(amounts(short).Win or 0).toBe(0)
⇥⇥⇥local enough = Rewards.compute(played(1, 30), TEAM_ALPHA_WINS)
⇥⇥⇥t.expect(enough.Share).toBe(1)
⇥⇥⇥t.expect(amounts(enough).Win).toBe(1200)
⇥⇥end)
]==], [==[⇥⇥t.it("a whole round is never floored, however short it was", function()
⇥⇥⇥local short = Rewards.compute(played(1, 12), TEAM_ALPHA_WINS)
⇥⇥⇥t.expect(short.Share).toBe(1)
⇥⇥⇥t.expect(amounts(short).Win).toBe(1200)
⇥⇥end)
]==] },
} },
{ "ServerScriptService.Server.Services.DataService.Migrations", 342142409, 3968465937, {
	{ [==[⇥[13] = v13ToV14, -- (audit 2026-11-13, decision 1) version-only bump that protects the PurchaseLog
⇥[14] = v14ToV15, -- (audit 2026-11-13, decision 6) version-only bump that protects the ranked record
]==], [==[⇥[13] = v13ToV14, -- (audit 2026-11-13, decision 1) version-only bump that protects the PurchaseLog
]==] },
	{ [==[⇥data.SchemaVersion = 14
⇥return data
end

--[[
⇥v14 -> v15 (audit 2026-11-13, decision 6; reference/audit_cleanup/findings/server_match.md #2). The profile-backed ranked
⇥record (Ranked) is new. Nothing to back-fill (ranked records lived only in server memory): only the version moves, like
⇥v13ToV14; ProfileSchema.reconcile leaves a profile without one as it is (no repair). Servers before v15 refuse v15 profiles
⇥as FutureVersion instead of dropping the record on their first save. `data` is run()'s private copy.
]]
local function v14ToV15(data: { [string]: any }, _context: MigrationContext): { [string]: any }
⇥data.SchemaVersion = 15
⇥return data
end
]==], [==[⇥data.SchemaVersion = 14
⇥return data
end
]==] },
	{ [==[Migrations.CurrentVersion = 15 -- (audit 2026-11-13) v13 -> v14: the PurchaseLog (decision 1); v14 -> v15: the ranked record (decision 6); both version only
]==], [==[Migrations.CurrentVersion = 14 -- (audit 2026-11-13, decision 1) v13 -> v14: the PurchaseLog (version only)
]==] },
	{ [==[⇥2026-11-06; steps 13 -> 14 and 14 -> 15: audit-server, 2026-11-13).
]==], [==[⇥2026-11-06; step 13 -> 14: audit-server, 2026-11-13).
]==] },
	{ [==[⇥     repair), and a server before v14 refuses v14 profiles as FutureVersion instead of dropping the log.
⇥  15 (audit 2026-11-13, decision 6, server_match#2) only the version moves: + Ranked (the profile-backed ranked record,
⇥     RankedService/RankedRecord, written by RankedService through DataService:Update while RankedConfig.Storage
⇥     UseDataStores and UseProfile are on; absent until the first ranked match); a server before v15 refuses v15
⇥     profiles as FutureVersion instead of dropping the record.
]==], [==[⇥     repair), and a server before v14 refuses v14 profiles as FutureVersion instead of dropping the log.
]==] },
	{ [==[⇥[12] = v12ToV13, -- (live audit: version-only bump that protects SkinByGun / Gems / Missions, 2026-11-06)
⇥[13] = v13ToV14, -- (audit 2026-11-13, decision 1) version-only bump that protects the PurchaseLog
]==], [==[⇥[12] = v12ToV13, -- (live audit: version-only bump that protects SkinByGun / Gems / Missions, 2026-11-06)
]==] },
	{ [==[⇥data.SchemaVersion = 13
⇥return data
end

--[[
⇥v13 -> v14 (audit 2026-11-13, decision 1; reference/audit_cleanup/findings/server_meta.md #5). The capped, server-only
⇥PurchaseLog is new. Nothing to back-fill (older purchases are only in Receipts): only the version moves, like v12ToV13;
⇥ProfileSchema.reconcile gives a profile without one {} without a repair. Servers before v14 refuse v14 profiles as
⇥FutureVersion instead of dropping the log on their first save. `data` is run()'s private copy.
]]
local function v13ToV14(data: { [string]: any }, _context: MigrationContext): { [string]: any }
⇥data.SchemaVersion = 14
⇥return data
end
]==], [==[⇥data.SchemaVersion = 13
⇥return data
end
]==] },
	{ [==[Migrations.CurrentVersion = 14 -- (audit 2026-11-13, decision 1) v13 -> v14: the PurchaseLog (version only)
]==], [==[Migrations.CurrentVersion = 13
]==] },
	{ [==[⇥2026-10-13; step 11 -> 12: InkShot Settings build, session settings-rebind, 2026-10-15; step 12 -> 13: live audit,
⇥2026-11-06; step 13 -> 14: audit-server, 2026-11-13).
]==], [==[⇥2026-10-13; step 11 -> 12: InkShot Settings build, session settings-rebind, 2026-10-15; step 12 -> 13: live audit,
⇥2026-11-06).
]==] },
	{ [==[⇥     FutureVersion ("Please rejoin") instead. RULE: every new top-level profile field bumps the version.
⇥  14 (audit 2026-11-13, decision 1, server_meta#5) only the version moves: + PurchaseLog (the server-only Robux
⇥     purchase log, StoreService/Store.logPurchase); ProfileSchema.reconcile gives a profile without one {} (no
⇥     repair), and a server before v14 refuses v14 profiles as FutureVersion instead of dropping the log.
]==], [==[⇥     FutureVersion ("Please rejoin") instead. RULE: every new top-level profile field bumps the version.
]==] },
} },
{ "ServerStorage.Tests.Data.RecentMatches.spec", 817145645, 3329376096, {
	{ [==[⇥⇥⇥t.expect(view.Stats.Matches).toBe(1) -- match-1 only: the id-less results pay nothing (audit 2026-11-13, Lows: server_meta#35)
]==], [==[⇥⇥⇥t.expect(view.Stats.Matches).toBe(2) -- match-1 and the id-less one
]==] },
	{ [==[⇥⇥⇥env.Progression:GrantMatchRewards(results(nil)) -- (audit 2026-11-13, Lows: server_meta#35) no MatchId: not rewarded
]==], [==[⇥⇥⇥env.Progression:GrantMatchRewards(results(nil)) -- rewarded, but no id to show
]==] },
	{ [==[t.expect(record.Profile.SchemaVersion).toBe(15) -- (audit 2026-11-13, decision 6) the chain ends at v15
]==], [==[t.expect(record.Profile.SchemaVersion).toBe(14) -- (audit 2026-11-13, decision 1) the chain ends at v14
]==] },
	{ [==[⇥⇥⇥-- -> v14 (version only: the purchase log, audit 2026-11-13, decision 1)
⇥⇥⇥-- -> v15 (version only: the ranked record, audit 2026-11-13, decision 6)
⇥⇥⇥t.expect(result.ToVersion).toBe(15)
⇥⇥⇥local data = result.Data
⇥⇥⇥t.expect(data.SchemaVersion).toBe(15)
]==], [==[⇥⇥⇥-- -> v14 (version only: the purchase log, audit 2026-11-13, decision 1)
⇥⇥⇥t.expect(result.ToVersion).toBe(14)
⇥⇥⇥local data = result.Data
⇥⇥⇥t.expect(data.SchemaVersion).toBe(14)
]==] },
	{ [==[t.expect(record.Profile.SchemaVersion).toBe(14) -- (audit 2026-11-13, decision 1) the chain ends at v14
]==], [==[t.expect(record.Profile.SchemaVersion).toBe(13) -- (live audit 2026-11-06) the chain ends at v13
]==] },
	{ [==[-> v13 (version only, 2026-11-06)
⇥⇥⇥-- -> v14 (version only: the purchase log, audit 2026-11-13, decision 1)
⇥⇥⇥t.expect(result.ToVersion).toBe(14)
⇥⇥⇥local data = result.Data
⇥⇥⇥t.expect(data.SchemaVersion).toBe(14)
]==], [==[-> v13 (version only, 2026-11-06)
⇥⇥⇥t.expect(result.ToVersion).toBe(13)
⇥⇥⇥local data = result.Data
⇥⇥⇥t.expect(data.SchemaVersion).toBe(13)
]==] },
} },
{ "ServerStorage.Tests.Data.WearSkin.spec", 1914735930, 482090809, {
	{ [==[t.expect(ProfileSchema.CurrentVersion).toBe(15) -- (live audit 2026-11-06) v13: a version-only bump so old servers refuse instead of dropping it; (audit 2026-11-13, decisions 1 and 6) v14 and v15 likewise
]==], [==[t.expect(ProfileSchema.CurrentVersion).toBe(14) -- (live audit 2026-11-06) v13: a version-only bump so old servers refuse instead of dropping it; (audit 2026-11-13, decision 1) v14 likewise
]==] },
	{ [==[t.expect(ProfileSchema.CurrentVersion).toBe(14) -- (live audit 2026-11-06) v13: a version-only bump so old servers refuse instead of dropping it; (audit 2026-11-13, decision 1) v14 likewise
]==], [==[t.expect(ProfileSchema.CurrentVersion).toBe(13) -- (live audit 2026-11-06) v13: a version-only bump so old servers refuse instead of dropping it
]==] },
} },
{ "ServerStorage.Tests.Shop.StorePacks.spec", 132665726, 2076817631, {
	{ [==[t.expect(ProfileSchema.CurrentVersion).toBe(15) -- (live audit 2026-11-06) v13: a version-only bump so old servers refuse instead of dropping Gems; (audit 2026-11-13, decisions 1 and 6) v14 and v15 likewise
]==], [==[t.expect(ProfileSchema.CurrentVersion).toBe(14) -- (live audit 2026-11-06) v13: a version-only bump so old servers refuse instead of dropping Gems; (audit 2026-11-13, decision 1) v14 likewise
]==] },
	{ [==[t.expect(ProfileSchema.CurrentVersion).toBe(14) -- (live audit 2026-11-06) v13: a version-only bump so old servers refuse instead of dropping Gems; (audit 2026-11-13, decision 1) v14 likewise
]==], [==[t.expect(ProfileSchema.CurrentVersion).toBe(13) -- (live audit 2026-11-06) v13: a version-only bump so old servers refuse instead of dropping Gems
]==] },
} },
{ "ServerStorage.Tests.Audit.Server.ResetData.spec", 3191627181, 2595804747, {
	{ [==[⇥⇥{ At = NOW - 60, PurchaseId = "r1", ProductId = 1001, Robux = 99, Kind = "Buy", Id = "TestBundle", Grant = "TestBundle" },
⇥}
⇥profile.Ranked = RankedRecord.new(1, NOW - 30) -- (audit 2026-11-13, decision 6) a ranked record (kept)
⇥profile.Ranked.Career.Matches = 4
]==], [==[⇥⇥{ At = NOW - 60, PurchaseId = "r1", ProductId = 1001, Robux = 99, Kind = "Buy", Id = "TestBundle", Grant = "TestBundle" },
⇥}
]==] },
	{ [==[-- Account history, reward idempotency and the player's own settings: kept.
-- (audit 2026-11-13, decision 6) + Ranked, the ranked record (earned rank and rating, abandon lockouts)
local ACCOUNT = { "CreatedAt", "LastLoginAt", "Logins", "Ranked", "RecentMatchIds", "SchemaVersion", "Settings" }
]==], [==[-- Account history, reward idempotency and the player's own settings: kept.
local ACCOUNT = { "CreatedAt", "LastLoginAt", "Logins", "RecentMatchIds", "SchemaVersion", "Settings" }
]==] },
	{ [==[local Rewards = require(Services.ProgressionService.Rewards) :: any
local RankedRecord = require(Services.RankedService.RankedRecord) :: any -- (audit 2026-11-13, decision 6)
]==], [==[local Rewards = require(Services.ProgressionService.Rewards) :: any
]==] },
	{ [==[⇥profile.Receipts = { "r1", "gift:p2" }
⇥profile.PurchaseLog = { -- (audit 2026-11-13, decision 1)
⇥⇥{ At = NOW - 60, PurchaseId = "r1", ProductId = 1001, Robux = 99, Kind = "Buy", Id = "TestBundle", Grant = "TestBundle" },
⇥}
]==], [==[⇥profile.Receipts = { "r1", "gift:p2" }
]==] },
	{ [==[-- (audit 2026-11-13, decision 1) + PurchaseLog, the record of the Robux purchases (support, refunds)
local PAID = { "Boosts", "CrateLog", "Crates", "Consumables", "Currency", "Gems", "GiftTokens", "PendingGift", "PurchaseLog", "Receipts" }
]==], [==[local PAID = { "Boosts", "CrateLog", "Crates", "Consumables", "Currency", "Gems", "GiftTokens", "PendingGift", "Receipts" }
]==] },
} },
}
]======]
part.Parent = holder
assert(loadstring(part.Value) ~= nil, "part does not compile")
return "stored part 14 of 17: " .. #(loadstring(part.Value) :: any)() .. " jobs"
