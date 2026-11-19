--!strict
-- Audit/Server (2026-11-13, round 5: server_match#20): a combatant that leaves the fight without an elimination, a rule
-- option whose default keeps today's behaviour (DamageModel LEAVE_KILL_CREDIT = false: no event, no credit). On: while
-- combat counts and a recent attacker could still damage it, the leave is an Environment elimination credited to that
-- attacker. On DamageFakes (no services).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local DamageFakes = require(script.Parent.Parent.Parent.Damage.Support.DamageFakes)

local STATE = CharacterState.Id
local SHOOTER, VICTIM = 1, 2

local function hit(): any
	return { VictimId = VICTIM, AttackerId = SHOOTER, Amount = 30, SourceKind = "Weapon", WeaponId = "InkAK" }
end

return function(t: TestKit.Context)
	local world: any
	local model: any
	local eliminations: { any }

	t.beforeEach(function()
		world = DamageFakes.world()
		world.AddCombatant(SHOOTER, { Team = 1 })
		world.AddCombatant(VICTIM, { Team = 2 })
		local _signals
		model, _signals, eliminations = DamageFakes.damage(world)
	end)

	t.describe("leaving the fight without an elimination (server_match#20)", function()
		t.it("off (today): no event, no credit", function()
			model:ApplyDamage(hit())
			world.ForceState(VICTIM, STATE.None) -- the character is lost (below the destroy height / the player left)
			t.expect(#eliminations).toBe(0)
		end)

		t.it("on: the last attacker within the window gets an Environment splat", function()
			model:SetLeaveKillCredit(true)
			model:ApplyDamage(hit())
			world.ForceState(VICTIM, STATE.None)
			t.expect(#eliminations).toBe(1)
			local event = eliminations[1]
			t.expect(event.VictimId).toBe(VICTIM)
			t.expect(event.KillerId).toBe(SHOOTER)
			t.expect(event.SourceKind).toBe("Environment")
		end)

		t.it("on: no credit once the window has passed, without an attacker, or while combat does not count (a reset)", function()
			model:SetLeaveKillCredit(true)
			model:ApplyDamage(hit())
			world.Advance(PlayerConfig.SeaDeath.KillCreditWindow + 1)
			world.ForceState(VICTIM, STATE.None)
			t.expect(#eliminations).toBe(0)
			world.ForceState(VICTIM, STATE.KidGround) -- a new life
			world.ForceState(VICTIM, STATE.None) -- left with no attacker at all
			t.expect(#eliminations).toBe(0)
			world.ForceState(VICTIM, STATE.KidGround)
			model:ApplyDamage(hit())
			model:SetCombatTracking(false) -- the match phases that lock controls (a reset)
			world.ForceState(VICTIM, STATE.None)
			t.expect(#eliminations).toBe(0)
		end)
	end)
end
