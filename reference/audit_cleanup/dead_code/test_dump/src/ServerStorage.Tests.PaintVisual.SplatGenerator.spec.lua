--!strict
-- The splat rasteriser: exactness against a reference, agreement with the gameplay claim rule, growth buckets,
-- stretch, drips, halo, clipping and determinism.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local PaintConfig = require(ReplicatedStorage.Shared.Config.PaintConfig)
local PaintMath = require(ReplicatedStorage.Shared.Paint.PaintMath)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local rendering = StarterPlayer.StarterPlayerScripts.Client.Rendering.PaintRenderer
local SplatGenerator = require(rendering.SplatGenerator)
local SplatShape = require(rendering.SplatShape)

type Params = SplatGenerator.StampParams

local PAGE = 512

local function makeParams(overrides: { [string]: any }?): Params
	local o: { [string]: any } = overrides or {}
	local kind = o.Kind or "Shot"
	local radius = o.Radius or 3.4
	local density = o.Density or 6
	local s = SplatShape.seedUnit(o.Seed or 1234)
	local size = SplatShape.wobbleTableSize(radius * density)
	local tbl, lo, hi = SplatShape.buildWobbleTable(s, size)
	local extras = if o.Extras == nil then true else o.Extras
	local params: Params = {
		PageWidth = PAGE,
		ClipX0 = o.ClipX0 or 0,
		ClipY0 = o.ClipY0 or 0,
		ClipX1 = o.ClipX1 or PAGE,
		ClipY1 = o.ClipY1 or PAGE,
		Cx = o.Cx or 256.3,
		Cy = o.Cy or 250.7,
		Density = density,
		Lxu = o.Lxu or 1,
		Lxv = o.Lxv or 0,
		Lyu = o.Lyu or 0,
		Lyv = o.Lyv or -1,
		Kind = kind,
		Seed = s,
		Radius = radius,
		Footprint = o.Footprint or radius,
		StretchU = o.StretchU or 0,
		StretchV = o.StretchV or 0,
		Stretch = o.Stretch or 0,
		BandHalfLength = (o.Footprint or radius) * 0.55,
		IsWall = o.IsWall == true,
		IsFloor = o.IsWall ~= true,
		WobbleTable = tbl,
		WobbleSize = size,
		WobbleMin = lo,
		WobbleMax = hi,
		Rays = extras,
		Satellites = extras,
		Spatter = extras,
		Drips = if o.Drips == nil then extras else o.Drips,
		Halo = if o.Halo == nil then false else o.Halo,
		Growth = if o.Growth == nil then true else o.Growth,
		BodyDuration = SplatShape.bodyDuration(radius),
		DripDuration = SplatShape.dripDuration(radius),
	}
	return params
end

type Texel = { Alpha: number, Halo: boolean, Order: number }

-- Runs a job and returns texel index -> { max alpha, halo only?, first entry position }.
local function rasterise(params: Params): (SplatGenerator.StampJob, { [number]: Texel })
	local job = SplatGenerator.newJob(params)
	SplatGenerator.evaluateAll(job)
	local texels: { [number]: Texel } = {}
	local sorted = job.Sorted :: buffer
	for i = 0, job.Count - 1 do
		local index, alpha, halo = SplatGenerator.decode(buffer.readu32(sorted, i * 4))
		local texel = texels[index]
		if texel == nil then
			texels[index] = { Alpha = alpha, Halo = halo, Order = i }
		elseif not halo then
			-- ink wins over halo; overlapping ink keeps the strongest coverage
			local base = if texel.Halo then 0 else texel.Alpha
			texel.Halo = false
			texel.Alpha = math.max(base, alpha)
		end
	end
	return job, texels
end

local function bodyAlpha(texels: { [number]: Texel }, x: number, y: number): number
	local texel = texels[y * PAGE + x]
	if texel == nil or texel.Halo then
		return 0
	end
	return texel.Alpha
end

-- What the GPU shows at continuous texel coordinates (fx, fy): bilinear filtering of the ink alpha (texel x covers
-- [x, x + 1), its centre is x + 0.5).
local function shownAlpha(texels: { [number]: Texel }, fx: number, fy: number): number
	local gx, gy = fx - 0.5, fy - 0.5
	local x0, y0 = math.floor(gx), math.floor(gy)
	local tx, ty = gx - x0, gy - y0
	local top = bodyAlpha(texels, x0, y0) * (1 - tx) + bodyAlpha(texels, x0 + 1, y0) * tx
	local bottom = bodyAlpha(texels, x0, y0 + 1) * (1 - tx) + bodyAlpha(texels, x0 + 1, y0 + 1) * tx
	return top * (1 - ty) + bottom * ty
end

return function(t: TestKit.Context)
	t.describe("body", function()
		t.it("matches the exact outline evaluation texel for texel (stretched, several seeds and orientations)", function()
			local orientations = {
				{ Lxu = 1, Lxv = 0, Lyu = 0, Lyv = -1 },
				{ Lxu = 0, Lxv = 1, Lyu = 1, Lyv = 0 },
				{ Lxu = -1, Lxv = 0, Lyu = 0, Lyv = 1 },
			}
			for index, orientation in orientations do
				local params = makeParams({
					Seed = 900 * index + 17,
					Stretch = 0.7,
					StretchU = 0.6,
					StretchV = 0.8,
					Extras = false,
					Lxu = orientation.Lxu,
					Lxv = orientation.Lxv,
					Lyu = orientation.Lyu,
					Lyv = orientation.Lyv,
				})
				local job, texels = rasterise(params)
				local worst = 0
				for y = job.MinY - 4, job.MaxY + 4 do
					for x = job.MinX - 4, job.MaxX + 4 do
						local expected = SplatGenerator.referenceBodyAlpha(params, x, y)
						worst = math.max(worst, math.abs(expected - bodyAlpha(texels, x, y)))
					end
				end
				t.expect(worst <= 1).toBe(true)
			end
		end)

		t.it("covers every point the gameplay grid would claim (same outline family, claim ratio 0.97)", function()
			for _, seed in { 3, 4444, 60001 } do
				local params = makeParams({ Seed = seed, Stretch = 0.7, StretchU = 1, StretchV = 0, Extras = false })
				local s = params.Seed
				local rpx = params.Footprint * params.Density
				local claimed, covered = 0, 0
				-- 1-stud cell centres around the splat, in face space (u right, v up; texel y points down)
				for du = -12, 12 do
					for dv = -12, 12 do
						local qx, qy = SplatShape.stretchOffset(du, dv, 1, 0, 0.7)
						local ratio = math.sqrt(qx * qx + qy * qy) / (params.Footprint * SplatShape.wobble(math.atan2(qy, qx), s))
						if ratio <= SplatShape.CLAIM_RATIO then
							claimed += 1
							-- the visual alpha at that exact point (fractional texel coordinates)
							local x = params.Cx + du * params.Density - 0.5
							local y = params.Cy - dv * params.Density - 0.5
							if SplatGenerator.referenceBodyAlpha(params, x, y) >= 128 then
								covered += 1
							end
						end
					end
				end
				t.expect(claimed).toBeGreaterThan(20)
				t.expect(covered).toBe(claimed)
				t.expect(rpx).toBeGreaterThan(10)
			end
		end)

		t.it("shows ink wherever the real gameplay predicates claim (PaintMath, rasterised texels, bilinear)", function()
			-- Round: PaintMath.RoundContains with the record's u16 seed, several footprints, smears and directions.
			local cases = {
				{ Seed = 7, Footprint = 3.4, Stretch = 0, U = 1, V = 0 },
				{ Seed = 1234, Footprint = 3.4, Stretch = 0.7, U = 0.6, V = 0.8 },
				{ Seed = 40000, Footprint = 2.2, Stretch = 1.6, U = -1, V = 0 },
				{ Seed = 65535, Footprint = 1.1, Stretch = 0.35, U = 0, V = -1 },
				{ Seed = 31337, Footprint = 10.8, Stretch = 0, U = 1, V = 0 },
			}
			local checked, missed = 0, 0
			for _, case in cases do
				local params = makeParams({
					Seed = case.Seed,
					Radius = case.Footprint,
					Footprint = case.Footprint,
					Stretch = case.Stretch,
					StretchU = case.U,
					StretchV = case.V,
					Extras = false,
				})
				local _, texels = rasterise(params)
				local wobble = PaintMath.MakeWobble(case.Seed)
				local extent = case.Footprint * PaintConfig.WobbleClip * (1 + case.Stretch)
				local step = 0.13
				for py = -extent, extent, step do
					for px = -extent, extent, step do
						if PaintMath.RoundContains(px, py, case.Footprint, case.U, case.V, case.Stretch, wobble) then
							checked += 1
							if shownAlpha(texels, params.Cx + px * params.Density, params.Cy - py * params.Density) < 127.5 then
								missed += 1
							end
						end
					end
				end
			end
			t.expect(checked).toBeGreaterThan(5000)
			t.expect(missed).toBe(0)

			-- Stripe: PaintMath.StripeContains (half-width 0.62 r, corner 0.1 r, edge -0.03 r), band along +u.
			for _, seed in { 5, 29000 } do
				local r = 2.48
				local params = makeParams({ Kind = "Roll", Radius = r, Seed = seed, StretchU = 1, StretchV = 0, Extras = false })
				local _, texels = rasterise(params)
				local halfLength = params.BandHalfLength
				local stripeChecked, stripeMissed = 0, 0
				for py = -r, r, 0.05 do
					for px = -r, r, 0.05 do
						local claimed = PaintMath.StripeContains(
							px,
							py,
							1,
							0,
							halfLength,
							PaintConfig.StripeHalfWidth * r,
							PaintConfig.StripeCorner * r,
							r
						)
						if claimed then
							stripeChecked += 1
							if shownAlpha(texels, params.Cx + px * params.Density, params.Cy - py * params.Density) < 127.5 then
								stripeMissed += 1
							end
						end
					end
				end
				t.expect(stripeChecked).toBeGreaterThan(1000)
				t.expect(stripeMissed).toBe(0)
			end
		end)

		t.it("covers about the area of the organic blob", function()
			local params = makeParams({ Seed = 321, Extras = false })
			local _, texels = rasterise(params)
			local area = 0
			for _, texel in texels do
				if not texel.Halo then
					area += texel.Alpha / 255
				end
			end
			-- expected: integral of (r * wobble)^2 / 2 over the angle, in texels (r includes the sub-texel edge bias)
			local expected = 0
			local rpx = SplatGenerator.bodyRadius(params)
			for k = 0, 719 do
				local w = SplatShape.wobble(-math.pi + k * math.pi / 360, params.Seed)
				expected += 0.5 * (rpx * w) ^ 2 * (math.pi / 360)
			end
			t.expect(math.abs(area - expected) / expected).toBeLessThan(0.02)
		end)

		t.it("is deterministic", function()
			local a = SplatGenerator.newJob(makeParams({ Seed = 77, Stretch = 0.7, StretchU = 0.6, StretchV = 0.8 }))
			local b = SplatGenerator.newJob(makeParams({ Seed = 77, Stretch = 0.7, StretchU = 0.6, StretchV = 0.8 }))
			SplatGenerator.evaluateAll(a)
			SplatGenerator.evaluateAll(b)
			t.expect(a.Count).toBe(b.Count)
			-- (sorted buffers come from a pool: only the first Count entries are meaningful)
			t.expect(buffer.readstring(a.Sorted :: buffer, 0, a.Count * 4)).toBe(buffer.readstring(b.Sorted :: buffer, 0, b.Count * 4))
		end)

		t.it("smears stretched shots forward (x 1.7) far more than backward (x 1.175)", function()
			local plainParams = makeParams({ Seed = 5, Extras = false })
			local plain = rasterise(plainParams)
			local stretched = rasterise(makeParams({ Seed = 5, Stretch = 0.7, StretchU = 1, StretchV = 0, Extras = false }))
			local cx = plainParams.Cx
			local aheadRatio = (stretched.MaxX - cx) / (plain.MaxX - cx)
			local behindRatio = (cx - stretched.MinX) / (cx - plain.MinX)
			t.expect(aheadRatio).toBeGreaterThan(1.45)
			t.expect(behindRatio).toBeLessThan(1.3)
		end)

		t.it("never writes outside the clip rect", function()
			local params = makeParams({ Seed = 8, ClipX0 = 240, ClipY0 = 230, ClipX1 = 270, ClipY1 = 262, Halo = true })
			local _, texels = rasterise(params)
			local count = 0
			for index in texels do
				local x, y = index % PAGE, index // PAGE
				t.expect(x >= 240 and x < 270 and y >= 230 and y < 262).toBe(true)
				count += 1
			end
			t.expect(count).toBeGreaterThan(100)
		end)
	end)

	t.describe("growth", function()
		t.it("sorts entries by arrival: the centre lands first, the rim at the end of the body spread", function()
			local params = makeParams({ Seed = 99, Extras = false })
			local job, texels = rasterise(params)
			local ends = job.BucketEnds :: { number }
			t.expect(ends[#ends]).toBe(job.Count)
			for k = 2, #ends do
				t.expect(ends[k] >= ends[k - 1]).toBe(true)
			end
			local centre = texels[math.floor(params.Cy) * PAGE + math.floor(params.Cx)]
			t.expect(centre.Order < ends[1]).toBe(true)
			-- the last body bucket is the body duration
			t.expect(job.LastBucket).toBe(math.floor(params.BodyDuration / (1 / 30)))
		end)

		t.it("puts everything in bucket 0 when growth is off", function()
			local job = rasterise(makeParams({ Seed = 99, Growth = false }))
			t.expect(job.LastBucket).toBe(0)
			t.expect((job.BucketEnds :: { number })[1]).toBe(job.Count)
		end)

		t.it("lets wall drips run for seconds", function()
			local job = rasterise(makeParams({ Seed = 31, IsWall = true, Density = 4.5 }))
			local lastSeconds = job.LastBucket / 30
			t.expect(lastSeconds).toBeGreaterThan(1)
		end)
	end)

	t.describe("features", function()
		t.it("adds rays, droplets and spatter around the body", function()
			local plain = rasterise(makeParams({ Seed = 55, Extras = false }))
			local full = rasterise(makeParams({ Seed = 55 }))
			t.expect(full.Count).toBeGreaterThan(plain.Count)
			t.expect(full.MaxX - full.MinX).toBeGreaterThan(plain.MaxX - plain.MinX)
		end)

		t.it("runs drips down walls only (texel +y is face down here)", function()
			local wall = rasterise(makeParams({ Seed = 31, IsWall = true, Density = 4.5, Extras = false, Drips = true }))
			local dry = rasterise(makeParams({ Seed = 31, IsWall = true, Density = 4.5, Extras = false, Drips = false }))
			t.expect(wall.MaxY).toBeGreaterThan(dry.MaxY + 8)
			t.expect(wall.MinY).toBe(dry.MinY) -- nothing runs upward
			local floorDrips = rasterise(makeParams({ Seed = 31, Density = 4.5, Extras = false, Drips = true }))
			local floorPlain = rasterise(makeParams({ Seed = 31, Density = 4.5, Extras = false, Drips = false }))
			t.expect(floorDrips.Count).toBe(floorPlain.Count)
		end)

		t.it("draws the contact-shadow halo only outside the body, when enabled", function()
			local params = makeParams({ Seed = 12, Extras = false, Halo = true })
			local _, texels = rasterise(params)
			local halos = 0
			for index, texel in texels do
				if texel.Halo then
					halos += 1
					local x, y = index % PAGE, index // PAGE
					t.expect(SplatGenerator.referenceBodyAlpha(params, x, y)).toBe(0)
				end
			end
			t.expect(halos).toBeGreaterThan(50)
			local _, none = rasterise(makeParams({ Seed = 12, Extras = false, Halo = false }))
			for _, texel in none do
				t.expect(texel.Halo).toBe(false)
			end
		end)

		t.it("draws roller bands as straight-edged strips", function()
			local params = makeParams({ Kind = "Roll", Radius = 2.48, StretchU = 1, StretchV = 0, Extras = false })
			local job = rasterise(params)
			local rpx = params.Footprint * params.Density
			t.expect(job.Count).toBeGreaterThan(0)
			-- half-length 0.55 r (+ corner) along the roll, half-width about 0.62 r across
			t.expect((job.MaxX - job.MinX) / 2).toBeLessThan(rpx * 0.75)
			-- the wavy long edges reach at most 0.816 r (shifted outward so they never dip inside the claim)
			t.expect((job.MaxY - job.MinY) / 2).toBeLessThan(rpx * SplatShape.BAND_REACH_ACROSS + 1.5)
		end)
	end)

	t.describe("budget", function()
		t.it("stops at the deadline and resumes where it left off", function()
			local params = makeParams({ Kind = "Bomb", Radius = 10.8, Seed = 3 })
			local job = SplatGenerator.newJob(params)
			local calls = 0
			while not SplatGenerator.evaluate(job, os.clock() - 1) do
				calls += 1
			end
			t.expect(calls).toBeGreaterThan(3)
			local reference = SplatGenerator.newJob(params)
			SplatGenerator.evaluateAll(reference)
			t.expect(job.Count).toBe(reference.Count)
			t.expect(buffer.readstring(job.Sorted :: buffer, 0, job.Count * 4))
				.toBe(buffer.readstring(reference.Sorted :: buffer, 0, reference.Count * 4))
		end)
	end)
end
