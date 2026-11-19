--!strict
--[[
	BombSim — the thrown-object simulation shared by the server (BombService, SpecialService's Ink
	Tempest canister) and clients (visual bombs, the arc preview). Pure: the world is injected
	(server/client pass a Shared/Weapons/WorldQuery cast; specs pass fake worlds).

	One fixed step (INKWAVE weapons.js:1248-1291, semi-implicit Euler like _updateBombs):
		age += dt; vel.y -= Gravity * dt; pos += vel * dt
		swept segment vs the world only (bombs pass through players):
		  Bounce params  -> pos = hit + n * SurfaceOffset; v += n * (-Restitution * v.n);
		                    v *= FloorDamping (n.Y > FloorNormalY) or WallDamping;
		                    the first floor-like contact arms the fuse ("Armed")
		  no Bounce      -> "Contact": the object stops at hit + n * ContactOffset (canisters)
		armed: fuse -= dt; <= 0 -> "Explode" at the bomb's position
		below KillPlaneY -> "Lost" (no blast); Age >= MaxLifetime -> "Expired"
	Terminal events set Alive = false.

	API:
		BombSim.newState(origin, velocity): State
		BombSim.Step(state, params, world, dt, events?): boolean                 -- Alive
		BombSim.Advance(state, params, world, duration, dt, events?): number     -- whole steps taken
		BombSim.PredictArc(origin, velocity, gravity, world, dt, maxPoints, every): (points, Landing?)
	Owner: Chat 11.
]]

export type Hit = {
	Position: Vector3,
	Normal: Vector3,
	Instance: Instance?,
	Fraction: number,
}

export type World = {
	-- First solid hit along origin -> origin + displacement, or nil.
	Raycast: (origin: Vector3, displacement: Vector3) -> Hit?,
}

export type BounceParams = {
	Restitution: number,
	FloorDamping: number,
	WallDamping: number,
	FloorNormalY: number,
	SurfaceOffset: number,
}

export type Params = {
	Gravity: number,
	Bounce: BounceParams?, -- nil: the first contact stops the object ("Contact")
	ContactOffset: number?, -- no-bounce objects stop this far off the surface (default 0)
	Fuse: number?, -- seconds after arming (nil: never arms)
	KillPlaneY: number,
	MaxLifetime: number,
}

export type State = {
	Position: Vector3,
	Velocity: Vector3,
	Age: number,
	Armed: boolean,
	FuseLeft: number, -- seconds, meaningful while Armed
	Alive: boolean,
	Bounces: number,
}

export type EventKind = "Bounce" | "Armed" | "Contact" | "Explode" | "Lost" | "Expired"

export type Event = {
	Kind: EventKind,
	Position: Vector3,
	Normal: Vector3?,
	Speed: number?, -- Bounce: |v.n| before the bounce
}

export type Landing = {
	Position: Vector3,
	Normal: Vector3,
}

local FUSE_EPSILON = 1e-9

local BombSim = {}

function BombSim.newState(origin: Vector3, velocity: Vector3): State
	return {
		Position = origin,
		Velocity = velocity,
		Age = 0,
		Armed = false,
		FuseLeft = 0,
		Alive = true,
		Bounces = 0,
	}
end

local function push(events: { Event }?, event: Event)
	if events ~= nil then
		table.insert(events, event)
	end
end

function BombSim.Step(state: State, params: Params, world: World, dt: number, events: { Event }?): boolean
	if not state.Alive then
		return false
	end
	state.Age += dt
	local current = state.Velocity
	local velocity = Vector3.new(current.X, current.Y - params.Gravity * dt, current.Z)
	local previous = state.Position
	local position = previous + velocity * dt
	local displacement = position - previous
	local hit = if displacement.Magnitude > 1e-9 then world.Raycast(previous, displacement) else nil
	if hit ~= nil then
		local normal = hit.Normal
		local bounce = params.Bounce
		if bounce == nil then
			state.Position = hit.Position + normal * (params.ContactOffset or 0)
			state.Velocity = velocity
			state.Alive = false
			push(events, { Kind = "Contact", Position = state.Position, Normal = normal })
			return false
		end
		position = hit.Position + normal * bounce.SurfaceOffset
		local normalSpeed = velocity:Dot(normal)
		velocity += normal * (-normalSpeed * bounce.Restitution)
		local floor = normal.Y > bounce.FloorNormalY
		velocity *= if floor then bounce.FloorDamping else bounce.WallDamping
		state.Bounces += 1
		push(events, { Kind = "Bounce", Position = position, Normal = normal, Speed = math.abs(normalSpeed) })
		if floor and not state.Armed and params.Fuse ~= nil then
			state.Armed = true
			state.FuseLeft = params.Fuse
			push(events, { Kind = "Armed", Position = position, Normal = normal })
		end
	end
	state.Position = position
	state.Velocity = velocity
	if state.Armed then
		state.FuseLeft -= dt
		if state.FuseLeft <= FUSE_EPSILON then
			state.Alive = false
			push(events, { Kind = "Explode", Position = position })
			return false
		end
	end
	if position.Y < params.KillPlaneY then
		state.Alive = false
		push(events, { Kind = "Lost", Position = position })
		return false
	end
	if state.Age >= params.MaxLifetime - 1e-9 then
		state.Alive = false
		push(events, { Kind = "Expired", Position = position })
		return false
	end
	return true
end

-- Whole steps covering `duration` (the remainder below one step is not simulated).
function BombSim.Advance(state: State, params: Params, world: World, duration: number, dt: number, events: { Event }?): number
	local steps = math.floor(duration / dt + 1e-9)
	local taken = 0
	for _ = 1, steps do
		if not state.Alive then
			break
		end
		BombSim.Step(state, params, world, dt, events)
		taken += 1
	end
	return taken
end

--[[
	The arc preview (INKWAVE updateArc, weapons.js:1376-1405): the same integrator and step as the
	bomb, one point every `every` steps, ending exactly at the first world hit (the landing ring).
	Returns the points (origin first) and the landing (nil when nothing was hit within maxPoints).
]]
function BombSim.PredictArc(
	origin: Vector3,
	velocity: Vector3,
	gravity: number,
	world: World,
	dt: number,
	maxPoints: number,
	every: number
): ({ Vector3 }, Landing?)
	local points = { origin }
	local position = origin
	local current = velocity
	local stride = math.max(1, math.floor(every))
	local steps = (maxPoints - 1) * stride
	for index = 1, steps do
		local previous = position
		current = Vector3.new(current.X, current.Y - gravity * dt, current.Z)
		position = previous + current * dt
		local hit = world.Raycast(previous, position - previous)
		if hit ~= nil then
			table.insert(points, hit.Position)
			return points, { Position = hit.Position, Normal = hit.Normal }
		end
		if index % stride == 0 then
			table.insert(points, position)
			if #points >= maxPoints then
				break
			end
		end
	end
	return points, nil
end

return table.freeze(BombSim)
