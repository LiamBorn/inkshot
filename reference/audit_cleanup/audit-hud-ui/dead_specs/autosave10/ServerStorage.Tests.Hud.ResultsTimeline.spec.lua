--!strict
-- Hud/ResultsTimeline (Chat 43) — the round end as ONE timeline: the beats against the drumroll sample and
-- the rotation's results time, the cue schedule (players, spectators, draws, no judge, XP), the score race
-- (JudgeModel on the round-end timing: 50 v 119, 100 v 87, 0 v 0, 5 v 5), the board's beats (banner, crown,
-- staggered rows, XP, LOBBY), reduced motion and the end callout.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local AudioConfig = require(ReplicatedStorage.Shared.Config.AudioConfig)
local RotationConfig = require(ReplicatedStorage.Shared.Config.RotationConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local UIController = StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController
local JudgeModel = require(UIController.ViewModels.JudgeModel)
local ResultsTimeline = require(UIController.MatchHud.Models.ResultsTimeline)

local B = ResultsTimeline.Beats

local function info(overrides: { [string]: any }?): ResultsTimeline.Info
	local base: { [string]: any } = {
		ScoreA = 50,
		ScoreB = 119,
		Winner = "B",
		Outcome = "Loss",
		Rows = 5,
		Xp = nil,
		LeveledUp = false,
		XpKnownAt = nil,
		Participant = true,
		Reduced = false,
	}
	local extra: { [string]: any } = overrides or {}
	for key, value in extra do
		base[key] = value
	end
	return base :: any
end

local function cueNames(list: { ResultsTimeline.Cue }): { string }
	local names: { string } = {}
	for _, cue in list do
		table.insert(names, cue.Cue)
	end
	return names
end

local function cueAt(list: { ResultsTimeline.Cue }, name: string): number?
	for _, cue in list do
		if cue.Name == name then
			return cue.At
		end
	end
	return nil
end

local function judgeData(a: number, b: number, winner: JudgeModel.WinnerSide): JudgeModel.JudgeData
	local total = a + b
	return {
		Kind = "Score",
		FractionA = if total > 0 then a / total else 0,
		FractionB = if total > 0 then b / total else 0,
		ScoreA = a,
		ScoreB = b,
		TeamA = 1,
		TeamB = 2,
		NameA = "Lemon",
		NameB = "Grape",
		Winner = winner,
	}
end

return function(t: TestKit.Context)
	t.describe("ResultsTimeline beats", function()
		t.it("the reveal hit is the end of the drumroll sample; the board opens after the stamp", function()
			local spec = (AudioConfig.Cues :: { [string]: any }).JudgeDrumroll
			local roll = (AudioConfig.Samples :: { [string]: any })[spec.Sample]
			t.expect(B.Drumroll).toBe(0.8)
			t.expect(B.Reveal).toBeCloseTo(B.Drumroll + roll.Length / (spec.Pitch or 1) - B.RevealOverlap, 1e-9)
			t.expect(B.Reveal).toBeCloseTo(3.45, 1e-9) -- the INKWAVE judge's hit, with today's 2.7 s roll
			t.expect(B.Board).toBeGreaterThan(B.Reveal + 1) -- the winner's stamp reads before the board
			t.expect(ResultsTimeline.judgeVisible(B.Board + B.JudgeFade - 0.01)).toBe(true)
			t.expect(ResultsTimeline.judgeVisible(B.Board + B.JudgeFade)).toBe(false)
			t.expect(ResultsTimeline.stage(B.Board - 0.01)).toBe("Judge")
			t.expect(ResultsTimeline.stage(B.Board)).toBe("Board")
		end)

		t.it("fits the rotation's results time: the full board reads for seconds before the vote", function()
			-- the longest board: 12 rows, a reward that came in time
			local longest = info({ Rows = 12, Xp = 340, XpKnownAt = 0 })
			local settled = B.Board + ResultsTimeline.settledAt(longest)
			t.expect(settled).toBeLessThan(RotationConfig.ResultsDuration - 3)
			t.expect(B.Board + ResultsTimeline.settledAt(info())).toBeLessThan(8)
		end)

		t.it("the judge's beats for JudgeModel are the timeline's", function()
			local timing = ResultsTimeline.judgeTiming()
			t.expect(timing.TitleEnd).toBe(B.Drumroll)
			t.expect(timing.Reveal).toBe(B.Reveal)
			t.expect(timing.Stamp).toBe(B.Reveal)
			t.expect(timing.Resolve).toBe(B.Board)
			t.expect(timing.Fade).toBe(B.JudgeFade)
		end)
	end)

	t.describe("cue schedule", function()
		t.it("drums with the race, the hit on the reveal, the jingle as the board opens", function()
			local list = ResultsTimeline.cues(info())
			t.expect(cueNames(list)).toEqual({ "JudgeDrumroll", "JudgeReveal", "Defeat" })
			t.expect(cueAt(list, "Drumroll")).toBe(B.Drumroll)
			t.expect(cueAt(list, "Reveal")).toBe(B.Reveal)
			t.expect(cueAt(list, "Jingle")).toBe(B.Board)
			t.expect(cueNames(ResultsTimeline.cues(info({ Winner = "A", Outcome = "Win" })))[3]).toBe("Victory")
		end)

		t.it("a draw has its own jingle; players who were not in the round hear the drums and the hit only", function()
			t.expect(cueNames(ResultsTimeline.cues(info({ ScoreA = 5, ScoreB = 5, Winner = "Draw", Outcome = "Draw" })))).toEqual({
				"JudgeDrumroll",
				"JudgeReveal",
				"DrawJingle",
			})
			t.expect(cueNames(ResultsTimeline.cues(info({ Outcome = "None", Participant = false })))).toEqual({
				"JudgeDrumroll",
				"JudgeReveal",
			})
		end)

		t.it("without a judge the board opens at once with its jingle and no drums", function()
			local list = ResultsTimeline.cues(info({ Judged = false, Winner = "A", Outcome = "Win" }))
			t.expect(cueNames(list)).toEqual({ "Victory" })
			t.expect(cueAt(list, "Jingle")).toBe(0)
		end)

		t.it("XP ticks over the count after the rows, LevelUp at its end; a late reward moves the count", function()
			local reward = info({ Xp = 340, LeveledUp = true, XpKnownAt = 0 })
			local list = ResultsTimeline.cues(reward)
			local start = B.Board + ResultsTimeline.xpCountAt(reward)
			t.expect(start).toBeGreaterThan(B.Board + ResultsTimeline.rowsEnd(5))
			t.expect(cueAt(list, "XpTick1")).toBeCloseTo(start, 1e-9)
			t.expect(cueAt(list, "XpTick8")).toBeLessThan(start + B.XpCount)
			t.expect(cueAt(list, "XpTick9")).toBeNil() -- at most XpTicks
			t.expect(cueAt(list, "LevelUp")).toBeCloseTo(start + B.XpCount, 1e-9)
			-- the reward arrived at T = 9: the count starts 0.1 s later
			local late = info({ Xp = 50, XpKnownAt = 9 })
			t.expect(B.Board + ResultsTimeline.xpCountAt(late)).toBeCloseTo(9.1, 1e-9)
			t.expect(cueAt(ResultsTimeline.cues(late), "XpTick1")).toBeCloseTo(9.1, 1e-9)
			-- no reward (NoRewards rounds, spectators): no ticks
			t.expect(#ResultsTimeline.cues(info({ Xp = 0 }))).toBe(3)
		end)
	end)

	t.describe("the score race (JudgeModel on the round-end timing)", function()
		local timing = ResultsTimeline.judgeTiming()

		local function at(data: JudgeModel.JudgeData, time: number): JudgeModel.JudgeFrame
			return JudgeModel.sample(time, data, 1, timing)
		end

		t.it("50 v 119: both count up together, 50 stops first, 119 lands on the hit at the split", function()
			local data = judgeData(50, 119, "B")
			t.expect(at(data, 0.6).TextA).toBe("0")
			t.expect(at(data, 0.6).ShowNumbers).toBe(false)
			local early = at(data, B.Drumroll + 0.5)
			t.expect(early.Phase).toBe("Grow")
			t.expect(early.TextA).toBe(early.TextB) -- one rate while both run
			local mid = at(data, B.Drumroll + (B.Reveal - B.Drumroll) * 0.75)
			t.expect(mid.TextA).toBe("50")
			t.expect(tonumber(mid.TextB) :: number).toBeGreaterThan(50)
			t.expect(tonumber(mid.TextB) :: number).toBeLessThan(119)
			local before = at(data, B.Reveal - 0.02)
			t.expect(tonumber(before.TextB) :: number).toBeGreaterThanOrEqual(116) -- the last points crawl into the hit
			local hit = at(data, B.Reveal)
			t.expect(hit.TextA).toBe("50")
			t.expect(hit.TextB).toBe("119")
			t.expect(hit.BarA + hit.BarB).toBeCloseTo(1, 1e-6) -- the fills meet
			t.expect(hit.BarA).toBeCloseTo(50 / 169, 1e-6)
			t.expect(hit.SplashAge).toBe(0)
			t.expect(hit.ShowStamp).toBe(true)
			t.expect(hit.StampText).toBe("GRAPE WINS!")
			local push = at(data, B.Reveal + 0.1)
			t.expect(push.BarB).toBeGreaterThan(119 / 169) -- the winner's fill pushes, then settles
			t.expect(at(data, B.Reveal + 0.4).BarB).toBeCloseTo(119 / 169, 1e-6)
			t.expect(at(data, B.Reveal + 0.4).Dim).toBe(1)
			local done = at(data, B.Board + 0.1)
			t.expect(done.Phase).toBe("Done")
			t.expect(done.Alpha).toBeLessThan(1)
			t.expect(at(data, B.Board + B.JudgeFade).Finished).toBe(true)
		end)

		t.it("100 v 87: a close race, the loser stops just before the hit", function()
			local data = judgeData(100, 87, "A")
			local close = at(data, B.Reveal - 0.3)
			t.expect(close.TextB).toBe("87")
			t.expect(tonumber(close.TextA) :: number).toBeLessThan(100)
			t.expect(at(data, B.Reveal).TextA).toBe("100")
			t.expect(at(data, B.Reveal).StampText).toBe("LEMON WINS!")
		end)

		t.it("0 v 0: the fills grow to half each, the numbers stay 0, the tie is stamped", function()
			local data = judgeData(0, 0, "Draw")
			local mid = at(data, B.Drumroll + 1.3)
			t.expect(mid.TextA).toBe("0")
			t.expect(mid.TextB).toBe("0")
			t.expect(mid.BarA).toBe(mid.BarB)
			t.expect(mid.BarA).toBeGreaterThan(0)
			local hit = at(data, B.Reveal + 0.2)
			t.expect(hit.BarA).toBeCloseTo(0.5, 1e-6)
			t.expect(hit.StampText).toBe("IT'S A TIE!")
			t.expect(hit.Dim).toBe(0)
		end)

		t.it("5 v 5: both arrive together on the hit", function()
			local data = judgeData(5, 5, "Draw")
			local before = at(data, B.Reveal - 0.05)
			t.expect(before.TextA).toBe(before.TextB)
			t.expect(at(data, B.Reveal).TextA).toBe("5")
			t.expect(at(data, B.Reveal).BarA).toBeCloseTo(0.5, 1e-6)
		end)

		t.it("JudgeModel.race: the shares meet at the split, half each for 0 - 0", function()
			local va, vb, fa, fb = JudgeModel.race(1, 50, 119)
			t.expect(va).toBe(50)
			t.expect(vb).toBe(119)
			t.expect(fa + fb).toBeCloseTo(1, 1e-9)
			local za, zb, zfa, zfb = JudgeModel.race(1, 0, 0)
			t.expect(za + zb).toBe(0)
			t.expect(zfa).toBe(0.5)
			t.expect(zfb).toBe(0.5)
		end)
	end)

	t.describe("the board", function()
		t.it("stamps the banner in with the bar, pops the crown, then the rows best first, then XP and LOBBY", function()
			local board = info({ Rows = 5, Xp = 120, XpKnownAt = 0 })
			local open = ResultsTimeline.board(0, board)
			t.expect(open.Alpha).toBe(0)
			t.expect(open.BannerScale).toBeGreaterThan(1.2) -- the stamp starts big
			t.expect(open.CrownAlpha).toBe(0)
			local landed = ResultsTimeline.board(B.BannerPop, board)
			t.expect(landed.BannerScale).toBe(1)
			t.expect(landed.Alpha).toBe(1)
			t.expect(landed.CrownAlpha).toBeGreaterThan(0)
			t.expect(landed.DimA).toBeGreaterThan(0) -- team A lost
			t.expect(landed.DimB).toBe(0)
			-- rows: rank 1 first, rank 5 last, all in within the span
			local a1 = ResultsTimeline.row(B.Rows + 0.1, 1, 5, false)
			local a5 = ResultsTimeline.row(B.Rows + 0.1, 5, 5, false)
			t.expect(a1).toBeGreaterThan(a5)
			local done, offset = ResultsTimeline.row(ResultsTimeline.rowsEnd(5), 5, 5, false)
			t.expect(done).toBe(1)
			t.expect(offset).toBe(0)
			t.expect(ResultsTimeline.stagger(12) * 11).toBeLessThanOrEqual(B.RowsSpan + 1e-9)
			-- XP and LOBBY after the rows
			t.expect(ResultsTimeline.board(ResultsTimeline.rowsEnd(5), board).XpAlpha).toBe(0)
			local xpIn = ResultsTimeline.board(ResultsTimeline.xpAt(5) + B.XpFade, board)
			t.expect(xpIn.XpAlpha).toBe(1)
			t.expect(xpIn.LobbyAlpha).toBe(1)
			t.expect(xpIn.XpCount).toBeLessThan(1)
			local final = ResultsTimeline.final(board)
			t.expect(final.XpCount).toBe(1)
			t.expect(final.Settled).toBe(true)
		end)

		t.it("players who were not in the round get no XP panel (LOBBY still comes)", function()
			local final = ResultsTimeline.final(info({ Participant = false, Outcome = "None" }))
			t.expect(final.XpAlpha).toBe(0)
			t.expect(final.LobbyAlpha).toBe(1)
		end)

		t.it("reduced motion: the same beats without slides or pops", function()
			local reduced = info({ Reduced = true })
			local open = ResultsTimeline.board(0.05, reduced)
			t.expect(open.BannerScale).toBe(1)
			t.expect(open.Offset).toBe(0)
			t.expect(ResultsTimeline.board(B.Crown + 0.05, reduced).CrownScale).toBe(1)
			local _, offset = ResultsTimeline.row(B.Rows + 0.05, 1, 5, true)
			t.expect(offset).toBe(0)
			t.expect(ResultsTimeline.ending(0.1, true).Scale).toBe(1)
			t.expect(select(2, ResultsTimeline.calloutOut(0.1, true))).toBe(1)
			-- the beats and cues stay
			t.expect(cueNames(ResultsTimeline.cues(reduced))).toEqual(cueNames(ResultsTimeline.cues(info())))
		end)
	end)

	t.describe("the end callout", function()
		t.it("TIME'S UP! for the clock, FINISH! for a limit or sudden death", function()
			t.expect(ResultsTimeline.endText("TimesUp")).toBe("TIME'S UP!")
			t.expect(ResultsTimeline.endText("Finish")).toBe("FINISH!")
			t.expect(ResultsTimeline.endKindFor("Score limit")).toBe("Finish")
			t.expect(ResultsTimeline.endKindFor("Capture limit")).toBe("Finish")
			t.expect(ResultsTimeline.endKindFor("Sudden death")).toBe("Finish")
			t.expect(ResultsTimeline.endKindFor("Most splats")).toBe("TimesUp")
			t.expect(ResultsTimeline.endKindFor(nil)).toBe("TimesUp")
		end)

		t.it("pops in with the sting and dims the world; leaves as JUDGING comes", function()
			t.expect(ResultsTimeline.ending(0, false).Alpha).toBeGreaterThan(0.3) -- on screen in its first frame
			t.expect(ResultsTimeline.ending(0, false).Scale).toBeLessThan(1) -- and growing
			local popping = ResultsTimeline.ending(0.2, false)
			t.expect(popping.Alpha).toBe(1)
			t.expect(popping.Scale).toBeGreaterThan(1) -- the overshoot
			t.expect(ResultsTimeline.ending(1, false).Scale).toBe(1)
			t.expect(ResultsTimeline.ending(1, false).Backdrop).toBe(1)
			local alpha, scale = ResultsTimeline.calloutOut(B.CalloutOut, false)
			t.expect(alpha).toBe(0)
			t.expect(scale).toBeLessThan(1)
		end)
	end)
end
