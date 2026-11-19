SRC = "../after/MatchmakingService.lua"  # live after step 2 (27789 / 1611243531)
OUT = "../after/MatchmakingService.s3.lua"

EDITS = [
    # header
    (
        """	(eligibility, playlist availability, wait estimate) and runs the formation loop.
	Owner: Chat 21. Public API: Documentation/CONTRACTS.md §MatchmakingService (+ additive methods).""",
        """	(eligibility, playlist availability, wait estimate) and runs the formation loop.
	(matchmaking 2026-10-20, reference/matchmaking/build/CONTRACT.md) Phase 2 runs on reserved servers of THIS place
	(Deployment.Places = "Same"): a match server (Deployment.Role() == "Match") runs no formation, no ticket polls and
	no queue ("MatchServer"); its MatchPlaceReceiver starts the one match, sends strangers / quitters / failures back
	and everyone back at Resetting + ReturnDelay.
	Owner: Chat 21. Public API: Documentation/CONTRACTS.md §MatchmakingService (+ additive methods).""",
    ),
    # state: the receiver
    (
        """local lastLaunchAt = -math.huge
local running = false
local usingOverride = false
""",
        """local lastLaunchAt = -math.huge
local running = false
local usingOverride = false
local activeReceiver: MatchPlaceReceiver.MatchPlaceReceiver? = nil -- (matchmaking 2026-10-20) a match server's
""",
    ),
    # launcher: this place
    (
        """			MatchPlaceId = QueueConfig.Deployment.MatchPlaceId,""",
        """			MatchPlaceId = Deployment.GetMatchPlaceId(), -- (matchmaking 2026-10-20) Places "Same": this place""",
    ),
    # launch request: playlist + seats for the record
    (
        """	local ok, result, reason = current:Launch({
		Kind = "Queue",
		MatchId = token,
		Settings = settings,
		UserIds = plan.UserIds,
		Players = localPlayers,
	})""",
        """	local ok, result, reason = current:Launch({
		Kind = "Queue",
		MatchId = token,
		Settings = settings,
		UserIds = plan.UserIds,
		Players = localPlayers,
		QueueId = plan.QueueId, -- (matchmaking 2026-10-20) the match server's record names its playlist and seats
		Seats = plan.MaxPlayers,
	})""",
    ),
    # availability: match servers first
    (
        """	QueueService:SetPlaylistAvailability(function(playlist: Playlist): (boolean, string?)
		if rotationRuns() then""",
        """	QueueService:SetPlaylistAvailability(function(playlist: Playlist): (boolean, string?)
		-- (matchmaking 2026-10-20) a match server runs its one match: no queue there (a crafted request is refused)
		if Deployment.IsMatchServer() then
			return false, "MatchServer"
		end
		if rotationRuns() then""",
    ),
    # the receiver helpers, before Lifecycle
    (
        """------------------------------------------------------------------------------------------------
-- Lifecycle
------------------------------------------------------------------------------------------------

function MatchmakingService:Init()""",
        """------------------------------------------------------------------------------------------------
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

function MatchmakingService:Init()""",
    ),
    # Start: lobby servers vs match servers
    (
        """function MatchmakingService:Start()
	running = true
	spawnLoop(QueueConfig.Matchmaking.TickInterval, tick)
	if Deployment.IsLobbyAndMatch() then
		spawnLoop(QueueConfig.Matchmaking.TicketPollInterval, pollTickets)
		if Deployment.IsMatchServer() then
			local receiver = MatchPlaceReceiver.new({
				Store = Deployment.GetMemoryStore(),
				PrivateServerId = game.PrivateServerId,
				Port = getPort(),
				Teleport = teleport :: TeleportAdapter.TeleportAdapter,
				Reconnect = reconnect,
				LobbyPlaceId = QueueConfig.Deployment.LobbyPlaceId,
				RosterWait = QueueConfig.Matchmaking.RosterWait,
				Now = serverNow,
				GetPlayers = function(): { Player }
					return Players:GetPlayers()
				end,
				Log = log,
			})
			getPort():OnMatchEnded(function(matchId: string?)
				task.spawn(receiver.HandleMatchEnded, receiver, matchId)
			end)
			maid:Add(task.spawn(function()
				local ok, reason = receiver:Run()
				if not ok then
					log:Warn("match place start failed: %s", tostring(reason))
				end
			end))
		end
	end
end""",
        """function MatchmakingService:Start()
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
end""",
    ),
    # API: the receiver
    (
        """function MatchmakingService:IsRunning(): boolean
	return running
end
""",
        """function MatchmakingService:IsRunning(): boolean
	return running
end

-- (matchmaking 2026-10-20) The match server's receiver (nil on a lobby server; the Studio trip's while it plays).
function MatchmakingService:GetMatchReceiver(): MatchPlaceReceiver.MatchPlaceReceiver?
	return activeReceiver
end
""",
    ),
]
