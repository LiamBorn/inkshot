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
	and everyone back at Resetting + ReturnDelay.
	Owner: Chat 21. Public API: Documentation/CONTRACTS.md §MatchmakingService (+ additive methods).
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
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

	local ok, result, reason = current:Launch({
		Kind = "Queue",
		MatchId = token,
		Settings = settings,
		UserIds = plan.UserIds,
		Players = localPlayers,
		QueueId = plan.QueueId, -- (matchmaking 2026-10-20) the match server's record names its playlist and seats
		Seats = plan.MaxPlayers,
	})
	if not ok or result == nil then
		currentPool:Release(plan.QueueId, plan.EntryIds, token)
		backoff[plan.QueueId] = now + QueueConfig.Matchmaking.LaunchRetryDelay
		log:Warn("launch for %s failed: %s", plan.QueueId, tostring(reason))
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
		-- Phase 2: players are spread over lobby servers; each server teleports its own players.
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
		end
	end
	log:Info(
		"match %s formed for %s: %d human(s), %d bot slot(s), map %s",
		result.MatchId,
		plan.QueueId,
		plan.HumanCount,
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
		if offered and (retryAt == nil or retryAt <= now) and currentPool:AcquireLease(queueId) then
			local entries = currentPool:Snapshot(queueId, QueueConfig.Matchmaking.MaxEntriesPerPass)
			if #entries > 0 then
				table.insert(candidates, { Playlist = playlist, Entries = entries })
			end
		end
	end
	-- Longest-waiting playlist first, so one busy playlist cannot starve the others.
	table.sort(candidates, function(a: Candidate, b: Candidate): boolean
		return a.Entries[1].EnqueuedAt < b.Entries[1].EnqueuedAt
	end)
	local launched = 0
	for _, candidate in candidates do
		local plan = MatchFormer.Form(candidate.Playlist, candidate.Entries, now)
		if plan and launchPlan(plan, candidate.Playlist, now) then
			launched += 1
			if current.Kind == "InServer" then
				break -- one match per server in phase 1
			end
		end
	end
	return launched
end

-- Phase 2: turn match tickets addressed to this server's searching players into teleports.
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
	formationPass(now)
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
		Now = serverNow,
		GetPlayers = function(): { Player }
			return Players:GetPlayers()
		end,
		IsReady = profileLoaded,
		Log = log,
	})
	activeReceiver = receiver
	local port = getPort()
	port:OnMatchEnded(function(matchId: string?)
		task.spawn(receiver.HandleMatchEnded, receiver, matchId)
	end)
	port:OnPhaseChanged(function(newPhase: string, oldPhase: string?)
		task.spawn(receiver.HandlePhaseChanged, receiver, newPhase, oldPhase)
	end)
	port:OnParticipantLeft(function(info: any)
		task.spawn(receiver.HandleParticipantLeft, receiver, info)
	end)
	maid:Add(Players.PlayerAdded:Connect(function(player: Player)
		receiver:HandlePlayerAdded(player)
	end))
	maid:Add(Players.PlayerRemoving:Connect(function(player: Player)
		receiver:HandlePlayerRemoving(player)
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
		reconnect = MatchReconnect.new({
			Store = Deployment.GetMemoryStore(),
			Ttl = QueueConfig.Matchmaking.ReconnectTtl,
			Log = log,
		})
		codes = CodeRegistry.newMemoryStore({
			Store = Deployment.GetMemoryStore(),
			JobId = Deployment.GetJobId(),
			PlaceId = game.PlaceId,
			Ttl = 43200,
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
		if rotationRuns() and not (type(action) == "string" and LOBBY_ACTIONS_DURING_ROTATION[action]) then
			-- (Chat 44) refused like any lobby rejection: reported (Info) and the player's lobby state re-sent
			report(player, "Lobby.Rejected", "Info", tostring(action) .. ": RotationRunning")
			getLobbies():PublishTo(player)
			return
		end
		getLobbies():HandleAction(player, payload)
	end, SocialSchemas.CustomLobbyAction))

	PartyService:SetReadyInterceptor(function(player: Player, ready: boolean): boolean
		local current = getLobbies()
		if not current:IsInLobby(player.UserId) then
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
			-- Phase 2: a player who dropped out of a running match is sent back to it.
			local info = registry2:LookupAsync(player.UserId)
			if info and player.Parent ~= nil then
				adapter:TeleportToReserved({ player }, info.PlaceId, info.AccessCode, {
					MatchId = info.MatchId,
					Reconnect = true,
				})
			end
		end
	end))
	maid:Add(PlayerUtil.onPlayerRemoving(function(player: Player)
		getLobbies():RemovePlayer(player)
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
	end
end

function MatchmakingService:Stop()
	running = false
	maid:Cleanup()
	local port = matchPort
	if port then
		port:Destroy()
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
