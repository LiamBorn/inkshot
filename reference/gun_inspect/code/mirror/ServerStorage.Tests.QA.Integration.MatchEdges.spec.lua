--!strict
--[[
	QA/Integration/MatchEdges — match-lifecycle edge cases on the LIVE services with real bots
	(playtest, Server datamodel, through the DevBridge):
		game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "QA/Integration/MatchEdges" })

	  * splats at the very end of a match (last moment of FinalPhase, during Results) never leave a
	    combatant stuck dead in the lobby;
	  * a Team Deathmatch tied at time goes to sudden-death overtime and the next splat wins;
	  * a sea splat credited to an attacker who already left the match is handled;
	  * a match whose whole roster leaves still ends and resets;
	  * a match cancelled while Loading resets to the lobby with one map.
	The roster is limited to the bots (LiveMatch), so the Studio player only watches and nothing is
	granted to their profile. Every case asserts that no server error was logged meanwhile.
	Owner: Chat 26 (QA).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local LiveMatch = require(script.Parent.Parent.Parent.Modes.TeamDeathmatch.Support.LiveMatch)
local QaKit = require(script.Parent.Parent.Support.QaKit)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local ALLOWED_LOG: { string } = {} -- every warning in the window is reviewed (Log:Error prints warnings)

return function(t: TestKit.Context)
	if not LiveMatch.available() then
		t.skip("match edge cases (needs a playtest: Server datamodel)", function() end)
		return
	end

	local session = LiveMatch.new()
	local S = session.Services
	for name, service in QaKit.services({ "MovementValidationService" }) do
		S[name] = service
	end
	local capture: QaKit.LogCapture? = nil

	t.beforeEach(function()
		capture = QaKit.captureLog()
	end)

	t.afterEach(function()
		session:Cleanup()
		if capture ~= nil then
			capture:Stop()
			capture = nil
		end
	end)

	local function expectNoErrors()
		t.expect((capture :: QaKit.LogCapture):Problems(ALLOWED_LOG)).toEqual({})
	end

	local function aliveAndSane(id: number): boolean
		local state = S.CharacterService:GetState(id)
		return S.DamageService:IsAlive(id)
			and CharacterState.GetInfo(state).Alive
			and S.CharacterService:GetRootPart(id) ~= nil
			and #QaKit.recordProblems(id) == 0
	end

	t.it("splats in the last moment and during Results never leave anyone stuck dead in the lobby", function()
		t.expect(session:Idle()).toBe(true)
		local ids = session:AddBots({ "QaEndA", "QaEndB" })
		local a, b = ids[1], ids[2]
		session:Start({ ModeId = "TeamDeathmatch", MapId = "TestArena", Duration = 4, ScoreLimit = 50, TeamSize = 1 })
		t.expect(session:WaitPhase("Playing", 5)).toBe(true)
		t.expect(session:WaitAlive(ids, 6)).toBe(true)
		-- A falls in the last quarter second of the match.
		t.expect(session:WaitFor(function(): boolean
			local remaining = S.MatchService:GetTimeRemaining()
			return remaining ~= nil and remaining <= 0.25
		end, 8)).toBe(true)
		S.DamageService:Kill(a, "Weapon", b)
		-- B falls while the results are shown.
		t.expect(session:WaitPhase("Results", 6)).toBe(true)
		S.DamageService:Kill(b, "Environment", nil)
		t.expect(session:WaitFor(function(): boolean
			return session:Idle()
		end, 10)).toBe(true)
		-- Back in the lobby both come back alive, with sane records, within the lobby respawn delay.
		t.expect(session:WaitFor(function(): boolean
			return aliveAndSane(a) and aliveAndSane(b)
		end, 12)).toBe(true)
		t.expect(ReplicatedStorage:GetAttribute(Keys.MatchAttributes.MatchPhase) ~= "Playing").toBe(true)
		expectNoErrors()
	end)

	t.it("a Team Deathmatch tied at time goes to sudden-death overtime and the next splat wins", function()
		local ids = session:AddBots({ "QaOtA", "QaOtB" })
		local a, b = ids[1], ids[2]
		session:Start({ ModeId = "TeamDeathmatch", MapId = "TestArena", Duration = 3, ScoreLimit = 50, TeamSize = 1 })
		t.expect(session:WaitPhase("Playing", 5)).toBe(true)
		t.expect(session:WaitAlive(ids, 6)).toBe(true)
		t.expect(session:WaitFor(function(): boolean
			return S.MatchService:IsOvertime()
		end, 8)).toBe(true)
		t.expect(S.MatchService:GetPhase()).toBe("Playing")
		task.wait(0.5)
		t.expect(S.MatchService:GetPhase()).toBe("Playing") -- still tied: overtime keeps going
		S.DamageService:Kill(b, "Weapon", a)
		t.expect(session:WaitFor(function(): boolean
			return #session.Results > 0
		end, 6)).toBe(true)
		local results = session.Results[1]
		t.expect(results.Winner.Kind).toBe("Team")
		t.expect(results.Winner.TeamId).toBe(S.TeamService:GetTeam(a))
		t.expect(results.Winner.Reason).toBe("Sudden death")
		expectNoErrors()
	end)

	t.it("a sea splat credited to an attacker who already left is handled", function()
		local ids = session:AddBots({ "QaCreditA", "QaCreditB", "QaCreditC" })
		session:Start({ ModeId = "TeamDeathmatch", MapId = "TestArena", Duration = 60, ScoreLimit = 50, TeamSize = 2 })
		t.expect(session:WaitPhase("Playing", 5)).toBe(true)
		t.expect(session:WaitAlive(ids, 6)).toBe(true)
		local byTeam = session:Teams(ids)
		local big = if #(byTeam[1] or {}) == 2 then 1 else 2
		local attacker = byTeam[big][1]
		local victim = byTeam[3 - big][1]
		S.CharacterService:RemoveModifier(victim, CharacterState.Modifier.SpawnProtected)
		local hit = S.DamageService:ApplyDamage({
			VictimId = victim,
			AttackerId = attacker,
			Amount = 30,
			SourceKind = "Weapon",
			WeaponId = "InkAK",
		})
		t.expect(hit.Applied > 0).toBe(true)
		local deathsBefore = S.MatchService:GetStat(victim, "Deaths")
		-- The attacker leaves; the victim then drops into the sea far outside the map.
		S.CharacterService:UnregisterBot(attacker)
		table.remove(session.Bots, table.find(session.Bots, attacker) :: number)
		local root = S.CharacterService:GetRootPart(victim) :: BasePart
		S.MovementValidationService:GrantGrace(victim, 3)
		root.Anchored = true
		root.CFrame = CFrame.new(0, -40, 4000)
		t.expect(session:WaitFor(function(): boolean
			return not S.DamageService:IsAlive(victim)
		end, 4)).toBe(true)
		task.wait(0.3)
		t.expect(S.MatchService:GetPhase()).toBe("Playing")
		t.expect(S.MatchService:GetStat(victim, "Deaths")).toBe(deathsBefore + 1)
		root.Anchored = false
		expectNoErrors()
	end)

	t.it("a match whose whole roster leaves still ends and resets", function()
		local ids = session:AddBots({ "QaGoneA", "QaGoneB" })
		session:Start({ ModeId = "TeamDeathmatch", MapId = "TestArena", Duration = 4, ScoreLimit = 50, TeamSize = 1 })
		t.expect(session:WaitPhase("Playing", 5)).toBe(true)
		for _, id in ids do
			S.CharacterService:UnregisterBot(id)
		end
		table.clear(session.Bots)
		t.expect(session:WaitFor(function(): boolean
			return session:Idle()
		end, 12)).toBe(true) -- 4 s clock + short phases; before QA-01 it sat in overtime
		t.expect(#session.Results).toBe(1)
		t.expect(#session.Results[1].Combatants).toBe(0)
		-- QA-01: nobody is left to break the 0-0 tie, so no sudden death: a draw at time.
		t.expect(session.Results[1].Winner).toEqual({ Kind = "Draw", Reason = "Tie" })
		expectNoErrors()
	end)

	t.it("a match cancelled while Loading resets to the lobby with exactly one map", function()
		local ids = session:AddBots({ "QaCancelA", "QaCancelB" })
		session:Start({ ModeId = "TeamDeathmatch", MapId = "TestArena", Duration = 30, ScoreLimit = 50, TeamSize = 1 })
		t.expect(S.MatchService:GetPhase()).toBe("Loading")
		t.expect(S.MatchService:EndMatch("QA cancel")).toBe(true)
		t.expect(session:WaitFor(function(): boolean
			return session:Idle()
		end, 10)).toBe(true)
		local maps = 0
		for _, child in Workspace:GetChildren() do
			if child.Name == Keys.Instances.ActiveMap then
				maps += 1
			end
		end
		t.expect(maps).toBe(1)
		t.expect(session:WaitFor(function(): boolean
			return aliveAndSane(ids[1]) and aliveAndSane(ids[2])
		end, 12)).toBe(true)
		expectNoErrors()
	end)
end
