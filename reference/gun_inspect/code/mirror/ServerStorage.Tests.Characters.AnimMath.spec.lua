--!strict
-- Tests for Shared/Characters/AnimMath (Chat 18): landing amplitude, easing, wobble, leg IK.
-- (Springs and damping are Shared/Utilities Spring/MathUtil, covered by Tests/Foundation.)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AnimMath = require(ReplicatedStorage.Shared.Characters.AnimMath)
local Spring = require(ReplicatedStorage.Shared.Utilities.Spring)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

return function(t: TestKit.Context)
	t.describe("landingAmplitude", function()
		t.it("matches INKWAVE clamp((speed - 2.5 m/s) / 13, 0.12, 1) converted to studs", function()
			t.expect(AnimMath.landingAmplitude(0)).toBeCloseTo(0.12)
			t.expect(AnimMath.landingAmplitude(10)).toBeCloseTo(0.12)
			t.expect(AnimMath.landingAmplitude(36)).toBeCloseTo(0.5)
			t.expect(AnimMath.landingAmplitude(62)).toBeCloseTo(1)
			t.expect(AnimMath.landingAmplitude(200)).toBeCloseTo(1)
			-- 11.5 m/s (the hard-landing threshold) = 46 studs/s
			t.expect(AnimMath.landingAmplitude(46)).toBeCloseTo((11.5 - 2.5) / 13, 1e-9)
		end)
	end)

	t.describe("easing and helpers", function()
		t.it("eases hit their end points", function()
			t.expect(AnimMath.easeOut(0)).toBeCloseTo(0)
			t.expect(AnimMath.easeOut(1)).toBeCloseTo(1)
			t.expect(AnimMath.easeOut(2)).toBeCloseTo(1)
			t.expect(AnimMath.easeInOut(0.5)).toBeCloseTo(0.5)
			t.expect(AnimMath.easeInOut(0)).toBeCloseTo(0)
			t.expect(AnimMath.easeInOut(1)).toBeCloseTo(1)
			t.expect(AnimMath.easeOutBack(0, 1.6)).toBeCloseTo(0)
			t.expect(AnimMath.easeOutBack(1, 1.6)).toBeCloseTo(1)
			t.expect(AnimMath.easeOutBack(0.7, 1.6)).toBeGreaterThan(1) -- overshoots before settling
		end)

		t.it("clamp01 and frac", function()
			t.expect(AnimMath.clamp01(-2)).toBe(0)
			t.expect(AnimMath.clamp01(0.25)).toBe(0.25)
			t.expect(AnimMath.clamp01(3)).toBe(1)
			t.expect(AnimMath.frac(2.75)).toBeCloseTo(0.75, 1e-12)
			t.expect(AnimMath.frac(-0.25)).toBeCloseTo(0.75, 1e-12)
		end)

		t.it("wobble starts at 1, crosses zero and ends at 0", function()
			t.expect(AnimMath.wobble(0, 0.25, 1.5)).toBe(1)
			t.expect(AnimMath.wobble(0.25, 0.25, 1.5)).toBe(0)
			local minimum = 1
			for step = 1, 99 do
				minimum = math.min(minimum, AnimMath.wobble(step * 0.0025, 0.25, 1.5))
			end
			t.expect(minimum).toBeLessThan(-0.3)
		end)
	end)

	t.describe("secondary-motion springs (Shared/Utilities Spring with the puppet's parameters)", function()
		t.it("hair/squash springs overshoot, then settle at 30, 60 and 144 fps", function()
			local ends: { number } = {}
			for _, dt in { 1 / 30, 1 / 60, 1 / 144 } do
				local x, v = 1, 0
				local minimum = 1
				for _ = 1, math.floor((1 / 3) / dt + 0.5) do
					x, v = Spring.stepDamped(x, v, 0, 15, 0.32, dt)
					minimum = math.min(minimum, x)
				end
				t.expect(minimum).toBeLessThan(-0.1)
				table.insert(ends, x)
				for _ = 1, math.floor(2 / dt) do
					x, v = Spring.stepDamped(x, v, 0, 15, 0.32, dt)
				end
				t.expect(math.abs(x)).toBeLessThan(1e-3)
			end
			t.expect(ends[1]).toBeCloseTo(ends[3], 0.05)
			t.expect(ends[2]).toBeCloseTo(ends[3], 0.02)
		end)
	end)

	t.describe("leg IK", function()
		t.it("solveTwoBone reaches reachable targets", function()
			local rng = Random.new(18)
			for _ = 1, 50 do
				-- reachable: distance within (|l1 - l2|, l1 + l2) = (0.02, 1.5)
				local angle = rng:NextNumber(-1.2, 1.2)
				local distance = rng:NextNumber(0.1, 1.45)
				local forward = distance * math.sin(angle)
				local down = distance * math.cos(angle)
				local hip, knee = AnimMath.solveTwoBone(0.76, 0.74, forward, down)
				local x, y = AnimMath.twoBoneEnd(0.76, 0.74, hip, knee)
				t.expect(x).toBeCloseTo(forward, 1e-6)
				t.expect(y).toBeCloseTo(down, 1e-6)
				t.expect(knee).toBeLessThanOrEqual(0) -- knee bends backward
			end
		end)

		t.it("clamps unreachable targets along the same direction", function()
			local hip, knee = AnimMath.solveTwoBone(0.76, 0.74, 0, 5)
			t.expect(hip).toBeCloseTo(0, 0.01) -- fully extended, pointing at the target
			t.expect(knee).toBeCloseTo(0, 0.01)
		end)

		t.it("crouchLeg keeps the ankle under the hip and the foot level", function()
			for _, drop in { 0, 0.2, 0.45, 0.62 } do
				local hip, knee, ankle = AnimMath.crouchLeg(0.76, 0.74, drop)
				local x, y = AnimMath.twoBoneEnd(0.76, 0.74, hip, knee)
				t.expect(x).toBeCloseTo(0, 1e-6)
				t.expect(y).toBeCloseTo(1.5 - drop, 1e-6)
				t.expect(hip + knee + ankle).toBeCloseTo(0, 1e-9)
			end
		end)
	end)
end
