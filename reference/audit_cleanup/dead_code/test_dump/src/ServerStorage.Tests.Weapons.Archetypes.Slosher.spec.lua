--!strict
-- Tidebucket Slosher (Chat 12): aim encoding, the heave / lob solve (the head glob lands on the aim
-- point), the 8-glob volley, the client heave cadence, and the server volley (parity, staggered
-- launch, one hit per victim per throw, head splash).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Ballistics = require(ReplicatedStorage.Shared.Weapons.Ballistics)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)
local Slosher = require(ReplicatedStorage.Shared.Weapons.Archetypes.Slosher)
local SlosherRules = require(ReplicatedStorage.Shared.Weapons.Archetypes.Common.SlosherRules)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local FakeClient = require(script.Parent.Support.FakeClient)
local FakeServer = require(script.Parent.Support.FakeServer)

local DEF = WeaponData.Require("TidebucketSlosher")
local PARAMS = SlosherRules.Params(DEF)
local FRAME = FakeClient.FRAME

local function serverBehaviour(): any
	local services = ServerScriptService:WaitForChild("Server"):WaitForChild("Services")
	return (require :: any)(services:WaitForChild("WeaponService"):WaitForChild("Archetypes"):WaitForChild("Slosher"))
end

-- Height (relative to the origin) where a glob crosses `distance` horizontally.
local function heightAt(velocity: Vector3, distance: number): number?
	local state = Ballistics.newState(Vector3.zero, velocity)
	local previous = state.Position
	local params = SlosherRules.GlobParams(DEF)
	while state.Age < params.Lifetime do
		Ballistics.Step(state, params)
		local current = state.Position
		local flat = Vector3.new(current.X, 0, current.Z).Magnitude
		if flat >= distance then
			local before = Vector3.new(previous.X, 0, previous.Z).Magnitude
			local alpha = (distance - before) / math.max(flat - before, 1e-9)
			return previous.Y + (current.Y - previous.Y) * alpha
		end
		previous = current
	end
	return nil
end

return function(t: TestKit.Context)
	t.describe("rules", function()
		t.it("encodes the clamped aim in Direction + Charge and decodes it back", function()
			local origin = Vector3.new(0, 4, 0)
			for _, case in { { 16, 0 }, { 30, 8 }, { 60, 3 }, { 2, -30 }, { 20, 40 } } do
				local aim = origin + Vector3.new(case[1], case[2], 0)
				local direction, charge = SlosherRules.EncodeAim(DEF, origin, aim, Vector3.new(1, 0, 0))
				local forward, distance, dy = SlosherRules.DecodeAim(DEF, direction, charge)
				t.expect(forward).toBeCloseTo(Vector3.new(1, 0, 0), 1e-5)
				t.expect(distance).toBeCloseTo(math.clamp(case[1], PARAMS.AimMinDistance, PARAMS.AimMaxDistance), 1e-3)
				t.expect(dy).toBeCloseTo(math.clamp(case[2], PARAMS.AimMinDy, PARAMS.AimMaxDy), 1e-3)
			end
		end)

		t.it("lands the head glob on the aim point (18.3-degree heave near, a steeper lob far)", function()
			for _, case in { { 16, 0 }, { 38, 0 }, { 24, 10 }, { 30, -12 }, { 8, 2 } } do
				local origin = Vector3.new(0, 4, 0)
				local direction, charge = SlosherRules.EncodeAim(DEF, origin, origin + Vector3.new(0, case[2], -case[1]), Vector3.new(0, 0, -1))
				local head = SlosherRules.Globs(DEF, origin, direction, charge)[1]
				local height = heightAt(head.Velocity, case[1])
				t.expect(height).never.toBeNil()
				t.expect(height :: number).toBeCloseTo(case[2], 0.08)
			end
			local _, nearPitch = SlosherRules.Solve(DEF, 16, 0)
			t.expect(nearPitch).toBeCloseTo(PARAMS.HeavePitch, 1e-9)
			local farSpeed, farPitch = SlosherRules.Solve(DEF, 38, 0)
			t.expect(farSpeed).toBe(PARAMS.MaxSpeed)
			t.expect(farPitch).toBeCloseTo(0.5956, 1e-3)
		end)

		t.it("builds the 8-glob volley: stagger, sizes, damage, paint, trails", function()
			local direction, charge = SlosherRules.EncodeAim(DEF, Vector3.zero, Vector3.new(0, 0, -30), Vector3.new(0, 0, -1))
			local globs = SlosherRules.Globs(DEF, Vector3.zero, direction, charge)
			t.expect(#globs).toBe(8)
			t.expect(globs[1].Head).toBe(true)
			t.expect(globs[1].Damage).toBe(70)
			t.expect(globs[2].Damage).toBe(34)
			t.expect(globs[1].HitRadius).toBe(0.8)
			t.expect(globs[8].HitRadius).toBe(0.56)
			t.expect(globs[8].Delay).toBeCloseTo(7 * 0.012, 1e-9)
			t.expect(globs[1].PaintRadius).toBeCloseTo(4.2 * 1.12, 1e-6)
			t.expect(globs[8].PaintRadius).toBeCloseTo(4.2 * (0.78 - 0.22) * 1.12, 1e-6)
			t.expect(globs[3].Trail).toBe(true)
			t.expect(globs[4].Trail).toBe(false)
			-- later globs leave slower and lower: the wave lands in a line back towards the thrower
			t.expect(globs[8].Velocity.Magnitude).toBeLessThan(globs[1].Velocity.Magnitude)
			local head = heightAt(globs[1].Velocity, 29)
			local tail = heightAt(globs[8].Velocity, 29)
			t.expect(head).never.toBeNil()
			t.expect((tail or -math.huge) < (head :: number)).toBe(true)
		end)
	end)

	t.describe("client", function()
		t.it("heaves 0.13 s after paying 7.5 ink, repeats every 0.62 s while held", function()
			local h = FakeClient.new(Slosher, "TidebucketSlosher")
			h.Aim = { Origin = Vector3.new(1, 4.2, -2), Direction = Vector3.new(0, 0, -1), AimPoint = Vector3.new(1, 4.2, -26) }
			h.Weapon:BeginPrimary()
			FakeClient.Run(h, FRAME)
			t.expect(h.Ink).toBe(100 - DEF.InkCost)
			t.expect(h.Weapon:IsBusy()).toBe(true)
			t.expect(h.Weapon:GetMoveSpeed()).toBeCloseTo(PARAMS.MoveSpeedHeave, 1e-6)
			local shots = FakeClient.Run(h, 1.4)
			t.expect(#shots).toBe(3)
			t.expect(shots[2].ClientTime - shots[1].ClientTime).toBeCloseTo(DEF.FireInterval, 1e-6)
			t.expect(shots[1].Charge).toBeCloseTo((24 - PARAMS.AimMinDistance) / (PARAMS.AimMaxDistance - PARAMS.AimMinDistance), 1e-4)
			h.Weapon:RenderShot(shots[1])
			t.expect(#h.Renderer.Spawned).toBe(8)
			t.expect(h.Renderer.Spawned[8].Data.Delay).toBeCloseTo(0.084, 1e-9)
			t.expect(h.Weapon:GetReticleState().Kind).toBe("Slosher")
		end)

		t.it("retries after 0.2 s with an empty click when the tank is dry", function()
			local h = FakeClient.new(Slosher, "TidebucketSlosher")
			h.Ink = 5
			h.Weapon:BeginPrimary()
			t.expect(#FakeClient.Run(h, 0.5)).toBe(0)
			t.expect(h.EmptyClicks).toBeGreaterThanOrEqual(1)
			h.Ink = 50
			t.expect(#FakeClient.Run(h, 0.5)).toBe(1)
		end)
	end)

	t.describe("server", function()
		t.it("requires the encoded aim and rebuilds the predicted volley, staggered", function()
			local behaviour = serverBehaviour()
			local fake = FakeServer.new()
			local runtime = FakeServer.Runtime(fake, behaviour, "TidebucketSlosher")
			t.expect((behaviour.Validate(fake.Context, runtime, { ClientTime = fake.Now }, fake.Now))).toBe(false)
			local h = FakeClient.new(Slosher, "TidebucketSlosher")
			h.Weapon:BeginPrimary()
			local shot = FakeClient.Run(h, 0.2)[1]
			h.Weapon:RenderShot(shot)
			t.expect((behaviour.Validate(fake.Context, runtime, FakeServer.FromShotSpec(fake, runtime, shot).Request, fake.Now))).toBe(true)
			fake.Now = shot.ClientTime
			local resolved = behaviour.Resolve(fake.Context, FakeServer.FromShotSpec(fake, runtime, shot))
			t.expect(resolved.Charge).toBe(shot.Charge)
			t.expect(#fake.Spawned).toBe(1) -- the head leaves now, the tail follows
			for _ = 1, 8 do
				fake.Now += FRAME
				behaviour.Step(fake.Context, runtime, FRAME)
			end
			t.expect(#fake.Spawned).toBe(8)
			for index, spec in fake.Spawned do
				t.expect(spec.Velocity).toBeCloseTo(h.Renderer.Spawned[index].Velocity, 1e-3)
				t.expect(spec.SpawnTime).toBeCloseTo(shot.ClientTime + (index - 1) * PARAMS.GlobLaunchDelay, 1e-9)
			end
			t.expect(fake.Spawned[1].TrailPaint).never.toBeNil()
			t.expect(fake.Spawned[4].TrailPaint).toBeNil()
			t.expect(fake.Spawned[1].ImpactPaint.Stretch).toBe(PARAMS.PaintStretch)
		end)

		t.it("hits each victim once per throw and splashes others around the head's landing", function()
			local behaviour = serverBehaviour()
			local fake = FakeServer.new()
			local runtime = FakeServer.Runtime(fake, behaviour, "TidebucketSlosher")
			local direction, charge = SlosherRules.EncodeAim(DEF, Vector3.new(1, 4.2, -2), Vector3.new(1, 0, -26), Vector3.new(0, 0, -1))
			local request = { Seq = 1, WeaponId = DEF.Id, Origin = Vector3.new(1, 4.2, -2), Direction = direction, ClientTime = fake.Now - 1, Charge = charge }
			behaviour.Resolve(fake.Context, FakeServer.Shot(fake, runtime, request))
			t.expect(#fake.Spawned).toBe(8) -- all due already (a laggy thrower): spawned at once
			local head, tail = fake.Spawned[1], fake.Spawned[2]
			local landing = Vector3.new(1, 0, -26)
			local projectile = { Sim = { SimTime = fake.Now, ViewDelay = 0 } }
			fake.Targets = {
				{ CombatantId = 7, Feet = landing, Height = 5.8 }, -- struck by the head
				{ CombatantId = 8, Feet = landing + Vector3.new(3, 0, 0), Height = 5.8 }, -- in the splash
				{ CombatantId = 9, Feet = landing + Vector3.new(8, 0, 0), Height = 5.8 }, -- outside
			}
			head.OnHitCombatant(projectile, 7, landing + Vector3.new(0, 2.4, 0))
			tail.OnHitCombatant(projectile, 7, landing + Vector3.new(0, 2.4, 0))
			tail.OnHitCombatant(projectile, 8, landing + Vector3.new(3, 2.4, 0))
			t.expect(#fake.Damage).toBe(2)
			t.expect(fake.Damage[1].VictimId).toBe(7)
			t.expect(fake.Damage[1].Amount).toBe(70)
			t.expect(fake.Damage[2].VictimId).toBe(8)
			t.expect(fake.Damage[2].Amount).toBe(PARAMS.SplashDamage)
			t.expect(fake.Damage[2].Tags[1]).toBe("Splash")
		end)
	end)
end
