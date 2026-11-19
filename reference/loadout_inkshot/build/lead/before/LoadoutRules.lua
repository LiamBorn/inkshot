--!strict
--[[
	LoadoutRules — the wave H loadout (Documentation/WAVE_H.md §1, §4.2, §4.5), pure: which item goes in
	which slot (Primary / Secondary / Utility, plus the Special shown as "Abilities"), the owned candidates
	of a slot (the picker), slot / skin / special edits and the RequestSaveLoadout payload.

	Slots come from WeaponConfig.Weapons[id].Slot when the arsenal config carries it (Chat 32: "Primary" /
	"Secondary" / "Utility" or 1-3), else the wave H table below (Primary: Ink AK, Ink Burst Rifle, Ink
	Shotgun, Ink Sniper; Secondary: Ink Pistol; Utility: Ink Grenade, Ink RPG). Items without a slot (the
	old INKWAVE weapons) never appear in a loadout. The server (InventoryService) stays the authority.
]]

local LoadoutRules = {}

export type SlotName = string -- "Primary" | "Secondary" | "Utility"

export type Loadout = {
	Primary: string,
	Secondary: string,
	Utility: string,
	Special: string,
	Skins: { [string]: string }, -- slot name -> skin id (missing = DefaultSkin)
}

export type SavePayload = {
	Index: number,
	Primary: string,
	Secondary: string,
	Utility: string,
	Special: string,
	Skins: { [string]: string }?,
}

-- owns(itemId, skinId?) -> the profile owns that item (and skin, when given)
export type Owns = (itemId: string, skinId: string?) -> boolean

LoadoutRules.Slots = table.freeze({ "Primary", "Secondary", "Utility" } :: { SlotName })
LoadoutRules.LoadoutCount = 4
-- Skins: only the default one exists today (2026-10-04: a model's "Ivory" and "Dark" MeshParts are the two
-- halves of ONE gun, not skins). Future skins are plain ids next to it; "Ivory" / "Dark" in stored data
-- mean the default (ProfileAdapter normalises them).
LoadoutRules.DefaultSkin = "Default"
LoadoutRules.Skins = table.freeze({ "Default" })
LoadoutRules.LegacySkins = table.freeze({ Ivory = true, Dark = true } :: { [string]: boolean })

-- The skin id as the lobby uses it: nil / "" / "Ivory" / "Dark" -> the default skin.
function LoadoutRules.normalSkin(skinId: string?): string
	if skinId == nil or skinId == "" or LoadoutRules.LegacySkins[skinId] then
		return LoadoutRules.DefaultSkin
	end
	return skinId
end

-- stylua: ignore
local FALLBACK_SLOTS: { [string]: SlotName } = {
	InkAK = "Primary", InkBurstRifle = "Primary", InkShotgun = "Primary", InkSniper = "Primary",
	InkPistol = "Secondary",
	InkGrenade = "Utility", InkRPG = "Utility",
}

-- stylua: ignore
local FALLBACK_ORDER: { [string]: number } = {
	InkAK = 1, InkBurstRifle = 2, InkShotgun = 3, InkSniper = 4, InkPistol = 5, InkGrenade = 6, InkRPG = 7,
}

LoadoutRules.Default = table.freeze({
	Primary = "InkAK",
	Secondary = "InkPistol",
	Utility = "InkGrenade",
	Special = "TidalSlam",
	Skins = table.freeze({}),
} :: Loadout)

local SLOT_BY_NUMBER: { SlotName } = { "Primary", "Secondary", "Utility" }

local function isSlotName(value: any): boolean
	return value == "Primary" or value == "Secondary" or value == "Utility"
end

-- The slot of an item: `weapons` is WeaponConfig.Weapons (or nil). nil = not a wave H loadout item
-- (Retired weapons — Roller, Slosher, Splatling — are not offered in loadouts, WeaponSlots.IsRetired).
function LoadoutRules.slotOf(itemId: string, weapons: { [string]: any }?): SlotName?
	local definition = if weapons ~= nil then weapons[itemId] else nil
	if type(definition) == "table" and definition.Retired == true then
		return nil
	end
	local slot = if type(definition) == "table" then definition.Slot else nil
	if isSlotName(slot) then
		return slot :: SlotName
	elseif type(slot) == "number" and SLOT_BY_NUMBER[slot] ~= nil then
		return SLOT_BY_NUMBER[slot]
	end
	return FALLBACK_SLOTS[itemId]
end

-- Every loadout item (all slots), in display order. `sortOrder(id)` (ItemCatalog SortOrder) is optional.
function LoadoutRules.items(weapons: { [string]: any }?, sortOrder: ((string) -> number?)?): { string }
	local seen: { [string]: boolean } = {}
	local list: { string } = {}
	local function add(id: string)
		if not seen[id] and LoadoutRules.slotOf(id, weapons) ~= nil then
			seen[id] = true
			table.insert(list, id)
		end
	end
	for id in FALLBACK_SLOTS do
		add(id)
	end
	if weapons ~= nil then
		for id in weapons do
			if type(id) == "string" then
				add(id)
			end
		end
	end
	local function order(id: string): number
		local custom = if sortOrder ~= nil then sortOrder(id) else nil
		return custom or FALLBACK_ORDER[id] or 100
	end
	table.sort(list, function(a: string, b: string): boolean
		local oa, ob = order(a), order(b)
		if oa ~= ob then
			return oa < ob
		end
		return a < b
	end)
	return list
end

-- The owned items that fit `slot` (the picker list), in display order.
function LoadoutRules.candidates(
	slot: SlotName,
	owns: Owns,
	weapons: { [string]: any }?,
	sortOrder: ((string) -> number?)?
): { string }
	local list: { string } = {}
	for _, id in LoadoutRules.items(weapons, sortOrder) do
		if LoadoutRules.slotOf(id, weapons) == slot and owns(id, nil) then
			table.insert(list, id)
		end
	end
	return list
end

function LoadoutRules.copy(loadout: Loadout): Loadout
	return {
		Primary = loadout.Primary,
		Secondary = loadout.Secondary,
		Utility = loadout.Utility,
		Special = loadout.Special,
		Skins = table.clone(loadout.Skins),
	}
end

function LoadoutRules.itemIn(loadout: Loadout, slot: SlotName): string
	return (loadout :: any)[slot]
end

function LoadoutRules.skinIn(loadout: Loadout, slot: SlotName): string
	return loadout.Skins[slot] or LoadoutRules.DefaultSkin
end

-- A copy with `itemId` in `slot` (its skin resets to `skinId` or the default).
function LoadoutRules.withItem(loadout: Loadout, slot: SlotName, itemId: string, skinId: string?): Loadout
	local result = LoadoutRules.copy(loadout);
	(result :: any)[slot] = itemId
	if skinId ~= nil and skinId ~= LoadoutRules.DefaultSkin then
		result.Skins[slot] = skinId
	else
		result.Skins[slot] = nil
	end
	return result
end

function LoadoutRules.withSkin(loadout: Loadout, slot: SlotName, skinId: string): Loadout
	local result = LoadoutRules.copy(loadout)
	if skinId ~= LoadoutRules.DefaultSkin then
		result.Skins[slot] = skinId
	else
		result.Skins[slot] = nil
	end
	return result
end

function LoadoutRules.withSpecial(loadout: Loadout, specialId: string): Loadout
	local result = LoadoutRules.copy(loadout)
	result.Special = specialId
	return result
end

-- The next value of `list` after `current` (wraps; the first one when `current` is not in it).
function LoadoutRules.cycle(list: { string }, current: string?, direction: number?): string?
	local count = #list
	if count == 0 then
		return nil
	end
	local index = table.find(list, current :: any)
	if index == nil then
		return list[1]
	end
	local step = if (direction or 1) < 0 then -1 else 1
	return list[((index - 1 + step) % count) + 1]
end

function LoadoutRules.equal(a: Loadout, b: Loadout): boolean
	if a.Primary ~= b.Primary or a.Secondary ~= b.Secondary or a.Utility ~= b.Utility or a.Special ~= b.Special then
		return false
	end
	for _, slot in LoadoutRules.Slots do
		if LoadoutRules.skinIn(a, slot) ~= LoadoutRules.skinIn(b, slot) then
			return false
		end
	end
	return true
end

-- The RequestSaveLoadout payload (Types/Net SaveLoadoutRequest); default skins are left out.
function LoadoutRules.payload(index: number, loadout: Loadout): SavePayload
	local skins: { [string]: string } = {}
	local any = false
	for _, slot in LoadoutRules.Slots do
		local skin = loadout.Skins[slot]
		if skin ~= nil and skin ~= LoadoutRules.DefaultSkin then
			skins[slot] = skin
			any = true
		end
	end
	return {
		Index = index,
		Primary = loadout.Primary,
		Secondary = loadout.Secondary,
		Utility = loadout.Utility,
		Special = loadout.Special,
		Skins = if any then skins else nil,
	}
end

--[[
	Whether the server would accept the loadout: every slot holds an owned item that fits it (with an
	owned skin), and the special is in `specials`. Returns (ok, reason?) with reason "WrongSlot",
	"NotOwned", "SkinNotOwned" or "UnknownSpecial".
]]
function LoadoutRules.check(
	loadout: Loadout,
	owns: Owns,
	weapons: { [string]: any }?,
	specials: { string }
): (boolean, string?)
	for _, slot in LoadoutRules.Slots do
		local id = LoadoutRules.itemIn(loadout, slot)
		if type(id) ~= "string" or LoadoutRules.slotOf(id, weapons) ~= slot then
			return false, "WrongSlot"
		end
		if not owns(id, nil) then
			return false, "NotOwned"
		end
		local skin = LoadoutRules.skinIn(loadout, slot)
		if skin ~= LoadoutRules.DefaultSkin and not owns(id, skin) then
			return false, "SkinNotOwned"
		end
	end
	if table.find(specials, loadout.Special) == nil then
		return false, "UnknownSpecial"
	end
	return true, nil
end

-- A loadout repaired against what the profile owns (each bad slot falls back to its first candidate).
function LoadoutRules.repair(
	loadout: Loadout,
	owns: Owns,
	weapons: { [string]: any }?,
	specials: { string }
): Loadout
	local result = LoadoutRules.copy(loadout)
	for _, slot in LoadoutRules.Slots do
		local id = LoadoutRules.itemIn(result, slot)
		if type(id) ~= "string" or LoadoutRules.slotOf(id, weapons) ~= slot or not owns(id, nil) then
			local fallback = (LoadoutRules.Default :: any)[slot]
			if not owns(fallback, nil) then
				fallback = LoadoutRules.candidates(slot, owns, weapons, nil)[1] or fallback
			end;
			(result :: any)[slot] = fallback
			result.Skins[slot] = nil
		else
			local skin = LoadoutRules.skinIn(result, slot)
			if skin ~= LoadoutRules.DefaultSkin and not owns(id, skin) then
				result.Skins[slot] = nil
			end
		end
	end
	if table.find(specials, result.Special) == nil then
		result.Special = specials[1] or LoadoutRules.Default.Special
	end
	return result
end

return LoadoutRules
