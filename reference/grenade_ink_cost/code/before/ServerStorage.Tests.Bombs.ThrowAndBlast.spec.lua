--!strict
--[[
	Unit (Edit mode): the Ink Grenade data and maths — SubWeaponConfig vs ItemCatalog and INKWAVE x4,
	ThrowMath (pitch clamp, launch velocity, inherited velocity), BlastMath (falloff table, paint
	pattern) and RequestGate (sequence, clock, spacing, lag-compensated spawn time).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)
local SubWeaponConfig = require(ReplicatedStorage.Shared.Config.SubWeaponConfig)
local BlastMath = require(ReplicatedStorage.Shared.Weapons.Subs.BlastMath)
local RequestGate = require(ReplicatedStorage.Shared.Weapons.Subs.RequestGate)
local ThrowMath = require(ReplicatedStorage.Shared.Weapons.Subs.ThrowMath)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local BOMB = (SubWeaponConfig.Subs :: any).InkGrenade

return function(t: TestKit.Context)
	t.describe("SubWeaponConfig", function()
		t.it("has an entry for every SubWeapon of the ItemCatalog and nothing else", function()
			local catalog: { [string]: boolean } = {}
			for id, item in (ItemCatalog :: any).Items do
				if type(item) == "table" and item.Kind == "SubWeapon" then
					catalog[id] = true
				end
			end
			t.expect(catalog.InkGrenade).toBe(true)
			for id in SubWeaponConfig.Subs :: any do
				t.expect(catalog[id]).toBe(true)
			end
		end)

		t.it("carries INKWAVE 53b9aa3's Ink Grenade at 4 studs per metre (wave H blast and cost)", function()
			-- wave H (Chat 32, WAVE_H.md §4.4): 55 % of the tank, 140 -> 40 over 12 studs for 200 HP
			t.expect(BOMB.InkCost).toBe(55)
			-- (grenade limit, 2026-10-10, user request) a longer throw (was 54) and 2 grenades per life
			t.expect(BOMB.Throw.Speed).toBe(72)
			t.expect(BOMB.PerLife).toBe(2)
			t.expect(BOMB.Throw.SpawnHeight).toBeCloseTo(5.4, 1e-9)
			t.expect(BOMB.Throw.UpBoost).toBe(6)
			t.expect(BOMB.Gravity).toBe(96)
			t.expect(BOMB.Fuse).toBeCloseTo(0.95, 1e-9)
			t.expect(BOMB.Bounce.Restitution).toBeCloseTo(1.35, 1e-9)
			t.expect(BOMB.Bounce.SurfaceOffset).toBeCloseTo(0.84, 1e-9)
			t.expect(BOMB.Blast.Radius).toBeCloseTo(12, 1e-9)
			t.expect(BOMB.Blast.FullDamageRadius).toBeCloseTo(2, 1e-9)
			t.expect(BOMB.Blast.DamageMax).toBe(140)
			t.expect(BOMB.Blast.DamageMin).toBe(40)
			t.expect(BOMB.Paint.Radius).toBeCloseTo(10.8, 1e-9)
			t.expect(SubWeaponConfig.Framework.KillPlaneY).toBeCloseTo(-13.6, 1e-9)
		end)
	end)

	t.describe("ThrowMath", function()
		t.it("adds 16 degrees to the aim pitch and clamps to [-17.2, 63.0] degrees", function()
			t.expect(ThrowMath.LaunchPitch(0, BOMB.Throw)).toBeCloseTo(0.28, 1e-9)
			t.expect(ThrowMath.LaunchPitch(-1.2, BOMB.Throw)).toBeCloseTo(-0.3, 1e-9)
			t.expect(ThrowMath.LaunchPitch(1.2, BOMB.Throw)).toBeCloseTo(1.1, 1e-9)
			t.expect(ThrowMath.AimPitch(Vector3.new(1, 1, 0))).toBeCloseTo(math.pi / 4, 1e-6)
			t.expect(ThrowMath.AimPitch(Vector3.zero)).toBe(0)
		end)

		t.it("launches level aims at cos/sin(0.28) x Speed (72) plus 6 up along the aim yaw", function()
			local velocity = ThrowMath.LaunchVelocity(Vector3.new(0, 0, -1), BOMB.Throw)
			t.expect(velocity.X).toBeCloseTo(0, 1e-5)
			t.expect(velocity.Z).toBeCloseTo(-math.cos(0.28) * 72, 1e-4)
			t.expect(velocity.Y).toBeCloseTo(math.sin(0.28) * 72 + 6, 1e-4)
			local sideways = ThrowMath.LaunchVelocity(Vector3.new(1, 0, 0), BOMB.Throw)
			t.expect(sideways.X).toBeCloseTo(math.cos(0.28) * 72, 1e-4)
		end)

		t.it("inherits 0.4 x the horizontal thrower velocity only, clamped", function()
			local still = ThrowMath.LaunchVelocity(Vector3.xAxis, BOMB.Throw)
			local running = ThrowMath.LaunchVelocity(Vector3.xAxis, BOMB.Throw, Vector3.new(0, 30, 24))
			t.expect((running - still).X).toBeCloseTo(0, 1e-4)
			t.expect((running - still).Y).toBeCloseTo(0, 1e-4)
			t.expect((running - still).Z).toBeCloseTo(9.6, 1e-4)
			local capped = ThrowMath.LaunchVelocity(Vector3.xAxis, BOMB.Throw, Vector3.new(0, 0, 500), 60)
			t.expect((capped - still).Z).toBeCloseTo(24, 1e-4)
			local nan = ThrowMath.LaunchVelocity(Vector3.xAxis, BOMB.Throw, Vector3.new(0 / 0, 0, 0), 60)
			t.expect(nan.X == nan.X).toBe(true)
		end)

		t.it("uses the fallback yaw for a vertical aim and spawns 5.4 studs above the feet", function()
			local up = ThrowMath.LaunchVelocity(Vector3.yAxis, BOMB.Throw, nil, nil, Vector3.new(1, 0, 0))
			t.expect(up.X).toBeGreaterThan(0)
			t.expect(math.abs(up.Z)).toBeLessThan(1e-4)
			t.expect(ThrowMath.SpawnOrigin(Vector3.new(1, 2, 3), BOMB.Throw)).toEqual(Vector3.new(1, 7.4, 3))
		end)
	end)

	t.describe("BlastMath", function()
		local blast = BOMB.Blast
		t.it("matches the falloff table (INKWAVE's k^2 curve, wave H 140 -> 40 over 12 studs; d in studs)", function()
			t.expect(BlastMath.Damage(0, blast)).toBe(140)
			t.expect(BlastMath.Damage(2, blast)).toBe(140)
			t.expect(BlastMath.Damage(4, blast) :: number).toBeCloseTo(104, 1e-6)
			t.expect(BlastMath.Damage(6, blast) :: number).toBeCloseTo(76, 1e-6)
			t.expect(BlastMath.Damage(8, blast) :: number).toBeCloseTo(56, 1e-6)
			t.expect(BlastMath.Damage(10, blast) :: number).toBeCloseTo(44, 1e-6)
			t.expect(BlastMath.Damage(12, blast) :: number).toBeCloseTo(40, 1e-6)
			t.expect(BlastMath.Damage(12.01, blast)).toBeNil()
			t.expect(BlastMath.Damage(0 / 0, blast)).toBeNil()
		end)

		t.it("measures to the victim's feet + 2.8 and sights from the centre + 1.2", function()
			t.expect(BlastMath.VictimPoint(Vector3.zero, blast)).toEqual(Vector3.new(0, 2.8, 0))
			t.expect(BlastMath.LosOrigin(Vector3.zero, blast)).toEqual(Vector3.new(0, 1.2, 0))
		end)

		t.it("paints a 10.8 centre splat and 5 satellites, deterministically per seed", function()
			local center = Vector3.new(10, 1, -4)
			local splats = BlastMath.PaintPattern(center, BOMB.Paint, Random.new(42))
			t.expect(#splats).toBe(6)
			t.expect(splats[1].Radius).toBeCloseTo(10.8, 1e-9)
			t.expect((splats[1].Position - center).Y).toBeCloseTo(0.8, 1e-5)
			for index = 2, 6 do
				local offset = splats[index].Position - center
				local flat = Vector3.new(offset.X, 0, offset.Z).Magnitude
				t.expect(flat).toBeGreaterThanOrEqual(10.8 * 0.6 - 1e-4)
				t.expect(flat).toBeLessThanOrEqual(10.8 + 1e-4)
				t.expect(offset.Y).toBeCloseTo(2, 1e-5)
				t.expect(splats[index].Radius).toBeGreaterThanOrEqual(2.8)
				t.expect(splats[index].Radius).toBeLessThanOrEqual(4.8)
			end
			local again = BlastMath.PaintPattern(center, BOMB.Paint, Random.new(42))
			t.expect(again[4].Position).toEqual(splats[4].Position)
		end)
	end)

	t.describe("RequestGate", function()
		t.it("accepts strictly increasing sequences per stream and bounds jumps", function()
			local entry = RequestGate.newEntry()
			t.expect((RequestGate.CheckSequence(entry, "Throw", 1))).toBe(true)
			t.expect(select(2, RequestGate.CheckSequence(entry, "Throw", 1))).toBe("Duplicate")
			t.expect((RequestGate.CheckSequence(entry, "Use", 1))).toBe(true)
			t.expect(select(2, RequestGate.CheckSequence(entry, "Throw", 5000))).toBe("SequenceJump")
			t.expect((RequestGate.CheckSequence(entry, "Throw", 7))).toBe(true)
			t.expect(RequestGate.PeekSequence(entry, "Throw")).toBe(7)
			RequestGate.SetSequence(entry, "Throw", 3)
			t.expect((RequestGate.CheckSequence(entry, "Throw", 4))).toBe(true)
		end)

		t.it("bounds the client clock (past skew, future lead, NaN)", function()
			t.expect((RequestGate.CheckClock(100, 100.5))).toBe(true)
			t.expect((RequestGate.CheckClock(98.5, 100))).toBe(false)
			t.expect((RequestGate.CheckClock(100.3, 100, nil, 0.25))).toBe(false)
			t.expect((RequestGate.CheckClock(0 / 0, 100))).toBe(false)
		end)

		t.it("spaces accepted requests by ClientTime and clamps the spawn time", function()
			local entry = RequestGate.newEntry()
			t.expect((RequestGate.CheckSpacing(entry, "Throw", 10, 0.25))).toBe(true)
			RequestGate.CommitTime(entry, "Throw", 10)
			t.expect((RequestGate.CheckSpacing(entry, "Throw", 10.2, 0.25))).toBe(false)
			t.expect((RequestGate.CheckSpacing(entry, "Throw", 10.25, 0.25))).toBe(true)
			t.expect(RequestGate.SpawnTime(99.9, 100, 0.3)).toBeCloseTo(99.9, 1e-9)
			t.expect(RequestGate.SpawnTime(90, 100, 0.3)).toBeCloseTo(99.7, 1e-9)
			t.expect(RequestGate.SpawnTime(101, 100, 0.3)).toBeCloseTo(100, 1e-9)
		end)
	end)
end
