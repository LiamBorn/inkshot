--!strict
--[[
	Damage/InCombat (2026-10-16, Teleporting InkShot D9; reference/teleport_inkshot/build/incombat/CHANGES.md): the
	InCombat attribute on every combatant record (Keys.CombatantAttributes.InCombat) that the Super Jump map's red
	pulse reads. DamageService.CombatWindow holds the pure rules (what counts, the 4 s window); DamageModel keeps the
	window per health record, ends it on a splat, a new life, ResetHealth and SetCombatTracking(false) (DamageService:
	match phases that lock controls), and writes the attribute only when it changes. Runs on DamageFakes (no services).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local MatchPhases = require(ReplicatedStorage.Shared.Modes.MatchPhases)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local DamageFakes = require(script.Parent.Support.DamageFakes)

local Services = ServerScriptService.Server.Services
local CombatWindow = (require :: any)(Services.DamageService.CombatWindow)

local STATE = CharacterState.Id
local MOD = CharacterState.Modifier
local MAX = PlayerConfig.Health.Max
local ATTRIBUTE = "InCombat"

-- Fixture ids: shooter (team 1), victim (team 2), teammate (team 1), bystander (team 2)
local SHOOTER = 1
local VICTIM = 2
local MATE = 3
local BYSTANDER = 4

return function(t: TestKit.Context)
	local function hit(victimId: number, attackerId: number?, amount: number, kind: string?): any
		return {
			VictimId = victimId,
			AttackerId = attackerId,
			Amount = amount,
			SourceKind = kind or "Weapon",
			WeaponId = "InkAK",
		}
	end

	local function landed(applied: number?, blocked: boolean?): any
		return { Applied = applied or 30, Blocked = blocked == true, Killed = false, VictimHealth = MAX - (applied or 30) }
	end

	t.describe("CombatWindow rules (pure)", function()
		t.it("the window is 4 seconds and the attribute is Keys.CombatantAttributes.InCombat", function()
			t.expect(CombatWindow.Seconds).toBe(4)
			t.expect(Keys.CombatantAttributes.InCombat).toBe(ATTRIBUTE)
		end)

		t.it("a landed weapon, bomb or special hit puts both sides in combat", function()
			for _, kind in { "Weapon", "Bomb", "Special" } do
				local victimId, attackerId = CombatWindow.participants(hit(VICTIM, SHOOTER, 30, kind), landed())
				t.expect(victimId).toBe(VICTIM)
				t.expect(attackerId).toBe(SHOOTER)
			end
		end)

		t.it("enemy ink, world and system damage never count", function()
			for _, kind in { "EnemyInk", "Environment", "System" } do
				local victimId, attackerId = CombatWindow.participants(hit(VICTIM, SHOOTER, 30, kind), landed())
				t.expect(victimId).toBe(nil)
				t.expect(attackerId).toBe(nil)
			end
		end)

		t.it("a blocked hit or one that took no HP never counts", function()
			t.expect((CombatWindow.participants(hit(VICTIM, SHOOTER, 30), landed(0, true)))).toBe(nil)
			t.expect((CombatWindow.participants(hit(VICTIM, SHOOTER, 30), landed(0)))).toBe(nil)
		end)

		t.it("no attacker, or yourself: only the victim side", function()
			local victimId, attackerId = CombatWindow.participants(hit(VICTIM, nil, 30), landed())
			t.expect(victimId).toBe(VICTIM)
			t.expect(attackerId).toBe(nil)
			victimId, attackerId = CombatWindow.participants(hit(VICTIM, VICTIM, 30), landed())
			t.expect(victimId).toBe(VICTIM)
			t.expect(attackerId).toBe(nil)
		end)

		t.it("malformed input counts nothing", function()
			t.expect((CombatWindow.participants(nil :: any, landed()))).toBe(nil)
			t.expect((CombatWindow.participants(hit(VICTIM, SHOOTER, 30), nil :: any))).toBe(nil)
		end)

		t.it("extend never shortens a window", function()
			t.expect(CombatWindow.extend(CombatWindow.Never, 10)).toBe(14)
			t.expect(CombatWindow.extend(14, 12)).toBe(16)
			t.expect(CombatWindow.extend(20, 12)).toBe(20)
			t.expect(CombatWindow.extend(CombatWindow.Never, 10, 1)).toBe(11)
		end)

		t.it("active until the window's end (exclusive)", function()
			t.expect(CombatWindow.active(14, 13.99)).toBe(true)
			t.expect(CombatWindow.active(14, 14)).toBe(false)
			t.expect(CombatWindow.active(CombatWindow.Never, 0)).toBe(false)
		end)

		t.it("match end: the phases that lock controls are the ones DamageService clears on", function()
			for _, phase in { "Loading", "Intro", "Ended", "Results", "Resetting" } do
				t.expect(MatchPhases.ControlsLocked(phase)).toBe(true)
			end
			for _, phase in { "Lobby", "Playing", "FinalPhase" } do
				t.expect(MatchPhases.ControlsLocked(phase)).toBe(false)
			end
		end)

		-- DamageService itself is not required here (its dependencies start live services): read its source instead.
		local canReadSource, serviceSource = pcall(function(): any
			return (Services :: any).DamageService.Source
		end)
		if canReadSource and type(serviceSource) == "string" then
			t.it("DamageService wires it: IsInCombat, and the MatchPhase watcher drives SetCombatTracking", function()
				local source = serviceSource :: string
				t.expect(string.find(source, "function DamageService:IsInCombat(", 1, true) ~= nil).toBe(true)
				t.expect(string.find(source, "GetAttributeChangedSignal(Keys.MatchAttributes.MatchPhase)", 1, true) ~= nil).toBe(true)
				t.expect(string.find(source, "SetCombatTracking(combatAllowed())", 1, true) ~= nil).toBe(true)
			end)
		else
			t.skip("DamageService wires it (needs Source)", function() end)
		end
	end)

	t.describe("DamageModel InCombat attribute", function()
		local world: any
		local model: any

		local function record(id: number): Folder
			return world.Combatants[id].Record
		end

		local function inCombat(id: number): any
			return record(id):GetAttribute(ATTRIBUTE)
		end

		local function step(seconds: number)
			world.Advance(seconds)
			model:Step(seconds)
		end

		t.beforeEach(function()
			world = DamageFakes.world()
			world.AddCombatant(SHOOTER, { Team = 1 })
			world.AddCombatant(VICTIM, { Team = 2 })
			world.AddCombatant(MATE, { Team = 1 })
			world.AddCombatant(BYSTANDER, { Team = 2, Kind = "Bot" })
			model = DamageFakes.damage(world)
		end)

		t.afterEach(function()
			if model ~= nil then
				model:Destroy()
				model = nil
			end
		end)

		t.it("every tracked record carries InCombat = false", function()
			for _, id in { SHOOTER, VICTIM, MATE, BYSTANDER } do
				t.expect(inCombat(id)).toBe(false)
				t.expect(model:IsInCombat(id)).toBe(false)
			end
		end)

		t.it("a hit puts the victim (took) and the attacker (dealt) in combat, nobody else", function()
			model:ApplyDamage(hit(VICTIM, SHOOTER, 30))
			t.expect(inCombat(VICTIM)).toBe(true)
			t.expect(inCombat(SHOOTER)).toBe(true)
			t.expect(model:IsInCombat(VICTIM)).toBe(true)
			t.expect(model:IsInCombat(SHOOTER)).toBe(true)
			t.expect(inCombat(MATE)).toBe(false)
			t.expect(inCombat(BYSTANDER)).toBe(false)
		end)

		t.it("ends 4 s after the last hit, on the Step that passes it", function()
			model:ApplyDamage(hit(VICTIM, SHOOTER, 30))
			step(3.9)
			t.expect(inCombat(VICTIM)).toBe(true)
			t.expect(inCombat(SHOOTER)).toBe(true)
			step(0.1)
			t.expect(inCombat(VICTIM)).toBe(false)
			t.expect(inCombat(SHOOTER)).toBe(false)
			t.expect(model:IsInCombat(VICTIM)).toBe(false)
		end)

		t.it("another hit extends the window", function()
			model:ApplyDamage(hit(VICTIM, SHOOTER, 10))
			step(3)
			model:ApplyDamage(hit(VICTIM, SHOOTER, 10))
			step(2)
			t.expect(inCombat(VICTIM)).toBe(true)
			step(1.9)
			t.expect(inCombat(VICTIM)).toBe(true)
			step(0.2)
			t.expect(inCombat(VICTIM)).toBe(false)
		end)

		t.it("dealing damage alone keeps the attacker in combat", function()
			model:ApplyDamage(hit(VICTIM, SHOOTER, 10))
			step(3)
			model:ApplyDamage(hit(BYSTANDER, SHOOTER, 10))
			step(2)
			t.expect(inCombat(VICTIM)).toBe(false)
			t.expect(inCombat(SHOOTER)).toBe(true)
			t.expect(inCombat(BYSTANDER)).toBe(true)
		end)

		t.it("blocked hits (spawn protection, friendly fire) start nothing", function()
			world.AddModifier(VICTIM, MOD.SpawnProtected, 1.6)
			t.expect(model:ApplyDamage(hit(VICTIM, SHOOTER, 30)).Blocked).toBe(true)
			t.expect(inCombat(VICTIM)).toBe(false)
			t.expect(inCombat(SHOOTER)).toBe(false)
			t.expect(model:ApplyDamage(hit(MATE, SHOOTER, 30)).Blocked).toBe(true)
			t.expect(inCombat(MATE)).toBe(false)
			t.expect(inCombat(SHOOTER)).toBe(false)
		end)

		t.it("enemy ink and system damage start nothing", function()
			model:ApplyDamage(hit(VICTIM, nil, 10, "EnemyInk"))
			model:ApplyDamage(hit(VICTIM, SHOOTER, 10, "System"))
			t.expect(model:GetHealth(VICTIM) < MAX).toBe(true)
			t.expect(inCombat(VICTIM)).toBe(false)
			t.expect(inCombat(SHOOTER)).toBe(false)
		end)

		t.it("a splat ends the victim's window at once; the killer stays in combat", function()
			model:ApplyDamage(hit(VICTIM, SHOOTER, 30))
			t.expect(inCombat(VICTIM)).toBe(true)
			t.expect(model:ApplyDamage(hit(VICTIM, SHOOTER, MAX)).Killed).toBe(true)
			t.expect(inCombat(VICTIM)).toBe(false)
			t.expect(model:IsInCombat(VICTIM)).toBe(false)
			t.expect(inCombat(SHOOTER)).toBe(true)
		end)

		t.it("a world death (Kill) ends the window too", function()
			model:ApplyDamage(hit(VICTIM, SHOOTER, 30))
			model:Kill(VICTIM, "Environment", nil)
			t.expect(inCombat(VICTIM)).toBe(false)
		end)

		t.it("a splatted attacker's shots in flight never put it back in combat", function()
			model:ApplyDamage(hit(SHOOTER, VICTIM, MAX))
			t.expect(inCombat(SHOOTER)).toBe(false)
			model:ApplyDamage(hit(BYSTANDER, SHOOTER, 20)) -- the dead shooter's round lands
			t.expect(inCombat(SHOOTER)).toBe(false)
			t.expect(inCombat(BYSTANDER)).toBe(true)
		end)

		t.it("a respawn (a new life) starts out of combat", function()
			model:ApplyDamage(hit(VICTIM, SHOOTER, MAX))
			model:ApplyDamage(hit(BYSTANDER, SHOOTER, 10))
			world.ForceState(VICTIM, STATE.KidGround)
			step(0.05)
			t.expect(model:IsAlive(VICTIM)).toBe(true)
			t.expect(inCombat(VICTIM)).toBe(false)
		end)

		t.it("leaving the fight without a splat (benched / despawned) ends the window", function()
			model:ApplyDamage(hit(VICTIM, SHOOTER, 30))
			world.SetState(VICTIM, STATE.Dead, "LeftMatch")
			t.expect(inCombat(VICTIM)).toBe(false)
		end)

		t.it("ResetHealth ends the window", function()
			model:ApplyDamage(hit(VICTIM, SHOOTER, 30))
			model:ResetHealth(VICTIM)
			model:ResetHealth(SHOOTER)
			t.expect(inCombat(VICTIM)).toBe(false)
			t.expect(inCombat(SHOOTER)).toBe(false)
		end)

		t.it("SetCombatTracking(false) (match end) clears everyone and ignores hits until resumed", function()
			model:ApplyDamage(hit(VICTIM, SHOOTER, 30))
			model:SetCombatTracking(false)
			t.expect(inCombat(VICTIM)).toBe(false)
			t.expect(inCombat(SHOOTER)).toBe(false)
			model:ApplyDamage(hit(VICTIM, SHOOTER, 10)) -- a round still in flight at time's up
			t.expect(inCombat(VICTIM)).toBe(false)
			model:SetCombatTracking(true)
			t.expect(inCombat(VICTIM)).toBe(false)
			model:ApplyDamage(hit(VICTIM, SHOOTER, 10))
			t.expect(inCombat(VICTIM)).toBe(true)
		end)

		t.it("the attribute is written only when it changes", function()
			local writes = 0
			local connection = record(VICTIM):GetAttributeChangedSignal(ATTRIBUTE):Connect(function()
				writes += 1
			end)
			for _ = 1, 5 do
				model:ApplyDamage(hit(VICTIM, SHOOTER, 5))
				step(0.5)
			end
			for _ = 1, 10 do
				step(1)
			end
			task.wait() -- attribute signals may be deferred
			connection:Disconnect()
			t.expect(writes).toBe(2) -- false -> true, then true -> false
			t.expect(inCombat(VICTIM)).toBe(false)
		end)
	end)
end
