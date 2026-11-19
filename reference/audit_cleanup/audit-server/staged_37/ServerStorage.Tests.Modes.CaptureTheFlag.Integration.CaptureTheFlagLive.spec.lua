--!strict
--[[
	Integration (playtest, Server datamodel, through the DevBridge):
		game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "CaptureTheFlag/Integration" })

	On the LIVE services: ModeService registered Capture the Flag at boot; a real short CTF on
	SpecArena between three real bots (A1, A2 on team 1, B1 on team 2). ObjectiveService sets the
	flags up at SpecArena's spawn-pad fallback bases (no FlagBase markers yet) and runs the rules
	on the bots' real root positions and character states (moved by hand): pickup by touch, drop on
	a real DamageService splat, return by the owning team's touch, the squid-form restriction, a
	drop request, captures at the own base, the capture limit, and the cleanup at Resetting.
	The match roster and the flag participants are limited to the bots (the Studio player watches).
	Skipped in Edit mode. Restores every override it sets and removes its bots.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local FlagConfig = require(ServerScriptService.Server.Services.ObjectiveService.FlagConfig) -- (audit 2026-11-13, round 4: shared#37) server only
local LiveMatch = require(script.Parent.Parent.Parent.TeamDeathmatch.Support.LiveMatch)
local TestKit = require(script.Parent.Parent.Parent.Parent.Parent.DevTools.TestKit)

local STATE = CharacterState.Id

return function(t: TestKit.Context)
	if not LiveMatch.available() then
		t.skip("Capture the Flag integration (needs a playtest: Server datamodel)", function() end)
		return
	end

	local session = LiveMatch.new()
	local services = session.Services
	local objectives = services.ObjectiveService
	local character = services.CharacterService

	t.afterEach(function()
		pcall(function()
			objectives:SetEnvironmentOverrides(nil)
		end)
		session:Cleanup()
	end)

	local function flagState(objectiveId: string): any
		return objectives:GetObjectiveState(objectiveId)
	end

	-- Stands the bot's root just above `point` (the rules tick samples it within 50 ms).
	local function place(id: number, point: Vector3)
		local root = character:GetRootPart(id)
		if root ~= nil then
			root.AssemblyLinearVelocity = Vector3.zero
			root.CFrame = CFrame.new(point + Vector3.new(0, 3, 0))
		end
	end

	-- A legal transition from the bot's current state into one of `targets`.
	local function setStateAmong(id: number, targets: { number }): boolean
		local current = character:GetState(id)
		for _, target in targets do
			if CharacterState.CanTransition(current, target) and character:SetState(id, target, "Chat 15 CTF spec") then
				return true
			end
		end
		return false
	end

	t.it("ModeService registered Capture the Flag at boot, and SpecArena supports it", function()
		local definition = services.ModeService:Get("CaptureTheFlag")
		t.expect(definition).never.toBeNil()
		t.expect(definition).toBe(require(ServerScriptService.Server.Modes.CaptureTheFlagMode))
		t.expect(definition.UsesObjectives).toBe(true)
		t.expect(services.MapService:SupportsMode("SpecArena", "CaptureTheFlag")).toBe(true)
	end)

	t.it("plays a short CTF on SpecArena: pickup, splat drop, return, squid drop, drop request, captures", function()
		t.expect(session:Idle()).toBe(true)
		local ids = session:AddBots({ "CtfBotA1", "CtfBotB1", "CtfBotA2" })
		local bots = table.clone(ids)
		objectives:SetEnvironmentOverrides({
			IncludeCombatant = function(id: number): boolean
				return table.find(bots, id) ~= nil
			end,
		})
		local seen: { string } = {}
		session:Track(objectives.ObjectiveEvent:Connect(function(event: any)
			local data = event.Data or {}
			table.insert(seen, event.Kind .. ":" .. tostring(event.CombatantId) .. ":" .. tostring(data.Reason or data.FromBase))
		end))

		session:Start({ ModeId = "CaptureTheFlag", MapId = "SpecArena", Duration = 120, ScoreLimit = 2 })
		-- TeamService balanced the bots 2v1: the pair (A1, A2) attacks, B1 defends alone.
		local byTeam = session:Teams(ids)
		local teamA = if byTeam[1] ~= nil and #byTeam[1] == 2 then 1 else 2
		local teamB = 3 - teamA
		t.expect(#(byTeam[teamA] or {})).toBe(2)
		t.expect(#(byTeam[teamB] or {})).toBe(1)
		local a1, a2 = byTeam[teamA][1], byTeam[teamA][2]
		local b1 = byTeam[teamB][1]

		-- Loading set the flags up in front of SpecArena's pads (no markers), on the floor.
		t.expect(objectives:GetModeId()).toBe("CaptureTheFlag")
		t.expect(objectives:GetObjectiveIds()).toEqual({ "Flag1", "Flag2" })
		t.expect(flagState("Flag1").HomePosition).toBeCloseTo(Vector3.new(0, 0, -84 + FlagConfig.FallbackForward), 0.1)
		t.expect(flagState("Flag2").HomePosition).toBeCloseTo(Vector3.new(0, 0, 84 - FlagConfig.FallbackForward), 0.1)
		local ownFlag, enemyFlag = "Flag" .. teamA, "Flag" .. teamB -- A's flag, and the one A steals
		local homeOwn, homeEnemy = flagState(ownFlag).HomePosition, flagState(enemyFlag).HomePosition
		t.expect(flagState(enemyFlag).Status).toBe("Home")
		local runtime = Workspace:FindFirstChild("ActiveMap") and (Workspace :: any).ActiveMap:FindFirstChild("ObjectiveRuntime")
		t.expect(runtime ~= nil and #runtime:GetChildren() == 2).toBe(true)

		t.expect(session:WaitPhase("Playing", 5)).toBe(true)
		t.expect(session:WaitAlive(ids, 5)).toBe(true)

		-- A1 takes B's flag from its base, then is splatted: the flag drops on the floor.
		place(a1, homeEnemy)
		t.expect(session:WaitFor(function(): boolean
			return flagState(enemyFlag).CarrierId == a1
		end, 2)).toBe(true)
		local dropSpot = homeEnemy - Vector3.new(0, 0, 12 * math.sign(homeEnemy.Z)) -- toward the centre
		place(a1, dropSpot)
		task.wait(0.2)
		services.DamageService:Kill(a1, "Weapon", b1)
		t.expect(session:WaitFor(function(): boolean
			return flagState(enemyFlag).Status == "Dropped"
		end, 2)).toBe(true)
		local dropped = flagState(enemyFlag)
		t.expect(math.abs(dropped.Position.Y - homeEnemy.Y) < 1).toBe(true) -- snapped to the floor
		t.expect(dropped.ReturnAt - Workspace:GetServerTimeNow()).toBeCloseTo(FlagConfig.ReturnTime, 0.5)

		-- B1 touches its own dropped flag: it goes home.
		place(b1, dropped.Position)
		t.expect(session:WaitFor(function(): boolean
			return flagState(enemyFlag).Status == "Home"
		end, 2)).toBe(true)

		-- A2 takes it; turning into a squid drops it (and A2 cannot retake it at once).
		place(b1, homeOwn + Vector3.new(30, 0, 0)) -- out of the way, far from A's flag too
		place(a2, homeEnemy)
		t.expect(session:WaitFor(function(): boolean
			return flagState(enemyFlag).CarrierId == a2
		end, 2)).toBe(true)
		t.expect(setStateAmong(a2, { STATE.SquidDry, STATE.SquidAir })).toBe(true)
		t.expect(session:WaitFor(function(): boolean
			return flagState(enemyFlag).Status == "Dropped"
		end, 2)).toBe(true)
		t.expect(setStateAmong(a2, { STATE.KidGround, STATE.KidAir })).toBe(true)
		place(a2, flagState(enemyFlag).Position)
		task.wait(0.3)
		t.expect(flagState(enemyFlag).Status).toBe("Dropped") -- still cooling down
		t.expect(session:WaitFor(function(): boolean
			return flagState(enemyFlag).CarrierId == a2
		end, FlagConfig.PickupCooldown + 1.5)).toBe(true)

		-- A drop request (the RequestObjectiveAction path), then A2 retakes it and scores twice.
		t.expect(objectives:DropFlag(a2, "Request")).toBe(true)
		t.expect(flagState(enemyFlag).Status).toBe("Dropped")
		t.expect(session:WaitFor(function(): boolean
			return flagState(enemyFlag).CarrierId == a2
		end, FlagConfig.PickupCooldown + 1.5)).toBe(true)
		place(a2, homeOwn)
		t.expect(session:WaitFor(function(): boolean
			return flagState(enemyFlag).Status == "Home"
		end, 2)).toBe(true)
		place(a2, homeEnemy)
		t.expect(session:WaitFor(function(): boolean
			return flagState(enemyFlag).CarrierId == a2
		end, 2)).toBe(true)
		place(a2, homeOwn)
		t.expect(session:WaitFor(function(): boolean
			return #session.Results > 0
		end, 5)).toBe(true)

		local results = session.Results[1]
		t.expect(results.ModeId).toBe("CaptureTheFlag")
		t.expect(results.Winner).toEqual({ Kind = "Team", TeamId = teamA, Reason = "Capture limit" })
		t.expect(results.Teams).toEqual({
			{ TeamId = 1, Score = if teamA == 1 then 2 else 0 },
			{ TeamId = 2, Score = if teamA == 2 then 2 else 0 },
		})
		local players: { [number]: any } = {}
		for _, entry in results.ModeData.Players do
			players[entry.CombatantId] = entry
		end
		t.expect(players[a2]).toEqual({ CombatantId = a2, Captures = 2, Returns = 0, Pickups = 4 })
		t.expect(players[b1].Returns).toBe(1)
		t.expect(players[a1].Pickups).toBe(1)
		local rows = LiveMatch.rowsById(results)
		t.expect(rows[a2].Score).toBe(2)
		t.expect(rows[a1].Deaths).toBe(1)
		t.expect(rows[b1].Kills).toBe(1)

		t.expect(seen).toEqual({
			"FlagTaken:" .. a1 .. ":true",
			"FlagDropped:" .. a1 .. ":Splatted",
			"FlagReturned:" .. b1 .. ":Touch",
			"FlagTaken:" .. a2 .. ":true",
			"FlagDropped:" .. a2 .. ":Squid",
			"FlagTaken:" .. a2 .. ":false",
			"FlagDropped:" .. a2 .. ":Request",
			"FlagTaken:" .. a2 .. ":false",
			"FlagCaptured:" .. a2 .. ":nil",
			"FlagTaken:" .. a2 .. ":true",
			"FlagCaptured:" .. a2 .. ":nil",
		})

		-- Resetting cleared the objectives and their visuals.
		t.expect(session:WaitFor(function(): boolean
			return session:Idle()
		end, 10)).toBe(true)
		t.expect(objectives:GetModeId()).toBeNil()
		t.expect(objectives:GetObjectiveIds()).toEqual({})
		local activeMap = Workspace:FindFirstChild("ActiveMap")
		t.expect(activeMap == nil or activeMap:FindFirstChild("ObjectiveRuntime") == nil).toBe(true)
	end)
end
