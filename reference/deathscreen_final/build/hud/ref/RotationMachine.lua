--!strict
--[[
	RotationMachine — the wave H server rotation (Documentation/WAVE_H.md §3, §4.1). RotationService owns
	one on the live services; specs build their own with a fake Environment and clock.

		Loading -> Round -> Results -> Voting -> Loading -> Round -> ...

	* Enable: a running match is abandoned (no results), MatchService gets the rotation's roster policy
	  (bots join on their own, humans only by deploying, nobody respawns at a reset, no lobby map between
	  rounds), every human goes to the lobby (no character, Deployed = false) and the first round starts at
	  once on a random rotation map with a mode it hosts.
	* A round is MatchService:StartMatch with RotationConfig.Modes[mode] (Duration, ScoreLimit; (Chat 39) its
	  OvertimeMax caps the sudden death of a tie at time through SetPhaseDurations { Overtime }). While it
	  loads (MatchStarted, before the roster is built) bots are added so that every team has the target size
	  (MinTeamSize while no human plays). Phase Round from Intro on (RoundEndsAt = the match end).
	* Deploy (RequestDeploy): only in Round while the match takes joiners. (Chat 47, owner request 2026-10-05:
	  friends who join together play on the same team) The team holding the most of the human's friends who play
	  in the round (came together or Roblox friends: Environment.AreFriends, answered from a cache, never a web
	  call; TestOverrides.Friends in tests); no friend there: the team with fewer players (ties: fewer humans,
	  then the lower score, then the lower TeamId). A team never takes more humans than the target (below) while
	  another has room: a friend's team full of humans counts for nothing. When the team would exceed the target
	  (max(MinTeamSize, ceil(humans / teams)), at most MaxPlayers in total) one of its rotation bots leaves;
	  MatchService:AddParticipant spawns the human. After a deploy, a leave, and every few seconds, each
	  team is brought back to the target (bots added, or rotation bots taken out; humans never).
	* Round end -> MatchService Results: phase Results for ResultsDuration, then Voting for VoteDuration with
	  min(VoteOptions, #maps) options; one ballot per player, changeable until the lock. (2026-10-11, user
	  request: the countdown skipped from 8 s to 1 s) The vote always runs its full VoteDuration: Vote.EndsAt
	  never moves, so clients count down every second to 0, where it locks. (Chat 39's early lock stays behind
	  RotationConfig.VoteLockWhenAllVoted = true: once every human present has a ballot, the lock comes
	  VoteEarlyLock (1.5 s) later; Vote.EndsAt moves up, never back.) The lock takes the
	  most voted map (ties and no votes: random among the tied) and a mode it hosts (not the previous one
	  when it hosts another) -> phase Loading (MapId / ModeId already name the next round). MatchService's
	  Results phase lasts ResultsDuration + VoteDuration; at its reset every human goes back to the lobby
	  and, once MatchService is idle, the next round starts.
	* (Chat 44, user request 2026-10-04) Every round starts with NEW bots: new usernames (BotIdentity never
	  repeats a name in a server) and new avatars. The finished round's bots stay through the results and the
	  vote (rows, voters and leavers unchanged) and leave once MatchService has reset; the next round's bots
	  join as it loads (MatchService admits them to the Loading roster, they spawn at the Intro; any still
	  joining at the Intro spawn as they are admitted). Both happen in small batches (2 out, 3 in), one per
	  Step and BATCH_GAP apart, starting the Step after MatchService's transition, so neither the reset nor the
	  map-loading frame carries ten bots' work (measured: 37 ms to remove ten at once, 11 ms to add ten); a
	  deploy first lets the rest join at once.
	  Their looks are prebuilt meanwhile (Environment.StageBotLooks = AvatarService): asked for when a round
	  ends (again at the vote lock for the chosen mode), dropped to 0 once the new bots took them, a few spares
	  (SPARE_LOOKS) while a round plays, so a refill (a leaver's slot) appears with its look at once. Within a
	  round only refills add bots (and deploys take some out).
	* Disable: rotation bots leave, the round ends at once without results (nothing is rewarded), the
	  default roster policy and phase lengths come back, humans respawn in the classic flow (Deployed = true).
	The broadcast (RotationStateChanged) goes to every player on every change, per recipient (Deployed,
	Vote.MyVote); vote counts and each option's Voters (UserIds in vote order) are coalesced to the next Step.
	Every outside effect goes through the Environment; Step() must be called regularly (10 Hz live).
	* (admin panel 2026-10-08, match helper; reference/admin_panel PLAN §6) Admin round controls:
	  StartNextRound() closes the round (vote locked or a random next round, humans to the lobby, bots retire),
	  abandons the match (no results, no rewards) and starts the next round at once; SetNextRound(mapId?, modeId?)
	  pins the next round (checked against the candidates; honoured at the vote lock, the round close and the start,
	  and the pinned map is one of the vote's options); SkipVote() opens the vote now (results screen skipped) or
	  locks it now, and lines MatchService's Results phase up with it (Environment.SkipMatchPhase, optional).
	* (admin dashboard 2026-10-14, match helper; reference/admin_dashboard PLAN §5.2 N14) SetRoundsEnabled(false): no
	  new round starts on its own after the running one (humans wait in the lobby; StartNextRound still starts one);
	  true: the next round starts at the next Step. HandleRoundClock: RoundEndsAt follows MatchService's clock when it
	  moves without a phase change (SetTimeRemaining, a pause: nil while paused, Environment.IsClockPaused, optional).
	Owner: Chat 31.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local NetTypes = require(ReplicatedStorage.Shared.Types.Net)
local RotationConfig = require(ReplicatedStorage.Shared.Config.RotationConfig)
local RotationRules = require(script.Parent.RotationRules)

type RotationState = NetTypes.RotationState
type RotationVote = NetTypes.RotationVote
type RotationPhase = NetTypes.RotationPhase
type RotationMap = RotationConfig.RotationMap
type Config = RotationConfig.RotationConfig
type Logger = Log.Logger

export type Phase = "Idle" | RotationPhase

export type RosterEntry = {
	Id: number,
	Kind: string, -- "Player" | "Bot"
	TeamId: number,
	Alive: boolean,
	Name: string?, -- the display name (bots: their generated username)
}

export type Candidate = {
	MapId: string,
	DisplayName: string,
	Modes: { string }, -- the rotation modes this map can host (config order)
}

-- Tests / dev only (RotationService:SetTestOverrides). Every field optional.
export type TestOverrides = {
	RoundDuration: number?, -- seconds of play (replaces RotationConfig.Modes[mode].Duration)
	ScoreLimit: number?, -- replaces RotationConfig.Modes[mode].ScoreLimit
	ResultsDuration: number?,
	VoteDuration: number?,
	MinTeamSize: number?,
	NoRewards: boolean?, -- rounds grant nothing (MatchSettings.NoRewards, Source "Test")
	Maps: { RotationMap }?, -- replaces RotationConfig.Maps
	Phases: { [string]: number }?, -- other MatchService phase lengths (Loading, Intro, Ended, Resetting, FinalPhase)
	Seed: number?, -- seeds the rotation's random choices
	-- (Chat 47) pairs of CombatantIds that count as friends at a deploy, on top of Environment.AreFriends (any
	-- combatant: in a one-player playtest a bot can stand in for a deployed friend)
	Friends: { { number } }?,
}

export type Environment = {
	Now: () -> number, -- server time
	Log: Logger?,

	-- Maps and modes
	GetCandidates: (maps: { RotationMap }) -> { Candidate }, -- maps that exist and host at least one listed mode
	GetTeamCount: (modeId: string) -> number, -- the mode's TeamCount (0 = free-for-all)

	-- MatchService
	GetMatchPhase: () -> string,
	StartMatch: (settings: { [string]: any }) -> string, -- raises when the match cannot start
	AbortMatch: (reason: string) -> boolean,
	SetRotationPolicy: (on: boolean) -> (),
	SetPhaseDurations: (overrides: { [string]: number }?) -> (),
	GetRoundEndsAt: () -> number?,
	GetRoster: () -> { RosterEntry }, -- the running match's participants
	GetTeamScore: (teamId: number) -> number,
	AddParticipant: (combatantId: number, teamId: number) -> (boolean, string?),

	-- Bots (BotService)
	GetBotIds: () -> { number }, -- every registered bot
	SpawnBot: () -> number?, -- a new bot (it joins the running round on its own); its CombatantId
	RemoveBot: (combatantId: number) -> (),

	-- Players
	GetPlayers: () -> { any },
	GetCombatantId: (player: any) -> number?,
	NameCollides: (botName: string, player: any) -> boolean, -- a bot named like the player (BotIdentity)
	PlayerOf: (combatantId: number) -> any?,
	Hold: (player: any) -> (), -- out of the world: the lobby (held, no character)
	Release: (player: any) -> (), -- back to the classic flow (respawns as usual)
	SetDeployed: (player: any, deployed: boolean) -> (), -- the Deployed player attribute
	SelectLoadout: (player: any, index: number) -> (),

	-- Replication
	Send: (player: any, state: RotationState) -> (),
	Changed: (state: RotationState) -> (), -- the public state (no recipient)

	-- (Chat 44) Bot looks kept prebuilt for the bots that register next (AvatarService:StageBotLooks); nil:
	-- nothing is prebuilt.
	StageBotLooks: ((count: number) -> ())?,

	-- (Chat 47) Whether two humans in the server count as friends for the team pick (they came together, or are
	-- Roblox friends: RotationService/FriendLinks). Answered from what is known, never yields; an unknown
	-- friendship is "not friends". nil: nobody counts as anyone's friend.
	AreFriends: ((player: any, other: any) -> boolean)?,

	-- (admin panel 2026-10-08) MatchService:SkipPhase(after?): ends MatchService's current timed phase (the
	-- Results phase that covers the results screen and the vote) now or `after` s from now. nil: never called.
	SkipMatchPhase: ((after: number?) -> boolean)?,
	-- (admin panel 2026-10-08) MatchService:IsTransitioning(): StartNextRound refuses while it is true. nil: false.
	IsMatchBusy: (() -> boolean)?,
	-- (admin dashboard 2026-10-14) MatchService:IsClockPaused(): RoundEndsAt is nil while it is true. nil: never paused.
	IsClockPaused: (() -> boolean)?,
}

export type MachineOptions = {
	Config: Config?,
	Random: Random?,
}

type NextRound = { MapId: string, ModeId: string }
-- (admin panel 2026-10-08) An admin's pin for the next round (SetNextRound): a map, a mode, or both.
type Pick = { MapId: string?, ModeId: string? }

type Vote = {
	Options: { Candidate },
	EndsAt: number,
	Ballots: { [any]: string },
	Order: { any }, -- the voters, oldest ballot first (a changed ballot moves to the end): RotationVoteOption.Voters
	WinnerMapId: string?,
}

type MachineData = {
	_env: Environment,
	_config: Config,
	_overrides: TestOverrides,
	_random: Random,
	_log: Logger,
	_enabled: boolean,
	_phase: Phase,
	_mapId: string,
	_modeId: string,
	_previousModeId: string?,
	_matchId: string?,
	_roundEndsAt: number?,
	_resultsEndsAt: number?,
	_vote: Vote?,
	_next: NextRound?,
	_pick: Pick?, -- (admin panel 2026-10-08) SetNextRound's pin, applied at the lock / close / start
	_starting: boolean,
	_wantStart: boolean,
	_roundsOff: boolean, -- (admin dashboard 2026-10-14) SetRoundsEnabled(false): no new round starts on its own
	_retryAt: number?,
	_failures: number, -- rounds in a row that did not start (retry back-off)
	_deployed: { [any]: boolean },
	_bots: { [number]: boolean },
	_dirty: boolean,
	_reconcileDue: boolean,
	_lastReconcile: number,
	_warned: { [string]: boolean },
	_retiring: { number }, -- (Chat 44) the finished round's bots, leaving RETIRE_BATCH per Step
	_toSpawn: number, -- (Chat 44) new bots the round that started still needs, SPAWN_BATCH per Step
	_batchAt: number, -- (Chat 44) no bot batch before this server time (a MatchService transition's own frame)
	_staged: number, -- (Chat 44) the bot looks last asked to be prebuilt
	_lastSwap: { [string]: any }?, -- (Chat 44) diagnostics of the latest round start (bots, batches, ms)
	_lastRetire: { [string]: any }?, -- (Chat 44) diagnostics of the latest round's bots leaving
	_lastDeploy: { [string]: any }?, -- (Chat 47) diagnostics of the latest deploy's team pick (friends per team)
}

-- Seconds before a round that could not start (no map, StartMatch refused) is tried again; doubles with
-- every failure in a row, up to RETRY_DELAY_MAX.
local RETRY_DELAY = 3
local RETRY_DELAY_MAX = 60
-- Seconds between two team fills while a round runs (deploys and leaves fill at once).
local RECONCILE_INTERVAL = 2
-- (Chat 44) Bot looks kept prebuilt while a round plays: the bot that takes a leaver's slot appears with its
-- real avatar at once (AvatarService builds another in the background).
local SPARE_LOOKS = 2
-- (Chat 44) Bots taken out (the finished round's) / added (the next round's) per batch, one batch per 10 Hz
-- Step: ten bots' work spread over five / four frames instead of one (Studio, measured: ~5.6 ms to remove a
-- bot with its rig and template, ~1.2 ms to add one).
local RETIRE_BATCH = 2
local SPAWN_BATCH = 3
-- (Chat 44) Seconds after a MatchService transition (Resetting, MatchStarted) before the first batch: the
-- transition's own frame (paint reset, map load, roster) carries none of it.
local BATCH_DELAY = 0.05
-- (Chat 44) Seconds from one batch to the next: every removal also runs a deferred Step (CombatantRemoving), and
-- without a gap those would run the next batches in the very next frames (measured: four batches in 40 ms).
local BATCH_GAP = 0.08
local IDLE_PHASES: { [string]: boolean } = { Waiting = true, Lobby = true }
local JOINABLE_PHASES: { [string]: boolean } = { Intro = true, Playing = true, FinalPhase = true }
-- (Chat 44) Phases a round's new bots join in (MatchService admits them to the roster from Loading on).
local JOINING_PHASES: { [string]: boolean } = { Loading = true, Intro = true, Playing = true, FinalPhase = true }
local OVERRIDE_FIELDS: { [string]: string } = {
	RoundDuration = "number",
	ScoreLimit = "number",
	ResultsDuration = "number",
	VoteDuration = "number",
	MinTeamSize = "number",
	NoRewards = "boolean",
	Maps = "table",
	Phases = "table",
	Seed = "number",
	Friends = "table",
}

local RotationMachine = {}
RotationMachine.__index = RotationMachine

-- pcall for calls whose results are not needed: (true, nil) or (false, message).
local function protect(fn: (...any) -> ...any, ...: any): (boolean, string?)
	local ok, problem = pcall(fn, ...)
	return ok, if ok then nil else tostring(problem)
end

-- A voter's UserId (a Player, or a test double with UserId); nil when it has none.
local function userIdOf(player: any): number?
	local ok, id = pcall(function(): any
		return player.UserId
	end)
	return if ok and type(id) == "number" then id else nil
end

export type RotationMachine = typeof(setmetatable({} :: MachineData, RotationMachine))

------------------------------------------------------------------------------------------------
-- Construction
------------------------------------------------------------------------------------------------

function RotationMachine.new(env: Environment, options: MachineOptions?): RotationMachine
	assert(type(env) == "table", "RotationMachine.new: env is required")
	local opts: MachineOptions = options or {}
	return setmetatable({
		_env = env,
		_config = opts.Config or RotationConfig,
		_overrides = {},
		_random = opts.Random or Random.new(),
		_log = env.Log or Log.new("RotationService"),
		_enabled = false,
		_phase = "Idle" :: Phase,
		_mapId = "",
		_modeId = "",
		_previousModeId = nil,
		_matchId = nil,
		_roundEndsAt = nil,
		_resultsEndsAt = nil,
		_vote = nil,
		_next = nil,
		_pick = nil,
		_starting = false,
		_wantStart = false,
		_roundsOff = false,
		_retryAt = nil,
		_failures = 0,
		_deployed = {},
		_bots = {},
		_dirty = false,
		_reconcileDue = false,
		_lastReconcile = -math.huge,
		_warned = {},
		_retiring = {},
		_toSpawn = 0,
		_batchAt = -math.huge,
		_staged = 0,
		_lastSwap = nil,
		_lastRetire = nil,
		_lastDeploy = nil,
	} :: MachineData, RotationMachine)
end

------------------------------------------------------------------------------------------------
-- Settings (config + test overrides)
------------------------------------------------------------------------------------------------

-- (map bots 2026-10-09) `mapId` (default: this round's map) may set its own size (RotationConfig.Maps[].MinTeamSize);
-- a test / admin override wins over both.
function RotationMachine._minTeamSize(self: RotationMachine, mapId: string?): number
	local override = self._overrides.MinTeamSize
	if override ~= nil then
		return override
	end
	local wanted = mapId or self._mapId
	for _, entry in self:_maps() do
		if entry.MapId == wanted and entry.MinTeamSize ~= nil then
			return entry.MinTeamSize
		end
	end
	return self._config.MinTeamSize
end

function RotationMachine._resultsDuration(self: RotationMachine): number
	return self._overrides.ResultsDuration or self._config.ResultsDuration
end

function RotationMachine._voteDuration(self: RotationMachine): number
	return self._overrides.VoteDuration or self._config.VoteDuration
end

function RotationMachine._maps(self: RotationMachine): { RotationMap }
	return self._overrides.Maps or self._config.Maps
end

-- MatchService phase lengths for rotation rounds: Results covers the results screen and the vote;
-- (Chat 39) Overtime = the round's mode's OvertimeMax (sudden death capped, then a draw).
function RotationMachine._phaseDurations(self: RotationMachine, modeId: string?): { [string]: number }
	local durations: { [string]: number } = {}
	local phases = self._overrides.Phases
	if phases ~= nil then
		for phase, seconds in phases do
			durations[phase] = seconds
		end
	end
	durations.Results = self:_resultsDuration() + self:_voteDuration()
	local modeSettings = if modeId ~= nil then self._config.Modes[modeId] else nil
	local cap = if modeSettings ~= nil then modeSettings.OvertimeMax else nil
	if durations.Overtime == nil and type(cap) == "number" and cap >= 0 then
		durations.Overtime = cap
	end
	return durations
end

function RotationMachine._roundSettings(self: RotationMachine, round: NextRound): { [string]: any }
	local modeSettings = self._config.Modes[round.ModeId]
	local overrides = self._overrides
	local settings: { [string]: any } = {
		ModeId = round.ModeId,
		MapId = round.MapId,
		Duration = overrides.RoundDuration or (if modeSettings then modeSettings.Duration else nil),
		ScoreLimit = overrides.ScoreLimit or (if modeSettings then modeSettings.ScoreLimit else nil),
	}
	if overrides.NoRewards == true then
		settings.NoRewards = true
		settings.Source = "Test"
	end
	return settings
end

--[[
	Tests / dev only: replaces the test overrides (nil clears them). Takes effect for the next round, the
	next vote and the next team fill. Raises on unknown fields or wrong types.
]]
function RotationMachine.SetTestOverrides(self: RotationMachine, overrides: TestOverrides?)
	if overrides == nil then
		self._overrides = {}
		return
	end
	if type(overrides) ~= "table" then
		error("RotationService:SetTestOverrides: overrides must be a table or nil", 2)
	end
	local clean: { [string]: any } = {}
	for key, value in overrides :: any do
		local expected = if type(key) == "string" then OVERRIDE_FIELDS[key] else nil
		if expected == nil then
			error("RotationService:SetTestOverrides: unknown field " .. tostring(key), 2)
		end
		if type(value) ~= expected then
			error(string.format("RotationService:SetTestOverrides: %s must be a %s", key, expected), 2)
		end
		if expected == "number" and (value ~= value or value < 0 or value == math.huge) then
			error("RotationService:SetTestOverrides: " .. key .. " must be a finite number >= 0", 2)
		end
		if key == "Friends" then
			-- (Chat 47) a list of CombatantId pairs
			for _, pair in value do
				if type(pair) ~= "table" or type(pair[1]) ~= "number" or type(pair[2]) ~= "number" then
					error("RotationService:SetTestOverrides: Friends must be a list of { CombatantId, CombatantId } pairs", 2)
				end
			end
		end
		clean[key] = value
	end
	self._overrides = clean :: TestOverrides
	local seed = clean.Seed
	if seed ~= nil then
		self._random = Random.new(seed)
	end
end

function RotationMachine.GetTestOverrides(self: RotationMachine): TestOverrides
	return table.clone(self._overrides)
end

------------------------------------------------------------------------------------------------
-- Queries
------------------------------------------------------------------------------------------------

function RotationMachine.IsEnabled(self: RotationMachine): boolean
	return self._enabled
end

-- The internal phase ("Idle" while disabled).
function RotationMachine.GetPhase(self: RotationMachine): Phase
	return self._phase
end

function RotationMachine.IsDeployed(self: RotationMachine, player: any): boolean
	return self._deployed[player] == true
end

-- The rotation bots this machine added (and has not taken out), sorted.
function RotationMachine.GetBots(self: RotationMachine): { number }
	local list: { number } = {}
	for id in self._bots do
		table.insert(list, id)
	end
	table.sort(list)
	return list
end

-- MapIds that can host a round now (RotationConfig.Maps filtered by existence and mode support).
function RotationMachine.GetCandidates(self: RotationMachine): { string }
	local ids: { string } = {}
	for _, candidate in self._env.GetCandidates(self:_maps()) do
		table.insert(ids, candidate.MapId)
	end
	return ids
end

--[[
	The RotationState for `player` (Deployed and Vote.MyVote are per recipient; nil = the public view).
	While disabled the phase reads "Loading" with empty ids (nothing is broadcast then).
]]
function RotationMachine.GetState(self: RotationMachine, player: any?): RotationState
	local vote = self._vote
	local view: RotationVote? = nil
	if vote ~= nil and (self._phase == "Voting" or self._phase == "Loading") then
		local counts: { [string]: number } = {}
		for _, mapId in vote.Ballots do
			counts[mapId] = (counts[mapId] or 0) + 1
		end
		-- Voters: UserIds per map in vote order (the same lists for every recipient)
		local voters: { [string]: { number } } = {}
		for _, voter in vote.Order do
			local mapId = vote.Ballots[voter]
			local userId = userIdOf(voter)
			if mapId ~= nil and userId ~= nil then
				local list = voters[mapId]
				if list == nil then
					list = {}
					voters[mapId] = list
				end
				table.insert(list, userId)
			end
		end
		local options = {}
		for _, option in vote.Options do
			table.insert(options, {
				MapId = option.MapId,
				DisplayName = option.DisplayName,
				Votes = counts[option.MapId] or 0,
				Voters = voters[option.MapId] or {},
			})
		end
		view = {
			Options = options,
			EndsAt = vote.EndsAt,
			MyVote = if player ~= nil then vote.Ballots[player] else nil,
			WinnerMapId = vote.WinnerMapId,
		}
	end
	local phase: RotationPhase = if self._phase == "Idle" then "Loading" else self._phase :: RotationPhase
	return {
		Phase = phase,
		MapId = self._mapId,
		ModeId = self._modeId,
		RoundEndsAt = if self._phase == "Round" then self._roundEndsAt else nil,
		Vote = view,
		Deployed = player ~= nil and self._deployed[player] == true,
	}
end

-- Diagnostics (Studio DevBridge "State", specs).
function RotationMachine.Describe(self: RotationMachine): { [string]: any }
	local deployed: { string } = {}
	for player in self._deployed do
		local ok, name = pcall(function(): any
			return player.Name
		end)
		table.insert(deployed, if ok then tostring(name) else "?")
	end
	table.sort(deployed)
	return {
		Enabled = self._enabled,
		RoundsOff = self._roundsOff, -- (admin dashboard 2026-10-14)
		Phase = self._phase,
		MapId = self._mapId,
		ModeId = self._modeId,
		PreviousModeId = self._previousModeId,
		MatchId = self._matchId,
		RoundEndsAt = self._roundEndsAt,
		ResultsEndsAt = self._resultsEndsAt,
		Next = if self._next then table.clone(self._next :: any) else nil,
		Pick = if self._pick then table.clone(self._pick :: any) else nil, -- (admin panel) SetNextRound's pin
		Vote = self:GetState(nil).Vote,
		Deployed = deployed,
		Bots = self:GetBots(),
		Overrides = self:GetTestOverrides(),
		RetryAt = self._retryAt,
		StagedLooks = self._staged, -- (Chat 44) bot looks asked to be prebuilt
		LastSwap = if self._lastSwap then table.clone(self._lastSwap) else nil, -- the latest round's fresh bots
		LastRetire = if self._lastRetire then table.clone(self._lastRetire) else nil, -- the previous round's leaving
		LastDeploy = if self._lastDeploy then table.clone(self._lastDeploy) else nil, -- (Chat 47) the latest team pick
	}
end

------------------------------------------------------------------------------------------------
-- Enable / disable
------------------------------------------------------------------------------------------------

--[[
	Starts the rotation: abandons a running match (no results), sets the rotation roster policy, sends
	every human to the lobby and starts the first round at once (random map, a mode it hosts).
	Not from inside a MatchService handler.
]]
function RotationMachine.Enable(self: RotationMachine)
	if self._enabled then
		return
	end
	local env = self._env
	if not IDLE_PHASES[env.GetMatchPhase()] then
		env.AbortMatch("Rotation starts")
	end
	self._enabled = true
	env.SetRotationPolicy(true)
	for _, player in env.GetPlayers() do
		self._deployed[player] = nil
		env.Hold(player)
		env.SetDeployed(player, false)
	end
	self._previousModeId = nil
	self._vote = nil
	self._next = nil
	self._retryAt = nil
	self._failures = 0
	self._phase = "Loading"
	self._log:Info("rotation on")
	if self._roundsOff then
		-- (admin dashboard 2026-10-14) rounds are off: the first round waits for SetRoundsEnabled(true)
		self._wantStart = true
		self:_broadcast()
	else
		self:_startNext()
	end
end

--[[
	Stops the rotation: rotation bots leave, the round ends at once without results (nothing is
	rewarded), MatchService gets its default roster policy and phase lengths back (lobby map, everyone
	respawns) and every human is back in the classic flow (Deployed = true).
]]
function RotationMachine.Disable(self: RotationMachine, reason: string)
	local env = self._env
	local wasEnabled = self._enabled
	self._enabled = false
	self._phase = "Idle"
	self._vote = nil
	self._next = nil
	self._pick = nil -- (admin panel 2026-10-08)
	self._wantStart = false
	self._retryAt = nil
	self._resultsEndsAt = nil
	self._roundEndsAt = nil
	self._dirty = false
	self._reconcileDue = false
	table.clear(self._retiring)
	self._toSpawn = 0
	self:_retireBots()
	if self._staged ~= 0 then
		self:_stageLooks(0) -- (Chat 44) no prebuilt bot looks while the rotation is off
	end
	if not wasEnabled then
		return
	end
	env.SetRotationPolicy(false)
	env.AbortMatch(reason)
	env.SetPhaseDurations(nil)
	for _, player in env.GetPlayers() do
		self._deployed[player] = nil
		env.Release(player)
		env.SetDeployed(player, true)
	end
	table.clear(self._deployed)
	self._log:Info("rotation off (%s)", reason)
end

------------------------------------------------------------------------------------------------
-- Rounds
------------------------------------------------------------------------------------------------

function RotationMachine._warnOnce(self: RotationMachine, key: string, format: string, ...: any)
	if self._warned[key] then
		return
	end
	self._warned[key] = true
	self._log:Warn(format, ...)
end

function RotationMachine._candidates(self: RotationMachine): { Candidate }
	return self._env.GetCandidates(self:_maps())
end

function RotationMachine._retryDelay(self: RotationMachine): number
	return math.min(RETRY_DELAY * 2 ^ math.max(0, self._failures - 1), RETRY_DELAY_MAX)
end

-- A random rotation map and a mode it hosts (not the previous one when it hosts another), or nil.
function RotationMachine._randomRound(self: RotationMachine): NextRound?
	local candidates = self:_candidates()
	if #candidates == 0 then
		return nil
	end
	local candidate = candidates[self._random:NextInteger(1, #candidates)]
	local modeId = RotationRules.PickMode(candidate.Modes, self._previousModeId, self._random)
	if modeId == nil then
		return nil
	end
	return { MapId = candidate.MapId, ModeId = modeId }
end

--[[
	Starts the chosen (else a random) round when MatchService is idle; otherwise waits for it. A round
	that cannot start is retried after RETRY_DELAY on a random map.
]]
function RotationMachine._startNext(self: RotationMachine): boolean
	local env = self._env
	if not IDLE_PHASES[env.GetMatchPhase()] then
		self._wantStart = true
		return false
	end
	self._wantStart = false
	self:_applyPick() -- (admin panel 2026-10-08) an admin's pin wins over the vote and the random pick
	local round = self._next or self:_randomRound()
	self._next = nil
	if round == nil then
		self._failures += 1
		self:_warnOnce("nomaps", "no rotation map can host a rotation mode (RotationConfig.Maps); retrying")
		self._retryAt = env.Now() + self:_retryDelay()
		return false
	end
	self._phase = "Loading"
	self._mapId = round.MapId
	self._modeId = round.ModeId
	self._roundEndsAt = nil
	self._resultsEndsAt = nil
	env.SetPhaseDurations(self:_phaseDurations(round.ModeId))
	self._starting = true
	local ok, result = pcall(env.StartMatch, self:_roundSettings(round))
	self._starting = false
	if not ok then
		self._failures += 1
		if self._failures <= 3 or self._failures % 10 == 0 then
			self._log:Error("round %s on %s did not start (%d): %s", round.ModeId, round.MapId, self._failures, tostring(result))
		end
		self._retryAt = env.Now() + self:_retryDelay()
		self:_broadcast()
		return false
	end
	self._failures = 0
	self._retryAt = nil
	self._matchId = tostring(result)
	self._previousModeId = round.ModeId
	self._log:Info("round %s: %s on %s", tostring(result), round.ModeId, round.MapId)
	self:_broadcast()
	return true
end

--[[
	MatchService.MatchStarted (Loading, before the roster is built): one of our rounds starts and needs its
	bots (every human is in the lobby: each team gets MinTeamSize). (Chat 44) They are all NEW bots (new names,
	the prebuilt looks), added SPAWN_BATCH per Step from the next Step on (MatchService admits them to the Loading
	roster; they spawn at the Intro), so the map-loading frame carries none of their work. A rotation bot still
	here from an earlier round leaves at once (normally none: they left during the previous round's reset).
]]
function RotationMachine.HandleMatchStarted(self: RotationMachine, matchId: string)
	if not self._enabled or not self._starting then
		return
	end
	local began = os.clock()
	table.clear(self._retiring)
	local stale = self:_retireBots()
	self._toSpawn = self:_roundBots(math.max(1, self._env.GetTeamCount(self._modeId)))
	self._batchAt = self._env.Now() + BATCH_DELAY
	self._lastSwap = {
		MatchId = matchId,
		Wanted = self._toSpawn,
		Stale = stale, -- rotation bots of an earlier round still here, removed at once
		StaleMs = (os.clock() - began) * 1000,
		Spawned = 0,
		Batches = 0,
		SpawnMs = 0, -- every batch together
		MaxBatchMs = 0,
	}
	if self._toSpawn == 0 then
		self:_stageLooks(0)
	end
end

-- MatchService.PhaseChanged (synchronous: no match may start here; Step does that).
function RotationMachine.HandleMatchPhase(self: RotationMachine, newPhase: string, _oldPhase: string)
	if not self._enabled then
		return
	end
	local env = self._env
	if JOINABLE_PHASES[newPhase] then
		-- (Chat 44) no flush of the round's last new bots here: inside MatchService's Intro transition an admitted
		-- bot would be spawned twice (at its admission and by the Intro's own spawn of the roster). A Loading
		-- shorter than the batches just lets them join during the Intro (each spawns as it is admitted).
		local endsAt = self:_roundClock() -- (admin dashboard 2026-10-14) nil while the clock is paused
		if self._phase ~= "Round" or self._roundEndsAt ~= endsAt then
			self._phase = "Round"
			self._vote = nil
			self._roundEndsAt = endsAt
			self._reconcileDue = true
			self:_broadcast()
		end
		if newPhase == "Playing" then
			self:_stageLooks(SPARE_LOOKS) -- (Chat 44) refills appear with their looks at once
		end
	elseif newPhase == "Ended" then
		-- (Chat 44) the round is over: the next round's bot looks are built during the results and the vote
		self:_stageLooks(self:_nextRoundBots(nil))
	elseif newPhase == "Results" then
		self._phase = "Results"
		self._roundEndsAt = nil
		self._resultsEndsAt = env.Now() + self:_resultsDuration()
		-- Broadcast on the next Step, after MatchService has sent MatchResults (it does so right after this
		-- phase change): clients get the results before the Results phase (Chat 34's ResultsScreen waits
		-- for them either way).
		self._dirty = true
		self:_stageLooks(self:_nextRoundBots(nil)) -- (Chat 44) also when Ended was skipped
	elseif newPhase == "Resetting" then
		self:_closeRound()
	elseif IDLE_PHASES[newPhase] then
		if self._phase ~= "Loading" then
			self:_closeRound() -- abandoned or recovered from outside: no vote, a random next round
		end
		self._wantStart = true
	end
end

-- The round is over: the vote locks (or a random next round), every human back to the lobby, Loading;
-- (Chat 44) its bots leave RETIRE_BATCH per Step from the next Step on (MatchService's reset is done then; the
-- results and the vote are over).
function RotationMachine._closeRound(self: RotationMachine)
	self._toSpawn = 0
	self._retiring = self:GetBots()
	self._batchAt = self._env.Now() + BATCH_DELAY
	self._lastRetire = { Retired = 0, Batches = 0, Ms = 0, MaxBatchMs = 0 }
	local vote = self._vote
	if vote ~= nil and vote.WinnerMapId == nil then
		self:_lockVote()
	elseif self._next == nil and (vote == nil or vote.WinnerMapId == nil) then
		self._next = self:_randomRound()
	end
	self:_applyPick() -- (admin panel 2026-10-08) e.g. a round abandoned before its vote
	self:_sendEveryoneToLobby()
	self._phase = "Loading"
	self._roundEndsAt = nil
	self._resultsEndsAt = nil
	self:_broadcast()
end

function RotationMachine._sendEveryoneToLobby(self: RotationMachine)
	local env = self._env
	for player in self._deployed do
		env.Hold(player)
		env.SetDeployed(player, false)
	end
	table.clear(self._deployed)
end

------------------------------------------------------------------------------------------------
-- Vote
------------------------------------------------------------------------------------------------

function RotationMachine._openVote(self: RotationMachine, now: number)
	local candidates = self:_candidates()
	local ids: { string } = {}
	local byId: { [string]: Candidate } = {}
	for _, candidate in candidates do
		table.insert(ids, candidate.MapId)
		byId[candidate.MapId] = candidate
	end
	local options: { Candidate } = {}
	for _, mapId in RotationRules.PickVoteOptions(ids, self._config.VoteOptions, self._random) do
		table.insert(options, byId[mapId])
	end
	-- (admin panel 2026-10-08) a pinned map is one of the options (the lock picks it: the reveal names it)
	local pick = self._pick
	local pinned = if pick ~= nil then pick.MapId else nil
	if pinned ~= nil and byId[pinned] ~= nil then
		local offered = false
		for _, option in options do
			if option.MapId == pinned then
				offered = true
				break
			end
		end
		if not offered then
			if #options >= math.max(1, self._config.VoteOptions) then
				options[#options] = byId[pinned]
			else
				table.insert(options, byId[pinned])
			end
		end
	end
	self._vote = { Options = options, EndsAt = now + self:_voteDuration(), Ballots = {}, Order = {}, WinnerMapId = nil }
	self._phase = "Voting"
	self._resultsEndsAt = nil
	if #options == 0 then
		self:_warnOnce("novote", "no rotation map can host a rotation mode: no vote")
	end
	self:_broadcast()
end

function RotationMachine._lockVote(self: RotationMachine)
	local vote = self._vote
	if vote == nil or vote.WinnerMapId ~= nil then
		return
	end
	local ids: { string } = {}
	for _, option in vote.Options do
		table.insert(ids, option.MapId)
	end
	local winner = RotationRules.TallyVotes(ids, vote.Ballots, self._random)
	vote.WinnerMapId = winner
	self._next = nil
	if winner ~= nil then
		for _, option in vote.Options do
			if option.MapId == winner then
				local modeId = RotationRules.PickMode(option.Modes, self._previousModeId, self._random)
				if modeId ~= nil then
					self._next = { MapId = winner, ModeId = modeId }
					self._mapId = winner
					self._modeId = modeId
				end
				break
			end
		end
	end
	if self._next == nil then
		self._next = self:_randomRound()
	end
	-- (admin panel 2026-10-08) an admin's pin replaces the vote's pick; the reveal shows the pinned map
	if self:_applyPick() and self._next ~= nil then
		vote.WinnerMapId = (self._next :: NextRound).MapId
		winner = vote.WinnerMapId
	end
	self:_stageLooks(self:_nextRoundBots(nil)) -- (Chat 44) the chosen mode's bot count
	self._phase = "Loading"
	self._log:Info(
		"vote locked: %s -> %s",
		tostring(winner),
		if self._next ~= nil then (self._next :: NextRound).ModeId .. " on " .. (self._next :: NextRound).MapId else "nothing"
	)
	self:_broadcast()
end

--[[
	A ballot for `mapId` (one per player, changeable until the vote locks). Returns (true, nil) or
	(false, reason): Disabled, NotVoting, NotAnOption.
]]
function RotationMachine.SubmitVote(self: RotationMachine, player: any, mapId: string): (boolean, string?)
	if not self._enabled then
		return false, "Disabled"
	end
	local vote = self._vote
	if self._phase ~= "Voting" or vote == nil or vote.WinnerMapId ~= nil then
		return false, "NotVoting"
	end
	local offered = false
	for _, option in vote.Options do
		if option.MapId == mapId then
			offered = true
			break
		end
	end
	if not offered then
		return false, "NotAnOption"
	end
	if vote.Ballots[player] ~= mapId then
		vote.Ballots[player] = mapId
		local at = table.find(vote.Order, player)
		if at ~= nil then
			table.remove(vote.Order, at)
		end
		table.insert(vote.Order, player) -- vote order: a changed ballot is the newest on its map
		self._dirty = true
		self:_checkEarlyLock(self._env.Now())
	end
	return true, nil
end

--[[
	(Chat 39) Every human present has voted: the vote locks RotationConfig.VoteEarlyLock seconds from now.
	EndsAt only ever moves up (a changed ballot, a joiner or a leaver never extends it); the regular lock in
	Step does the rest. Called after each ballot and every Step (a leaver can complete the set).
	(2026-10-11, user request: "when voting it skips the actuall time like from example 8 seconds goes to 1
	second") Only with RotationConfig.VoteLockWhenAllVoted = true (off): a solo human's ballot moved EndsAt from
	8 s away to 1.5 s away. Off, the vote runs its full VoteDuration and EndsAt never moves.
]]
function RotationMachine._checkEarlyLock(self: RotationMachine, now: number)
	if self._config.VoteLockWhenAllVoted ~= true then
		return
	end
	local delay = self._config.VoteEarlyLock
	local vote = self._vote
	if type(delay) ~= "number" or delay < 0 or vote == nil or self._phase ~= "Voting" or vote.WinnerMapId ~= nil then
		return
	end
	local players = self._env.GetPlayers()
	if #players == 0 then
		return
	end
	for _, player in players do
		if vote.Ballots[player] == nil then
			return
		end
	end
	local at = now + delay
	if at < vote.EndsAt then
		vote.EndsAt = at
		self._dirty = true
		self._log:Info("every player voted: the vote locks in %.1f s", delay)
	end
end

------------------------------------------------------------------------------------------------
-- (admin panel 2026-10-08, match helper) Admin round controls (reference/admin_panel PLAN §6)
------------------------------------------------------------------------------------------------

-- MatchService phases of a round that started (or is starting) and has not reached its results yet.
local ROUND_PHASES: { [string]: boolean } = { Loading = true, Intro = true, Playing = true, FinalPhase = true, Ended = true }

-- The round `pick` names now (checked against the current candidates), or nil when it can't be played.
-- A map without a mode: a mode it hosts (not the previous one when it hosts another). A mode without a map:
-- the map already chosen (the vote's) when it hosts the mode, else a random map that does.
function RotationMachine._resolvePick(self: RotationMachine, pick: Pick): NextRound?
	local candidates = self:_candidates()
	local mapId, modeId = pick.MapId, pick.ModeId
	if mapId ~= nil then
		for _, candidate in candidates do
			if candidate.MapId == mapId then
				if modeId ~= nil then
					return if table.find(candidate.Modes, modeId) ~= nil then { MapId = mapId, ModeId = modeId } else nil
				end
				local picked = RotationRules.PickMode(candidate.Modes, self._previousModeId, self._random)
				return if picked ~= nil then { MapId = mapId, ModeId = picked } else nil
			end
		end
		return nil
	end
	if modeId == nil then
		return nil
	end
	local chosen = self._next
	local hosting: { Candidate } = {}
	for _, candidate in candidates do
		if table.find(candidate.Modes, modeId) ~= nil then
			if chosen ~= nil and chosen.MapId == candidate.MapId then
				return { MapId = candidate.MapId, ModeId = modeId }
			end
			table.insert(hosting, candidate)
		end
	end
	if #hosting == 0 then
		return nil
	end
	return { MapId = hosting[self._random:NextInteger(1, #hosting)].MapId, ModeId = modeId }
end

-- Turns the admin's pin (if any) into the next round; true when it did. The pin is used up either way.
function RotationMachine._applyPick(self: RotationMachine): boolean
	local pick = self._pick
	if pick == nil then
		return false
	end
	self._pick = nil
	local round = self:_resolvePick(pick)
	if round == nil then
		self._log:Info("the pinned next round (%s on %s) can't be played now: ignored", tostring(pick.ModeId), tostring(pick.MapId))
		return false
	end
	self._next = round
	self._mapId = round.MapId
	self._modeId = round.ModeId
	self._log:Info("next round pinned: %s on %s", round.ModeId, round.MapId)
	return true
end

--[[
	Pins the next round: `mapId` (a rotation map) and/or `modeId` (a rotation mode; with a map, one that map
	hosts); both nil clears the pin. Checked against the candidates now and again when it is used. It replaces
	the vote's pick at the lock (the pinned map is one of the vote's options when the vote opens later), or the
	random pick of a round closed without a vote. Between rounds (the vote has locked) it applies to the round
	that starts next; while a round loads, to the one after it. Returns (true, nil) or (false, reason): Disabled,
	UnknownMap (not a rotation map that can host a round), MapCannotHostMode, UnknownMode (no rotation map hosts it).
]]
function RotationMachine.SetNextRound(self: RotationMachine, mapId: string?, modeId: string?): (boolean, string?)
	if (mapId ~= nil and type(mapId) ~= "string") or (modeId ~= nil and type(modeId) ~= "string") then
		error("RotationService:SetNextRound: mapId and modeId must be strings or nil", 2)
	end
	if not self._enabled then
		return false, "Disabled"
	end
	if mapId == nil and modeId == nil then
		self._pick = nil
		return true, nil
	end
	local candidates = self:_candidates()
	if mapId ~= nil then
		local found: Candidate? = nil
		for _, candidate in candidates do
			if candidate.MapId == mapId then
				found = candidate
				break
			end
		end
		if found == nil then
			return false, "UnknownMap"
		end
		if modeId ~= nil and table.find(found.Modes, modeId) == nil then
			return false, "MapCannotHostMode"
		end
	else
		local hosted = false
		for _, candidate in candidates do
			if table.find(candidate.Modes, modeId :: string) ~= nil then
				hosted = true
				break
			end
		end
		if not hosted then
			return false, "UnknownMode"
		end
	end
	self._pick = { MapId = mapId, ModeId = modeId }
	self._log:Info("next round pin: %s on %s", tostring(modeId or "any mode"), tostring(mapId or "any map"))
	if self._phase == "Loading" and not ROUND_PHASES[self._env.GetMatchPhase()] then
		-- between rounds (the vote locked, or none): the round that starts next
		self:_applyPick()
		self:_broadcast()
	end
	return true, nil
end

--[[
	The next round as far as it is known: the admin's pin ({ MapId?, ModeId?, Pinned = true }), else the chosen
	next round ({ MapId, ModeId, Pinned = false }), else nil.
]]
function RotationMachine.GetNextRound(self: RotationMachine): { MapId: string?, ModeId: string?, Pinned: boolean }?
	local pick = self._pick
	if pick ~= nil then
		return { MapId = pick.MapId, ModeId = pick.ModeId, Pinned = true }
	end
	local nextRound = self._next
	if nextRound ~= nil then
		return { MapId = nextRound.MapId, ModeId = nextRound.ModeId, Pinned = false }
	end
	return nil
end

--[[
	The map vote now. Results (the results screen): the vote opens at once ("Opened"), and MatchService's Results
	phase is set to end with it. Voting: the vote locks at once ("Locked"; the pin, if any, wins), and MatchService's
	Results phase ends once the reveal has read (VoteEarlyLock). Returns (true, "Opened" | "Locked") or (false,
	reason): Disabled, NotVoting.
]]
function RotationMachine.SkipVote(self: RotationMachine): (boolean, string?)
	if not self._enabled then
		return false, "Disabled"
	end
	local env = self._env
	local now = env.Now()
	local skipMatchPhase = env.SkipMatchPhase
	if self._phase == "Results" then
		self:_openVote(now)
		local vote = self._vote
		if vote ~= nil and skipMatchPhase ~= nil and env.GetMatchPhase() == "Results" then
			local ok, problem = protect(skipMatchPhase, math.max(0, vote.EndsAt - now))
			if not ok then
				self._log:Error("SkipVote: MatchService's results could not follow the vote: %s", tostring(problem))
			end
		end
		self._log:Info("results skipped: the vote is open")
		return true, "Opened"
	end
	local vote = self._vote
	if self._phase == "Voting" and vote ~= nil and vote.WinnerMapId == nil then
		self:_lockVote()
		if skipMatchPhase ~= nil and env.GetMatchPhase() == "Results" then
			local reveal = self._config.VoteEarlyLock
			local ok, problem = protect(skipMatchPhase, if type(reveal) == "number" and reveal >= 0 then reveal else 0)
			if not ok then
				self._log:Error("SkipVote: MatchService's results could not end: %s", tostring(problem))
			end
		end
		return true, "Locked"
	end
	return false, "NotVoting"
end

--[[
	The next round now: the round is closed (an open vote locks, else the pin or a random next round; every human
	back to the lobby; the round's bots retire), the match is abandoned (no results, nothing is rewarded) and the
	next round starts at once. The close comes first: once a vote has locked the rotation is already "Loading" and
	the abort's idle phase change would not close the round (deployed humans stayed out of the lobby).
	Not from inside a MatchService handler. Returns (true, nil) or (false, reason): Disabled, Busy (a MatchService
	transition or a round start is running), AbortFailed, Retrying (the round did not start; the rotation retries).
]]
function RotationMachine.StartNextRound(self: RotationMachine): (boolean, string?)
	if not self._enabled then
		return false, "Disabled"
	end
	local env = self._env
	if self._starting then
		return false, "Busy"
	end
	local isBusy = env.IsMatchBusy
	if isBusy ~= nil then
		local ok, busy = pcall(isBusy)
		if not ok or busy == true then
			return false, "Busy"
		end
	end
	if not IDLE_PHASES[env.GetMatchPhase()] then
		self:_closeRound()
		local ok, problem = pcall(env.AbortMatch, "Next round (admin)")
		if not ok then
			self._log:Error("StartNextRound: the round could not be abandoned: %s", tostring(problem))
			self._wantStart = true
			return false, "AbortFailed"
		end
	end
	local started = self:_startNext()
	self._log:Info("next round requested: %s", if started then "started" else "retrying")
	return started, if started then nil else "Retrying"
end

--[[
	(admin dashboard 2026-10-14, match helper; PLAN §5.2 N14) Rounds on / off. Off: no new round starts on its own after
	the running one (its results and vote still run; every human then waits in the lobby while the rotation reads
	"Loading"). On: the next round starts at the next Step (at once when the rotation is already waiting). The running
	round is never touched; StartNextRound still starts one round while rounds are off. Kept through Disable / Enable
	(a test suspension) until it is switched back.
]]
function RotationMachine.SetRoundsEnabled(self: RotationMachine, on: boolean)
	if type(on) ~= "boolean" then
		error("RotationService:SetRoundsEnabled: on must be a boolean", 2)
	end
	if self._roundsOff == not on then
		return
	end
	self._roundsOff = not on
	self._log:Info("rounds %s (admin)", if on then "on" else "off: no new round after this one")
end

function RotationMachine.AreRoundsEnabled(self: RotationMachine): boolean
	return not self._roundsOff
end

-- (admin dashboard 2026-10-14) The round end clients count down to: nil while MatchService's clock is paused (they
-- read the paused MatchEndsAt then, which stands still).
function RotationMachine._roundClock(self: RotationMachine): number?
	local env = self._env
	local isPaused = env.IsClockPaused
	if isPaused ~= nil then
		local ok, paused = pcall(isPaused)
		if ok and paused == true then
			return nil
		end
	end
	return env.GetRoundEndsAt()
end

--[[
	(admin dashboard 2026-10-14) MatchService's round clock moved without a phase change (SetTimeRemaining, a pause, a
	resume; RotationService calls this on the MatchEndsAt / MatchClockPaused attributes): RoundEndsAt follows and is
	broadcast when it changed. Only during a round.
]]
function RotationMachine.HandleRoundClock(self: RotationMachine)
	if not self._enabled or self._phase ~= "Round" then
		return
	end
	local endsAt = self:_roundClock()
	if endsAt ~= self._roundEndsAt then
		self._roundEndsAt = endsAt
		self:_broadcast()
	end
end

------------------------------------------------------------------------------------------------
-- Teams and bots
------------------------------------------------------------------------------------------------

-- A new rotation bot (a new name and look); true when it was added.
function RotationMachine._spawnBot(self: RotationMachine): boolean
	local ok, id = pcall(self._env.SpawnBot)
	if ok and type(id) == "number" then
		self._bots[id] = true
		return true
	elseif not ok then
		self._log:Error("a rotation bot could not be added: %s", tostring(id))
	end
	return false
end

function RotationMachine._removeBot(self: RotationMachine, id: number)
	self._bots[id] = nil
	local ok, problem = protect(self._env.RemoveBot, id)
	if not ok then
		self._log:Error("rotation bot %d could not be removed: %s", id, tostring(problem))
	end
end

-- (Chat 44) Every rotation bot leaves (the round they played is over); how many.
function RotationMachine._retireBots(self: RotationMachine): number
	local list = self:GetBots()
	for _, id in list do
		self:_removeBot(id)
	end
	return #list
end

-- (Chat 44) Adds up to `count` of the new bots the round still needs; how many were added.
function RotationMachine._spawnQueued(self: RotationMachine, count: number): number
	local added = 0
	for _ = 1, math.min(count, self._toSpawn) do
		self._toSpawn -= 1
		if self:_spawnBot() then
			added += 1
		end
	end
	if self._toSpawn == 0 then
		self:_stageLooks(0) -- every new bot took its prebuilt look: none kept while the round loads
	end
	return added
end

-- (Chat 44) Every new bot the round still needs joins now (a human deploys: the team pick needs them all).
function RotationMachine._flushSpawns(self: RotationMachine)
	if self._toSpawn <= 0 then
		return
	end
	local began = os.clock()
	local added = self:_spawnQueued(self._toSpawn)
	self:_noteBatch(self._lastSwap, "Spawned", added, os.clock() - began, "SpawnMs")
end

-- (Chat 44) Adds a batch's numbers to a diagnostics table (LastSwap / LastRetire); At = os.clock() of each batch.
function RotationMachine._noteBatch(_self: RotationMachine, record: { [string]: any }?, countKey: string, count: number, seconds: number, msKey: string)
	if record == nil then
		return
	end
	local ms = seconds * 1000
	record[countKey] = (record[countKey] or 0) + count
	record[msKey] = (record[msKey] or 0) + ms
	record.Batches = (record.Batches or 0) + 1
	record.MaxBatchMs = math.max(record.MaxBatchMs or 0, ms)
	local at = record.At
	if type(at) ~= "table" then
		at = {}
		record.At = at
	end
	table.insert(at, os.clock())
end

--[[
	(Chat 44) One batch of a round change per Step, never in the frame of a MatchService transition
	(BATCH_DELAY) and at least BATCH_GAP apart: the finished round's bots leave first (RETIRE_BATCH at a time),
	then the new round's join (SPAWN_BATCH at a time).
]]
function RotationMachine._runBatches(self: RotationMachine, now: number)
	if now < self._batchAt then
		return
	end
	if #self._retiring > 0 then
		local began = os.clock()
		local removed = 0
		while removed < RETIRE_BATCH and #self._retiring > 0 do
			local id = table.remove(self._retiring, 1) :: number
			if self._bots[id] then
				self:_removeBot(id)
				removed += 1
			end
		end
		self._batchAt = now + BATCH_GAP
		self:_noteBatch(self._lastRetire, "Retired", removed, os.clock() - began, "Ms")
		return
	end
	if self._toSpawn > 0 and JOINING_PHASES[self._env.GetMatchPhase()] then
		local began = os.clock()
		local added = self:_spawnQueued(SPAWN_BATCH)
		self._batchAt = now + BATCH_GAP
		self:_noteBatch(self._lastSwap, "Spawned", added, os.clock() - began, "SpawnMs")
	end
end

-- Bots a round of `teamCount` teams starts with: each team at the target size without humans (they deploy
-- from the lobby), less the bots that are not the rotation's (they join the round too).
function RotationMachine._roundBots(self: RotationMachine, teamCount: number, mapId: string?): number
	local target = RotationRules.TargetTeamSize(self:_minTeamSize(mapId), 0, teamCount, self._config.MaxPlayers)
	local others = 0
	for _, id in self._env.GetBotIds() do
		if not self._bots[id] then
			others += 1 -- someone else's bot: it joins the round too
		end
	end
	return math.max(0, teamCount * target - others)
end

-- (Chat 44) The next round's bots (its mode: `modeId`, else the vote's pick, else this round's).
function RotationMachine._nextRoundBots(self: RotationMachine, modeId: string?): number
	local nextRound = self._next
	local mode = modeId or (if nextRound ~= nil then nextRound.ModeId else self._modeId)
	return self:_roundBots(math.max(1, self._env.GetTeamCount(mode)), if nextRound ~= nil then nextRound.MapId else nil)
end

-- (Chat 44) Asks the environment to keep `count` bot looks prebuilt (AvatarService); a failure only warns.
function RotationMachine._stageLooks(self: RotationMachine, count: number)
	self._staged = count
	local stage = self._env.StageBotLooks
	if stage == nil then
		return
	end
	local ok, problem = protect(stage, count)
	if not ok then
		self._log:Warn("bot looks could not be prebuilt: %s", tostring(problem))
	end
end

type TeamView = { Count: RotationRules.TeamCount, Fill: RotationRules.TeamFill }

-- The running round's teams 1..TeamCount: counts for the team pick and the bots for the fill.
function RotationMachine._teams(self: RotationMachine): ({ TeamView }, number)
	local env = self._env
	local teamCount = env.GetTeamCount(self._modeId)
	local views: { TeamView } = {}
	local byTeam: { [number]: TeamView } = {}
	for teamId = 1, teamCount do
		local view: TeamView = {
			Count = { TeamId = teamId, Players = 0, Humans = 0, Score = env.GetTeamScore(teamId), Friends = 0 },
			Fill = { TeamId = teamId, Humans = 0, Bots = {} },
		}
		table.insert(views, view)
		byTeam[teamId] = view
	end
	local humans = 0
	for _, entry in env.GetRoster() do
		local view = byTeam[entry.TeamId]
		if entry.Kind == "Player" then
			humans += 1
		end
		if view ~= nil then
			view.Count.Players += 1
			if entry.Kind == "Player" then
				view.Count.Humans += 1
				view.Fill.Humans += 1
			else
				table.insert(view.Fill.Bots, { Id = entry.Id, Alive = entry.Alive, Managed = self._bots[entry.Id] == true })
			end
		end
	end
	return views, humans
end

-- Every team back to the target size: bots in, or rotation bots out (only while the round takes joiners).
function RotationMachine._reconcile(self: RotationMachine, now: number)
	self._lastReconcile = now
	self._reconcileDue = false
	if not JOINABLE_PHASES[self._env.GetMatchPhase()] or self._toSpawn > 0 then
		return -- (Chat 44) the round's new bots are still joining: they are its fill
	end
	local views, humans = self:_teams()
	if #views == 0 then
		return
	end
	local target = RotationRules.TargetTeamSize(self:_minTeamSize(), humans, #views, self._config.MaxPlayers)
	local fills: { RotationRules.TeamFill } = {}
	for _, view in views do
		table.insert(fills, view.Fill)
	end
	local plan = RotationRules.PlanFill(fills, target)
	for _, id in plan.Remove do
		self:_removeBot(id)
	end
	for _ = 1, RotationRules.CountAdds(plan) do
		self:_spawnBot() -- MatchService balances it onto the smallest team: the one that needs it
	end
end

-- (Chat 47) The combatants TestOverrides.Friends pairs with `combatantId` (tests / dev).
function RotationMachine._forcedFriends(self: RotationMachine, combatantId: number): { [number]: boolean }
	local forced: { [number]: boolean } = {}
	local testPairs = self._overrides.Friends
	if testPairs ~= nil then
		for _, pair in testPairs do
			if pair[1] == combatantId then
				forced[pair[2]] = true
			elseif pair[2] == combatantId then
				forced[pair[1]] = true
			end
		end
	end
	return forced
end

--[[
	(Chat 47) The deploying human's friends in the running round, per team: humans it came together with or who
	are its Roblox friends (Environment.AreFriends: a cache, never a web call; an error counts as "not friends"),
	and the test pairs of TestOverrides.Friends.
]]
function RotationMachine._friendsByTeam(self: RotationMachine, player: any, combatantId: number): { [number]: number }
	local env = self._env
	local forced = self:_forcedFriends(combatantId)
	local areFriends = env.AreFriends
	local counts: { [number]: number } = {}
	for _, entry in env.GetRoster() do
		if entry.Id ~= combatantId then
			local friend = forced[entry.Id] == true
			if not friend and areFriends ~= nil and entry.Kind == "Player" then
				local other = env.PlayerOf(entry.Id)
				if other ~= nil and other ~= player then
					local ok, result = pcall(areFriends, player, other)
					friend = ok and result == true
				end
			end
			if friend then
				counts[entry.TeamId] = (counts[entry.TeamId] or 0) + 1
			end
		end
	end
	return counts
end

--[[
	Lobby SPAWN: `player` joins the running round. Returns (true, nil) or (false, reason): Disabled,
	Loading (between rounds), RoundOver (results / vote / time up), NoCombatant, AlreadyDeployed, NoTeam,
	or MatchService:AddParticipant's reason.
	(Chat 47) The team: the one holding the most of its friends with room for one more human (RotationRules.PickTeam
	with the deploy's target as the human cap), else the balance order.
]]
function RotationMachine.Deploy(self: RotationMachine, player: any, loadoutIndex: number?): (boolean, string?)
	if not self._enabled then
		return false, "Disabled"
	end
	if self._phase ~= "Round" then
		return false, if self._phase == "Loading" then "Loading" else "RoundOver"
	end
	local env = self._env
	local combatantId = env.GetCombatantId(player)
	if combatantId == nil then
		return false, "NoCombatant"
	end
	if self._deployed[player] then
		return false, "AlreadyDeployed"
	end
	if not JOINABLE_PHASES[env.GetMatchPhase()] then
		return false, "RoundOver"
	end
	self:_flushSpawns() -- (Chat 44) the round's bots are all in before the team pick
	-- (Chat 36 request) a rotation bot that carries this player's name leaves first: its team is then the
	-- smaller one, so the player takes its slot, and no name appears twice in feeds or results.
	for _, entry in env.GetRoster() do
		if entry.Kind ~= "Player" and self._bots[entry.Id] and entry.Name ~= nil and env.NameCollides(entry.Name, player) then
			self:_removeBot(entry.Id)
		end
	end
	local views, humans = self:_teams()
	-- (Chat 47) the target once this human is in: also the most humans a team may take
	local target = RotationRules.TargetTeamSize(self:_minTeamSize(), humans + 1, #views, self._config.MaxPlayers)
	local friends = self:_friendsByTeam(player, combatantId)
	local counts: { RotationRules.TeamCount } = {}
	local friendTeams: { [string]: number } = {}
	for _, view in views do
		local onTeam = friends[view.Count.TeamId] or 0
		view.Count.Friends = onTeam
		if onTeam > 0 then
			friendTeams[tostring(view.Count.TeamId)] = onTeam
		end
		table.insert(counts, view.Count)
	end
	local teamId = RotationRules.PickTeam(counts, target)
	if teamId == nil then
		return false, "NoTeam"
	end
	local withFriends = RotationRules.JoinsFriends(counts, teamId)
	local chosen = views[teamId]
	if chosen.Count.Players + 1 > target then
		local bot = RotationRules.PickBotToRemove(chosen.Fill.Bots)
		if bot ~= nil then
			self:_removeBot(bot) -- makes room before the human joins
		end
	end
	if loadoutIndex ~= nil then
		env.SelectLoadout(player, loadoutIndex)
	end
	self._deployed[player] = true -- before the spawn: HandleRespawned must not send it back to the lobby
	local ok, reason = env.AddParticipant(combatantId, teamId)
	if not ok then
		self._deployed[player] = nil
		self._reconcileDue = true
		return false, reason
	end
	env.SetDeployed(player, true)
	-- (Chat 47) Friends: the chosen team holds friends; Balance: no friend plays; FriendsFull: friends play, but
	-- on teams already full of humans
	local rule = if withFriends then "Friends" elseif next(friendTeams) ~= nil then "FriendsFull" else "Balance"
	self._lastDeploy = {
		Player = tostring((player :: any).Name),
		CombatantId = combatantId,
		TeamId = teamId,
		Target = target,
		Friends = friendTeams, -- TeamId (string) -> friends playing on it
		Rule = rule,
	}
	self:_reconcile(env.Now())
	self:_sendTo(player)
	if rule == "Balance" then
		self._log:Info("%s deployed on team %d", tostring((player :: any).Name), teamId)
	else
		local parts: { string } = {}
		for _, view in views do
			table.insert(parts, string.format("team %d: %d", view.Count.TeamId, view.Count.Friends or 0))
		end
		self._log:Info(
			"%s deployed on team %d (%s; friends %s)",
			tostring((player :: any).Name),
			teamId,
			rule,
			table.concat(parts, ", ")
		)
	end
	return true, nil
end

------------------------------------------------------------------------------------------------
-- Players and combatants
------------------------------------------------------------------------------------------------

-- A human combatant appeared (join): the lobby while the rotation runs, the classic flow otherwise.
function RotationMachine.HandlePlayerAdded(self: RotationMachine, player: any)
	local env = self._env
	if self._enabled then
		self._deployed[player] = nil
		env.Hold(player)
		env.SetDeployed(player, false)
		self:_sendTo(player)
	else
		env.SetDeployed(player, true)
	end
end

--[[
	A human spawned (RespawnService.Respawned): one who is not deployed while the rotation runs goes back
	to the lobby at once (a spawn that was already in flight when it was held still completes).
]]
function RotationMachine.HandleRespawned(self: RotationMachine, player: any)
	if self._enabled and not self._deployed[player] then
		self._env.Hold(player)
	end
end

-- A player left the server: no deploy, no ballot.
function RotationMachine.HandlePlayerRemoving(self: RotationMachine, player: any)
	self._deployed[player] = nil
	local vote = self._vote
	if vote ~= nil and vote.Ballots[player] ~= nil and vote.WinnerMapId == nil then
		vote.Ballots[player] = nil
		local at = table.find(vote.Order, player)
		if at ~= nil then
			table.remove(vote.Order, at)
		end
		self._dirty = true
	end
	self._reconcileDue = true
end

-- A combatant was unregistered (a bot taken out, a player leaving): the teams are refilled at the next Step.
function RotationMachine.HandleCombatantRemoved(self: RotationMachine, combatantId: number, player: any?)
	self._bots[combatantId] = nil
	if player ~= nil then
		self._deployed[player] = nil
	end
	self._reconcileDue = true
end

-- MatchService.ParticipantLeft: a QUIT MATCH sends the player back to the lobby (MatchService benched it).
function RotationMachine.HandleParticipantLeft(self: RotationMachine, info: any)
	if not self._enabled or type(info) ~= "table" or info.Reason ~= "Quit" or type(info.CombatantId) ~= "number" then
		return
	end
	local player = self._env.PlayerOf(info.CombatantId)
	if player == nil or not self._deployed[player] then
		return
	end
	self._deployed[player] = nil
	self._env.SetDeployed(player, false)
	self._reconcileDue = true
	self:_sendTo(player)
end

------------------------------------------------------------------------------------------------
-- Replication
------------------------------------------------------------------------------------------------

function RotationMachine._sendTo(self: RotationMachine, player: any)
	if not self._enabled then
		return
	end
	local ok, problem = protect(self._env.Send, player, self:GetState(player))
	if not ok then
		self._log:Warn("RotationStateChanged to %s failed: %s", tostring((player :: any).Name), tostring(problem))
	end
end

-- The current state to `player` (late joiners: ClientReady). Nothing while disabled.
function RotationMachine.SendState(self: RotationMachine, player: any)
	self:_sendTo(player)
end

function RotationMachine._broadcast(self: RotationMachine)
	if not self._enabled then
		return
	end
	self._dirty = false
	for _, player in self._env.GetPlayers() do
		self:_sendTo(player)
	end
	local ok, problem = protect(self._env.Changed, self:GetState(nil))
	if not ok then
		self._log:Error("StateChanged handler failed: %s", tostring(problem))
	end
end

------------------------------------------------------------------------------------------------
-- Stepping
------------------------------------------------------------------------------------------------

-- Timers (results -> vote -> lock), round starts and retries, team fills, coalesced broadcasts.
function RotationMachine.Step(self: RotationMachine)
	if not self._enabled then
		return
	end
	local now = self._env.Now()
	-- (Chat 44) the finished round's bots leaving / the new round's joining, a batch per Step
	self:_runBatches(now)
	local resultsEndsAt = self._resultsEndsAt
	if self._phase == "Results" and resultsEndsAt ~= nil and now >= resultsEndsAt then
		self:_openVote(now)
	end
	if self._phase == "Voting" then
		self:_checkEarlyLock(now)
	end
	local vote = self._vote
	if self._phase == "Voting" and vote ~= nil and vote.WinnerMapId == nil and now >= vote.EndsAt then
		self:_lockVote()
	end
	local retryAt = self._retryAt
	if retryAt ~= nil and now >= retryAt then
		self._retryAt = nil
		self._wantStart = true
	end
	if self._wantStart and not self._roundsOff then -- (admin dashboard 2026-10-14) rounds off: wait
		self:_startNext()
	end
	if self._phase == "Round" and (self._reconcileDue or now - self._lastReconcile >= RECONCILE_INTERVAL) then
		self:_reconcile(now)
	end
	if self._dirty then
		self:_broadcast()
	end
end

return RotationMachine
