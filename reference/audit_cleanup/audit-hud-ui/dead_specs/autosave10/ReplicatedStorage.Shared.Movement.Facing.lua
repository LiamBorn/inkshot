--!strict
--[[
	Facing — body yaw as an angular spring, separate from aim yaw (Reference/INKWAVE_Movement.md §3.7).

	  acc = omega^2 * angleDiff(yaw, target) + 2 * omega * (targetRate - yawVelocity), clamped to +-MaxAccel
	  yawVelocity clamped to +-MaxRate; target-rate feed-forward only when the target moved less than
	  FeedForwardMaxStep this step; with no target the yaw velocity is damped out.

	Target selection (kid): aim yaw while fire-facing, else the move input (|move| > MinMoveInput),
	else the velocity heading (speed > MinSpeed), else none. Squid: into the wall while wall
	swimming (climb profile), else move input / velocity heading (squid or swim profile). Yaw
	convention: Roblox, so CFrame.Angles(0, yaw, 0).LookVector points along the facing direction.
	Owner: Chat 03 (squid/climb profiles: Chat 06).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local MathUtil = require(ReplicatedStorage.Shared.Utilities.MathUtil)

local FACING = PlayerConfig.Facing

export type Profile = {
	Omega: number, -- rad/s
	MaxRate: number, -- rad/s
	MaxAccel: number, -- rad/s^2
}

export type State = {
	Yaw: number,
	YawVelocity: number,
	LastTarget: number?,
}

local Facing = {}

Facing.Profiles = {
	Kid = { Omega = FACING.KidOmega, MaxRate = math.rad(FACING.KidMaxRate), MaxAccel = math.rad(FACING.KidMaxAccel) } :: Profile,
	Aim = { Omega = FACING.AimOmega, MaxRate = math.rad(FACING.AimMaxRate), MaxAccel = math.rad(FACING.AimMaxAccel) } :: Profile,
	-- Squid forms (INKWAVE: squid omega 26, max rate 17 dry / 14 swimming, climb 26 / 18 rad/s).
	Squid = { Omega = FACING.SquidOmega, MaxRate = math.rad(FACING.SquidMaxRate), MaxAccel = math.rad(FACING.SquidMaxAccel) } :: Profile,
	Swim = { Omega = FACING.SquidOmega, MaxRate = math.rad(FACING.SwimMaxRate), MaxAccel = math.rad(FACING.SquidMaxAccel) } :: Profile,
	Climb = { Omega = FACING.ClimbOmega, MaxRate = math.rad(FACING.ClimbMaxRate), MaxAccel = math.rad(FACING.SquidMaxAccel) } :: Profile,
}

local FEED_FORWARD_MAX = math.rad(FACING.FeedForwardMaxStep)

local wrap = MathUtil.wrapAngle
local angleDiff = MathUtil.angleDiff -- signed shortest rotation from a to b (INKWAVE ctx.js)

-- Yaw whose LookVector points along `direction` (horizontal part), or nil for a vertical/zero vector.
function Facing.yawFromDirection(direction: Vector3): number?
	if direction.X * direction.X + direction.Z * direction.Z < 1e-8 then
		return nil
	end
	return math.atan2(-direction.X, -direction.Z)
end

function Facing.directionFromYaw(yaw: number): Vector3
	return Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
end

function Facing.new(yaw: number?): State
	return { Yaw = yaw or 0, YawVelocity = 0, LastTarget = nil }
end

--[[
	Picks the kid facing target: aim yaw while fire-facing, else the move input, else the
	velocity heading, else nil.
]]
function Facing.selectKidTarget(move: Vector3, velocity: Vector3, aimYaw: number?): (number?, Profile)
	if aimYaw ~= nil then
		return aimYaw, Facing.Profiles.Aim
	end
	local moveSquared = move.X * move.X + move.Z * move.Z
	if moveSquared > FACING.MinMoveInput * FACING.MinMoveInput then
		return Facing.yawFromDirection(move), Facing.Profiles.Kid
	end
	local speedSquared = velocity.X * velocity.X + velocity.Z * velocity.Z
	if speedSquared > FACING.MinSpeed * FACING.MinSpeed then
		return Facing.yawFromDirection(velocity), Facing.Profiles.Kid
	end
	return nil, Facing.Profiles.Kid
end

--[[
	Picks the squid facing target (squids never aim): into the wall while wall swimming (`wallNormal`
	set), else the move input, else the velocity heading, else nil. Swimming turns slower (Swim).
]]
function Facing.selectSquidTarget(move: Vector3, velocity: Vector3, swimming: boolean, wallNormal: Vector3?): (number?, Profile)
	if wallNormal ~= nil then
		local into = Facing.yawFromDirection(-wallNormal)
		if into ~= nil then
			return into, Facing.Profiles.Climb
		end
	end
	local profile = if swimming then Facing.Profiles.Swim else Facing.Profiles.Squid
	local moveSquared = move.X * move.X + move.Z * move.Z
	if moveSquared > FACING.MinMoveInput * FACING.MinMoveInput then
		return Facing.yawFromDirection(move), profile
	end
	local speedSquared = velocity.X * velocity.X + velocity.Z * velocity.Z
	if speedSquared > FACING.MinSpeed * FACING.MinSpeed then
		return Facing.yawFromDirection(velocity), profile
	end
	return nil, profile
end

-- Advances the spring by dt toward `target` (nil = no target: damp the turn out).
function Facing.step(state: State, target: number?, profile: Profile, dt: number)
	if not (dt > 0) then
		return
	end
	local omega = profile.Omega
	if target == nil then
		state.LastTarget = nil
		state.YawVelocity *= math.exp(-2 * omega * dt)
		state.Yaw = wrap(state.Yaw + state.YawVelocity * dt)
		return
	end

	local targetRate = 0
	local last = state.LastTarget
	if last ~= nil then
		local moved = angleDiff(last, target)
		if math.abs(moved) < FEED_FORWARD_MAX then
			targetRate = moved / dt
		end
	end
	state.LastTarget = target

	local accel = omega * omega * angleDiff(state.Yaw, target) + 2 * omega * (targetRate - state.YawVelocity)
	accel = math.clamp(accel, -profile.MaxAccel, profile.MaxAccel)
	state.YawVelocity = math.clamp(state.YawVelocity + accel * dt, -profile.MaxRate, profile.MaxRate)
	state.Yaw = wrap(state.Yaw + state.YawVelocity * dt)
end

return Facing
