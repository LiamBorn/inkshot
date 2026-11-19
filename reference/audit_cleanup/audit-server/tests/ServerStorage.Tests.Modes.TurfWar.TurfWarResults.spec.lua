--!strict
-- BuildResults: the MatchResults shape (teams with turf fractions, every combatant with personal
-- turf points, K/D/A and medals), the revealed scores, and MatchService's own validation.

local ServerScriptService = game:GetService("ServerScriptService")

local MatchResults = require(ServerScriptService.Server.Services.MatchService.MatchResults)
local TurfWarMode = require(ServerScriptService.Server.Modes.TurfWarMode)
local TurfWarFakes = require(script.Parent.Support.TurfWarFakes)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local TOTAL = 24192

-- A 4v4 on SpecArena's scoreable total: Alpha 6000 cells, Bravo 5000, the rest neutral.
local function playedMatch(): TurfWarFakes.FakeContext
	local fake = TurfWarFakes.context(TurfWarMode, TurfWarFakes.lobby(), { MatchId = "m-42", Elapsed = 180 })
	fake:SetCoverage(TOTAL, { [0] = TOTAL - 11000, [1] = 6000, [2] = 5000 })
	local turf = { 420.6875, 380.25, 300, 12.5, 250, 199.4375, 88, 0 }
	for id = 1, 8 do
		fake:SetStats(id, { TurfPoints = turf[id], Kills = id % 4, Deaths = (id + 1) % 3, Assists = id % 2 })
	end
	return fake
end

return function(t: TestKit.Context)
	t.it("returns the match identity, the winner it is given and the time played", function()
		local fake = playedMatch()
		local winner, results = TurfWarFakes.finish(TurfWarMode, fake)
		t.expect(results.MatchId).toBe("m-42")
		t.expect(results.ModeId).toBe("TurfWar")
		t.expect(results.MapId).toBe("SpecArena")
		t.expect(results.DurationPlayed).toBe(180)
		t.expect(results.Winner).toBe(winner)
		t.expect(winner).toEqual({ Kind = "Team", TeamId = 1, Reason = "Most turf" })
	end)

	t.it("lists both teams with their judged cells as the score and the scoreable fraction", function()
		local _, results = TurfWarFakes.finish(TurfWarMode, playedMatch())
		t.expect(results.Teams).toEqual({
			{ TeamId = 1, Score = 6000, TurfFraction = 6000 / TOTAL },
			{ TeamId = 2, Score = 5000, TurfFraction = 5000 / TOTAL },
		})
	end)

	t.it("lists every combatant in id order with rounded turf points as the score, K/D/A and medals", function()
		local _, results = TurfWarFakes.finish(TurfWarMode, playedMatch())
		t.expect(#results.Combatants).toBe(8)
		local expectedTurf = { 421, 380, 300, 13, 250, 199, 88, 0 }
		for index, entry in results.Combatants do
			t.expect(entry.CombatantId).toBe(index)
			t.expect(entry.TeamId).toBe(if index % 2 == 1 then 1 else 2)
			t.expect(entry.TurfPoints).toBe(expectedTurf[index])
			t.expect(entry.Score).toBe(entry.TurfPoints)
			t.expect(entry.Kills).toBe(index % 4)
			t.expect(entry.Deaths).toBe((index + 1) % 3)
			t.expect(entry.Assists).toBe(index % 2)
			t.expect(type(entry.Medals)).toBe("table")
			for _, medal in entry.Medals do
				t.expect(type(medal)).toBe("string")
			end
		end
		t.expect(results.Combatants[1]).toEqual({
			CombatantId = 1,
			TeamId = 1,
			Score = 421,
			Kills = 1,
			Deaths = 2,
			Assists = 1,
			TurfPoints = 421,
			Medals = { "TurfKing" },
		})
		-- #3 (300 p, 3 splats, 1 death) beats the Turf King's all-round score on the winning team.
		t.expect(results.Combatants[3].Medals).toEqual({ "MVP", "TopSplatter" })
	end)

	t.it("rounds turf points like INKWAVE's results and zeroes broken stats", function()
		local roster = { TurfWarFakes.combatant(1, 1), TurfWarFakes.combatant(2, 2), TurfWarFakes.combatant(3, 1) }
		local fake = TurfWarFakes.context(TurfWarMode, roster)
		fake:SetCoverage(100, { [1] = 10, [2] = 5 })
		fake:SetStats(1, { TurfPoints = 12.5, Kills = 2, Deaths = 1, Assists = 0 })
		fake:SetStats(2, { TurfPoints = 12.4375, Kills = 0 / 0, Deaths = -1, Assists = math.huge })
		fake:SetStats(3, { TurfPoints = 0 / 0 })
		local _, results = TurfWarFakes.finish(TurfWarMode, fake)
		t.expect(results.Combatants[1].TurfPoints).toBe(13)
		t.expect(results.Combatants[2].TurfPoints).toBe(12)
		t.expect(results.Combatants[2].Kills).toBe(0)
		t.expect(results.Combatants[2].Deaths).toBe(0)
		t.expect(results.Combatants[2].Assists).toBe(0)
		t.expect(results.Combatants[3].TurfPoints).toBe(0)
	end)

	t.it("publishes the judged cells and personal points as the scores revealed at Results", function()
		local fake = playedMatch()
		TurfWarFakes.finish(TurfWarMode, fake)
		t.expect(fake.TeamScores).toEqual({ [1] = 6000, [2] = 5000 })
		t.expect(fake.CombatantScores).toEqual({ [1] = 421, [2] = 380, [3] = 300, [4] = 13, [5] = 250, [6] = 199, [7] = 88, [8] = 0 })
	end)

	t.it("passes MatchService's winner and results validation unchanged", function()
		local fake = playedMatch()
		local winner, results = TurfWarFakes.finish(TurfWarMode, fake)
		local known: { [number]: boolean } = {}
		for id = 1, 8 do
			known[id] = true
		end
		local validWinner, winnerProblem = MatchResults.ValidateWinner(winner, "Teams", 2, known)
		t.expect(winnerProblem).toBeNil()
		t.expect(validWinner).toEqual(winner)
		local sanitized, problem = MatchResults.Sanitize(results, winner, {
			MatchId = "m-42",
			ModeId = "TurfWar",
			MapId = "SpecArena",
			DurationPlayed = 180,
			TeamType = "Teams",
			TeamCount = 2,
			Combatants = fake.Context:GetCombatants(),
			KnownIds = known,
			TeamScores = {},
			CombatantScores = {},
			Stats = {},
		})
		t.expect(problem).toBeNil()
		t.expect(sanitized).never.toBeNil()
		if sanitized then
			t.expect(sanitized.Teams).toEqual(results.Teams)
			t.expect(sanitized.Combatants).toEqual(results.Combatants)
			t.expect(sanitized.ModeData).toBe(results.ModeData)
		end
	end)

	t.it("still builds valid results for an empty roster and for a draw", function()
		local fake = TurfWarFakes.context(TurfWarMode, {})
		fake:SetCoverage(1000, { [1] = 100, [2] = 100 })
		local winner, results = TurfWarFakes.finish(TurfWarMode, fake)
		t.expect(winner).toEqual({ Kind = "Draw", Reason = "Tie" })
		t.expect(results.Combatants).toEqual({})
		t.expect(results.Teams).toEqual({
			{ TeamId = 1, Score = 100, TurfFraction = 0.1 },
			{ TeamId = 2, Score = 100, TurfFraction = 0.1 },
		})
		local sanitized = MatchResults.Sanitize(results, winner, {
			MatchId = "match-turf",
			ModeId = "TurfWar",
			MapId = "SpecArena",
			DurationPlayed = 180,
			TeamType = "Teams",
			TeamCount = 2,
			Combatants = {},
			KnownIds = {},
			TeamScores = {},
			CombatantScores = {},
			Stats = {},
		})
		t.expect(sanitized).never.toBeNil()
	end)
end
