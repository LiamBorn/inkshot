--!strict
--[[
	SlosherRules — the Tidebucket Slosher rules shared by the client archetype, the server behaviour,
	remote rendering, bots and specs (INKWAVE_Weapons.md §B.6; weapons.js:804-872, 1150, 1210-1216).

		SlosherRules.Params(definition): Params
		SlosherRules.EncodeAim(definition, origin, aimPoint, fallback): (direction, charge)
			-- the request aim: Direction towards the CLAMPED aim point, Charge = normalised distance
		SlosherRules.DecodeAim(definition, direction, charge): (forward, horizontal, dy)
		SlosherRules.Solve(definition, horizontal, dy): (speed, pitch)   -- INKWAVE's heave / lob solve
		SlosherRules.Globs(definition, origin, direction, charge): { Glob }   -- the 8-glob volley
		SlosherRules.GlobParams(definition): Ballistics.Params
	The volley is deterministic (INKWAVE uses no randomness for it), so the server, the thrower's
	prediction and remote players (ShotFired Direction + Charge) build identical globs; the head glob
	lands exactly on the aim point (+ g * dt / 2 cancels the integrator's half-step drop).
	Owner: Chat 12.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ballistics = require(ReplicatedStorage.Shared.Weapons.Ballistics)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)

type WeaponDefinition = WeaponData.WeaponDefinition

export type Params = {
	Windup: number,
	EmptyRetry: number,
	AimYawMinDistance: number,
	AimMinDistance: number,
	AimMaxDistance: number,
	AimMinDy: number,
	AimMaxDy: number,
	HeavePitch: number,
	MinSpeed: number,
	MaxSpeed: number,
	MaxPitch: number,
	Globs: number,
	GlobSpeedFalloff: number,
	GlobPitchStep: number,
	GlobYawStep: number,
	GlobLaunchDelay: number,
	Gravity: number,
	Drag: number,
	Lifetime: number,
	HeadRadius: number,
	TailRadius: number,
	TailDamage: number,
	SplashDamage: number,
	SplashRadius: number,
	SplashCentreOffset: number,
	HeadPaintRadius: number,
	PaintScaleA: number,
	PaintScaleB: number,
	PaintImpactScale: number,
	PaintStretch: number,
	TrailRadius: number,
	TrailEvery: number,
	TrailFirst: number,
	TrailGlobs: number,
	SplashLosLift: number,
	MoveSpeedHeave: number,
}

export type Glob = {
	Index: number, -- 0 = head
	Head: boolean,
	Delay: number, -- seconds after the throw
	Velocity: Vector3,
	HitRadius: number, -- added to the victims' hurtbox radius
	Damage: number,
	PaintRadius: number, -- impact splat radius before the U(0.85, 1.15) jitter (x PaintImpactScale applied)
	Trail: boolean,
}

local STEP = WeaponData.Framework.SimulationStep

local SlosherRules = {}

function SlosherRules.Params(definition: WeaponDefinition): Params
	local block = definition.Slosher
	if block == nil then
		error(string.format("SlosherRules: weapon %s has no Slosher block", definition.Id), 2)
	end
	return block :: any
end

function SlosherRules.GlobParams(definition: WeaponDefinition): Ballistics.Params
	local params = SlosherRules.Params(definition)
	return { StraightTime = 0, Gravity = params.Gravity, Drag = params.Drag, Lifetime = params.Lifetime }
end

local function flatUnit(vector: Vector3): Vector3?
	local flat = Vector3.new(vector.X, 0, vector.Z)
	return if flat.Magnitude < 1e-6 then nil else flat.Unit
end

--[[
	The aim a request carries: Direction towards the aim point after INKWAVE's clamps (horizontal
	distance [AimMinDistance, AimMaxDistance], height [AimMinDy, AimMaxDy]; an aim point closer than
	AimYawMinDistance keeps the camera yaw) and Charge = the clamped distance normalised to 0..1.
]]
function SlosherRules.EncodeAim(definition: WeaponDefinition, origin: Vector3, aimPoint: Vector3, fallback: Vector3): (Vector3, number)
	local params = SlosherRules.Params(definition)
	local offset = aimPoint - origin
	local horizontal = Vector3.new(offset.X, 0, offset.Z).Magnitude
	local forward = (if horizontal > params.AimYawMinDistance then flatUnit(offset) else nil) or flatUnit(fallback) or Vector3.new(0, 0, -1)
	local distance = math.clamp(horizontal, params.AimMinDistance, params.AimMaxDistance)
	local dy = math.clamp(offset.Y, params.AimMinDy, params.AimMaxDy)
	local direction = (forward * distance + Vector3.new(0, dy, 0)).Unit
	local charge = (distance - params.AimMinDistance) / (params.AimMaxDistance - params.AimMinDistance)
	return direction, math.clamp(charge, 0, 1)
end

function SlosherRules.DecodeAim(definition: WeaponDefinition, direction: Vector3, charge: number): (Vector3, number, number)
	local params = SlosherRules.Params(definition)
	local distance = params.AimMinDistance + math.clamp(charge, 0, 1) * (params.AimMaxDistance - params.AimMinDistance)
	local flat = Vector3.new(direction.X, 0, direction.Z)
	local forward = flatUnit(direction) or Vector3.new(0, 0, -1)
	local dy = if flat.Magnitude < 1e-6
		then (if direction.Y >= 0 then params.AimMaxDy else params.AimMinDy)
		else distance * direction.Y / flat.Magnitude
	return forward, distance, math.clamp(dy, params.AimMinDy, params.AimMaxDy)
end

--[[
	INKWAVE's bucket toss: the fixed HeavePitch with the speed that reaches (horizontal, dy) (at least
	MinSpeed) while that speed <= MaxSpeed; otherwise full MaxSpeed on the low ballistic solution,
	clamped to [HeavePitch, MaxPitch] (45 degrees when unreachable).
]]
function SlosherRules.Solve(definition: WeaponDefinition, horizontal: number, dy: number): (number, number)
	local params = SlosherRules.Params(definition)
	local g = params.Gravity
	local heave = params.HeavePitch
	local vMax = params.MaxSpeed
	local cosHeave = math.cos(heave)
	local den = 2 * cosHeave * cosHeave * (horizontal * math.tan(heave) - dy)
	local needed = if den > 1e-3 then math.sqrt((g * horizontal * horizontal) / den) else math.huge
	if needed <= vMax then
		return math.max(params.MinSpeed, needed), heave
	end
	local disc = vMax ^ 4 - g * (g * horizontal * horizontal + 2 * dy * vMax * vMax)
	local pitch = if disc >= 0 then math.atan((vMax * vMax - math.sqrt(disc)) / (g * horizontal)) else math.pi / 4
	return vMax, math.clamp(pitch, heave, params.MaxPitch)
end

function SlosherRules.Globs(definition: WeaponDefinition, _origin: Vector3, direction: Vector3, charge: number): { Glob }
	local params = SlosherRules.Params(definition)
	local forward, horizontal, dy = SlosherRules.DecodeAim(definition, direction, charge)
	local speed, pitch = SlosherRules.Solve(definition, horizontal, dy)
	local yaw = math.atan2(forward.X, forward.Z) -- INKWAVE yaw: forward = (sin, 0, cos)
	local count = math.max(1, math.floor(params.Globs))
	local lift = params.Gravity * STEP * 0.5
	local globs: { Glob } = {}
	for index = 0, count - 1 do
		local k = if count > 1 then index / (count - 1) else 0
		local globSpeed = speed * (1 - params.GlobSpeedFalloff * k)
		local globPitch = pitch - params.GlobPitchStep * k
		local side = if index % 2 == 1 then 1 else -1
		local globYaw = if index == 0 then yaw else yaw + side * params.GlobYawStep * math.min(1, index / 3)
		local cosPitch = math.cos(globPitch)
		local head = index == 0
		table.insert(globs, {
			Index = index,
			Head = head,
			Delay = index * params.GlobLaunchDelay,
			Velocity = Vector3.new(
				math.sin(globYaw) * cosPitch * globSpeed,
				math.sin(globPitch) * globSpeed + lift,
				math.cos(globYaw) * cosPitch * globSpeed
			),
			HitRadius = if head then params.HeadRadius else params.TailRadius,
			Damage = if head then definition.Damage else params.TailDamage,
			PaintRadius = params.HeadPaintRadius * (if head then 1 else params.PaintScaleA - params.PaintScaleB * k) * params.PaintImpactScale,
			Trail = index < params.TrailGlobs,
		})
	end
	return globs
end

return table.freeze(SlosherRules)
