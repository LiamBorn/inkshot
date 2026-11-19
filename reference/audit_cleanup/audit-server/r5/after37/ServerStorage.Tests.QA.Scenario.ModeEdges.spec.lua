--!strict
--[[
	QA/Scenario/ModeEdges — per-mode edge cases on the LIVE services with real bots (playtest, Server
	datamodel, through the DevBridge; about a minute):
		game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "QA/Scenario/ModeEdges" })

	  * Duels: both fighters splatted on the same step is a drawn round ("Trade"); a side that leaves
	    forfeits; a duel tied when its clock runs out goes to sudden death and the next round decides;
	  * Free-for-all: two combatants reaching the splat limit on the same step (a trade) end the match
	    with exactly one winner, the first to get there;
	  * Gun Game at the last step: a bomb splat does not finish the ladder, a self-splat (sea) demotes
	    one step and re-equips the previous weapon, the next main-weapon splat at the top wins;
	  * Capture the Flag: a carrier who drops into the sea sends the flag home ("Lost"); a carrier who
	    leaves the match drops it where they stood ("Left").
	The roster is limited to the bots (LiveMatch). Every case asserts no server error was logged.
	Owner: Chat 26 (QA).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local GunGameConfig = require(ServerScriptService.Server.Modes.GunGameMode.GunGameConfig) -- (audit 2026-11-13, round 4: shared#37) server only
local LiveMatch = require(script.Parent.Parent.Parent.Modes.TeamDeathmatch.Support.LiveMatch)
local QaKit = require(script.Parent.Parent.Support.QaKit)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local ALLOWED_LOG: { string } = {} -- every warning in the window is reviewed (Log:Error prints warnings)

return function(t: TestKit.Context)
	if not LiveMatch.available() then
		t.skip("mode edge cases (needs a playtest: Server datamodel)", function() end)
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
		pcall(function()
			S.ObjectiveService:SetEnvironmentOverrides(nil)
		end)
		session:Cleanup()
		if capture ~= nil then
			capture:Stop()
			capture = nil
		end
	end)

	local function expectNoErrors()
		t.expect((capture :: QaKit.LogCapture):Problems(ALLOWED_LOG)).toEqual({})
	end

	local function waitResults(timeout: number): any
		t.expect(session:WaitFor(function(): boolean
			return #session.Results > 0
		end, timeout)).toBe(true)
		return session.Results[1]
	end

	local function forget(id: number)
		S.CharacterService:UnregisterBot(id)
		local index = table.find(session.Bots, id)
		if index ~= nil then
			table.remove(session.Bots, index)
		end
	end

	t.it("Duels: a trade is a drawn round, and a side that leaves forfeits", function()
		local ids = session:AddBots({ "QaDuelA", "QaDuelB" })
		session:Start({ ModeId = "Duel", MapId = "SpecArena", Duration = 90, ScoreLimit = 2, TeamSize = 1 })
		local byTeam = session:Teams(ids)
		local a, b = byTeam[1][1], byTeam[2][1]
		t.expect(session:WaitPhase("Playing", 5)).toBe(true)
		t.expect(session:WaitAlive(ids, 6)).toBe(true)
		S.DamageService:Kill(a, "Weapon", b)
		S.DamageService:Kill(b, "Weapon", a) -- same server step: a trade
		-- The intermission respawns both; the next round closes respawns again.
		t.expect(session:WaitFor(function(): boolean
			return S.RespawnService:IsEnabled()
		end, 3)).toBe(true)
		t.expect(session:WaitAlive(ids, 8)).toBe(true)
		t.expect(session:WaitFor(function(): boolean
			return not S.RespawnService:IsEnabled()
		end, 10)).toBe(true)
		forget(b)
		local results = waitResults(6)
		t.expect(results.Winner).toEqual({ Kind = "Team", TeamId = 1, Reason = "Forfeit" })
		-- Round 1: the trade scores nothing. Round 2: the leaver's side has no living fighter, so the
		-- running round goes to side 1 ("Elimination", DuelMode rule) before the forfeit ends the duel.
		t.expect(results.ModeData.Rounds[1].WinnerTeamId).toBe(0)
		t.expect(results.ModeData.Rounds[1].Reason).toBe("Trade")
		t.expect(results.ModeData.RoundWins).toEqual({ 1, 0 })
		t.expect(results.ModeData.Rounds[2].WinnerTeamId).toBe(1)
		t.expect(results.ModeData.ForfeitTeamId).toBe(2)
		expectNoErrors()
	end)

	t.it("Duels: a duel tied when its clock runs out goes to sudden death; the next round decides", function()
		local ids = session:AddBots({ "QaSuddenA", "QaSuddenB" })
		session:Start({ ModeId = "Duel", MapId = "SpecArena", Duration = 4, ScoreLimit = 3, TeamSize = 1 })
		local byTeam = session:Teams(ids)
		local a, b = byTeam[1][1], byTeam[2][1]
		t.expect(session:WaitPhase("Playing", 5)).toBe(true)
		t.expect(session:WaitAlive(ids, 6)).toBe(true)
		t.expect(session:WaitFor(function(): boolean
			return S.MatchService:IsOvertime()
		end, 10)).toBe(true)
		S.DamageService:Kill(b, "Weapon", a)
		local results = waitResults(6)
		t.expect(results.Winner).toEqual({ Kind = "Team", TeamId = 1, Reason = "Sudden death" })
		t.expect(results.ModeData.RoundWins).toEqual({ 1, 0 })
		t.expect(results.ModeData.Overtime).toBe(true)
		expectNoErrors()
	end)

	t.it("Free-for-all: a trade that brings two combatants to the limit has exactly one winner, the first", function()
		local ids = session:AddBots({ "QaFfaA", "QaFfaB", "QaFfaC" })
		local a, b = ids[1], ids[2]
		session:Start({ ModeId = "FreeForAll", MapId = "SpecArena", Duration = 60, ScoreLimit = 1 })
		t.expect(session:WaitPhase("Playing", 5)).toBe(true)
		t.expect(session:WaitAlive(ids, 6)).toBe(true)
		S.DamageService:Kill(b, "Weapon", a) -- A reaches the limit first ...
		S.DamageService:Kill(a, "Weapon", b) -- ... B on the same step
		local results = waitResults(6)
		t.expect(results.Winner).toEqual({ Kind = "Combatant", CombatantId = a, Reason = "Score limit" })
		local rows = LiveMatch.rowsById(results)
		t.expect(rows[a].Score).toBe(1)
		t.expect(rows[b].Score).toBe(1)
		expectNoErrors()
	end)

	t.it("Gun Game at the last step: bomb splats do not finish, a self-splat demotes, a weapon splat wins", function()
		local GunGameMode = require(ServerScriptService.Server.Modes.GunGameMode) :: any
		local ids = session:AddBots({ "QaGunA", "QaGunB", "QaGunC", "QaGunD" })
		local climber, victims = ids[1], { ids[2], ids[3], ids[4] }
		session:Start({ ModeId = "GunGame", MapId = "SpecArena", Duration = 150 })
		t.expect(session:WaitPhase("Playing", 5)).toBe(true)
		t.expect(session:WaitAlive(ids, 6)).toBe(true)
		local ladder = GunGameMode.ResolveLadder(nil)
		local weapons = S.WeaponService
		local nextVictim = 0
		local function splat(sourceKind: string)
			for _ = 1, 80 do
				nextVictim = nextVictim % #victims + 1
				local victim = victims[nextVictim]
				if S.DamageService:IsAlive(victim) then
					S.DamageService:Kill(victim, sourceKind, climber)
					return
				end
				task.wait(0.1)
			end
			error("no living victim to splat")
		end
		local function weaponOf(id: number): string?
			local loadout = weapons:GetLoadout(id)
			return if loadout ~= nil then loadout.WeaponId else nil
		end
		-- Climb to the last step.
		for _ = 1, (#GunGameConfig.Ladder - 1) * GunGameConfig.KillsPerLevel do
			splat("Weapon")
		end
		t.expect(weaponOf(climber)).toBe(ladder[#ladder])
		-- A bomb splat at the top does not finish the ladder.
		splat("Bomb")
		task.wait(0.3)
		t.expect(S.MatchService:GetPhase()).toBe("Playing")
		-- Falling into the sea (nobody credited) costs one step and re-equips the previous weapon.
		S.DamageService:Kill(climber, "Environment", nil)
		t.expect(session:WaitFor(function(): boolean
			return weaponOf(climber) == ladder[#ladder - 1]
		end, 5)).toBe(true)
		t.expect(session:WaitAlive({ climber }, 6)).toBe(true)
		t.expect(weaponOf(climber)).toBe(ladder[#ladder - 1])
		-- Back to the top and finish with the last weapon.
		for _ = 1, GunGameConfig.KillsPerLevel do
			splat("Weapon")
		end
		t.expect(weaponOf(climber)).toBe(ladder[#ladder])
		t.expect(S.MatchService:GetPhase()).toBe("Playing")
		splat("Weapon")
		local results = waitResults(6)
		t.expect(results.Winner).toEqual({ Kind = "Combatant", CombatantId = climber, Reason = "Ladder complete" })
		t.expect(LiveMatch.rowsById(results)[climber].Deaths).toBe(1)
		expectNoErrors()
	end)

	t.it("Capture the Flag: a carrier in the sea sends the flag home; a carrier who leaves drops it", function()
		local objectives = S.ObjectiveService
		local ids = session:AddBots({ "QaCtfA1", "QaCtfB1", "QaCtfA2" })
		local bots = table.clone(ids)
		objectives:SetEnvironmentOverrides({
			IncludeCombatant = function(id: number): boolean
				return table.find(bots, id) ~= nil
			end,
		})
		local events: { any } = {}
		session:Track(objectives.ObjectiveEvent:Connect(function(event: any)
			table.insert(events, event)
		end))
		session:Start({ ModeId = "CaptureTheFlag", MapId = "SpecArena", Duration = 120, ScoreLimit = 3, TeamSize = 2 })
		local byTeam = session:Teams(ids)
		local attackers = if #(byTeam[1] or {}) == 2 then byTeam[1] else byTeam[2]
		local attackTeam = S.TeamService:GetTeam(attackers[1])
		local enemyFlag = "Flag" .. tostring(3 - attackTeam)
		t.expect(session:WaitPhase("Playing", 5)).toBe(true)
		t.expect(session:WaitAlive(ids, 6)).toBe(true)
		local home = objectives:GetObjectiveState(enemyFlag).HomePosition
		local function place(id: number, point: Vector3)
			S.MovementValidationService:GrantGrace(id, 3)
			local root = S.CharacterService:GetRootPart(id) :: BasePart
			root.AssemblyLinearVelocity = Vector3.zero
			root.CFrame = CFrame.new(point + Vector3.new(0, 3, 0))
		end
		local function carrier(): number?
			return objectives:GetObjectiveState(enemyFlag).CarrierId
		end
		local function lastEventOf(kind: string): any
			for index = #events, 1, -1 do
				if events[index].Kind == kind and events[index].ObjectiveId == enemyFlag then
					return events[index]
				end
			end
			return nil
		end

		-- 1. The carrier drops into the sea far outside the map: the flag goes home ("Lost").
		local first = attackers[1]
		place(first, home)
		t.expect(session:WaitFor(function(): boolean
			return carrier() == first
		end, 3)).toBe(true)
		local root = S.CharacterService:GetRootPart(first) :: BasePart
		S.MovementValidationService:GrantGrace(first, 3)
		root.Anchored = true
		root.CFrame = CFrame.new(home.X, -40, home.Z + 4000 * math.sign(home.Z))
		t.expect(session:WaitFor(function(): boolean
			return not S.DamageService:IsAlive(first)
		end, 4)).toBe(true)
		t.expect(session:WaitFor(function(): boolean
			return objectives:GetObjectiveState(enemyFlag).Status == "Home"
		end, 3)).toBe(true)
		local returned = lastEventOf("FlagReturned")
		t.expect(returned ~= nil and returned.Data.Reason).toBe("Lost")
		t.expect(objectives:GetObjectiveState(enemyFlag).Position).toBeCloseTo(home, 0.1)

		-- 2. The second attacker takes it and leaves the match: it drops where they stood ("Left").
		local second = attackers[2]
		place(second, home)
		t.expect(session:WaitFor(function(): boolean
			return carrier() == second
		end, 3)).toBe(true)
		local spot = home - Vector3.new(0, 0, 10 * math.sign(home.Z))
		place(second, spot)
		task.wait(0.3)
		forget(second)
		table.remove(bots, table.find(bots, second) :: number)
		t.expect(session:WaitFor(function(): boolean
			return objectives:GetObjectiveState(enemyFlag).Status == "Dropped"
		end, 3)).toBe(true)
		local dropped = lastEventOf("FlagDropped")
		t.expect(dropped ~= nil and dropped.Data.Reason).toBe("Left")
		local resting = objectives:GetObjectiveState(enemyFlag).Position
		t.expect(QaKit.finiteVector(resting)).toBe(true)
		t.expect((resting - spot).Magnitude < 6).toBe(true)
		t.expect(S.MatchService:GetPhase()).toBe("Playing")
		expectNoErrors()
	end)
end
