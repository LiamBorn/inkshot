--!strict
-- Damage/SafeSpawn — (Chat 46) safe spawns for humans on DamageFakes, with a real DamageModel and RespawnModel wired
-- like the live services (RespawnService registers RespawnModel.HandleWorldFall as DamageService's world-death guard):
--   * PrepareSpawn (the client-area step) runs before every SpawnCharacter, at the same feet point; a flight whose
--     combatant died / left meanwhile creates no character; a failing step is logged and the spawn goes on; SpawnNow
--     during it is coalesced;
--   * the fall guard: a player's sea / kill-volume death right after a spawn (Respawn.FallGuard: Grace, or
--     UnlandedGrace while it has not landed) is no splat (no event, no remote, no state change) and puts it back on
--     its spawn (a forced re-spawn); at most MaxPutBacks per life; bots, held combatants, combatants never spawned
--     by us and forced Kill calls are never guarded; a guard error splats as usual (logged once).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local DamageFakes = require(script.Parent.Support.DamageFakes)

local STATE = CharacterState.Id
local RESPAWN = PlayerConfig.Respawn
local GUARD = PlayerConfig.Respawn.FallGuard
local SEA = PlayerConfig.SeaDeath
local TICK = 1 / 30

local PLAYER = 1
local BOT = 2

return function(t: TestKit.Context)
	local world: any
	local damage: any
	local signals: any
	local eliminations: { any }
	local respawn: any
	local respawned: { any }
	local guardCalls: { { Id: number, Cause: string } }

	-- The feet point of a spawn of `id` in the fake world (DamageFakes.RespawnEnv default).
	local function spawnFeet(id: number): CFrame
		return CFrame.new(0, 18, id)
	end

	local function spawnCalls(id: number): number
		local count = 0
		for _, call in world.SpawnCalls do
			if call.Id == id then
				count += 1
			end
		end
		return count
	end

	local function respawnsOf(id: number): number
		local count = 0
		for _, combatant in respawned do
			if combatant.Id == id then
				count += 1
			end
		end
		return count
	end

	local function eliminationsOf(id: number): { any }
		local list: { any } = {}
		for _, event in eliminations do
			if event.VictimId == id then
				table.insert(list, event)
			end
		end
		return list
	end

	-- A completed spawn of `id` (RespawnService flight), then the spawn drop (KidAir).
	local function spawn(id: number)
		respawn:SpawnNow(id)
		world.ForceState(id, STATE.KidAir)
	end

	-- `id` lands (a client-requested grounded state confirmed by the server).
	local function land(id: number)
		world.ForceState(id, STATE.KidGround)
	end

	-- The character of `id` is below the sea with nothing under it; one damage tick runs.
	local function fallIntoSea(id: number)
		world.Feet[id] = Vector3.new(0, SEA.Height - 20, id)
		damage:Step(TICK)
	end

	local function advance(seconds: number)
		world.Advance(seconds)
		respawn:Step()
	end

	t.beforeEach(function()
		world = DamageFakes.world()
		world.GroundBelow = function(_origin: Vector3, _length: number): boolean
			return false -- open sea everywhere below the map
		end
		world.AddCombatant(PLAYER, { Team = 1 })
		world.AddCombatant(BOT, { Team = 2, Kind = "Bot" })
		local eliminated: { any }
		damage, signals, eliminated = DamageFakes.damage(world)
		eliminations = eliminated
		respawn, respawned = DamageFakes.respawn(world, signals.Eliminated)
		guardCalls = {}
		damage:SetWorldDeathGuard(function(id: number, cause: string): boolean
			table.insert(guardCalls, { Id = id, Cause = cause })
			return respawn:HandleWorldFall(id)
		end)
	end)

	t.afterEach(function()
		respawn:Destroy()
		damage:Destroy()
	end)

	t.describe("PrepareSpawn before every spawn", function()
		t.it("runs before SpawnCharacter, at the same feet point, and the spawn waits for it", function()
			world.PrepareMode = "Yield"
			respawn:SpawnNow(PLAYER)
			t.expect(#world.PrepareCalls).toBe(1)
			t.expect(world.PrepareCalls[1].Id).toBe(PLAYER)
			t.expect(world.PrepareCalls[1].CFrame).toEqual(spawnFeet(PLAYER))
			t.expect(spawnCalls(PLAYER)).toBe(0)
			t.expect(respawn:IsSpawning(PLAYER)).toBe(true)
			t.expect(world.ReleasePrepare()).toBe(true)
			t.expect(spawnCalls(PLAYER)).toBe(1)
			t.expect(world.SpawnCalls[1].CFrame).toEqual(spawnFeet(PLAYER))
			t.expect(respawnsOf(PLAYER)).toBe(1)
			t.expect(respawn:IsSpawning(PLAYER)).toBe(false)
		end)

		t.it("runs for timed respawns too (bots get the step from the Adapter, which skips them)", function()
			damage:Kill(BOT, "System")
			advance(RESPAWN.Time + 0.1)
			t.expect(#world.PrepareCalls).toBe(1)
			t.expect(world.PrepareCalls[1].Id).toBe(BOT)
			t.expect(respawnsOf(BOT)).toBe(1)
		end)

		t.it("tells the step whether the spawn replaces a living character (no long hold for those)", function()
			respawn:SpawnNow(PLAYER) -- alive: a match intro / reset re-spawn
			t.expect(world.PrepareCalls[1].Replacing).toBe(true)
			damage:Kill(PLAYER, "System")
			advance(RESPAWN.Time + 0.1) -- dead: the respawn after the timer
			t.expect(world.PrepareCalls[2].Replacing).toBe(false)
		end)

		t.it("creates no character when the combatant is splatted while its area is prepared", function()
			world.PrepareMode = "Yield"
			respawn:SpawnNow(PLAYER)
			damage:Kill(PLAYER, "System")
			world.ReleasePrepare()
			t.expect(spawnCalls(PLAYER)).toBe(0)
			t.expect(world.LiveCharacters(PLAYER)).toBe(0)
			t.expect(respawn:IsSpawning(PLAYER)).toBe(false)
			t.expect(world.GetState(PLAYER)).toBe(STATE.Dead)
			t.expect(respawn:GetRespawnTime(PLAYER)).never.toBeNil()
			-- the timed respawn stands
			world.PrepareMode = "Instant"
			advance(RESPAWN.Time + 0.1)
			t.expect(spawnCalls(PLAYER)).toBe(1)
			t.expect(respawnsOf(PLAYER)).toBe(1)
			t.expect(damage:IsAlive(PLAYER)).toBe(true)
		end)

		t.it("creates no character for a combatant that left while its area was prepared", function()
			world.PrepareMode = "Yield"
			respawn:SpawnNow(PLAYER)
			world.RemoveCombatant(PLAYER)
			world.ReleasePrepare()
			t.expect(spawnCalls(PLAYER)).toBe(0)
			t.expect(world.LiveCharacters(PLAYER)).toBe(0)
			t.expect(respawnsOf(PLAYER)).toBe(0)
		end)

		t.it("logs a failing step and spawns anyway", function()
			world.PrepareMode = "Error"
			respawn:SpawnNow(PLAYER)
			t.expect(spawnCalls(PLAYER)).toBe(1)
			t.expect(respawnsOf(PLAYER)).toBe(1)
			local warned = false
			for _, line in world.LogLines do
				if string.find(line, "WARN preparing the spawn of combatant 1 failed", 1, true) then
					warned = true
				end
			end
			t.expect(warned).toBe(true)
		end)

		t.it("coalesces SpawnNow during the step into one follow-up spawn, never two at once", function()
			world.PrepareMode = "Yield"
			respawn:SpawnNow(PLAYER)
			respawn:SpawnNow(PLAYER)
			respawn:SpawnNow(PLAYER)
			world.ReleasePrepare() -- the first flight spawns; the follow-up starts and prepares
			t.expect(spawnCalls(PLAYER)).toBe(1)
			t.expect(#world.PendingPrepares).toBe(1)
			world.ReleasePrepare()
			t.expect(spawnCalls(PLAYER)).toBe(2)
			t.expect(world.MaxInFlight[PLAYER]).toBe(1)
			t.expect(world.LiveCharacters(PLAYER)).toBe(1)
			t.expect(respawnsOf(PLAYER)).toBe(2)
		end)
	end)

	t.describe("the fall guard", function()
		t.it("puts a player that falls into the sea right after its spawn back on it: no splat", function()
			spawn(PLAYER)
			local hp = damage:GetHealth(PLAYER)
			advance(0.6)
			fallIntoSea(PLAYER)
			t.expect(#guardCalls).toBe(1)
			t.expect(guardCalls[1].Id).toBe(PLAYER)
			t.expect(guardCalls[1].Cause).toBe("Sea")
			t.expect(#eliminationsOf(PLAYER)).toBe(0)
			t.expect(#world.MessagesNamed("CombatantEliminated")).toBe(0)
			t.expect(world.GetState(PLAYER)).never.toBe(STATE.Dead)
			t.expect(damage:IsAlive(PLAYER)).toBe(true)
			t.expect(damage:GetHealth(PLAYER)).toBe(hp)
			-- the put-back: a forced re-spawn at the spawn point (protection, Respawned)
			t.expect(spawnCalls(PLAYER)).toBe(2)
			t.expect(world.SpawnCalls[2].CFrame).toEqual(spawnFeet(PLAYER))
			t.expect(world.Feet[PLAYER]).toEqual(spawnFeet(PLAYER).Position)
			t.expect(respawnsOf(PLAYER)).toBe(2)
			t.expect(respawn:GetPutBacks(PLAYER)).toBe(1)
			t.expect(world.LiveCharacters(PLAYER)).toBe(1)
			-- the next tick sees it on its spawn: nothing more happens
			damage:Step(TICK)
			t.expect(#guardCalls).toBe(1)
			t.expect(#eliminationsOf(PLAYER)).toBe(0)
		end)

		t.it("claims a kill volume right after the spawn too", function()
			spawn(PLAYER)
			advance(0.4)
			world.AddKillVolume(Vector3.new(0, 5, PLAYER), Vector3.new(10, 10, 10))
			world.Feet[PLAYER] = Vector3.new(0, 5, PLAYER)
			damage:Step(TICK)
			t.expect(guardCalls[1].Cause).toBe("KillVolume")
			t.expect(#eliminationsOf(PLAYER)).toBe(0)
			t.expect(respawn:GetPutBacks(PLAYER)).toBe(1)
		end)

		t.it("lets a landed player splat in the sea after the grace (nobody credited)", function()
			spawn(PLAYER)
			land(PLAYER)
			advance(GUARD.Grace + 0.1)
			fallIntoSea(PLAYER)
			t.expect(#guardCalls).toBe(1)
			local events = eliminationsOf(PLAYER)
			t.expect(#events).toBe(1)
			t.expect(events[1].SourceKind).toBe("Environment")
			t.expect(events[1].KillerId).toBeNil()
			t.expect(world.GetState(PLAYER)).toBe(STATE.Dead)
			t.expect(spawnCalls(PLAYER)).toBe(1)
			t.expect(respawn:GetPutBacks(PLAYER)).toBe(0)
		end)

		t.it("holds a player that never landed for UnlandedGrace, then splats it", function()
			spawn(PLAYER)
			advance(GUARD.Grace + 1)
			fallIntoSea(PLAYER)
			t.expect(#eliminationsOf(PLAYER)).toBe(0)
			t.expect(respawn:GetPutBacks(PLAYER)).toBe(1)
			-- after the put-back it hangs in the air and falls only after UnlandedGrace
			world.ForceState(PLAYER, STATE.KidAir)
			advance(GUARD.UnlandedGrace + 0.2)
			fallIntoSea(PLAYER)
			t.expect(#eliminationsOf(PLAYER)).toBe(1)
			t.expect(respawn:GetPutBacks(PLAYER)).toBe(1)
		end)

		t.it("puts back at most MaxPutBacks times per life; the next fall splats; a respawn starts a new count", function()
			spawn(PLAYER)
			for round = 1, GUARD.MaxPutBacks do
				advance(0.5)
				fallIntoSea(PLAYER)
				t.expect(respawn:GetPutBacks(PLAYER)).toBe(round)
				t.expect(#eliminationsOf(PLAYER)).toBe(0)
			end
			advance(0.5)
			fallIntoSea(PLAYER)
			t.expect(#eliminationsOf(PLAYER)).toBe(1)
			t.expect(spawnCalls(PLAYER)).toBe(1 + GUARD.MaxPutBacks)
			advance(RESPAWN.Time + 0.1)
			t.expect(damage:IsAlive(PLAYER)).toBe(true)
			t.expect(respawn:GetPutBacks(PLAYER)).toBe(0)
			advance(0.5)
			fallIntoSea(PLAYER)
			t.expect(respawn:GetPutBacks(PLAYER)).toBe(1)
			t.expect(#eliminationsOf(PLAYER)).toBe(1)
		end)

		t.it("ignores the falling old character while the put-back runs and creates one character", function()
			spawn(PLAYER)
			advance(0.3)
			world.SpawnMode = "Yield"
			fallIntoSea(PLAYER)
			t.expect(respawn:IsSpawning(PLAYER)).toBe(true)
			for _ = 1, 5 do
				damage:Step(TICK) -- the old character is still in the sea
			end
			t.expect(#guardCalls).toBe(6)
			t.expect(#eliminationsOf(PLAYER)).toBe(0)
			t.expect(spawnCalls(PLAYER)).toBe(2)
			t.expect(world.MaxInFlight[PLAYER]).toBe(1)
			t.expect(world.ReleaseSpawn()).toBe(true)
			t.expect(respawnsOf(PLAYER)).toBe(2)
			t.expect(world.LiveCharacters(PLAYER)).toBe(1)
			t.expect(respawn:GetPutBacks(PLAYER)).toBe(1)
		end)

		t.it("claims a fall while another spawn of the player is in flight (that spawn replaces the character)", function()
			spawn(PLAYER)
			land(PLAYER)
			advance(GUARD.UnlandedGrace + 1) -- long after the spawn: no put-back window any more
			world.SpawnMode = "Yield"
			respawn:SpawnNow(PLAYER) -- a match intro re-spawn, its character not created yet
			fallIntoSea(PLAYER) -- the old character falls meanwhile (its map was just replaced)
			t.expect(#eliminationsOf(PLAYER)).toBe(0)
			t.expect(respawn:GetPutBacks(PLAYER)).toBe(0) -- not a put-back: the running spawn replaces it
			t.expect(spawnCalls(PLAYER)).toBe(2)
			t.expect(world.ReleaseSpawn()).toBe(true)
			t.expect(respawnsOf(PLAYER)).toBe(2)
			t.expect(world.LiveCharacters(PLAYER)).toBe(1)
		end)

		t.it("never guards bots (server-simulated: the server has the whole map)", function()
			spawn(BOT)
			advance(0.3)
			fallIntoSea(BOT)
			t.expect(#eliminationsOf(BOT)).toBe(1)
			t.expect(respawn:GetPutBacks(BOT)).toBe(0)
		end)

		t.it("never guards a held combatant or one whose spawn did not come from RespawnService", function()
			-- no spawn of ours yet: the combatant was alive before the model tracked it
			advance(0.2)
			fallIntoSea(PLAYER)
			t.expect(#eliminationsOf(PLAYER)).toBe(1)
			advance(RESPAWN.Time + 0.1)
			t.expect(damage:IsAlive(PLAYER)).toBe(true)
			-- held (QUIT MATCH bench)
			respawn:SetHeld(PLAYER, true)
			advance(0.2)
			fallIntoSea(PLAYER)
			t.expect(#eliminationsOf(PLAYER)).toBe(2)
		end)

		t.it("never guards a forced Kill (mode rules, admin)", function()
			spawn(PLAYER)
			damage:Kill(PLAYER, "Environment")
			t.expect(#guardCalls).toBe(0)
			t.expect(#eliminationsOf(PLAYER)).toBe(1)
		end)

		t.it("splats as usual when the guard fails, logging it once per interval", function()
			damage:SetWorldDeathGuard(function(_id: number, _cause: string): boolean
				error("guard exploded", 0)
			end)
			respawn:SetDelay(1) -- the second fall comes within the log interval
			spawn(PLAYER)
			advance(0.2)
			fallIntoSea(PLAYER)
			t.expect(#eliminationsOf(PLAYER)).toBe(1)
			advance(1.1)
			t.expect(damage:IsAlive(PLAYER)).toBe(true)
			advance(0.2)
			fallIntoSea(PLAYER)
			t.expect(#eliminationsOf(PLAYER)).toBe(2)
			local logged = 0
			for _, line in world.LogLines do
				if string.find(line, "ERROR world-death guard failed for combatant 1: guard exploded", 1, true) then
					logged += 1
				end
			end
			t.expect(logged).toBe(1)
		end)

		t.it("checks its argument and can be cleared", function()
			t.expect(function()
				damage:SetWorldDeathGuard(5 :: any)
			end).toThrow("guard must be a function or nil")
			damage:SetWorldDeathGuard(nil)
			spawn(PLAYER)
			advance(0.2)
			fallIntoSea(PLAYER)
			t.expect(#eliminationsOf(PLAYER)).toBe(1)
			t.expect(#guardCalls).toBe(0)
		end)
	end)
end
