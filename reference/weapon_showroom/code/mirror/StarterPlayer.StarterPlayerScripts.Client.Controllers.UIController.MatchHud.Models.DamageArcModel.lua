--!strict
--[[
	DamageArcModel — the damage-direction arcs around the screen centre (Chat 38, user request 2026-10-04:
	the old HUD's arcs back, in the designer HUD's style). Pure: no Instances.

	One arc per damage source: hits by the same attacker (or splash from the same spot) refresh and
	strengthen its arc instead of stacking new ones; at most Max arcs (the one closest to fading out makes
	room). Each hit adds its damage to the arc's accumulated damage, which decays with HalfLife, so steady
	fire builds a bold arc and a single chip hit stays small: intensity = clamp(damage / FullDamage,
	MinIntensity, 1). Timeline per arc: fades in over FadeIn after its first hit, holds Hold + HoldPerIntensity
	x intensity after the latest hit, then fades out over Fade.

	screenAngle(camera, origin, source): the ring angle of a world source seen from `origin` (the local
	character) under a camera: 0 = straight ahead (top of the ring), positive = clockwise (to the right), from
	the camera's flattened look direction, so it is right for the third-person camera at any pitch and is
	recomputed every frame while the arc shows (the camera turns, the attacker moves).

		DamageArcModel.new() -> Model   :Add(attackerId?, source, color, amount, now) -> Arc
		                                 :Step(now)  :GetArcs()  :Clear()
		DamageArcModel.alpha(arc, now)   DamageArcModel.intensity(damage)   DamageArcModel.keyOf(attackerId?, source)
		DamageArcModel.screenAngle(camera, origin, source) -> number?
]]

export type Arc = {
	Key: string,
	AttackerId: number?,
	Source: Vector3, -- the world point it points at (follows the attacker while it shows)
	Color: Color3,
	Damage: number, -- accumulated damage (decays with HalfLife)
	Intensity: number, -- 0..1
	StartedAt: number, -- first hit of this showing (fade in)
	HitAt: number, -- latest hit (hold / fade out from here)
	Hits: number,
}

export type Model = {
	Add: (self: Model, attackerId: number?, source: Vector3, color: Color3, amount: number, now: number) -> Arc,
	Step: (self: Model, now: number) -> (),
	GetArcs: (self: Model) -> { Arc },
	Clear: (self: Model) -> (),
	_arcs: { Arc },
}

local DamageArcModel = {}

DamageArcModel.Max = 6
DamageArcModel.FadeIn = 0.08
DamageArcModel.Hold = 0.75
DamageArcModel.HoldPerIntensity = 0.55
DamageArcModel.Fade = 0.55
DamageArcModel.HalfLife = 1.2 -- s: accumulated damage halves (steady fire keeps it high)
DamageArcModel.FullDamage = 100 -- accumulated damage for a full-strength arc (half of 200 HP)
DamageArcModel.MinIntensity = 0.3
DamageArcModel.SpotSize = 6 -- studs: splash from within this grid cell counts as one source

local function finite(value: number): boolean
	return value == value and value ~= math.huge and value ~= -math.huge
end

function DamageArcModel.intensity(damage: number): number
	if not finite(damage) or damage <= 0 then
		return DamageArcModel.MinIntensity
	end
	return math.clamp(damage / DamageArcModel.FullDamage, DamageArcModel.MinIntensity, 1)
end

-- Seconds an arc stays at full strength after its latest hit.
function DamageArcModel.holdOf(arc: Arc): number
	return DamageArcModel.Hold + DamageArcModel.HoldPerIntensity * arc.Intensity
end

function DamageArcModel.alpha(arc: Arc, now: number): number
	local fadeIn = math.clamp((now - arc.StartedAt) / DamageArcModel.FadeIn, 0, 1)
	local since = now - arc.HitAt
	local hold = DamageArcModel.holdOf(arc)
	if since <= hold then
		return fadeIn
	end
	return fadeIn * math.clamp(1 - (since - hold) / DamageArcModel.Fade, 0, 1)
end

-- One arc per attacker; without one, one per splash spot.
function DamageArcModel.keyOf(attackerId: number?, source: Vector3): string
	if attackerId ~= nil then
		return "c" .. tostring(attackerId)
	end
	local cell = DamageArcModel.SpotSize
	return string.format("p%d,%d", math.floor(source.X / cell + 0.5), math.floor(source.Z / cell + 0.5))
end

function DamageArcModel.screenAngle(camera: CFrame, origin: Vector3, source: Vector3): number?
	local look = camera.LookVector
	local flatLook = Vector3.new(look.X, 0, look.Z)
	if flatLook.Magnitude < 1e-4 then
		-- looking straight down / up: the camera's up vector points "ahead" on screen
		local up = camera.UpVector
		flatLook = Vector3.new(up.X, 0, up.Z)
		if flatLook.Magnitude < 1e-4 then
			return nil
		end
	end
	flatLook = flatLook.Unit
	local right = Vector3.new(-flatLook.Z, 0, flatLook.X)
	local offset = source - origin
	local flat = Vector3.new(offset.X, 0, offset.Z)
	if flat.Magnitude < 1e-3 then
		return nil
	end
	return math.atan2(flat:Dot(right), flat:Dot(flatLook))
end

local function remaining(arc: Arc, now: number): number
	return arc.HitAt + DamageArcModel.holdOf(arc) + DamageArcModel.Fade - now
end

local function add(self: Model, attackerId: number?, source: Vector3, color: Color3, amount: number, now: number): Arc
	local damage = if finite(amount) then math.max(amount, 0) else 0
	local key = DamageArcModel.keyOf(attackerId, source)
	local arcs = self._arcs
	for _, arc in arcs do
		if arc.Key == key then
			local decay = 2 ^ (-math.max(now - arc.HitAt, 0) / DamageArcModel.HalfLife)
			arc.Damage = arc.Damage * decay + damage
			arc.Intensity = DamageArcModel.intensity(arc.Damage)
			if DamageArcModel.alpha(arc, now) <= 0 then
				arc.StartedAt = now -- it had faded out: fade in again
			end
			arc.HitAt = now
			arc.Source = source
			arc.Color = color
			arc.Hits += 1
			return arc
		end
	end
	local arc: Arc = {
		Key = key,
		AttackerId = attackerId,
		Source = source,
		Color = color,
		Damage = damage,
		Intensity = DamageArcModel.intensity(damage),
		StartedAt = now,
		HitAt = now,
		Hits = 1,
	}
	table.insert(arcs, arc)
	while #arcs > DamageArcModel.Max do
		-- the arc closest to fading out makes room
		local victim = 1
		for index, other in arcs do
			if other ~= arc and (arcs[victim] == arc or remaining(other, now) < remaining(arcs[victim], now)) then
				victim = index
			end
		end
		table.remove(arcs, victim)
	end
	return arc
end

local function step(self: Model, now: number)
	local arcs = self._arcs
	local index = 1
	while index <= #arcs do
		if remaining(arcs[index], now) <= 0 then
			table.remove(arcs, index)
		else
			index += 1
		end
	end
end

function DamageArcModel.new(): Model
	return {
		Add = add,
		Step = step,
		GetArcs = function(self: Model): { Arc }
			return self._arcs
		end,
		Clear = function(self: Model)
			table.clear(self._arcs)
		end,
		_arcs = {},
	}
end

return DamageArcModel
