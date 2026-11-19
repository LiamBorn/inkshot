--!strict
--[[
	Spring — frame-rate independent springs for numbers and Vector3s (cameras, UI, procedural motion).

	Owner: Chat 01. Contract: Documentation/CONTRACTS.md §2 (Spring).
	Reference: INKWAVE src/game/cameraRig.js `Spring.step` and `stepDamped` (MIT), same formulas.

		local boom = Spring.new(12, 10)      -- initial value, omega (rad/s)
		boom.Target = 8
		local length = boom:Step(dt)          -- exact critically damped step; returns Position

		x, v = Spring.stepDamped(x, v, target, omega, 0.35, dt)  -- under-damped (bouncy) variant

	* Spring:Step / Spring.step solve the critically damped spring EXACTLY for any dt, so results
	  are identical at 30, 60 or 144 fps and it never overshoots when released from rest.
	* Spring.stepDamped integrates x'' = -omega^2 (x - target) - 2 zeta omega x' with semi-implicit
	  Euler, sub-stepped so each sub-step has omega*h <= 0.12 (ceil(omega*dt / 0.12) sub-steps).
	  zeta < 1 overshoots and rings, zeta = 1 is critical, > 1 is sluggish.
	* dt <= 0 or NaN leaves the state unchanged. An infinite dt snaps to the target (omega > 0).
	  stepDamped bounds its work at MAX_SUBSTEPS: longer hitches only advance the (long settled)
	  spring by MAX_SUBSTEPS sub-steps.
	* Per-frame methods (Step, the free functions) skip runtime validation for speed; the
	  constructor, Reset and Impulse validate.
]]

export type Spring<T> = {
	Position: T,
	Velocity: T,
	Target: T,
	Omega: number, -- angular frequency in rad/s; may be changed at any time
	Step: (self: Spring<T>, dt: number) -> T,
	Impulse: (self: Spring<T>, velocity: T) -> (),
	Reset: (self: Spring<T>, value: T) -> (),
}

type SpringState = {
	Position: any,
	Velocity: any,
	Target: any,
	Omega: number,
}

local SUBSTEP_OMEGA_DT = 0.12 -- max omega * h per stepDamped sub-step (INKWAVE)
local MAX_SUBSTEPS = 4096
local SNAP_EXPONENT = 700 -- exp(-700) underflows the remaining offset to exactly the target

local Spring = {}

local function isFinite(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function isSpringValue(value: any): boolean
	local kind = typeof(value)
	if kind == "number" then
		return isFinite(value)
	elseif kind == "Vector3" then
		return isFinite(value.X) and isFinite(value.Y) and isFinite(value.Z)
	end
	return false
end

local function zeroOf(value: any): any
	return if typeof(value) == "Vector3" then Vector3.zero else 0
end

--[[
	Exact critically damped step. Returns the new position and velocity. Works for numbers and
	Vector3s (x, v and target must be the same kind).
]]
function Spring.step<T>(x: T, v: T, target: T, omega: number, dt: number): (T, T)
	if not (dt > 0) then
		return x, v
	end
	if dt == math.huge or omega * dt >= SNAP_EXPONENT then
		if omega > 0 then
			return target, zeroOf(v)
		end
		if dt == math.huge then
			return x, v
		end
	end
	local position: any, velocity: any, goal: any = x, v, target
	local offset = position - goal
	local decay = math.exp(-omega * dt)
	local k = (velocity + offset * omega) * dt
	return goal + (offset + k) * decay, (velocity - k * omega) * decay
end

--[[
	Under-damped (zeta < 1) or any-damping spring, sub-stepped with semi-implicit Euler exactly like
	INKWAVE's stepDamped. Returns the new position and velocity.
]]
function Spring.stepDamped<T>(x: T, v: T, target: T, omega: number, zeta: number, dt: number): (T, T)
	if not (dt > 0) then
		return x, v
	end
	if dt == math.huge then
		if omega > 0 then
			return target, zeroOf(v)
		end
		return x, v
	end
	local steps = math.ceil(omega * dt / SUBSTEP_OMEGA_DT)
	if not (steps >= 1) then
		steps = 1
	elseif steps > MAX_SUBSTEPS then
		steps = MAX_SUBSTEPS
		dt = MAX_SUBSTEPS * SUBSTEP_OMEGA_DT / omega
	end
	local h = dt / steps
	local stiffness = omega * omega
	local damping = 2 * zeta * omega
	local position: any, velocity: any, goal: any = x, v, target
	for _ = 1, steps do
		velocity += ((goal - position) * stiffness - velocity * damping) * h
		position += velocity * h
	end
	return position, velocity
end

local SpringMethods = {}
SpringMethods.__index = SpringMethods

-- Advances the spring towards Target by dt seconds (exact critically damped). Returns Position.
function SpringMethods.Step(self: SpringState, dt: number): any
	local position, velocity = Spring.step(self.Position, self.Velocity, self.Target, self.Omega, dt)
	self.Position = position
	self.Velocity = velocity
	return position
end

-- Adds `velocity` to the current velocity (a kick).
function SpringMethods.Impulse(self: SpringState, velocity: any)
	if typeof(velocity) ~= typeof(self.Velocity) or not isSpringValue(velocity) then
		error(string.format("Spring:Impulse: velocity must be a finite %s", typeof(self.Velocity)), 2)
	end
	self.Velocity += velocity
end

-- Jumps to `value` and rests there (Position = Target = value, Velocity = 0).
function SpringMethods.Reset(self: SpringState, value: any)
	if typeof(value) ~= typeof(self.Position) or not isSpringValue(value) then
		error(string.format("Spring:Reset: value must be a finite %s", typeof(self.Position)), 2)
	end
	self.Position = value
	self.Target = value
	self.Velocity = zeroOf(value)
end

--[[
	Creates a spring resting at `initial` (a number or Vector3) with angular frequency `omega` (rad/s,
	>= 0; larger is stiffer — it settles within about 5/omega seconds).
]]
function Spring.new<T>(initial: T, omega: number): Spring<T>
	if not isSpringValue(initial) then
		error(string.format("Spring.new: initial must be a finite number or Vector3 (got %s)", typeof(initial)), 2)
	end
	if not isFinite(omega) or omega < 0 then
		error(string.format("Spring.new: omega must be a finite number >= 0 (got %s)", tostring(omega)), 2)
	end
	local state: SpringState = {
		Position = initial,
		Velocity = zeroOf(initial),
		Target = initial,
		Omega = omega,
	}
	return setmetatable(state :: any, SpringMethods) :: any
end

return Spring
