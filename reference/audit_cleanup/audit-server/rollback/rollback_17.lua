-- audit-server rollback part 17 of 17 (2026-11-12): stores reverse jobs only, changes no script
local SS = game:GetService("ServerStorage")
local holder = SS.DevTools:FindFirstChild("AuditServerRollback")
if holder == nil then
	holder = Instance.new("Folder")
	holder.Name = "AuditServerRollback"
	holder.Archivable = false
	holder.Parent = SS.DevTools
end
local part = holder:FindFirstChild("Part17") or Instance.new("StringValue")
part.Name = "Part17"
part.Archivable = false
part.Value = [======[
return {
{ "ServerScriptService.Server.Services.TeamService.TeamManager", 1976217376, 1318726813, {
	{ [==[⇥if slot > TeamConfig.MaxPaintOwnerId then
⇥⇥-- (audit 2026-11-13, Lows: server_match#48) out of fresh u8 owner ids: the lowest slot no tracked combatant
⇥⇥-- holds any more (its holder left) is reused. Fresh slots come first, so a leaver's ink turns friendly only past 255.
⇥⇥for reused = 1, TeamConfig.MaxPaintOwnerId do
⇥⇥⇥local holder = self._ownerSlots[reused]
⇥⇥⇥local held = if holder ~= nil then self._assignments[holder] else nil
⇥⇥⇥if held == nil or held.OwnerId ~= reused then
⇥⇥⇥⇥self._ownerSlots[reused] = assignment.Combatant.Id
⇥⇥⇥⇥self:_ensureOwnerValue(reused, self:GetOwnerColor(reused))
⇥⇥⇥⇥return reused
⇥⇥⇥end
⇥⇥end
⇥⇥-- Out of u8 owner ids: the combatant can still play but cannot paint distinctly.
⇥⇥return 0
⇥end
]==], [==[⇥if slot > TeamConfig.MaxPaintOwnerId then
⇥⇥-- Out of u8 owner ids: the combatant can still play but cannot paint distinctly.
⇥⇥return 0
⇥end
]==] },
	{ [==[-- Forgets a combatant (leaving). Its free-for-all slot stays reserved for this configuration ((audit 2026-11-13,
-- Lows: server_match#48) until the 255 fresh slots are out: then _slotFor may hand it to a newcomer).
]==], [==[-- Forgets a combatant (leaving). Its free-for-all slot stays reserved for this configuration.
]==] },
	{ [==[⇥  * Free-for-all: TeamId 0, each combatant gets its own owner slot 1..255 for the configuration.
⇥    Slots are never reused within a configuration while fresh ones remain, so ink left by someone who
⇥    left never turns friendly to a newcomer. (audit 2026-11-13, Lows: server_match#48) Once all 255
⇥    were handed out, a newcomer takes the lowest slot whose holder left (was owner 0: no paint, hostile
⇥    to nobody); with none free it still gets 0.
]==], [==[⇥  * Free-for-all: TeamId 0, each combatant gets its own owner slot 1..255 for the configuration.
⇥    Slots are never reused within a configuration, so ink left by someone who left never turns
⇥    friendly to a newcomer.
]==] },
} },
{ "ReplicatedStorage.Shared.Config.BundleCatalog", 1444949806, 238763190, {
	{ [==[⇥⇥ProductId = 3730873410, -- (audit 2026-11-13, round 4) "Koi Skin Bundle" (created 2026-11-13)
⇥⇥GiftProductId = 3730873447, -- (audit 2026-11-13, round 4) "Gift: Koi Skin Bundle"
]==], [==[⇥⇥ProductId = 0,
⇥⇥GiftProductId = 0,
]==] },
	{ [==[⇥⇥DisplayName = "KOI SKIN BUNDLE", -- (audit 2026-11-13, round 4) the player-facing name (was the 10-08 placeholder "TEST BUNDLE"; the Id stays)
]==], [==[⇥⇥DisplayName = "TEST BUNDLE",
]==] },
} },
{ "ReplicatedStorage.Shared.Config.MissionsConfig", 1490306824, 2386452760, {
	{ [==[⇥DailyReward = table.freeze({ Coins = 250, Gems = 10 }),
⇥-- (audit 2026-11-13, round 4: server_meta#40) the 00:00 UTC rollover redraws the daily slots. false (the
⇥-- default, the user's D3 pick: a daily pays when CLAIMED, never at completion) = a finished daily left unclaimed is
⇥-- lost then, as before; true = that rollover's one profile write first pays it exactly what its claim would (its
⇥-- coins and gems, Xp.Daily on the track). A product choice: the user's to make.
⇥AutoPayAtRollover = false,
]==], [==[⇥DailyReward = table.freeze({ Coins = 250, Gems = 10 }),
]==] },
	{ [==[⇥                  Each pays DailyReward when CLAIMED (D3), never at completion.
⇥                  (audit 2026-11-13, round 4: server_meta#40) AutoPayAtRollover (default false): true pays a
⇥                  finished, unclaimed one at the rollover instead of losing it.
]==], [==[⇥                  Each pays DailyReward when CLAIMED (D3), never at completion.
]==] },
} },
{ "ReplicatedStorage.Shared.Config.QueueConfig", 2503762813, 2804924372, {
	{ [==[⇥⇥JoinAttemptRefillPerSecond = 0.2,
⇥⇥-- (audit 2026-11-13, round 4: shared#33) a leave no longer refills the failed-join bucket (a rejoin used to reset it): it
⇥⇥-- refills by time; full buckets of players who left are dropped. false = the old reset on leave
⇥⇥KeepJoinAttemptsOnLeave = true,
]==], [==[⇥⇥JoinAttemptRefillPerSecond = 0.2,
]==] },
	{ [==[⇥⇥InviteRefillPerSecond = 0.2,
⇥⇥-- (audit 2026-11-13, round 4: shared#33) a leave no longer refills the inviter's bucket (a rejoin used to reset it): it
⇥⇥-- refills by time; full buckets of players who left are dropped. false = the old reset on leave
⇥⇥KeepInviteBudgetOnLeave = true,
]==], [==[⇥⇥InviteRefillPerSecond = 0.2,
]==] },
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
	{ [==[⇥⇥TeleportRetries = 3, -- TeleportInitFailed retries (TeleportWatch) before the search starts again
⇥⇥-- (audit 2026-11-13, round 4: server_match#7) how a match's reserved server is reserved and reached (TeleportAdapter;
⇥⇥-- the Creator Hub marks ReserveServer, ReserveServerAsync and TeleportToPrivateServer deprecated):
⇥⇥--   "AccessCode" (today's flow, the default and the rollback): ReserveServerAsync (ReserveServer its fallback) gives an
⇥⇥--   access code and the server's PrivateServerId, which keys the match record; teleports set ReservedServerAccessCode.
⇥⇥--   "ReservedServerId" (the recommended path): no reservation call; the lobby makes a GUID that keys the record and
⇥⇥--   stands where the access code stood (tickets, reconnect records, open-match entries); every teleport there sets
⇥⇥--   TeleportOptions.ReservedServerId to it and TeleportData carries it, for a match server whose PrivateServerId is
⇥⇥--   not the GUID (MatchPlaceReceiver). Switch only after the live two-server test, restarting every server either way
⇥⇥--   (a lobby on the other flow would read a ticket's handle wrongly).
⇥⇥ReserveFlow = "AccessCode" :: "AccessCode" | "ReservedServerId",
]==], [==[⇥⇥TeleportRetries = 3, -- TeleportInitFailed retries (TeleportWatch) before the search starts again
]==] },
} },
{ "ServerScriptService.Server.Services.MatchmakingService.TeleportAdapter", 4197673162, 860749836, {
	{ [==[⇥⇥-- (audit 2026-11-13, round 4: server_match#7) the config's flow: the Studio trip follows the switch
⇥⇥return TeleportAdapter.mock(flowOf(nil)) :: any
]==], [==[⇥⇥return TeleportAdapter.mock() :: any
]==] },
	{ [==[⇥⇥⇥-- (audit 2026-11-13, round 4: server_match#7) "ReservedServerId": recorded as the real one sends it
⇥⇥⇥-- (ReservedServerId, no access code, the GUID in a copy of the data)
⇥⇥⇥if flow == "ReservedServerId" then
⇥⇥⇥⇥table.insert(adapter.Teleports, {
⇥⇥⇥⇥⇥Kind = "Reserved",
⇥⇥⇥⇥⇥UserIds = userIdsOf(players),
⇥⇥⇥⇥⇥PlaceId = placeId,
⇥⇥⇥⇥⇥AccessCode = nil,
⇥⇥⇥⇥⇥ReservedServerId = accessCode,
⇥⇥⇥⇥⇥Data = withReservedKey(data, accessCode),
⇥⇥⇥⇥})
⇥⇥⇥⇥return true, nil
⇥⇥⇥end
⇥⇥⇥table.insert(adapter.Teleports, {
⇥⇥⇥⇥Kind = "Reserved",
]==], [==[⇥⇥⇥table.insert(adapter.Teleports, {
⇥⇥⇥⇥Kind = "Reserved",
]==] },
	{ [==[⇥⇥ReserveServer = function(_self: MockTeleportAdapter, placeId: number): (boolean, string?, string?, string?)
⇥⇥⇥if adapter.FailReserve then
⇥⇥⇥⇥return false, adapter.FailReserve, nil
⇥⇥⇥end
⇥⇥⇥counter += 1
⇥⇥⇥-- (audit 2026-11-13, round 4: server_match#7) "ReservedServerId": a stand-in GUID is the handle, the server and
⇥⇥⇥-- the 4th value (StudioTrip still finds the server by the reservation's AccessCode)
⇥⇥⇥if flow == "ReservedServerId" then
⇥⇥⇥⇥local guid = "mock-reserved-" .. tostring(counter)
⇥⇥⇥⇥table.insert(adapter.Reservations, { PlaceId = placeId, AccessCode = guid, PrivateServerId = guid, ReservedServerId = guid })
⇥⇥⇥⇥return true, guid, guid, guid
⇥⇥⇥end
]==], [==[⇥⇥ReserveServer = function(_self: MockTeleportAdapter, placeId: number): (boolean, string?, string?)
⇥⇥⇥if adapter.FailReserve then
⇥⇥⇥⇥return false, adapter.FailReserve, nil
⇥⇥⇥end
⇥⇥⇥counter += 1
]==] },
	{ [==[function TeleportAdapter.mock(reserveFlow: ReserveFlow?): MockTeleportAdapter
⇥local counter = 0
⇥local adapter: MockTeleportAdapter
⇥-- (audit 2026-11-13, round 4: server_match#7) "AccessCode" unless told (specs stay put whatever the switch)
⇥local flow: ReserveFlow = if reserveFlow == "ReservedServerId" then "ReservedServerId" else "AccessCode"
]==], [==[function TeleportAdapter.mock(): MockTeleportAdapter
⇥local counter = 0
⇥local adapter: MockTeleportAdapter
]==] },
	{ [==[⇥⇥local options = Instance.new("TeleportOptions")
⇥⇥-- (audit 2026-11-13, round 4: server_match#7) "ReservedServerId": `accessCode` is the match's GUID (ReserveServer's
⇥⇥-- handle): TeleportOptions.ReservedServerId, and a copy of the TeleportData carries it for the match server
⇥⇥if flow == "ReservedServerId" then
⇥⇥⇥(options :: any).ReservedServerId = accessCode
⇥⇥⇥data = withReservedKey(data, accessCode)
⇥⇥else
⇥⇥⇥options.ReservedServerAccessCode = accessCode
⇥⇥end
]==], [==[⇥⇥local options = Instance.new("TeleportOptions")
⇥⇥options.ReservedServerAccessCode = accessCode
]==] },
	{ [==[⇥⇥⇥return service:ReserveServer(placeId) -- (audit 2026-11-13, round 4: server_match#7) TeleportService or a spec's fake
]==], [==[⇥⇥⇥return (TeleportService :: any):ReserveServer(placeId)
]==] },
	{ [==[⇥function adapter.ReserveServer(_self: TeleportAdapter, placeId: number): (boolean, string?, string?, string?)
⇥⇥-- (audit 2026-11-13, round 4: server_match#7) "ReservedServerId": nothing to reserve or call; the GUID names the
⇥⇥-- server (the first TeleportAsync with it starts it) and keys the match record
⇥⇥if flow == "ReservedServerId" then
⇥⇥⇥local guid = newGuid()
⇥⇥⇥return true, guid, guid, guid
⇥⇥end
⇥⇥-- (matchmaking 2026-10-20, F5) ReserveServerAsync -> (accessCode, privateServerId); the deprecated call stays the
⇥⇥-- fallback should the new one fail or not name the private server (the match record is keyed by it)
⇥⇥local ok, accessCode, privateServerId = pcall(function()
⇥⇥⇥return service:ReserveServerAsync(placeId) -- (audit 2026-11-13, round 4: server_match#7) TeleportService or a spec's fake
]==], [==[⇥function adapter.ReserveServer(_self: TeleportAdapter, placeId: number): (boolean, string?, string?)
⇥⇥-- (matchmaking 2026-10-20, F5) ReserveServerAsync -> (accessCode, privateServerId); the deprecated call stays the
⇥⇥-- fallback should the new one fail or not name the private server (the match record is keyed by it)
⇥⇥local ok, accessCode, privateServerId = pcall(function()
⇥⇥⇥return TeleportService:ReserveServerAsync(placeId)
]==] },
	{ [==[⇥⇥⇥⇥service:TeleportAsync(placeId, players, options) -- (audit 2026-11-13, round 4: server_match#7) TeleportService or a spec's fake
]==], [==[⇥⇥⇥⇥TeleportService:TeleportAsync(placeId, players, options)
]==] },
	{ [==[⇥return ids
end

-- (audit 2026-11-13, round 4: server_match#7) The flow: the one given, else QueueConfig.Matchmaking.ReserveFlow;
-- anything but "ReservedServerId" is today's "AccessCode".
local function flowOf(given: ReserveFlow?): ReserveFlow
⇥local value: any = if given ~= nil then given else (QueueConfig :: any).Matchmaking.ReserveFlow
⇥return if value == "ReservedServerId" then "ReservedServerId" else "AccessCode"
end

-- (audit 2026-11-13, round 4: server_match#7) The "ReservedServerId" flow's TeleportData: a copy with
-- ReservedServerId = the GUID (TeleportWatch resends the caller's table); a hint that is not a table stays as it is.
local function withReservedKey(data: any?, guid: string): any?
⇥if data ~= nil and type(data) ~= "table" then
⇥⇥return data
⇥end
⇥local copy: { [string]: any } = if data ~= nil then table.clone(data) else {}
⇥copy.ReservedServerId = guid
⇥return copy
end

-- (audit 2026-11-13, round 4: server_match#7) real()'s stand-ins for specs: a fake TeleportService
-- (ReserveServerAsync, ReserveServer, TeleportAsync), the flow (default the config's) and the GUID maker (default
-- HttpService:GenerateGUID(false)).
export type RealOptions = { Service: any?, Flow: ReserveFlow?, NewGuid: (() -> string)? }

function TeleportAdapter.real(log: Log.Logger?, overrides: RealOptions?): TeleportAdapter
⇥local logger = log or Log.new("TeleportAdapter")
⇥local adapter = { IsMock = false }
⇥-- (audit 2026-11-13, round 4: server_match#7) TeleportService (or a spec's fake), the flow, the GUID maker
⇥local given: RealOptions = overrides or {}
⇥local service: any = given.Service or TeleportService
⇥local flow = flowOf(given.Flow)
⇥local newGuid: () -> string = given.NewGuid or function(): string
⇥⇥return HttpService:GenerateGUID(false)
⇥end
]==], [==[⇥return ids
end

function TeleportAdapter.real(log: Log.Logger?): TeleportAdapter
⇥local logger = log or Log.new("TeleportAdapter")
⇥local adapter = { IsMock = false }
]==] },
	{ [==[⇥ReserveServer: (self: MockTeleportAdapter, placeId: number) -> (boolean, string?, string?, string?), -- (audit 2026-11-13, round 4: server_match#7)
]==], [==[⇥ReserveServer: (self: MockTeleportAdapter, placeId: number) -> (boolean, string?, string?),
]==] },
	{ [==[-- (audit 2026-11-13, round 4: server_match#7) ReservedServerId: the "ReservedServerId" flow's GUID (a reservation's AccessCode and
-- PrivateServerId are it too; a teleport there has no AccessCode, as the real one sets none)
export type MockReservation = { PlaceId: number, AccessCode: string, PrivateServerId: string, ReservedServerId: string? }
export type MockTeleport = { Kind: "Reserved" | "Place", UserIds: { number }, PlaceId: number, AccessCode: string?, Data: any, ReservedServerId: string? }
]==], [==[export type MockReservation = { PlaceId: number, AccessCode: string, PrivateServerId: string }
export type MockTeleport = { Kind: "Reserved" | "Place", UserIds: { number }, PlaceId: number, AccessCode: string?, Data: any }
]==] },
	{ [==[-- (audit 2026-11-13, round 4: server_match#7) QueueConfig.Matchmaking.ReserveFlow: how a match's reserved server is reached
export type ReserveFlow = "AccessCode" | "ReservedServerId"

export type TeleportAdapter = {
⇥IsMock: boolean,
⇥-- (true, accessCode, privateServerId) or (false, error).
⇥-- (audit 2026-11-13, round 4: server_match#7) "ReservedServerId": (true, guid, guid, guid), the GUID being the handle
⇥-- TeleportToReserved takes in the access code's place, the match record's key and (4th) the ReservedServerId
⇥ReserveServer: (self: TeleportAdapter, placeId: number) -> (boolean, string?, string?, string?),
]==], [==[export type TeleportAdapter = {
⇥IsMock: boolean,
⇥-- (true, accessCode, privateServerId) or (false, error).
⇥ReserveServer: (self: TeleportAdapter, placeId: number) -> (boolean, string?, string?),
]==] },
	{ [==[local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig) -- (audit 2026-11-13, round 4: server_match#7) ReserveFlow
]==], [==[local Log = require(ReplicatedStorage.Shared.Utilities.Log)
]==] },
	{ [==[local HttpService = game:GetService("HttpService") -- (audit 2026-11-13, round 4: server_match#7) the ReservedServerId GUID
local TeleportService = game:GetService("TeleportService")
]==], [==[local TeleportService = game:GetService("TeleportService")
]==] },
	{ [==[⇥(audit 2026-11-13, round 4: server_match#7) Two flows, QueueConfig.Matchmaking.ReserveFlow (real() and
⇥mock() take one for specs). "AccessCode", the default, is all of the above, unchanged. "ReservedServerId" (the Creator
⇥Hub's recommended path; ReserveServer, ReserveServerAsync and TeleportToPrivateServer are marked deprecated): ReserveServer
⇥calls nothing and returns one new GUID (HttpService:GenerateGUID) as the access code, the private server id and a 4th
⇥value, the ReservedServerId; TeleportToReserved reads its `accessCode` as that GUID: TeleportOptions.ReservedServerId (the
⇥first teleport starts the server, later ones join it) and a copy of the TeleportData with ReservedServerId = the GUID,
⇥for a match server whose game.PrivateServerId is not the GUID (MatchPlaceReceiver). mock() is "AccessCode" unless told
⇥(specs stay put); default() hands it the config's flow (the Studio trip follows the switch). The deprecated ReserveServer
⇥fallback stays in the "AccessCode" flow: that flow must not change, and the call is pcall-wrapped (a plain failure once
⇥Roblox removes it).
⇥Owner: Chat 21.
]]
]==], [==[⇥Owner: Chat 21.
]]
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
{ "ReplicatedStorage.Shared.Config.ShopCatalog", 3409985849, 2063095439, {
	{ [==[local DEAL_GIFT_PRODUCT_IDS: { [string]: number } = {
⇥Common = 3730873164,
⇥Uncommon = 3730873223,
⇥Rare = 3730873275,
⇥Epic = 3730873315,
⇥Legendary = 3730873375,
}
]==], [==[local DEAL_GIFT_PRODUCT_IDS: { [string]: number } = {
⇥Common = 0,
⇥Uncommon = 0,
⇥Rare = 0,
⇥Epic = 0,
⇥Legendary = 0,
}
]==] },
	{ [==[local PACK_GIFT_PRODUCT_IDS: { [string]: number } = {
⇥Gems500 = 3730872689,
⇥Gems1200 = 3730872752,
⇥Gems3000 = 3730872847,
⇥Gems6500 = 3730872877,
⇥Gems15000 = 3730872924,
⇥Coins5000 = 3730872960,
⇥Coins12000 = 3730872996,
⇥Coins30000 = 3730873027,
⇥Coins65000 = 3730873080,
⇥Coins150000 = 3730873124,
}
]==], [==[local PACK_GIFT_PRODUCT_IDS: { [string]: number } = {
⇥Gems500 = 0,
⇥Gems1200 = 0,
⇥Gems3000 = 0,
⇥Gems6500 = 0,
⇥Gems15000 = 0,
⇥Coins5000 = 0,
⇥Coins12000 = 0,
⇥Coins30000 = 0,
⇥Coins65000 = 0,
⇥Coins150000 = 0,
}
]==] },
	{ [==[local DEAL_PRODUCT_IDS: { [string]: number } = {
⇥-- [SkinId] = productId: one product per deal skin
⇥InkAK_ButtonBlue = 3730873486,
⇥InkAK_Chalk = 3730873518,
⇥InkAK_CometGrey = 3730873578,
⇥InkAK_DripStripes = 3730874613,
⇥InkAK_EventHorizon = 3730876795,
⇥InkAK_HiScore = 3730876857,
⇥InkAK_KoiPond = 3730876969,
⇥InkAK_Meteorite = 3730875421,
⇥InkAK_PixelCamo = 3730874686,
⇥InkAK_RicePaper = 3730873637,
⇥InkAK_TidePool = 3730876045,
⇥InkAK_Wildstyle = 3730877044,
⇥InkBurstRifle_BrickRed = 3730873720,
⇥InkBurstRifle_CherryBlossom = 3730874813,
⇥InkBurstRifle_DragonGate = 3730877150,
⇥InkBurstRifle_Overclock = 3730877304,
⇥InkBurstRifle_Scanline = 3730874939,
⇥InkBurstRifle_Starfield = 3730874987,
⇥InkBurstRifle_ThrowUp = 3730876466,
⇥InkPistol_Aurora = 3730875046,
⇥InkPistol_CabinetBlack = 3730873775,
⇥InkPistol_HoloChip = 3730875869,
⇥InkPistol_MoonDust = 3730873864,
⇥InkPistol_PaperLantern = 3730875099,
⇥InkPistol_PrimerGrey = 3730873956,
⇥InkPistol_RiverStone = 3730874033,
⇥InkPistol_Stencil = 3730875150,
⇥InkPistol_Supernova = 3730876567,
⇥InkRPG_GridRunner = 3730875209,
⇥InkRPG_HazardTape = 3730876190,
⇥InkRPG_InkWash = 3730874102,
⇥InkRPG_Satellite = 3730874155,
⇥InkShotgun_Bamboo = 3730874189,
⇥InkShotgun_BubbleLetters = 3730876236,
⇥InkShotgun_GildedComet = 3730876301,
⇥InkShotgun_JoystickRed = 3730874228,
⇥InkShotgun_Lotus = 3730876353,
⇥InkShotgun_NeonTube = 3730876409,
⇥InkShotgun_NightSky = 3730874270,
⇥InkShotgun_TrafficCone = 3730874345,
⇥InkSniper_CheckerTag = 3730875264,
⇥InkSniper_GoldenCarp = 3730876653,
⇥InkSniper_Masterpiece = 3730877402,
⇥InkSniper_Nebula = 3730877500,
⇥InkSniper_OrbitRings = 3730875321,
⇥InkSniper_Synthwave = 3730876721,
⇥InkSniper_Tide = 3730875359,
⇥InkSniper_TokenGold = 3730874535,
}
]==], [==[local DEAL_PRODUCT_IDS: { [string]: number } = {
⇥-- [SkinId] = productId, e.g. InkAK_Chalk = 1234567890
}
]==] },
	{ [==[local PACK_PRODUCT_IDS: { [string]: number } = {
⇥Gems500 = 3730871956,
⇥Gems1200 = 3730872071,
⇥Gems3000 = 3730872128,
⇥Gems6500 = 3730872159, -- (Shop v2)
⇥Gems15000 = 3730872374,
⇥Coins5000 = 3730872437,
⇥Coins12000 = 3730872478,
⇥Coins30000 = 3730872521,
⇥Coins65000 = 3730872568,
⇥Coins150000 = 3730872630,
}
]==], [==[local PACK_PRODUCT_IDS: { [string]: number } = {
⇥Gems500 = 0,
⇥Gems1200 = 0,
⇥Gems3000 = 0,
⇥Gems6500 = 0, -- (Shop v2)
⇥Gems15000 = 0,
⇥Coins5000 = 0,
⇥Coins12000 = 0,
⇥Coins30000 = 0,
⇥Coins65000 = 0,
⇥Coins150000 = 0,
}
]==] },
	{ [==[-- Developer product ids. 0 / absent = not created yet (SOON live; Studio tests it).
-- (audit 2026-11-13, round 4) filled with the 75 Developer Products created 2026-11-13 (fixed prices, Managed pricing off;
-- reference/audit_cleanup/products/products.tsv): every deal, pack and gift below, and the bundle's two (BundleCatalog).
]==], [==[-- Developer product ids. 0 / absent = not created yet (SOON live; Studio tests it).
]==] },
} },
{ "ServerScriptService.Server.Modes.GunGameMode", 737136175, 1380399236, {
	{ [==[⇥⇥-- (audit 2026-11-13, round 4: shared#23) Exists: the archetype module is there (the server never requires client code)
⇥⇥local definition = WeaponData.Get(weaponId)
⇥⇥return definition ~= nil and ArchetypeRegistry.Exists(definition.Archetype)
]==], [==[⇥⇥return WeaponData.Get(weaponId) ~= nil and ArchetypeRegistry.IsImplemented(weaponId)
]==] },
} },
{ "ServerStorage.Tests.Rotation.MatchServerBoot.spec", 1450401198, 3566278108, {
	{ [==[⇥⇥⇥-- (audit 2026-11-13, round 4: server_match#7) keyed by the record's ReservedServerId (`key`), else the PrivateServerId
⇥⇥⇥local close = string.find(source, "registry:Close(queueId, key)", bind, true)
]==], [==[⇥⇥⇥local close = string.find(source, "registry:Close(queueId, privateServerId)", bind, true)
]==] },
} },
{ "ServerStorage.Tests.Lobby.WeaponsModel.spec", 2065361253, 3415055618, {
	{ [==[.Text).toBe("GET IT IN THE KOI SKIN BUNDLE") -- (audit 2026-11-13, round 4) the catalog's name]==], [==[.Text).toBe("GET IT IN THE TEST BUNDLE")]==] },
} },
{ "ServerStorage.Tests.Lobby.WeaponsFinalModel.spec", 4261987687, 2164916106, {
	{ [==[SourceText).toBe("KOI SKIN BUNDLE") -- (audit 2026-11-13, round 4) the catalog's name]==], [==[SourceText).toBe("TEST BUNDLE")]==] },
	{ [==[(the Koi Crate, the KOI SKIN BUNDLE)]==], [==[(the Koi Crate, the TEST BUNDLE)]==] },
} },
}
]======]
part.Parent = holder
assert(loadstring(part.Value) ~= nil, "part does not compile")
return "stored part 17 of 17: " .. #(loadstring(part.Value) :: any)() .. " jobs"
