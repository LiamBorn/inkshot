--!strict
--[[
	TeamDeathmatchMode — two teams splat each other: the first team to the splat limit wins, or the
	team with more splats when time runs out (Documentation/MODE_API.md §6).

	INKWAVE has no deathmatch, so these are standard competitive rules (decisions recorded in
	Documentation/handoffs/15-modes.md):
	  * 4v4, 5:00 (Playing 4:50 + FinalPhase 10 s). MatchSettings.Duration / ScoreLimit override.
	  * A team scores 1 for every splat of an enemy: an elimination whose KillerId is on the other
	    team. Sea and kill-volume splats that DamageService credits to the last attacker (4 s window)
	    count. Self-splats (nobody credited) and friendly-fire splats score nothing and cost nothing.
	  * The first team to reach ScoreLimit (default 30) wins at once ("Score limit").
	  * At time, more splats wins ("Most splats"). A tie goes to sudden-death overtime: the next team
	    splat wins ("Sudden death"). If MatchConfig.Overtime.MaxDuration runs out still tied, the match
	    is a draw ("Tie"). A team without participants cannot be splatted, so the tie is final: no
	    overtime starts (a draw at time) and a running one ends at once as a draw (Chat 26, QA-01).
	  * Respawns after 5 s (wave H, Chat 40: the death cam watches the killer meanwhile; (2026-10-11) RESPAWN NOW
	    from 5 s, a player who doesn't press it 5 s later, PlayerConfig.Respawn.RespawnNow), 1.6 s spawn protection, team pads, 18-stud drop, Super
	    Jump from the pad. Scores are shown live. Ink works as in every mode (paths, refills, wall swim,
	    specials, enemy-ink slow); turf does not score.
	  * Results: Teams[i].Score = team splats; Combatants[i].Score = that combatant's enemy splats;
	    K/D/A from MatchService; whole TurfPoints; INKWAVE medals ranked with Awards.MVP_SPLATS;
	    ModeData = { ScoreLimit, TeamSplats = { alpha, bravo }, Margin, Overtime }.
	  * (Chat 31, wave H) MaxPlayers = RotationConfig.MaxPlayers: the server rotation fills both teams with
	    bots to RotationConfig.MinTeamSize (5 v 5) and grows them with humans; it passes
	    RotationConfig.Modes.TeamDeathmatch (10:00, 100 team splats) as MatchSettings. Playlists and custom
	    lobbies keep their own TeamSize / roster caps.
	Callbacks never yield and touch the match only through MatchContext.
	Owner: Chat 15.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Awards = require(game:GetService("ServerScriptService").Server.Services.ModeService.Awards) -- (audit 2026-11-13, round 4: shared#37) server only
local Combat = require(ReplicatedStorage.Shared.Types.Combat)
local Core = require(ReplicatedStorage.Shared.Types.Core)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Match = require(ReplicatedStorage.Shared.Types.Match)
local MatchConfig = require(ReplicatedStorage.Shared.Config.MatchConfig)
local ModeCatalog = require(ReplicatedStorage.Shared.Modes.ModeCatalog)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local RotationConfig = require(ReplicatedStorage.Shared.Config.RotationConfig)

type MatchContext = Match.MatchContext
type Combatant = Core.Combatant
type EliminationEvent = Combat.EliminationEvent
type WinnerResult = Match.WinnerResult
type MatchResults = Match.MatchResults

-- The judged score, taken once by DetermineWinner and reused by BuildResults.
export type Judge = {
	TeamSplats: { number }, -- index = TeamId
	ScoreLimit: number?,
	Overtime: boolean,
}

export type TeamDeathmatchState = {
	Judge: Judge?,
}

local MODE_ID = "TeamDeathmatch"
local TEAM_IDS = table.freeze({ 1, 2 })

local RULES = table.freeze({
	Duration = 300, -- seconds (5:00)
	ScoreLimit = 30, -- team splats
	RespawnDelay = 5, -- seconds (wave H rotation mode; Chat 40)
})

local REASON = table.freeze({
	ScoreLimit = "Score limit",
	Time = "Most splats",
	SuddenDeath = "Sudden death",
	Tie = "Tie",
})

local catalogEntry = ModeCatalog.Get(MODE_ID)
local log = Log.new("TeamDeathmatchMode")

------------------------------------------------------------------------------------------------
-- Helpers
------------------------------------------------------------------------------------------------

local function isId(value: any): boolean
	return type(value) == "number" and value == value and value % 1 == 0 and value > 0 and value < math.huge
end

local function isTeam(teamId: number): boolean
	return table.find(TEAM_IDS, teamId) ~= nil
end

local function stateOf(ctx: MatchContext): TeamDeathmatchState?
	local state = ctx.State
	return if type(state) == "table" then state :: TeamDeathmatchState else nil
end

-- The resolved splat limit (MatchSettings override or the definition default); nil = none.
local function scoreLimit(ctx: MatchContext): number?
	local settings = ctx.Settings
	local limit = if type(settings) == "table" then settings.ScoreLimit else nil
	if type(limit) == "number" and limit == limit and limit > 0 and limit < math.huge then
		return limit
	end
	return nil
end

-- The killer of an enemy splat that scores, or nil (self-splat, friendly fire, non-participants).
local function scoringKiller(ctx: MatchContext, event: EliminationEvent): Combatant?
	if type(event) ~= "table" or not isId(event.VictimId) or not isId(event.KillerId) then
		return nil
	end
	local killerId = event.KillerId :: number
	if killerId == event.VictimId then
		return nil
	end
	local killer = ctx:GetCombatant(killerId)
	local victim = ctx:GetCombatant(event.VictimId)
	if killer == nil or victim == nil or not isTeam(killer.TeamId) or killer.TeamId == victim.TeamId then
		return nil
	end
	return killer
end

local function teamSplats(ctx: MatchContext): { number }
	local splats: { number } = {}
	for index, teamId in TEAM_IDS do
		splats[index] = Awards.count(ctx:GetTeamScore(teamId))
	end
	return splats
end

-- The single leading team, or nil on a tie.
local function leader(splats: { number }): number?
	if splats[1] == splats[2] then
		return nil
	end
	return if splats[1] > splats[2] then TEAM_IDS[1] else TEAM_IDS[2]
end

-- True while every team still has a participant. Only then can a tie still be broken: team splats
-- need an enemy, so with one side gone the score is final (QA-01, Chat 26: sudden death with an
-- empty side could only end at the Overtime.MaxDuration cap, minutes later, with the same draw).
local function bothSidesPresent(ctx: MatchContext): boolean
	local present: { [number]: boolean } = {}
	for _, combatant in ctx:GetCombatants() do
		present[combatant.TeamId] = true
	end
	for _, teamId in TEAM_IDS do
		if not present[teamId] then
			return false
		end
	end
	return true
end

local function judge(ctx: MatchContext): Judge
	return { TeamSplats = teamSplats(ctx), ScoreLimit = scoreLimit(ctx), Overtime = ctx:IsOvertime() }
end

local function currentJudge(ctx: MatchContext): Judge
	local state = stateOf(ctx)
	if state ~= nil and state.Judge ~= nil then
		return state.Judge
	end
	return judge(ctx)
end

------------------------------------------------------------------------------------------------
-- Definition
------------------------------------------------------------------------------------------------

local TeamDeathmatchMode: Match.ModeDefinition = {
	Id = MODE_ID,
	DisplayName = if catalogEntry then catalogEntry.DisplayName else "Team Deathmatch",
	Description = if catalogEntry
		then catalogEntry.Description
		else "Splat the other team. First to the splat limit, or the most splats at time, wins.",
	TeamType = "Teams",
	TeamCount = #TEAM_IDS,
	MinPlayers = 1, -- 4v4 target; 1 lets a lone tester (and bot fill) start a match
	MaxPlayers = RotationConfig.MaxPlayers, -- (Chat 31) the wave H rotation's server size (5 v 5 bots and up)
	Duration = RULES.Duration,
	ScoreLimit = RULES.ScoreLimit,
	FinalPhaseDuration = MatchConfig.DefaultFinalPhaseDuration,
	AllowOvertime = true, -- sudden death on a tie at time
	HideScoreDuringMatch = false,
	UsesTurf = false,
	UsesObjectives = false,
	RespawnRules = {
		Enabled = true,
		Delay = RULES.RespawnDelay,
		SpawnProtection = PlayerConfig.Respawn.SpawnProtection,
		SuperJumpOnRespawn = true,
	},
	SpawnRules = { Strategy = "TeamBase", DropHeight = PlayerConfig.Respawn.DropHeight },
	WeaponRules = { Mode = "Loadout", AllowSubWeapons = true, AllowSpecials = true },

	CreateState = function(_ctx: MatchContext): any
		local initial: TeamDeathmatchState = { Judge = nil }
		return initial
	end,

	OnMatchStarted = function(_ctx: MatchContext) end,

	OnPlayerJoined = function(_ctx: MatchContext, _combatant: Combatant) end,

	OnPlayerLeft = function(_ctx: MatchContext, _combatant: Combatant) end,

	OnPlayerKilled = function(ctx: MatchContext, event: EliminationEvent)
		local killer = scoringKiller(ctx, event)
		if killer == nil then
			return
		end
		ctx:AddTeamScore(killer.TeamId, 1)
		ctx:AddCombatantScore(killer.Id, 1)
	end,

	OnPlayerRespawned = function(_ctx: MatchContext, _combatant: Combatant) end,

	OnObjectiveEvent = function(_ctx: MatchContext, _event: Match.ObjectiveEvent) end,

	Update = function(_ctx: MatchContext, _dt: number) end,

	CheckEndCondition = function(ctx: MatchContext): string?
		local splats = teamSplats(ctx)
		local limit = scoreLimit(ctx)
		if limit ~= nil and math.max(splats[1], splats[2]) >= limit then
			return REASON.ScoreLimit
		end
		if ctx:IsOvertime() and leader(splats) ~= nil then
			return REASON.SuddenDeath
		end
		if ctx:IsOvertime() and not bothSidesPresent(ctx) then
			return REASON.Tie -- a side left during sudden death: nobody can break the tie any more
		end
		return nil
	end,

	ShouldEnterOvertime = function(ctx: MatchContext): boolean
		return leader(teamSplats(ctx)) == nil and bothSidesPresent(ctx)
	end,

	DetermineWinner = function(ctx: MatchContext): WinnerResult
		local judged = judge(ctx)
		local state = stateOf(ctx)
		if state ~= nil then
			state.Judge = judged
		end
		local splats = judged.TeamSplats
		local lead = leader(splats)
		local winner: WinnerResult
		if lead == nil then
			winner = { Kind = "Draw", Reason = REASON.Tie }
		else
			local limit = judged.ScoreLimit
			local reason = if limit ~= nil and math.max(splats[1], splats[2]) >= limit
				then REASON.ScoreLimit
				elseif judged.Overtime then REASON.SuddenDeath
				else REASON.Time
			winner = { Kind = "Team", TeamId = lead, Reason = reason }
		end
		log:Info(
			"match %s on %s: team 1 %d vs team 2 %d splats -> %s",
			ctx.MatchId,
			ctx.MapId,
			splats[1],
			splats[2],
			if winner.Kind == "Team" then "team " .. tostring(winner.TeamId) .. " (" .. winner.Reason .. ")" else "draw"
		)
		return winner
	end,

	BuildResults = function(ctx: MatchContext, winner: WinnerResult): MatchResults
		local judged = currentJudge(ctx)
		local teams: { Match.TeamResult } = {}
		for index, teamId in TEAM_IDS do
			local splats = judged.TeamSplats[index]
			ctx:SetTeamScore(teamId, splats)
			table.insert(teams, { TeamId = teamId, Score = splats })
		end

		local rows = Awards.collectRows(ctx)
		for _, row in rows do
			row.Score = Awards.roundPoints(Awards.count(ctx:GetCombatantScore(row.CombatantId)))
		end
		local medals = Awards.compute(rows, winner, { TeamIds = TEAM_IDS, Mvp = Awards.MVP_SPLATS })
		local combatants: { Match.CombatantResult } = {}
		for _, row in rows do
			local score = row.Score or 0
			ctx:SetCombatantScore(row.CombatantId, score)
			table.insert(combatants, {
				CombatantId = row.CombatantId,
				TeamId = row.TeamId,
				Score = score,
				Kills = row.Kills,
				Deaths = row.Deaths,
				Assists = row.Assists,
				TurfPoints = row.TurfPoints,
				Medals = medals[row.CombatantId] or {},
			})
		end

		return {
			MatchId = ctx.MatchId,
			ModeId = ctx.ModeId,
			MapId = ctx.MapId,
			DurationPlayed = ctx:GetElapsed(),
			Winner = winner,
			Teams = teams,
			Combatants = combatants,
			ModeData = {
				ScoreLimit = judged.ScoreLimit,
				TeamSplats = table.clone(judged.TeamSplats),
				Margin = math.abs(judged.TeamSplats[1] - judged.TeamSplats[2]),
				Overtime = judged.Overtime,
			},
		}
	end,
}

return TeamDeathmatchMode
