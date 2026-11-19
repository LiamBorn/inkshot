--!strict
-- DuelMode on the real MatchMachine (Chat 09's MatchFakes): respawns stay off inside rounds and are
-- opened by the mode between rounds (through MatchContext:SetRespawnEnabled -> RespawnService),
-- RespawnService.Respawned reaches the mode, and a 1v1 first to 2 rounds ends with valid results.

local ServerScriptService = game:GetService("ServerScriptService")

local DuelMode = require(ServerScriptService.Server.Modes.DuelMode)
local MatchFakes = require(script.Parent.Parent.Parent.Match.Support.MatchFakes)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local STEP = 0.1

local function runTo(h: MatchFakes.Harness, phase: string, maxSeconds: number): boolean
	return h:RunUntil(function(): boolean
		return h:Phase() == phase
	end, maxSeconds, STEP)
end

return function(t: TestKit.Context)
	t.it("toggles respawns around rounds and plays a 1v1 to two round wins", function()
		local h = MatchFakes.harness({
			Modes = { DuelMode },
			Combatants = { MatchFakes.combatant(1, "Bot"), MatchFakes.combatant(2, "Bot") },
		})
		local fake = h.Fake
		h.Machine:StartMatch({ ModeId = "Duel", MapId = "TestMap", ScoreLimit = 2, TeamSize = 1 })
		t.expect(fake.Combatants[1].TeamId).toBe(1)
		t.expect(fake.Combatants[2].TeamId).toBe(2)
		local delays = fake:CallsNamed("SetRespawnDelay")
		t.expect(delays[#delays][1]).toBe(2)
		t.expect(runTo(h, "Playing", 30)).toBe(true)
		t.expect(fake.RespawnEnabled).toBe(false)

		-- Round 1: 1 splats 2; the mode opens respawns for the intermission.
		h:Run(1, STEP)
		fake:Eliminate(2, 1)
		h:Run(0.2, STEP)
		t.expect(fake.RespawnEnabled).toBe(true)
		-- RespawnService brings 2 back; after the 4 s intermission round 2 starts, respawns off again.
		fake.Signals.Respawned:Fire(fake.Combatants[2])
		h:Run(4.5, STEP)
		t.expect(fake.RespawnEnabled).toBe(false)
		t.expect(h:Phase()).toBe("Playing")

		-- Round 2 decides the duel.
		fake:Eliminate(2, 1)
		t.expect(runTo(h, "Ended", 2)).toBe(true)
		t.expect(runTo(h, "Results", 10)).toBe(true)
		local results = h.Ended[1]
		t.expect(results.Winner).toEqual({ Kind = "Team", TeamId = 1, Reason = "Rounds won" })
		t.expect(results.Teams).toEqual({ { TeamId = 1, Score = 2 }, { TeamId = 2, Score = 0 } })
		t.expect(results.ModeData.TeamSize).toBe(1)
		t.expect(#results.ModeData.Rounds).toBe(2)
		local banners: { string } = {}
		for _, payload in fake:MessagesNamed("Notify") do
			if payload.Kind == "Banner" then
				table.insert(banners, payload.Data.Id)
			end
		end
		t.expect(banners).toEqual({ "RoundStart", "RoundOver", "RoundStart", "RoundOver" })
		for _, line in h.Log do
			t.expect(string.sub(line, 1, 5)).never.toBe("ERROR")
		end
	end)
end
