--!strict
-- Aim ray start, crosshair target, bullet magnetism and aim assist (INKWAVE_Movement.md §14.7, §14.8).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local CameraConfig = require(ReplicatedStorage.Shared.Config.CameraConfig)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local CameraFolder = StarterPlayer.StarterPlayerScripts.Client.Controllers.CameraController
local AimSolver = require(CameraFolder.AimSolver)
local CameraMath = require(CameraFolder.CameraMath)

type AimTarget = AimSolver.AimTarget

local RADIUS = PlayerConfig.Hurtbox.Radius
local KID = PlayerConfig.Hurtbox.KidHeight

local function target(id: number, feet: Vector3, overrides: { [string]: any }?): AimTarget
	local value: { [string]: any } = {
		Id = id,
		Feet = feet,
		Height = KID,
		Radius = RADIUS,
		Squid = false,
		Hidden = false,
		Protected = false,
	}
	local extra: { [string]: any } = overrides or {}
	for key, item in extra do
		value[key] = item
	end
	return value :: any
end

return function(t: TestKit.Context)
	t.describe("aim ray start", function()
		t.it("starts level with the player so nothing between camera and player blocks the aim", function()
			local start = AimSolver.aimStart(Vector3.new(0, 10, 20), Vector3.new(0, 0, -1), Vector3.zero)
			t.expect(start).toBeCloseTo(Vector3.new(0, 10, 0), 1e-5)
		end)

		t.it("never starts behind the camera and falls back to the camera without a subject", function()
			local camera = Vector3.new(0, 10, 20)
			t.expect(AimSolver.aimStart(camera, Vector3.new(0, 0, -1), Vector3.new(0, 0, 40))).toBe(camera)
			t.expect(AimSolver.aimStart(camera, Vector3.new(0, 0, -1), nil)).toBe(camera)
		end)
	end)

	t.describe("crosshair target and magnetism", function()
		t.it("measures segment-to-capsule distance", function()
			local through = AimSolver.segmentCapsuleDistance(Vector3.new(-10, 3, 0), Vector3.new(10, 3, 0), Vector3.zero, RADIUS, KID)
			t.expect(through).toBeCloseTo(0, 1e-5)
			local _, along = AimSolver.segmentCapsuleDistance(Vector3.new(-10, 3, 0), Vector3.new(10, 3, 0), Vector3.zero, RADIUS, KID)
			t.expect(along).toBeCloseTo(0.5, 1e-5)
			local beside = AimSolver.segmentCapsuleDistance(Vector3.new(-10, 3, 3), Vector3.new(10, 3, 3), Vector3.zero, RADIUS, KID)
			t.expect(beside).toBeCloseTo(3, 1e-5)
			local above = AimSolver.segmentCapsuleDistance(Vector3.new(-10, 10, 0), Vector3.new(10, 10, 0), Vector3.zero, RADIUS, KID)
			t.expect(above).toBeCloseTo(10 - (KID - RADIUS), 1e-5)
		end)

		t.it("finds the visible body under the crosshair before the world hit", function()
			local start = Vector3.new(0, 5, 0)
			local forward = Vector3.new(0, 0, -1)
			local near = target(1, Vector3.new(0.5, 0, -30))
			local hidden = target(2, Vector3.new(0, 0, -20), { Hidden = true })
			local found, distance = AimSolver.findCrosshairTarget(start, forward, 280, { hidden, near })
			t.expect(found).toBe(near)
			t.expect(distance).toBeCloseTo(30, 0.01)
			local blocked = AimSolver.findCrosshairTarget(start, forward, 10, { near })
			t.expect(blocked).toBeNil()
			local wide = AimSolver.findCrosshairTarget(start, forward, 280, { target(3, Vector3.new(3, 0, -30)) })
			t.expect(wide).toBeNil()
			local far = AimSolver.findCrosshairTarget(start, forward, 280, { target(4, Vector3.new(0, 0, -150)) })
			t.expect(far).toBeNil() -- beyond the 136-stud on-target reach
		end)

		t.it("magnetism moves the aim point onto the body axis at crosshair height, within the body", function()
			local body = target(1, Vector3.new(0.5, 0, -30))
			local level = AimSolver.magnetize(Vector3.new(0, 5, 0), Vector3.new(0, 0, -1), 30, body)
			t.expect(level).toBeCloseTo(Vector3.new(0.5, 5, -30), 1e-5)
			local upward = Vector3.new(0, 0.5, -1).Unit
			local high = AimSolver.magnetize(Vector3.new(0, 5, 0), upward, 30, body)
			t.expect(high.Y).toBeCloseTo(KID - CameraConfig.Aim.MagnetHeadMargin, 1e-5)
			local low = AimSolver.magnetize(Vector3.new(0, 5, 0), Vector3.new(0, -0.5, -1).Unit, 30, body)
			t.expect(low.Y).toBeCloseTo(CameraConfig.Aim.MagnetFeetMargin, 1e-5)
		end)
	end)

	t.describe("aim assist", function()
		local camera = Vector3.new(0, 8, 18)
		local forward = (Vector3.new(0, 3.8, -30) - camera).Unit
		local player = Vector3.zero

		t.it("picks a target near the crosshair inside the body-width cone", function()
			local enemy = target(7, Vector3.new(0.5, 0, -30))
			local pick = AimSolver.pickAssistTarget(camera, forward, player, { enemy }, 48, nil)
			t.expect(pick).never.toBeNil()
			if pick ~= nil then
				t.expect(pick.Target).toBe(enemy)
				t.expect(pick.Closeness).toBeGreaterThan(0.9)
				local expectedYaw, expectedPitch = CameraMath.yawPitchFromDirection(Vector3.new(0.5, 3.8, -30) - camera)
				t.expect(pick.Yaw).toBeCloseTo(expectedYaw, 1e-5)
				t.expect(pick.Pitch).toBeCloseTo(expectedPitch, 1e-5)
			end
		end)

		t.it("skips targets outside the cone, out of range, protected, hidden or out of sight", function()
			local wide = target(1, Vector3.new(8, 0, -30))
			t.expect(AimSolver.pickAssistTarget(camera, forward, player, { wide }, 48, nil)).toBeNil()
			local enemy = target(2, Vector3.new(0.5, 0, -30))
			t.expect(AimSolver.pickAssistTarget(camera, forward, player, { enemy }, 16, nil)).toBeNil()
			local protected = target(3, Vector3.new(0.5, 0, -30), { Protected = true })
			local hidden = target(4, Vector3.new(0.5, 0, -30), { Hidden = true })
			t.expect(AimSolver.pickAssistTarget(camera, forward, player, { protected, hidden }, 48, nil)).toBeNil()
			local function blocked(_from: Vector3, _to: Vector3): boolean
				return false
			end
			t.expect(AimSolver.pickAssistTarget(camera, forward, player, { enemy }, 48, blocked)).toBeNil()
		end)

		t.it("prefers the better-centred target and uses the squid aim height", function()
			local offCentre = target(1, Vector3.new(1.5, 0, -30))
			local centred = target(2, Vector3.new(0.2, 0, -30))
			local pick = AimSolver.pickAssistTarget(camera, forward, player, { offCentre, centred }, 48, nil)
			t.expect(pick and pick.Target).toBe(centred)
			local squidForward = (Vector3.new(0, 1.2, -30) - camera).Unit
			local squid = target(3, Vector3.new(0, 0, -30), { Squid = true, Height = PlayerConfig.Hurtbox.SquidHeight })
			local squidPick = AimSolver.pickAssistTarget(camera, squidForward, player, { squid }, 48, nil)
			t.expect(squidPick and squidPick.Closeness).toBe(1)
		end)

		t.it("assist range follows the weapon: min(128, range * 1.15 + 8)", function()
			t.expect(AimSolver.assistRange(48)).toBeCloseTo(63.2, 1e-5)
			t.expect(AimSolver.assistRange(400)).toBe(128)
		end)

		t.it("friction slows look near a target and tracking follows it while engaging", function()
			t.expect(AimSolver.friction(nil)).toBe(1)
			local memory = AimSolver.newMemory()
			local enemy = target(9, Vector3.new(0.5, 0, -30))
			local first = AimSolver.updateMemory(memory, { Target = enemy, Yaw = 0.1, Pitch = -0.05, Closeness = 1 }, 1)
			t.expect(first and first.PrevValid).toBe(false)
			t.expect(AimSolver.friction(first)).toBeCloseTo(CameraConfig.AimAssist.FrictionMin, 1e-5)
			local second = AimSolver.updateMemory(memory, { Target = enemy, Yaw = 0.12, Pitch = -0.04, Closeness = 0.5 }, 1)
			t.expect(second and second.PrevValid).toBe(true)
			local trackYaw, trackPitch = AimSolver.tracking(second, true)
			t.expect(trackYaw).toBeCloseTo(0.02 * 0.42 * 0.5, 1e-5)
			t.expect(trackPitch).toBeCloseTo(0.01 * 0.42 * 0.5 * 0.7, 1e-5)
			local idleYaw, idlePitch = AimSolver.tracking(second, false)
			t.expect(idleYaw).toBe(0)
			t.expect(idlePitch).toBe(0)
			local other = target(10, Vector3.new(0, 0, -30))
			local switched = AimSolver.updateMemory(memory, { Target = other, Yaw = 0.5, Pitch = 0, Closeness = 1 }, 1)
			t.expect(switched and switched.PrevValid).toBe(false)
			t.expect(AimSolver.updateMemory(memory, nil, 1)).toBeNil()
		end)
	end)
end
