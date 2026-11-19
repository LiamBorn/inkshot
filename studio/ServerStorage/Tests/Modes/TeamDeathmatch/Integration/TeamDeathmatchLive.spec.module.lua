--!strict
--[[
	Integration (playtest, Server datamodel, through the DevBridge):
		game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "TeamDeathmatch/Integration" })

	On the LIVE services: ModeService registered Team Deathmatch at boot; a real short Team Deathmatch
	on SpecArena between three real CharacterService bots (2v1 by TeamService's balancing) applies the
	mode's respawn and spawn rules, scores real DamageService eliminations (a friendly splat does not
	score), ends at the splat limit and publishes the results. The roster is limited to the bots.
	Skipped in Edit mode. Restores every override it sets and removes its bots.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local LiveMatch = require(script.Parent.Parent.Support.LiveMatch)
local TestKit = require(script.Parent.Parent.Parent.Parent.Parent.DevTools.TestKit)

return function(t: TestKit.Context)
	if not LiveMatch.available() then
		t.skip("Team Deathmatch integration (needs a playtest: Server datamodel)", function() end)
		return
	end

	local session = LiveMatch.new()
	local services = session.Services

	t.afterEach(function()
		session:Cleanup()
	end)

	t.it("ModeService registered Team Deathmatch at boot, and SpecArena supports it", function()
		local definition = services.ModeService:Get("TeamDeathmatch")
		t.expect(definition).never.toBeNil()
		t.expect(definition).toBe(require(ServerScriptService.Server.Modes.TeamDeathmatchMode))
		t.expect(table.isfrozen(definition)).toBe(true)
		t.expect(services.MapService:SupportsMode("SpecArena", "TeamDeathmatch")).toBe(true)
	end)

	t.it("plays a short Team Deathmatch on SpecArena: live rules, real splats, the splat limit ends it", function()
		t.expect(session:Idle()).toBe(true)
		local ids = session:AddBots({ "TdmBotA1", "TdmBotB1", "TdmBotA2" })
		local matchId = session:Start({ ModeId = "TeamDeathmatch", MapId = "SpecArena", Duration = 60, ScoreLimit = 2 })
		t.expect(ReplicatedStorage:GetAttribute(Keys.MatchAttributes.ModeId)).toBe("TeamDeathmatch")
		t.expect(services.MatchService:GetMatchSettings().ScoreLimit).toBe(2)

		-- TeamService balanced the three bots 2v1: A1 and A2 on the pair's team, B1 alone.
		local byTeam = session:Teams(ids)
		local teamA = if byTeam[1] ~= nil and #byTeam[1] == 2 then 1 else 2
		local teamB = 3 - teamA
		t.expect(#(byTeam[teamA] or {})).toBe(2)
		t.expect(#(byTeam[teamB] or {})).toBe(1)
		local a1, a2 = byTeam[teamA][1], byTeam[teamA][2]
		local b1 = byTeam[teamB][1]
		local function perTeam(scoreA: number, scoreB: number): { number }
			return if teamA == 1 then { scoreA, scoreB } else { scoreB, scoreA }
		end

		t.expect(session:WaitPhase("Playing", 5)).toBe(true)
		t.expect(services.RespawnService:IsEnabled()).toBe(true)
		t.expect(services.RespawnService:GetDelay()).toBe(5) -- (Chat 40) the wave H rotation modes respawn after 5 s
		t.expect(services.SpawnService:GetRules()).toEqual({ Strategy = "TeamBase", DropHeight = 18 })
		t.expect(session:WaitAlive(ids, 5)).toBe(true)

		local damage = services.DamageService
		damage:Kill(b1, "Weapon", a1) -- enemy splat: team A scores
		damage:Kill(a1, "Weapon", a2) -- friendly splat: a kill for MatchService, no score
		t.expect(services.MatchService:GetStat(a2, "Kills")).toBe(1)
		t.expect(services.MatchService:GetPhase()).toBe("Playing")

		-- B1 comes back after the 5 s respawn; the second enemy splat reaches the limit.
		t.expect(session:WaitAlive({ b1 }, 9)).toBe(true)
		damage:Kill(b1, "Weapon", a2)
		t.expect(session:WaitFor(function(): boolean
			return #session.Results > 0
		end, 6)).toBe(true)

		local results = session.Results[1]
		t.expect(results.MatchId).toBe(matchId)
		t.expect(results.ModeId).toBe("TeamDeathmatch")
		t.expect(results.Winner).toEqual({ Kind = "Team", TeamId = teamA, Reason = "Score limit" })
		local splats = perTeam(2, 0)
		t.expect(results.Teams).toEqual({ { TeamId = 1, Score = splats[1] }, { TeamId = 2, Score = splats[2] } })
		t.expect(results.ModeData.TeamSplats).toEqual(splats)
		local rows = LiveMatch.rowsById(results)
		t.expect(rows[a1].Score).toBe(1)
		t.expect(rows[a1].Deaths).toBe(1)
		t.expect(rows[a2].Kills).toBe(2)
		t.expect(rows[a2].Score).toBe(1)
		t.expect(rows[b1].Deaths).toBe(2)
		t.expect(rows[b1].Score).toBe(0)
		t.expect(session:WaitFor(function(): boolean
			return session:Idle()
		end, 10)).toBe(true)
		for _, phase in { "Loading", "Intro", "Playing", "Ended", "Results", "Resetting" } do
			t.expect(session.Phases).toContain(phase)
		end
	end)
end
