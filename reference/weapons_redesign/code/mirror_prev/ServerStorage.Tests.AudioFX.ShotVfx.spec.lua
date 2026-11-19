--!strict
-- Ink shot VFX (Rendering/ProjectileRenderer/ShotVfx, 2026-10-08, the user's commSplats2 pack): the config copied
-- from the pack, the pure helpers, and a whole life on DETACHED instances: impact slots (one per impact per
-- frame: Emit places particles where the emitter is at render), the surface splat / body burst sets, the
-- texture fallbacks, the round trail (prepare -> start -> retire -> fade -> released), drips, globs, the charger
-- ribbon, tiers, culling and cleanup. (teleport, 2026-10-09) the Super Jump presets, PlaySet, Field (the landing
-- marker's ink column) and the jumper's goo drips.
-- (VFX audit, 2026-10-09) glob sprays, the FX recipes' sets, the slam's swirl ripple and the tempest's teardrop rain.
-- (paint match, 2026-10-09) the paint tint (ShotVfxConfig.PaintLook) on particles, trails and ribbons.
-- (squid, 2026-10-08) the squid sets (pale swirl rings, bubbles) and globs that land back in their surface.
-- (death goo, 2026-10-09) goo bursts: strings, beads, trails, drips, two inks, floors and walls, thinning, the lens.
-- (muzzle shot, 2026-10-11) a gun's muzzle shot on its barrel: the rig riding the gun, its flash / spikes / ring /
-- streak, sizes per gun and in first person, the fallback off its barrel, one rig per barrel, tiers, drips, cleanup.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local ShotVfxConfig = require(ReplicatedStorage.Shared.Config.ShotVfxConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local ShotVfx = require(StarterPlayer.StarterPlayerScripts.Client.Rendering.ProjectileRenderer.ShotVfx)

local CFG = ShotVfxConfig
local DT = 1 / 60
local INK = Color3.fromHex("#a6f01a")
local SPLAT = CFG.Emitters.SplatFlat.Texture -- the splat flipbook (a group copy of the pack's)
local GLOW = CFG.Emitters.SparksLinger.Texture

type Harness = {
	Vfx: ShotVfx.ShotVfx,
	Holder: Folder,
	Released: { BasePart },
	Parts: { BasePart },
	CFrames: { CFrame },
}

local function new(options: { [string]: any }?): Harness
	local holder = Instance.new("Folder")
	local released: { BasePart } = {}
	local opts: { [string]: any } = {
		Parent = holder,
		ReleaseRound = function(part: BasePart)
			table.insert(released, part)
		end,
		Random = Random.new(5),
		Tier = "High",
		Preload = false,
	}
	for key, value in options or {} do
		opts[key] = value
	end
	return { Vfx = ShotVfx.new(opts :: any), Holder = holder, Released = released, Parts = {}, CFrames = {} }
end

local function step(h: Harness, frames: number?)
	for _ = 1, frames or 1 do
		table.clear(h.Parts)
		table.clear(h.CFrames)
		h.Vfx:Step(DT, h.Parts, h.CFrames)
	end
end

-- Every ParticleEmitter under the harness, by slot attachment.
local function slots(h: Harness): { Attachment }
	local list = {}
	for _, d in h.Holder:GetDescendants() do
		if d:IsA("Attachment") and string.sub(d.Name, 1, 5) == "Bank_" then
			table.insert(list, d)
		end
	end
	return list
end

local function emitterNames(attachment: Attachment): { [string]: ParticleEmitter }
	local map = {}
	for _, child in attachment:GetChildren() do
		if child:IsA("ParticleEmitter") then
			map[child.Name] = child
		end
	end
	return map
end

-- A round part as ProjectileRenderer pools them (client-only, never collides).
local function roundPart(h: Harness): BasePart
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part
	part.Parent = h.Holder
	h.Vfx:DecorateRound(part)
	return part
end

local function validPoints(t: TestKit.Context, points: { { number } }, label: string)
	t.expect(points[1][1]).toBe(0)
	t.expect(points[#points][1]).toBe(1)
	for index = 2, #points do
		if points[index][1] < points[index - 1][1] then
			t.fail(label .. ": keypoint times go back")
		end
	end
end

return function(t: TestKit.Context)
	t.describe("ShotVfxConfig", function()
		t.it("keeps the pack's emitters intact and every set / tier names a real one", function()
			for name, spec in CFG.Emitters :: { [string]: any } do
				validPoints(t, spec.Size, name .. ".Size")
				validPoints(t, spec.Transparency, name .. ".Transparency")
				if spec.Squash then
					validPoints(t, spec.Squash, name .. ".Squash")
				end
				t.expect(spec.EmitCount >= 1).toBe(true)
				t.expect(spec.Lifetime[1] <= spec.Lifetime[2]).toBe(true)
				t.expect(spec.Speed[1] <= spec.Speed[2]).toBe(true)
				t.expect(string.sub(spec.Texture, 1, 13)).toBe("rbxassetid://")
				t.expect((Enum.ParticleOrientation :: any)[spec.Orientation]).never.toBeNil()
				t.expect((Enum.NormalId :: any)[spec.EmissionDirection]).never.toBeNil()
				if spec.Flipbook then
					t.expect((Enum.ParticleFlipbookLayout :: any)[spec.Flipbook.Layout]).never.toBeNil()
					t.expect((Enum.ParticleFlipbookMode :: any)[spec.Flipbook.Mode]).never.toBeNil()
				end
			end
			for _, set in CFG.Sets do
				for _, name in set do
					t.expect((CFG.Emitters :: any)[name]).never.toBeNil()
				end
			end
			for _, tier in CFG.Quality do
				for _, name in tier.BodyBurst do
					t.expect((CFG.Emitters :: any)[name]).never.toBeNil()
				end
			end
			-- the pack's numbers (commSplats2.rbxm): the ground splat's EmitCounts and the trail's curves
			t.expect(CFG.Emitters.SplatFlat.EmitCount).toBe(1)
			t.expect(CFG.Emitters.PuddleDrops.EmitCount).toBe(6)
			t.expect(CFG.Emitters.SparksLinger.EmitCount).toBe(15)
			t.expect(CFG.Emitters.Specs.EmitCount).toBe(8)
			t.expect(CFG.Emitters.SplatFlat.Orientation).toBe("VelocityPerpendicular")
			t.expect(CFG.Emitters.SplatFlat.Size[#CFG.Emitters.SplatFlat.Size][2]).toBeCloseTo(9.35479, 1e-6)
			validPoints(t, CFG.Trail.Transparency, "Trail.Transparency")
			validPoints(t, CFG.Trail.WidthScale, "Trail.WidthScale")
			t.expect(CFG.Trail.WidthPerRadius * 0.6).toBeCloseTo(0.65167, 1e-6)
		end)

		t.it("has a fallback for each pack texture that may not load, tiers that only grow, ascending buckets", function()
			t.expect(CFG.Fallbacks[SPLAT]).never.toBeNil()
			t.expect(CFG.Fallbacks[GLOW]).never.toBeNil()
			for texture, fallback in CFG.Fallbacks do
				t.expect(string.sub(fallback.Texture, 1, 13)).toBe("rbxassetid://")
				t.expect(fallback.Texture).never.toBe(texture)
			end
			local low, medium, high = CFG.Quality.Low, CFG.Quality.Medium, CFG.Quality.High
			for _, key in { "CountScale", "MaxDistance", "MaxImpactsPerFrame", "Blobs", "DripDistance", "MaxBanks" } do
				t.expect((medium :: any)[key] >= (low :: any)[key]).toBe(true)
				t.expect((high :: any)[key] >= (medium :: any)[key]).toBe(true)
			end
			t.expect(low.Drips).toBe(false)
			for index = 2, #CFG.Impact.Buckets do
				t.expect(CFG.Impact.Buckets[index]).toBeGreaterThan(CFG.Impact.Buckets[index - 1])
			end
		end)
	end)

	t.describe("ShotVfx helpers", function()
		t.it("builds sequences with values and envelopes scaled", function()
			local sequence = ShotVfx.sequence({ { 0, 0 }, { 0.5, 2, 0.5 }, { 1, 1 } }, 3)
			local keys = sequence.Keypoints
			t.expect(#keys).toBe(3)
			t.expect(keys[2].Value).toBeCloseTo(6, 1e-6)
			t.expect(keys[2].Envelope).toBeCloseTo(1.5, 1e-6)
			t.expect(ShotVfx.sequence({ { 0, 4 }, { 1, 4 } }).Keypoints[1].Value).toBeCloseTo(4, 1e-6)
		end)

		t.it("tints the ink toward white and scales its value per key", function()
			local sequence = ShotVfx.inkSequence(Color3.new(1, 0, 0), { { 0, 0.5, 1 }, { 1, 0, 0.5 } })
			local first, last = sequence.Keypoints[1].Value, sequence.Keypoints[2].Value
			t.expect(first.R).toBeCloseTo(1, 1e-3)
			t.expect(first.G).toBeCloseTo(0.5, 1e-3)
			t.expect(last.R).toBeCloseTo(0.5, 1e-3)
			t.expect(last.G).toBeCloseTo(0, 1e-3)
		end)

		t.it("maps an impact size to the pack's scale and the nearest bank size", function()
			t.expect(ShotVfx.scaleFor(CFG.Impact.ReferenceSize)).toBeCloseTo(CFG.Impact.ShotScale, 1e-9)
			t.expect(ShotVfx.scaleFor(0.01)).toBe(CFG.Impact.MinScale)
			t.expect(ShotVfx.scaleFor(1e6)).toBe(CFG.Impact.MaxScale)
			t.expect(ShotVfx.scaleFor(0 / 0)).toBe(CFG.Impact.ShotScale)
			for index, bucket in CFG.Impact.Buckets do
				local found, scale = ShotVfx.bucketFor(bucket * 1.05)
				t.expect(found).toBe(index)
				t.expect(scale).toBe(bucket)
			end
			local _, shot = ShotVfx.bucketFor(ShotVfx.scaleFor(3.4))
			t.expect(shot).toBe(CFG.Impact.ShotScale) -- every rifle / pistol impact shares one bank size
		end)

		t.it("aims globs inside their cone", function()
			local axis = Vector3.new(0, 0, -1)
			for _, u in { { 0, 0 }, { 1, 0 }, { 1, 0.5 }, { 0.37, 0.81 } } do
				local direction = ShotVfx.coneDirection(axis, 60, u[1], u[2])
				t.expect(direction.Magnitude).toBeCloseTo(1, 1e-6)
				t.expect(math.deg(math.acos(math.clamp(direction:Dot(axis), -1, 1)))).toBeLessThanOrEqual(60 + 1e-4)
			end
			t.expect(ShotVfx.coneDirection(Vector3.yAxis, 30, 0, 0):Dot(Vector3.yAxis)).toBeCloseTo(1, 1e-6)
			t.expect(ShotVfx.coneDirection(Vector3.zero, 0, 0.5, 0.5)).toBe(Vector3.yAxis)
		end)

		t.it("scales counts with at least one particle, trail widths with the round", function()
			t.expect(ShotVfx.scaleCount(6, 0.5)).toBe(3)
			t.expect(ShotVfx.scaleCount(1, 0.1)).toBe(1)
			t.expect(ShotVfx.scaleCount(0, 1)).toBe(0)
			t.expect(ShotVfx.scaleCount(4, 0 / 0)).toBe(0)
			t.expect(ShotVfx.trailWidth(0.6)).toBeCloseTo(0.65167, 1e-4)
			t.expect(ShotVfx.trailWidth(0.01)).toBe(CFG.Trail.MinWidth)
			t.expect(ShotVfx.trailWidth(100)).toBe(CFG.Trail.MaxWidth)
		end)
	end)

	t.describe("ShotVfx impacts", function()
		t.it("lays the pack's ground splat on the surface, emits its counts and throws ink globs", function()
			local h = new()
			local wallNormal = Vector3.new(1, 0, 0)
			t.expect(h.Vfx:Impact(Vector3.new(4, 10, 2), wallNormal, INK, 3.4, false)).toBe(true)
			local list = slots(h)
			t.expect(#list).toBe(1)
			local emitters = emitterNames(list[1])
			for _, name in CFG.Sets.Surface do
				t.expect(emitters[name]).never.toBeNil()
			end
			t.expect(emitters.Swirl).toBeNil()
			-- +Y of the slot is the surface normal, lifted off it
			t.expect(list[1].WorldCFrame.UpVector:Dot(wallNormal)).toBeCloseTo(1, 1e-5)
			t.expect((list[1].WorldPosition - (Vector3.new(4, 10, 2) + wallNormal * CFG.Impact.Lift)).Magnitude).toBeLessThan(1e-4)
			-- particles live in the world; colour = the ink; size = the pack's x the bank's scale
			t.expect(emitters.SplatFlat.LockedToPart).toBe(false)
			local bucketScale = select(2, ShotVfx.bucketFor(ShotVfx.scaleFor(3.4)))
			local packEnd = CFG.Emitters.PuddleDrops.Size[2][2]
			t.expect(emitters.PuddleDrops.Size.Keypoints[2].Value).toBeCloseTo(packEnd * bucketScale, 1e-4)
			local stats = h.Vfx:GetStats()
			local expected = 0
			for _, name in CFG.Sets.Surface do
				expected += ShotVfx.scaleCount((CFG.Emitters :: any)[name].EmitCount, CFG.Quality.High.CountScale)
			end
			t.expect(stats.Emitted).toBe(expected)
			t.expect(stats.Impacts).toBe(1)
			t.expect(stats.Blobs).toBe(CFG.Quality.High.Blobs)
			h.Vfx:Destroy()
		end)

		t.it("gives each impact of a frame its own slot and reuses them the next frame", function()
			local h = new()
			for index = 1, 3 do
				h.Vfx:Impact(Vector3.new(index * 6, 0, 0), Vector3.yAxis, INK, 3.4, false)
			end
			local list = slots(h)
			t.expect(#list).toBe(3)
			local spots = {}
			for _, attachment in list do
				spots[math.floor(attachment.WorldPosition.X + 0.5)] = true
			end
			t.expect(spots[6] and spots[12] and spots[18]).toBe(true)
			step(h)
			for index = 1, 3 do
				h.Vfx:Impact(Vector3.new(0, 0, index * 6), Vector3.yAxis, INK, 3.4, false)
			end
			t.expect(#slots(h)).toBe(3) -- the same three, moved
			-- another colour is another bank
			h.Vfx:Impact(Vector3.zero, Vector3.yAxis, Color3.fromHex("#e02cd8"), 3.4, false)
			t.expect(h.Vfx:GetStats().Banks).toBe(2)
			h.Vfx:Destroy()
		end)

		t.it("plays the burst set where a round hit a body, its globs thrown back toward the shooter", function()
			local h = new()
			local back = Vector3.new(0, 0, 1) -- the round flew toward -Z
			h.Vfx:Impact(Vector3.new(0, 3, 0), back, INK, 3.4, true)
			local emitters = emitterNames(slots(h)[1])
			for _, name in CFG.Quality.High.BodyBurst do
				t.expect(emitters[name]).never.toBeNil()
			end
			t.expect(emitters.SplatFlat).toBeNil()
			step(h, 2)
			local away = 0
			for _, cframe in h.CFrames do
				if cframe.Position.Z > 0 then
					away += 1
				end
			end
			t.expect(away).toBeGreaterThan(0)
			h.Vfx:Destroy()
		end)

		t.it("only lays the flat splat past the frame's budget, culls far impacts and keeps big ones big", function()
			local h = new({ Tier = "Low" })
			local budget = CFG.Quality.Low.MaxImpactsPerFrame
			for _ = 1, budget + 2 do
				h.Vfx:Impact(Vector3.zero, Vector3.yAxis, INK, 3.4, false)
			end
			local stats = h.Vfx:GetStats()
			t.expect(stats.Lite).toBe(2)
			t.expect(stats.Impacts).toBe(budget)
			h.Vfx:Destroy()

			local far = new({
				Camera = function(): Vector3?
					return Vector3.zero
				end,
			})
			t.expect(far.Vfx:Impact(Vector3.new(0, 0, CFG.Quality.High.MaxDistance + 5), Vector3.yAxis, INK, 3.4, false)).toBe(false)
			t.expect(far.Vfx:Impact(Vector3.new(0, 0, 20), Vector3.yAxis, INK, 3.4, false)).toBe(true)
			t.expect(far.Vfx:GetStats().Culled).toBe(1)
			far.Vfx:Destroy()

			local big = new()
			big.Vfx:Impact(Vector3.zero, Vector3.yAxis, INK, 12, false)
			local bigStats = big.Vfx:GetStats()
			t.expect(bigStats.Blobs).toBe(math.floor(CFG.Quality.High.Blobs * CFG.Impact.Big.BlobScale + 0.5))
			local drops = emitterNames(slots(big)[1]).PuddleDrops
			local _, bigScale = ShotVfx.bucketFor(ShotVfx.scaleFor(12))
			t.expect(bigScale).toBeGreaterThan(CFG.Impact.ShotScale)
			t.expect(drops.Speed.Max).toBeCloseTo(CFG.Emitters.PuddleDrops.Speed[2] * bigScale, 1e-3)
			big.Vfx:Destroy()
		end)

		t.it("draws the pack's texture unless it is known to fail, then its fallback", function()
			local h = new()
			h.Vfx:Impact(Vector3.zero, Vector3.yAxis, INK, 3.4, false)
			local flat = emitterNames(slots(h)[1]).SplatFlat
			t.expect(flat.Texture).toBe(SPLAT) -- unknown status: the pack's art (never the fallback by default)
			t.expect(flat.FlipbookLayout).toBe(Enum.ParticleFlipbookLayout.Grid4x4)
			t.expect(h.Vfx:GetStats().Fallbacks).never.toContain(SPLAT)
			h.Vfx:SetTextureOk(SPLAT, false)
			t.expect(flat.Texture).toBe(CFG.Fallbacks[SPLAT].Texture)
			t.expect(flat.FlipbookLayout).toBe(Enum.ParticleFlipbookLayout.None)
			t.expect(h.Vfx:GetStats().Fallbacks).toContain(SPLAT)
			h.Vfx:SetTextureOk(SPLAT, true)
			t.expect(flat.Texture).toBe(SPLAT)
			local _, scale = ShotVfx.bucketFor(ShotVfx.scaleFor(3.4))
			t.expect(flat.Size.Keypoints[#flat.Size.Keypoints].Value).toBeCloseTo(9.35479 * scale, 1e-3)
			-- textures without a fallback always draw the pack's
			t.expect(emitterNames(slots(h)[1]).PuddleDrops.Texture).toBe(CFG.Emitters.PuddleDrops.Texture)
			h.Vfx:Destroy()
		end)
	end)

	t.describe("ShotVfx rounds", function()
		t.it("trails a round from its first frame and fades the trail out where it ended", function()
			local h = new()
			local part = roundPart(h)
			local trail = part:FindFirstChild("InkTrail") :: Trail
			t.expect(trail).never.toBeNil()
			t.expect(trail.Enabled).toBe(false)
			t.expect(trail.FaceCamera).toBe(true)
			h.Vfx:PrepareRound(part, 0.6, INK)
			local a, b = trail.Attachment0 :: Attachment, trail.Attachment1 :: Attachment
			t.expect((a.Position - b.Position).Magnitude).toBeCloseTo(ShotVfx.trailWidth(0.6), 1e-4)
			t.expect(trail.Lifetime).toBeCloseTo(CFG.Trail.Lifetime, 1e-6) -- float32
			t.expect(trail.Enabled).toBe(false)
			h.Vfx:StartTrail(part, CFrame.new(0, 5, 0))
			t.expect(trail.Enabled).toBe(true)
			t.expect(part.Position).toBe(Vector3.new(0, 5, 0))
			-- the round hits: head hidden at the impact, trail still drawing this frame
			h.Vfx:RetireRound(part, Vector3.new(0, 5, -40))
			t.expect(part.Transparency).toBe(1)
			t.expect(part.Position).toBe(Vector3.new(0, 5, -40))
			step(h)
			t.expect(trail.Enabled).toBe(true)
			t.expect(h.Vfx:GetStats().Retiring).toBe(1)
			step(h)
			t.expect(trail.Enabled).toBe(false) -- no new segments; the drawn ones fade
			t.expect(#h.Released).toBe(0)
			step(h, math.ceil((CFG.Trail.Lifetime + 0.06) / DT))
			t.expect(#h.Released).toBe(1)
			t.expect(h.Released[1]).toBe(part)
			t.expect(part.Transparency).toBe(0)
			t.expect(h.Vfx:GetStats().Retiring).toBe(0)
			h.Vfx:Destroy()
		end)

		t.it("releases a round that never drew at once", function()
			local h = new()
			local part = roundPart(h)
			h.Vfx:PrepareRound(part, 0.6, INK)
			h.Vfx:RetireRound(part, Vector3.zero)
			t.expect(#h.Released).toBe(1)
			t.expect(h.Vfx:GetStats().Retiring).toBe(0)
			h.Vfx:Destroy()
		end)

		t.it("drips fall off a flying round, shrink and pop on the floor", function()
			local floorY = 0
			local h = new({
				Ground = function(origin: Vector3, displacement: Vector3): Vector3?
					local finish = origin + displacement
					if origin.Y >= floorY and finish.Y < floorY then
						return Vector3.new(origin.X, floorY, origin.Z)
					end
					return nil
				end,
			})
			t.expect(h.Vfx:Drip(Vector3.new(0, 3, 0), Vector3.new(0, 0, -160), INK, 0.74)).toBe(true)
			t.expect(h.Vfx:GetStats().Drips).toBe(1)
			step(h)
			t.expect(#h.Parts).toBe(1)
			local first = h.CFrames[1].Position
			t.expect(first.Y).toBeLessThan(3)
			t.expect(first.Z).toBeLessThan(0) -- carried a little along the shot
			local frames = 0
			while h.Vfx:GetStats().Drips > 0 and frames < 120 do
				step(h)
				frames += 1
			end
			t.expect(h.Vfx:GetStats().Drips).toBe(0)
			t.expect(frames * DT).toBeLessThanOrEqual(CFG.Drip.Life[2] + DT)
			h.Vfx:Destroy()
		end)

		t.it("caps live drips and has none on the low tier", function()
			local h = new()
			for _ = 1, CFG.Drip.MaxLive + 5 do
				h.Vfx:Drip(Vector3.new(0, 50, 0), Vector3.zero, INK, 0.7)
			end
			t.expect(h.Vfx:GetStats().Drips).toBe(CFG.Drip.MaxLive)
			h.Vfx:Destroy()
			local low = new({ Tier = "Low" })
			t.expect(low.Vfx:Drip(Vector3.zero, Vector3.zero, INK, 0.7)).toBe(false)
			low.Vfx:Destroy()
		end)
	end)

	t.describe("ShotVfx charger ribbon", function()
		t.it("draws the shot as a ribbon that thins, fades and drips along its length", function()
			local h = new()
			h.Vfx:Beam(Vector3.new(0, 4, 0), Vector3.new(0, 4, -60), INK, 0.35)
			local beam: Beam? = nil
			for _, d in h.Holder:GetDescendants() do
				if d:IsA("Beam") then
					beam = d
				end
			end
			t.expect(beam).never.toBeNil()
			local ribbon = beam :: Beam
			t.expect(ribbon.Enabled).toBe(true)
			t.expect(ribbon.Width0).toBeCloseTo(0.35 * CFG.Beam.WidthScale, 1e-4)
			t.expect(ribbon.Width1).toBeCloseTo(0.35 * CFG.Beam.WidthScale * CFG.Beam.TailWidth, 1e-4)
			t.expect((ribbon.Attachment0 :: Attachment).WorldPosition).toBe(Vector3.new(0, 4, -60)) -- head at the target
			t.expect(h.Vfx:GetStats().Drips).toBe(math.min(CFG.Beam.MaxDrips, math.floor(60 / CFG.Beam.DripEvery)))
			local width = ribbon.Width0
			step(h, 3)
			t.expect(ribbon.Width0).toBeLessThan(width)
			step(h, math.ceil(CFG.Beam.Duration / DT))
			t.expect(ribbon.Enabled).toBe(false)
			t.expect(h.Vfx:GetStats().Beams).toBe(0)
			h.Vfx:Destroy()
		end)
	end)

	t.describe("ShotVfx guns and utilities", function()
		t.it("plays a muzzle splash along the shot, bigger for more rounds, with globs spat forward", function()
			local h = new()
			local forward = Vector3.new(0, 0, -1)
			t.expect(h.Vfx:Muzzle(Vector3.new(0, 4, 0), forward, INK, 1)).toBe(true)
			local list = slots(h)
			t.expect(#list).toBe(1)
			local emitters = emitterNames(list[1])
			for _, name in CFG.Sets.Muzzle do
				t.expect(emitters[name]).never.toBeNil()
			end
			t.expect(list[1].WorldCFrame.UpVector:Dot(forward)).toBeCloseTo(1, 1e-5) -- +Y = the shot's direction
			t.expect(h.Vfx:GetStats().Blobs).toBe(CFG.Muzzle.Globs)
			step(h, 2)
			for _, cframe in h.CFrames do
				t.expect(cframe.Position.Z).toBeLessThan(0) -- the globs fly with the shot
			end
			-- an 8-pellet blast: one splash, a bigger bank, more globs
			h.Vfx:Muzzle(Vector3.new(20, 4, 0), forward, INK, 8)
			t.expect(h.Vfx:GetStats().Banks).toBe(2)
			t.expect(h.Vfx:Muzzle(Vector3.zero, Vector3.zero, INK, 1)).toBe(false)
			h.Vfx:Destroy()
		end)

		t.it("adds the burst's swirl, specks and sparks to a big impact's splat", function()
			local h = new()
			h.Vfx:Impact(Vector3.zero, Vector3.yAxis, INK, CFG.Impact.BigSize + 4, false)
			local emitters = emitterNames(slots(h)[1])
			for _, name in CFG.Sets.Surface do
				t.expect(emitters[name]).never.toBeNil()
			end
			for _, name in CFG.Sets.Big do
				t.expect(emitters[name]).never.toBeNil()
			end
			local small = new()
			small.Vfx:Impact(Vector3.zero, Vector3.yAxis, INK, 3.4, false)
			t.expect(emitterNames(slots(small)[1]).Swirl).toBeNil()
			h.Vfx:Destroy()
			small.Vfx:Destroy()
		end)

		t.it("carries an ink trail with a thrown thing and lets it fade after the drop", function()
			local h = new()
			h.Vfx:Carry("bomb:1", Vector3.new(0, 5, 0), INK, "Grenade")
			t.expect(h.Vfx:GetStats().Carried).toBe(1)
			local carrier: BasePart? = nil
			for _, d in h.Holder:GetDescendants() do
				if d:IsA("BasePart") and d.Name == "InkTrailCarrier" then
					carrier = d
				end
			end
			t.expect(carrier).never.toBeNil()
			local trail = (carrier :: BasePart):FindFirstChild("InkTrail") :: Trail
			t.expect(trail.Enabled).toBe(true)
			t.expect((trail.Attachment0 :: Attachment).Position.X * 2).toBeCloseTo(CFG.Trails.Grenade.Width, 1e-4)
			h.Vfx:Carry("bomb:1", Vector3.new(0, 6, -3), INK, "Grenade")
			t.expect((carrier :: BasePart).Position).toBe(Vector3.new(0, 6, -3))
			h.Vfx:Drop("bomb:1")
			t.expect(trail.Enabled).toBe(false)
			t.expect(h.Vfx:GetStats().Carried).toBe(0)
			step(h, math.ceil((CFG.Trails.Grenade.Lifetime + 0.06) / DT))
			-- pooled, and the next carry reuses it
			h.Vfx:Carry("bomb:2", Vector3.zero, INK, "Canister")
			t.expect((trail.Attachment0 :: Attachment).Position.X * 2).toBeCloseTo(CFG.Trails.Canister.Width, 1e-4)
			-- a carry that is never dropped goes by itself
			step(h, 40)
			t.expect(h.Vfx:GetStats().Carried).toBe(0)
			h.Vfx:Destroy()
		end)

		t.it("shows a charge orb while it is refreshed every frame, sized by the charge", function()
			local h = new()
			h.Vfx:Orb("laser:a", Vector3.new(0, 3, 0), 0.5, INK)
			t.expect(h.Vfx:GetStats().Orbs).toBe(1)
			step(h)
			h.Vfx:Orb("laser:a", Vector3.new(0, 3, 0), 100, INK)
			local orb: BasePart? = nil
			for _, d in h.Holder:GetDescendants() do
				if d:IsA("BasePart") and d.Name == "InkOrb" then
					orb = d
				end
			end
			local scale = ((orb :: BasePart):FindFirstChildOfClass("SpecialMesh") :: SpecialMesh).Scale.X
			t.expect(scale).toBeLessThanOrEqual(CFG.Orb.MaxSize * (1 + CFG.Orb.Pulse) + 1e-6)
			step(h)
			step(h)
			t.expect(h.Vfx:GetStats().Orbs).toBe(0) -- not refreshed: gone
		end)

		t.it("throws a ring of globs outward along the ground", function()
			local h = new()
			t.expect(h.Vfx:Ring(Vector3.new(0, 1, 0), 20, INK)).toBe(true)
			local count = h.Vfx:GetStats().Blobs
			t.expect(count).toBe(math.max(4, math.floor(CFG.Ring.Count * CFG.Quality.High.CountScale + 0.5)))
			step(h, 2)
			local outward = 0
			for _, cframe in h.CFrames do
				local flat = Vector3.new(cframe.Position.X, 0, cframe.Position.Z)
				if flat.Magnitude > 0.5 then
					outward += 1
				end
			end
			t.expect(outward).toBe(count)
			h.Vfx:Destroy()
		end)
	end)

	t.describe("ink hooks of the grenade and the specials", function()
		local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
		local BombVisuals = require(Controllers.SubSpecialController.BombVisuals) :: any
		local SpecialVisuals = require(Controllers.SubSpecialController.SpecialVisuals) :: any
		-- the plane y = 0 as the world
		local world = {
			Raycast = function(origin: Vector3, displacement: Vector3): any
				local finish = origin + displacement
				if origin.Y >= 0 and finish.Y < 0 then
					local k = origin.Y / (origin.Y - finish.Y)
					return { Position = origin:Lerp(finish, k), Normal = Vector3.yAxis, Instance = nil, Fraction = k }
				end
				return nil
			end,
		}
		local function recorder(): ({ [string]: number }, any)
			local calls = { Carry = 0, Drop = 0, Drip = 0, Splat = 0, Ring = 0 }
			return calls, {
				Carry = function()
					calls.Carry += 1
				end,
				Drop = function()
					calls.Drop += 1
				end,
				Drip = function()
					calls.Drip += 1
				end,
				Splat = function()
					calls.Splat += 1
				end,
				Ring = function()
					calls.Ring += 1
				end,
			}
		end

		t.it("a thrown grenade trails ink, drips, splats on its bounces and drops its trail once it rests", function()
			local calls, effects = recorder()
			local folder = Instance.new("Folder")
			local bombs = BombVisuals.new(folder, world, effects)
			local now = 1000
			bombs:SpawnPredicted(1, "InkGrenade", Vector3.new(0, 5, 0), Vector3.new(0, 20, -45), INK, now)
			for _ = 1, 150 do
				now += DT
				bombs:Step(now, DT)
			end
			t.expect(calls.Carry).toBeGreaterThan(10)
			t.expect(calls.Drip).toBeGreaterThan(0)
			t.expect(calls.Splat).toBeGreaterThan(0)
			t.expect(calls.Drop).toBeGreaterThan(0)
			bombs:Destroy()
			folder:Destroy()
		end)

		t.it("the slam throws its ring; the tempest canister trails and drips until its cloud forms", function()
			local calls, effects = recorder()
			local folder = Instance.new("Folder")
			local specials = SpecialVisuals.new(folder, world, effects)
			local now = 1000
			specials:OnEvent({ Phase = "Impact", Position = Vector3.new(0, 1, 0), Data = { Radius = 20 }, ServerTime = now, CombatantId = 1, SpecialId = "TidalSlam" }, INK, now)
			t.expect(calls.Ring).toBe(1)
			specials:OnEvent({ Phase = "Throw", Position = Vector3.new(0, 4, 0), Data = { StormId = 7, Velocity = Vector3.new(0, 30, -40) }, ServerTime = now, CombatantId = 1, SpecialId = "InkTempest" }, INK, now)
			for _ = 1, 30 do
				now += DT
				specials:Step(now, DT)
			end
			t.expect(calls.Carry).toBe(30)
			t.expect(calls.Drip).toBeGreaterThan(0)
			specials:OnEvent({ Phase = "Cloud", Position = Vector3.new(0, 40, -30), Data = { StormId = 7, Direction = Vector3.new(0, 0, -1), Elapsed = 1 }, ServerTime = now, CombatantId = 1, SpecialId = "InkTempest" }, INK, now)
			t.expect(calls.Drop).toBe(1)
			specials:Step(now + DT, DT) -- the cloud's first frame (rain splats follow its own clock)
			specials:Destroy()
			folder:Destroy()
		end)

		t.it("still works without effects (the hooks are optional)", function()
			local folder = Instance.new("Folder")
			local bombs = BombVisuals.new(folder, world)
			bombs:SpawnPredicted(1, "InkGrenade", Vector3.new(0, 5, 0), Vector3.new(0, 20, -45), INK, 1000)
			bombs:Step(1000.1, 0.1)
			bombs:Destroy()
			local specials = SpecialVisuals.new(folder, world)
			specials:OnEvent({ Phase = "Impact", Position = Vector3.new(0, 1, 0), Data = { Radius = 20 }, ServerTime = 1000, CombatantId = 1, SpecialId = "TidalSlam" }, INK, 1000)
			specials:Step(1000.1, 0.1)
			specials:Destroy()
			folder:Destroy()
		end)
	end)

	t.describe("ShotVfx super jump (teleport)", function()
		t.it("has every Super Jump preset it names", function()
			local jump = CFG.SuperJump
			t.expect((CFG.Trails :: any)[jump.Trail]).never.toBeNil()
			t.expect((CFG.Trails :: any)[jump.SelfTrail]).never.toBeNil()
			t.expect(CFG.Trails.SuperJumpSelf.Width).toBeLessThan(CFG.Trails.SuperJump.Width)
			t.expect((CFG.Fields :: any)[jump.Field]).never.toBeNil()
			t.expect(CFG.DripStyles.JumpGoo).never.toBeNil()
			t.expect(jump.LandSize >= CFG.Impact.BigSize).toBe(true)
			for _, field in CFG.Fields :: { [string]: any } do
				for _, entry in field.Emitters do
					t.expect((CFG.Emitters :: any)[entry.Name]).never.toBeNil()
					t.expect(entry.Rate > 0).toBe(true)
				end
				for _, beam in field.Column.Beams do
					validPoints(t, beam.Transparency, "Column.Transparency")
				end
			end
			t.expect(CFG.Emitters.SwirlFlat.Orientation).toBe("VelocityPerpendicular") -- lies on the ground
			t.expect(CFG.Emitters.SwirlFlat.Texture).toBe(CFG.Emitters.Swirl.Texture)
		end)

		t.it("plays any set at a spot, +Y along the direction, within its range", function()
			local h = new({
				Camera = function(): Vector3?
					return Vector3.zero
				end,
			})
			local down = Vector3.new(0, -1, 0)
			t.expect(h.Vfx:PlaySet(Vector3.new(0, 30, 0), down, INK, "JumpTrail", 1, 400)).toBe(true)
			local list = slots(h)
			t.expect(#list).toBe(1)
			t.expect(emitterNames(list[1]).TrailDrops).never.toBeNil()
			t.expect(list[1].WorldCFrame.UpVector:Dot(down)).toBeCloseTo(1, 1e-5)
			-- the ripple: the flat swirl in the bank nearest its scale
			h.Vfx:PlaySet(Vector3.zero, Vector3.yAxis, INK, "JumpRipple", CFG.SuperJump.RippleScale)
			local ripple: ParticleEmitter? = nil
			for _, slot in slots(h) do
				ripple = ripple or emitterNames(slot).SwirlFlat
			end
			t.expect(ripple).never.toBeNil()
			local _, bucket = ShotVfx.bucketFor(CFG.SuperJump.RippleScale)
			local keypoints = (ripple :: ParticleEmitter).Size.Keypoints
			t.expect(keypoints[#keypoints].Value).toBeCloseTo(5.32519 * bucket, 1e-3)
			-- past the tier's distance only with a longer range
			local far = Vector3.new(0, 0, CFG.Quality.High.MaxDistance + 50)
			t.expect(h.Vfx:PlaySet(far, Vector3.yAxis, INK, "JumpRipple", 1)).toBe(false)
			t.expect(h.Vfx:PlaySet(far, Vector3.yAxis, INK, "JumpRipple", 1, CFG.SuperJump.Range)).toBe(true)
			t.expect(h.Vfx:PlaySet(Vector3.zero, Vector3.yAxis, INK, "NoSuchSet")).toBe(false)
			h.Vfx:Destroy()
		end)

		t.it("raises an ink column with rising drops while a field is refreshed, then fades and pools it", function()
			local h = new()
			local look = CFG.Fields.JumpMarker
			h.Vfx:Field("jumpmarker:7", Vector3.new(10, 2, 0), 6.4, INK, "JumpMarker")
			t.expect(h.Vfx:GetStats().Fields).toBe(1)
			local found: BasePart? = nil
			for _, d in h.Holder:GetDescendants() do
				if d:IsA("BasePart") and d.Name == "InkField" then
					found = d
				end
			end
			t.expect(found).never.toBeNil()
			local part = found :: BasePart
			t.expect(part.Position).toBe(Vector3.new(10, 2, 0))
			local emitters: { ParticleEmitter } = {}
			local beams: { Beam } = {}
			local points = 0
			for _, d in part:GetDescendants() do
				if d:IsA("ParticleEmitter") then
					table.insert(emitters, d)
				elseif d:IsA("Beam") then
					table.insert(beams, d)
				elseif d:IsA("Attachment") and string.sub(d.Name, 1, 10) == "FieldPoint" then
					points += 1
				end
			end
			t.expect(points).toBe(look.Points + 1)
			t.expect(#emitters).toBe((look.Points + 1) * #look.Emitters)
			t.expect(#beams).toBe(#look.Column.Beams)
			for _, emitter in emitters do
				t.expect(emitter.Enabled).toBe(true)
				t.expect(emitter.LockedToPart).toBe(false)
			end
			t.expect((part:FindFirstChild("FieldPoint0") :: Attachment):FindFirstChild("RiseDrops")).never.toBeNil()
			t.expect(((part:FindFirstChild("FieldPoint0") :: Attachment):FindFirstChild("RiseDrops") :: ParticleEmitter).Rate)
				.toBeCloseTo(look.Emitters[1].Rate * CFG.Quality.High.CountScale, 1e-4)
			t.expect((part:FindFirstChild("FieldPoint1") :: Attachment).Position.Magnitude).toBeCloseTo(6.4 * look.RingAt, 1e-4)
			for _, beam in beams do
				t.expect(beam.Enabled).toBe(true)
				t.expect(beam.FaceCamera).toBe(true)
			end
			-- refreshed every frame it stays, following its spot
			step(h)
			h.Vfx:Field("jumpmarker:7", Vector3.new(12, 2, 0), 6.4, INK, "JumpMarker")
			step(h)
			t.expect(h.Vfx:GetStats().Fields).toBe(1)
			t.expect(part.Position).toBe(Vector3.new(12, 2, 0))
			-- not refreshed: it stops emitting, the column fades, then the part pools
			step(h)
			t.expect(h.Vfx:GetStats().Fields).toBe(0)
			t.expect(emitters[1].Enabled).toBe(false)
			t.expect(beams[1].Enabled).toBe(true) -- fading
			step(h, math.ceil((look.Column.FadeTime + 0.02) / DT))
			t.expect(beams[1].Enabled).toBe(false)
			step(h, math.ceil(1.2 / DT))
			t.expect(part.Position.Y).toBeLessThan(-1000)
			-- the next field reuses it
			h.Vfx:Field("jumpmarker:8", Vector3.new(0, 2, 0), 6.4, INK, "JumpMarker")
			t.expect(part.Position).toBe(Vector3.new(0, 2, 0))
			t.expect(emitters[1].Enabled).toBe(true)
			h.Vfx:Clear()
			t.expect(h.Vfx:GetStats().Fields).toBe(0)
			t.expect(part.Position.Y).toBeLessThan(-1000)
			h.Vfx:Destroy()
			t.expect(part.Parent).toBeNil()
		end)

		t.it("drips goo off a super jumper in its own style", function()
			local h = new()
			local style = CFG.DripStyles.JumpGoo
			local width = CFG.SuperJump.GooWidth
			t.expect(h.Vfx:Drip(Vector3.new(0, 40, 0), Vector3.new(100, 0, 0), INK, width, "JumpGoo")).toBe(true)
			step(h)
			t.expect(#h.CFrames).toBe(1)
			-- it keeps Carry of the jumper's velocity (+- the jitter)
			t.expect(h.CFrames[1].Position.X).toBeCloseTo(100 * style.Carry * DT, style.Jitter * DT + 1e-3)
			local bit: SpecialMesh? = nil
			for _, d in h.Holder:GetDescendants() do
				if d:IsA("SpecialMesh") and d.Parent ~= nil and d.Parent.Name == "InkBit" then
					bit = d
				end
			end
			local size = (bit :: SpecialMesh).Scale.X
			t.expect(size >= style.Size[1] * width - 1e-4 and size <= style.Size[2] * width + 1e-4).toBe(true)
			-- it hangs longer than a round's drip
			step(h, math.ceil((CFG.Drip.Life[2] + 0.05) / DT))
			t.expect(h.Vfx:GetStats().Drips).toBe(1)
			step(h, math.ceil(style.Life[2] / DT))
			t.expect(h.Vfx:GetStats().Drips).toBe(0)
			-- an unknown style is a round's drip
			t.expect(h.Vfx:Drip(Vector3.new(0, 40, 0), Vector3.zero, INK, 0.7, "NoSuchStyle")).toBe(true)
			h.Vfx:Destroy()
		end)
	end)

	t.describe("ShotVfx for the rest of the game (VFX audit)", function()
		t.it("throws a spray of ink-mesh globs in a cone (death bursts)", function()
			local h = new()
			t.expect(h.Vfx:Globs(Vector3.new(0, 3, 0), Vector3.yAxis, INK, 6, 1.3, { 10, 20 }, 30)).toBe(6)
			t.expect(h.Vfx:GetStats().Blobs).toBe(6)
			step(h, 2)
			for _, cframe in h.CFrames do
				t.expect(cframe.Position.Y).toBeGreaterThan(3) -- thrown up
			end
			t.expect(h.Vfx:Globs(Vector3.new(0 / 0, 0, 0), Vector3.yAxis, INK, 3)).toBe(0)
			h.Vfx:Destroy()
		end)

		t.it("has the sets the FX recipes play, and ripples as wide as a slam", function()
			for _, name in { "Hit", "Sparks", "Drops", "Glint", "Shimmer", "Wake", "Sputter" } do
				t.expect((CFG.Sets :: any)[name]).never.toBeNil()
			end
			local h = new()
			t.expect(h.Vfx:PlaySet(Vector3.zero, Vector3.yAxis, INK, "JumpRipple", 20.8 * 2 / CFG.Slam.SwirlSpan)).toBe(true)
			local ripple: ParticleEmitter? = nil
			for _, slot in slots(h) do
				ripple = ripple or emitterNames(slot).SwirlFlat
			end
			local keypoints = (ripple :: ParticleEmitter).Size.Keypoints
			t.expect(keypoints[#keypoints].Value).toBeGreaterThan(30) -- ~ the slam's 41.6-stud blast
			-- impacts still stop at the 1.8 bank
			local _, biggest = ShotVfx.bucketFor(ShotVfx.scaleFor(1000))
			t.expect(biggest).toBe(1.8)
			h.Vfx:Destroy()
		end)

		t.it("the slam's shockwave is the swirl ripple and the tempest rains the pack's teardrops", function()
			local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
			local SpecialVisuals = require(Controllers.SubSpecialController.SpecialVisuals) :: any
			local sprays: { { any } } = {}
			local effects = {
				Carry = function() end,
				Drop = function() end,
				Drip = function() end,
				Splat = function() end,
				Ring = function() end,
				Spray = function(...: any)
					table.insert(sprays, table.pack(...))
				end,
			}
			local world = {
				Raycast = function(): any
					return nil
				end,
			}
			local folder = Instance.new("Folder")
			local specials = SpecialVisuals.new(folder, world, effects)
			specials:OnEvent({ Phase = "Impact", Position = Vector3.new(0, 1, 0), Data = { Radius = 20 }, ServerTime = 1000, CombatantId = 1, SpecialId = "TidalSlam" }, INK, 1000)
			t.expect(#sprays).toBe(1)
			t.expect(sprays[1][4]).toBe("JumpRipple")
			t.expect(sprays[1][5]).toBeCloseTo(40 / CFG.Slam.SwirlSpan, 1e-6)
			t.expect(folder:FindFirstChild("SlamShockwave", true)).toBeNil()
			specials:OnEvent({ Phase = "Cloud", Position = Vector3.new(0, 40, -30), Data = { StormId = 3, Direction = Vector3.new(0, 0, -1), Elapsed = 1 }, ServerTime = 1000, CombatantId = 1, SpecialId = "InkTempest" }, INK, 1000)
			local rain = folder:FindFirstChild("RainStreaks", true) :: ParticleEmitter
			t.expect(rain).never.toBeNil()
			t.expect(rain.Texture).toBe(CFG.Emitters.RainDrops.Texture)
			t.expect(rain.Orientation).toBe(Enum.ParticleOrientation.VelocityParallel)
			specials:Destroy()
			-- without Spray the old shockwave ring stays
			local plain = SpecialVisuals.new(folder, world)
			plain:OnEvent({ Phase = "Impact", Position = Vector3.new(0, 1, 0), Data = { Radius = 20 }, ServerTime = 1000, CombatantId = 1, SpecialId = "TidalSlam" }, INK, 1000)
			t.expect(folder:FindFirstChild("SlamShockwave", true)).never.toBeNil()
			plain:Destroy()
			folder:Destroy()
		end)
	end)

	t.describe("ShotVfx paint match (2026-10-09)", function()
		local function toLinear(v: number): number
			return if v <= 0.04045 then v / 12.92 else ((v + 0.055) / 1.055) ^ 2.4
		end

		t.it("tints every team ink so that tint x Scale = Gain x ink + Lift in linear light", function()
			local paint = CFG.PaintLook
			for _, hex in { "ff8a14", "2f5bff", "ff3f9e", "18d48c", "f2e312", "8a3cff", "10d2e6", "ff4150", "a6f01a", "e02cd8" } do
				local ink = Color3.fromHex(hex)
				local tint = ShotVfx.paintTint(ink)
				local inkChannels = { ink.R, ink.G, ink.B }
				local tintChannels = { tint.R, tint.G, tint.B }
				for index = 1, 3 do
					t.expect(tintChannels[index] <= 1 and tintChannels[index] >= 0).toBe(true)
					local want = toLinear(inkChannels[index]) * paint.Gain[index] + paint.Lift[index]
					t.expect(toLinear(tintChannels[index]) * paint.Scale).toBeCloseTo(want, 1e-3)
				end
			end
			-- the sky lifts blue most, so a blue ink's paint is bluer than the ink, never whiter
			local blue = ShotVfx.paintTint(Color3.fromHex("2f5bff"))
			t.expect(blue.B).toBeGreaterThan(blue.G)
			t.expect(blue.G).toBeGreaterThan(blue.R)
		end)

		t.it("draws particles, round trails and ribbons in the paint tint, unlit, at Brightness x Scale", function()
			local h = new()
			h.Vfx:Impact(Vector3.zero, Vector3.yAxis, INK, 3.4, false)
			local splat = emitterNames(slots(h)[1]).SplatFlat
			t.expect(splat.Brightness).toBeCloseTo(CFG.Emitters.SplatFlat.Brightness * CFG.PaintLook.Scale, 1e-4)
			local tint = ShotVfx.paintTint(INK)
			local first = splat.Color.Keypoints[1].Value
			t.expect(first.R).toBeCloseTo(tint.R, 1e-3)
			t.expect(first.G).toBeCloseTo(tint.G, 1e-3)
			t.expect(first.B).toBeCloseTo(tint.B, 1e-3)
			local part = roundPart(h)
			h.Vfx:PrepareRound(part, 0.6, INK)
			local trail = part:FindFirstChild("InkTrail") :: Trail
			t.expect(trail.Brightness).toBeCloseTo(CFG.Trail.Brightness * CFG.PaintLook.Scale, 1e-4)
			t.expect(trail.LightInfluence).toBe(0)
			t.expect(trail.LightEmission).toBe(0)
			t.expect(trail.Color.Keypoints[1].Value.G).toBeCloseTo(tint.G, 1e-3)
			h.Vfx:Beam(Vector3.zero, Vector3.new(0, 0, -20), INK, 0.3)
			local ribbon: Beam? = nil
			for _, d in h.Holder:GetDescendants() do
				if d:IsA("Beam") and d.Name == "InkBeam" then
					ribbon = d
				end
			end
			t.expect((ribbon :: Beam).Brightness).toBeCloseTo(CFG.Beam.Brightness * CFG.PaintLook.Scale, 1e-4)
			t.expect((ribbon :: Beam).LightInfluence).toBe(0)
			h.Vfx:Destroy()
		end)
	end)

	t.describe("ShotVfx squid mode (2026-10-08)", function()
		t.it("has the squid sets: the pack's swirl ring in a pale sheen of the paint, and bubble rings", function()
			t.expect(CFG.Sets.DiveRipple[1]).toBe("SwirlSheen")
			t.expect(CFG.Sets.Bubbles[1]).toBe("InkBubbles")
			local sheen, swirl = CFG.Emitters.SwirlSheen, CFG.Emitters.SwirlFlat
			-- the pack's swirl ring, verbatim apart from the sheen
			t.expect(sheen.Texture).toBe(swirl.Texture)
			t.expect(sheen.Lifetime[1]).toBe(swirl.Lifetime[1])
			for index, point in swirl.Size do
				t.expect(sheen.Size[index][2]).toBe(point[2])
			end
			for index, point in swirl.Transparency do
				t.expect(sheen.Transparency[index][2]).toBe(point[2])
			end
			t.expect(sheen.Orientation).toBe("VelocityPerpendicular")
			t.expect(CFG.Emitters.InkBubbles.Texture).toBe(swirl.Texture)
			local h = new()
			t.expect(h.Vfx:PlaySet(Vector3.zero, Vector3.yAxis, INK, "DiveRipple", 0.62)).toBe(true)
			t.expect(h.Vfx:PlaySet(Vector3.zero, Vector3.yAxis, INK, "JumpRipple", 0.62)).toBe(true)
			local ring: ParticleEmitter? = nil
			local plain: ParticleEmitter? = nil
			for _, slot in slots(h) do
				local emitters = emitterNames(slot)
				ring = ring or emitters.SwirlSheen
				plain = plain or emitters.SwirlFlat
			end
			local tint = ShotVfx.paintTint(INK)
			local pale = (ring :: ParticleEmitter).Color.Keypoints[1].Value
			local want = tint:Lerp(Color3.new(1, 1, 1), sheen.Sheen :: number)
			t.expect(pale.R).toBeCloseTo(want.R, 1e-3)
			t.expect(pale.G).toBeCloseTo(want.G, 1e-3)
			t.expect(pale.B).toBeCloseTo(want.B, 1e-3)
			t.expect(pale.B).toBeGreaterThan(tint.B) -- paler than the paint
			-- emitters without a sheen keep the paint tint
			t.expect((plain :: ParticleEmitter).Color.Keypoints[1].Value.G).toBeCloseTo(tint.G, 1e-3)
			h.Vfx:Destroy()
		end)

		t.it("globs that land burst out of a floor or a wall and end where they fall back into it", function()
			local h = new()
			t.expect(h.Vfx:Globs(Vector3.zero, Vector3.yAxis, INK, 12, 1.3, { 10, 16 }, 50, true)).toBe(12)
			local rose = false
			for _ = 1, 40 do
				step(h)
				for _, cframe in h.CFrames do
					t.expect(cframe.Position.Y).toBeGreaterThan(-0.3) -- never under the floor they came out of
					rose = rose or cframe.Position.Y > 0.3
				end
			end
			t.expect(rose).toBe(true)
			t.expect(h.Vfx:GetStats().Blobs).toBe(0)
			-- a wall swimmer's: out of the wall (normal +X), never behind it
			t.expect(h.Vfx:Globs(Vector3.new(5, 4, 0), Vector3.xAxis, INK, 12, 1.3, { 8, 15 }, 70, true)).toBe(12)
			for _ = 1, 40 do
				step(h)
				for _, cframe in h.CFrames do
					t.expect(cframe.Position.X).toBeGreaterThan(4.7)
				end
			end
			h.Vfx:Destroy()
		end)
	end)

	t.describe("ShotVfx goo bursts (death goo, 2026-10-09)", function()
		local GOO = CFG.GooBursts.Death
		local ALT = Color3.fromHex("#2f5bff")

		-- The rendered goo bits (not parked under the map): their positions and round sizes.
		local function gooBits(h: Harness): { { Position: Vector3, Size: number, Color: Color3 } }
			local list = {}
			for index, part in h.Parts do
				local cframe = h.CFrames[index]
				if part.Name == "InkBit" and cframe.Position.Y > -1000 then
					local mesh = part:FindFirstChildOfClass("SpecialMesh") :: SpecialMesh
					table.insert(list, { Position = cframe.Position, Size = mesh.Scale.X, Color = part.Color })
				end
			end
			return list
		end

		t.it("has the death preset, its goo trail and drip style, and tiers that only grow", function()
			t.expect(GOO).never.toBeNil()
			t.expect((CFG.Trails :: any)[GOO.Trail]).never.toBeNil()
			t.expect((CFG.DripStyles :: any)[GOO.Drip]).never.toBeNil()
			t.expect(GOO.BeadSpeed[1] < GOO.BeadSpeed[2]).toBe(true)
			t.expect(GOO.BeadSize[1] > GOO.BeadSize[2]).toBe(true) -- big next to the head, small near the body
			local low, medium, high = CFG.Quality.Low.Goo, CFG.Quality.Medium.Goo, CFG.Quality.High.Goo
			for _, key in { "StrandScale", "BeadScale", "MaxLive", "MaxBursts" } do
				t.expect((medium :: any)[key] >= (low :: any)[key]).toBe(true)
				t.expect((high :: any)[key] >= (medium :: any)[key]).toBe(true)
			end
		end)

		t.it("spreads strings evenly over the cap around the surface and turns them off the camera's way", function()
			local up = Vector3.yAxis
			local cosCone = math.cos(math.rad(GOO.Cone))
			for index = 1, 12 do
				local direction = ShotVfx.gooDirection(up, GOO.Cone, index, 12, 0.7)
				t.expect(direction.Magnitude).toBeCloseTo(1, 1e-4)
				t.expect(direction:Dot(up) >= cosCone - 1e-4).toBe(true)
			end
			-- no axis: the whole sphere (some go down)
			local lowest = 1
			for index = 1, 12 do
				lowest = math.min(lowest, ShotVfx.gooDirection(nil, GOO.Cone, index, 12, 0).Y)
			end
			t.expect(lowest).toBeLessThan(-0.5)
			local toward = Vector3.new(0, 0, 1)
			local turned = ShotVfx.awayFrom(Vector3.new(0.1, 0, 1).Unit, toward, 35)
			t.expect(turned:Dot(toward)).toBeCloseTo(math.cos(math.rad(35)), 1e-3)
			local clear = Vector3.new(1, 0, 0)
			t.expect(ShotVfx.awayFrom(clear, toward, 35)).toBe(clear)
		end)

		t.it("bursts strings of beads that stretch out behind their heads, slow, hang and go", function()
			local h = new()
			t.expect(h.Vfx:GooBurst(Vector3.new(0, 3, 0), Vector3.yAxis, INK, nil, "Death")).toBe(GOO.Strands)
			t.expect(h.Vfx:GetStats().Goo).toBe(GOO.Strands * (GOO.Beads + 1))
			step(h, 15) -- 0.25 s
			local bits = gooBits(h)
			table.sort(bits, function(a, b)
				return (a.Position - Vector3.new(0, 3, 0)).Magnitude > (b.Position - Vector3.new(0, 3, 0)).Magnitude
			end)
			local farSize, nearSize = 0, 0
			for index = 1, GOO.Strands do
				farSize += bits[index].Size
				nearSize += bits[#bits + 1 - index].Size
			end
			t.expect(farSize).toBeGreaterThan(nearSize) -- the heads (big) lead, the small beads trail near the body
			local reachEarly = (bits[1].Position - Vector3.new(0, 3, 0)).Magnitude
			step(h, 21) -- 0.6 s
			local later = gooBits(h)
			local reachLate = 0
			for _, bit in later do
				reachLate = math.max(reachLate, (bit.Position - Vector3.new(0, 3, 0)).Magnitude)
			end
			t.expect(reachLate).toBeGreaterThan(reachEarly)
			t.expect(reachLate).toBeLessThan(reachEarly * 1.8) -- drag: without it 2.4x as far
			step(h, 40) -- 1.25 s
			t.expect(h.Vfx:GetStats().Goo).toBe(0)
			t.expect(h.Vfx:GetStats().Carried).toBe(0) -- every head's trail was dropped
			h.Vfx:Destroy()
		end)

		t.it("trails ride the heads and drip goo on High; Low draws fewer, shorter strings without either", function()
			local h = new()
			local before = h.Vfx:GetStats().DripsSpawned
			h.Vfx:GooBurst(Vector3.new(0, 3, 0), Vector3.yAxis, INK, nil, "Death")
			step(h, 1)
			t.expect(h.Vfx:GetStats().Carried).toBe(GOO.Strands)
			step(h, 20)
			t.expect(h.Vfx:GetStats().DripsSpawned).toBeGreaterThan(before)
			h.Vfx:Destroy()
			local low = new({ Tier = "Low" })
			local tier = CFG.Quality.Low.Goo
			local strands = math.max(1, math.floor(GOO.Strands * tier.StrandScale + 0.5))
			local beads = math.floor(GOO.Beads * tier.BeadScale + 0.5)
			t.expect(low.Vfx:GooBurst(Vector3.new(0, 3, 0), Vector3.yAxis, INK, nil, "Death")).toBe(strands)
			t.expect(low.Vfx:GetStats().Goo).toBe(strands * (beads + 1))
			step(low, 1)
			t.expect(low.Vfx:GetStats().Carried).toBe(0)
			low.Vfx:Destroy()
		end)

		t.it("draws a third of the strings in the second ink, ends them on the floor or back in a wall", function()
			-- Medium: no goo drips (they'd count as bits in the head's ink)
			local h = new({
				Tier = "Medium",
				Ground = function(origin: Vector3, displacement: Vector3): Vector3?
					return if origin.Y > 0 and origin.Y + displacement.Y < 0 then Vector3.new(origin.X, 0, origin.Z) else nil
				end,
			})
			local tier = CFG.Quality.Medium.Goo
			local strands = math.max(1, math.floor(GOO.Strands * tier.StrandScale + 0.5))
			local beads = math.floor(GOO.Beads * tier.BeadScale + 0.5)
			t.expect(h.Vfx:GooBurst(Vector3.new(0, 3, 0), Vector3.yAxis, INK, ALT, "Death")).toBe(strands)
			local altBits = 0
			step(h, 1)
			for _, bit in gooBits(h) do
				if bit.Color == ALT then
					altBits += 1
				end
			end
			local altEvery = math.floor(1 / GOO.AltShare + 0.5)
			t.expect(altBits).toBe(math.floor(strands / altEvery) * (beads + 1))
			for _ = 1, 60 do
				step(h)
				for _, bit in gooBits(h) do
					t.expect(bit.Position.Y).toBeGreaterThan(-0.05) -- nothing under the floor
				end
			end
			h.Vfx:Clear()
			h.Vfx:GooBurst(Vector3.new(5, 4, 0), Vector3.xAxis, INK, nil, "Death")
			for _ = 1, 40 do
				step(h)
				for _, bit in gooBits(h) do
					t.expect(bit.Position.X).toBeGreaterThan(4.9) -- out of the wall, never behind it
				end
			end
			h.Vfx:Destroy()
		end)

		t.it("thins far or crowded bursts, draws none past its range, and keeps the victim's lens clear", function()
			local cameraAt = Vector3.new(0, 3, 100)
			local h = new({
				Camera = function(): Vector3?
					return cameraAt
				end,
			})
			local half = math.max(1, math.floor(GOO.Strands * GOO.Lod.ThinShare + 0.5))
			t.expect(h.Vfx:GooBurst(Vector3.new(0, 3, 0), Vector3.yAxis, INK, nil, "Death")).toBe(half)
			step(h, 1)
			t.expect(h.Vfx:GetStats().Carried).toBe(0) -- thin: no trails
			t.expect(h.Vfx:GooBurst(Vector3.new(0, 3, -200), Vector3.yAxis, INK, nil, "Death")).toBe(0)
			-- (the far, thin burst still showing doesn't count toward MaxBursts: only full ones do)
			cameraAt = Vector3.new(0, 3, 12)
			for _ = 1, CFG.Quality.High.Goo.MaxBursts do
				t.expect(h.Vfx:GooBurst(Vector3.new(0, 3, 0), Vector3.yAxis, INK, nil, "Death")).toBe(GOO.Strands)
			end
			t.expect(h.Vfx:GooBurst(Vector3.new(0, 3, 0), Vector3.yAxis, INK, nil, "Death")).toBe(half)
			h.Vfx:Destroy()
			-- the victim's own view: no string flies at the camera, nothing is drawn right at the lens (Medium: no goo
			-- drips, which fall without being turned)
			local lens = new({
				Tier = "Medium",
				Camera = function(): Vector3?
					return cameraAt
				end,
			})
			lens.Vfx:GooBurst(Vector3.new(0, 3, 0), Vector3.yAxis, INK, nil, "Death", 1, true)
			local toCamera = (cameraAt - Vector3.new(0, 3, 0)).Unit
			for frame = 1, 30 do
				step(lens)
				for _, bit in gooBits(lens) do
					local offset = bit.Position - Vector3.new(0, 3, 0)
					if frame <= 10 and offset.Magnitude > 2 then
						-- turned off the camera's way (the beads' jitter and the first droop allowed)
						t.expect(offset.Unit:Dot(toCamera)).toBeLessThan(math.cos(math.rad(GOO.CameraSafe.Angle - 15)))
					end
					t.expect((bit.Position - cameraAt).Magnitude >= GOO.CameraSafe.Near).toBe(true)
				end
			end
			lens.Vfx:Clear()
			t.expect(lens.Vfx:GetStats().Goo).toBe(0)
			lens.Vfx:Destroy()
		end)
	end)

	t.describe("ShotVfx muzzle shot (2026-10-11)", function()
		-- a gun held at `cframe`: its Grip part with the barrel tip (the puppet's Muzzle attachment) 2 studs ahead
		local function gun(h: Harness, cframe: CFrame): (BasePart, Attachment)
			local grip = Instance.new("Part")
			grip.Anchored = true
			grip.CFrame = cframe
			grip.Parent = h.Holder
			local muzzle = Instance.new("Attachment")
			muzzle.Name = "Muzzle"
			muzzle.Position = Vector3.new(0, 0.5, -2)
			muzzle.Parent = grip
			return grip, muzzle
		end
		local function rigs(h: Harness): { BasePart }
			local list = {}
			for _, child in h.Holder:GetChildren() do
				if child:IsA("BasePart") and child.Name == "InkMuzzleRig" then
					table.insert(list, child)
				end
			end
			return list
		end
		local function lastSize(emitter: ParticleEmitter): number
			local points = emitter.Size.Keypoints
			return points[#points].Value
		end
		local FORWARD = Vector3.new(0, 0, -1)

		t.it("has its emitters, drip style and a muzzle-shot entry in every tier", function()
			for _, name in CFG.Sets.MuzzleShot do
				t.expect((CFG.Emitters :: any)[name]).never.toBeNil()
			end
			t.expect(CFG.Emitters.MuzzleFlash.Texture).toBe(SPLAT) -- the impact's splat flipbook
			t.expect(CFG.Emitters.MuzzleSpikes.Texture).toBe(CFG.Emitters.PuddleDrops.Texture) -- its teardrops
			t.expect(CFG.Emitters.MuzzleRing.Texture).toBe(CFG.Emitters.Swirl.Texture) -- the burst's swirl ring
			t.expect((CFG.DripStyles :: any).Muzzle).never.toBeNil()
			local low, medium, high = CFG.Quality.Low.MuzzleShot, CFG.Quality.Medium.MuzzleShot, CFG.Quality.High.MuzzleShot
			for _, tier in { low, medium, high } do
				t.expect(type(tier.Spikes)).toBe("boolean")
				t.expect(type(tier.Ring)).toBe("boolean")
				t.expect(type(tier.Streak)).toBe("boolean")
				t.expect(tier.Dribble >= 0 and tier.Dribble <= 1).toBe(true)
			end
			t.expect(medium.Dribble >= low.Dribble and high.Dribble >= medium.Dribble).toBe(true)
			local longest = 0
			for _, name in CFG.Sets.MuzzleShot do
				longest = math.max(longest, (CFG.Emitters :: any)[name].Lifetime[2])
			end
			t.expect(CFG.MuzzleShot.Hold > longest).toBe(true) -- a rig outlives its particles and streak
			t.expect(CFG.MuzzleShot.Hold > CFG.MuzzleShot.Streak.Life).toBe(true)
		end)

		t.it("plays on the barrel: a rig with the flash, spikes and ring riding the gun, a streak to the shot's path", function()
			local h = new()
			local grip, muzzle = gun(h, CFrame.new(10, 4, 0))
			local origin = Vector3.new(10.2, 4.8, -1) -- the gameplay muzzle, off the visible tip (10, 4.5, -2)
			local emitted = h.Vfx:GetStats().Emitted
			t.expect(h.Vfx:MuzzleShot(muzzle, origin, FORWARD, INK, 1, false)).toBe(true)
			local list = rigs(h)
			t.expect(#list).toBe(1)
			local rig = list[1]
			t.expect((rig.Position - muzzle.WorldPosition).Magnitude).toBeCloseTo(0, 1e-4)
			-- +Y = the ink's way out: forward, bending toward the shot's path (above the tip here)
			local up = rig.CFrame.UpVector
			t.expect(up:Dot(FORWARD) > 0.9).toBe(true)
			t.expect(up.Y > 0).toBe(true)
			local flash = rig:FindFirstChild("Flash") :: Attachment
			local emitters = emitterNames(flash)
			for _, name in CFG.Sets.MuzzleShot do
				t.expect(emitters[name]).never.toBeNil()
				t.expect(emitters[name].LockedToPart).toBe(true)
			end
			local tint = ShotVfx.paintTint(INK)
			local first = emitters.MuzzleFlash.Color.Keypoints[1].Value
			t.expect(first.R).toBeCloseTo(tint.R, 1e-3)
			t.expect(first.G).toBeCloseTo(tint.G, 1e-3)
			t.expect(first.B).toBeCloseTo(tint.B, 1e-3)
			t.expect(lastSize(emitters.MuzzleFlash)).toBeCloseTo(1.1, 1e-4) -- a rifle's flash at scale 1
			t.expect(h.Vfx:GetStats().Emitted - emitted).toBe(1 + CFG.Emitters.MuzzleSpikes.EmitCount + 1)
			local streak = rig:FindFirstChild("InkStreak") :: Beam
			t.expect(streak.Enabled).toBe(true)
			t.expect(streak.Width0).toBeCloseTo(CFG.MuzzleShot.Streak.Width, 1e-4)
			local finish = (streak.Attachment1 :: Attachment).WorldPosition
			-- the streak reaches the shot's line Reach studs past the tip
			local along = origin + FORWARD * ((finish - origin):Dot(FORWARD))
			t.expect((finish - along).Magnitude).toBeCloseTo(0, 1e-3)
			t.expect((muzzle.WorldPosition - finish):Dot(FORWARD)).toBeCloseTo(-CFG.MuzzleShot.Streak.Reach, 1e-3)
			local stats = h.Vfx:GetStats()
			t.expect(stats.MuzzleShots).toBe(1)
			t.expect(stats.MuzzleRigs).toBe(1)
			t.expect(stats.Blobs).toBe(CFG.MuzzleShot.Globs)
			-- the gun moves and turns: the rig rides it, its ink still leaving the barrel the same way
			grip.CFrame = CFrame.new(14, 5, 3) * CFrame.Angles(0, math.rad(90), 0)
			step(h)
			local index = table.find(h.Parts, rig)
			t.expect(index).never.toBeNil()
			local moved = h.CFrames[index :: number]
			t.expect((moved.Position - muzzle.WorldPosition).Magnitude).toBeCloseTo(0, 1e-4)
			t.expect(moved.UpVector:Dot(grip.CFrame:VectorToWorldSpace(Vector3.new(0, 0, -1))) > 0.9).toBe(true)
			-- the streak thins and fades, then the rig lets go of the barrel and pools
			step(h, math.ceil(CFG.MuzzleShot.Streak.Life / DT) + 1)
			t.expect(streak.Enabled).toBe(false)
			step(h, math.ceil(CFG.MuzzleShot.Hold / DT))
			t.expect(h.Vfx:GetStats().MuzzleRigs).toBe(0)
			t.expect(table.find(h.Parts, rig)).toBeNil()
			-- the next shot of the same ink and size takes the pooled rig back
			t.expect(h.Vfx:MuzzleShot(muzzle, muzzle.WorldPosition, FORWARD, INK, 1, false)).toBe(true)
			t.expect(#rigs(h)).toBe(1)
			h.Vfx:Destroy()
		end)

		t.it("sits on a known gun's measured tip, leaving along its yawed barrel (Grip.Muzzle is beside the tip)", function()
			local h = new()
			local model = Instance.new("Model")
			model.Name = "InkAK"
			model.Parent = h.Holder
			local grip = Instance.new("Part")
			grip.Name = "Grip"
			grip.Anchored = true
			grip.CFrame = CFrame.new(0, 4, 0) * CFrame.Angles(0, math.rad(30), 0)
			grip.Parent = model
			local muzzle = Instance.new("Attachment")
			muzzle.Name = "Muzzle"
			muzzle.Position = Vector3.new(0, 0.507, -2.082) -- the model's own, 0.37 studs beside the tip
			muzzle.Parent = grip
			local part, tip, way = ShotVfx.barrelTip(muzzle)
			t.expect(part).toBe(grip)
			t.expect((tip - CFG.MuzzleShot.Tips.InkAK).Magnitude).toBeCloseTo(0, 1e-6)
			t.expect(way).never.toBeNil()
			local barrel = grip.CFrame:VectorToWorldSpace(way :: Vector3)
			-- the barrel leaves GunYaw off the grip's -Z, toward its -X side
			t.expect(math.deg(math.acos(math.clamp(barrel:Dot(grip.CFrame.LookVector), -1, 1)))).toBeCloseTo(16, 1e-3)
			t.expect(barrel:Dot(grip.CFrame.RightVector) < 0).toBe(true)
			t.expect(h.Vfx:MuzzleShot(muzzle, muzzle.WorldPosition, barrel, INK, 1, false)).toBe(true)
			local rig = rigs(h)[1]
			t.expect((rig.Position - grip.CFrame:PointToWorldSpace(CFG.MuzzleShot.Tips.InkAK)).Magnitude).toBeCloseTo(0, 1e-4)
			t.expect(rig.CFrame.UpVector:Dot(barrel)).toBeCloseTo(1, 1e-4)
			-- it rides the grip as the gun turns
			grip.CFrame = CFrame.new(3, 5, 1) * CFrame.Angles(0.2, -0.5, 0)
			step(h)
			local index = table.find(h.Parts, rig)
			t.expect(index).never.toBeNil()
			local moved = h.CFrames[index :: number]
			t.expect((moved.Position - grip.CFrame:PointToWorldSpace(CFG.MuzzleShot.Tips.InkAK)).Magnitude).toBeCloseTo(0, 1e-4)
			t.expect(moved.UpVector:Dot(grip.CFrame:VectorToWorldSpace(way :: Vector3))).toBeCloseTo(1, 1e-4)
			-- a gun not listed (or a placeholder barrel): the attachment itself, no barrel way
			local _, plain = gun(h, CFrame.new(10, 4, 0))
			local _, at, none = ShotVfx.barrelTip(plain)
			t.expect((at - plain.Position).Magnitude).toBeCloseTo(0, 1e-6)
			t.expect(none).toBeNil()
			for _, id in { "InkAK", "InkBurstRifle", "InkShotgun", "InkSniper", "InkRPG", "InkPistol" } do
				t.expect((CFG.MuzzleShot.Tips :: any)[id]).never.toBeNil()
			end
			h.Vfx:Destroy()
		end)

		t.it("is bigger for pellets and big guns, smaller right under the camera, and falls back off its barrel", function()
			local camera = Vector3.new(0, 4.5, 30)
			local h = new({
				Camera = function(): Vector3
					return camera
				end,
			})
			local _, rifle = gun(h, CFrame.new(0, 4, 0))
			local _, shotgun = gun(h, CFrame.new(6, 4, 0))
			local _, sniper = gun(h, CFrame.new(12, 4, 0))
			h.Vfx:MuzzleShot(rifle, rifle.WorldPosition, FORWARD, INK, 1, false)
			h.Vfx:MuzzleShot(shotgun, shotgun.WorldPosition, FORWARD, INK, 8, false)
			h.Vfx:MuzzleShot(sniper, sniper.WorldPosition, FORWARD, INK, 1, true)
			local sizes = {}
			for _, rig in rigs(h) do
				local flash = rig:FindFirstChild("Flash") :: Attachment
				sizes[math.floor(rig.Position.X + 0.5)] = lastSize(emitterNames(flash).MuzzleFlash)
			end
			t.expect(sizes[0]).toBeCloseTo(1.1, 1e-4)
			t.expect(sizes[6]).toBeCloseTo(1.1 * CFG.MuzzleShot.MaxScale, 1e-4) -- 8 pellets: 1 + 7 x 0.06, capped
			t.expect(sizes[12]).toBeCloseTo(1.1 * CFG.MuzzleShot.Big, 1e-4)
			-- globs: the rifle's, the blast's (+1 per 3 extra pellets), the big gun's
			t.expect(h.Vfx:GetStats().Blobs).toBe(CFG.MuzzleShot.Globs + (CFG.MuzzleShot.Globs + 2) + CFG.MuzzleShot.BigGlobs)
			-- first person: the view gun's tip a few studs from the camera
			camera = rifle.WorldPosition + Vector3.new(0.8, 1, 3)
			h.Vfx:MuzzleShot(rifle, rifle.WorldPosition, FORWARD, INK, 1, false)
			local near: BasePart? = nil
			for _, rig in rigs(h) do
				if (rig.Position - rifle.WorldPosition).Magnitude < 0.01 then
					near = rig
				end
			end
			t.expect(near).never.toBeNil()
			local nearFlash = (near :: BasePart):FindFirstChild("Flash") :: Attachment
			t.expect(lastSize(emitterNames(nearFlash).MuzzleFlash)).toBeCloseTo(1.1 * CFG.MuzzleShot.Near.Scale, 1e-4)
			-- not this shot's barrel: too far from where it left, or gone; the caller splashes instead
			t.expect(h.Vfx:MuzzleShot(rifle, rifle.WorldPosition + Vector3.new(0, 0, CFG.MuzzleShot.MaxGap + 1), FORWARD, INK, 1, false)).toBe(false)
			local _, lost = gun(h, CFrame.new(30, 4, 0))
			lost.Parent = nil
			t.expect(h.Vfx:MuzzleShot(lost, lost.WorldPosition, FORWARD, INK, 1, false)).toBe(false)
			t.expect(h.Vfx:MuzzleShot(rifle, rifle.WorldPosition, Vector3.zero, INK, 1, false)).toBe(false)
			-- too far from the camera to see: handled (no splash), nothing drawn
			camera = Vector3.new(0, 0, 5000)
			local before = h.Vfx:GetStats().MuzzleShots
			t.expect(h.Vfx:MuzzleShot(rifle, rifle.WorldPosition, FORWARD, INK, 1, false)).toBe(true)
			t.expect(h.Vfx:GetStats().MuzzleShots).toBe(before)
			h.Vfx:Destroy()
		end)

		t.it("follows the time scale and texture fallbacks, stays put when its gun goes, flashes only over budget", function()
			local h = new()
			local grip, barrel = gun(h, CFrame.new(0, 4, 0))
			h.Vfx:MuzzleShot(barrel, barrel.WorldPosition, FORWARD, INK, 1, false)
			local rig = rigs(h)[1]
			local emitters = emitterNames(rig:FindFirstChild("Flash") :: Attachment)
			h.Vfx:SetTimeScale(0)
			t.expect(emitters.MuzzleRing.TimeScale).toBe(0)
			h.Vfx:SetTimeScale(1)
			t.expect(emitters.MuzzleRing.TimeScale).toBe(1)
			h.Vfx:SetTextureOk(SPLAT, false)
			t.expect(emitters.MuzzleFlash.Texture).toBe(CFG.Fallbacks[SPLAT].Texture)
			h.Vfx:SetTextureOk(SPLAT, true)
			t.expect(emitters.MuzzleFlash.Texture).toBe(SPLAT)
			-- the gun goes mid-flash: the rig stays where it was, then pools
			local at = rig.Position
			grip:Destroy()
			step(h)
			t.expect(table.find(h.Parts, rig)).toBeNil()
			t.expect((rig.Position - at).Magnitude).toBeCloseTo(0, 1e-4)
			step(h, math.ceil(CFG.MuzzleShot.Hold / DT))
			t.expect(h.Vfx:GetStats().MuzzleRigs).toBe(0)
			-- a frame of more shots than the tier's impact budget: the extra ones draw only their flash
			step(h)
			local budget = CFG.Quality.High.MaxImpactsPerFrame
			local emitted = h.Vfx:GetStats().Emitted
			local blobs = h.Vfx:GetStats().BlobsSpawned
			for index = 1, budget + 3 do
				local _, other = gun(h, CFrame.new(index * 3, 4, 10))
				h.Vfx:MuzzleShot(other, other.WorldPosition, FORWARD, INK, 1, false)
			end
			local full = 1 + CFG.Emitters.MuzzleSpikes.EmitCount + 1
			t.expect(h.Vfx:GetStats().Emitted - emitted).toBe(budget * full + 3)
			t.expect(h.Vfx:GetStats().BlobsSpawned - blobs).toBe(budget * CFG.MuzzleShot.Globs)
			h.Vfx:Destroy()
		end)

		t.it("keeps one rig per barrel, thins on Low, drips off the barrel now and then, and cleans up", function()
			local high = new({ Tier = "High", Random = Random.new(11) })
			local _, barrel = gun(high, CFrame.new(0, 4, 0))
			for _ = 1, 40 do
				high.Vfx:MuzzleShot(barrel, barrel.WorldPosition, FORWARD, INK, 1, false)
				step(high, math.ceil(CFG.MuzzleShot.DribbleEvery / DT) + 1)
			end
			t.expect(#rigs(high)).toBe(1) -- the same barrel, the same rig
			local dribbles = high.Vfx:GetStats().DripsSpawned
			t.expect(dribbles > 0 and dribbles < 40).toBe(true) -- a chance per shot (the tier's Dribble)
			-- rapid fire: at most one drip per DribbleEvery
			local before = high.Vfx:GetStats().DripsSpawned
			for _ = 1, 30 do
				high.Vfx:MuzzleShot(barrel, barrel.WorldPosition, FORWARD, INK, 1, false)
				step(high, 1)
			end
			t.expect(high.Vfx:GetStats().DripsSpawned - before <= math.ceil(30 * DT / CFG.MuzzleShot.DribbleEvery) + 1).toBe(true)
			-- past MaxRigs barrels, the least recently fired gives its rig up
			for index = 1, CFG.MuzzleShot.MaxRigs + 3 do
				local _, other = gun(high, CFrame.new(index * 4, 4, 20))
				high.Vfx:MuzzleShot(other, other.WorldPosition, FORWARD, INK, 1, false)
			end
			t.expect(high.Vfx:GetStats().MuzzleRigs).toBe(CFG.MuzzleShot.MaxRigs)
			t.expect(#rigs(high)).toBe(CFG.MuzzleShot.MaxRigs)
			-- the first barrel (fired least recently) gave its rig up: no rig sits on it any more
			for _, rig in rigs(high) do
				t.expect((rig.Position - barrel.WorldPosition).Magnitude > 0.5).toBe(true)
			end
			high.Vfx:Clear()
			t.expect(high.Vfx:GetStats().MuzzleRigs).toBe(0)
			high.Vfx:Destroy()
			t.expect(#rigs(high)).toBe(0)
			-- Low: the flash and its spikes (halved), no ring, no drips
			local low = new({ Tier = "Low" })
			local _, lowBarrel = gun(low, CFrame.new(0, 4, 0))
			local emitted = low.Vfx:GetStats().Emitted
			for _ = 1, 20 do
				low.Vfx:MuzzleShot(lowBarrel, lowBarrel.WorldPosition, FORWARD, INK, 1, false)
				step(low, 25)
			end
			local per = 1 + ShotVfx.scaleCount(CFG.Emitters.MuzzleSpikes.EmitCount, CFG.Quality.Low.CountScale)
			t.expect(low.Vfx:GetStats().Emitted - emitted).toBe(20 * per)
			t.expect(low.Vfx:GetStats().DripsSpawned).toBe(0)
			low.Vfx:Destroy()
		end)
	end)

	t.describe("ShotVfx tiers and cleanup", function()
		t.it("drops the least recently used banks past the tier's limit", function()
			local h = new({ Tier = "High" })
			for index = 1, CFG.Quality.High.MaxBanks + 3 do
				h.Vfx:Impact(Vector3.zero, Vector3.yAxis, Color3.fromRGB(index * 10, 40, 90), 3.4, false)
			end
			t.expect(h.Vfx:GetStats().Banks).toBe(CFG.Quality.High.MaxBanks)
			h.Vfx:SetTier("Low")
			t.expect(h.Vfx:GetStats().Banks).toBe(CFG.Quality.Low.MaxBanks)
			t.expect(h.Vfx:GetStats().Tier).toBe("Low")
			h.Vfx:SetTier("nonsense")
			t.expect(h.Vfx:GetStats().Tier).toBe("Medium")
			h.Vfx:Destroy()
		end)

		t.it("Clear lets go of everything; Destroy removes its instances; parts never collide", function()
			local h = new()
			local part = roundPart(h)
			h.Vfx:PrepareRound(part, 0.6, INK)
			h.Vfx:StartTrail(part, CFrame.new())
			h.Vfx:RetireRound(part, Vector3.zero)
			h.Vfx:Impact(Vector3.zero, Vector3.yAxis, INK, 3.4, false)
			h.Vfx:Drip(Vector3.new(0, 9, 0), Vector3.zero, INK, 0.7)
			h.Vfx:Beam(Vector3.zero, Vector3.new(0, 0, -20), INK, 0.3)
			for _, d in h.Holder:GetDescendants() do
				if d:IsA("BasePart") then
					t.expect(d.Anchored).toBe(true)
					t.expect(d.CanCollide).toBe(false)
					t.expect(d.CanQuery).toBe(false)
					t.expect(d.CanTouch).toBe(false)
				end
			end
			h.Vfx:Clear()
			local stats = h.Vfx:GetStats()
			t.expect(stats.Retiring).toBe(0)
			t.expect(stats.Drips).toBe(0)
			t.expect(stats.Blobs).toBe(0)
			t.expect(stats.Beams).toBe(0)
			t.expect(#h.Released).toBe(1)
			h.Vfx:Destroy()
			t.expect(h.Holder:FindFirstChild("ShotVfxAnchor")).toBeNil()
			t.expect(h.Vfx:Impact(Vector3.zero, Vector3.yAxis, INK, 3.4, false)).toBe(false)
			t.expect(function()
				ShotVfx.new({} :: any)
			end).toThrow("Parent")
		end)
	end)
end
