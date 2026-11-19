--!strict
--[[
	FollowRig — the third-person follow camera (INKWAVE cameraRig.js `_follow`), pure: every world
	query goes through the injected Cast (CollisionProbe.Cast), so specs drive it against fake walls
	and the controller against workspace raycasts.

	Per step:
	* pivot = feet + form height (spring), horizontal critically damped springs with 72 % velocity
	  feed-forward and a small strafe look-ahead, vertical springs whose stiffness depends on
	  grounded / hop / fall / flight, an under-damped landing dip, snap on teleports;
	* boom = form length + modifiers (+ swim-speed and flight extras), damped, limited by the soft
	  15-ray probe (fast in, slow out, never past the line of sight or under a floor);
	* lens = pivot - forward * boom, lifted 0.6 studs, kept off floors just under it, slid over the
	  shoulder when the boom is forced short;
	* orientation = exactly the aim (yaw, pitch) plus the visual recoil kick.
	(2026-11-11, the 3RD PERSON match view's framing; reference/camera_view_setting/build/CHANGES.md) Optional inputs from
	CameraController/ThirdFrame: Shoulder = studs the lens sits right of the player (the forced-short slide still wins
	when wider; a wall on that side still limits it) and Lower = studs the pivot sits under the form height (through the
	same height spring). nil = 0 = the rig as before.
	(2026-11-11, third-person polish; reference/tps_polish/CHANGES.md) Optional inputs: RecoilYaw = a shot's sideways kick
	(radians, + = right), turned with RecoilKick and nothing else, so the aim ray agrees in both views (ONE recoil model:
	Shared.Weapons.Recoil through CameraController); Motion = 0..1 scale of the strafe look-ahead and the landing dip (the
	ViewMotion setting's "Reduced"). nil = 0 and 1 = the rig as before.
	(2026-11-11, weapon inspect in third person; reference/weapon_inspect/build/third/CHANGES.md) Optional input Center
	(CameraController:SetCloseUp) = 0..1 how far the lens comes back from over the shoulder: both shoulder offsets (the
	3RD PERSON view's and the forced-short slide) fade out by it, so the subject stands on the aim line. nil = 0.
	Roblox safety additions (CameraConfig.Collision.SafetyMargin): the pivot is pulled back toward the
	subject if geometry separates them (low ceilings), and a final pivot -> lens test keeps the lens
	in front of anything the probe rays missed. Together: the camera never clips through walls.
	Owner: Chat 02 (private helper of CameraController).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CameraConfig = require(ReplicatedStorage.Shared.Config.CameraConfig)
local CameraMath = require(script.Parent.CameraMath)
local CollisionProbe = require(script.Parent.CollisionProbe)
local MathUtil = require(ReplicatedStorage.Shared.Utilities.MathUtil)
local Spring = require(ReplicatedStorage.Shared.Utilities.Spring)

type Cast = CollisionProbe.Cast

export type FormProfile = "Kid" | "Squid" | "Submerged"

export type FollowInput = {
	Feet: Vector3, -- subject feet position
	Anchor: Vector3, -- a point inside the subject's collider (root centre), assumed to be free space
	Velocity: Vector3,
	Grounded: boolean,
	Profile: FormProfile,
	Flight: boolean, -- super-jump flight / scripted leaps
	Yaw: number, -- aim yaw (radians, CameraMath convention)
	Pitch: number, -- aim pitch (radians, positive up)
	RecoilKick: number, -- extra visual pitch (radians)
	BoomDelta: number, -- sum of boom modifiers (studs)
	-- (2026-11-11, CameraController/ThirdFrame: the 3RD PERSON match view) optional, nil = 0
	Shoulder: number?, -- studs the lens sits right of the player (over the right shoulder)
	Lower: number?, -- studs the pivot sits under the form height (the player stands higher on screen)
	-- (2026-11-11, weapon inspect in third person: CameraController:SetCloseUp) optional, nil = 0
	Center: number?, -- 0..1 the lens back from over the shoulder (1 = the subject on the aim line)
	-- (2026-11-11, third-person polish; reference/tps_polish) optional, nil = 0 / 1
	RecoilYaw: number?, -- a shot's sideways kick (radians, + = right): the shared recoil model's yaw, with RecoilKick
	Motion: number?, -- 0..1 scale of the rig's own extra motion (strafe look-ahead, landing dip): the ViewMotion setting
}

export type FollowOutput = {
	CFrame: CFrame,
	Pivot: Vector3, -- after the pivot safety test
	Lens: Vector3,
	Boom: number, -- boom spring length
	WantBoom: number,
	Hard: number, -- last probe results
	Soft: number,
	Floor: boolean,
	AutoKick: number, -- FOV kick this frame wants (INKWAVE kick units): swim speed, flight, take-off
}

local BOOM = CameraConfig.Boom
local PIVOT = CameraConfig.Pivot
local FOLLOW = CameraConfig.Follow
local COLLISION = CameraConfig.Collision
local SHOULDER = CameraConfig.Shoulder
local FOV = CameraConfig.Fov

type RigFields = {
	_snapped: boolean,
	_sx: number,
	_vx: number,
	_sy: number,
	_vy: number,
	_sz: number,
	_vz: number,
	_height: number,
	_heightVelocity: number,
	_side: number,
	_sideVelocity: number,
	_boom: number,
	_boomVelocity: number,
	_wantBoom: number,
	_lift: number,
	_liftVelocity: number,
	_shoulder: number,
	_dip: number,
	_dipVelocity: number,
	_lastTargetY: number?,
	_verticalVelocity: number,
	_takeoffY: number,
	_wasGrounded: boolean,
	_airVelocityY: number,
	_probe: CollisionProbe.ProbeResult,
	_output: FollowOutput,
}

local FollowRig = {}
FollowRig.__index = FollowRig

export type FollowRig = typeof(setmetatable({} :: RigFields, FollowRig))

function FollowRig.profileHeight(profile: FormProfile): number
	if profile == "Submerged" then
		return PIVOT.SubmergedHeight
	elseif profile == "Squid" then
		return PIVOT.SquidHeight
	end
	return PIVOT.KidHeight
end

function FollowRig.profileBoom(profile: FormProfile): number
	if profile == "Submerged" then
		return BOOM.Submerged
	elseif profile == "Squid" then
		return BOOM.Squid
	end
	return BOOM.Kid
end

function FollowRig.new(): FollowRig
	local fields: RigFields = {
		_snapped = false,
		_sx = 0,
		_vx = 0,
		_sy = 0,
		_vy = 0,
		_sz = 0,
		_vz = 0,
		_height = PIVOT.KidHeight,
		_heightVelocity = 0,
		_side = 0,
		_sideVelocity = 0,
		_boom = BOOM.Kid,
		_boomVelocity = 0,
		_wantBoom = BOOM.Kid,
		_lift = 0,
		_liftVelocity = 0,
		_shoulder = 0,
		_dip = 0,
		_dipVelocity = 0,
		_lastTargetY = nil,
		_verticalVelocity = 0,
		_takeoffY = 0,
		_wasGrounded = true,
		_airVelocityY = 0,
		_probe = CollisionProbe.newResult(),
		_output = {
			CFrame = CFrame.identity,
			Pivot = Vector3.zero,
			Lens = Vector3.zero,
			Boom = BOOM.Kid,
			WantBoom = BOOM.Kid,
			Hard = BOOM.Kid,
			Soft = BOOM.Kid,
			Floor = false,
			AutoKick = 0,
		},
	}
	return setmetatable(fields, FollowRig)
end

-- The next Step starts from rest on the subject (new character, respawn, mode change).
function FollowRig.Reset(self: FollowRig)
	self._snapped = false
end

function FollowRig.Snap(self: FollowRig, input: FollowInput)
	local height = FollowRig.profileHeight(input.Profile) - (input.Lower or 0) -- (2026-11-11) ThirdFrame's Lower
	local boom = FollowRig.profileBoom(input.Profile)
	self._sx, self._vx = input.Feet.X, 0
	self._sy, self._vy = input.Feet.Y + height, 0
	self._sz, self._vz = input.Feet.Z, 0
	self._height, self._heightVelocity = height, 0
	self._boom, self._boomVelocity = boom, 0
	self._wantBoom = boom
	self._side, self._sideVelocity = 0, 0
	self._lift, self._liftVelocity = 0, 0
	self._shoulder = 0
	self._dip, self._dipVelocity = 0, 0
	self._lastTargetY = nil
	self._verticalVelocity = 0
	self._takeoffY = input.Feet.Y
	self._wasGrounded = input.Grounded
	self._airVelocityY = 0
	self._snapped = true
end

local function stepPivot(self: FollowRig, dt: number, input: FollowInput): Vector3
	local feet = input.Feet
	local velocity = input.Velocity
	self._height, self._heightVelocity = Spring.step(
		self._height,
		self._heightVelocity,
		FollowRig.profileHeight(input.Profile) - (input.Lower or 0), -- (2026-11-11) ThirdFrame's Lower
		PIVOT.HeightOmega,
		dt
	)

	-- Horizontal: critically damped, velocity feed-forward cancels most of the steady lag.
	local omegaH = if input.Flight then FOLLOW.FlightHorizontalOmega else FOLLOW.HorizontalOmega
	local lead = FOLLOW.FeedForward * 2 / omegaH
	local right = CameraMath.right(input.Yaw)
	local lateral = velocity.X * right.X + velocity.Z * right.Z
	local motion = input.Motion or 1 -- (2026-11-11, third-person polish) the ViewMotion setting scales the extras
	local sideTarget = if input.Flight
		then 0
		else MathUtil.clamp(lateral * FOLLOW.StrafeLookAheadTime, -FOLLOW.StrafeLookAheadMax, FOLLOW.StrafeLookAheadMax) * motion
	self._side, self._sideVelocity =
		Spring.step(self._side, self._sideVelocity, sideTarget, FOLLOW.StrafeLookAheadOmega, dt)
	local targetX = feet.X + velocity.X * lead + right.X * self._side
	local targetZ = feet.Z + velocity.Z * lead + right.Z * self._side
	local targetY = feet.Y + self._height

	-- Teleports (respawn, recovery) snap instead of gliding across the map.
	if
		math.abs(self._sx - feet.X) + math.abs(self._sz - feet.Z) > FOLLOW.SnapDistance
		or math.abs(self._sy - targetY) > FOLLOW.SnapDistance
	then
		self._sx, self._vx = feet.X, 0
		self._sz, self._vz = feet.Z, 0
		self._sy, self._vy = targetY, 0
		self._lastTargetY = nil
		self._verticalVelocity = 0
	end
	self._sx, self._vx = Spring.step(self._sx, self._vx, targetX, omegaH, dt)
	self._sz, self._vz = Spring.step(self._sz, self._vz, targetZ, omegaH, dt)

	-- Vertical: firm on the ground, soft through ordinary hops, firm again for falls and flights.
	-- The feed-forward velocity is low-passed: raw per-frame differences buzz on contact wobble.
	local lastTargetY = self._lastTargetY
	local fresh = lastTargetY == nil or not (dt > 0)
	local rawVelocity = 0
	if not fresh then
		rawVelocity = MathUtil.clamp(
			(targetY - (lastTargetY :: number)) / dt,
			-FOLLOW.VerticalVelocityClamp,
			FOLLOW.VerticalVelocityClamp
		)
	end
	self._lastTargetY = targetY
	self._verticalVelocity = if fresh
		then 0
		else MathUtil.damp(self._verticalVelocity, rawVelocity, FOLLOW.VerticalVelocitySmoothing, dt)
	local climbing = input.Profile == "Submerged" and not input.Grounded
	local omegaV, leadV = FOLLOW.GroundedOmega, FOLLOW.GroundedLead
	if input.Grounded or climbing then
		self._takeoffY = feet.Y
	elseif input.Flight then
		omegaV, leadV = FOLLOW.FlightOmega, FOLLOW.FlightLead
	elseif feet.Y < self._takeoffY - FOLLOW.FallBelowTakeoff then
		omegaV, leadV = FOLLOW.FallingOmega, FOLLOW.FallingLead
	else
		omegaV, leadV = FOLLOW.HopOmega, FOLLOW.HopLead
	end
	self._sy, self._vy =
		Spring.step(self._sy, self._vy, targetY + self._verticalVelocity * leadV * 2 / omegaV, omegaV, dt)

	-- Landing dip: one soft settle with weight, no bob.
	if input.Grounded and not self._wasGrounded then
		local landSpeed = -self._airVelocityY
		if landSpeed > FOLLOW.DipMinSpeed then
			self._dipVelocity -=
				MathUtil.clamp((landSpeed - FOLLOW.DipMinSpeed) * FOLLOW.DipImpulsePerSpeed, 0, FOLLOW.DipMaxImpulse) * motion
		end
	end
	if not input.Grounded then
		self._airVelocityY = velocity.Y
	end
	self._wasGrounded = input.Grounded
	self._dip, self._dipVelocity =
		Spring.stepDamped(self._dip, self._dipVelocity, 0, FOLLOW.DipOmega, FOLLOW.DipZeta, dt)
	local dip = MathUtil.clamp(self._dip, FOLLOW.DipMin, FOLLOW.DipMax)
	return Vector3.new(self._sx, self._sy + dip, self._sz)
end

local function autoFovKick(input: FollowInput, horizontalSpeed: number): number
	if input.Profile == "Submerged" then
		return MathUtil.clamp(
			(horizontalSpeed - FOV.SwimKickStartSpeed) * FOV.SwimKickPerSpeed,
			0,
			FOV.SwimKickMax
		)
	elseif input.Flight then
		return FOV.FlightKick
	elseif not input.Grounded and input.Velocity.Y > FOV.TakeoffMinVerticalSpeed then
		return FOV.TakeoffKick
	end
	return 0
end

local function wantedBoom(input: FollowInput, horizontalSpeed: number): number
	local want = FollowRig.profileBoom(input.Profile) + input.BoomDelta
	if input.Profile == "Submerged" then
		local ramp = (horizontalSpeed - BOOM.SwimExtraStartSpeed) / (BOOM.SwimExtraFullSpeed - BOOM.SwimExtraStartSpeed)
		want += MathUtil.clamp(ramp, 0, 1) * BOOM.SwimExtra
	end
	if input.Flight then
		want += BOOM.FlightExtra
	end
	return want
end

-- Pulls `point` back toward `from` if geometry separates them (keeps SafetyMargin from the surface).
local function clearLine(from: Vector3, point: Vector3, cast: Cast): Vector3
	local offset = point - from
	local length = offset.Magnitude
	if length < 1e-3 then
		return point
	end
	local hit = cast(from, offset)
	if hit == nil then
		return point
	end
	return from + offset * (math.max(0, hit - COLLISION.SafetyMargin) / length)
end

-- Height of the floor just under `lens` if it is low enough to count (not a wall top near the pivot).
local function floorLift(lens: Vector3, pivotY: number, cast: Cast): number
	local origin = lens + Vector3.yAxis * COLLISION.LensFloorProbeAbove
	local distance = cast(origin, Vector3.yAxis * -(COLLISION.LensFloorProbeAbove + COLLISION.LensFloorProbeDepth))
	if distance == nil then
		return 0
	end
	local floorY = origin.Y - distance
	if floorY >= pivotY - COLLISION.LensFloorIgnoreBelowPivot then
		return 0
	end
	return math.max(0, floorY + COLLISION.LensFloorClearance - lens.Y)
end

function FollowRig.Step(self: FollowRig, dt: number, input: FollowInput, cast: Cast): FollowOutput
	if not self._snapped then
		self:Snap(input)
	end
	local pivot = clearLine(input.Anchor, stepPivot(self, dt, input), cast)
	local horizontalSpeed = Vector2.new(input.Velocity.X, input.Velocity.Z).Magnitude

	-- Boom: soft probe, fast in / slow out.
	self._wantBoom = MathUtil.damp(self._wantBoom, wantedBoom(input, horizontalSpeed), BOOM.WantSmoothing, dt)
	local forward = CameraMath.forward(input.Yaw, input.Pitch)
	local probe = CollisionProbe.probe(pivot, -forward, math.max(self._wantBoom, BOOM.Min), cast, self._probe)
	self._boom, self._boomVelocity = CollisionProbe.resolveBoom(self._boom, self._boomVelocity, probe, dt)
	local lens = pivot - forward * self._boom + Vector3.yAxis * PIVOT.LensLift

	-- Keep the lens off real floors just under it (not wall tops at head height).
	local liftTarget = floorLift(lens, pivot.Y, cast)
	local liftOmega = if liftTarget > self._lift then COLLISION.LensFloorRiseOmega else COLLISION.LensFloorFallOmega
	self._lift, self._liftVelocity = Spring.step(self._lift, self._liftVelocity, liftTarget, liftOmega, dt)
	lens += Vector3.yAxis * self._lift

	-- Over the shoulder when the boom is forced short, never into a wall on that side.
	local right = CameraMath.right(input.Yaw)
	local close = MathUtil.smoothstep(SHOULDER.StartBoom, SHOULDER.FullBoom, self._boom)
	-- (2026-11-11) or the 3RD PERSON match view's own shoulder offset (input.Shoulder, ThirdFrame), whichever is wider
	local shoulderTarget = math.max(SHOULDER.MaxOffset * close, input.Shoulder or 0)
	-- (2026-11-11, weapon inspect in third person) a close-up brings the lens back over the subject (input.Center)
	local center = input.Center
	if center ~= nil and center > 0 then
		shoulderTarget *= 1 - math.min(center, 1)
	end
	if shoulderTarget > 0.04 then
		local hit = cast(lens, right * (shoulderTarget + SHOULDER.WallClearance))
		if hit ~= nil then
			shoulderTarget = math.max(0, hit - SHOULDER.WallClearance)
		end
	end
	self._shoulder = MathUtil.damp(self._shoulder, shoulderTarget, SHOULDER.Smoothing, dt)
	if self._shoulder > 1e-3 then
		lens += right * self._shoulder
	end

	-- Final guarantee: nothing between the pivot and the lens.
	lens = clearLine(pivot, lens, cast)

	local output = self._output
	-- (2026-11-11, third-person polish) a shot's kick: the pitch as before, plus its sideways part (+ = right)
	output.CFrame = CFrame.new(lens)
		* CFrame.fromOrientation(input.Pitch + input.RecoilKick, input.Yaw - (input.RecoilYaw or 0), 0)
	output.Pivot = pivot
	output.Lens = lens
	output.Boom = self._boom
	output.WantBoom = self._wantBoom
	output.Hard = probe.Hard
	output.Soft = probe.Soft
	output.Floor = probe.Floor
	output.AutoKick = autoFovKick(input, horizontalSpeed)
	return output
end

-- (2026-11-12, weapon inspect in third person; seen live: a wall behind the player left the close-up's lens 1.8 studs
-- from the head) The boom a close-up would settle on right now: the collision probe from the pivot `lower` studs under
-- the profile's own height, straight above the feet, along the boom for `want` studs. Returns the probe's soft limit
-- (<= want). Pure: the world query is the injected `cast`. Nothing of the rig's own state is read or written.
function FollowRig.closeUpRoom(input: FollowInput, lower: number, want: number, cast: Cast): number
	local feet = input.Feet
	local pivot = Vector3.new(feet.X, feet.Y + FollowRig.profileHeight(input.Profile) - lower, feet.Z)
	local back = -CameraMath.forward(input.Yaw, input.Pitch)
	local probe = CollisionProbe.probe(pivot, back, math.max(want, BOOM.Min), cast, CollisionProbe.newResult())
	return probe.Soft
end

return FollowRig
