SRC = "../after/MatchmakingService.lua"  # live after step 4 (31152 / 1000816032)
OUT = "../after/MatchmakingService.s5.lua"

EDITS = [
    # header
    (
        """	no queue ("MatchServer"); its MatchPlaceReceiver starts the one match, sends strangers / quitters / failures back
	and everyone back at Resetting + ReturnDelay.""",
        """	no queue ("MatchServer"); its MatchPlaceReceiver starts the one match, sends strangers / quitters / failures back
	and everyone back at Resetting + ReturnDelay. A lobby server asks for a playlist's lease only while someone there
	searches it (C8), re-arms its searches every EntryRefresh (C7), reads all its match tickets in one call (D4) and
	sends each matched group MATCH FOUND! ("Found"), then TeleportDelay later "Joining" and the teleport through
	TeleportWatch (retries; a failed teleport searches again with the original start). Solo playlists launch alone
	from the player's own server.""",
    ),
    # services
    (
        """local RunService = game:GetService("RunService")
""",
        """local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")
""",
    ),
    (
        """local QueueRules = require(script.QueueRules) -- (matchmaking 2026-10-20)
local TeleportAdapter = require(script.TeleportAdapter)
""",
        """local QueueRules = require(script.QueueRules) -- (matchmaking 2026-10-20)
local TeleportAdapter = require(script.TeleportAdapter)
local TeleportWatch = require(script.TeleportWatch) -- (matchmaking 2026-10-20)
""",
    ),
    # state
    (
        """local activeReceiver: MatchPlaceReceiver.MatchPlaceReceiver? = nil -- (matchmaking 2026-10-20) a match server's
""",
        """local activeReceiver: MatchPlaceReceiver.MatchPlaceReceiver? = nil -- (matchmaking 2026-10-20) a match server's
-- (matchmaking 2026-10-20) the teleports in flight (phase 2), the playlist leases, the searches' re-arm misses and the
-- solo launches running
local watch: TeleportWatch.TeleportWatch? = nil
type LeaseState = { Held: boolean, NextTry: number, RenewAt: number }
local leases: { [string]: LeaseState } = {}
local refreshMisses: { [string]: number } = {}
local soloLaunching: { [string]: boolean } = {}
""",
    ),
    # launchPlan: tickets keyed by the player's lobby server, + TeamSize; phase 1 MatchFound fields
    (
        """		net:FireList("MatchFound", localPlayers, {
			MatchId = result.MatchId,
			ModeId = settings.ModeId,
			MapId = settings.MapId,
			Teleporting = false,
		})""",
        """		net:FireList("MatchFound", localPlayers, {
			MatchId = result.MatchId,
			ModeId = settings.ModeId,
			MapId = settings.MapId,
			Teleporting = false,
			QueueId = plan.QueueId, -- (matchmaking 2026-10-20, additive)
			TeamSize = settings.TeamSize,
		})""",
    ),
    (
        """		-- Phase 2: players are spread over lobby servers; each server teleports its own players.
		for _, userId in plan.UserIds do
			currentPool:PostTicket(userId, {
				MatchId = result.MatchId,
				QueueId = plan.QueueId,
				ModeId = settings.ModeId,
				MapId = settings.MapId,
				PlaceId = result.PlaceId or 0,
				AccessCode = result.AccessCode or "",
				TeamId = plan.Assignments[userId] or 0,
				CreatedAt = now,
			})
		end""",
        """		-- Phase 2: players are spread over lobby servers; each server teleports its own players. (matchmaking
		-- 2026-10-20, D4) a ticket is keyed by its player's lobby server, which reads all of its tickets in one call.
		for _, entry in plan.Entries do
			for _, userId in entry.UserIds do
				currentPool:PostTicket(userId, {
					MatchId = result.MatchId,
					QueueId = plan.QueueId,
					ModeId = settings.ModeId,
					MapId = settings.MapId,
					PlaceId = result.PlaceId or 0,
					AccessCode = result.AccessCode or "",
					TeamId = plan.Assignments[userId] or 0,
					CreatedAt = now,
					TeamSize = settings.TeamSize,
				}, entry.SourceJobId)
			end
		end""",
    ),
    # formationPass: the lease gating
    (
        """-- One formation pass over every playlist. Returns the number of matches launched.
local function formationPass(now: number): number""",
        """--[[
	(matchmaking 2026-10-20, C8 / F4) Phase 2: whether this server forms `queueId` this pass. It asks for the playlist's
	lease only while someone here searches it, or while it holds it: a non-holder every LeaseRetry s, the holder renews
	every LeaseDuration / 2 (today's code asked for every playlist, every second, on every server: throttled at once).
	Phase 1 (one server) always forms.
]]
local function holdsLease(queueId: string, now: number): boolean
	local currentPool = pool :: QueuePool
	if currentPool.Kind ~= "MemoryStore" then
		return currentPool:AcquireLease(queueId)
	end
	local settings = QueueConfig.Matchmaking
	local state = leases[queueId]
	if state ~= nil and state.Held then
		if now >= state.RenewAt then
			if currentPool:AcquireLease(queueId) then
				state.RenewAt = now + settings.LeaseDuration / 2
			else
				state.Held = false
				state.NextTry = now + settings.LeaseRetry
				return false
			end
		end
		return true
	end
	if #QueueService:GetEntries(queueId) == 0 then
		leases[queueId] = nil
		return false -- nobody here searches it: no MemoryStore call
	end
	if state == nil then
		state = { Held = false, NextTry = 0, RenewAt = 0 }
		leases[queueId] = state
	end
	if now < state.NextTry then
		return false
	end
	if currentPool:AcquireLease(queueId) then
		state.Held = true
		state.RenewAt = now + settings.LeaseDuration / 2
		return true
	end
	state.NextTry = now + settings.LeaseRetry
	return false
end

-- (matchmaking 2026-10-20, C8) The holder of an empty playlist nobody here searches gives its lease up.
local function releaseIfIdle(queueId: string)
	local state = leases[queueId]
	if state == nil or not state.Held or #QueueService:GetEntries(queueId) > 0 then
		return
	end
	leases[queueId] = nil
	(pool :: QueuePool):ReleaseLease(queueId)
end

-- One formation pass over every playlist. Returns the number of matches launched.
local function formationPass(now: number): number""",
    ),
    (
        """		if offered and (retryAt == nil or retryAt <= now) and currentPool:AcquireLease(queueId) then
			local entries = currentPool:Snapshot(queueId, QueueConfig.Matchmaking.MaxEntriesPerPass)
			if #entries > 0 then
				table.insert(candidates, { Playlist = playlist, Entries = entries })
			end
		end""",
        """		if offered and (retryAt == nil or retryAt <= now) and holdsLease(queueId, now) then
			local entries = currentPool:Snapshot(queueId, QueueConfig.Matchmaking.MaxEntriesPerPass)
			if #entries > 0 then
				table.insert(candidates, { Playlist = playlist, Entries = entries })
			else
				releaseIfIdle(queueId)
			end
		end""",
    ),
    # pollTickets: batched + the Found -> Joining beat
    (
        """-- Phase 2: turn match tickets addressed to this server's searching players into teleports.
local function pollTickets()
	local currentPool = pool :: QueuePool
	local adapter = teleport
	if adapter == nil then
		return
	end
	type Group = { Ticket: QueueTypes.MatchTicket, Players: { Player }, EntryIds: { string } }
	local groups: { [string]: Group } = {}
	for _, player in Players:GetPlayers() do
		local entry = QueueService:GetEntryOf(player.UserId)
		if entry then
			local ticket = currentPool:TakeTicket(player.UserId)
			-- Chat 24B (security Q2): only a ticket for the playlist this player is searching now (a stale
			-- ticket from an earlier search in another playlist is dropped).
			if ticket and ticket.QueueId ~= entry.QueueId then
				log:Info("dropped a %s ticket for user %d searching %s", tostring(ticket.QueueId), player.UserId, entry.QueueId)
				ticket = nil
			end
			if ticket then
				local group = groups[ticket.AccessCode]
				if group == nil then
					group = { Ticket = ticket, Players = {}, EntryIds = {} }
					groups[ticket.AccessCode] = group
				end
				table.insert(group.Players, player)
				if table.find(group.EntryIds, entry.EntryId) == nil then
					table.insert(group.EntryIds, entry.EntryId)
				end
			end
		end
	end
	for _, group in groups do
		local ticket = group.Ticket
		QueueService:MarkFound(group.EntryIds, { MatchId = ticket.MatchId, Teleporting = true })
		net:FireList("MatchFound", group.Players, {
			MatchId = ticket.MatchId,
			ModeId = ticket.ModeId,
			MapId = ticket.MapId,
			Teleporting = true,
		})
		local registry = reconnect
		if registry then
			registry:RememberAsync(userIdsOf(group.Players), {
				MatchId = ticket.MatchId,
				PlaceId = ticket.PlaceId,
				AccessCode = ticket.AccessCode,
			})
		end
		adapter:TeleportToReserved(group.Players, ticket.PlaceId, ticket.AccessCode, { MatchId = ticket.MatchId })
	end
end""",
        """-- (matchmaking 2026-10-20) This server's players matched together for one match server.
type Group = {
	Ticket: QueueTypes.MatchTicket,
	Players: { Player },
	EntryIds: { string },
	EnqueuedAt: { [number]: number }, -- UserId -> the search's start (a failed teleport searches again from it)
}

-- (matchmaking 2026-10-20) MatchFound (CONTRACT.md, additive fields).
local function matchFoundPayload(ticket: QueueTypes.MatchTicket, teleporting: boolean): { [string]: any }
	return {
		MatchId = ticket.MatchId,
		ModeId = ticket.ModeId,
		MapId = ticket.MapId,
		Teleporting = teleporting,
		QueueId = ticket.QueueId,
		TeamSize = ticket.TeamSize,
		JoinInProgress = if ticket.Late == true then true else nil,
	}
end

--[[
	(matchmaking 2026-10-20, BACKEND D3 / F6) MATCH FOUND! ("Found") at once; TeleportDelay (3 s) later, when the
	client's MATCH FOUND! / TELEPORTING... / wipe has its teleport screen up, "Joining" and the teleport (TeleportWatch:
	retries, then back to searching). TeleportData is a display hint (CONTRACT.md). YIELDS.
]]
local function sendGroup(group: Group)
	local ticket = group.Ticket
	local settings = QueueConfig.Matchmaking
	QueueService:MarkFound(group.EntryIds, {
		MatchId = ticket.MatchId,
		Teleporting = true,
		Hold = settings.TeleportDelay + settings.TeleportHold,
	})
	net:FireList("MatchFound", group.Players, matchFoundPayload(ticket, true))
	local registry = reconnect
	if registry then
		local ids = userIdsOf(group.Players)
		task.spawn(function()
			registry:RememberAsync(ids, { MatchId = ticket.MatchId, PlaceId = ticket.PlaceId, AccessCode = ticket.AccessCode })
		end)
	end
	task.wait(settings.TeleportDelay)
	local still: { Player } = {}
	for _, player in group.Players do
		if player.Parent ~= nil then
			table.insert(still, player)
		end
	end
	local current = watch
	if #still == 0 or current == nil then
		return
	end
	QueueService:SetJoining(userIdsOf(still), settings.TeleportHold)
	current:Send({
		Kind = "ToMatch",
		Players = still,
		PlaceId = ticket.PlaceId,
		AccessCode = ticket.AccessCode,
		Data = {
			Kind = "Match",
			MatchId = ticket.MatchId,
			QueueId = ticket.QueueId,
			ModeId = ticket.ModeId,
			MapId = ticket.MapId,
			TeamSize = ticket.TeamSize,
			SentAt = serverNow(),
			Late = if ticket.Late == true then true else nil,
		},
		QueueId = ticket.QueueId,
		EnqueuedAt = group.EnqueuedAt,
		Deadline = if ticket.Late == true then settings.OpenMatchAdmitTtl else settings.RosterWait,
	})
end

-- (matchmaking 2026-10-20, DC5) A teleport to a match failed for good: back to searching with the original start.
local function giveUpTeleport(player: Player, pending: TeleportWatch.Pending, reason: string)
	if player.Parent == nil then
		return
	end
	log:Info("user %d searches again after a failed teleport (%s)", player.UserId, reason)
	local registry = reconnect
	if registry then
		task.spawn(registry.ForgetAsync, registry, { player.UserId })
	end
	local queueId = pending.QueueId
	if queueId ~= nil then
		local ok, why = QueueService:Requeue(player, queueId, pending.EnqueuedAt, "TeleportFailed")
		if ok then
			return
		end
		log:Info("user %d could not search again: %s", player.UserId, tostring(why))
	end
	QueueService:ClearFound(player.UserId, "TeleportFailed")
end

-- Phase 2: turn match tickets addressed to this server's searching players into teleports. (matchmaking 2026-10-20,
-- D4) one batched read per server, and only while someone here searches.
local function pollTickets()
	local currentPool = pool :: QueuePool
	if teleport == nil then
		return
	end
	local searching: { [number]: QueueEntry } = {}
	local anyone = false
	for _, player in Players:GetPlayers() do
		local entry = QueueService:GetEntryOf(player.UserId)
		if entry and not entry.Solo then
			searching[player.UserId] = entry
			anyone = true
		end
	end
	if not anyone then
		return
	end
	local groups: { [string]: Group } = {}
	for userId, ticket in currentPool:TakeTickets(Deployment.GetJobId()) do
		local entry = searching[userId]
		local player = Players:GetPlayerByUserId(userId)
		if entry == nil or player == nil then
			log:Info("dropped a %s ticket for user %d (not searching here)", tostring(ticket.QueueId), userId)
			continue
		end
		-- Chat 24B (security Q2): only a ticket for the playlist this player is searching now (a stale
		-- ticket from an earlier search in another playlist is dropped).
		if ticket.QueueId ~= entry.QueueId then
			log:Info("dropped a %s ticket for user %d searching %s", tostring(ticket.QueueId), userId, entry.QueueId)
			continue
		end
		local group = groups[ticket.AccessCode]
		if group == nil then
			group = { Ticket = ticket, Players = {}, EntryIds = {}, EnqueuedAt = {} }
			groups[ticket.AccessCode] = group
		end
		table.insert(group.Players, player)
		group.EnqueuedAt[userId] = entry.EnqueuedAt
		if table.find(group.EntryIds, entry.EntryId) == nil then
			table.insert(group.EntryIds, entry.EntryId)
		end
	end
	for _, group in groups do
		task.spawn(sendGroup, group)
	end
end

--[[
	(matchmaking 2026-10-20, C7) Phase 2: this server's published searches live EntryTtl (60 s) unless re-armed here;
	one found gone twice in a row while it still searches here is published again (had it been matched, its ticket
	would have arrived in between).
]]
local function refreshEntries()
	local currentPool = pool :: QueuePool
	local mine: { QueueEntry } = {}
	local byId: { [string]: QueueEntry } = {}
	for queueId in QueueConfig.Playlists do
		for _, entry in QueueService:GetEntries(queueId) do
			if not entry.Solo then
				table.insert(mine, entry)
				byId[entry.EntryId] = entry
			end
		end
	end
	for entryId in refreshMisses do
		if byId[entryId] == nil then
			refreshMisses[entryId] = nil
		end
	end
	if #mine == 0 then
		return
	end
	for _, entryId in currentPool:Refresh(mine) do
		local misses = (refreshMisses[entryId] or 0) + 1
		refreshMisses[entryId] = misses
		local entry = byId[entryId]
		if misses >= 2 and entry ~= nil and QueueService:GetEntryOf(entry.LeaderUserId) == entry then
			refreshMisses[entryId] = nil
			log:Warn("search %s was gone from the shared queue: published again", entryId)
			currentPool:Publish(entry)
		end
	end
end

-- (matchmaking 2026-10-20, A4 / D5) One solo search: its own match server at once (one human vs bots). YIELDS.
local function launchSolo(playlist: Playlist, entry: QueueEntry)
	local ok, problem = xpcall(function()
		local now = serverNow()
		local player = Players:GetPlayerByUserId(entry.LeaderUserId)
		local plan = MatchFormer.Form(playlist, { entry }, now)
		if plan == nil or player == nil then
			return
		end
		local mapId = pickMap(playlist)
		if mapId == nil then
			QueueService:Leave(player, "NoMapForMode")
			return
		end
		local settings =
			MatchFormer.BuildSettings(plan, mapId, playlist, playlist.TimeOfDay or QueueConfig.Matchmaking.DefaultTimeOfDay)
		local valid, why = (catalog :: Catalog.Catalog).ValidateSettings(settings)
		if not valid then
			log:Warn("solo settings for %s refused: %s", playlist.Id, tostring(why))
			QueueService:Leave(player, "ModeUnavailable")
			return
		end
		local current = getLauncher()
		local can, reason = current:CanLaunch()
		if not can then
			QueueService:Leave(player, reason or "MatchmakingUnavailable")
			return
		end
		local launched, result, failure = current:Launch({
			Kind = "Solo",
			MatchId = HttpService:GenerateGUID(false),
			Settings = settings,
			UserIds = table.clone(entry.UserIds),
			Players = { player },
			QueueId = playlist.Id,
			Seats = plan.MaxPlayers,
		})
		if QueueService:GetEntryOf(player.UserId) ~= entry then
			return -- cancelled meanwhile (a reserved server then goes unused)
		end
		if not launched or result == nil then
			log:Warn("solo launch for %s failed: %s", playlist.Id, tostring(failure))
			QueueService:Leave(player, failure or "LaunchFailed")
			return
		end
		lastMapByQueue[playlist.Id] = mapId
		local ticket: QueueTypes.MatchTicket = {
			MatchId = result.MatchId,
			QueueId = playlist.Id,
			ModeId = settings.ModeId,
			MapId = settings.MapId,
			PlaceId = result.PlaceId or 0,
			AccessCode = result.AccessCode or "",
			TeamId = plan.Assignments[player.UserId] or 0,
			CreatedAt = now,
			TeamSize = settings.TeamSize,
		}
		if not result.Teleporting then
			-- phase 1: the match runs in this server
			QueueService:MarkFound({ entry.EntryId }, { MatchId = result.MatchId, Teleporting = false })
			net:FireList("MatchFound", { player }, matchFoundPayload(ticket, false))
			inMatch[player.UserId] = result.MatchId
			lastLaunchAt = now
			return
		end
		log:Info("solo match %s for user %d on %s", result.MatchId, player.UserId, mapId)
		sendGroup({ Ticket = ticket, Players = { player }, EntryIds = { entry.EntryId }, EnqueuedAt = { [player.UserId] = entry.EnqueuedAt } })
	end, debug.traceback)
	soloLaunching[entry.EntryId] = nil
	if not ok then
		log:Warn("solo launch failed: %s", tostring(problem))
	end
end

-- (matchmaking 2026-10-20) Every local Solo search launches alone, at once.
local function soloPass()
	for queueId, playlist in QueueConfig.Playlists do
		if playlist.Solo == true then
			for _, entry in QueueService:GetEntries(queueId) do
				if not soloLaunching[entry.EntryId] then
					soloLaunching[entry.EntryId] = true
					task.spawn(launchSolo, playlist, entry)
				end
			end
		end
	end
end""",
    ),
    # tick: the solo pass before formation
    (
        """	if next(inMatch) ~= nil and now - lastLaunchAt >= STALE_MATCH_GRACE and port:IsIdle() then
		table.clear(inMatch)
	end
	formationPass(now)
end""",
        """	if next(inMatch) ~= nil and now - lastLaunchAt >= STALE_MATCH_GRACE and port:IsIdle() then
		table.clear(inMatch)
	end
	soloPass() -- (matchmaking 2026-10-20)
	formationPass(now)
end""",
    ),
    # the receiver sends players back through the watch
    (
        """		IsReady = profileLoaded,
		Log = log,
	})
	activeReceiver = receiver""",
        """		IsReady = profileLoaded,
		-- (matchmaking 2026-10-20) back to a lobby through TeleportWatch ("ToLobby": retried until it works)
		SendToLobby = function(players: { Player }, data: any)
			local current = watch
			if current ~= nil then
				current:Send({ Kind = "ToLobby", Players = players, PlaceId = Deployment.GetLobbyPlaceId(), Data = data })
			end
		end,
		Log = log,
	})
	activeReceiver = receiver""",
    ),
    # Init: the watch + TeleportInitFailed
    (
        """	if Deployment.IsLobbyAndMatch() then
		teleport = TeleportAdapter.default(log)
		reconnect = MatchReconnect.new({""",
        """	if Deployment.IsLobbyAndMatch() then
		teleport = TeleportAdapter.default(log)
		-- (matchmaking 2026-10-20, D2) every matchmaking teleport goes through the watch (TeleportInitFailed retries)
		watch = TeleportWatch.new({
			Teleport = teleport :: TeleportAdapter.TeleportAdapter,
			Now = serverNow,
			Retries = QueueConfig.Matchmaking.TeleportRetries,
			RosterWait = QueueConfig.Matchmaking.RosterWait,
			OnRetry = function(players: { Player }, _pending: TeleportWatch.Pending, _reason: string)
				QueueService:SetJoining(userIdsOf(players), QueueConfig.Matchmaking.TeleportHold, "TeleportRetry")
			end,
			OnGiveUp = giveUpTeleport,
			Log = log,
		})
		maid:Add(TeleportService.TeleportInitFailed:Connect(function(player: Player, result: Enum.TeleportResult, message: string)
			local current = watch
			if current ~= nil then
				current:HandleInitFailed(player, result, message)
			end
		end))
		reconnect = MatchReconnect.new({""",
    ),
    # reconnect teleport data
    (
        """				adapter:TeleportToReserved({ player }, info.PlaceId, info.AccessCode, {
					MatchId = info.MatchId,
					Reconnect = true,
				})""",
        """				adapter:TeleportToReserved({ player }, info.PlaceId, info.AccessCode, {
					Kind = "Match", -- (matchmaking 2026-10-20) TeleportData: the match runs already
					MatchId = info.MatchId,
					Reconnect = true,
					Late = true,
					SentAt = serverNow(),
				})""",
    ),
    # PlayerRemoving: the teleport is done
    (
        """	maid:Add(PlayerUtil.onPlayerRemoving(function(player: Player)
		getLobbies():RemovePlayer(player)
	end))""",
        """	maid:Add(PlayerUtil.onPlayerRemoving(function(player: Player)
		getLobbies():RemovePlayer(player)
		local current = watch
		if current ~= nil then
			current:Forget(player) -- (matchmaking 2026-10-20) teleported (or gone): nothing more to retry
		end
	end))""",
    ),
    # Start: the entry heartbeat on lobby servers
    (
        """	spawnLoop(QueueConfig.Matchmaking.TickInterval, tick)
	if Deployment.IsLobbyAndMatch() then
		spawnLoop(QueueConfig.Matchmaking.TicketPollInterval, pollTickets)
	end
end""",
        """	spawnLoop(QueueConfig.Matchmaking.TickInterval, tick)
	if Deployment.IsLobbyAndMatch() then
		spawnLoop(QueueConfig.Matchmaking.TicketPollInterval, pollTickets)
		spawnLoop(QueueConfig.Matchmaking.EntryRefresh, refreshEntries) -- (matchmaking 2026-10-20, C7)
	end
end""",
    ),
]
