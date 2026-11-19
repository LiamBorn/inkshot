--!strict
--[[
	CameraEffects — visual recoil and trauma shake (INKWAVE cameraRig.js recoil/addShake/update), pure.
	* Recoil: a pitch-up kick on an exact critically damped spring; the aim ray is taken from the
	  rendered camera, so it is real (tiny) recoil. Amounts are INKWAVE units (blaster 0.012, roller
	  flick 0.007, charger 0.005 + 0.013 * charge).
	* Shake: trauma fed in over a few frames (never pops in on one frame), decaying linearly;
	  intensity = trauma^2 * CameraShake setting; smooth two-sine noise on pitch/yaw/roll/translation.
	Owner: Chat 02 (private helper of CameraController).
	(2026-11-11, first-person polish: "Adding recoil to all the weapons"; reference/fps_polish/CHANGES.md) addKick: a
	shot's kick given as the PEAK it reaches from rest (radians up, radians to the right), on the same critically
	damped spring with the gun's own stiffness (Shared/Config/RecoilConfig per gun), plus a side (yaw) spring and a
	field-of-view punch that dies away. stepRecoil still returns the pitch kick; the yaw is state.Yaw and the punch
	state.Fov. addRecoil (INKWAVE units) is unchanged and still used by guns without a recoil profile.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CameraConfig = require(ReplicatedStorage.Shared.Config.CameraConfig)
local RecoilConfig = require(ReplicatedStorage.Shared.Config.RecoilConfig) -- (2026-11-11, first-person polish)
local CameraMath = require(script.Parent.CameraMath)
local MathUtil = require(ReplicatedStorage.Shared.Utilities.MathUtil)
local Spring = require(ReplicatedStorage.Shared.Utilities.Spring)

export type RecoilState = {
	Kick: number, -- radians
	Velocity: number, -- radians/s
	-- (2026-11-11, first-person polish) the side kick (radians, + = the view turns right), the kick spring's stiffness
	-- (nil = CameraConfig.Recoil.Omega) and the field-of-view punch (vertical degrees)
	Yaw: number,
	YawVelocity: number,
	Omega: number?,
	Fov: number,
}

export type ShakeState = {
	Trauma: number, -- 0..1
	Pending: number, -- trauma still to be fed in
	Time: number, -- continuous noise time (never reseeded mid-shake)
}

local RECOIL = CameraConfig.Recoil
local SHAKE = CameraConfig.Shake
local KICK = (RecoilConfig :: any).Camera -- (2026-11-11, first-person polish)
local E = math.exp(1)

local CameraEffects = {}

function CameraEffects.newRecoil(): RecoilState
	return { Kick = 0, Velocity = 0, Yaw = 0, YawVelocity = 0, Omega = nil, Fov = 0 }
end

function CameraEffects.addRecoil(state: RecoilState, amount: number)
	state.Omega = nil -- INKWAVE units ride the default spring
	state.Velocity = math.min(state.Velocity + amount * math.rad(RECOIL.ImpulseGain), math.rad(RECOIL.MaxVelocity))
end

--[[
	(2026-11-11, first-person polish) A shot's kick by its peak: `pitch` radians up and `yaw` radians to the right are
	what ONE kick reaches from rest (a critically damped spring kicked at v peaks at v / (omega e), 1 / omega s later);
	`omega` = the gun's spring (nil = CameraConfig.Recoil.Omega); `fov` = vertical degrees of punch. Rapid fire adds up
	but cannot run away (RecoilConfig.Camera.MaxVelocity) and the rendered kick stays clamped.
]]
function CameraEffects.addKick(state: RecoilState, pitch: number, yaw: number?, omega: number?, fov: number?)
	local w = if omega ~= nil and omega > 0 then omega else RECOIL.Omega
	local limit = math.rad(KICK.MaxVelocity)
	state.Omega = w
	state.Velocity = math.clamp(state.Velocity + pitch * w * E, -limit, limit)
	if yaw ~= nil and yaw ~= 0 then
		state.YawVelocity = math.clamp(state.YawVelocity + yaw * w * E, -limit, limit)
	end
	if fov ~= nil and fov > 0 then
		state.Fov = math.min(state.Fov + fov, KICK.MaxFov)
	end
end

-- Advances the kick spring and returns the pitch kick in radians (clamped).
function CameraEffects.stepRecoil(state: RecoilState, dt: number): number
	local omega = state.Omega or RECOIL.Omega
	state.Kick, state.Velocity = Spring.step(state.Kick, state.Velocity, 0, omega, dt)
	-- (2026-11-11, first-person polish) the side kick and the field-of-view punch
	if state.Yaw ~= 0 or state.YawVelocity ~= 0 then
		local limit = math.rad(KICK.MaxYaw)
		local side, velocity = Spring.step(state.Yaw, state.YawVelocity, 0, omega, dt)
		if math.abs(side) < 1e-6 and math.abs(velocity) < 1e-5 then
			side, velocity = 0, 0
		end
		state.Yaw, state.YawVelocity = MathUtil.clamp(side, -limit, limit), velocity
	end
	if state.Fov ~= 0 and dt > 0 then
		local punch = state.Fov * math.exp(-KICK.FovReturn * dt)
		state.Fov = if punch < 0.005 then 0 else punch
	end
	return MathUtil.clamp(state.Kick, math.rad(RECOIL.MinKick), math.rad(RECOIL.MaxKick))
end

function CameraEffects.newShake(): ShakeState
	return { Trauma = 0, Pending = 0, Time = 0 }
end

-- Full strength within FullRadius of the camera, fading to nothing FalloffRange further out.
function CameraEffects.shakeFalloff(distance: number): number
	return MathUtil.clamp(1 - (distance - SHAKE.FullRadius) / SHAKE.FalloffRange, 0, 1)
end

-- Adds trauma; `distance` (from the camera to the source) applies the positional falloff.
function CameraEffects.addShake(state: ShakeState, amount: number, distance: number?)
	local scaled = amount
	if distance ~= nil then
		scaled *= CameraEffects.shakeFalloff(distance)
	end
	if scaled <= 0 then
		return
	end
	state.Pending = math.min(1 - state.Trauma, state.Pending + scaled * SHAKE.InputScale)
end

function CameraEffects.stepShake(state: ShakeState, dt: number)
	state.Time += dt
	if state.Pending > 0 then
		local fed = math.min(state.Pending, dt * SHAKE.FeedRate)
		state.Trauma = math.min(1, state.Trauma + fed)
		state.Pending -= fed
	else
		state.Trauma = math.max(0, state.Trauma - dt * SHAKE.DecayRate)
	end
end

function CameraEffects.shakeIntensity(state: ShakeState, settingScale: number): number
	return state.Trauma * state.Trauma * settingScale
end

-- Applies the shake to a camera pose (local pitch, yaw, roll, then a sideways/vertical offset).
function CameraEffects.applyShake(cframe: CFrame, time: number, intensity: number): CFrame
	if intensity <= SHAKE.MinIntensity then
		return cframe
	end
	local t = time * SHAKE.NoiseRate
	local phase = SHAKE.Phase
	local rotated = cframe
		* CFrame.Angles(CameraMath.noise(t, phase) * math.rad(SHAKE.Pitch) * intensity, 0, 0)
		* CFrame.Angles(0, CameraMath.noise(t * 1.13, phase + 3.1) * math.rad(SHAKE.Yaw) * intensity, 0)
		* CFrame.Angles(0, 0, CameraMath.noise(t * 0.87, phase + 7.7) * math.rad(SHAKE.Roll) * intensity)
	local sideways = CameraMath.noise(t * 1.07, phase + 11) * SHAKE.Translation * intensity
	local vertical = CameraMath.noise(t * 0.93, phase + 19) * SHAKE.Translation * intensity
	return rotated + rotated.RightVector * sideways + Vector3.yAxis * vertical
end

return CameraEffects
