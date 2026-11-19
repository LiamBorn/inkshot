local H = loadstring(game.ServerStorage.DevTools.AuditServerEditLib.Value)()
local out = {}
local jobs = {
{ "ReplicatedStorage.Shared.Config.QueueConfig", 721448806, 2503762813, {
	{ [==[⇥⇥ReserveFlow = "AccessCode" :: "AccessCode" | "ReservedServerId",
⇥⇥-- (audit 2026-11-14, round 6: server_match#37) true: the custom-lobby teleport and the reconnect teleport also go
⇥⇥-- through TeleportWatch (a late TeleportInitFailed is retried; a reconnect while the match can still take a late
⇥⇥-- arrival), and a match server's "ToLobby" send gives up (the rejoin kick) LobbyGiveUp (60 s) after it even when no
⇥⇥-- failure was reported. false = today: those two teleports are sent directly, and the lobby kick starts only after a
⇥⇥-- reported failure. Switch on only after the live two-player test.
⇥⇥WatchAllTeleports = false,
]==], [==[⇥⇥ReserveFlow = "AccessCode" :: "AccessCode" | "ReservedServerId",
]==] },
} },
{ "ServerScriptService.Server.Services.MatchmakingService.TeleportWatch", 1897053706, 3324853829, {
	{ [==[⇥-- (audit 2026-11-14, round 6: server_match#37) A teleport sent elsewhere (the custom-lobby launch), registered as pending
⇥-- without sending it: a late TeleportInitFailed is retried like any watched send; Forget clears it.
⇥function watch.Track(_self: TeleportWatch, request: Request)
⇥⇥local group, first = register(request)
⇥⇥if first == nil then
⇥⇥⇥return
⇥⇥end
⇥⇥if request.Kind == "ToMatch" and type(request.AccessCode) ~= "string" then
⇥⇥⇥error("TeleportWatch.Track: a ToMatch request needs the access code", 2)
⇥⇥end
⇥⇥startLobbyTimers(request, group)
⇥end

⇥function watch.HandleInitFailed(_self: TeleportWatch, player: Player, result: any, message: string?)
]==], [==[⇥function watch.HandleInitFailed(_self: TeleportWatch, player: Player, result: any, message: string?)
]==] },
	{ [==[⇥⇥⇥error("TeleportWatch.Send: a ToMatch request needs the access code", 2)
⇥⇥end
⇥⇥startLobbyTimers(request, group) -- (audit 2026-11-14, round 6: server_match#37) LobbyGiveUpTimer only
⇥⇥local sent, err = call(group, first)
]==], [==[⇥⇥⇥error("TeleportWatch.Send: a ToMatch request needs the access code", 2)
⇥⇥end
⇥⇥local sent, err = call(group, first)
]==] },
	{ [==[⇥⇥⇥pending[player.UserId] = entry
⇥⇥⇥table.insert(group, player)
⇥⇥⇥first = first or entry
⇥⇥end
⇥⇥return group, first
⇥end

⇥-- (audit 2026-11-14, round 6: server_match#37) LobbyGiveUpTimer: a "ToLobby" entry still pending LobbyGiveUp s after its
⇥-- send (no failure reported, the player still on this server) is given up like a failed one: the rejoin kick.
⇥local function startLobbyTimers(request: Request, group: { Player })
⇥⇥if options.LobbyGiveUpTimer ~= true or request.Kind ~= "ToLobby" then
⇥⇥⇥return
⇥⇥end
⇥⇥for _, player in group do
⇥⇥⇥local entry = pending[player.UserId]
⇥⇥⇥if entry ~= nil then
⇥⇥⇥⇥delay(lobbyGiveUp, function()
⇥⇥⇥⇥⇥if pending[player.UserId] == entry then
⇥⇥⇥⇥⇥⇥giveUp(player, entry, "Timeout")
⇥⇥⇥⇥⇥end
⇥⇥⇥⇥end)
⇥⇥⇥end
⇥⇥end
⇥end

⇥function watch.Send(_self: TeleportWatch, request: Request): boolean
⇥⇥local group, first = register(request) -- (audit 2026-11-14, round 6: server_match#37) shared with Track
⇥⇥if first == nil then
⇥⇥⇥return true
⇥⇥end
]==], [==[⇥⇥⇥pending[player.UserId] = entry
⇥⇥⇥table.insert(group, player)
⇥⇥⇥first = first or entry
⇥⇥end
⇥⇥if first == nil then
⇥⇥⇥return true
⇥⇥end
]==] },
	{ [==[⇥-- (audit 2026-11-14, round 6: server_match#37) Every player of `request` as pending (Since = now, the first try counted),
⇥-- in request order; the group and its first entry (nil without players). Send and Track share it.
⇥local function register(request: Request): ({ Player }, Pending?)
⇥⇥local now = options.Now()
⇥⇥local group: { Player } = {}
⇥⇥local first: Pending? = nil
⇥⇥for _, player in request.Players do
]==], [==[⇥function watch.Send(_self: TeleportWatch, request: Request): boolean
⇥⇥local now = options.Now()
⇥⇥local group: { Player } = {}
⇥⇥local first: Pending? = nil
⇥⇥for _, player in request.Players do
]==] },
	{ [==[⇥Send: (self: TeleportWatch, request: Request) -> boolean,
⇥Track: (self: TeleportWatch, request: Request) -> (), -- (audit 2026-11-14, round 6: server_match#37)
]==], [==[⇥Send: (self: TeleportWatch, request: Request) -> boolean,
]==] },
	{ [==[⇥Kick: ((player: Player, message: string) -> ())?, -- default player:Kick(message)
⇥LobbyGiveUpTimer: boolean?, -- (audit 2026-11-14, round 6: server_match#37) "ToLobby": the kick also when nothing failed
]==], [==[⇥Kick: ((player: Player, message: string) -> ())?, -- default player:Kick(message)
]==] },
	{ [==[⇥  * Forget(player): the player left this server (the teleport worked, or a disconnect): nothing more to do.
⇥  * (audit 2026-11-14, round 6: server_match#37) Track(request): registers a teleport sent elsewhere (the custom-lobby
⇥    launch) as pending like Send, without sending it: a late TeleportInitFailed is then retried as for any watched
⇥    send. Option LobbyGiveUpTimer (nil = off, today): every "ToLobby" Send / Track starts one give-up timer per
⇥    player; still pending LobbyGiveUp later (no failure reported, the player still here) = given up (the kick).
]==], [==[⇥  * Forget(player): the player left this server (the teleport worked, or a disconnect): nothing more to do.
]==] },
} },
{ "ServerScriptService.Server.Services.MatchmakingService.Launcher", 3664150446, 57581931, {
	{ [==[⇥⇥⇥local data = { MatchId = request.MatchId }
⇥⇥⇥local teleported = options.Teleport:TeleportToReserved(present, placeId, accessCode :: string, data)
⇥⇥⇥if not teleported then
⇥⇥⇥⇥return false, nil, "TeleportFailed"
⇥⇥⇥end
⇥⇥⇥-- (audit 2026-11-14, round 6: server_match#37) options.Watch (QueueConfig.Matchmaking.WatchAllTeleports): the sent
⇥⇥⇥-- teleport is tracked, so a late TeleportInitFailed is retried; an immediate failure (above) is not (the custom
⇥⇥⇥-- lobby handles it), and the answer is the same either way
⇥⇥⇥local watch = options.Watch
⇥⇥⇥if watch ~= nil then
⇥⇥⇥⇥local tracked, problem = pcall(watch.Track, watch, {
⇥⇥⇥⇥⇥Kind = "ToMatch",
⇥⇥⇥⇥⇥Players = present,
⇥⇥⇥⇥⇥PlaceId = placeId,
⇥⇥⇥⇥⇥AccessCode = accessCode,
⇥⇥⇥⇥⇥Data = data,
⇥⇥⇥⇥})
⇥⇥⇥⇥if not tracked then
⇥⇥⇥⇥⇥log:Warn("custom match %s: its teleport is not watched: %s", request.MatchId, tostring(problem))
⇥⇥⇥⇥end
⇥⇥⇥end
]==], [==[⇥⇥⇥local teleported = options.Teleport:TeleportToReserved(present, placeId, accessCode :: string, {
⇥⇥⇥⇥MatchId = request.MatchId,
⇥⇥⇥})
⇥⇥⇥if not teleported then
⇥⇥⇥⇥return false, nil, "TeleportFailed"
⇥⇥⇥end
]==] },
	{ [==[⇥RecordRetryDelay: number?, -- (audit 2026-11-13, Lows: server_match#36) seconds between record writes (default 0.5; 0 in specs)
⇥Log: Log.Logger?,
⇥Watch: any?, -- (audit 2026-11-14, round 6: server_match#37) a TeleportWatch that tracks the custom-lobby teleport (nil = today)
}
]==], [==[⇥RecordRetryDelay: number?, -- (audit 2026-11-13, Lows: server_match#36) seconds between record writes (default 0.5; 0 in specs)
⇥Log: Log.Logger?,
}
]==] },
	{ [==[⇥id (the record's key); the record and the result also name it ReservedServerId (nil in the "AccessCode" flow).
⇥(audit 2026-11-14, round 6: server_match#37) ReservedOptions.Watch (a TeleportWatch; nil = today): a custom-lobby teleport
⇥that was sent is tracked there (a late TeleportInitFailed is retried); Launch's answer is the same either way.
]==], [==[⇥id (the record's key); the record and the result also name it ReservedServerId (nil in the "AccessCode" flow).
]==] },
} },
{ "ServerScriptService.Server.Services.MatchmakingService", 674761718, 3842270745, {
	{ [==[⇥⇥⇥if info and player.Parent ~= nil then
⇥⇥⇥⇥local data = {
⇥⇥⇥⇥⇥Kind = "Match", -- (matchmaking 2026-10-20) TeleportData: the match runs already
⇥⇥⇥⇥⇥MatchId = info.MatchId,
⇥⇥⇥⇥⇥Reconnect = true,
⇥⇥⇥⇥⇥Late = true,
⇥⇥⇥⇥⇥SentAt = serverNow(),
⇥⇥⇥⇥}
⇥⇥⇥⇥-- (audit 2026-11-14, round 6: server_match#37) QueueConfig.Matchmaking.WatchAllTeleports: through the watch (a late
⇥⇥⇥⇥-- TeleportInitFailed is retried while the match can still take a late arrival); off = the direct call, as before
⇥⇥⇥⇥local current = watch
⇥⇥⇥⇥if QueueConfig.Matchmaking.WatchAllTeleports == true and current ~= nil and type(info.AccessCode) == "string" then
⇥⇥⇥⇥⇥current:Send({
⇥⇥⇥⇥⇥⇥Kind = "ToMatch",
⇥⇥⇥⇥⇥⇥Players = { player },
⇥⇥⇥⇥⇥⇥PlaceId = info.PlaceId,
⇥⇥⇥⇥⇥⇥AccessCode = info.AccessCode,
⇥⇥⇥⇥⇥⇥Data = data,
⇥⇥⇥⇥⇥⇥Deadline = QueueConfig.Matchmaking.OpenMatchAdmitTtl,
⇥⇥⇥⇥⇥})
⇥⇥⇥⇥else
⇥⇥⇥⇥⇥adapter:TeleportToReserved({ player }, info.PlaceId, info.AccessCode, data)
⇥⇥⇥⇥end
⇥⇥⇥end
]==], [==[⇥⇥⇥if info and player.Parent ~= nil then
⇥⇥⇥⇥adapter:TeleportToReserved({ player }, info.PlaceId, info.AccessCode, {
⇥⇥⇥⇥⇥Kind = "Match", -- (matchmaking 2026-10-20) TeleportData: the match runs already
⇥⇥⇥⇥⇥MatchId = info.MatchId,
⇥⇥⇥⇥⇥Reconnect = true,
⇥⇥⇥⇥⇥Late = true,
⇥⇥⇥⇥⇥SentAt = serverNow(),
⇥⇥⇥⇥})
⇥⇥⇥end
]==] },
	{ [==[⇥⇥⇥OnGiveUp = giveUpTeleport,
⇥⇥⇥LobbyGiveUpTimer = QueueConfig.Matchmaking.WatchAllTeleports == true, -- (audit 2026-11-14, round 6: server_match#37)
⇥⇥⇥Log = log,
⇥⇥})
]==], [==[⇥⇥⇥OnGiveUp = giveUpTeleport,
⇥⇥⇥Log = log,
⇥⇥})
]==] },
	{ [==[⇥⇥⇥MatchPlaceId = Deployment.GetMatchPlaceId(), -- (matchmaking 2026-10-20) Places "Same": this place
⇥⇥⇥RecordTtl = QueueConfig.Matchmaking.MatchRecordTtl,
⇥⇥⇥Now = serverNow,
⇥⇥⇥Log = log,
⇥⇥⇥-- (audit 2026-11-14, round 6: server_match#37) the custom-lobby teleport is tracked by the watch (built before this in Init)
⇥⇥⇥Watch = if QueueConfig.Matchmaking.WatchAllTeleports == true then watch else nil,
⇥⇥})
]==], [==[⇥⇥⇥MatchPlaceId = Deployment.GetMatchPlaceId(), -- (matchmaking 2026-10-20) Places "Same": this place
⇥⇥⇥RecordTtl = QueueConfig.Matchmaking.MatchRecordTtl,
⇥⇥⇥Now = serverNow,
⇥⇥⇥Log = log,
⇥⇥})
]==] },
	{ [==[⇥TeleportWatch (retries; a failed teleport searches again with the original start). Solo playlists launch alone
⇥(audit 2026-11-14, round 6: server_match#37) QueueConfig.Matchmaking.WatchAllTeleports (false = today): the custom-lobby
⇥teleport (tracked by the Launcher) and the reconnect teleport go through the watch too, and its "ToLobby" sends
⇥get the give-up timer (LobbyGiveUpTimer).
]==], [==[⇥TeleportWatch (retries; a failed teleport searches again with the original start). Solo playlists launch alone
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
table.insert(out, H.write("ServerStorage.Tests.Audit.Server", "TeleportWatchAll.spec", "ModuleScript", [=====[
--!strict
-- (audit-server undo) the fixes this spec pinned were reverted in the push window; kept as a skip (no deletions)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
return function(t: TestKit.Context)
⇥t.skip("TeleportWatchAll.spec: its fixes were reverted (audit-server undo)", function() end)
end
]=====], true))
return table.concat(out, "\n")
