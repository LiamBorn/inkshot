--!strict
-- CaptureTheFlagMode on the real MatchMachine (Chat 09's MatchFakes) with the real FlagRules
-- producing the objective events, as ObjectiveService does live: objectives are set up in Loading
-- and cleared at Resetting, flag events score and are announced, the capture limit ends the match,
-- and events after the end are ignored.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CaptureTheFlagMode = require(ServerScriptService.Server.Modes.CaptureTheFlagMode)
local FlagRules = require(ServerScriptService.Server.Services.ObjectiveService.FlagRules) -- (audit 2026-11-13, round 4: shared#37) server only
local MatchFakes = require(script.Parent.Parent.Parent.Match.Support.MatchFakes)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local STEP = 0.1
local HOMES = { [1] = Vector3.new(0, 0, -62), [2] = Vector3.new(0, 0, 62) }

local function runTo(h: MatchFakes.Harness, phase: string, maxSeconds: number): boolean
	return h:RunUntil(function(): boolean
		return h:Phase() == phase
	end, maxSeconds, STEP)
end

return function(t: TestKit.Context)
	t.it("scores FlagRules captures through the match and ends at the capture limit", function()
		local roster = {}
		for id = 1, 4 do
			table.insert(roster, MatchFakes.combatant(id, "Bot"))
		end
		local h = MatchFakes.harness({ Modes = { CaptureTheFlagMode }, Combatants = roster })
		local fake = h.Fake
		h.Machine:StartMatch({ ModeId = "CaptureTheFlag", MapId = "TestMap", ScoreLimit = 2 })
		t.expect(fake:CallsNamed("SetupObjectives")[1][1]).toBe("CaptureTheFlag")
		t.expect(runTo(h, "Playing", 30)).toBe(true)

		local rules = FlagRules.new()
		rules:AddFlag("Flag1", 1, HOMES[1])
		rules:AddFlag("Flag2", 2, HOMES[2])
		local positions: { [number]: Vector3 } = {}
		local now = 0
		local function tick()
			now += 0.05
			local participants = {}
			for id, combatant in fake.Combatants do
				table.insert(participants, {
					Id = id,
					TeamId = combatant.TeamId,
					Position = positions[id],
					Alive = true,
					CanCarry = true,
				})
			end
			for _, event in rules:Step(now, participants) do
				fake.Signals.ObjectiveEvent:Fire(event)
			end
			h:Run(STEP, STEP)
		end

		-- Combatant 1 (team 1) runs team 2's flag home twice; 2 (team 2) stays out of the way.
		t.expect(fake.Combatants[1].TeamId).toBe(1)
		for _ = 1, 2 do
			positions[1] = HOMES[2]
			tick()
			t.expect(rules:GetCarried(1)).toBe("Flag2")
			positions[1] = HOMES[1]
			tick()
		end
		t.expect(runTo(h, "Ended", 2)).toBe(true)
		-- A capture after the end changes nothing.
		fake.Signals.ObjectiveEvent:Fire({
			ObjectiveId = "Flag1",
			Kind = "FlagCaptured",
			CombatantId = 2,
			TeamId = 2,
			Data = { FlagTeamId = 1 },
		})
		t.expect(runTo(h, "Results", 10)).toBe(true)
		local results = h.Ended[1]
		t.expect(results.Winner).toEqual({ Kind = "Team", TeamId = 1, Reason = "Capture limit" })
		t.expect(results.Teams).toEqual({ { TeamId = 1, Score = 2 }, { TeamId = 2, Score = 0 } })
		t.expect(results.ModeData.Players[1]).toEqual({ CombatantId = 1, Captures = 2, Returns = 0, Pickups = 2 })

		local banners: { string } = {}
		for _, payload in fake:MessagesNamed("Notify") do
			if payload.Kind == "Banner" then
				table.insert(banners, payload.Data.Id)
			end
		end
		t.expect(banners).toEqual({ "FlagTaken", "FlagCaptured", "FlagTaken", "FlagCaptured" })

		t.expect(h:RunUntil(function(): boolean
			return h:Phase() == "Waiting" or h:Phase() == "Lobby"
		end, 60, STEP)).toBe(true) -- the default Results phase is the judge reveal + the results screen
		t.expect(fake:CountCalls("ClearObjectives") >= 1).toBe(true)
		for _, line in h.Log do
			t.expect(string.sub(line, 1, 5)).never.toBe("ERROR")
		end
	end)
end
