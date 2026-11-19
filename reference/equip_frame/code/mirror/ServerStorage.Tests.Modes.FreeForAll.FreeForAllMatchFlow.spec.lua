--!strict
-- FreeForAllMode driven by the real MatchMachine on Chat 09's fake environment (MatchFakes, which
-- uses the real TeamManager): per-combatant paint owners (each ink friendly only to its owner),
-- live combatant scores, the splat limit and a Combatant winner that passes MatchService's
-- validation; a quiet match is a draw at time.

local ServerScriptService = game:GetService("ServerScriptService")

local FreeForAllMode = require(ServerScriptService.Server.Modes.FreeForAllMode)
local MatchFakes = require(script.Parent.Parent.Parent.Match.Support.MatchFakes)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local STEP = 0.1

local function newHarness(count: number): MatchFakes.Harness
	local roster = {}
	for id = 1, count do
		table.insert(roster, MatchFakes.combatant(id, "Bot"))
	end
	return MatchFakes.harness({ Modes = { FreeForAllMode }, Combatants = roster })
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
	t.it("gives every combatant its own ink, scores splats live and ends at the splat limit", function()
		local h = newHarness(6)
		local fake = h.Fake
		h.Machine:StartMatch({ ModeId = "FreeForAll", MapId = "TestMap", ScoreLimit = 2 })
		local owners: { [number]: boolean } = {}
		for id, combatant in fake.Combatants do
			t.expect(combatant.TeamId).toBe(0)
			t.expect(combatant.PaintOwnerId > 0).toBe(true)
			t.expect(owners[combatant.PaintOwnerId]).toBeNil()
			owners[combatant.PaintOwnerId] = true
			-- Friendly only to its owner, hostile to everyone else.
			t.expect(fake.Teams:GetInkRelation(id, combatant.PaintOwnerId)).toBe("Friendly")
			local other = if id == 1 then fake.Combatants[2] else fake.Combatants[1]
			t.expect(fake.Teams:GetInkRelation(id, other.PaintOwnerId)).toBe("Hostile")
			t.expect(fake.Teams:AreHostile(id, other.Id)).toBe(true)
		end
		local delays = fake:CallsNamed("SetRespawnDelay")
		t.expect(delays[#delays][1]).toBe(3)

		t.expect(runTo(h, "Playing", 30)).toBe(true)
		fake:Eliminate(2, 5)
		h:Run(0.5, STEP)
		local updates = fake:MessagesNamed("MatchScoreUpdated")
		local last = updates[#updates]
		t.expect(last.Hidden).toBe(false)
		t.expect(last.Teams).toEqual({})
		local byId: { [number]: number } = {}
		for _, entry in last.Combatants do
			byId[entry.Id] = entry.Score
		end
		t.expect(byId[5]).toBe(1)

		fake:Eliminate(3, 5)
		t.expect(runTo(h, "Results", 10)).toBe(true)
		local results = h.Ended[1]
		t.expect(results.Winner).toEqual({ Kind = "Combatant", CombatantId = 5, Reason = "Score limit" })
		t.expect(results.Teams).toEqual({})
		t.expect(#results.Combatants).toBe(6)
		t.expect(results.ModeData.Standings[1].CombatantId).toBe(5)
		t.expect(errorLines(h)).toEqual({})
	end)

	t.it("calls a quiet match a draw at time", function()
		local h = newHarness(3)
		h.Machine:StartMatch({ ModeId = "FreeForAll", MapId = "TestMap", Duration = 12 })
		t.expect(runTo(h, "Results", 40)).toBe(true)
		local results = h.Ended[1]
		t.expect(results.Winner).toEqual({ Kind = "Draw", Reason = "Tie" })
		t.expect(h.Machine:IsOvertime()).toBe(false)
		t.expect(errorLines(h)).toEqual({})
	end)
end
