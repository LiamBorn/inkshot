--!strict
--[[
	Awards — the INKWAVE end-of-match medals and the per-combatant result rows they are computed
	from. Shared by every mode so results carry the same medal ids (MODE_API §6 Results conventions).

	Moved out of TurfWarMode (Chat 10) by Chat 15 with no behaviour change: Turf War calls
	`Awards.compute(rows, winner, { TeamIds = { 1, 2 } })`, which is exactly INKWAVE 53b9aa3
	src/ui/menu-art.js computeAwards on the rounded turf points (Reference/INKWAVE_Systems.md §4.5,
	rules table in handoffs/10-turf-war.md):
	  * TurfKing: most turf in the lobby (ties share it; nobody at 0).
	  * TopInker: best turf of each team without the Turf King (ties share it; not at 0).
	  * TopSplatter: most splats (ties share it; nobody at 0).
	  * Untouchable: every "active" player (>= 30 turf points or >= 1 splat) with 0 deaths, only while
	    1..3 of them managed it. Survivor: when no active player has 0 deaths, the UNIQUE active
	    player with the fewest deaths.
	  * PurePainter: top-3 turf (ties in id order, like INKWAVE's stable sort) with 0 splats and
	    more than 0 points.
	  * MVP: best `Turf·turf/maxTurf + Splats·splats/maxSplats − Deaths·deaths/maxDeaths
	    + Score·score/maxScore` (maxima over the lobby, each at least 1) among active members of the
	    winning side; a tie within 1e-9 goes to more turf, then the lower id. INKWAVE's weights are
	    MVP_TURF (Turf 1, Splats 0.55, Deaths 0.3, Score 0).

	Generalisations for the other modes (Chat 15 decisions, documented in handoffs/15-modes.md):
	  * `TeamIds` lists the teams (TopInker per team; the draw MVP). An empty list = free-for-all:
	    no TopInker, and on a draw every combatant competes for MVP.
	  * A `Combatant` winner makes only that combatant MVP-eligible (free-for-all, Gun Game).
	  * Kill modes rank the MVP with MVP_SPLATS (splats first), objective modes with MVP_OBJECTIVE
	    (the mode's own score first: captures, ladder steps). A row's `Score` feeds that term.
	Owner: Chat 15 (moved from Chat 10's TurfWarMode).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Match = require(ReplicatedStorage.Shared.Types.Match)

type MatchContext = Match.MatchContext
type WinnerResult = Match.WinnerResult

export type Row = {
	CombatantId: number,
	TeamId: number,
	TurfPoints: number, -- whole points (INKWAVE rounds the inked area)
	Kills: number,
	Deaths: number,
	Assists: number,
	Score: number?, -- the mode's own per-combatant number (MVP `Score` term); nil = 0
}

export type MvpWeights = {
	Turf: number,
	Splats: number,
	Deaths: number,
	Score: number,
}

export type Options = {
	TeamIds: { number }?, -- nil = { 1, 2 }; {} = free-for-all
	Mvp: MvpWeights?, -- nil = MVP_TURF (INKWAVE)
}

local Awards = {}

-- INKWAVE computeAwards constants (turf points / counts).
Awards.RULES = table.freeze({
	ActiveTurfPoints = 30, -- an "active" player inked at least this much or splatted someone
	MaxUntouchables = 3, -- Untouchable only while 1..3 active players were never splatted
	PurePainterRanks = 3, -- Pure Painter: top-3 turf without a splat
	MvpEpsilon = 1e-9,
})

-- Medal ids understood by the HUD (handoffs/14-hud.md), in INKWAVE's display order.
Awards.MEDAL_ORDER = table.freeze({ "MVP", "TurfKing", "TopSplatter", "TopInker", "Untouchable", "Survivor", "PurePainter" })

-- INKWAVE: turf first (Turf War).
Awards.MVP_TURF = table.freeze({ Turf = 1, Splats = 0.55, Deaths = 0.3, Score = 0 }) :: MvpWeights
-- Kill modes (Team Deathmatch, Free-for-all, Duels): INKWAVE's weights with turf and splats swapped.
Awards.MVP_SPLATS = table.freeze({ Turf = 0.55, Splats = 1, Deaths = 0.3, Score = 0 }) :: MvpWeights
-- Objective modes (Capture the Flag, Gun Game): the mode's score first, then splats, then turf.
Awards.MVP_OBJECTIVE = table.freeze({ Turf = 0.3, Splats = 0.55, Deaths = 0.3, Score = 1 }) :: MvpWeights

local DEFAULT_TEAMS = table.freeze({ 1, 2 })

------------------------------------------------------------------------------------------------
-- Rows
------------------------------------------------------------------------------------------------

-- A finite number >= 0, else 0 (broken stats never reach the results).
function Awards.count(value: any): number
	if type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge then
		return math.max(0, value)
	end
	return 0
end

-- INKWAVE shows and rewards whole points (Math.round of the inked area).
function Awards.roundPoints(points: number): number
	return math.floor(points + 0.5)
end

--[[
	One row per present combatant (ctx:GetCombatants(), id order): whole turf points and K/D/A from
	MatchService's stats. `Score` is left nil for the mode to fill.
]]
function Awards.collectRows(ctx: MatchContext): { Row }
	local rows: { Row } = {}
	for _, combatant in ctx:GetCombatants() do
		local id = combatant.Id
		table.insert(rows, {
			CombatantId = id,
			TeamId = combatant.TeamId,
			TurfPoints = Awards.roundPoints(Awards.count(ctx:GetStat(id, "TurfPoints"))),
			Kills = Awards.count(ctx:GetStat(id, "Kills")),
			Deaths = Awards.count(ctx:GetStat(id, "Deaths")),
			Assists = Awards.count(ctx:GetStat(id, "Assists")),
			Score = nil,
		})
	end
	return rows
end

------------------------------------------------------------------------------------------------
-- Medals
------------------------------------------------------------------------------------------------

-- Whose all-round score competes for MVP: the winning team / combatant; on a draw both teams (no
-- losing team; INKWAVE never draws), or everyone in free-for-all.
local function mvpEligible(row: Row, winner: WinnerResult, teamIds: { number }): boolean
	if winner.Kind == "Team" then
		return row.TeamId == winner.TeamId
	elseif winner.Kind == "Combatant" then
		return row.CombatantId == winner.CombatantId
	end
	if #teamIds == 0 then
		return true
	end
	return table.find(teamIds, row.TeamId) ~= nil
end

local function scoreOf(row: Row): number
	return Awards.count(row.Score)
end

--[[
	CombatantId -> medal ids (MEDAL_ORDER), following INKWAVE computeAwards on the final stats.
]]
function Awards.compute(rows: { Row }, winner: WinnerResult, options: Options?): { [number]: { string } }
	local opts: Options = options or {}
	local teamIds: { number } = opts.TeamIds or DEFAULT_TEAMS
	local weights: MvpWeights = opts.Mvp or Awards.MVP_TURF
	local rules = Awards.RULES

	local granted: { [number]: { [string]: boolean } } = {}
	for _, row in rows do
		granted[row.CombatantId] = {}
	end
	local function give(row: Row, medal: string)
		granted[row.CombatantId][medal] = true
	end

	local maxTurf, maxSplats, maxDeaths, maxScore = 0, 0, 0, 0
	for _, row in rows do
		maxTurf = math.max(maxTurf, row.TurfPoints)
		maxSplats = math.max(maxSplats, row.Kills)
		maxDeaths = math.max(maxDeaths, row.Deaths)
		maxScore = math.max(maxScore, scoreOf(row))
	end

	-- Turf King: most turf in the lobby; ties share the crown.
	local crownedTeams: { [number]: boolean } = {}
	if maxTurf > 0 then
		for _, row in rows do
			if row.TurfPoints == maxTurf then
				give(row, "TurfKing")
				crownedTeams[row.TeamId] = true
			end
		end
	end

	-- Top Inker: the best painter of each team that does not hold the crown.
	for _, teamId in teamIds do
		if not crownedTeams[teamId] then
			local best = 0
			for _, row in rows do
				if row.TeamId == teamId then
					best = math.max(best, row.TurfPoints)
				end
			end
			if best > 0 then
				for _, row in rows do
					if row.TeamId == teamId and row.TurfPoints == best then
						give(row, "TopInker")
					end
				end
			end
		end
	end

	-- Top Splatter: most splats; ties share it.
	if maxSplats > 0 then
		for _, row in rows do
			if row.Kills == maxSplats then
				give(row, "TopSplatter")
			end
		end
	end

	-- Untouchable (only special while few managed it) / Survivor (the unique fewest deaths).
	local active: { Row } = {}
	for _, row in rows do
		if row.TurfPoints >= rules.ActiveTurfPoints or row.Kills > 0 then
			table.insert(active, row)
		end
	end
	local spotless: { Row } = {}
	for _, row in active do
		if row.Deaths == 0 then
			table.insert(spotless, row)
		end
	end
	if #spotless > 0 and #spotless <= rules.MaxUntouchables then
		for _, row in spotless do
			give(row, "Untouchable")
		end
	elseif #spotless == 0 and #active > 0 then
		local fewest = math.huge
		for _, row in active do
			fewest = math.min(fewest, row.Deaths)
		end
		local survivors: { Row } = {}
		for _, row in active do
			if row.Deaths == fewest then
				table.insert(survivors, row)
			end
		end
		if #survivors == 1 then
			give(survivors[1], "Survivor")
		end
	end

	-- Pure Painter: top-3 turf (ties in id order, like INKWAVE's stable sort) without a splat.
	local ranked = table.clone(rows)
	table.sort(ranked, function(a: Row, b: Row): boolean
		if a.TurfPoints ~= b.TurfPoints then
			return a.TurfPoints > b.TurfPoints
		end
		return a.CombatantId < b.CombatantId
	end)
	for index = 1, math.min(rules.PurePainterRanks, #ranked) do
		local row = ranked[index]
		if row.Kills == 0 and row.TurfPoints > 0 then
			give(row, "PurePainter")
		end
	end

	-- MVP: best normalised all-round score (maxima over the whole lobby); more turf breaks a tie.
	local turfScale, splatScale = math.max(1, maxTurf), math.max(1, maxSplats)
	local deathScale, scoreScale = math.max(1, maxDeaths), math.max(1, maxScore)
	local function allRound(row: Row): number
		local value = weights.Turf * row.TurfPoints / turfScale
			+ weights.Splats * row.Kills / splatScale
			- weights.Deaths * row.Deaths / deathScale
		if weights.Score ~= 0 then
			value += weights.Score * scoreOf(row) / scoreScale
		end
		return value
	end
	local mvp: Row? = nil
	local mvpScore = 0
	for _, row in rows do
		local contributed = row.TurfPoints > 0 or row.Kills > 0 or (weights.Score > 0 and scoreOf(row) > 0)
		if mvpEligible(row, winner, teamIds) and contributed then
			local score = allRound(row)
			local better = mvp == nil
				or score > mvpScore + rules.MvpEpsilon
				or (math.abs(score - mvpScore) < rules.MvpEpsilon and row.TurfPoints > (mvp :: Row).TurfPoints)
			if better then
				mvp, mvpScore = row, score
			end
		end
	end
	if mvp ~= nil then
		give(mvp, "MVP")
	end

	local medals: { [number]: { string } } = {}
	for _, row in rows do
		local list: { string } = {}
		local set = granted[row.CombatantId]
		for _, medal in Awards.MEDAL_ORDER do
			if set[medal] then
				table.insert(list, medal)
			end
		end
		medals[row.CombatantId] = list
	end
	return medals
end

return table.freeze(Awards)
