--!strict
-- Pure maths of visual splats: outline (shared with the gameplay mask), kinds, growth timings and their inverses,
-- stretch, tone, features, ray and band distance functions.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local PaintConfig = require(ReplicatedStorage.Shared.Config.PaintConfig)
local PaintMath = require(ReplicatedStorage.Shared.Paint.PaintMath)
local PaintVisualConfig = require(ReplicatedStorage.Shared.Config.PaintVisualConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local SplatShape = require(StarterPlayer.StarterPlayerScripts.Client.Rendering.PaintRenderer.SplatShape)

return function(t: TestKit.Context)
	t.describe("outline", function()
		t.it("keeps wobble within its documented bounds for many seeds and angles", function()
			local rng = Random.new(5)
			local lo, hi = math.huge, -math.huge
			for _ = 1, 200 do
				local s = rng:NextNumber()
				for k = 0, 359 do
					local value = SplatShape.wobble(math.rad(k), s)
					lo = math.min(lo, value)
					hi = math.max(hi, value)
				end
			end
			t.expect(lo >= SplatShape.WOBBLE_MIN - 1e-9).toBe(true)
			t.expect(hi <= SplatShape.WOBBLE_MAX + 1e-9).toBe(true)
			-- the outline really is organic, not a circle
			t.expect(hi - lo).toBeGreaterThan(0.3)
		end)

		t.it("is the gameplay mask's own outline and smear (PaintMath), not a copy", function()
			local rng = Random.new(17)
			for _ = 1, 300 do
				local seed = rng:NextInteger(0, 65535)
				local s = SplatShape.seedUnit(seed)
				local wobble = PaintMath.MakeWobble(seed)
				local angle = rng:NextNumber(-math.pi, math.pi)
				t.expect(SplatShape.wobble(angle, s)).toBe(PaintMath.WobbleAngle(angle, s))
				-- the platform-independent evaluation used for claims agrees to rounding
				t.expect(SplatShape.wobble(angle, s)).toBeCloseTo(PaintMath.WobbleCS(math.cos(angle), math.sin(angle), wobble), 1e-9)
				local px, py = rng:NextNumber(-5, 5), rng:NextNumber(-5, 5)
				local heading = rng:NextNumber(0, 2 * math.pi)
				local dx, dy = math.cos(heading), math.sin(heading)
				local smear = rng:NextNumber(0.01, 2)
				local ax, ay = SplatShape.stretchOffset(px, py, dx, dy, smear)
				local bx, by = PaintMath.Smear(px, py, dx, dy, smear)
				t.expect(ax).toBe(bx)
				t.expect(ay).toBe(by)
			end
			t.expect(SplatShape.CLAIM_RATIO).toBe(PaintConfig.BlobEdgeThreshold)
			t.expect(SplatShape.WOBBLE_CLIP).toBe(PaintConfig.WobbleClip)
			t.expect(SplatShape.WOBBLE_MAX).toBe(PaintMath.WOBBLE_MAX)
		end)

		t.it("is deterministic per seed and differs between seeds", function()
			local a1 = SplatShape.buildWobbleTable(SplatShape.seedUnit(1234), 64)
			local a2 = SplatShape.buildWobbleTable(SplatShape.seedUnit(1234), 64)
			local b = SplatShape.buildWobbleTable(SplatShape.seedUnit(40000), 64)
			t.expect(a1).toEqual(a2)
			local differs = false
			for index = 1, 64 do
				if math.abs(a1[index] - b[index]) > 1e-6 then
					differs = true
				end
			end
			t.expect(differs).toBe(true)
		end)

		t.it("interpolates the table closely to the exact outline", function()
			local s = SplatShape.seedUnit(777)
			local size = 128
			local tbl = SplatShape.buildWobbleTable(s, size)
			local worst = 0
			for k = 0, 999 do
				local angle = -math.pi + k * 2 * math.pi / 1000
				worst = math.max(worst, math.abs(SplatShape.sampleWobbleTable(tbl, size, angle) - SplatShape.wobble(angle, s)))
			end
			t.expect(worst).toBeLessThan(0.01)
			-- the wrap-around ends agree
			t.expect(SplatShape.sampleWobbleTable(tbl, size, math.pi)).toBeCloseTo(SplatShape.sampleWobbleTable(tbl, size, -math.pi), 1e-9)
		end)

		t.it("maps u16 seeds into [0, 1) and hashes into [0, 1)", function()
			t.expect(SplatShape.seedUnit(0)).toBe(0)
			t.expect(SplatShape.seedUnit(65535)).toBeLessThan(1)
			local rng = Random.new(2)
			for _ = 1, 500 do
				local h = SplatShape.hash(rng:NextNumber(-100, 100))
				t.expect(h >= 0 and h < 1).toBe(true)
			end
		end)

		t.it("sizes wobble tables with the footprint, in multiples of 4", function()
			local small = SplatShape.wobbleTableSize(3)
			local big = SplatShape.wobbleTableSize(80)
			t.expect(small % 4).toBe(0)
			t.expect(big % 4).toBe(0)
			t.expect(big).toBeGreaterThan(small)
			t.expect(big <= 256).toBe(true)
		end)
	end)

	t.describe("kinds", function()
		t.it("infers INKWAVE kinds from shape, stretch and radius (studs)", function()
			t.expect(SplatShape.inferKind("Stripe", 2.48, 0, true)).toBe("Roll")
			t.expect(SplatShape.inferKind("Round", 3.4, 0.7, true)).toBe("Shot")
			t.expect(SplatShape.inferKind("Round", 2.2, 1.2, true)).toBe("Line")
			t.expect(SplatShape.inferKind("Round", 3.4, 0.7, false)).toBe("Trail") -- no direction: not smeared
			t.expect(SplatShape.inferKind("Round", 10.8, 0, false)).toBe("Bomb")
			t.expect(SplatShape.inferKind("Round", 6.8, 0, false)).toBe("Blast")
			t.expect(SplatShape.inferKind("Round", 1.76, 0, false)).toBe("Trail")
			t.expect(SplatShape.inferKind("Round", 1, 0, false)).toBe("Drop")
		end)

		t.it("gives roller bands no rays, droplets, spatter or drips", function()
			local info = SplatShape.kindInfo("Roll")
			t.expect(info.Rays + info.Satellites + info.Spatter + info.Drips).toBe(0)
		end)
	end)

	t.describe("growth timings", function()
		t.it("spreads bodies over 0.1 - 0.3 s and drips over 1.1 - 3.3 s", function()
			t.expect(SplatShape.bodyDuration(0.5)).toBeCloseTo(0.085 + 0.5 * 0.01875, 1e-9)
			t.expect(SplatShape.bodyDuration(3.4)).toBeCloseTo(0.085 + 3.4 * 0.01875, 1e-9) -- InkAK ~0.149 s
			t.expect(SplatShape.bodyDuration(100)).toBeCloseTo(0.305, 1e-9)
			t.expect(SplatShape.dripDuration(3.4)).toBeCloseTo(1.1 + 3.4 * 0.375, 1e-9) -- InkAK ~2.4 s (INKWAVE)
			t.expect(SplatShape.dripDuration(10.8)).toBeCloseTo(3.3, 1e-9) -- bomb 3.3 s (INKWAVE)
		end)

		t.it("grows the body from 40 % with an ease-out and inverts exactly", function()
			t.expect(SplatShape.bodyGrow(0)).toBeCloseTo(0.4, 1e-9)
			t.expect(SplatShape.bodyGrow(1)).toBeCloseTo(1, 1e-9)
			t.expect(SplatShape.bodyGrow(0.5)).toBeGreaterThan(0.9) -- strong ease-out
			for k = 0, 20 do
				local tn = k / 20
				t.expect(SplatShape.bodyArrivalTn(SplatShape.bodyGrow(tn))).toBeCloseTo(tn, 1e-6)
			end
			t.expect(SplatShape.bodyArrivalTn(0.2)).toBe(0) -- inside the initial disc
			t.expect(SplatShape.bodyArrivalTn(1.3)).toBe(1) -- beyond the edge (anti-aliasing band)
		end)

		t.it("inverts ray growth and drip progress", function()
			for k = 0, 10 do
				local tn = k / 10 / 1.4
				t.expect(SplatShape.rayArrivalTn(SplatShape.rayGrow(tn))).toBeCloseTo(tn, 1e-6)
				local t0 = k / 10 * 2.4
				t.expect(SplatShape.dripArrivalSeconds(SplatShape.dripProgress(t0, 2.4), 2.4)).toBeCloseTo(t0, 1e-6)
			end
			-- viscous: more than half the drip length within the first quarter of the time
			t.expect(SplatShape.dripProgress(0.6, 2.4)).toBeGreaterThan(0.45)
		end)
	end)

	t.describe("stretch", function()
		t.it("smears forward (1 + sa) and slightly back (1 + 0.25 sa), and unstretch inverts it", function()
			local sa = 0.7
			-- a point 1.7 ahead maps to 1 in q-space; 1.175 behind maps to -1
			local ax = SplatShape.stretchOffset(1.7, 0, 1, 0, sa)
			local bx = SplatShape.stretchOffset(-1.175, 0, 1, 0, sa)
			t.expect(ax).toBeCloseTo(1, 1e-9)
			t.expect(bx).toBeCloseTo(-1, 1e-9)
			local rng = Random.new(3)
			for _ = 1, 100 do
				local px, py = rng:NextNumber(-5, 5), rng:NextNumber(-5, 5)
				local angle = rng:NextNumber(0, 2 * math.pi)
				local dx, dy = math.cos(angle), math.sin(angle)
				local qx, qy = SplatShape.stretchOffset(px, py, dx, dy, sa)
				local rx, ry = SplatShape.unstretchOffset(qx, qy, dx, dy, sa)
				t.expect(rx).toBeCloseTo(px, 1e-9)
				t.expect(ry).toBeCloseTo(py, 1e-9)
			end
		end)
	end)

	t.describe("features", function()
		local function options(kind: SplatShape.KindName, isWall: boolean, footprint: number)
			return {
				Kind = kind,
				Seed = SplatShape.seedUnit(4242),
				Radius = 3.4,
				Footprint = footprint,
				StretchX = 0,
				StretchY = 0,
				Stretch = 0,
				IsWall = isWall,
				MinRadius = 0.05,
				Rays = true,
				Satellites = true,
				Spatter = true,
				Drips = true,
			}
		end

		t.it("generates the INKWAVE feature counts, deterministically", function()
			local a = SplatShape.features(options("Shot", false, 3.4))
			local b = SplatShape.features(options("Shot", false, 3.4))
			t.expect(#a.Rays).toBe(5)
			t.expect(#a.Spatter).toBe(8)
			t.expect(#a.Satellites <= 7).toBe(true)
			t.expect(#a.Drips).toBe(0) -- floors never drip
			t.expect(a.Rays[3].TipX).toBe(b.Rays[3].TipX)
			t.expect(a.Satellites[1].Y).toBe(b.Satellites[1].Y)
		end)

		t.it("puts rays outside the body edge and droplets beyond the body", function()
			local features = SplatShape.features(options("Blast", false, 4))
			for _, ray in features.Rays do
				local tip = math.sqrt(ray.TipX ^ 2 + ray.TipY ^ 2)
				t.expect(tip).toBeGreaterThan(ray.Edge * 0.99)
			end
			for _, drop in features.Satellites do
				t.expect(math.sqrt(drop.X ^ 2 + drop.Y ^ 2)).toBeGreaterThan(4 * 1.09)
			end
		end)

		t.it("drips only on walls the splat really hit, running downward", function()
			local hit = SplatShape.features(options("Shot", true, 3.4))
			t.expect(#hit.Drips >= 2).toBe(true)
			for _, drip in hit.Drips do
				t.expect(drip.TopY <= 0).toBe(true)
				t.expect(drip.RunLength).toBeGreaterThan(0)
			end
			-- a face the sphere only grazes (fall = 0.2) gets none
			local grazed = SplatShape.features(options("Shot", true, 3.4 * 0.2))
			t.expect(#grazed.Drips).toBe(0)
		end)

		t.it("bends wall spray downward", function()
			local floor = SplatShape.features(options("Bomb", false, 3.4))
			local wall = SplatShape.features(options("Bomb", true, 3.4))
			local floorY, wallY = 0, 0
			for index, drop in floor.Satellites do
				floorY += drop.Uy
				wallY += wall.Satellites[index].Uy
			end
			t.expect(wallY).toBeLessThan(floorY)
		end)

		t.it("draws the roller band's edge outside the claimed band for every seed (waves only push outward)", function()
			local rng = Random.new(23)
			local r = 2.48
			local halfLength = 0.55 * r
			for _ = 1, 400 do
				local seed = rng:NextNumber()
				local along = rng:NextNumber(-halfLength - 0.2 * r, halfLength + 0.2 * r)
				local across = rng:NextNumber(-r, r)
				local claimed = PaintMath.StripeContains(
					along,
					across,
					1,
					0,
					halfLength,
					PaintConfig.StripeHalfWidth * r,
					PaintConfig.StripeCorner * r,
					r
				)
				if claimed then
					-- at least 0.03 r inside the drawn edge (the same margin as a blob's 0.97 vs 1.0)
					t.expect(SplatShape.sdBand(along, across, r, halfLength, seed)).toBeLessThanOrEqual(-0.03 * r + 1e-9)
				end
				-- and never wider than the documented reach
				if math.abs(across) > SplatShape.BAND_REACH_ACROSS * r + 1e-9 then
					t.expect(SplatShape.sdBand(along, across, r, halfLength, seed)).toBeGreaterThan(0)
				end
			end
		end)

		t.it("varies the tone per splat inside the configured range, deterministically", function()
			local lo, hi = math.huge, -math.huge
			for seed = 0, 65535, 97 do
				local s = SplatShape.seedUnit(seed)
				local tone = SplatShape.tone(s)
				t.expect(tone).toBe(SplatShape.tone(s))
				lo = math.min(lo, tone)
				hi = math.max(hi, tone)
			end
			t.expect(lo).toBeGreaterThanOrEqual(PaintVisualConfig.Tone.Min)
			t.expect(hi).toBeLessThanOrEqual(PaintVisualConfig.Tone.Min + PaintVisualConfig.Tone.Range)
			t.expect(hi - lo).toBeGreaterThan(PaintVisualConfig.Tone.Range * 0.8)
		end)

		t.it("measures the tapered ray segment exactly (ends, middle, radius interpolation)", function()
			-- segment (0, 0) -> (10, 0), radius 2 -> 0.5
			local d, h = SplatShape.sdTaperedSegment(0, 0, 0, 0, 10, 0, 2, 0.5)
			t.expect(d).toBeCloseTo(-2, 1e-12)
			t.expect(h).toBe(0)
			d, h = SplatShape.sdTaperedSegment(5, 3, 0, 0, 10, 0, 2, 0.5)
			t.expect(h).toBeCloseTo(0.5, 1e-12)
			t.expect(d).toBeCloseTo(3 - 1.25, 1e-12)
			d, h = SplatShape.sdTaperedSegment(13, 4, 0, 0, 10, 0, 2, 0.5)
			t.expect(h).toBe(1)
			t.expect(d).toBeCloseTo(5 - 0.5, 1e-12)
			d = SplatShape.sdTaperedSegment(-3, 0, 0, 0, 10, 0, 2, 0.5)
			t.expect(d).toBeCloseTo(3 - 2, 1e-12)
			-- a degenerate segment is a disc
			d = SplatShape.sdTaperedSegment(1, 1, 1, 1, 1, 1, 0.7, 0.2)
			t.expect(d).toBeCloseTo(-0.7, 1e-12)
		end)

		t.it("gives the roller band SDF a negative inside and a positive outside", function()
			t.expect(SplatShape.sdBand(0, 0, 10, 5.5, 0.3)).toBeLessThan(0)
			t.expect(SplatShape.sdBand(20, 0, 10, 5.5, 0.3)).toBeGreaterThan(0)
			t.expect(SplatShape.sdBand(0, 12, 10, 5.5, 0.3)).toBeGreaterThan(0)
		end)
	end)
end
