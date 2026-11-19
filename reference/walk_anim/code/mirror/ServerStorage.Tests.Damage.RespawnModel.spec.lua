--!strict
-- Damage/RespawnModel — the Dead -> Respawning -> spawn flow on DamageFakes, wired to a real
-- DamageModel (eliminations, new lives): delay and enable rules, SpawnNow, initial spawns, spawn
-- protection, and the duplicate-character guarantees (repeated / overlapping calls, death during the
-- delay or the spawn, disconnect during the delay or the spawn, asynchronous characters, failures),
-- boot-time spawns and lost characters.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local DamageFakes = require(script.Parent.Support.DamageFakes)

local STATE = CharacterState.Id
local MOD = CharacterState.Modifier
local ATTR = Keys.CombatantAttributes
local RESPAWN = PlayerConfig.Respawn
local OFFSET = DamageFakes.SERVER_TIME_OFFSET

return function(t: TestKit.Context)
	local world: any
	local damage: any
	local signals: any
	local respawn: any
	local respawned: { any }

	local function kill(id: number)
		damage:Kill(id, "System")
	end

	local function advance(seconds: number)
		world.Advance(seconds)
		respawn:Step()
	end

	local function spawnCallsFor(id: number): number
		local count = 0
		for _, call in world.SpawnCalls do
			if call.Id == id then
				count += 1
			end
		end
		return count
	end

	local function protectionCallsFor(id: number): { any }
		local list: { any } = {}
		for _, call in world.ModifierCalls do
			if call.Id == id and call.Name == MOD.SpawnProtected then
				table.insert(list, call)
			end
		end
		return list
	end

	t.beforeEach(function()
		world = DamageFakes.world()
		world.AddCombatant(1, { Team = 1 })
		world.AddCombatant(2, { Team = 2 })
		damage, signals = DamageFakes.damage(world)
		respawn, respawned = DamageFakes.respawn(world, signals.Eliminated)
	end)

	t.afterEach(function()
		respawn:Destroy()
		damage:Destroy()
	end)

	t.describe("respawn after an elimination", function()
		t.it("waits the delay, then Respawning -> SpawnCharacter -> KidAir with spawn protection", function()
			kill(2)
			t.expect(world.GetState(2)).toBe(STATE.Dead)
			t.expect(respawn:GetRespawnTime(2)).toBe(OFFSET + RESPAWN.Time)
			t.expect(world.Combatants[2].Record:GetAttribute(ATTR.RespawnAt)).toBe(OFFSET + RESPAWN.Time)

			advance(RESPAWN.Time - 0.1)
			t.expect(#world.SpawnCalls).toBe(0)
			advance(0.2)
			t.expect(#world.SpawnCalls).toBe(1)
			t.expect(world.SpawnCalls[1].CFrame).toEqual(CFrame.new(0, 18, 2))

			local states: { number } = {}
			for _, call in world.StateCalls do
				if call.Id == 2 then
					table.insert(states, call.State)
				end
			end
			t.expect(states).toEqual({ STATE.Dead, STATE.Respawning, STATE.KidAir })
			t.expect(world.GetState(2)).toBe(STATE.KidAir)
			t.expect(protectionCallsFor(2)).toEqual({ { Id = 2, Name = MOD.SpawnProtected, Duration = RESPAWN.SpawnProtection } })
			t.expect(world.HasModifier(2, MOD.SpawnProtected)).toBe(true)
			t.expect(#respawned).toBe(1)
			t.expect(respawned[1]).toBe(world.Combatants[2])
			t.expect(respawn:GetRespawnTime(2)).toBeNil()
			t.expect(world.Combatants[2].Record:GetAttribute(ATTR.RespawnAt)).toBeNil()
			-- DamageService saw the new life.
			t.expect(damage:IsAlive(2)).toBe(true)
			t.expect(damage:GetHealth(2)).toBe(PlayerConfig.Health.Max)
			t.expect(world.LiveCharacters(2)).toBe(1)
		end)

		t.it("applies SetDelay to later eliminations only", function()
			kill(2)
			respawn:SetDelay(1)
			t.expect(respawn:GetDelay()).toBe(1)
			kill(1)
			advance(1.1)
			t.expect(spawnCallsFor(1)).toBe(1)
			t.expect(spawnCallsFor(2)).toBe(0)
			advance(RESPAWN.Time - 1)
			t.expect(spawnCallsFor(2)).toBe(1)
		end)

		t.it("keeps the timer running while disabled and spawns once re-enabled", function()
			respawn:SetEnabled(false)
			t.expect(respawn:IsEnabled()).toBe(false)
			kill(2)
			t.expect(respawn:GetRespawnTime(2)).toBeNil()
			t.expect(world.Combatants[2].Record:GetAttribute(ATTR.RespawnAt)).toBeNil()
			advance(RESPAWN.Time + 5)
			t.expect(#world.SpawnCalls).toBe(0)
			respawn:SetEnabled(true)
			t.expect(world.Combatants[2].Record:GetAttribute(ATTR.RespawnAt)).toBe(OFFSET + RESPAWN.Time)
			respawn:Step()
			t.expect(#world.SpawnCalls).toBe(1)
			t.expect(damage:IsAlive(2)).toBe(true)
		end)

		t.it("uses the running match's spawn protection (none when 0)", function()
			world.SpawnProtection = 1
			kill(2)
			advance(RESPAWN.Time + 0.1)
			t.expect(protectionCallsFor(2)[1].Duration).toBe(1)
			world.SpawnProtection = 0
			kill(1)
			advance(RESPAWN.Time + 0.1)
			t.expect(#protectionCallsFor(1)).toBe(0)
			t.expect(#respawned).toBe(2)
		end)
	end)

	t.describe("SpawnNow", function()
		t.it("spawns immediately, even while disabled, and cancels the pending timer", function()
			respawn:SetEnabled(false)
			kill(2)
			respawn:SpawnNow(2)
			t.expect(#world.SpawnCalls).toBe(1)
			t.expect(damage:IsAlive(2)).toBe(true)
			respawn:SetEnabled(true)
			advance(RESPAWN.Time + 1)
			t.expect(#world.SpawnCalls).toBe(1)
			t.expect(#respawned).toBe(1)
		end)

		t.it("re-spawns a living combatant in place of its character", function()
			respawn:SpawnNow(1)
			respawn:SpawnNow(1)
			t.expect(spawnCallsFor(1)).toBe(2)
			t.expect(world.LiveCharacters(1)).toBe(1)
			t.expect(world.GetState(1)).toBe(STATE.KidGround) -- alive states are left alone
			t.expect(#protectionCallsFor(1)).toBe(2)
			t.expect(#respawned).toBe(2)
			t.expect(damage:GetHealth(1)).toBe(PlayerConfig.Health.Max)
		end)

		t.it("coalesces calls that arrive while a spawn is running into one follow-up spawn", function()
			world.SpawnMode = "Yield"
			kill(2)
			respawn:SpawnNow(2)
			respawn:SpawnNow(2)
			respawn:SpawnNow(2)
			t.expect(#world.SpawnCalls).toBe(1)
			t.expect(respawn:IsSpawning(2)).toBe(true)
			advance(RESPAWN.Time + 1) -- the cancelled timer never adds a spawn
			t.expect(#world.SpawnCalls).toBe(1)
			t.expect(world.ReleaseSpawn()).toBe(true) -- first spawn completes, the follow-up starts
			t.expect(#respawned).toBe(1)
			t.expect(#world.SpawnCalls).toBe(2)
			t.expect(world.ReleaseSpawn()).toBe(true)
			t.expect(world.ReleaseSpawn()).toBe(false)
			t.expect(#respawned).toBe(2)
			t.expect(respawn:IsSpawning(2)).toBe(false)
			t.expect(world.MaxInFlight[2]).toBe(1)
			t.expect(world.LiveCharacters(2)).toBe(1)
		end)

		t.it("ignores unknown combatants and validates ids", function()
			respawn:SpawnNow(99)
			t.expect(#world.SpawnCalls).toBe(0)
			t.expect(function()
				respawn:SpawnNow(1.5)
			end).toThrow("combatantId must be an integer")
			t.expect(function()
				respawn:GetRespawnTime("1")
			end).toThrow("combatantId must be an integer")
			t.expect(function()
				respawn:SetEnabled("yes")
			end).toThrow("enabled must be a boolean")
			t.expect(function()
				respawn:SetDelay(-1)
			end).toThrow("seconds must be a finite number >= 0")
			t.expect(function()
				respawn:SetDelay(0 / 0)
			end).toThrow("seconds must be a finite number >= 0")
		end)
	end)

	-- Chat 28: QUIT MATCH benches a player; a respawn pending from before the quit must never run
	t.describe("hold (SetHeld)", function()
		t.it("cancels a pending respawn of a dead combatant and starts none while held", function()
			kill(2)
			t.expect(respawn:GetRespawnTime(2)).toBe(OFFSET + RESPAWN.Time)
			respawn:SetHeld(2, true)
			t.expect(respawn:IsHeld(2)).toBe(true)
			t.expect(respawn:GetRespawnTime(2)).toBeNil()
			t.expect(world.Combatants[2].Record:GetAttribute(ATTR.RespawnAt)).toBeNil()
			advance(RESPAWN.Time + 5)
			t.expect(spawnCallsFor(2)).toBe(0)
			-- a lost character of a held living combatant is not brought back either
			respawn:SetHeld(1, true)
			world.LoseCharacter(1)
			advance(RESPAWN.Time + 5)
			t.expect(spawnCallsFor(1)).toBe(0)
			t.expect(#respawned).toBe(0)
		end)

		t.it("ends with SpawnNow (the match reset) and with SetHeld(false)", function()
			kill(2)
			respawn:SetHeld(2, true)
			advance(RESPAWN.Time + 1)
			respawn:SpawnNow(2)
			t.expect(respawn:IsHeld(2)).toBe(false)
			t.expect(spawnCallsFor(2)).toBe(1)
			t.expect(damage:IsAlive(2)).toBe(true)
			-- released without a character: a spawn is scheduled at once
			respawn:SetHeld(1, true)
			world.LoseCharacter(1)
			advance(1)
			t.expect(spawnCallsFor(1)).toBe(0)
			respawn:SetHeld(1, false)
			t.expect(respawn:GetRespawnTime(1)).toBe(OFFSET + RESPAWN.Time + 2)
			respawn:Step()
			t.expect(spawnCallsFor(1)).toBe(1)
			t.expect(#respawned).toBe(2)
			-- a living combatant released from a hold keeps its character
			respawn:SetHeld(1, true)
			respawn:SetHeld(1, false)
			advance(RESPAWN.Time + 1)
			t.expect(spawnCallsFor(1)).toBe(1)
		end)

		t.it("lets a spawn already in flight complete and validates its arguments", function()
			world.SpawnMode = "Yield"
			kill(2)
			respawn:SpawnNow(2)
			respawn:SetHeld(2, true)
			t.expect(world.ReleaseSpawn()).toBe(true)
			t.expect(#respawned).toBe(1)
			respawn:SetHeld(99, true) -- unknown: ignored
			t.expect(respawn:IsHeld(99)).toBe(false)
			t.expect(function()
				respawn:SetHeld(1.5, true)
			end).toThrow("combatantId must be an integer")
			t.expect(function()
				respawn:SetHeld(1, "yes")
			end).toThrow("held must be a boolean")
		end)
	end)

	t.describe("no duplicate characters", function()
		t.it("never starts a second spawn for a due timer while one is running", function()
			world.SpawnMode = "Yield"
			kill(2)
			advance(RESPAWN.Time + 0.1)
			t.expect(#world.SpawnCalls).toBe(1)
			for _ = 1, 5 do
				advance(0.5)
			end
			t.expect(#world.SpawnCalls).toBe(1)
			world.ReleaseSpawn()
			advance(1)
			t.expect(#world.SpawnCalls).toBe(1)
			t.expect(world.MaxInFlight[2]).toBe(1)
			t.expect(#respawned).toBe(1)
		end)

		t.it("keeps one pending respawn when the dead are hit or killed again", function()
			kill(2)
			damage:ApplyDamage({ VictimId = 2, AttackerId = 1, Amount = 50, SourceKind = "Weapon" })
			kill(2)
			advance(RESPAWN.Time + 0.1)
			advance(RESPAWN.Time + 0.1)
			t.expect(#world.SpawnCalls).toBe(1)
			t.expect(#respawned).toBe(1)
		end)

		t.it("drops the old timer when SpawnNow and a new death come first", function()
			kill(2) -- due at +5.5
			advance(1)
			respawn:SpawnNow(2)
			advance(1)
			kill(2) -- due at +7.5
			advance(RESPAWN.Time - 1.5) -- past the first deadline, before the second
			t.expect(spawnCallsFor(2)).toBe(1)
			advance(2)
			t.expect(spawnCallsFor(2)).toBe(2)
			t.expect(#respawned).toBe(2)
		end)

		t.it("abandons a spawn whose combatant is eliminated while its character is created", function()
			world.SpawnMode = "Yield"
			kill(2)
			advance(RESPAWN.Time + 0.1)
			t.expect(world.GetState(2)).toBe(STATE.Respawning)
			-- The backend makes the character alive mid-spawn, and it is splatted right away.
			world.ForceState(2, STATE.KidAir)
			kill(2)
			world.ReleaseSpawn()
			t.expect(#respawned).toBe(0)
			t.expect(#protectionCallsFor(2)).toBe(0)
			t.expect(world.GetState(2)).toBe(STATE.Dead)
			t.expect(respawn:GetRespawnTime(2)).toBe(world.ServerNow() + RESPAWN.Time)
			world.SpawnMode = "Sync"
			advance(RESPAWN.Time + 0.1)
			t.expect(#respawned).toBe(1)
			t.expect(world.GetState(2)).toBe(STATE.KidAir)
		end)
	end)

	t.describe("disconnects", function()
		t.it("spawns nothing for a combatant that leaves during the delay", function()
			kill(2)
			world.RemoveCombatant(2)
			advance(RESPAWN.Time + 1)
			t.expect(#world.SpawnCalls).toBe(0)
			t.expect(respawn:GetRespawnTime(2)).toBeNil()
			t.expect(respawn:IsSpawning(2)).toBe(false)
		end)

		t.it("does not finish a spawn for a combatant that left while its character was created", function()
			world.SpawnMode = "Yield"
			world.ReturnModelAfterRemoval = true
			kill(2)
			advance(RESPAWN.Time + 0.1)
			local stateCalls = #world.StateCalls
			world.RemoveCombatant(2)
			world.ReleaseSpawn()
			t.expect(#respawned).toBe(0)
			t.expect(#protectionCallsFor(2)).toBe(0)
			t.expect(#world.StateCalls).toBe(stateCalls)
			t.expect(world.DespawnCalls).toEqual({ 2 }) -- the late character is removed
			t.expect(world.LiveCharacters(2)).toBe(0)
			advance(RESPAWN.Time + 1)
			t.expect(#world.SpawnCalls).toBe(1)
		end)
	end)

	t.describe("first spawns", function()
		t.it("spawns new combatants as soon as respawns are enabled", function()
			world.AddCombatant(5, { Team = 1, State = STATE.None })
			respawn:Step()
			t.expect(spawnCallsFor(5)).toBe(1)
			t.expect(world.GetState(5)).toBe(STATE.KidAir)
			t.expect(damage:GetHealth(5)).toBe(PlayerConfig.Health.Max)

			respawn:SetEnabled(false)
			world.AddCombatant(6, { Team = 2, State = STATE.None })
			advance(3)
			t.expect(spawnCallsFor(6)).toBe(0)
			respawn:SetEnabled(true)
			respawn:Step()
			t.expect(spawnCallsFor(6)).toBe(1)
			-- Living combatants that join get no extra spawn.
			world.AddCombatant(7, { Team = 1 })
			advance(1)
			t.expect(spawnCallsFor(7)).toBe(0)
		end)

		t.it("picks up combatants registered before it was connected", function()
			world.AddCombatant(8, { Team = 1, State = STATE.None, Silent = true })
			local late, lateRespawned = DamageFakes.respawn(world, signals.Eliminated)
			late:TrackExisting()
			late:Step()
			t.expect(spawnCallsFor(8)).toBe(1)
			t.expect(#lateRespawned).toBe(1)
			late:Destroy()
		end)

		t.it("at boot also moves combatants that are already alive (default characters) onto their spawn", function()
			world.AddCombatant(9, { Team = 1, Silent = true }) -- alive: Roblox loaded a default character
			local late, lateRespawned = DamageFakes.respawn(world, signals.Eliminated)
			late:TrackExisting(true)
			late:Step()
			t.expect(spawnCallsFor(1)).toBe(1)
			t.expect(spawnCallsFor(2)).toBe(1)
			t.expect(spawnCallsFor(9)).toBe(1)
			t.expect(#lateRespawned).toBe(3)
			t.expect(world.HasModifier(9, MOD.SpawnProtected)).toBe(true)
			late:Step()
			t.expect(#world.SpawnCalls).toBe(3)
			t.expect(world.LiveCharacters(9)).toBe(1)
			late:Destroy()
		end)
	end)

	t.describe("lost characters", function()
		t.it("respawns a living combatant whose character left the world after the delay, silently", function()
			world.LoseCharacter(2)
			t.expect(world.GetState(2)).toBe(STATE.None)
			t.expect(damage:IsAlive(2)).toBe(false)
			t.expect(respawn:GetRespawnTime(2)).toBe(OFFSET + RESPAWN.Time)
			advance(RESPAWN.Time - 0.1)
			t.expect(spawnCallsFor(2)).toBe(0)
			advance(0.2)
			t.expect(spawnCallsFor(2)).toBe(1)
			t.expect(world.GetState(2)).toBe(STATE.KidAir)
			t.expect(damage:GetHealth(2)).toBe(PlayerConfig.Health.Max)
			t.expect(#respawned).toBe(1)
			t.expect(world.LiveCharacters(2)).toBe(1)
			t.expect(#world.MessagesNamed("CombatantEliminated")).toBe(0)
		end)

		t.it("ignores the None of its own spawns, of the dead and of leaving combatants", function()
			-- A re-spawn of a living combatant passes through None while the old character goes.
			world.SpawnMode = "Yield"
			world.SpawnStartsLife = true
			respawn:SpawnNow(1)
			world.LoseCharacter(1)
			t.expect(world.GetState(1)).toBe(STATE.None)
			world.ReleaseSpawn()
			t.expect(world.GetState(1)).toBe(STATE.KidAir)
			t.expect(respawn:GetRespawnTime(1)).toBeNil()
			-- The dead keep their one pending respawn.
			world.SpawnMode = "Sync"
			kill(2)
			world.LoseCharacter(2)
			t.expect(respawn:GetRespawnTime(2)).toBe(OFFSET + RESPAWN.Time)
			-- A leaving combatant is forgotten.
			world.AddCombatant(3, { Team = 1 })
			world.LoseCharacter(3)
			world.RemoveCombatant(3)
			advance(RESPAWN.Time + 0.1)
			t.expect(spawnCallsFor(1)).toBe(1)
			t.expect(spawnCallsFor(2)).toBe(1)
			t.expect(spawnCallsFor(3)).toBe(0)
			t.expect(#respawned).toBe(2)
		end)

		t.it("waits for respawns to be enabled", function()
			respawn:SetEnabled(false)
			world.LoseCharacter(1)
			t.expect(respawn:GetRespawnTime(1)).toBeNil()
			advance(RESPAWN.Time + 1)
			t.expect(spawnCallsFor(1)).toBe(0)
			respawn:SetEnabled(true)
			respawn:Step()
			t.expect(spawnCallsFor(1)).toBe(1)
			t.expect(world.GetState(1)).toBe(STATE.KidAir)
		end)
	end)

	t.describe("character backends", function()
		t.it("adds spawn protection after the backend starts the new life (CharacterService clears modifiers)", function()
			world.SpawnStartsLife = true
			kill(2)
			advance(RESPAWN.Time + 0.1)
			t.expect(world.GetState(2)).toBe(STATE.KidAir)
			t.expect(world.HasModifier(2, MOD.SpawnProtected)).toBe(true)
			-- Players: the character (and its fresh life) arrives after SpawnCharacter returned.
			world.SpawnMode = "Async"
			respawn:SpawnNow(1)
			t.expect(world.HasModifier(1, MOD.SpawnProtected)).toBe(false)
			world.DeliverCharacter(1)
			t.expect(world.HasModifier(1, MOD.SpawnProtected)).toBe(true)
			t.expect(#respawned).toBe(2)
			advance(RESPAWN.SpawnProtection + 0.1)
			t.expect(world.HasModifier(1, MOD.SpawnProtected)).toBe(false)
			t.expect(world.HasModifier(2, MOD.SpawnProtected)).toBe(false)
		end)

		t.it("waits for CharacterSpawned when the character is delivered asynchronously", function()
			world.SpawnMode = "Async"
			kill(2)
			advance(RESPAWN.Time + 0.1)
			t.expect(respawn:IsSpawning(2)).toBe(true)
			t.expect(#respawned).toBe(0)
			advance(1)
			t.expect(#world.SpawnCalls).toBe(1)
			world.DeliverCharacter(2)
			t.expect(#respawned).toBe(1)
			t.expect(world.GetState(2)).toBe(STATE.KidAir)
			t.expect(respawn:IsSpawning(2)).toBe(false)
		end)

		t.it("completes when CharacterSpawned arrives during a SpawnCharacter that returns nothing", function()
			world.SpawnMode = "SignalNoReturn"
			kill(2)
			advance(RESPAWN.Time + 0.1)
			t.expect(#respawned).toBe(1)
			t.expect(respawn:IsSpawning(2)).toBe(false)
			t.expect(#world.SpawnCalls).toBe(1)
			world.SpawnMode = "SyncWithSignal"
			respawn:SpawnNow(2)
			t.expect(#respawned).toBe(2) -- one completion, not two, when both happen
			t.expect(world.LiveCharacters(2)).toBe(1)
		end)

		t.it("times out a character that never arrives and retries", function()
			world.SpawnMode = "Async"
			kill(2)
			advance(RESPAWN.Time + 0.1)
			advance(RESPAWN.CharacterTimeout + 0.1)
			t.expect(respawn:IsSpawning(2)).toBe(false)
			t.expect(respawn:GetRespawnTime(2)).toBeCloseTo(world.ServerNow() + RESPAWN.RetryDelay, 1e-6)
			advance(RESPAWN.RetryDelay + 0.1)
			t.expect(#world.SpawnCalls).toBe(2)
			world.DeliverCharacter(2)
			t.expect(#respawned).toBe(1)
		end)

		t.it("retries failures after RetryDelay, forced retries even while disabled", function()
			world.SpawnMode = "Error"
			respawn:SetEnabled(false)
			kill(2)
			respawn:SpawnNow(2)
			t.expect(#world.SpawnCalls).toBe(1)
			t.expect(world.GetState(2)).toBe(STATE.Respawning)
			advance(RESPAWN.RetryDelay + 0.1)
			t.expect(#world.SpawnCalls).toBe(2)
			world.SpawnMode = "Sync"
			advance(RESPAWN.RetryDelay + 0.1)
			t.expect(#world.SpawnCalls).toBe(3)
			t.expect(#respawned).toBe(1)
			t.expect(world.GetState(2)).toBe(STATE.KidAir)
			local warned = false
			for _, line in world.LogLines do
				if string.find(line, "spawn of combatant 2 failed", 1, true) then
					warned = true
				end
			end
			t.expect(warned).toBe(true)
		end)
	end)
end
