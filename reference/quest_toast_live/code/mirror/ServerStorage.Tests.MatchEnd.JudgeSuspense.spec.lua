--!strict
-- MatchEnd/JudgeSuspense (match end build, lead, 2026-10-09; the user's reference video) — a score judge with a
-- Suspense timing (the round-end show's bars, ResultsTimeline.meterTiming): both fills grow evenly while the
-- numbers shuffle, then "??" while the fronts jostle, then on the hit the fills overshoot to the final split,
-- the numbers count up, the fills meet and the winner's stamp follows; a draw dims nobody; without Suspense the
-- score race is unchanged (the old judge).

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local JudgeModel = require(Controllers.UIController.ViewModels.JudgeModel)
local ResultsTimeline = require(Controllers.UIController.MatchHud.Models.ResultsTimeline)

local T = JudgeModel.Timeline

local function data(a: number, b: number): JudgeModel.JudgeData
	local total = a + b
	return {
		Kind = "Score",
		FractionA = if total > 0 then a / total else 0.5,
		FractionB = if total > 0 then b / total else 0.5,
		ScoreA = a,
		ScoreB = b,
		TeamA = 1,
		TeamB = 2,
		NameA = "LIME",
		NameB = "MAGENTA",
		Winner = if a > b then "A" elseif b > a then "B" else "Draw",
	}
end

local function near(t: TestKit.Context, actual: number, expected: number, tolerance: number?)
	t.expect(math.abs(actual - expected) <= (tolerance or 1e-6)).toBe(true)
end

return function(t: TestKit.Context)
	t.describe("JudgeModel suspense (match end bars)", function()
		local timing = ResultsTimeline.meterTiming()
		local suspenseAt = JudgeModel.suspenseStart(timing)
		local collideAt, stampAt = JudgeModel.suspenseBeats(timing)

		t.it("the beats sit in order: race start, the ??, the hit, the meeting, the stamp", function()
			t.expect(timing.TitleEnd < suspenseAt and suspenseAt < timing.Reveal).toBe(true)
			t.expect(timing.Reveal < collideAt and collideAt < stampAt).toBe(true)
		end)

		t.it("the numbers shuffle while both fills grow evenly: nobody can tell who leads yet", function()
			local frame = JudgeModel.sample(timing.TitleEnd + 0.5, data(40, 31), 1, timing)
			t.expect(frame.Phase).toBe("Grow")
			t.expect(frame.ShowNumbers).toBe(true)
			t.expect(tonumber(frame.TextA) ~= nil and tonumber(frame.TextB) ~= nil).toBe(true)
			near(t, frame.BarA, frame.BarB)
			t.expect(frame.BarA > 0 and frame.BarA <= T.GrowTarget).toBe(true)
		end)

		t.it("then ?? on both sides while the fronts jostle, still even", function()
			local frame = JudgeModel.sample((suspenseAt + timing.Reveal) / 2, data(40, 31), 1, timing)
			t.expect(frame.Phase).toBe("Suspense")
			t.expect(frame.TextA).toBe("??")
			t.expect(frame.TextB).toBe("??")
			t.expect(frame.Jitter > 0 and frame.Jitter < 1).toBe(true)
			near(t, frame.BarA, T.GrowTarget)
			near(t, frame.BarB, T.GrowTarget)
		end)

		t.it("on the hit the fills land on the split, the numbers count up, the stamp follows the meeting", function()
			local mid = JudgeModel.sample(timing.Reveal + 0.05, data(40, 31), 1, timing)
			t.expect(mid.Phase).toBe("Reveal")
			t.expect(mid.SplashAge).toBe(-1)
			t.expect(mid.ShowStamp).toBe(false)
			local settled = JudgeModel.sample(stampAt + 1, data(40, 31), 1, timing)
			t.expect(settled.TextA).toBe("40")
			t.expect(settled.TextB).toBe("31")
			near(t, settled.BarA, 40 / 71, 1e-3)
			near(t, settled.BarB, 31 / 71, 1e-3)
			t.expect(settled.SplashAge > 0).toBe(true)
			t.expect(settled.ShowStamp).toBe(true)
			t.expect(settled.StampText).toBe(JudgeModel.stampText(data(40, 31)))
			near(t, settled.Dim, 1)
			t.expect(settled.Alpha).toBe(1) -- the show's bars never fade on their own
		end)

		t.it("a draw stops level and dims nobody", function()
			local frame = JudgeModel.sample(stampAt + 1, data(12, 12), 1, timing)
			near(t, frame.BarA, 0.5, 1e-3)
			near(t, frame.BarB, 0.5, 1e-3)
			t.expect(frame.Dim).toBe(0)
		end)

		t.it("without Suspense the score race is unchanged: open numbers, no ??", function()
			local frame = JudgeModel.sample((suspenseAt + timing.Reveal) / 2, data(40, 31), 1, ResultsTimeline.judgeTiming())
			t.expect(frame.TextA ~= "??").toBe(true)
			t.expect(tonumber(frame.TextA) ~= nil).toBe(true)
		end)
	end)
end
