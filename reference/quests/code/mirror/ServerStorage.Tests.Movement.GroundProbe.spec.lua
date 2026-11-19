--!strict
-- GroundProbe specs: INKWAVE's 9-ray flat-footprint probe (Reference/INKWAVE_Movement.md §3.6).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local GroundProbe = require(ReplicatedStorage.Shared.Movement.GroundProbe)
local FakeWorld = require(script.Parent.FakeWorld)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local BODY = PlayerConfig.Body

local function probe(world: FakeWorld.World, feet: Vector3, up: number?, down: number?)
	local out = GroundProbe.newHit()
	local hit = GroundProbe.Probe(
		world:Environment(),
		feet,
		up or BODY.KidStepUp,
		down or BODY.StepDown,
		BODY.FootProbeRadius,
		BODY.WalkableNormalY,
		BODY.ClearStepThreshold,
		out
	)
	return hit, out
end

return function(t: TestKit.Context)
	t.it("uses the centre hit on flat ground", function()
		local world = FakeWorld.new():AddFloor(0)
		local hit, out = probe(world, Vector3.new(3, 0.3, -2))
		t.expect(hit).toBe(true)
		t.expect(out.Position).toBeCloseTo(Vector3.new(3, 0, -2), 1e-4)
		t.expect(out.Normal).toBeCloseTo(Vector3.yAxis, 1e-4)
		t.expect(world.RayCount).toBe(9)
	end)

	t.it("lets a ring sample take over only for a clear step (> 0.48 studs)", function()
		local tall = FakeWorld.new():AddFloor(0):AddBox(Vector3.new(0.5, -1, -5), Vector3.new(5, 0.6, 5))
		local _, onTall = probe(tall, Vector3.zero)
		t.expect(onTall.Position.Y).toBeCloseTo(0.6, 1e-4)

		local low = FakeWorld.new():AddFloor(0):AddBox(Vector3.new(0.5, -1, -5), Vector3.new(5, 0.3, 5))
		local _, onLow = probe(low, Vector3.zero)
		t.expect(onLow.Position.Y).toBeCloseTo(0, 1e-4)
	end)

	t.it("keeps the feet on a ledge while any ring sample is on it", function()
		local ledge = FakeWorld.new():AddBox(Vector3.new(-10, -1, -10), Vector3.new(0, 0, 10))
		local hit = probe(ledge, Vector3.new(0.5, 0, 0))
		t.expect(hit).toBe(true)
		local miss = probe(ledge, Vector3.new(BODY.FootProbeRadius + 0.05, 0, 0))
		t.expect(miss).toBe(false)
	end)

	-- Slopes rise along +X from height 0 at x = 0; probes stand at x = 2 so the whole ring is on them.
	local function onSlope(degrees: number): Vector3
		return Vector3.new(2, 2 * math.tan(math.rad(degrees)), 0)
	end

	t.it("ignores surfaces steeper than the walkable limit", function()
		local steep = FakeWorld.new():AddSlopeX(0, 20, -20, 20, 0, 50)
		local hit = probe(steep, onSlope(50) + Vector3.new(0, 0.2, 0))
		t.expect(hit).toBe(false)
		t.expect(steep.RayCount).toBe(9)
		local walkable = FakeWorld.new():AddSlopeX(0, 20, -20, 20, 0, 40)
		local ok, out = probe(walkable, onSlope(40) + Vector3.new(0, 0.2, 0))
		t.expect(ok).toBe(true)
		t.expect(out.Normal.Y).toBeGreaterThan(BODY.WalkableNormalY)
	end)

	t.it("keeps the feet on the surface under the centre on a uniform slope (no uphill hover)", function()
		local slope = FakeWorld.new():AddSlopeX(0, 20, -20, 20, 0, 40)
		local hit, out = probe(slope, onSlope(40))
		t.expect(hit).toBe(true)
		-- INKWAVE's height rule would pick the uphill ring sample, 0.96 * tan(40) = 0.81 studs higher.
		t.expect(out.Position.X).toBeCloseTo(2, 1e-4)
		t.expect(out.Position.Y).toBeCloseTo(onSlope(40).Y, 1e-4)
	end)

	t.it("only sees ground between `up` above and `down` below the feet", function()
		local world = FakeWorld.new():AddFloor(-3)
		t.expect((probe(world, Vector3.zero))).toBe(false)
		t.expect((probe(world, Vector3.zero, 1, 3.5))).toBe(true)
		t.expect((probe(world, Vector3.zero, 0, 0))).toBe(false)
	end)
end
