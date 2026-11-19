--!strict
--[[
	ServerKit — server helpers shared by the Chat 12 archetype behaviours (not a behaviour itself:
	WeaponService only loads Archetypes/<ArchetypeId>).

		ServerKit.RoundSpec(shot, direction, overrides?): ProjectileSpec
			-- a weapon round from the entry's Projectile block: flat Damage (tag Direct), impact splat and
			-- trail drips from its Paint block, lag compensation from the validated shot
		ServerKit.ImpactPaint(paint, radius?, stretch?), ServerKit.TrailPaint(paint)
		ServerKit.Schedule(queue, due, spec) / ServerKit.Flush(context, queue)
			-- staggered projectiles (slosher globs): spawned now when due, else by the behaviour's Step
		ServerKit.Splash(context, args): { [number]: number }   -- victimId -> amount requested
		ServerKit.PaintBelow(context, source, position, radius, probe): number   -- a splat on the ground under a point
		ServerKit.ViewDelay(clientTime, now): number             -- the shooter's victim rewind (clamped)
		ServerKit.IsAlive(context, combatantId): boolean
		ServerKit.Lerp(a, b, t)
	Owner: Chat 12.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Combat = require(ReplicatedStorage.Shared.Types.Combat)
local PaintTypes = require(ReplicatedStorage.Shared.Types.Paint)
local NetworkConfig = require(ReplicatedStorage.Shared.Config.NetworkConfig)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)
local WeaponTypes = require(script.Parent.Parent.Parent.WeaponTypes)

type ServerContext = WeaponTypes.ServerContext
type ValidatedShot = WeaponTypes.ValidatedShot
type ProjectileSpec = WeaponTypes.ProjectileSpec

export type Scheduled = { Due: number, Spec: ProjectileSpec }

export type SplashArgs = {
	OwnerId: number,
	WeaponId: string,
	Center: Vector3,
	Radius: number, -- studs, measured to the victim's feet + CentreOffset
	Near: number, -- damage at the centre
	Far: number, -- damage at the edge (linear falloff)
	CentreOffset: number, -- victim point height above the feet
	Time: number, -- history sample time (lag compensation)
	LosFrom: Vector3?, -- line of sight origin (default Center)
	Exclude: { [number]: boolean }?, -- victims already hit (updated with the new ones)
	Tags: { string }?,
}

local FRAMEWORK = WeaponData.Framework
local VALIDATION = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig).Weapon -- (audit 2026-11-12, D4 / shared#3) server only
local DIRECT_TAGS = table.freeze({ "Direct" })
local SPLASH_TAGS = table.freeze({ "Splash" })

local ServerKit = {}

function ServerKit.Lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

function ServerKit.ViewDelay(clientTime: number, now: number): number
	return math.clamp(now - clientTime + VALIDATION.InterpolationDelay, 0, NetworkConfig.MaxLagCompensation)
end

function ServerKit.IsAlive(context: ServerContext, combatantId: number): boolean
	local stateId = context.GetState(combatantId)
	return CharacterState.IsValidId(stateId) and CharacterState.GetInfo(stateId).Alive
end

function ServerKit.ImpactPaint(paint: WeaponData.PaintParams, radius: number?, stretch: number?): any
	return {
		Radius = radius or paint.ImpactRadius,
		JitterMin = paint.ImpactJitterMin,
		JitterMax = paint.ImpactJitterMax,
		Stretch = stretch or paint.ImpactStretch,
		Kind = "Weapon",
	}
end

function ServerKit.TrailPaint(paint: WeaponData.PaintParams): any
	return {
		Radius = paint.TrailRadius,
		JitterMin = paint.TrailJitterMin,
		JitterMax = paint.TrailJitterMax,
		Every = paint.TrailEvery,
		First = paint.TrailFirst,
		Kind = "Trail",
	}
end

-- A weapon round from the entry's Projectile / Paint blocks (Shooter-family rounds, blaster shells).
function ServerKit.RoundSpec(shot: ValidatedShot, direction: Vector3, overrides: { [string]: any }?): ProjectileSpec
	local definition = shot.Definition
	local projectile = definition.Projectile
	if projectile == nil then
		error(string.format("ServerKit.RoundSpec: weapon %s has no Projectile block", definition.Id), 2)
	end
	local paint = definition.Paint
	local spec: { [string]: any } = {
		OwnerId = shot.CombatantId,
		Origin = shot.Origin,
		Velocity = direction * projectile.Speed,
		Params = projectile,
		Radius = projectile.Radius,
		SpawnTime = shot.SpawnTime,
		ViewDelay = shot.ViewDelay,
		Seed = shot.Seed,
		PaintOwnerId = shot.PaintOwnerId,
		Damage = definition.Damage,
		DamageTags = DIRECT_TAGS,
		-- Wave H (Chat 32): direct hits of weapon rounds are hit-zoned (Shared/Weapons/HitZones).
		Zoned = true,
		ZoneMultipliers = definition.Zones,
		Falloff = definition.Falloff,
		SourceKind = "Weapon",
		WeaponId = definition.Id,
		ImpactPaint = if paint ~= nil then ServerKit.ImpactPaint(paint) else nil,
		TrailPaint = if paint ~= nil then ServerKit.TrailPaint(paint) else nil,
	}
	if overrides ~= nil then
		for key, value in overrides do
			spec[key] = value
		end
	end
	return spec :: any
end

-- Spawns now when `due` has passed (lag-compensated), else queues it for Flush.
function ServerKit.Schedule(context: ServerContext, queue: { Scheduled }, due: number, spec: ProjectileSpec)
	if due <= context.Now() then
		spec.SpawnTime = due
		context.Projectiles:Spawn(spec)
	else
		table.insert(queue, { Due = due, Spec = spec })
	end
end

function ServerKit.Flush(context: ServerContext, queue: { Scheduled })
	if #queue == 0 then
		return
	end
	local now = context.Now()
	local index = 1
	while index <= #queue do
		local entry = queue[index]
		if entry.Due <= now then
			table.remove(queue, index)
			entry.Spec.SpawnTime = entry.Due
			local ok, problem = pcall(context.Projectiles.Spawn, context.Projectiles, entry.Spec)
			if not ok then
				warn("[ServerKit] scheduled projectile failed: " .. tostring(problem))
			end
		else
			index += 1
		end
	end
end

--[[
	Area damage: hostile, alive victims (lag-compensated at args.Time) whose feet + CentreOffset lie
	within Radius of Center with a clear line from LosFrom; linear Near -> Far falloff. Victims in
	Exclude are skipped and the new ones are added to it.
]]
function ServerKit.Splash(context: ServerContext, args: SplashArgs): { [number]: number }
	local applied: { [number]: number } = {}
	local exclude = args.Exclude
	local from = args.LosFrom or args.Center
	local lift = Vector3.new(0, args.CentreOffset, 0)
	for _, target in context.GetTargets(args.OwnerId, args.Center, args.Radius + args.CentreOffset, args.Time) do
		local id = target.CombatantId
		if exclude == nil or not exclude[id] then
			local point = target.Feet + lift
			local distance = (point - args.Center).Magnitude
			if distance <= args.Radius and not context.IsLineBlocked(from, point) then
				if exclude ~= nil then
					exclude[id] = true
				end
				local amount = ServerKit.Lerp(args.Near, args.Far, math.clamp(distance / args.Radius, 0, 1))
				applied[id] = amount
				local request: Combat.DamageRequest = {
					VictimId = id,
					AttackerId = args.OwnerId,
					Amount = amount,
					SourceKind = "Weapon",
					WeaponId = args.WeaponId,
					SourcePosition = args.Center,
					Tags = args.Tags or SPLASH_TAGS,
				}
				local ok, problem = pcall(context.ApplyDamage, request)
				if not ok then
					warn("[ServerKit] splash damage failed: " .. tostring(problem))
				end
			end
		end
	end
	return applied
end

-- Paints a splat on the ground found within `probe` studs below `position` (0 cells when none).
function ServerKit.PaintBelow(
	context: ServerContext,
	source: PaintTypes.PaintSource,
	position: Vector3,
	radius: number,
	probe: number,
	extra: { [string]: any }?
): number
	if source.OwnerId <= 0 then
		return 0
	end
	local hit = context.Cast(position, Vector3.new(0, -probe, 0))
	if hit == nil then
		return 0
	end
	local splat: { [string]: any } = {
		Position = hit.Position + hit.Normal * FRAMEWORK.ImpactNormalOffset,
		Radius = radius,
		Normal = hit.Normal,
	}
	if extra ~= nil then
		for key, value in extra do
			splat[key] = value
		end
	end
	return context.Paint(source, splat :: any)
end

return table.freeze(ServerKit)
