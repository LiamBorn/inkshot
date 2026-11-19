-- audit-server rollback part 4 of 17 (2026-11-12): stores reverse jobs only, changes no script
local SS = game:GetService("ServerStorage")
local holder = SS.DevTools:FindFirstChild("AuditServerRollback")
if holder == nil then
	holder = Instance.new("Folder")
	holder.Name = "AuditServerRollback"
	holder.Archivable = false
	holder.Parent = SS.DevTools
end
local part = holder:FindFirstChild("Part4") or Instance.new("StringValue")
part.Name = "Part4"
part.Archivable = false
part.Value = [======[
return {
{ "ServerScriptService.Server.Services.MatchmakingService.MatchPlaceReceiver", 4199742282, 191619274, {
	{ [==[⇥⇥⇥options.Store:GetSortedMap(mapName):RemoveAsync(serverKey) -- (audit 2026-11-13, round 4: server_match#7) where it was found
]==], [==[⇥⇥⇥options.Store:GetSortedMap(mapName):RemoveAsync(options.PrivateServerId)
]==] },
	{ [==[⇥⇥local parsed = MatchPlaceReceiver.parseRecord(value)
⇥⇥-- (audit 2026-11-13, round 4: server_match#7) the "ReservedServerId" flow only: not under this server's
⇥⇥-- PrivateServerId (it may not be the GUID): an arrival's TeleportData key, guarded and claimed (findByTeleportKey)
⇥⇥if parsed == nil and reserveFlow == "ReservedServerId" then
⇥⇥⇥parsed = findByTeleportKey()
⇥⇥end
⇥⇥if parsed == nil then
⇥⇥⇥return fail("NoMatchRecord")
⇥⇥end
]==], [==[⇥⇥local parsed = MatchPlaceReceiver.parseRecord(value)
⇥⇥if parsed == nil then
⇥⇥⇥return fail("NoMatchRecord")
⇥⇥end
]==] },
	{ [==[⇥--[[
⇥⇥(audit 2026-11-13, round 4: server_match#7) The "ReservedServerId" flow, the record not under this server's
⇥⇥PrivateServerId (a ReservedServerId server's may not be the GUID the lobby keyed it by): the arrivals' TeleportData keys
⇥⇥(ReservedKeyOf). TeleportData passes through the client, so a key counts only for a record written under that very key
⇥⇥(ReservedServerId) that names that player, and only once claimed for this server (UpdateAsync: ClaimedBy = JobId; a
⇥⇥record another server claimed first is refused): a spoofed key cannot pull another match's record here. Each player's
⇥⇥key is tried until refused (a MemoryStore error: up to RECORD_READ_TRIES times), for up to RosterWait s; the key found
⇥⇥is this server's from then on. A key that is this server's own PrivateServerId (never sent to clients) shows the GUID
⇥⇥is it: the record is not here, nil at once (as in the AccessCode flow). nil = none.
⇥]]
⇥local function findByTeleportKey(): MatchRecord?
⇥⇥local jobId = options.JobId or Deployment.GetJobId()
⇥⇥local ttl: number = (QueueConfig :: any).Matchmaking.MatchRecordTtl or 300
⇥⇥local tries: { [string]: number } = {} -- "<UserId>:<key>" -> claims tried
⇥⇥local deadline = options.Now() + options.RosterWait
⇥⇥repeat
⇥⇥⇥for _, player in options.GetPlayers() do
⇥⇥⇥⇥local okKey, key = pcall(reservedKeyOf, player)
⇥⇥⇥⇥if okKey and type(key) == "string" then
⇥⇥⇥⇥⇥if key == options.PrivateServerId then
⇥⇥⇥⇥⇥⇥return nil -- the GUID is this server's PrivateServerId, already read: no record here
⇥⇥⇥⇥⇥end
⇥⇥⇥⇥⇥local reservedKey: string = key
⇥⇥⇥⇥⇥local userId = player.UserId
⇥⇥⇥⇥⇥local mark = tostring(userId) .. ":" .. reservedKey
⇥⇥⇥⇥⇥local tried = tries[mark] or 0
⇥⇥⇥⇥⇥if tried < RECORD_READ_TRIES then
⇥⇥⇥⇥⇥⇥tries[mark] = tried + 1
⇥⇥⇥⇥⇥⇥local okClaim, claimed = pcall(function(): any
⇥⇥⇥⇥⇥⇥⇥return options.Store:GetSortedMap(mapName):UpdateAsync(reservedKey, function(stored: any): any
⇥⇥⇥⇥⇥⇥⇥⇥if
⇥⇥⇥⇥⇥⇥⇥⇥⇥type(stored) ~= "table"
⇥⇥⇥⇥⇥⇥⇥⇥⇥or stored.ReservedServerId ~= reservedKey
⇥⇥⇥⇥⇥⇥⇥⇥⇥or type(stored.UserIds) ~= "table"
⇥⇥⇥⇥⇥⇥⇥⇥⇥or table.find(stored.UserIds, userId) == nil
⇥⇥⇥⇥⇥⇥⇥⇥then
⇥⇥⇥⇥⇥⇥⇥⇥⇥return nil -- gone, not that flow's record of this key, or not this player's match: refused
⇥⇥⇥⇥⇥⇥⇥⇥end
⇥⇥⇥⇥⇥⇥⇥⇥if stored.ClaimedBy ~= nil and stored.ClaimedBy ~= jobId then
⇥⇥⇥⇥⇥⇥⇥⇥⇥return nil -- another server claimed it first
⇥⇥⇥⇥⇥⇥⇥⇥end
⇥⇥⇥⇥⇥⇥⇥⇥stored.ClaimedBy = jobId
⇥⇥⇥⇥⇥⇥⇥⇥return stored
⇥⇥⇥⇥⇥⇥⇥end, ttl)
⇥⇥⇥⇥⇥⇥end)
⇥⇥⇥⇥⇥⇥local found = if okClaim and type(claimed) == "table" and claimed.ClaimedBy == jobId
⇥⇥⇥⇥⇥⇥⇥then MatchPlaceReceiver.parseRecord(claimed)
⇥⇥⇥⇥⇥⇥⇥else nil
⇥⇥⇥⇥⇥⇥if found ~= nil then
⇥⇥⇥⇥⇥⇥⇥serverKey = reservedKey
⇥⇥⇥⇥⇥⇥⇥log:Info("match record %s found under user %d's TeleportData key (ReservedServerId flow)", found.MatchId, userId)
⇥⇥⇥⇥⇥⇥⇥return found
⇥⇥⇥⇥⇥⇥elseif okClaim then
⇥⇥⇥⇥⇥⇥⇥tries[mark] = RECORD_READ_TRIES -- refused: not again
⇥⇥⇥⇥⇥⇥else
⇥⇥⇥⇥⇥⇥⇥log:Warn("match record claim %d/%d under user %d's key failed: %s", tried + 1, RECORD_READ_TRIES, userId, tostring(claimed))
⇥⇥⇥⇥⇥⇥end
⇥⇥⇥⇥⇥end
⇥⇥⇥⇥end
⇥⇥⇥end
⇥⇥⇥local waiting = options.Now() < deadline
⇥⇥⇥if waiting then
⇥⇥⇥⇥wait(POLL_INTERVAL)
⇥⇥⇥end
⇥⇥until not waiting
⇥⇥return nil
⇥end

⇥function receiver.Run(_self: MatchPlaceReceiver): (boolean, string?)
]==], [==[⇥function receiver.Run(_self: MatchPlaceReceiver): (boolean, string?)
]==] },
	{ [==[⇥⇥⇥⇥⇥QueueId = queueId,
⇥⇥⇥⇥⇥Seats = playlist.MaxPlayers,
⇥⇥⇥⇥⇥ReservedServerId = previous.ReservedServerId, -- (audit 2026-11-13, round 4: server_match#7) the server's GUID stays
⇥⇥⇥⇥}
]==], [==[⇥⇥⇥⇥⇥QueueId = queueId,
⇥⇥⇥⇥⇥Seats = playlist.MaxPlayers,
⇥⇥⇥⇥}
]==] },
	{ [==[⇥⇥⇥pcall(reg.Close, reg, entry.QueueId, serverKey) -- (audit 2026-11-13, round 4: server_match#7) the record's key
]==], [==[⇥⇥⇥pcall(reg.Close, reg, entry.QueueId, options.PrivateServerId)
]==] },
	{ [==[⇥⇥local ok, entry = pcall(reg.Get, reg, queueId, serverKey) -- (audit 2026-11-13, round 4: server_match#7) the record's key
]==], [==[⇥⇥local ok, entry = pcall(reg.Get, reg, queueId, options.PrivateServerId)
]==] },
	{ [==[⇥local mapName = options.RecordMapName or Launcher.MATCH_RECORDS_MAP
⇥-- (audit 2026-11-13, round 4: server_match#7) the flow, and the key this server's record was found under: its
⇥-- PrivateServerId, or in the "ReservedServerId" flow maybe an arrival's TeleportData key (findByTeleportKey); the
⇥-- record's removal and the arcade entry (readEntry / follow) use it
⇥local reserveFlow: string = options.ReserveFlow or (QueueConfig :: any).Matchmaking.ReserveFlow or "AccessCode"
⇥local serverKey: string = options.PrivateServerId
⇥local reservedKeyOf: (player: Player) -> string? = options.ReservedKeyOf
⇥⇥or function(player: Player): string?
⇥⇥⇥if typeof(player) ~= "Instance" then
⇥⇥⇥⇥return nil
⇥⇥⇥end
⇥⇥⇥local ok, joinData = pcall(function(): any
⇥⇥⇥⇥return player:GetJoinData()
⇥⇥⇥end)
⇥⇥⇥local data = if ok and type(joinData) == "table" then joinData.TeleportData else nil
⇥⇥⇥local key = if type(data) == "table" then data.ReservedServerId else nil
⇥⇥⇥return if type(key) == "string" and #key > 0 and #key <= MAX_ID_LENGTH then key else nil
⇥⇥end
]==], [==[⇥local mapName = options.RecordMapName or Launcher.MATCH_RECORDS_MAP
]==] },
	{ [==[⇥⇥Parties = parseParties(value.Parties, value.UserIds), -- (PartyUI r2 2026-11-08, D9 / D10)
⇥⇥-- (audit 2026-11-13, round 4: server_match#7) the "ReservedServerId" flow's GUID (its key)
⇥⇥ReservedServerId = if type(value.ReservedServerId) == "string" and #value.ReservedServerId > 0 and #value.ReservedServerId <= MAX_ID_LENGTH
⇥⇥⇥then value.ReservedServerId
⇥⇥⇥else nil,
⇥}
]==], [==[⇥⇥Parties = parseParties(value.Parties, value.UserIds), -- (PartyUI r2 2026-11-08, D9 / D10)
⇥}
]==] },
	{ [==[⇥PartyTeams: boolean?,
⇥-- (audit 2026-11-13, round 4: server_match#7) ReserveFlow (default QueueConfig.Matchmaking.ReserveFlow): under
⇥-- "ReservedServerId" a record not found under PrivateServerId is looked up under an arrival's TeleportData key
⇥-- (ReservedKeyOf, default Player:GetJoinData().TeleportData.ReservedServerId) and claimed for JobId (default
⇥-- Deployment.GetJobId())
⇥ReserveFlow: string?,
⇥ReservedKeyOf: ((player: Player) -> string?)?,
⇥JobId: string?,
}
]==], [==[⇥PartyTeams: boolean?,
}
]==] },
	{ [==[⇥-- (PartyUI r2 2026-11-08, D9 / D10) the queue match's parties (2+ players each); nil = none
⇥Parties: { MatchParty }?,
⇥-- (audit 2026-11-13, round 4: server_match#7) the "ReservedServerId" flow's GUID: the key the lobby wrote this
⇥-- record (and listed its arcade entry) under; nil in the "AccessCode" flow
⇥ReservedServerId: string?,
]==], [==[⇥-- (PartyUI r2 2026-11-08, D9 / D10) the queue match's parties (2+ players each); nil = none
⇥Parties: { MatchParty }?,
]==] },
	{ [==[⇥(audit 2026-11-13, round 4: server_match#7) QueueConfig.Matchmaking.ReserveFlow "ReservedServerId" (off by
⇥default): the lobby keys the record by the match's GUID (TeleportOptions.ReservedServerId), which may not be this server's
⇥PrivateServerId. Not found under the PrivateServerId, the record is looked up under the arrivals' TeleportData key
⇥(ReservedServerId) for up to RosterWait s: taken only when it was written under that very key, names that player and is
⇥claimed for this JobId (UpdateAsync; a record another server claimed is refused), so a spoofed key cannot pull another
⇥match's record here. That key is this server's from then on: the record's removal and the arcade entry (readEntry /
⇥follow); the record, and each next match's, carries it as ReservedServerId (MatchmakingService keys its registry calls by
⇥it). "AccessCode" (today's flow): unchanged.
⇥Owner: Chat 21.
]]
]==], [==[⇥Owner: Chat 21.
]]
]==] },
	{ [==[⇥⇥log:Info("match %s started: %d of %d human(s) here, %d seat(s)", parsed.MatchId, present, #parsed.UserIds, seats)
⇥⇥RobloxEvents.matchFill(parsed.QueueId, present, if parsed.Settings.BotFill == true then math.max(0, seats - present) else 0) -- (audit 2026-11-13, rules + scale)
]==], [==[⇥⇥log:Info("match %s started: %d of %d human(s) here, %d seat(s)", parsed.MatchId, present, #parsed.UserIds, seats)
]==] },
	{ [==[local MatchPhases = require(ReplicatedStorage.Shared.Modes.MatchPhases) -- (audit 2026-11-12, modular) the phase sets' one owner
local RobloxEvents = require(game:GetService("ServerScriptService").Server.Services.AnalyticsService.RobloxEvents) -- (audit 2026-11-13, rules + scale) analytics
]==], [==[local MatchPhases = require(ReplicatedStorage.Shared.Modes.MatchPhases) -- (audit 2026-11-12, modular) the phase sets' one owner
]==] },
	{ [==[if MatchPhases.IsUnderway(now) then]==], [==[if now ~= nil and LIVE_PHASES[now] then]==] },
	{ [==[-- (map voting 2026-10-22) phases a match is live in (QUIT MATCH works there, so no "leave now" from the vote):
-- MatchPhases.IsUnderway (audit 2026-11-12, modular)
]==], [==[-- (map voting 2026-10-22) phases a match is live in (QUIT MATCH works there, so no "leave now" from the vote)
local LIVE_PHASES: { [string]: boolean } = { Loading = true, Intro = true, Playing = true, FinalPhase = true }
]==] },
	{ [==[local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local MatchPhases = require(ReplicatedStorage.Shared.Modes.MatchPhases) -- (audit 2026-11-12, modular) the phase sets' one owner
]==], [==[local Keys = require(ReplicatedStorage.Shared.Types.Keys)
]==] },
	{ [==[⇥⇥-- (audit 2026-11-12, server_match#3) only records of this match: a member who left and was sent on to another
⇥⇥-- match keeps the record for that one
⇥⇥reconnect:ForgetAsync(everyone, (record :: MatchRecord).MatchId)
⇥end]==], [==[⇥⇥reconnect:ForgetAsync(everyone)
⇥end]==] },
	{ [==[⇥⇥⇥if sentBack[tostring(player.UserId)] == nil then
⇥⇥⇥⇥dropOut(player.UserId)
⇥⇥⇥end
⇥⇥⇥-- (audit 2026-11-12, server_match#1) gone from this server: no longer "sent back" or "on a trip" here, so a player
⇥⇥⇥-- who searches again and lands in this same open match counts again (playing(), the vote, LOBBY, the next match)
⇥⇥⇥sentBack[tostring(player.UserId)] = nil
⇥⇥⇥onTrip[player.UserId] = nil
⇥⇥⇥local current = vote]==], [==[⇥⇥⇥if sentBack[tostring(player.UserId)] == nil then
⇥⇥⇥⇥dropOut(player.UserId)
⇥⇥⇥end
⇥⇥⇥local current = vote]==] },
	{ [==[⇥⇥local userId = player.UserId
⇥⇥-- (audit 2026-11-12, server_match#1) an arrival is not on its way out: a player sent back earlier who came back into
⇥⇥-- this match (searched again, seated in this open match) plays here again
⇥⇥sentBack[tostring(userId)] = nil
⇥⇥onTrip[userId] = nil
⇥⇥if not members[userId] then
⇥⇥⇥local admit = options.Admit]==], [==[⇥⇥local userId = player.UserId
⇥⇥if not members[userId] then
⇥⇥⇥local admit = options.Admit]==] },
} },
{ "ServerScriptService.Server.Services.MatchmakingService.QueueRules", 1714155867, 940976036, {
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
	{ [==[⇥if playlist.Ranked == true and (rotation or context.LauncherKind == "ReservedServer") then
⇥⇥return false, if rotation then "RotationRunning" else "PlaylistUnavailable"
⇥end
⇥-- (audit 2026-11-12, server_match#2 / shared#38) a live server never opens a ranked queue whose results can't be saved
⇥local saves = if context.RankedSaves ~= nil then context.RankedSaves else RankedConfig.Storage.UseDataStores == true
⇥if playlist.Ranked == true and not context.IsStudio and not saves then
⇥⇥return false, "PlaylistUnavailable"
⇥end]==], [==[⇥if playlist.Ranked == true and (rotation or context.LauncherKind == "ReservedServer") then
⇥⇥return false, if rotation then "RotationRunning" else "PlaylistUnavailable"
⇥end]==] },
	{ [==[⇥Catalog: Catalog,
⇥RankedSaves: boolean?, -- (audit 2026-11-12) ranked results can be saved (default RankedConfig.Storage.UseDataStores)
}]==], [==[⇥Catalog: Catalog,
}]==] },
	{ [==[local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RankedConfig = require(ReplicatedStorage.Shared.Config.RankedConfig)

export type Catalog = { IsPlaylistAvailable: (playlist: any) -> (boolean, string?) }]==], [==[export type Catalog = { IsPlaylistAvailable: (playlist: any) -> (boolean, string?) }]==] },
	{ [==[⇥    * (audit 2026-11-12, server_match#2) ranked never on a live server while its results can't be saved
⇥      (RankedConfig.Storage.UseDataStores off: records live in one server's memory; Context.RankedSaves overrides the
⇥      switch for specs): "PlaylistUnavailable". Studio keeps ranked on its sandbox store, as before;
⇥    * Studio-only playlists only in Studio: "PlaylistUnavailable";]==], [==[⇥    * Studio-only playlists only in Studio: "PlaylistUnavailable";]==] },
} },
}
]======]
part.Parent = holder
assert(loadstring(part.Value) ~= nil, "part does not compile")
return "stored part 4 of 17: " .. #(loadstring(part.Value) :: any)() .. " jobs"
