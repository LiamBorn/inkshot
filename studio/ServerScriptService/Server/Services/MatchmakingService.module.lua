--!strict
--[[
	MatchmakingService — forms matches from queues (with bot fill and search expansion), runs custom
	/ private lobbies (room codes, host settings, teams, ready, start), and hands every match to
	MatchService:StartMatch(settings) per CONTRACTS.md — in this server (phase 1) or, in phase 2, on a
	reserved server of the match place (TeleportAdapter; mocked in Studio).

	Pieces (all specced): MatchFormer (pure formation), CustomLobbyCore (+ LobbyCodes, CodeRegistry,
	SettingsRules, Catalog), MatchPort (the only MatchService adapter; feature-detected so skeleton
	builds boot), Launcher (in-server / reserved-server), TeleportAdapter, MatchReconnect and
	MatchPlaceReceiver (phase 2). This unit wires them to remotes (RequestCustomLobbyAction ->
	CustomLobbyUpdated / MatchFound), Players, PartyService (ready interceptor) and QueueService
	(eligibility, playlist availability, wait estimate) and runs the formation loop.
	(matchmaking 2026-10-20, reference/matchmaking/build/CONTRACT.md) Phase 2 runs on reserved servers of THIS place
	(Deployment.Places = "Same"): a match server (Deployment.Role() == "Match") runs no formation, no ticket polls and
	no queue ("MatchServer"); its MatchPlaceReceiver starts the one match, sends strangers / quitters / failures back
	and everyone back at Resetting + ReturnDelay. A lobby server asks for a playlist's lease only while someone there
	searches it (C8), re-arms its searches every EntryRefresh (C7), reads all its match tickets in one call (D4) and
	sends each matched group MATCH FOUND! ("Found"), then TeleportDelay later "Joining" and the teleport through
	TeleportWatch (retries; a failed teleport searches again with the original start). Solo playlists launch alone
	(audit 2026-11-14, round 6: server_match#37) QueueConfig.Matchmaking.WatchAllTeleports (false = today): the custom-lobby
	teleport (tracked by the Launcher) and the reconnect teleport go through the watch too, and its "ToLobby" sends
	get the give-up timer (LobbyGiveUpTimer).
	from the player's own server. Arcade drop-in playlists (JoinInProgress) fill the open match servers first
	(OpenMatches: a late joiner's seat is claimed, its ticket is Late) and the match server admits only claimed late
	joiners, keeps its registry entry fresh and makes sure each one plays (a bot gives up its seat). In Studio the
	mock teleports play the whole trip in this server (StudioTrip), and a DevBridge drives it (State, Queue, Form,
	Skip, Arrive, Return, FailTeleport, FailReserve).
	(real players first 2026-11-06, reference/matchmaking/real_player_first/CHANGES.md) The Duels and the arcade cards
	wait up to QueueConfig RealPlayerWait (12 s) for another real player (MatchFormer.Form); an arcade search first
	drops into the lowest-scoring open match of its mode that has a real player (OpenMatches.pick: the match server
	keeps its score in the registry), and a late joiner takes a bot's seat on the team that is behind.
	(live audit 2026-11-06, reference/live_audit_2026-11-06) A match server closes its open-match entries in BindToClose and
	the drop-in skips entries their server stopped keeping (#7); custom-lobby actions are refused on match servers (1.4).
	Owner: Chat 21. Public API: Documentation/CONTRACTS.md §MatchmakingService (+ additive methods).
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local MatchPhases = require(ReplicatedStorage.Shared.Modes.MatchPhases) -- (audit 2026-11-12, modular) the phase sets' one owner
local RobloxEvents = require(game:GetService("ServerScriptService").Server.Services.AnalyticsService.RobloxEvents) -- (audit 2026-11-13, rules + scale) analytics
local MatchTypes = require(ReplicatedStorage.Shared.Types.Match)
local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Maid = require(ReplicatedStorage.Shared.Utilities.Maid)
local PlayerUtil = require(ReplicatedStorage.Shared.Utilities.PlayerUtil)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local MapService = require(script.Parent.MapService)
local MatchService = require(script.Parent.MatchService)
local ModeService = require(script.Parent.ModeService)
local PartyService = require(script.Parent.PartyService)
local QueueService = require(script.Parent.QueueService)
local SecurityService = require(script.Parent.SecurityService)
local Deployment = require(script.Parent.PartyService.SocialKit.Deployment)
local NetPort = require(script.Parent.PartyService.SocialKit.NetPort)
local SocialSchemas = require(script.Parent.PartyService.SocialKit.SocialSchemas)
local QueueTypes = require(script.Parent.QueueService.QueueTypes)
local Catalog = require(script.Catalog)
local CodeRegistry = require(script.CodeRegistry)
local CustomLobbyCore = require(script.CustomLobbyCore)
local Launcher = require(script.Launcher)
local MatchFormer = require(script.MatchFormer)
local MatchPlaceReceiver = require(script.MatchPlaceReceiver)
local MatchPort = require(script.MatchPort)
local MatchReconnect = require(script.MatchReconnect)
local QueueRules = require(script.QueueRules) -- (matchmaking 2026-10-20)
local TeleportAdapter = require(script.TeleportAdapter)
local TeleportWatch = require(script.TeleportWatch) -- (matchmaking 2026-10-20)
local OpenMatches = require(script.OpenMatches) -- (matchmaking 2026-10-20)
local StudioTrip = require(script.StudioTrip) -- (matchmaking 2026-10-20)

type MatchSettings = MatchTypes.MatchSettings
type Playlist = QueueConfig.Playlist
type QueueEntry = QueueTypes.QueueEntry
type QueuePool = QueueTypes.QueuePool

export type Lobby = CustomLobbyCore.Lobby

export type MatchFormedInfo = {
	Source: "Queue" | "Custom",
	QueueId: string?,
	LobbyId: string?,
	MatchId: string,
	UserIds: { number },
	Settings: MatchSettings,
	Teleporting: boolean,
}

-- Seconds a lobby's match may look idle before the lobby reopens without a MatchEnded event.
local STALE_MATCH_GRACE = 30

local MatchmakingService = {
	Name = "MatchmakingService",
	Dependencies = { "QueueService", "PartyService", "MatchService", "ModeService", "MapService", "SecurityService" },

	MatchFormed = Signal.new() :: Signal.Signal<MatchFormedInfo>,
	CustomLobbyChanged = Signal.new() :: Signal.Signal<string>,
}

local log = Log.new("MatchmakingService")
local net = NetPort.live(log)
local maid = Maid.new()
local catalog: Catalog.Catalog? = nil
local lobbies: CustomLobbyCore.CustomLobbyCore? = nil
local matchPort: MatchPort.MatchPort? = nil
local launcher: Launcher.Launcher? = nil
local pool: QueuePool? = nil
local teleport: TeleportAdapter.TeleportAdapter? = nil
local reconnect: MatchReconnect.MatchReconnect? = nil
local codes: CodeRegistry.CodeRegistry? = nil
local rng = Random.new()
local inMatch: { [number]: string } = {} -- phase 1: UserId -> MatchId of a match we launched here
local backoff: { [string]: number } = {} -- QueueId -> server time before which we do not retry
local lastMapByQueue: { [string]: string } = {}
local lastLaunchAt = -math.huge
local running = false
local usingOverride = false
local activeReceiver: MatchPlaceReceiver.MatchPlaceReceiver? = nil -- (matchmaking 2026-10-20) a match server's
-- (matchmaking 2026-10-20) the teleports in flight (phase 2), the playlist leases, the searches' re-arm misses and the
-- solo launches running
local watch: TeleportWatch.TeleportWatch? = nil
type LeaseState = { Held: boolean, NextTry: number, RenewAt: number }
local leases: { [string]: LeaseState } = {}
local refreshMisses: { [string]: number } = {}
local soloLaunching: { [string]: boolean } = {}
local openMatches: OpenMatches.OpenMatchesRegistry? = nil -- (matchmaking 2026-10-20) phase 2: the arcade registry
local studioTrip: StudioTrip.StudioTrip? = nil -- (matchmaking 2026-10-20) Studio: the mock teleports' trip
-- (PartyUI r2 2026-11-08, D10, review) the parties the registry still lists as claiming seats here (the last Keep's Parties)
local claimedParties: { [string]: any }? = nil

local function serverNow(): number
	return workspace:GetServerTimeNow()
end

local function getLobbies(): CustomLobbyCore.CustomLobbyCore
	local current = lobbies
	if current == nil then
		error("MatchmakingService is not initialised (Init has not run)", 3)
	end
	return current
end

local function getPort(): MatchPort.MatchPort
	return matchPort :: MatchPort.MatchPort
end

local function getLauncher(): Launcher.Launcher
	return launcher :: Launcher.Launcher
end

local function assertPlayer(player: any, method: string)
	if typeof(player) ~= "Instance" or not (player :: Instance):IsA("Player") then
		error(string.format("MatchmakingService:%s: player must be a Player", method), 3)
	end
end

local function report(player: Player?, category: string, severity, detail: string?)
	SecurityService:ReportViolation(player, category, severity, detail)
end

-- (Chat 44) Custom-lobby actions still accepted while the wave H rotation runs: they only shrink or close a
-- lobby that already exists (one made while the rotation was off).
local LOBBY_ACTIONS_DURING_ROTATION: { [string]: boolean } = { Leave = true, Close = true }
-- (audit 2026-11-13, decision 7 / server_match#10) with reserved-server launches the rotation does not stop custom lobbies,
-- but a player still deployed in this server's round may not create, join or start one (a launch would pull them out).
local LOBBY_ACTIONS_IN_ROUND: { [string]: boolean } = { Create = true, Join = true, Start = true }

--[[
	(Chat 44) The wave H rotation runs this server's rounds (MatchService's roster policy names its Owner):
	queue searches and custom lobbies are refused ("RotationRunning"), so a crafted request in the idle gap
	between two rounds can never start a match of its own. Nothing changes while the rotation is off.
]]
local function rotationRuns(): boolean
	local port = matchPort
	return port ~= nil and port:IsReserved()
end

local function userIdsOf(players: { Player }): { number }
	local ids: { number } = {}
	for _, player in players do
		table.insert(ids, player.UserId)
	end
	return ids
end

------------------------------------------------------------------------------------------------
-- Match lifecycle
------------------------------------------------------------------------------------------------

local function onMatchEnded(matchId: string?, _results: any)
	getLobbies():OnMatchEnded(matchId)
	for userId, id in inMatch do
		if matchId == nil or id == matchId then
			inMatch[userId] = nil
		end
	end
end

local function buildLauncher(port: MatchPort.MatchPort): Launcher.Launcher
	if Deployment.IsLobbyAndMatch() then
		return Launcher.reservedServer({
			Teleport = teleport :: TeleportAdapter.TeleportAdapter,
			Store = Deployment.GetMemoryStore(),
			MatchPlaceId = Deployment.GetMatchPlaceId(), -- (matchmaking 2026-10-20) Places "Same": this place
			RecordTtl = QueueConfig.Matchmaking.MatchRecordTtl,
			Now = serverNow,
			Log = log,
			-- (audit 2026-11-14, round 6: server_match#37) the custom-lobby teleport is tracked by the watch (built before this in Init)
			Watch = if QueueConfig.Matchmaking.WatchAllTeleports == true then watch else nil,
		})
	end
	return Launcher.inServer(port)
end

-- (Re)builds the MatchService adapter around `service` (the real MatchService or a Studio fake).
local function attachMatchService(service: any)
	local previous = matchPort
	if previous then
		previous:Destroy()
	end
	local port = MatchPort.fromService(service, log)
	matchPort = port
	launcher = buildLauncher(port)
	port:OnMatchEnded(onMatchEnded)
end

local function launchCustom(lobby: Lobby, settings: MatchSettings, players: { Player }): (boolean, string?, boolean?)
	local current = getLauncher()
	local can, reason = current:CanLaunch()
	if not can then
		return false, reason, nil
	end
	local userIds = userIdsOf(players)
	local ok, result, why = current:Launch({
		Kind = "Custom",
		MatchId = HttpService:GenerateGUID(false),
		Settings = settings,
		UserIds = userIds,
		Players = players,
	})
	if not ok or result == nil then
		return false, why or "LaunchFailed", nil
	end
	local now = serverNow()
	if result.Teleporting then
		local registry = reconnect
		if registry and result.PlaceId and result.AccessCode then
			local info = { MatchId = result.MatchId, PlaceId = result.PlaceId :: number, AccessCode = result.AccessCode :: string }
			task.spawn(function()
				registry:RememberAsync(userIds, info)
			end)
		end
	else
		for _, userId in userIds do
			inMatch[userId] = result.MatchId
		end
		lastLaunchAt = now
	end
	MatchmakingService.MatchFormed:Fire({
		Source = "Custom",
		QueueId = nil,
		LobbyId = lobby.Id,
		MatchId = result.MatchId,
		UserIds = userIds,
		Settings = settings,
		Teleporting = result.Teleporting,
	})
	return true, result.MatchId, result.Teleporting
end

------------------------------------------------------------------------------------------------
-- Queue formation
------------------------------------------------------------------------------------------------

local function pickMap(playlist: Playlist): string?
	local modeId = playlist.ModeId
	if modeId == nil then
		return nil
	end
	local candidates: { string } = {}
	if playlist.MapPool then
		local supported = (catalog :: Catalog.Catalog).GetMapsForMode(modeId)
		for _, mapId in playlist.MapPool do
			if table.find(supported, mapId) then
				table.insert(candidates, mapId)
			end
		end
	end
	if #candidates == 0 then
		-- (matchmaking 2026-10-20) no pool, or none of the pool's maps is in the place (yet: the Duels' starter maps):
		-- the mode's quick-play maps, so a missing map never stops a launch
		candidates = (catalog :: Catalog.Catalog).GetQuickPlayMaps(modeId)
	end
	return MatchFormer.PickMap(candidates, rng, lastMapByQueue[playlist.Id])
end

local function launchPlan(plan: MatchFormer.Plan, playlist: Playlist, now: number): boolean
	local currentPool = pool :: QueuePool
	local current = getLauncher()
	local mapId = pickMap(playlist)
	if mapId == nil then
		backoff[plan.QueueId] = now + QueueConfig.Matchmaking.LaunchRetryDelay
		log:Warn("no map available for %s", plan.QueueId)
		return false
	end
	local settings =
		MatchFormer.BuildSettings(plan, mapId, playlist, playlist.TimeOfDay or QueueConfig.Matchmaking.DefaultTimeOfDay)
	local valid, problem = (catalog :: Catalog.Catalog).ValidateSettings(settings)
	if not valid then
		backoff[plan.QueueId] = now + QueueConfig.Matchmaking.LaunchRetryDelay
		log:Warn("settings for %s refused: %s", plan.QueueId, tostring(problem))
		return false
	end
	local token = HttpService:GenerateGUID(false)
	if not currentPool:Claim(plan.QueueId, plan.EntryIds, token) then
		return false
	end

	local localPlayers: { Player } = {}
	if current.Kind == "InServer" then
		-- Every matched player must still be here and still searching in the claimed entry.
		for _, entry in plan.Entries do
			for _, userId in entry.UserIds do
				local player = Players:GetPlayerByUserId(userId)
				local searching = QueueService:GetEntryOf(userId)
				if player == nil or searching == nil or searching.EntryId ~= entry.EntryId then
					currentPool:Release(plan.QueueId, plan.EntryIds, token)
					return false
				end
				table.insert(localPlayers, player)
			end
		end
	end

	-- (PartyUI r2 2026-11-08, D9 / D10) the match's parties: the record names them (one team, the trip back together)
	local parties: { any } = {}
	for _, entry in plan.Entries do
		if entry.PartyId ~= nil and #entry.UserIds >= 2 then
			table.insert(parties, { Id = entry.PartyId, Leader = entry.LeaderUserId, Members = table.clone(entry.UserIds) })
		end
	end
	local ok, result, reason = current:Launch({
		Kind = "Queue",
		MatchId = token,
		Settings = settings,
		UserIds = plan.UserIds,
		Players = localPlayers,
		QueueId = plan.QueueId, -- (matchmaking 2026-10-20) the match server's record names its playlist and seats
		Seats = plan.MaxPlayers,
		Parties = if #parties > 0 then parties else nil,
	})
	if not ok or result == nil then
		currentPool:Release(plan.QueueId, plan.EntryIds, token)
		backoff[plan.QueueId] = now + QueueConfig.Matchmaking.LaunchRetryDelay
		log:Warn("launch for %s failed: %s", plan.QueueId, tostring(reason))
		RobloxEvents.launchFailed(plan.QueueId, tostring(reason)) -- (audit 2026-11-13, rules + scale)
		return false
	end
	currentPool:Remove(plan.QueueId, plan.EntryIds)
	lastMapByQueue[plan.QueueId] = mapId

	if not result.Teleporting then
		QueueService:MarkFound(plan.EntryIds, { MatchId = result.MatchId, Teleporting = false })
		net:FireList("MatchFound", localPlayers, {
			MatchId = result.MatchId,
			ModeId = settings.ModeId,
			MapId = settings.MapId,
			Teleporting = false,
			QueueId = plan.QueueId, -- (matchmaking 2026-10-20, additive)
			TeamSize = settings.TeamSize,
		})
		for _, userId in plan.UserIds do
			inMatch[userId] = result.MatchId
		end
		lastLaunchAt = now
		for _, entry in plan.Entries do
			if entry.PartyId then
				PartyService:ResetReady(entry.PartyId)
			end
		end
	else
		-- Phase 2: players are spread over lobby servers; each server teleports its own players. (matchmaking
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
		end
		-- (matchmaking 2026-10-20, Arcade) a drop-in match takes late joiners from now on, before its server even booted;
		-- the match server keeps the entry fresh once its match runs
		local registry = openMatches
		if registry ~= nil and playlist.JoinInProgress == true and type(result.PrivateServerId) == "string" then
			local cap = MatchFormer.HumanCap(playlist)
			registry:Publish({
				MatchId = result.MatchId,
				QueueId = plan.QueueId,
				PrivateServerId = result.PrivateServerId :: string,
				PlaceId = result.PlaceId or 0,
				AccessCode = result.AccessCode or "",
				ModeId = settings.ModeId,
				MapId = settings.MapId,
				TeamSize = settings.TeamSize,
				MaxHumans = cap,
				Humans = table.clone(plan.UserIds),
				Admitted = {},
				Open = plan.HumanCount < cap,
				EndsAt = nil,
				UpdatedAt = now,
				Score = 0, -- (real players first 2026-11-06) a new match: nothing scored yet
				ScoreTotal = 0,
			}, QueueConfig.Matchmaking.RosterWait + QueueConfig.Matchmaking.OpenMatchTtl)
		end
	end
	log:Info(
		"match %s formed for %s: %d human(s) on %d side(s) (%s, oldest search %.1f s), %d bot slot(s), map %s",
		result.MatchId,
		plan.QueueId,
		plan.HumanCount,
		plan.Sides or 0,
		if (plan.Sides or 0) >= 2 then "vs a real player" else "vs bots", -- (real players first 2026-11-06)
		plan.OldestWait,
		plan.BotSlots,
		mapId
	)
	MatchmakingService.MatchFormed:Fire({
		Source = "Queue",
		QueueId = plan.QueueId,
		LobbyId = nil,
		MatchId = result.MatchId,
		UserIds = table.clone(plan.UserIds),
		Settings = settings,
		Teleporting = result.Teleporting,
	})
	return true
end

--[[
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

-- (audit 2026-11-14, round 8: Regions) MatchFormer.Form's region rules: QueueConfig.Matchmaking.RegionFirst (nil = off,
-- today: regions are ignored)
local function regionRules(): MatchFormer.RegionRules?
	local settings = QueueConfig.Matchmaking
	if settings.RegionFirst ~= true then
		return nil
	end
	return { WidenAfter = settings.RegionWidenAfter }
end

-- One formation pass over every playlist. Returns the number of matches launched.
local function formationPass(now: number): number
	local current = getLauncher()
	if not current:CanLaunch() then
		return 0
	end
	local currentPool = pool :: QueuePool
	type Candidate = { Playlist: Playlist, Entries: { QueueEntry } }
	local candidates: { Candidate } = {}
	local studio = RunService:IsStudio()
	for queueId, playlist in QueueConfig.Playlists do
		local retryAt = backoff[queueId]
		local offered = MatchFormer.Forms(playlist, studio) -- (Chat 28) ranked: RankedService forms them
		if offered and (retryAt == nil or retryAt <= now) and holdsLease(queueId, now) then
			local entries = currentPool:Snapshot(queueId, QueueConfig.Matchmaking.MaxEntriesPerPass)
			if #entries > 0 then
				table.insert(candidates, { Playlist = playlist, Entries = entries })
			else
				releaseIfIdle(queueId)
			end
		end
	end
	-- Longest-waiting playlist first, so one busy playlist cannot starve the others.
	table.sort(candidates, function(a: Candidate, b: Candidate): boolean
		return a.Entries[1].EnqueuedAt < b.Entries[1].EnqueuedAt
	end)
	local launched = 0
	for _, candidate in candidates do
		-- (matchmaking 2026-10-20, Arcade) a drop-in playlist's searchers go into its open match servers first
		local entries = candidate.Entries
		local registry = openMatches
		if registry ~= nil and candidate.Playlist.JoinInProgress == true and currentPool.Kind == "MemoryStore" then
			local placements
			entries, placements = OpenMatches.placeLate({
				Registry = registry,
				Pool = currentPool,
				QueueId = candidate.Playlist.Id,
				Entries = entries,
				Now = now,
				AdmitTtl = QueueConfig.Matchmaking.OpenMatchAdmitTtl,
				NewToken = function(): string
					return HttpService:GenerateGUID(false)
				end,
				Log = log,
				-- (live audit 2026-11-06 #7) a match server that stopped keeping its entry is probably gone
				StaleAfter = 2 * QueueConfig.Matchmaking.OpenMatchRefresh,
			})
			for _, placement in placements do
				log:Info("search %s joins arcade match %s in progress", placement.EntryId, placement.MatchId)
			end
		end
		-- (audit 2026-11-14, round 8: Regions) region-first: regionRules() (nil while RegionFirst is off)
		local plan = if #entries > 0 then MatchFormer.Form(candidate.Playlist, entries, now, regionRules()) else nil
		if plan and launchPlan(plan, candidate.Playlist, now) then
			launched += 1
			if current.Kind == "InServer" then
				break -- one match per server in phase 1
			end
		end
	end
	return launched
end

-- (matchmaking 2026-10-20) This server's players matched together for one match server.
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
	RobloxEvents.teleportFailed(player, reason, pending.QueueId, true) -- (audit 2026-11-13, rules + scale)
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
			RobloxEvents.teleportFailed(player, failure or "LaunchFailed", playlist.Id, true) -- (audit 2026-11-13, rules + scale)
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
end

local function tick()
	local now = serverNow()
	local current = getLobbies()
	current:Sweep()
	local port = getPort()
	current:ReopenStale(function(): boolean
		return port:IsIdle()
	end, STALE_MATCH_GRACE)
	-- Phase 1 safety net: an idle server has no running match, so nobody is "in a match".
	if next(inMatch) ~= nil and now - lastLaunchAt >= STALE_MATCH_GRACE and port:IsIdle() then
		table.clear(inMatch)
	end
	soloPass() -- (matchmaking 2026-10-20)
	formationPass(now)
	-- (audit 2026-11-13, round 4: server_match#36) the living lobbies' code claims, claimed again when due
	-- (spawned; never renames a lobby); last, so it can never hold up the passes above
	current:RefreshCodes()
end

local function spawnLoop(interval: number, step: () -> ())
	maid:Add(task.spawn(function()
		while true do
			task.wait(interval)
			local ok, err = xpcall(step :: any, debug.traceback)
			if not ok then
				log:Warn("loop step failed: %s", tostring(err))
			end
		end
	end))
end

------------------------------------------------------------------------------------------------
-- (matchmaking 2026-10-20) The match server
------------------------------------------------------------------------------------------------

-- A player counts as arrived once their save is loaded (DataService, read lazily: it is not one of this unit's
-- Dependencies). When it cannot answer, being here is enough.
local function profileLoaded(player: Player): boolean
	local ok, loaded = pcall(function(): boolean
		local DataService = require(script.Parent.DataService) :: any
		return DataService:IsLoaded(player) == true
	end)
	return if ok then loaded else true
end

--[[
	(PartyUI r2 2026-11-08, D10, reference/party_ui/build/r2/CONTRACT.md) A party dropping into a running TDM / CTF match
	lands on one team: the team of a member already placed, else the team with the fewest humans that fits it (ties: the
	lower score; MatchPlaceReceiver.lateTeam), recorded on the receiver (the arrival screen's team, a match not started
	yet, the next match's teams) and on MatchService (AssignLateTeam: its frozen TeamAssignments, and a member who already
	joined on their own moves there; CharacterService registers a joiner the moment they connect, before the match
	server can ask the registry who they are). Idempotent: every arrival and every registry Keep may call it (a party
	that claimed seats is placed at the next Keep, usually before it lands). Free-for-all (no teams): nothing.
]]
local function placeLateParty(party: any?)
	local receiver = activeReceiver
	if party == nil or receiver == nil or QueueConfig.Matchmaking.PartyDropInTogether ~= true then
		return
	end
	local record = receiver:GetRecord()
	local playlist = if record ~= nil and record.QueueId ~= nil then QueueConfig.Playlists[record.QueueId] else nil
	if record == nil or playlist == nil or (playlist.TeamCount or 0) < 1 then
		return
	end
	-- the running match's roster (empty before it starts); lateRows adds who is assigned but not on it yet
	local onRoster: { [number]: { number } } = {}
	local scores: { [number]: number } = {}
	local okRoster, roster = pcall(MatchService.GetRoster, MatchService)
	if okRoster and type(roster) == "table" then
		for rosterTeam, members in roster do
			local humans: { number } = {}
			for _, member in members do
				local memberPlayer: any = member.Player
				if member.Kind == "Player" and memberPlayer ~= nil then
					table.insert(humans, memberPlayer.UserId)
				end
			end
			onRoster[rosterTeam] = humans
			local okScore, score = pcall(MatchService.GetTeamScore, MatchService, rosterTeam)
			scores[rosterTeam] = if okScore and type(score) == "number" then score else 0
		end
	end
	local assignments = record.Settings.TeamAssignments
	local rows = MatchPlaceReceiver.lateRows(playlist.TeamCount, onRoster, scores, assignments, claimedParties, function(userId: number): boolean
		return Players:GetPlayerByUserId(userId) ~= nil
	end)
	local teamId = MatchPlaceReceiver.lateTeam(party.Members, rows, assignments)
	if teamId == nil then
		return
	end
	local settled = assignments ~= nil
	if assignments ~= nil then
		for _, userId in party.Members do
			if assignments[userId] ~= teamId then
				settled = false
				break
			end
		end
	end
	if settled then
		return
	end
	receiver:AssignLateTeam(party.Members, teamId)
	local ok, assigned, why = pcall(MatchService.AssignLateTeam, MatchService, party.Members, teamId)
	log:Info("party %s drops in on team %d: %s %s", tostring(party.Id), teamId, tostring(ok and assigned), tostring(if ok then why else assigned))
end

--[[
	(matchmaking 2026-10-20, Arcade) A late joiner plays: MatchService admits a joiner on its own while the roster has
	room (BotService makes room in a full bot-filled match). If it did not, a match bot of the fullest team leaves and
	AddParticipant takes the joiner in. The Player's MatchTeamId follows its team (the arrival screen's ink).
]]
local function ensureInMatch(player: Player, party: any?)
	-- (PartyUI r2 2026-11-08, D10) first: a member already in the match moves, the others land there (never fatal: a
	-- problem here must not turn an admitted seat into a refusal)
	local placedOk, placeProblem = pcall(placeLateParty, party)
	if not placedOk then
		log:Warn("late party %s: no team: %s", tostring(if party ~= nil then party.Id else nil), tostring(placeProblem))
	end
	task.spawn(function()
		local deadline = os.clock() + 15
		local id: number? = nil
		while os.clock() < deadline and player.Parent ~= nil do
			local value = player:GetAttribute(Keys.PlayerAttributes.CombatantId)
			if type(value) == "number" then
				id = value
				break
			end
			task.wait(0.25)
		end
		if id == nil then
			return
		end
		task.wait(0.5) -- MatchService / BotService see the new combatant first
		local port = getPort()
		if not port:IsInMatch(id) then
			local ok, reason = port:AddParticipant(id, nil)
			if not ok and reason == "Full" then
				local freed = pcall(function()
					local BotService = require(script.Parent.BotService) :: any
					-- (real players first 2026-11-06) the same pick as BotService's: the largest team, ties: the team
					-- that is behind (FillPlan.SeatToFree), so the late joiner fills the losing side
					local FillPlan = require(script.Parent.Parent.Bots.FillPlan) :: any
					local counts: { [number]: number } = {}
					local scores: { [number]: number } = {}
					local seats: { any } = {}
					for teamId, members in MatchService:GetRoster() do
						counts[teamId] = #members
						local okScore, score = pcall(MatchService.GetTeamScore, MatchService, teamId)
						scores[teamId] = if okScore and type(score) == "number" then score else 0
						for _, member in members do
							if member.Kind == "Bot" then
								table.insert(seats, { Id = member.Id, TeamId = teamId })
							end
						end
					end
					-- (PartyUI r2 2026-11-08, D10) a joiner with an assigned team (a party dropping in): a bot of that team
					if QueueConfig.Matchmaking.PartyDropInTogether == true then
						local settings = MatchService:GetMatchSettings()
						local assignments = if settings ~= nil then settings.TeamAssignments else nil
						local assigned = if assignments ~= nil then assignments[player.UserId] else nil
						if assigned ~= nil then
							local onTeam: { any } = {}
							for _, seat in seats do
								if seat.TeamId == assigned then
									table.insert(onTeam, seat)
								end
							end
							if #onTeam > 0 then
								seats = onTeam
							end
						end
					end
					local seat = FillPlan.SeatToFree(seats, counts, scores)
					if seat ~= nil then
						BotService:RemoveBot(seat)
					end
				end)
				if freed then
					ok, reason = port:AddParticipant(id, nil)
				end
			end
			log:Info("late joiner %d: AddParticipant %s %s", player.UserId, tostring(ok), tostring(reason))
		end
		local combatants = ReplicatedStorage:FindFirstChild(Keys.Instances.CombatantsFolder)
		local record = if combatants then combatants:FindFirstChild(tostring(id)) else nil
		local teamId = if record then record:GetAttribute(Keys.CombatantAttributes.TeamId) else nil
		if type(teamId) == "number" and player.Parent ~= nil then
			player:SetAttribute(Keys.MatchmakingAttributes.MatchTeamId, teamId)
		end
	end)
end

-- (matchmaking 2026-10-20, Arcade) An arriving player the record does not name may stay only with a seat claimed in
-- the arcade registry (a late joiner); they then play (ensureInMatch).
local function admitLate(player: Player, record: MatchPlaceReceiver.MatchRecord, privateServerId: string): boolean
	local registry = openMatches
	local queueId = record.QueueId
	local playlist = if queueId ~= nil then QueueConfig.Playlists[queueId] else nil
	if registry == nil or queueId == nil or playlist == nil or playlist.JoinInProgress ~= true then
		return false
	end
	local admitted, party = registry:IsAdmitted(queueId, privateServerId, player.UserId)
	if not admitted then
		return false
	end
	-- (PartyUI r2 2026-11-08, D9 / D10) a party claimed this seat: the receiver keeps it (the trip back, the next match) and
	-- it lands on one team (ensureInMatch -> placeLateParty, off with PartyDropInTogether = false)
	local receiver = activeReceiver
	if party ~= nil and receiver ~= nil then
		receiver:AddParty(party)
	end
	ensureInMatch(player, party)
	return true
end

--[[
	(matchmaking 2026-10-20, Arcade) The match server keeps its registry entry fresh every OpenMatchRefresh s: the humans
	here, open while it has room and more than OpenMatchMinTimeLeft s left; the entry goes once the match is over.
]]
local function keepOpenMatch(record: MatchPlaceReceiver.MatchRecord, privateServerId: string, owner: any)
	local registry = openMatches
	local queueId = record.QueueId
	local playlist = if queueId ~= nil then QueueConfig.Playlists[queueId] else nil
	if registry == nil or queueId == nil or playlist == nil or playlist.JoinInProgress ~= true then
		return
	end
	local settings = QueueConfig.Matchmaking
	local port = getPort()
	claimedParties = nil -- (PartyUI r2 2026-11-08, review) a new keeper starts clean
	maid:Add(task.spawn(function()
		local seenLive = false
		while true do
			local phase = port:GetPhase()
			local live = MatchPhases.IsUnderway(phase) -- (audit 2026-11-12, modular) Loading .. FinalPhase
			seenLive = seenLive or live
			if (seenLive and not live) or activeReceiver ~= owner then
				registry:Close(queueId, privateServerId) -- Ended / Results / Resetting / idle: over
				return
			end
			local humans: { number } = {}
			local receiver = activeReceiver
			for _, player in Players:GetPlayers() do
				if receiver ~= nil and receiver:IsMember(player.UserId) then
					table.insert(humans, player.UserId)
				end
			end
			local remaining = port:GetTimeRemaining()
			local timeLeft = remaining == nil or remaining <= 0 or remaining > settings.OpenMatchMinTimeLeft
			-- (real players first 2026-11-06) the score: searchers go to the lowest-scoring open match (feature-detected)
			local score: number?, scoreTotal: number? = nil, nil
			local getScores = (port :: any).GetScores
			if type(getScores) == "function" then
				local okScores, top, total = pcall(getScores, port)
				if okScores then
					score, scoreTotal = top, total
				end
			end
			local kept = registry:Keep(queueId, privateServerId, {
				Humans = humans,
				Open = live and timeLeft,
				EndsAt = if remaining ~= nil and remaining > 0 then serverNow() + remaining else nil,
				Score = score,
				ScoreTotal = scoreTotal,
			})
			-- (PartyUI r2 2026-11-08, D9 / D10) a party that claimed seats is placed now, before it lands (a joiner is admitted
			-- the moment they connect: this keeps most parties from having to be moved at all)
			local parties = if kept ~= nil then kept.Parties else nil
			if kept ~= nil then
				claimedParties = parties -- (review) placeLateParty counts these as still coming; a no-show drops off with Keep
			end
			if parties ~= nil and receiver ~= nil then
				for partyId, seats in parties do
					local party = { Id = partyId, Leader = seats.Leader, Members = seats.Members }
					receiver:AddParty(party)
					local placedOk, placeProblem = pcall(placeLateParty, party)
					if not placedOk then
						log:Warn("late party %s: no team yet: %s", tostring(partyId), tostring(placeProblem))
					end
				end
			end
			task.wait(settings.OpenMatchRefresh)
		end
	end))
end

--[[
	A match server's receiver (the Studio trip's too, on the mock store), wired to MatchService (phases, quits, the end)
	and Players; Run is spawned. Its handlers run in their own threads: they teleport (yield), and MatchService fires
	its signals from inside phase transitions.
]]
local function startReceiver(store: any, privateServerId: string): MatchPlaceReceiver.MatchPlaceReceiver
	local receiver = MatchPlaceReceiver.new({
		Store = store,
		PrivateServerId = privateServerId,
		Port = getPort(),
		Teleport = teleport :: TeleportAdapter.TeleportAdapter,
		Reconnect = reconnect,
		LobbyPlaceId = Deployment.GetLobbyPlaceId(),
		RosterWait = QueueConfig.Matchmaking.RosterWait,
		ReturnDelay = QueueConfig.Matchmaking.ReturnDelay,
		-- the arrival screen's opening loadout frame: Intro no sooner than formation + PrematchHold (Loading stretched)
		PrematchHold = QueueConfig.Matchmaking.PrematchHold,
		PrematchHoldMax = QueueConfig.Matchmaking.PrematchHoldMax,
		-- (2026-11-08) the round's countdown once everyone has loaded in
		RoundCountdown = QueueConfig.Matchmaking.RoundCountdown,
		RoundCountdownWait = QueueConfig.Matchmaking.RoundCountdownWait,
		RoundCountdownLead = QueueConfig.Matchmaking.RoundCountdownLead,
		Now = serverNow,
		GetPlayers = function(): { Player }
			return Players:GetPlayers()
		end,
		IsReady = profileLoaded,
		-- (matchmaking 2026-10-20, Arcade) late joiners with a claimed seat; the registry entry kept fresh once it runs
		-- (audit 2026-11-13, round 4: server_match#7) keyed by the record's ReservedServerId when it has one (the GUID the
		-- lobby listed the entry under; this server's PrivateServerId may not be it), else the PrivateServerId as before
		Admit = function(player: Player, record: MatchPlaceReceiver.MatchRecord): boolean
			return admitLate(player, record, record.ReservedServerId or privateServerId)
		end,
		OnStarted = function(record: MatchPlaceReceiver.MatchRecord)
			keepOpenMatch(record, record.ReservedServerId or privateServerId, activeReceiver)
		end,
		-- (matchmaking 2026-10-20) back to a lobby through TeleportWatch ("ToLobby": retried until it works)
		SendToLobby = function(players: { Player }, data: any)
			local current = watch
			if current ~= nil then
				current:Send({ Kind = "ToLobby", Players = players, PlaceId = Deployment.GetLobbyPlaceId(), Data = data })
			end
		end,
		Log = log,
	})
	activeReceiver = receiver
	-- (matchmaking 2026-10-20) a receiver that is no longer the active one (a finished Studio trip) goes quiet
	local function current(): boolean
		return activeReceiver == receiver
	end
	-- (bug batch 2026-11-06, join loop) the server closes (e.g. its last human left mid-match): every member's reconnect
	-- record goes, or a lobby keeps sending them to a new, empty instance of this reserved server (NoMatchRecord)
	if game:GetService("RunService"):IsRunning() then -- never from an Edit-mode spec
		local bound, bindProblem = pcall(function()
			game:BindToClose(function()
				if current() then
					local ok, problem = pcall(receiver.HandleMatchEnded, receiver, nil)
					if not ok then
						log:Warn("reconnect records not forgotten at close: %s", tostring(problem))
					end
					-- (live audit 2026-11-06 #7) and its open-match entry goes at once: else it stays listed up to OpenMatchTtl
					-- and searchers are sent into a fresh, empty instance (NoMatchRecord). Every arcade playlist: a vote
					-- server's entry follows the winning mode (MatchPlaceReceiver). Close never throws (it logs).
					local registry = openMatches
					if registry ~= nil then
						-- (audit 2026-11-13, round 4: server_match#7) the key the entry lives under (Admit / OnStarted's)
						local held = receiver:GetRecord()
						local key = (if held ~= nil then held.ReservedServerId else nil) or privateServerId
						for queueId, playlist in QueueConfig.Playlists do
							if playlist.JoinInProgress == true then
								registry:Close(queueId, key)
							end
						end
					end
				end
			end)
		end)
		if not bound then
			log:Warn("no BindToClose for the reconnect records: %s", tostring(bindProblem))
		end
	end
	local port = getPort()
	port:OnMatchEnded(function(matchId: string?)
		if current() then
			task.spawn(receiver.HandleMatchEnded, receiver, matchId)
		end
	end)
	port:OnPhaseChanged(function(newPhase: string, oldPhase: string?)
		if current() then
			task.spawn(receiver.HandlePhaseChanged, receiver, newPhase, oldPhase)
		end
	end)
	port:OnParticipantLeft(function(info: any)
		if current() then
			task.spawn(receiver.HandleParticipantLeft, receiver, info)
		end
	end)
	maid:Add(Players.PlayerAdded:Connect(function(player: Player)
		if current() then
			receiver:HandlePlayerAdded(player)
		end
	end))
	maid:Add(Players.PlayerRemoving:Connect(function(player: Player)
		if current() then
			receiver:HandlePlayerRemoving(player)
		end
	end))
	maid:Add(task.spawn(function()
		local ok, reason = receiver:Run()
		if not ok then
			log:Warn("match place start failed: %s", tostring(reason))
		end
	end))
	return receiver
end

------------------------------------------------------------------------------------------------
-- (matchmaking 2026-10-20, BACKEND §F) Studio: the trip and the DevBridge
------------------------------------------------------------------------------------------------

local ROSTER_ATTRIBUTES = {
	Keys.MatchmakingAttributes.MatchQueueId,
	Keys.MatchmakingAttributes.MatchTeamSize,
	Keys.MatchmakingAttributes.MatchSize,
	Keys.MatchmakingAttributes.MatchBots,
	Keys.MatchmakingAttributes.MatchRosterExpected,
	Keys.MatchmakingAttributes.MatchRosterReady,
	Keys.MatchmakingAttributes.RoundCountdown, -- (2026-11-08)
}

-- The Studio trip: this server plays a match server ("Match") or is a lobby again.
local function setRole(role: "Lobby" | "Match")
	Deployment.SetRoleOverride(if role == "Match" then "Match" else nil)
	ReplicatedStorage:SetAttribute(Keys.MatchmakingAttributes.ServerRole, role)
end

-- The Studio trip ended: its receiver goes quiet and its roster attributes go. A trip match still running (a manual
-- Return) is abandoned first, so the stretched Loading (PrematchHold) can be cleared before the rotation's next round.
local function stopReceiver()
	activeReceiver = nil
	local port = getPort()
	if not port:IsIdle() then
		pcall(function()
			MatchService:AbortMatch("StudioTrip")
		end)
	end
	port:SetPhaseDurations(nil)
	for _, name in ROSTER_ATTRIBUTES do
		ReplicatedStorage:SetAttribute(name, nil)
	end
	for _, player in Players:GetPlayers() do
		player:SetAttribute(Keys.MatchmakingAttributes.MatchTeamId, nil)
	end
end

local function devState(): { [string]: any }
	local searches: { [string]: { any } } = {}
	for queueId in QueueConfig.Playlists do
		for _, entry in QueueService:GetEntries(queueId) do
			local list = searches[queueId] or {}
			table.insert(list, { EntryId = entry.EntryId, UserIds = table.clone(entry.UserIds), EnqueuedAt = entry.EnqueuedAt })
			searches[queueId] = list
		end
	end
	local held: { [string]: boolean } = {}
	for queueId, state in leases do
		held[queueId] = state.Held
	end
	local mock = teleport :: any
	local receiver = activeReceiver
	local trip = studioTrip
	return {
		Mode = QueueConfig.Deployment.Mode,
		Role = Deployment.Role(),
		ServerRole = ReplicatedStorage:GetAttribute(Keys.MatchmakingAttributes.ServerRole),
		Searches = searches,
		Leases = held,
		TeleportsPending = if watch then (watch :: TeleportWatch.TeleportWatch):Count() else 0,
		Trip = if trip then trip:GetState() else nil,
		Receiver = if receiver then receiver:GetState() else nil,
		Mock = if mock ~= nil and mock.IsMock
			then {
				Reservations = #mock.Reservations,
				Teleports = #mock.Teleports,
				LastTeleport = mock.Teleports[#mock.Teleports],
				FailTeleport = mock.FailTeleport,
				FailReserve = mock.FailReserve,
			}
			else nil,
	}
end

--[[
	Studio-only DevBridge (a BindableFunction child, like RotationService's), for the Studio playtests
	(reference/matchmaking/code_map/TESTING.md):
	  "State"                       what matchmaking sees (searches, leases, the trip, the receiver, the mock)
	  "Queue" { UserId?, QueueId }  a search as if the client asked (default the first player, Duels1v1)
	  "Form"                        one formation pass now
	  "Skip" { Seconds?, UserId? }  moves local searches' start back (default 20 s; the shared queue too)
	  "Arrive" { Hint? }            the clients play an arrival (no match): Notify MatchTrip Arrive
	  "Return" { Reason? }          ends the Studio trip now (or just tells the clients, without one)
	  "FailTeleport" { Reason? }    the mock's teleports fail with Reason (nil: they work again)
	  "FailReserve" { Reason? }     the mock's reservations fail with Reason (nil: they work again)
]]
local function createDevBridge()
	if not RunService:IsStudio() then
		return
	end
	local bridge = Instance.new("BindableFunction")
	bridge.Name = Keys.Instances.DevBridge
	bridge.OnInvoke = function(command: string, args: any): any
		local options = if type(args) == "table" then args else {}
		if command == "State" then
			return devState()
		elseif command == "Queue" then
			local player = if type(options.UserId) == "number"
				then Players:GetPlayerByUserId(options.UserId)
				else Players:GetPlayers()[1]
			if player == nil then
				return { Ok = false, Reason = "NoPlayer" }
			end
			local ok, reason = QueueService:Join(player, if type(options.QueueId) == "string" then options.QueueId else "Duels1v1")
			return { Ok = ok, Reason = reason }
		elseif command == "Form" then
			return { Launched = MatchmakingService:RunFormationPass() }
		elseif command == "Skip" then
			local seconds = if type(options.Seconds) == "number" then options.Seconds else 20
			local moved = 0
			for queueId in QueueConfig.Playlists do
				for _, entry in QueueService:GetEntries(queueId) do
					if options.UserId == nil or table.find(entry.UserIds, options.UserId) ~= nil then
						entry.EnqueuedAt -= seconds
						moved += 1
						if not entry.Solo then
							task.spawn(function()
								(pool :: QueuePool):Publish(entry)
							end)
						end
						for _, userId in entry.UserIds do
							QueueService:GetCore():PublishStatus(userId)
						end
					end
				end
			end
			return { Moved = moved }
		elseif command == "Arrive" then
			local trip = studioTrip
			local hint = options.Hint
				or {
					Kind = "Match",
					MatchId = "DEV",
					QueueId = "Duels1v1",
					ModeId = "Duel",
					MapId = "TidewaterPlaza",
					TeamSize = 1,
					SentAt = serverNow(),
				}
			if trip ~= nil then
				trip:Arrive(Players:GetPlayers(), hint)
			else
				net:FireList("Notify", Players:GetPlayers(), { Kind = "MatchTrip", Data = { Phase = "Arrive", Hint = hint } })
			end
			return { Ok = true }
		elseif command == "Return" then
			local reason = if type(options.Reason) == "string" then options.Reason else "Manual"
			local trip = studioTrip
			if trip ~= nil and trip:Return(reason) then
				return { Ok = true, Trip = true }
			end
			net:FireList("Notify", Players:GetPlayers(), {
				Kind = "MatchTrip",
				Data = { Phase = "Return", Hint = { Kind = "Return", Reason = reason } },
			})
			return { Ok = true, Trip = false }
		elseif command == "FailTeleport" or command == "FailReserve" then
			local mock = teleport :: any
			if mock == nil or not mock.IsMock then
				return { Ok = false, Reason = "NotMock" }
			end
			mock[command] = if type(options.Reason) == "string" then options.Reason else nil
			return { Ok = true, Value = mock[command] }
		end
		error("MatchmakingService DevBridge: unknown command " .. tostring(command), 2)
	end
	bridge.Parent = script
	maid:Add(bridge)
end

------------------------------------------------------------------------------------------------
-- Lifecycle
------------------------------------------------------------------------------------------------

function MatchmakingService:Init()
	pool = QueueService:GetPool()
	catalog = Catalog.new({
		ModeService = ModeService,
		MapService = MapService,
		ExtraModes = if RunService:IsStudio() then { "Dummy" } else nil,
	})

	if Deployment.IsLobbyAndMatch() then
		teleport = TeleportAdapter.default(log)
		-- (matchmaking 2026-10-20, BACKEND §F) Studio: a mock teleport plays the whole trip in this server
		if RunService:IsStudio() and (teleport :: any).IsMock == true then
			studioTrip = StudioTrip.wrap(teleport, {
				Suspend = function(): () -> ()
					local RotationService = require(script.Parent.RotationService) :: any
					local resume = RotationService:SuspendForTests()
					-- (2026-10-21) a paused rotation tells no client: drop the lobby round's clock, else the match HUD
					-- counts that round's RoundEndsAt instead of the trip match's (StudioTrip.pausedRotationState;
					-- feature-detected, so a partial push never throws)
					local paused = (StudioTrip :: any).pausedRotationState
					if type(paused) == "function" then
						for _, player in Players:GetPlayers() do
							local ok, state = pcall(RotationService.GetState, RotationService, player)
							if ok and type(state) == "table" then
								local deployed = player:GetAttribute(Keys.PlayerAttributes.Deployed) == true
								net:Fire("RotationStateChanged", player, paused(state, deployed))
							end
						end
					end
					return resume
				end,
				SetRole = setRole,
				Notify = function(players: { Player }, data: { [string]: any })
					net:FireList("Notify", players, { Kind = "MatchTrip", Data = data })
				end,
				StartReceiver = function(privateServerId: string): any
					return startReceiver(Deployment.GetMemoryStore(), privateServerId)
				end,
				StopReceiver = stopReceiver,
				Forget = function(player: Player)
					local current = watch
					if current ~= nil then
						current:Forget(player)
					end
				end,
				Log = log,
			})
		end
		-- (matchmaking 2026-10-20, D2) every matchmaking teleport goes through the watch (TeleportInitFailed retries)
		watch = TeleportWatch.new({
			Teleport = teleport :: TeleportAdapter.TeleportAdapter,
			Now = serverNow,
			Retries = QueueConfig.Matchmaking.TeleportRetries,
			RosterWait = QueueConfig.Matchmaking.RosterWait,
			OnRetry = function(players: { Player }, _pending: TeleportWatch.Pending, _reason: string)
				QueueService:SetJoining(userIdsOf(players), QueueConfig.Matchmaking.TeleportHold, "TeleportRetry")
				for _, retried in players do -- (audit 2026-11-13, rules + scale) a failed try, retried
					RobloxEvents.teleportFailed(retried, _reason, _pending.QueueId, false)
				end
			end,
			OnGiveUp = giveUpTeleport,
			LobbyGiveUpTimer = QueueConfig.Matchmaking.WatchAllTeleports == true, -- (audit 2026-11-14, round 6: server_match#37)
			Log = log,
		})
		-- (matchmaking 2026-10-20, Arcade) the open arcade match servers
		openMatches = OpenMatches.new({
			Store = Deployment.GetMemoryStore(),
			Now = serverNow,
			Ttl = QueueConfig.Matchmaking.OpenMatchTtl,
			AdmitTtl = QueueConfig.Matchmaking.OpenMatchAdmitTtl,
			Log = log,
		})
		maid:Add(TeleportService.TeleportInitFailed:Connect(function(player: Player, result: Enum.TeleportResult, message: string)
			local current = watch
			if current ~= nil then
				current:HandleInitFailed(player, result, message)
			end
		end))
		reconnect = MatchReconnect.new({
			Store = Deployment.GetMemoryStore(),
			Ttl = QueueConfig.Matchmaking.ReconnectTtl,
			Log = log,
		})
		codes = CodeRegistry.newMemoryStore({
			Store = Deployment.GetMemoryStore(),
			JobId = Deployment.GetJobId(),
			PlaceId = game.PlaceId,
			-- (audit 2026-11-13, round 4: server_match#36) was 43200 (12 h, never released at shutdown):
			-- a claim lives CLAIM_TTL, claimed again on the tick while its lobby lives, released at close and in Stop
			Ttl = CodeRegistry.CLAIM_TTL,
			Log = log,
		})
	else
		codes = CodeRegistry.newLocal()
	end
	attachMatchService(MatchService)

	local registry = codes :: CodeRegistry.CodeRegistry
	lobbies = CustomLobbyCore.new({
		Now = serverNow,
		Rng = rng,
		Catalog = catalog :: Catalog.Catalog,
		Codes = registry,
		Publish = function(player: Player, payload)
			net:Fire("CustomLobbyUpdated", player, payload)
		end,
		Launch = launchCustom,
		NotifyMatchFound = function(players: { Player }, payload)
			net:FireList("MatchFound", players, payload)
		end,
		BeforeJoin = function(player: Player)
			if QueueService:IsSearching(player.UserId) then
				QueueService:Leave(player)
			end
		end,
		Created = function(lobbyId: string)
			if registry.Kind == "MemoryStore" then
				-- Phase 2: claim the code across lobby servers (renames the lobby on a collision).
				task.spawn(function()
					getLobbies():ConfirmCodeAsync(lobbyId)
				end)
			end
		end,
		Closed = function(lobbyId: string)
			if registry.Kind == "MemoryStore" then
				task.spawn(registry.ReleaseAsync, registry, lobbyId)
			end
		end,
		Report = report,
		Changed = function(lobbyId: string)
			MatchmakingService.CustomLobbyChanged:Fire(lobbyId)
		end,
		Log = log,
	})

	maid:Add(net:On("RequestCustomLobbyAction", function(player: Player, payload: any)
		local action = if type(payload) == "table" then payload.Action else nil
		-- (live audit 2026-11-06, 1.4) a match server runs no custom lobbies (its lobby UI is off): only a crafted remote
		-- gets here, and a room started there would reserve another server and pull players out mid-match
		if Deployment.IsMatchServer() then
			report(player, "Lobby.Rejected", "Info", tostring(action) .. ": MatchServer")
			getLobbies():PublishTo(player)
			return
		end
		-- (audit 2026-11-13, decision 7 / server_match#10) the rotation refuses rooms only for in-server launches (the match
		-- would run in this server); a reserved-server launch starts it elsewhere, so only a deployed player is refused.
		local refusal: string? = nil
		if rotationRuns() and not (type(action) == "string" and LOBBY_ACTIONS_DURING_ROTATION[action]) then
			if getLauncher().Kind == "InServer" then
				refusal = "RotationRunning"
			elseif type(action) == "string" and LOBBY_ACTIONS_IN_ROUND[action] and player:GetAttribute(Keys.PlayerAttributes.Deployed) == true then
				refusal = "InRound"
			end
		end
		if refusal ~= nil then
			-- (Chat 44) refused like any lobby rejection: reported (Info) and the player's lobby state re-sent
			report(player, "Lobby.Rejected", "Info", tostring(action) .. ": " .. refusal)
			getLobbies():PublishTo(player)
			return
		end
		getLobbies():HandleAction(player, payload)
	end, SocialSchemas.CustomLobbyAction))

	-- (2026-11-08) a player's arrival screen revealed the match server's world: the round's countdown waits for everyone
	maid:Add(net:On("MatchLoadedIn", function(player: Player, _payload: any)
		local current = activeReceiver
		if current ~= nil then
			current:HandleLoadedIn(player)
		end
	end, SocialSchemas.LeaveQueue))

	PartyService:SetReadyInterceptor(function(player: Player, ready: boolean): boolean
		local current = getLobbies()
		if Deployment.IsMatchServer() or not current:IsInLobby(player.UserId) then -- (live audit 2026-11-06, 1.4)
			return false
		end
		local ok, reason = current:SetReady(player, ready)
		if not ok then
			report(player, "Lobby.Rejected", "Info", "SetReady: " .. tostring(reason))
			current:PublishTo(player)
		end
		return true
	end)

	-- (matchmaking 2026-10-20) QueueRules (pure, specced): + "InRound" for a player deployed in the lobby's round
	QueueService:SetEligibilityCheck(function(player: Player): (boolean, string?)
		return QueueRules.eligibility({
			InCustomLobby = getLobbies():IsInLobby(player.UserId),
			InMatch = inMatch[player.UserId] ~= nil,
			Deployed = player:GetAttribute(Keys.PlayerAttributes.Deployed) == true,
			RotationRuns = rotationRuns(),
		})
	end)

	-- (matchmaking 2026-10-20) QueueRules: a match server offers nothing ("MatchServer"); a phase 2 lobby queues while
	-- the rotation runs (ranked excepted, F8); phase 1 still refuses every search while it runs (Chat 44)
	QueueService:SetPlaylistAvailability(function(playlist: Playlist): (boolean, string?)
		return QueueRules.availability(playlist, {
			IsMatchServer = Deployment.IsMatchServer(),
			RotationRuns = rotationRuns(),
			LauncherKind = getLauncher().Kind,
			IsStudio = RunService:IsStudio(),
			PortAvailable = getPort():IsAvailable(),
			Catalog = catalog :: Catalog.Catalog,
		})
	end)

	QueueService:SetWaitEstimator(function(entry: QueueEntry): number?
		local playlist = QueueConfig.Playlists[entry.QueueId]
		if playlist == nil then
			return nil
		end
		local now = serverNow()
		local humans = math.min(QueueService:CountHumans(entry.QueueId), playlist.MaxPlayers)
		local wait = MatchFormer.SecondsUntilStart(playlist, now - entry.EnqueuedAt, humans)
		if wait == nil then
			return nil
		end
		if getLauncher().Kind == "InServer" and not getPort():IsIdle() then
			local endsAt = ReplicatedStorage:GetAttribute(Keys.MatchAttributes.MatchEndsAt)
			if type(endsAt) == "number" then
				wait = math.max(wait, endsAt - now)
			end
		end
		return wait
	end)

	maid:Add(PlayerUtil.onPlayerAdded(function(player: Player)
		getLobbies():RestorePlayer(player)
		-- (matchmaking 2026-10-20, DC2) a deploy into the lobby's round cancels a running search ("Deployed"); the
		-- connection lives on the Player and goes with it
		player:GetAttributeChangedSignal(Keys.PlayerAttributes.Deployed):Connect(function()
			if player:GetAttribute(Keys.PlayerAttributes.Deployed) == true and QueueService:IsSearching(player.UserId) then
				QueueService:Leave(player, "Deployed")
			end
		end)
		local registry2 = reconnect
		local adapter = teleport
		if registry2 and adapter and not Deployment.IsMatchServer() then
			-- (bug batch 2026-11-06, join loop) a player a match server just sent back (TeleportData Kind "Return") is
			-- never sent there again: their record goes instead. Before this a stale record bounced them lobby <-> match.
			local okJoin, joinData = pcall(function(): any
				return player:GetJoinData()
			end)
			local sentBack = MatchReconnect.isTripBack(if okJoin then joinData else nil)
			if sentBack then
				registry2:ForgetAsync({ player.UserId })
				-- (2026-11-06, live audit) the match server had no match for them (closed, unreadable, seat gone): search the
				-- playlist they came for again once their save and their client are ready (a fresh client has no queue
				-- state of its own). Reason "TeleportFailed": the banner's existing "could not join, searching again".
				local requeueId = MatchReconnect.requeueOf(if okJoin then joinData else nil)
				if requeueId ~= nil then
					task.spawn(function()
						local deadline = os.clock() + 45
						local function ready(): boolean
							if not profileLoaded(player) then
								return false
							end
							local okReady, isReady = pcall(function(): boolean
								local CharacterService = require(script.Parent.CharacterService) :: any
								return CharacterService:IsClientReady(player:GetAttribute(Keys.PlayerAttributes.CombatantId)) == true -- (audit 2026-11-12, server_match#39)
							end)
							return not okReady or isReady
						end
						while player.Parent ~= nil and os.clock() < deadline and not ready() do
							task.wait(0.5)
						end
						task.wait(1.5) -- the lobby screen is up: the banner lands on it
						if
							player.Parent == nil
							or QueueService:IsSearching(player.UserId)
							or player:GetAttribute(Keys.PlayerAttributes.Deployed) == true
						then
							return
						end
						local okQueue, why = QueueService:Requeue(player, requeueId, nil, "TeleportFailed")
						log:Info(
							"user %d searches %s again after a trip back: %s",
							player.UserId,
							requeueId,
							if okQueue then "ok" else tostring(why)
						)
					end)
				end
			end
			-- Phase 2: a player who dropped out of a running match is sent back to it.
			local info = if sentBack then nil else registry2:LookupAsync(player.UserId)
			if info and player.Parent ~= nil then
				local data = {
					Kind = "Match", -- (matchmaking 2026-10-20) TeleportData: the match runs already
					MatchId = info.MatchId,
					Reconnect = true,
					Late = true,
					SentAt = serverNow(),
				}
				-- (audit 2026-11-14, round 6: server_match#37) QueueConfig.Matchmaking.WatchAllTeleports: through the watch (a late
				-- TeleportInitFailed is retried while the match can still take a late arrival); off = the direct call, as before
				local current = watch
				if QueueConfig.Matchmaking.WatchAllTeleports == true and current ~= nil and type(info.AccessCode) == "string" then
					current:Send({
						Kind = "ToMatch",
						Players = { player },
						PlaceId = info.PlaceId,
						AccessCode = info.AccessCode,
						Data = data,
						Deadline = QueueConfig.Matchmaking.OpenMatchAdmitTtl,
					})
				else
					adapter:TeleportToReserved({ player }, info.PlaceId, info.AccessCode, data)
				end
			end
		end
	end))
	createDevBridge() -- (matchmaking 2026-10-20) Studio only
	maid:Add(PlayerUtil.onPlayerRemoving(function(player: Player)
		getLobbies():RemovePlayer(player)
		local current = watch
		if current ~= nil then
			current:Forget(player) -- (matchmaking 2026-10-20) teleported (or gone): nothing more to retry
		end
		-- (matchmaking 2026-10-20) Studio: no trip player left = the trip ends. Feature-detected: a StudioTrip without the
		-- method (a partial push) must never break PlayerRemoving.
		local trip = studioTrip :: any
		if trip ~= nil and type(trip.HandlePlayerRemoving) == "function" then
			local ok, problem = pcall(trip.HandlePlayerRemoving, trip, player)
			if not ok then
				log:Warn("Studio trip PlayerRemoving failed: %s", tostring(problem))
			end
		end
	end))
end

function MatchmakingService:Start()
	running = true
	-- (matchmaking 2026-10-20) a match server runs its one match: no formation and no ticket polls there
	if Deployment.IsMatchServer() then
		startReceiver(Deployment.GetMemoryStore(), game.PrivateServerId)
		return
	end
	spawnLoop(QueueConfig.Matchmaking.TickInterval, tick)
	if Deployment.IsLobbyAndMatch() then
		spawnLoop(QueueConfig.Matchmaking.TicketPollInterval, pollTickets)
		spawnLoop(QueueConfig.Matchmaking.EntryRefresh, refreshEntries) -- (matchmaking 2026-10-20, C7)
	end
end

function MatchmakingService:Stop()
	running = false
	maid:Cleanup()
	local port = matchPort
	if port then
		port:Destroy()
	end
	-- (audit 2026-11-13, round 4: server_match#36) the server is closing (Bootstrap's BindToClose ->
	-- Loader.Stop): its lobbies' code claims are released in the shared map now (they stayed 12 h). Spawned, so
	-- no other service's Stop (DataService's saves) waits for MemoryStore; a claim it misses lapses in CLAIM_TTL
	local current = lobbies
	if current ~= nil then
		current:ReleaseCodes()
	end
end

------------------------------------------------------------------------------------------------
-- Contract API (CONTRACTS.md §MatchmakingService)
------------------------------------------------------------------------------------------------

--[[
	Creates a custom lobby hosted by `host` with `settings` validated and clamped over the defaults.
	Returns the 5-character room code (also the LobbyId). Errors if the host is already in a lobby.
]]
function MatchmakingService:CreateCustomLobby(host: Player, settings: MatchSettings): string
	assertPlayer(host, "CreateCustomLobby")
	local code, reason = getLobbies():Create(host, settings)
	if code == nil then
		error("MatchmakingService:CreateCustomLobby: " .. tostring(reason), 2)
	end
	return code
end

------------------------------------------------------------------------------------------------
-- Additive API (server scripts, dev tools, integration specs)
------------------------------------------------------------------------------------------------

-- Non-throwing CreateCustomLobby: (code, nil) or (nil, reason).
function MatchmakingService:TryCreateCustomLobby(host: Player, settings: any?): (string?, string?)
	assertPlayer(host, "TryCreateCustomLobby")
	local code, reason = getLobbies():Create(host, settings)
	return code, reason
end

function MatchmakingService:JoinCustomLobby(player: Player, code: string): (boolean, string?)
	assertPlayer(player, "JoinCustomLobby")
	return getLobbies():Join(player, code)
end

function MatchmakingService:LeaveCustomLobby(player: Player): (boolean, string?)
	assertPlayer(player, "LeaveCustomLobby")
	return getLobbies():Leave(player)
end

function MatchmakingService:KickFromCustomLobby(host: Player, targetUserId: number): (boolean, string?)
	assertPlayer(host, "KickFromCustomLobby")
	return getLobbies():Kick(host, targetUserId)
end

-- (ok, reason, rejectedFields)
function MatchmakingService:UpdateCustomLobbySettings(host: Player, settings: any): (boolean, string?, { string })
	assertPlayer(host, "UpdateCustomLobbySettings")
	return getLobbies():UpdateSettings(host, settings)
end

function MatchmakingService:AssignCustomLobbyTeam(requester: Player, targetUserId: number?, teamId: number): (boolean, string?)
	assertPlayer(requester, "AssignCustomLobbyTeam")
	return getLobbies():AssignTeam(requester, targetUserId, teamId)
end

function MatchmakingService:SetCustomLobbyReady(player: Player, ready: boolean): (boolean, string?)
	assertPlayer(player, "SetCustomLobbyReady")
	return getLobbies():SetReady(player, ready)
end

-- (true, matchId) or (false, reason). Yields in phase 2 (reserved servers).
function MatchmakingService:StartCustomLobby(host: Player): (boolean, string?)
	assertPlayer(host, "StartCustomLobby")
	return getLobbies():Start(host)
end

function MatchmakingService:CloseCustomLobby(host: Player): (boolean, string?)
	assertPlayer(host, "CloseCustomLobby")
	return getLobbies():Close(host)
end

function MatchmakingService:GetCustomLobby(code: string): Lobby?
	return getLobbies():GetLobby(code)
end

function MatchmakingService:GetCustomLobbyOf(player: Player): Lobby?
	return getLobbies():GetLobbyOf(player.UserId)
end

-- Phase 1: true while `userId` plays a match this server launched.
function MatchmakingService:IsInMatch(userId: number): boolean
	return inMatch[userId] ~= nil
end

-- Runs one formation pass now (dev tools / integration specs). Returns matches launched.
function MatchmakingService:RunFormationPass(): number
	return formationPass(serverNow())
end

function MatchmakingService:GetCatalog(): Catalog.Catalog
	return catalog :: Catalog.Catalog
end

function MatchmakingService:GetLobbyCore(): CustomLobbyCore.CustomLobbyCore
	return getLobbies()
end

function MatchmakingService:IsRunning(): boolean
	return running
end

-- (matchmaking 2026-10-20) The match server's receiver (nil on a lobby server; the Studio trip's while it plays).
function MatchmakingService:GetMatchReceiver(): MatchPlaceReceiver.MatchPlaceReceiver?
	return activeReceiver
end

--[[
	STUDIO-ONLY test hook: routes matchmaking to `service` (a fake with StartMatch / GetPhase /
	MatchEnded) instead of the real MatchService; nil restores the real one. Used by the scripted
	custom-lobby flow while MatchService is still a skeleton on this branch.
]]
function MatchmakingService:SetMatchServiceOverride(service: any?)
	if not RunService:IsStudio() then
		error("MatchmakingService:SetMatchServiceOverride is only available in Studio", 2)
	end
	usingOverride = service ~= nil
	attachMatchService(if service ~= nil then service else MatchService)
end

function MatchmakingService:IsUsingMatchServiceOverride(): boolean
	return usingOverride
end

return MatchmakingService
