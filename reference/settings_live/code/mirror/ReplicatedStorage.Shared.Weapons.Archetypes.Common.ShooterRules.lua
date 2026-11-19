--!strict
--[[
	ShooterRules — the rules of the Shooter variants (Ivory arsenal, 2026-10-03), shared by the client
	archetype, the server behaviour and the bots so all three agree shot for shot:

	  * Burst (Ink Burst Rifle): `Burst = { Shots, ShotInterval }`. A burst is Shots rounds ShotInterval
	    apart; FireInterval follows its last round. Bursts are told apart from shot times only (the
	    same rule everywhere, so a cut burst never desyncs client and server): a shot STARTS a burst
	    when there is no previous shot, the previous burst is complete, or at least
	    FireInterval - GapSlack passed since the previous shot. A burst that was cut (out of ink,
	    squid form) waits a full FireInterval, so its next shot starts a new burst on both sides.
	  * Pellets (Ink Shotgun): `Pellets = { Count, Cone, VerticalScale? }`. One accepted shot fires
	    Count rounds: the first along the shot's final direction, the others deviated inside Cone
	    degrees by a generator seeded from the shot seed — the server, the shooter's prediction and
	    remote ShotFired copies (which carry Direction and Seed) fly the same pellets.
	  * Semi-auto (Ink Pistol): `SemiAuto = true`. One shot per trigger press; a press made during the
	    cooldown waits inside the fire buffer. The server only sees the FireInterval spacing (it
	    cannot see presses); bots pull the trigger every BotConfig.Weapons.SemiAutoClick seconds.

		ShooterRules.Burst(definition): BurstParams?
		ShooterRules.BurstCount(definition, previousCount, lastShotTime?, shotTime): number
		ShooterRules.SpacingAfter(definition, count): number   -- spacing owed after the count-th round
		ShooterRules.Pellets(definition): PelletParams?
		ShooterRules.SemiAuto(definition): boolean
		ShooterRules.PelletDirections(definition, direction, seed, coneScale?): { Vector3 }
	(2026-10-07) coneScale: the zoom's pellet cone multiplier (Shared/Weapons/Zoom.PelletScale; default 1). The
	same draws from the same seed, only the angles shrink, so a zoomed pattern is the hip-fire one, tighter.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Spread = require(ReplicatedStorage.Shared.Weapons.Spread)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)

type WeaponDefinition = WeaponData.WeaponDefinition

-- The server's spacing tolerance: a shot this close to a full FireInterval still starts a new burst.
local GAP_SLACK = WeaponData.Framework.Validation.IntervalTolerance
-- Pellet directions use their own generator so they never repeat the shot's spread sample.
local PELLET_SEED_OFFSET = 40503

local ShooterRules = {}

function ShooterRules.Burst(definition: WeaponDefinition): WeaponData.BurstParams?
	local burst = definition.Burst
	if burst ~= nil and burst.Shots >= 2 then
		return burst
	end
	return nil
end

-- The position (1..Shots) of a shot leaving at `shotTime` in its burst (always 1 without a burst).
function ShooterRules.BurstCount(definition: WeaponDefinition, previousCount: number, lastShotTime: number?, shotTime: number): number
	local burst = ShooterRules.Burst(definition)
	if burst == nil or lastShotTime == nil or previousCount <= 0 or previousCount >= burst.Shots then
		return 1
	end
	if shotTime - lastShotTime >= definition.FireInterval - GAP_SLACK then
		return 1
	end
	return previousCount + 1
end

-- The spacing owed after the `count`-th round of a burst: ShotInterval inside it, FireInterval after
-- its last round (and always FireInterval without a burst, or with no shot yet).
function ShooterRules.SpacingAfter(definition: WeaponDefinition, count: number): number
	local burst = ShooterRules.Burst(definition)
	if burst ~= nil and count >= 1 and count < burst.Shots then
		return burst.ShotInterval
	end
	return definition.FireInterval
end

function ShooterRules.SemiAuto(definition: WeaponDefinition): boolean
	return definition.SemiAuto == true
end

function ShooterRules.Pellets(definition: WeaponDefinition): WeaponData.PelletParams?
	local pellets = definition.Pellets
	if pellets ~= nil and pellets.Count >= 1 then
		return pellets
	end
	return nil
end

-- Every round of a shot whose final direction is `direction` (one round without Pellets). `coneScale`
-- (default 1) scales the pellet cone (a zoomed shot).
function ShooterRules.PelletDirections(definition: WeaponDefinition, direction: Vector3, seed: number, coneScale: number?): { Vector3 }
	local unit = direction.Unit
	local pellets = ShooterRules.Pellets(definition)
	if pellets == nil or pellets.Count <= 1 then
		return { unit }
	end
	local cone = pellets.Cone * math.max(coneScale or 1, 0)
	local rng = Random.new(seed + PELLET_SEED_OFFSET)
	local directions = { unit }
	for _ = 2, pellets.Count do
		local yawOffset, pitchOffset = Spread.Sample(rng, cone, pellets.VerticalScale)
		table.insert(directions, Spread.Apply(unit, yawOffset, pitchOffset))
	end
	return directions
end

return table.freeze(ShooterRules)
