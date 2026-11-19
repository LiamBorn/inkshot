--!strict
-- MatchEnd/MatchScore (match end build, helper A, 2026-10-09; reference/match_end/CONTRACT.md §3, PLAN.md §4.1):
-- the match score (100 x kills + 50 x assists + 300 x flags captured - 25 x deaths, never below 0: MatchEndConfig.Score,
-- decided D1), the tie order (score, kills, deaths, assists, captures, CombatantId) and the ranking (Left rows dropped;
-- bots are rows like any other, D2).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MatchEndConfig = require(ReplicatedStorage.Shared.Config.MatchEndConfig)
local MatchScore = require(ReplicatedStorage.Shared.Modes.MatchScore)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

type Ranked = MatchScore.Ranked

local function row(id: number, kills: number, deaths: number, assists: number, captures: number?, left: boolean?): Ranked
	return { CombatantId = id, Kills = kills, Deaths = deaths, Assists = assists, Captures = captures or 0, Left = left }
end

local function idsOf(ranked: { Ranked }): { number }
	local ids: { number } = {}
	for _, entry in ranked do
		table.insert(ids, entry.CombatantId)
	end
	return ids
end

return function(t: TestKit.Context)
	t.describe("score", function()
		t.it("weighs 100 a kill, 50 an assist, 300 a flag captured and -25 a death (MatchEndConfig.Score, D1)", function()
			t.expect(MatchEndConfig.Score).toEqual({ Kill = 100, Assist = 50, Capture = 300, Death = -25, Floor = 0 })
			t.expect(MatchScore.score({ Kills = 1 })).toBe(100)
			t.expect(MatchScore.score({ Assists = 1 })).toBe(50)
			t.expect(MatchScore.score({ Captures = 1 })).toBe(300)
			t.expect(MatchScore.score({ Kills = 1, Deaths = 1 })).toBe(75)
			-- PLAN.md §4.1's example table
			t.expect(MatchScore.score({ Kills = 20, Assists = 5, Captures = 0, Deaths = 12 })).toBe(1950)
			t.expect(MatchScore.score({ Kills = 14, Assists = 10, Captures = 2, Deaths = 6 })).toBe(2350)
			t.expect(MatchScore.score({ Kills = 22, Assists = 2, Captures = 0, Deaths = 20 })).toBe(1800)
		end)

		t.it("never goes below the floor; missing, negative or broken stats count 0", function()
			t.expect(MatchScore.score({ Deaths = 10 })).toBe(0)
			t.expect(MatchScore.score({ Kills = 1, Deaths = 5 })).toBe(0)
			t.expect(MatchScore.score({})).toBe(0)
			t.expect(MatchScore.score({ Kills = 0 / 0, Assists = math.huge, Deaths = -3 })).toBe(0)
			t.expect(MatchScore.score(nil :: any)).toBe(0)
		end)

		t.it("takes other weights (a missing field keeps the config's) and always gives a whole number", function()
			local weights = { Kill = 10, Assist = 5, Capture = 30, Death = -2, Floor = 0 }
			t.expect(MatchScore.score({ Kills = 3, Deaths = 1 }, weights)).toBe(28)
			t.expect(MatchScore.score({ Kills = 1 }, { Kill = 2.4 } :: any)).toBe(2)
			t.expect(MatchScore.score({ Kills = 1 }, { Kill = 2.5 } :: any)).toBe(3)
			t.expect(MatchScore.score({ Assists = 1 }, { Kill = 1 } :: any)).toBe(50) -- Assist from the config
			t.expect(MatchScore.score({ Deaths = 4 }, { Floor = -50 } :: any)).toBe(-50)
		end)
	end)

	t.describe("tie order", function()
		t.it("ranks the higher score first", function()
			t.expect(MatchScore.better(row(2, 3, 0, 0), row(1, 2, 0, 1))).toBe(true) -- 300 vs 250
		end)

		t.it("then more kills", function()
			-- both 300: three splats against two splats and two assists
			local a, b = row(9, 3, 0, 0), row(1, 2, 0, 2)
			t.expect(MatchScore.score(a)).toBe(MatchScore.score(b))
			t.expect(MatchScore.better(a, b)).toBe(true)
			t.expect(MatchScore.better(b, a)).toBe(false)
		end)

		t.it("then fewer deaths", function()
			-- both 200 with two splats: no deaths against two deaths and one assist
			local a, b = row(9, 2, 0, 0), row(1, 2, 2, 1)
			t.expect(MatchScore.score(a)).toBe(MatchScore.score(b))
			t.expect(MatchScore.better(a, b)).toBe(true)
		end)

		t.it("then more assists", function()
			-- both 300 with no splats or deaths: six assists against one flag
			local a, b = row(9, 0, 0, 6, 0), row(1, 0, 0, 0, 1)
			t.expect(MatchScore.score(a)).toBe(MatchScore.score(b))
			t.expect(MatchScore.better(a, b)).toBe(true)
		end)

		t.it("then more flags captured (equal scores given, e.g. other weights)", function()
			local a: Ranked = { CombatantId = 9, Kills = 1, Deaths = 0, Assists = 0, Captures = 1, Score = 100 }
			local b: Ranked = { CombatantId = 1, Kills = 1, Deaths = 0, Assists = 0, Captures = 0, Score = 100 }
			t.expect(MatchScore.better(a, b)).toBe(true)
			t.expect(MatchScore.better(b, a)).toBe(false)
		end)

		t.it("then the lower CombatantId; never true both ways", function()
			local a, b = row(3, 1, 1, 1), row(7, 1, 1, 1)
			t.expect(MatchScore.better(a, b)).toBe(true)
			t.expect(MatchScore.better(b, a)).toBe(false)
			t.expect(MatchScore.better(a, a)).toBe(false)
		end)
	end)

	t.describe("rank", function()
		t.it("returns a sorted copy with Score filled in and leaves the rows alone", function()
			local rows = { row(1, 1, 0, 0), row(2, 5, 1, 2), row(3, 0, 4, 0) }
			local ranked = MatchScore.rank(rows)
			t.expect(idsOf(ranked)).toEqual({ 2, 1, 3 })
			t.expect(ranked[1].Score).toBe(575)
			t.expect(ranked[2].Score).toBe(100)
			t.expect(ranked[3].Score).toBe(0)
			t.expect(rows[2].Score).toBeNil()
			t.expect(ranked[1] == rows[2]).toBe(false)
		end)

		t.it("drops rows with Left = true; everyone else is ranked, bots included (D2)", function()
			local rows = {
				row(1, 2, 0, 0),
				row(2, 30, 0, 0, 0, true), -- left the server: never ranked
				row(-5, 4, 0, 0), -- a bot row is a row like any other
				row(3, 0, 0, 0, 0, false),
			}
			t.expect(idsOf(MatchScore.rank(rows))).toEqual({ -5, 1, 3 })
		end)

		t.it("gives the same order whatever order the rows come in", function()
			local a = { row(4, 2, 1, 0), row(1, 2, 1, 0), row(9, 1, 0, 2), row(2, 0, 0, 0), row(6, 2, 2, 1) }
			local b = { a[5], a[3], a[1], a[4], a[2] }
			t.expect(idsOf(MatchScore.rank(a))).toEqual(idsOf(MatchScore.rank(b)))
			-- 6 and 9 both 200 (6 has more kills), 1 and 4 both 175 (the lower id), then 2 at 0
			t.expect(idsOf(MatchScore.rank(a))).toEqual({ 6, 9, 1, 4, 2 })
		end)

		t.it("uses the weights it is given", function()
			local rows = { row(1, 3, 0, 0), row(2, 0, 0, 0, 1) }
			-- default weights: three splats and one flag are both 300, so more kills decides
			t.expect(idsOf(MatchScore.rank(rows))).toEqual({ 1, 2 })
			local flagHeavy = { Kill = 100, Assist = 50, Capture = 500, Death = -25, Floor = 0 }
			local ranked = MatchScore.rank(rows, flagHeavy)
			t.expect(idsOf(ranked)).toEqual({ 2, 1 })
			t.expect(ranked[1].Score).toBe(500)
		end)
	end)

	t.describe("mvp", function()
		t.it("is rank 1 when it scored, else nobody", function()
			t.expect(MatchScore.mvp(MatchScore.rank({ row(1, 0, 0, 1), row(2, 0, 3, 0) }))).toBe(1)
			t.expect(MatchScore.mvp(MatchScore.rank({ row(1, 0, 1, 0), row(2, 0, 0, 0) }))).toBeNil()
			t.expect(MatchScore.mvp(MatchScore.rank({ row(1, 4, 0, 0, 0, true) }))).toBeNil()
			t.expect(MatchScore.mvp({})).toBeNil()
		end)
	end)
end
