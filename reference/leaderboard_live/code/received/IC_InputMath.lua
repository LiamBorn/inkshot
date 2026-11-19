--!strict
--[[
	InputMath — pure input math: radial dead zones, the gamepad look response curve, the edge boost,
	digital move vectors and frame-rate independent smoothing (INKWAVE src/core/input.js padStick,
	src/game/player.js lookCurve / edge boost). Unit-tested by Tests/InputCamera/InputMath.spec.
	Owner: Chat 02 (private helper of InputController).
]]

local InputMath = {}

--[[
	Radial dead zone (no axis snapping on diagonals): magnitudes <= inner give zero, the range
	inner..outer rescales linearly to 0..1 and anything past outer is full deflection. The direction
	is preserved. Returns the rescaled vector and its magnitude (0..1).
]]
function InputMath.radialDeadZone(value: Vector2, inner: number, outer: number): (Vector2, number)
	local magnitude = value.Magnitude
	if magnitude <= inner or magnitude ~= magnitude then
		return Vector2.zero, 0
	end
	local scaled = math.min(1, (magnitude - inner) / (outer - inner))
	return value * (scaled / magnitude), scaled
end

--[[
	Gamepad look response on a dead-zoned magnitude m in 0..1: fine near the centre, fast at the edge,
	continuous at the knee: m < knee -> kneeOutput * (m / knee) ^ exponent, then linear up to 1.
]]
function InputMath.lookCurve(m: number, knee: number, kneeOutput: number, exponent: number): number
	if m <= 0 then
		return 0
	elseif m < knee then
		return kneeOutput * (m / knee) ^ exponent
	end
	return kneeOutput + math.min(1, (m - knee) / (1 - knee)) * (1 - kneeOutput)
end

--[[
	Edge boost for gamepad yaw. The timer grows while the stick is past `threshold` (capped at
	`timerCap`) and decays `decayMultiplier` times faster otherwise. Returns the new timer and the yaw
	multiplier 1 + amount * clamp((timer - delay) / rampTime, 0, 1).
]]
function InputMath.stepEdgeBoost(
	timer: number,
	magnitude: number,
	dt: number,
	threshold: number,
	delay: number,
	rampTime: number,
	amount: number,
	timerCap: number,
	decayMultiplier: number
): (number, number)
	if magnitude > threshold then
		timer = math.min(timerCap, timer + dt)
	else
		timer = math.max(0, timer - dt * decayMultiplier)
	end
	local ramp = math.clamp((timer - delay) / rampTime, 0, 1)
	return timer, 1 + amount * ramp
end

-- Digital move from held directions; diagonals are normalised so the length never exceeds 1.
function InputMath.digitalMove(right: boolean, left: boolean, forward: boolean, back: boolean): Vector2
	local x = (if right then 1 else 0) - (if left then 1 else 0)
	local y = (if forward then 1 else 0) - (if back then 1 else 0)
	local vector = Vector2.new(x, y)
	local magnitude = vector.Magnitude
	if magnitude > 1 then
		return vector / magnitude
	end
	return vector
end

-- Scales `value` down so its length is at most `maxLength` (NaN components give zero).
function InputMath.clampMagnitude(value: Vector2, maxLength: number): Vector2
	local magnitude = value.Magnitude
	if magnitude ~= magnitude then
		return Vector2.zero
	elseif magnitude > maxLength then
		return value * (maxLength / magnitude)
	end
	return value
end

function InputMath.isFiniteVector2(value: any): boolean
	if typeof(value) ~= "Vector2" then
		return false
	end
	local x, y = value.X, value.Y
	return x == x and y == y and math.abs(x) ~= math.huge and math.abs(y) ~= math.huge
end

return InputMath
