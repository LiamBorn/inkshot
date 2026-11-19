--!strict
-- Audit/Server (audit 2026-11-13, decision 8) movement pull-backs and abandoned spawns, each behind its own switch (ON):
--   server_match#19 a move inside a spawn's grace past the budget measured from the spawn point is a teleport: reported
--                   (Medium) and pulled back to the spawn point (ValidationConfig.Movement.GracePullBack);
--   server_match#22 a second flight report without touching the ground pulls back to the last grounded position
--                   (ValidationConfig.Movement.FlightPullBack); bots are never pulled back;
--   server_match#23 a spawn flight abandoned by a death cancels its character (RespawnModel CANCEL_ABANDONED_SPAWNS, the
--                   environment's CancelSpawn, CharacterService:CancelSpawn).
-- ON and OFF are checked on each validator's / model's own copy of its switch (the configs are frozen).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Services = ServerScriptService.Server.Services
local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local CharacterService = require(Services.CharacterService)
local MovementValidator = require(Services.MovementValidationService.MovementValidator)
local ValidationConfig = require(Services.SecurityService.ValidationConfig)
local RespawnAdapter = require(Services.RespawnService.Adapter)
local RespawnModel = require(Services.RespawnService.RespawnModel)
local DamageFakes = require(script.Parent.Parent.Parent.Damage.Support.DamageFakes)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local Id = CharacterState.Id
local V = ValidationConfig.Movement
local TICK = 1 / 30
local ID = 7
local SPAWN = Vector3.new(0, 3, 0)

type Report = { Category: string, Severity: MovementValidator.Severity }

local function groundSample(time: number): MovementValidator.Sample
	return { Grounded = true, OwnerId = 0, Relation = "Neutral", Normal = Vector3.yAxis, Part = nil, Height = 0, Time = time }
end

local function airSample(time: number, height: number): MovementValidator.Sample
	return { Grounded = false, OwnerId = 0, Relation = "Neutral", Normal = nil, Part = nil, Height = height, Time = time }
end

local function setup(): (MovementValidator.Validator, { Report })
	local reports: { Report } = {}
	local validator = MovementValidator.new(function(_id: number, category: string, severity: MovementValidator.Severity, _detail: string)
		table.insert(reports, { Category = category, Severity = severity })
	end)
	return validator, reports
end

-- Turns one switch off on this validator / model only (its own copy of the frozen config's switch).
local function switchOff(object: any, field: string)
	object[field] = false
end

local function count(reports: { Report }, category: string): number
	local n = 0
	for _, report in reports do
		if report.Category == category then
			n += 1
		end
	end
	return n
end

-- Moves along +X at `speed` for `seconds` in `state` from `start` at `time` (grounded samples).
local function run(validator: MovementValidator.Validator, state: number, speed: number, seconds: number, start: Vector3, time: number): (Vector3, number)
	local position = start
	for _ = 1, math.floor(seconds / TICK + 0.5) do
		time += TICK
		position += Vector3.new(speed * TICK, 0, 0)
		validator:Observe(ID, time, position, groundSample(time), state)
	end
	return position, time
end

-- Rises at 30 studs/s to 20 studs above `from` and hovers there, drifting (a root that does not move at all is a frozen
-- client), until the validator pulls it back or `seconds` pass. Returns (the pull-back or nil, time, last position).
local function hover(validator: MovementValidator.Validator, from: Vector3, time: number, seconds: number): (Vector3?, number, Vector3)
	local stop = time + seconds
	local height = 0
	local position = from
	while time < stop do
		time += TICK
		height = math.min(height + 30 * TICK, 20)
		position = Vector3.new(position.X + 0.05, from.Y + height, from.Z)
		local _, back = validator:Observe(ID, time, position, airSample(time, height), Id.KidAir)
		if back ~= nil then
			return back, time, position
		end
	end
	return nil, time, position
end

-- A RespawnModel on a fake world (combatant 1 alive) whose environment records the CancelSpawn calls.
local function respawnHarness(): (any, any, any, { number })
	local world = DamageFakes.world()
	world.AddCombatant(1, { Team = 1 })
	local damage, signals = DamageFakes.damage(world)
	local env = world.RespawnEnv(signals.Eliminated)
	local cancelled: { number } = {}
	env.CancelSpawn = function(id: number)
		table.insert(cancelled, id)
	end
	local model = RespawnModel.new(env, { Respawned = Signal.new() :: any })
	model:Connect()
	return world, damage, model, cancelled
end

return function(t: TestKit.Context)
	t.it("the switches are ON in WIP", function()
		t.expect(V.GracePullBack).toBe(true)
		t.expect(V.FlightPullBack).toBe(true)
		local validator: any = (setup())
		t.expect(validator._gracePullBack).toBe(true)
		t.expect(validator._flightPullBack).toBe(true)
		local _world, damage, model = respawnHarness()
		t.expect(model._cancelAbandoned).toBe(true)
		model:Destroy()
		damage:Destroy()
	end)

	t.describe("server_match#19 a spawn's grace is judged from the spawn point", function()
		t.it("ON: a teleport inside the grace is reported (Medium) and pulled back to the spawn point", function()
			local validator, reports = setup()
			validator:Reset(ID, SPAWN, 0, V.SpawnGrace, true)
			local position, time = run(validator, Id.KidGround, 20, 0.2, SPAWN, 0) -- landed and running: inside the budget
			t.expect(#reports).toBe(0)
			local far = position + Vector3.new(300, 0, 0)
			time += TICK
			local _, back = validator:Observe(ID, time, far, groundSample(time), Id.KidGround)
			t.expect(back).toBe(SPAWN)
			t.expect(count(reports, "Movement.Teleport")).toBe(1)
			t.expect(reports[1].Severity).toBe("Medium")
			t.expect(validator:GetValidatedPosition(ID)).toBe(SPAWN)
			t.expect(validator:IsTrusted(ID, time)).toBe(false)
			-- still on the far side while the pull-back travels: pulled back again, silently
			time += TICK
			local _, again = validator:Observe(ID, time, far, groundSample(time), Id.KidGround)
			t.expect(again).toBe(SPAWN)
			-- the client has it and runs on from the spawn point: nothing more
			run(validator, Id.KidGround, 20, 1.5, SPAWN, time)
			t.expect(#reports).toBe(1)
		end)

		t.it("ON: a scripted state moves the point along (a super jump right after the spawn); a server move is not judged", function()
			local validator, reports = setup()
			validator:Reset(ID, SPAWN, 0, V.SpawnGrace, true)
			local position, time = run(validator, Id.SuperJumpTravel, 200, 0.5, SPAWN, 0) -- 100 studs, server-driven
			time += TICK
			local _, back = validator:Observe(ID, time, position + Vector3.new(1, 0, 0), groundSample(time), Id.KidGround)
			t.expect(back).toBeNil()
			-- GrantGrace (an admin teleport, a special's hand-back): the rest of that grace is not judged from the spawn point
			local moved, movedReports = setup()
			moved:Reset(ID, SPAWN, 0, V.SpawnGrace, true)
			moved:GrantGrace(ID, 1, 0.1)
			local _, after = moved:Observe(ID, 0.2, SPAWN + Vector3.new(300, 0, 0), groundSample(0.2), Id.KidGround)
			t.expect(after).toBeNil()
			t.expect(#reports + #movedReports).toBe(0)
		end)

		t.it("OFF: the same teleport is only distrusted (before)", function()
			local validator, reports = setup()
			switchOff(validator, "_gracePullBack")
			validator:Reset(ID, SPAWN, 0, V.SpawnGrace, true)
			local position, time = run(validator, Id.KidGround, 20, 0.2, SPAWN, 0)
			time += TICK
			local _, back = validator:Observe(ID, time, position + Vector3.new(300, 0, 0), groundSample(time), Id.KidGround)
			t.expect(back).toBeNil()
			t.expect(#reports).toBe(0)
			t.expect(validator:IsTrusted(ID, time)).toBe(false)
		end)
	end)

	t.describe("server_match#22 flight is corrected", function()
		t.it("ON: the second report without touching the ground pulls back to the last grounded position", function()
			local validator, reports = setup()
			local grounded, time = run(validator, Id.KidGround, 10, 1, Vector3.zero, 0)
			local back, after = hover(validator, grounded, time, 5)
			t.expect(back).toBe(grounded)
			t.expect(count(reports, "Movement.Flight")).toBe(2)
			t.expect(count(reports, "Movement.Teleport")).toBe(0)
			t.expect(validator:GetValidatedPosition(ID)).toBe(grounded)
			t.expect(validator:IsTrusted(ID, after)).toBe(false)
			-- the client has it: standing there, nothing more
			run(validator, Id.KidGround, 0, 1, grounded, after)
			t.expect(#reports).toBe(2)
		end)

		t.it("ON: the ground between two reports starts the count again; never grounded since the spawn: the spawn point", function()
			local validator, reports = setup()
			local at, time = run(validator, Id.KidGround, 10, 1, Vector3.zero, 0)
			local first, upTime, top = hover(validator, at, time, 1.8) -- one report
			t.expect(first).toBeNil()
			local landed, downTime = run(validator, Id.KidGround, 0, 0.2, Vector3.new(top.X, at.Y, at.Z), upTime) -- back down
			t.expect((hover(validator, landed, downTime, 1.8))).toBeNil() -- one more: the first since the ground
			t.expect(count(reports, "Movement.Flight")).toBe(2)
			t.expect(count(reports, "Movement.Teleport")).toBe(0)
			local spawned, spawnedReports = setup()
			spawned:Reset(ID, SPAWN, 0, V.SpawnGrace, true)
			t.expect((hover(spawned, SPAWN, 0, 10))).toBe(SPAWN)
			t.expect(count(spawnedReports, "Movement.Flight")).toBe(2)
		end)

		t.it("OFF, and bots: the hover is reported and distrusted, never pulled back (before)", function()
			local off, offReports = setup()
			switchOff(off, "_flightPullBack")
			local at, time = run(off, Id.KidGround, 10, 1, Vector3.zero, 0)
			t.expect((hover(off, at, time, 5))).toBeNil()
			t.expect(count(offReports, "Movement.Flight")).toBeGreaterThanOrEqual(2)
			local bot, botReports = setup()
			bot:SetServerDriven(ID, true, 0)
			bot:SetBotFastPath(false) -- (audit 2026-11-14, round 8b: the bot validation fast path) the validator as before it
			local botAt, botTime = run(bot, Id.KidGround, 10, 1, Vector3.zero, 0)
			t.expect((hover(bot, botAt, botTime, 5))).toBeNil()
			t.expect(count(botReports, "Movement.Flight")).toBeGreaterThanOrEqual(2)
			-- (audit 2026-11-14, round 8b: the bot validation fast path) on since round 8b: a bot's hover is neither reported nor pulled back
			local fastBot, fastReports = setup()
			fastBot:SetServerDriven(ID, true, 0)
			fastBot:SetBotFastPath(true)
			local fastAt, fastTime = run(fastBot, Id.KidGround, 10, 1, Vector3.zero, 0)
			t.expect((hover(fastBot, fastAt, fastTime, 5))).toBeNil()
			t.expect(count(fastReports, "Movement.Flight")).toBe(0)
		end)
	end)

	t.describe("server_match#23 abandoned spawn flights", function()
		t.it("a death while the new character loads or its spawn area is sent cancels that spawn (ON); OFF: none", function()
			for _, on in { true, false } do
				local world, damage, model, cancelled = respawnHarness()
				if not on then
					switchOff(model, "_cancelAbandoned")
				end
				-- a living player re-spawned (match intro / reset): a player's character arrives later (CharacterSpawned)
				world.SpawnMode = "Async"
				model:SpawnNow(1)
				t.expect(model:IsSpawning(1)).toBe(true)
				damage:Kill(1, "System") -- the old character is splatted meanwhile
				t.expect(model:IsSpawning(1)).toBe(false)
				t.expect(#cancelled).toBe(if on then 1 else 0)
				-- the scheduled respawn completes: nothing to cancel
				world.SpawnMode = "Sync"
				world.Advance(PlayerConfig.Respawn.Time + 0.5)
				model:Step()
				t.expect(model:IsSpawning(1)).toBe(false)
				t.expect(#cancelled).toBe(if on then 1 else 0)
				-- splatted while its spawn area is still being sent (PrepareSpawn yields): the flight comes back without one
				world.PrepareMode = "Yield"
				model:SpawnNow(1)
				damage:Kill(1, "System")
				t.expect(world.ReleasePrepare()).toBe(true)
				t.expect(model:IsSpawning(1)).toBe(false)
				local expected: { number } = if on then { 1, 1 } else {}
				t.expect(cancelled).toEqual(expected)
				model:Destroy()
				damage:Destroy()
			end
		end)

		t.it("the live environment forwards CancelSpawn to CharacterService:CancelSpawn (an override entry too)", function()
			local cancelled: { number } = {}
			local env = RespawnAdapter.live({
				CharacterService = {
					CombatantAdded = Signal.new(),
					CombatantRemoving = Signal.new(),
					CharacterSpawned = Signal.new(),
					StateChanged = Signal.new(),
					CancelSpawn = function(_self: any, id: number)
						table.insert(cancelled, id)
					end,
				},
				SpawnService = {},
				DamageService = { Eliminated = Signal.new() },
				ModeService = {},
			}, { Logger = (DamageFakes.logger()) })
			t.expect(env.CancelSpawn).never.toBeNil()
			local cancel = env.CancelSpawn :: (number) -> ()
			cancel(4)
			t.expect(cancelled).toEqual({ 4 })
			t.expect(RespawnAdapter.EntryNames.CancelSpawn).toBe(true)
			t.expect(type((CharacterService :: any).CancelSpawn)).toBe("function")
		end)
	end)
end
