--!strict
--[[
	HitZones — wave H hit zones on the logical kid hurtbox (Documentation/WAVE_H.md §4.4), pure and shared
	by ProjectileService (rounds and hitscans), the weapon behaviours, DamageService feedback and specs.

	The zone of a hit is decided by the HEIGHT above the victim's feet where the shot's line passes closest
	to the hurtbox axis (the hit segment extended LineReach studs both ways, so a round that touches the
	hurtbox sphere early on a steep path still counts where it would cross the body, not where it grazed
	the top of the head first): Head from Framework.HitZones.HeadMin (4.6), Limb below LimbMax (2.4), Body
	between. A squid (any hurtbox shorter than the kid, 5.8) is always Body. Only direct hits are zoned
	(rounds, pellets, hitscans); splash, blasts, specials and enemy ink never are.

		HitZones.Classify(height, hurtboxHeight): HitZone
		HitZones.ForSegment(p0, p1, feet, hurtboxHeight): (HitZone, number)   -- zone, height above the feet
		HitZones.ForPoint(point, feet, hurtboxHeight): HitZone
		HitZones.Multiplier(zone, definition?): number      -- the weapon's Zones override, else the framework
		HitZones.Apply(amount, zone, definition?): number   -- amount x multiplier, rounded to whole HP
		HitZones.Falloff(definition?, distance): number     -- 1 .. Falloff.MinScale by flight distance
		HitZones.Tags(base, zone): { string }               -- DamageRequest.Tags with the zone tag appended
		HitZones.FromTags(tags): HitZone?                   -- the zone a DamageRequest carries, if any
	Owner: Chat 32.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Combat = require(ReplicatedStorage.Shared.Types.Combat)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local WeaponConfig = require(ReplicatedStorage.Shared.Config.WeaponConfig)
local Hurtbox = require(script.Parent.Hurtbox)

export type HitZone = Combat.HitZone

local ZONES = WeaponConfig.Framework.HitZones
local KID_HEIGHT = PlayerConfig.Hurtbox.KidHeight
local EPSILON = 1e-3
local STEEP = 0.94 -- |direction.Y| above this (within ~20 degrees of vertical): the line runs along the axis

-- Tag strings carried in DamageRequest.Tags (equal to the zone names).
local ZONE_TAGS: { [string]: HitZone } = { Head = "Head", Body = "Body", Limb = "Limb" }

local HitZones = {}

HitZones.Names = table.freeze({ "Head", "Body", "Limb" })
HitZones.HeadMin = ZONES.HeadMin
HitZones.LimbMax = ZONES.LimbMax

function HitZones.Classify(height: number, hurtboxHeight: number): HitZone
	if hurtboxHeight < KID_HEIGHT - EPSILON or height ~= height then
		return "Body" -- squid form (and nonsense heights)
	end
	if height >= ZONES.HeadMin then
		return "Head"
	elseif height < ZONES.LimbMax then
		return "Limb"
	end
	return "Body"
end

function HitZones.ForPoint(point: Vector3, feet: Vector3, hurtboxHeight: number): HitZone
	return HitZones.Classify(point.Y - feet.Y, hurtboxHeight)
end

--[[
	The zone of a hit whose step segment p0 -> p1 met the hurtbox standing on `feet`: the closest point of
	the extended segment to the capsule axis, its height above the feet (clamped to the hurtbox). A (near)
	vertical shot runs along the axis (no single closest point): it hits where it enters — the head from
	above, the feet from below (or its start height when it starts beside the body).
]]
function HitZones.ForSegment(p0: Vector3, p1: Vector3, feet: Vector3, hurtboxHeight: number): (HitZone, number)
	if hurtboxHeight < KID_HEIGHT - EPSILON then
		return "Body", hurtboxHeight * 0.5
	end
	local delta = p1 - p0
	local length = delta.Magnitude
	local a, b = p0, p1
	if length > 1e-6 then
		if math.abs(delta.Y) / length > STEEP then
			local start = p0.Y - feet.Y
			local height = if start > 0 and start < hurtboxHeight
				then start
				elseif delta.Y < 0 then hurtboxHeight
				else 0
			return HitZones.Classify(height, hurtboxHeight), height
		end
		local reach = delta / length * ZONES.LineReach
		a, b = p0 - reach, p1 + reach
	end
	local bottom, top = Hurtbox.GetAxis(feet, hurtboxHeight)
	local _, s = Hurtbox.SegmentDistance(a, b, bottom, top)
	local closest = a + (b - a) * s
	local height = math.clamp(closest.Y - feet.Y, 0, hurtboxHeight)
	return HitZones.Classify(height, hurtboxHeight), height
end

function HitZones.Multiplier(zone: string?, definition: any?): number
	if zone == nil then
		return 1
	end
	local overrides = if type(definition) == "table" then definition.Zones else nil
	local value = if type(overrides) == "table" then overrides[zone] else nil
	if type(value) == "number" then
		return value
	end
	return (ZONES.Multipliers :: any)[zone] or 1
end

-- `amount` scaled by the zone, rounded to whole HP (34 x 1.75 = 59.5 -> 60); 0 stays 0.
function HitZones.Apply(amount: number, zone: string?, definition: any?): number
	local scaled = amount * HitZones.Multiplier(zone, definition)
	if scaled <= 0 then
		return 0
	end
	return math.max(1, math.floor(scaled + 0.5))
end

-- Damage scale for a round that flew `distance` studs (the weapon's Falloff; 1 without one).
function HitZones.Falloff(definition: any?, distance: number): number
	local falloff = if type(definition) == "table" then definition.Falloff else nil
	if type(falloff) ~= "table" or distance ~= distance or distance <= falloff.Start then
		return 1
	end
	local t = math.clamp((distance - falloff.Start) / (falloff.End - falloff.Start), 0, 1)
	return 1 + (falloff.MinScale - 1) * t
end

-- A new tag list: `base` plus the zone (base is never modified; it may be frozen).
function HitZones.Tags(base: { string }?, zone: string?): { string }
	local tags: { string } = if base ~= nil then table.clone(base) else {}
	if zone ~= nil then
		table.insert(tags, zone)
	end
	return tags
end

function HitZones.FromTags(tags: { string }?): HitZone?
	if type(tags) ~= "table" then
		return nil
	end
	for _, tag in tags do
		local zone: HitZone? = ZONE_TAGS[tag] :: any
		if zone ~= nil then
			return zone
		end
	end
	return nil
end

return table.freeze(HitZones)
