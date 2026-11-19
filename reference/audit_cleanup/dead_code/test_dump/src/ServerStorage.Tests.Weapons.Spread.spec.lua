--!strict
-- Spread specs: bloom model, cone sampling and seeds (Reference/INKWAVE_Weapons.md §A.6, §B.1).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ShotMath = require(ReplicatedStorage.Shared.Weapons.ShotMath)
local Spread = require(ReplicatedStorage.Shared.Weapons.Spread)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local SPRITZER = WeaponData.Require("InkAK")
local SPREAD = assert(SPRITZER.Spread)
local INTERVAL = SPRITZER.FireInterval

return function(t: TestKit.Context)
	t.describe("bloom", function()
		t.it("blooms 2.48, 3.38, 4.29, 5.20, 5.5 degrees over five continuous grounded shots", function()
			local expected = { 2.475, 3.3825, 4.29, 5.1975, 5.5, 5.5 }
			local bloomAfter = 0
			for index, cone in expected do
				local bloom = if index == 1 then 0 else Spread.BloomBeforeShot(bloomAfter, INTERVAL, INTERVAL, SPREAD.BloomRecoveryTime)
				t.expect(Spread.ConeDegrees(SPREAD, true, bloom)).toBeCloseTo(cone, 1e-5)
				bloomAfter = Spread.BloomAfterShot(bloom, SPREAD.BloomPerShot)
			end
			t.expect(bloomAfter).toBe(1)
		end)

		t.it("doubles the cone in the air", function()
			t.expect(Spread.ConeDegrees(SPREAD, false, 0)).toBeCloseTo(2 * Spread.ConeDegrees(SPREAD, true, 0), 1e-5)
			t.expect(Spread.ConeDegrees(SPREAD, false, 1)).toBeCloseTo(11, 1e-5)
		end)

		t.it("recovers from full bloom in 0.28 s once shots stop, never while firing continuously", function()
			t.expect(Spread.BloomBeforeShot(1, INTERVAL, INTERVAL, SPREAD.BloomRecoveryTime)).toBe(1)
			t.expect(Spread.BloomBeforeShot(1, INTERVAL + 0.14, INTERVAL, SPREAD.BloomRecoveryTime)).toBeCloseTo(0.5, 1e-5)
			t.expect(Spread.BloomBeforeShot(1, INTERVAL + 0.28, INTERVAL, SPREAD.BloomRecoveryTime)).toBeCloseTo(0, 1e-5)
			t.expect(Spread.BloomBeforeShot(1, 10, INTERVAL, SPREAD.BloomRecoveryTime)).toBe(0)
		end)
	end)

	t.describe("sampling", function()
		t.it("keeps every sample inside the elliptical cone (vertical x0.55)", function()
			local rng = Random.new(4242)
			local cone = 5.5
			local maxYaw, maxPitch = 0, 0
			for _ = 1, 2000 do
				local yaw, pitch = Spread.Sample(rng, cone)
				t.expect(math.sqrt(yaw * yaw + (pitch / 0.55) ^ 2)).toBeLessThanOrEqual(math.rad(cone) + 1e-9)
				maxYaw = math.max(maxYaw, math.abs(yaw))
				maxPitch = math.max(maxPitch, math.abs(pitch))
			end
			-- the samples really use the cone (not collapsed to the centre)
			t.expect(maxYaw).toBeGreaterThan(math.rad(cone) * 0.9)
			t.expect(maxPitch).toBeLessThanOrEqual(math.rad(cone) * 0.55 + 1e-9)
			t.expect(maxPitch).toBeGreaterThan(math.rad(cone) * 0.55 * 0.9)
		end)

		t.it("deviates a direction deterministically from a seed", function()
			local direction = Vector3.new(0.3, -0.1, -0.95).Unit
			local seed = ShotMath.ShotSeed(12, 345)
			local a = Spread.Deviate(direction, 5.5, Random.new(seed))
			local b = Spread.Deviate(direction, 5.5, Random.new(seed))
			t.expect(a).toEqual(b)
			t.expect(math.deg(math.acos(math.clamp(a:Dot(direction), -1, 1)))).toBeLessThanOrEqual(5.5 + 1e-3)
			t.expect(Spread.Deviate(direction, 0, Random.new(seed))).toBeCloseTo(direction, 1e-5)
		end)

		t.it("round-trips Roblox yaw/pitch", function()
			for _, direction in { Vector3.new(0, 0, -1), Vector3.new(1, 0.5, 0), Vector3.new(-0.2, -0.9, 0.3) } do
				local yaw, pitch = Spread.ToYawPitch(direction)
				t.expect(Spread.FromYawPitch(yaw, pitch)).toBeCloseTo(direction.Unit, 1e-5)
				t.expect(CFrame.fromOrientation(pitch, yaw, 0).LookVector).toBeCloseTo(direction.Unit, 1e-5)
			end
		end)
	end)

	t.describe("seeds", function()
		t.it("derives stable, well-spread seeds from (combatant, seq)", function()
			t.expect(ShotMath.ShotSeed(7, 1)).toBe(ShotMath.ShotSeed(7, 1))
			local seen: { [number]: boolean } = {}
			local collisions = 0
			for combatant = 1, 4 do
				for seq = 1, 500 do
					local seed = ShotMath.ShotSeed(combatant, seq)
					t.expect(seed).toBeGreaterThanOrEqual(0)
					t.expect(seed).toBeLessThan(2147483647)
					t.expect(seed % 1).toBe(0)
					if seen[seed] then
						collisions += 1
					end
					seen[seed] = true
				end
			end
			t.expect(collisions).toBe(0)
			t.expect(ShotMath.MixSeed(ShotMath.ShotSeed(7, 1), 1)).never.toBe(ShotMath.ShotSeed(7, 1))
		end)
	end)
end
