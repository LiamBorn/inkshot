--!strict
-- Wave H combat balance and server rules (Chat 32, WAVE_H.md §4.4): 200 HP everywhere, regen and enemy
-- ink scaled, the seven weapons' body / head / limb tables and times to splat, the shotgun falloff, the
-- RPG's direct + blast, the grenade falloff, specials scaled to 200 HP, server-enforced semi-auto
-- (one shot per click), the sniper's zoned beam and ProjectileService's zoned round damage.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local SpecialConfig = require(ReplicatedStorage.Shared.Config.SpecialConfig)
local SubWeaponConfig = require(ReplicatedStorage.Shared.Config.SubWeaponConfig)
local WeaponConfig = require(ReplicatedStorage.Shared.Config.WeaponConfig)
local ChargerRules = require(ReplicatedStorage.Shared.Weapons.Archetypes.Common.ChargerRules)
local ShooterRules = require(ReplicatedStorage.Shared.Weapons.Archetypes.Common.ShooterRules)
local HitZones = require(ReplicatedStorage.Shared.Weapons.HitZones)
local BlastMath = require(ReplicatedStorage.Shared.Weapons.Subs.BlastMath)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local FakeServer = require(script.Parent.Parent.Weapons.Archetypes.Support.FakeServer)

local HP = PlayerConfig.Health.Max
local SEMI = WeaponConfig.Framework.SemiAuto
local FIRE_BUFFER = PlayerConfig.Movement.FireBuffer

local function services(): Instance
	return ServerScriptService:WaitForChild("Server"):WaitForChild("Services")
end

local function behaviour(name: string): any
	return (require :: any)(services():WaitForChild("WeaponService"):WaitForChild("Archetypes"):WaitForChild(name))
end

-- Hits needed to splat 200 HP with `damage` per hit.
local function hitsToSplat(damage: number): number
	return math.ceil(HP / damage)
end

-- Seconds from the first to the last shot of `hits` shots of a full-auto / burst shooter.
local function timeToSplat(definition: any, hits: number): number
	local time, count, last = 0, 0, nil
	for _ = 2, hits do
		count = ShooterRules.BurstCount(definition, count, last, time)
		last = time
		time += ShooterRules.SpacingAfter(definition, count)
	end
	return time
end

local function request(weaponId: string, seq: number, time: number): any
	return {
		Seq = seq,
		WeaponId = weaponId,
		Origin = Vector3.new(0, 4, 0),
		Direction = Vector3.new(0, 0, -1),
		ClientTime = time,
	}
end

local function action(weaponId: string, seq: number, kind: string, time: number): any
	return { Seq = seq, WeaponId = weaponId, Action = kind, ClientTime = time }
end

return function(t: TestKit.Context)
	t.describe("200 HP", function()
		t.it("gives everyone 200 HP with regen and enemy ink scaled to it", function()
			t.expect(HP).toBe(200)
			t.expect(PlayerConfig.Health.RegenRate).toBe(44)
			t.expect(PlayerConfig.Health.RegenDelay).toBe(1.3)
			t.expect(PlayerConfig.Health.RegenRateSubmerged).toBeGreaterThan(PlayerConfig.Health.RegenRate)
			t.expect(PlayerConfig.EnemyInk.DamagePerSecond).toBe(40)
			t.expect(PlayerConfig.EnemyInk.DamageCapPerExposure).toBe(80)
			t.expect(PlayerConfig.Respawn.SpawnProtection).toBe(1.6) -- unchanged
		end)

		t.it("keeps the specials lethal at 200 HP", function()
			local slam = (SpecialConfig.Specials :: any).TidalSlam.Blast
			t.expect(slam.DamageMax).toBeGreaterThanOrEqual(HP)
			local tempest = (SpecialConfig.Specials :: any).InkTempest.Damage
			t.expect(HP / tempest.PerSecond).toBeLessThan(3.5)
		end)
	end)

	t.describe("weapon tables (body / head / limb)", function()
		t.it("matches the wave H starting stats", function()
			local expected: { [string]: { number } } = {
				InkAK = { 34, 60, 27 },
				-- (2026-11-03, weapon balance: BalanceConfig) Burst 40 -> 36, Shotgun pellets 16 -> 21 (head x1.2), Pistol 32 -> 35
				InkBurstRifle = { 36, 63, 29 },
				InkShotgun = { 21, 25, 17 }, -- per pellet within 13 studs
				InkPistol = { 35, 61, 28 },
			}
			for id, row in expected do
				local definition = WeaponData.Require(id)
				t.expect(definition.Damage).toBe(row[1])
				t.expect(HitZones.Apply(definition.Damage, "Head", definition)).toBe(row[2])
				t.expect(HitZones.Apply(definition.Damage, "Limb", definition)).toBe(row[3])
			end
			local sniper = WeaponData.Require("InkSniper")
			t.expect(ChargerRules.Damage(sniper, 1)).toBe(120)
			t.expect(HitZones.Apply(ChargerRules.Damage(sniper, 1), "Head", sniper)).toBe(210)
			t.expect(HitZones.Apply(ChargerRules.Damage(sniper, 1), "Limb", sniper)).toBe(96)
		end)

		t.it("lands the magazines of the brief", function()
			local mags: { [string]: number } = { InkAK = 30, InkBurstRifle = 24, InkShotgun = 6, InkSniper = 5, InkPistol = 12, InkRPG = 1 }
			for id, size in mags do
				local magazine = assert(WeaponData.Require(id).Magazine)
				t.expect(magazine.Size).toBe(size)
			end
			t.expect(WeaponData.Require("InkAK").FireInterval).toBe(0.1) -- 10 rounds/s
			t.expect(assert(WeaponData.Require("InkBurstRifle").Burst).Shots).toBe(3)
			t.expect(assert(WeaponData.Require("InkShotgun").Pellets).Count).toBe(8)
			t.expect(WeaponData.Require("InkPistol").SemiAuto).toBe(true)
		end)

		t.it("splats with the rifles in 0.45-0.7 s of body hits at close range", function()
			local ak = WeaponData.Require("InkAK")
			local burst = WeaponData.Require("InkBurstRifle")
			t.expect(hitsToSplat(ak.Damage)).toBe(6)
			t.expect(timeToSplat(ak, 6)).toBeCloseTo(0.5, 1e-6)
			-- (2026-11-03, weapon balance) 36 a round: six rounds (two bursts) in 0.58 s; the AK stays quicker up close
			t.expect(hitsToSplat(burst.Damage)).toBe(6)
			local burstTime = timeToSplat(burst, 6)
			t.expect(burstTime).toBeCloseTo(0.58, 1e-6)
			for _, seconds in { timeToSplat(ak, 6), burstTime } do
				t.expect(seconds).toBeGreaterThanOrEqual(0.45)
				t.expect(seconds).toBeLessThanOrEqual(0.7)
			end
			-- heads are quicker: four AK heads, four burst heads (2026-11-03: no one-burst splat, 3 x 63 = 189)
			t.expect(hitsToSplat(HitZones.Apply(ak.Damage, "Head", ak))).toBe(4)
			t.expect(hitsToSplat(HitZones.Apply(burst.Damage, "Head", burst))).toBe(4)
		end)

		t.it("one-shots heads with a full sniper charge but never with a partial one or the body", function()
			local sniper = WeaponData.Require("InkSniper")
			t.expect(HitZones.Apply(ChargerRules.Damage(sniper, 1), "Head", sniper)).toBeGreaterThanOrEqual(HP)
			t.expect(ChargerRules.Damage(sniper, 1)).toBeLessThan(HP)
			for _, charge in { 0.12, 0.5, 0.9, 0.998 } do
				t.expect(HitZones.Apply(ChargerRules.Damage(sniper, charge), "Head", sniper)).toBeLessThan(HP)
			end
			-- the bolt: cooldown + a full charge
			local params = ChargerRules.Params(sniper)
			t.expect(sniper.FireInterval + params.ChargeTime).toBeCloseTo(1.0, 1e-6) -- (2026-11-03) 0.35 + 0.65 (charge was 0.55)
		end)

		t.it("makes the shotgun a close-range two-pump splat that falls off with distance", function()
			local shotgun = WeaponData.Require("InkShotgun")
			local pellets = assert(shotgun.Pellets).Count
			local close = pellets * shotgun.Damage
			t.expect(close).toBe(168) -- (2026-11-03, weapon balance) 21 a pellet (was 16 = 128)
			t.expect(hitsToSplat(close)).toBe(2)
			t.expect(shotgun.FireInterval).toBeLessThanOrEqual(0.7)
			local far = pellets * shotgun.Damage * HitZones.Falloff(shotgun, 36) -- Chat 42: the falloff ends at 36 (was 28)
			t.expect(far).toBeCloseTo(67.2, 1e-6)
			t.expect(pellets * shotgun.Damage * HitZones.Falloff(shotgun, 13)).toBe(168) -- full damage to 13 studs
			-- (2026-11-03) a body pump never splats; only all eight pellets on the head do (8 x 25 = 200), 7 heads + 1 body do not
			local head = HitZones.Apply(shotgun.Damage, "Head", shotgun)
			t.expect(pellets * head).toBeGreaterThanOrEqual(HP)
			t.expect((pellets - 1) * head + shotgun.Damage).toBeLessThan(HP)
		end)

		t.it("splats with any direct RPG hit (unzoned direct + blast), not with the blast alone", function()
			local rpg = WeaponData.Require("InkRPG")
			local blaster = assert(rpg.Blaster) :: any
			t.expect(rpg.Damage).toBe(140) -- (2026-11-03, weapon balance; was 150)
			t.expect(blaster.DirectSplash).toBe(true)
			t.expect(blaster.SplashRadius).toBe(10)
			t.expect(blaster.SplashDamageNear).toBe(80) -- (2026-11-03; was 90)
			-- a direct hit leaves the blast centre within ~3 studs of the victim point (feet + 2.8)
			local nearBlast = blaster.SplashDamageNear + (blaster.SplashDamageFar - blaster.SplashDamageNear) * (3 / blaster.SplashRadius)
			t.expect(rpg.Damage + nearBlast).toBeGreaterThanOrEqual(HP)
			t.expect(blaster.SplashDamageNear).toBeLessThan(HP)
			-- the rocket's direct hit is not zoned (its round spec says so)
			local blasterBehaviour = behaviour("Blaster")
			local fake = FakeServer.new()
			local runtime = FakeServer.Runtime(fake, blasterBehaviour, "InkRPG")
			blasterBehaviour.Resolve(fake.Context, FakeServer.Shot(fake, runtime, request("InkRPG", 1, 50)))
			t.expect(#fake.Spawned).toBe(1)
			t.expect(fake.Spawned[1].Zoned).toBe(false)
			t.expect(fake.Spawned[1].Damage).toBe(rpg.Damage)
		end)

		t.it("throws a grenade from half the tank (2026-10-10, was 55 %): 140 in the centre falling to 40 at 12 studs", function()
			local grenade = (SubWeaponConfig.Subs :: any).InkGrenade
			t.expect(grenade.InkCost).toBe(50)
			t.expect(BlastMath.Damage(0, grenade.Blast)).toBe(140)
			t.expect(BlastMath.Damage(12, grenade.Blast)).toBeCloseTo(40, 1e-6)
			t.expect(BlastMath.Damage(12.01, grenade.Blast)).toBeNil()
			t.expect(BlastMath.Damage(7, grenade.Blast)).toBeLessThan(140)
		end)
	end)

	t.describe("server-side semi-auto (Ink Pistol, one shot per click)", function()
		t.it("accepts one shot per press and refuses held-trigger autofire", function()
			local shooter = behaviour("Shooter")
			local fake = FakeServer.new()
			local runtime = FakeServer.Runtime(fake, shooter, "InkPistol")
			-- no press at all: an autofire script
			local ok, reason, category = shooter.Validate(fake.Context, runtime, request("InkPistol", 1, 10), 10)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("SemiAuto")
			t.expect(category).toBe("Weapon.SemiAuto")
			-- a click arms exactly one shot
			t.expect(shooter.OnAction(fake.Context, runtime, action("InkPistol", 1, "BeginPrimary", 10))).toBe(true)
			t.expect((shooter.Validate(fake.Context, runtime, request("InkPistol", 2, 10.02), 10.02))).toBe(true)
			shooter.Resolve(fake.Context, FakeServer.Shot(fake, runtime, request("InkPistol", 2, 10.02)))
			t.expect(#fake.Spawned).toBe(1)
			t.expect((shooter.Validate(fake.Context, runtime, request("InkPistol", 3, 10.2), 10.2))).toBe(false)
			-- holding the trigger and pressing "again" without a release is not a new click
			shooter.OnAction(fake.Context, runtime, action("InkPistol", 2, "BeginPrimary", 10.3))
			t.expect((shooter.Validate(fake.Context, runtime, request("InkPistol", 4, 10.31), 10.31))).toBe(false)
			-- release, press: the next shot
			shooter.OnAction(fake.Context, runtime, action("InkPistol", 3, "EndPrimary", 10.35))
			shooter.OnAction(fake.Context, runtime, action("InkPistol", 4, "BeginPrimary", 10.4))
			t.expect((shooter.Validate(fake.Context, runtime, request("InkPistol", 5, 10.41), 10.41))).toBe(true)
		end)

		t.it("lets a press inside the fire buffer fire when the cooldown ends, not a stale one", function()
			local shooter = behaviour("Shooter")
			local fake = FakeServer.new()
			local runtime = FakeServer.Runtime(fake, shooter, "InkPistol")
			shooter.OnAction(fake.Context, runtime, action("InkPistol", 1, "BeginPrimary", 20))
			shooter.OnAction(fake.Context, runtime, action("InkPistol", 2, "EndPrimary", 20.03))
			-- the press waited FireBuffer for the cooldown (a quick click while cooling down)
			t.expect((shooter.Validate(fake.Context, runtime, request("InkPistol", 3, 20 + FIRE_BUFFER), 20.2))).toBe(true)
			-- a press older than FireBuffer + PressSlack no longer arms a shot
			t.expect((shooter.Validate(fake.Context, runtime, request("InkPistol", 3, 20 + FIRE_BUFFER + SEMI.PressSlack + 0.01), 21))).toBe(false)
		end)

		t.it("leaves full-auto shooters alone", function()
			local shooter = behaviour("Shooter")
			local fake = FakeServer.new()
			local runtime = FakeServer.Runtime(fake, shooter, "InkAK")
			t.expect((shooter.Validate(fake.Context, runtime, request("InkAK", 1, 5), 5))).toBe(true)
			t.expect(shooter.OnAction(fake.Context, runtime, action("InkAK", 1, "BeginPrimary", 5))).toBe(true)
		end)
	end)

	t.describe("zoned damage", function()
		t.it("scales the sniper beam by the zone the hitscan reports", function()
			local charger = behaviour("Charger")
			local fake = FakeServer.new()
			local runtime = FakeServer.Runtime(fake, charger, "InkSniper")
			local cases: { { zone: string, amount: number } } = {
				{ zone = "Head", amount = 210 },
				{ zone = "Body", amount = 120 },
				{ zone = "Limb", amount = 96 },
			}
			for _, case in cases do
				fake.HitscanResult = { Position = Vector3.new(0, 4, -40), Distance = 40, CombatantId = 9, Zone = case.zone }
				local shot = request("InkSniper", 1, 30)
				shot.Charge = 1
				charger.Resolve(fake.Context, FakeServer.Shot(fake, runtime, shot))
				local hit = fake.Damage[#fake.Damage]
				t.expect(hit.Amount).toBe(case.amount)
				t.expect(HitZones.FromTags(hit.Tags)).toBe(case.zone)
				t.expect(table.find(hit.Tags, "FullCharge")).never.toBeNil()
			end
		end)

		t.it("marks the shooter's rounds as zoned with the weapon's overrides and falloff", function()
			local shooter = behaviour("Shooter")
			local fake = FakeServer.new()
			local runtime = FakeServer.Runtime(fake, shooter, "InkShotgun")
			shooter.Resolve(fake.Context, FakeServer.Shot(fake, runtime, request("InkShotgun", 1, 40)))
			t.expect(#fake.Spawned).toBe(8)
			local spec = fake.Spawned[1]
			t.expect(spec.Zoned).toBe(true)
			t.expect(spec.ZoneMultipliers).toEqual({ Head = 1.2 }) -- (2026-11-03, weapon balance; was 1.5)
			t.expect(spec.Falloff).never.toBeNil()
		end)

		t.it("resolves a round's damage from its flight and the zone (ProjectileService)", function()
			local ProjectileService = (require :: any)(services():WaitForChild("ProjectileService"))
			local shotgun = WeaponData.Require("InkShotgun")
			local spec = { Damage = 16, DamageTags = { "Direct" }, Zoned = true, ZoneMultipliers = shotgun.Zones, Falloff = shotgun.Falloff }
			local amount, tags = ProjectileService.ResolveRoundDamage(spec, 5, "Head")
			t.expect(amount).toBe(19) -- 16 x 1.2 (the shotgun's head since 2026-11-03; was x1.5 = 24)
			t.expect(tags).toEqual({ "Direct", "Head" })
			t.expect((ProjectileService.ResolveRoundDamage(spec, 24.5, "Body"))).toBe(11) -- 16 x 0.7 = 11.2 (half way 13 -> 36)
			t.expect((ProjectileService.ResolveRoundDamage(spec, 40, "Limb"))).toBe(5) -- 16 x 0.4 x 0.8 = 5.12
			-- an unzoned projectile (roller drops, globs) keeps its flat damage and tags
			local flat = { Damage = 70, DamageTags = { "Direct" } }
			local flatAmount, flatTags = ProjectileService.ResolveRoundDamage(flat, 12, "Head")
			t.expect(flatAmount).toBe(70)
			t.expect(flatTags).toEqual({ "Direct" })
		end)
	end)
end
