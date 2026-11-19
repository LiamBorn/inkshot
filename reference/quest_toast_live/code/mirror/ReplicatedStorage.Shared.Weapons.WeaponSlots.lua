--!strict
--[[
	WeaponSlots — wave H weapon slots (Documentation/WAVE_H.md §4.3 / §4.4), pure: slot names and indices,
	what an item id is (a WeaponConfig weapon or a SubWeaponConfig throwable), the default slots, and the
	mapping between the legacy one-weapon `Combat.Loadout` and the three slots.

	Slots: 1 Primary, 2 Secondary, 3 Utility (Shared/Networking/RequestSchemas.SlotNames). A slot holds an
	item id: a WeaponConfig weapon (fired through WeaponService), or a SubWeaponConfig throwable (the Ink
	Grenade, thrown from the ink tank through BombService). Skins are ids kept per slot for future
	variants (Framework.Slots.DefaultSkin "Default" when none is set); every skin renders the
	WeaponModels model as authored (its Ivory and Dark MeshParts are the two halves of one gun).

		WeaponSlots.Names, .Count, .IndexOf(name), .NameOf(index)
		WeaponSlots.KindOf(itemId): ("Weapon" | "Throwable")?
		WeaponSlots.SlotOf(itemId): SlotName?            -- the slot an item belongs in (WeaponConfig Slot; subs Utility)
		WeaponSlots.IsRetired(itemId): boolean            -- WeaponConfig Retired (not offered in loadouts)
		WeaponSlots.Defaults(): SlotLoadout
		WeaponSlots.Sanitize(slots): SlotLoadout          -- unknown / empty items -> that slot's default
		WeaponSlots.FromLegacy(loadout, current?): SlotLoadout
			-- WeaponService:Equip(legacy loadout): Primary = its WeaponId (ANY weapon: Gun Game, modes,
			-- bots); Utility = its SubWeaponId when it names a throwable, else the current / default one;
			-- Secondary = the current / default one.
		WeaponSlots.FromSaved(loadout): SlotLoadout
			-- a player's SAVED legacy loadout (InventoryService:GetLoadout, until profile v4): its weapon goes
			-- in its own slot (retired weapons -> the default), the rest are defaults.
		WeaponSlots.ToLegacy(slots): Combat.Loadout       -- WeaponId = Primary, SubWeaponId = a throwable Utility or ""
		WeaponSlots.Cycle(active, delta, occupied?): number
		WeaponSlots.SkinOf(slots, name): string
		WeaponSlots.WeaponAttribute(name), .SkinAttribute(name): string   -- Keys.CombatantAttributes names
	Owner: Chat 32.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Combat = require(ReplicatedStorage.Shared.Types.Combat)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local SubWeaponConfig = require(ReplicatedStorage.Shared.Config.SubWeaponConfig)
local WeaponConfig = require(ReplicatedStorage.Shared.Config.WeaponConfig)

export type SlotName = "Primary" | "Secondary" | "Utility"
export type ItemKind = "Weapon" | "Throwable"

-- What a combatant carries (item ids per slot), its special and its skins per slot name.
export type SlotLoadout = {
	Primary: string,
	Secondary: string,
	Utility: string,
	Special: string?,
	Skins: { [string]: string }?,
}

local SLOTS = WeaponConfig.Framework.Slots
local WEAPONS = (WeaponConfig :: any).Weapons :: { [string]: any }
local SUBS = (SubWeaponConfig :: any).Subs :: { [string]: any }
local ATTR = Keys.CombatantAttributes

local NAMES: { SlotName } = { "Primary", "Secondary", "Utility" }
local INDEX: { [string]: number } = { Primary = 1, Secondary = 2, Utility = 3 }
local WEAPON_ATTRIBUTES: { [string]: string } = { Primary = ATTR.WeaponPrimary, Secondary = ATTR.WeaponSecondary, Utility = ATTR.WeaponUtility }
local SKIN_ATTRIBUTES: { [string]: string } = { Primary = ATTR.SkinPrimary, Secondary = ATTR.SkinSecondary, Utility = ATTR.SkinUtility }

local WeaponSlots = {}

WeaponSlots.Names = table.freeze(table.clone(NAMES))
WeaponSlots.Count = #NAMES
WeaponSlots.DefaultSkin = SLOTS.DefaultSkin
WeaponSlots.SwitchTime = SLOTS.SwitchTime

function WeaponSlots.IndexOf(name: any): number?
	return if type(name) == "string" then INDEX[name] else nil
end

function WeaponSlots.NameOf(index: any): SlotName?
	return if type(index) == "number" then NAMES[index] else nil
end

function WeaponSlots.KindOf(itemId: any): ItemKind?
	if type(itemId) ~= "string" or itemId == "" then
		return nil
	end
	if type(WEAPONS[itemId]) == "table" then
		return "Weapon"
	end
	local sub = SUBS[itemId]
	if type(sub) == "table" and sub.Kind == "Bomb" then
		return "Throwable"
	end
	return nil
end

function WeaponSlots.SlotOf(itemId: any): SlotName?
	local kind = WeaponSlots.KindOf(itemId)
	if kind == "Throwable" then
		return "Utility"
	elseif kind == "Weapon" then
		local slot = WEAPONS[itemId].Slot
		return if slot == "Secondary" or slot == "Utility" then slot else "Primary"
	end
	return nil
end

function WeaponSlots.IsRetired(itemId: any): boolean
	local entry = if type(itemId) == "string" then WEAPONS[itemId] else nil
	return type(entry) == "table" and entry.Retired == true
end

function WeaponSlots.Defaults(): SlotLoadout
	local defaults = SLOTS.Defaults
	return { Primary = defaults.Primary, Secondary = defaults.Secondary, Utility = defaults.Utility }
end

local function copySkins(skins: any): { [string]: string }?
	if type(skins) ~= "table" then
		return nil
	end
	local copy: { [string]: string } = {}
	for _, name in NAMES do
		local skin = skins[name]
		if type(skin) == "string" and skin ~= "" then
			copy[name] = skin
		end
	end
	return copy
end

-- Every slot holds a known item (any weapon, or a throwable in Utility); otherwise that slot's default.
function WeaponSlots.Sanitize(slots: any): SlotLoadout
	local defaults = WeaponSlots.Defaults()
	local source = if type(slots) == "table" then slots else {}
	local result: SlotLoadout = {
		Primary = if WeaponSlots.KindOf(source.Primary) == "Weapon" then source.Primary else defaults.Primary,
		Secondary = if WeaponSlots.KindOf(source.Secondary) == "Weapon" then source.Secondary else defaults.Secondary,
		Utility = if WeaponSlots.KindOf(source.Utility) ~= nil then source.Utility else defaults.Utility,
		Special = if type(source.Special) == "string" and source.Special ~= "" then source.Special else nil,
		Skins = copySkins(source.Skins),
	}
	return result
end

function WeaponSlots.FromLegacy(loadout: Combat.Loadout, current: SlotLoadout?): SlotLoadout
	local base = current or WeaponSlots.Defaults()
	local sub = loadout.SubWeaponId
	return WeaponSlots.Sanitize({
		Primary = loadout.WeaponId,
		Secondary = base.Secondary,
		Utility = if type(sub) == "string" and WeaponSlots.KindOf(sub) == "Throwable" then sub else base.Utility,
		Special = loadout.SpecialId,
		Skins = base.Skins,
	})
end

function WeaponSlots.FromSaved(loadout: Combat.Loadout): SlotLoadout
	local slots = WeaponSlots.Defaults()
	local weaponId = loadout.WeaponId
	local slot = WeaponSlots.SlotOf(weaponId)
	if slot ~= nil and WeaponSlots.KindOf(weaponId) == "Weapon" and not WeaponSlots.IsRetired(weaponId) then
		(slots :: any)[slot] = weaponId
	end
	local sub = loadout.SubWeaponId
	if type(sub) == "string" and WeaponSlots.KindOf(sub) == "Throwable" and slot ~= "Utility" then
		slots.Utility = sub
	end
	slots.Special = if type(loadout.SpecialId) == "string" and loadout.SpecialId ~= "" then loadout.SpecialId else nil
	return slots
end

function WeaponSlots.ToLegacy(slots: SlotLoadout): Combat.Loadout
	return {
		WeaponId = slots.Primary,
		SubWeaponId = if WeaponSlots.KindOf(slots.Utility) == "Throwable" then slots.Utility else "",
		SpecialId = slots.Special or "",
	}
end

function WeaponSlots.Equal(a: SlotLoadout?, b: SlotLoadout?): boolean
	if a == nil or b == nil then
		return a == b
	end
	if a.Primary ~= b.Primary or a.Secondary ~= b.Secondary or a.Utility ~= b.Utility or a.Special ~= b.Special then
		return false
	end
	for _, name in NAMES do
		if WeaponSlots.SkinOf(a, name) ~= WeaponSlots.SkinOf(b, name) then
			return false
		end
	end
	return true
end

-- The next occupied slot `delta` steps from `active` (wrapping); `active` when none is occupied.
function WeaponSlots.Cycle(active: number, delta: number, occupied: ((index: number) -> boolean)?): number
	local count = #NAMES
	local step = if delta < 0 then -1 else 1
	local index = active
	for _ = 1, count do
		index = (index - 1 + step) % count + 1
		if occupied == nil or occupied(index) then
			return index
		end
	end
	return active
end

function WeaponSlots.SkinOf(slots: SlotLoadout?, name: string): string
	local skins = if slots ~= nil then slots.Skins else nil
	local skin = if skins ~= nil then skins[name] else nil
	return if type(skin) == "string" and skin ~= "" then skin else SLOTS.DefaultSkin
end

function WeaponSlots.WeaponAttribute(name: string): string
	return WEAPON_ATTRIBUTES[name]
end

function WeaponSlots.SkinAttribute(name: string): string
	return SKIN_ATTRIBUTES[name]
end

return table.freeze(WeaponSlots)
