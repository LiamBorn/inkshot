--!strict
--[[
	WeaponTuning — the passive abilities' gameplay effects (2026-10-13, Weapons screen; reference/weapons_redesign/PLAN.md
	§5.4). A combatant's gun with equipped passives plays from a DERIVED definition: the WeaponConfig / SubWeaponConfig
	entry with each passive's Mods applied (PassiveConfig: { Path, Op = "*" | "+", Value }). Server (WeaponService,
	Arsenal, BombService) and the owning client (WeaponController, ArsenalPredictor, SubSpecialController) resolve the
	same ids to the same numbers, so validation and prediction agree.

		WeaponTuning.Enabled(): boolean               PassiveConfig.EffectsEnabled, unless this module's "Enabled"
		                                              attribute is set (a live switch: false = plain numbers everywhere)
		WeaponTuning.base(itemId): definition?        WeaponConfig.Weapons[id] or SubWeaponConfig.Subs[id]
		WeaponTuning.effective(itemId, ids?): { string }   known ids of that item, no duplicates, at most Slots
		WeaponTuning.resolve(itemId, ids?): definition?    the derived definition (memoised, frozen); the base
		                                              table itself when nothing applies (no ids, off, unknown ids)
		WeaponTuning.Attribute(slotName): string      the combatant record attribute ("Passives_Primary")
		WeaponTuning.encode(ids): string              "QuickMag,DeepMag" ("" for none)
		WeaponTuning.decode(value): { string }        any attribute value -> ids (unknown shapes -> {})
		WeaponTuning.unlocked(passives, kills, itemId): { string }   a profile's equipped ids for that item that its
		                                              kills (WeaponKills[itemId]) still unlock, in tier order

	`SwitchTime` (Quick Draw) is a per-weapon field: a weapon without one switches in Framework.Slots.SwitchTime, and
	the derived definition always carries it once a passive changes it (Arsenal reads `SwitchTime` per slot).
	Bots never get passives. Only PassiveConfig paths are applied; a path missing in the definition is skipped.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage.Shared.Config
local PassiveConfig = require(Config.PassiveConfig) :: any
local SubWeaponConfig = require(Config.SubWeaponConfig) :: any
local WeaponConfig = require(Config.WeaponConfig) :: any

local WEAPONS: { [string]: any } = WeaponConfig.Weapons
local SUBS: { [string]: any } = SubWeaponConfig.Subs
local SWITCH_TIME: number = WeaponConfig.Framework.Slots.SwitchTime

local WeaponTuning = {}

WeaponTuning.AttributePrefix = "Passives_"

local cache: { [string]: any } = {}

function WeaponTuning.Enabled(): boolean
	local override = script:GetAttribute("Enabled")
	if type(override) == "boolean" then
		return override
	end
	return PassiveConfig.EffectsEnabled == true
end

function WeaponTuning.base(itemId: any): any
	if type(itemId) ~= "string" then
		return nil
	end
	return WEAPONS[itemId] or SUBS[itemId]
end

function WeaponTuning.effective(itemId: any, ids: { any }?): { string }
	local result: { string } = {}
	if type(itemId) ~= "string" or type(ids) ~= "table" then
		return result
	end
	for _, id in ids :: { any } do
		if type(id) == "string" and PassiveConfig.find(itemId, id) ~= nil and table.find(result, id) == nil then
			table.insert(result, id)
			if #result >= PassiveConfig.Slots then
				break
			end
		end
	end
	return result
end

local function deepCopy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, child in value do
		copy[key] = deepCopy(child)
	end
	return copy
end

local function deepFreeze(value: any): any
	if type(value) == "table" and not table.isfrozen(value) then
		for _, child in value do
			deepFreeze(child)
		end
		table.freeze(value)
	end
	return value
end

-- Applies one mod to a copied definition; false when its path doesn't lead to a number.
local function apply(definition: any, mod: any): boolean
	local parts = string.split(mod.Path, ".")
	local node = definition
	for index = 1, #parts - 1 do
		node = node[parts[index]]
		if type(node) ~= "table" then
			return false
		end
	end
	local key = parts[#parts]
	local current = node[key]
	if current == nil and mod.Path == "SwitchTime" then
		current = SWITCH_TIME
	end
	if type(current) ~= "number" then
		return false
	end
	node[key] = if mod.Op == "+" then current + mod.Value else current * mod.Value
	return true
end

function WeaponTuning.resolve(itemId: any, ids: { any }?): any
	local base = WeaponTuning.base(itemId)
	if base == nil or not WeaponTuning.Enabled() then
		return base
	end
	local list = WeaponTuning.effective(itemId, ids)
	if #list == 0 then
		return base
	end
	-- tier order, so {A, B} and {B, A} share one derived definition
	table.sort(list, function(a: string, b: string): boolean
		local _, ta = PassiveConfig.find(itemId, a)
		local _, tb = PassiveConfig.find(itemId, b)
		return (ta or 0) < (tb or 0)
	end)
	local key = itemId .. "|" .. table.concat(list, ",")
	local cached = cache[key]
	if cached ~= nil then
		return cached
	end
	local derived = deepCopy(base)
	local changed = false
	for _, id in list do
		local passive = PassiveConfig.find(itemId, id)
		for _, mod in passive.Mods do
			changed = apply(derived, mod) or changed
		end
	end
	local result = if changed then deepFreeze(derived) else base
	cache[key] = result
	return result
end

function WeaponTuning.Attribute(slotName: string): string
	return WeaponTuning.AttributePrefix .. slotName
end

function WeaponTuning.encode(ids: { string }?): string
	return if type(ids) == "table" then table.concat(ids, ",") else ""
end

function WeaponTuning.decode(value: any): { string }
	local result: { string } = {}
	if type(value) ~= "string" or value == "" then
		return result
	end
	for _, id in string.split(value, ",") do
		if id ~= "" then
			table.insert(result, id)
		end
	end
	return result
end

function WeaponTuning.unlocked(passives: any, kills: any, itemId: any): { string }
	local result: { string } = {}
	if type(passives) ~= "table" or type(itemId) ~= "string" then
		return result
	end
	local count = if type(kills) == "table" and type(kills[itemId]) == "number" then kills[itemId] else 0
	for _, id in WeaponTuning.effective(itemId, passives[itemId]) do
		if PassiveConfig.isUnlocked(itemId, id, count) then
			table.insert(result, id)
		end
	end
	table.sort(result, function(a: string, b: string): boolean
		local _, ta = PassiveConfig.find(itemId, a)
		local _, tb = PassiveConfig.find(itemId, b)
		return (ta or 0) < (tb or 0)
	end)
	return result
end

return table.freeze(WeaponTuning)
