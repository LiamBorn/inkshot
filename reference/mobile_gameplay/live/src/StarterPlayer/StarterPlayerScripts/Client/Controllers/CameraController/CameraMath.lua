--!strict
--[[
	CameraMath — camera-specific pure math: the Hor+ FOV conversion, easing, smooth shake noise and
	the yaw/pitch conventions. Generic helpers (clamp, lerp, damp, angles, smoothstep) come from
	Shared/Utilities/MathUtil and the springs from Shared/Utilities/Spring.
	Unit-tested by Tests/InputCamera/CameraMath.spec.

	Conventions (shared with InputController:ConsumeLookDelta and CameraController:GetYawPitch):
	  yaw   = rotation about +Y in radians (Roblox CFrame.Angles(0, yaw, 0)); positive turns LEFT.
	  pitch = radians, positive looks UP.
	  forward(yaw, pitch) = (-sin(yaw) cos(pitch), sin(pitch), -cos(yaw) cos(pitch)),
	  i.e. the LookVector of CFrame.fromOrientation(pitch, yaw, 0).
	Owner: Chat 02 (private helper of CameraController).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MathUtil = require(ReplicatedStorage.Shared.Utilities.MathUtil)

local CameraMath = {}

-- easeInOut cubic used by mode blends (INKWAVE cameraRig.js `easeInOut`).
function CameraMath.easeInOutCubic(k: number): number
	if k < 0.5 then
		return 4 * k * k * k
	end
	local f = -2 * k + 2
	return 1 - f * f * f / 2
end

--[[
	Hor+ conversion: `horizontalDegrees` is the horizontal FOV at `referenceAspect` (16:9); returns the
	vertical FOV Roblox needs (Camera.FieldOfView is vertical). 82 -> 52.11 degrees.
]]
function CameraMath.horizontalToVerticalFov(horizontalDegrees: number, referenceAspect: number): number
	local halfHorizontal = math.rad(horizontalDegrees) / 2
	return math.deg(2 * math.atan(math.tan(halfHorizontal) / referenceAspect))
end

-- Smooth pseudo-noise in [-1, 1]: two low incommensurate sines (INKWAVE cameraRig.js `nz`).
function CameraMath.noise(t: number, phase: number): number
	return math.sin(t + phase) * 0.62 + math.sin(t * 1.87 + phase * 1.7) * 0.38
end

function CameraMath.forward(yaw: number, pitch: number): Vector3
	local cosPitch = math.cos(pitch)
	return Vector3.new(-math.sin(yaw) * cosPitch, math.sin(pitch), -math.cos(yaw) * cosPitch)
end

-- Camera right on the ground plane.
function CameraMath.right(yaw: number): Vector3
	return Vector3.new(math.cos(yaw), 0, -math.sin(yaw))
end

-- Inverse of forward(): the (yaw, pitch) looking along `direction` (need not be unit length).
function CameraMath.yawPitchFromDirection(direction: Vector3): (number, number)
	local magnitude = direction.Magnitude
	if magnitude < 1e-9 then
		return 0, 0
	end
	local unit = direction / magnitude
	return math.atan2(-unit.X, -unit.Z), math.asin(MathUtil.clamp(unit.Y, -1, 1))
end

return CameraMath
