--!strict
--[[
	BotMath — small pure helpers for the bot AI: probability rates (GAMEPLAY Q9), random ranges,
	angles in the Roblox yaw convention, INKWAVE's aim "wander" curve.

	Rates (Q9): INKWAVE rolls `Math.random() < p` once per frame, with p either a constant (frame-rate
	dependent) or `k * dt * 60` (linear in dt, which overshoots for large k). Bots here use rates:
	an event with rate r (per second) happens within a step of dt seconds with probability
	1 - exp(-r * dt), independent of the tick rate. RateFromPerFrame converts INKWAVE's per-frame
	probability at its 60 fps reference frame: r = -ln(1 - p) * 60.

	Yaw convention: Roblox (CFrame.fromOrientation(pitch, yaw, 0).LookVector): direction
	(-sin yaw * cos pitch, sin pitch, -cos yaw * cos pitch).
	Owner: Chat 17.
]]

local BotMath = {}

BotMath.REFERENCE_FRAME_RATE = 60 -- INKWAVE's per-frame probabilities assume 60 fps
BotMath.STUDS_PER_METER = 4

local TAU = 2 * math.pi
local MAX_RATE = 1e6

-- Rate (events per second) equivalent to a per-frame probability at `frameRate` (default 60).
function BotMath.RateFromPerFrame(probability: number, frameRate: number?): number
	if type(probability) ~= "number" or probability ~= probability then
		error("BotMath.RateFromPerFrame: probability must be a number", 2)
	end
	local fps = frameRate or BotMath.REFERENCE_FRAME_RATE
	if not (fps > 0) then
		error("BotMath.RateFromPerFrame: frameRate must be > 0", 2)
	end
	if probability <= 0 then
		return 0
	end
	if probability >= 1 then
		return MAX_RATE
	end
	return -math.log(1 - probability) * fps
end

-- Probability that an event with `rate` per second happens within `dt` seconds.
function BotMath.ChanceInStep(rate: number, dt: number): number
	if not (rate > 0) or not (dt > 0) then
		return 0
	end
	return 1 - math.exp(-rate * dt)
end

-- Rolls an event with `rate` per second over a step of `dt` seconds.
function BotMath.Roll(rng: Random, rate: number, dt: number): boolean
	local chance = BotMath.ChanceInStep(rate, dt)
	if chance <= 0 then
		return false
	end
	return rng:NextNumber() < chance
end

-- Uniform in [range[1], range[2]].
function BotMath.Uniform(rng: Random, range: { number }): number
	local low, high = range[1], range[2]
	return low + (high - low) * rng:NextNumber()
end

function BotMath.RandomSign(rng: Random): number
	return if rng:NextNumber() < 0.5 then -1 else 1
end

-- Signed shortest rotation from a to b, in [-pi, pi].
function BotMath.AngleDiff(a: number, b: number): number
	local d = (b - a) % TAU
	if d > math.pi then
		d -= TAU
	end
	return d
end

function BotMath.WrapAngle(angle: number): number
	local wrapped = (angle + math.pi) % TAU - math.pi
	return wrapped
end

-- Roblox yaw of a direction's horizontal part (0 when vertical or zero).
function BotMath.YawOf(direction: Vector3): number
	if direction.X * direction.X + direction.Z * direction.Z < 1e-10 then
		return 0
	end
	return math.atan2(-direction.X, -direction.Z)
end

-- Unit direction for a Roblox yaw and pitch.
function BotMath.DirectionOf(yaw: number, pitch: number): Vector3
	local c = math.cos(pitch)
	return Vector3.new(-math.sin(yaw) * c, math.sin(pitch), -math.cos(yaw) * c)
end

-- Horizontal unit direction for a Roblox yaw.
function BotMath.FlatDirectionOf(yaw: number): Vector3
	return Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
end

-- Yaw and pitch of the ray from `from` to `to`, and its length.
function BotMath.AnglesTo(from: Vector3, to: Vector3): (number, number, number)
	local d = to - from
	local flat = math.sqrt(d.X * d.X + d.Z * d.Z)
	return BotMath.YawOf(d), math.atan2(d.Y, flat), d.Magnitude
end

-- INKWAVE's smooth, non-repeating aim wander: 0.6 sin x + 0.4 sin(2.27 x + 1.3), in [-1, 1].
function BotMath.Wander(x: number): number
	return math.sin(x) * 0.6 + math.sin(x * 2.27 + 1.3) * 0.4
end

function BotMath.HorizontalDistance(a: Vector3, b: Vector3): number
	local dx, dz = a.X - b.X, a.Z - b.Z
	return math.sqrt(dx * dx + dz * dz)
end

function BotMath.StudsToMeters(studs: number): number
	return studs / BotMath.STUDS_PER_METER
end

function BotMath.Clamp(x: number, low: number, high: number): number
	if x < low then
		return low
	elseif x > high then
		return high
	end
	return x
end

-- Exponential approach of `current` toward `target` with time constant `tau` (tau <= 0: snap).
function BotMath.Follow(current: number, target: number, tau: number, dt: number): number
	if tau <= 0 then
		return target
	end
	return current + (target - current) * (1 - math.exp(-dt / tau))
end

return table.freeze(BotMath)
