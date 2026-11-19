--!strict
--[[
	WeaponData — typed, validated access to Config/WeaponConfig (the only way framework code reads it).

		WeaponData.Get(weaponId): WeaponDefinition?     -- nil for unknown ids
		WeaponData.Require(weaponId): WeaponDefinition  -- raises for unknown ids (programming errors)
		WeaponData.IsWeapon(value): boolean             -- any value (remote payloads)
		WeaponData.GetIds(): { WeaponId }               -- sorted
		WeaponData.Framework                            -- WeaponConfig.Framework
		WeaponData.Validate(definition): { string }     -- problems (empty = valid); used by specs

	Common fields are typed here. Archetype-specific blocks (`Roller`, `Charger`, ...) stay loosely typed
	maps: each archetype module casts its own block to its own type.
	Owner: Chat 07.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Combat = require(ReplicatedStorage.Shared.Types.Combat)
local WeaponConfig = require(ReplicatedStorage.Shared.Config.WeaponConfig)

export type WeaponId = Combat.WeaponId
export type ArchetypeId = Combat.ArchetypeId

export type ProjectileParams = {
	Speed: number, -- studs/s at the muzzle
	StraightTime: number, -- seconds without gravity/drag (math.huge = never)
	Gravity: number, -- studs/s^2 after the straight phase
	Drag: number, -- 1/s, multiplicative, after the straight phase
	Lifetime: number, -- seconds
	Radius: number, -- studs added to the victim's hurtbox radius
	BallisticSolve: boolean, -- launch pitch re-solved through the aim point
}

export type SpreadParams = {
	Ground: number, -- degrees at full bloom, grounded
	Air: number, -- degrees at full bloom, airborne
	FirstShotScale: number, -- cone x lerp(FirstShotScale, 1, bloom)
	BloomPerShot: number,
	BloomRecoveryTime: number, -- seconds for full bloom to recover once shots stop
}

export type PaintParams = {
	ImpactRadius: number,
	ImpactJitterMin: number,
	ImpactJitterMax: number,
	ImpactStretch: number,
	TrailRadius: number,
	TrailJitterMin: number,
	TrailJitterMax: number,
	TrailEvery: number,
	TrailFirst: number,
}

-- Shooter variants (Archetypes/Common/ShooterRules).
export type BurstParams = {
	Shots: number, -- rounds per burst
	ShotInterval: number, -- seconds between the rounds of a burst (FireInterval follows the last one)
}

export type PelletParams = {
	Count: number, -- rounds per shot
	Cone: number, -- degrees around the shot direction
	VerticalScale: number?, -- the cone's vertical squash (default Framework.SpreadVerticalScale)
}

-- Wave H (Chat 32): the weapon slot a weapon belongs in (Shared/Weapons/WeaponSlots).
export type SlotName = "Primary" | "Secondary" | "Utility"

-- Wave H (Chat 32): a magazine (Shared/Weapons/Magazine): shots spend rounds; a reload draws
-- InkPerRound x the rounds it adds from the ink tank.
export type MagazineParams = {
	Size: number, -- rounds
	ReloadTime: number, -- seconds
	InkPerRound: number, -- ink drawn from the tank per round reloaded
}

-- Wave H (Chat 32): damage falloff by the distance a round flew (linear from Start to End).
export type FalloffParams = {
	Start: number, -- studs of full damage
	End: number, -- studs where the damage reaches MinScale
	MinScale: number, -- 0..1
}

-- Zoom (2026-10-07): aiming down the sights (Shared/Weapons/Zoom).
export type ZoomParams = {
	FovKick: number, -- camera FOV kick while zoomed (INKWAVE kick units, < 0 narrows)
	Boom: number, -- studs added to the camera boom (< 0 moves it in)
	SpreadScale: number, -- 0..1: the spread cone x this once fully zoomed
	PelletScale: number?, -- 0..1: the pellet cone x this once fully zoomed (Pellets weapons; default 1)
	InTime: number, -- seconds from the zoom press to full accuracy
	MoveSpeed: number, -- kid top speed while zoomed (studs/s)
}

export type WeaponDefinition = {
	Id: WeaponId,
	DisplayName: string,
	Archetype: ArchetypeId,
	Reticle: string,
	Slot: SlotName?, -- wave H weapon slot (default "Primary")
	Retired: boolean?, -- wave H: not offered in loadouts (kept for Gun Game, custom matches and specs)
	Magazine: MagazineParams?, -- wave H: rounds instead of ink per shot (nil = ink per shot)
	Zones: { [string]: number }?, -- wave H: hit-zone multiplier overrides (Head / Body / Limb)
	Falloff: FalloffParams?, -- wave H: round damage scaled by flight distance
	Sound: string?, -- shot cue family (FXController/FeedbackMap); default: the archetype
	SpecialId: string,
	SpecialPoints: number,
	Range: number,
	FireInterval: number,
	Damage: number,
	InkCost: number,
	MoveSpeedFiring: number,
	Recoil: number,
	Projectile: ProjectileParams?,
	Spread: SpreadParams?,
	Paint: PaintParams?,
	-- Archetype-specific data blocks (Chat 12 casts them).
	Roller: { [string]: any }?,
	Charger: { [string]: any }?,
	Blaster: { [string]: any }?,
	Dualies: { [string]: any }?,
	Slosher: { [string]: any }?,
	Splatling: { [string]: any }?,
	Burst: BurstParams?,
	Pellets: PelletParams?,
	SemiAuto: boolean?, -- Shooter: one shot per trigger press (Archetypes/Common/ShooterRules)
	Zoom: ZoomParams?, -- 2026-10-07: the weapon can aim down the sights (Shared/Weapons/Zoom)
}

local ARCHETYPES: { [string]: boolean } = {
	Shooter = true,
	Roller = true,
	Charger = true,
	Blaster = true,
	Dualies = true,
	Slosher = true,
	Splatling = true,
}

local weapons: { [string]: WeaponDefinition } = (WeaponConfig :: any).Weapons

local WeaponData = {}

WeaponData.Framework = WeaponConfig.Framework

function WeaponData.IsWeapon(value: any): boolean
	return type(value) == "string" and weapons[value] ~= nil
end

function WeaponData.Get(weaponId: any): WeaponDefinition?
	if type(weaponId) ~= "string" then
		return nil
	end
	return weapons[weaponId]
end

function WeaponData.Require(weaponId: WeaponId): WeaponDefinition
	local definition = WeaponData.Get(weaponId)
	if definition == nil then
		error(string.format("WeaponData.Require: unknown weapon id %s", tostring(weaponId)), 2)
	end
	return definition
end

function WeaponData.GetIds(): { WeaponId }
	local ids: { WeaponId } = {}
	for id in weapons do
		table.insert(ids, id)
	end
	table.sort(ids)
	return ids
end

function WeaponData.IsArchetype(value: any): boolean
	return type(value) == "string" and ARCHETYPES[value] == true
end

local function positive(problems: { string }, label: string, value: any)
	if type(value) ~= "number" or value ~= value or value <= 0 then
		table.insert(problems, string.format("%s must be a number > 0 (got %s)", label, tostring(value)))
	end
end

local function nonNegative(problems: { string }, label: string, value: any)
	if type(value) ~= "number" or value ~= value or value < 0 then
		table.insert(problems, string.format("%s must be a number >= 0 (got %s)", label, tostring(value)))
	end
end

-- Shape checks for one entry (config specs and Chat 12's new entries).
function WeaponData.Validate(definition: any): { string }
	local problems: { string } = {}
	if type(definition) ~= "table" then
		return { "definition must be a table" }
	end
	if type(definition.Id) ~= "string" or definition.Id == "" then
		table.insert(problems, "Id must be a non-empty string")
	end
	if type(definition.DisplayName) ~= "string" or definition.DisplayName == "" then
		table.insert(problems, "DisplayName must be a non-empty string")
	end
	if not WeaponData.IsArchetype(definition.Archetype) then
		table.insert(problems, string.format("Archetype %s is not a Types/Combat.ArchetypeId", tostring(definition.Archetype)))
	end
	if type(definition.Reticle) ~= "string" then
		table.insert(problems, "Reticle must be a string")
	end
	if type(definition.SpecialId) ~= "string" then
		table.insert(problems, "SpecialId must be a string")
	end
	positive(problems, "SpecialPoints", definition.SpecialPoints)
	positive(problems, "Range", definition.Range)
	positive(problems, "FireInterval", definition.FireInterval)
	positive(problems, "Damage", definition.Damage)
	positive(problems, "InkCost", definition.InkCost)
	positive(problems, "MoveSpeedFiring", definition.MoveSpeedFiring)
	nonNegative(problems, "Recoil", definition.Recoil)
	local projectile = definition.Projectile
	if projectile ~= nil then
		positive(problems, "Projectile.Speed", projectile.Speed)
		positive(problems, "Projectile.StraightTime", projectile.StraightTime)
		nonNegative(problems, "Projectile.Gravity", projectile.Gravity)
		nonNegative(problems, "Projectile.Drag", projectile.Drag)
		positive(problems, "Projectile.Lifetime", projectile.Lifetime)
		nonNegative(problems, "Projectile.Radius", projectile.Radius)
		if type(projectile.BallisticSolve) ~= "boolean" then
			table.insert(problems, "Projectile.BallisticSolve must be a boolean")
		end
	end
	local spread = definition.Spread
	if spread ~= nil then
		nonNegative(problems, "Spread.Ground", spread.Ground)
		nonNegative(problems, "Spread.Air", spread.Air)
		positive(problems, "Spread.FirstShotScale", spread.FirstShotScale)
		nonNegative(problems, "Spread.BloomPerShot", spread.BloomPerShot)
		positive(problems, "Spread.BloomRecoveryTime", spread.BloomRecoveryTime)
	end
	local paint = definition.Paint
	if paint ~= nil then
		positive(problems, "Paint.ImpactRadius", paint.ImpactRadius)
		positive(problems, "Paint.ImpactJitterMin", paint.ImpactJitterMin)
		positive(problems, "Paint.ImpactJitterMax", paint.ImpactJitterMax)
		nonNegative(problems, "Paint.ImpactStretch", paint.ImpactStretch)
		positive(problems, "Paint.TrailRadius", paint.TrailRadius)
		positive(problems, "Paint.TrailJitterMin", paint.TrailJitterMin)
		positive(problems, "Paint.TrailJitterMax", paint.TrailJitterMax)
		positive(problems, "Paint.TrailEvery", paint.TrailEvery)
		nonNegative(problems, "Paint.TrailFirst", paint.TrailFirst)
		if type(paint.ImpactJitterMin) == "number" and type(paint.ImpactJitterMax) == "number" and paint.ImpactJitterMin > paint.ImpactJitterMax then
			table.insert(problems, "Paint.ImpactJitterMin must be <= ImpactJitterMax")
		end
	end
	local burst = definition.Burst
	if burst ~= nil then
		if type(burst.Shots) ~= "number" or burst.Shots < 2 or burst.Shots % 1 ~= 0 then
			table.insert(problems, string.format("Burst.Shots must be a whole number >= 2 (got %s)", tostring(burst.Shots)))
		end
		positive(problems, "Burst.ShotInterval", burst.ShotInterval)
		if type(burst.ShotInterval) == "number" and type(definition.FireInterval) == "number" and burst.ShotInterval > definition.FireInterval then
			table.insert(problems, "Burst.ShotInterval must be <= FireInterval")
		end
	end
	local pellets = definition.Pellets
	if pellets ~= nil then
		if type(pellets.Count) ~= "number" or pellets.Count < 1 or pellets.Count % 1 ~= 0 then
			table.insert(problems, string.format("Pellets.Count must be a whole number >= 1 (got %s)", tostring(pellets.Count)))
		end
		nonNegative(problems, "Pellets.Cone", pellets.Cone)
		if pellets.VerticalScale ~= nil then
			positive(problems, "Pellets.VerticalScale", pellets.VerticalScale)
		end
	end
	if definition.SemiAuto ~= nil and type(definition.SemiAuto) ~= "boolean" then
		table.insert(problems, "SemiAuto must be a boolean")
	end
	if definition.SemiAuto == true and definition.Burst ~= nil then
		table.insert(problems, "SemiAuto and Burst cannot be combined")
	end
	if definition.Sound ~= nil and type(definition.Sound) ~= "string" then
		table.insert(problems, "Sound must be a string")
	end
	-- Wave H (Chat 32)
	local slot = definition.Slot
	if slot ~= nil and slot ~= "Primary" and slot ~= "Secondary" and slot ~= "Utility" then
		table.insert(problems, string.format("Slot must be Primary, Secondary or Utility (got %s)", tostring(slot)))
	end
	if definition.Retired ~= nil and type(definition.Retired) ~= "boolean" then
		table.insert(problems, "Retired must be a boolean")
	end
	local magazine = definition.Magazine
	if magazine ~= nil then
		if type(magazine) ~= "table" then
			table.insert(problems, "Magazine must be a table")
		else
			if type(magazine.Size) ~= "number" or magazine.Size < 1 or magazine.Size % 1 ~= 0 then
				table.insert(problems, string.format("Magazine.Size must be a whole number >= 1 (got %s)", tostring(magazine.Size)))
			end
			positive(problems, "Magazine.ReloadTime", magazine.ReloadTime)
			positive(problems, "Magazine.InkPerRound", magazine.InkPerRound)
		end
	end
	local zones = definition.Zones
	if zones ~= nil then
		if type(zones) ~= "table" then
			table.insert(problems, "Zones must be a table")
		else
			for zone, value in zones do
				if zone ~= "Head" and zone ~= "Body" and zone ~= "Limb" then
					table.insert(problems, string.format("Zones.%s is not a hit zone", tostring(zone)))
				end
				positive(problems, "Zones." .. tostring(zone), value)
			end
		end
	end
	local falloff = definition.Falloff
	if falloff ~= nil then
		if type(falloff) ~= "table" then
			table.insert(problems, "Falloff must be a table")
		else
			nonNegative(problems, "Falloff.Start", falloff.Start)
			positive(problems, "Falloff.End", falloff.End)
			nonNegative(problems, "Falloff.MinScale", falloff.MinScale)
			if type(falloff.Start) == "number" and type(falloff.End) == "number" and falloff.End <= falloff.Start then
				table.insert(problems, "Falloff.End must be > Falloff.Start")
			end
			if type(falloff.MinScale) == "number" and falloff.MinScale > 1 then
				table.insert(problems, "Falloff.MinScale must be <= 1")
			end
		end
	end
	-- Zoom (2026-10-07)
	local zoom = definition.Zoom
	if zoom ~= nil then
		if type(zoom) ~= "table" then
			table.insert(problems, "Zoom must be a table")
		else
			if type(zoom.FovKick) ~= "number" or zoom.FovKick ~= zoom.FovKick or zoom.FovKick > 0 then
				table.insert(problems, string.format("Zoom.FovKick must be a number <= 0 (got %s)", tostring(zoom.FovKick)))
			end
			if type(zoom.Boom) ~= "number" or zoom.Boom ~= zoom.Boom or zoom.Boom > 0 then
				table.insert(problems, string.format("Zoom.Boom must be a number <= 0 (got %s)", tostring(zoom.Boom)))
			end
			positive(problems, "Zoom.SpreadScale", zoom.SpreadScale)
			if type(zoom.SpreadScale) == "number" and zoom.SpreadScale > 1 then
				table.insert(problems, "Zoom.SpreadScale must be <= 1 (zooming never widens the spread)")
			end
			if zoom.PelletScale ~= nil then
				positive(problems, "Zoom.PelletScale", zoom.PelletScale)
				if type(zoom.PelletScale) == "number" and zoom.PelletScale > 1 then
					table.insert(problems, "Zoom.PelletScale must be <= 1")
				end
			end
			nonNegative(problems, "Zoom.InTime", zoom.InTime)
			positive(problems, "Zoom.MoveSpeed", zoom.MoveSpeed)
		end
	end
	return problems
end

-- Wave H (Chat 32): the weapon's slot ("Primary" when the entry names none).
function WeaponData.SlotOf(definition: WeaponDefinition): SlotName
	return definition.Slot or "Primary"
end

return table.freeze(WeaponData)
