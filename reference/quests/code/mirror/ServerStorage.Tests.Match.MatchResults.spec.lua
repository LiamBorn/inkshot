--!strict
-- MatchResults: winner validation, results sanitising and the default (failed-mode) results.

local ServerScriptService = game:GetService("ServerScriptService")

local MatchResults = require(ServerScriptService.Server.Services.MatchService.MatchResults)
local MatchFakes = require(script.Parent.Support.MatchFakes)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local function input(): MatchResults.ResultsInput
	local c1, c2 = MatchFakes.combatant(1), MatchFakes.combatant(2)
	c1.TeamId = 1
	c2.TeamId = 2
	return {
		MatchId = "m-1",
		ModeId = "Dummy",
		MapId = "TestArena",
		DurationPlayed = 42.5,
		TeamType = "Teams",
		TeamCount = 2,
		Combatants = { c1, c2 },
		KnownIds = { [1] = true, [2] = true, [3] = true },
		TeamScores = { [1] = 4 },
		CombatantScores = { [2] = 7 },
		Stats = { [1] = { Kills = 3, Deaths = 1, Assists = 2, TurfPoints = 55 } },
	}
end

return function(t: TestKit.Context)
	t.describe("ValidateWinner", function()
		local known = { [1] = true, [5] = true }

		t.it("accepts well-formed team, combatant and draw results", function()
			t.expect((MatchResults.ValidateWinner({ Kind = "Team", TeamId = 2, Reason = "Most turf" }, "Teams", 2, known))).toEqual(
				{ Kind = "Team", TeamId = 2, Reason = "Most turf" }
			)
			t.expect((MatchResults.ValidateWinner({ Kind = "Combatant", CombatantId = 5, Reason = "Ladder" }, "FreeForAll", 0, known))).toEqual(
				{ Kind = "Combatant", CombatantId = 5, Reason = "Ladder" }
			)
			t.expect((MatchResults.ValidateWinner({ Kind = "Draw", TeamId = 1, Reason = "Tie" }, "Teams", 2, known))).toEqual(
				{ Kind = "Draw", Reason = "Tie" }
			)
		end)

		t.it("truncates very long reasons", function()
			local winner = MatchResults.ValidateWinner({ Kind = "Draw", Reason = string.rep("x", 500) }, "Teams", 2, known)
			t.expect(winner).never.toBeNil()
			if winner then
				t.expect(#winner.Reason).toBe(64)
			end
		end)

		t.it("rejects malformed winners", function()
			local cases: { { any } } = {
				{ "Team 1", "WinnerResult must be a table" },
				{ { Kind = "Team", TeamId = 1 }, "Reason must be a non-empty string" },
				{ { Kind = "Victory", Reason = "x" }, 'Kind must be "Team", "Combatant" or "Draw"' },
				{ { Kind = "Team", TeamId = 3, Reason = "x" }, "TeamId must be 1..2" },
				{ { Kind = "Team", TeamId = 1.5, Reason = "x" }, "TeamId must be 1..2" },
				{ { Kind = "Combatant", CombatantId = 9, Reason = "x" }, "must be a combatant of this match" },
			}
			for _, case in cases do
				local winner, problem = MatchResults.ValidateWinner(case[1], "Teams", 2, known)
				t.expect(winner).toBeNil()
				t.expect(problem).toContain(case[2])
			end
			local winner, problem = MatchResults.ValidateWinner({ Kind = "Team", TeamId = 1, Reason = "x" }, "FreeForAll", 0, known)
			t.expect(winner).toBeNil()
			t.expect(problem).toContain("a free-for-all match cannot have a Team winner")
		end)
	end)

	t.describe("Sanitize", function()
		t.it("keeps the mode's tables but forces MatchService's identity fields and winner", function()
			local winner = MatchResults.Draw("Tie")
			local raw: any = {
				MatchId = "forged",
				ModeId = "Other",
				MapId = "Elsewhere",
				DurationPlayed = 999,
				Winner = { Kind = "Team", TeamId = 1, Reason = "Forged" },
				Teams = { { TeamId = 1, Score = 3, TurfFraction = 0.4 } },
				Combatants = {
					{ CombatantId = 1, TeamId = 1, Score = 3, Kills = 1, Deaths = 0, Assists = 0, TurfPoints = 12, Medals = { "TurfKing" } } :: any,
					-- no Medals: defaults to {}
					{ CombatantId = 2, TeamId = 2, Score = 0, Kills = 0, Deaths = 1, Assists = 0, TurfPoints = 0 } :: any,
				},
				ModeData = { Coverage = { 0.4, 0.3 } },
			}
			local results, problem = MatchResults.Sanitize(raw, winner, input())
			t.expect(problem).toBeNil()
			assert(results, "results expected")
			t.expect(results.MatchId).toBe("m-1")
			t.expect(results.ModeId).toBe("Dummy")
			t.expect(results.MapId).toBe("TestArena")
			t.expect(results.DurationPlayed).toBe(42.5)
			t.expect(results.Winner).toBe(winner)
			t.expect(results.Teams).toEqual({ { TeamId = 1, Score = 3, TurfFraction = 0.4 } })
			t.expect(results.Combatants[1].Medals).toEqual({ "TurfKing" })
			t.expect(results.Combatants[2].Medals).toEqual({})
			t.expect(results.ModeData).toEqual({ Coverage = { 0.4, 0.3 } })
		end)

		t.it("rejects malformed results", function()
			local winner = MatchResults.Draw("Tie")
			local good = { CombatantId = 1, TeamId = 1, Score = 0, Kills = 0, Deaths = 0, Assists = 0, TurfPoints = 0 }
			local function with(field: string, value: any): any
				local entry = table.clone(good) :: any
				entry[field] = value
				return entry
			end
			local cases: { { any } } = {
				{ "results", "MatchResults must be a table" },
				{ { Teams = { [2] = {} }, Combatants = {} }, "MatchResults.Teams must be an array" },
				{ { Teams = {}, Combatants = "none" }, "MatchResults.Combatants must be an array" },
				{ { Teams = {}, Combatants = {}, ModeData = 5 }, "ModeData must be a table" },
				{ { Teams = { { TeamId = -1, Score = 0 } }, Combatants = {} }, "Teams[1].TeamId" },
				{ { Teams = { { TeamId = 1, Score = 0 / 0 } }, Combatants = {} }, "Teams[1].Score must be a finite number" },
				{ { Teams = { { TeamId = 1, Score = 1, TurfFraction = 1.5 } }, Combatants = {} }, "TurfFraction must be nil or within 0..1" },
				{ { Teams = {}, Combatants = { with("Kills", math.huge) } }, "Combatants[1].Kills must be a finite number" },
				{ { Teams = {}, Combatants = { with("CombatantId", "1") } }, "Combatants[1].CombatantId must be an integer" },
				{ { Teams = {}, Combatants = { with("Medals", { 5 }) } }, "Medals must be an array of strings" },
			}
			for _, case in cases do
				local results, problem = MatchResults.Sanitize(case[1], winner, input())
				t.expect(results).toBeNil()
				t.expect(problem).toContain(case[2])
			end
		end)
	end)

	t.describe("BuildDefault", function()
		t.it("builds mode-agnostic results from MatchService's own bookkeeping", function()
			local winner = MatchResults.Draw("Error")
			local results = MatchResults.BuildDefault(input(), winner)
			t.expect(results.MatchId).toBe("m-1")
			t.expect(results.Winner).toBe(winner)
			t.expect(results.DurationPlayed).toBe(42.5)
			t.expect(results.Teams).toEqual({ { TeamId = 1, Score = 4 }, { TeamId = 2, Score = 0 } })
			t.expect(results.Combatants).toEqual({
				{ CombatantId = 1, TeamId = 1, Score = 0, Kills = 3, Deaths = 1, Assists = 2, TurfPoints = 55, Medals = {} },
				{ CombatantId = 2, TeamId = 2, Score = 7, Kills = 0, Deaths = 0, Assists = 0, TurfPoints = 0, Medals = {} },
			})
			t.expect(results.ModeData).toBeNil()
		end)

		t.it("has no team entries for free-for-all", function()
			local data = input()
			data.TeamType = "FreeForAll"
			data.TeamCount = 0
			t.expect(MatchResults.BuildDefault(data, MatchResults.Draw("Error")).Teams).toEqual({})
		end)
	end)
end
