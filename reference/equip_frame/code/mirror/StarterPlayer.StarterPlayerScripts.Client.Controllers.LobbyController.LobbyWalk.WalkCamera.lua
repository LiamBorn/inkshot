--!strict
--[[
	WalkCamera — the lobby plate's follow camera (LobbyController.LobbyWalk), pure: no Instances.
	An orbit around a focus point above the walker's feet: yaw / pitch from drags (mouse, touch), the gamepad's right
	stick and scripted turns, distance from the wheel, the focus eased toward the walker (a jump far away snaps).
	Yaw convention as CameraController: yaw about +Y (positive = turn left), pitch positive = up; the camera looks along
	CFrame.fromOrientation(pitch, yaw, 0).LookVector and sits Distance behind the focus.
	Owner: lobby plate (2026-10-12).
]]

local WalkCamera = {}

export type Settings = {
	Distance: number,
	MinDistance: number,
	MaxDistance: number,
	Pitch: number,
	MinPitch: number,
	MaxPitch: number,
	FollowLambda: number,
	DragSensitivity: number,
	StickSpeed: number,
	CollisionPadding: number,
}

export type State = {
	Yaw: number,
	Pitch: number,
	Distance: number,
	Focus: Vector3?,
	Settings: Settings,
}

local SNAP_DISTANCE = 30 -- studs: a focus this far from the target jumps there (a put-back, a new walker)
local TAU = 2 * math.pi

function WalkCamera.new(settings: Settings, yaw: number?): State
	return {
		Yaw = yaw or 0,
		Pitch = settings.Pitch,
		Distance = settings.Distance,
		Focus = nil,
		Settings = settings,
	}
end

local function wrap(angle: number): number
	return (angle + math.pi) % TAU - math.pi
end

-- Ground forward and right of a yaw (the walker's move basis: W = forward, D = right).
function WalkCamera.basis(yaw: number): (Vector3, Vector3)
	return Vector3.new(-math.sin(yaw), 0, -math.cos(yaw)), Vector3.new(math.cos(yaw), 0, -math.sin(yaw))
end

-- The yaw that looks along `look` (its flat part); `fallback` when it is straight up / down.
function WalkCamera.yawOf(look: Vector3, fallback: number): number
	if look.X * look.X + look.Z * look.Z < 1e-6 then
		return fallback
	end
	return math.atan2(-look.X, -look.Z)
end

-- A drag of (dx, dy) pixels: right turns the view right, up looks up.
function WalkCamera.drag(state: State, dx: number, dy: number)
	local s = state.Settings
	state.Yaw = wrap(state.Yaw - dx * s.DragSensitivity)
	state.Pitch = math.clamp(state.Pitch - dy * s.DragSensitivity, s.MinPitch, s.MaxPitch)
end

-- The right stick (x right, y up, -1..1) held for dt seconds.
function WalkCamera.stick(state: State, x: number, y: number, dt: number)
	local s = state.Settings
	state.Yaw = wrap(state.Yaw - x * s.StickSpeed * dt)
	state.Pitch = math.clamp(state.Pitch + y * s.StickSpeed * 0.6 * dt, s.MinPitch, s.MaxPitch)
end

-- Wheel / pinch: positive = farther.
function WalkCamera.zoom(state: State, delta: number)
	local s = state.Settings
	state.Distance = math.clamp(state.Distance + delta, s.MinDistance, s.MaxDistance)
end

-- The focus eases toward `target` (frame-rate independent); the first frame or a far jump snaps.
function WalkCamera.follow(state: State, target: Vector3, dt: number)
	local focus = state.Focus
	if focus == nil or (focus - target).Magnitude > SNAP_DISTANCE then
		state.Focus = target
		return
	end
	local alpha = 1 - math.exp(-state.Settings.FollowLambda * math.max(dt, 0))
	state.Focus = focus:Lerp(target, alpha)
end

-- The camera's CFrame at full distance (before collision), and the focus it looks at.
function WalkCamera.pose(state: State): (CFrame, Vector3)
	local focus = state.Focus or Vector3.zero
	local orientation = CFrame.fromOrientation(state.Pitch, state.Yaw, 0)
	local position = focus - orientation.LookVector * state.Distance
	return CFrame.lookAt(position, focus), focus
end

-- The camera pulled in front of a hit `hitDistance` studs from the focus (nil = nothing in the way).
function WalkCamera.pull(state: State, hitDistance: number?): number
	if hitDistance == nil then
		return state.Distance
	end
	return math.clamp(hitDistance - state.Settings.CollisionPadding, 0.5, state.Distance)
end

-- The camera's CFrame at `distance` from the focus (the pulled-in pose).
function WalkCamera.at(state: State, distance: number): CFrame
	local focus = state.Focus or Vector3.zero
	local orientation = CFrame.fromOrientation(state.Pitch, state.Yaw, 0)
	return CFrame.lookAt(focus - orientation.LookVector * distance, focus)
end

return WalkCamera
