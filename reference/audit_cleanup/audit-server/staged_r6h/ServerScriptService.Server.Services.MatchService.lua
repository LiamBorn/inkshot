--!strict
--[[
	MatchService — the generic match lifecycle (Waiting -> Lobby -> Loading -> Intro -> Playing ->
	FinalPhase -> Ended -> Results -> Resetting -> Lobby). It runs timers, participants, stats and
	replication; the active ModeDefinition owns scoring, end conditions, the winner and the results,
	through MatchContext (Documentation/MODE_API.md).

	* Matches start only through StartMatch (tests, dev commands, matchmaking, custom lobbies);
	  MatchConfig.AutoStartMatches (default false) enables the single-place auto loop.
	* The lobby map (MatchConfig.Map.LobbyMapId, TidewaterPlaza since 2026-10-18) is loaded at boot and after every
	  match; Studio test runs swap in the specs' arena with SetLobbyMapOverride (reference/remove_test_arena).
	* Replication: ReplicatedStorage attributes Keys.MatchAttributes, messages MatchStateChanged,
	  MatchScoreUpdated, MatchResults and Notify (callouts); combatant stat attributes
	  (Kills/Deaths/Assists/TurfPoints) on the combatant records.
	* The phase machine, MatchContext and callback orchestration live in MatchMachine; every outside
	  effect goes through Environment (the one adapter to other services, replication and the clock).
	* (Chat 27B) QUIT MATCH: RequestLeaveMatch { MatchId } (validated by LeaveRules, rate limited by
	  Remotes, rejects reported as Match.LeaveRejected) takes the player out of the running match like
	  a disconnect (mode OnPlayerLeft, no results entry = no rewards) and benches it until the match
	  resets; the answer is Notify { Kind = "LeftMatch", Data = { MatchId, Ok, Reason } }.
	  ParticipantLeft fires for quits and disconnects (ranked abandon penalties hook, Chat 22).
	* RESPAWN NOW (the splatted screen's button): RequestRespawnNow (empty payload, rate limited by
	  Remotes) lets a splatted player skip the rest of the respawn timer when RespawnNowRules allow it
	  (PlayerConfig.Respawn.RespawnNow; (2026-10-11) from the moment the death screen's countdown ends,
	  RespawnService:GetReadyTime, until the automatic respawn AutoGrace s later); the spawn itself is
	  RespawnService:SpawnNow. The handler lives here, not in RespawnService, which keeps no network handlers
	  (Tests/Damage/NoClientDamage).
	* (Chat 31, wave H rotation) SetRosterPolicy (who joins on their own, who respawns at a reset,
	  lobby map or not), AddParticipant (the deploy path into a running match), GetRoster / GetTeamScore,
	  AbortMatch (a match abandoned at once: no results, no rewards). Results keep a row (Left = true)
	  for every player who left the server mid-match, and every row carries DisplayName / AvatarUserId / Left.
	* (admin panel 2026-10-08, match helper; reference/admin_panel CONTRACT §4, PLAN §6) EndMatch takes optional
	  { Winner?, NoRewards? }; SkipPhase / SetTimeRemaining / IsTransitioning drive the admin round commands.
	* (2026-10-12, live fix: slow devices; reference/live_fix_mapready) MapReady { MapId } (rate limited by Remotes,
	  shape and check: MapReadyRules): a client has the new map. The handler lives here (RespawnService keeps no
	  network handlers) and tells RespawnService:NoteMapReady; spawns and Loading (MatchConfig.MapReady) wait for it.
	* (admin dashboard 2026-10-14, match helper; reference/admin_dashboard PLAN §5.2 N14) PauseClock / ResumeClock /
	  IsClockPaused: the round clock stops and goes on where it was (ReplicatedStorage attribute MatchClockPaused).
	* (audit 2026-11-13, round 5: server_match#14) SettleForShutdown(): ShutdownChain's first step at a server close; with
	  MatchConfig.SettleAtShutdown on, a live match is settled (MatchMachine:SettleNow) before any service stops.
	Public API: Documentation/CONTRACTS.md §MatchService plus the additive methods marked below.
	Owner: Chat 09.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Core = require(ReplicatedStorage.Shared.Types.Core)
local Match = require(ReplicatedStorage.Shared.Types.Match)
local MatchConfig = require(ReplicatedStorage.Shared.Config.MatchConfig)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local PerfProbe = require(ReplicatedStorage.Shared.Diagnostics.PerfProbe)

local CharacterService = require(script.Parent.CharacterService)
local DamageService = require(script.Parent.DamageService)
local InventoryService = require(script.Parent.InventoryService)
local MapService = require(script.Parent.MapService)
local ModeService = require(script.Parent.ModeService)
local ObjectiveService = require(script.Parent.ObjectiveService)
local PaintService = require(script.Parent.PaintService)
local RespawnService = require(script.Parent.RespawnService)
local SecurityService = require(script.Parent.SecurityService)
local SpawnService = require(script.Parent.SpawnService)
local TeamService = require(script.Parent.TeamService)
local TurfGridService = require(script.Parent.TurfGridService)
local WeaponService = require(script.Parent.WeaponService)

local Environment = require(script.Environment)
local LeaveRules = require(script.LeaveRules)
local MatchMachine = require(script.MatchMachine)
local RespawnNowRules = require(script.RespawnNowRules)
local MapReadyRules = require(script.MapReadyRules) -- (2026-10-12)

type CombatantId = Core.CombatantId
type MatchPhase = Match.MatchPhase
type MatchSettings = Match.MatchSettings
type MatchResults = Match.MatchResults

local log = Log.new("MatchService")

local MatchService = {
	Name = "MatchService",
	Dependencies = {
		"ModeService",
		"MapService",
		"TeamService",
		"CharacterService",
		"SpawnService",
		"RespawnService",
		"TurfGridService",
		"PaintService",
		"DamageService",
		"ObjectiveService",
		"WeaponService",
		"InventoryService", -- (Chat 09B) players get their saved loadout back after a match
		"SecurityService", -- (Chat 27B) RequestLeaveMatch rejects
	},

	-- Fired synchronously on every phase change (after attributes and MatchStateChanged).
	PhaseChanged = Signal.new() :: Core.Signal<MatchPhase, MatchPhase>,
	-- Fired as Loading begins, before the roster is built: bots registered here take part.
	MatchStarted = Signal.new() :: Core.Signal<string, MatchSettings>,
	-- Fired with the final results as Results begins (ProgressionService grants rewards).
	MatchEnded = Signal.new() :: Core.Signal<MatchResults>,
	-- (Chat 27B) A player left the running match before it ended: QUIT MATCH (Reason "Quit") or a
	-- disconnect ("Disconnected"). The ranked abandon-penalty hook (LeaveInfo: MatchId, ModeId, MapId,
	-- CombatantId, UserId, Reason, Ranked, NoRewards, Phase, Elapsed, Remaining).
	ParticipantLeft = Signal.new() :: Core.Signal<MatchMachine.LeaveInfo>,
}

local machine: MatchMachine.MatchMachine? = nil
local liveEnvironment: MatchMachine.MatchEnvironment? = nil
local connections: { RBXScriptConnection } = {}

local function current(method: string): MatchMachine.MatchMachine
	local active = machine
	if active == nil then
		error("MatchService:" .. method .. " called before Init", 3)
	end
	return active
end

function MatchService:Init()
	local environment = Environment.live({
		CharacterService = CharacterService,
		TeamService = TeamService,
		MapService = MapService,
		SpawnService = SpawnService,
		RespawnService = RespawnService,
		TurfGridService = TurfGridService,
		PaintService = PaintService,
		DamageService = DamageService,
		ObjectiveService = ObjectiveService,
		WeaponService = WeaponService,
		InventoryService = InventoryService,
	}, log, ReplicatedStorage)
	liveEnvironment = environment

	local modes: MatchMachine.ModeProvider = {
		Get = function(_self: any, modeId: string): Match.ModeDefinition?
			return ModeService:Get(modeId)
		end,
		ResolveSettings = function(_self: any, settings: MatchSettings): (Match.ModeDefinition, MatchSettings)
			return ModeService:ResolveSettings(settings)
		end,
	}

	machine = MatchMachine.new({
		Environment = environment,
		Modes = modes,
		Config = MatchConfig,
		Logger = log,
		OnPhaseChanged = function(newPhase: MatchPhase, oldPhase: MatchPhase)
			MatchService.PhaseChanged:Fire(newPhase, oldPhase)
		end,
		OnMatchStarted = function(matchId: string, settings: MatchSettings)
			MatchService.MatchStarted:Fire(matchId, settings)
		end,
		OnMatchEnded = function(results: MatchResults)
			MatchService.MatchEnded:Fire(results)
		end,
		OnParticipantLeft = function(info: MatchMachine.LeaveInfo)
			MatchService.ParticipantLeft:Fire(info)
		end,
	})

	-- (Chat 27B) QUIT MATCH. Net checks direction, rate (Remotes) and shape (LeaveRules) first.
	Net.Server.SetValidator("RequestLeaveMatch", LeaveRules.validateRequest)
	table.insert(
		connections,
		Net.Server.On("RequestLeaveMatch", function(player: Player, payload: any)
			MatchService:HandleLeaveRequest(player, payload)
		end) :: any
	)

	-- RESPAWN NOW. Net checks direction, rate (Remotes) and shape (RespawnNowRules) first.
	Net.Server.SetValidator("RequestRespawnNow", RespawnNowRules.validateRequest)
	table.insert(
		connections,
		Net.Server.On("RequestRespawnNow", function(player: Player, _payload: any)
			MatchService:HandleRespawnNowRequest(player)
		end) :: any
	)

	-- (2026-10-12) MapReady. Net checks direction, rate (Remotes) and shape (MapReadyRules) first.
	Net.Server.SetValidator("MapReady", MapReadyRules.validateRequest)
	table.insert(
		connections,
		Net.Server.On("MapReady", function(player: Player, payload: any)
			MatchService:HandleMapReady(player, payload)
		end) :: any
	)

	-- Late joiners get the current phase, scores and (while judging) the results.
	table.insert(
		connections,
		Players.PlayerAdded:Connect(function(player: Player)
			task.defer(function()
				local active = machine
				if active ~= nil and player.Parent ~= nil then
					active:SendSnapshot(player)
				end
			end)
		end)
	)
end

function MatchService:Start()
	local active = current("Start")
	active:Boot()
	local interval = 1 / WorldConfig.ServerTickRate
	local accumulated = 0
	table.insert(
		connections,
		RunService.Heartbeat:Connect(PerfProbe.Wrap("MatchService", function(dt: number)
			accumulated += dt
			if accumulated >= interval then
				local step = accumulated
				accumulated = 0
				active:Step(step)
			end
		end))
	)
end

function MatchService:Stop()
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	local active = machine
	if active ~= nil then
		active:Destroy()
	end
end

--[[
	(audit 2026-11-13, round 5: server_match#14) ShutdownChain's first step at a server close (Bootstrap's BindToClose), before
	any service stops (Stops run in reverse boot order: the reward services stop before this one). With
	MatchConfig.SettleAtShutdown on, a match in Playing / FinalPhase ends at once ("Server closing") and goes straight to
	Results (MatchMachine:SettleNow), so MatchEnded pays the players still on the server before DataService saves their
	profiles; a player the engine already removed keeps a Left row, which pays nothing, as today. Nothing here yields (the
	MatchEnded handlers run in their own threads). Off (the default, today): nothing, and Stop drops the match with no
	results and no MatchEnded. Returns what it did ("Off", or MatchMachine:SettleNow's answer).
]]
function MatchService:SettleForShutdown(): string
	if MatchConfig.SettleAtShutdown ~= true then
		return "Off"
	end
	local active = machine
	if active == nil then
		return "Idle"
	end
	local outcome = active:SettleNow("Server closing")
	log:Info("server closing: the running match is settled first: %s", outcome)
	return outcome
end

------------------------------------------------------------------------------------------------
-- Contract API (CONTRACTS.md §MatchService)
------------------------------------------------------------------------------------------------

function MatchService:GetPhase(): MatchPhase
	return current("GetPhase"):GetPhase()
end

-- The running match's resolved, frozen settings (every override filled); nil outside a match.
function MatchService:GetMatchSettings(): MatchSettings?
	return current("GetMatchSettings"):GetMatchSettings()
end

--[[
	(+, Chat 24B, security L1) Who started the current match: "Queue" (matchmaking, the lobby rotation,
	and any StartMatch without MatchSettings.Source), "Custom" (a custom lobby) or "Test"; nil without
	a match. The results carry it too (MatchResults.Source); ProgressionService grants nothing for
	"Custom" / "Test" matches.
]]
function MatchService:GetMatchSource(): string?
	return current("GetMatchSource"):GetMatchSource()
end

--[[
	Starts a match (Waiting/Lobby only) and returns its id. Raises for invalid settings, an unknown
	mode or map, a map that does not support the mode, or a match already running. Must not be
	called from inside a PhaseChanged/MatchStarted/MatchEnded handler (defer it).
]]
function MatchService:StartMatch(settings: MatchSettings): string
	return current("StartMatch"):StartMatch(settings)
end

--[[
	Ends the running match (Loading..FinalPhase) with `reason`. Returns false if nothing to end.
	(+, admin panel 2026-10-08) `options`: { Winner?: TeamId (team modes: that team wins instead of the mode's pick),
	NoRewards?: boolean (true: the results grant nothing, Source "Test") }; nil = the plain end as before.
]]
function MatchService:EndMatch(reason: string, options: MatchMachine.EndOptions?): boolean
	return current("EndMatch"):EndMatch(reason, options)
end

function MatchService:IsInMatch(combatantId: CombatantId): boolean
	return current("IsInMatch"):IsInMatch(combatantId)
end

function MatchService:GetStat(combatantId: CombatantId, stat: MatchMachine.StatName): number
	return current("GetStat"):GetStat(combatantId, stat)
end

------------------------------------------------------------------------------------------------
-- Additive API (documented in Documentation/handoffs/09-match-mode.md)
------------------------------------------------------------------------------------------------

function MatchService:GetMatchId(): string?
	return current("GetMatchId"):GetMatchId()
end

-- Results of the most recent match (nil before the first one ends).
function MatchService:GetLastResults(): MatchResults?
	return current("GetLastResults"):GetLastResults()
end

-- Seconds of regulation time left (0 in overtime and outside a match).
function MatchService:GetTimeRemaining(): number
	return current("GetTimeRemaining"):GetTimeRemaining()
end

function MatchService:IsOvertime(): boolean
	return current("IsOvertime"):IsOvertime()
end

--[[
	(Chat 09B) Whether specials may be used now: the running match's MatchSettings.SpecialsEnabled
	(custom lobbies can switch them off), else its mode's WeaponRules.AllowSpecials; true outside a
	match. SpecialService checks it ("Disabled").
]]
function MatchService:AreSpecialsEnabled(): boolean
	return current("AreSpecialsEnabled"):AreSpecialsEnabled()
end

--[[
	(+, Chat 27B) QUIT MATCH for `player`: leaves the running match `matchId` (must be the current
	one) and waits benched (no character) until it resets. Counts as leaving (mode OnPlayerLeft, no
	rewards, ParticipantLeft with Reason "Quit"). Returns (true, nil) or (false, reason): NoMatch,
	MatchOver, WrongMatch, NoCombatant, NotParticipant, (Chat 44) QuitDisabled (the roster policy's
	AllowQuit is false: the wave H rotation) (LeaveRules).
]]
function MatchService:LeaveMatch(player: Player, matchId: string): (boolean, string?)
	if typeof(player) ~= "Instance" or not player:IsA("Player") then
		error("MatchService:LeaveMatch: player must be a Player", 2)
	end
	local ok, combatant = pcall(function()
		return CharacterService:GetCombatantByPlayer(player)
	end)
	local combatantId = if ok and type(combatant) == "table" then combatant.Id else nil
	return current("LeaveMatch"):LeaveMatch(combatantId, matchId)
end

-- (+, Chat 27B) True while the combatant sits out the running match after QUIT MATCH.
function MatchService:IsBenched(combatantId: CombatantId): boolean
	return current("IsBenched"):IsBenched(combatantId)
end

--[[
	(+, Chat 27B) RequestLeaveMatch handler (the payload already passed LeaveRules.validateRequest).
	Every request is answered with Notify LeftMatch; a refused one is reported (Info: state
	rejections are normal, e.g. a request racing the end of the match).
]]
function MatchService:HandleLeaveRequest(player: Player, payload: any)
	local matchId = if type(payload) == "table" and type(payload.MatchId) == "string" then payload.MatchId else nil
	local ok: boolean, reason: string? = false, "NoMatch"
	if matchId ~= nil then
		local called, left, why = pcall(MatchService.LeaveMatch, MatchService, player, matchId)
		if called then
			ok, reason = left, why
		else
			log:Error("LeaveMatch failed for %s: %s", player.Name, tostring(left))
			ok, reason = false, "Failed"
		end
	end
	if not ok then
		pcall(function()
			SecurityService:ReportViolation(player, "Match.LeaveRejected", "Info", tostring(reason))
		end)
	end
	local sent, problem = pcall(Net.Server.Fire, "Notify", player, LeaveRules.reply(matchId, ok, reason))
	if not sent then
		log:Warn("LeftMatch answer to %s failed: %s", player.Name, tostring(problem))
	end
end

--[[
	(+) RESPAWN NOW: the splatted combatant skips the rest of its respawn timer when RespawnNowRules
	allow it (PlayerConfig.Respawn.RespawnNow); the spawn is RespawnService:SpawnNow. Returns
	(true, nil) or (false, reason). Bots and tests may call it directly.
]]
function MatchService:RespawnNow(combatantId: CombatantId): (boolean, string?)
	local ok, reason = RespawnNowRules.check({
		Config = PlayerConfig.Respawn.RespawnNow,
		Phase = MatchService:GetPhase(),
		CombatantId = combatantId,
		Benched = MatchService:IsBenched(combatantId),
		Held = RespawnService:IsHeld(combatantId),
		Spawning = RespawnService:IsSpawning(combatantId),
		RespawnAt = RespawnService:GetRespawnTime(combatantId),
		ReadyAt = RespawnService:GetReadyTime(combatantId), -- (2026-10-11) the countdown's 0
		Now = Workspace:GetServerTimeNow(),
	})
	if ok then
		RespawnService:SpawnNow(combatantId)
	end
	return ok, reason
end

--[[
	(+) RequestRespawnNow handler (the payload already passed RespawnNowRules.validateRequest).
	Refusals are normal (a request racing the timer or the respawn) and are not reported.
]]
function MatchService:HandleRespawnNowRequest(player: Player)
	local combatant = CharacterService:GetCombatantByPlayer(player)
	if combatant == nil then
		return
	end
	local called, ok, reason = pcall(MatchService.RespawnNow, MatchService, combatant.Id)
	if not called then
		log:Error("RespawnNow failed for %s: %s", player.Name, tostring(ok))
	elseif not ok then
		log:Debug("RESPAWN NOW from %s refused: %s", player.Name, tostring(reason))
	end
end

--[[
	(+, 2026-10-12, live fix: slow devices) MapReady handler (the payload already passed MapReadyRules.validateRequest):
	`player`'s client has the new map. A MapId that is not the active map's (Stale / NoMap: a race with a map change)
	is only logged at Debug; RespawnService hears both (a refused one still marks a client that confirms its maps).
]]
function MatchService:HandleMapReady(player: Player, payload: any)
	local mapId = if type(payload) == "table" then payload.MapId else nil
	local current, reason = MapReadyRules.check(mapId, MapService:GetActiveMapId())
	if not current then
		log:Debug("MapReady from %s ignored: %s (%s)", player.Name, tostring(reason), tostring(mapId))
	end
	local ok, problem = pcall(function()
		RespawnService:NoteMapReady(player, current)
	end)
	if not ok then
		log:Error("NoteMapReady failed for %s: %s", player.Name, tostring(problem))
	end
end

------------------------------------------------------------------------------------------------
-- (Chat 31) Wave H rotation API (Documentation/WAVE_H.md §4.1; RotationService drives it)
------------------------------------------------------------------------------------------------

--[[
	The deploy path: takes `combatant` (a Combatant, or its CombatantId) into the running match now, also
	when the roster policy keeps it from joining on its own; on `teamId` when given (team modes), else on
	the team the balancer picks. It spawns at once in Intro / Playing / FinalPhase. A combatant that was in
	this match before keeps its stats. Returns (true, nil) or (false, reason): NoMatch, NotJoinable,
	AlreadyIn, Full, NotAdmitted, BadTeam, BadCombatant, Failed.
]]
function MatchService:AddParticipant(combatant: any, teamId: number?): (boolean, string?)
	local target: any = combatant
	if type(combatant) == "number" then
		target = CharacterService:GetCombatant(combatant)
	end
	if type(target) ~= "table" then
		return false, "BadCombatant"
	end
	return current("AddParticipant"):AddParticipant(target, teamId)
end

--[[
	(PartyUI r2 2026-11-08, D10) A party dropping into the running match lands on one team: its players go to `teamId` when
	they join (the match's TeamAssignments, a fresh frozen copy), and one already in the match moves there now. (true, nil) or
	(false, reason): NoMatch, NotJoinable, NotTeams, BadTeam, BadUsers, Failed. MatchmakingService's drop-in.
]]
function MatchService:AssignLateTeam(userIds: { number }, teamId: number): (boolean, string?)
	return current("AssignLateTeam"):AssignLateTeam(userIds, teamId)
end

-- The running match's roster by team: { [TeamId]: { Combatant } } (empty without a match).
function MatchService:GetRoster(): { [number]: { Core.Combatant } }
	return current("GetRoster"):GetRoster()
end

-- A team's current score in the running match (0 without a match).
function MatchService:GetTeamScore(teamId: number): number
	return current("GetTeamScore"):GetTeamScore(teamId)
end

--[[
	Abandons the running match at once (Loading..Resetting): no results, no MatchEnded, no rewards; torn
	down like a reset and idle right away (lobby map and respawns as the roster policy allows). Without a
	match it only makes sure the idle server stands on the lobby map. Returns whether a match was
	abandoned. Not from inside a MatchService handler (defer it).
]]
function MatchService:AbortMatch(reason: string): boolean
	return current("AbortMatch"):AbortMatch(reason)
end

--[[
	Who joins a match on their own (AutoJoin), who respawns when a match resets (SpawnOnReset) and
	whether the lobby map comes back between matches (KeepMap = true keeps the match map); nil = the
	defaults (everyone, everyone, lobby map). RotationService sets it while the rotation runs.
]]
function MatchService:SetRosterPolicy(policy: MatchMachine.RosterPolicy?)
	current("SetRosterPolicy"):SetRosterPolicy(policy)
end

function MatchService:GetRosterPolicy(): MatchMachine.RosterPolicy
	return current("GetRosterPolicy"):GetRosterPolicy()
end

--[[
	(2026-10-18, Test Arena removed; reference/remove_test_arena) Studio test runs only: Bootstrap's DevBridge
	"RunTests" makes the specs' arena (DevTools/MapBuilders/SpecArena) the lobby map for the run; nil restores
	MatchConfig.Map.LobbyMapId. While idle the lobby map is swapped at once (unless the roster policy keeps the map).
]]
function MatchService:SetLobbyMapOverride(mapId: string?)
	current("SetLobbyMapOverride"):SetLobbyMapOverride(mapId)
end

-- The lobby map in use: the test override, else MatchConfig.Map.LobbyMapId.
function MatchService:GetLobbyMapId(): string?
	return current("GetLobbyMapId"):GetLobbyMapId()
end

--[[
	Dev/tests (and the wave H rotation): override phase lengths in seconds for the next matches (Lobby,
	Loading, Intro, Ended, Results, Resetting, FinalPhase replacing the mode's FinalPhaseDuration, and
	(Chat 39) Overtime replacing MatchConfig.Overtime.MaxDuration: the sudden-death cap). nil restores
	MatchConfig. Only while no match is running.
]]
function MatchService:SetPhaseDurations(overrides: { [string]: number }?)
	current("SetPhaseDurations"):SetPhaseDurations(overrides)
end

------------------------------------------------------------------------------------------------
-- (+, admin panel 2026-10-08, match helper) Admin round controls (reference/admin_panel PLAN §6)
------------------------------------------------------------------------------------------------

--[[
	Ends the current timed phase now (or `after` seconds from now, never later than its timer) the way its timer
	would: Loading -> Intro -> Playing, Ended -> Results -> Resetting -> idle. False for Playing / FinalPhase (the
	match clock: SetTimeRemaining / EndMatch), untimed phases and inside a phase transition.
]]
function MatchService:SkipPhase(after: number?): boolean
	return current("SkipPhase"):SkipPhase(after)
end

--[[
	Sets the regulation time left of the running match (Playing / FinalPhase, not overtime) to `seconds`; switches
	Playing <-> FinalPhase as needed, re-arms the one-minute call-out and replicates MatchEndsAt / PhaseEndsAt.
	`options.NoRewards` = true: the round's results grant nothing (Source "Test"). Returns (true, nil) or (false,
	reason): NotRunning, Busy, NoMatch, NotLive, Overtime.
]]
function MatchService:SetTimeRemaining(seconds: number, options: { NoRewards: boolean? }?): (boolean, string?)
	return current("SetTimeRemaining"):SetTimeRemaining(seconds, options)
end

-- True while a phase transition runs (StartMatch / AbortMatch / AddParticipant raise then): retry later.
function MatchService:IsTransitioning(): boolean
	return current("IsTransitioning"):IsTransitioning()
end

--[[
	(+, admin dashboard 2026-10-14, match helper) The running match's round clock stops where it is / goes on from there
	(Playing / FinalPhase, not overtime). While paused nothing counts down and every client's clock stands still; a score
	limit or EndMatch still ends the round, and any end drops the pause. ReplicatedStorage attribute MatchClockPaused.
	PauseClock: (true, nil), (true, "AlreadyPaused") or (false, reason): NotRunning, Busy, NoMatch, NotLive, Overtime.
	ResumeClock: (true, nil) or (false, reason): NotRunning, Busy, NotPaused.
]]
function MatchService:PauseClock(): (boolean, string?)
	return current("PauseClock"):PauseClock()
end

function MatchService:ResumeClock(): (boolean, string?)
	return current("ResumeClock"):ResumeClock()
end

function MatchService:IsClockPaused(): boolean
	return current("IsClockPaused"):IsClockPaused()
end

--[[
	Tests only: replace entries of the live environment (e.g. GetCombatants, Eliminated) with fakes
	while the rest keeps using the real services; nil restores the live environment. Only while no
	match is running. Never call from game code.
]]
function MatchService:SetEnvironmentOverrides(overrides: { [string]: any }?)
	local active = current("SetEnvironmentOverrides")
	local base = liveEnvironment :: MatchMachine.MatchEnvironment
	if overrides == nil then
		active:SetEnvironment(base)
	else
		active:SetEnvironment(Environment.withOverrides(base, overrides))
	end
end

return MatchService
