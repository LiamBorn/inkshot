--!strict
-- (2026-11-11, third-person polish; reference/tps_polish/REVIEW.md + CHANGES.md) The camera's half of the third-person
-- polish: FollowRig's RecoilYaw (a shot's sideways kick, from the shared recoil model) and Motion (the VIEW MOTION
-- setting scales the rig's own extras), ThirdFrame's FireSpring (the fire view starts from rest), and the two hunks
-- in the shared controllers (the body faces the aim while the trigger or a charge is held; the Motion feed).
-- Pure modules, fixed 60 Hz steps, a world with nothing to hit.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local CameraConfig = require(ReplicatedStorage.Shared.Config.CameraConfig)
local TestKit = require(ServerStorage.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local CameraFolder = Controllers.CameraController
local FollowRig = require(CameraFolder.FollowRig)
local ThirdFrame = require(CameraFolder.ThirdFrame)

local DT = 1 / 60
local THIRD = (CameraConfig :: any).MatchThird
local FOLLOW = CameraConfig.Follow

local function cast(_origin: Vector3, _direction: Vector3): (number?, Vector3?)
	return nil, nil
end

local function newInput(): any
	return {
		Feet = Vector3.zero,
		Anchor = Vector3.new(0, 3, 0),
		Velocity = Vector3.zero,
		Grounded = true,
		Profile = "Kid",
		Flight = false,
		Yaw = 0,
		Pitch = 0,
		RecoilKick = 0,
		BoomDelta = 0,
	}
end

local function sourceOf(instance: Instance): string?
	local readable, source = pcall(function(): any
		return (instance :: any).Source
	end)
	return if readable and type(source) == "string" then source else nil -- readable in Edit-mode runs only
end

-- The 3RD PERSON fire view through the real rig, settled first: Fire held from 4 s to 4.5 s. Returns the boom at rest, the closest
-- boom, the seconds to 90 % of the way in and the dolly's top acceleration (studs/s^2).
local function fireView(cfg: any): (number, number, number, number)
	local rig = FollowRig.new()
	local state = ThirdFrame.new()
	local input = newInput()
	input.Pitch = math.rad(-10)
	local booms: { number } = {}
	for frame = 1, 600 do
		local now = frame * DT
		local frameOut = ThirdFrame.step(state, DT, true, now >= 4 and now < 4.5, now, "Kid", cfg)
		input.Shoulder, input.Lower, input.BoomDelta = frameOut.Shoulder, frameOut.Lower, frameOut.Boom
		booms[frame] = rig:Step(DT, input, cast).Boom
	end
	local rest = booms[238]
	local close = math.huge
	for _, boom in booms do
		close = math.min(close, boom)
	end
	local reached, top, lastSpeed = math.huge, 0, 0
	for frame = 2, #booms do
		local speed = (booms[frame] - booms[frame - 1]) / DT
		top = math.max(top, math.abs(speed - lastSpeed) / DT)
		lastSpeed = speed
		if reached == math.huge and frame * DT >= 4 and booms[frame] <= rest - 0.9 * (rest - close) then
			reached = frame * DT - 4
		end
	end
	return rest, close, reached, top
end

return function(t: TestKit.Context)
	t.describe("FollowRig: a shot's sideways kick (RecoilYaw)", function()
		t.it("turns the rendered camera to the right by it, with the pitch kick, and moves nothing else", function()
			local plain, kicked = FollowRig.new(), FollowRig.new()
			local a, b = newInput(), newInput()
			for _ = 1, 30 do
				plain:Step(DT, a, cast)
				kicked:Step(DT, b, cast)
			end
			a.RecoilKick, b.RecoilKick = 0.01, 0.01
			b.RecoilYaw = 0.02
			local outA = plain:Step(DT, a, cast)
			local frameA, lensA = outA.CFrame, outA.Lens
			local outB = kicked:Step(DT, b, cast)
			t.expect((outB.Lens - lensA).Magnitude).toBeLessThan(1e-6)
			t.expect(outB.CFrame.LookVector.Y).toBeCloseTo(frameA.LookVector.Y, 1e-9) -- the same pitch kick
			local flatA = Vector3.new(frameA.LookVector.X, 0, frameA.LookVector.Z).Unit
			local flatB = Vector3.new(outB.CFrame.LookVector.X, 0, outB.CFrame.LookVector.Z).Unit
			t.expect(math.acos(math.clamp(flatA:Dot(flatB), -1, 1))).toBeCloseTo(0.02, 1e-4) -- single-precision vectors
			t.expect(flatB:Dot(frameA.RightVector) > 0).toBe(true) -- + = to the right
		end)

		t.it("none (nil) is exactly 0: the rig as before", function()
			local one, two = FollowRig.new(), FollowRig.new()
			local a, b = newInput(), newInput()
			b.RecoilYaw = 0
			for _ = 1, 20 do
				local outA = one:Step(DT, a, cast).CFrame
				local outB = two:Step(DT, b, cast).CFrame
				t.expect(outA == outB).toBe(true)
			end
		end)
	end)

	t.describe("FollowRig: the VIEW MOTION factor (Motion)", function()
		local function strafe(motion: number?): number
			local rig = FollowRig.new()
			local input = newInput()
			input.Motion = motion
			local right = rig:Step(DT, input, cast).CFrame.RightVector
			input.Velocity = right * 26
			local feet = Vector3.zero
			local pivot = Vector3.zero
			for _ = 1, 240 do
				feet += input.Velocity * DT
				input.Feet, input.Anchor = feet, feet + Vector3.new(0, 3, 0)
				pivot = rig:Step(DT, input, cast).Pivot
			end
			return (pivot - feet):Dot(right)
		end

		t.it("scales the strafe look-ahead; nil is 1", function()
			local full, default, reduced, none = strafe(1), strafe(nil), strafe(0.4), strafe(0)
			t.expect(default).toBeCloseTo(full, 1e-9)
			local ahead = math.clamp(26 * FOLLOW.StrafeLookAheadTime, -FOLLOW.StrafeLookAheadMax, FOLLOW.StrafeLookAheadMax)
			t.expect(full - none).toBeCloseTo(ahead, 0.02)
			t.expect(reduced - none).toBeCloseTo(ahead * 0.4, 0.02)
		end)

		t.it("scales the landing dip", function()
			local function landing(motion: number?): number
				local rig = FollowRig.new()
				local input = newInput()
				input.Motion = motion
				local restY = 0
				for _ = 1, 60 do
					restY = rig:Step(DT, input, cast).Pivot.Y
				end
				input.Grounded = false
				input.Velocity = Vector3.new(0, -40, 0)
				for _ = 1, 6 do
					rig:Step(DT, input, cast)
				end
				input.Grounded = true
				input.Velocity = Vector3.zero
				local lowest = restY
				for _ = 1, 60 do
					lowest = math.min(lowest, rig:Step(DT, input, cast).Pivot.Y)
				end
				return restY - lowest
			end
			local full, reduced, none = landing(nil), landing(0.4), landing(0)
			t.expect(full).toBeGreaterThan(0.02) -- a small, soft settle (INKWAVE's dip is under 2 cm)
			t.expect(none).toBeLessThan(0.002)
			t.expect(reduced > none and reduced < full * 0.6).toBe(true)
		end)
	end)

	t.describe("ThirdFrame: the fire view on a spring (MatchThird.FireSpring)", function()
		t.it("is on, in faster than out", function()
			t.expect(THIRD).never.toBeNil()
			local spring = THIRD.FireSpring
			if spring == nil then
				return -- the switch is off: the plain eases
			end
			t.expect(spring.In > spring.Out and spring.Out > 0).toBe(true)
		end)

		t.it("starts from rest, never overshoots, and lands exactly on 1 and back on 0", function()
			if THIRD == nil or THIRD.FireSpring == nil then
				return
			end
			local plainCfg = table.clone(THIRD)
			plainCfg.FireSpring = nil
			local spring, plain = ThirdFrame.new(), ThirdFrame.new()
			local now = 0
			for _ = 1, 60 do
				now += DT
				ThirdFrame.step(spring, DT, true, false, now, "Kid")
				ThirdFrame.step(plain, DT, true, false, now, "Kid", plainCfg)
			end
			now += DT
			ThirdFrame.step(spring, DT, true, true, now, "Kid")
			ThirdFrame.step(plain, DT, true, true, now, "Kid", plainCfg)
			t.expect(spring.Fire > 0 and spring.Fire < plain.Fire * 0.4).toBe(true) -- a soft start, not the ease's jump
			local last = spring.Fire
			for _ = 1, 90 do
				now += DT
				ThirdFrame.step(spring, DT, true, true, now, "Kid")
				t.expect(spring.Fire >= last - 1e-9 and spring.Fire <= 1).toBe(true)
				last = spring.Fire
			end
			t.expect(spring.Fire).toBe(1)
			for _ = 1, 360 do
				now += DT
				ThirdFrame.step(spring, DT, true, false, now, "Kid")
				t.expect(spring.Fire <= last + 1e-9 and spring.Fire >= 0).toBe(true)
				last = spring.Fire
			end
			t.expect(spring.Fire).toBe(0)
		end)

		t.it("through the real rig: the same fire view, in within 0.7 s, with a much softer start than the plain eases", function()
			if THIRD == nil or THIRD.FireSpring == nil then
				return
			end
			local plainCfg = table.clone(THIRD)
			plainCfg.FireSpring = nil
			local rest, close, reached, top = fireView(nil)
			local plainRest, plainClose, _, plainTop = fireView(plainCfg)
			t.expect(rest).toBeCloseTo(plainRest, 1e-3)
			t.expect(close).toBeCloseTo(plainClose, 0.05)
			t.expect(rest - close).toBeCloseTo(-THIRD.FireBoom, 0.1)
			t.expect(reached).toBeLessThan(0.7)
			t.expect(top).toBeLessThan(200) -- studs/s^2 (the plain eases: about 360)
			t.expect(top < plainTop * 0.6).toBe(true)
		end)
	end)

	t.describe("the shared controllers' hunks", function()
		t.it("WeaponController turns the body to the aim while the trigger is down or the aim is held, behind a switch", function()
			local source = sourceOf(Controllers.WeaponController)
			if source == nil then
				return
			end
			local line = 'if (current:IsPrimaryDown() or current:IsAimHeld()) and script:GetAttribute("HeldFacing") ~= false then'
			local first = string.find(source, line, 1, true)
			t.expect(first).never.toBeNil()
			-- for as long as after a shot (a held trigger never lapses between two slow frames)
			local facing = string.find(source, "MovementController:SetFireFacing(FRAMEWORK.FireFacingTime)", first :: number, true)
			t.expect(facing ~= nil and (facing :: number) - (first :: number) < 250).toBe(true)
			-- the zoom's own facing is still there, untouched
			local zoomLine = "if current:IsZoomed() then\n\t\t\tMovementController:SetFireFacing(ZOOM.FacingTime)"
			t.expect(string.find(source, zoomLine, 1, true)).never.toBeNil()
		end)

		t.it("CameraController feeds the VIEW MOTION factor into the follow rig once per frame, guarded", function()
			local source = sourceOf(CameraFolder)
			if source == nil then
				return
			end
			local feeds = 0
			for _ in string.gmatch(source, "followInput%.Motion = viewMotion%(%)") do
				feeds += 1
			end
			t.expect(feeds).toBe(1)
			t.expect(string.find(source, "local function viewMotion(): number", 1, true)).never.toBeNil()
			t.expect(string.find(source, "require(script.Parent.CharacterVisualController.ViewMotion)", 1, true)).never.toBeNil()
			local feed = string.find(source, "followInput.Motion = viewMotion()", 1, true) :: number
			local step = string.find(source, "local output = followRig:Step(dt, followInput, cast)", 1, true) :: number
			t.expect(feed < step).toBe(true)
		end)
	end)
end
