--!strict
-- Wave H (Chat 32): DamageModel with hit zones — CombatFeedback carries the zone and the hit's damage
-- (overkill included, nil when blocked), a splat by a Head hit is a Headshot in the EliminationEvent,
-- 200 HP lives, and assists keep crediting other hostile attackers within the window. DamageFakes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local DamageFakes = require(script.Parent.Support.DamageFakes)

local MOD = CharacterState.Modifier
local HP = PlayerConfig.Health.Max

local function hit(victimId: number, attackerId: number, amount: number, tags: { string }?): any
	return {
		VictimId = victimId,
		AttackerId = attackerId,
		Amount = amount,
		SourceKind = "Weapon",
		WeaponId = "InkAK",
		SourcePosition = Vector3.new(0, 0, 0),
		Tags = tags,
	}
end

return function(t: TestKit.Context)
	local world: any
	local model: any
	local signals: any
	local eliminations: { any }

	t.beforeEach(function()
		world = DamageFakes.world()
		world.AddCombatant(1, { Team = 1 })
		world.AddCombatant(2, { Team = 2 })
		world.AddCombatant(3, { Team = 1 })
		world.Feet[2] = Vector3.new(10, 0, 0)
		model, signals, eliminations = DamageFakes.damage(world)
		t.expect(signals).never.toBeNil()
	end)

	t.afterEach(function()
		model:Destroy()
	end)

	t.it("starts every life at 200 HP", function()
		t.expect(model:GetHealth(2)).toBe(HP)
		t.expect(model:GetMaxHealth(2)).toBe(200)
	end)

	t.it("sends the zone and the damage of a hit to the attacker", function()
		model:ApplyDamage(hit(2, 1, 60, { "Direct", "Head" }))
		local feedback = world.MessagesNamed("CombatFeedback")
		t.expect(#feedback).toBe(1)
		t.expect(feedback[1].Payload.Zone).toBe("Head")
		t.expect(feedback[1].Payload.Damage).toBe(60)
		t.expect(feedback[1].Payload.Amount).toBe(60)
		model:ApplyDamage(hit(2, 1, 34, { "Direct", "Body" }))
		model:ApplyDamage(hit(2, 1, 27, { "Direct", "Limb" }))
		model:ApplyDamage(hit(2, 1, 40, { "Splash" }))
		feedback = world.MessagesNamed("CombatFeedback")
		t.expect(feedback[2].Payload.Zone).toBe("Body")
		t.expect(feedback[3].Payload.Zone).toBe("Limb")
		t.expect(feedback[4].Payload.Zone).toBeNil() -- splash has no zone
		t.expect(feedback[4].Payload.Damage).toBe(40)
		t.expect(model:GetHealth(2)).toBe(HP - 60 - 34 - 27 - 40)
	end)

	t.it("reports the hit's full damage on an overkill and none when protection blocks it", function()
		model:ApplyDamage(hit(2, 1, 180, { "Direct", "Body" }))
		model:ApplyDamage(hit(2, 1, 60, { "Direct", "Head" }))
		local feedback = world.MessagesNamed("CombatFeedback")
		t.expect(feedback[2].Payload.Amount).toBe(20) -- applied
		t.expect(feedback[2].Payload.Damage).toBe(60) -- the number to show
		t.expect(feedback[2].Payload.Killed).toBe(true)
		world.AddModifier(1, MOD.SpawnProtected, 5)
		model:ApplyDamage(hit(1, 2, 60, { "Direct", "Head" }))
		feedback = world.MessagesNamed("CombatFeedback")
		t.expect(feedback[3].Payload.Blocked).toBe(true)
		t.expect(feedback[3].Payload.Damage).toBeNil()
		t.expect(feedback[3].Payload.Zone).toBe("Head")
	end)

	t.it("marks a splat by a Head hit as a headshot (and only that one)", function()
		model:ApplyDamage(hit(2, 1, 150, { "Direct", "Body" }))
		model:ApplyDamage(hit(2, 1, 60, { "Direct", "Head" }))
		t.expect(#eliminations).toBe(1)
		t.expect(eliminations[1].Headshot).toBe(true)
		local feed = world.MessagesNamed("CombatantEliminated")
		t.expect(feed[1].Payload.Headshot).toBe(true)
		-- a body splat carries no headshot
		world.AddCombatant(4, { Team = 2 })
		model:ApplyDamage(hit(4, 1, 210, { "Direct", "Body" }))
		t.expect(#eliminations).toBe(2)
		t.expect(eliminations[2].Headshot).toBeNil()
	end)

	t.it("credits an assist to another hostile attacker within the window", function()
		world.AddCombatant(5, { Team = 1 })
		model:ApplyDamage(hit(2, 3, 60, { "Direct", "Head" }))
		world.Time += PlayerConfig.Health.AssistWindow - 0.5
		model:ApplyDamage(hit(2, 1, 150, { "Direct", "Body" }))
		t.expect(#eliminations).toBe(1)
		t.expect(eliminations[1].KillerId).toBe(1)
		t.expect(eliminations[1].AssistIds).toEqual({ 3 })
	end)
end
