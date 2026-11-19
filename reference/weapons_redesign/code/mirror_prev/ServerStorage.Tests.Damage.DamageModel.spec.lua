--!strict
-- Damage/DamageModel — HP, the damage rules (friendly fire, protection, armour), eliminations and
-- their events, assists, double deaths, Kill and kill credit, enemy ink, regeneration, sea and kill
-- volumes, state-driven lives, heal/reset, and disconnect cleanup. Runs on DamageFakes (no services).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local DamageModel = require(ServerScriptService.Server.Services.DamageService.DamageModel)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local DamageFakes = require(script.Parent.Support.DamageFakes)

local STATE = CharacterState.Id
local MOD = CharacterState.Modifier
local ATTR = Keys.CombatantAttributes
local ENEMY_INK = PlayerConfig.EnemyInk
local HEALTH = PlayerConfig.Health
local MAX = HEALTH.Max -- wave H: 200

-- Feet positions of the four fixture combatants.
local FEET = {
	[1] = Vector3.new(0, 0, 0),
	[2] = Vector3.new(10, 0, 0),
	[3] = Vector3.new(0, 0, 10),
	[4] = Vector3.new(10, 0, 10),
}

local function hit(victimId: number, attackerId: number?, amount: number, extra: { [string]: any }?): any
	local request: { [string]: any } = {
		VictimId = victimId,
		AttackerId = attackerId,
		Amount = amount,
		SourceKind = if attackerId then "Weapon" else "Environment",
	}
	if attackerId then
		request.WeaponId = "InkAK"
		request.SourcePosition = FEET[attackerId]
	end
	local overrides: { [string]: any } = extra or {}
	for key, value in overrides do
		request[key] = value
	end
	return request
end

local function freshSignals(): any
	return { Damaged = Signal.new(), Eliminated = Signal.new() }
end

return function(t: TestKit.Context)
	local world: any
	local model: any
	local signals: any
	local eliminations: { any }
	local hits: { any }

	t.beforeEach(function()
		world = DamageFakes.world()
		world.AddCombatant(1, { Team = 1 })
		world.AddCombatant(2, { Team = 2 })
		world.AddCombatant(3, { Team = 1 })
		world.AddCombatant(4, { Team = 2, Kind = "Bot" })
		for id, feet in FEET do
			world.Feet[id] = feet
		end
		model, signals, eliminations, hits = DamageFakes.damage(world)
	end)

	t.afterEach(function()
		model:Destroy()
	end)

	t.describe("requests", function()
		t.it("raises on malformed requests (programming errors)", function()
			t.expect(function()
				model:ApplyDamage(nil)
			end).toThrow("request must be a DamageRequest table")
			t.expect(function()
				model:ApplyDamage(hit(2.5, 1, 10))
			end).toThrow("VictimId must be an integer")
			t.expect(function()
				model:ApplyDamage(hit(2, 1, 0 / 0))
			end).toThrow("Amount must be a finite number")
			t.expect(function()
				model:ApplyDamage(hit(2, 1, math.huge))
			end).toThrow("Amount must be a finite number")
			t.expect(function()
				model:ApplyDamage(hit(2, 1, -5))
			end).toThrow("Amount must be >= 0")
			t.expect(function()
				model:ApplyDamage(hit(2, 1, 10, { SourceKind = "Laser" }))
			end).toThrow("SourceKind must be a DamageSourceKind")
			t.expect(function()
				model:ApplyDamage(hit(2, 1, 10, { AttackerId = "1" }))
			end).toThrow("AttackerId must be an integer")
			t.expect(function()
				model:ApplyDamage(hit(2, 1, 10, { WeaponId = 7 }))
			end).toThrow("WeaponId must be a string")
			t.expect(function()
				model:ApplyDamage(hit(2, 1, 10, { SourcePosition = Vector3.new(0 / 0, 0, 0) }))
			end).toThrow("SourcePosition must be a finite Vector3")
			t.expect(model:GetHealth(2)).toBe(MAX)
		end)

		t.it("has no effect on unknown victims, dead victims and zero amounts", function()
			t.expect(model:ApplyDamage(hit(99, 1, 50))).toEqual({ Applied = 0, Blocked = false, Killed = false, VictimHealth = 0 })
			t.expect(model:ApplyDamage(hit(2, 1, 0))).toEqual({ Applied = 0, Blocked = false, Killed = false, VictimHealth = MAX })
			model:ApplyDamage(hit(2, 1, MAX))
			t.expect(model:ApplyDamage(hit(2, 1, 50))).toEqual({ Applied = 0, Blocked = false, Killed = false, VictimHealth = 0 })
			t.expect(#hits).toBe(1)
			t.expect(#eliminations).toBe(1)
		end)
	end)

	t.describe("friendly fire", function()
		t.it("damages enemies, with feedback to the attacker and the victim", function()
			local result = model:ApplyDamage(hit(2, 1, 30))
			t.expect(result).toEqual({ Applied = 30, Blocked = false, Killed = false, VictimHealth = MAX - 30 })
			t.expect(model:GetHealth(2)).toBe(MAX - 30)
			t.expect(world.Combatants[2].Record:GetAttribute(ATTR.HP)).toBe(MAX - 30)
			t.expect(#hits).toBe(1)
			local feedback = world.MessagesNamed("CombatFeedback")
			t.expect(#feedback).toBe(1)
			t.expect(feedback[1].Player).toBe(world.Combatants[1].Player)
			-- wave H (Chat 32): Damage = the hit's whole-number damage (Zone only on zoned hits)
			t.expect(feedback[1].Payload).toEqual({ VictimId = 2, Amount = 30, Killed = false, Blocked = false, Position = FEET[2], Damage = 30 })
			local taken = world.MessagesNamed("DamageTaken")
			t.expect(#taken).toBe(1)
			t.expect(taken[1].Player).toBe(world.Combatants[2].Player)
			t.expect(taken[1].Payload).toEqual({ AttackerId = 1, Amount = 30, SourcePosition = FEET[1], SourceKind = "Weapon" })
		end)

		t.it("never lands on teammates or yourself without friendly fire", function()
			t.expect(model:ApplyDamage(hit(3, 1, 30))).toEqual({ Applied = 0, Blocked = true, Killed = false, VictimHealth = MAX })
			t.expect(model:ApplyDamage(hit(1, 1, 30))).toEqual({ Applied = 0, Blocked = true, Killed = false, VictimHealth = MAX })
			t.expect(#hits).toBe(0)
			t.expect(#world.Messages).toBe(0)
		end)

		t.it("damages teammates with friendly fire on, but never yourself", function()
			world.Teams:SetFriendlyFire(true)
			t.expect(model:ApplyDamage(hit(3, 1, 30)).Applied).toBe(30)
			t.expect(model:ApplyDamage(hit(1, 1, 30)).Blocked).toBe(true)
			t.expect(model:GetHealth(1)).toBe(MAX)
		end)

		t.it("treats everyone as an enemy in free-for-all", function()
			world.Teams:Configure("FreeForAll", 0, nil)
			t.expect(model:ApplyDamage(hit(3, 1, 30)).Applied).toBe(30)
			t.expect(model:ApplyDamage(hit(1, 1, 30)).Blocked).toBe(true)
		end)

		t.it("applies attacker-less damage to anyone", function()
			t.expect(model:ApplyDamage(hit(3, nil, 25)).Applied).toBe(25)
			t.expect(#world.MessagesNamed("CombatFeedback")).toBe(0)
			t.expect(world.MessagesNamed("DamageTaken")[1].Payload.AttackerId).toBeNil()
		end)
	end)

	t.describe("protection", function()
		t.it("blocks hits on SpawnProtected victims with immune feedback", function()
			world.AddModifier(2, MOD.SpawnProtected, 1.6)
			local result = model:ApplyDamage(hit(2, 1, 50))
			t.expect(result).toEqual({ Applied = 0, Blocked = true, Killed = false, VictimHealth = MAX })
			t.expect(#hits).toBe(1)
			t.expect(hits[1].Result.Blocked).toBe(true)
			local feedback = world.MessagesNamed("CombatFeedback")
			t.expect(#feedback).toBe(1)
			t.expect(feedback[1].Payload.Blocked).toBe(true)
			t.expect(feedback[1].Payload.Amount).toBe(0)
			t.expect(#world.MessagesNamed("DamageTaken")).toBe(0)
		end)

		t.it("blocks hits on Invulnerable victims and lets them through once it expires", function()
			world.AddModifier(2, MOD.Invulnerable, 0.2)
			t.expect(model:ApplyDamage(hit(2, 1, 50)).Blocked).toBe(true)
			world.Advance(0.25)
			t.expect(model:ApplyDamage(hit(2, 1, 50)).Applied).toBe(50)
		end)

		t.it("multiplies damage by the Armored value (0 blocks)", function()
			world.AddModifier(2, MOD.Armored, 5, 0.25)
			t.expect(model:ApplyDamage(hit(2, 1, 40)).Applied).toBe(10)
			world.AddModifier(2, MOD.Armored, 5, 0)
			t.expect(model:ApplyDamage(hit(2, 1, 40)).Blocked).toBe(true)
			t.expect(model:GetHealth(2)).toBe(MAX - 10)
		end)
	end)

	t.describe("eliminations", function()
		t.it("eliminates once with a full event, the Dead state, the burst and the remotes", function()
			model:ApplyDamage(hit(2, 1, MAX - 40))
			world.Advance(0.5)
			local result = model:ApplyDamage(hit(2, 1, 60, { SubWeaponId = "InkGrenade", SourceKind = "Bomb" }))
			t.expect(result).toEqual({ Applied = 40, Blocked = false, Killed = true, VictimHealth = 0 })
			t.expect(model:IsAlive(2)).toBe(false)
			t.expect(world.GetState(2)).toBe(STATE.Dead)
			local record = world.Combatants[2].Record
			t.expect(record:GetAttribute(ATTR.HP)).toBe(0)
			t.expect(record:GetAttribute(ATTR.Alive)).toBe(false)

			t.expect(#eliminations).toBe(1)
			local event = eliminations[1]
			t.expect(event).toEqual({
				VictimId = 2,
				KillerId = 1,
				AssistIds = {},
				SourceKind = "Bomb",
				WeaponId = "InkAK",
				SubWeaponId = "InkGrenade",
				Position = FEET[2],
				ServerTime = world.ServerNow(),
				-- Chat 42: both display names travel with the event (the kill feed never needs the records)
				KillerName = world.Combatants[1].DisplayName,
				VictimName = world.Combatants[2].DisplayName,
			})
			t.expect(event.KillerName).never.toBeNil()
			t.expect(event.VictimName).never.toBeNil()
			t.expect(table.isfrozen(event)).toBe(true)

			local kills = world.MessagesNamed("CombatantEliminated")
			t.expect(#kills).toBe(1)
			t.expect(kills[1].Kind).toBe("All")
			t.expect(kills[1].Payload).toBe(event)
			local feedback = world.MessagesNamed("CombatFeedback")
			t.expect(feedback[#feedback].Payload.Killed).toBe(true)

			t.expect(#world.Paints).toBe(1)
			t.expect(world.Paints[1].Source).toEqual({ OwnerId = 1, CombatantId = 1, Kind = "System" })
			t.expect(world.Paints[1].Spec).toEqual({ Position = FEET[2], Radius = PlayerConfig.Respawn.VictimBurstRadius })

			-- Dead: nothing more happens to it.
			t.expect(model:ApplyDamage(hit(2, 1, 10)).Applied).toBe(0)
			model:Kill(2, "System")
			t.expect(#eliminations).toBe(1)
		end)

		t.it("sends no remotes to bots", function()
			model:ApplyDamage(hit(4, 1, 30)) -- bot victim
			model:ApplyDamage(hit(1, 4, 30)) -- bot attacker
			t.expect(#world.MessagesNamed("DamageTaken")).toBe(1)
			t.expect(world.MessagesNamed("DamageTaken")[1].Player).toBe(world.Combatants[1].Player)
			t.expect(#world.MessagesNamed("CombatFeedback")).toBe(1)
			t.expect(world.MessagesNamed("CombatFeedback")[1].Player).toBe(world.Combatants[1].Player)
		end)

		t.it("skips the burst when the killer has no ink owner and still eliminates", function()
			world.Teams:SetTeam(1, 0) -- unassigned: owner 0 (would paint neutral)
			world.Teams:SetFriendlyFire(false)
			model:Kill(2, "Weapon", 1)
			t.expect(#eliminations).toBe(1)
			t.expect(eliminations[1].KillerId).toBe(1)
			t.expect(#world.Paints).toBe(0)
		end)
	end)

	t.describe("assists", function()
		t.it("credits hostile damagers within the window, excluding the killer", function()
			model:ApplyDamage(hit(2, 3, 20))
			world.Advance(1)
			model:ApplyDamage(hit(2, 1, 30)) -- the killer also hit earlier
			world.Advance(2)
			model:ApplyDamage(hit(2, 1, MAX))
			t.expect(eliminations[1].KillerId).toBe(1)
			t.expect(eliminations[1].AssistIds).toEqual({ 3 })
		end)

		t.it("drops damage older than the assist window", function()
			model:ApplyDamage(hit(2, 3, 20))
			world.Advance(HEALTH.AssistWindow + 0.1)
			model:ApplyDamage(hit(2, 1, MAX))
			t.expect(eliminations[1].AssistIds).toEqual({})
		end)

		t.it("lists several assisters by Id and never a teammate of the victim", function()
			world.Teams:SetFriendlyFire(true)
			world.AddCombatant(5, { Team = 1 })
			world.Feet[5] = Vector3.new(5, 0, 5)
			model:ApplyDamage(hit(2, 5, 10))
			model:ApplyDamage(hit(2, 3, 10))
			model:ApplyDamage(hit(2, 4, 10)) -- the victim's own teammate (friendly fire on)
			model:ApplyDamage(hit(2, 1, MAX))
			t.expect(eliminations[1].AssistIds).toEqual({ 3, 5 })
		end)

		t.it("starts every life with a clean history", function()
			model:ApplyDamage(hit(2, 3, 20))
			model:ApplyDamage(hit(2, 1, MAX))
			world.ForceState(2, STATE.Respawning)
			world.ForceState(2, STATE.KidAir)
			t.expect(model:GetHealth(2)).toBe(MAX)
			model:ApplyDamage(hit(2, 1, MAX))
			t.expect(#eliminations).toBe(2)
			t.expect(eliminations[2].AssistIds).toEqual({})
		end)
	end)

	t.describe("double deaths", function()
		t.it("two combatants eliminating each other in one step produce two consistent eliminations", function()
			model:ApplyDamage(hit(2, 1, MAX - 20))
			model:ApplyDamage(hit(1, 2, MAX - 20))
			-- Same server step: 1's shot lands first; 2's shot was already in flight and still lands.
			local first = model:ApplyDamage(hit(2, 1, 30))
			local second = model:ApplyDamage(hit(1, 2, 30))
			t.expect(first.Killed).toBe(true)
			t.expect(second.Killed).toBe(true)
			t.expect(#eliminations).toBe(2)
			t.expect(eliminations[1].VictimId).toBe(2)
			t.expect(eliminations[1].KillerId).toBe(1)
			t.expect(eliminations[2].VictimId).toBe(1)
			t.expect(eliminations[2].KillerId).toBe(2)
			t.expect(world.GetState(1)).toBe(STATE.Dead)
			t.expect(world.GetState(2)).toBe(STATE.Dead)
			-- Each victim bursts into the other's ink at its own feet.
			t.expect(#world.Paints).toBe(2)
			t.expect(world.Paints[1].Source.OwnerId).toBe(1)
			t.expect(world.Paints[1].Spec.Position).toBe(FEET[2])
			t.expect(world.Paints[2].Source.OwnerId).toBe(2)
			t.expect(world.Paints[2].Spec.Position).toBe(FEET[1])
			t.expect(#world.MessagesNamed("CombatantEliminated")).toBe(2)
		end)

		t.it("stays consistent when an Eliminated handler re-enters", function()
			local nested: { any } = {}
			local connection = signals.Eliminated:Connect(function(event)
				-- A mode reacting to a death: hits the dead victim again and kills someone else.
				table.insert(nested, model:ApplyDamage(hit(event.VictimId, 3, 50)))
				if event.VictimId == 2 then
					model:Kill(4, "System")
				end
			end)
			model:ApplyDamage(hit(2, 1, MAX))
			connection:Disconnect()
			t.expect(#eliminations).toBe(2)
			t.expect(eliminations[1].VictimId).toBe(2)
			t.expect(eliminations[2].VictimId).toBe(4)
			t.expect(nested[1]).toEqual({ Applied = 0, Blocked = false, Killed = false, VictimHealth = 0 })
		end)
	end)

	t.describe("Kill", function()
		t.it("bypasses protection and credits the given attacker", function()
			world.AddModifier(2, MOD.SpawnProtected, 5)
			model:Kill(2, "Special", 1)
			t.expect(#eliminations).toBe(1)
			t.expect(eliminations[1].KillerId).toBe(1)
			t.expect(eliminations[1].SourceKind).toBe("Special")
			t.expect(world.GetState(2)).toBe(STATE.Dead)
		end)

		t.it("credits the recent attacker for environment kills only within the window", function()
			model:ApplyDamage(hit(2, 1, 10))
			world.Advance(PlayerConfig.SeaDeath.KillCreditWindow - 0.5)
			model:Kill(2, "Environment")
			t.expect(eliminations[1].KillerId).toBe(1)
			t.expect(eliminations[1].KillerName).toBe("Combatant 1") -- Chat 42: the credited killer is named
			t.expect(world.Paints[1].Source.CombatantId).toBe(1)

			model:ApplyDamage(hit(4, 1, 10))
			world.Advance(PlayerConfig.SeaDeath.KillCreditWindow + 0.5)
			model:Kill(4, "Environment")
			t.expect(eliminations[2].KillerId).toBeNil()
			t.expect(eliminations[2].KillerName).toBeNil() -- nobody to name; the victim still is
			t.expect(eliminations[2].VictimName).toBe("Combatant 4")
			model:ApplyDamage(hit(3, 2, 10))
			model:Kill(3, "System") -- System kills never take credit from history
			t.expect(eliminations[3].KillerId).toBeNil()
		end)

		t.it("never credits a victim with its own elimination", function()
			model:Kill(2, "Weapon", 2)
			t.expect(eliminations[1].KillerId).toBeNil()
			t.expect(#world.Paints).toBe(0)
		end)

		t.it("validates its arguments", function()
			t.expect(function()
				model:Kill(2, "Nope")
			end).toThrow("sourceKind must be a DamageSourceKind")
			t.expect(function()
				model:Kill("2", "System")
			end).toThrow("victimId must be an integer")
			t.expect(function()
				model:Kill(2, "System", 1.5)
			end).toThrow("attackerId must be an integer")
		end)
	end)

	t.describe("enemy ink", function()
		local function stepFor(seconds: number, dt: number)
			local steps = math.floor(seconds / dt + 0.5)
			for _ = 1, steps do
				world.Advance(dt)
				model:Step(dt)
			end
		end

		t.it("deals DamagePerSecond on hostile ink, from the server ground sample", function()
			world.SetGround(1, "Hostile")
			stepFor(0.5, 0.1)
			t.expect(model:GetHealth(1)).toBeCloseTo(MAX - ENEMY_INK.DamagePerSecond * 0.5, 1e-6)
			t.expect(#hits).toBe(0) -- no Damaged / DamageTaken spam for ink ticks
			t.expect(#world.MessagesNamed("DamageTaken")).toBe(0)
		end)

		t.it("caps each exposure and recovers the budget off ink", function()
			world.SetGround(1, "Hostile")
			stepFor(3, 0.1)
			local capped = MAX - ENEMY_INK.DamageCapPerExposure
			t.expect(model:GetHealth(1)).toBeCloseTo(capped, 1e-6)
			-- Off ink for 0.8 s: the budget decays by ExposureDecayPerSecond * 0.8; regen has not resumed yet (0.9 s).
			world.SetGround(1, "Neutral")
			stepFor(0.8, 0.1)
			t.expect(model:GetHealth(1)).toBeCloseTo(capped, 1e-6)
			world.SetGround(1, "Hostile")
			stepFor(3, 0.1)
			t.expect(model:GetHealth(1)).toBeCloseTo(capped - ENEMY_INK.ExposureDecayPerSecond * 0.8, 1e-6)
		end)

		t.it("never takes HP below MinHealth, alone or through ApplyDamage", function()
			model:ApplyDamage(hit(1, nil, MAX - 5))
			world.SetGround(1, "Hostile")
			stepFor(2, 0.1)
			t.expect(model:GetHealth(1)).toBeCloseTo(ENEMY_INK.MinHealth, 1e-6)
			t.expect(model:IsAlive(1)).toBe(true)
			local result = model:ApplyDamage(hit(1, nil, 50, { SourceKind = "EnemyInk" }))
			t.expect(result.Killed).toBe(false)
			t.expect(result.Applied).toBe(0)
			t.expect(#eliminations).toBe(0)
		end)

		t.it("does nothing while protected, when airborne, or on friendly and neutral ink", function()
			world.AddModifier(1, MOD.SpawnProtected, 1)
			world.SetGround(1, "Hostile")
			stepFor(0.9, 0.1)
			t.expect(model:GetHealth(1)).toBe(MAX)
			world.SetGround(1, nil)
			stepFor(0.5, 0.1)
			world.SetGround(1, "Friendly")
			stepFor(0.5, 0.1)
			world.SetGround(1, "Neutral")
			stepFor(0.5, 0.1)
			t.expect(model:GetHealth(1)).toBe(MAX)
		end)

		t.it("holds the regen timer so regen resumes RegenDelay - RegenBlockTime after stepping off", function()
			world.SetGround(1, "Hostile")
			stepFor(1, 0.1)
			local afterInk = model:GetHealth(1)
			world.SetGround(1, "Neutral")
			stepFor(HEALTH.RegenDelay - ENEMY_INK.RegenBlockTime - 0.2, 0.1)
			t.expect(model:GetHealth(1)).toBeCloseTo(afterInk, 1e-6)
			stepFor(0.4, 0.1)
			t.expect(model:GetHealth(1)).toBeGreaterThan(afterInk)
		end)

		t.it("does not run in Locked states (super jump, specials)", function()
			world.ForceState(1, STATE.SuperJumpCharge)
			world.SetGround(1, "Hostile")
			stepFor(1, 0.1)
			t.expect(model:GetHealth(1)).toBe(MAX)
		end)
	end)

	t.describe("regeneration", function()
		t.it("waits RegenDelay after damage, then heals RegenRate", function()
			model:ApplyDamage(hit(1, 2, 50))
			world.Advance(HEALTH.RegenDelay - 0.1)
			model:Step(0.1)
			t.expect(model:GetHealth(1)).toBe(MAX - 50)
			world.Advance(0.2)
			model:Step(0.1)
			t.expect(model:GetHealth(1)).toBeCloseTo(MAX - 50 + HEALTH.RegenRate * 0.1, 1e-6)
		end)

		t.it("heals RegenRateSubmerged while swimming in own ink on the ground", function()
			world.ForceState(1, STATE.SquidSwimming)
			model:ResetHealth(1)
			model:ApplyDamage(hit(1, 2, 50))
			world.Advance(HEALTH.RegenDelay + 0.1)
			model:Step(0.1)
			t.expect(model:GetHealth(1)).toBeCloseTo(MAX - 50 + HEALTH.RegenRateSubmerged * 0.1, 1e-6)
		end)

		t.it("heals the normal RegenRate while wall swimming (INKWAVE: submerged needs ground)", function()
			world.ForceState(1, STATE.SquidWallSwimming)
			model:ResetHealth(1)
			model:ApplyDamage(hit(1, 2, 50))
			world.Advance(HEALTH.RegenDelay + 0.1)
			model:Step(0.1)
			t.expect(model:GetHealth(1)).toBeCloseTo(MAX - 50 + HEALTH.RegenRate * 0.1, 1e-6)
		end)

		t.it("stops at MaxHP and publishes full health immediately", function()
			model:ApplyDamage(hit(1, 2, 5))
			world.Advance(HEALTH.RegenDelay + 1)
			model:Step(0.5)
			t.expect(model:GetHealth(1)).toBe(MAX)
			t.expect(world.Combatants[1].Record:GetAttribute(ATTR.HP)).toBe(MAX)
		end)

		t.it("throttles continuous HP replication to ReplicationInterval", function()
			model:ApplyDamage(hit(1, 2, 50))
			world.Advance(HEALTH.RegenDelay + 0.01)
			local record = world.Combatants[1].Record
			local previous = record:GetAttribute(ATTR.HP)
			local writes = 0
			for _ = 1, 30 do -- one second of 30 Hz ticks, healing every tick
				world.Advance(1 / 30)
				model:Step(1 / 30)
				local value = record:GetAttribute(ATTR.HP)
				if value ~= previous then
					writes += 1
					previous = value
				end
			end
			t.expect(model:GetHealth(1)).toBeCloseTo(MAX - 50 + HEALTH.RegenRate * 1, 1e-6)
			-- 30 changes, at most one write per interval (plus the first).
			t.expect(writes).toBeGreaterThanOrEqual(5)
			t.expect(writes).toBeLessThanOrEqual(math.ceil(1 / HEALTH.ReplicationInterval) + 1)
		end)

		t.it("does not heal the dead or Locked states", function()
			model:ApplyDamage(hit(1, 2, 50))
			world.ForceState(1, STATE.SpecialLocked)
			world.Advance(HEALTH.RegenDelay + 1)
			model:Step(0.5)
			t.expect(model:GetHealth(1)).toBe(MAX - 50)
			model:ApplyDamage(hit(3, 2, MAX))
			world.Advance(5)
			model:Step(0.5)
			t.expect(model:GetHealth(3)).toBe(0)
		end)
	end)

	t.describe("sea and kill volumes", function()
		t.it("splats combatants below the sea plane with no ground under them", function()
			world.GroundBelow = function(_origin: Vector3, _length: number): boolean
				return false
			end
			world.Feet[1] = Vector3.new(0, PlayerConfig.SeaDeath.Height + 0.5, 0)
			model:Step(1 / 30)
			t.expect(#eliminations).toBe(0) -- above the plane
			world.Feet[1] = Vector3.new(0, PlayerConfig.SeaDeath.Height - 0.1, 0)
			model:Step(1 / 30)
			t.expect(#eliminations).toBe(1)
			t.expect(eliminations[1].SourceKind).toBe("Environment")
			t.expect(eliminations[1].KillerId).toBeNil()
			t.expect(eliminations[1].VictimName).toBe("Combatant 1") -- Chat 42
			t.expect(world.GetState(1)).toBe(STATE.Dead)
		end)

		t.it("keeps dry pits below sea level safe and probes from above the feet", function()
			local probes: { { Origin: Vector3, Length: number } } = {}
			world.GroundBelow = function(origin: Vector3, length: number): boolean
				table.insert(probes, { Origin = origin, Length = length })
				return true
			end
			world.Feet[1] = Vector3.new(3, -12, 4)
			model:Step(1 / 30)
			t.expect(#eliminations).toBe(0)
			t.expect(probes[1].Origin).toBeCloseTo(Vector3.new(3, -12 + PlayerConfig.SeaDeath.GroundCheckWindow, 4), 1e-6)
			t.expect(probes[1].Length).toBe(PlayerConfig.SeaDeath.GroundProbeLength)
		end)

		t.it("gives the splat to the last attacker within the credit window", function()
			world.GroundBelow = function(_origin: Vector3, _length: number): boolean
				return false
			end
			model:ApplyDamage(hit(2, 1, 20))
			world.Advance(3)
			world.Feet[2] = Vector3.new(10, -20, 0)
			model:Step(1 / 30)
			t.expect(eliminations[1].KillerId).toBe(1)
			t.expect(world.Paints[1].Source.OwnerId).toBe(1)
		end)

		t.it("splats anyone inside a KillVolume, even while protected", function()
			world.AddKillVolume(Vector3.new(100, 0, 100), Vector3.new(10, 10, 10))
			world.AddModifier(4, MOD.SpawnProtected, 5)
			world.Feet[4] = Vector3.new(102, 1, 98)
			model:Step(1 / 30)
			t.expect(#eliminations).toBe(1)
			t.expect(eliminations[1].VictimId).toBe(4)
			t.expect(eliminations[1].SourceKind).toBe("Environment")
		end)
	end)

	t.describe("lives follow the authoritative state", function()
		t.it("starts a new life with full HP when the state becomes alive again", function()
			model:ApplyDamage(hit(2, 1, MAX))
			world.ForceState(2, STATE.Respawning)
			t.expect(model:IsAlive(2)).toBe(false)
			world.ForceState(2, STATE.KidAir)
			t.expect(model:IsAlive(2)).toBe(true)
			t.expect(model:GetHealth(2)).toBe(MAX)
			t.expect(world.Combatants[2].Record:GetAttribute(ATTR.Alive)).toBe(true)
			t.expect(world.Combatants[2].Record:GetAttribute(ATTR.HP)).toBe(MAX)
		end)

		t.it("leaves the fight silently when the state becomes non-alive elsewhere", function()
			world.ForceState(3, STATE.None) -- despawned
			t.expect(model:IsAlive(3)).toBe(false)
			t.expect(model:GetHealth(3)).toBe(0)
			t.expect(#eliminations).toBe(0)
		end)

		t.it("reconciles from GetState even without StateChanged events", function()
			local environment = world.DamageEnv()
			environment.StateChanged = nil
			local quiet = DamageModel.new(environment, freshSignals())
			quiet:TrackExisting()
			world.States[2] = STATE.Dead
			t.expect(quiet:IsAlive(2)).toBe(false)
			world.States[2] = STATE.KidGround
			t.expect(quiet:GetHealth(2)).toBe(MAX)
			quiet:Destroy()
		end)

		t.it("does not revive a combatant whose Dead transition was refused", function()
			world.ForceState(2, STATE.SuperJumpTravel)
			local environment = world.DamageEnv()
			environment.SetState = function(_id: number, _state: number, _reason: string): boolean
				return false
			end
			local strict = DamageModel.new(environment, freshSignals())
			strict:TrackExisting()
			strict:ApplyDamage(hit(2, 1, MAX))
			world.ForceState(2, STATE.SuperJumpCharge) -- still "alive" in CharacterService: no zombie
			t.expect(strict:IsAlive(2)).toBe(false)
			t.expect(strict:GetHealth(2)).toBe(0)
			strict:Destroy()
		end)

		t.it("tracks combatants that join later, dead until their first spawn", function()
			world.AddCombatant(7, { Team = 2, State = STATE.None })
			t.expect(model:IsAlive(7)).toBe(false)
			t.expect(world.Combatants[7].Record:GetAttribute(ATTR.HP)).toBe(0)
			t.expect(world.Combatants[7].Record:GetAttribute(ATTR.MaxHP)).toBe(HEALTH.Max)
			world.ForceState(7, STATE.Respawning)
			world.ForceState(7, STATE.KidAir)
			t.expect(model:GetHealth(7)).toBe(HEALTH.Max)
		end)
	end)

	t.describe("heal and reset", function()
		t.it("heals the living up to max and ignores the dead", function()
			model:ApplyDamage(hit(1, 2, 50))
			model:Heal(1, 20)
			t.expect(model:GetHealth(1)).toBe(MAX - 30)
			model:Heal(1, 500)
			t.expect(model:GetHealth(1)).toBe(MAX)
			model:ApplyDamage(hit(3, 2, MAX))
			model:Heal(3, 50)
			t.expect(model:GetHealth(3)).toBe(0)
			t.expect(function()
				model:Heal(1, -1)
			end).toThrow("amount must be a finite number >= 0")
		end)

		t.it("resets health and history for the living; the dead stay dead", function()
			model:ApplyDamage(hit(2, 3, 40))
			model:ResetHealth(2)
			t.expect(model:GetHealth(2)).toBe(MAX)
			model:ApplyDamage(hit(2, 1, MAX))
			t.expect(eliminations[1].AssistIds).toEqual({}) -- history cleared by the reset
			model:ResetHealth(2)
			t.expect(model:IsAlive(2)).toBe(false)
			t.expect(model:GetHealth(2)).toBe(0)
			t.expect(model:GetMaxHealth(2)).toBe(HEALTH.Max)
			t.expect(model:GetMaxHealth(123)).toBe(HEALTH.Max)
		end)
	end)

	t.describe("disconnects", function()
		t.it("forgets a leaving victim without an elimination", function()
			model:ApplyDamage(hit(2, 1, 50))
			world.RemoveCombatant(2)
			t.expect(model:IsTracked(2)).toBe(false)
			t.expect(model:ApplyDamage(hit(2, 1, MAX)).Applied).toBe(0)
			model:Step(0.1)
			t.expect(#eliminations).toBe(0)
		end)

		t.it("never credits a departed attacker (no stale history)", function()
			world.GroundBelow = function(_origin: Vector3, _length: number): boolean
				return false
			end
			model:ApplyDamage(hit(2, 3, 20))
			model:ApplyDamage(hit(2, 1, 20))
			world.RemoveCombatant(1)
			world.RemoveCombatant(3)
			world.Feet[2] = Vector3.new(0, -30, 0)
			model:Step(1 / 30)
			t.expect(#eliminations).toBe(1)
			t.expect(eliminations[1].KillerId).toBeNil()
			t.expect(eliminations[1].AssistIds).toEqual({})
			t.expect(#world.Paints).toBe(0)
		end)
	end)
end
