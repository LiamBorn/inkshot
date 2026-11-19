--!strict
-- TurfWarMode driven by the real MatchMachine on Chat 09's fake environment and clock (MatchFakes):
-- a default 3:00 4v4 with hidden scores, the score lock at time's up, MatchService's call-outs only,
-- and results that pass MatchService's validation (no "Error" fallback).

local ServerScriptService = game:GetService("ServerScriptService")

local TurfWarMode = require(ServerScriptService.Server.Modes.TurfWarMode)
local MatchFakes = require(script.Parent.Parent.Parent.Match.Support.MatchFakes)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

-- Callout ids MatchService sends itself (MatchConfig.Callouts).
local MATCH_CALLOUTS = { "Ready", "Go", "OneMinuteLeft", "Countdown", "Overtime", "TimesUp", "Finish" }
local STEP = 0.1

local function newHarness(): MatchFakes.Harness
	local roster = {}
	for id = 1, 8 do
		table.insert(roster, MatchFakes.combatant(id, "Player"))
	end
	return MatchFakes.harness({ Modes = { TurfWarMode }, Combatants = roster })
end

local function runTo(h: MatchFakes.Harness, phase: string, maxSeconds: number): boolean
	return h:RunUntil(function(): boolean
		return h:Phase() == phase
	end, maxSeconds, STEP)
end

local function errorLines(h: MatchFakes.Harness): { string }
	local lines: { string } = {}
	for _, line in h.Log do
		if string.sub(line, 1, 5) == "ERROR" then
			table.insert(lines, line)
		end
	end
	return lines
end

return function(t: TestKit.Context)
	t.it("plays a default 3:00 4v4 with hidden scores, locks the count at time's up and returns valid results", function()
		local h = newHarness()
		local fake = h.Fake
		local matchId = h.Machine:StartMatch({ ModeId = "TurfWar", MapId = "TestMap" })
		local settings = h.Machine:GetMatchSettings()
		t.expect(settings and settings.Duration).toBe(180)
		for id, combatant in fake.Combatants do
			t.expect(combatant.TeamId).toBe(if id % 2 == 1 then 1 else 2) -- 4v4 by the real balancing
		end
		local delays = fake:CallsNamed("SetRespawnDelay")
		t.expect(delays[#delays][1]).toBe(5.5)

		t.expect(runTo(h, "Playing", 30)).toBe(true)
		-- What PaintService / DamageService would report during the match.
		fake.CoverageValue = { TotalScoreableCells = 1000, ByOwner = { [0] = 450, [1] = 300, [2] = 250 } }
		local points = { 120.5, 64, 40.25, 30, 10, 0, 55, 44 }
		for id, value in points do
			fake.TurfPoints[id] = value
		end
		fake:Eliminate(2, 1)
		fake:Eliminate(4, 1)
		fake:Eliminate(1, 6, { 8 })

		t.expect(runTo(h, "Ended", 200)).toBe(true)
		-- After time's up: late paint and splats must not change anything.
		fake.CoverageValue = { TotalScoreableCells = 1000, ByOwner = { [0] = 100, [1] = 100, [2] = 800 } }
		fake.TurfPoints[2] = 5000
		fake:Eliminate(1, 2)
		t.expect(runTo(h, "Results", 10)).toBe(true)

		t.expect(#h.Ended).toBe(1)
		local results = h.Ended[1]
		t.expect(results.MatchId).toBe(matchId)
		t.expect(results.ModeId).toBe("TurfWar")
		t.expect(results.MapId).toBe("TestMap")
		t.expect(results.Winner).toEqual({ Kind = "Team", TeamId = 1, Reason = "Most turf" })
		t.expect(results.DurationPlayed).toBeCloseTo(180, 0.2)
		t.expect(results.Teams).toEqual({
			{ TeamId = 1, Score = 300, TurfFraction = 0.3 },
			{ TeamId = 2, Score = 250, TurfFraction = 0.25 },
		})
		local byId: { [number]: any } = {}
		for _, entry in results.Combatants do
			byId[entry.CombatantId] = entry
		end
		t.expect(#results.Combatants).toBe(8)
		-- (Chat 49) MatchService adds the time played: in from the start, so the whole round
		local first = table.clone(byId[1])
		t.expect(first.PlayedSeconds).toBe(results.DurationPlayed)
		t.expect(first.Participation).toBe(1)
		first.PlayedSeconds = nil
		first.Participation = nil
		-- (2026-10-07, Gameplay Polishing) and the kill bonuses: no head-hit splats or Dominating streaks here
		t.expect(first.Headshots).toBe(0)
		t.expect(first.Dominations).toBe(0)
		first.Headshots = nil
		first.Dominations = nil
		t.expect(first).toEqual({
			CombatantId = 1,
			TeamId = 1,
			Score = 121,
			Kills = 2,
			Deaths = 1,
			Assists = 0,
			TurfPoints = 121,
			Medals = { "MVP", "TurfKing", "TopSplatter" },
			-- (Chat 31) MatchService adds the name, the avatar (here: the fake player's UserId) and Left to every row
			DisplayName = "Combatant 1",
			AvatarUserId = 1001,
			Left = false,
		})
		t.expect(byId[2].TurfPoints).toBe(64) -- frozen before the late 5000
		t.expect(byId[2].Kills).toBe(0)
		t.expect(byId[2].Medals).toEqual({ "TopInker", "PurePainter" })
		t.expect(byId[6].Kills).toBe(1)
		t.expect(byId[7].Medals).toEqual({ "PurePainter" })
		t.expect(byId[8].Assists).toBe(1)
		t.expect(results.ModeData.TeamCells).toEqual({ 300, 250 })

		-- Scores stay hidden until Results, then reveal the judged cells and personal points.
		local updates = fake:MessagesNamed("MatchScoreUpdated")
		t.expect(#updates >= 2).toBe(true)
		for index = 1, #updates - 1 do
			t.expect(updates[index].Hidden).toBe(true)
			t.expect(updates[index].Teams).toEqual({})
			t.expect(updates[index].Combatants).toEqual({})
		end
		local revealed = updates[#updates]
		t.expect(revealed.Hidden).toBe(false)
		t.expect(revealed.Teams).toEqual({ { Id = 1, Score = 300 }, { Id = 2, Score = 250 } })
		t.expect(revealed.Combatants[1]).toEqual({ Id = 1, Score = 121 })
		t.expect(fake:MessagesNamed("MatchResults")[1]).toBe(results)

		-- Only MatchService's call-outs: the mode announces nothing of its own.
		local callouts = fake:Callouts()
		for _, expected in { "Ready", "Go", "OneMinuteLeft", "Countdown:10", "Countdown:1", "TimesUp" } do
			t.expect(callouts).toContain(expected)
		end
		for _, payload in fake:MessagesNamed("Notify") do
			t.expect(payload.Kind).toBe("Callout")
			t.expect(MATCH_CALLOUTS).toContain(payload.Data.Id)
		end
		t.expect(errorLines(h)).toEqual({})

		t.expect(h:RunUntil(function(): boolean
			local phase = h:Phase()
			return phase == "Lobby" or phase == "Waiting"
		end, 40, STEP)).toBe(true)
	end)

	t.it("calls an exact tie at time's up a draw", function()
		local h = newHarness()
		h.Machine:StartMatch({ ModeId = "TurfWar", MapId = "TestMap", Duration = 30 })
		t.expect(runTo(h, "Playing", 30)).toBe(true)
		h.Fake.CoverageValue = { TotalScoreableCells = 1000, ByOwner = { [0] = 500, [1] = 250, [2] = 250 } }
		t.expect(runTo(h, "Results", 60)).toBe(true)
		local results = h.Ended[1]
		t.expect(results.Winner).toEqual({ Kind = "Draw", Reason = "Tie" })
		t.expect(results.DurationPlayed).toBeCloseTo(30, 0.2)
		t.expect(results.Teams[1].TurfFraction).toBe(results.Teams[2].TurfFraction)
		t.expect(results.ModeData.Tags).toEqual({ "PhotoFinish" })
		t.expect(errorLines(h)).toEqual({})
	end)

	t.it("still judges the turf when the host ends the match early", function()
		local h = newHarness()
		h.Machine:StartMatch({ ModeId = "TurfWar", MapId = "TestMap" })
		t.expect(runTo(h, "Playing", 30)).toBe(true)
		h:Run(5, STEP)
		h.Fake.CoverageValue = { TotalScoreableCells = 1000, ByOwner = { [0] = 850, [1] = 50, [2] = 100 } }
		t.expect(h.Machine:EndMatch("Host ended")).toBe(true)
		t.expect(runTo(h, "Results", 10)).toBe(true)
		local results = h.Ended[1]
		t.expect(results.Winner).toEqual({ Kind = "Team", TeamId = 2, Reason = "Most turf" })
		t.expect(results.DurationPlayed).toBeCloseTo(5, 0.2)
		t.expect(results.ModeData.Margin).toBeCloseTo(5, 1e-9)
		t.expect(results.ModeData.Tags).toEqual({})
		t.expect(errorLines(h)).toEqual({})
	end)
end
