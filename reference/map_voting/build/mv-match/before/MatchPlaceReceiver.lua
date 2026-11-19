--!strict
--[[
	MatchPlaceReceiver — phase 2, runs on a reserved server of the match place.

	Loads the authoritative match record the lobby-side Launcher wrote under this server's
	PrivateServerId (never trusting TeleportData, which passes through clients), waits up to
	RosterWait seconds for the roster to arrive, then calls MatchService:StartMatch(settings) through
	the MatchPort (bots fill whoever did not arrive when BotFill is on). When the match ends it sends
	everyone back to the lobby place and clears their reconnect records. Run/HandleMatchEnded YIELD.
	(matchmaking 2026-10-20, reference/matchmaking/build/CONTRACT.md; BACKEND.md B5 — the fixes F2 / F3):
	  * The record is deleted right after a good read (a restarted instance must not replay the match) and lives
	    only Matchmaking.MatchRecordTtl (300 s) anyway.
	  * Presence = arrived AND profile loaded (options.IsReady); the match still starts at RosterWait with bots in the
	    empty seats. While it waits the arrival screen reads ReplicatedStorage MatchQueueId / MatchTeamSize /
	    MatchSize / MatchRosterExpected / MatchRosterReady (and MatchBots once it starts); every roster player gets
	    the Player attribute MatchTeamId (Keys.MatchmakingAttributes).
	  * Nobody is stranded: no record, a start failure or an aborted match (MatchService back to Waiting / Lobby
	    without a Resetting) sends everyone present back to a lobby (TeleportData { Kind = "Return", Reason }), and
	    anyone arriving after that too.
	  * The trip back is at Resetting + ReturnDelay (1 s), after the whole round-end show (MatchEnded fires as the
	    Results begin; HandleMatchEnded now only forgets the reconnect records).
	  * A player the record does not name goes back at once ("NotInMatch"), unless options.Admit lets them stay
	    (an arcade late joiner, MatchmakingService.OpenMatches); QUIT MATCH here goes straight back too ("Quit").
	  * The opening loadout frame (options.PrematchHold): the match starts as soon as the roster is in, but Loading is
	    stretched so Intro begins no sooner than record.CreatedAt + PrematchHold (at most PrematchHoldMax s of Loading):
	    the arrival screen reveals at SentAt + ~9.7 s and the frame locks 0.5 s before Loading ends.
	Owner: Chat 21.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local MatchConfig = require(ReplicatedStorage.Shared.Config.MatchConfig)
local MatchTypes = require(ReplicatedStorage.Shared.Types.Match)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Validate = require(script.Parent.Parent.PartyService.SocialKit.Validate)
local Launcher = require(script.Parent.Launcher)
local MatchPort = require(script.Parent.MatchPort)
local MatchReconnect = require(script.Parent.MatchReconnect)
local SettingsRules = require(script.Parent.SettingsRules)
local TeleportAdapter = require(script.Parent.TeleportAdapter)

type MatchSettings = MatchTypes.MatchSettings

local ATTRS = Keys.MatchmakingAttributes

export type MatchRecord = {
	MatchId: string,
	Settings: MatchSettings,
	UserIds: { number },
	CreatedAt: number,
	-- (matchmaking 2026-10-20) the playlist it was formed from and its seats (TeamSize x TeamCount / MaxPlayers);
	-- nil on a custom match's record
	QueueId: string?,
	Seats: number?,
}

-- (matchmaking 2026-10-20) TeleportData of the trip back (display hint only, CONTRACT.md).
export type ReturnData = { Kind: "Return", FromMatchId: string?, Reason: string? }

export type Options = {
	Store: any,
	PrivateServerId: string,
	Port: MatchPort.MatchPort,
	Teleport: TeleportAdapter.TeleportAdapter,
	Reconnect: MatchReconnect.MatchReconnect?,
	LobbyPlaceId: number,
	RosterWait: number,
	Now: () -> number,
	GetPlayers: () -> { Player },
	Wait: ((seconds: number) -> ())?,
	RecordMapName: string?,
	Log: Log.Logger?,
	-- (matchmaking 2026-10-20)
	ReturnDelay: number?, -- seconds into Resetting before the trip back (default 1)
	IsReady: ((player: Player) -> boolean)?, -- arrived and profile loaded (default: arrived)
	SetAttribute: ((name: string, value: any) -> ())?, -- default ReplicatedStorage:SetAttribute
	SetPlayerAttribute: ((player: Player, name: string, value: any) -> ())?, -- default player:SetAttribute
	-- the trip back (default Teleport:TeleportToPlace(players, LobbyPlaceId, data)); MatchmakingService passes
	-- TeleportWatch's, which retries
	SendToLobby: ((players: { Player }, data: ReturnData) -> ())?,
	-- a player the record does not name may stay (an arcade late joiner); default: nobody
	Admit: ((player: Player, record: MatchRecord) -> boolean)?,
	-- after StartMatch worked (the arcade registry keeper starts here)
	OnStarted: ((record: MatchRecord) -> ())?,
	Delay: ((seconds: number, fn: () -> ()) -> ())?, -- default task.delay
	-- (matchmaking 2026-10-20) Intro no sooner than record.CreatedAt + PrematchHold s (Loading stretched, at most
	-- PrematchHoldMax s): the arrival screen's opening loadout frame; nil = MatchService's own Loading
	PrematchHold: number?,
	PrematchHoldMax: number?,
}

export type ReceiverState = {
	Phase: "Idle" | "Reading" | "Waiting" | "Started" | "Returning" | "Failed",
	Reason: string?,
	MatchId: string?,
	Expected: number,
	Ready: number,
	Present: number,
	LoadingHold: number?, -- (matchmaking 2026-10-20) the stretched Loading this match got, if any
	Members: { number },
	SentBack: { [string]: string }, -- UserId (string) -> why
}

export type MatchPlaceReceiver = {
	Run: (self: MatchPlaceReceiver) -> (boolean, string?),
	HandleMatchEnded: (self: MatchPlaceReceiver, matchId: string?) -> (),
	GetRecord: (self: MatchPlaceReceiver) -> MatchRecord?,
	-- (matchmaking 2026-10-20)
	HandlePlayerAdded: (self: MatchPlaceReceiver, player: Player) -> (),
	HandlePlayerRemoving: (self: MatchPlaceReceiver, player: Player) -> (),
	HandlePhaseChanged: (self: MatchPlaceReceiver, newPhase: string, oldPhase: string?) -> (),
	HandleParticipantLeft: (self: MatchPlaceReceiver, info: any) -> (),
	IsMember: (self: MatchPlaceReceiver, userId: number) -> boolean,
	AddMember: (self: MatchPlaceReceiver, userId: number) -> (),
	ReturnAll: (self: MatchPlaceReceiver, reason: string) -> (),
	GetState: (self: MatchPlaceReceiver) -> ReceiverState,
}

local POLL_INTERVAL = 0.5
local MAX_ROSTER = 64
local MAX_SEATS = 64
local MAX_ID_LENGTH = 64
local DEFAULT_RETURN_DELAY = 1

-- MatchService phases with a match on (anything but Waiting / Lobby / Resetting).
local IDLE_PHASES: { [string]: boolean } = { Waiting = true, Lobby = true }

local MatchPlaceReceiver = {}

function MatchPlaceReceiver.parseRecord(value: any): MatchRecord?
	if type(value) ~= "table" or type(value.MatchId) ~= "string" or not Validate.isFiniteNumber(value.CreatedAt) then
		return nil
	end
	if not Validate.isArrayOf(value.UserIds, MAX_ROSTER, Validate.isUserId) then
		return nil
	end
	local settings = SettingsRules.FromStorable(value.Settings)
	if settings == nil then
		return nil
	end
	local queueId = if type(value.QueueId) == "string" and #value.QueueId > 0 and #value.QueueId <= MAX_ID_LENGTH
		then value.QueueId
		else nil
	local seats = if Validate.isInteger(value.Seats) and value.Seats >= 1 and value.Seats <= MAX_SEATS then value.Seats else nil
	return {
		MatchId = value.MatchId,
		Settings = settings,
		UserIds = table.clone(value.UserIds),
		CreatedAt = value.CreatedAt,
		QueueId = queueId,
		Seats = seats,
	}
end

-- (matchmaking 2026-10-20) The seats of a match: the record's, else TeamSize x 2 (team modes), else its roster.
function MatchPlaceReceiver.seatsOf(record: MatchRecord): number
	if record.Seats ~= nil then
		return record.Seats
	end
	local teamSize = record.Settings.TeamSize
	if type(teamSize) == "number" and teamSize >= 1 then
		return teamSize * 2
	end
	return math.max(1, #record.UserIds)
end

function MatchPlaceReceiver.new(options: Options): MatchPlaceReceiver
	local log = options.Log or Log.new("MatchPlaceReceiver")
	local wait: (seconds: number) -> () = options.Wait or function(seconds: number)
		task.wait(seconds)
	end
	local delay: (seconds: number, fn: () -> ()) -> () = options.Delay or function(seconds: number, fn: () -> ())
		task.delay(seconds, fn)
	end
	local setAttribute: (name: string, value: any) -> () = options.SetAttribute
		or function(name: string, value: any)
			-- only while the game runs: a spec in Edit mode must not leave match attributes in the place
			if RunService:IsRunning() then
				ReplicatedStorage:SetAttribute(name, value)
			end
		end
	local setPlayerAttribute: (player: Player, name: string, value: any) -> () = options.SetPlayerAttribute
		or function(player: Player, name: string, value: any)
			if typeof(player) == "Instance" then
				player:SetAttribute(name, value)
			end
		end
	local isReady: (player: Player) -> boolean = options.IsReady or function(_player: Player): boolean
		return true
	end
	local mapName = options.RecordMapName or Launcher.MATCH_RECORDS_MAP
	local returnDelay = options.ReturnDelay or DEFAULT_RETURN_DELAY

	local record: MatchRecord? = nil
	local phase: "Idle" | "Reading" | "Waiting" | "Started" | "Returning" | "Failed" = "Idle"
	local failure: string? = nil -- why the match never started (arrivals are sent back with it)
	local returnReason: string? = nil -- the match is over: arrivals are sent back with this
	local loadingHold: number? = nil
	local members: { [number]: boolean } = {} -- the record's roster + admitted late joiners (allowed here)
	local sentBack: { [string]: string } = {}
	local receiver = {}

	local function sendToLobby(players: { Player }, data: ReturnData)
		if #players == 0 then
			return
		end
		for _, player in players do
			sentBack[tostring(player.UserId)] = data.Reason or "Returned"
		end
		local custom = options.SendToLobby
		if custom ~= nil then
			local ok, problem = pcall(custom, players, data)
			if not ok then
				log:Warn("could not send %d player(s) back: %s", #players, tostring(problem))
			end
			return
		end
		if options.LobbyPlaceId == 0 then
			log:Warn("no lobby place to send %d player(s) back to (%s)", #players, tostring(data.Reason))
			return
		end
		local ok, err = options.Teleport:TeleportToPlace(players, options.LobbyPlaceId, data)
		if not ok then
			log:Warn("sending %d player(s) back failed: %s", #players, tostring(err))
		end
	end

	local function returnData(reason: string?): ReturnData
		local current = record
		return { Kind = "Return", FromMatchId = if current then current.MatchId else nil, Reason = reason }
	end

	local function readyCount(userIds: { number }): (number, number)
		local ready, present = 0, 0
		for _, player in options.GetPlayers() do
			if table.find(userIds, player.UserId) then
				present += 1
				local ok, value = pcall(isReady, player)
				if ok and value == true then
					ready += 1
				end
			end
		end
		return ready, present
	end

	local function teamOf(current: MatchRecord, userId: number): number
		local assignments = current.Settings.TeamAssignments
		local teamId = if assignments ~= nil then assignments[userId] else nil
		return if type(teamId) == "number" then teamId else 0
	end

	local function publishReady()
		local current = record
		if current == nil then
			return
		end
		local ready = readyCount(current.UserIds)
		setAttribute(ATTRS.MatchRosterReady, ready)
	end

	-- A present player is checked against the record (members stay, strangers go back) once it is known.
	local function check(player: Player)
		local why = failure or returnReason
		if why ~= nil then
			sendToLobby({ player }, returnData(why))
			return
		end
		local current = record
		if current == nil then
			return -- Run has not read the record yet: it checks everyone present once it has
		end
		local userId = player.UserId
		if not members[userId] then
			local admit = options.Admit
			local allowed = false
			if admit ~= nil then
				local ok, value = pcall(admit, player, current)
				allowed = ok and value == true
			end
			if not allowed then
				log:Info("user %d is not in match %s: back to a lobby", userId, current.MatchId)
				sendToLobby({ player }, returnData("NotInMatch"))
				return
			end
			members[userId] = true
			log:Info("user %d joins match %s in progress", userId, current.MatchId)
		end
		setPlayerAttribute(player, ATTRS.MatchTeamId, teamOf(current, userId))
	end

	local function fail(reason: string): (boolean, string?)
		failure = reason
		phase = "Failed"
		log:Warn("match server: %s, everyone goes back to a lobby", reason)
		sendToLobby(options.GetPlayers(), returnData(reason))
		return false, reason
	end

	function receiver.Run(_self: MatchPlaceReceiver): (boolean, string?)
		phase = "Reading"
		local ok, value = pcall(function()
			return options.Store:GetSortedMap(mapName):GetAsync(options.PrivateServerId)
		end)
		if not ok then
			log:Warn("match record could not be read: %s", tostring(value))
			return fail("RecordUnavailable")
		end
		local parsed = MatchPlaceReceiver.parseRecord(value)
		if parsed == nil then
			return fail("NoMatchRecord")
		end
		record = parsed
		-- (matchmaking 2026-10-20, F3) read once: a later instance of this reserved server must not replay it
		local removed, removeError = pcall(function()
			options.Store:GetSortedMap(mapName):RemoveAsync(options.PrivateServerId)
		end)
		if not removed then
			log:Warn("match record %s could not be deleted: %s", parsed.MatchId, tostring(removeError))
		end
		for _, userId in parsed.UserIds do
			members[userId] = true
		end
		local teamSize = parsed.Settings.TeamSize
		setAttribute(ATTRS.MatchQueueId, parsed.QueueId)
		setAttribute(ATTRS.MatchTeamSize, if type(teamSize) == "number" then teamSize else nil)
		setAttribute(ATTRS.MatchSize, MatchPlaceReceiver.seatsOf(parsed))
		setAttribute(ATTRS.MatchRosterExpected, #parsed.UserIds)
		setAttribute(ATTRS.MatchBots, nil)
		for _, player in options.GetPlayers() do
			check(player)
		end
		phase = "Waiting"
		local deadline = options.Now() + options.RosterWait
		local ready, present = readyCount(parsed.UserIds)
		setAttribute(ATTRS.MatchRosterReady, ready)
		while ready < #parsed.UserIds and options.Now() < deadline do
			wait(POLL_INTERVAL)
			ready, present = readyCount(parsed.UserIds)
			setAttribute(ATTRS.MatchRosterReady, ready)
		end
		if present == 0 then
			return fail("NobodyArrived")
		end
		local seats = MatchPlaceReceiver.seatsOf(parsed)
		setAttribute(ATTRS.MatchBots, if parsed.Settings.BotFill == true then math.max(0, seats - present) else 0)
		-- (matchmaking 2026-10-20) the opening loadout frame: Intro no sooner than CreatedAt + PrematchHold
		local prematch = options.PrematchHold
		if prematch ~= nil then
			local wanted = parsed.CreatedAt + prematch - options.Now()
			if wanted > MatchConfig.PhaseDurations.Loading then
				local hold = math.min(wanted, options.PrematchHoldMax or wanted)
				if options.Port:SetPhaseDurations({ Loading = hold }) then
					loadingHold = hold
				end
			end
		end
		local started, result = options.Port:StartMatch(parsed.Settings)
		if not started then
			return fail(if type(result) == "string" and string.sub(result, 1, 11) == "StartFailed" then "StartFailed" else tostring(result))
		end
		phase = "Started"
		log:Info("match %s started: %d of %d human(s) here, %d seat(s)", parsed.MatchId, present, #parsed.UserIds, seats)
		local onStarted = options.OnStarted
		if onStarted ~= nil then
			local okStarted, problem = pcall(onStarted, parsed)
			if not okStarted then
				log:Warn("OnStarted failed: %s", tostring(problem))
			end
		end
		return true, nil
	end

	-- MatchEnded fires as the Results begin: the reconnect records go (a rejoin would land in a finished match).
	function receiver.HandleMatchEnded(_self: MatchPlaceReceiver, _matchId: string?)
		local reconnect = options.Reconnect
		if reconnect == nil or record == nil then
			return
		end
		local everyone: { number } = {}
		for userId in members do
			table.insert(everyone, userId)
		end
		reconnect:ForgetAsync(everyone)
	end

	function receiver.ReturnAll(_self: MatchPlaceReceiver, reason: string)
		if returnReason ~= nil then
			return
		end
		returnReason = reason
		if phase ~= "Failed" then
			phase = "Returning"
		end
		log:Info("match server: everyone goes back to a lobby (%s)", reason)
		sendToLobby(options.GetPlayers(), returnData(reason))
	end

	function receiver.HandlePhaseChanged(self: MatchPlaceReceiver, newPhase: string, oldPhase: string?)
		if phase ~= "Started" then
			return
		end
		if newPhase == "Resetting" then
			-- (F2) after the whole round-end show
			delay(returnDelay, function()
				receiver.ReturnAll(self, "MatchEnded")
			end)
		elseif IDLE_PHASES[newPhase] and oldPhase ~= nil and oldPhase ~= "Resetting" and not IDLE_PHASES[oldPhase] then
			-- AbortMatch: no Results, no Resetting, straight back to idle
			receiver.ReturnAll(self, "Aborted")
		end
	end

	function receiver.HandleParticipantLeft(_self: MatchPlaceReceiver, info: any)
		if type(info) ~= "table" or info.Reason ~= "Quit" or not Validate.isUserId(info.UserId) then
			return
		end
		for _, player in options.GetPlayers() do
			if player.UserId == info.UserId then
				log:Info("user %d quit the match: back to a lobby", player.UserId)
				sendToLobby({ player }, returnData("Quit"))
				return
			end
		end
	end

	function receiver.HandlePlayerAdded(_self: MatchPlaceReceiver, player: Player)
		check(player)
		publishReady()
	end

	function receiver.HandlePlayerRemoving(_self: MatchPlaceReceiver, _player: Player)
		publishReady()
	end

	function receiver.IsMember(_self: MatchPlaceReceiver, userId: number): boolean
		return members[userId] == true
	end

	function receiver.AddMember(_self: MatchPlaceReceiver, userId: number)
		members[userId] = true
	end

	function receiver.GetRecord(_self: MatchPlaceReceiver): MatchRecord?
		return record
	end

	function receiver.GetState(_self: MatchPlaceReceiver): ReceiverState
		local current = record
		local list: { number } = {}
		for userId in members do
			table.insert(list, userId)
		end
		table.sort(list)
		local ready, present = 0, 0
		if current ~= nil then
			ready, present = readyCount(current.UserIds)
		end
		return {
			Phase = phase,
			Reason = failure or returnReason,
			MatchId = if current then current.MatchId else nil,
			Expected = if current then #current.UserIds else 0,
			Ready = ready,
			Present = present,
			LoadingHold = loadingHold,
			Members = list,
			SentBack = table.clone(sentBack),
		}
	end

	return receiver :: any
end

return MatchPlaceReceiver
