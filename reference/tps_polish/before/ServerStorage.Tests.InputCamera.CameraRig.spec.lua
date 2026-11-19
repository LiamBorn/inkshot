--!strict
-- The soft collision probe, the boom spring and the follow rig, driven against fake geometry
-- (FakeWorld): INKWAVE follow behaviour plus the no-clipping guarantee (INKWAVE_Movement.md §14.1-14.4).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local CameraConfig = require(ReplicatedStorage.Shared.Config.CameraConfig)
local FakeWorld = require(script.Parent.FakeWorld)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local CameraFolder = StarterPlayer.StarterPlayerScripts.Client.Controllers.CameraController
local CameraMath = require(CameraFolder.CameraMath)
local CollisionProbe = require(CameraFolder.CollisionProbe)
local FollowRig = require(CameraFolder.FollowRig)

type FollowInput = FollowRig.FollowInput
type FollowOutput = FollowRig.FollowOutput

local DT = 1 / 60
local KID_PIVOT = CameraConfig.Pivot.KidHeight
local LENS_LIFT = CameraConfig.Pivot.LensLift
local PADDING = CameraConfig.Collision.Padding

local function floorBox(): FakeWorld.Box
	return FakeWorld.box(Vector3.new(0, -2, 0), Vector3.new(400, 4, 400))
end

local function makeInput(overrides: { [string]: any }?): FollowInput
	local input: { [string]: any } = {
		Feet = Vector3.zero,
		Anchor = Vector3.new(0, 2.9, 0),
		Velocity = Vector3.zero,
		Grounded = true,
		Profile = "Kid",
		Flight = false,
		Yaw = 0,
		Pitch = math.rad(-5.73),
		RecoilKick = 0,
		BoomDelta = 0,
	}
	local extra: { [string]: any } = overrides or {}
	for key, value in extra do
		input[key] = value
	end
	return input :: any
end

local function run(rig: FollowRig.FollowRig, world: FakeWorld.FakeWorld, input: FollowInput, frames: number): FollowOutput
	local cast = FakeWorld.caster(world)
	local output = rig:Step(DT, input, cast)
	for _ = 2, frames do
		output = rig:Step(DT, input, cast)
	end
	return output
end

return function(t: TestKit.Context)
	t.describe("CollisionProbe", function()
		t.it("casts 15 rays: centre (weight 1), 6 at half radius (0.75), 8 at full radius (0.4)", function()
			local layout = CollisionProbe.Layout
			t.expect(#layout).toBe(15)
			local counts: { [number]: number } = {}
			for _, ray in layout do
				counts[ray.Weight] = (counts[ray.Weight] or 0) + 1
				local radius = math.sqrt(ray.Side * ray.Side + ray.Up * ray.Up)
				local expected = if ray.Weight == 1 then 0 elseif ray.Weight == 0.75 then 0.5 else 1
				t.expect(radius).toBeCloseTo(expected, 1e-5)
			end
			t.expect(counts[1]).toBe(1)
			t.expect(counts[0.75]).toBe(6)
			t.expect(counts[0.4]).toBe(8)
		end)

		t.it("reports the full boom in open space", function()
			local world = FakeWorld.new()
			local result = CollisionProbe.probe(Vector3.new(0, 7.4, 0), Vector3.zAxis, 18, FakeWorld.caster(world), CollisionProbe.newResult())
			t.expect(result.Hard).toBe(18)
			t.expect(result.Soft).toBe(18)
			t.expect(result.Floor).toBe(false)
		end)

		t.it("limits the boom to hit distance - 1.2 studs behind a wall", function()
			local world = FakeWorld.new({ FakeWorld.box(Vector3.new(0, 10, 12), Vector3.new(60, 40, 4)) })
			local result = CollisionProbe.probe(Vector3.new(0, 7.4, 0), Vector3.zAxis, 18, FakeWorld.caster(world), CollisionProbe.newResult())
			t.expect(result.Hard).toBeCloseTo(10 - PADDING, 1e-5)
			t.expect(result.Soft).toBeCloseTo(10 - PADDING, 1e-5)
			t.expect(result.Floor).toBe(false)
		end)

		t.it("flags floors hit by the centre ray", function()
			local world = FakeWorld.new({ floorBox() })
			local back = Vector3.new(0, -1, 1).Unit
			local result = CollisionProbe.probe(Vector3.new(0, 7.4, 0), back, 18, FakeWorld.caster(world), CollisionProbe.newResult())
			t.expect(result.Floor).toBe(true)
			t.expect(result.Hard).toBeCloseTo(7.4 * math.sqrt(2) - PADDING, 1e-5)
		end)

		t.it("off-axis hits only soften the boom (INKWAVE blend)", function()
			-- a thin pole caught only by the two outer-ring rays at +2.29 studs to the side
			local world = FakeWorld.new({ FakeWorld.box(Vector3.new(2.3, 7.4, 5.5), Vector3.new(0.2, 40, 1)) })
			local result = CollisionProbe.probe(Vector3.new(0, 7.4, 0), Vector3.zAxis, 18, FakeWorld.caster(world), CollisionProbe.newResult())
			local limit = 5 - PADDING
			t.expect(result.Hard).toBe(18)
			t.expect(result.Soft).toBeCloseTo(limit + (18 - limit) * (1 - 0.4), 1e-5)
		end)

		t.it("resolveBoom: never past the line of sight, slow out, floor clamp, minimum length", function()
			local boom = CollisionProbe.resolveBoom(18, 0, { Hard = 8.8, Soft = 8.8, Floor = false }, DT)
			t.expect(boom).toBeLessThanOrEqual(8.8)
			local out = 4
			local velocity = 0
			for _ = 1, 6 do
				out, velocity = CollisionProbe.resolveBoom(out, velocity, { Hard = 18, Soft = 18, Floor = false }, DT)
			end
			t.expect(out).toBeGreaterThan(4)
			t.expect(out).toBeLessThan(6) -- eases out (omega 3.6)
			local floored = CollisionProbe.resolveBoom(8, 0, { Hard = 6, Soft = 6, Floor = true }, DT)
			t.expect(floored).toBeLessThanOrEqual(6)
			local minimum = CollisionProbe.resolveBoom(5, 0, { Hard = 0.5, Soft = 0.5, Floor = false }, DT)
			t.expect(minimum).toBe(CameraConfig.Boom.Min)
		end)
	end)

	t.describe("FollowRig", function()
		t.it("open field: 18-stud boom, pivot 7.4 above the feet, orientation exactly the aim", function()
			local rig = FollowRig.new()
			local input = makeInput({ Yaw = 0.3, Pitch = -0.1 })
			local output = run(rig, FakeWorld.new({ floorBox() }), input, 90)
			t.expect(output.Pivot).toBeCloseTo(Vector3.new(0, KID_PIVOT, 0), 1e-3)
			t.expect(output.Boom).toBeCloseTo(CameraConfig.Boom.Kid, 1e-3)
			local expectedLens = output.Pivot - CameraMath.forward(0.3, -0.1) * output.Boom + Vector3.yAxis * LENS_LIFT
			t.expect(output.Lens).toBeCloseTo(expectedLens, 1e-3)
			t.expect(output.CFrame.LookVector).toBeCloseTo(CameraMath.forward(0.3, -0.1), 1e-5)
		end)

		t.it("ClimbWall case: the boom shortens at once and the lens stays in front of the wall", function()
			local wall = FakeWorld.box(Vector3.new(0, 10, 8), Vector3.new(32, 20, 4)) -- like SpecArena.ClimbWall
			local world = FakeWorld.new({ floorBox(), wall })
			local rig = FollowRig.new()
			local output = run(rig, world, makeInput(), 1)
			t.expect(output.Lens.Z).toBeLessThan(wall.Min.Z)
			t.expect(output.Boom).toBeLessThan(6)
		end)

		t.it("never clips: sweeping the view all the way round next to walls and a corner", function()
			local world = FakeWorld.new({
				floorBox(),
				FakeWorld.box(Vector3.new(0, 10, 8), Vector3.new(32, 20, 4)),
				FakeWorld.box(Vector3.new(-9, 10, 0), Vector3.new(4, 20, 30)),
				FakeWorld.box(Vector3.new(6, 3, -6), Vector3.new(4, 6, 4)),
			})
			local rig = FollowRig.new()
			local cast = FakeWorld.caster(world)
			local input = makeInput()
			local violations = 0
			for frame = 1, 720 do
				input.Yaw = math.rad(frame) -- two full turns
				input.Pitch = math.rad(-40 + 70 * (0.5 + 0.5 * math.sin(frame / 37)))
				local output = rig:Step(DT, input, cast)
				if
					FakeWorld.contains(world, output.Lens)
					or FakeWorld.segmentBlocked(world, output.Pivot, output.Lens)
					or FakeWorld.segmentBlocked(world, input.Anchor, output.Pivot)
				then
					violations += 1
				end
			end
			t.expect(violations).toBe(0)
		end)

		t.it("looking up keeps the lens above the floor", function()
			local world = FakeWorld.new({ floorBox() })
			local output = run(FollowRig.new(), world, makeInput({ Pitch = math.rad(CameraConfig.Pitch.Max) }), 60)
			t.expect(output.Lens.Y).toBeGreaterThan(0.5)
			t.expect(output.Floor).toBe(true)
		end)

		t.it("a low ceiling pulls the pivot and the lens under it", function()
			local ceiling = FakeWorld.box(Vector3.new(0, 7.5, 0), Vector3.new(200, 2, 200)) -- bottom at 6.5
			local world = FakeWorld.new({ floorBox(), ceiling })
			local output = run(FollowRig.new(), world, makeInput(), 30)
			t.expect(output.Pivot.Y).toBeLessThan(6.5)
			t.expect(output.Lens.Y).toBeLessThan(6.5)
			t.expect(FakeWorld.contains(world, output.Lens)).toBe(false)
		end)

		t.it("form profiles glide the pivot height (kid 7.4 -> squid 5.2 -> submerged 4.6)", function()
			local rig = FollowRig.new()
			local world = FakeWorld.new({ floorBox() })
			run(rig, world, makeInput(), 30)
			local early = run(rig, world, makeInput({ Profile = "Squid" }), 3)
			t.expect(early.Pivot.Y).toBeLessThan(KID_PIVOT)
			t.expect(early.Pivot.Y).toBeGreaterThan(CameraConfig.Pivot.SquidHeight)
			local settled = run(rig, world, makeInput({ Profile = "Squid" }), 60)
			t.expect(settled.Pivot.Y).toBeCloseTo(CameraConfig.Pivot.SquidHeight, 0.01)
			local swim = run(rig, world, makeInput({ Profile = "Submerged" }), 90)
			t.expect(swim.Pivot.Y).toBeCloseTo(CameraConfig.Pivot.SubmergedHeight, 0.01)
			t.expect(swim.WantBoom).toBeCloseTo(CameraConfig.Boom.Submerged, 0.01)
		end)

		t.it("velocity feed-forward leaves only 28 % of the spring lag while running", function()
			-- Continuous lag of a critically damped spring on a moving target: 2v/omega; the 72 %
			-- feed-forward cancels most of it. Each exact step holds the end-of-frame target, which
			-- removes another v*dt/2 (INKWAVE integrates the same way).
			for _, dt in { 1 / 30, 1 / 60, 1 / 144 } do
				local rig = FollowRig.new()
				local cast = FakeWorld.caster(FakeWorld.new())
				local speed = 24
				local output: FollowOutput? = nil
				local feet = Vector3.zero
				for frame = 1, math.ceil(2 / dt) do
					feet = Vector3.new(0, 0, -speed * frame * dt)
					local input = makeInput({
						Feet = feet,
						Anchor = feet + Vector3.new(0, 2.9, 0),
						Velocity = Vector3.new(0, 0, -speed),
					})
					output = rig:Step(dt, input, cast)
				end
				local lag = (output :: FollowOutput).Pivot.Z - feet.Z
				t.expect(lag).toBeCloseTo(speed * ((1 - 0.72) * 2 / 30 - dt / 2), 0.01)
			end
		end)

		t.it("snaps instead of gliding after a teleport", function()
			local rig = FollowRig.new()
			local world = FakeWorld.new()
			run(rig, world, makeInput(), 10)
			local far = Vector3.new(100, 0, 0)
			local output = run(rig, world, makeInput({ Feet = far, Anchor = far + Vector3.new(0, 2.9, 0) }), 1)
			t.expect(output.Pivot).toBeCloseTo(far + Vector3.yAxis * KID_PIVOT, 0.05)
		end)

		t.it("a hard landing dips the pivot slightly and settles back", function()
			local rig = FollowRig.new()
			local world = FakeWorld.new()
			run(rig, world, makeInput(), 30)
			run(rig, world, makeInput({ Grounded = false, Velocity = Vector3.new(0, -60, 0) }), 5)
			local lowest = math.huge
			local output: FollowOutput? = nil
			for _ = 1, 60 do
				output = run(rig, world, makeInput(), 1)
				lowest = math.min(lowest, (output :: FollowOutput).Pivot.Y - KID_PIVOT)
			end
			t.expect(lowest).toBeLessThan(-0.04)
			t.expect(lowest).toBeGreaterThan(CameraConfig.Follow.DipMin)
			t.expect((output :: FollowOutput).Pivot.Y).toBeCloseTo(KID_PIVOT, 0.005)
		end)

		-- (2026-11-11, the 3RD PERSON match view's framing: CameraController/ThirdFrame; reference/camera_view_setting)
		t.it("Shoulder slides the lens right of the player, Lower drops the pivot; a wall on that side limits the slide", function()
			local world = FakeWorld.new({ floorBox() })
			local plain = run(FollowRig.new(), world, makeInput(), 240)
			local framed = run(FollowRig.new(), world, makeInput({ Shoulder = 2.8, Lower = 2.4 }), 240)
			local right = CameraMath.right(0)
			t.expect(plain.Pivot.Y).toBeCloseTo(KID_PIVOT, 0.01)
			t.expect(framed.Pivot.Y).toBeCloseTo(KID_PIVOT - 2.4, 0.01)
			t.expect((framed.Lens - plain.Lens):Dot(right)).toBeCloseTo(2.8, 0.05)
			t.expect(framed.CFrame.LookVector:Dot(plain.CFrame.LookVector)).toBeGreaterThan(0.99999) -- the aim is untouched
			-- a wall 3 studs right of the lens line: the lens stops WallClearance short of it
			local size = if math.abs(right.X) > 0.5 then Vector3.new(1, 80, 80) else Vector3.new(80, 80, 1)
			local walled = FakeWorld.new({ floorBox(), FakeWorld.box(plain.Lens + right * 3.5, size) })
			local blocked = run(FollowRig.new(), walled, makeInput({ Shoulder = 2.8 }), 240)
			t.expect((blocked.Lens - plain.Lens):Dot(right)).toBeCloseTo(3 - CameraConfig.Shoulder.WallClearance, 0.1)
			-- nil = 0: the rig as before
			local none = run(FollowRig.new(), world, makeInput({ Shoulder = nil, Lower = nil }), 240)
			t.expect((none.Lens - plain.Lens).Magnitude).toBeLessThan(1e-6)
		end)

		t.it("derives the INKWAVE FOV kicks and boom extras from the subject's motion", function()
			local world = FakeWorld.new()
			local swim = run(FollowRig.new(), world, makeInput({ Profile = "Submerged", Velocity = Vector3.new(47.2, 0, 0) }), 120)
			t.expect(swim.AutoKick).toBeCloseTo((47.2 - 24) * 0.275, 1e-5) -- about +6.4
			t.expect(swim.WantBoom).toBeCloseTo(CameraConfig.Boom.Submerged + 1.4 * (47.2 - 24) / 24, 0.01)
			local takeoff = run(FollowRig.new(), world, makeInput({ Grounded = false, Velocity = Vector3.new(0, 20, 0) }), 1)
			t.expect(takeoff.AutoKick).toBe(CameraConfig.Fov.TakeoffKick)
			local flight = run(FollowRig.new(), world, makeInput({ Grounded = false, Flight = true }), 120)
			t.expect(flight.AutoKick).toBe(CameraConfig.Fov.FlightKick)
			t.expect(flight.WantBoom).toBeCloseTo(CameraConfig.Boom.Kid + CameraConfig.Boom.FlightExtra, 0.01)
			local charged = run(FollowRig.new(), world, makeInput({ BoomDelta = -2.4 }), 120)
			t.expect(charged.WantBoom).toBeCloseTo(CameraConfig.Boom.Kid - 2.4, 0.01)
			local idle = run(FollowRig.new(), world, makeInput(), 1)
			t.expect(idle.AutoKick).toBe(0)
		end)
	end)
end
