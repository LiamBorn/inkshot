--!strict
-- TeamDeathmatchMode driven by the real MatchMachine on Chat 09's fake environment and clock
-- (MatchFakes): live scores, the splat limit ending the match early, sudden-death overtime on a
-- tie at time and a draw when the overtime cap runs out. Results always pass MatchService's
-- validation (never the "Error" fallback).

local ServerScriptService = game:GetService("ServerScriptService")

local TeamDeathmatchMode = require(ServerScriptService.Server.Modes.TeamDeathmatchMode)
local MatchFakes = require(script.Parent.Parent.Parent.Match.Support.MatchFakes)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local STEP = 0.1

local function newHarness(configure: ((config: any) -> ())?): MatchFakes.Harness
	local roster = {}
	for id = 1, 8 do
		table.insert(roster, MatchFakes.combatant(id, "Bot"))
	end
	return MatchFakes.harness({ Modes = { TeamDeathmatchMode }, Combatants = roster, Configure = configure })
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

local function teamScores(payload: any): { [number]: number }
	local scores: { [number]: number } = {}
	for _, entry in payload.Teams do
		scores[entry.Id] = entry.Score
	end
	return scores
end

return function(t: TestKit.Context)
	t.it("ends early at the splat limit with live scores and valid results", function()
		local h = newHarness()
		local fake = h.Fake
		local matchId = h.Machine:StartMatch({ ModeId = "TeamDeathmatch", MapId = "TestMap", ScoreLimit = 3 })
		for id, combatant in fake.Combatants do
			t.expect(combatant.TeamId).toBe(if id % 2 == 1 then 1 else 2)
		end
		local delays = fake:CallsNamed("SetRespawnDelay")
		t.expect(delays[#delays][1]).toBe(5) -- (Chat 40) the wave H rotation modes respawn after 5 s
		t.expect(runTo(h, "Playing", 30)).toBe(true)

		fake:Eliminate(2, 1)
		fake:Eliminate(1, 1) -- self-splat: no score
		fake:Eliminate(3, 5) -- friendly fire: no score
		h:Run(0.5, STEP)
		local live = fake:MessagesNamed("MatchScoreUpdated")
		local last = live[#live]
		t.expect(last.Hidden).toBe(false)
		t.expect(teamScores(last)).toEqual({ [1] = 1, [2] = 0 })

		fake:Eliminate(4, 3)
		fake:Eliminate(6, 7)
		t.expect(runTo(h, "Ended", 2)).toBe(true)
		t.expect(fake:Callouts()).toContain("Finish")
		t.expect(runTo(h, "Results", 10)).toBe(true)
		t.expect(#h.Ended).toBe(1)
		local results = h.Ended[1]
		t.expect(results.MatchId).toBe(matchId)
		t.expect(results.Winner).toEqual({ Kind = "Team", TeamId = 1, Reason = "Score limit" })
		t.expect(results.Teams).toEqual({ { TeamId = 1, Score = 3 }, { TeamId = 2, Score = 0 } })
		local byId: { [number]: any } = {}
		for _, entry in results.Combatants do
			byId[entry.CombatantId] = entry
		end
		t.expect(byId[1].Score).toBe(1)
		t.expect(byId[1].Kills).toBe(1)
		t.expect(byId[1].Deaths).toBe(1)
		t.expect(byId[3].Score).toBe(1)
		t.expect(byId[5].Kills).toBe(1) -- MatchService counts the friendly splat as a kill ...
		t.expect(byId[5].Score).toBe(0) -- ... but it does not score
		t.expect(results.ModeData.TeamSplats).toEqual({ 3, 0 })
		t.expect(errorLines(h)).toEqual({})
	end)

	t.it("enters sudden-death overtime on a tie at time and ends on the next team splat", function()
		local h = newHarness()
		local fake = h.Fake
		h.Machine:StartMatch({ ModeId = "TeamDeathmatch", MapId = "TestMap", Duration = 20 })
		t.expect(runTo(h, "Playing", 30)).toBe(true)
		fake:Eliminate(2, 1)
		fake:Eliminate(1, 2)
		h:Run(21, STEP)
		t.expect(h.Machine:IsOvertime()).toBe(true)
		t.expect(h:Phase()).toBe("Playing")
		t.expect(fake:Callouts()).toContain("Overtime")
		fake:Eliminate(8, 6) -- a friendly splat in overtime does not decide it
		h:Run(1, STEP)
		t.expect(h:Phase()).toBe("Playing")
		fake:Eliminate(1, 4)
		t.expect(runTo(h, "Results", 10)).toBe(true)
		local results = h.Ended[1]
		t.expect(results.Winner).toEqual({ Kind = "Team", TeamId = 2, Reason = "Sudden death" })
		t.expect(results.ModeData.Overtime).toBe(true)
		t.expect(results.Teams).toEqual({ { TeamId = 1, Score = 1 }, { TeamId = 2, Score = 2 } })
		t.expect(errorLines(h)).toEqual({})
	end)

	t.it("calls a draw when the overtime cap runs out still tied", function()
		local h = newHarness(function(config: any)
			config.Overtime.MaxDuration = 5
		end)
		h.Machine:StartMatch({ ModeId = "TeamDeathmatch", MapId = "TestMap", Duration = 15 })
		t.expect(runTo(h, "Playing", 30)).toBe(true)
		t.expect(runTo(h, "Results", 40)).toBe(true)
		local results = h.Ended[1]
		t.expect(results.Winner).toEqual({ Kind = "Draw", Reason = "Tie" })
		t.expect(results.ModeData.Overtime).toBe(true)
		t.expect(results.DurationPlayed).toBeCloseTo(20, 0.3)
		t.expect(errorLines(h)).toEqual({})
	end)
end
