"""R3 (RULES_AND_SCALE.md, 2026-11-13): "Knowing what happens" + "Budgets" (audit-server). Checked by tools/check_draft.py.

New (server only, no service requires): AnalyticsService/RequestMeter (DataStore + MemoryStore requests per minute) and
AnalyticsService/RobloxEvents (Roblox AnalyticsService custom events: QueueTime, MatchFill, TeleportFailed, Kick,
SaveFailed; ids / playlists / categories only; Studio counts only), the read-only admin command `budgets`, and
Audit/Server/Telemetry.spec. Hooks: QueueService:MarkFound (queue time), MatchPlaceReceiver match start (fill),
MatchmakingService (teleport retry / give-up / launch failures), the kick paths (SecurityService, AdminService,
ProfileManager, TeleportWatch), ProfileManager saves, SocialKit/Deployment (MemoryStore wrapper), RobloxDataStore.
"""

NAME = "R3"
S = "ServerScriptService.Server.Services."
NOTE = "-- (audit 2026-11-13, rules + scale)"
EVENTS_REQ = 'local RobloxEvents = require(game:GetService("ServerScriptService").Server.Services.AnalyticsService.RobloxEvents) ' + NOTE + " analytics\n"
METER_REQ = 'local RequestMeter = require(game:GetService("ServerScriptService").Server.Services.AnalyticsService.RequestMeter) ' + NOTE + ' "Budgets"\n'
PHASES_REQ = "local MatchPhases = require(ReplicatedStorage.Shared.Modes.MatchPhases) -- (audit 2026-11-12, modular) the phase sets' one owner\n"

JOBS = [
    (S + "QueueService", "pull", [
        ("local QueueTypes = require(script.QueueTypes)\n", "local QueueTypes = require(script.QueueTypes)\n" + EVENTS_REQ),
        ("function QueueService:MarkFound(entryIds: { string }, info: FoundInfo): { QueueEntry }\n⇥return getCore():MarkFound(entryIds, info)\nend\n",
         "function QueueService:MarkFound(entryIds: { string }, info: FoundInfo): { QueueEntry }\n⇥local found = getCore():MarkFound(entryIds, info)\n"
         "⇥RobloxEvents.queueFound(found, serverNow()) " + NOTE + " queue time, once per search\n⇥return found\nend\n"),
    ]),
    (S + "MatchmakingService.MatchPlaceReceiver", "after", [
        (PHASES_REQ, PHASES_REQ + EVENTS_REQ),
        ("⇥⇥log:Info(\"match %s started: %d of %d human(s) here, %d seat(s)\", parsed.MatchId, present, #parsed.UserIds, seats)\n",
         "⇥⇥log:Info(\"match %s started: %d of %d human(s) here, %d seat(s)\", parsed.MatchId, present, #parsed.UserIds, seats)\n"
         "⇥⇥RobloxEvents.matchFill(parsed.QueueId, present, if parsed.Settings.BotFill == true then math.max(0, seats - present) else 0) " + NOTE + "\n"),
    ]),
    (S + "MatchmakingService", "after", [
        (PHASES_REQ, PHASES_REQ + EVENTS_REQ),
        ("⇥⇥log:Warn(\"launch for %s failed: %s\", plan.QueueId, tostring(reason))\n",
         "⇥⇥log:Warn(\"launch for %s failed: %s\", plan.QueueId, tostring(reason))\n⇥⇥RobloxEvents.launchFailed(plan.QueueId, tostring(reason)) " + NOTE + "\n"),
        ("local function giveUpTeleport(player: Player, pending: TeleportWatch.Pending, reason: string)\n⇥if player.Parent == nil then\n",
         "local function giveUpTeleport(player: Player, pending: TeleportWatch.Pending, reason: string)\n⇥RobloxEvents.teleportFailed(player, reason, pending.QueueId, true) " + NOTE + "\n⇥if player.Parent == nil then\n"),
        ("⇥⇥⇥log:Warn(\"solo launch for %s failed: %s\", playlist.Id, tostring(failure))\n",
         "⇥⇥⇥log:Warn(\"solo launch for %s failed: %s\", playlist.Id, tostring(failure))\n⇥⇥⇥RobloxEvents.teleportFailed(player, failure or \"LaunchFailed\", playlist.Id, true) " + NOTE + "\n"),
        ("⇥⇥⇥⇥QueueService:SetJoining(userIdsOf(players), QueueConfig.Matchmaking.TeleportHold, \"TeleportRetry\")\n⇥⇥⇥end,\n",
         "⇥⇥⇥⇥QueueService:SetJoining(userIdsOf(players), QueueConfig.Matchmaking.TeleportHold, \"TeleportRetry\")\n"
         "⇥⇥⇥⇥for _, retried in players do " + NOTE + " a failed try, retried\n⇥⇥⇥⇥⇥RobloxEvents.teleportFailed(retried, _reason, _pending.QueueId, false)\n⇥⇥⇥⇥end\n⇥⇥⇥end,\n"),
    ]),
    (S + "SecurityService", "after", [
        ("local SuspicionModel = require(script.SuspicionModel)\n", "local SuspicionModel = require(script.SuspicionModel)\n" + EVENTS_REQ),
        ("⇥⇥log:Warn(\"refused to kick %s in Studio\", player.Name)\n⇥⇥return\n⇥end\n⇥player:Kick(message)\nend\n",
         "⇥⇥log:Warn(\"refused to kick %s in Studio\", player.Name)\n⇥⇥return\n⇥end\n⇥RobloxEvents.kick(player, \"Security\") " + NOTE + "\n⇥player:Kick(message)\nend\n"),
    ]),
    (S + "AdminService", "after", [
        ("local Registry = require(script.Registry)\n", "local Registry = require(script.Registry)\n" + EVENTS_REQ),
        ("⇥⇥⇥player:Kick(message)\n⇥⇥end,\n⇥⇥Ban = function(",
         "⇥⇥⇥RobloxEvents.kick(player, \"Admin\") " + NOTE + "\n⇥⇥⇥player:Kick(message)\n⇥⇥end,\n⇥⇥Ban = function("),
        ("⇥⇥⇥⇥(Players :: any):BanAsync(config)\n",
         "⇥⇥⇥⇥(Players :: any):BanAsync(config)\n⇥⇥⇥⇥RobloxEvents.kick(nil, \"AdminBan\") " + NOTE + " counted only (no Player to log with)\n"),
    ]),
    (S + "DataService.ProfileManager", "after", [
        ("local Util = require(script.Parent.Util)\n", "local Util = require(script.Parent.Util)\n" + EVENTS_REQ),
        ("⇥⇥_kick = deps.Kick or function(player: Player, message: string)\n⇥⇥⇥player:Kick(message)\n⇥⇥end,\n",
         "⇥⇥_kick = deps.Kick or function(player: Player, message: string)\n⇥⇥⇥RobloxEvents.kick(player, \"DataLoad\") " + NOTE + "\n⇥⇥⇥player:Kick(message)\n⇥⇥end,\n"),
        ("⇥⇥self._log:Error(\"%s: failed: %s\", label, tostring(err))\n⇥⇥return false, \"Failed\"\n",
         "⇥⇥self._log:Error(\"%s: failed: %s\", label, tostring(err))\n⇥⇥RobloxEvents.saveFailed(profile.Player, reason, \"Failed\") " + NOTE + "\n⇥⇥return false, \"Failed\"\n"),
        ("⇥⇥self:_onLockLost(profile, outcome.Detail or \"\")\n⇥⇥return false, \"LockLost\"\n",
         "⇥⇥self:_onLockLost(profile, outcome.Detail or \"\")\n⇥⇥RobloxEvents.saveFailed(profile.Player, reason, \"LockLost\") " + NOTE + "\n⇥⇥return false, \"LockLost\"\n"),
        ("⇥⇥self._log:Error(\"%s: %s %s\", label, outcome.Kind, outcome.Detail or \"\")\n⇥⇥return false, outcome.Kind\n",
         "⇥⇥self._log:Error(\"%s: %s %s\", label, outcome.Kind, outcome.Detail or \"\")\n⇥⇥RobloxEvents.saveFailed(profile.Player, reason, outcome.Kind) " + NOTE + "\n⇥⇥return false, outcome.Kind\n"),
    ]),
    (S + "MatchmakingService.TeleportWatch", "pull", [
        ("local Log = require(ReplicatedStorage.Shared.Utilities.Log)\n", "local Log = require(ReplicatedStorage.Shared.Utilities.Log)\n" + EVENTS_REQ),
        ("⇥local kick: (player: Player, message: string) -> () = options.Kick or function(player: Player, message: string)\n⇥⇥player:Kick(message)\n⇥end\n",
         "⇥local kick: (player: Player, message: string) -> () = options.Kick or function(player: Player, message: string)\n"
         "⇥⇥RobloxEvents.kick(player, \"LobbyReturnFailed\") " + NOTE + "\n⇥⇥player:Kick(message)\n⇥end\n"),
    ]),
    (S + "PartyService.SocialKit.Deployment", "pull", [
        ("local MockMemoryStore = require(script.Parent.MockMemoryStore)\n", "local MockMemoryStore = require(script.Parent.MockMemoryStore)\n" + METER_REQ),
        ("-- MemoryStoreService on live servers, the shared MockMemoryStore in Studio.\nfunction Deployment.GetMemoryStore(): any\n"
         "⇥if Deployment.UseMocks() then\n⇥⇥return MockMemoryStore.shared()\n⇥end\n⇥return MemoryStoreService\nend\n",
         "-- MemoryStoreService on live servers, the shared MockMemoryStore in Studio. " + NOTE[3:] + " every map call counts in\n"
         "-- AnalyticsService/RequestMeter (same methods, forwarded).\nfunction Deployment.GetMemoryStore(): any\n"
         "⇥if Deployment.UseMocks() then\n⇥⇥return RequestMeter.wrapMemoryStore(MockMemoryStore.shared())\n⇥end\n⇥return RequestMeter.wrapMemoryStore(MemoryStoreService)\nend\n"),
    ]),
    (S + "DataService.RobloxDataStore", "pull", [
        ("local DataStoreService = game:GetService(\"DataStoreService\")\n",
         "local DataStoreService = game:GetService(\"DataStoreService\")\n\n" + METER_REQ),
        ("function RobloxDataStore.GetAsync(self: RobloxDataStore, key: string): any\n⇥return (self._store:GetAsync(key))\nend\n",
         "function RobloxDataStore.GetAsync(self: RobloxDataStore, key: string): any\n⇥RequestMeter.count(\"DataStore.Read\") " + NOTE + "\n⇥return (self._store:GetAsync(key))\nend\n"),
        ("function RobloxDataStore.UpdateAsync(self: RobloxDataStore, key: string, transform: (any) -> any, userIds: { number }?): any\n",
         "function RobloxDataStore.UpdateAsync(self: RobloxDataStore, key: string, transform: (any) -> any, userIds: { number }?): any\n"
         "⇥RequestMeter.count(\"DataStore.Read\") " + NOTE + " one read + one write\n⇥RequestMeter.count(\"DataStore.Write\")\n"),
    ]),
]

REQUEST_METER = """--!strict
--[[
⇥RequestMeter — (audit 2026-11-13, rules + scale "Budgets") this server's DataStore and MemoryStore requests in the last
⇥minute, read against Roblox's published limits by the admin command `budgets` (a load test reads it on each server).
⇥Counting only: no yields, no service requires (DataService/RobloxDataStore and PartyService/SocialKit/Deployment
⇥require it). MemoryStore: every sorted-map / queue / hash-map call counts 1 (Roblox bills request units by size, so
⇥this is a floor; its quota is experience-wide, so one server's count is its share). DataStore: GetAsync = 1 read,
⇥UpdateAsync = 1 read + 1 write. Limits (create.roblox.com, read 2026-11-13): DataStore per server per minute,
⇥Standard Read 60 + 40 x players and Standard Write 60 + 40 x players; MemoryStore per experience per minute
⇥1000 + 120 x concurrent users.
]]

local RequestMeter = {}

local WINDOW = 60 -- seconds

type Bucket = { Second: number, Count: number }

local buckets: { [string]: { [number]: Bucket } } = {}
local totals: { [string]: number } = {}

function RequestMeter.count(kind: string, n: number?)
⇥local add = n or 1
⇥local second = os.time()
⇥local ring = buckets[kind]
⇥if ring == nil then
⇥⇥ring = {}
⇥⇥buckets[kind] = ring
⇥end
⇥local slot = second % WINDOW
⇥local bucket = ring[slot]
⇥if bucket == nil or bucket.Second ~= second then
⇥⇥bucket = { Second = second, Count = 0 }
⇥⇥ring[slot] = bucket
⇥end
⇥bucket.Count += add
⇥totals[kind] = (totals[kind] or 0) + add
end

-- Requests of `kind` in the last minute.
function RequestMeter.perMinute(kind: string): number
⇥local second = os.time()
⇥local sum = 0
⇥for _, bucket in buckets[kind] or {} do
⇥⇥if second - bucket.Second < WINDOW then
⇥⇥⇥sum += bucket.Count
⇥⇥end
⇥end
⇥return sum
end

function RequestMeter.total(kind: string): number
⇥return totals[kind] or 0
end

-- Roblox's per-minute limits for `players` in this server (MemoryStore's counts every user in the experience: a floor).
function RequestMeter.limits(players: number): { [string]: number }
⇥return {
⇥⇥["DataStore.Read"] = 60 + 40 * players,
⇥⇥["DataStore.Write"] = 60 + 40 * players,
⇥⇥MemoryStore = 1000 + 120 * players,
⇥}
end

-- The admin `budgets` lines (at most 8, each under 120 bytes).
function RequestMeter.report(players: number): { string }
⇥local limits = RequestMeter.limits(players)
⇥local lines = {}
⇥for _, kind in { "DataStore.Read", "DataStore.Write" } do
⇥⇥table.insert(
⇥⇥⇥lines,
⇥⇥⇥string.format("%s: %d/min of %d per server (%d since start)", kind, RequestMeter.perMinute(kind), limits[kind], RequestMeter.total(kind))
⇥⇥)
⇥end
⇥table.insert(
⇥⇥lines,
⇥⇥string.format("MemoryStore: %d/min here (%d since start); experience quota >= %d/min", RequestMeter.perMinute("MemoryStore"), RequestMeter.total("MemoryStore"), limits.MemoryStore)
⇥)
⇥return lines
end

local function counting(target: any, kind: string): any
⇥return setmetatable({}, {
⇥⇥__index = function(_, key: any): any
⇥⇥⇥local value = target[key]
⇥⇥⇥if type(value) == "function" then
⇥⇥⇥⇥return function(_self: any, ...: any): ...any
⇥⇥⇥⇥⇥RequestMeter.count(kind)
⇥⇥⇥⇥⇥return value(target, ...)
⇥⇥⇥⇥end
⇥⇥⇥end
⇥⇥⇥return value
⇥⇥end,
⇥})
end

local wrapped: { [any]: any } = setmetatable({}, { __mode = "k" }) :: any

-- A MemoryStoreService (or the Studio mock) whose sorted maps, queues and hash maps count every call. Same methods.
function RequestMeter.wrapMemoryStore(store: any): any
⇥local existing = wrapped[store]
⇥if existing ~= nil then
⇥⇥return existing
⇥end
⇥local wrapper = setmetatable({}, {
⇥⇥__index = function(_, key: any): any
⇥⇥⇥local value = store[key]
⇥⇥⇥if type(value) ~= "function" then
⇥⇥⇥⇥return value
⇥⇥⇥end
⇥⇥⇥if key == "GetSortedMap" or key == "GetQueue" or key == "GetHashMap" then
⇥⇥⇥⇥return function(_self: any, ...: any): any
⇥⇥⇥⇥⇥return counting(value(store, ...), "MemoryStore")
⇥⇥⇥⇥end
⇥⇥⇥end
⇥⇥⇥return function(_self: any, ...: any): ...any
⇥⇥⇥⇥return value(store, ...)
⇥⇥⇥end
⇥⇥end,
⇥})
⇥wrapped[store] = wrapper
⇥return wrapper
end

return table.freeze(RequestMeter)
"""

ROBLOX_EVENTS = """--!strict
--[[
⇥RobloxEvents — (audit 2026-11-13, rules + scale "Knowing what happens") the matchmaking-prep events sent to Roblox's
⇥AnalyticsService (custom events, Creator Dashboard): QueueTime (seconds; playlist), MatchFill (humans; playlist, bots),
⇥TeleportFailed (reason, playlist, Retry / GaveUp / Launch), Kick (category) and SaveFailed (save reason, kind). Never a
⇥name or free text: ids, playlists, categories and numbers only. Roblox ties every custom event to a Player: server-level
⇥events (MatchFill, a failed launch) ride on any player in the server. Every call is pcall'd; Studio only counts
⇥(Enabled = false). counts() is what this server logged (the admin `budgets` shows it). No service requires, so
⇥DataService, QueueService, SecurityService, AdminService and TeleportWatch require it without a cycle.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local RobloxAnalytics = game:GetService("AnalyticsService")

local RobloxEvents = {}

RobloxEvents.Enabled = not RunService:IsStudio()

local counts: { [string]: number } = {}
local searches: { [string]: boolean } = {} -- "<userId>:<enqueuedAt>": one QueueTime per search (a requeue keeps it)
local searchCount = 0

-- Roblox's custom field keys (CustomField01..03) when this engine has them; no fields otherwise.
local FIELD_KEYS: { string } = {}
do
⇥local ok, keys = pcall(function(): any
⇥⇥return (Enum :: any).AnalyticsCustomFieldKeys
⇥end)
⇥if ok and keys ~= nil then
⇥⇥for _, name in { "CustomField01", "CustomField02", "CustomField03" } do
⇥⇥⇥local found, item = pcall(function(): any
⇥⇥⇥⇥return keys[name]
⇥⇥⇥end)
⇥⇥⇥if found and item ~= nil then
⇥⇥⇥⇥table.insert(FIELD_KEYS, item.Name)
⇥⇥⇥end
⇥⇥end
⇥end
end

local function fieldsOf(a: string?, b: string?, c: string?): { [string]: string }?
⇥local values = { a, b, c }
⇥local fields: { [string]: string } = {}
⇥local any = false
⇥for index, key in FIELD_KEYS do
⇥⇥local value = values[index]
⇥⇥if value ~= nil then
⇥⇥⇥fields[key] = string.sub(value, 1, 50)
⇥⇥⇥any = true
⇥⇥end
⇥end
⇥return if any then fields else nil
end

local function isPlayer(value: any): boolean
⇥return typeof(value) == "Instance" and value:IsA("Player") and value.Parent == Players
end

-- One event: counted here always, sent to Roblox when enabled and `player` is in the server.
function RobloxEvents.log(player: any, event: string, value: number?, a: string?, b: string?, c: string?)
⇥counts[event] = (counts[event] or 0) + 1
⇥if not RobloxEvents.Enabled or not isPlayer(player) then
⇥⇥return
⇥end
⇥pcall(function()
⇥⇥RobloxAnalytics:LogCustomEvent(player, event, value or 1, fieldsOf(a, b, c))
⇥end)
end

function RobloxEvents.counts(): { [string]: number }
⇥return table.clone(counts)
end

-- Queue time per searching player on this server, once per search: `entries` are the QueueCore entries just marked
-- found (UserIds, QueueId, EnqueuedAt) and `now` is on their clock (QueueService's server time).
function RobloxEvents.queueFound(entries: { any }, now: number)
⇥for _, entry in entries do
⇥⇥for _, userId in entry.UserIds or {} do
⇥⇥⇥local key = tostring(userId) .. ":" .. tostring(entry.EnqueuedAt)
⇥⇥⇥if not searches[key] then
⇥⇥⇥⇥searches[key] = true
⇥⇥⇥⇥searchCount += 1
⇥⇥⇥⇥if searchCount > 5000 then
⇥⇥⇥⇥⇥table.clear(searches)
⇥⇥⇥⇥⇥searchCount = 0
⇥⇥⇥⇥end
⇥⇥⇥⇥local waited = math.max(0, now - (tonumber(entry.EnqueuedAt) or now))
⇥⇥⇥⇥RobloxEvents.log(Players:GetPlayerByUserId(userId), "QueueTime", math.floor(waited * 10 + 0.5) / 10, tostring(entry.QueueId))
⇥⇥⇥end
⇥⇥end
⇥end
end

-- A match started here: the humans present and the bot seats (rides on any player in the server).
function RobloxEvents.matchFill(queueId: string?, humans: number, bots: number)
⇥RobloxEvents.log(Players:GetPlayers()[1], "MatchFill", humans, tostring(queueId or "-"), tostring(bots))
end

-- A teleport try failed (`final` false: it is retried) or was given up (`final` true).
function RobloxEvents.teleportFailed(player: any, reason: string?, queueId: string?, final: boolean)
⇥RobloxEvents.log(player, "TeleportFailed", 1, tostring(reason or "Unknown"), tostring(queueId or "-"), if final then "GaveUp" else "Retry")
end

-- A match launch (reserve / record / teleport) failed on this server (rides on any player in the server).
function RobloxEvents.launchFailed(queueId: string?, reason: string?)
⇥RobloxEvents.log(Players:GetPlayers()[1], "TeleportFailed", 1, tostring(reason or "Unknown"), tostring(queueId or "-"), "Launch")
end

-- A player is kicked: the category only, never the message.
function RobloxEvents.kick(player: any, category: string)
⇥RobloxEvents.log(player, "Kick", 1, category)
end

-- A profile save failed: the save reason (Autosave / Leave / Shutdown ...) and the outcome kind.
function RobloxEvents.saveFailed(player: any, saveReason: string?, kind: string?)
⇥RobloxEvents.log(player, "SaveFailed", 1, tostring(saveReason or "-"), tostring(kind or "Failed"))
end

return table.freeze(RobloxEvents)
"""

BUDGETS = """--!strict
--[[
⇥budgets — (audit 2026-11-13, rules + scale "Budgets") read-only: this server's DataStore and MemoryStore requests in the
⇥last minute against Roblox's published limits (AnalyticsService/RequestMeter), and the analytics events it logged.
]]

local Players = game:GetService("Players")

local RequestMeter = require(script.Parent.Parent.Parent.AnalyticsService.RequestMeter)
local RobloxEvents = require(script.Parent.Parent.Parent.AnalyticsService.RobloxEvents)

return {
⇥Name = "budgets",
⇥Aliases = { "budget", "quota" },
⇥Group = "Tools",
⇥Description = "DataStore / MemoryStore requests per minute against Roblox's limits (this server)",
⇥Order = 925,
⇥Args = {},
⇥Run = function(ctx: any): any
⇥⇥local players = #Players:GetPlayers()
⇥⇥local lines = RequestMeter.report(players)
⇥⇥local events = {}
⇥⇥for name, count in RobloxEvents.counts() do
⇥⇥⇥table.insert(events, string.format("%s %d", name, count))
⇥⇥end
⇥⇥table.sort(events)
⇥⇥if #events > 0 then
⇥⇥⇥table.insert(lines, string.sub("Events: " .. table.concat(events, ", "), 1, 120))
⇥⇥end
⇥⇥return ctx.Lines(string.format("Requests in the last minute, %d player(s) here", players), lines)
⇥end,
}
"""

TELEMETRY_SPEC = """--!strict
-- Audit/Server (2026-11-13) rules + scale "Knowing what happens" and "Budgets": RobloxEvents counts the matchmaking-prep
-- events (Studio sends nothing to Roblox), one QueueTime per search; RequestMeter counts DataStore / MemoryStore requests
-- per minute (Deployment's MemoryStore and RobloxDataStore go through it); the read-only admin command `budgets`.

local ServerScriptService = game:GetService("ServerScriptService")

local Services = ServerScriptService.Server.Services
local RequestMeter = require(Services.AnalyticsService.RequestMeter)
local RobloxEvents = require(Services.AnalyticsService.RobloxEvents)
local Deployment = require(Services.PartyService.SocialKit.Deployment)
local MockMemoryStore = require(Services.PartyService.SocialKit.MockMemoryStore)
local RobloxDataStore = require(Services.DataService.RobloxDataStore)
local Registry = require(Services.AdminService.Registry)
local budgets = require(Services.AdminService.Commands.budgets) :: any
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

return function(t: TestKit.Context)
⇥t.describe("telemetry and budgets (rules + scale)", function()
⇥⇥t.it("RequestMeter counts per minute and in total; the limits follow Roblox's formulas", function()
⇥⇥⇥local before = RequestMeter.total("Spec.Kind")
⇥⇥⇥RequestMeter.count("Spec.Kind")
⇥⇥⇥RequestMeter.count("Spec.Kind", 2)
⇥⇥⇥t.expect(RequestMeter.total("Spec.Kind") - before).toBe(3)
⇥⇥⇥t.expect(RequestMeter.perMinute("Spec.Kind") >= 3).toBe(true)
⇥⇥⇥local limits = RequestMeter.limits(10)
⇥⇥⇥t.expect(limits["DataStore.Read"]).toBe(460)
⇥⇥⇥t.expect(limits["DataStore.Write"]).toBe(460)
⇥⇥⇥t.expect(limits.MemoryStore).toBe(2200)
⇥⇥⇥local lines = RequestMeter.report(10)
⇥⇥⇥t.expect(#lines <= 8).toBe(true)
⇥⇥⇥for _, line in lines do
⇥⇥⇥⇥t.expect(#line <= 120).toBe(true)
⇥⇥⇥end
⇥⇥end)

⇥⇥t.it("a wrapped MemoryStore counts every map call and still works", function()
⇥⇥⇥local store = RequestMeter.wrapMemoryStore(MockMemoryStore.new())
⇥⇥⇥local map = store:GetSortedMap("AuditTelemetrySpec")
⇥⇥⇥local before = RequestMeter.total("MemoryStore")
⇥⇥⇥map:SetAsync("k", 7, 60)
⇥⇥⇥t.expect((map:GetAsync("k"))).toBe(7)
⇥⇥⇥t.expect(RequestMeter.total("MemoryStore") - before).toBe(2)
⇥⇥end)

⇥⇥t.it("Deployment's MemoryStore is the counted one", function()
⇥⇥⇥local map = Deployment.GetMemoryStore():GetSortedMap("AuditTelemetrySpec")
⇥⇥⇥local before = RequestMeter.total("MemoryStore")
⇥⇥⇥map:GetAsync("nothing-here")
⇥⇥⇥t.expect(RequestMeter.total("MemoryStore") - before).toBe(1)
⇥⇥end)

⇥⇥t.it("RobloxDataStore counts a read per GetAsync and a read + a write per UpdateAsync", function()
⇥⇥⇥local fake = {
⇥⇥⇥⇥GetAsync = function(_self: any, _key: string): any
⇥⇥⇥⇥⇥return 1
⇥⇥⇥⇥end,
⇥⇥⇥⇥UpdateAsync = function(_self: any, _key: string, fn: (any) -> ...any): any
⇥⇥⇥⇥⇥return (fn(nil))
⇥⇥⇥⇥end,
⇥⇥⇥}
⇥⇥⇥local adapter = setmetatable({ Name = "Spec", Kind = "DataStore", _store = fake }, RobloxDataStore) :: any
⇥⇥⇥local reads, writes = RequestMeter.total("DataStore.Read"), RequestMeter.total("DataStore.Write")
⇥⇥⇥adapter:GetAsync("k")
⇥⇥⇥adapter:UpdateAsync("k", function(_current: any): any
⇥⇥⇥⇥return { V = 1 }
⇥⇥⇥end)
⇥⇥⇥t.expect(RequestMeter.total("DataStore.Read") - reads).toBe(2)
⇥⇥⇥t.expect(RequestMeter.total("DataStore.Write") - writes).toBe(1)
⇥⇥end)

⇥⇥t.it("RobloxEvents counts each event, one QueueTime per search; Studio sends nothing", function()
⇥⇥⇥t.expect(RobloxEvents.Enabled).toBe(false)
⇥⇥⇥local before = RobloxEvents.counts()
⇥⇥⇥local entry = { QueueId = "SpecQueue", EnqueuedAt = 100, UserIds = { -424242 } }
⇥⇥⇥RobloxEvents.queueFound({ entry }, 130)
⇥⇥⇥RobloxEvents.queueFound({ entry }, 160) -- a requeue keeps EnqueuedAt: not counted twice
⇥⇥⇥RobloxEvents.kick(nil, "Spec")
⇥⇥⇥RobloxEvents.saveFailed(nil, "Autosave", "Failed")
⇥⇥⇥RobloxEvents.teleportFailed(nil, "Failure", "SpecQueue", false)
⇥⇥⇥RobloxEvents.matchFill("SpecQueue", 3, 5)
⇥⇥⇥local after = RobloxEvents.counts()
⇥⇥⇥local function delta(name: string): number
⇥⇥⇥⇥return (after[name] or 0) - (before[name] or 0)
⇥⇥⇥end
⇥⇥⇥t.expect(delta("QueueTime")).toBe(1)
⇥⇥⇥t.expect(delta("Kick")).toBe(1)
⇥⇥⇥t.expect(delta("SaveFailed")).toBe(1)
⇥⇥⇥t.expect(delta("TeleportFailed")).toBe(1)
⇥⇥⇥t.expect(delta("MatchFill")).toBe(1)
⇥⇥end)

⇥⇥t.it("the admin budgets command is valid and read-only", function()
⇥⇥⇥local ok, problem = Registry.validate(budgets)
⇥⇥⇥t.expect(problem).toBeNil()
⇥⇥⇥t.expect(ok).toBe(true)
⇥⇥⇥t.expect(budgets.Group).toBe("Tools")
⇥⇥⇥t.expect(#budgets.Args).toBe(0)
⇥⇥⇥t.expect(budgets.Confirm == true).toBe(false)
⇥⇥end)
⇥end)
end
"""

NEW_MODULES = [
    (S + "AnalyticsService", "RequestMeter", REQUEST_METER),
    (S + "AnalyticsService", "RobloxEvents", ROBLOX_EVENTS),
    (S + "AdminService.Commands", "budgets", BUDGETS),
    ("ServerStorage.Tests.Audit.Server", "Telemetry.spec", TELEMETRY_SPEC),
]
