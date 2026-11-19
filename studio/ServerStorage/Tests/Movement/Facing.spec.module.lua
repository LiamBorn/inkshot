--!strict
-- Facing specs: body-yaw angular spring (Reference/INKWAVE_Movement.md §3.7).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local Facing = require(ReplicatedStorage.Shared.Movement.Facing)
local MathUtil = require(ReplicatedStorage.Shared.Utilities.MathUtil)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

return function(t: TestKit.Context)
	t.it("converts between yaw and Roblox look directions", function()
		for _, direction in { Vector3.new(1, 0, 0), Vector3.new(0, 0, -1), Vector3.new(-0.6, 0, 0.8) } do
			local yaw = Facing.yawFromDirection(direction)
			t.expect(yaw).never.toBeNil()
			if yaw then
				t.expect(CFrame.Angles(0, yaw, 0).LookVector).toBeCloseTo(direction.Unit, 1e-6)
				t.expect(Facing.directionFromYaw(yaw)).toBeCloseTo(direction.Unit, 1e-6)
			end
		end
		t.expect(Facing.yawFromDirection(Vector3.yAxis)).toBeNil()
	end)

	t.it("turns toward the target the short way round, within the kid rate limit, and settles", function()
		local state = Facing.new(math.rad(170))
		local target = math.rad(-170) -- 20 degrees away across the wrap
		local profile = Facing.Profiles.Kid
		local previous = state.Yaw
		for _ = 1, 60 do
			Facing.step(state, target, profile, 1 / 60)
			t.expect(math.abs(state.YawVelocity)).toBeLessThanOrEqual(profile.MaxRate + 1e-9)
			t.expect(math.abs(MathUtil.angleDiff(previous, state.Yaw))).toBeLessThan(math.rad(30))
			previous = state.Yaw
		end
		t.expect(math.abs(MathUtil.angleDiff(state.Yaw, target))).toBeLessThan(math.rad(0.5))
	end)

	t.it("takes about a quarter second for a 180-degree kid turn (rate-limited)", function()
		local state = Facing.new(0)
		local time = 0
		while math.abs(MathUtil.angleDiff(state.Yaw, math.pi - 1e-3)) > math.rad(5) and time < 2 do
			Facing.step(state, math.pi - 1e-3, Facing.Profiles.Kid, 1 / 120)
			time += 1 / 120
		end
		-- 180 degrees at <= 716 degrees/s takes at least 0.25 s.
		t.expect(time).toBeGreaterThan(0.24)
		t.expect(time).toBeLessThan(0.6)
	end)

	t.it("damps the turn out when there is no target", function()
		local state = Facing.new(0)
		state.YawVelocity = 10
		for _ = 1, 60 do
			Facing.step(state, nil, Facing.Profiles.Kid, 1 / 60)
		end
		t.expect(math.abs(state.YawVelocity)).toBeLessThan(1e-6)
	end)

	t.it("selects aim, then move input, then velocity, then nothing", function()
		local aimYaw, aimProfile = Facing.selectKidTarget(Vector3.xAxis, Vector3.zAxis * 20, 1.25)
		t.expect(aimYaw).toBe(1.25)
		t.expect(aimProfile).toBe(Facing.Profiles.Aim)
		local moveYaw = Facing.selectKidTarget(Vector3.xAxis, Vector3.zAxis * 20, nil)
		t.expect(moveYaw).toBeCloseTo(Facing.yawFromDirection(Vector3.xAxis) :: number, 1e-9)
		local velocityYaw = Facing.selectKidTarget(Vector3.xAxis * 0.1, Vector3.zAxis * 20, nil)
		t.expect(velocityYaw).toBeCloseTo(Facing.yawFromDirection(Vector3.zAxis) :: number, 1e-9)
		local none = Facing.selectKidTarget(Vector3.zero, Vector3.zAxis * (PlayerConfig.Facing.MinSpeed * 0.5), nil)
		t.expect(none).toBeNil()
	end)
end
