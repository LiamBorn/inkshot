--!strict
--[[
	TidalSlamSim — Tidal Slam's motion timeline and blast rules (INKWAVE actor.js:773-846), pure: the
	collision "mover" is injected (the server moves the real character root; specs use a flat floor).

	Timeline, one fixed step at a time:
		start  velocity = (vx * InheritHorizontal, Rise.Speed, vz * InheritHorizontal)
		Rise   vel.y -= Rise.Gravity * dt; vel.xz damps toward steer * SteerSpeed (rate SteerDamping);
		       after Rise.Time -> Hang, vel = (0, Hang.EntrySpeed, 0)                       event "Hang"
		Hang   vel.y = Hang.Speed; after Hang.Time -> Fall, vel = (0, -Fall.Speed, 0)       event "Fall"
		Fall   vel.y = -Fall.Speed; grounded or Fall.Timeout -> Done                         event "Impact"
	Every step moves the feet through `mover(feet, displacement)`; a blocked upward move stops the
	rise, a blocked horizontal move loses that velocity component. On flat ground the whole move
	takes ~0.89 s (apex ~11.8 studs).

	Blast (feet to feet, 3D): d < KillRadius -> DamageMax; d <= Radius ->
	DamageMin + (DamageMax - DamageMin) * OuterScale * (1 - (d - KillRadius) / (Radius - KillRadius)).

	API:
		TidalSlamSim.new(feet, velocity, def): State
		TidalSlamSim.Step(state, def, steer, mover, dt, events?): boolean      -- true while running
		TidalSlamSim.Damage(distance, blast): number?
		TidalSlamSim.PaintPattern(center, def, rng): { { Position, Radius } }
	Owner: Chat 11.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MathUtil = require(ReplicatedStorage.Shared.Utilities.MathUtil)

export type Phase = "Rise" | "Hang" | "Fall" | "Done"

export type State = {
	Phase: Phase,
	PhaseTime: number,
	Time: number,
	Feet: Vector3,
	Velocity: Vector3,
	Grounded: boolean,
	ImpactPosition: Vector3?,
}

export type MoveResult = {
	Feet: Vector3,
	Grounded: boolean,
	BlockedUp: boolean, -- a ceiling stopped the upward part of the move
	BlockedNormal: Vector3?, -- the last surface that blocked the move
}

-- Moves the feet by `displacement`, resolving collisions.
export type Mover = (feet: Vector3, displacement: Vector3) -> MoveResult

export type Blast = {
	Radius: number,
	KillRadius: number,
	DamageMax: number,
	DamageMin: number,
	OuterScale: number,
	LosHeight: number,
}

export type Splat = { Position: Vector3, Radius: number }

local TidalSlamSim = {}

function TidalSlamSim.new(feet: Vector3, velocity: Vector3, def: any): State
	local inherit = def.Rise.InheritHorizontal
	return {
		Phase = "Rise",
		PhaseTime = 0,
		Time = 0,
		Feet = feet,
		Velocity = Vector3.new(velocity.X * inherit, def.Rise.Speed, velocity.Z * inherit),
		Grounded = false,
		ImpactPosition = nil,
	}
end

local function push(events: { string }?, name: string)
	if events ~= nil then
		table.insert(events, name)
	end
end

function TidalSlamSim.Step(state: State, def: any, steer: Vector3, mover: Mover, dt: number, events: { string }?): boolean
	if state.Phase == "Done" then
		return false
	end
	state.PhaseTime += dt
	state.Time += dt
	local velocity = state.Velocity
	if state.Phase == "Rise" then
		local rise = def.Rise
		local target = Vector3.new(steer.X, 0, steer.Z)
		if target.Magnitude > 1 then
			target = target.Unit
		end
		target *= rise.SteerSpeed
		velocity = Vector3.new(
			MathUtil.damp(velocity.X, target.X, rise.SteerDamping, dt),
			velocity.Y - rise.Gravity * dt,
			MathUtil.damp(velocity.Z, target.Z, rise.SteerDamping, dt)
		)
		if state.PhaseTime > rise.Time then
			state.Phase = "Hang"
			state.PhaseTime = 0
			velocity = Vector3.new(0, def.Hang.EntrySpeed, 0)
			push(events, "Hang")
		end
	elseif state.Phase == "Hang" then
		velocity = Vector3.new(velocity.X, def.Hang.Speed, velocity.Z)
		if state.PhaseTime > def.Hang.Time then
			state.Phase = "Fall"
			state.PhaseTime = 0
			velocity = Vector3.new(0, -def.Fall.Speed, 0)
			push(events, "Fall")
		end
	else
		velocity = Vector3.new(velocity.X, -def.Fall.Speed, velocity.Z)
	end

	local result = mover(state.Feet, velocity * dt)
	state.Feet = result.Feet
	state.Grounded = result.Grounded
	if result.BlockedUp and velocity.Y > 0 then
		velocity = Vector3.new(velocity.X, 0, velocity.Z)
	end
	local blocked = result.BlockedNormal
	if blocked ~= nil and math.abs(blocked.Y) < 0.6 then
		local into = velocity:Dot(blocked)
		if into < 0 then
			velocity -= blocked * into
		end
	end
	state.Velocity = velocity

	if state.Phase == "Fall" and (state.Grounded or state.PhaseTime > def.Fall.Timeout) then
		state.Phase = "Done"
		state.ImpactPosition = state.Feet
		push(events, "Impact")
		return false
	end
	return true
end

function TidalSlamSim.Damage(distance: number, blast: Blast): number?
	if distance ~= distance or distance > blast.Radius then
		return nil
	end
	if distance < blast.KillRadius then
		return blast.DamageMax
	end
	local u = (distance - blast.KillRadius) / (blast.Radius - blast.KillRadius)
	return blast.DamageMin + (blast.DamageMax - blast.DamageMin) * blast.OuterScale * (1 - u)
end

function TidalSlamSim.PaintPattern(center: Vector3, def: any, rng: Random): { Splat }
	local paint = def.Paint
	local radius = def.Blast.Radius
	local splats: { Splat } = {
		{ Position = center + Vector3.new(0, paint.CenterLift, 0), Radius = paint.CenterRadius },
	}
	for index = 0, paint.RingSplats - 1 do
		local angle = (index / paint.RingSplats) * math.pi * 2 + rng:NextNumber() * paint.RingAngleJitter
		local distance = radius
			* (paint.RingDistanceMin + rng:NextNumber() * (paint.RingDistanceMax - paint.RingDistanceMin))
		table.insert(splats, {
			Position = center + Vector3.new(math.cos(angle) * distance, paint.RingLift, math.sin(angle) * distance),
			Radius = paint.RingRadiusMin + rng:NextNumber() * (paint.RingRadiusMax - paint.RingRadiusMin),
		})
	end
	return splats
end

return table.freeze(TidalSlamSim)
