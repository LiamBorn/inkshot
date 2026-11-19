--!strict
--[[
	InventoryService/Arsenal — the pure wave H rules over a stored profile (DataService/ProfileSchema
	v4, or a private copy of one): owned copies, loadout validation and repair, the legacy one-weapon
	mapping, starter grants, purchase plans, numbering and the GetLoadout answer. Never yields and never
	touches services (Inventory runs these inside DataService:Update mutators and on copies).

	Rules (ItemCatalog, Documentation/WAVE_H.md §4.5):
	  * An arsenal item (or a future skin) is owned when the profile holds a copy of it
	    (Inventory.Items: a copy without SkinId is the item, a copy with SkinId is that skin). One copy each.
	  * Loadout slots take arsenal items of that slot only (ItemCatalog.Items[id].Arsenal.Slot); hidden
	    items never; Special takes a Special the profile's level owns (UnlockLevel). A slot's skin is the
	    free "Default" skin (ItemCatalog.DefaultSkinId: the model as authored, never an item) or an owned
	    skin of that slot's item (ItemCatalog.Skins: the TEST BUNDLE's Koi skins since 2026-10-08).
	  * Every profile owns the starter items (ItemCatalog.StarterItems).
	  * Shop: an arsenal item with a price that is not owned, for its Price; a priced skin of an owned
	    item for the skin's Price. Coins = profile.Currency. (Weapon showroom, 2026-10-08) A premium skin
	    (ItemCatalog `Premium`: Robux bundles and gifts only) is never sold for coins ("NotForSale"); owned,
	    it is equipped like any other skin.
	Skin-aware functions take an optional `skins` table (default ItemCatalog.Skins) so specs can exercise
	future skins.
	Owner: Chat 35 (premium skins: weapon showroom stream A).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)
local Ownership = require(script.Parent.Ownership) -- (audit 2026-11-13, Lows: server_meta#34) the cosmetic / title ownership rule

local SLOTS = ItemCatalog.SlotNames
local MAX_ID = ItemCatalog.MaxIdLength
local DEFAULT_SKIN = ItemCatalog.DefaultSkinId

export type Skins = { [string]: ItemCatalog.CatalogSkin }

export type Grant = { ItemId: string, SkinId: string? }

export type LoadoutData = {
	Primary: string,
	Secondary: string,
	Utility: string,
	Special: string,
	Skins: { [string]: string },
	Random: { [string]: boolean }?, -- (2026-10-14, Equip frame v2, profile v11) slots that roll an owned item per spawn
}

-- What GetLoadout returns: the slots, the special, every slot's skin, and the legacy
-- Types/Combat.Loadout fields (WeaponId = Primary, SubWeaponId, SpecialId) for code that predates slots.
export type LoadoutInfo = {
	Index: number,
	Primary: string,
	Secondary: string,
	Utility: string,
	Special: string,
	Skins: { [string]: string },
	Random: { [string]: boolean }?, -- (2026-10-14, Equip frame v2) the stored Random slots (GetLoadout: not rolled)
	WeaponId: string,
	SubWeaponId: string,
	SpecialId: string,
}

export type RejectReason =
	"Malformed"
	| "UnknownItem"
	| "WrongSlot"
	| "Hidden"
	| "NotOwned"
	| "UnknownSkin"
	| "WrongSkin"
	| "SkinNotOwned"

export type PurchaseReason = "UnknownItem" | "UnknownSkin" | "NotForSale" | "AlreadyOwned" | "ItemNotOwned" | "InsufficientFunds"

export type PurchasePlan = {
	ItemId: string,
	SkinId: string?,
	Key: string, -- the bought key (skin id or item id)
	Price: number,
	Grants: { Grant }, -- the bought copy first
}

local Arsenal = {}

Arsenal.DefaultSkin = DEFAULT_SKIN

local function shortString(value: any): boolean
	return type(value) == "string" and #value > 0 and #value <= MAX_ID
end

local function isSlot(value: any): boolean
	return type(value) == "string" and table.find(SLOTS, value) ~= nil
end

-- Instance id of the profile's copy of `itemId` (a skin copy when `skinId` is given), or nil.
function Arsenal.findCopy(profile: any, itemId: string, skinId: string?): string?
	local items = profile.Inventory.Items
	for id, copy in items do
		if copy.ItemId == itemId and copy.SkinId == skinId then
			return id
		end
	end
	return nil
end

function Arsenal.ownsItem(profile: any, itemId: any): boolean
	return type(itemId) == "string" and Arsenal.findCopy(profile, itemId, nil) ~= nil
end

-- A copy of the catalog skin `skinId` (never the free default skin, which is not an item).
function Arsenal.ownsSkin(profile: any, skinId: any, skins: Skins?): boolean
	if type(skinId) ~= "string" then
		return false
	end
	local skin = (skins or ItemCatalog.Skins)[skinId]
	return skin ~= nil and Arsenal.findCopy(profile, skin.ItemId, skinId) ~= nil
end

-- Specials are owned by level, never stored.
function Arsenal.ownsSpecial(profile: any, specialId: any): boolean
	local item = if type(specialId) == "string" then ItemCatalog.Items[specialId] else nil
	return item ~= nil and item.Kind == "Special" and profile.Level >= item.UnlockLevel
end

-- Item copy, skin copy, special by level, or (legacy) cosmetic.
function Arsenal.owns(profile: any, id: any, skins: Skins?): boolean
	if type(id) ~= "string" then
		return false
	end
	if (skins or ItemCatalog.Skins)[id] ~= nil then
		return Arsenal.ownsSkin(profile, id, skins)
	end
	local item = ItemCatalog.Items[id]
	if item == nil then
		return false
	end
	if item.Kind == "Special" then
		return Arsenal.ownsSpecial(profile, id)
	elseif item.Kind == "Cosmetic" then
		-- (audit 2026-11-13, Lows: server_meta#34) Ownership's rule, the one place: stored, start-owned or a free level
		-- unlock, and a title only when granted (this counted a price-0 title as owned by level)
		return Ownership.owns(profile, id)
	end
	return Arsenal.ownsItem(profile, id)
end

-- A skin may be shown on `itemId`: the free default skin of an arsenal item, or an owned skin of that item.
function Arsenal.canUseSkin(profile: any, itemId: string, skinId: any, skins: Skins?): boolean
	if skinId == DEFAULT_SKIN then
		return ItemCatalog.DefaultSkinOf(itemId) ~= nil
	end
	local skin = if type(skinId) == "string" then (skins or ItemCatalog.Skins)[skinId] else nil
	return skin ~= nil and skin.ItemId == itemId and Arsenal.ownsSkin(profile, skinId, skins)
end

--[[
	Validates a requested loadout (hostile input: the RequestSaveLoadout payload or a server table)
	against the profile. Returns a clean LoadoutData (every slot's skin filled, "Default" where none was
	asked for), or nil + reason + detail. Order: shapes and ids -> slots -> ownership -> skins.
]]
function Arsenal.validateSlots(profile: any, payload: any, skins: Skins?): (LoadoutData?, RejectReason?, string?)
	if type(payload) ~= "table" then
		return nil, "Malformed", "payload is not a table"
	end
	local catalogSkins = skins or ItemCatalog.Skins
	local chosen: { [string]: string } = {}
	for _, slot in SLOTS do
		local id = payload[slot]
		if not shortString(id) then
			return nil, "Malformed", slot .. " must be an item id"
		end
		local item = ItemCatalog.Items[id]
		if item == nil then
			return nil, "UnknownItem", slot .. " " .. id
		end
		if item.Hidden then
			return nil, "Hidden", slot .. " " .. id
		end
		local itemSlot = ItemCatalog.SlotOf(id)
		if itemSlot ~= slot then
			return nil, "WrongSlot", string.format("%s %s fits %s", slot, id, tostring(itemSlot))
		end
		chosen[slot] = id
	end
	local special = payload.Special
	if not shortString(special) then
		return nil, "Malformed", "Special must be an item id"
	end
	local specialItem = ItemCatalog.Items[special]
	if specialItem == nil then
		return nil, "UnknownItem", "Special " .. special
	end
	if specialItem.Kind ~= "Special" then
		return nil, "WrongSlot", "Special " .. special .. " is a " .. specialItem.Kind
	end
	for _, slot in SLOTS do
		if not Arsenal.ownsItem(profile, chosen[slot]) then
			return nil, "NotOwned", chosen[slot]
		end
	end
	if not Arsenal.ownsSpecial(profile, special) then
		return nil, "NotOwned", special
	end
	local chosenSkins: { [string]: string } = {}
	local raw = payload.Skins
	if raw ~= nil then
		if type(raw) ~= "table" then
			return nil, "Malformed", "Skins must be a table"
		end
		for slot, skinId in raw do
			if not isSlot(slot) or not shortString(skinId) then
				return nil, "Malformed", "Skins must map slot names to skin ids"
			end
			if skinId ~= DEFAULT_SKIN then
				local skin = catalogSkins[skinId]
				if skin == nil then
					return nil, "UnknownSkin", tostring(slot) .. " " .. skinId
				end
				if skin.ItemId ~= chosen[slot] then
					return nil, "WrongSkin", string.format("%s is not a skin of %s", skinId, chosen[slot])
				end
				if not Arsenal.ownsSkin(profile, skinId, skins) then
					return nil, "SkinNotOwned", skinId
				end
			end
			chosenSkins[slot] = skinId
		end
	end
	for _, slot in SLOTS do
		if chosenSkins[slot] == nil then
			chosenSkins[slot] = DEFAULT_SKIN
		end
	end
	-- (2026-10-14, Equip frame v2) Random slots: slot names (and "Special") -> true; the slot keeps its item as the
	-- fallback (validated above), and rolls among the owned items of that slot at every spawn (Arsenal.rolled)
	local random: { [string]: boolean }? = nil
	if payload.Random ~= nil then
		if type(payload.Random) ~= "table" then
			return nil, "Malformed", "Random must be a table"
		end
		for key, on in payload.Random do
			if not (isSlot(key) or key == "Special") or type(on) ~= "boolean" then
				return nil, "Malformed", "Random must map slot names to true"
			end
			if on then
				random = random or {}
				(random :: { [string]: boolean })[key] = true
			end
		end
	end
	return {
		Primary = chosen.Primary,
		Secondary = chosen.Secondary,
		Utility = chosen.Utility,
		Special = special,
		Skins = chosenSkins,
		Random = random,
	},
		nil,
		nil
end

-- The first owned, usable arsenal item of `slot` (shop order), or nil.
local function firstOwnedOfSlot(profile: any, slot: string): string?
	for _, id in ItemCatalog.Arsenal do
		if ItemCatalog.SlotOf(id) == slot and Arsenal.ownsItem(profile, id) then
			return id
		end
	end
	return nil
end

-- Same slots, special and skins (missing skin entries compare as "Default").
local function sameLoadout(a: any, b: any): boolean
	if type(a) ~= "table" or type(b) ~= "table" then
		return false
	end
	for _, key in { "Primary", "Secondary", "Utility", "Special" } do
		if a[key] ~= b[key] then
			return false
		end
	end
	local skinsA = if type(a.Skins) == "table" then a.Skins else {}
	local skinsB = if type(b.Skins) == "table" then b.Skins else {}
	for _, slot in SLOTS do
		if (skinsA[slot] or DEFAULT_SKIN) ~= (skinsB[slot] or DEFAULT_SKIN) then
			return false
		end
	end
	for key in skinsA do
		if not isSlot(key) then
			return false
		end
	end
	for key in skinsB do
		if not isSlot(key) then
			return false
		end
	end
	-- (2026-10-14, Equip frame v2) the same Random slots too
	local randomA = if type(a.Random) == "table" then a.Random else {}
	local randomB = if type(b.Random) == "table" then b.Random else {}
	for key, on in randomA do
		if (on == true) ~= (randomB[key] == true) then
			return false
		end
	end
	for key, on in randomB do
		if (on == true) ~= (randomA[key] == true) then
			return false
		end
	end
	return true
end
Arsenal.sameLoadout = sameLoadout

--[[
	A valid loadout close to `loadout` (keeps every still-valid pick; otherwise the starter item of the
	slot when owned, else the first owned item of the slot; the starter special; usable skins or
	"Default") and whether anything changed (missing skin entries are written out as "Default").
]]
function Arsenal.repairLoadout(profile: any, loadout: any, skins: Skins?): (LoadoutData, boolean)
	local source: { [string]: any } = if type(loadout) == "table" then loadout else {}
	local starter = ItemCatalog.StarterLoadout :: any
	local result: { [string]: any } = {}
	for _, slot in SLOTS do
		local id = source[slot]
		if shortString(id) and ItemCatalog.SlotOf(id) == slot and Arsenal.ownsItem(profile, id) then
			result[slot] = id
		elseif Arsenal.ownsItem(profile, starter[slot]) then
			result[slot] = starter[slot]
		else
			result[slot] = firstOwnedOfSlot(profile, slot) or starter[slot]
		end
	end
	result.Special = if Arsenal.ownsSpecial(profile, source.Special) then source.Special else starter.Special
	local fixedSkins: { [string]: string } = {}
	local stored: { [string]: any } = if type(source.Skins) == "table" then source.Skins else {}
	local complete = true
	for _, slot in SLOTS do
		local skin = stored[slot]
		if skin == nil then
			complete = false
		end
		fixedSkins[slot] = if Arsenal.canUseSkin(profile, result[slot], skin, skins) then skin else DEFAULT_SKIN
	end
	result.Skins = fixedSkins
	-- (2026-10-14, Equip frame v2) Random slots are kept (the repaired item stays their fallback); bad entries dropped
	if type(source.Random) == "table" then
		local random: { [string]: boolean } = {}
		local any = false
		for key, on in source.Random do
			if (isSlot(key) or key == "Special") and on == true then
				random[key] = true
				any = true
			end
		end
		if any then
			result.Random = random
		end
	end
	local repaired = (result :: any) :: LoadoutData
	return repaired, not complete or not sameLoadout(repaired, loadout)
end

-- Repairs every loadout of a stored profile in place. Returns the indices that changed.
function Arsenal.repairAll(profile: any, skins: Skins?): { number }
	local changed: { number } = {}
	for index = 1, ItemCatalog.LoadoutCount do
		local fixed, didChange = Arsenal.repairLoadout(profile, profile.Loadouts[index], skins)
		if didChange then
			profile.Loadouts[index] = fixed
			table.insert(changed, index)
		end
	end
	return changed
end

--[[
	The legacy one-weapon request ({ WeaponId, SubWeaponId, SpecialId }, RequestSetLoadout / old
	menus) applied onto `base`: the weapon goes into its own slot, a utility sub into Utility (unless
	the weapon took it), the special into Special; changed slots show "Default". Reasons as before plus
	"Hidden" (an old INKWAVE weapon). Returns the new loadout or nil + reason + detail.
]]
function Arsenal.fromLegacy(profile: any, payload: any, base: LoadoutData): (LoadoutData?, RejectReason?, string?)
	if type(payload) ~= "table" then
		return nil, "Malformed", "payload is not a table"
	end
	local kinds = { WeaponId = "Weapon", SubWeaponId = "SubWeapon", SpecialId = "Special" }
	for _, key in { "WeaponId", "SubWeaponId", "SpecialId" } do
		local id = payload[key]
		if not shortString(id) then
			return nil, "Malformed", key .. " must be an item id"
		end
		local item = ItemCatalog.Items[id]
		if item == nil then
			return nil, "UnknownItem", key .. " " .. id
		end
		if item.Kind ~= (kinds :: any)[key] then
			return nil, "WrongSlot", string.format("%s %s is a %s", key, id, item.Kind)
		end
	end
	local weaponId: string = payload.WeaponId
	local subId: string = payload.SubWeaponId
	local specialId: string = payload.SpecialId
	local weaponSlot = ItemCatalog.SlotOf(weaponId)
	if weaponSlot == nil then
		return nil, "Hidden", weaponId
	end
	if not Arsenal.ownsItem(profile, weaponId) then
		return nil, "NotOwned", weaponId
	end
	if not Arsenal.ownsItem(profile, subId) then
		return nil, "NotOwned", subId
	end
	if not Arsenal.ownsSpecial(profile, specialId) then
		return nil, "NotOwned", specialId
	end
	local result: { [string]: any } = {
		Primary = base.Primary,
		Secondary = base.Secondary,
		Utility = base.Utility,
		Special = specialId,
		Skins = table.clone(base.Skins),
	}
	local function put(slot: string, id: string)
		if result[slot] ~= id then
			result[slot] = id
			result.Skins[slot] = DEFAULT_SKIN
		end
	end
	put(weaponSlot, weaponId)
	if weaponSlot ~= "Utility" and ItemCatalog.SlotOf(subId) == "Utility" then
		put("Utility", subId)
	end
	return (result :: any) :: LoadoutData, nil, nil
end

-- Copies every profile must hold and does not: the starter items (shop order).
function Arsenal.missingGrants(profile: any): { Grant }
	local grants: { Grant } = {}
	for _, itemId in ItemCatalog.StarterItems do
		if not Arsenal.ownsItem(profile, itemId) then
			table.insert(grants, { ItemId = itemId })
		end
	end
	return grants
end

-- Adds one copy (mutates the profile). Returns its instance id.
function Arsenal.addCopy(profile: any, grant: Grant, serial: number, now: number): string
	local inventory = profile.Inventory
	local id = "i" .. tostring(inventory.NextId)
	inventory.NextId += 1
	inventory.Items[id] = { ItemId = grant.ItemId, SkinId = grant.SkinId, Serial = serial, AcquiredAt = now }
	return id
end

-- Copies that have no serial yet and whose key the catalog knows: instance id -> key.
function Arsenal.unnumbered(profile: any, skins: Skins?): { [string]: string }
	local catalogSkins = skins or ItemCatalog.Skins
	local result: { [string]: string } = {}
	for id, copy in profile.Inventory.Items do
		if copy.Serial == 0 then
			local key = ItemCatalog.KeyOf(copy.ItemId, copy.SkinId)
			local known = if copy.SkinId ~= nil
				then catalogSkins[key] ~= nil and catalogSkins[key].ItemId == copy.ItemId
				else ItemCatalog.Items[key] ~= nil
			if known then
				result[id] = key
			end
		end
	end
	return result
end

--[[
	What buying `itemId` (or its skin `skinId`) costs and grants, or nil + reason. Checks in order: the
	item exists and is sold (an arsenal item, not hidden); for a skin: a catalog skin of that item ("Default"
	is free and never sold), not premium (Robux bundles only, weapon showroom), not owned, priced, the item
	owned; for an item: not owned, priced (starter items are granted, never sold); then enough coins.
]]
function Arsenal.purchasePlan(profile: any, itemId: any, skinId: any, skins: Skins?): (PurchasePlan?, PurchaseReason?)
	local item = if type(itemId) == "string" then ItemCatalog.Items[itemId] else nil
	if item == nil then
		return nil, "UnknownItem"
	end
	local arsenal = item.Arsenal
	if item.Hidden or arsenal == nil then
		return nil, "NotForSale"
	end
	local price: number
	local grants: { Grant }
	if skinId == nil then
		if Arsenal.ownsItem(profile, item.Id) then
			return nil, "AlreadyOwned"
		end
		if arsenal.Price <= 0 then
			return nil, "NotForSale"
		end
		price = arsenal.Price
		grants = { { ItemId = item.Id } }
	else
		if skinId == DEFAULT_SKIN then
			return nil, "NotForSale" -- the free default skin is never an item
		end
		local skin = if type(skinId) == "string" then (skins or ItemCatalog.Skins)[skinId] else nil
		if skin == nil or skin.ItemId ~= item.Id then
			return nil, "UnknownSkin"
		end
		if skin.Premium == true then
			return nil, "NotForSale" -- (weapon showroom) premium skins come from Robux bundles, never coins
		end
		if Arsenal.ownsSkin(profile, skin.Id, skins) then
			return nil, "AlreadyOwned"
		end
		if skin.Price <= 0 then
			return nil, "NotForSale"
		end
		if not Arsenal.ownsItem(profile, item.Id) then
			return nil, "ItemNotOwned"
		end
		price = skin.Price
		grants = { { ItemId = item.Id, SkinId = skin.Id } }
	end
	if profile.Currency < price then
		return nil, "InsufficientFunds"
	end
	return {
		ItemId = item.Id,
		SkinId = if skinId ~= nil then skinId else nil,
		Key = ItemCatalog.KeyOf(item.Id, skinId),
		Price = price,
		Grants = grants,
	},
		nil
end

-- GetLoadout's answer for a loadout (skins filled with "Default", legacy fields added).
function Arsenal.info(loadout: LoadoutData, index: number): LoadoutInfo
	local filled: { [string]: string } = {}
	for _, slot in SLOTS do
		filled[slot] = loadout.Skins[slot] or DEFAULT_SKIN
	end
	local legacy = ItemCatalog.LegacyLoadout(loadout)
	local random: { [string]: boolean }? = nil
	if type(loadout.Random) == "table" then
		for key, on in loadout.Random :: { [string]: boolean } do
			if on == true then
				random = random or {}
				(random :: { [string]: boolean })[key] = true
			end
		end
	end
	return {
		Index = index,
		Primary = loadout.Primary,
		Secondary = loadout.Secondary,
		Utility = loadout.Utility,
		Special = loadout.Special,
		Skins = filled,
		Random = random,
		WeaponId = legacy.WeaponId,
		SubWeaponId = legacy.SubWeaponId,
		SpecialId = legacy.SpecialId,
	}
end

--[[
	(2026-10-14, Equip frame v2; reference/equip_frame_v2/PLAN.md D7 A) `loadout` with every Random slot rolled: one of
	the profile's owned items of that slot (arsenal items in shop order, owned specials in SortOrder), picked by
	`roll(list)` (default: uniform). A rolled slot keeps its skin only when the roll kept the same item. The result has
	no Random field (what a spawn equips). A slot with nothing owned keeps its item.
]]
function Arsenal.rolled(profile: any, loadout: LoadoutData, roll: ((list: { string }) -> string)?): LoadoutData
	local result: LoadoutData = {
		Primary = loadout.Primary,
		Secondary = loadout.Secondary,
		Utility = loadout.Utility,
		Special = loadout.Special,
		Skins = table.clone(loadout.Skins),
	}
	local random = loadout.Random
	if type(random) ~= "table" then
		return result
	end
	local pick = roll or function(list: { string }): string
		return list[math.random(1, #list)]
	end
	for key, on in random :: { [string]: boolean } do
		if on ~= true then
			continue
		end
		local candidates: { string } = {}
		if key == "Special" then
			for id, item in ItemCatalog.Items do
				if item.Kind == "Special" and not item.Hidden and Arsenal.ownsSpecial(profile, id) then
					table.insert(candidates, id)
				end
			end
			table.sort(candidates, function(x: string, y: string): boolean
				local ix, iy = ItemCatalog.Items[x], ItemCatalog.Items[y]
				return (ix.SortOrder or 0) < (iy.SortOrder or 0)
			end)
		elseif isSlot(key) then
			for _, id in ItemCatalog.Arsenal do
				if ItemCatalog.SlotOf(id) == key and Arsenal.ownsItem(profile, id) then
					table.insert(candidates, id)
				end
			end
		end
		if #candidates > 0 then
			local choice = pick(candidates)
			if table.find(candidates, choice) == nil then
				choice = candidates[1]
			end
			if (result :: any)[key] ~= choice then
				(result :: any)[key] = choice
				if key ~= "Special" then
					result.Skins[key] = DEFAULT_SKIN
				end
			end
		end
	end
	return result
end

-- The starter loadout as LoadoutInfo (players whose profile is not loaded).
function Arsenal.starterInfo(): LoadoutInfo
	local starter = ItemCatalog.StarterLoadout
	return Arsenal.info({
		Primary = starter.Primary,
		Secondary = starter.Secondary,
		Utility = starter.Utility,
		Special = starter.Special,
		Skins = {},
	}, 1)
end

return Arsenal
