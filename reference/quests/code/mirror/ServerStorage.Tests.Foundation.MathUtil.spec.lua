--!strict
-- Tests for Shared/Utilities/MathUtil (Chat 01).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MathUtil = require(ReplicatedStorage.Shared.Utilities.MathUtil)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local PI = math.pi
local NAN = 0 / 0
local INF = math.huge

local function angleBetween(a: Vector3, b: Vector3): number
	return math.atan2(a:Cross(b).Magnitude, a:Dot(b))
end

return function(t: TestKit.Context)
	t.describe("interpolation", function()
		t.it("lerps numbers and vectors, extrapolating outside [0, 1]", function()
			t.expect(MathUtil.lerp(0, 10, 0.25)).toBe(2.5)
			t.expect(MathUtil.lerp(0, 10, 1.5)).toBe(15)
			t.expect(MathUtil.lerp(Vector3.zero, Vector3.new(2, 4, 6), 0.5)).toBeCloseTo(Vector3.new(1, 2, 3))
			t.expect(MathUtil.lerp(Vector2.zero, Vector2.new(4, 0), 0.25)).toBeCloseTo(Vector2.new(1, 0))
		end)

		t.it("damps with lerp(a, b, 1 - exp(-lambda * dt))", function()
			t.expect(MathUtil.damp(0, 10, 5, 0.1)).toBeCloseTo(10 * (1 - math.exp(-0.5)), 1e-12)
			t.expect(MathUtil.damp(3, 3, 5, 0.1)).toBe(3)
			t.expect(MathUtil.damp(0, 10, 5, 0)).toBe(0)
		end)

		t.it("damps identically at 1/30, 1/60 and 1/144", function()
			local results: { number } = {}
			for _, dt in { 1 / 30, 1 / 60, 1 / 144 } do
				local value = 0
				for _ = 1, math.round(1 / dt) do
					value = MathUtil.damp(value, 10, 6, dt)
				end
				table.insert(results, value)
			end
			local exact = 10 * (1 - math.exp(-6))
			for _, value in results do
				t.expect(value).toBeCloseTo(exact, 1e-9)
			end
		end)

		t.it("damps vectors", function()
			local value = MathUtil.damp(Vector3.zero, Vector3.new(10, 0, 0), 1e3, 1)
			t.expect(value).toBeCloseTo(Vector3.new(10, 0, 0), 1e-5)
		end)

		t.it("smoothsteps between the edges", function()
			t.expect(MathUtil.smoothstep(0, 1, -1)).toBe(0)
			t.expect(MathUtil.smoothstep(0, 1, 0)).toBe(0)
			t.expect(MathUtil.smoothstep(0, 1, 0.25)).toBeCloseTo(0.15625)
			t.expect(MathUtil.smoothstep(0, 1, 0.5)).toBeCloseTo(0.5)
			t.expect(MathUtil.smoothstep(0, 1, 1)).toBe(1)
			t.expect(MathUtil.smoothstep(0, 1, 2)).toBe(1)
			t.expect(MathUtil.smoothstep(10, 20, 15)).toBeCloseTo(0.5)
		end)

		t.it("treats equal smoothstep edges as a step instead of dividing by zero", function()
			t.expect(MathUtil.smoothstep(5, 5, 4.9)).toBe(0)
			t.expect(MathUtil.smoothstep(5, 5, 5)).toBe(1)
			t.expect(MathUtil.smoothstep(5, 5, 6)).toBe(1)
		end)

		t.it("clamps (min wins when the bounds are inverted, like INKWAVE)", function()
			t.expect(MathUtil.clamp(5, 0, 10)).toBe(5)
			t.expect(MathUtil.clamp(-5, 0, 10)).toBe(0)
			t.expect(MathUtil.clamp(15, 0, 10)).toBe(10)
			t.expect(MathUtil.clamp(5, 10, 0)).toBe(10)
		end)

		t.it("approaches numbers without overshooting", function()
			t.expect(MathUtil.approach(0, 10, 3)).toBe(3)
			t.expect(MathUtil.approach(9, 10, 3)).toBe(10)
			t.expect(MathUtil.approach(10, 0, 4)).toBe(6)
			t.expect(MathUtil.approach(1, 0, 4)).toBe(0)
			t.expect(MathUtil.approach(5, 5, 1)).toBe(5)
			t.expect(MathUtil.approach(0, 10, -3)).toBe(0)
		end)

		t.it("approaches vectors along the straight line", function()
			local step = MathUtil.approach(Vector3.zero, Vector3.new(3, 4, 0), 1)
			t.expect(step).toBeCloseTo(Vector3.new(0.6, 0.8, 0), 1e-6)
			t.expect(MathUtil.approach(Vector3.zero, Vector3.new(3, 4, 0), 10)).toBe(Vector3.new(3, 4, 0))
			t.expect(MathUtil.approach(Vector2.new(1, 1), Vector2.new(1, 1), 0)).toBe(Vector2.new(1, 1))
		end)
	end)

	t.describe("angles", function()
		t.it("returns the signed shortest difference", function()
			t.expect(MathUtil.angleDiff(0, PI / 2)).toBeCloseTo(PI / 2)
			t.expect(MathUtil.angleDiff(PI / 2, 0)).toBeCloseTo(-PI / 2)
			t.expect(MathUtil.angleDiff(1, 1)).toBe(0)
		end)

		t.it("wraps across the +/-pi seam the short way", function()
			t.expect(MathUtil.angleDiff(PI - 0.1, -PI + 0.1)).toBeCloseTo(0.2, 1e-12)
			t.expect(MathUtil.angleDiff(-PI + 0.1, PI - 0.1)).toBeCloseTo(-0.2, 1e-12)
			t.expect(MathUtil.angleDiff(0, 2 * PI * 1000 + 0.5)).toBeCloseTo(0.5, 1e-9)
			t.expect(MathUtil.angleDiff(0, -2 * PI * 7 - 0.5)).toBeCloseTo(-0.5, 1e-9)
		end)

		t.it("always lands in [-pi, pi]", function()
			local rng = Random.new(99)
			for _ = 1, 2000 do
				local a = rng:NextNumber(-100, 100)
				local b = rng:NextNumber(-100, 100)
				local difference = MathUtil.angleDiff(a, b)
				t.expect(difference).toBeGreaterThanOrEqual(-PI)
				t.expect(difference).toBeLessThanOrEqual(PI)
				-- a + difference must point the same way as b.
				t.expect(math.cos(a + difference)).toBeCloseTo(math.cos(b), 1e-9)
				t.expect(math.sin(a + difference)).toBeCloseTo(math.sin(b), 1e-9)
			end
		end)

		t.it("propagates NaN instead of looping forever on non-finite input", function()
			local difference = MathUtil.angleDiff(0, INF)
			t.expect(difference ~= difference).toBe(true)
		end)

		t.it("wraps single angles", function()
			t.expect(math.abs(MathUtil.wrapAngle(3 * PI))).toBeCloseTo(PI, 1e-9)
			t.expect(MathUtil.wrapAngle(2 * PI + 0.25)).toBeCloseTo(0.25, 1e-12)
			t.expect(MathUtil.wrapAngle(-0.25)).toBeCloseTo(-0.25, 1e-12)
		end)

		t.it("damps angles through the seam instead of the long way round", function()
			local from, to = PI - 0.1, -PI + 0.1
			local stepped = MathUtil.dampAngle(from, to, 10, 0.01)
			t.expect(stepped).toBeGreaterThan(from)
			local settled = MathUtil.dampAngle(from, to, 1e3, 1)
			t.expect(MathUtil.wrapAngle(settled)).toBeCloseTo(to, 1e-9)
		end)
	end)

	t.describe("finiteness", function()
		t.it("recognises finite numbers", function()
			t.expect(MathUtil.isFinite(0)).toBe(true)
			t.expect(MathUtil.isFinite(-1e300)).toBe(true)
			t.expect(MathUtil.isFinite(NAN)).toBe(false)
			t.expect(MathUtil.isFinite(INF)).toBe(false)
			t.expect(MathUtil.isFinite(-INF)).toBe(false)
			t.expect(MathUtil.isFinite("1")).toBe(false)
			t.expect(MathUtil.isFinite(nil)).toBe(false)
		end)

		t.it("recognises finite Vector3s", function()
			t.expect(MathUtil.isFiniteVector3(Vector3.new(1, 2, 3))).toBe(true)
			t.expect(MathUtil.isFiniteVector3(Vector3.new(NAN, 0, 0))).toBe(false)
			t.expect(MathUtil.isFiniteVector3(Vector3.new(0, INF, 0))).toBe(false)
			t.expect(MathUtil.isFiniteVector3(Vector3.new(0, 0, -INF))).toBe(false)
			t.expect(MathUtil.isFiniteVector3(Vector2.new(1, 1))).toBe(false)
			t.expect(MathUtil.isFiniteVector3({ X = 1, Y = 2, Z = 3 })).toBe(false)
		end)
	end)

	t.describe("vectors", function()
		t.it("normalises safely", function()
			t.expect(MathUtil.safeUnit(Vector3.new(0, 3, 4), Vector3.xAxis)).toBeCloseTo(Vector3.new(0, 0.6, 0.8), 1e-6)
			t.expect(MathUtil.safeUnit(Vector3.zero, Vector3.xAxis)).toBe(Vector3.xAxis)
			t.expect(MathUtil.safeUnit(Vector3.new(1e-8, 0, 0), Vector3.yAxis)).toBe(Vector3.yAxis)
			t.expect(MathUtil.safeUnit(Vector3.new(NAN, 1, 0), Vector3.zAxis)).toBe(Vector3.zAxis)
			t.expect(MathUtil.safeUnit(Vector3.new(INF, 0, 0), Vector3.zAxis)).toBe(Vector3.zAxis)
		end)

		t.it("flattens vectors", function()
			t.expect(MathUtil.flat(Vector3.new(1, 2, 3))).toBe(Vector3.new(1, 0, 3))
		end)

		t.it("rotates towards a target by at most maxRadians, keeping the length", function()
			local rotated = MathUtil.rotateTowards(Vector3.new(2, 0, 0), Vector3.new(0, 0, 5), PI / 4)
			t.expect(rotated.Magnitude).toBeCloseTo(2, 1e-5)
			t.expect(angleBetween(rotated, Vector3.xAxis)).toBeCloseTo(PI / 4, 1e-5)
			t.expect(angleBetween(rotated, Vector3.zAxis)).toBeCloseTo(PI / 4, 1e-5)
		end)

		t.it("reaches the target direction when within range", function()
			local rotated = MathUtil.rotateTowards(Vector3.new(3, 0, 0), Vector3.new(1, 1, 0), PI)
			t.expect(rotated).toBeCloseTo(Vector3.new(1, 1, 0).Unit * 3, 1e-5)
		end)

		t.it("turns opposite vectors horizontally", function()
			local rotated = MathUtil.rotateTowards(Vector3.new(1, 0, 0), Vector3.new(-1, 0, 0), PI / 2)
			t.expect(rotated.Y).toBeCloseTo(0, 1e-6)
			t.expect(angleBetween(rotated, Vector3.xAxis)).toBeCloseTo(PI / 2, 1e-5)
			local vertical = MathUtil.rotateTowards(Vector3.yAxis, -Vector3.yAxis, PI / 2)
			t.expect(angleBetween(vertical, Vector3.yAxis)).toBeCloseTo(PI / 2, 1e-5)
		end)

		t.it("converges in steps and leaves degenerate input unchanged", function()
			local current = Vector3.new(0, 0, -1)
			local target = Vector3.new(0, 0, 1)
			for _ = 1, 8 do
				current = MathUtil.rotateTowards(current, target, PI / 8)
			end
			t.expect(current).toBeCloseTo(target, 1e-5)
			t.expect(MathUtil.rotateTowards(Vector3.zero, target, 1)).toBe(Vector3.zero)
			t.expect(MathUtil.rotateTowards(Vector3.xAxis, Vector3.zero, 1)).toBe(Vector3.xAxis)
			t.expect(MathUtil.rotateTowards(Vector3.xAxis, target, 0)).toBe(Vector3.xAxis)
			t.expect(MathUtil.rotateTowards(Vector3.xAxis, target, -1)).toBe(Vector3.xAxis)
		end)

		t.it("samples unit vectors inside the cone, deterministically per seed", function()
			local direction = Vector3.new(1, 0.2, -0.5).Unit
			local halfAngle = math.rad(10)
			local rng = Random.new(42)
			local inner = 0
			local samples = 2000
			for _ = 1, samples do
				local sample = MathUtil.randomInCone(direction, halfAngle, rng)
				t.expect(sample.Magnitude).toBeCloseTo(1, 1e-5)
				local angle = angleBetween(sample, direction)
				t.expect(angle).toBeLessThanOrEqual(halfAngle + 1e-4)
				if angle < halfAngle / math.sqrt(2) then
					inner += 1
				end
			end
			-- Uniform over the cone's disc: half of the samples fall inside radius / sqrt(2).
			t.expect(inner / samples).toBeCloseTo(0.5, 0.05)
			local a = MathUtil.randomInCone(direction, halfAngle, Random.new(5))
			local b = MathUtil.randomInCone(direction, halfAngle, Random.new(5))
			t.expect(a).toBe(b)
		end)

		t.it("handles vertical directions, zero and oversized cones", function()
			local rng = Random.new(3)
			for _ = 1, 200 do
				local sample = MathUtil.randomInCone(Vector3.new(0, -5, 0), math.rad(30), rng)
				t.expect(angleBetween(sample, -Vector3.yAxis)).toBeLessThanOrEqual(math.rad(30) + 1e-4)
			end
			t.expect(MathUtil.randomInCone(Vector3.new(0, 0, -3), 0, rng)).toBeCloseTo(Vector3.new(0, 0, -1), 1e-6)
			local wide = MathUtil.randomInCone(Vector3.xAxis, 10, rng)
			t.expect(wide.Magnitude).toBeCloseTo(1, 1e-5)
		end)

		t.it("rejects a degenerate direction or a missing Random", function()
			t.expect(function()
				MathUtil.randomInCone(Vector3.zero, 0.1, Random.new(1))
			end).toThrow("direction must be a finite, non-zero Vector3")
			t.expect(function()
				MathUtil.randomInCone(Vector3.new(NAN, 0, 0), 0.1, Random.new(1))
			end).toThrow("direction must be")
			t.expect(function()
				MathUtil.randomInCone(Vector3.xAxis, 0.1, nil :: any)
			end).toThrow("rng must be a Random")
		end)
	end)

	t.describe("units", function()
		t.it("converts INKWAVE metres to studs", function()
			t.expect(MathUtil.metersToStuds(1)).toBe(4)
			t.expect(MathUtil.metersToStuds(1.58)).toBeCloseTo(6.32, 1e-12)
			t.expect(MathUtil.metersToStuds(0)).toBe(0)
		end)
	end)
end
