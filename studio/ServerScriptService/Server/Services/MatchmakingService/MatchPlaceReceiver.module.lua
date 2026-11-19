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
	(map voting 2026-10-22, mv-match; reference/map_voting/PLAN.md §2 / §5, D1 / D22, build/CONTRACT.md "Match servers")
	An arcade server (the record's QueueId is an arcade playlist and QueueConfig.Arcade.NextMatchVote is on:
	MatchVote.votesAfter) VOTES and plays on instead of sending everyone back:
	  * Before each StartMatch MatchService's Results is set to the show + the vote (MatchVote.resultsLength, 30.35 s,
	    with the PrematchHold Loading on the first match); the ReplicatedStorage attribute MatchNextVote = true tells the
	    clients (no RETURNING TO LOBBY at the end of the show).
	  * MatchService phases drive the vote (options.NewVote, default MatchVote.live): Results = BeginResults (it opens
	    after the show), Resetting = the lock, then, once MatchService is idle, the winner's mode + map start HERE
	    (MatchPlaceReceiver.nextSettings: the arcade playlist of that mode, the humans here balanced over the teams,
	    bots refill the rest); its Intro clears the vote. The record becomes the new match's (QueueId follows the mode,
	    so Admit / the arcade registry keeper follow it too), OnStarted runs again (the keeper starts on the new
	    playlist) and the server's open-match entry is published again under the winning mode's playlist (D22;
	    OpenMatches.moved, the entry read once with Get while the first match ran). No human left: nothing starts (the
	    server closes as before); the winner fails to start: the match just played is tried, then everyone goes back
	    ("StartFailed").
	  * Leave (the vote's OptionId "Lobby", the show's LOBBY): Notify MatchTrip { Phase = "Leave", Hint } to that player,
	    who goes back LeaveLead s later ("Quit"); refused while a match is live (QUIT MATCH is the way out then).
	  * The vote and the next match only run while this server is a running match server (options.IsActive, default
	    RunService:IsRunning() and Deployment.IsMatchServer(): the Studio trip's end stops them, an Edit-mode spec's
	    receiver never votes unless it says so). No vote possible (NewVote returns nil: RotationService cannot hand it
	    RequestMapVote) = today's trip back.
	(PartyUI r2 2026-11-08, D9 / D10, reference/party_ui/build/r2/CONTRACT.md) The record names a queue match's parties
	(Parties, validated by parseRecord), and a late joiner's party is added through AddParty. While
	QueueConfig.Party.KeepAfterMatch: the party's leader pressing LOBBY takes every member here along (one Leave notice
	each, one trip after LeaveLead), ReturnAll sends each party's members here in their own call, and every such trip
	carries ReturnData.Party = { Id } after a PartyTrips record; a member leaving alone (LOBBY, QUIT MATCH, disconnect)
	drops out, and leadership passes on in Members order. While Matchmaking.PartyDropInTogether: nextTeams keeps every
	party on one team and lateTeam picks a dropping-in party's team (MatchmakingService.ensureInMatch).
	(audit 2026-11-13, round 4: server_match#7) QueueConfig.Matchmaking.ReserveFlow "ReservedServerId" (off by
	default): the lobby keys the record by the match's GUID (TeleportOptions.ReservedServerId), which may not be this server's
	PrivateServerId. Not found under the PrivateServerId, the record is looked up under the arrivals' TeleportData key
	(ReservedServerId) for up to RosterWait s: taken only when it was written under that very key, names that player and is
	claimed for this JobId (UpdateAsync; a record another server claimed is refused), so a spoofed key cannot pull another
	match's record here. That key is this server's from then on: the record's removal and the arcade entry (readEntry /
	follow); the record, and each next match's, carries it as ReservedServerId (MatchmakingService keys its registry calls by
	it). "AccessCode" (today's flow): unchanged.
	Owner: Chat 21.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local MatchPhases = require(ReplicatedStorage.Shared.Modes.MatchPhases) -- (audit 2026-11-12, modular) the phase sets' one owner
local RobloxEvents = require(game:GetService("ServerScriptService").Server.Services.AnalyticsService.RobloxEvents) -- (audit 2026-11-13, rules + scale) analytics
local MatchConfig = require(ReplicatedStorage.Shared.Config.MatchConfig)
local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig) -- (map voting 2026-10-22)
local MatchTypes = require(ReplicatedStorage.Shared.Types.Match)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Validate = require(script.Parent.Parent.PartyService.SocialKit.Validate)
local Deployment = require(script.Parent.Parent.PartyService.SocialKit.Deployment) -- (map voting 2026-10-22)
local Launcher = require(script.Parent.Launcher)
local MatchFormer = require(script.Parent.MatchFormer) -- (map voting 2026-10-22) the next match's settings
local MatchPort = require(script.Parent.MatchPort)
local MatchReconnect = require(script.Parent.MatchReconnect)
local MatchVote = require(script.Parent.MatchVote) -- (map voting 2026-10-22)
local OpenMatches = require(script.Parent.OpenMatches) -- (map voting 2026-10-22) the entry follows the mode (D22)
local SettingsRules = require(script.Parent.SettingsRules)
local TeleportAdapter = require(script.Parent.TeleportAdapter)

type MatchSettings = MatchTypes.MatchSettings

local ATTRS = Keys.MatchmakingAttributes
-- (map voting 2026-10-22) ReplicatedStorage: true on an arcade vote server (the client keeps its RETURNING TO LOBBY
-- for a player who leaves); a Keys entry may name it later
local NEXT_VOTE_ATTRIBUTE: string = (ATTRS :: any).MatchNextVote or "MatchNextVote"

-- (PartyUI r2 2026-11-08, D9 / D10) a party on this match server (the record's, or a late joiner's: AddParty)
export type MatchParty = { Id: string, Leader: number, Members: { number } }

export type MatchRecord = {
	MatchId: string,
	Settings: MatchSettings,
	UserIds: { number },
	CreatedAt: number,
	-- (matchmaking 2026-10-20) the playlist it was formed from and its seats (TeamSize x TeamCount / MaxPlayers);
	-- nil on a custom match's record
	QueueId: string?,
	Seats: number?,
	-- (PartyUI r2 2026-11-08, D9 / D10) the queue match's parties (2+ players each); nil = none
	Parties: { MatchParty }?,
	-- (audit 2026-11-13, round 4: server_match#7) the "ReservedServerId" flow's GUID: the key the lobby wrote this
	-- record (and listed its arcade entry) under; nil in the "AccessCode" flow
	ReservedServerId: string?,
}

-- (matchmaking 2026-10-20) TeleportData of the trip back (display hint only, CONTRACT.md).
-- (2026-11-06, live audit) Requeue: the playlist the player came for, on a trip back that means "your match is not here"
-- (REQUEUE_REASONS); the lobby searches it again for them (MatchmakingService, MatchReconnect.requeueOf).
-- (PartyUI r2 2026-11-08, D9) Party: a party's trip back (the lobby re-forms it from the PartyTrips record under Id).
export type ReturnData = { Kind: "Return", FromMatchId: string?, Reason: string?, Requeue: string?, Party: { Id: string }? }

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
	-- (2026-11-08, the round's countdown) seconds counted on the loadout screen once every player here has loaded in
	-- (HandleLoadedIn), then the round starts; nil / 0 = PrematchHold as before. RoundCountdownWait: the longest it waits
	-- for slow loaders; RoundCountdownLead: Intro this long after the count reaches 0
	RoundCountdown: number?,
	RoundCountdownWait: number?,
	RoundCountdownLead: number?,
	-- (map voting 2026-10-22) an arcade vote server's vote: default MatchVote.live (nil = no vote possible: the trip
	-- back as before); specs pass MatchVote.new on fakes
	NewVote: ((hooks: MatchVote.LiveHooks) -> MatchVote.MatchVote?)?,
	-- (map voting 2026-10-22) this server is (still) a match server; default Deployment.IsMatchServer (the Studio trip's
	-- end stops the vote and the next matches)
	IsActive: (() -> boolean)?,
	-- (map voting 2026-10-22) Notify to one player (the leave notice); default Net.Server.Fire("Notify", ...)
	Notify: ((player: Player, payload: { [string]: any }) -> ())?,
	-- (map voting 2026-10-22) the arcade registry (the entry follows the mode); default OpenMatches.new on Store
	Registry: OpenMatches.OpenMatchesRegistry?,
	LeaveLead: number?, -- (map voting 2026-10-22) default QueueConfig.Arcade.LeaveLead (1.6 s)
	-- (2026-11-06, live audit) the playlist a player was sent here for (their TeleportData Kind "Match" QueueId; nil for a
	-- reconnect or anything else); default reads Player:GetJoinData()
	JoinQueueOf: ((player: Player) -> string?)?,
	-- (PartyUI r2 2026-11-08, D9) a party's trip back: the SocialKit.PartyTrips module (default: the real one), whether a
	-- party's trips run at all (default QueueConfig.Party.KeepAfterMatch) and the trip record's life (default Party.TripTtl)
	PartyTrips: any?,
	KeepParties: boolean?,
	TripTtl: number?,
	-- (PartyUI r2 2026-11-08, D10) the next match keeps a party on one team (default Matchmaking.PartyDropInTogether)
	PartyTeams: boolean?,
	-- (audit 2026-11-13, round 4: server_match#7) ReserveFlow (default QueueConfig.Matchmaking.ReserveFlow): under
	-- "ReservedServerId" a record not found under PrivateServerId is looked up under an arrival's TeleportData key
	-- (ReservedKeyOf, default Player:GetJoinData().TeleportData.ReservedServerId) and claimed for JobId (default
	-- Deployment.GetJobId())
	ReserveFlow: string?,
	ReservedKeyOf: ((player: Player) -> string?)?,
	JobId: string?,
}

export type ReceiverState = {
	Phase: "Idle" | "Reading" | "Waiting" | "Started" | "Returning" | "Failed",
	Reason: string?,
	MatchId: string?,
	Expected: number,
	Ready: number,
	Present: number,
	LoadingHold: number?, -- (matchmaking 2026-10-20) the stretched Loading this match got, if any
	Countdown: string?, -- (2026-11-08) "Waiting" | "Running" while the round's countdown is on
	Members: { number },
	SentBack: { [string]: string }, -- UserId (string) -> why
	-- (map voting 2026-10-22) an arcade vote server: the vote runs, the matches started here, who is on the way out,
	-- the vote (MatchVote:Describe) and the playlist the server's open-match entry is listed under
	Voting: boolean?,
	Matches: number?,
	Leaving: { number }?,
	Vote: { [string]: any }?,
	ListedAs: string?,
	-- (PartyUI r2 2026-11-08, D9 / D10) the parties here
	Parties: { MatchParty }?,
}

export type MatchPlaceReceiver = {
	Run: (self: MatchPlaceReceiver) -> (boolean, string?),
	HandleMatchEnded: (self: MatchPlaceReceiver, matchId: string?) -> (),
	GetRecord: (self: MatchPlaceReceiver) -> MatchRecord?,
	-- (matchmaking 2026-10-20)
	HandlePlayerAdded: (self: MatchPlaceReceiver, player: Player) -> (),
	HandlePlayerRemoving: (self: MatchPlaceReceiver, player: Player) -> (),
	HandleLoadedIn: (self: MatchPlaceReceiver, player: Player) -> (), -- (2026-11-08) MatchLoadedIn
	HandlePhaseChanged: (self: MatchPlaceReceiver, newPhase: string, oldPhase: string?) -> (),
	HandleParticipantLeft: (self: MatchPlaceReceiver, info: any) -> (),
	IsMember: (self: MatchPlaceReceiver, userId: number) -> boolean,
	AddMember: (self: MatchPlaceReceiver, userId: number) -> (),
	ReturnAll: (self: MatchPlaceReceiver, reason: string) -> (),
	GetState: (self: MatchPlaceReceiver) -> ReceiverState,
	-- (map voting 2026-10-22) the vote's leave now (OptionId "Lobby"): (true, nil) or (false, reason)
	Leave: (self: MatchPlaceReceiver, player: Player) -> (boolean, string?),
	GetVote: (self: MatchPlaceReceiver) -> MatchVote.MatchVote?,
	-- (PartyUI r2 2026-11-08, D9 / D10)
	AddParty: (self: MatchPlaceReceiver, party: MatchParty) -> (),
	AssignLateTeam: (self: MatchPlaceReceiver, userIds: { number }, teamId: number) -> (),
}

local POLL_INTERVAL = 0.5
-- (2026-11-08) SkipPhase refuses inside a phase transition: the round's countdown tries again this often, this many times
local COUNTDOWN_RETRY, COUNTDOWN_RETRIES = 0.25, 12
local MAX_ROSTER = 64
local MAX_SEATS = 64
local MAX_ID_LENGTH = 64
local MAX_PARTIES = 16 -- (PartyUI r2 2026-11-08, D9 / D10) a record names at most this many parties
local MAX_PARTY_MEMBERS = 8
local DEFAULT_RETURN_DELAY = 1
-- (2026-11-06, live audit) trips back that mean "your match is not here": the player never played, so the lobby searches
-- the same playlist again (ReturnData.Requeue). Not MatchEnded / Quit / Aborted (they played).
local REQUEUE_REASONS: { [string]: boolean } = {
	NoMatchRecord = true,
	RecordUnavailable = true,
	NotInMatch = true,
	NobodyArrived = true,
	StartFailed = true,
}

-- (2026-11-06, live audit) The playlist in a player's arrival TeleportData (Kind "Match", not a reconnect), or nil.
local function joinQueueFromData(teleportData: any): string?
	if type(teleportData) ~= "table" or teleportData.Kind ~= "Match" or teleportData.Reconnect == true then
		return nil
	end
	local queueId = teleportData.QueueId
	if type(queueId) == "string" and #queueId > 0 and #queueId <= 64 then
		return queueId
	end
	return nil
end
-- (2026-11-06, live audit #6) the match record read: a MemoryStore error is retried (RECORD_READ_TRIES reads, waiting
-- RECORD_READ_BACKOFF x attempt between them), an empty read once more (RECORD_NIL_TRIES); at most ~3 s of the roster wait
local RECORD_READ_TRIES = 3
local RECORD_NIL_TRIES = 2
local RECORD_READ_BACKOFF = 1

-- MatchService phases with a match on (anything but Waiting / Lobby / Resetting).
local IDLE_PHASES: { [string]: boolean } = { Waiting = true, Lobby = true }
-- (map voting 2026-10-22) phases a match is live in (QUIT MATCH works there, so no "leave now" from the vote):
-- MatchPhases.IsUnderway (audit 2026-11-12, modular)
local IDLE_WAIT = 5 -- (map voting 2026-10-22) s the next match waits for MatchService to be idle after its Resetting
local IDLE_POLL = 0.25

local MatchPlaceReceiver = {}

MatchPlaceReceiver.REQUEUE_REASONS = REQUEUE_REASONS -- (2026-11-06, live audit) for specs
MatchPlaceReceiver.joinQueueFromData = joinQueueFromData

-- (PartyUI r2 2026-11-08, D9 / D10) The record's parties: at most MAX_PARTIES, each with a valid Id, a Leader among its
-- valid Members and every member on the record's roster (store data is never trusted); a bad party is dropped, not the
-- match. nil when none is left.
local function parseParties(value: any, userIds: { number }): { MatchParty }?
	if type(value) ~= "table" or #value > MAX_PARTIES then
		return nil
	end
	local parties: { MatchParty } = {}
	for _, party in value do
		if
			type(party) == "table"
			and type(party.Id) == "string"
			and #party.Id > 0
			and #party.Id <= MAX_ID_LENGTH
			and Validate.isUserId(party.Leader)
			and Validate.isArrayOf(party.Members, MAX_PARTY_MEMBERS, Validate.isUserId)
			and #party.Members > 0
			and table.find(party.Members, party.Leader) ~= nil
		then
			local onRoster = true
			for _, member in party.Members do
				if table.find(userIds, member) == nil then
					onRoster = false
					break
				end
			end
			if onRoster then
				table.insert(parties, { Id = party.Id, Leader = party.Leader, Members = table.clone(party.Members) })
			end
		end
	end
	return if #parties > 0 then parties else nil
end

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
		Parties = parseParties(value.Parties, value.UserIds), -- (PartyUI r2 2026-11-08, D9 / D10)
		-- (audit 2026-11-13, round 4: server_match#7) the "ReservedServerId" flow's GUID (its key)
		ReservedServerId = if type(value.ReservedServerId) == "string" and #value.ReservedServerId > 0 and #value.ReservedServerId <= MAX_ID_LENGTH
			then value.ReservedServerId
			else nil,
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

--[[
	(map voting 2026-10-22) The teams of the next match on an arcade vote server: everyone keeps their team from the
	previous match (`previous`: UserId -> TeamId, the record's TeamAssignments) when it exists in the new mode; the rest
	join the smallest team (ties: the lower TeamId); then the teams are never more than one apart (the highest UserId
	of the biggest team moves). Free-for-all (teamCount 0): none. Pure.
	(PartyUI r2 2026-11-08, D10) `groups` (the parties here, as lists of UserIds): a party never splits. It goes to the
	team of its lowest UserId that played one, else to the smallest team; the rebalance moves solo players first, and a
	whole party only when that brings the teams closer (a party too big to move stays, even more than one apart).
]]
function MatchPlaceReceiver.nextTeams(userIds: { number }, previous: { [number]: number }?, teamCount: number, groups: { { number } }?): { [number]: number }
	local teams: { [number]: number } = {}
	if teamCount <= 0 then
		return teams
	end
	local sizes: { number } = table.create(teamCount, 0)
	local sorted = table.clone(userIds)
	table.sort(sorted)
	-- (D10) the parties among these players (2+ of them here); groupOf[userId] = that party's sorted list
	local groupOf: { [number]: { number } } = {}
	local parties: { { number } } = {}
	if groups ~= nil then
		for _, group in groups do
			local here: { number } = {}
			for _, userId in group do
				if table.find(userIds, userId) ~= nil and groupOf[userId] == nil and table.find(here, userId) == nil then
					table.insert(here, userId)
				end
			end
			if #here >= 2 then
				table.sort(here)
				for _, userId in here do
					groupOf[userId] = here
				end
				table.insert(parties, here)
			end
		end
		-- the biggest party first (ties: the lowest UserId): the smaller ones and the solos balance around it
		table.sort(parties, function(a: { number }, b: { number }): boolean
			if #a ~= #b then
				return #a > #b
			end
			return a[1] < b[1]
		end)
	end
	local function previousTeam(userId: number): number?
		local teamId = if previous ~= nil then previous[userId] else nil
		return if type(teamId) == "number" and teamId >= 1 and teamId <= teamCount and teamId % 1 == 0 then teamId else nil
	end
	local function smallest(): number
		local best = 1
		for teamId = 2, teamCount do
			if sizes[teamId] < sizes[best] then
				best = teamId
			end
		end
		return best
	end
	-- (D10) a party with a previous team goes there, whole; one without waits until the solos with a team are placed
	local homeless: { { number } } = {}
	for _, party in parties do
		local home: number? = nil
		for _, userId in party do
			home = previousTeam(userId)
			if home ~= nil then
				break
			end
		end
		if home ~= nil then
			for _, userId in party do
				teams[userId] = home
			end
			sizes[home] += #party
		else
			table.insert(homeless, party)
		end
	end
	local unplaced: { number } = {}
	for _, userId in sorted do
		if groupOf[userId] == nil then
			local teamId = previousTeam(userId)
			if teamId ~= nil then
				teams[userId] = teamId
				sizes[teamId] += 1
			else
				table.insert(unplaced, userId)
			end
		end
	end
	for _, party in homeless do
		local best = smallest()
		for _, userId in party do
			teams[userId] = best
		end
		sizes[best] += #party
	end
	for _, userId in unplaced do
		local best = smallest()
		teams[userId] = best
		sizes[best] += 1
	end
	while true do
		local big, small = 1, 1
		for teamId = 2, teamCount do
			if sizes[teamId] > sizes[big] then
				big = teamId
			end
			if sizes[teamId] < sizes[small] then
				small = teamId
			end
		end
		local gap = sizes[big] - sizes[small]
		if gap <= 1 then
			break
		end
		local mover: number? = nil
		for _, userId in sorted do
			if teams[userId] == big and groupOf[userId] == nil then
				mover = userId
			end
		end
		if mover ~= nil then
			teams[mover :: number] = small
			sizes[big] -= 1
			sizes[small] += 1
		else
			-- (D10) only parties are left on the biggest team: the one that brings the teams closest moves whole; none can = stop
			local chosen: { number }? = nil
			for _, party in parties do
				if teams[party[1]] == big and #party < gap then
					if chosen == nil or math.abs(gap - 2 * #party) < math.abs(gap - 2 * #(chosen :: { number })) then
						chosen = party
					end
				end
			end
			if chosen == nil then
				break
			end
			for _, userId in chosen :: { number } do
				teams[userId] = small
			end
			sizes[big] -= #(chosen :: { number })
			sizes[small] += #(chosen :: { number })
		end
	end
	return teams
end

-- (PartyUI r2 2026-11-08, D10) One team of the running match, for lateTeam: the humans on it and its score.
export type LateTeam = { TeamId: number, Humans: { number }, Score: number? }

--[[
	(PartyUI r2 2026-11-08, D10) The team a party dropping into a running match lands on, whole. `placed`: UserId -> TeamId,
	the teams the match gave ON PURPOSE (the record's / the match's TeamAssignments: a late party's first arrival, or its
	members who played from the start); a member the balancer just put somewhere counts as nowhere yet, because every
	joiner is admitted as soon as they connect. A member already placed: their team. Else the team with the fewest
	humans (not counting the party's own); ties: the lower score, then the lower TeamId. nil without teams. Pure.
	TeamSize needs no check here: the team with the fewest humans is the only one that could fit the party, so a
	capacity test could only change the case where NO team fits (impossible while MaxHumans 4 = TeamSize 4), and even
	then one over-full team beats a split party (MatchMachine's _enforceTeamSize moves bots off it first).
]]
function MatchPlaceReceiver.lateTeam(members: { number }, teams: { LateTeam }, placed: { [number]: number }?): number?
	if placed ~= nil then
		for _, userId in members do
			local teamId = placed[userId]
			if type(teamId) == "number" then
				for _, row in teams do
					if row.TeamId == teamId then
						return teamId
					end
				end
			end
		end
	end
	local best: LateTeam? = nil
	local bestCount = 0
	for _, row in teams do
		local count = 0
		for _, userId in row.Humans do
			if table.find(members, userId) == nil then
				count += 1
			end
		end
		local better = best == nil
		if not better then
			local current = best :: LateTeam
			if count ~= bestCount then
				better = count < bestCount
			elseif (row.Score or 0) ~= (current.Score or 0) then
				better = (row.Score or 0) < (current.Score or 0)
			else
				better = row.TeamId < current.TeamId
			end
		end
		if better then
			best, bestCount = row, count
		end
	end
	local chosen = best
	return if chosen ~= nil then chosen.TeamId else nil
end

--[[
	(PartyUI r2 2026-11-08, D10, review) The rows lateTeam reads, one per team: the humans on the running match's `roster`
	(TeamId -> UserIds; empty before it starts) plus whoever `assignments` puts on a team but is not on it yet and is
	still expected: here and loading (`isHere`), or a member of a party the registry still lists as claiming seats
	(`claimed`, the last Keep's Parties: the registry drops a party once nobody of it is on the way or here, so a no-show
	stops counting even though its assignment stays). Pure.
]]
function MatchPlaceReceiver.lateRows(
	teamCount: number,
	roster: { [number]: { number } },
	scores: { [number]: number },
	assignments: { [number]: number }?,
	claimed: { [string]: { Leader: number, Members: { number } } }?,
	isHere: (userId: number) -> boolean
): { LateTeam }
	local rows: { LateTeam } = {}
	local counted: { [number]: boolean } = {}
	for teamId = 1, teamCount do
		local humans = table.clone(roster[teamId] or {})
		for _, userId in humans do
			counted[userId] = true
		end
		rows[teamId] = { TeamId = teamId, Humans = humans, Score = scores[teamId] or 0 }
	end
	if assignments ~= nil then
		local coming: { [number]: boolean } = {}
		for _, party in claimed or {} do
			for _, userId in party.Members do
				coming[userId] = true
			end
		end
		for userId, teamId in assignments do
			local row = rows[teamId]
			if row ~= nil and not counted[userId] and (coming[userId] or isHere(userId)) then
				table.insert(row.Humans, userId)
			end
		end
	end
	return rows
end

--[[
	(map voting 2026-10-22) The MatchSettings of the next match on an arcade vote server: the vote's `pick` (mode + map)
	as the lobby's formation would build them for that mode's arcade `playlist` (MatchFormer.BuildSettings: its bot fill,
	difficulty, duration, TeamSize), the humans here on teams (nextTeams), the previous match's time of day, and a
	NoRewards / Test match stays one. Pure.
]]
function MatchPlaceReceiver.nextSettings(
	previous: MatchRecord,
	pick: { MapId: string, ModeId: string },
	playlist: QueueConfig.Playlist,
	userIds: { number },
	groups: { { number } }? -- (PartyUI r2 2026-11-08, D10) the parties here: nextTeams keeps each on one team
): MatchSettings
	local before = previous.Settings :: any
	local teamCount = playlist.TeamCount
	local assignments = MatchPlaceReceiver.nextTeams(userIds, before.TeamAssignments, teamCount, groups)
	local plan: MatchFormer.Plan = {
		QueueId = playlist.Id,
		ModeId = pick.ModeId,
		TeamCount = teamCount,
		TeamSize = playlist.TeamSize,
		MaxPlayers = playlist.MaxPlayers,
		Entries = {},
		EntryIds = {},
		UserIds = table.clone(userIds),
		Assignments = assignments,
		HumanCount = #userIds,
		BotSlots = if playlist.BotFill then math.max(0, playlist.MaxPlayers - #userIds) else 0,
		BotFill = playlist.BotFill,
		OldestWait = 0,
	}
	local timeOfDay = if before.TimeOfDay == "Day" or before.TimeOfDay == "Dusk"
		then before.TimeOfDay
		else playlist.TimeOfDay or QueueConfig.Matchmaking.DefaultTimeOfDay
	local settings: any = MatchFormer.BuildSettings(plan, pick.MapId, playlist, timeOfDay)
	if before.NoRewards == true then
		settings.NoRewards = true
	end
	if type(before.Source) == "string" then
		settings.Source = before.Source
	end
	return settings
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
	-- (audit 2026-11-13, round 4: server_match#7) the flow, and the key this server's record was found under: its
	-- PrivateServerId, or in the "ReservedServerId" flow maybe an arrival's TeleportData key (findByTeleportKey); the
	-- record's removal and the arcade entry (readEntry / follow) use it
	local reserveFlow: string = options.ReserveFlow or (QueueConfig :: any).Matchmaking.ReserveFlow or "AccessCode"
	local serverKey: string = options.PrivateServerId
	local reservedKeyOf: (player: Player) -> string? = options.ReservedKeyOf
		or function(player: Player): string?
			if typeof(player) ~= "Instance" then
				return nil
			end
			local ok, joinData = pcall(function(): any
				return player:GetJoinData()
			end)
			local data = if ok and type(joinData) == "table" then joinData.TeleportData else nil
			local key = if type(data) == "table" then data.ReservedServerId else nil
			return if type(key) == "string" and #key > 0 and #key <= MAX_ID_LENGTH then key else nil
		end
	-- (2026-11-06, live audit) the playlist a player was sent here for (their arrival TeleportData)
	local joinQueueOf: (player: Player) -> string? = options.JoinQueueOf
		or function(player: Player): string?
			if typeof(player) ~= "Instance" then
				return nil
			end
			local ok, joinData = pcall(function(): any
				return player:GetJoinData()
			end)
			return if ok and type(joinData) == "table" then joinQueueFromData(joinData.TeleportData) else nil
		end
	local returnDelay = options.ReturnDelay or DEFAULT_RETURN_DELAY

	local record: MatchRecord? = nil
	local phase: "Idle" | "Reading" | "Waiting" | "Started" | "Returning" | "Failed" = "Idle"
	local failure: string? = nil -- why the match never started (arrivals are sent back with it)
	local returnReason: string? = nil -- the match is over: arrivals are sent back with this
	local loadingHold: number? = nil
	local members: { [number]: boolean } = {} -- the record's roster + admitted late joiners (allowed here)
	local sentBack: { [string]: string } = {}
	local receiver = {}
	-- (map voting 2026-10-22) an arcade vote server: the vote, the matches started here, who leaves from the vote, the
	-- server's open-match entry (holds the access code: server memory only), the next match being started
	local isActive: () -> boolean = options.IsActive or function(): boolean
		-- a running server (never an Edit-mode spec's receiver) that is a match server (the Studio trip's while it plays)
		return RunService:IsRunning() and Deployment.IsMatchServer()
	end
	local leaveLead: number = options.LeaveLead
		or (if type((QueueConfig :: any).Arcade) == "table" then (QueueConfig :: any).Arcade.LeaveLead else nil)
		or 1.6
	local vote: MatchVote.MatchVote? = nil
	local matches = 0
	local leaving: { [number]: boolean } = {}
	local openEntry: OpenMatches.OpenMatch? = nil
	local registry: OpenMatches.OpenMatchesRegistry? = options.Registry
	local startingNext = false
	-- (PartyUI r2 2026-11-08, D9 / D10) the parties here (the record's + late joiners': AddParty), whether their trips
	-- run (Party.KeepAfterMatch), the trip record's life, whether the next match keeps them on one team
	local parties: { [string]: MatchParty } = {}
	local onTrip: { [number]: boolean } = {} -- (review) on a party's trip back: only sent once its record is written
	local keepParties: boolean = if options.KeepParties ~= nil then options.KeepParties else (QueueConfig :: any).Party.KeepAfterMatch == true
	local tripTtl: number = options.TripTtl or (QueueConfig :: any).Party.TripTtl or 600
	local partyTeams: boolean = if options.PartyTeams ~= nil
		then options.PartyTeams
		else (QueueConfig :: any).Matchmaking.PartyDropInTogether == true

	-- (bug batch 2026-11-06, join loop) Forgets these players' reconnect records. A lobby looks the record up on every
	-- arrival and sends the player straight back to the match server it names, so a record that outlives the player's
	-- seat (the server sent them back, or closed) bounced them lobby <-> match for ReconnectTtl (15 min).
	local function forgetReconnect(players: { Player }, wait: boolean)
		local reconnect = options.Reconnect
		if reconnect == nil then
			return
		end
		local userIds: { number } = {}
		for _, player in players do
			if Validate.isUserId(player.UserId) then
				table.insert(userIds, player.UserId)
			end
		end
		if #userIds == 0 then
			return
		end
		local function run()
			local ok, problem = pcall(reconnect.ForgetAsync, reconnect, userIds)
			if not ok then
				log:Warn("reconnect records of %d player(s) could not be forgotten: %s", #userIds, tostring(problem))
			end
		end
		if wait then
			run()
		else
			task.spawn(run)
		end
	end

	-- The trip back itself (SendToLobby, else a TeleportToPlace to the lobby place).
	local function deliver(list: { Player }, data: ReturnData)
		-- (PartyUI r2 2026-11-08, review) whoever left while a record was written or a reconnect record forgotten no longer
		-- travels: the list goes straight into TeleportAsync, and a player who has gone must not be in it
		local players: { Player } = {}
		for _, player in list do
			if typeof(player) ~= "Instance" or player.Parent ~= nil then
				table.insert(players, player)
			end
		end
		if #players == 0 then
			return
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

	local function sendToLobby(players: { Player }, data: ReturnData)
		if #players == 0 then
			return
		end
		for _, player in players do
			sentBack[tostring(player.UserId)] = data.Reason or "Returned"
		end
		-- (bug batch 2026-11-06, join loop) nobody sent back may be reconnected here: forget first (waited on, so it lands
		-- before the lobby's lookup), except after a match end, whose records MatchEnded already forgot (a safety net)
		forgetReconnect(players, data.Reason ~= "MatchEnded")
		-- (2026-11-06, live audit) "your match is not here": each player's data names the playlist they came for, so the
		-- lobby searches it again (one teleport per playlist; usually one group)
		if data.Reason ~= nil and REQUEUE_REASONS[data.Reason] then
			local groups: { [string]: { Player } } = {}
			local plain: { Player } = {}
			for _, player in players do
				local okQueue, queueId = pcall(joinQueueOf, player)
				if okQueue and type(queueId) == "string" then
					local group = groups[queueId] or {}
					groups[queueId] = group
					table.insert(group, player)
				else
					table.insert(plain, player)
				end
			end
			for queueId, group in groups do
				local copy = table.clone(data)
				copy.Requeue = queueId
				deliver(group, copy)
			end
			deliver(plain, data)
			return
		end
		deliver(players, data)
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
		-- (audit 2026-11-12, server_match#1) an arrival is not on its way out: a player sent back earlier who came back into
		-- this match (searched again, seated in this open match) plays here again
		sentBack[tostring(userId)] = nil
		onTrip[userId] = nil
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

	-- (map voting 2026-10-22) the match's players here: on the roster, not sent back, not on their way out
	local function playing(): { Player }
		local list: { Player } = {}
		for _, player in options.GetPlayers() do
			local userId = player.UserId
			if members[userId] and sentBack[tostring(userId)] == nil and not leaving[userId] then
				table.insert(list, player)
			end
		end
		return list
	end

	-- (2026-11-08, user: "when a player first loads into the round they have 10 seconds till the round starts") the round's
	-- countdown: Loading is held open at StartMatch; once everyone here has loaded in (or RoundCountdownWait passed) it is
	-- cut to RoundCountdown + Lead s and the clients see the number (ReplicatedStorage RoundCountdown "Running")
	local loadedIn: { [number]: boolean } = {}
	local countdown: string? = nil

	local function clearCountdown()
		if countdown ~= nil then
			countdown = nil
			setAttribute(ATTRS.RoundCountdown, nil)
		end
	end

	local function startCountdown(triesLeft: number?)
		if countdown ~= "Waiting" then
			return
		end
		local seconds: number = options.RoundCountdown or 0
		if options.Port:SkipPhase(seconds + (options.RoundCountdownLead or 0)) then
			countdown = "Running"
			setAttribute(ATTRS.RoundCountdown, "Running")
			log:Info("round countdown: %.1f s", seconds)
			return
		end
		local tries = if triesLeft ~= nil then triesLeft else COUNTDOWN_RETRIES
		if tries > 0 and options.Port:GetPhase() == "Loading" then
			delay(COUNTDOWN_RETRY, function()
				startCountdown(tries - 1)
			end)
		else
			clearCountdown()
		end
	end

	-- everyone still here has loaded in: the count starts
	local function checkCountdown()
		if countdown ~= "Waiting" then
			return
		end
		local here = playing()
		if #here == 0 then
			return
		end
		for _, player in here do
			if not loadedIn[player.UserId] then
				return
			end
		end
		startCountdown()
	end

	-- (PartyUI r2 2026-11-08, D9) the SocialKit.PartyTrips module: read lazily, specs inject a fake; nil = no trip records
	local function partyTripsModule(): any
		if options.PartyTrips ~= nil then
			return options.PartyTrips
		end
		local module = script.Parent.Parent.PartyService.SocialKit:FindFirstChild("PartyTrips")
		if module == nil then
			return nil
		end
		local ok, loaded = pcall(require, module)
		return if ok then loaded else nil
	end

	local function partyOf(userId: number): MatchParty?
		for _, party in parties do
			if table.find(party.Members, userId) ~= nil then
				return party
			end
		end
		return nil
	end

	-- The party's members in `list`, in Members order.
	local function membersIn(party: MatchParty, list: { Player }): { Player }
		local found: { Player } = {}
		for _, userId in party.Members do
			for _, player in list do
				if player.UserId == userId then
					table.insert(found, player)
					break
				end
			end
		end
		return found
	end

	-- The party's leader when here (`here` = its members present, Members order), else the first of them: a leader who
	-- never arrived or is gone hands over to whoever is here.
	local function leaderHere(party: MatchParty, here: { Player }): number?
		for _, player in here do
			if player.UserId == party.Leader then
				return party.Leader
			end
		end
		return if here[1] ~= nil then here[1].UserId else nil
	end

	-- (D9) A member leaving alone (LOBBY, QUIT MATCH, disconnect) drops out; the next member in Members order leads.
	local function dropOut(userId: number)
		local party = partyOf(userId)
		if party == nil then
			return
		end
		local index = table.find(party.Members, userId)
		if index ~= nil then
			table.remove(party.Members, index)
		end
		if #party.Members == 0 then
			parties[party.Id] = nil
		elseif party.Leader == userId then
			party.Leader = party.Members[1]
		end
	end

	-- (D9) A party's trip back: the record first (the lobby re-forms the party from it), then one call with
	-- ReturnData.Party. A record that could not be written: the trip still goes, without Party (no re-forming).
	local function sendPartyTrip(party: MatchParty, players: { Player }, data: ReturnData)
		-- (PartyUI r2 2026-11-08, review) before anything yields (the record write): these players are on their way, so
		-- playing() no longer counts them (startNext can't seat them) and a ReturnAll in that window can't send them again
		for _, player in players do
			sentBack[tostring(player.UserId)] = data.Reason or "Returned"
			onTrip[player.UserId] = true
		end
		parties[party.Id] = nil -- over here: it re-forms in the lobby
		local userIds: { number } = {}
		for _, player in players do
			table.insert(userIds, player.UserId)
		end
		local current = record
		local trip = {
			Id = party.Id,
			Leader = if table.find(userIds, party.Leader) ~= nil then party.Leader else userIds[1],
			Members = userIds,
			MatchId = if current ~= nil then current.MatchId else nil,
			At = options.Now(),
		}
		local written = false
		local module = partyTripsModule()
		if module ~= nil then
			local ok, result = pcall(module.write, options.Store, trip, tripTtl)
			written = ok and result == true
			if not ok then
				log:Warn("party %s: the trip record could not be written: %s", party.Id, tostring(result))
			end
		end
		local tripData = table.clone(data)
		if written then
			tripData.Party = { Id = party.Id }
		end
		sendToLobby(players, tripData)
	end

	-- (D9) Everyone back to a lobby: each party's members here in their own call, everyone else in one call. A trip that
	-- means "your match is not here" (REQUEUE_REASONS) stays one call: each player searches again alone. (PartyUI r2
	-- 2026-11-08, review) Each party's trip runs in its own thread: one party's record write and teleport hold up nobody
	-- else; players already on a party's trip are left out (they go once its record is written).
	local function returnEveryone(reason: string)
		local everyone: { Player } = {}
		for _, player in options.GetPlayers() do
			if not onTrip[player.UserId] then
				table.insert(everyone, player)
			end
		end
		local data = returnData(reason)
		if not keepParties or REQUEUE_REASONS[reason] or next(parties) == nil then
			sendToLobby(everyone, data)
			return
		end
		local notSent: { Player } = {}
		for _, player in everyone do
			if sentBack[tostring(player.UserId)] == nil then
				table.insert(notSent, player)
			end
		end
		local list: { MatchParty } = {}
		for _, party in parties do
			table.insert(list, party)
		end
		local inTrip: { [number]: boolean } = {}
		for _, party in list do
			local here = membersIn(party, notSent)
			if #here >= 2 then
				for _, player in here do
					inTrip[player.UserId] = true
				end
				task.spawn(sendPartyTrip, party, here, data)
			end
		end
		local rest: { Player } = {}
		for _, player in everyone do
			if not inTrip[player.UserId] then
				table.insert(rest, player)
			end
		end
		sendToLobby(rest, data)
	end

	-- (D10) the parties as teams for the next match; nil when that is off or no party is here
	local function partyGroups(): { { number } }?
		if not partyTeams or next(parties) == nil then
			return nil
		end
		local groups: { { number } } = {}
		for _, party in parties do
			table.insert(groups, table.clone(party.Members))
		end
		return groups
	end

	local function voting(): boolean
		local current = vote
		return current ~= nil and not current:IsStopped()
	end

	local function stopVote(reason: string)
		local current = vote
		if current == nil then
			return
		end
		current:Stop(reason)
		setAttribute(NEXT_VOTE_ATTRIBUTE, nil)
	end

	local function notify(player: Player, payload: { [string]: any })
		local custom = options.Notify
		local ok, problem = pcall(function()
			if custom ~= nil then
				custom(player, payload)
			elseif typeof(player) == "Instance" and player.Parent ~= nil then
				local Net = require(ReplicatedStorage.Shared.Networking.Net) :: any
				Net.Server.Fire("Notify", player, payload)
			end
		end)
		if not ok then
			log:Warn("%s notice to %d failed: %s", tostring(payload.Kind), player.UserId, tostring(problem))
		end
	end

	-- (map voting 2026-10-22, D22) the arcade registry on the receiver's store (the same maps MatchmakingService keeps)
	local function getRegistry(): OpenMatches.OpenMatchesRegistry?
		if registry == nil and options.Store ~= nil then
			registry = OpenMatches.new({
				Store = options.Store,
				Now = options.Now,
				Ttl = QueueConfig.Matchmaking.OpenMatchTtl,
				AdmitTtl = QueueConfig.Matchmaking.OpenMatchAdmitTtl,
				Log = log,
			})
		end
		return registry
	end

	local function joinable(queueId: string?): boolean
		local playlist = if queueId ~= nil then QueueConfig.Playlists[queueId] else nil
		return playlist ~= nil and playlist.JoinInProgress == true
	end

	-- (D22) this server's registry entry, read once while the first match runs: its access code lives only there
	local function readEntry(current: MatchRecord)
		local queueId = current.QueueId
		local reg = getRegistry()
		if queueId == nil or reg == nil or not joinable(queueId) then
			return
		end
		local ok, entry = pcall(reg.Get, reg, queueId, serverKey) -- (audit 2026-11-13, round 4: server_match#7) the record's key
		if ok and entry ~= nil then
			openEntry = entry
		else
			log:Info("match %s: no open-match entry to follow (%s)", current.MatchId, if ok then "none listed" else tostring(entry))
		end
	end

	-- (D22) the next match's entry: listed under the winning mode's playlist (gone from the previous one's)
	local function follow(nextRecord: MatchRecord)
		local entry = openEntry
		local reg = getRegistry()
		if entry == nil or reg == nil then
			return
		end
		local queueId = nextRecord.QueueId
		if entry.QueueId ~= queueId then
			pcall(reg.Close, reg, entry.QueueId, serverKey) -- (audit 2026-11-13, round 4: server_match#7) the record's key
		end
		local playlist = if queueId ~= nil then QueueConfig.Playlists[queueId] else nil
		if queueId == nil or playlist == nil or playlist.JoinInProgress ~= true then
			openEntry = nil
			return
		end
		local moved = OpenMatches.moved(entry, {
			QueueId = queueId,
			MatchId = nextRecord.MatchId,
			ModeId = nextRecord.Settings.ModeId,
			MapId = nextRecord.Settings.MapId,
			TeamSize = nextRecord.Settings.TeamSize,
			MaxHumans = MatchFormer.HumanCap(playlist),
			Humans = table.clone(nextRecord.UserIds),
		}, options.Now())
		local ok, published = pcall(reg.Publish, reg, moved, QueueConfig.Matchmaking.OpenMatchTtl)
		if ok and published == true then
			openEntry = moved
		else
			log:Warn("the open-match entry could not move to %s: %s", queueId, tostring(published))
		end
	end

	local function makeVote(): MatchVote.MatchVote?
		local factory = options.NewVote or MatchVote.live
		local ok, made = pcall(factory, {
			GetPlayers = playing,
			Leave = function(player: Player): (boolean, string?)
				return (receiver :: any).Leave(receiver, player)
			end,
			OnStop = function(_reason: string)
				setAttribute(NEXT_VOTE_ATTRIBUTE, nil)
			end,
			Log = log,
		})
		if not ok then
			log:Warn("the match vote could not start: %s", tostring(made))
			return nil
		end
		return made
	end

	local function runOnStarted(current: MatchRecord)
		local onStarted = options.OnStarted
		if onStarted ~= nil then
			local okStarted, problem = pcall(onStarted, current)
			if not okStarted then
				log:Warn("OnStarted failed: %s", tostring(problem))
			end
		end
	end

	--[[
		(map voting 2026-10-22) MatchService is idle after the voted match's Resetting: the winner's mode + map start
		here with the humans here (the match just played if the winner cannot start; everyone back if that fails too).
		Nobody left: nothing starts.
	]]
	local function startNext(self: MatchPlaceReceiver)
		local current = vote
		if current == nil or current:IsStopped() or returnReason ~= nil or failure ~= nil or startingNext or not isActive() then
			return
		end
		startingNext = true
		local deadline = options.Now() + IDLE_WAIT
		while not options.Port:IsIdle() and options.Now() < deadline do
			wait(IDLE_POLL)
		end
		local previous = record
		local humans = playing()
		if previous == nil or #humans == 0 then
			log:Info("match server: nobody is left for a next match (the server closes as before)")
			startingNext = false
			stopVote("Empty")
			return
		end
		local userIds: { number } = {}
		for _, player in humans do
			table.insert(userIds, player.UserId)
		end
		table.sort(userIds)
		local picks: { { MapId: string, ModeId: string } } = {}
		local chosen = current:GetWinner()
		if chosen ~= nil then
			table.insert(picks, { MapId = chosen.MapId, ModeId = chosen.ModeId })
		end
		local replay = { MapId = previous.Settings.MapId, ModeId = previous.Settings.ModeId }
		if chosen == nil or chosen.MapId ~= replay.MapId or chosen.ModeId ~= replay.ModeId then
			table.insert(picks, replay) -- the match just played, if the winner cannot start
		end
		for _, pick in picks do
			local queueId = MatchVote.arcadePlaylistFor(pick.ModeId) or previous.QueueId
			local playlist = if queueId ~= nil then QueueConfig.Playlists[queueId] else nil
			if playlist == nil then
				continue
			end
			local settings = MatchPlaceReceiver.nextSettings(previous, pick, playlist, userIds, partyGroups())
			options.Port:SetPhaseDurations({ Results = MatchVote.resultsLength() })
			local started, result = options.Port:StartMatch(settings)
			if started then
				local nextRecord: MatchRecord = {
					MatchId = result,
					Settings = settings,
					UserIds = table.clone(userIds),
					CreatedAt = options.Now(),
					QueueId = queueId,
					Seats = playlist.MaxPlayers,
					ReservedServerId = previous.ReservedServerId, -- (audit 2026-11-13, round 4: server_match#7) the server's GUID stays
				}
				record = nextRecord
				matches += 1
				for _, userId in userIds do
					members[userId] = true
				end
				local seats = MatchPlaceReceiver.seatsOf(nextRecord)
				setAttribute(ATTRS.MatchQueueId, queueId)
				setAttribute(ATTRS.MatchTeamSize, if type(settings.TeamSize) == "number" then settings.TeamSize else nil)
				setAttribute(ATTRS.MatchSize, seats)
				setAttribute(ATTRS.MatchRosterExpected, #userIds)
				setAttribute(ATTRS.MatchRosterReady, (readyCount(userIds)))
				setAttribute(ATTRS.MatchBots, if settings.BotFill == true then math.max(0, seats - #userIds) else 0)
				for _, player in humans do
					setPlayerAttribute(player, ATTRS.MatchTeamId, teamOf(nextRecord, player.UserId))
				end
				follow(nextRecord)
				log:Info(
					"next match %s here: %s on %s, %d human(s), %d seat(s) (match %d on this server)",
					tostring(result),
					pick.ModeId,
					pick.MapId,
					#userIds,
					seats,
					matches
				)
				startingNext = false
				runOnStarted(nextRecord)
				return
			end
			log:Warn("the next match (%s on %s) did not start: %s", pick.ModeId, pick.MapId, tostring(result))
		end
		startingNext = false
		receiver.ReturnAll(self, "StartFailed")
	end

	local function fail(reason: string): (boolean, string?)
		failure = reason
		phase = "Failed"
		log:Warn("match server: %s, everyone goes back to a lobby", reason)
		stopVote(reason) -- (map voting 2026-10-22)
		sendToLobby(options.GetPlayers(), returnData(reason))
		return false, reason
	end

	--[[
		(audit 2026-11-13, round 4: server_match#7) The "ReservedServerId" flow, the record not under this server's
		PrivateServerId (a ReservedServerId server's may not be the GUID the lobby keyed it by): the arrivals' TeleportData keys
		(ReservedKeyOf). TeleportData passes through the client, so a key counts only for a record written under that very key
		(ReservedServerId) that names that player, and only once claimed for this server (UpdateAsync: ClaimedBy = JobId; a
		record another server claimed first is refused): a spoofed key cannot pull another match's record here. Each player's
		key is tried until refused (a MemoryStore error: up to RECORD_READ_TRIES times), for up to RosterWait s; the key found
		is this server's from then on. A key that is this server's own PrivateServerId (never sent to clients) shows the GUID
		is it: the record is not here, nil at once (as in the AccessCode flow). nil = none.
	]]
	local function findByTeleportKey(): MatchRecord?
		local jobId = options.JobId or Deployment.GetJobId()
		local ttl: number = (QueueConfig :: any).Matchmaking.MatchRecordTtl or 300
		local tries: { [string]: number } = {} -- "<UserId>:<key>" -> claims tried
		local deadline = options.Now() + options.RosterWait
		repeat
			for _, player in options.GetPlayers() do
				local okKey, key = pcall(reservedKeyOf, player)
				if okKey and type(key) == "string" then
					if key == options.PrivateServerId then
						return nil -- the GUID is this server's PrivateServerId, already read: no record here
					end
					local reservedKey: string = key
					local userId = player.UserId
					local mark = tostring(userId) .. ":" .. reservedKey
					local tried = tries[mark] or 0
					if tried < RECORD_READ_TRIES then
						tries[mark] = tried + 1
						local okClaim, claimed = pcall(function(): any
							return options.Store:GetSortedMap(mapName):UpdateAsync(reservedKey, function(stored: any): any
								if
									type(stored) ~= "table"
									or stored.ReservedServerId ~= reservedKey
									or type(stored.UserIds) ~= "table"
									or table.find(stored.UserIds, userId) == nil
								then
									return nil -- gone, not that flow's record of this key, or not this player's match: refused
								end
								if stored.ClaimedBy ~= nil and stored.ClaimedBy ~= jobId then
									return nil -- another server claimed it first
								end
								stored.ClaimedBy = jobId
								return stored
							end, ttl)
						end)
						local found = if okClaim and type(claimed) == "table" and claimed.ClaimedBy == jobId
							then MatchPlaceReceiver.parseRecord(claimed)
							else nil
						if found ~= nil then
							serverKey = reservedKey
							log:Info("match record %s found under user %d's TeleportData key (ReservedServerId flow)", found.MatchId, userId)
							return found
						elseif okClaim then
							tries[mark] = RECORD_READ_TRIES -- refused: not again
						else
							log:Warn("match record claim %d/%d under user %d's key failed: %s", tried + 1, RECORD_READ_TRIES, userId, tostring(claimed))
						end
					end
				end
			end
			local waiting = options.Now() < deadline
			if waiting then
				wait(POLL_INTERVAL)
			end
		until not waiting
		return nil
	end

	function receiver.Run(_self: MatchPlaceReceiver): (boolean, string?)
		phase = "Reading"
		-- (2026-11-06, live audit #6) one failed read used to cancel the whole match (everyone sent back)
		local ok, value = false, nil
		for attempt = 1, RECORD_READ_TRIES do
			ok, value = pcall(function()
				return options.Store:GetSortedMap(mapName):GetAsync(options.PrivateServerId)
			end)
			if ok and (value ~= nil or attempt >= RECORD_NIL_TRIES) then
				break
			end
			if not ok then
				log:Warn("match record read %d/%d failed: %s", attempt, RECORD_READ_TRIES, tostring(value))
			end
			if attempt < RECORD_READ_TRIES then
				wait(RECORD_READ_BACKOFF * attempt)
			end
		end
		if not ok then
			log:Warn("match record could not be read: %s", tostring(value))
			return fail("RecordUnavailable")
		end
		local parsed = MatchPlaceReceiver.parseRecord(value)
		-- (audit 2026-11-13, round 4: server_match#7) the "ReservedServerId" flow only: not under this server's
		-- PrivateServerId (it may not be the GUID): an arrival's TeleportData key, guarded and claimed (findByTeleportKey)
		if parsed == nil and reserveFlow == "ReservedServerId" then
			parsed = findByTeleportKey()
		end
		if parsed == nil then
			return fail("NoMatchRecord")
		end
		record = parsed
		-- (matchmaking 2026-10-20, F3) read once: a later instance of this reserved server must not replay it
		local removed, removeError = pcall(function()
			options.Store:GetSortedMap(mapName):RemoveAsync(serverKey) -- (audit 2026-11-13, round 4: server_match#7) where it was found
		end)
		if not removed then
			log:Warn("match record %s could not be deleted: %s", parsed.MatchId, tostring(removeError))
		end
		for _, userId in parsed.UserIds do
			members[userId] = true
		end
		-- (PartyUI r2 2026-11-08, D9 / D10) a queue match's parties
		for _, party in parsed.Parties or {} do
			parties[party.Id] = { Id = party.Id, Leader = party.Leader, Members = table.clone(party.Members) }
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
		-- (map voting 2026-10-22) an arcade vote server: the vote (only when RequestMapVote can reach it) and the clients'
		-- flag; MatchService's Results then covers the show + the vote
		if MatchVote.votesAfter(parsed.QueueId) and isActive() then
			vote = makeVote()
		end
		setAttribute(NEXT_VOTE_ATTRIBUTE, if vote ~= nil then true else nil)
		local overrides: { [string]: number } = {}
		-- (2026-11-08) the round's countdown: Loading held open (the wait for slow loaders + the count); checkCountdown cuts it
		local counted = (options.RoundCountdown or 0) > 0
		if counted then
			overrides.Loading = (options.RoundCountdownWait or 0) + (options.RoundCountdown :: number) + (options.RoundCountdownLead or 0)
		end
		-- (matchmaking 2026-10-20) the opening loadout frame: Intro no sooner than CreatedAt + PrematchHold
		local prematch = options.PrematchHold
		if prematch ~= nil and not counted then
			local wanted = parsed.CreatedAt + prematch - options.Now()
			if wanted > MatchConfig.PhaseDurations.Loading then
				overrides.Loading = math.min(wanted, options.PrematchHoldMax or wanted)
			end
		end
		if vote ~= nil then
			overrides.Results = MatchVote.resultsLength()
		end
		if next(overrides) ~= nil and options.Port:SetPhaseDurations(overrides) then
			loadingHold = overrides.Loading
		end
		local started, result = options.Port:StartMatch(parsed.Settings)
		if not started then
			return fail(if type(result) == "string" and string.sub(result, 1, 11) == "StartFailed" then "StartFailed" else tostring(result))
		end
		phase = "Started"
		matches = 1
		log:Info("match %s started: %d of %d human(s) here, %d seat(s)", parsed.MatchId, present, #parsed.UserIds, seats)
		RobloxEvents.matchFill(parsed.QueueId, present, if parsed.Settings.BotFill == true then math.max(0, seats - present) else 0) -- (audit 2026-11-13, rules + scale)
		if counted and loadingHold ~= nil then
			countdown = "Waiting"
			setAttribute(ATTRS.RoundCountdown, "Waiting")
			delay(options.RoundCountdownWait or 0, function()
				startCountdown()
			end)
			checkCountdown()
		end
		runOnStarted(parsed)
		if vote ~= nil then
			readEntry(parsed) -- (D22) for the next match's move
		end
		return true, nil
	end

	-- MatchEnded fires as the Results begin: the reconnect records go (a rejoin would land in a finished match).
	-- (bug batch 2026-11-06, join loop) MatchmakingService also calls it from BindToClose: a server that closes mid-match
	-- (its last human left) must not leave records that send rejoining players to a new, empty instance of it.
	function receiver.HandleMatchEnded(_self: MatchPlaceReceiver, _matchId: string?)
		local reconnect = options.Reconnect
		if reconnect == nil or record == nil then
			return
		end
		local everyone: { number } = {}
		for userId in members do
			table.insert(everyone, userId)
		end
		-- (audit 2026-11-12, server_match#3) only records of this match: a member who left and was sent on to another
		-- match keeps the record for that one
		reconnect:ForgetAsync(everyone, (record :: MatchRecord).MatchId)
	end

	function receiver.ReturnAll(_self: MatchPlaceReceiver, reason: string)
		if returnReason ~= nil then
			return
		end
		returnReason = reason
		if phase ~= "Failed" then
			phase = "Returning"
		end
		-- (map voting 2026-10-22) a vote server sends everyone back after all (a next match that failed, an abort): its
		-- clients show RETURNING TO LOBBY only on a Leave notice there
		if voting() then
			local data = returnData(reason)
			for _, player in playing() do
				notify(player, { Kind = "MatchTrip", Data = { Phase = "Leave", Hint = data } })
			end
		end
		stopVote(reason)
		log:Info("match server: everyone goes back to a lobby (%s)", reason)
		returnEveryone(reason) -- (PartyUI r2 2026-11-08, D9) each party in its own call
	end

	-- (map voting 2026-10-22) the vote's leave now (OptionId "Lobby": the show's LOBBY on an arcade vote server)
	function receiver.Leave(_self: MatchPlaceReceiver, player: Player): (boolean, string?)
		if failure ~= nil or returnReason ~= nil then
			return false, "Returning"
		end
		if phase ~= "Started" then
			return false, "NotStarted"
		end
		local userId = player.UserId
		if not members[userId] or sentBack[tostring(userId)] ~= nil then
			return false, "NotInMatch"
		end
		local now = options.Port:GetPhase()
		if MatchPhases.IsUnderway(now) then
			return false, "MatchLive" -- QUIT MATCH is the way out while a match runs
		end
		if leaving[userId] then
			return true, nil
		end
		-- (PartyUI r2 2026-11-08, D9) a party's leader takes every member here along; anyone else leaves alone and drops out
		local travelling: { Player } = { player }
		local trip: MatchParty? = nil
		if keepParties then
			local party = partyOf(userId)
			if party ~= nil then
				local here = membersIn(party, playing())
				if leaderHere(party, here) == userId and #here >= 2 then
					trip = party
					travelling = here
				else
					dropOut(userId)
				end
			end
		end
		local data = returnData("Quit")
		for _, traveller in travelling do
			leaving[traveller.UserId] = true
			notify(traveller, { Kind = "MatchTrip", Data = { Phase = "Leave", Hint = data } })
		end
		log:Info("user %d leaves after the match (LOBBY): back to a lobby in %.1f s", userId, leaveLead) -- (2026-11-06) also a Duel's LOBBY
		delay(leaveLead, function()
			local going: { Player } = {}
			for _, traveller in travelling do
				leaving[traveller.UserId] = nil
				if sentBack[tostring(traveller.UserId)] == nil and (typeof(traveller) ~= "Instance" or traveller.Parent ~= nil) then
					table.insert(going, traveller)
				end
			end
			if trip ~= nil and #going >= 2 then
				sendPartyTrip(trip, going, data)
				return
			end
			if trip ~= nil then
				parties[trip.Id] = nil -- (review) the others are gone: no party is left here, and no ghost for the team counts
			end
			if #going > 0 then
				sendToLobby(going, data)
			end
		end)
		return true, nil
	end

	function receiver.GetVote(_self: MatchPlaceReceiver): MatchVote.MatchVote?
		return vote
	end

	function receiver.HandlePhaseChanged(self: MatchPlaceReceiver, newPhase: string, oldPhase: string?)
		if newPhase ~= "Loading" then
			clearCountdown() -- (2026-11-08) the round is on, or the match was abandoned
		end
		if phase ~= "Started" then
			return
		end
		-- (map voting 2026-10-22) an arcade vote server votes, then plays the winner here
		local current = vote
		if current ~= nil and not current:IsStopped() and isActive() then
			if newPhase == "Results" then
				local played = record
				if played ~= nil then
					current:BeginResults({ MapId = played.Settings.MapId, ModeId = played.Settings.ModeId })
				end
				return
			elseif newPhase == "Resetting" then
				current:Lock()
				return
			elseif IDLE_PHASES[newPhase] and oldPhase == "Resetting" then
				delay(0, function()
					startNext(self) -- out of MatchService's PhaseChanged call (StartMatch must not run inside it)
				end)
				return
			elseif newPhase == "Intro" then
				current:Clear()
				return
			end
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
				dropOut(player.UserId) -- (PartyUI r2 2026-11-08, D9) leaving alone: out of the party here
				sendToLobby({ player }, returnData("Quit"))
				return
			end
		end
	end

	function receiver.HandlePlayerAdded(_self: MatchPlaceReceiver, player: Player)
		check(player)
		publishReady()
		-- (map voting 2026-10-22) a player arriving while the vote shows gets it at once
		local current = vote
		if current ~= nil and members[player.UserId] and sentBack[tostring(player.UserId)] == nil then
			current:SendState(player)
		end
	end

	-- (2026-11-08) this player's arrival screen revealed the world
	function receiver.HandleLoadedIn(_self: MatchPlaceReceiver, player: Player)
		if not loadedIn[player.UserId] then
			loadedIn[player.UserId] = true
			checkCountdown()
		end
	end

	function receiver.HandlePlayerRemoving(_self: MatchPlaceReceiver, player: Player)
		publishReady()
		-- (map voting 2026-10-22) a leaver's ballot goes
		if typeof(player) == "Instance" or type(player) == "table" then
			leaving[player.UserId] = nil
			loadedIn[player.UserId] = true -- (2026-11-08) someone who left no longer holds the round's countdown up
			checkCountdown()
			-- (PartyUI r2 2026-11-08, D9) a disconnect drops out of the party here (not one already sent back with it)
			if sentBack[tostring(player.UserId)] == nil then
				dropOut(player.UserId)
			end
			-- (audit 2026-11-12, server_match#1) gone from this server: no longer "sent back" or "on a trip" here, so a player
			-- who searches again and lands in this same open match counts again (playing(), the vote, LOBBY, the next match)
			sentBack[tostring(player.UserId)] = nil
			onTrip[player.UserId] = nil
			local current = vote
			if current ~= nil then
				current:HandlePlayerRemoving(player)
			end
		end
	end

	function receiver.IsMember(_self: MatchPlaceReceiver, userId: number): boolean
		return members[userId] == true
	end

	function receiver.AddMember(_self: MatchPlaceReceiver, userId: number)
		members[userId] = true
	end

	-- (PartyUI r2 2026-11-08, D9 / D10) A late joiner's party (their seat's claim): kept for the trip back and the next
	-- match's teams. A party already known stays as it is (a member may have dropped out since).
	function receiver.AddParty(_self: MatchPlaceReceiver, party: MatchParty)
		if
			type(party) ~= "table"
			or type(party.Id) ~= "string"
			or parties[party.Id] ~= nil
			or not Validate.isArrayOf(party.Members, MAX_PARTY_MEMBERS, Validate.isUserId)
			or #party.Members == 0
		then
			return
		end
		local leader = if table.find(party.Members, party.Leader) ~= nil then party.Leader else party.Members[1]
		parties[party.Id] = { Id = party.Id, Leader = leader, Members = table.clone(party.Members) }
	end

	-- (PartyUI r2 2026-11-08, D10) The team a late party was given (MatchmakingService's choice), in the record: the
	-- MatchTeamId of its members, a match not started yet (its roster is built from these) and the next match's teams.
	function receiver.AssignLateTeam(_self: MatchPlaceReceiver, userIds: { number }, teamId: number)
		local current = record
		if current == nil then
			return
		end
		local settings = current.Settings :: any
		local assignments = settings.TeamAssignments
		if assignments == nil then
			assignments = {}
			settings.TeamAssignments = assignments
		end
		for _, userId in userIds do
			assignments[userId] = teamId
		end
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
		local away: { number } = {}
		for userId in leaving do
			table.insert(away, userId)
		end
		table.sort(away)
		local entry = openEntry
		local partyList: { MatchParty } = {}
		for _, party in parties do
			table.insert(partyList, { Id = party.Id, Leader = party.Leader, Members = table.clone(party.Members) })
		end
		table.sort(partyList, function(a: MatchParty, b: MatchParty): boolean
			return a.Id < b.Id
		end)
		return {
			Phase = phase,
			Reason = failure or returnReason,
			MatchId = if current then current.MatchId else nil,
			Expected = if current then #current.UserIds else 0,
			Ready = ready,
			Present = present,
			LoadingHold = loadingHold,
			Countdown = countdown,
			Members = list,
			SentBack = table.clone(sentBack),
			-- (map voting 2026-10-22)
			Voting = voting(),
			Matches = matches,
			Leaving = away,
			Vote = if vote ~= nil then (vote :: MatchVote.MatchVote):Describe() else nil,
			ListedAs = if entry ~= nil then entry.QueueId else nil,
			Parties = partyList, -- (PartyUI r2 2026-11-08, D9 / D10)
		}
	end

	return receiver :: any
end

return MatchPlaceReceiver
