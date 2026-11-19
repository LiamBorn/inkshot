--!strict
-- PaintMath: INKWAVE blob outline, smear, stripe SDF, hashing.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PaintMath = require(ReplicatedStorage.Shared.Paint.PaintMath)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

return function(t: TestKit.Context)
	t.describe("wobble", function()
		t.it("WobbleCS equals INKWAVE's blobWobble formula (WobbleAngle) to 1e-12", function()
			local rng = Random.new(4101)
			local worst = 0
			for _ = 1, 4000 do
				local angle = rng:NextNumber(-math.pi, math.pi)
				local seed = rng:NextInteger(0, 65535)
				local params = PaintMath.MakeWobble(seed)
				local fast = PaintMath.WobbleCS(math.cos(angle), math.sin(angle), params)
				local direct = PaintMath.WobbleAngle(angle, seed / 65536)
				worst = math.max(worst, math.abs(fast - direct))
			end
			t.expect(worst).toBeLessThan(1e-12)
		end)

		t.it("stays within its analytic bounds [0.702, 1.588]", function()
			local rng = Random.new(4102)
			local low, high = math.huge, -math.huge
			for _ = 1, 64 do
				local seed = rng:NextInteger(0, 65535)
				for step = 0, 719 do
					local angle = step / 720 * 2 * math.pi
					local value = PaintMath.WobbleAngle(angle, seed / 65536)
					low = math.min(low, value)
					high = math.max(high, value)
				end
			end
			t.expect(low).toBeGreaterThanOrEqual(PaintMath.WOBBLE_MIN - 1e-12)
			t.expect(high).toBeLessThanOrEqual(PaintMath.WOBBLE_MAX + 1e-12)
			t.expect(PaintMath.WOBBLE_MIN).toBeCloseTo(0.702, 1e-9)
			t.expect(PaintMath.WOBBLE_MAX).toBeCloseTo(1.588, 1e-9)
		end)

		t.it("matches hand-evaluated values of the formula", function()
			-- seed 0: phases are 0 except the second finger (offset 2.1)
			local expected = 1 + 0.17 -- all sines vanish at angle 0; finger 1 = cos(0)^28 = 1
				+ 0.12 * math.max(math.cos(-2.1), 0) ^ 36
			t.expect(PaintMath.WobbleAngle(0, 0)).toBeCloseTo(expected, 1e-12)
			t.expect(PaintMath.WobbleCS(1, 0, PaintMath.MakeWobble(0))).toBeCloseTo(expected, 1e-12)
		end)
	end)

	t.describe("Round claim", function()
		t.it("claims the centre and never beyond rr * 1.5", function()
			local params = PaintMath.MakeWobble(1234)
			t.expect(PaintMath.RoundContains(0, 0, 2, 0, 0, 0, params)).toBe(true)
			t.expect(PaintMath.RoundContains(3.01, 0, 2, 0, 0, 0, params)).toBe(false)
			t.expect(PaintMath.RoundContains(0, -3.01, 2, 0, 0, 0, params)).toBe(false)
		end)

		t.it("agrees with the literal formula d / (rr * wobble) <= 0.97", function()
			local rng = Random.new(4103)
			for _ = 1, 3000 do
				local seed = rng:NextInteger(0, 65535)
				local rr = rng:NextNumber(0.2, 12)
				local px, py = rng:NextNumber(-2, 2) * rr, rng:NextNumber(-2, 2) * rr
				local d = math.sqrt(px * px + py * py)
				local literal = d <= rr * 1.5
					and (d == 0 or d / (rr * PaintMath.WobbleAngle(math.atan2(py, px), seed / 65536)) <= 0.97)
				t.expect(PaintMath.RoundContains(px, py, rr, 0, 0, 0, PaintMath.MakeWobble(seed))).toBe(literal)
			end
		end)

		t.it("smears forward by 1 + s and backward by 1 + 0.25 s", function()
			local x, y = PaintMath.Smear(1.7, 0, 1, 0, 0.7)
			t.expect(x).toBeCloseTo(1, 1e-12)
			t.expect(y).toBeCloseTo(0, 1e-12)
			x, y = PaintMath.Smear(-1.175, 0, 1, 0, 0.7)
			t.expect(x).toBeCloseTo(-1, 1e-12)
			-- perpendicular component untouched
			x, y = PaintMath.Smear(0, 2, 1, 0, 0.7)
			t.expect(x).toBeCloseTo(0, 1e-12)
			t.expect(y).toBeCloseTo(2, 1e-12)
		end)
	end)

	t.describe("Stripe claim", function()
		t.it("is a rounded rectangle along the direction", function()
			local rr = 2
			local halfLength, halfWidth, corner = 0.55 * rr, 0.62 * rr, 0.1 * rr
			-- inside the straight part
			t.expect(PaintMath.StripeContains(0, 0, 1, 0, halfLength, halfWidth, corner, rr)).toBe(true)
			t.expect(PaintMath.StripeContains(1.1, 0, 1, 0, halfLength, halfWidth, corner, rr)).toBe(true)
			-- the edge is at half + corner - 0.03 rr along each axis
			t.expect(PaintMath.StripeSdf(halfLength + corner, 0, 1, 0, halfLength, halfWidth, corner)).toBeCloseTo(0, 1e-12)
			t.expect(PaintMath.StripeContains(halfLength + corner - 0.03 * rr + 1e-6, 0, 1, 0, halfLength, halfWidth, corner, rr)).toBe(
				false
			)
			t.expect(PaintMath.StripeContains(0, halfWidth + corner - 0.03 * rr - 1e-6, 1, 0, halfLength, halfWidth, corner, rr)).toBe(
				true
			)
			-- (0, 1.35) is inside across the band (half width + corner = 1.44) but outside along it
			-- (half length + corner = 1.3): rotating the direction by 90 degrees swaps the axes
			t.expect(PaintMath.StripeContains(0, 1.35, 1, 0, halfLength, halfWidth, corner, rr)).toBe(true)
			t.expect(PaintMath.StripeContains(0, 1.35, 0, 1, halfLength, halfWidth, corner, rr)).toBe(false)
		end)
	end)

	t.describe("hashing", function()
		t.it("CellHash is a 32-bit value that separates cells and owners", function()
			local seen = {}
			local collisions = 0
			for k = 0, 2999 do
				for owner = 1, 3 do
					local h = PaintMath.CellHash(k, owner)
					t.expect(h >= 0 and h < 4294967296 and h % 1 == 0).toBe(true)
					if seen[h] then
						collisions += 1
					end
					seen[h] = true
				end
			end
			t.expect(collisions).toBe(0)
		end)

		t.it("HashNumber distinguishes bit patterns and is order-sensitive", function()
			local a = PaintMath.HashNumber(PaintMath.HashNumber(0, 1), 2)
			local b = PaintMath.HashNumber(PaintMath.HashNumber(0, 2), 1)
			t.expect(a).never.toBe(b)
			t.expect(PaintMath.HashNumber(0, 0.1)).never.toBe(PaintMath.HashNumber(0, 0.1 + 2 ^ -55))
			t.expect(PaintMath.HashNumber(7, 3.25)).toBe(PaintMath.HashNumber(7, 3.25))
		end)
	end)
end
