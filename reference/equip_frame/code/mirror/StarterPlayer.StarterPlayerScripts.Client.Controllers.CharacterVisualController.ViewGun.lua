--!strict
--[[
	ViewGun — the held gun in first person (2026-10-10, user request: "add the gun to first person view"), pure: where
	the local puppet's held gun model sits in front of the first-person camera this frame. The model convention is
	ReplicatedStorage.WeaponModels': PrimaryPart "Grip" at the palm, -Z = barrel forward, +Y = top, Grip.Muzzle at
	the barrel tip. CharacterVisualController places the puppet's own gun parts at the returned Grip right after the
	camera is written (CameraController.Rendered), so the model the puppet holds (its skin, slot swaps, the grenade)
	is the one on screen, and its Muzzle - where muzzle FX and shot trails start - is the visible barrel tip.

	* position: camera position + camera rotation * Offset (bottom right), eased to ZoomOffset (centred under the
	  crosshair) while aiming down sights;
	* rotation: follows the view at SwayRate and is never more than SwayMax degrees behind (weight when turning);
	* reloading drops and tilts it (ReloadDrop studs, ReloadTilt / ReloadRoll degrees), eased;
	* (2026-10-10, the user's reference video) at the hip it is turned toward the crosshair and canted in (HipAngles),
	  straightened while aiming down sights;
	* `Clearance` (the free distance in front of the eye) pulls it back so the barrel stays WallGap short of a wall,
	  at most PullMax studs;
	* (2026-10-10, gun inspect: first person) `Inspect`, the gun inspect's offset (InspectMotion Pose.View, from the
	  local puppet's animator), is applied last, with the sway and the bob still on top.
	(2026-10-11, walk anim polish; the user: "fix the walking/running animation ... add an extra animation ... making
	the gun look more smoothly when a user is walking/running"; reference/walk_anim) The gun used to sit almost still on
	screen while walking: a 0.05-stud bob on its own clock, out of step with the head bob, with a hard corner at the top
	of every dip. Now it moves like a carried weight:
	* stride bob: on the camera's own head-bob clock (`Stride`, CameraController:GetFirstPersonStride), trailing it by
	  BobLag, the gun swings along a smooth U (side to side once per two steps, lowest as it crosses the middle) with
	  a little dip of the muzzle, yaw and roll (BobAmount, BobAngles), full at BobSpeed;
	* run carry: at a run (Run.From .. full speed, on the ground) the gun tucks a little lower, in and canted (Run);
	  shooting or holding aim (`Aiming`) and aiming down sights bring it straight back up;
	* inertia: the gun trails the body's velocity on an under-damped spring (Inertia): it eases back when you set off,
	  swings past when you stop, drifts against a strafe and rolls into it, sinks while you rise and floats while you
	  fall, and dips on landing (harder from higher);
	* look sway: while it trails a turn it also slides a little toward the side it lags on (LookShift);
	* breathing: standing still it drifts on a slow figure eight (Breath).
	Aiming down sights keeps only a small share of every layer. `Center` (the gun's box centre in its Grip frame)
	is where the inspect turns the gun (2026-10-11: about its middle, not the palm, so it never swings into the eye).
	Numbers: CameraConfig.FirstPerson.Gun.
	Owner: settings live build (2026-10-10; reference/settings_live/CHANGES.md).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CameraConfig = require(ReplicatedStorage.Shared.Config.CameraConfig)
local MathUtil = require(ReplicatedStorage.Shared.Utilities.MathUtil)
local Spring = require(ReplicatedStorage.Shared.Utilities.Spring)

local FIRST = CameraConfig.FirstPerson
local GUN = FIRST.Gun
local RUN = GUN.Run
local INERTIA = GUN.Inertia
local BREATH = GUN.Breath
local TAU = 2 * math.pi
local BOB_LAG = math.rad(GUN.BobLag)

export type State = {
	Rotation: CFrame?, -- the gun's lagged rotation (nil = start on the view)
	Phase: number, -- stride phase (radians) when no camera stride is given
	Bob: number, -- 0..1 bob strength
	Zoom: number, -- 0..1 toward ZoomOffset
	Reload: number, -- 0..1 reload pose
	Pull: number, -- studs pulled back from a wall
	-- (2026-10-11) the walk / run feel
	Run: number, -- 0..1 run carry
	Breath: number, -- seconds on the breathing clock
	Sway: Vector3, -- inertia spring: position offset in camera space (studs)
	SwayV: Vector3,
	Tilt: Vector3, -- inertia spring: pitch / yaw / roll (radians)
	TiltV: Vector3,
	Air: boolean, -- airborne on the last step
	Fall: number, -- fastest fall speed of this time in the air (studs/s)
}

export type Input = {
	Camera: CFrame, -- the rendered first-person camera
	Speed: number, -- the body's horizontal speed (studs/s; used when Velocity is nil)
	Grounded: boolean,
	Zoomed: boolean, -- aiming down sights
	Reloading: boolean,
	Length: number, -- grip -> muzzle along the barrel (studs)
	Clearance: number?, -- free distance in front of the eye along the view (nil = open)
	Inspect: CFrame?, -- (2026-10-10, gun inspect) the inspect's offset in the Grip frame (nil = none)
	-- (2026-10-11, walk anim polish)
	Velocity: Vector3?, -- the body's world velocity (studs/s; nil = Speed straight ahead, no inertia)
	Stride: number?, -- the camera's head-bob phase (radians; nil = the gun keeps its own)
	Aiming: number?, -- 0..1 shooting / holding aim (the run carry comes back up)
	Center: Vector3?, -- the gun's box centre in its Grip frame: the inspect turns about it (nil = the grip)
}

local ViewGun = {}

function ViewGun.new(): State
	return {
		Rotation = nil,
		Phase = 0,
		Bob = 0,
		Zoom = 0,
		Reload = 0,
		Pull = 0,
		Run = 0,
		Breath = 0,
		Sway = Vector3.zero,
		SwayV = Vector3.zero,
		Tilt = Vector3.zero,
		TiltV = Vector3.zero,
		Air = false,
		Fall = 0,
	}
end

-- The next step starts on the view (leaving first person, a new gun).
function ViewGun.reset(state: State)
	state.Rotation = nil
	state.Bob = 0
	state.Zoom = 0
	state.Reload = 0
	state.Pull = 0
	state.Run = 0
	state.Sway, state.SwayV = Vector3.zero, Vector3.zero
	state.Tilt, state.TiltV = Vector3.zero, Vector3.zero
	state.Air = false
	state.Fall = 0
end

-- How far in front of the eye the barrel reaches (grip forward offset + barrel + the wall gap): the probe length.
function ViewGun.reach(length: number): number
	return math.max(-GUN.Offset.Z, -GUN.ZoomOffset.Z) + length + GUN.WallGap
end

local function smoothstep(x: number): number
	local t = math.clamp(x, 0, 1)
	return t * t * (3 - 2 * t)
end

local function clampVector(v: Vector3, limit: Vector3): Vector3
	return Vector3.new(math.clamp(v.X, -limit.X, limit.X), math.clamp(v.Y, -limit.Y, limit.Y), math.clamp(v.Z, -limit.Z, limit.Z))
end

local function angles(degrees: Vector3, scale: number): CFrame
	return CFrame.Angles(math.rad(degrees.X * scale), math.rad(degrees.Y * scale), math.rad(degrees.Z * scale))
end

-- The gun's Grip CFrame this frame.
function ViewGun.step(state: State, dt: number, input: Input): CFrame
	local camera = input.Camera
	local rotation = camera.Rotation
	local step = if dt > 0 then dt else 0

	-- Sway: the rotation trails the view a little, never more than SwayMax.
	local lagged = state.Rotation
	if lagged == nil or step <= 0 then
		lagged = rotation
	else
		lagged = (lagged :: CFrame):Lerp(rotation, 1 - math.exp(-GUN.SwayRate * step))
		local axis, angle = rotation:ToObjectSpace(lagged):ToAxisAngle()
		local limit = math.rad(GUN.SwayMax)
		if angle > limit then
			lagged = rotation * CFrame.fromAxisAngle(axis, limit)
		end
	end
	state.Rotation = lagged

	state.Zoom = MathUtil.damp(state.Zoom, if input.Zoomed then 1 else 0, GUN.ZoomRate, step)
	state.Reload = MathUtil.damp(state.Reload, if input.Reloading then 1 else 0, GUN.ReloadRate, step)
	local zoom = smoothstep(state.Zoom)
	local hipK = 1 - zoom

	-- (2026-10-11) the body's motion in the camera's frame
	local velocity = input.Velocity
	local speed = if velocity ~= nil then Vector2.new(velocity.X, velocity.Z).Magnitude else input.Speed
	local localVelocity = if velocity ~= nil then rotation:VectorToObjectSpace(velocity) else Vector3.zero
	local speed01 = math.clamp(speed / GUN.BobSpeed, 0, 1)
	local grounded = input.Grounded
	state.Bob = MathUtil.damp(state.Bob, if grounded then speed01 else 0, GUN.BobRate, step)
	local stride = input.Stride
	if stride == nil then
		-- no camera clock: the same rate as the head bob (half a cycle per step)
		state.Phase = (state.Phase + speed * step * FIRST.BobFrequency * math.pi) % TAU
		stride = state.Phase
	end

	-- Stride bob: a U trailing the eye's steps (lowest crossing the middle, highest at either side).
	local psi = (stride :: number) - BOB_LAG
	local side, low = math.sin(psi), math.cos(psi)
	low = low * low - 0.5 -- -0.5 .. 0.5, mean 0: no drift as the bob fades in or out
	local bobK = state.Bob * (1 - (1 - GUN.BobZoom) * zoom)
	local bobOffset = Vector3.new(-side * GUN.BobAmount.X, -low * GUN.BobAmount.Y, 0) * bobK
	local bobTurn = CFrame.Angles(
		math.rad(-low * GUN.BobAngles.X * bobK),
		math.rad(side * GUN.BobAngles.Y * bobK),
		math.rad(side * GUN.BobAngles.Z * bobK)
	)

	-- Run carry: tucked lower, in and canted at a run; shooting, aiming and ADS bring it back up.
	local aiming = math.clamp(input.Aiming or 0, 0, 1)
	local running = if grounded then smoothstep((speed01 - RUN.From) / (1 - RUN.From)) else 0
	local runWant = running * (1 - aiming) * (if input.Zoomed then 0 else 1)
	state.Run = MathUtil.damp(state.Run, runWant, if runWant > state.Run then RUN.RateIn else RUN.RateOut, step)
	local runK = smoothstep(state.Run)

	-- Inertia: an under-damped spring toward a lag behind the body's velocity; a landing kicks it down.
	local swayTarget = clampVector(-localVelocity * INERTIA.Scale, INERTIA.Max)
	local strafe = math.clamp(localVelocity.X / GUN.BobSpeed, -1, 1)
	local rise = math.clamp(-localVelocity.Y * INERTIA.RisePitch, -INERTIA.MaxPitch, INERTIA.MaxPitch)
	local tiltTarget = Vector3.new(math.rad(rise), 0, math.rad(-strafe * INERTIA.StrafeRoll))
	if not grounded then
		state.Air = true
		state.Fall = math.max(state.Fall, -(if velocity ~= nil then velocity.Y else 0))
	elseif state.Air then
		state.Air = false
		local kick = math.min(math.max(state.Fall - INERTIA.LandFrom, 0) * INERTIA.Land, INERTIA.LandMax)
		state.SwayV += Vector3.new(0, -kick, 0)
		state.TiltV += Vector3.new(-kick * INERTIA.LandPitch, 0, 0)
		state.Fall = 0
	end
	if step > 0 then
		state.Sway, state.SwayV = Spring.stepDamped(state.Sway, state.SwayV, swayTarget, INERTIA.Omega, INERTIA.Zeta, step)
		state.Tilt, state.TiltV = Spring.stepDamped(state.Tilt, state.TiltV, tiltTarget, INERTIA.Omega, INERTIA.Zeta, step)
	end
	local inertiaK = 1 - (1 - INERTIA.Zoom) * zoom

	-- Look sway: slid toward the side the rotation lags on.
	local lagX, lagY = rotation:ToObjectSpace(lagged):ToOrientation()
	local lookOffset = Vector3.new(-lagY, lagX, 0) * GUN.LookShift * hipK

	-- Breathing: a slow figure eight while standing.
	state.Breath = (state.Breath + step) % (1000 / BREATH.Hz)
	local idleK = (1 - state.Bob) * (1 - 0.8 * zoom)
	local w = TAU * BREATH.Hz * state.Breath
	local breathOffset = Vector3.new(math.sin(w) * BREATH.Amount.X, math.sin(2 * w) * BREATH.Amount.Y, 0) * idleK
	local breathRoll = math.rad(math.sin(w) * BREATH.Roll * idleK)

	local offset = GUN.Offset:Lerp(GUN.ZoomOffset, zoom)
	-- Pull back from a wall in front of the eye so the barrel stays out of it.
	local need = -offset.Z + input.Length + GUN.WallGap
	local clearance = input.Clearance
	local wantPull = if clearance ~= nil then math.clamp(need - clearance, 0, GUN.PullMax) else 0
	state.Pull = MathUtil.damp(state.Pull, wantPull, GUN.PullRate, step)
	offset += bobOffset
		+ RUN.Offset * runK
		+ state.Sway * inertiaK
		+ lookOffset
		+ breathOffset
		+ Vector3.new(0, -GUN.ReloadDrop * state.Reload, state.Pull)
	local tilt = CFrame.Angles(math.rad(GUN.ReloadTilt * state.Reload), 0, math.rad(GUN.ReloadRoll * state.Reload))
	-- (2026-10-10, reference video) hip fire: turned toward the crosshair and canted in; straight while aiming
	local hip = angles(GUN.HipAngles, hipK)
	local tiltK = state.Tilt * inertiaK
	local motion = bobTurn
		* angles(RUN.Angles, runK)
		* CFrame.Angles(tiltK.X, tiltK.Y, tiltK.Z + breathRoll)
	local grip = CFrame.new(camera.Position + rotation * offset) * lagged * hip * tilt * motion
	local inspect = input.Inspect
	if inspect ~= nil then
		-- (2026-10-10, gun inspect: first person; 2026-10-11 about the gun's centre) the inspect's move, and its turn
		-- about the gun's middle
		local center = input.Center or Vector3.zero
		grip *= CFrame.new(inspect.Position + center) * inspect.Rotation * CFrame.new(-center)
	end
	return grip
end

return table.freeze(ViewGun)
