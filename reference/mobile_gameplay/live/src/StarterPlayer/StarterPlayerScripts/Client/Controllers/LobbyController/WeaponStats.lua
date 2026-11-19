--!strict
--[[
	WeaponStats — the weapon card's numbers (WeaponShopScreen Stat1-6 and the Spread Per Shot chart) from
	the gameplay configs, pure. Reads WeaponConfig.Weapons (and SubWeaponConfig.Subs for the grenade) as
	they are, so Chat 32's wave H numbers (Magazine = { Size, ReloadTime, InkPerRound }, the hit zone
	multipliers Framework.HitZones.Multipliers / a weapon's Zones) show up as soon as the configs carry them:
	  Damage Per Second  damage per round x rounds per second (x pellets)
	  Damage             per round ("18 x8" for pellets; the full charge for chargers; the direct hit)
	  Head Damage        HeadDamage, else Damage x the weapon's Zones.Head or the head multiplier (WAVE_H §4.4
	                     starting point 1.75) in whole HP like HitZones.Apply (34 x 1.75 = 59.5 -> 60);
	                     rockets (Blaster) ignore hit zones: the direct hit
	  Fire Rate (RPS)    rounds per second (bursts: rounds over the burst cycle; chargers: full charges)
	  Ammo               "magazine | reserve" (reserve = rounds a full ink tank reloads) or "N / tank"
	  Fire Mode          Auto / Semi / Burst / Pump / Charge / Single / Throw
]]

local WeaponStats = {}

export type Row = { Label: string, Value: string }

export type Configs = {
	Weapons: { [string]: any }?,
	Subs: { [string]: any }?,
	HeadMultiplier: number?, -- default 1.75
	MaxInk: number?, -- the ink tank (default 100)
}

WeaponStats.Labels = table.freeze({
	"Damage Per Second",
	"Damage",
	"Head Damage",
	"Fire Rate (RPS)",
	"Ammo",
	"Fire Mode",
})
WeaponStats.ChartShots = 10
WeaponStats.ChartMax = 8 -- degrees: a full chart bar
WeaponStats.DefaultHeadMultiplier = 1.75
local NONE = "—"

local function num(value: any): number?
	return if type(value) == "number" and value == value and math.abs(value) ~= math.huge then value else nil
end

-- "8.3", "10", "0.7"
function WeaponStats.formatNumber(value: number): string
	if math.abs(value - math.round(value)) < 0.05 then
		return tostring(math.round(value))
	end
	return string.format("%.1f", value)
end

function WeaponStats.definition(itemId: string, configs: Configs): (any?, boolean)
	local weapons = configs.Weapons
	local weapon = if weapons ~= nil then weapons[itemId] else nil
	if type(weapon) == "table" then
		return weapon, false
	end
	local subs = configs.Subs
	local sub = if subs ~= nil then subs[itemId] else nil
	if type(sub) == "table" then
		return sub, true
	end
	return nil, false
end

-- Rounds per second at the fastest legal cadence (nil for throwables).
function WeaponStats.fireRate(definition: any): number?
	local interval = num(definition.FireInterval)
	if interval == nil or interval <= 0 then
		return nil
	end
	local burst = definition.Burst
	if type(burst) == "table" then
		local shots = num(burst.Shots) or 1
		local spacing = num(burst.ShotInterval) or 0
		return shots / ((shots - 1) * spacing + interval)
	end
	local charger = definition.Charger
	if definition.Archetype == "Charger" and type(charger) == "table" then
		return 1 / ((num(charger.ChargeTime) or 0) + interval)
	end
	return 1 / interval
end

function WeaponStats.pellets(definition: any): number
	local pellets = definition.Pellets
	return if type(pellets) == "table" then math.max(1, num(pellets.Count) or 1) else 1
end

function WeaponStats.fireMode(definition: any, isSub: boolean): string
	if isSub then
		return "Throw"
	elseif definition.SemiAuto == true then
		return "Semi"
	elseif type(definition.Burst) == "table" then
		return "Burst"
	elseif type(definition.Pellets) == "table" then
		return "Pump"
	elseif definition.Archetype == "Charger" then
		return "Charge"
	elseif definition.Archetype == "Blaster" then
		return "Single"
	end
	return "Auto"
end

local function subDamage(definition: any): number?
	local blast = definition.Blast
	if type(blast) == "table" then
		return num(blast.DamageMax)
	end
	return num(definition.Damage)
end

function WeaponStats.rows(itemId: string, configs: Configs): { Row }
	local labels = WeaponStats.Labels
	local definition, isSub = WeaponStats.definition(itemId, configs)
	if definition == nil then
		local rows: { Row } = {}
		for _, label in labels do
			table.insert(rows, { Label = label, Value = NONE })
		end
		return rows
	end
	local maxInk = configs.MaxInk or 100
	local headMultiplier = configs.HeadMultiplier or WeaponStats.DefaultHeadMultiplier
	local damage = if isSub then subDamage(definition) else num(definition.Damage)
	local pellets = if isSub then 1 else WeaponStats.pellets(definition)
	local rate = if isSub then nil else WeaponStats.fireRate(definition)
	local dps = if damage ~= nil and rate ~= nil then damage * pellets * rate else nil
	local head = num(definition.HeadDamage)
	if head == nil and damage ~= nil and not isSub then
		local zones = definition.Zones
		local own = if type(zones) == "table" then num(zones.Head) else nil
		if definition.Archetype == "Blaster" then
			head = damage
		else
			-- whole HP, rounded like Shared/Weapons/HitZones.Apply
			head = math.max(1, math.floor(damage * (own or headMultiplier) + 0.5))
		end
	end
	local damageText = NONE
	if damage ~= nil then
		damageText = WeaponStats.formatNumber(damage) .. (if pellets > 1 then " x" .. pellets else "")
	end
	local headText = NONE
	if head ~= nil then
		headText = WeaponStats.formatNumber(head) .. (if pellets > 1 then " x" .. pellets else "")
	elseif isSub and damage ~= nil then
		headText = WeaponStats.formatNumber(damage)
	end
	local ammo = NONE
	local magazine = if type(definition.Magazine) == "table" then definition.Magazine else nil
	local magSize = if magazine ~= nil then num(magazine.Size) else num(definition.MagSize)
	local perRound = (if magazine ~= nil then num(magazine.InkPerRound) else nil)
		or num(definition.InkPerRound)
		or num(definition.InkCost)
	local reserve = if perRound ~= nil and perRound > 0 then math.floor(maxInk / perRound + 1e-6) else nil
	if magSize ~= nil then
		ammo = tostring(math.floor(magSize)) .. (if reserve ~= nil then " | " .. tostring(reserve) else "")
	elseif reserve ~= nil then
		ammo = tostring(reserve) .. " / tank"
	end
	return {
		{ Label = labels[1], Value = if dps ~= nil then WeaponStats.formatNumber(dps) else NONE },
		{ Label = labels[2], Value = damageText },
		{ Label = labels[3], Value = headText },
		{ Label = labels[4], Value = if rate ~= nil then WeaponStats.formatNumber(rate) else NONE },
		{ Label = labels[5], Value = ammo },
		{ Label = labels[6], Value = WeaponStats.fireMode(definition, isSub) },
	}
end

-- The aim cone (degrees) of each of the first ChartShots rounds of continuous fire on the ground:
-- Ground x lerp(FirstShotScale, 1, bloom), bloom growing BloomPerShot per round (pellets: their cone).
function WeaponStats.spread(itemId: string, configs: Configs): { number }
	local values: { number } = {}
	local definition, isSub = WeaponStats.definition(itemId, configs)
	local spread = if definition ~= nil and not isSub then definition.Spread else nil
	local pellets = if definition ~= nil and not isSub then definition.Pellets else nil
	for shot = 1, WeaponStats.ChartShots do
		local value = 0
		if type(pellets) == "table" then
			value = num(pellets.Cone) or 0
		elseif type(spread) == "table" then
			local ground = num(spread.Ground) or 0
			local first = num(spread.FirstShotScale) or 1
			local bloom = math.clamp((shot - 1) * (num(spread.BloomPerShot) or 0), 0, 1)
			value = ground * (first + (1 - first) * bloom)
		end
		table.insert(values, value)
	end
	return values
end

-- 0..1 bar height of a spread value.
function WeaponStats.barHeight(value: number): number
	return math.clamp(value / WeaponStats.ChartMax, 0, 1)
end

return WeaponStats
