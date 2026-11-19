--!strict
--[[
	TurfWarMode — the signature mode: two teams of four ink the ground for three minutes; the team
	that owns more scoreable turf cells when time runs out wins (Documentation/MODE_API.md §6,
	GAMEPLAY.md §4 + Q2, Reference/INKWAVE_Systems.md §3–§4).

	MatchService runs the match; this module only scores it, through MatchContext:
	  * Playing 170 s + FinalPhase 10 s (MatchSettings.Duration may override the 180 s); no overtime,
	    no score limit, no early end. Respawn 5.5 s, 1.6 s spawn protection, 18-stud drop, Super Jump
	    from the pad (PlayerConfig.Respawn).
	  * Scores stay hidden until judging (HideScoreDuringMatch). Nothing here reads coverage while the
	    match runs: MatchContext freezes coverage and stats at time's up (the score lock) and
	    DetermineWinner judges that frozen count. More scoreable cells wins; exactly equal counts are
	    a draw (GAMEPLAY Q2 replaces INKWAVE's coin flip).
	  * BuildResults: Teams (Score = scoreable cells, TurfFraction = cells / scoreable total),
	    Combatants (Score = TurfPoints = personal points inked, rounded like INKWAVE's results;
	    Kills / Deaths / Assists from MatchService), the INKWAVE awards as medal ids and the judge
	    numbers in ModeData. The judged numbers are also published as the revealed scores.
	  * Call-outs: none of its own. MatchService sends Ready / Go / OneMinuteLeft / Countdown /
	    TimesUp and the HUD derives the paint prompt, splat streaks and the judge reveal, which is
	    everything INKWAVE's Turf War flow announces.

	Awards: INKWAVE 53b9aa3 src/ui/menu-art.js computeAwards (Reference/INKWAVE_Systems.md §4.5),
	shared by every mode in Shared/Modes/Awards (moved there by Chat 15, unchanged). "Active" = at
	least 30 turf points or one splat. On a draw the MVP is picked from both teams (no losing team;
	INKWAVE never draws).
	Owner: Chat 10.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Awards = require(game:GetService("ServerScriptService").Server.Services.ModeService.Awards) -- (audit 2026-11-13, round 4: shared#37) server only
local Combat = require(ReplicatedStorage.Shared.Types.Combat)
local Core = require(ReplicatedStorage.Shared.Types.Core)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Match = require(ReplicatedStorage.Shared.Types.Match)
local MatchConfig = require(ReplicatedStorage.Shared.Config.MatchConfig)
local ModeCatalog = require(ReplicatedStorage.Shared.Modes.ModeCatalog)
local Paint = require(ReplicatedStorage.Shared.Types.Paint)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)

type MatchContext = Match.MatchContext
type Combatant = Core.Combatant
type EliminationEvent = Combat.EliminationEvent
type WinnerResult = Match.WinnerResult
type MatchResults = Match.MatchResults
type TurfCoverage = Paint.TurfCoverage

-- The judged count, taken once from the frozen coverage.
export type Judge = {
	TotalScoreableCells: number,
	NeutralCells: number, -- scoreable cells nobody owns (percentages do not add up to 100)
	TeamCells: { number }, -- index = TeamId
	Fractions: { number }, -- 0..1 of the scoreable total, index = TeamId
	Margin: number, -- percentage points between the two teams
	Decimals: number, -- judge display precision: 2 when one decimal would print a tie between different counts
	Tags: { string }, -- INKWAVE match tags: "PhotoFinish" or "Landslide"
}

export type TurfWarState = {
	Judge: Judge?, -- set by DetermineWinner, reused by BuildResults
}

local MODE_ID = "TurfWar"
local TEAM_IDS = { 1, 2 } -- Alpha, Bravo; team modes paint with PaintOwnerId == TeamId
local NEUTRAL_OWNER = 0

local REASON_WIN = "Most turf"
local REASON_DRAW = "Tie"

-- INKWAVE match tags, in percentage points.
local TAGS = table.freeze({
	PhotoFinishBelow = 3,
	LandslideFrom = 20,
})

local catalogEntry = ModeCatalog.Get(MODE_ID)
local log = Log.new("TurfWarMode")

------------------------------------------------------------------------------------------------
-- Judging
------------------------------------------------------------------------------------------------

local function finiteOr(value: any, fallback: number): number
	if type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge then
		return value
	end
	return fallback
end

local function count(value: any): number
	return math.max(0, finiteOr(value, 0))
end

local function percentText(fraction: number): string
	return string.format("%.1f", fraction * 100)
end

local function judgeCoverage(coverage: TurfCoverage): Judge
	local byOwner: { [number]: any } = if type(coverage) == "table" and type(coverage.ByOwner) == "table"
		then coverage.ByOwner
		else {}
	local total = count(if type(coverage) == "table" then coverage.TotalScoreableCells else nil)
	local owned = 0
	for ownerId, cells in byOwner do
		if ownerId ~= NEUTRAL_OWNER then
			owned += count(cells)
		end
	end
	local teamCells: { number } = {}
	local fractions: { number } = {}
	for index, teamId in TEAM_IDS do
		local cells = count(byOwner[teamId])
		teamCells[index] = cells
		fractions[index] = if total > 0 then math.clamp(cells / total, 0, 1) else 0
	end
	-- Percentages first, then the difference: the same arithmetic as INKWAVE's match tags.
	local margin = math.abs(fractions[1] * 100 - fractions[2] * 100)
	local decimals = if teamCells[1] ~= teamCells[2] and percentText(fractions[1]) == percentText(fractions[2])
		then 2
		else 1
	local tags: { string } = {}
	if margin < TAGS.PhotoFinishBelow then
		table.insert(tags, "PhotoFinish")
	elseif margin >= TAGS.LandslideFrom then
		table.insert(tags, "Landslide")
	end
	return {
		TotalScoreableCells = total,
		NeutralCells = math.max(0, total - owned),
		TeamCells = teamCells,
		Fractions = fractions,
		Margin = margin,
		Decimals = decimals,
		Tags = tags,
	}
end

local function stateOf(ctx: MatchContext): TurfWarState?
	local state = ctx.State
	return if type(state) == "table" then state :: TurfWarState else nil
end

-- The judge taken by DetermineWinner (the score lock), or a fresh one from the context's coverage.
local function currentJudge(ctx: MatchContext): Judge
	local state = stateOf(ctx)
	local judged = if state ~= nil then state.Judge else nil
	if judged ~= nil then
		return judged
	end
	return judgeCoverage(ctx:GetTurfCoverage())
end

local function judgeData(judge: Judge): { [string]: any }
	return {
		TotalScoreableCells = judge.TotalScoreableCells,
		NeutralCells = judge.NeutralCells,
		TeamCells = table.clone(judge.TeamCells),
		TurfPercents = { judge.Fractions[1] * 100, judge.Fractions[2] * 100 },
		Margin = judge.Margin,
		Decimals = judge.Decimals,
		Tags = table.clone(judge.Tags),
	}
end

------------------------------------------------------------------------------------------------
-- Definition
------------------------------------------------------------------------------------------------

local TurfWarMode: Match.ModeDefinition = {
	Id = MODE_ID,
	DisplayName = if catalogEntry then catalogEntry.DisplayName else "Turf War",
	Description = if catalogEntry then catalogEntry.Description else "Ink the most ground before time runs out.",
	TeamType = "Teams",
	TeamCount = #TEAM_IDS,
	MinPlayers = 1, -- 4v4 target; 1 lets a lone tester (and bot fill) start a match
	MaxPlayers = 8,
	Duration = MatchConfig.DefaultMatchDuration, -- 180 s (INKWAVE 3:00)
	ScoreLimit = nil,
	FinalPhaseDuration = MatchConfig.DefaultFinalPhaseDuration, -- final ten seconds
	AllowOvertime = false,
	HideScoreDuringMatch = true,
	UsesTurf = true,
	UsesObjectives = false,
	RespawnRules = {
		Enabled = true,
		Delay = PlayerConfig.Respawn.Time,
		SpawnProtection = PlayerConfig.Respawn.SpawnProtection,
		SuperJumpOnRespawn = true,
	},
	SpawnRules = { Strategy = "TeamBase", DropHeight = PlayerConfig.Respawn.DropHeight },
	WeaponRules = { Mode = "Loadout", AllowSubWeapons = true, AllowSpecials = true },

	CreateState = function(_ctx: MatchContext): any
		local initial: TurfWarState = { Judge = nil }
		return initial
	end,

	-- Turf needs no bookkeeping while the match runs: paint, K/D/A and turf points are tracked by
	-- PaintService/MatchService, and the coverage is only judged once it is frozen.
	OnMatchStarted = function(_ctx: MatchContext) end,

	OnPlayerJoined = function(_ctx: MatchContext, _combatant: Combatant) end,

	OnPlayerLeft = function(_ctx: MatchContext, _combatant: Combatant) end,

	OnPlayerKilled = function(_ctx: MatchContext, _event: EliminationEvent) end,

	OnPlayerRespawned = function(_ctx: MatchContext, _combatant: Combatant) end,

	OnObjectiveEvent = function(_ctx: MatchContext, _event: Match.ObjectiveEvent) end,

	Update = function(_ctx: MatchContext, _dt: number) end,

	-- Turf War always plays the full clock (no score limit, even if a lobby sets one).
	CheckEndCondition = function(_ctx: MatchContext): string?
		return nil
	end,

	ShouldEnterOvertime = function(_ctx: MatchContext): boolean
		return false
	end,

	DetermineWinner = function(ctx: MatchContext): WinnerResult
		local judge = judgeCoverage(ctx:GetTurfCoverage())
		local state = stateOf(ctx)
		if state ~= nil then
			state.Judge = judge
		end
		local alpha, bravo = judge.TeamCells[1], judge.TeamCells[2]
		local winner: WinnerResult = if alpha == bravo
			then { Kind = "Draw", Reason = REASON_DRAW }
			else { Kind = "Team", TeamId = if alpha > bravo then TEAM_IDS[1] else TEAM_IDS[2], Reason = REASON_WIN }
		log:Info(
			"match %s on %s judged: team 1 %d cells (%s%%) vs team 2 %d cells (%s%%) of %d -> %s",
			ctx.MatchId,
			ctx.MapId,
			alpha,
			percentText(judge.Fractions[1]),
			bravo,
			percentText(judge.Fractions[2]),
			judge.TotalScoreableCells,
			if winner.Kind == "Team" then "team " .. tostring(winner.TeamId) else "draw"
		)
		return winner
	end,

	BuildResults = function(ctx: MatchContext, winner: WinnerResult): MatchResults
		local judge = currentJudge(ctx)
		local teams: { Match.TeamResult } = {}
		for index, teamId in TEAM_IDS do
			local cells = judge.TeamCells[index]
			ctx:SetTeamScore(teamId, cells)
			table.insert(teams, { TeamId = teamId, Score = cells, TurfFraction = judge.Fractions[index] })
		end

		local rows = Awards.collectRows(ctx)
		local medals = Awards.compute(rows, winner, { TeamIds = TEAM_IDS, Mvp = Awards.MVP_TURF })
		local combatants: { Match.CombatantResult } = {}
		for _, row in rows do
			ctx:SetCombatantScore(row.CombatantId, row.TurfPoints)
			table.insert(combatants, {
				CombatantId = row.CombatantId,
				TeamId = row.TeamId,
				Score = row.TurfPoints,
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
			ModeData = judgeData(judge),
		}
	end,
}

return TurfWarMode
