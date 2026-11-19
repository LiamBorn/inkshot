--!strict
-- MatchEnd/ShowTimeline (match end build, lead, 2026-10-09; reference/match_end/CONTRACT.md §6) — the round-end
-- show's schedule on ResultsTimeline: the three parts' slots (wipe start, cover swap, reveal, the next part), the
-- skipped parts closing the gap, the frame at any T, the wipe timings per kind, the judge's timing in the show
-- and the show's cues (the MVP hit, the shifted judge, the line-up's jingle, pops and XP; (Top 3 build, 2026-10-21) the
-- Top 3's landings and plate pops).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local MatchEndConfig = require(ReplicatedStorage.Shared.Config.MatchEndConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local ResultsTimeline = require(Controllers.UIController.MatchHud.Models.ResultsTimeline)
local GooWipe = require(Controllers.Parent.UI.GooWipe)
local SplatWipe = require(Controllers.Parent.UI.SplatWipe)

local B = ResultsTimeline.Beats
local TL = MatchEndConfig.Timeline
local ALL = { Mvp = true, Judge = true, Lineup = true }

local function near(t: TestKit.Context, actual: number, expected: number)
	t.expect(math.abs(actual - expected) < 1e-6).toBe(true)
end

local function info(participant: boolean, outcome: string, xp: number?, leveledUp: boolean?): ResultsTimeline.Info
	return {
		ScoreA = 10,
		ScoreB = 8,
		Winner = "A",
		Outcome = outcome :: any,
		Rows = 5,
		Xp = xp,
		LeveledUp = leveledUp,
		XpKnownAt = nil,
		Participant = participant,
		Reduced = false,
		Judged = true,
	}
end

local function names(cues: { ResultsTimeline.Cue }): { string }
	local list: { string } = {}
	for _, cue in cues do
		table.insert(list, cue.Name)
	end
	return list
end

return function(t: TestKit.Context)
	t.describe("ResultsTimeline show schedule (match end)", function()
		t.it("the three parts follow each other: wipe start, cover swap, reveal, the next part's start", function()
			local timing = ResultsTimeline.wipeTiming("Goo", GooWipe.Close, GooWipe.Reveal)
			local slots = ResultsTimeline.showSchedule(ALL, timing)
			t.expect(#slots).toBe(3)
			t.expect(slots[1].Part).toBe("Mvp")
			t.expect(slots[2].Part).toBe("Judge")
			t.expect(slots[3].Part).toBe("Lineup")
			near(t, slots[1].Start, 0)
			near(t, slots[1].Swap, GooWipe.Close + 0.05)
			near(t, slots[1].Reveal, GooWipe.Close + 0.05 + TL.WipeHold)
			near(t, slots[2].Start, TL.MvpLength)
			near(t, slots[3].Start, TL.MvpLength + TL.JudgeLength)
			near(t, slots[1].Finish, slots[2].Start)
			near(t, slots[2].Finish, slots[3].Start)
			t.expect(slots[3].Finish).toBe(math.huge)
			near(t, ResultsTimeline.showLength(slots), TL.MvpLength + TL.JudgeLength + TL.LineupLength)
		end)

		t.it("with the splat wipe (the user's choice) every part stays on screen as planned after its cover", function()
			t.expect(MatchEndConfig.Wipe).toBe("Splat")
			local timing = ResultsTimeline.wipeTiming("Splat", SplatWipe.coverTime(), 0.95)
			local slots = ResultsTimeline.showSchedule(ALL, timing)
			-- visible from each part's reveal to the next wipe's start: MVP 4.8 s, bars 5.1 s; the line-up 6.25 s
			near(t, slots[2].Start - slots[1].Reveal, 4.8, 0.02)
			near(t, slots[3].Start - slots[2].Reveal, 5.1, 0.02)
			near(t, TL.LineupLength - (timing.Cover + timing.Hold), 6.25, 0.02)
			near(t, ResultsTimeline.showLength(slots), 20.35)
		end)

		t.it("a skipped part closes the gap: no MVP starts the judge at 0, no judge brings the line-up forward", function()
			local timing = ResultsTimeline.wipeTiming("Goo", GooWipe.Close, GooWipe.Reveal)
			local noMvp = ResultsTimeline.showSchedule({ Mvp = false, Judge = true, Lineup = true }, timing)
			t.expect(#noMvp).toBe(2)
			t.expect(noMvp[1].Part).toBe("Judge")
			near(t, noMvp[1].Start, 0)
			near(t, noMvp[2].Start, TL.JudgeLength)
			local noJudge = ResultsTimeline.showSchedule({ Mvp = true, Judge = false, Lineup = true }, timing)
			t.expect(noJudge[2].Part).toBe("Lineup")
			near(t, noJudge[2].Start, TL.MvpLength)
			local onlyLineup = ResultsTimeline.showSchedule({ Mvp = false, Judge = false, Lineup = true }, timing)
			t.expect(#onlyLineup).toBe(1)
			t.expect(onlyLineup[1].Finish).toBe(math.huge)
			t.expect(#ResultsTimeline.showSchedule({ Mvp = false, Judge = false, Lineup = false }, timing)).toBe(0)
		end)

		t.it("a cut has no cover: each part swaps in at its start with its clock at 0", function()
			local cut = ResultsTimeline.wipeTiming("Cut")
			near(t, cut.Cover, 0)
			near(t, cut.Hold, 0)
			near(t, cut.Reveal, 0)
			local slots = ResultsTimeline.showSchedule(ALL, cut)
			near(t, slots[2].Swap, slots[2].Start)
			near(t, slots[2].Reveal, slots[2].Start)
		end)

		t.it("a wipe's own cover and reveal times are used when known (the splat wipe is slower)", function()
			local splat = ResultsTimeline.wipeTiming("Splat", 1.2, 0.95)
			near(t, splat.Cover, 1.25)
			near(t, splat.Reveal, 0.95)
			local fallback = ResultsTimeline.wipeTiming("Goo")
			near(t, fallback.Cover, TL.WipeCover)
			near(t, fallback.Reveal, TL.WipeReveal)
		end)
	end)

	t.describe("ResultsTimeline show frames (match end)", function()
		local timing = ResultsTimeline.wipeTiming("Goo", GooWipe.Close, GooWipe.Reveal)
		local slots = ResultsTimeline.showSchedule(ALL, timing)

		t.it("before the first cover nothing is on: the end callout still shows under the wipe", function()
			local frame = ResultsTimeline.showAt(0.1, slots, timing)
			t.expect(frame.Part).toBeNil()
			t.expect(frame.Slot).toBe(0)
			t.expect(frame.Wipe).toBe(1)
			t.expect(frame.Released).toBe(false)
		end)

		t.it("each part is on from its swap, its local clock 0 at its reveal, until the next swap", function()
			local opening = ResultsTimeline.showAt(slots[1].Reveal + 0.3, slots, timing)
			t.expect(opening.Part).toBe("Mvp")
			near(t, opening.Local, 0.3)
			t.expect(opening.Wipe).toBe(1) -- still opening
			t.expect(opening.Released).toBe(true)
			local mvp = ResultsTimeline.showAt(slots[1].Reveal + 1, slots, timing)
			t.expect(mvp.Part).toBe("Mvp")
			near(t, mvp.Local, 1)
			t.expect(mvp.Wipe).toBeNil() -- open: no wipe runs
			local held = ResultsTimeline.showAt(slots[2].Start + 0.1, slots, timing)
			t.expect(held.Part).toBe("Mvp") -- the next wipe covers it first
			t.expect(held.Wipe).toBe(2)
			local judge = ResultsTimeline.showAt(slots[2].Swap, slots, timing)
			t.expect(judge.Part).toBe("Judge")
			t.expect(judge.Local < 0).toBe(true)
			local lineup = ResultsTimeline.showAt(30, slots, timing)
			t.expect(lineup.Part).toBe("Lineup")
			t.expect(lineup.Wipe).toBeNil()
			near(t, lineup.Local, 30 - slots[3].Reveal)
		end)

		t.it("the judge never fades on its own in the show (the next wipe covers it)", function()
			local timing2 = ResultsTimeline.meterTiming()
			t.expect(timing2.Resolve).toBe(math.huge)
			t.expect(timing2.Suspense).toBe(true) -- the reference video's "??" before the hit
			near(t, timing2.TitleEnd, B.Drumroll)
			near(t, timing2.Reveal, B.Reveal)
		end)
	end)

	t.describe("ResultsTimeline show cues (match end)", function()
		local timing = ResultsTimeline.wipeTiming("Goo", GooWipe.Close, GooWipe.Reveal)
		local slots = ResultsTimeline.showSchedule(ALL, timing)

		t.it("the MVP hit, the shifted drumroll and hit, the jingle, then a pop per card, best last", function()
			local cues = ResultsTimeline.showCues(slots, info(true, "Win", nil, nil), { MvpPresent = true, Cards = 5 })
			t.expect(names(cues)).toEqual({
				"MvpReveal",
				"Drumroll",
				"Reveal",
				"Jingle",
				"LineupPop5",
				"LineupPop4",
				"LineupPop3",
				"LineupPop2",
				"LineupPop1",
			})
			near(t, cues[1].At, slots[1].Reveal + MatchEndConfig.Mvp.BannerAt)
			near(t, cues[2].At, slots[2].Reveal + B.Drumroll)
			near(t, cues[3].At, slots[2].Reveal + B.Reveal)
			t.expect(cues[4].Cue).toBe("Victory")
			near(t, cues[4].At, slots[3].Reveal)
			near(t, cues[9].At, slots[3].Reveal + MatchEndConfig.Top5.CardsAt + MatchEndConfig.Top5.CardStagger * 4)
		end)

		t.it("players who were not in the round hear no jingle; a defeat plays Defeat", function()
			local outside = ResultsTimeline.showCues(slots, info(false, "None", nil, nil), { MvpPresent = true, Cards = 0 })
			t.expect(table.find(names(outside), "Jingle")).toBeNil()
			local lost = ResultsTimeline.showCues(slots, info(true, "Loss", nil, nil), { Cards = 0 })
			local jingle: ResultsTimeline.Cue? = nil
			for _, cue in lost do
				if cue.Name == "Jingle" then
					jingle = cue
				end
			end
			t.expect(jingle ~= nil and (jingle :: ResultsTimeline.Cue).Cue == "Defeat").toBe(true)
		end)

		t.it("the XP count ticks from the line-up's ButtonsAt over XpCount, with LevelUp at its end", function()
			local cues = ResultsTimeline.showCues(slots, info(true, "Win", 100, true), { Cards = 1 })
			local first: ResultsTimeline.Cue? = nil
			local levelUp: ResultsTimeline.Cue? = nil
			local ticks = 0
			for _, cue in cues do
				if cue.Cue == "XpTick" then
					ticks += 1
					if first == nil then
						first = cue
					end
				elseif cue.Name == "LevelUp" then
					levelUp = cue
				end
			end
			t.expect(ticks).toBe(4)
			near(t, (first :: ResultsTimeline.Cue).At, slots[3].Reveal + MatchEndConfig.Top5.ButtonsAt)
			near(t, (levelUp :: ResultsTimeline.Cue).At, slots[3].Reveal + MatchEndConfig.Top5.ButtonsAt + B.XpCount)
		end)

		t.it("without an MVP part there is no MVP hit; without a judge no drums", function()
			local noMvp = ResultsTimeline.showSchedule({ Mvp = false, Judge = false, Lineup = true }, timing)
			local cues = ResultsTimeline.showCues(noMvp, info(true, "Win", nil, nil), { MvpPresent = false, Cards = 2 })
			t.expect(names(cues)).toEqual({ "Jingle", "LineupPop2", "LineupPop1" })
		end)

		-- (Top 3 build, 2026-10-21; reference/top3_show/build/CONTRACT.md)
		t.it("(Top 3) each rank lands (SuperJumpLand) and its plate pops PlateDelay later: 3rd first, 1st last", function()
			local top3 = MatchEndConfig.Top3
			local cues = ResultsTimeline.showCues(slots, info(true, "Win", nil, nil), { MvpPresent = true, Cards = 3, Style = "Top3" })
			local byName: { [string]: ResultsTimeline.Cue } = {}
			for _, cue in cues do
				byName[cue.Name] = cue
			end
			for rank = 1, 3 do
				local land = byName["Top3Land" .. rank]
				local pop = byName["LineupPop" .. rank]
				t.expect(land ~= nil and pop ~= nil).toBe(true)
				t.expect(land.Cue).toBe("SuperJumpLand")
				t.expect(pop.Cue).toBe("LineupPop")
				near(t, land.At, slots[3].Reveal + top3.Land[rank])
				near(t, pop.At, land.At + top3.PlateDelay)
			end
			t.expect(byName.Top3Land3.At < byName.Top3Land2.At and byName.Top3Land2.At < byName.Top3Land1.At).toBe(true)
			t.expect(byName.LineupPop4).toBeNil()
			t.expect(names(cues)).toEqual({ "MvpReveal", "Drumroll", "Reveal", "Jingle", "Top3Land3", "LineupPop3", "Top3Land2", "LineupPop2", "Top3Land1", "LineupPop1" })
		end)

		t.it("(Top 3) never more than Top3.Count landings; the XP count starts at Top3.ButtonsAt", function()
			local cues = ResultsTimeline.showCues(slots, info(true, "Win", 50, false), { Cards = 5, Style = "Top3" })
			local landings = 0
			local first: ResultsTimeline.Cue? = nil
			for _, cue in cues do
				if cue.Cue == "SuperJumpLand" then
					landings += 1
				elseif cue.Cue == "XpTick" and first == nil then
					first = cue
				end
			end
			t.expect(landings).toBe(MatchEndConfig.Top3.Count)
			near(t, (first :: ResultsTimeline.Cue).At, slots[3].Reveal + MatchEndConfig.Top3.ButtonsAt)
		end)
	end)
end
