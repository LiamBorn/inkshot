--!strict
--[[
	Simulator — one fixed step of a server projectile against an injected world (pure: specs drive it
	with fake worlds).

	Per step (INKWAVE weapons.js:1131-1188, with the reference's Roblox fix "test the world before
	characters"): integrate (Ballistics) -> raycast the step segment against the world -> test hostile
	hurtboxes (sampled at step time - view delay) along the segment CLIPPED at the world hit, nearest
	first -> trail drips every TrailEvery studs of flight -> lifetime -> kill plane.
	Terminal events (World, Combatant, Expired) set projectile.Alive = false; the owner may revive the
	projectile (a bounce or a pierce) after handling the event.

		Simulator.Step(projectile, world, dt, events): boolean   -- appends events, returns Alive
	Wave H (Chat 32): a Combatant event carries the victim's hit Zone (Shared/Weapons/HitZones.ForSegment
	on the step segment and the lag-compensated hurtbox the round met).
	Owner: Chat 07.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Combat = require(ReplicatedStorage.Shared.Types.Combat)
local Ballistics = require(ReplicatedStorage.Shared.Weapons.Ballistics)
local HitZones = require(ReplicatedStorage.Shared.Weapons.HitZones)
local Hurtbox = require(ReplicatedStorage.Shared.Weapons.Hurtbox)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)

local FRAMEWORK = WeaponData.Framework

export type WorldHit = {
	Position: Vector3,
	Normal: Vector3,
	Instance: Instance?,
	Fraction: number, -- 0..1 along the queried segment
}

export type Target = {
	CombatantId: number,
	Feet: Vector3,
	Height: number,
}

export type Projectile = {
	Id: number,
	OwnerId: number,
	State: Ballistics.State,
	Params: Ballistics.Params,
	Radius: number,
	SimTime: number, -- server time of State
	ViewDelay: number, -- victims are sampled this far in the past
	HitCombatants: boolean,
	HitWorld: boolean,
	TrailEvery: number?, -- studs between trail drips (nil = no trail)
	TrailCounter: number, -- distance accumulator (starts negative: first drip at TrailFirst)
	Travelled: number,
	Ignore: { [number]: boolean }, -- combatants this projectile no longer hits (pierced)
	Alive: boolean,
}

export type World = {
	-- First solid hit along origin -> origin + displacement, or nil.
	Raycast: (origin: Vector3, displacement: Vector3) -> WorldHit?,
	-- Hostile, alive hurtboxes at `time` near `center` (within `reach` horizontally).
	GetTargets: (projectile: Projectile, time: number, center: Vector3, reach: number) -> { Target },
}

export type EventKind = "World" | "Combatant" | "Trail" | "Expired"

export type Event = {
	Kind: EventKind,
	Position: Vector3,
	Normal: Vector3?,
	Direction: Vector3?, -- travel direction at the event
	CombatantId: number?,
	Instance: Instance?,
	Reason: string?, -- Expired: "Lifetime" | "KillPlane"
	Zone: Combat.HitZone?, -- Combatant: the hit zone (wave H)
}

local Simulator = {}

function Simulator.Step(projectile: Projectile, world: World, dt: number, events: { Event }): boolean
	if not projectile.Alive then
		return false
	end
	local state = projectile.State
	local previous = state.Position
	Ballistics.Step(state, projectile.Params, dt)
	projectile.SimTime += dt
	local current = state.Position
	local displacement = current - previous
	local length = displacement.Magnitude
	local speed = state.Velocity.Magnitude
	local direction = if length > 1e-9
		then displacement / length
		elseif speed > 1e-9 then state.Velocity / speed
		else -Vector3.yAxis

	local worldHit: WorldHit? = nil
	local clip = 1
	if projectile.HitWorld and length > 1e-9 then
		worldHit = world.Raycast(previous, displacement)
		if worldHit ~= nil then
			clip = math.clamp(worldHit.Fraction, 0, 1)
		end
	end

	if projectile.HitCombatants and length > 1e-9 then
		local clippedEnd = previous + displacement * clip
		local center = (previous + clippedEnd) / 2
		local reach = FRAMEWORK.ActorBroadphase + length * clip / 2
		local bestTarget: Target? = nil
		local bestFraction = math.huge
		for _, target in world.GetTargets(projectile, projectile.SimTime - projectile.ViewDelay, center, reach) do
			if not projectile.Ignore[target.CombatantId] then
				local fraction = Hurtbox.TestSegment(previous, clippedEnd, target.Feet, target.Height, projectile.Radius)
				if fraction ~= nil and fraction < bestFraction then
					bestTarget = target
					bestFraction = fraction
				end
			end
		end
		if bestTarget ~= nil then
			projectile.Travelled += length * clip * bestFraction
			projectile.Alive = false
			local target = bestTarget :: Target
			local zone: Combat.HitZone = (HitZones.ForSegment(previous, clippedEnd, target.Feet, target.Height)) :: any
			table.insert(events, {
				Kind = "Combatant",
				Position = previous + (clippedEnd - previous) * bestFraction,
				Direction = direction,
				CombatantId = target.CombatantId,
				Zone = zone,
			})
			return false
		end
	end

	if worldHit ~= nil then
		projectile.Travelled += length * clip
		projectile.Alive = false
		table.insert(events, {
			Kind = "World",
			Position = worldHit.Position,
			Normal = worldHit.Normal,
			Direction = direction,
			Instance = worldHit.Instance,
		})
		return false
	end

	projectile.Travelled += length
	local every = projectile.TrailEvery
	if every ~= nil and every > 0 then
		projectile.TrailCounter += length
		while projectile.TrailCounter >= every do
			projectile.TrailCounter -= every
			-- The drip sits where the accumulator crossed the threshold inside this step.
			table.insert(events, {
				Kind = "Trail",
				Position = current - direction * projectile.TrailCounter,
				Direction = direction,
			})
		end
	end

	if state.Age >= projectile.Params.Lifetime - 1e-9 then
		projectile.Alive = false
		table.insert(events, { Kind = "Expired", Position = current, Direction = direction, Reason = "Lifetime" })
		return false
	end
	if current.Y < FRAMEWORK.KillPlaneY then
		projectile.Alive = false
		table.insert(events, { Kind = "Expired", Position = current, Direction = direction, Reason = "KillPlane" })
		return false
	end
	return true
end

return table.freeze(Simulator)
