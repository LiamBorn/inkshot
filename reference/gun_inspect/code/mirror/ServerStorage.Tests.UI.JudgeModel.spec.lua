--!strict
-- Judge reveal: timeline, "??.?%", relative-split bars, winner stamp, the tie / two-decimal rule, team
-- scores for the team modes without turf, and the bar / splash / dim beats of the INKWAVE clip.

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local JudgeModel = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.ViewModels.JudgeModel)

local function data(a: number, b: number, winner: JudgeModel.WinnerSide): JudgeModel.JudgeData
	return { FractionA = a, FractionB = b, TeamA = 1, TeamB = 2, NameA = "Lime", NameB = "Magenta", Winner = winner }
end

local function results(a: number?, b: number?, winnerKind: string, winnerTeam: number?): any
	return {
		MatchId = "m",
		ModeId = "TurfWar",
		MapId = "TestArena",
		DurationPlayed = 180,
		Winner = { Kind = winnerKind, TeamId = winnerTeam, Reason = "" },
		Teams = { { TeamId = 1, Score = 0, TurfFraction = a }, { TeamId = 2, Score = 0, TurfFraction = b } },
		Combatants = {},
	}
end

local function teamName(teamId: number): string
	return if teamId == 1 then "Lime" else "Magenta"
end

return function(t: TestKit.Context)
	t.describe("tie display", function()
		t.it("uses one decimal when the percentages differ", function()
			local a, b, decimals = JudgeModel.formatPair(0.482, 0.352)
			t.expect(a).toBe("48.2%")
			t.expect(b).toBe("35.2%")
			t.expect(decimals).toBe(1)
		end)

		t.it("switches to two decimals when one decimal would print a tie", function()
			local a, b, decimals = JudgeModel.formatPair(0.48132, 0.48118)
			t.expect(decimals).toBe(2)
			t.expect(a).toBe("48.13%")
			t.expect(b).toBe("48.12%")
		end)

		t.it("keeps one decimal for an exact draw and stamps IT'S A TIE!", function()
			local a, b, decimals = JudgeModel.formatPair(0.4, 0.4)
			t.expect(decimals).toBe(1)
			t.expect(a).toBe(b)
			t.expect(JudgeModel.stampText(data(0.4, 0.4, "Draw"))).toBe("IT'S A TIE!")
		end)

		t.it("stamps the winning team's name", function()
			t.expect(JudgeModel.stampText(data(0.482, 0.352, "A"))).toBe("LIME WINS!")
			t.expect(JudgeModel.stampText(data(0.3, 0.5, "B"))).toBe("MAGENTA WINS!")
		end)
	end)

	t.describe("timeline", function()
		local match = data(0.482, 0.352, "A")

		t.it("opens with the JUDGING title only", function()
			local frame = JudgeModel.sample(0.5, match, 1)
			t.expect(frame.Phase).toBe("Title")
			t.expect(frame.ShowNumbers).toBe(false)
			t.expect(frame.BarA).toBe(0)
		end)

		t.it("grows both bars toward 43 % while the numbers shuffle", function()
			local frame = JudgeModel.sample(1.5, match, 1)
			t.expect(frame.Phase).toBe("Grow")
			t.expect(frame.BarA).toBeGreaterThan(0)
			t.expect(frame.BarA).toBeLessThanOrEqual(0.43)
			t.expect(frame.BarA).toBe(frame.BarB)
			t.expect(string.match(frame.TextA, "^%d+%.%d%%$")).never.toBeNil()
			local value = tonumber(string.match(frame.TextA, "^([%d%.]+)")) or 0
			t.expect(value).toBeGreaterThanOrEqual(10)
			t.expect(value).toBeLessThanOrEqual(70)
		end)

		t.it("hides the numbers behind ??.?% before the reveal", function()
			local frame = JudgeModel.sample(3.0, match, 1)
			t.expect(frame.Phase).toBe("Suspense")
			t.expect(frame.TextA).toBe("??.?%")
			t.expect(frame.TextB).toBe("??.?%")
			t.expect(frame.BarA).toBeCloseTo(0.43, 1e-3)
		end)

		t.it("reveals the relative split and the real percentages", function()
			local splitA, splitB = JudgeModel.split(0.482, 0.352)
			t.expect(splitA + splitB).toBeCloseTo(1, 1e-9)
			local frame = JudgeModel.sample(4.2, match, 1)
			t.expect(frame.Phase).toBe("Stamp")
			t.expect(frame.BarA).toBeCloseTo(splitA, 1e-3)
			t.expect(frame.BarB).toBeCloseTo(splitB, 1e-3)
			t.expect(frame.TextA).toBe("48.2%")
			t.expect(frame.TextB).toBe("35.2%")
			t.expect(frame.ShowStamp).toBe(true)
			t.expect(frame.StampText).toBe("LIME WINS!")
		end)

		t.it("overshoots right after the reveal", function()
			local splitA = JudgeModel.split(0.482, 0.352)
			local peak = 0
			for step = 0, 55 do
				local frame = JudgeModel.sample(3.45 + step / 100, match, 1)
				peak = math.max(peak, frame.BarA)
			end
			t.expect(peak).toBeGreaterThan(splitA)
		end)

		t.it("fades out after 5.1 s and finishes after the 0.6 s fade", function()
			local fading = JudgeModel.sample(5.4, match, 1)
			t.expect(fading.Phase).toBe("Done")
			t.expect(fading.Alpha).toBeLessThan(1)
			t.expect(fading.Finished).toBe(false)
			t.expect(JudgeModel.sample(5.75, match, 1).Finished).toBe(true)
			t.expect(JudgeModel.duration()).toBeCloseTo(5.7, 1e-9)
		end)

		t.it("is deterministic for a seed", function()
			t.expect(JudgeModel.sample(1.23, match, 7).TextA).toBe(JudgeModel.sample(1.23, match, 7).TextA)
		end)
	end)

	t.describe("fromResults", function()
		t.it("puts the viewer's team on the left and maps the winner", function()
			local judge = JudgeModel.fromResults(results(0.35, 0.48, "Team", 2), 2, teamName)
			t.expect(judge).never.toBeNil()
			if judge then
				t.expect(judge.TeamA).toBe(2)
				t.expect(judge.FractionA).toBe(0.48)
				t.expect(judge.NameA).toBe("Magenta")
				t.expect(judge.Winner).toBe("A")
			end
		end)

		t.it("reads a draw", function()
			local judge = JudgeModel.fromResults(results(0.4, 0.4, "Draw", nil), 1, teamName)
			t.expect(judge and judge.Winner).toBe("Draw")
		end)

		t.it("judges the team scores when the mode reports no turf", function()
			local scored = results(nil, nil, "Team", 2)
			scored.Teams[1].Score, scored.Teams[2].Score = 23, 30
			local judge = JudgeModel.fromResults(scored, 1, teamName)
			t.expect(judge).never.toBeNil()
			if judge then
				t.expect(judge.Kind).toBe("Score")
				t.expect(judge.ScoreA).toBe(23)
				t.expect(judge.ScoreB).toBe(30)
				t.expect(judge.FractionA).toBeCloseTo(23 / 53, 1e-9)
				t.expect(judge.Winner).toBe("B")
			end
		end)

		t.it("returns nil without two teams (free-for-all results)", function()
			local ffa = results(nil, nil, "Combatant", nil)
			ffa.Teams = {}
			t.expect(JudgeModel.fromResults(ffa, 0, teamName)).toBeNil()
		end)
	end)

	t.describe("team scores", function()
		local scores: JudgeModel.JudgeData = {
			Kind = "Score",
			FractionA = 23 / 53,
			FractionB = 30 / 53,
			ScoreA = 23,
			ScoreB = 30,
			TeamA = 1,
			TeamB = 2,
			NameA = "Lime",
			NameB = "Magenta",
			Winner = "B",
		}

		-- (Chat 43) score modes race with the drumroll instead of the turf shuffle (Hud/ResultsTimeline.spec has
		-- the beats of the round end)
		t.it("races whole numbers: zeros, both counting at one rate, the final scores on the hit", function()
			local timing = JudgeModel.ScoreTiming
			t.expect(JudgeModel.sample(0.6, scores, 1).TextA).toBe("0")
			local racing = JudgeModel.sample(1.5, scores, 1)
			t.expect(racing.Phase).toBe("Grow")
			t.expect(racing.TextA).toBe(racing.TextB) -- one rate while both run
			local late = JudgeModel.sample(3, scores, 1)
			t.expect(tonumber(late.TextA) :: number).toBeLessThanOrEqual(23)
			t.expect(late.TextA).never.toBe("??")
			local hit = JudgeModel.sample(timing.Reveal, scores, 1)
			t.expect(hit.TextA).toBe("23")
			t.expect(hit.TextB).toBe("30")
			t.expect(hit.ShowStamp).toBe(true)
			t.expect(hit.StampText).toBe("MAGENTA WINS!")
			local final = JudgeModel.sample(4.2, scores, 1)
			local splitA = JudgeModel.split(scores.FractionA, scores.FractionB)
			t.expect(final.BarA).toBeCloseTo(splitA, 1e-3)
			t.expect(final.BarA + final.BarB).toBeCloseTo(1, 1e-6)
			t.expect(JudgeModel.duration(scores)).toBeCloseTo(timing.Resolve + timing.Fade, 1e-9)
			t.expect(JudgeModel.sample(timing.Resolve + timing.Fade, scores, 1).Finished).toBe(true)
		end)
	end)

	t.describe("reveal beats", function()
		local match = data(0.482, 0.352, "A")

		t.it("slides the bar in at 0.45 s showing zeros", function()
			t.expect(JudgeModel.sample(0.3, match, 1).BarIn).toBe(0)
			local entering = JudgeModel.sample(0.55, match, 1)
			t.expect(entering.BarIn).toBeGreaterThan(0)
			t.expect(entering.TextA).toBe("0.0%")
			t.expect(JudgeModel.sample(0.7, match, 1).BarIn).toBeCloseTo(1, 1e-9)
		end)

		t.it("the bars meet in a splash as the reveal first reaches the split (3.62 s)", function()
			t.expect(JudgeModel.CollideAt).toBeCloseTo(3.6219, 1e-3)
			t.expect(JudgeModel.sample(3.6, match, 1).SplashAge).toBe(-1)
			t.expect(JudgeModel.sample(3.7, match, 1).SplashAge).toBeCloseTo(3.7 - JudgeModel.CollideAt, 1e-9)
			local splitA, splitB = JudgeModel.split(0.482, 0.352)
			local atCollision = JudgeModel.sample(JudgeModel.CollideAt, match, 1)
			t.expect(atCollision.BarA + atCollision.BarB).toBeCloseTo(splitA + splitB, 1e-6)
		end)

		t.it("dims the loser and fades the title after the stamp; a draw dims nobody", function()
			t.expect(JudgeModel.sample(3.7, match, 1).Dim).toBe(0)
			local stamped = JudgeModel.sample(4.2, match, 1)
			t.expect(stamped.Dim).toBe(1)
			t.expect(stamped.TitleAlpha).toBe(0)
			t.expect(JudgeModel.sample(4.2, data(0.4, 0.4, "Draw"), 1).Dim).toBe(0)
		end)
	end)
end
