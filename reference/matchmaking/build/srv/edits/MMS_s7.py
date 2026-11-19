SRC = "../after/MatchmakingService.lua"  # live after step 6 (50904 / 1801950857)
OUT = "../after/MatchmakingService.s7.lua"

EDITS = [
    (
        """	joiners, keeps its registry entry fresh and makes sure each one plays (a bot gives up its seat).""",
        """	joiners, keeps its registry entry fresh and makes sure each one plays (a bot gives up its seat). In Studio the
	mock teleports play the whole trip in this server (StudioTrip), and a DevBridge drives it (State, Queue, Form,
	Skip, Arrive, Return, FailTeleport, FailReserve).""",
    ),
    (
        """local OpenMatches = require(script.OpenMatches) -- (matchmaking 2026-10-20)
""",
        """local OpenMatches = require(script.OpenMatches) -- (matchmaking 2026-10-20)
local StudioTrip = require(script.StudioTrip) -- (matchmaking 2026-10-20)
""",
    ),
    (
        """local openMatches: OpenMatches.OpenMatchesRegistry? = nil -- (matchmaking 2026-10-20) phase 2: the arcade registry
""",
        """local openMatches: OpenMatches.OpenMatchesRegistry? = nil -- (matchmaking 2026-10-20) phase 2: the arcade registry
local studioTrip: StudioTrip.StudioTrip? = nil -- (matchmaking 2026-10-20) Studio: the mock teleports' trip
""",
    ),
    # keepOpenMatch stops with its receiver
    (
        """local function keepOpenMatch(record: MatchPlaceReceiver.MatchRecord, privateServerId: string)""",
        """local function keepOpenMatch(record: MatchPlaceReceiver.MatchRecord, privateServerId: string, owner: any)""",
    ),
    (
        """			local phase = port:GetPhase()
			local live = phase ~= nil and LIVE_PHASES[phase] == true
			seenLive = seenLive or live
			if seenLive and not live then""",
        """			local phase = port:GetPhase()
			local live = phase ~= nil and LIVE_PHASES[phase] == true
			seenLive = seenLive or live
			if (seenLive and not live) or activeReceiver ~= owner then""",
    ),
    # the receiver: guarded handlers + the keeper's owner
    (
        """		Admit = function(player: Player, record: MatchPlaceReceiver.MatchRecord): boolean
			return admitLate(player, record, privateServerId)
		end,
		OnStarted = function(record: MatchPlaceReceiver.MatchRecord)
			keepOpenMatch(record, privateServerId)
		end,""",
        """		Admit = function(player: Player, record: MatchPlaceReceiver.MatchRecord): boolean
			return admitLate(player, record, privateServerId)
		end,
		OnStarted = function(record: MatchPlaceReceiver.MatchRecord)
			keepOpenMatch(record, privateServerId, activeReceiver)
		end,""",
    ),
    (
        """	activeReceiver = receiver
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
	end))""",
        """	activeReceiver = receiver
	-- (matchmaking 2026-10-20) a receiver that is no longer the active one (a finished Studio trip) goes quiet
	local function current(): boolean
		return activeReceiver == receiver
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
	end))""",
    ),
    # role switch, receiver stop, DevBridge (before Lifecycle)
    (
        """------------------------------------------------------------------------------------------------
-- Lifecycle
------------------------------------------------------------------------------------------------

function MatchmakingService:Init()""",
        """------------------------------------------------------------------------------------------------
-- (matchmaking 2026-10-20, BACKEND §F) Studio: the trip and the DevBridge
------------------------------------------------------------------------------------------------

local ROSTER_ATTRIBUTES = {
	Keys.MatchmakingAttributes.MatchQueueId,
	Keys.MatchmakingAttributes.MatchTeamSize,
	Keys.MatchmakingAttributes.MatchSize,
	Keys.MatchmakingAttributes.MatchBots,
	Keys.MatchmakingAttributes.MatchRosterExpected,
	Keys.MatchmakingAttributes.MatchRosterReady,
}

-- The Studio trip: this server plays a match server ("Match") or is a lobby again.
local function setRole(role: "Lobby" | "Match")
	Deployment.SetRoleOverride(if role == "Match" then "Match" else nil)
	ReplicatedStorage:SetAttribute(Keys.MatchmakingAttributes.ServerRole, role)
end

-- The Studio trip ended: its receiver goes quiet and its roster attributes go.
local function stopReceiver()
	activeReceiver = nil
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

function MatchmakingService:Init()""",
    ),
    # Init: wrap the mock before the watch is built
    (
        """	if Deployment.IsLobbyAndMatch() then
		teleport = TeleportAdapter.default(log)
		-- (matchmaking 2026-10-20, D2) every matchmaking teleport goes through the watch (TeleportInitFailed retries)""",
        """	if Deployment.IsLobbyAndMatch() then
		teleport = TeleportAdapter.default(log)
		-- (matchmaking 2026-10-20, BACKEND §F) Studio: a mock teleport plays the whole trip in this server
		if RunService:IsStudio() and (teleport :: any).IsMock == true then
			studioTrip = StudioTrip.wrap(teleport, {
				Suspend = function(): () -> ()
					local RotationService = require(script.Parent.RotationService) :: any
					return RotationService:SuspendForTests()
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
		-- (matchmaking 2026-10-20, D2) every matchmaking teleport goes through the watch (TeleportInitFailed retries)""",
    ),
    # the DevBridge at the end of Init
    (
        """	maid:Add(PlayerUtil.onPlayerRemoving(function(player: Player)
		getLobbies():RemovePlayer(player)""",
        """	createDevBridge() -- (matchmaking 2026-10-20) Studio only
	maid:Add(PlayerUtil.onPlayerRemoving(function(player: Player)
		getLobbies():RemovePlayer(player)""",
    ),
]
