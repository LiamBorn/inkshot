--!strict
--[[
	TurnMath — turning the lobby avatar left / right on its pedestal (Chat 38, user request 2026-10-04), pure:
	  * a horizontal drag (mouse or one finger, anywhere on the 3D area) turns the avatar about its up axis:
	    the side facing the camera follows the pointer (drag right -> the near side moves right);
	  * on release the drag's speed carries on as inertia and decays smoothly (exp(-Friction t): the same
	    motion at any frame rate) down to a soft stop;
	  * the gamepad right stick (x) or LB / RB held turn it continuously; the rate stays as inertia;
	  * left alone for ReturnDelay seconds (inertia over), it eases gently back to its rest facing (the
	    three-quarter pose that shows the gun and the backpack), the short way round.
	Yaw is radians about the stage's up axis, measured from the stage's facing (positive = counter-clockwise
	seen from above: the near side moves toward the camera's right).

		TurnMath.new(rest) -> Turn
		TurnMath.grab(turn)   TurnMath.drag(turn, dx, dt)   TurnMath.release(turn)
		TurnMath.stick(turn, x, dt) -> boolean   TurnMath.buttons(turn, left, right, dt) -> boolean
		TurnMath.step(turn, dt)   TurnMath.wrap(angle) -> (-pi, pi]   TurnMath.settled(turn) -> boolean
]]

local TurnMath = {}

export type Turn = {
	Yaw: number, -- current facing (radians from the stage's facing)
	Rest: number, -- the facing it settles back to
	Velocity: number, -- rad/s
	Dragging: boolean,
	Idle: number, -- seconds since the last input
}

TurnMath.Tuning = table.freeze({
	RadiansPerPixel = 0.0095, -- a ~330 px drag turns it half way round
	Friction = 3.2, -- 1/s: inertia decay
	MaxVelocity = 14, -- rad/s
	StopSpeed = 0.06, -- rad/s: below this the inertia stops (already imperceptible)
	VelocitySmoothing = 0.5, -- weight of the newest drag sample
	HoldDecay = 12, -- 1/s: velocity fade while a drag is held still (a slow release does not fling it)
	StickSpeed = 3.2, -- rad/s at full deflection
	ButtonSpeed = 2.6, -- rad/s while LB / RB is held
	Deadzone = 0.18,
	ReturnDelay = 4.0, -- s without input (and no inertia) before it eases back to the rest facing
	ReturnRamp = 0.8, -- s for the return to reach full speed (no snap)
	ReturnRate = 1.6, -- 1/s: exponential approach to the rest facing
})

local T = TurnMath.Tuning
local TAU = 2 * math.pi

local function finite(value: number): boolean
	return value == value and value ~= math.huge and value ~= -math.huge
end

-- An angle in (-pi, pi].
function TurnMath.wrap(angle: number): number
	if not finite(angle) then
		return 0
	end
	local wrapped = angle % TAU -- [0, 2pi)
	if wrapped > math.pi then
		wrapped -= TAU
	end
	return wrapped
end

function TurnMath.new(rest: number?): Turn
	local start = if rest ~= nil and finite(rest) then rest else 0
	return { Yaw = start, Rest = start, Velocity = 0, Dragging = false, Idle = 0 }
end

local function touched(turn: Turn)
	turn.Idle = 0
end

-- A pointer went down on the 3D area.
function TurnMath.grab(turn: Turn)
	turn.Dragging = true
	turn.Velocity = 0
	touched(turn)
end

-- The pointer moved dx pixels to the right in dt seconds.
function TurnMath.drag(turn: Turn, dx: number, dt: number)
	local delta = (if finite(dx) then dx else 0) * T.RadiansPerPixel
	turn.Yaw = TurnMath.wrap(turn.Yaw + delta)
	if dt > 1e-4 and finite(dt) then
		local sample = math.clamp(delta / dt, -T.MaxVelocity, T.MaxVelocity)
		turn.Velocity += (sample - turn.Velocity) * T.VelocitySmoothing
	end
	touched(turn)
end

-- The pointer went up: the avatar keeps turning with the last drag speed (inertia).
function TurnMath.release(turn: Turn)
	turn.Dragging = false
	touched(turn)
end

local function axis(value: number): number
	if not finite(value) then
		return 0
	end
	local magnitude = math.abs(value)
	if magnitude <= T.Deadzone then
		return 0
	end
	local scaled = (math.min(magnitude, 1) - T.Deadzone) / (1 - T.Deadzone)
	return if value < 0 then -scaled else scaled
end

local function hold(turn: Turn, rate: number, dt: number)
	if dt > 0 and finite(dt) then
		turn.Yaw = TurnMath.wrap(turn.Yaw + rate * dt)
	end
	turn.Velocity = rate
	turn.Dragging = false
	touched(turn)
end

-- Gamepad right stick x (-1..1) held for dt seconds: turns continuously (true while out of the dead zone).
function TurnMath.stick(turn: Turn, x: number, dt: number): boolean
	local value = axis(x)
	if value == 0 then
		return false
	end
	hold(turn, value * T.StickSpeed, dt)
	return true
end

-- LB (left) / RB (right) held for dt seconds; true while exactly one of them is held.
function TurnMath.buttons(turn: Turn, left: boolean, right: boolean, dt: number): boolean
	if left == right then
		return false
	end
	hold(turn, (if right then 1 else -1) * T.ButtonSpeed, dt)
	return true
end

function TurnMath.step(turn: Turn, dt: number)
	if not (dt > 0) or not finite(dt) then
		return
	end
	if turn.Dragging then
		turn.Velocity *= math.exp(-T.HoldDecay * dt)
		return
	end
	local velocity = turn.Velocity
	if velocity ~= 0 then
		-- the exact angle a velocity decaying as exp(-Friction t) covers in dt, and the exact decay
		local decay = math.exp(-T.Friction * dt)
		turn.Yaw = TurnMath.wrap(turn.Yaw + velocity * (1 - decay) / T.Friction)
		local decayed = velocity * decay
		turn.Velocity = if math.abs(decayed) < T.StopSpeed then 0 else decayed
		return
	end
	turn.Idle += dt
	if turn.Idle < T.ReturnDelay then
		return
	end
	-- gently back to the rest facing, the short way round, ramped in (no snap)
	local ramp = math.min(1, (turn.Idle - T.ReturnDelay) / T.ReturnRamp)
	local difference = TurnMath.wrap(turn.Rest - turn.Yaw)
	local alpha = 1 - math.exp(-T.ReturnRate * ramp * dt)
	turn.Yaw = TurnMath.wrap(turn.Yaw + difference * alpha)
	if math.abs(TurnMath.wrap(turn.Rest - turn.Yaw)) < 1e-4 then
		turn.Yaw = turn.Rest
	end
end

-- At rest: no drag, no inertia and facing its rest yaw.
function TurnMath.settled(turn: Turn): boolean
	return not turn.Dragging and turn.Velocity == 0 and math.abs(TurnMath.wrap(turn.Rest - turn.Yaw)) < 1e-3
end

return TurnMath
