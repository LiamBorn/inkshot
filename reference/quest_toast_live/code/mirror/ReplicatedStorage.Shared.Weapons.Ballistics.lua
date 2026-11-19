--!strict
--[[
	Ballistics — the projectile integrator shared by the server (ProjectileService), client prediction
	(ProjectileRenderer) and bots, plus INKWAVE's ballistic pitch correction.

	Integrator (INKWAVE weapons.js:1131-1188), run with the FIXED step WeaponConfig.Framework.SimulationStep
	so every machine produces the same trajectory:
		age += dt
		if age > straightTime: vel.y -= gravity * dt; vel *= (1 - drag * dt)
		pos += vel * dt

		Ballistics.newState(origin, velocity, age?): State
		Ballistics.Step(state, params, dt?)                    -- one step (default the fixed step)
		Ballistics.Advance(state, params, duration, dt?): number   -- whole steps; returns steps taken
		Ballistics.Trajectory(origin, velocity, params, dt?): { Vector3 }   -- until the lifetime ends
		Ballistics.HeightAtDistance(origin, direction, speed, params, distance, dt?): number?
		Ballistics.SolvePitch(origin, target, speed, params, options?): number?
		Ballistics.CorrectDirection(origin, direction, target, speed, params, range, options?): Vector3
	Owner: Chat 07.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WeaponConfig = require(ReplicatedStorage.Shared.Config.WeaponConfig)

export type Params = {
	StraightTime: number,
	Gravity: number,
	Drag: number,
	Lifetime: number,
}

export type State = {
	Position: Vector3,
	Velocity: Vector3,
	Age: number,
}

export type SolveOptions = {
	MinDistance: number?,
	MaxPitch: number?,
	Tolerance: number?,
	MaxCorrection: number?,
	Iterations: number?,
	Step: number?,
}

local FRAMEWORK = WeaponConfig.Framework
local STEP = FRAMEWORK.SimulationStep
local SOLVE = FRAMEWORK.BallisticSolve
local UP = Vector3.yAxis

local Ballistics = {}

function Ballistics.newState(origin: Vector3, velocity: Vector3, age: number?): State
	return { Position = origin, Velocity = velocity, Age = age or 0 }
end

-- One integration step (mutates `state`).
function Ballistics.Step(state: State, params: Params, dt: number?)
	local step = dt or STEP
	local age = state.Age + step
	state.Age = age
	local velocity = state.Velocity
	if age > params.StraightTime then
		velocity = Vector3.new(velocity.X, velocity.Y - params.Gravity * step, velocity.Z) * (1 - params.Drag * step)
		state.Velocity = velocity
	end
	state.Position += velocity * step
end

-- Advances by whole steps covering `duration` (the remainder below one step is not simulated).
function Ballistics.Advance(state: State, params: Params, duration: number, dt: number?): number
	local step = dt or STEP
	local steps = math.floor(duration / step + 1e-9)
	for _ = 1, steps do
		Ballistics.Step(state, params, step)
	end
	return steps
end

-- Every position from the origin until the lifetime ends (tests, previews).
function Ballistics.Trajectory(origin: Vector3, velocity: Vector3, params: Params, dt: number?): { Vector3 }
	local step = dt or STEP
	local state = Ballistics.newState(origin, velocity)
	local points = { origin }
	while state.Age + step <= params.Lifetime + 1e-9 do
		Ballistics.Step(state, params, step)
		table.insert(points, state.Position)
	end
	return points
end

--[[
	Height (relative to `origin`) at which a round launched along `direction` crosses the horizontal
	`distance` along its heading; nil when it never gets that far within its lifetime.
]]
function Ballistics.HeightAtDistance(
	origin: Vector3,
	direction: Vector3,
	speed: number,
	params: Params,
	distance: number,
	dt: number?
): number?
	local step = dt or STEP
	local state = Ballistics.newState(origin, direction * speed)
	local previous = origin
	local previousDistance = 0
	while state.Age + step <= params.Lifetime + 1e-9 do
		Ballistics.Step(state, params, step)
		local position = state.Position
		local offset = position - origin
		local travelled = math.sqrt(offset.X * offset.X + offset.Z * offset.Z)
		if travelled >= distance then
			local span = travelled - previousDistance
			local alpha = if span > 1e-9 then (distance - previousDistance) / span else 1
			return (previous.Y + (position.Y - previous.Y) * alpha) - origin.Y
		end
		previous = position
		previousDistance = travelled
	end
	return nil
end

--[[
	Launch pitch (radians) that makes the round pass through `target`, found with secant iterations
	on the exact integrator (INKWAVE weapons.js:701-730). nil when abandoned: out of the distance
	window, unreachable within the lifetime, residual above the tolerance or a correction larger than
	MaxCorrection from the direct pitch.
]]
function Ballistics.SolvePitch(origin: Vector3, target: Vector3, speed: number, params: Params, options: SolveOptions?): number?
	local opts: SolveOptions = options or {}
	local minDistance = opts.MinDistance or SOLVE.MinDistance
	local maxPitch = opts.MaxPitch or SOLVE.MaxPitch
	local tolerance = opts.Tolerance or SOLVE.Tolerance
	local maxCorrection = opts.MaxCorrection or SOLVE.MaxCorrection
	local iterations = opts.Iterations or SOLVE.Iterations
	local step = opts.Step

	local flat = Vector3.new(target.X - origin.X, 0, target.Z - origin.Z)
	local distance = flat.Magnitude
	if distance < minDistance or distance < 1e-6 then
		return nil
	end
	local heading = flat / distance
	local dy = target.Y - origin.Y
	local direct = math.atan2(dy, distance)

	local function residual(pitch: number): number?
		local direction = heading * math.cos(pitch) + UP * math.sin(pitch)
		local height = Ballistics.HeightAtDistance(origin, direction, speed, params, distance, step)
		return if height ~= nil then height - dy else nil
	end

	local p0 = direct
	local f0 = residual(p0)
	if f0 == nil then
		return nil
	end
	local bestPitch, bestError = p0, math.abs(f0)
	-- Second guess: aim above by the angle of the shortfall.
	local p1 = math.clamp(p0 - math.atan2(f0, distance), -maxPitch, maxPitch)
	for _ = 1, iterations do
		if bestError <= tolerance * 0.02 then
			break
		end
		local f1 = residual(p1)
		if f1 == nil then
			break
		end
		if math.abs(f1) < bestError then
			bestPitch, bestError = p1, math.abs(f1)
		end
		local slope = f1 - f0
		if math.abs(slope) < 1e-9 then
			break
		end
		local p2 = math.clamp(p1 - f1 * (p1 - p0) / slope, -maxPitch, maxPitch)
		p0, f0 = p1, f1
		p1 = p2
	end
	if bestError > tolerance or math.abs(bestPitch - direct) > maxCorrection then
		return nil
	end
	return bestPitch
end

--[[
	The launch direction for a shot from `origin` aimed at `target`: `direction` with its pitch
	re-solved so the round passes through the target when its horizontal distance is inside
	[MinDistance, range]; `direction` unchanged otherwise.
]]
function Ballistics.CorrectDirection(
	origin: Vector3,
	direction: Vector3,
	target: Vector3,
	speed: number,
	params: Params,
	range: number,
	options: SolveOptions?
): Vector3
	local flat = Vector3.new(target.X - origin.X, 0, target.Z - origin.Z)
	local distance = flat.Magnitude
	local minDistance = if options ~= nil and options.MinDistance ~= nil then options.MinDistance else SOLVE.MinDistance
	if distance < minDistance or distance > range then
		return direction
	end
	local pitch = Ballistics.SolvePitch(origin, target, speed, params, options)
	if pitch == nil then
		return direction
	end
	local heading = flat / distance
	return heading * math.cos(pitch) + UP * math.sin(pitch)
end

return table.freeze(Ballistics)
