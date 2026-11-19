--!strict
-- Blaster archetype (Chat 12) with the Popper Blaster's numbers (Support/ArchetypeFixtures): cadence, cone, straight shell and burst distance, predicted explosions,
-- the server shell (parity, direct damage) and its burst (ground paint, splash falloff, exclusions,
-- line of sight, mid-air expiry). The Ink RPG (2026-10-03): rocket rounds, fireball, its numbers.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Ballistics = require(ReplicatedStorage.Shared.Weapons.Ballistics)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)
local Blaster = require(ReplicatedStorage.Shared.Weapons.Archetypes.Blaster)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local FakeClient = require(script.Parent.Support.FakeClient)
local FakeServer = require(script.Parent.Support.FakeServer)
local ArchetypeFixtures = require(script.Parent.Support.ArchetypeFixtures)

local DEF: any = ArchetypeFixtures.PopperBlaster
local RPG = WeaponData.Require("InkRPG")
local PROJECTILE = assert(DEF.Projectile)
local BLOCK: any = assert(DEF.Blaster)

local function serverBehaviour(): any
	local services = ServerScriptService:WaitForChild("Server"):WaitForChild("Services")
	return (require :: any)(services:WaitForChild("WeaponService"):WaitForChild("Archetypes"):WaitForChild("Blaster"))
end

-- A fake ActiveProjectile for the burst hooks.
local function projectileAt(spec: any, position: Vector3): any
	return {
		Id = 1,
		Spec = spec,
		PaintOwnerId = FakeServer.PAINT_OWNER,
		Sim = { SimTime = 100.2, ViewDelay = 0, State = { Position = position, Velocity = Vector3.zero, Age = 0.46 } },
	}
end

return function(t: TestKit.Context)
	t.it("fires one shell per 0.78 s for 9 ink, 1.2 / 4 degree cone, no bloom", function()
		local h = FakeClient.new(Blaster, DEF)
		h.Weapon:BeginPrimary()
		local shots = FakeClient.Run(h, 2.0)
		t.expect(#shots).toBe(3)
		t.expect(shots[2].ClientTime - shots[1].ClientTime).toBeCloseTo(DEF.FireInterval, 1e-6)
		t.expect(h.Ink).toBeCloseTo(100 - 3 * DEF.InkCost, 1e-6)
		t.expect(h.Weapon:GetReticleState().Spread).toBeCloseTo(1.2, 1e-6)
		t.expect(h.Weapon:GetReticleState().Kind).toBe("Blaster")
		h.State = CharacterState.Id.KidAir
		t.expect(h.Weapon:GetReticleState().Spread).toBeCloseTo(4, 1e-6)
		-- straight shell: the request direction is the aim itself (no ballistic correction)
		t.expect(shots[1].Direction).toEqual(Vector3.new(0, 0, -1))
		t.expect(h.Weapon:GetShotCone(shots[3].Seq)).toBeCloseTo(1.2, 1e-6)
	end)

	t.it("bursts mid-air after ~43 studs (Range / Speed)", function()
		local state = Ballistics.newState(Vector3.zero, Vector3.new(0, 0, -PROJECTILE.Speed))
		local steps = 0
		while state.Age < PROJECTILE.Lifetime - 1e-9 do
			Ballistics.Step(state, PROJECTILE)
			steps += 1
		end
		t.expect(state.Position.Y).toBe(0)
		t.expect(-state.Position.Z).toBeCloseTo(42.93, 0.05)
		t.expect(steps).toBe(28)
	end)

	t.it("predicts the explosion at the impact and at the mid-air expiry", function()
		local h = FakeClient.new(Blaster, DEF)
		h.Weapon:BeginPrimary()
		local shot = FakeClient.Run(h, FakeClient.FRAME)[1]
		h.Weapon:RenderShot(shot)
		local spawned = h.Renderer.Spawned[1]
		t.expect(spawned.Kind).toBe("Blast")
		t.expect(spawned.Data.Params.Gravity).toBe(0)
		spawned.Data.OnExpire(Vector3.new(0, 4, -43))
		t.expect(#h.Renderer.Bursts).toBe(1)
		t.expect(h.Renderer.Bursts[1].Radius).toBe(BLOCK.ExplosionFxRadius)
		spawned.Data.OnImpact({ Position = Vector3.new(0, 0, -20), Normal = Vector3.yAxis, Predicted = true })
		t.expect(#h.Renderer.Bursts).toBe(2)
		t.expect(#h.Renderer.Impacts).toBe(1)
	end)

	t.it("resolves the predicted direction into a direct-hit shell with trail and impact paint", function()
		local behaviour = serverBehaviour()
		local fake = FakeServer.new()
		local runtime = FakeServer.Runtime(fake, behaviour, DEF)
		local h = FakeClient.new(Blaster, DEF)
		h.Weapon:BeginPrimary()
		for _, shot in FakeClient.Run(h, 1.7) do
			local resolved = behaviour.Resolve(fake.Context, FakeServer.FromShotSpec(fake, runtime, shot))
			t.expect(resolved.Direction).toEqual(h.Weapon:GetFinalDirection(shot))
		end
		local spec = fake.Spawned[1]
		t.expect(spec.Damage).toBe(125)
		t.expect(spec.DamageTags[1]).toBe("Direct")
		t.expect(spec.Radius).toBe(PROJECTILE.Radius)
		t.expect(spec.Params.Lifetime).toBe(PROJECTILE.Lifetime)
		t.expect(spec.ImpactPaint.Radius).toBe(6)
		t.expect(spec.TrailPaint.Every).toBe(8.8)
		t.expect(spec.TrailPaint.First).toBe(14.8)
	end)

	t.it("bursts: ground paint, splash falloff with the direct victim excluded, line of sight", function()
		local behaviour = serverBehaviour()
		local fake = FakeServer.new()
		local runtime = FakeServer.Runtime(fake, behaviour, DEF)
		local request = { Seq = 1, WeaponId = DEF.Id, Origin = Vector3.new(1, 4.2, -2), Direction = Vector3.new(0, 0, -1), ClientTime = fake.Now }
		behaviour.Resolve(fake.Context, FakeServer.Shot(fake, runtime, request))
		local spec = fake.Spawned[1]
		local center = Vector3.new(0, 2.8, -20)
		fake.Targets = {
			{ CombatantId = 7, Feet = Vector3.new(0, 0, -20), Height = 5.8 }, -- direct victim
			{ CombatantId = 8, Feet = Vector3.new(5.2, 0, -20), Height = 5.8 }, -- half the radius
			{ CombatantId = 9, Feet = Vector3.new(11, 0, -20), Height = 5.8 }, -- outside
		}
		spec.OnHitCombatant(projectileAt(spec, center), 7, center)
		t.expect(#fake.Damage).toBe(1)
		t.expect(fake.Damage[1].VictimId).toBe(8)
		t.expect(fake.Damage[1].Amount).toBeCloseTo(50, 1e-6) -- lerp(70, 30, 0.5)
		t.expect(fake.Damage[1].Tags[1]).toBe("Splash")
		t.expect(#fake.Paint).toBe(1)
		t.expect(fake.Paint[1].Splat.Radius).toBe(BLOCK.BurstPaintRadius)
		-- walls stop the splash
		fake.Blocked = true
		spec.OnHitWorld(projectileAt(spec, center), { Position = center, Normal = Vector3.yAxis, Direction = Vector3.new(0, 0, -1) })
		t.expect(#fake.Damage).toBe(1)
		fake.Blocked = false
		-- mid-air expiry bursts (the direct victim is splashed this time), the kill plane does not
		spec.OnExpire(projectileAt(spec, center), "KillPlane")
		t.expect(#fake.Damage).toBe(1)
		spec.OnExpire(projectileAt(spec, center), "Lifetime")
		t.expect(#fake.Damage).toBe(3)
		t.expect(fake.Damage[2].Amount).toBeCloseTo(70, 1e-6)
	end)

	t.it("Ink RPG: a rocket round that ends in a fireball with the RocketBoom cue", function()
		t.expect(RPG.Archetype).toBe("Blaster")
		local h = FakeClient.new(Blaster, "InkRPG")
		h.Weapon:BeginPrimary()
		local shots = FakeClient.Run(h, 2.0)
		t.expect(#shots).toBe(2) -- 0 and 1.4 s
		t.expect(h.Ink).toBeCloseTo(100 - 2 * RPG.InkCost, 1e-6)
		h.Weapon:RenderShot(shots[1])
		local rocket = h.Renderer.Spawned[1]
		t.expect(rocket.Kind).toBe("Rocket")
		rocket.Data.OnExpire(Vector3.new(0, 4, -76))
		t.expect(#h.Renderer.Explosions).toBe(1)
		t.expect(h.Renderer.Explosions[1].Radius).toBe((RPG.Blaster :: any).ExplosionFxRadius)
		t.expect(#h.Renderer.Bursts).toBe(0) -- the fireball replaces the ink burst
		local booms = 0
		for _, cue in h.Cues do
			if cue.Cue == "RocketBoom" then
				booms += 1
			end
		end
		t.expect(booms).toBe(1)
	end)

	t.it("Ink RPG server: a direct hit splats, the blast falls off over 10 studs (wave H)", function()
		local behaviour = serverBehaviour()
		local fake = FakeServer.new()
		local runtime = FakeServer.Runtime(fake, behaviour, "InkRPG")
		local request = { Seq = 1, WeaponId = RPG.Id, Origin = Vector3.new(1, 4.2, -2), Direction = Vector3.new(0, 0, -1), ClientTime = fake.Now }
		behaviour.Resolve(fake.Context, FakeServer.Shot(fake, runtime, request))
		local spec = fake.Spawned[1]
		t.expect(spec.Damage).toBe(RPG.Damage) -- (2026-11-03, weapon balance) 140 direct + up to 80 splash (was 150 + 90)
		local center = Vector3.new(0, 2.8, -20)
		fake.Targets = {
			{ CombatantId = 8, Feet = Vector3.new(5, 0, -20), Height = 5.8 }, -- half the blast radius
		}
		spec.OnExpire(projectileAt(spec, center), "Lifetime")
		t.expect(#fake.Damage).toBe(1)
		t.expect(fake.Damage[1].Amount).toBeCloseTo(((RPG :: any).Blaster.SplashDamageNear + (RPG :: any).Blaster.SplashDamageFar) / 2, 1e-6) -- lerp(Near, Far, 0.5)
	end)
end
