--!strict
--[[
	MatchMachine — the match phase machine and the MatchContext implementation
	(Documentation/MODE_API.md). MatchService owns one; tests build their own with a fake
	environment and a fake clock.

	    Waiting -> Lobby -> Loading -> Intro -> Playing -> FinalPhase -> Ended -> Results -> Resetting -> Lobby

	The machine runs matches; it never knows how a mode scores or who wins. Everything
	mode-specific goes through the ModeDefinition callbacks with a MatchContext. Every mode callback
	runs protected and must not yield: an error (or a yield) is logged and ends the match safely
	with a Draw whose Reason is "Error". Every outside effect (services, replication, clock) goes
	through the MatchEnvironment, so the machine is deterministic under test.

	Driving: call Boot() once, then Step(dt) every server tick. StartMatch/EndMatch are the public
	entry points; RequestEnd from a mode and EndMatch during a transition are deferred to the next
	step so transitions never nest.

	(Chat 31, wave H rotation) A RosterPolicy (SetRosterPolicy) decides who joins a match on their own
	(the rotation: bots only; humans deploy through AddParticipant), who respawns when a match resets and
	whether the lobby map comes back between matches. AbortMatch abandons a match at once (no results, no
	rewards). Results keep a row for every player who left the server mid-match (Left = true) and carry
	each row's DisplayName / AvatarUserId / Left.
	(Chat 49) Every participant's time in the round is measured on the play clock (Playing / FinalPhase /
	overtime; dead time counts) from its deploy or the start of play to the end or its leave; each results row
	carries PlayedSeconds and Participation (its share of DurationPlayed), which ProgressionService scales the
	base reward by.
	(admin panel 2026-10-08, match helper, CONTRACT §4 / PLAN §6) Additive admin controls: EndMatch(reason, options?)
	takes { Winner?: TeamId, NoRewards?: boolean } (a forced team winner replaces the mode's DetermineWinner result;
	NoRewards tags the match Source "Test" so ProgressionService grants nothing); SkipPhase(after?) ends a timed
	phase now the way its timer would; SetTimeRemaining(seconds) moves the regulation clock; IsTransitioning().
	(audit 2026-11-13, round 5: server_match#14) SettleNow(reason): a match in Playing / FinalPhase ends now and goes straight to
	Results (MatchEnded fires), for MatchService:SettleForShutdown at a server close.
	(match end build, helper A, 2026-10-09; reference/match_end/CONTRACT.md §2) KillBonus.Best keeps each combatant's
	longest streak. _finishRows ends by building results.Showcase, the round-end show's data: every row still in the
	round (bots too, never Left rows) ranked by Shared/Modes/MatchScore, the MVP, the top MatchEndConfig.TopCount
	with their best streak, main weapon, skin and Shared/Modes/Accolades titles, and team totals. The "MVP" medal
	moves to that MVP (off every other row; none when nobody scored).
	(2026-10-13, weapons screen build, helper S; decision D11) WeaponKills also counts a special's splats under its
	SpecialId, for the Weapons screen's ability cards (mainWeaponOf still only picks guns and subs).
	(admin dashboard 2026-10-14, match helper; reference/admin_dashboard PLAN §5.2 N14) PauseClock / ResumeClock /
	IsClockPaused: the round clock of a live match (Playing / FinalPhase, not overtime) stops where it is (no call-outs,
	no time up, no FinalPhase switch; the play clock _elapsed stops too, so time played / Participation leave the pause
	out) and goes on from there. While paused the published end (MatchEndsAt / PhaseEndsAt) is held at the top of the
	second the clients show (they round the time left up), moved along every CLOCK_REFRESH s, so every HUD clock stands
	still. Replicated as the attribute MatchClockPaused; a phase that is not live (the end, an abort) drops the pause.
	(live check 2026-10-14, code review #1) A pause nobody lifts resumes by itself after MaxClockPause s (config key,
	default CLOCK_MAX_PAUSE = 600) and logs a warning: an admin who paused and left can't hold a round forever.
	Owner: Chat 09 (time played: Chat 49).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Combat = require(ReplicatedStorage.Shared.Types.Combat)
local Core = require(ReplicatedStorage.Shared.Types.Core)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Match = require(ReplicatedStorage.Shared.Types.Match)
local Paint = require(ReplicatedStorage.Shared.Types.Paint)
local MatchConfig = require(ReplicatedStorage.Shared.Config.MatchConfig)
local MatchEndConfig = require(ReplicatedStorage.Shared.Config.MatchEndConfig)
local TeamConfig = require(ReplicatedStorage.Shared.Config.TeamConfig)
local MatchPhases = require(ReplicatedStorage.Shared.Modes.MatchPhases)
local KillRewards = require(ReplicatedStorage.Shared.Modes.KillRewards)
local MatchScore = require(ReplicatedStorage.Shared.Modes.MatchScore)
local Accolades = require(ReplicatedStorage.Shared.Modes.Accolades)
local WeaponSlots = require(ReplicatedStorage.Shared.Weapons.WeaponSlots)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local LeaveRules = require(script.Parent.LeaveRules)
local MatchResults = require(script.Parent.MatchResults)

type Combatant = Core.Combatant
type CombatantId = Core.CombatantId
type TeamId = Core.TeamId
type Connection = Core.Connection
type Signal<T...> = Core.Signal<T...>
type MatchPhase = Match.MatchPhase
type MatchSettings = Match.MatchSettings
type MatchContext = Match.MatchContext
type ModeDefinition = Match.ModeDefinition
type WinnerResult = Match.WinnerResult
type MatchResultsT = Match.MatchResults
type ObjectiveEvent = Match.ObjectiveEvent
type EliminationEvent = Combat.EliminationEvent
type Loadout = Combat.Loadout
type WeaponId = Combat.WeaponId
type TurfCoverage = Paint.TurfCoverage
type Config = MatchConfig.MatchConfig
type Logger = Log.Logger
type Stats = MatchResults.Stats
-- (match end 2026-10-09) Best: the longest Streak this round (Showcase BestStreak)
type KillBonus = { Headshots: number, Dominations: number, Streak: number, Best: number }

export type StatName = "Kills" | "Deaths" | "Assists" | "TurfPoints"

--[[
	Everything the machine needs from the outside world. The live implementation
	(MatchService/Environment) wraps the real services; tests pass fakes. Every function must be
	safe to call at any time (the live one skips services that are not implemented yet).
]]
export type MatchEnvironment = {
	Now: () -> number, -- server time (workspace:GetServerTimeNow())
	NewMatchId: () -> string,

	-- Participants (CharacterService) and match events.
	GetCombatants: () -> { Combatant },
	CombatantAdded: Signal<Combatant>?,
	CombatantRemoving: Signal<Combatant>?,
	Eliminated: Signal<EliminationEvent>?,
	Respawned: Signal<Combatant>?,
	ObjectiveEvent: Signal<ObjectiveEvent>?,

	-- Maps (MapService), paint (TurfGridService, PaintService), objectives (ObjectiveService).
	HasMap: (mapId: string) -> boolean,
	MapSupportsMode: (mapId: string, modeId: string) -> boolean,
	LoadMap: (mapId: string) -> Model?,
	UnloadMap: () -> (),
	GetActiveMapId: () -> string?,
	PrepareMap: (map: Model) -> (), -- register paint surfaces, reset paint, load spawns
	ResetPaint: () -> (),
	GetTurfCoverage: () -> TurfCoverage,
	ResetTurfPoints: () -> (),
	GetTurfPoints: (combatantId: CombatantId) -> number,
	-- (Chat 09B) isParticipant = the roster query: objectives ignore combatants outside the match.
	SetupObjectives: (map: Model, modeId: string, isParticipant: (combatantId: CombatantId) -> boolean) -> (),
	ClearObjectives: () -> (),

	-- Teams (TeamService).
	ConfigureTeams: (teamType: Match.TeamType, teamCount: number, paletteId: string?) -> (),
	-- (Chat 28) roster: the match roster, the only combatants the team balancer counts.
	AssignTeams: (combatants: { Combatant }, assignments: { [number]: TeamId }?, roster: { Combatant }?) -> (),
	SetTeam: (combatantId: CombatantId, teamId: TeamId) -> (), -- (Chat 09B) TeamSize caps
	ResetTeams: () -> (),
	SetFriendlyFire: (enabled: boolean) -> (),

	-- Spawning, combat state and weapons (RespawnService, DamageService, WeaponService).
	SetRespawnEnabled: (enabled: boolean) -> (),
	SetRespawnDelay: (seconds: number) -> (),
	SpawnNow: (combatantId: CombatantId) -> (),
	ResetCombatant: (combatantId: CombatantId) -> (),
	GetLoadout: (combatantId: CombatantId) -> Loadout?,
	Equip: (combatantId: CombatantId, loadout: Loadout) -> boolean,
	-- (Chat 09B) A player's saved, equippable loadout (InventoryService); nil for bots.
	GetPreferredLoadout: (combatantId: CombatantId) -> Loadout?,

	-- Replication (ReplicatedStorage attributes, Net messages).
	SetAttribute: (name: string, value: any) -> (),
	FireAll: (message: string, payload: any) -> (),
	FireTo: (player: Player, message: string, payload: any) -> (),

	-- (Chat 27B) Takes a combatant who quit the match out of the world until the match resets
	-- (live: Dead state + character removed, so RespawnService does not bring it back). Optional:
	-- environments without it leave the character where it is.
	Bench: ((combatantId: CombatantId) -> ())?,
	-- (2026-10-11, the match HUD's Lobby button) Seconds since the combatant last lost health (math.huge: never).
	-- Read only while the roster policy has a QuitCombatLock. Optional: without it nobody counts as in combat.
	SecondsSinceDamage: ((combatantId: CombatantId) -> number)?,
	-- (2026-10-12, live fix: slow devices) Whether a human combatant's client has the round's map (live:
	-- RespawnService:HasClientMap, fed by its MapReady). Loading waits for every human's (MatchConfig.MapReady).
	-- Optional: without it Loading ends on its timer alone.
	MapReady: ((combatant: Combatant) -> boolean)?,
	-- (top 3 show, t3-server, 2026-10-21; reference/top3_show/build/CONTRACT.md "Data") The match-end Showcase's Top 3
	-- extras. GetLifetimeSplats: a player's lifetime splats before this match is granted (live: the profile's
	-- Stats.Kills through DataService); nil for bots and while no profile is loaded. RewardsWithheld: true when the
	-- grant right after skips the combatant in a rewarded match (live: an admin who used a power this round,
	-- ProgressionService's RewardPolicy). GetTop3Spots: the active map's enabled Showcase/Top3 spots, name and weight
	-- (live: Shared/Maps/Top3Spots.list). Optional: without them the Top entries have no Lifetime and the Showcase no
	-- Spot.
	GetLifetimeSplats: ((combatantId: CombatantId) -> number?)?,
	RewardsWithheld: ((combatantId: CombatantId) -> boolean)?,
	GetTop3Spots: (() -> { { Name: string, Weight: number } })?,
}

--[[
	(Chat 27B) A participant left the running match before it ended: QUIT MATCH ("Quit") or a
	disconnect ("Disconnected"), players only. Hook for ranked abandon penalties (Chat 22) and
	match-place teleports (phase 2): MatchService.ParticipantLeft.
]]
export type LeaveInfo = {
	MatchId: string,
	ModeId: string,
	MapId: string,
	CombatantId: CombatantId,
	UserId: number?,
	Reason: "Quit" | "Disconnected",
	Ranked: boolean, -- MatchSettings.Ranked
	NoRewards: boolean, -- MatchSettings.NoRewards (tests / practice)
	Phase: MatchPhase, -- when it happened
	Elapsed: number, -- seconds of play so far
	Remaining: number, -- regulation seconds left (0 in overtime)
}

--[[
	(admin panel 2026-10-08) EndMatch options. Winner: a team of the running match (team modes) that wins instead of
	the mode's DetermineWinner pick. NoRewards: the results grant nothing (Source "Test", like a test match).
]]
export type EndOptions = {
	Winner: TeamId?,
	NoRewards: boolean?,
}

export type ModeProvider = {
	Get: (self: any, modeId: string) -> ModeDefinition?,
	ResolveSettings: (self: any, settings: MatchSettings) -> (ModeDefinition, MatchSettings),
}

--[[
	(Chat 31) Who joins a match and what a reset does (the wave H rotation, RotationService). Every field is
	optional; nil keeps the default behaviour.
]]
export type RosterPolicy = {
	-- Combatants that join on their own: the roster built in Loading and mid-match CombatantAdded joiners.
	-- nil = everyone. Anyone else joins only through AddParticipant (the rotation's deploy path).
	AutoJoin: ((combatant: Combatant) -> boolean)?,
	-- Combatants respawned when a match resets (Resetting -> idle, AbortMatch). nil = everyone.
	SpawnOnReset: ((combatant: Combatant) -> boolean)?,
	-- true: no lobby map between matches (the match map stays until the next match loads its own).
	KeepMap: boolean?,
	-- (Chat 44) false: QUIT MATCH is refused (LeaveMatch -> "QuitDisabled"); the rotation's players leave a
	-- round only by leaving the server (a quit + redeploy would dodge splats). nil / true: QUIT MATCH allowed.
	AllowQuit: boolean?,
	-- (2026-10-11, user request: the match HUD's Lobby button) Seconds after a combatant last lost health in which
	-- QUIT MATCH is refused (LeaveMatch -> "InCombat", read through env.SecondsSinceDamage): leaving for the lobby
	-- cannot dodge a splat mid-fight. nil / 0 = no lock.
	QuitCombatLock: number?,
	-- (Chat 44) Who starts this server's matches ("Rotation"); nil = anyone. Matchmaking's launchers (queue
	-- matches, custom lobbies) start nothing while it is set (MatchPort:IsReserved).
	Owner: string?,
}

-- (Chat 31) What a departed participant looked like when it left (its results row, Left = true).
type LeaverInfo = { TeamId: TeamId, Name: string, AvatarUserId: number? }

-- (Chat 49) A participant's time in the round on the play clock (_elapsed): Played = the seconds banked by its
-- earlier stints, Since = where its current stint started (nil while it is not on the roster).
type Presence = { Played: number, Since: number? }

export type MachineOptions = {
	Environment: MatchEnvironment,
	Modes: ModeProvider,
	Config: Config?,
	Logger: Logger?,
	OnPhaseChanged: ((newPhase: MatchPhase, oldPhase: MatchPhase) -> ())?,
	OnMatchStarted: ((matchId: string, settings: MatchSettings) -> ())?,
	OnMatchEnded: ((results: MatchResultsT) -> ())?,
	OnParticipantLeft: ((info: LeaveInfo) -> ())?, -- (Chat 27B)
}

type ActiveMatch = {
	Id: string,
	Index: number,
	Mode: ModeDefinition,
	Settings: MatchSettings,
	Source: Match.MatchSource, -- (Chat 24B, L1) who started it; copied into the results
	RosterUserIds: { [number]: boolean }?, -- (Chat 24B, L2) a custom match's players; nil = everyone
	MapId: string,
	Map: Model?,
	Context: MatchContext?,
	Roster: { [CombatantId]: Combatant },
	Departed: { [CombatantId]: Combatant },
	Leavers: { [CombatantId]: LeaverInfo }, -- (Chat 31) participants removed mid-match (disconnects, bots)
	Benched: { [CombatantId]: boolean }, -- (Chat 27B) quit this match: kept out of the world until it resets
	Presence: { [CombatantId]: Presence }, -- (Chat 49) each participant's time in the round (results rows)
	RosterReady: boolean,
	Loadouts: { [CombatantId]: Loadout }, -- (Chat 09B) each participant's loadout when it joined
	Stats: { [CombatantId]: Stats },
	-- (2026-10-07, Gameplay Polishing) per combatant: headshot splats, Dominating streaks and the current streak
	-- (splats in a row without being splatted); copied to the results rows (Headshots / Dominations); (match end
	-- 2026-10-09) and Best, the longest streak (results.Showcase BestStreak)
	KillBonus: { [CombatantId]: KillBonus },
	-- (weapon showroom, 2026-10-08, S18) per combatant: splats per killing weapon item; copied to the results rows
	-- (WeaponKills), which ProgressionService adds to the profile
	WeaponKills: { [CombatantId]: { [string]: number } },
	TeamScores: { [TeamId]: number },
	CombatantScores: { [CombatantId]: number },
	Duration: number,
	FinalPhaseDuration: number,
	PlayStartedAt: number?,
	RegulationEndsAt: number?,
	Overtime: boolean,
	OvertimeStartedAt: number?,
	EndReason: string?,
	FrozenElapsed: number?,
	FrozenRemaining: number?,
	FrozenCoverage: TurfCoverage?,
	Failed: boolean,
	FailureMessage: string?,
	PendingEnd: string?,
	ScoresFrozen: boolean,
	Finalizing: boolean,
	RespawnEnabled: boolean,
	Winner: WinnerResult?,
	-- (admin panel 2026-10-08) EndMatch options.Winner: replaces the mode's DetermineWinner result at Results
	ForcedWinner: WinnerResult?,
	Results: MatchResultsT?,
	Connections: { Connection },
	Callouts: { [string]: boolean },
	LastCountdown: number?,
	ReadyCalloutAt: number?,
	ScoresDirty: boolean,
	LastScoreBroadcast: number,
	LastStatsPoll: number,
}

-- (admin dashboard 2026-10-14) A paused round clock: when it stopped, the regulation / phase time left then, the
-- offset up to the top of the second the clients show, and when the published end is moved along next.
type ClockPause = {
	MatchId: string,
	At: number,
	Left: number,
	PhaseLeft: number?,
	Offset: number,
	RefreshAt: number,
}

type MachineData = {
	_env: MatchEnvironment,
	_modes: ModeProvider,
	_config: Config,
	_phaseOverrides: { [string]: number },
	_policy: RosterPolicy, -- (Chat 31)
	_log: Logger,
	_onPhaseChanged: ((MatchPhase, MatchPhase) -> ())?,
	_onMatchStarted: ((string, MatchSettings) -> ())?,
	_onMatchEnded: ((MatchResultsT) -> ())?,
	_onParticipantLeft: ((LeaveInfo) -> ())?,
	_phase: MatchPhase,
	_phaseStartedAt: number,
	_phaseEndsAt: number?,
	_match: ActiveMatch?,
	_lastResults: MatchResultsT?,
	_matchCount: number,
	_rotationIndex: number,
	_lastLobbyCheck: number,
	_busy: number,
	_booted: boolean,
	_destroyed: boolean,
	_warned: { [string]: boolean },
	_pause: ClockPause?, -- (admin dashboard 2026-10-14) PauseClock
	_lobbyOverride: string?, -- (2026-10-18) SetLobbyMapOverride: a Studio test run's lobby map
}

local MATCH_ATTRIBUTES = Keys.MatchAttributes
-- (admin dashboard 2026-10-14) the paused-clock attribute, and how often a paused clock's published end is moved along
-- (clients round the time left up: well under a second keeps the shown number still)
local CLOCK_PAUSED_ATTRIBUTE: string = (Keys.MatchAttributes :: any).MatchClockPaused or "MatchClockPaused"
local CLOCK_REFRESH = 0.25
-- (admin dashboard 2026-10-14) the published end sits this far under the top of the shown second (never on the
-- boundary itself, where rounding noise could show the next second up)
local CLOCK_TOP_MARGIN = 0.001
-- (live check 2026-10-14, code review #1) a pause nobody lifts resumes by itself after this many seconds (the config's
-- MaxClockPause wins): a Turf War round has no other end, so a forgotten pause would hold the server's round forever
local CLOCK_MAX_PAUSE = 600
local STAT_ATTRIBUTES: { [StatName]: string } = {
	Kills = Keys.CombatantAttributes.Kills,
	Deaths = Keys.CombatantAttributes.Deaths,
	Assists = Keys.CombatantAttributes.Assists,
	TurfPoints = Keys.CombatantAttributes.TurfPoints,
}
local STAT_NAMES: { StatName } = { "Kills", "Deaths", "Assists", "TurfPoints" }
-- (2026-10-21, FinalGameplayHUD D11) the live splat streak's record attribute ("Streak" until Keys has it)
local STREAK_ATTRIBUTE: string = (Keys.CombatantAttributes :: any).Streak or "Streak"
-- (Chat 39) "Overtime" is the sudden-death cap (replaces MatchConfig.Overtime.MaxDuration; the rotation sets it).
local OVERRIDABLE_PHASES = {
	Lobby = true,
	Loading = true,
	Intro = true,
	Ended = true,
	Results = true,
	Resetting = true,
	FinalPhase = true,
	Overtime = true,
}

local MatchMachine = {}
MatchMachine.__index = MatchMachine

export type MatchMachine = typeof(setmetatable({} :: MachineData, MatchMachine))

------------------------------------------------------------------------------------------------
-- Helpers
------------------------------------------------------------------------------------------------

local function isFiniteNumber(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function isInteger(value: any): boolean
	return isFiniteNumber(value) and value % 1 == 0
end

local function isNonEmptyString(value: any): boolean
	return type(value) == "string" and string.find(value, "%S") ~= nil
end

-- (Chat 31) A combatant's name for its results row: DisplayName, else Name, else "#<id>".
local function displayNameOf(combatant: Combatant): string
	local name: any = combatant.DisplayName
	if type(name) == "string" and name ~= "" then
		return name
	end
	local fallback: any = combatant.Name
	if type(fallback) == "string" and fallback ~= "" then
		return fallback
	end
	return "#" .. tostring(combatant.Id)
end

-- (Chat 31) Whose avatar a combatant wears: its record's AvatarUserId, else a player's own UserId.
local function avatarOf(combatant: Combatant): number?
	local record: any = combatant.Record
	if typeof(record) == "Instance" then
		local value: any = record:GetAttribute(Keys.CombatantAttributes.AvatarUserId)
		if isInteger(value) and value > 0 then
			return value
		end
	end
	local player: any = combatant.Player
	if player ~= nil then
		local ok, userId = pcall(function(): any
			return player.UserId
		end)
		if ok and isInteger(userId) and userId > 0 then
			return userId
		end
	end
	return nil
end

-- Humans before bots, then by Id: roster caps and balancing are deterministic.
local function participantOrder(a: Combatant, b: Combatant): boolean
	local aBot, bBot = a.Kind == "Bot", b.Kind == "Bot"
	if aBot ~= bBot then
		return not aBot
	end
	return a.Id < b.Id
end

--[[
	Runs fn(...) to completion in a fresh coroutine and returns (true, firstResult) or
	(false, message). A callback that yields is cancelled and reported as an error.
]]
local function runNoYield(fn: any, ...: any): (boolean, any)
	if type(fn) ~= "function" then
		return false, "callback is not a function"
	end
	local args = table.pack(...)
	local finished, succeeded = false, false
	local value: any = nil
	local thread = coroutine.create(function()
		local ok, result = xpcall(fn, debug.traceback, table.unpack(args, 1, args.n))
		succeeded = ok
		value = result
		finished = true
	end)
	local resumed, resumeError = coroutine.resume(thread)
	if not resumed then
		return false, tostring(resumeError)
	end
	if not finished then
		pcall(task.cancel, thread)
		return false, "callback yielded (mode callbacks must not yield)"
	end
	if not succeeded then
		return false, tostring(value)
	end
	return true, value
end

-- pcall for callbacks that return nothing: (true, nil) or (false, message).
local function protect(fn: any, ...: any): (boolean, string?)
	local ok, problem = pcall(fn, ...)
	return ok, if ok then nil else tostring(problem)
end

local function newStats(): Stats
	return { Kills = 0, Deaths = 0, Assists = 0, TurfPoints = 0 }
end

local function copyCoverage(coverage: TurfCoverage): TurfCoverage
	return { TotalScoreableCells = coverage.TotalScoreableCells, ByOwner = table.clone(coverage.ByOwner) }
end

local function deepCopy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, child in value do
		copy[key] = deepCopy(child)
	end
	return copy
end

-- Unfrozen deep copy of a config table (tests and dev tools tweak copies, never MatchConfig).
function MatchMachine.CopyConfig(config: Config?): Config
	return deepCopy(config or MatchConfig) :: Config
end

------------------------------------------------------------------------------------------------
-- Construction
------------------------------------------------------------------------------------------------

function MatchMachine.new(options: MachineOptions): MatchMachine
	assert(type(options) == "table", "MatchMachine.new: options are required")
	assert(type(options.Environment) == "table", "MatchMachine.new: options.Environment is required")
	assert(type(options.Modes) == "table", "MatchMachine.new: options.Modes is required")
	return setmetatable({
		_env = options.Environment,
		_modes = options.Modes,
		_config = options.Config or MatchConfig,
		_phaseOverrides = {},
		_policy = {},
		_log = options.Logger or Log.new("MatchService"),
		_onPhaseChanged = options.OnPhaseChanged,
		_onMatchStarted = options.OnMatchStarted,
		_onMatchEnded = options.OnMatchEnded,
		_onParticipantLeft = options.OnParticipantLeft,
		_phase = "Waiting" :: MatchPhase,
		_phaseStartedAt = 0,
		_phaseEndsAt = nil,
		_match = nil,
		_lastResults = nil,
		_matchCount = 0,
		_rotationIndex = 0,
		_lastLobbyCheck = -math.huge,
		_busy = 0,
		_booted = false,
		_destroyed = false,
		_warned = {},
		_pause = nil,
		_lobbyOverride = nil,
	} :: MachineData, MatchMachine)
end

-- Loads the lobby map and enters Waiting. Call once, before the first Step.
function MatchMachine.Boot(self: MatchMachine)
	if self._booted then
		return
	end
	self._booted = true
	self._busy += 1
	self:_loadLobbyMap()
	self:_setPhase("Waiting", nil)
	self._busy -= 1
end

function MatchMachine.Destroy(self: MatchMachine)
	if self._destroyed then
		return
	end
	self._destroyed = true
	local match = self._match
	if match ~= nil then
		self:_disconnectMatch(match)
	end
	self._match = nil
end

------------------------------------------------------------------------------------------------
-- Public queries
------------------------------------------------------------------------------------------------

function MatchMachine.GetPhase(self: MatchMachine): MatchPhase
	return self._phase
end

function MatchMachine.GetPhaseEndsAt(self: MatchMachine): number?
	return self._phaseEndsAt
end

function MatchMachine.GetMatchId(self: MatchMachine): string?
	local match = self._match
	return if match then match.Id else nil
end

function MatchMachine.GetMatchSettings(self: MatchMachine): MatchSettings?
	local match = self._match
	return if match then match.Settings else nil
end

-- Chat 24B (L1): who started the current match ("Queue", "Custom", "Test"), or nil without a match.
function MatchMachine.GetMatchSource(self: MatchMachine): Match.MatchSource?
	local match = self._match
	return if match then match.Source else nil
end

function MatchMachine.GetMode(self: MatchMachine): ModeDefinition?
	local match = self._match
	return if match then match.Mode else nil
end

-- The running match's MatchContext (tests and debug tools).
function MatchMachine.GetContext(self: MatchMachine): MatchContext?
	local match = self._match
	return if match then match.Context else nil
end

function MatchMachine.GetLastResults(self: MatchMachine): MatchResultsT?
	return self._lastResults
end

function MatchMachine.IsOvertime(self: MatchMachine): boolean
	local match = self._match
	return match ~= nil and match.Overtime
end

function MatchMachine.GetTimeRemaining(self: MatchMachine): number
	local match = self._match
	return if match then self:_remaining(match) else 0
end

function MatchMachine.GetElapsed(self: MatchMachine): number
	local match = self._match
	return if match then self:_elapsed(match) else 0
end

function MatchMachine.IsInMatch(self: MatchMachine, combatantId: CombatantId): boolean
	local match = self._match
	return match ~= nil and MatchPhases.IsInMatch(self._phase) and match.Roster[combatantId] ~= nil
end

-- A match's specials switch: MatchSettings.SpecialsEnabled when set, else the mode's rule.
local function specialsSwitch(match: ActiveMatch): boolean
	local enabled = match.Settings.SpecialsEnabled
	if enabled ~= nil then
		return enabled
	end
	return match.Mode.WeaponRules.AllowSpecials ~= false
end

--[[
	(Chat 09B) The running match's resolved specials switch: MatchSettings.SpecialsEnabled (custom
	lobbies; ModeService fills it from the mode's WeaponRules.AllowSpecials when not set), else the
	mode's rule; true outside a match (lobby).
]]
function MatchMachine.AreSpecialsEnabled(self: MatchMachine): boolean
	local match = self._match
	if match == nil or not MatchPhases.IsInMatch(self._phase) then
		return true
	end
	return specialsSwitch(match)
end

function MatchMachine.GetStat(self: MatchMachine, combatantId: CombatantId, stat: StatName): number
	if STAT_ATTRIBUTES[stat] == nil then
		error("MatchService:GetStat: stat must be Kills, Deaths, Assists or TurfPoints (got " .. tostring(stat) .. ")", 2)
	end
	local match = self._match
	if match == nil then
		return 0
	end
	return self:_readStat(match, combatantId, stat)
end

--[[
	(Chat 31) The running match's roster by team: { [TeamId]: { Combatant } } (each list ordered by Id;
	free-for-all combatants under 0). Empty without a match. Departed and benched combatants are not in it.
]]
function MatchMachine.GetRoster(self: MatchMachine): { [TeamId]: { Combatant } }
	local byTeam: { [TeamId]: { Combatant } } = {}
	local match = self._match
	if match == nil then
		return byTeam
	end
	for _, combatant in self:_rosterList(match) do
		local list = byTeam[combatant.TeamId]
		if list == nil then
			list = {}
			byTeam[combatant.TeamId] = list
		end
		table.insert(list, combatant)
	end
	return byTeam
end

-- (Chat 31) A team's current score in the running match (0 without a match or score).
function MatchMachine.GetTeamScore(self: MatchMachine, teamId: TeamId): number
	local match = self._match
	if match == nil then
		return 0
	end
	return match.TeamScores[teamId] or 0
end

------------------------------------------------------------------------------------------------
-- Dev/test controls
------------------------------------------------------------------------------------------------

--[[
	Overrides phase lengths (seconds) for the next matches: any of Lobby, Loading, Intro, Ended,
	Results, Resetting, FinalPhase (replaces the mode's FinalPhaseDuration) and (Chat 39) Overtime (the
	sudden-death cap, replaces MatchConfig.Overtime.MaxDuration; 0 = a tie at time ends as one at once).
	nil clears every override. Only while no match is running.
]]
function MatchMachine.SetPhaseDurations(self: MatchMachine, overrides: { [string]: number }?)
	if self._match ~= nil then
		error("MatchService:SetPhaseDurations: not allowed while a match is running", 2)
	end
	if overrides == nil then
		self._phaseOverrides = {}
		return
	end
	if type(overrides) ~= "table" then
		error("MatchService:SetPhaseDurations: overrides must be a table or nil", 2)
	end
	local clean: { [string]: number } = {}
	for phase, seconds in overrides do
		if type(phase) ~= "string" or not OVERRIDABLE_PHASES[phase] then
			error("MatchService:SetPhaseDurations: cannot override phase " .. tostring(phase), 2)
		end
		if not isFiniteNumber(seconds) or seconds < 0 then
			error("MatchService:SetPhaseDurations: " .. phase .. " must be a finite number >= 0", 2)
		end
		clean[phase] = seconds
	end
	self._phaseOverrides = clean
end

-- Swaps the environment (tests). Only while no match is running.
function MatchMachine.SetEnvironment(self: MatchMachine, environment: MatchEnvironment)
	if self._match ~= nil then
		error("MatchService: the environment cannot change while a match is running", 2)
	end
	assert(type(environment) == "table", "SetEnvironment: environment must be a table")
	self._env = environment
end

function MatchMachine.GetEnvironment(self: MatchMachine): MatchEnvironment
	return self._env
end

--[[
	(Chat 31) Replaces the roster policy (nil = the defaults: everyone joins on their own, everyone
	respawns at a reset, the lobby map comes back after every match). Takes effect for the next joins and
	resets; the running roster is not changed.
]]
function MatchMachine.SetRosterPolicy(self: MatchMachine, policy: RosterPolicy?)
	if policy ~= nil and type(policy) ~= "table" then
		error("MatchService:SetRosterPolicy: policy must be a table or nil", 2)
	end
	local clean: RosterPolicy = {}
	if policy ~= nil then
		for key, value in policy :: any do
			if key == "AutoJoin" or key == "SpawnOnReset" then
				if type(value) ~= "function" then
					error("MatchService:SetRosterPolicy: " .. key .. " must be a function or nil", 2)
				end
				(clean :: any)[key] = value
			elseif key == "KeepMap" or key == "AllowQuit" then
				if type(value) ~= "boolean" then
					error("MatchService:SetRosterPolicy: " .. key .. " must be a boolean or nil", 2)
				end
				(clean :: any)[key] = value
			elseif key == "QuitCombatLock" then -- (2026-10-11)
				if not isFiniteNumber(value) or value < 0 then
					error("MatchService:SetRosterPolicy: QuitCombatLock must be a number >= 0 or nil", 2)
				end
				clean.QuitCombatLock = value
			elseif key == "Owner" then
				if type(value) ~= "string" or #value == 0 then
					error("MatchService:SetRosterPolicy: Owner must be a non-empty string or nil", 2)
				end
				clean.Owner = value
			else
				error("MatchService:SetRosterPolicy: unknown field " .. tostring(key), 2)
			end
		end
	end
	self._policy = clean
end

function MatchMachine.GetRosterPolicy(self: MatchMachine): RosterPolicy
	return table.clone(self._policy)
end

--[[
	(2026-10-18, user request: "Remove the map Test Arena"; reference/remove_test_arena) Studio test runs only: a
	lobby map in place of MatchConfig.Map.LobbyMapId. Bootstrap's DevBridge "RunTests" sets it to the specs' arena
	(DevTools/MapBuilders/SpecArena) for the run, so the live specs keep their own arena while the boot map is a real
	map; nil clears it. It is used from the next return to the lobby map (a reset or AbortMatch); while idle (Waiting or
	Lobby, no match, no phase transition) the lobby map is swapped at once, unless the roster policy keeps the map.
]]
function MatchMachine.SetLobbyMapOverride(self: MatchMachine, mapId: string?)
	if mapId ~= nil and not isNonEmptyString(mapId) then
		error("MatchService:SetLobbyMapOverride: mapId must be a non-empty string or nil", 2)
	end
	self._lobbyOverride = mapId
	if self._destroyed or not self._booted or self._busy > 0 or self._match ~= nil then
		return
	end
	if self._phase ~= "Waiting" and self._phase ~= "Lobby" then
		return
	end
	local before = self._env.GetActiveMapId()
	self._busy += 1
	local ok, problem = xpcall(function()
		self:_returnToLobbyMap(false)
	end, debug.traceback)
	self._busy -= 1
	if not ok then
		self._log:Error("lobby map override %s failed: %s", tostring(mapId), tostring(problem))
	end
	if self._env.GetActiveMapId() ~= before then
		self:_replicateState()
	end
end

-- The lobby map in use: the test override (SetLobbyMapOverride), else MatchConfig.Map.LobbyMapId.
function MatchMachine.GetLobbyMapId(self: MatchMachine): string?
	return self._lobbyOverride or self._config.Map.LobbyMapId
end

-- A policy predicate for `combatant` (true without one); a predicate that errors counts as false.
function MatchMachine._allows(self: MatchMachine, field: "AutoJoin" | "SpawnOnReset", combatant: Combatant): boolean
	local predicate = (self._policy :: any)[field]
	if predicate == nil then
		return true
	end
	local ok, allowed = pcall(predicate, combatant)
	if not ok then
		self:_warnOnce("policy:" .. field, "roster policy %s failed: %s", field, tostring(allowed))
		return false
	end
	return allowed == true
end

------------------------------------------------------------------------------------------------
-- Match start / end
------------------------------------------------------------------------------------------------

--[[
	Starts a match from the lobby: validates the settings (mode, map, overrides), enters Loading
	(map, paint, teams, roster, stats, objectives, loadouts, CreateState) and returns the match id.
	Raises when a match is already running or the settings are invalid.
]]
function MatchMachine.StartMatch(self: MatchMachine, settings: MatchSettings): string
	if self._destroyed or not self._booted then
		error("MatchService:StartMatch: MatchService is not running", 2)
	end
	if self._busy > 0 then
		error("MatchService:StartMatch: cannot start a match from inside a phase transition; defer it with task.defer", 2)
	end
	if self._phase ~= "Waiting" and self._phase ~= "Lobby" then
		error(string.format("MatchService:StartMatch: a match is already running (phase %s)", self._phase), 2)
	end
	-- Chat 24B (security L1): the match source is server bookkeeping, not a mode setting: kept beside
	-- the resolved settings (GetMatchSource) and copied into the results. Anything else is "Queue".
	local source: Match.MatchSource = "Queue"
	local requested = if type(settings) == "table" then settings.Source else nil
	if requested == "Custom" or requested == "Test" then
		source = requested
	end
	-- Chat 24B (security L2): a custom match takes only its lobby's players (bots still join).
	local rosterUserIds: { [number]: boolean }? = nil
	if type(settings) == "table" and type(settings.RosterUserIds) == "table" then
		local members: { [number]: boolean } = {}
		for _, userId in settings.RosterUserIds do
			if isInteger(userId) then
				members[userId] = true
			end
		end
		rosterUserIds = members
	end
	if type(settings) == "table" and (settings.Source ~= nil or settings.RosterUserIds ~= nil) then
		local stripped = table.clone(settings)
		stripped.Source = nil
		stripped.RosterUserIds = nil
		settings = stripped
	end
	local ok, definition, resolved = pcall(function()
		return self._modes:ResolveSettings(settings)
	end)
	if not ok then
		error("MatchService:StartMatch: " .. tostring(definition), 2)
	end
	local mode = definition :: ModeDefinition
	local matchSettings = resolved :: MatchSettings
	local env = self._env
	if not env.HasMap(matchSettings.MapId) then
		error(string.format("MatchService:StartMatch: unknown map %q", matchSettings.MapId), 2)
	end
	if not env.MapSupportsMode(matchSettings.MapId, mode.Id) then
		error(string.format("MatchService:StartMatch: map %q does not support mode %q", matchSettings.MapId, mode.Id), 2)
	end

	local duration = matchSettings.Duration or mode.Duration
	local finalPhase = self._phaseOverrides.FinalPhase or mode.FinalPhaseDuration
	self._matchCount += 1
	local match: ActiveMatch = {
		Id = env.NewMatchId(),
		Index = self._matchCount,
		Mode = mode,
		Settings = matchSettings,
		Source = source,
		RosterUserIds = rosterUserIds,
		MapId = matchSettings.MapId,
		Map = nil,
		Context = nil,
		Roster = {},
		Departed = {},
		Leavers = {},
		Benched = {},
		Presence = {},
		RosterReady = false,
		Loadouts = {},
		Stats = {},
		KillBonus = {},
		WeaponKills = {},
		TeamScores = {},
		CombatantScores = {},
		Duration = duration,
		FinalPhaseDuration = math.clamp(finalPhase, 0, duration),
		PlayStartedAt = nil,
		RegulationEndsAt = nil,
		Overtime = false,
		OvertimeStartedAt = nil,
		EndReason = nil,
		FrozenElapsed = nil,
		FrozenRemaining = nil,
		FrozenCoverage = nil,
		Failed = false,
		FailureMessage = nil,
		PendingEnd = nil,
		ScoresFrozen = false,
		Finalizing = false,
		RespawnEnabled = mode.RespawnRules.Enabled,
		Winner = nil,
		ForcedWinner = nil,
		Results = nil,
		Connections = {},
		Callouts = {},
		LastCountdown = nil,
		ReadyCalloutAt = nil,
		ScoresDirty = false,
		LastScoreBroadcast = -math.huge,
		LastStatsPoll = -math.huge,
	}
	self._match = match
	self._busy += 1
	local entered, problem = xpcall(function()
		self:_connectMatch(match)
		self:_enterLoading(match)
	end, debug.traceback)
	self._busy -= 1
	if not entered then
		self._log:Error("match %s failed to start: %s", match.Id, tostring(problem))
		if self._phase == "Waiting" or self._phase == "Lobby" then
			-- Failed before Loading began: nothing to wind down, forget the match.
			self:_disconnectMatch(match)
			self._match = nil
			error("MatchService:StartMatch: " .. tostring(problem), 2)
		end
		-- Failed while loading: the next step ends it safely (Ended -> Results "Error" -> Resetting).
		self:_fail(match, "Loading: " .. tostring(problem))
	end
	return match.Id
end

--[[
	Ends the running match with `reason` (Loading..FinalPhase): Ended -> Results -> Resetting.
	Returns false when there is nothing to end. Inside a transition the end is applied on the next
	step.
	(admin panel 2026-10-08) `options` (optional, EndOptions): Winner = a team of this match (team modes only) that
	wins instead of the mode's DetermineWinner pick (Reason = `reason`); NoRewards = true tags the match Source
	"Test", so its results grant nothing. Both apply only when this call ends the match (not when it returns
	false). Raises for malformed options and for a Winner the match cannot have.
]]
function MatchMachine.EndMatch(self: MatchMachine, reason: string, options: EndOptions?): boolean
	if not isNonEmptyString(reason) then
		error("MatchService:EndMatch: reason must be a non-empty string", 2)
	end
	-- (admin panel 2026-10-08) the options, checked before anything changes
	local winnerId: TeamId? = nil
	local noRewards = false
	if options ~= nil then
		if type(options) ~= "table" then
			error("MatchService:EndMatch: options must be a table or nil", 2)
		end
		for key, value in options :: any do
			if key == "Winner" then
				if not isInteger(value) or value < 1 then
					error("MatchService:EndMatch: options.Winner must be a TeamId (an integer >= 1)", 2)
				end
				winnerId = value
			elseif key == "NoRewards" then
				if type(value) ~= "boolean" then
					error("MatchService:EndMatch: options.NoRewards must be a boolean", 2)
				end
				noRewards = value
			else
				error("MatchService:EndMatch: unknown option " .. tostring(key), 2)
			end
		end
	end
	local match = self._match
	if match == nil or match.EndReason ~= nil then
		return false
	end
	if self._phase ~= "Loading" and self._phase ~= "Intro" and not MatchPhases.IsLive(self._phase) then
		return false
	end
	local clamped = string.sub(reason, 1, self._config.MaxReasonLength)
	if winnerId ~= nil then
		local mode = match.Mode
		if mode.TeamType ~= "Teams" then
			error("MatchService:EndMatch: options.Winner needs a team mode (this match is free-for-all)", 2)
		end
		if winnerId > mode.TeamCount then
			error(string.format("MatchService:EndMatch: options.Winner must be a team 1..%d of this match", mode.TeamCount), 2)
		end
		match.ForcedWinner = { Kind = "Team", TeamId = winnerId, Reason = clamped }
	end
	if noRewards then
		match.Source = "Test" -- copied into the results: ProgressionService grants nothing (RewardPolicy)
	end
	if self._busy > 0 then
		match.PendingEnd = match.PendingEnd or clamped
		return true
	end
	self._busy += 1
	local ok, problem = xpcall(function()
		self:_enterEnded(match, clamped)
	end, debug.traceback)
	self._busy -= 1
	if not ok then
		self._log:Error("EndMatch failed: %s", tostring(problem))
	end
	return true
end

--[[
	(Chat 31) Abandons the running match at once, from any phase between Loading and Resetting: no
	results, no MatchEnded (nothing is rewarded), no ParticipantLeft. The match is torn down like a reset
	(loadouts back, objectives, paint and teams cleared, the lobby map unless the roster policy keeps the
	map), the combatants the policy allows respawn and the machine is idle right away. Without a match it
	only makes sure the idle server stands on the lobby map (policy permitting). Returns whether a match
	was abandoned. Not from inside a phase transition (defer it). RotationService pauses the rotation with
	it (Studio tests).
]]
function MatchMachine.AbortMatch(self: MatchMachine, reason: string): boolean
	if not isNonEmptyString(reason) then
		error("MatchService:AbortMatch: reason must be a non-empty string", 2)
	end
	if self._destroyed or not self._booted then
		return false
	end
	if self._busy > 0 then
		error("MatchService:AbortMatch: cannot abort from inside a phase transition; defer it with task.defer", 2)
	end
	local match = self._match
	local resetting = self._phase == "Resetting"
	self._busy += 1
	local ok, problem = xpcall(function()
		if match ~= nil then
			self._log:Info("match %s aborted in %s: %s", match.Id, self._phase, string.sub(reason, 1, self._config.MaxReasonLength))
			self:_disconnectMatch(match)
			self:_restoreLoadouts(match)
			local env = self._env
			env.SetRespawnEnabled(false)
			env.ClearObjectives()
			env.ResetPaint()
			env.SetFriendlyFire(false)
			env.ResetTeams()
			self._match = nil
			self:_returnToLobbyMap(true)
			self:_finishReset()
		elseif resetting then
			-- The match record is already gone: finish the reset now instead of waiting for it.
			self:_finishReset()
		else
			self:_returnToLobbyMap(false)
		end
	end, debug.traceback)
	self._busy -= 1
	if not ok then
		self._log:Error("AbortMatch failed: %s", tostring(problem))
		self:_recover()
	end
	return match ~= nil
end

--[[
	(audit 2026-11-13, round 5: server_match#14) A server close (MatchService:SettleForShutdown, MatchConfig.SettleAtShutdown):
	a match in Playing / FinalPhase ends now with `reason` (EndMatch) and its Ended phase is cut short, so this same call
	enters Results: the results are built and MatchEnded fires (once, as every match end). A match already Ended goes
	straight on the same way. Returns "Settled" (Results reached), "NotSettled", "Idle" (no match), "NotStarted"
	(Loading / Intro: nothing was played, so nothing is paid), "AlreadyJudged" (Results / Resetting: it has paid) or
	"Busy" (inside a phase transition, or not running). Never raises.
]]
function MatchMachine.SettleNow(self: MatchMachine, reason: string): string
	if self._destroyed or not self._booted or self._busy > 0 then
		return "Busy"
	end
	local match = self._match
	if match == nil then
		return "Idle"
	end
	local phase = self._phase
	if MatchPhases.IsLive(phase) then
		local ok, problem = pcall(self.EndMatch, self, if isNonEmptyString(reason) then reason else "Server closing")
		if not ok then
			self._log:Error("SettleNow: EndMatch failed: %s", tostring(problem))
		end
	elseif phase ~= "Ended" then
		return if phase == "Results" or phase == "Resetting" then "AlreadyJudged" else "NotStarted"
	end
	if self._phase == "Ended" then
		self._phaseEndsAt = self._env.Now() -- the end show is skipped: Results (and MatchEnded) on this step
		self:Step(0)
	end
	return if self._phase == "Results" and match.Results ~= nil then "Settled" else "NotSettled"
end

-- (Chat 31) The lobby map after a match (MatchConfig.Map.UnloadOnReset), unless the policy keeps the map.
-- `force` reloads it; otherwise only when another map (or none) is active.
function MatchMachine._returnToLobbyMap(self: MatchMachine, force: boolean)
	if self._policy.KeepMap == true or not self._config.Map.UnloadOnReset then
		return
	end
	local lobbyId = self:GetLobbyMapId()
	if not force and (lobbyId == nil or self._env.GetActiveMapId() == lobbyId) then
		return
	end
	self._env.UnloadMap()
	self:_loadLobbyMap()
end

------------------------------------------------------------------------------------------------
-- (admin panel 2026-10-08, match helper) Admin controls: phase skip, the round clock, transitions
------------------------------------------------------------------------------------------------

-- True while a phase transition (or another entry point) runs: StartMatch / AbortMatch raise then.
function MatchMachine.IsTransitioning(self: MatchMachine): boolean
	return self._busy > 0
end

--[[
	Ends the current timed phase now, or `after` seconds from now (never later than its own timer), the way its
	timer would: the next Step moves on as usual (Loading -> Intro -> Playing, Ended -> Results -> Resetting -> idle,
	the auto loop's Lobby countdown). Returns false when there is nothing to skip: Playing / FinalPhase run on the
	match clock (SetTimeRemaining / EndMatch), untimed phases (Waiting, an idle Lobby, overtime) and inside a
	phase transition. Replicates the new PhaseEndsAt.
]]
function MatchMachine.SkipPhase(self: MatchMachine, after: number?): boolean
	if after ~= nil and (not isFiniteNumber(after) or after < 0) then
		error("MatchService:SkipPhase: after must be a finite number >= 0 or nil", 2)
	end
	if self._destroyed or not self._booted or self._busy > 0 then
		return false
	end
	local phase = self._phase
	local endsAt = self._phaseEndsAt
	if MatchPhases.IsLive(phase) or endsAt == nil then
		return false
	end
	local target = self._env.Now() + (after or 0)
	if target < endsAt then
		self._phaseEndsAt = target
	end
	self._log:Info("phase %s skipped: it ends in %.1f s", phase, math.max(0, (self._phaseEndsAt :: number) - self._env.Now()))
	self._busy += 1
	local ok, problem = xpcall(function()
		self:_replicateState()
	end, debug.traceback)
	self._busy -= 1
	if not ok then
		self._log:Error("SkipPhase replication failed: %s", tostring(problem))
	end
	return true
end

--[[
	Sets the regulation time left in the running match (Playing / FinalPhase, not in overtime) to `seconds`:
	RegulationEndsAt (and the match Duration) move, the phase switches between Playing and FinalPhase as the new
	time requires, the one-minute call-out is armed again when the clock is back above it (and skipped when the new
	time is already under it), the 10..1 countdown restarts from the new time, and the state is replicated
	(MatchEndsAt / PhaseEndsAt). `options.NoRewards` = true also tags the match Source "Test" (its results grant
	nothing: a round cut short must not pay a full share). Returns (true, nil) or (false, reason): NotRunning, Busy
	(inside a phase transition), NoMatch (none, or already ending), NotLive (not Playing / FinalPhase), Overtime.
	Raises unless 0 < seconds <= MatchConfig.MaxMatchDuration, or for malformed options.
]]
function MatchMachine.SetTimeRemaining(self: MatchMachine, seconds: number, options: { NoRewards: boolean? }?): (boolean, string?)
	if not isFiniteNumber(seconds) or seconds <= 0 or seconds > self._config.MaxMatchDuration then
		error(string.format("MatchService:SetTimeRemaining: seconds must be a number in (0, %d]", self._config.MaxMatchDuration), 2)
	end
	if options ~= nil and (type(options) ~= "table" or (options.NoRewards ~= nil and type(options.NoRewards) ~= "boolean")) then
		error("MatchService:SetTimeRemaining: options must be nil or { NoRewards: boolean? }", 2)
	end
	if self._destroyed or not self._booted then
		return false, "NotRunning"
	end
	if self._busy > 0 then
		return false, "Busy"
	end
	local match = self._match
	if match == nil or match.EndReason ~= nil or match.PendingEnd ~= nil then
		return false, "NoMatch"
	end
	if not MatchPhases.IsLive(self._phase) then
		return false, "NotLive"
	end
	if match.Overtime then
		return false, "Overtime"
	end
	local now = self._env.Now()
	if options ~= nil and options.NoRewards == true then
		match.Source = "Test" -- copied into the results: ProgressionService grants nothing (RewardPolicy)
	end
	match.RegulationEndsAt = now + seconds
	match.Duration = self:_elapsed(match) + seconds
	-- "1 minute left" again once the clock is back above the mark; never with the wrong time
	match.Callouts.OneMinuteLeft = seconds <= self._config.Callouts.OneMinuteAt
	match.LastCountdown = nil
	self._busy += 1
	local ok, problem = xpcall(function()
		if seconds <= match.FinalPhaseDuration then
			if self._phase == "FinalPhase" then
				self._phaseEndsAt = match.RegulationEndsAt
				self:_replicateState()
			else
				self:_setPhase("FinalPhase", seconds)
			end
		else
			local playFor = seconds - match.FinalPhaseDuration
			if self._phase == "Playing" then
				self._phaseEndsAt = now + playFor
				self:_replicateState()
			else
				self:_setPhase("Playing", playFor)
			end
		end
	end, debug.traceback)
	self._busy -= 1
	if not ok then
		self._log:Error("SetTimeRemaining failed: %s", tostring(problem))
	end
	if self._pause ~= nil then
		self:_rehold(now) -- (admin dashboard 2026-10-14) a paused clock stays paused, at the new time
	end
	self._log:Info("match %s: %.1f s left (set)", match.Id, seconds)
	return true, nil
end

------------------------------------------------------------------------------------------------
-- (admin dashboard 2026-10-14, match helper; PLAN §5.2 N14) The round clock paused / resumed
------------------------------------------------------------------------------------------------

--[[
	Stops the round clock of the running match where it is: Playing / FinalPhase, not in overtime. While paused nothing
	counts down (no call-outs, no time up, no FinalPhase switch, the play clock stands still); the rest of the match runs
	as usual (a score limit or EndMatch still ends it, which drops the pause) and every client's clock shows the same
	number. Replicates the attribute MatchClockPaused = true. Returns (true, nil), (true, "AlreadyPaused") or (false,
	reason): NotRunning, Busy (inside a phase transition), NoMatch (none, or already ending), NotLive (Waiting, Lobby,
	Loading, Intro, Ended, Results, Resetting), Overtime.
]]
function MatchMachine.PauseClock(self: MatchMachine): (boolean, string?)
	if self._destroyed or not self._booted then
		return false, "NotRunning"
	end
	if self._busy > 0 then
		return false, "Busy"
	end
	local match = self._match
	if match == nil or match.EndReason ~= nil or match.PendingEnd ~= nil then
		return false, "NoMatch"
	end
	if not MatchPhases.IsLive(self._phase) then
		return false, "NotLive"
	end
	if match.Overtime then
		return false, "Overtime"
	end
	if self:IsClockPaused() then
		return true, "AlreadyPaused"
	end
	local now = self._env.Now()
	local left = math.max(0, (match.RegulationEndsAt or now) - now)
	local phaseEnds = self._phaseEndsAt
	self._pause = {
		MatchId = match.Id,
		At = now,
		Left = left,
		PhaseLeft = if phaseEnds ~= nil then math.max(0, phaseEnds - now) else nil,
		Offset = math.ceil(left) - left - CLOCK_TOP_MARGIN,
		RefreshAt = now,
	}
	self._busy += 1
	local ok, problem = xpcall(function()
		self._env.SetAttribute(CLOCK_PAUSED_ATTRIBUTE, true)
		self:_holdClock(now, true)
	end, debug.traceback)
	self._busy -= 1
	if not ok then
		self._log:Error("PauseClock failed: %s", tostring(problem))
	end
	self._log:Info("match %s: clock paused with %.1f s left", match.Id, left)
	return true, nil
end

--[[
	Starts the paused round clock again from where it stopped: the time left, the FinalPhase switch and the play clock go
	on as if no time had passed. Replicates MatchClockPaused = false. Returns (true, nil) or (false, reason): NotRunning,
	Busy, NotPaused.
]]
function MatchMachine.ResumeClock(self: MatchMachine): (boolean, string?)
	if self._destroyed or not self._booted then
		return false, "NotRunning"
	end
	if self._busy > 0 then
		return false, "Busy"
	end
	local pause = self._pause
	local match = self._match
	if pause == nil then
		return false, "NotPaused"
	end
	if match == nil or match.Id ~= pause.MatchId then
		self:_dropPause()
		return false, "NotPaused"
	end
	local now = self._env.Now()
	local started = match.PlayStartedAt
	if started ~= nil then
		match.PlayStartedAt = started + math.max(0, now - pause.At)
	end
	match.RegulationEndsAt = now + pause.Left
	local phaseLeft = pause.PhaseLeft
	if phaseLeft ~= nil then
		self._phaseEndsAt = now + phaseLeft
	end
	self._pause = nil
	self._busy += 1
	local ok, problem = xpcall(function()
		self._env.SetAttribute(CLOCK_PAUSED_ATTRIBUTE, false)
		self:_replicateState()
	end, debug.traceback)
	self._busy -= 1
	if not ok then
		self._log:Error("ResumeClock failed: %s", tostring(problem))
	end
	self._log:Info("match %s: clock resumed with %.1f s left", match.Id, pause.Left)
	return true, nil
end

-- True while the running match's round clock is paused.
function MatchMachine.IsClockPaused(self: MatchMachine): boolean
	local pause = self._pause
	local match = self._match
	return pause ~= nil and match ~= nil and match.Id == pause.MatchId
end

-- Holds the published end at `now` + the time left + the offset to the top of the shown second; `fire` also sends
-- MatchStateChanged (pause, new time), the refreshes in between only move the two attributes.
function MatchMachine._holdClock(self: MatchMachine, now: number, fire: boolean)
	local pause = self._pause
	local match = self._match
	if pause == nil or match == nil then
		return
	end
	pause.RefreshAt = now + CLOCK_REFRESH
	match.RegulationEndsAt = now + pause.Left + pause.Offset
	local phaseLeft = pause.PhaseLeft
	if phaseLeft ~= nil then
		self._phaseEndsAt = now + phaseLeft + pause.Offset
	end
	if fire then
		self:_replicateState()
	else
		self._env.SetAttribute(MATCH_ATTRIBUTES.PhaseEndsAt, self._phaseEndsAt)
		self._env.SetAttribute(MATCH_ATTRIBUTES.MatchEndsAt, match.RegulationEndsAt)
	end
end

-- SetTimeRemaining on a paused clock: it stays paused, at the new time.
function MatchMachine._rehold(self: MatchMachine, now: number)
	local pause = self._pause
	local match = self._match
	if pause == nil or match == nil then
		return
	end
	local left = math.max(0, (match.RegulationEndsAt or now) - now)
	local phaseEnds = self._phaseEndsAt
	pause.Left = left
	pause.PhaseLeft = if phaseEnds ~= nil then math.max(0, phaseEnds - now) else nil
	pause.Offset = math.ceil(left) - left - CLOCK_TOP_MARGIN
	self:_holdClock(now, true)
end

-- Forgets the pause (the round ended or was abandoned) and clears the attribute.
function MatchMachine._dropPause(self: MatchMachine)
	if self._pause == nil then
		return
	end
	self._pause = nil
	self._env.SetAttribute(CLOCK_PAUSED_ATTRIBUTE, false)
end

-- (live check 2026-10-14, code review #1) The safety cap: a pause older than MaxClockPause resumes by itself, the way
-- ResumeClock does (time left, FinalPhase switch and play clock go on from where they stopped). Called from the step,
-- which already holds the busy count, so not through ResumeClock (it would answer Busy).
function MatchMachine._autoResume(self: MatchMachine, match: ActiveMatch, now: number)
	local pause = self._pause
	if pause == nil then
		return
	end
	if pause.MatchId ~= match.Id then
		self:_dropPause()
		return
	end
	local started = match.PlayStartedAt
	if started ~= nil then
		match.PlayStartedAt = started + math.max(0, now - pause.At)
	end
	match.RegulationEndsAt = now + pause.Left
	local phaseLeft = pause.PhaseLeft
	if phaseLeft ~= nil then
		self._phaseEndsAt = now + phaseLeft
	end
	self._pause = nil
	self._env.SetAttribute(CLOCK_PAUSED_ATTRIBUTE, false)
	self:_replicateState()
	self._log:Warn("match %s: clock paused for %.0f s, resumed by itself (MaxClockPause) with %.1f s left", match.Id, now - pause.At, pause.Left)
end

------------------------------------------------------------------------------------------------
-- Stepping
------------------------------------------------------------------------------------------------

-- Advances timers and the running mode. Call every server tick with the elapsed seconds.
function MatchMachine.Step(self: MatchMachine, dt: number)
	if self._destroyed or not self._booted then
		return
	end
	local delta = if isFiniteNumber(dt) and dt > 0 then dt else 0
	self._busy += 1
	local ok, problem = xpcall(function()
		self:_step(delta)
	end, debug.traceback)
	self._busy -= 1
	if not ok then
		self._log:Error("match step failed: %s", tostring(problem))
		self:_recover()
	end
end

function MatchMachine._step(self: MatchMachine, dt: number)
	local now = self._env.Now()
	local phase = self._phase
	local match = self._match
	if phase == "Waiting" or phase == "Lobby" then
		self:_stepIdle(now)
	elseif phase == "Resetting" then
		-- The match record is already gone while resetting.
		if self:_phaseOver(now) then
			self:_finishReset()
		end
	elseif match == nil then
		-- A match phase without a match cannot happen; fall back to the idle state.
		self:_enterIdle()
	elseif phase == "Loading" then
		-- (2026-10-12) ... and every player's client has the map (capped, _mapsReady)
		if not self:_takePendingEnd(match) and self:_phaseOver(now) and self:_mapsReady(match, now) then
			self:_enterIntro(match)
		end
	elseif phase == "Intro" then
		if not self:_takePendingEnd(match) then
			self:_introCallouts(match, now)
			if self:_phaseOver(now) then
				self:_enterPlaying(match)
			end
		end
	elseif phase == "Playing" or phase == "FinalPhase" then
		self:_stepLive(match, now, dt)
	elseif phase == "Ended" then
		if self:_phaseOver(now) then
			self:_enterResults(match)
		end
	elseif phase == "Results" then
		if self:_phaseOver(now) then
			self:_enterResetting(match)
		end
	end
	local current = self._match
	if current ~= nil then
		self:_flushScores(current, now, false)
	end
end

function MatchMachine._phaseOver(self: MatchMachine, now: number): boolean
	local endsAt = self._phaseEndsAt
	return endsAt ~= nil and now >= endsAt
end

--[[
	(2026-10-12, live fix: slow devices; reference/live_fix_mapready) Loading's second condition: every human player's
	client has the round's map (env.MapReady; players in the lobby too: the rotation's SPAWN queue deploys them at the
	Intro), or MatchConfig.MapReady.MaxWait seconds have passed since Loading began, so the intro never flies over an
	empty sea. Bots never wait. Without env.MapReady (test fakes) or with MapReady.Enabled false: always true.
]]
function MatchMachine._mapsReady(self: MatchMachine, match: ActiveMatch, now: number): boolean
	local rules = self._config.MapReady
	local ready = self._env.MapReady
	if rules == nil or rules.Enabled ~= true or ready == nil then
		return true
	end
	local waiting: { string } = {}
	for _, combatant in self._env.GetCombatants() do
		if combatant.Kind == "Player" then
			local ok, has = pcall(ready, combatant)
			if ok and has == false then
				table.insert(waiting, displayNameOf(combatant))
			end
		end
	end
	local held = now - (self._phaseEndsAt or now)
	if #waiting == 0 then
		if held >= 0.05 then
			self._log:Info("match %s: Loading held %.2f s until every player's client had the map", match.Id, held)
		end
		return true
	end
	local waited = now - self._phaseStartedAt
	if waited >= rules.MaxWait then
		self._log:Warn(
			"match %s: Loading waited %.1f s for the map on %d client(s) (%s); the intro starts anyway",
			match.Id,
			waited,
			#waiting,
			table.concat(waiting, ", ")
		)
		return true
	end
	return false
end

function MatchMachine._takePendingEnd(self: MatchMachine, match: ActiveMatch): boolean
	local reason = match.PendingEnd
	if reason == nil or match.EndReason ~= nil then
		return false
	end
	match.PendingEnd = nil
	self:_enterEnded(match, reason)
	return true
end

function MatchMachine._stepIdle(self: MatchMachine, now: number)
	local config = self._config
	if now - self._lastLobbyCheck >= config.Lobby.CheckInterval then
		self._lastLobbyCheck = now
		local enough = self:_countHumans() >= config.Lobby.MinPlayers
		if self._phase == "Waiting" and enough then
			self:_enterLobby()
			return
		elseif self._phase == "Lobby" and not enough then
			self:_setPhase("Waiting", nil)
			return
		end
	end
	if self._phase == "Lobby" and config.AutoStartMatches and self:_phaseOver(now) then
		self:_autoStart()
	end
end

function MatchMachine._stepLive(self: MatchMachine, match: ActiveMatch, now: number, dt: number)
	self:_callMode(match, "Update", dt)
	if self:_takePendingEnd(match) then
		return
	end
	local ok, reason = self:_callMode(match, "CheckEndCondition")
	if ok and reason ~= nil then
		if isNonEmptyString(reason) then
			self:_enterEnded(match, string.sub(reason, 1, self._config.MaxReasonLength))
			return
		end
		self:_failMode(match, "CheckEndCondition returned " .. typeof(reason) .. " (expected a reason string or nil)")
	end
	if self:_takePendingEnd(match) then
		return
	end
	self:_pollStats(match, now, false)

	-- (admin dashboard 2026-10-14) a paused clock: no call-outs, no time up, no FinalPhase switch; its published end
	-- keeps up with the server clock (CLOCK_REFRESH)
	local pause = self._pause
	if pause ~= nil then
		if now - pause.At >= ((self._config :: any).MaxClockPause or CLOCK_MAX_PAUSE) then
			self:_autoResume(match, now) -- (live check 2026-10-14) the safety cap
			return
		end
		if now >= pause.RefreshAt then
			self:_holdClock(now, false)
		end
		return
	end

	if match.Overtime then
		-- (Chat 39) the rotation caps sudden death per mode (SetPhaseDurations { Overtime })
		local cap = self._phaseOverrides.Overtime or self._config.Overtime.MaxDuration
		if now - (match.OvertimeStartedAt or now) >= cap then
			self:_enterEnded(match, "Overtime limit")
		end
		return
	end
	local remaining = (match.RegulationEndsAt or now) - now
	self:_timeCallouts(match, remaining)
	if remaining <= 0 then
		self:_timeUp(match, now)
		return
	end
	if self._phase == "Playing" and remaining <= match.FinalPhaseDuration then
		self:_setPhase("FinalPhase", remaining)
	end
end

function MatchMachine._timeUp(self: MatchMachine, match: ActiveMatch, now: number)
	if match.Mode.AllowOvertime and not match.Failed then
		local ok, enter = self:_callMode(match, "ShouldEnterOvertime")
		if ok and enter == true then
			match.Overtime = true
			match.OvertimeStartedAt = now
			self:_callout("Overtime", nil)
			self:_setPhase("Playing", nil)
			return
		end
		if ok and enter ~= nil and enter ~= false then
			self:_failMode(match, "ShouldEnterOvertime returned " .. typeof(enter) .. " (expected a boolean)")
		end
		if self:_takePendingEnd(match) then
			return
		end
	end
	self:_enterEnded(match, "Time")
end

------------------------------------------------------------------------------------------------
-- Phase transitions
------------------------------------------------------------------------------------------------

function MatchMachine._duration(self: MatchMachine, phase: string): number
	local override = self._phaseOverrides[phase]
	if override ~= nil then
		return override
	end
	return (self._config.PhaseDurations :: any)[phase] :: number
end

function MatchMachine._setPhase(self: MatchMachine, phase: MatchPhase, duration: number?)
	if self._pause ~= nil and not MatchPhases.IsLive(phase) then
		self:_dropPause() -- (admin dashboard 2026-10-14) the round ended or was abandoned: the pause goes with it
	end
	local old: MatchPhase = self._phase
	local now = self._env.Now()
	self._phase = phase
	self._phaseStartedAt = now
	self._phaseEndsAt = if duration ~= nil then now + duration else nil
	local match = self._match
	if old ~= phase then
		self._log:Info(
			"phase %s -> %s%s",
			old,
			phase,
			if match then string.format(" (match %s, %s on %s)", match.Id, match.Mode.Id, match.MapId) else ""
		)
	end
	self:_replicateState()
	local handler = self._onPhaseChanged
	if handler ~= nil and old ~= phase then
		local ok, problem = protect(handler, phase, old)
		if not ok then
			self._log:Error("PhaseChanged handler failed: %s", tostring(problem))
		end
	end
end

function MatchMachine._enterIdle(self: MatchMachine)
	if self:_countHumans() >= self._config.Lobby.MinPlayers then
		self:_enterLobby()
	else
		self:_setPhase("Waiting", nil)
	end
end

function MatchMachine._enterLobby(self: MatchMachine)
	local countdown = if self._config.AutoStartMatches then self:_duration("Lobby") else nil
	self:_setPhase("Lobby", countdown)
end

function MatchMachine._autoStart(self: MatchMachine)
	local entry = self:_nextRotationEntry()
	if entry ~= nil then
		self._busy -= 1 -- StartMatch is an entry point; the auto loop calls it from Step
		local ok, problem = pcall(function()
			self:StartMatch({ ModeId = entry.ModeId, MapId = entry.MapId })
		end)
		self._busy += 1
		if ok then
			return
		end
		self._log:Warn("auto start of %s on %s failed: %s", entry.ModeId, entry.MapId, tostring(problem))
	else
		self:_warnOnce("rotation", "auto start: no playable mode/map in MatchConfig.AutoRotation")
	end
	self:_enterLobby() -- restart the countdown
end

function MatchMachine._nextRotationEntry(self: MatchMachine): MatchConfig.RotationEntry?
	local rotation = self._config.AutoRotation
	local env = self._env
	local function playable(entry: MatchConfig.RotationEntry): boolean
		return self._modes:Get(entry.ModeId) ~= nil and env.HasMap(entry.MapId) and env.MapSupportsMode(entry.MapId, entry.ModeId)
	end
	for offset = 1, #rotation do
		local index = (self._rotationIndex + offset - 1) % #rotation + 1
		local entry = rotation[index]
		if playable(entry) then
			self._rotationIndex = index
			return entry
		end
	end
	local fallback = self._config.AutoRotationFallback
	if fallback ~= nil and playable(fallback) then
		return fallback
	end
	return nil
end

function MatchMachine._enterLoading(self: MatchMachine, match: ActiveMatch)
	local env = self._env
	local mode = match.Mode
	local settings = match.Settings
	self:_setPhase("Loading", self:_duration("Loading"))
	local started = self._onMatchStarted
	if started ~= nil then
		local ok, problem = protect(started, match.Id, settings)
		if not ok then
			self._log:Error("MatchStarted handler failed: %s", tostring(problem))
		end
	end

	-- Map, paint surfaces and spawns.
	local map = env.LoadMap(match.MapId)
	if map == nil then
		error(string.format("map %q failed to load", match.MapId), 0)
	end
	match.Map = map
	-- (2026-11-07, FFA on Testing Map) the mode's MapRules.RemoveFolders leave the map before it is prepared
	-- (FreeForAllMode: TeamForcefields, the team bases' safe zones; BaseFields re-reads the map within its
	-- RescanInterval, long before Playing)
	local mapRules = (mode :: any).MapRules
	local removeFolders = if type(mapRules) == "table" then mapRules.RemoveFolders else nil
	if type(removeFolders) == "table" then
		for _, folderName in removeFolders do
			local folder = if type(folderName) == "string" then map:FindFirstChild(folderName) else nil
			if folder ~= nil then
				folder:Destroy()
			end
		end
	end
	env.PrepareMap(map)

	-- Teams and participants.
	env.ConfigureTeams(mode.TeamType, mode.TeamCount, self:_paletteFor(match))
	env.SetFriendlyFire(settings.FriendlyFire == true)
	self:_buildRoster(match)
	local roster = self:_rosterList(match)
	env.AssignTeams(roster, settings.TeamAssignments, roster)
	self:_enforceTeamSize(match)

	-- Stats, combat state, objectives and weapons.
	env.ResetTurfPoints()
	for _, combatant in self:_rosterList(match) do
		self:_resetStats(match, combatant)
		env.ResetCombatant(combatant.Id)
		self:_snapshotLoadout(match, combatant.Id)
		self:_applyWeaponRules(match, combatant.Id)
	end
	if mode.UsesObjectives then
		-- Only this match's roster may touch objectives (not spectators or combatants over the cap).
		env.SetupObjectives(map, mode.Id, function(id: CombatantId): boolean
			return self._match == match and match.Roster[id] ~= nil
		end)
	end
	env.SetRespawnEnabled(false)
	env.SetRespawnDelay(mode.RespawnRules.Delay)

	-- The mode's state.
	local context = self:_buildContext(match)
	match.Context = context
	local ok, state = self:_callMode(match, "CreateState")
	if ok then
		context.State = state
	end
	match.ScoresDirty = true
	self:_flushScores(match, env.Now(), true)
end

function MatchMachine._enterIntro(self: MatchMachine, match: ActiveMatch)
	local env = self._env
	self:_setPhase("Intro", self:_duration("Intro"))
	match.ReadyCalloutAt = self._phaseStartedAt + self._config.Callouts.ReadyAt
	env.SetRespawnEnabled(false)
	for _, combatant in self:_rosterList(match) do
		env.SpawnNow(combatant.Id)
	end
end

function MatchMachine._enterPlaying(self: MatchMachine, match: ActiveMatch)
	local env = self._env
	local now = env.Now()
	match.PlayStartedAt = now
	match.RegulationEndsAt = now + match.Duration
	-- Too short for the one-minute callout: never send it.
	if match.Duration <= self._config.Callouts.OneMinuteAt then
		match.Callouts.OneMinuteLeft = true
	end
	env.SetRespawnDelay(match.Mode.RespawnRules.Delay)
	env.SetRespawnEnabled(match.RespawnEnabled)
	self:_setPhase("Playing", math.max(0, match.Duration - match.FinalPhaseDuration))
	self:_callout("Go", nil)
	self:_callMode(match, "OnMatchStarted")
end

function MatchMachine._enterEnded(self: MatchMachine, match: ActiveMatch, reason: string)
	if match.EndReason ~= nil then
		return
	end
	local env = self._env
	local now = env.Now()
	match.FrozenElapsed = self:_elapsed(match)
	match.FrozenRemaining = self:_remaining(match)
	match.EndReason = reason
	match.PendingEnd = nil
	match.ScoresFrozen = true
	self:_pollStats(match, now, true)
	match.FrozenCoverage = copyCoverage(env.GetTurfCoverage())
	match.RespawnEnabled = false
	env.SetRespawnEnabled(false)
	if reason == "Time" or reason == "Overtime limit" then
		self:_callout("TimesUp", nil)
	else
		self:_callout("Finish", nil, { Reason = reason })
	end
	self:_setPhase("Ended", self:_duration("Ended"))
	self:_flushScores(match, now, true)
end

function MatchMachine._resultsInput(self: MatchMachine, match: ActiveMatch): MatchResults.ResultsInput
	local known: { [CombatantId]: boolean } = {}
	for id in match.Roster do
		known[id] = true
	end
	for id in match.Departed do
		known[id] = true
	end
	return {
		MatchId = match.Id,
		ModeId = match.Mode.Id,
		MapId = match.MapId,
		DurationPlayed = match.FrozenElapsed or 0,
		TeamType = match.Mode.TeamType,
		TeamCount = match.Mode.TeamCount,
		Combatants = self:_rosterList(match),
		KnownIds = known,
		TeamScores = match.TeamScores,
		CombatantScores = match.CombatantScores,
		Stats = match.Stats,
	}
end

function MatchMachine._enterResults(self: MatchMachine, match: ActiveMatch)
	local input = self:_resultsInput(match)
	local winner: WinnerResult = MatchResults.Draw("Error")
	local results: MatchResultsT? = nil

	match.Finalizing = true
	local ok, value = self:_callMode(match, "DetermineWinner")
	-- (admin panel 2026-10-08) EndMatch options.Winner replaces the mode's pick. DetermineWinner still runs first:
	-- modes keep their judge / standings state for BuildResults there.
	if ok and match.ForcedWinner ~= nil then
		value = match.ForcedWinner
	end
	if ok then
		local valid, problem = MatchResults.ValidateWinner(value, match.Mode.TeamType, match.Mode.TeamCount, input.KnownIds)
		if valid ~= nil then
			winner = valid
		else
			self:_failMode(match, "DetermineWinner returned an invalid WinnerResult: " .. tostring(problem))
		end
	end
	if not match.Failed then
		local built, rawResults = self:_callMode(match, "BuildResults", winner)
		if built then
			local sanitized, problem = MatchResults.Sanitize(rawResults, winner, input)
			if sanitized ~= nil then
				results = sanitized
			else
				self:_failMode(match, "BuildResults returned invalid MatchResults: " .. tostring(problem))
			end
		end
	end
	match.Finalizing = false
	if match.Failed or results == nil then
		winner = MatchResults.Draw("Error")
		results = MatchResults.BuildDefault(input, winner)
	end
	local final = results :: MatchResultsT
	if table.isfrozen(final) then
		final = table.clone(final)
	end
	final.Source = match.Source -- Chat 24B (L1): who started the match (rewards depend on it)
	self:_finishRows(match, final) -- (Chat 31) names, avatars and the leavers' rows
	match.Winner = winner
	match.Results = final
	self._lastResults = final

	self:_setPhase("Results", self:_duration("Results"))
	self:_flushScores(match, self._env.Now(), true)
	self._env.FireAll("MatchResults", final)
	local ended = self._onMatchEnded
	if ended ~= nil then
		local fired, problem = protect(ended, final)
		if not fired then
			self._log:Error("MatchEnded handler failed: %s", tostring(problem))
		end
	end
end

local function wholeNumber(value: any): number
	return if isFiniteNumber(value) then math.floor(value + 0.5) else 0
end

--[[
	(Chat 49) A row's share of the round: its play time over the round's play time (DurationPlayed), 0..1. A round
	that ended before play began (in Loading / Intro: DurationPlayed 0) counts as a whole round for everyone still
	in it (share 1, the reward as before Chat 49) and as nothing for anyone who left.
]]
local function participationOf(played: number, duration: number, stillIn: boolean): number
	if duration > 0 then
		return math.clamp(played / duration, 0, 1)
	end
	return if stillIn then 1 else 0
end

--[[
	(Chat 31) Every row gets its combatant's DisplayName, AvatarUserId and Left = false (rows stay readable once
	records are gone), and every player who left the server during the match gets a row after the others with
	its stats, its score and Left = true (WAVE_H §3: leavers keep their row). QUIT MATCH quitters still get
	none (Chat 27B: no rewards for them; audit 2026-11-13, round 5: server_match#34: with MatchConfig.QuitResultsRow they get the Left row a
	leaver gets) and neither do bots that were taken out (the rotation swaps bots
	for deploying humans; their team's score keeps what they scored).
	(Chat 49) Every row (Left rows too) also gets PlayedSeconds and Participation (time played, see _presenceJoin).
	(match end build, helper A, 2026-10-09) Last, results.Showcase (_buildShowcase), which also moves the "MVP" medal.
]]
function MatchMachine._finishRows(self: MatchMachine, match: ActiveMatch, results: MatchResultsT)
	local rows = results.Combatants
	local duration = if isFiniteNumber(results.DurationPlayed) then math.max(results.DurationPlayed, 0) else self:_elapsed(match)
	local present: { [CombatantId]: boolean } = {}
	for _, row in rows do
		local id = row.CombatantId
		present[id] = true
		local combatant = match.Roster[id] or match.Departed[id]
		local leaver = match.Leavers[id]
		if leaver ~= nil then
			row.DisplayName = leaver.Name
			row.AvatarUserId = leaver.AvatarUserId
		elseif combatant ~= nil then
			row.DisplayName = displayNameOf(combatant)
			row.AvatarUserId = avatarOf(combatant)
		end
		row.Left = false
		local played = self:_playedSeconds(match, id)
		row.PlayedSeconds = played
		row.Participation = participationOf(played, duration, match.Roster[id] ~= nil)
		local bonus = match.KillBonus[id]
		row.Headshots = if bonus ~= nil then bonus.Headshots else 0
		row.Dominations = if bonus ~= nil then bonus.Dominations else 0
		-- (weapon showroom, 2026-10-08, S18) splats per weapon item, only on rows that splatted with a weapon
		local weaponKills = match.WeaponKills[id]
		if weaponKills ~= nil then
			local extended: any = row
			extended.WeaponKills = table.clone(weaponKills)
		end
	end
	local leavers: { CombatantId } = {}
	for id in match.Leavers do
		local combatant = match.Departed[id]
		if not present[id] and not match.Benched[id] and combatant ~= nil and combatant.Kind == "Player" then
			table.insert(leavers, id)
		end
	end
	-- (audit 2026-11-13, round 5: server_match#34) MatchConfig.QuitResultsRow: a QUIT MATCH quitter (benched, still on the server) gets
	-- the same Left row as a player who disconnected; off (today) = no row (Chat 27B)
	if self._config.QuitResultsRow == true then
		for id in match.Benched do
			local combatant = match.Departed[id]
			if not present[id] and match.Leavers[id] == nil and combatant ~= nil and combatant.Kind == "Player" then
				table.insert(leavers, id)
			end
		end
	end
	table.sort(leavers)
	for _, id in leavers do
		local quitter = match.Departed[id] :: Combatant -- every id here has one (the filters above)
		local info: LeaverInfo = match.Leavers[id]
			or { TeamId = quitter.TeamId, Name = displayNameOf(quitter), AvatarUserId = avatarOf(quitter) } -- (#34) as a leaver's
		local stats = match.Stats[id]
		local played = self:_playedSeconds(match, id)
		table.insert(rows, {
			CombatantId = id,
			TeamId = info.TeamId,
			Score = wholeNumber(match.CombatantScores[id]),
			Kills = if stats then stats.Kills else 0,
			Deaths = if stats then stats.Deaths else 0,
			Assists = if stats then stats.Assists else 0,
			TurfPoints = wholeNumber(if stats then stats.TurfPoints else 0),
			Medals = {},
			DisplayName = info.Name,
			AvatarUserId = info.AvatarUserId,
			Left = true,
			PlayedSeconds = played,
			Participation = participationOf(played, duration, false),
			Headshots = if match.KillBonus[id] ~= nil then match.KillBonus[id].Headshots else 0,
			Dominations = if match.KillBonus[id] ~= nil then match.KillBonus[id].Dominations else 0,
		})
		local weaponKills = match.WeaponKills[id] -- (weapon showroom, S18)
		if weaponKills ~= nil then
			local extended: any = rows[#rows]
			extended.WeaponKills = table.clone(weaponKills)
		end
	end
	-- (match end build, helper A, 2026-10-09; CONTRACT.md §2) the round-end show's data, built from the finished rows;
	-- a failure only costs the show (clients without a Showcase play the old round end)
	local built, showcase = pcall(function(): Match.Showcase
		return self:_buildShowcase(match, results)
	end)
	if built then
		results.Showcase = showcase
	else
		self._log:Error("match %s: the match-end Showcase failed: %s", match.Id, tostring(showcase))
	end
end

------------------------------------------------------------------------------------------------
-- (match end build, helper A, 2026-10-09) results.Showcase: the round-end show (reference/match_end/CONTRACT.md §2)
------------------------------------------------------------------------------------------------

local SHOWCASE_VERSION = 1
local MVP_MEDAL = "MVP" -- the Shared/Modes/Awards medal id; it follows Showcase.Mvp

type Flags = { Captures: number, Returns: number }

-- A finite number >= 0 as a whole number, else 0.
local function showCount(value: any): number
	return if isFiniteNumber(value) then math.max(0, math.floor(value + 0.5)) else 0
end

-- Capture the Flag's flags per combatant (ModeData.Players[i].Captures / .Returns); empty for the other modes.
local function flagsOf(modeData: any): { [CombatantId]: Flags }
	local flags: { [CombatantId]: Flags } = {}
	local players = if type(modeData) == "table" then modeData.Players else nil
	if type(players) ~= "table" then
		return flags
	end
	for _, entry in players do
		if type(entry) == "table" and isInteger(entry.CombatantId) then
			flags[entry.CombatantId] = { Captures = showCount(entry.Captures), Returns = showCount(entry.Returns) }
		end
	end
	return flags
end

--[[
	The weapon a showcase entry holds: of the items it splatted with this round (WeaponKills), the gun (a
	WeaponConfig weapon) with the most splats, before any sub weapon (the grenade); ties in slot order (Primary,
	Secondary, Utility), then by id. nil when it splatted with nothing known.
]]
local function mainWeaponOf(weaponKills: { [string]: number }?): string?
	if type(weaponKills) ~= "table" then
		return nil
	end
	local candidates: { { Id: string, Tier: number, Splats: number, Slot: number } } = {}
	for itemId, splats in weaponKills do
		local kind = if type(itemId) == "string" then WeaponSlots.KindOf(itemId) else nil
		if kind ~= nil and isFiniteNumber(splats) and splats > 0 then
			table.insert(candidates, {
				Id = itemId,
				Tier = if kind == "Weapon" then 1 else 2,
				Splats = splats,
				Slot = WeaponSlots.IndexOf(WeaponSlots.SlotOf(itemId)) or 4,
			})
		end
	end
	table.sort(candidates, function(a, b): boolean
		if a.Tier ~= b.Tier then
			return a.Tier < b.Tier
		end
		if a.Splats ~= b.Splats then
			return a.Splats > b.Splats
		end
		if a.Slot ~= b.Slot then
			return a.Slot < b.Slot
		end
		return a.Id < b.Id
	end)
	local first = candidates[1]
	return if first ~= nil then first.Id else nil
end

-- The skin `combatant` wears on `weaponId`: its record's slot attributes (Shared/Weapons/WeaponSlots); nil = default.
local function skinOf(combatant: Combatant?, weaponId: string?): string?
	if combatant == nil or weaponId == nil then
		return nil
	end
	local record: any = combatant.Record
	if typeof(record) ~= "Instance" then
		return nil
	end
	for _, slot in WeaponSlots.Names do
		if record:GetAttribute(WeaponSlots.WeaponAttribute(slot)) == weaponId then
			local skin: any = record:GetAttribute(WeaponSlots.SkinAttribute(slot))
			if type(skin) == "string" and skin ~= "" and skin ~= WeaponSlots.DefaultSkin then
				return skin
			end
			return nil
		end
	end
	return nil
end

------------------------------------------------------------------------------------------------
-- (top 3 show, t3-server, 2026-10-21; reference/top3_show/build/CONTRACT.md "Data", PLAN.md §8 / §9 M2) The
-- Showcase's Top 3 extras: each ranked player's lifetime splats and the spot the Top 3 stand on.
------------------------------------------------------------------------------------------------

-- ProgressionService grants the results right after the Showcase is built (MatchEnded) and adds
-- Rewards.sanitizeStats(row).Kills to the profile's Stats.Kills: the row's Kills, whole, at most
-- ProgressionConfig.MatchStatCaps.Kills, and nothing for a NoRewards match or a RewardPolicy.UnrewardedSources
-- source. Applied here too so a plate shows what the profile holds a moment later (MatchEndShowcase.spec checks it
-- against those modules).
local ProgressionConfig = require(ReplicatedStorage.Shared.Config.ProgressionConfig)
local RewardPolicy = require(game:GetService("ServerScriptService").Server.Services.ProgressionService.RewardPolicy) -- (audit 2026-11-13, decision 2)
local UNREWARDED_SOURCES: { [string]: boolean } = RewardPolicy.UnrewardedSources -- (audit 2026-11-12, server_match#35) the one list

-- The splats the grant adds to this row's profile (0 when the match grants nothing).
local function creditedSplats(match: ActiveMatch, results: MatchResultsT, row: Match.CombatantResult): number
	local source: any = if type(results.Source) == "string" then results.Source else match.Source
	-- (audit 2026-11-13, decision 2) a failed match pays nothing either (RewardPolicy.PayFailedMatches)
	if match.Settings.NoRewards == true or UNREWARDED_SOURCES[source] == true or (match.Failed == true and RewardPolicy.PayFailedMatches ~= true) then
		return 0
	end
	local kills: any = row.Kills
	if not isFiniteNumber(kills) or kills <= 0 then
		return 0
	end
	return math.floor(math.min(kills, ProgressionConfig.MatchStatCaps.Kills))
end

--[[
	A ranked row's Lifetime and LifetimeAdd: the player's lifetime splats once this match is granted (the
	environment's GetLifetimeSplats: the profile's count now, + this match's part) and this match's part
	(creditedSplats; 0 when the environment's RewardsWithheld says the grant skips the player). (nil, nil) for bots,
	without GetLifetimeSplats or without a loaded profile. A failing environment call only drops these fields.
]]
local function lifetimeOf(
	self: MatchMachine,
	match: ActiveMatch,
	results: MatchResultsT,
	row: Match.CombatantResult
): (number?, number?)
	local env = self._env
	local getLifetime = env.GetLifetimeSplats
	local id = row.CombatantId
	local combatant = match.Roster[id] or match.Departed[id]
	if getLifetime == nil or combatant == nil or combatant.Kind ~= "Player" then
		return nil, nil
	end
	local ok, before = pcall(getLifetime, id)
	if not ok then
		self._log:Warn("match %s: GetLifetimeSplats(%d) failed: %s", match.Id, id, tostring(before))
		return nil, nil
	end
	if not isFiniteNumber(before) or before < 0 then
		return nil, nil
	end
	local add = creditedSplats(match, results, row)
	local withheld = env.RewardsWithheld
	if add > 0 and withheld ~= nil then
		local checked, skipped = pcall(withheld, id)
		if checked and skipped == true then
			add = 0
		end
	end
	return math.floor(before) + add, add
end

-- The last Top 3 spot each machine (one per server) picked on each map, so that map's next show stands somewhere
-- else. Weak keys: a machine's memory goes with it.
local lastTop3Spots: { [any]: { [string]: string } } = setmetatable({}, { __mode = "k" }) :: any

-- A whole-number seed from a match id ((h * 31 + byte) mod 2^32): one match always picks the same spot.
local function seedOf(text: string): number
	local h = 0
	for i = 1, #text do
		h = (h * 31 + string.byte(text, i)) % 4294967296
	end
	return h
end

--[[
	The Top 3 spot from `spots` (the environment's GetTop3Spots: { Name, Weight }): the entries with a name (a
	repeated name counts once) and a weight above 0 (missing or not a finite number: 1), by name; `last` (this
	server's previous pick on the map) left out unless it is the only one; then a weighted random pick seeded by
	`matchId`. nil when no spot is left. Pure (specs call it).
]]
function MatchMachine._pickTop3Spot(spots: any, matchId: string, last: string?): string?
	if type(spots) ~= "table" then
		return nil
	end
	local candidates: { { Name: string, Weight: number } } = {}
	local seen: { [string]: boolean } = {}
	for _, spot in spots do
		local name: any = if type(spot) == "table" then spot.Name else nil
		if type(name) == "string" and name ~= "" and not seen[name] then
			seen[name] = true
			local weight: any = spot.Weight
			if not isFiniteNumber(weight) then
				weight = 1
			end
			if weight > 0 then
				table.insert(candidates, { Name = name, Weight = weight })
			end
		end
	end
	table.sort(candidates, function(a, b): boolean
		return a.Name < b.Name
	end)
	if last ~= nil and #candidates > 1 then
		for index, candidate in candidates do
			if candidate.Name == last then
				table.remove(candidates, index)
				break
			end
		end
	end
	local total = 0
	for _, candidate in candidates do
		total += candidate.Weight
	end
	if total <= 0 then
		return nil
	end
	local roll = Random.new(seedOf(matchId)):NextNumber() * total
	for _, candidate in candidates do
		roll -= candidate.Weight
		if roll < 0 then
			return candidate.Name
		end
	end
	return candidates[#candidates].Name
end

-- The Showcase's Spot for `match`: a pick from the environment's GetTop3Spots (at Results the round's map is still the
-- active one), remembered as this server's last pick on that map. nil without GetTop3Spots or spots; a failing call
-- only drops the Spot.
local function top3SpotOf(self: MatchMachine, match: ActiveMatch): string?
	local getSpots = self._env.GetTop3Spots
	if getSpots == nil then
		return nil
	end
	local ok, spots = pcall(getSpots)
	if not ok then
		self._log:Warn("match %s: GetTop3Spots failed: %s", match.Id, tostring(spots))
		return nil
	end
	local memory = lastTop3Spots[self]
	if memory == nil then
		memory = {}
		lastTop3Spots[self] = memory
	end
	local spot = MatchMachine._pickTop3Spot(spots, match.Id, memory[match.MapId])
	if spot ~= nil then
		memory[match.MapId] = spot
	end
	return spot
end

--[[
	(match end build, helper A, 2026-10-09; CONTRACT.md §2) results.Showcase from the finished rows:
	  * ranked: every row still in the round (Left rows never), both teams, bots too (D2), by Shared/Modes/MatchScore
	    with MatchEndConfig.Score (D1); flags captured from ModeData.Players (Capture the Flag);
	  * Mvp: rank 1 when its score is above 0, else nil (no MVP part);
	  * Top: ranks 1..MatchEndConfig.TopCount with the best streak (KillBonus.Best), the main weapon (mainWeaponOf,
	    else the loadout's primary from match.Loadouts) and its skin, and the Accolades titles; (top 3 show,
	    2026-10-21) Lifetime / LifetimeAdd (lifetimeOf: a player's lifetime splats once this match is granted);
	  * Teams: per team (team modes; empty in free-for-all), Kills / Assists / Deaths of everyone who played for it
	    (every row, leavers too, plus participants without a row: bots the rotation swapped out, QUIT MATCH
	    quitters) and Captures from ModeData.Players;
	  * Spot (top 3 show, 2026-10-21): where the Top 3 stand (top3SpotOf; nil without spots or with nobody ranked).
	Moves the "MVP" medal to the Mvp's row (first, as in Awards.MEDAL_ORDER) and off every other row; nothing is
	added when there is no Mvp. Arrays only (remote serialisation).
]]
function MatchMachine._buildShowcase(self: MatchMachine, match: ActiveMatch, results: MatchResultsT): Match.Showcase
	local rows = results.Combatants
	local flags = flagsOf(results.ModeData)
	local rowsById: { [CombatantId]: Match.CombatantResult } = {}
	local candidates: { MatchScore.Ranked } = {}
	for _, row in rows do
		local id = row.CombatantId
		rowsById[id] = row
		if row.Left ~= true then
			local flag = flags[id]
			table.insert(candidates, {
				CombatantId = id,
				Kills = showCount(row.Kills),
				Deaths = showCount(row.Deaths),
				Assists = showCount(row.Assists),
				Captures = if flag ~= nil then flag.Captures else 0,
			})
		end
	end
	local ranked = MatchScore.rank(candidates, MatchEndConfig.Score)
	local mvp = MatchScore.mvp(ranked)

	local top: { Match.ShowcaseEntry } = {}
	for rank = 1, math.min(MatchEndConfig.TopCount, #ranked) do
		local entry = ranked[rank]
		local id = entry.CombatantId
		local row = rowsById[id]
		local flag = flags[id]
		local bonus = match.KillBonus[id]
		local weaponKills = match.WeaponKills[id]
		local weaponId = mainWeaponOf(weaponKills)
		if weaponId == nil then
			local loadout = match.Loadouts[id]
			if loadout ~= nil and isNonEmptyString(loadout.WeaponId) then
				weaponId = loadout.WeaponId
			end
		end
		local stats: Accolades.AwardStats = {
			Kills = entry.Kills,
			Deaths = entry.Deaths,
			Assists = entry.Assists,
			Captures = entry.Captures,
			Returns = if flag ~= nil then flag.Returns else 0,
			Headshots = showCount(row.Headshots),
			Dominations = showCount(row.Dominations),
			BestStreak = if bonus ~= nil then showCount(bonus.Best) else 0,
			Score = entry.Score or 0,
			IsMvp = id == mvp,
			ClassKills = Accolades.classKills(weaponKills),
		}
		local awards, values = Accolades.pick(stats, MatchEndConfig.Awards.MaxPerPlayer)
		local lifetime, lifetimeAdd = lifetimeOf(self, match, results, row) -- (top 3 show, 2026-10-21)
		table.insert(top, {
			CombatantId = id,
			TeamId = row.TeamId,
			Rank = rank,
			Score = stats.Score,
			Kills = stats.Kills,
			Deaths = stats.Deaths,
			Assists = stats.Assists,
			Captures = stats.Captures,
			Returns = stats.Returns,
			Headshots = stats.Headshots,
			Dominations = stats.Dominations,
			BestStreak = stats.BestStreak,
			WeaponId = weaponId,
			Skin = skinOf(match.Roster[id], weaponId),
			Awards = awards,
			AwardValues = values,
			DisplayName = row.DisplayName,
			AvatarUserId = row.AvatarUserId,
			Lifetime = lifetime,
			LifetimeAdd = lifetimeAdd,
		})
	end

	local teams: { Match.ShowcaseTeam } = {}
	if match.Mode.TeamType == "Teams" then
		local byTeam: { [TeamId]: Match.ShowcaseTeam } = {}
		for teamId = 1, match.Mode.TeamCount do
			local team: Match.ShowcaseTeam = { TeamId = teamId, Kills = 0, Assists = 0, Deaths = 0, Captures = 0 }
			byTeam[teamId] = team
			table.insert(teams, team)
		end
		local counted: { [CombatantId]: boolean } = {}
		local function add(teamId: any, id: CombatantId, kills: any, assists: any, deaths: any)
			local team = if type(teamId) == "number" then byTeam[teamId] else nil
			if team == nil or counted[id] then
				return
			end
			counted[id] = true
			team.Kills += showCount(kills)
			team.Assists += showCount(assists)
			team.Deaths += showCount(deaths)
			local flag = flags[id]
			if flag ~= nil then
				team.Captures += flag.Captures
			end
		end
		for _, row in rows do
			add(row.TeamId, row.CombatantId, row.Kills, row.Assists, row.Deaths)
		end
		local others: { CombatantId } = {}
		for id in match.Stats do
			if not counted[id] then
				table.insert(others, id)
			end
		end
		table.sort(others)
		for _, id in others do
			local stats = match.Stats[id]
			local leaver = match.Leavers[id]
			local combatant = match.Departed[id] or match.Roster[id]
			local teamId: any = if leaver ~= nil then leaver.TeamId elseif combatant ~= nil then combatant.TeamId else nil
			add(teamId, id, stats.Kills, stats.Assists, stats.Deaths)
		end
	end

	-- One MVP everywhere: the "MVP" medal follows the show's MVP (the board's tag, rewards, match history)
	for _, row in rows do
		local medals: any = row.Medals
		if type(medals) == "table" and table.find(medals, MVP_MEDAL) ~= nil then
			local kept: { string } = {}
			for _, medal in medals do
				if medal ~= MVP_MEDAL then
					table.insert(kept, medal)
				end
			end
			row.Medals = kept
		end
	end
	if mvp ~= nil then
		local row = rowsById[mvp]
		local medals: { string } = if type(row.Medals) == "table" then table.clone(row.Medals) else {}
		table.insert(medals, 1, MVP_MEDAL)
		row.Medals = medals
	end

	return {
		Version = SHOWCASE_VERSION,
		Mvp = mvp,
		Top = top,
		Teams = teams,
		Spot = if #top > 0 then top3SpotOf(self, match) else nil, -- (top 3 show, 2026-10-21)
	}
end

--[[
	(audit 2026-11-13, Lows: server_match#33) The world teardown of a match end: one helper for the normal end
	(_enterResetting) and recovery after a step error (_recover, which skipped the paint reset, friendly fire off and the
	lobby map). Match events off, loadouts back, respawns off, objectives, paint, friendly fire and teams reset, the lobby
	map (unless the roster policy keeps the map). Each part runs protected: a failure is logged and the rest still runs.
]]
function MatchMachine._teardownMatch(self: MatchMachine, match: ActiveMatch)
	local env = self._env
	local function part(label: string, fn: any, ...: any)
		local ok, problem = xpcall(fn, debug.traceback, ...)
		if not ok then
			self._log:Error("match %s teardown: %s failed: %s", match.Id, label, tostring(problem))
		end
	end
	part("events", self._disconnectMatch, self, match)
	part("loadouts", self._restoreLoadouts, self, match)
	part("SetRespawnEnabled", env.SetRespawnEnabled, false)
	part("ClearObjectives", env.ClearObjectives)
	part("ResetPaint", env.ResetPaint)
	part("SetFriendlyFire", env.SetFriendlyFire, false)
	part("ResetTeams", env.ResetTeams)
	part("lobby map", self._returnToLobbyMap, self, true) -- (Chat 31) unless the roster policy keeps the map
end

function MatchMachine._enterResetting(self: MatchMachine, match: ActiveMatch)
	self:_setPhase("Resetting", self:_duration("Resetting"))
	self:_teardownMatch(match) -- (audit 2026-11-13, Lows: server_match#33) shared with _recover, each part protected
	self._match = nil
end

function MatchMachine._finishReset(self: MatchMachine)
	local env = self._env
	env.SetRespawnEnabled(true)
	local everyone = env.GetCombatants()
	table.sort(everyone, participantOrder)
	for _, combatant in everyone do
		if self:_allows("SpawnOnReset", combatant) then -- (Chat 31) the rotation keeps humans in the lobby
			env.SpawnNow(combatant.Id)
		end
	end
	self:_enterIdle()
end

-- Internal error outside mode code: abandon the match and clean up as far as possible.
-- (audit 2026-11-13, Lows: server_match#33) That is everything a normal end does: its teardown (_teardownMatch; the
-- paint reset, friendly fire off and the lobby map were skipped here), then its respawns and idle (_finishReset), at
-- once like AbortMatch (no Resetting phase).
function MatchMachine._recover(self: MatchMachine)
	local match = self._match
	self._match = nil
	self._busy += 1
	local ok, problem = xpcall(function()
		if match ~= nil then
			self:_teardownMatch(match)
			self:_finishReset()
			-- (Chat 28) quitters are held out of the world until a reset: bring back now those _finishReset did not (the
			-- roster policy's SpawnOnReset)
			for id in match.Benched do
				local quitter = match.Departed[id]
				if quitter == nil or not self:_allows("SpawnOnReset", quitter) then
					self._env.SpawnNow(id)
				end
			end
		else
			self:_setPhase("Waiting", nil)
		end
	end, debug.traceback)
	self._busy -= 1
	if not ok then
		self._phase = "Waiting"
		self._phaseEndsAt = nil
		self._log:Error("recovery failed: %s", tostring(problem))
	end
end

function MatchMachine._loadLobbyMap(self: MatchMachine)
	local mapId = self:GetLobbyMapId()
	if mapId == nil then
		return
	end
	local env = self._env
	if not env.HasMap(mapId) then
		self:_warnOnce("lobbymap", "lobby map %q not found in ServerStorage.Maps; keeping the current world", mapId)
		return
	end
	local ok, problem = pcall(function()
		local map = env.LoadMap(mapId)
		if map ~= nil then
			env.PrepareMap(map)
		end
	end)
	if not ok then
		self._log:Error("lobby map %q failed to load: %s", mapId, tostring(problem))
	end
end

------------------------------------------------------------------------------------------------
-- Participants and events
------------------------------------------------------------------------------------------------

function MatchMachine._countHumans(self: MatchMachine): number
	local count = 0
	for _, combatant in self._env.GetCombatants() do
		if combatant.Kind == "Player" then
			count += 1
		end
	end
	return count
end

function MatchMachine._rosterList(self: MatchMachine, match: ActiveMatch): { Combatant }
	local list: { Combatant } = {}
	for _, combatant in match.Roster do
		table.insert(list, combatant)
	end
	table.sort(list, function(a, b)
		return a.Id < b.Id
	end)
	return list
end

function MatchMachine._rosterCount(self: MatchMachine, match: ActiveMatch): number
	local count = 0
	for _ in match.Roster do
		count += 1
	end
	return count
end

--[[
	(Chat 49) Time played, for rewards scaled by it: a participant's time on the roster measured on the match's
	play clock (_elapsed: 0 through Loading and Intro, running through Playing / FinalPhase / overtime, frozen at
	Ended), so only play time counts and dead time counts too (the dead stay on the roster). A stint starts when
	the combatant joins the roster (the Loading roster, a deploy through AddParticipant, a mid-match joiner) and
	ends when it leaves (disconnect, QUIT MATCH) or with the round; a later stint adds to the earlier ones.
]]
function MatchMachine._presenceJoin(self: MatchMachine, match: ActiveMatch, id: CombatantId)
	local presence = match.Presence[id]
	if presence == nil then
		presence = { Played = 0, Since = nil }
		match.Presence[id] = presence
	end
	if presence.Since == nil then
		presence.Since = self:_elapsed(match)
	end
end

-- (Chat 49) Ends the current stint of `id` (it leaves the roster) and banks its play time.
function MatchMachine._presenceLeave(self: MatchMachine, match: ActiveMatch, id: CombatantId)
	local presence = match.Presence[id]
	if presence == nil then
		return
	end
	local since = presence.Since
	if since ~= nil then
		presence.Played += math.max(0, self:_elapsed(match) - since)
		presence.Since = nil
	end
end

-- (Chat 49) Seconds of play time `id` spent in the round: every stint, the current one up to now (or the end).
function MatchMachine._playedSeconds(self: MatchMachine, match: ActiveMatch, id: CombatantId): number
	local presence = match.Presence[id]
	if presence == nil then
		return 0
	end
	local since = presence.Since
	return presence.Played + (if since ~= nil then math.max(0, self:_elapsed(match) - since) else 0)
end

--[[
	(Chat 09B) Players per team: MatchSettings.TeamSize in team modes (Duels 1v1 / 2v2), else nil
	(free-for-all modes have no teams to cap).
]]
function MatchMachine._teamCap(self: MatchMachine, match: ActiveMatch): number?
	local size = match.Settings.TeamSize
	if match.Mode.TeamType ~= "Teams" or not isInteger(size) or (size :: number) < 1 then
		return nil
	end
	return size
end

-- Roster size limit: the mode's MaxPlayers, and at most TeamSize x TeamCount when a TeamSize is set.
function MatchMachine._rosterCapacity(self: MatchMachine, match: ActiveMatch): number
	local capacity = match.Mode.MaxPlayers
	local cap = self:_teamCap(match)
	if cap ~= nil then
		capacity = math.min(capacity, cap * match.Mode.TeamCount)
	end
	return capacity
end

-- The team MatchSettings.TeamAssignments gives this combatant's player (customs), or nil.
function MatchMachine._assignedTeam(self: MatchMachine, match: ActiveMatch, combatant: Combatant): number?
	local assignments = match.Settings.TeamAssignments
	local player: any = combatant.Player
	if assignments == nil or player == nil then
		return nil
	end
	local ok, userId = pcall(function(): any
		return player.UserId
	end)
	if not ok or type(userId) ~= "number" then
		return nil
	end
	local teamId = assignments[userId]
	return if isInteger(teamId) then teamId else nil
end

-- Roster members currently on `teamId`.
function MatchMachine._teamCount(self: MatchMachine, match: ActiveMatch, teamId: number): number
	local count = 0
	for _, member in match.Roster do
		if member.TeamId == teamId then
			count += 1
		end
	end
	return count
end

-- Chat 24B (security L2): a custom match (RosterUserIds) admits its lobby's players and bots only.
local function admits(match: ActiveMatch, combatant: Combatant): boolean
	local members = match.RosterUserIds
	local player = combatant.Player
	if members == nil or player == nil then
		return true
	end
	return members[player.UserId] == true
end

function MatchMachine._buildRoster(self: MatchMachine, match: ActiveMatch)
	local candidates = table.clone(self._env.GetCombatants())
	table.sort(candidates, participantOrder)
	local capacity = self:_rosterCapacity(match)
	local cap = self:_teamCap(match)
	local assigned: { [number]: number } = {}
	local count = 0
	for _, combatant in candidates do
		local teamId = if cap ~= nil then self:_assignedTeam(match, combatant) else nil
		if not self:_allows("AutoJoin", combatant) then
			-- (Chat 31) the roster policy keeps it out (rotation: humans join through AddParticipant)
			self._log:Debug("match %s: combatant %d does not join on its own (roster policy)", match.Id, combatant.Id)
		elseif not admits(match, combatant) then
			self._log:Info("match %s is a custom match; combatant %d is not in its lobby", match.Id, combatant.Id)
		elseif count >= capacity then
			self._log:Info("match %s is full (%d); combatant %d does not take part", match.Id, capacity, combatant.Id)
		elseif cap ~= nil and teamId ~= nil and (assigned[teamId] or 0) >= cap then
			self._log:Info("match %s: team %d is full (TeamSize %d); combatant %d does not take part", match.Id, teamId, cap, combatant.Id)
		else
			match.Roster[combatant.Id] = combatant
			self:_presenceJoin(match, combatant.Id) -- (Chat 49) in from the start of play
			count += 1
			if teamId ~= nil then
				assigned[teamId] = (assigned[teamId] or 0) + 1
			end
		end
	end
	match.RosterReady = true
end

--[[
	(Chat 09B) No roster team above TeamSize. Since Chat 28 TeamService balances only among the
	roster (AssignTeams' roster argument), so this is a backstop: extras (e.g. TeamAssignments that
	stack one side) move to the roster team with the fewest members: bots and unassigned players
	first (highest ids first), players placed by TeamAssignments last.
]]
function MatchMachine._enforceTeamSize(self: MatchMachine, match: ActiveMatch)
	local cap = self:_teamCap(match)
	if cap == nil then
		return
	end
	local counts: { [number]: number } = {}
	for teamId = 1, match.Mode.TeamCount do
		counts[teamId] = self:_teamCount(match, teamId)
	end
	local members = self:_rosterList(match)
	table.sort(members, participantOrder)
	local movable: { Combatant } = {}
	for _, explicit in { false, true } do
		for index = #members, 1, -1 do
			local member = members[index]
			if (self:_assignedTeam(match, member) ~= nil) == explicit then
				table.insert(movable, member)
			end
		end
	end
	for _, member in movable do
		local from = member.TeamId
		local fromCount = counts[from]
		if fromCount ~= nil and fromCount > cap then
			local target: number? = nil
			for teamId = 1, match.Mode.TeamCount do
				if counts[teamId] < cap and (target == nil or counts[teamId] < counts[target :: number]) then
					target = teamId
				end
			end
			if target == nil then
				return
			end
			self._env.SetTeam(member.Id, target)
			counts[from] = fromCount - 1
			counts[target] += 1
			self._log:Info("match %s: team %d is over TeamSize %d; combatant %d moved to team %d", match.Id, from, cap, member.Id, target)
		end
	end
end

function MatchMachine._connectMatch(self: MatchMachine, match: ActiveMatch)
	local env = self._env
	local function connect(signal: any, handler: (...any) -> ())
		-- Event sources are optional: a service that is not implemented yet has no signal.
		if type(signal) == "table" and type(signal.Connect) == "function" then
			table.insert(match.Connections, signal:Connect(handler))
		end
	end
	connect(env.CombatantAdded, function(combatant: Combatant)
		if self._match == match then
			self:HandleCombatantAdded(combatant)
		end
	end)
	connect(env.CombatantRemoving, function(combatant: Combatant)
		if self._match == match then
			self:HandleCombatantRemoving(combatant)
		end
	end)
	connect(env.Eliminated, function(event: EliminationEvent)
		if self._match == match then
			self:HandleElimination(event)
		end
	end)
	connect(env.Respawned, function(combatant: Combatant)
		if self._match == match then
			self:HandleRespawned(combatant)
		end
	end)
	connect(env.ObjectiveEvent, function(event: ObjectiveEvent)
		if self._match == match then
			self:HandleObjectiveEvent(event)
		end
	end)
end

function MatchMachine._disconnectMatch(self: MatchMachine, match: ActiveMatch)
	for _, connection in match.Connections do
		connection:Disconnect()
	end
	table.clear(match.Connections)
end

-- A combatant appeared mid-match (human join or bot fill): join if there is room.
function MatchMachine.HandleCombatantAdded(self: MatchMachine, combatant: Combatant)
	local match = self._match
	if match == nil or match.EndReason ~= nil or not match.RosterReady then
		return -- before the roster exists Loading picks everyone up; after the end nobody joins
	end
	if type(combatant) ~= "table" or not isInteger(combatant.Id) or match.Roster[combatant.Id] ~= nil then
		return
	end
	if not self:_allows("AutoJoin", combatant) then
		return -- (Chat 31) the roster policy keeps it out (rotation: humans deploy through AddParticipant)
	end
	if not admits(match, combatant) then
		return -- Chat 24B (L2): not a player of this custom match
	end
	if self:_rosterCount(match) >= self:_rosterCapacity(match) then
		self._log:Info("match %s is full; combatant %d does not take part", match.Id, combatant.Id)
		return
	end
	local cap = self:_teamCap(match)
	local assignedTeam = if cap ~= nil then self:_assignedTeam(match, combatant) else nil
	if cap ~= nil and assignedTeam ~= nil and self:_teamCount(match, assignedTeam) >= cap then
		self._log:Info("match %s: team %d is full (TeamSize %d); combatant %d does not take part", match.Id, assignedTeam, cap, combatant.Id)
		return
	end
	self:_admit(match, combatant, nil)
end

--[[
	Puts `combatant` on the roster of the running match: team (balanced against the current roster only,
	Chat 28; then `teamId` when given), stats (a combatant back in the same match keeps its numbers),
	combat state, loadout snapshot and weapon rules; it spawns at once in Intro / Playing / FinalPhase.
]]
function MatchMachine._admit(self: MatchMachine, match: ActiveMatch, combatant: Combatant, teamId: TeamId?)
	local env = self._env
	local id = combatant.Id
	match.Roster[id] = combatant
	self:_presenceJoin(match, id) -- (Chat 49) its time in the round starts now (a deploy, a late joiner)
	match.Departed[id] = nil
	match.Leavers[id] = nil
	match.Benched[id] = nil -- (Chat 31) a quitter deploying again is back in the match
	-- Balanced against the current roster only (Chat 28): quitters and spectators do not count.
	env.AssignTeams({ combatant }, match.Settings.TeamAssignments, self:_rosterList(match))
	if teamId ~= nil then
		env.SetTeam(id, teamId)
	end
	self:_enforceTeamSize(match)
	local stats = match.Stats[id]
	if stats == nil then
		self:_resetStats(match, combatant)
	else
		for _, stat in STAT_NAMES do
			self:_writeStat(match, id, stat :: StatName, (stats :: any)[stat])
		end
	end
	env.ResetCombatant(id)
	self:_snapshotLoadout(match, id)
	self:_applyWeaponRules(match, id)
	if self._phase == "Intro" or MatchPhases.IsLive(self._phase) then
		env.SpawnNow(id)
	end
	match.ScoresDirty = true
	self:_callMode(match, "OnPlayerJoined", combatant)
end

local JOINABLE_PHASES: { [string]: boolean } = { Loading = true, Intro = true, Playing = true, FinalPhase = true }

--[[
	(Chat 31) The deploy path of the wave H rotation: takes `combatant` into the running match now, also
	when the roster policy keeps it from joining on its own. `teamId` (team modes: 1..TeamCount) places it
	on that team, else the balancer picks. It spawns at once in Intro / Playing / FinalPhase (in Loading
	with everyone at Intro). A combatant that was in this match before (QUIT MATCH, then back) keeps its
	stats. Returns (true, nil) or (false, reason): NoMatch, NotJoinable (Ended / Results / roster not
	built), AlreadyIn, Full, NotAdmitted (not a player of this custom match), BadTeam, BadCombatant.
]]
function MatchMachine.AddParticipant(self: MatchMachine, combatant: Combatant, teamId: TeamId?): (boolean, string?)
	if type(combatant) ~= "table" or not isInteger(combatant.Id) then
		return false, "BadCombatant"
	end
	local match = self._match
	if match == nil then
		return false, "NoMatch"
	end
	if match.EndReason ~= nil or not match.RosterReady or not JOINABLE_PHASES[self._phase] then
		return false, "NotJoinable"
	end
	if self._busy > 0 then
		error("MatchService:AddParticipant: not from inside a phase transition; defer it with task.defer", 2)
	end
	if match.Roster[combatant.Id] ~= nil then
		return false, "AlreadyIn"
	end
	if teamId ~= nil then
		local valid = if match.Mode.TeamType == "Teams"
			then isInteger(teamId) and teamId >= 1 and teamId <= match.Mode.TeamCount
			else teamId == 0
		if not valid then
			return false, "BadTeam"
		end
	end
	if not admits(match, combatant) then
		return false, "NotAdmitted"
	end
	if self:_rosterCount(match) >= self:_rosterCapacity(match) then
		return false, "Full"
	end
	local team = if match.Mode.TeamType == "Teams" then teamId else nil
	self._busy += 1
	local ok, problem = xpcall(function()
		self:_admit(match, combatant, team)
	end, debug.traceback)
	self._busy -= 1
	if not ok then
		self._log:Error("AddParticipant(%d) failed: %s", combatant.Id, tostring(problem))
		return false, "Failed"
	end
	self._log:Info("match %s: combatant %d joined (team %d)", match.Id, combatant.Id, combatant.TeamId)
	return true, nil
end

--[[
	(PartyUI r2 2026-11-08, D10, reference/party_ui/build/r2/CONTRACT.md) A party dropping into the running match lands on
	ONE team. Match settings are deep-frozen by ModeRegistry, so `userIds` -> `teamId` goes into a fresh frozen copy of
	TeamAssignments (inside a fresh frozen Settings): HandleCombatantAdded / AddParticipant place those players there,
	BotService frees a seat on that team and _enforceTeamSize moves them last. A listed player already in the match
	(CharacterService registers a player the moment they connect, before the match server has asked the registry who
	they are, so a party's first arrivals often joined on the balancer's team) moves to `teamId` now and, in Intro or
	the live phases, spawns again there (a spawn in flight is coalesced into one after it); a bot leaves that team if it
	is over TeamSize. Returns (true, nil) or (false, reason): NoMatch, NotJoinable (the match is over), NotTeams
	(free-for-all), BadTeam, BadUsers. Not from inside a phase transition.
]]
function MatchMachine.AssignLateTeam(self: MatchMachine, userIds: { number }, teamId: TeamId): (boolean, string?)
	local match = self._match
	if match == nil then
		return false, "NoMatch"
	end
	if match.EndReason ~= nil then
		return false, "NotJoinable"
	end
	if self._busy > 0 then
		error("MatchService:AssignLateTeam: not from inside a phase transition; defer it with task.defer", 2)
	end
	if match.Mode.TeamType ~= "Teams" then
		return false, "NotTeams"
	end
	if not isInteger(teamId) or teamId < 1 or teamId > match.Mode.TeamCount then
		return false, "BadTeam"
	end
	if type(userIds) ~= "table" or #userIds == 0 then
		return false, "BadUsers"
	end
	local listed: { [number]: boolean } = {}
	local assignments: { [number]: number } = {}
	for userId, team in match.Settings.TeamAssignments or {} do
		assignments[userId] = team
	end
	for _, userId in userIds do
		if not isInteger(userId) then
			return false, "BadUsers"
		end
		listed[userId] = true
		assignments[userId] = teamId
	end
	local settings = table.clone(match.Settings) :: any
	settings.TeamAssignments = table.freeze(assignments)
	match.Settings = table.freeze(settings)
	self._busy += 1
	local ok, problem = xpcall(function()
		local moved = false
		for _, member in self:_rosterList(match) do
			local player: any = member.Player
			local userId = if player ~= nil then player.UserId else nil
			if type(userId) == "number" and listed[userId] and member.TeamId ~= teamId then
				self._env.SetTeam(member.Id, teamId)
				moved = true
				if self._phase == "Intro" or MatchPhases.IsLive(self._phase) then
					self._env.SpawnNow(member.Id)
				end
			end
		end
		if moved then
			self:_enforceTeamSize(match)
			match.ScoresDirty = true
		end
	end, debug.traceback)
	self._busy -= 1
	if not ok then
		self._log:Error("AssignLateTeam failed: %s", tostring(problem))
		return false, "Failed"
	end
	return true, nil
end

-- A combatant is leaving: the mode hears about it first (its stats are still readable).
function MatchMachine.HandleCombatantRemoving(self: MatchMachine, combatant: Combatant)
	local match = self._match
	if match == nil or type(combatant) ~= "table" or match.Roster[combatant.Id] == nil then
		return
	end
	local stillRunning = match.EndReason == nil
	if stillRunning then
		self:_callMode(match, "OnPlayerLeft", combatant)
	end
	-- (Chat 31) its results row (Left = true) needs what it looked like: the record goes away with it
	match.Leavers[combatant.Id] = {
		TeamId = combatant.TeamId,
		Name = displayNameOf(combatant),
		AvatarUserId = avatarOf(combatant),
	}
	self:_presenceLeave(match, combatant.Id) -- (Chat 49) its time in the round stops here
	match.Roster[combatant.Id] = nil
	match.Departed[combatant.Id] = combatant
	match.Loadouts[combatant.Id] = nil -- gone: nothing to hand back
	match.ScoresDirty = true
	if stillRunning then
		self:_participantLeft(match, combatant, "Disconnected")
	end
end

--[[
	(Chat 27B) Tells MatchService (ParticipantLeft) that a player left the running match before it
	ended. Bots are not reported. A failing listener is logged, never breaks the match.
]]
function MatchMachine._participantLeft(self: MatchMachine, match: ActiveMatch, combatant: Combatant, reason: "Quit" | "Disconnected")
	local listener = self._onParticipantLeft
	if listener == nil or combatant.Kind ~= "Player" then
		return
	end
	local player: any = combatant.Player
	local userId = if player ~= nil then player.UserId else nil
	local info: LeaveInfo = {
		MatchId = match.Id,
		ModeId = match.Mode.Id,
		MapId = match.MapId,
		CombatantId = combatant.Id,
		UserId = if type(userId) == "number" then userId else nil,
		Reason = reason,
		Ranked = match.Settings.Ranked == true,
		NoRewards = match.Settings.NoRewards == true,
		Phase = self._phase,
		Elapsed = self:_elapsed(match),
		Remaining = self:_remaining(match),
	}
	local ok, problem = protect(listener, info)
	if not ok then
		self._log:Error("ParticipantLeft handler failed: %s", tostring(problem))
	end
end

--[[
	(Chat 27B) QUIT MATCH: `combatantId` leaves the running match `matchId` and stays in the server.
	Counts as leaving, exactly like a disconnect for the mode (OnPlayerLeft; no results entry, so no
	rewards) and for ParticipantLeft (Reason "Quit"). The combatant gets its own loadout back and is
	benched (env.Bench: no character, no respawn) until the match resets, when every combatant
	respawns in the lobby. Returns (true, nil) or (false, reason) — reasons in LeaveRules.
	(2026-10-11) With the policy's QuitCombatLock, a combatant hit within that many seconds is refused ("InCombat").
]]
function MatchMachine.LeaveMatch(self: MatchMachine, combatantId: CombatantId?, matchId: string?): (boolean, string?)
	local match = self._match
	local phase = self._phase
	local reasonOk, reason = LeaveRules.check(
		phase,
		if match ~= nil and match.EndReason == nil then match.Id else nil,
		matchId,
		combatantId,
		match ~= nil and combatantId ~= nil and match.Roster[combatantId] ~= nil,
		self._policy.AllowQuit, -- (Chat 44) false while the rotation runs the server's rounds
		self:_inCombat(combatantId) -- (2026-10-11) the Lobby button: not mid-fight
	)
	if not reasonOk then
		if reason == "NoMatch" and match ~= nil and match.EndReason ~= nil then
			return false, "MatchOver" -- ended but the phase has not moved on yet
		end
		return false, reason
	end
	local active = match :: ActiveMatch
	local id = combatantId :: CombatantId
	local combatant = active.Roster[id] :: Combatant
	self._busy += 1
	-- (audit 2026-11-13, Lows: server_match#33) protected, so an error cannot leave _busy raised (every later entry point
	-- would refuse or defer for good); the error still reaches the caller, as before
	local quit, failure = xpcall(function()
		self:_callMode(active, "OnPlayerLeft", combatant)
		self:_presenceLeave(active, id) -- (Chat 49) a deploy back into this match adds a new stint
		active.Roster[id] = nil
		active.Departed[id] = combatant
		active.Benched[id] = true
		active.ScoresDirty = true
		self:_restoreLoadout(active, id)
		active.Loadouts[id] = nil
		local bench = self._env.Bench
		if bench ~= nil then
			local ok, problem = protect(bench, id)
			if not ok then
				self._log:Error("Bench(%d) failed: %s", id, tostring(problem))
			end
		end
	end, debug.traceback)
	self._busy -= 1
	if not quit then
		error("MatchService:LeaveMatch: " .. tostring(failure), 2)
	end
	self._log:Info("match %s: combatant %d quit (%s)", active.Id, id, phase)
	self:_participantLeft(active, combatant, "Quit")
	return true, nil
end

-- (2026-10-11) Whether the policy's QuitCombatLock holds `combatantId` in the match: it lost health less than that
-- many seconds ago (env.SecondsSinceDamage). No lock, no hook or a failing hook: not in combat.
function MatchMachine._inCombat(self: MatchMachine, combatantId: CombatantId?): boolean
	local lock = self._policy.QuitCombatLock
	local since = self._env.SecondsSinceDamage
	if combatantId == nil or lock == nil or lock <= 0 or since == nil then
		return false
	end
	local ok, seconds = pcall(since, combatantId)
	return ok and isFiniteNumber(seconds) and (seconds :: number) < lock
end

-- (Chat 27B) True while `combatantId` sits out the running match after QUIT MATCH.
function MatchMachine.IsBenched(self: MatchMachine, combatantId: CombatantId): boolean
	local match = self._match
	return match ~= nil and match.Benched[combatantId] == true
end

-- (weapon showroom, 2026-10-08, S18) The arsenal item a splat counts for: the weapon of a weapon hit, the sub of a
-- bomb; nil for specials, enemy ink and the environment.
local function killWeaponOf(event: EliminationEvent): string?
	local id: any = nil
	if event.SourceKind == "Weapon" then
		id = event.WeaponId
	elseif event.SourceKind == "Bomb" then
		id = event.SubWeaponId
	elseif event.SourceKind == "Special" then
		id = event.SpecialId -- (2026-10-13, weapons screen build, helper S; D11) special kills count too
	end
	if type(id) == "string" and #id > 0 and #id <= 64 then
		return id
	end
	return nil
end

--[[
	(audit 2026-11-13, round 4: client_ui_hud#13) SplatPayout: what a splat adds to the match-end payout, told to each
	earner's own client right after HandleElimination counts it (the killer's HUD guessed it before, with its own
	streak count; CombatantEliminated, which DamageService builds before this count, stays as it is). The killer gets
	KillRewards.forSplat(the head hit, its streak after this splat, the mode) with KillerStreak and FirstSplat (the
	match's first credited splat); then each assister counted for the splat gets KillRewards.forAssist(the mode).
	Those are the payout's rates, mode overrides and streak rule: ProgressionService/Rewards pays the results rows'
	Kills, Headshots, Dominations and Assists (counted here) at Rewards.resolveRates(ModeId). Nothing is sent in a
	round the payout skips (NoRewards, a source RewardPolicy does not reward, a failed match), to bots, to a player
	the grant skips (env.RewardsWithheld: admin powers this round) or when it pays nothing (Total 0). ServerTime is
	the elimination's own (CombatantEliminated carries the same), so a client can pair the two.
]]
function MatchMachine._sendSplatPayouts(
	self: MatchMachine,
	match: ActiveMatch,
	event: EliminationEvent,
	killerStreak: number?,
	firstSplat: boolean,
	assisters: { CombatantId }
)
	if
		match.Settings.NoRewards == true
		or RewardPolicy.isUnrewardedSource(match.Source)
		or (match.Failed == true and RewardPolicy.PayFailedMatches ~= true)
	then
		return
	end
	local env = self._env
	local modeId = match.Mode.Id
	local function send(
		id: CombatantId,
		role: "Killer" | "Assist",
		lines: { KillRewards.Line },
		total: number,
		streak: number?,
		first: boolean?
	)
		local combatant = match.Roster[id]
		local player: any = if combatant ~= nil and combatant.Kind == "Player" then combatant.Player else nil
		if player == nil or total <= 0 then
			return
		end
		local withheld = env.RewardsWithheld
		if withheld ~= nil then
			local checked, skipped = pcall(withheld, id)
			if checked and skipped == true then
				return -- the grant skips this player (read as lifetimeOf reads it)
			end
		end
		env.FireTo(player, "SplatPayout", {
			VictimId = event.VictimId,
			ServerTime = event.ServerTime,
			Role = role,
			Lines = lines,
			Total = total,
			KillerStreak = streak,
			FirstSplat = first,
			MatchId = match.Id,
		})
	end
	local killerId = event.KillerId
	if killerStreak ~= nil and killerId ~= nil then
		local reward = KillRewards.forSplat(event.Headshot == true, killerStreak, modeId)
		send(killerId, "Killer", reward.Lines, reward.Total, killerStreak, firstSplat)
	end
	for _, id in assisters do
		local reward = KillRewards.forAssist(modeId)
		send(id, "Assist", reward.Lines, reward.Total, nil, nil)
	end
end

-- DamageService.Eliminated: stats (K/D/A), then the mode's OnPlayerKilled. Ignored after the end.
-- (audit 2026-11-13, round 4: client_ui_hud#13) In between: SplatPayout to the earners (_sendSplatPayouts).
function MatchMachine.HandleElimination(self: MatchMachine, event: EliminationEvent)
	local match = self._match
	if match == nil or match.ScoresFrozen or not MatchPhases.IsLive(self._phase) then
		return
	end
	if type(event) ~= "table" or not isInteger(event.VictimId) then
		return
	end
	local victimId = event.VictimId
	local killerId = event.KillerId
	local involved = match.Roster[victimId] ~= nil
	-- (audit 2026-11-12, server_match#12) a splat counts for the killer (stats, weapon kills, streak, assists, the mode)
	-- only when the victim is on the roster: never for someone outside the match (a stray bot)
	local victimListed = involved
	if match.Roster[victimId] ~= nil then
		self:_addStat(match, victimId, "Deaths", 1)
	end
	if victimListed and isInteger(killerId) and killerId ~= victimId and match.Roster[killerId :: number] ~= nil then
		involved = true
		self:_addStat(match, killerId :: number, "Kills", 1)
		-- (weapon showroom, 2026-10-08, S18) and for the weapon that splatted (the profile's all-time WeaponKills)
		local weapon = killWeaponOf(event)
		if weapon ~= nil then
			local counts: { [string]: number } = match.WeaponKills[killerId :: number] or {}
			counts[weapon] = (counts[weapon] or 0) + 1
			match.WeaponKills[killerId :: number] = counts
		end
	end
	-- (2026-10-07, Gameplay Polishing) the kill bonuses the payout adds (Shared/Modes/KillRewards): any splat ends
	-- the victim's streak; the killer's streak grows, a head-hit finish counts, and reaching the Dominating streak
	-- counts once
	local victimBonus = match.KillBonus[victimId]
	if victimBonus ~= nil then
		victimBonus.Streak = 0
	end
	self:_writeStreak(match, victimId, 0) -- (2026-10-21, FinalGameplayHUD D11) every client sees the streak end
	-- (audit 2026-11-13, round 4: client_ui_hud#13) for SplatPayout: the credited killer's streak after this splat
	-- (nil: nobody is credited) and whether this is the match's first credited splat
	local killerStreak: number? = nil
	local firstSplat = false
	if victimListed and isInteger(killerId) and killerId ~= victimId and match.Roster[killerId :: number] ~= nil then
		local bonus = match.KillBonus[killerId :: number]
		if bonus == nil then
			-- (audit 2026-11-13, round 4: client_ui_hud#13) entries are made only here, one per credited killer,
			-- and kept all match: none yet means this is the match's first credited splat
			firstSplat = next(match.KillBonus) == nil
			bonus = { Headshots = 0, Dominations = 0, Streak = 0, Best = 0 }
			match.KillBonus[killerId :: number] = bonus
		end
		local entry = bonus :: KillBonus
		entry.Streak += 1
		entry.Best = math.max(entry.Best, entry.Streak) -- (match end 2026-10-09) the longest streak (Showcase)
		self:_writeStreak(match, killerId :: number, entry.Streak) -- (2026-10-21, FinalGameplayHUD D11)
		if event.Headshot == true then
			entry.Headshots += 1
		end
		if KillRewards.isDominating(entry.Streak) then
			entry.Dominations += 1
		end
		killerStreak = entry.Streak -- (audit 2026-11-13, round 4: client_ui_hud#13)
	end
	local assists: { CombatantId } = {}
	local paidAssists: { CombatantId } = {} -- (audit 2026-11-13, round 4: client_ui_hud#13) the counted ones
	if type(event.AssistIds) == "table" then
		local seen: { [number]: boolean } = {}
		for _, assistId in event.AssistIds do
			if isInteger(assistId) and assistId ~= killerId and assistId ~= victimId and not seen[assistId] then
				seen[assistId] = true
				table.insert(assists, assistId)
				if victimListed and match.Roster[assistId] ~= nil then
					self:_addStat(match, assistId, "Assists", 1)
					table.insert(paidAssists, assistId) -- (audit 2026-11-13, round 4: client_ui_hud#13)
				end
			end
		end
	end
	-- (audit 2026-11-13, round 4: client_ui_hud#13) what this splat pays, to each earner's own client (SplatPayout);
	-- protected, so the mode still hears of the splat
	local sent, problem = protect(self._sendSplatPayouts, self, match, event, killerStreak, firstSplat, paidAssists)
	if not sent then
		self._log:Error("match %s: SplatPayout failed: %s", match.Id, tostring(problem))
	end
	if not involved then
		return
	end
	-- The mode gets its own copy: other listeners share the original event.
	local copy = table.clone(event)
	copy.AssistIds = assists
	self:_callMode(match, "OnPlayerKilled", copy)
end

function MatchMachine.HandleRespawned(self: MatchMachine, combatant: Combatant)
	local match = self._match
	if match ~= nil and type(combatant) == "table" and match.Benched[combatant.Id] then
		-- (Chat 27B) A respawn scheduled before the quit (it was dead then): out again at once.
		local bench = self._env.Bench
		if bench ~= nil then
			local ok, problem = protect(bench, combatant.Id)
			if not ok then
				self._log:Error("Bench(%d) failed: %s", combatant.Id, tostring(problem))
			end
		end
		return
	end
	if match == nil or match.ScoresFrozen or not MatchPhases.IsLive(self._phase) then
		return
	end
	if type(combatant) ~= "table" or match.Roster[combatant.Id] == nil then
		return
	end
	self:_callMode(match, "OnPlayerRespawned", combatant)
end

function MatchMachine.HandleObjectiveEvent(self: MatchMachine, event: ObjectiveEvent)
	local match = self._match
	if match == nil or match.ScoresFrozen or not MatchPhases.IsLive(self._phase) then
		return
	end
	if type(event) ~= "table" or type(event.ObjectiveId) ~= "string" or type(event.Kind) ~= "string" then
		return
	end
	self:_callMode(match, "OnObjectiveEvent", table.clone(event))
end

------------------------------------------------------------------------------------------------
-- Weapons
------------------------------------------------------------------------------------------------

local function sameLoadout(a: Loadout?, b: Loadout?): boolean
	if a == nil or b == nil then
		return a == b
	end
	return a.WeaponId == b.WeaponId and a.SubWeaponId == b.SubWeaponId and a.SpecialId == b.SpecialId
end

-- (Chat 09B) Remembers what a participant holds as it joins (before the mode's weapon rules).
function MatchMachine._snapshotLoadout(self: MatchMachine, match: ActiveMatch, combatantId: CombatantId)
	local loadout = self._env.GetLoadout(combatantId)
	if loadout ~= nil then
		match.Loadouts[combatantId] = table.clone(loadout)
	end
end

--[[
	(Chat 09B) Everyone still on the roster leaves the match with its own loadout (Resetting):
	a player gets its saved loadout (InventoryService: also a loadout changed during the match),
	else the snapshot taken when it joined; a bot gets its snapshot. Only differing loadouts are
	equipped; when the saved one cannot be equipped the snapshot is. Modes that change weapons
	(Gun Game, Fixed weapons, WeaponRestrictions) leave the restore to MatchService.
]]
function MatchMachine._restoreLoadouts(self: MatchMachine, match: ActiveMatch)
	for _, member in self:_rosterList(match) do
		self:_restoreLoadout(match, member.Id)
	end
	table.clear(match.Loadouts)
end

-- One participant's restore (see _restoreLoadouts); also used when it quits (Chat 27B).
function MatchMachine._restoreLoadout(self: MatchMachine, match: ActiveMatch, id: CombatantId)
	local env = self._env
	local saved = match.Loadouts[id]
	local target = env.GetPreferredLoadout(id) or saved
	local current = env.GetLoadout(id)
	if target ~= nil and not sameLoadout(current, target) then
		local equipped = env.Equip(id, target)
		if not equipped and saved ~= nil and not sameLoadout(target, saved) and not sameLoadout(current, saved) then
			env.Equip(id, saved)
		end
	end
end

function MatchMachine._applyWeaponRules(self: MatchMachine, match: ActiveMatch, combatantId: CombatantId)
	local rules = match.Mode.WeaponRules
	if rules.Mode == "Progression" then
		return -- the mode drives weapons through ctx:SetCombatantWeapon
	end
	local env = self._env
	local current = env.GetLoadout(combatantId)
	local wanted: WeaponId? = nil
	if rules.Mode == "Fixed" then
		wanted = rules.FixedWeaponId
	else
		local allowed = match.Settings.WeaponRestrictions
		if allowed ~= nil and current ~= nil and table.find(allowed, current.WeaponId) == nil then
			wanted = allowed[1]
		end
	end
	if wanted == nil or (current ~= nil and current.WeaponId == wanted) then
		return
	end
	env.Equip(combatantId, {
		WeaponId = wanted,
		SubWeaponId = if current then current.SubWeaponId else "",
		SpecialId = if current then current.SpecialId else "",
	})
end

------------------------------------------------------------------------------------------------
-- Stats and scores
------------------------------------------------------------------------------------------------

function MatchMachine._statsFor(self: MatchMachine, match: ActiveMatch, combatantId: CombatantId): Stats
	local stats = match.Stats[combatantId]
	if stats == nil then
		stats = newStats()
		match.Stats[combatantId] = stats
	end
	return stats
end

function MatchMachine._writeStat(self: MatchMachine, match: ActiveMatch, combatantId: CombatantId, stat: StatName, value: number)
	local combatant = match.Roster[combatantId] or match.Departed[combatantId]
	local record = if combatant then combatant.Record else nil
	if typeof(record) == "Instance" then
		(record :: Instance):SetAttribute(STAT_ATTRIBUTES[stat], value)
	end
end

-- (2026-10-21, FinalGameplayHUD D11) the live splat streak on the combatant's record, so every client can announce
-- anyone's streak (players who join mid-round included); the KillBonus entry stays the source
function MatchMachine._writeStreak(self: MatchMachine, match: ActiveMatch, combatantId: CombatantId, value: number)
	local combatant = match.Roster[combatantId] or match.Departed[combatantId]
	local record = if combatant then combatant.Record else nil
	if typeof(record) == "Instance" then
		(record :: Instance):SetAttribute(STREAK_ATTRIBUTE, value)
	end
end

function MatchMachine._resetStats(self: MatchMachine, match: ActiveMatch, combatant: Combatant)
	match.Stats[combatant.Id] = newStats()
	for _, stat in STAT_NAMES do
		self:_writeStat(match, combatant.Id, stat :: StatName, 0)
	end
	self:_writeStreak(match, combatant.Id, 0) -- (2026-10-21, FinalGameplayHUD D11)
end

function MatchMachine._addStat(self: MatchMachine, match: ActiveMatch, combatantId: CombatantId, stat: StatName, delta: number)
	local stats = self:_statsFor(match, combatantId)
	local value = (stats :: any)[stat] + delta
	;(stats :: any)[stat] = value
	self:_writeStat(match, combatantId, stat, value)
end

function MatchMachine._pollStats(self: MatchMachine, match: ActiveMatch, now: number, force: boolean)
	if not force and now - match.LastStatsPoll < self._config.StatsPollInterval then
		return
	end
	match.LastStatsPoll = now
	for id in match.Roster do
		self:_refreshTurfPoints(match, id)
	end
end

function MatchMachine._refreshTurfPoints(self: MatchMachine, match: ActiveMatch, combatantId: CombatantId)
	local points = self._env.GetTurfPoints(combatantId)
	if not isFiniteNumber(points) then
		return
	end
	local stats = self:_statsFor(match, combatantId)
	if stats.TurfPoints ~= points then
		stats.TurfPoints = points
		self:_writeStat(match, combatantId, "TurfPoints", points)
	end
end

function MatchMachine._readStat(self: MatchMachine, match: ActiveMatch, combatantId: CombatantId, stat: StatName): number
	if stat == "TurfPoints" and not match.ScoresFrozen and MatchPhases.IsLive(self._phase) and match.Roster[combatantId] then
		self:_refreshTurfPoints(match, combatantId)
	end
	local stats = match.Stats[combatantId]
	return if stats then (stats :: any)[stat] :: number else 0
end

function MatchMachine._checkScore(self: MatchMachine, value: any, method: string)
	if not isFiniteNumber(value) or math.abs(value) > self._config.MaxScoreMagnitude then
		error(
			string.format(
				"MatchContext:%s: score must be a finite number within +/-%g (got %s)",
				method,
				self._config.MaxScoreMagnitude,
				tostring(value)
			),
			3 -- the mode code that called the context method
		)
	end
end

-- Score writes are ignored once time is up (except while the mode builds its results).
function MatchMachine._scoresWritable(self: MatchMachine, match: ActiveMatch, method: string): boolean
	if self._match ~= match then
		self:_warnOnce("stale:" .. method, "MatchContext:%s called on a match that is over; ignored", method)
		return false
	end
	if match.ScoresFrozen and not match.Finalizing then
		self._log:Debug("MatchContext:%s after the end of match %s ignored", method, match.Id)
		return false
	end
	return true
end

function MatchMachine._flushScores(self: MatchMachine, match: ActiveMatch, now: number, force: boolean)
	if not force and (not match.ScoresDirty or now - match.LastScoreBroadcast < self._config.ScoreBroadcastInterval) then
		return
	end
	local hidden = match.Mode.HideScoreDuringMatch and self._phase ~= "Results"
	match.ScoresDirty = false
	if hidden and not force then
		return -- nothing new to reveal; the hidden marker was sent when the match loaded
	end
	match.LastScoreBroadcast = now
	self._env.FireAll("MatchScoreUpdated", self:_scorePayload(match, hidden))
end

function MatchMachine._scorePayload(self: MatchMachine, match: ActiveMatch, hidden: boolean): any
	local teams = {}
	local combatants = {}
	if not hidden then
		local teamIds: { number } = {}
		local seen: { [number]: boolean } = {}
		if match.Mode.TeamType == "Teams" then
			for teamId = 1, match.Mode.TeamCount do
				seen[teamId] = true
				table.insert(teamIds, teamId)
			end
		end
		for teamId in match.TeamScores do
			if not seen[teamId] then
				seen[teamId] = true
				table.insert(teamIds, teamId)
			end
		end
		table.sort(teamIds)
		for _, teamId in teamIds do
			table.insert(teams, { Id = teamId, Score = match.TeamScores[teamId] or 0 })
		end
		for _, combatant in self:_rosterList(match) do
			table.insert(combatants, { Id = combatant.Id, Score = match.CombatantScores[combatant.Id] or 0 })
		end
	end
	return { MatchId = match.Id, Hidden = hidden, Teams = teams, Combatants = combatants }
end

------------------------------------------------------------------------------------------------
-- Time
------------------------------------------------------------------------------------------------

function MatchMachine._elapsed(self: MatchMachine, match: ActiveMatch): number
	if match.FrozenElapsed ~= nil then
		return match.FrozenElapsed
	end
	local started = match.PlayStartedAt
	if started == nil then
		return 0
	end
	local pause = self._pause
	if pause ~= nil and pause.MatchId == match.Id then
		return math.max(0, pause.At - started) -- (admin dashboard 2026-10-14) the play clock stops with the round clock
	end
	return math.max(0, self._env.Now() - started)
end

function MatchMachine._remaining(self: MatchMachine, match: ActiveMatch): number
	if match.FrozenRemaining ~= nil then
		return match.FrozenRemaining
	end
	if match.Overtime then
		return 0
	end
	local pause = self._pause
	if pause ~= nil and pause.MatchId == match.Id then
		return pause.Left -- (admin dashboard 2026-10-14) paused: the time left when the clock stopped
	end
	local endsAt = match.RegulationEndsAt
	if endsAt == nil then
		return match.Duration
	end
	return math.max(0, endsAt - self._env.Now())
end

------------------------------------------------------------------------------------------------
-- Callouts and replication
------------------------------------------------------------------------------------------------

function MatchMachine._callout(self: MatchMachine, id: string, value: number?, extra: { [string]: any }?)
	local template = self._config.Callouts.Text[id]
	local text: string? = nil
	if template ~= nil then
		text = if value ~= nil then string.format(template, value) else template
	end
	local data: { [string]: any } = { Id = id, Value = value }
	if extra ~= nil then
		for key, item in extra do
			data[key] = item
		end
	end
	self._env.FireAll("Notify", { Kind = "Callout", Text = text, Data = data })
end

function MatchMachine._introCallouts(self: MatchMachine, match: ActiveMatch, now: number)
	local readyAt = match.ReadyCalloutAt
	if not match.Callouts.Ready and readyAt ~= nil and now >= readyAt then
		match.Callouts.Ready = true
		self:_callout("Ready", nil)
	end
end

function MatchMachine._timeCallouts(self: MatchMachine, match: ActiveMatch, remaining: number)
	local callouts = self._config.Callouts
	if not match.Callouts.OneMinuteLeft and remaining <= callouts.OneMinuteAt then
		match.Callouts.OneMinuteLeft = true
		self:_callout("OneMinuteLeft", nil)
	end
	if remaining > 0 and remaining <= callouts.FinalCountdownFrom then
		local count = math.ceil(remaining)
		if count ~= match.LastCountdown then
			match.LastCountdown = count
			self:_callout("Countdown", count)
		end
	end
end

function MatchMachine._statePayload(self: MatchMachine): any
	local match = self._match
	if match == nil then
		return {
			MatchId = "",
			Phase = self._phase,
			ModeId = "",
			MapId = self._env.GetActiveMapId() or "",
			PhaseEndsAt = self._phaseEndsAt,
			MatchEndsAt = nil,
			Overtime = false,
			Data = nil,
		}
	end
	return {
		MatchId = match.Id,
		Phase = self._phase,
		ModeId = match.Mode.Id,
		MapId = match.MapId,
		PhaseEndsAt = self._phaseEndsAt,
		MatchEndsAt = match.RegulationEndsAt,
		Overtime = match.Overtime,
		Data = {
			TeamType = match.Mode.TeamType,
			TeamCount = match.Mode.TeamCount,
			Duration = match.Duration,
			FinalPhaseDuration = match.FinalPhaseDuration,
			TimeOfDay = match.Settings.TimeOfDay,
			HideScore = match.Mode.HideScoreDuringMatch,
			EndReason = match.EndReason,
			DurationPlayed = match.FrozenElapsed,
			Winner = match.Winner,
			-- (Chat 28, HUD) the resolved rules: custom limits / switches instead of the mode defaults
			ScoreLimit = match.Settings.ScoreLimit, -- nil = no limit
			SpecialsEnabled = specialsSwitch(match),
			NoRewards = match.Settings.NoRewards == true,
			TeamSize = self:_teamCap(match), -- players per team (team modes with a TeamSize), else nil
			-- (2026-10-21, FinalGameplayHUD D22) when the sudden death began, so the HUD clock counts up through it
			OvertimeStartedAt = if match.Overtime then match.OvertimeStartedAt else nil,
		},
	}
end

function MatchMachine._replicateState(self: MatchMachine)
	local env = self._env
	local payload = self:_statePayload()
	local match = self._match
	env.SetAttribute(MATCH_ATTRIBUTES.MatchPhase, self._phase)
	env.SetAttribute(MATCH_ATTRIBUTES.MatchId, if match then match.Id else nil)
	env.SetAttribute(MATCH_ATTRIBUTES.ModeId, if match then match.Mode.Id else nil)
	env.SetAttribute(MATCH_ATTRIBUTES.MapId, if payload.MapId ~= "" then payload.MapId else nil)
	env.SetAttribute(MATCH_ATTRIBUTES.PhaseEndsAt, self._phaseEndsAt)
	env.SetAttribute(MATCH_ATTRIBUTES.MatchEndsAt, if match then match.RegulationEndsAt else nil)
	env.FireAll("MatchStateChanged", payload)
end

-- Sends the current state (and scores/results) to one player: late joiners.
function MatchMachine.SendSnapshot(self: MatchMachine, player: Player)
	if not self._booted or self._destroyed then
		return
	end
	local env = self._env
	env.FireTo(player, "MatchStateChanged", self:_statePayload())
	local match = self._match
	if match ~= nil then
		local hidden = match.Mode.HideScoreDuringMatch and self._phase ~= "Results"
		env.FireTo(player, "MatchScoreUpdated", self:_scorePayload(match, hidden))
		if self._phase == "Results" and match.Results ~= nil then
			env.FireTo(player, "MatchResults", match.Results)
		end
	end
end

------------------------------------------------------------------------------------------------
-- Mode callbacks and failures
------------------------------------------------------------------------------------------------

-- Runs a mode callback protected (no yields). Returns (true, result) or (false, nil) on failure.
function MatchMachine._callMode(self: MatchMachine, match: ActiveMatch, name: string, ...: any): (boolean, any)
	local context = match.Context
	if match.Failed or context == nil then
		return false, nil
	end
	local ok, result = runNoYield((match.Mode :: any)[name], context, ...)
	if not ok then
		self:_failMode(match, name .. ": " .. tostring(result))
		return false, nil
	end
	return true, result
end

function MatchMachine._failMode(self: MatchMachine, match: ActiveMatch, message: string)
	if match.Failed then
		return
	end
	self._log:Error("mode %q failed in match %s: %s -- ending the match (Reason \"Error\")", match.Mode.Id, match.Id, message)
	self:_fail(match, message)
end

function MatchMachine._fail(self: MatchMachine, match: ActiveMatch, message: string)
	match.Failed = true
	match.FailureMessage = message
	if match.EndReason == nil then
		match.PendingEnd = "Error"
	end
end

function MatchMachine._warnOnce(self: MatchMachine, key: string, format: string, ...: any)
	if self._warned[key] then
		return
	end
	self._warned[key] = true
	self._log:Warn(format, ...)
end

function MatchMachine._paletteFor(self: MatchMachine, match: ActiveMatch): string?
	if not self._config.RotateTeamPalettes or match.Mode.TeamType ~= "Teams" then
		return nil
	end
	local palettes = TeamConfig.Palettes
	return palettes[(match.Index - 1) % #palettes + 1].Id
end

------------------------------------------------------------------------------------------------
-- MatchContext (Types/Match.MatchContext): the only surface a mode may touch.
------------------------------------------------------------------------------------------------

local function checkContextInteger(value: any, method: string, label: string)
	if not isInteger(value) then
		error(string.format("MatchContext:%s: %s must be an integer (got %s)", method, label, tostring(value)), 3)
	end
end

local function checkTeamId(value: any, method: string)
	if not isInteger(value) or value < 0 or value > TeamConfig.MaxPaintOwnerId then
		error(string.format("MatchContext:%s: teamId must be an integer 0..%d (got %s)", method, TeamConfig.MaxPaintOwnerId, tostring(value)), 3)
	end
end

function MatchMachine._buildContext(self: MatchMachine, match: ActiveMatch): MatchContext
	local machine = self

	local function checkParticipant(id: any, method: string)
		checkContextInteger(id, method, "combatant id")
		if match.Roster[id] == nil and match.Departed[id] == nil then
			error(string.format("MatchContext:%s: combatant %d is not part of this match", method, id), 3)
		end
	end

	local context: MatchContext = {
		MatchId = match.Id,
		ModeId = match.Mode.Id,
		MapId = match.MapId,
		Settings = match.Settings,
		State = nil,

		GetPhase = function(_self: MatchContext): MatchPhase
			return machine._phase
		end,
		GetElapsed = function(_self: MatchContext): number
			return machine:_elapsed(match)
		end,
		GetTimeRemaining = function(_self: MatchContext): number
			return machine:_remaining(match)
		end,
		IsOvertime = function(_self: MatchContext): boolean
			return match.Overtime
		end,

		GetCombatants = function(_self: MatchContext): { Combatant }
			return machine:_rosterList(match)
		end,
		GetCombatant = function(_self: MatchContext, id: CombatantId): Combatant?
			checkContextInteger(id, "GetCombatant", "id")
			return match.Roster[id]
		end,
		GetTeamCombatants = function(_self: MatchContext, teamId: TeamId): { Combatant }
			checkTeamId(teamId, "GetTeamCombatants")
			local members: { Combatant } = {}
			for _, combatant in machine:_rosterList(match) do
				if combatant.TeamId == teamId then
					table.insert(members, combatant)
				end
			end
			return members
		end,
		-- (Chat 09B) Roster query: true only for current roster members of this (running) match.
		IsParticipant = function(_self: MatchContext, id: CombatantId): boolean
			checkContextInteger(id, "IsParticipant", "id")
			return machine._match == match and match.Roster[id] ~= nil
		end,

		GetTeamScore = function(_self: MatchContext, teamId: TeamId): number
			checkTeamId(teamId, "GetTeamScore")
			return match.TeamScores[teamId] or 0
		end,
		SetTeamScore = function(_self: MatchContext, teamId: TeamId, score: number)
			checkTeamId(teamId, "SetTeamScore")
			machine:_checkScore(score, "SetTeamScore")
			if machine:_scoresWritable(match, "SetTeamScore") then
				match.TeamScores[teamId] = score
				match.ScoresDirty = true
			end
		end,
		AddTeamScore = function(_self: MatchContext, teamId: TeamId, delta: number)
			checkTeamId(teamId, "AddTeamScore")
			local value = (match.TeamScores[teamId] or 0) + (if isFiniteNumber(delta) then delta else 0 / 0)
			machine:_checkScore(value, "AddTeamScore")
			if machine:_scoresWritable(match, "AddTeamScore") then
				match.TeamScores[teamId] = value
				match.ScoresDirty = true
			end
		end,
		GetCombatantScore = function(_self: MatchContext, id: CombatantId): number
			checkContextInteger(id, "GetCombatantScore", "id")
			return match.CombatantScores[id] or 0
		end,
		SetCombatantScore = function(_self: MatchContext, id: CombatantId, score: number)
			checkParticipant(id, "SetCombatantScore")
			machine:_checkScore(score, "SetCombatantScore")
			if machine:_scoresWritable(match, "SetCombatantScore") then
				match.CombatantScores[id] = score
				match.ScoresDirty = true
			end
		end,
		AddCombatantScore = function(_self: MatchContext, id: CombatantId, delta: number)
			checkParticipant(id, "AddCombatantScore")
			local value = (match.CombatantScores[id] or 0) + (if isFiniteNumber(delta) then delta else 0 / 0)
			machine:_checkScore(value, "AddCombatantScore")
			if machine:_scoresWritable(match, "AddCombatantScore") then
				match.CombatantScores[id] = value
				match.ScoresDirty = true
			end
		end,
		GetStat = function(_self: MatchContext, id: CombatantId, stat: StatName): number
			checkContextInteger(id, "GetStat", "id")
			if STAT_ATTRIBUTES[stat] == nil then
				error("MatchContext:GetStat: stat must be Kills, Deaths, Assists or TurfPoints (got " .. tostring(stat) .. ")", 2)
			end
			return machine:_readStat(match, id, stat)
		end,

		GetTurfCoverage = function(_self: MatchContext): TurfCoverage
			local frozen = match.FrozenCoverage
			if frozen ~= nil then
				return copyCoverage(frozen)
			end
			return copyCoverage(machine._env.GetTurfCoverage())
		end,

		RequestEnd = function(_self: MatchContext, reason: string)
			if not isNonEmptyString(reason) then
				error("MatchContext:RequestEnd: reason must be a non-empty string", 2)
			end
			if machine._match == match and match.EndReason == nil then
				match.PendingEnd = match.PendingEnd or string.sub(reason, 1, machine._config.MaxReasonLength)
			end
		end,
		SetRespawnEnabled = function(_self: MatchContext, enabled: boolean)
			if type(enabled) ~= "boolean" then
				error("MatchContext:SetRespawnEnabled: enabled must be a boolean", 2)
			end
			if machine._match ~= match or match.EndReason ~= nil then
				return
			end
			match.RespawnEnabled = enabled
			if MatchPhases.IsLive(machine._phase) then
				machine._env.SetRespawnEnabled(enabled)
			end
		end,
		--[[
			(Chat 09B) Sends a roster member back to its spawn now (Duels between rounds): full health
			and a fresh weapon state (ResetCombatant), then RespawnService:SpawnNow, which works while
			respawns are disabled, re-spawns a living combatant at the mode's SpawnRules and adds the
			mode's spawn protection; Respawned -> OnPlayerRespawned follows. False (nothing done)
			outside Playing/FinalPhase, after the end, or for a combatant not on the roster.
		]]
		RespawnCombatant = function(_self: MatchContext, id: CombatantId): boolean
			checkContextInteger(id, "RespawnCombatant", "id")
			if machine._match ~= match or match.EndReason ~= nil or not MatchPhases.IsLive(machine._phase) then
				return false
			end
			if match.Roster[id] == nil then
				return false
			end
			machine._env.ResetCombatant(id)
			machine._env.SpawnNow(id)
			return true
		end,
		SetCombatantWeapon = function(_self: MatchContext, id: CombatantId, weaponId: WeaponId): boolean
			checkContextInteger(id, "SetCombatantWeapon", "id")
			if not isNonEmptyString(weaponId) then
				error("MatchContext:SetCombatantWeapon: weaponId must be a non-empty string", 2)
			end
			if machine._match ~= match or match.Roster[id] == nil then
				return false
			end
			local current = machine._env.GetLoadout(id)
			return machine._env.Equip(id, {
				WeaponId = weaponId,
				SubWeaponId = if current then current.SubWeaponId else "",
				SpecialId = if current then current.SpecialId else "",
			})
		end,
		Announce = function(_self: MatchContext, kind: string, data: { [string]: any }?)
			if not isNonEmptyString(kind) or #kind > 64 then
				error("MatchContext:Announce: kind must be a non-empty string of at most 64 characters", 2)
			end
			if data ~= nil and type(data) ~= "table" then
				error("MatchContext:Announce: data must be a table or nil", 2)
			end
			if machine._match ~= match then
				return
			end
			local text = if data ~= nil and type(data.Text) == "string" then data.Text else nil
			machine._env.FireAll("Notify", { Kind = kind, Text = text, Data = data })
		end,
	}
	return context
end

return MatchMachine
