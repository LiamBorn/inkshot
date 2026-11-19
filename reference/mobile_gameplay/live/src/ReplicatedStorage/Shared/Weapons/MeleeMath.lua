--!strict
--[[
	MeleeMath — Quick Melee's rules, pure (GameplayNew melee, 2026-10-14; numbers in Shared/Config/MeleeConfig): the
	client predicts with them (WeaponController:TryMelee) and the server decides with them (WeaponService RequestMelee).

	Cone: a target is a combatant's hurtbox (Shared/Weapons/Hurtbox: a vertical capsule on its feet). The point of its
	axis nearest the attacker's chest is tested: its SURFACE (that point less the capsule radius) must be within Range
	studs of the chest, and the direction to the point within HalfAngle degrees of the aim (a body overlapping the chest
	counts when it is anywhere in front: within 90 degrees). Of the targets that pass, the nearest (then the most
	central) wins; `blocked(from, to)` (a wall between the chest and the hit point) drops a target.

		MeleeMath.axisPoint(apex, feet, height) -> Vector3
		MeleeMath.test(apex, direction, target, params) -> Hit?
		MeleeMath.pick(apexes, directions, targets, params, blocked?) -> { Hit }   at most params.MaxTargets, nearest first
		MeleeMath.gate(snapshot) -> (boolean, reason?)                            the client's press rules
		MeleeMath.judge(facts) -> (boolean, reason?)                              the server's request rules
		MeleeMath.timing(clientTime, arrival, timingAllowance, rewindAllowance, windUp, interpolationDelay, maxLag)
		    -> (start, strikeAt, viewDelay)                                       the server's clock for a swing
		MeleeMath.cooldownLeft(lastStart, now, cooldown) -> number
	Owner: GameplayNew melee session.
]]

local Hurtbox = require(script.Parent.Hurtbox)

export type Target = { CombatantId: number, Feet: Vector3, Height: number }
export type Params = {
	Range: number, -- studs from the chest to the hurtbox surface
	HalfAngle: number, -- degrees
	MaxTargets: number?, -- default 1
	Radius: number?, -- the hurtbox radius (default Hurtbox.Radius)
}
export type Hit = {
	CombatantId: number,
	Point: Vector3, -- where the swing meets the body (its surface toward the chest)
	Distance: number, -- studs from the chest to that surface
	Angle: number, -- degrees off the aim
}

-- What the client's press reads (WeaponController builds it once per press).
export type Snapshot = {
	Enabled: boolean,
	Context: string?, -- InputController:GetContext()
	ControlsLocked: boolean,
	MapHeld: boolean,
	Alive: boolean,
	CanFire: boolean, -- MovementController:CanFire(): kid form, a CanFire state, no movement lock
	Throwing: boolean, -- the grenade aim is held
	Charging: boolean, -- a charge / roll / spin is building (releasing it would fire)
	Now: number,
	LastStart: number, -- the last swing's start (-math.huge = none)
	Cooldown: number,
}

-- What the server's request check reads (WeaponService builds it per request).
export type Facts = {
	Enabled: boolean,
	ControlsLocked: boolean,
	HasRoot: boolean,
	Kid: boolean, -- the state's form is Kid
	CanFire: boolean, -- CharacterState info CanFire
	Start: number, -- the swing's latency-bounded start
	LastStart: number, -- the last accepted swing's start (-math.huge = none)
	Cooldown: number,
	CooldownSlack: number,
}

local MeleeMath = {}

local EPSILON = 1e-6

-- The point of the capsule axis (feet + r .. feet + max(r, height - r)) nearest `apex`.
function MeleeMath.axisPoint(apex: Vector3, feet: Vector3, height: number): Vector3
	local low, high = Hurtbox.GetAxis(feet, height)
	local span = high - low
	local length2 = span:Dot(span)
	if length2 < EPSILON then
		return low
	end
	local t = math.clamp((apex - low):Dot(span) / length2, 0, 1)
	return low + span * t
end

-- `target` hit from `apex` aiming along `direction`, or nil (out of reach or outside the cone).
function MeleeMath.test(apex: Vector3, direction: Vector3, target: Target, params: Params): Hit?
	if direction.Magnitude < EPSILON then
		return nil
	end
	local radius = params.Radius or Hurtbox.Radius
	local point = MeleeMath.axisPoint(apex, target.Feet, target.Height)
	local offset = point - apex
	local centre = offset.Magnitude
	local surface = math.max(centre - radius, 0)
	if surface > params.Range then
		return nil
	end
	local angle = 0
	local contact = point
	if centre > EPSILON then
		local unit = offset / centre
		angle = math.deg(math.acos(math.clamp(unit:Dot(direction.Unit), -1, 1)))
		local limit = if centre <= radius then 90 else params.HalfAngle
		if angle > limit then
			return nil
		end
		if centre > radius then
			contact = apex + unit * (centre - radius)
		end
	end
	return { CombatantId = target.CombatantId, Point = contact, Distance = surface, Angle = angle }
end

--[[
	The targets the swing lands on: every apex x direction pair is tried (the server tries the newest chest and the
	chest carried along its velocity, the request's aim and the relayed one), each target keeps its best pass, a
	`blocked` one (a wall from that apex to the hit point) is dropped. Nearest first, then most central; at most
	MaxTargets (default 1).
]]
function MeleeMath.pick(
	apexes: { Vector3 },
	directions: { Vector3 },
	targets: { Target },
	params: Params,
	blocked: ((from: Vector3, to: Vector3) -> boolean)?
): { Hit }
	local best: { [number]: Hit } = {}
	for _, target in targets do
		for _, apex in apexes do
			for _, direction in directions do
				local hit = MeleeMath.test(apex, direction, target, params)
				local current = best[target.CombatantId]
				if hit ~= nil and (current == nil or hit.Distance < current.Distance or (hit.Distance == current.Distance and hit.Angle < current.Angle)) then
					if blocked == nil or not blocked(apex, hit.Point) then
						best[target.CombatantId] = hit
					end
				end
			end
		end
	end
	local hits: { Hit } = {}
	for _, hit in best do
		table.insert(hits, hit)
	end
	table.sort(hits, function(a: Hit, b: Hit): boolean
		if a.Distance ~= b.Distance then
			return a.Distance < b.Distance
		end
		if a.Angle ~= b.Angle then
			return a.Angle < b.Angle
		end
		return a.CombatantId < b.CombatantId
	end)
	local limit = math.max(1, math.floor(params.MaxTargets or 1))
	while #hits > limit do
		table.remove(hits)
	end
	return hits
end

function MeleeMath.cooldownLeft(lastStart: number, now: number, cooldown: number): number
	return math.clamp(lastStart + cooldown - now, 0, cooldown)
end

-- The client's press rules, in order; the reason names the first that refuses.
function MeleeMath.gate(s: Snapshot): (boolean, string?)
	if not s.Enabled then
		return false, "Disabled"
	end
	if s.Context ~= "Gameplay" then
		return false, "Context"
	end
	if s.ControlsLocked then
		return false, "ControlsLocked"
	end
	if s.MapHeld then
		return false, "Map"
	end
	if not s.Alive then
		return false, "Dead"
	end
	if not s.CanFire then
		return false, "CannotSwing"
	end
	if s.Throwing then
		return false, "Throwing"
	end
	if s.Charging then
		return false, "Busy"
	end
	if MeleeMath.cooldownLeft(s.LastStart, s.Now, s.Cooldown) > 0 then
		return false, "Cooldown"
	end
	return true, nil
end

-- The server's request rules (after the schema, sequence and clock checks), in order.
function MeleeMath.judge(f: Facts): (boolean, string?)
	if not f.Enabled then
		return false, "Disabled"
	end
	if f.ControlsLocked then
		return false, "ControlsLocked"
	end
	if not f.HasRoot or not f.CanFire or not f.Kid then
		return false, "CannotSwing"
	end
	if f.Start - f.LastStart < f.Cooldown - f.CooldownSlack then
		return false, "Cooldown"
	end
	return true, nil
end

--[[
	The server's clock for a swing a player started at `clientTime` that arrived at `arrival` (the shots' rules,
	WeaponService W2 / W7): its start, bounded by the timing allowance; when the hit lands (start + windUp, never before
	the arrival); and how far the victims are rewound then: from the moment the attacker saw the strike (the
	rewind-bounded start + windUp) to strikeAt, plus the interpolation delay, capped at maxLag (FireValidator.ViewDelay).
	Bots pass allowances of 0 (no latency: they swing now and see victims where they are).
]]
function MeleeMath.timing(
	clientTime: number,
	arrival: number,
	timingAllowance: number,
	rewindAllowance: number,
	windUp: number,
	interpolationDelay: number,
	maxLag: number
): (number, number, number)
	local start = math.min(math.max(clientTime, arrival - timingAllowance), arrival)
	local strikeAt = math.max(start + windUp, arrival)
	local seen = math.min(math.max(clientTime, arrival - rewindAllowance), arrival) + windUp
	local viewDelay = math.clamp(strikeAt - seen + interpolationDelay, 0, maxLag)
	return start, strikeAt, viewDelay
end

return table.freeze(MeleeMath)
