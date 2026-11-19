#!/usr/bin/env python3
"""Draft R8C (round 6, ROUND6.md "audit-server" item 2): server_match #37, every matchmaking teleport goes through
TeleportWatch, behind a switch, default OFF (today).

findings/server_match.md #37 (Launcher 166; MatchmakingService 1670; TeleportWatch 167): "Custom-lobby and reconnect
teleports bypass TeleportWatch, so a late failure is not retried; the 60 s lobby kick only starts after a reported
failure. Fix: send both through the watch; start one give-up timer per "ToLobby" send."
QueueConfig.Matchmaking.WatchAllTeleports = false keeps today's behaviour exactly. true:
- TeleportWatch:Track(request) (new): registers the players as pending like Send, without calling the adapter, so a LATE
  TeleportInitFailed is retried by HandleInitFailed like any watched send, and Forget clears it when the player leaves.
  Send and Track share one entry-building helper (register); Send's behaviour is unchanged.
- TeleportWatch option LobbyGiveUpTimer (new; nil / false = today): every "ToLobby" Send / Track starts one give-up timer
  per player: still pending LobbyGiveUp (60 s) later (no failure reported, the player still on the match server) -> given
  up like today's final ToLobby give-up (kicked with the rejoin message). MatchmakingService turns it on with the switch.
- Launcher (reserved server): ReservedOptions.Watch (new; nil = today). A custom-lobby teleport that was SENT is Tracked,
  so a late failure is retried; an immediate failure still answers "TeleportFailed" and is not retried (the custom lobby
  handles it), and Launch's answer is the same either way. MatchmakingService passes its watch with the switch on.
- MatchmakingService: with the switch on, the reconnect teleport (a player who dropped out of a running match, sent back on
  join) goes through watch:Send ("ToMatch", the same TeleportData, Deadline = OpenMatchAdmitTtl: a late arrival, as the
  late-ticket rule), else the direct adapter call as today.
For a reconnect / custom-lobby player the watch's callbacks are harmless: OnRetry's QueueService:SetJoining and
giveUpTeleport's ClearFound act only on a found record (none: no search), there is no QueueId so no requeue, and the give
up forgets the reconnect record (no bounce on the next join) after an analytics line.
Switch on only after the live two-player test. Spec Audit/Server/TeleportWatchAll on fakes (the TeleportWatch spec's
world, the Teleport spec's reserved Launcher with the mock adapter and MockMemoryStore).
Bases: after/ (QueueConfig 2503762813, TeleportWatch 3324853829, Launcher 57581931, MatchmakingService 3842270745).

Check: cd audit-server && python3 tools/check_draft.py tools/draft_r8c_teleports.py
"""

NAME = "R8C"
S = "ServerScriptService.Server.Services."
MM = S + "MatchmakingService"
NOTE = "(audit 2026-11-14, round 6: server_match#37)"

JOBS = [
    ("ReplicatedStorage.Shared.Config.QueueConfig", "after", [
        ("⇥⇥ReserveFlow = \"AccessCode\" :: \"AccessCode\" | \"ReservedServerId\",\n",
         "⇥⇥ReserveFlow = \"AccessCode\" :: \"AccessCode\" | \"ReservedServerId\",\n"
         f"⇥⇥-- {NOTE} true: the custom-lobby teleport and the reconnect teleport also go\n"
         "⇥⇥-- through TeleportWatch (a late TeleportInitFailed is retried; a reconnect while the match can still take a late\n"
         "⇥⇥-- arrival), and a match server's \"ToLobby\" send gives up (the rejoin kick) LobbyGiveUp (60 s) after it even when no\n"
         "⇥⇥-- failure was reported. false = today: those two teleports are sent directly, and the lobby kick starts only after a\n"
         "⇥⇥-- reported failure. Switch on only after the live two-player test.\n"
         "⇥⇥WatchAllTeleports = false,\n"),
    ]),
    (MM + ".TeleportWatch", "after", [
        ("⇥  * Forget(player): the player left this server (the teleport worked, or a disconnect): nothing more to do.\n",
         "⇥  * Forget(player): the player left this server (the teleport worked, or a disconnect): nothing more to do.\n"
         f"⇥  * {NOTE} Track(request): registers a teleport sent elsewhere (the custom-lobby\n"
         "⇥    launch) as pending like Send, without sending it: a late TeleportInitFailed is then retried as for any watched\n"
         "⇥    send. Option LobbyGiveUpTimer (nil = off, today): every \"ToLobby\" Send / Track starts one give-up timer per\n"
         "⇥    player; still pending LobbyGiveUp later (no failure reported, the player still here) = given up (the kick).\n"),
        ("⇥Kick: ((player: Player, message: string) -> ())?, -- default player:Kick(message)\n",
         "⇥Kick: ((player: Player, message: string) -> ())?, -- default player:Kick(message)\n"
         f"⇥LobbyGiveUpTimer: boolean?, -- {NOTE} \"ToLobby\": the kick also when nothing failed\n"),
        ("⇥Send: (self: TeleportWatch, request: Request) -> boolean,\n",
         "⇥Send: (self: TeleportWatch, request: Request) -> boolean,\n"
         f"⇥Track: (self: TeleportWatch, request: Request) -> (), -- {NOTE}\n"),
        ("⇥function watch.Send(_self: TeleportWatch, request: Request): boolean\n"
         "⇥⇥local now = options.Now()\n"
         "⇥⇥local group: { Player } = {}\n"
         "⇥⇥local first: Pending? = nil\n"
         "⇥⇥for _, player in request.Players do\n",
         f"⇥-- {NOTE} Every player of `request` as pending (Since = now, the first try counted),\n"
         "⇥-- in request order; the group and its first entry (nil without players). Send and Track share it.\n"
         "⇥local function register(request: Request): ({ Player }, Pending?)\n"
         "⇥⇥local now = options.Now()\n"
         "⇥⇥local group: { Player } = {}\n"
         "⇥⇥local first: Pending? = nil\n"
         "⇥⇥for _, player in request.Players do\n"),
        ("⇥⇥⇥pending[player.UserId] = entry\n"
         "⇥⇥⇥table.insert(group, player)\n"
         "⇥⇥⇥first = first or entry\n"
         "⇥⇥end\n"
         "⇥⇥if first == nil then\n"
         "⇥⇥⇥return true\n"
         "⇥⇥end\n",
         "⇥⇥⇥pending[player.UserId] = entry\n"
         "⇥⇥⇥table.insert(group, player)\n"
         "⇥⇥⇥first = first or entry\n"
         "⇥⇥end\n"
         "⇥⇥return group, first\n"
         "⇥end\n"
         "\n"
         f"⇥-- {NOTE} LobbyGiveUpTimer: a \"ToLobby\" entry still pending LobbyGiveUp s after its\n"
         "⇥-- send (no failure reported, the player still on this server) is given up like a failed one: the rejoin kick.\n"
         "⇥local function startLobbyTimers(request: Request, group: { Player })\n"
         "⇥⇥if options.LobbyGiveUpTimer ~= true or request.Kind ~= \"ToLobby\" then\n"
         "⇥⇥⇥return\n"
         "⇥⇥end\n"
         "⇥⇥for _, player in group do\n"
         "⇥⇥⇥local entry = pending[player.UserId]\n"
         "⇥⇥⇥if entry ~= nil then\n"
         "⇥⇥⇥⇥delay(lobbyGiveUp, function()\n"
         "⇥⇥⇥⇥⇥if pending[player.UserId] == entry then\n"
         "⇥⇥⇥⇥⇥⇥giveUp(player, entry, \"Timeout\")\n"
         "⇥⇥⇥⇥⇥end\n"
         "⇥⇥⇥⇥end)\n"
         "⇥⇥⇥end\n"
         "⇥⇥end\n"
         "⇥end\n"
         "\n"
         "⇥function watch.Send(_self: TeleportWatch, request: Request): boolean\n"
         f"⇥⇥local group, first = register(request) -- {NOTE} shared with Track\n"
         "⇥⇥if first == nil then\n"
         "⇥⇥⇥return true\n"
         "⇥⇥end\n"),
        ("⇥⇥⇥error(\"TeleportWatch.Send: a ToMatch request needs the access code\", 2)\n"
         "⇥⇥end\n"
         "⇥⇥local sent, err = call(group, first)\n",
         "⇥⇥⇥error(\"TeleportWatch.Send: a ToMatch request needs the access code\", 2)\n"
         "⇥⇥end\n"
         f"⇥⇥startLobbyTimers(request, group) -- {NOTE} LobbyGiveUpTimer only\n"
         "⇥⇥local sent, err = call(group, first)\n"),
        ("⇥function watch.HandleInitFailed(_self: TeleportWatch, player: Player, result: any, message: string?)\n",
         f"⇥-- {NOTE} A teleport sent elsewhere (the custom-lobby launch), registered as pending\n"
         "⇥-- without sending it: a late TeleportInitFailed is retried like any watched send; Forget clears it.\n"
         "⇥function watch.Track(_self: TeleportWatch, request: Request)\n"
         "⇥⇥local group, first = register(request)\n"
         "⇥⇥if first == nil then\n"
         "⇥⇥⇥return\n"
         "⇥⇥end\n"
         "⇥⇥if request.Kind == \"ToMatch\" and type(request.AccessCode) ~= \"string\" then\n"
         "⇥⇥⇥error(\"TeleportWatch.Track: a ToMatch request needs the access code\", 2)\n"
         "⇥⇥end\n"
         "⇥⇥startLobbyTimers(request, group)\n"
         "⇥end\n"
         "\n"
         "⇥function watch.HandleInitFailed(_self: TeleportWatch, player: Player, result: any, message: string?)\n"),
    ]),
    (MM + ".Launcher", "after", [
        ("⇥id (the record's key); the record and the result also name it ReservedServerId (nil in the \"AccessCode\" flow).\n",
         "⇥id (the record's key); the record and the result also name it ReservedServerId (nil in the \"AccessCode\" flow).\n"
         f"⇥{NOTE} ReservedOptions.Watch (a TeleportWatch; nil = today): a custom-lobby teleport\n"
         "⇥that was sent is tracked there (a late TeleportInitFailed is retried); Launch's answer is the same either way.\n"),
        ("⇥RecordRetryDelay: number?, -- (audit 2026-11-13, Lows: server_match#36) seconds between record writes (default 0.5; 0 in specs)\n"
         "⇥Log: Log.Logger?,\n"
         "}\n",
         "⇥RecordRetryDelay: number?, -- (audit 2026-11-13, Lows: server_match#36) seconds between record writes (default 0.5; 0 in specs)\n"
         "⇥Log: Log.Logger?,\n"
         f"⇥Watch: any?, -- {NOTE} a TeleportWatch that tracks the custom-lobby teleport (nil = today)\n"
         "}\n"),
        ("⇥⇥⇥local teleported = options.Teleport:TeleportToReserved(present, placeId, accessCode :: string, {\n"
         "⇥⇥⇥⇥MatchId = request.MatchId,\n"
         "⇥⇥⇥})\n"
         "⇥⇥⇥if not teleported then\n"
         "⇥⇥⇥⇥return false, nil, \"TeleportFailed\"\n"
         "⇥⇥⇥end\n",
         "⇥⇥⇥local data = { MatchId = request.MatchId }\n"
         "⇥⇥⇥local teleported = options.Teleport:TeleportToReserved(present, placeId, accessCode :: string, data)\n"
         "⇥⇥⇥if not teleported then\n"
         "⇥⇥⇥⇥return false, nil, \"TeleportFailed\"\n"
         "⇥⇥⇥end\n"
         f"⇥⇥⇥-- {NOTE} options.Watch (QueueConfig.Matchmaking.WatchAllTeleports): the sent\n"
         "⇥⇥⇥-- teleport is tracked, so a late TeleportInitFailed is retried; an immediate failure (above) is not (the custom\n"
         "⇥⇥⇥-- lobby handles it), and the answer is the same either way\n"
         "⇥⇥⇥local watch = options.Watch\n"
         "⇥⇥⇥if watch ~= nil then\n"
         "⇥⇥⇥⇥local tracked, problem = pcall(watch.Track, watch, {\n"
         "⇥⇥⇥⇥⇥Kind = \"ToMatch\",\n"
         "⇥⇥⇥⇥⇥Players = present,\n"
         "⇥⇥⇥⇥⇥PlaceId = placeId,\n"
         "⇥⇥⇥⇥⇥AccessCode = accessCode,\n"
         "⇥⇥⇥⇥⇥Data = data,\n"
         "⇥⇥⇥⇥})\n"
         "⇥⇥⇥⇥if not tracked then\n"
         "⇥⇥⇥⇥⇥log:Warn(\"custom match %s: its teleport is not watched: %s\", request.MatchId, tostring(problem))\n"
         "⇥⇥⇥⇥end\n"
         "⇥⇥⇥end\n"),
    ]),
    (MM, "after", [
        ("⇥TeleportWatch (retries; a failed teleport searches again with the original start). Solo playlists launch alone\n",
         "⇥TeleportWatch (retries; a failed teleport searches again with the original start). Solo playlists launch alone\n"
         f"⇥{NOTE} QueueConfig.Matchmaking.WatchAllTeleports (false = today): the custom-lobby\n"
         "⇥teleport (tracked by the Launcher) and the reconnect teleport go through the watch too, and its \"ToLobby\" sends\n"
         "⇥get the give-up timer (LobbyGiveUpTimer).\n"),
        ("⇥⇥⇥MatchPlaceId = Deployment.GetMatchPlaceId(), -- (matchmaking 2026-10-20) Places \"Same\": this place\n"
         "⇥⇥⇥RecordTtl = QueueConfig.Matchmaking.MatchRecordTtl,\n"
         "⇥⇥⇥Now = serverNow,\n"
         "⇥⇥⇥Log = log,\n"
         "⇥⇥})\n",
         "⇥⇥⇥MatchPlaceId = Deployment.GetMatchPlaceId(), -- (matchmaking 2026-10-20) Places \"Same\": this place\n"
         "⇥⇥⇥RecordTtl = QueueConfig.Matchmaking.MatchRecordTtl,\n"
         "⇥⇥⇥Now = serverNow,\n"
         "⇥⇥⇥Log = log,\n"
         f"⇥⇥⇥-- {NOTE} the custom-lobby teleport is tracked by the watch (built before this in Init)\n"
         "⇥⇥⇥Watch = if QueueConfig.Matchmaking.WatchAllTeleports == true then watch else nil,\n"
         "⇥⇥})\n"),
        ("⇥⇥⇥OnGiveUp = giveUpTeleport,\n"
         "⇥⇥⇥Log = log,\n"
         "⇥⇥})\n",
         "⇥⇥⇥OnGiveUp = giveUpTeleport,\n"
         f"⇥⇥⇥LobbyGiveUpTimer = QueueConfig.Matchmaking.WatchAllTeleports == true, -- {NOTE}\n"
         "⇥⇥⇥Log = log,\n"
         "⇥⇥})\n"),
        ("⇥⇥⇥if info and player.Parent ~= nil then\n"
         "⇥⇥⇥⇥adapter:TeleportToReserved({ player }, info.PlaceId, info.AccessCode, {\n"
         "⇥⇥⇥⇥⇥Kind = \"Match\", -- (matchmaking 2026-10-20) TeleportData: the match runs already\n"
         "⇥⇥⇥⇥⇥MatchId = info.MatchId,\n"
         "⇥⇥⇥⇥⇥Reconnect = true,\n"
         "⇥⇥⇥⇥⇥Late = true,\n"
         "⇥⇥⇥⇥⇥SentAt = serverNow(),\n"
         "⇥⇥⇥⇥})\n"
         "⇥⇥⇥end\n",
         "⇥⇥⇥if info and player.Parent ~= nil then\n"
         "⇥⇥⇥⇥local data = {\n"
         "⇥⇥⇥⇥⇥Kind = \"Match\", -- (matchmaking 2026-10-20) TeleportData: the match runs already\n"
         "⇥⇥⇥⇥⇥MatchId = info.MatchId,\n"
         "⇥⇥⇥⇥⇥Reconnect = true,\n"
         "⇥⇥⇥⇥⇥Late = true,\n"
         "⇥⇥⇥⇥⇥SentAt = serverNow(),\n"
         "⇥⇥⇥⇥}\n"
         f"⇥⇥⇥⇥-- {NOTE} QueueConfig.Matchmaking.WatchAllTeleports: through the watch (a late\n"
         "⇥⇥⇥⇥-- TeleportInitFailed is retried while the match can still take a late arrival); off = the direct call, as before\n"
         "⇥⇥⇥⇥local current = watch\n"
         "⇥⇥⇥⇥if QueueConfig.Matchmaking.WatchAllTeleports == true and current ~= nil and type(info.AccessCode) == \"string\" then\n"
         "⇥⇥⇥⇥⇥current:Send({\n"
         "⇥⇥⇥⇥⇥⇥Kind = \"ToMatch\",\n"
         "⇥⇥⇥⇥⇥⇥Players = { player },\n"
         "⇥⇥⇥⇥⇥⇥PlaceId = info.PlaceId,\n"
         "⇥⇥⇥⇥⇥⇥AccessCode = info.AccessCode,\n"
         "⇥⇥⇥⇥⇥⇥Data = data,\n"
         "⇥⇥⇥⇥⇥⇥Deadline = QueueConfig.Matchmaking.OpenMatchAdmitTtl,\n"
         "⇥⇥⇥⇥⇥})\n"
         "⇥⇥⇥⇥else\n"
         "⇥⇥⇥⇥⇥adapter:TeleportToReserved({ player }, info.PlaceId, info.AccessCode, data)\n"
         "⇥⇥⇥⇥end\n"
         "⇥⇥⇥end\n"),
    ]),
]

SPEC = '''--!strict
-- Audit/Server (2026-11-14, round 6: server_match#37): every matchmaking teleport through TeleportWatch, a switch whose
-- default keeps today's behaviour (QueueConfig.Matchmaking.WatchAllTeleports = false). The parts it turns on, each on
-- fakes: TeleportWatch:Track (a teleport sent elsewhere, registered without a send, a late failure retried), the
-- reserved Launcher's Watch (a sent custom-lobby teleport tracked, Launch's answer unchanged) and LobbyGiveUpTimer (a
-- "ToLobby" send still pending LobbyGiveUp later is given up even when no failure was reported; Forget cancels it).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local Services = ServerScriptService.Server.Services
local Launcher = require(Services.MatchmakingService.Launcher)
local TeleportAdapter = require(Services.MatchmakingService.TeleportAdapter)
local TeleportWatch = require(Services.MatchmakingService.TeleportWatch)
local MockMemoryStore = require(Services.PartyService.SocialKit.MockMemoryStore)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local SocialFakes = require(script.Parent.Parent.Parent.Social.Fakes.SocialFakes)

type World = {
⇥Clock: SocialFakes.Clock,
⇥Players: SocialFakes.PlayerDirectory,
⇥Calls: { { Kind: string, UserIds: { number }, PlaceId: number, AccessCode: string?, Data: any } },
⇥Timers: { { At: number, Fn: () -> () } },
⇥Kicks: { number },
⇥Watch: TeleportWatch.TeleportWatch,
}

-- The TeleportWatch spec's world: a recording adapter, a fake clock, timers run by `advance`.
local function world(options: { [string]: any }?): World
⇥local w: any = { Clock = SocialFakes.clock(), Players = SocialFakes.players(), Calls = {}, Timers = {}, Kicks = {} }
⇥local function ids(players: { Player }): { number }
⇥⇥local list = {}
⇥⇥for _, player in players do
⇥⇥⇥table.insert(list, player.UserId)
⇥⇥end
⇥⇥return list
⇥end
⇥local base: any = {
⇥⇥Teleport = {
⇥⇥⇥TeleportToReserved = function(_self: any, players: { Player }, placeId: number, accessCode: string, data: any)
⇥⇥⇥⇥table.insert(w.Calls, { Kind = "Reserved", UserIds = ids(players), PlaceId = placeId, AccessCode = accessCode, Data = data })
⇥⇥⇥⇥return true, nil
⇥⇥⇥end,
⇥⇥⇥TeleportToPlace = function(_self: any, players: { Player }, placeId: number, data: any)
⇥⇥⇥⇥table.insert(w.Calls, { Kind = "Place", UserIds = ids(players), PlaceId = placeId, Data = data })
⇥⇥⇥⇥return true, nil
⇥⇥⇥end,
⇥⇥},
⇥⇥Now = w.Clock.Now,
⇥⇥Retries = 3,
⇥⇥RosterWait = 20,
⇥⇥Delay = function(seconds: number, fn: () -> ())
⇥⇥⇥table.insert(w.Timers, { At = w.Clock.Now() + seconds, Fn = fn })
⇥⇥end,
⇥⇥Spawn = function(fn: () -> ())
⇥⇥⇥fn()
⇥⇥end,
⇥⇥Kick = function(player: Player, _message: string)
⇥⇥⇥table.insert(w.Kicks, player.UserId)
⇥⇥end,
⇥⇥Log = SocialFakes.silentLog(),
⇥}
⇥for key, value in options or {} do
⇥⇥base[key] = value
⇥end
⇥w.Watch = TeleportWatch.new(base)
⇥return w
end

-- Advances the fake clock by `seconds`, running the timers that come due (in order).
local function advance(w: World, seconds: number)
⇥local target = w.Clock.Now() + seconds
⇥while true do
⇥⇥table.sort(w.Timers, function(a, b)
⇥⇥⇥return a.At < b.At
⇥⇥end)
⇥⇥local nextTimer = w.Timers[1]
⇥⇥if nextTimer == nil or nextTimer.At > target then
⇥⇥⇥break
⇥⇥end
⇥⇥table.remove(w.Timers, 1)
⇥⇥w.Clock.Advance(nextTimer.At - w.Clock.Now())
⇥⇥nextTimer.Fn()
⇥end
⇥w.Clock.Advance(target - w.Clock.Now())
end

-- A reserved-server Launcher on the mock adapter and a mock MemoryStore, with `watch` (nil = today).
local function reserved(w: World, adapter: any, watch: any): Launcher.Launcher
⇥return Launcher.reservedServer({
⇥⇥Teleport = adapter,
⇥⇥Store = MockMemoryStore.new(w.Clock.Now),
⇥⇥MatchPlaceId = 777,
⇥⇥RecordTtl = 600,
⇥⇥Now = w.Clock.Now,
⇥⇥RecordRetryDelay = 0,
⇥⇥Log = SocialFakes.silentLog(),
⇥⇥Watch = watch,
⇥})
end

local function customRequest(players: { Player }): any
⇥local userIds: { number } = {}
⇥for _, player in players do
⇥⇥table.insert(userIds, player.UserId)
⇥end
⇥return {
⇥⇥Kind = "Custom",
⇥⇥MatchId = "C1",
⇥⇥Settings = { ModeId = "TurfWar", MapId = "SpecArena", BotFill = true, Ranked = false, TeamAssignments = { [1] = 1, [2] = 2 } },
⇥⇥UserIds = userIds,
⇥⇥Players = players,
⇥}
end

return function(t: TestKit.Context)
⇥t.describe("every matchmaking teleport through TeleportWatch (server_match#37)", function()
⇥⇥t.it("is off today", function()
⇥⇥⇥t.expect(QueueConfig.Matchmaking.WatchAllTeleports).toBe(false)
⇥⇥end)

⇥⇥t.it("Track registers a teleport sent elsewhere without sending it; a late Failure is retried alone", function()
⇥⇥⇥local w = world()
⇥⇥⇥local a, b = w.Players.Add(1), w.Players.Add(2)
⇥⇥⇥w.Watch:Track({ Kind = "ToMatch", Players = { a, b }, PlaceId = 777, AccessCode = "code-1", Data = { MatchId = "C1" } })
⇥⇥⇥t.expect(#w.Calls).toBe(0)
⇥⇥⇥t.expect(w.Watch:Count()).toBe(2)
⇥⇥⇥t.expect(w.Watch:GetPending(1).Attempts).toBe(1)
⇥⇥⇥w.Watch:HandleInitFailed(a, Enum.TeleportResult.Failure, "late")
⇥⇥⇥advance(w, 1.1)
⇥⇥⇥t.expect(#w.Calls).toBe(1)
⇥⇥⇥t.expect(w.Calls[1].UserIds).toEqual({ 1 })
⇥⇥⇥t.expect(w.Calls[1].AccessCode).toBe("code-1")
⇥⇥⇥t.expect(w.Calls[1].Data.MatchId).toBe("C1")
⇥⇥⇥w.Watch:Forget(b) -- teleported: gone from this server
⇥⇥⇥t.expect(w.Watch:GetPending(2)).toBeNil()
⇥⇥end)

⇥⇥t.it("the Launcher's Watch tracks a sent custom-lobby teleport; Launch answers as before", function()
⇥⇥⇥local w = world()
⇥⇥⇥local a, b = w.Players.Add(1), w.Players.Add(2)
⇥⇥⇥local plain = TeleportAdapter.mock()
⇥⇥⇥local okPlain, resultPlain, reasonPlain = reserved(w, plain, nil):Launch(customRequest({ a, b }))
⇥⇥⇥local watched = TeleportAdapter.mock()
⇥⇥⇥local ok, result, reason = reserved(w, watched, w.Watch):Launch(customRequest({ a, b }))
⇥⇥⇥t.expect(ok).toBe(okPlain)
⇥⇥⇥t.expect(reason).toBe(reasonPlain)
⇥⇥⇥t.expect(ok).toBe(true)
⇥⇥⇥t.expect((result :: any).Teleporting).toBe((resultPlain :: any).Teleporting)
⇥⇥⇥t.expect(#watched.Teleports).toBe(1) -- the launch sent it itself, once
⇥⇥⇥t.expect(watched.Teleports[1].Data).toEqual({ MatchId = "C1" })
⇥⇥⇥t.expect(w.Watch:Count()).toBe(2)
⇥⇥⇥local entry = w.Watch:GetPending(1) :: any
⇥⇥⇥t.expect(entry.Kind).toBe("ToMatch")
⇥⇥⇥t.expect(entry.AccessCode).toBe((result :: any).AccessCode)
⇥⇥⇥-- a late failure is retried through the watch
⇥⇥⇥w.Watch:HandleInitFailed(a, Enum.TeleportResult.Failure, "late")
⇥⇥⇥advance(w, 1.1)
⇥⇥⇥t.expect(#w.Calls).toBe(1)
⇥⇥⇥t.expect(w.Calls[1].AccessCode).toBe((result :: any).AccessCode)
⇥⇥end)

⇥⇥t.it("an immediate custom-lobby teleport failure is not tracked (the lobby handles it)", function()
⇥⇥⇥local w = world()
⇥⇥⇥local a = w.Players.Add(1)
⇥⇥⇥local offline = TeleportAdapter.mock()
⇥⇥⇥offline.FailTeleport = "offline"
⇥⇥⇥local ok, _, reason = reserved(w, offline, w.Watch):Launch(customRequest({ a }))
⇥⇥⇥t.expect(ok).toBe(false)
⇥⇥⇥t.expect(reason).toBe("TeleportFailed")
⇥⇥⇥t.expect(w.Watch:Count()).toBe(0)
⇥⇥end)

⇥⇥t.it("LobbyGiveUpTimer: a ToLobby send still pending LobbyGiveUp later is given up (kicked); Forget cancels it", function()
⇥⇥⇥local w = world({ LobbyGiveUpTimer = true })
⇥⇥⇥local a, b = w.Players.Add(1), w.Players.Add(2)
⇥⇥⇥w.Watch:Send({ Kind = "ToLobby", Players = { a, b }, PlaceId = 555, Data = { Kind = "Return", Reason = "MatchEnded" } })
⇥⇥⇥t.expect(#w.Calls).toBe(1)
⇥⇥⇥advance(w, 59)
⇥⇥⇥t.expect(w.Kicks).toEqual({})
⇥⇥⇥w.Watch:Forget(b) -- b left (teleported)
⇥⇥⇥advance(w, 1.1)
⇥⇥⇥t.expect(w.Kicks).toEqual({ 1 })
⇥⇥⇥t.expect(w.Watch:GetPending(1)).toBeNil()
⇥⇥end)

⇥⇥t.it("off (today): no timer, so a ToLobby send nothing reported on stays pending", function()
⇥⇥⇥local w = world()
⇥⇥⇥local a = w.Players.Add(1)
⇥⇥⇥w.Watch:Send({ Kind = "ToLobby", Players = { a }, PlaceId = 555, Data = { Kind = "Return", Reason = "MatchEnded" } })
⇥⇥⇥advance(w, 120)
⇥⇥⇥t.expect(w.Kicks).toEqual({})
⇥⇥⇥t.expect(w.Watch:GetPending(1)).never.toBeNil()
⇥⇥⇥t.expect(#w.Timers).toBe(0)
⇥⇥end)
⇥end)
end
'''

NEW_MODULES = [
    ("ServerStorage.Tests.Audit.Server", "TeleportWatchAll.spec", SPEC),
]
