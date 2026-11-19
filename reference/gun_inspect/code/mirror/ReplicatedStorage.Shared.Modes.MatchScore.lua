--!strict
--[[
	MatchScore — the round's match score and ranking for the match-end show (reference/match_end/PLAN.md §4.1,
	CONTRACT.md §3): who is the MVP (part 1) and who stands in the top-5 line-up (part 3).

	  score = Kill x kills + Assist x assists + Capture x flags captured + Death x deaths   (whole, never below Floor)

	The weights are Shared/Config/MatchEndConfig.Score (decided D1: 100 / 50 / 300 / -25, Floor 0); flags captured
	are Capture the Flag's ModeData.Players[i].Captures (0 in the other modes).
	Ties, the same order on the server and every client: higher score, then more kills, fewer deaths, more
	assists, more captures, then the lower CombatantId.
	Who is ranked (D2): every row of the round, both teams, bots too; rows with Left = true (players who left the
	server) are dropped. The MVP is rank 1 when their score is above 0 (nobody above 0: no MVP, part 1 is skipped).
	Pure: no services, no instances.

		MatchScore.score(stats, weights?) -> number         -- weights: MatchEndConfig.Score when nil
		MatchScore.better(a, b) -> boolean                  -- a ranks above b
		MatchScore.rank(rows, weights?) -> { Ranked }       -- a sorted copy with Score filled in, Left rows dropped
		MatchScore.mvp(ranked) -> number?                   -- rank 1's CombatantId when its Score > 0

	Owner: match end build, helper A, 2026-10-09 (CONTRACT.md §3).
]]

local MatchEndConfig = require(script.Parent.Parent.Config.MatchEndConfig)

export type Weights = {
	Kill: number,
	Assist: number,
	Capture: number,
	Death: number, -- negative: deaths take points away
	Floor: number, -- the lowest score
}

export type Stats = {
	Kills: number?,
	Assists: number?,
	Deaths: number?,
	Captures: number?,
}

export type Ranked = {
	CombatantId: number,
	Kills: number,
	Deaths: number,
	Assists: number,
	Captures: number,
	Left: boolean?,
	Score: number?,
}

local MatchScore = {}

-- A finite number >= 0, else 0 (broken stats never reach the score).
local function count(value: any): number
	if type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge then
		return math.max(0, value)
	end
	return 0
end

local function finite(value: any, fallback: number): number
	if type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge then
		return value
	end
	return fallback
end

-- The weights to use: each field of `weights` when it is a finite number, else MatchEndConfig.Score's.
local function resolve(weights: any): Weights
	local defaults = MatchEndConfig.Score
	if type(weights) ~= "table" then
		return defaults :: any
	end
	return {
		Kill = finite(weights.Kill, defaults.Kill),
		Assist = finite(weights.Assist, defaults.Assist),
		Capture = finite(weights.Capture, defaults.Capture),
		Death = finite(weights.Death, defaults.Death),
		Floor = finite(weights.Floor, defaults.Floor),
	}
end

--[[
	The match score of one combatant: a whole number, never below the Floor. Missing or broken stats count 0.
]]
function MatchScore.score(stats: Stats, weights: Weights?): number
	local w = resolve(weights)
	local source: any = if type(stats) == "table" then stats else {}
	local raw = w.Kill * count(source.Kills)
		+ w.Assist * count(source.Assists)
		+ w.Capture * count(source.Captures)
		+ w.Death * count(source.Deaths)
	return math.max(w.Floor, math.floor(raw + 0.5))
end

local function scoreOf(row: Ranked): number
	local score = row.Score
	if type(score) == "number" and score == score then
		return score
	end
	return MatchScore.score(row :: any)
end

--[[
	True when `a` ranks above `b`: higher Score (computed with the default weights when a row has none), then more
	kills, fewer deaths, more assists, more captures, then the lower CombatantId. A strict order: never true both
	ways, so table.sort is stable across machines.
]]
function MatchScore.better(a: Ranked, b: Ranked): boolean
	local scoreA, scoreB = scoreOf(a), scoreOf(b)
	if scoreA ~= scoreB then
		return scoreA > scoreB
	end
	local killsA, killsB = count(a.Kills), count(b.Kills)
	if killsA ~= killsB then
		return killsA > killsB
	end
	local deathsA, deathsB = count(a.Deaths), count(b.Deaths)
	if deathsA ~= deathsB then
		return deathsA < deathsB
	end
	local assistsA, assistsB = count(a.Assists), count(b.Assists)
	if assistsA ~= assistsB then
		return assistsA > assistsB
	end
	local capturesA, capturesB = count(a.Captures), count(b.Captures)
	if capturesA ~= capturesB then
		return capturesA > capturesB
	end
	return a.CombatantId < b.CombatantId
end

--[[
	A sorted copy of `rows` (best first) with every row's Score filled in from `weights`; rows with Left = true are
	dropped. The rows themselves are not changed (each result is a shallow copy).
]]
function MatchScore.rank(rows: { Ranked }, weights: Weights?): { Ranked }
	local w = resolve(weights)
	local ranked: { Ranked } = {}
	for _, row in rows do
		if type(row) == "table" and row.Left ~= true and type(row.CombatantId) == "number" then
			local copy = table.clone(row)
			copy.Score = MatchScore.score(row :: any, w)
			table.insert(ranked, copy)
		end
	end
	table.sort(ranked, MatchScore.better)
	return ranked
end

-- The MVP of a ranked list (MatchScore.rank): rank 1's CombatantId when its score is above 0, else nil.
function MatchScore.mvp(ranked: { Ranked }): number?
	local first = ranked[1]
	if first == nil or scoreOf(first) <= 0 then
		return nil
	end
	return first.CombatantId
end

return table.freeze(MatchScore)
