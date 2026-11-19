--!strict
--[[
	Damage/OneShot (2026-10-14, admin dashboard N10; reference/admin_dashboard/build/agents/weapons/CHANGES.md): the
	admin OneShot power in DamageService (DamageModel's Environment.OneShot, which DamageService/Adapter answers from
	AdminService.Powers). A flagged attacker's Weapon or Bomb hit takes every HP left; Special / EnemyInk / Environment
	damage is unchanged; friendly fire, SpawnProtected, Invulnerable and the base shelter still win (they run first) and
	armour cannot save the victim. Without the power, for another attacker, and with no OneShot entry at all, every
	hit is exactly as before. Runs on DamageFakes (no services); the attacker ids are DamageFakes ids, so every power set
	here is forgotten after each test.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local DamageFakes = require(script.Parent.Support.DamageFakes)

local Services = ServerScriptService.Server.Services
local DamageModel = (require :: any)(Services.DamageService.DamageModel)
local DamageAdapter = (require :: any)(Services.DamageService.Adapter)
local Powers = (require :: any)(Services.AdminService.Powers)

local MOD = CharacterState.Modifier
local MAX = PlayerConfig.Health.Max
-- Fixture ids far above real CombatantIds (Powers is keyed by id): attacker (team 1), victim (team 2), teammate (team 1)
local SHOOTER = 907001
local VICTIM = 907002
local MATE = 907003
local OTHER = 907004 -- another team 1 attacker without the power

return function(t: TestKit.Context)
	local world: any
	local model: any
	local eliminations: { any }

	local function hit(victimId: number, attackerId: number?, amount: number, kind: string?): any
		return {
			VictimId = victimId,
			AttackerId = attackerId,
			Amount = amount,
			SourceKind = kind or "Weapon",
			WeaponId = "InkAK",
		}
	end

	local function build(withOneShot: boolean)
		if model ~= nil then
			model:Destroy()
		end
		local env = world.DamageEnv()
		if withOneShot then
			env.OneShot = function(attackerId: number): boolean
				return Powers.Has(attackerId, "OneShot")
			end
		end
		local signals = { Damaged = Signal.new(), Eliminated = Signal.new() }
		eliminations = {}
		signals.Eliminated:Connect(function(event)
			table.insert(eliminations, event)
		end)
		model = DamageModel.new(env, signals :: any)
		model:Connect()
		model:TrackExisting()
	end

	t.beforeEach(function()
		world = DamageFakes.world()
		world.AddCombatant(SHOOTER, { Team = 1 })
		world.AddCombatant(VICTIM, { Team = 2 })
		world.AddCombatant(MATE, { Team = 1 })
		world.AddCombatant(OTHER, { Team = 1, Kind = "Bot" })
		model = nil
		build(true)
	end)

	t.afterEach(function()
		for _, id in { SHOOTER, VICTIM, MATE, OTHER } do
			Powers.ForgetCombatant(id)
		end
		if model ~= nil then
			model:Destroy()
			model = nil
		end
	end)

	t.describe("without the power (nothing changes)", function()
		t.it("a 50 damage weapon hit takes 50", function()
			local result = model:ApplyDamage(hit(VICTIM, SHOOTER, 50))
			t.expect(result.Applied).toBe(50)
			t.expect(result.Killed).toBe(false)
			t.expect(model:GetHealth(VICTIM)).toBe(MAX - 50)
		end)

		t.it("a model without a OneShot entry ignores the power", function()
			build(false)
			Powers.SetForCombatant(SHOOTER, "OneShot", true)
			local result = model:ApplyDamage(hit(VICTIM, SHOOTER, 50))
			t.expect(result.Killed).toBe(false)
			t.expect(model:GetHealth(VICTIM)).toBe(MAX - 50)
		end)
	end)

	t.describe("with OneShot", function()
		t.it("a weapon hit splats, credited to the attacker", function()
			Powers.SetForCombatant(SHOOTER, "OneShot", true)
			local result = model:ApplyDamage(hit(VICTIM, SHOOTER, 1))
			t.expect(result.Killed).toBe(true)
			t.expect(result.Applied).toBe(MAX)
			t.expect(result.VictimHealth).toBe(0)
			t.expect(#eliminations).toBe(1)
			t.expect(eliminations[1].KillerId).toBe(SHOOTER)
		end)

		t.it("a hurt victim takes exactly what is left", function()
			model:ApplyDamage(hit(VICTIM, OTHER, 120))
			Powers.SetForCombatant(SHOOTER, "OneShot", true)
			local result = model:ApplyDamage(hit(VICTIM, SHOOTER, 5))
			t.expect(result.Killed).toBe(true)
			t.expect(result.Applied).toBe(MAX - 120)
		end)

		t.it("a bomb hit splats too", function()
			Powers.SetForCombatant(SHOOTER, "OneShot", true)
			t.expect(model:ApplyDamage(hit(VICTIM, SHOOTER, 10, "Bomb")).Killed).toBe(true)
		end)

		t.it("special and system damage keep their amount", function()
			Powers.SetForCombatant(SHOOTER, "OneShot", true)
			local special = model:ApplyDamage(hit(VICTIM, SHOOTER, 10, "Special"))
			t.expect(special.Killed).toBe(false)
			t.expect(special.Applied).toBe(10)
			local system = model:ApplyDamage(hit(VICTIM, SHOOTER, 10, "System"))
			t.expect(system.Killed).toBe(false)
			t.expect(model:GetHealth(VICTIM)).toBe(MAX - 20)
		end)

		t.it("only the flagged attacker", function()
			Powers.SetForCombatant(SHOOTER, "OneShot", true)
			local result = model:ApplyDamage(hit(VICTIM, OTHER, 30))
			t.expect(result.Killed).toBe(false)
			t.expect(model:GetHealth(VICTIM)).toBe(MAX - 30)
		end)

		t.it("friendly fire still wins: a teammate is never hit", function()
			Powers.SetForCombatant(SHOOTER, "OneShot", true)
			local result = model:ApplyDamage(hit(MATE, SHOOTER, 30))
			t.expect(result.Blocked).toBe(true)
			t.expect(result.Applied).toBe(0)
			t.expect(model:GetHealth(MATE)).toBe(MAX)
		end)

		t.it("SpawnProtected and Invulnerable still block", function()
			Powers.SetForCombatant(SHOOTER, "OneShot", true)
			world.AddModifier(VICTIM, MOD.SpawnProtected, 1.6)
			local protected = model:ApplyDamage(hit(VICTIM, SHOOTER, 30))
			t.expect(protected.Blocked).toBe(true)
			t.expect(model:GetHealth(VICTIM)).toBe(MAX)
			world.RemoveModifier(VICTIM, MOD.SpawnProtected)
			world.AddModifier(VICTIM, MOD.Invulnerable, 5)
			local invulnerable = model:ApplyDamage(hit(VICTIM, SHOOTER, 30))
			t.expect(invulnerable.Blocked).toBe(true)
			t.expect(model:GetHealth(VICTIM)).toBe(MAX)
		end)

		t.it("an Armored 0 still blocks; a partial armour cannot save the victim", function()
			Powers.SetForCombatant(SHOOTER, "OneShot", true)
			world.AddModifier(VICTIM, MOD.Armored, 5, 0)
			t.expect(model:ApplyDamage(hit(VICTIM, SHOOTER, 30)).Blocked).toBe(true)
			world.RemoveModifier(VICTIM, MOD.Armored)
			world.AddModifier(VICTIM, MOD.Armored, 5, 0.25)
			t.expect(model:ApplyDamage(hit(VICTIM, SHOOTER, 30)).Killed).toBe(true)
		end)

		t.it("turned off, hits are normal again", function()
			Powers.SetForCombatant(SHOOTER, "OneShot", true)
			Powers.SetForCombatant(SHOOTER, "OneShot", false)
			local result = model:ApplyDamage(hit(VICTIM, SHOOTER, 40))
			t.expect(result.Killed).toBe(false)
			t.expect(model:GetHealth(VICTIM)).toBe(MAX - 40)
		end)
	end)

	t.describe("DamageService adapter", function()
		t.it("lists OneShot and answers it from the attacker's power", function()
			t.expect(DamageAdapter.EntryNames.OneShot).toBe(true)
			local characters: any = {
				CombatantAdded = Signal.new(),
				CombatantRemoving = Signal.new(),
				StateChanged = Signal.new(),
			}
			local env = DamageAdapter.live({
				CharacterService = characters,
				TeamService = {},
				MapService = {},
				MovementValidationService = {},
				PaintService = {},
			} :: any, {
				Logger = (DamageFakes.logger()),
				Net = {
					FireAll = function(): boolean
						return true
					end,
					Fire = function(): boolean
						return true
					end,
				},
			} :: any)
			t.expect(type(env.OneShot)).toBe("function")
			t.expect(env.OneShot(SHOOTER)).toBe(false)
			Powers.SetForCombatant(SHOOTER, "OneShot", true)
			t.expect(env.OneShot(SHOOTER)).toBe(true)
			t.expect(env.OneShot(OTHER)).toBe(false)
		end)
	end)
end
