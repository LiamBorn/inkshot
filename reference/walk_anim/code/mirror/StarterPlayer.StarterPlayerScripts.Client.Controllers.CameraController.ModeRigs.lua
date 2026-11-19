--!strict
--[[
	ModeRigs — the non-follow camera modes, pure (geometry through the injected Cast):
	* Spectate (the death cam; wave H, Chat 40 — replaces INKWAVE cameraRig.js `_spectate`):
	    Hold    the first HoldTime seconds: the lens stays where it was and turns to the splat spot (the cut-in)
	    Follow  while a focus (the killer) is given: a smooth third-person follow behind and above it, looking
	            where it looks (its facing, damped), the boom shortened by the gameplay camera's soft collision
	            probe (CollisionProbe) and the pivot kept under any ceiling over it
	    Orbit   without a focus (no killer, or the killer was lost): a slow orbit of the spot, pulled in when
	            occluded
	  Every change of kind blends (eased) from the last pose, and a blended lens is kept in front of any surface
	  seen from the new pose's focus point, so the camera never ends up inside or behind a wall.
	* Overview (end-of-match crane, cameraRig.js `_overview`): springs up to a high pose over the map
	  centre, starting from rest where the camera was.
	Owner: Chat 02 (private helper of CameraController); the death cam: Chat 40.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CameraConfig = require(ReplicatedStorage.Shared.Config.CameraConfig)
local CameraMath = require(script.Parent.CameraMath)
local CollisionProbe = require(script.Parent.CollisionProbe)
local MathUtil = require(ReplicatedStorage.Shared.Utilities.MathUtil)
local Spring = require(ReplicatedStorage.Shared.Utilities.Spring)

type Cast = CollisionProbe.Cast

-- The followed combatant this frame (the killer's character root).
export type SpectateFocus = {
	Feet: Vector3,
	Center: Vector3, -- the root centre: the pivot is kept on its side of any ceiling
	Look: Vector3, -- its facing (flattened; any length)
}

export type SpectateKind = "Hold" | "Follow" | "Orbit"

export type SpectateState = {
	Time: number, -- seconds since the death cam started
	Kind: SpectateKind,
	LookAt: Vector3, -- Hold / Orbit: the smoothed look point
	Position: Vector3, -- Hold / Orbit: the smoothed lens
	Pivot: Vector3?, -- Follow: the smoothed pivot (nil: snaps on the next follow frame)
	Yaw: number, -- Follow: the smoothed yaw (CameraMath conventions)
	Boom: number, -- Follow: boom length after collision
	BoomVelocity: number,
	Orbit: number, -- Orbit: angle about +Y (radians)
	Center: Vector3?, -- Orbit: the (gliding) centre
	Probe: CollisionProbe.ProbeResult,
	BlendFrom: CFrame?, -- the pose a kind change blends from
	BlendTime: number,
	BlendDuration: number,
	Last: CFrame, -- the last pose returned
	Focus: Vector3, -- what the lens looks at (camera Focus; the point blends are kept clear from)
}

export type OverviewState = {
	Position: Vector3,
	Velocity: Vector3,
}

local SPECTATE = CameraConfig.Spectate
local OVERVIEW = CameraConfig.Overview
local COLLISION = CameraConfig.Collision

local ModeRigs = {}

local function lookAt(position: Vector3, target: Vector3, fallback: CFrame): CFrame
	if (target - position).Magnitude < 1e-3 then
		return fallback.Rotation + position
	end
	return CFrame.lookAt(position, target)
end

-- `to`, or the point SafetyMargin short of the first surface between `from` and `to`.
local function clearOf(from: Vector3, to: Vector3, cast: Cast): Vector3
	local offset = to - from
	local distance = offset.Magnitude
	if distance < 1e-3 then
		return to
	end
	local hit = cast(from, offset)
	if hit == nil then
		return to
	end
	return from + offset * (math.max(0, hit - COLLISION.SafetyMargin) / distance)
end

-- Yaw (CameraMath conventions) of a direction's ground projection, or nil when it is (near) vertical.
local function flatYaw(direction: Vector3): number?
	if Vector3.new(direction.X, 0, direction.Z).Magnitude < 1e-3 then
		return nil
	end
	return math.atan2(-direction.X, -direction.Z)
end

function ModeRigs.newSpectate(cameraCFrame: CFrame, spot: Vector3): SpectateState
	local look = spot + Vector3.yAxis * SPECTATE.LookHeight
	local distance = math.max((look - cameraCFrame.Position).Magnitude, 1)
	return {
		Time = 0,
		Kind = "Hold",
		LookAt = cameraCFrame.Position + cameraCFrame.LookVector * distance,
		Position = cameraCFrame.Position,
		Pivot = nil,
		Yaw = 0,
		Boom = SPECTATE.FollowBoom,
		BoomVelocity = 0,
		Orbit = 0,
		Center = nil,
		Probe = CollisionProbe.newResult(),
		BlendFrom = nil,
		BlendTime = 0,
		BlendDuration = 0,
		Last = cameraCFrame,
		Focus = look,
	}
end

-- Which pose the death cam wants `time` seconds in, with or without a focus.
function ModeRigs.spectateKind(time: number, hasFocus: boolean): SpectateKind
	if time < SPECTATE.HoldTime then
		return "Hold"
	end
	return if hasFocus then "Follow" else "Orbit"
end

local function enter(state: SpectateState, kind: SpectateKind, spot: Vector3, focus: SpectateFocus?)
	local previous = state.Kind
	state.Kind = kind
	state.BlendFrom = state.Last
	state.BlendTime = 0
	local last = state.Last
	if previous == "Hold" then
		-- a far killer gets a longer swing (no whip across the map)
		local target = if focus ~= nil then focus.Center else spot
		local distance = (target - last.Position).Magnitude
		state.BlendDuration = math.min(SPECTATE.SwingTime + distance * SPECTATE.SwingPerStud, SPECTATE.SwingMax)
	else
		state.BlendDuration = SPECTATE.LostSwingTime
	end
	if kind == "Follow" and focus ~= nil then
		state.Pivot = nil
		state.Yaw = flatYaw(focus.Look) or flatYaw(focus.Center - last.Position) or state.Yaw
		state.Boom = SPECTATE.FollowBoom
		state.BoomVelocity = 0
	elseif kind == "Orbit" then
		local look = spot + Vector3.yAxis * SPECTATE.LookHeight
		local away = last.Position - look
		local planar = Vector3.new(away.X, 0, away.Z)
		state.Orbit = if planar.Magnitude > SPECTATE.MinPlanarOffset then math.atan2(planar.X, planar.Z) else 0
		state.Center = spot
		state.Position = last.Position
		state.LookAt = last.Position + last.LookVector * math.max((look - last.Position).Magnitude, 1)
	end
end

local function stepHold(state: SpectateState, dt: number, spot: Vector3, fallback: CFrame): CFrame
	local look = spot + Vector3.yAxis * SPECTATE.LookHeight
	state.LookAt = MathUtil.damp(state.LookAt, look, SPECTATE.HoldLookRate, dt)
	state.Focus = state.LookAt
	return lookAt(state.Position, state.LookAt, fallback)
end

local function stepFollow(state: SpectateState, dt: number, focus: SpectateFocus, cast: Cast): CFrame
	local want = focus.Feet + Vector3.yAxis * SPECTATE.FollowPivotHeight
	local pivot = state.Pivot
	if pivot == nil or (want - pivot).Magnitude > SPECTATE.FollowSnapDistance then
		pivot = want
	else
		local current = pivot :: Vector3
		local planar = MathUtil.damp(Vector3.new(current.X, 0, current.Z), Vector3.new(want.X, 0, want.Z), SPECTATE.FollowPlanarRate, dt)
		pivot = Vector3.new(planar.X, MathUtil.damp(current.Y, want.Y, SPECTATE.FollowHeightRate, dt), planar.Z)
	end
	state.Pivot = pivot
	-- A ceiling right over the killer: the pivot stays under it (seen from their root).
	local safePivot = clearOf(focus.Center, pivot :: Vector3, cast)
	local yaw = flatYaw(focus.Look)
	if yaw ~= nil then
		state.Yaw = MathUtil.dampAngle(state.Yaw, yaw, SPECTATE.FollowYawRate, dt)
	end
	local rotation = CFrame.fromOrientation(math.rad(SPECTATE.FollowPitch), state.Yaw, 0)
	local back = -rotation.LookVector
	local probe = CollisionProbe.probe(safePivot, back, SPECTATE.FollowBoom, cast, state.Probe)
	state.Boom, state.BoomVelocity = CollisionProbe.resolveBoom(state.Boom, state.BoomVelocity, probe, dt)
	-- Boom.Min may hold the lens past a very close hit (a low ceiling): never closer than SafetyMargin to it
	local lens = safePivot + back * math.min(state.Boom, probe.Hard + COLLISION.Padding - COLLISION.SafetyMargin)
	state.Position = lens
	state.LookAt = safePivot + rotation.LookVector * SPECTATE.FollowBoom
	state.Focus = safePivot
	return rotation + lens
end

local function stepOrbit(state: SpectateState, dt: number, spot: Vector3, cast: Cast, fallback: CFrame): CFrame
	local center = state.Center or spot
	if (spot - center).Magnitude > 1e-3 then
		center = MathUtil.damp(center, spot, SPECTATE.PositionRate, dt) -- a new spot: glide over
	end
	state.Center = center
	local look = center + Vector3.yAxis * SPECTATE.LookHeight
	state.Orbit += math.rad(SPECTATE.OrbitRate) * dt
	local radius = SPECTATE.OrbitRadius
	local desired = look + Vector3.new(math.sin(state.Orbit) * radius, SPECTATE.Height, math.cos(state.Orbit) * radius)
	local toDesired = desired - look
	local length = toDesired.Magnitude
	if length > 1e-3 then
		local hit = cast(look, toDesired)
		if hit ~= nil then
			desired = (look + toDesired * (hit / length)):Lerp(look, SPECTATE.OcclusionPullIn)
		end
	end
	state.Position = MathUtil.damp(state.Position, desired, SPECTATE.PositionRate, dt)
	state.LookAt = MathUtil.damp(state.LookAt, look, SPECTATE.WatchLookRate, dt)
	state.Focus = look
	-- the smoothed lens may trail behind a wall for a moment: never show it from there
	return lookAt(clearOf(look, state.Position, cast), state.LookAt, fallback)
end

--[[
	Advances the death cam. `spot` is the splat spot (Hold) and the orbit centre without a focus (the caller
	passes the killer's last position once they are lost); `focus` is the killer while they are followed.
]]
function ModeRigs.stepSpectate(
	state: SpectateState,
	dt: number,
	spot: Vector3,
	focus: SpectateFocus?,
	cast: Cast,
	fallback: CFrame
): CFrame
	state.Time += dt
	local kind: SpectateKind = ModeRigs.spectateKind(state.Time, focus ~= nil)
	if kind ~= state.Kind then
		enter(state, kind, spot, focus)
	end
	local pose: CFrame
	if kind == "Hold" then
		pose = stepHold(state, dt, spot, fallback)
	elseif kind == "Follow" and focus ~= nil then
		pose = stepFollow(state, dt, focus, cast)
	else
		pose = stepOrbit(state, dt, spot, cast, fallback)
	end
	local from = state.BlendFrom
	if from ~= nil then
		state.BlendTime += dt
		local k = CameraMath.easeInOutCubic(MathUtil.clamp(state.BlendTime / math.max(state.BlendDuration, 1e-3), 0, 1))
		local blended = from:Lerp(pose, k)
		pose = blended.Rotation + clearOf(state.Focus, blended.Position, cast)
		if k >= 1 then
			state.BlendFrom = nil
		end
	end
	state.Last = pose
	return pose
end

function ModeRigs.newOverview(cameraPosition: Vector3): OverviewState
	return { Position = cameraPosition, Velocity = Vector3.zero }
end

-- Cranes up to the judge view over `center` on critically damped springs (no lurch at the start).
function ModeRigs.stepOverview(state: OverviewState, dt: number, center: Vector3, fallback: CFrame): CFrame
	local target = center + OVERVIEW.Offset
	local position, velocity = state.Position, state.Velocity
	local x, vx = Spring.step(position.X, velocity.X, target.X, OVERVIEW.Omega, dt)
	local y, vy = Spring.step(position.Y, velocity.Y, target.Y, OVERVIEW.Omega, dt)
	local z, vz = Spring.step(position.Z, velocity.Z, target.Z, OVERVIEW.Omega, dt)
	state.Position = Vector3.new(x, y, z)
	state.Velocity = Vector3.new(vx, vy, vz)
	return lookAt(state.Position, center + OVERVIEW.LookOffset, fallback)
end

return ModeRigs
