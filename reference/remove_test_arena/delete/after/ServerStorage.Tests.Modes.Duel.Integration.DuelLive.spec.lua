--!strict
--[[
	Integration (playtest, Server datamodel, through the DevBridge):
		game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "Duel/Integration" })

	On the LIVE services: ModeService registered Duels at boot; a real 2v2 duel (first to 2 rounds)
	on SpecArena between four real bots: RespawnService stays disabled inside a round (a splatted
	fighter stays down while its partner fights on), wiping a side wins the round, the mode opens
	respawns for the intermission (2 s delay) and closes them when the next round starts, and the
	second round win ends the duel with round-by-round results.
	The roster is limited to the bots. Skipped in Edit mode. Restores every override it sets.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local LiveMatch = require(script.Parent.Parent.Parent.TeamDeathmatch.Support.LiveMatch)
local TestKit = require(script.Parent.Parent.Parent.Parent.Parent.DevTools.TestKit)

return function(t: TestKit.Context)
	if not LiveMatch.available() then
		t.skip("Duels integration (needs a playtest: Server datamodel)", function() end)
		return
	end

	local session = LiveMatch.new()
	local services = session.Services

	t.afterEach(function()
		session:Cleanup()
	end)

	t.it("ModeService registered Duels at boot, and SpecArena supports it", function()
		local definition = services.ModeService:Get("Duel")
		t.expect(definition).never.toBeNil()
		t.expect(definition).toBe(require(ServerScriptService.Server.Modes.DuelMode))
		t.expect(definition.RespawnRules.Enabled).toBe(false)
		t.expect(services.MapService:SupportsMode("SpecArena", "Duel")).toBe(true)
	end)

	t.it("plays a 2v2 duel to two round wins: no respawn inside a round, respawns between rounds", function()
		t.expect(session:Idle()).toBe(true)
		local ids = session:AddBots({ "DuelBot1", "DuelBot2", "DuelBot3", "DuelBot4" })
		session:Start({ ModeId = "Duel", MapId = "SpecArena", Duration = 90, ScoreLimit = 2, TeamSize = 2 })
		t.expect(ReplicatedStorage:GetAttribute(Keys.MatchAttributes.ModeId)).toBe("Duel")
		local byTeam = session:Teams(ids)
		t.expect(#(byTeam[1] or {})).toBe(2)
		t.expect(#(byTeam[2] or {})).toBe(2)
		local a1, a2 = byTeam[1][1], byTeam[1][2]
		local b1, b2 = byTeam[2][1], byTeam[2][2]

		local respawn = services.RespawnService
		local damage = services.DamageService
		t.expect(session:WaitPhase("Playing", 5)).toBe(true)
		t.expect(respawn:IsEnabled()).toBe(false)
		t.expect(respawn:GetDelay()).toBe(2)
		t.expect(session:WaitAlive(ids, 5)).toBe(true)

		-- Round 1: B1 falls and stays down (no respawn inside the round) while B2 fights on.
		damage:Kill(b1, "Weapon", a1)
		task.wait(3)
		t.expect(damage:IsAlive(b1)).toBe(false)
		t.expect(respawn:IsEnabled()).toBe(false)
		t.expect(services.MatchService:GetPhase()).toBe("Playing")
		damage:Kill(b2, "Weapon", a2) -- side B wiped: round 1 to side A, respawns open
		t.expect(session:WaitFor(function(): boolean
			return respawn:IsEnabled()
		end, 2)).toBe(true)
		t.expect(session:WaitAlive({ b1, b2 }, 6)).toBe(true)
		-- The next round closes respawns again.
		t.expect(session:WaitFor(function(): boolean
			return not respawn:IsEnabled()
		end, 8)).toBe(true)

		-- Round 2: side A wipes side B again and wins the duel.
		damage:Kill(b2, "Weapon", a1)
		damage:Kill(b1, "Weapon", a1)
		t.expect(session:WaitFor(function(): boolean
			return #session.Results > 0
		end, 6)).toBe(true)

		local results = session.Results[1]
		t.expect(results.ModeId).toBe("Duel")
		t.expect(results.Winner).toEqual({ Kind = "Team", TeamId = 1, Reason = "Rounds won" })
		t.expect(results.Teams).toEqual({ { TeamId = 1, Score = 2 }, { TeamId = 2, Score = 0 } })
		t.expect(results.ModeData.RoundWins).toEqual({ 2, 0 })
		t.expect(results.ModeData.TeamSize).toBe(2)
		t.expect(#results.ModeData.Rounds).toBe(2)
		for _, record in results.ModeData.Rounds do
			t.expect(record.WinnerTeamId).toBe(1)
			t.expect(record.Reason).toBe("Elimination")
		end
		local rows = LiveMatch.rowsById(results)
		t.expect(rows[a1].Score).toBe(3)
		t.expect(rows[a2].Score).toBe(1)
		t.expect(rows[b1].Deaths).toBe(2)
		t.expect(rows[b2].Deaths).toBe(2)
		t.expect(session:WaitFor(function(): boolean
			return session:Idle()
		end, 10)).toBe(true)
		-- After the duel everyone respawns as usual.
		t.expect(respawn:IsEnabled()).toBe(true)
	end)
end
