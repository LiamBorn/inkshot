--!strict
--[[
	InventoryService/Ownership — pure ownership, unlock, purchase and loadout rules over a profile
	(the stored profile inside DataService:Update, or a ProfileView for read-only checks) and the
	ItemCatalog (or a test catalog with the same shape).

	Owned =
	  Weapon / Cosmetic : in the stored list, or StartOwned, or free (Price 0) and Level >= UnlockLevel
	  SubWeapon / Special: Level >= UnlockLevel (never stored)
	Auto-unlocks (start-owned and free level unlocks) are also written into the stored lists so the
	client sees them in PlayerDataSync (applyUnlocks).
	(titles build, helper A, 2026-10-12; reference/titles/build/CONTRACT.md §1 A) Titles (Cosmetic, Slot
	TitleConfig.Slot "Title") are owned only when granted (in OwnedCosmetics): never auto-unlocked, even the
	Price-0 Developer title, so pendingUnlocks / applyUnlocks never grant one, and never sold here (NotForSale).
	Owner: Chat 20.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CombatTypes = require(ReplicatedStorage.Shared.Types.Combat)
local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)
local TitleConfig = require(ReplicatedStorage.Shared.Config.TitleConfig)

type Loadout = CombatTypes.Loadout
type CatalogItem = ItemCatalog.CatalogItem

export type Catalog = {
	Items: { [string]: CatalogItem },
	DefaultLoadout: Loadout,
	MaxIdLength: number,
}

-- The profile fields ownership depends on (stored profile or ProfileView).
export type OwnerState = {
	Level: number,
	OwnedWeapons: { string },
	OwnedCosmetics: { string },
}

export type RejectReason = "Malformed" | "UnknownItem" | "WrongSlot" | "NotOwned" | "Incompatible"

local Ownership = {}

-- Loadout slots in validation order.
Ownership.Slots = table.freeze({
	{ Slot = "WeaponId", Kind = "Weapon" },
	{ Slot = "SubWeaponId", Kind = "SubWeapon" },
	{ Slot = "SpecialId", Kind = "Special" },
})

local function resolveCatalog(catalog: Catalog?): Catalog
	return catalog or (ItemCatalog :: any) :: Catalog
end

local function storedList(state: OwnerState, kind: string): { string }?
	if kind == "Weapon" then
		return state.OwnedWeapons
	elseif kind == "Cosmetic" then
		return state.OwnedCosmetics
	end
	return nil
end

-- (titles build) A title cosmetic: owned only when granted.
local function isTitle(item: CatalogItem): boolean
	return item.Kind == "Cosmetic" and item.Slot == TitleConfig.Slot
end

-- True when the item is granted without being bought (start-owned or a free level unlock). Never a title.
local function isAutoUnlocked(item: CatalogItem, level: number): boolean
	if isTitle(item) then
		return false
	end
	return item.StartOwned or (item.Price <= 0 and level >= item.UnlockLevel)
end

-- (titles build) Exposed for specs and callers that mirror these rules.
Ownership.isTitle = isTitle
Ownership.isAutoUnlocked = isAutoUnlocked

function Ownership.isStoredKind(kind: string): boolean
	return kind == "Weapon" or kind == "Cosmetic"
end

function Ownership.owns(state: OwnerState, itemId: any, catalog: Catalog?): boolean
	local items = resolveCatalog(catalog).Items
	if type(itemId) ~= "string" then
		return false
	end
	local item = items[itemId]
	if item == nil then
		return false
	end
	local list = storedList(state, item.Kind)
	if list == nil then
		return state.Level >= item.UnlockLevel
	end
	return table.find(list, itemId) ~= nil or isAutoUnlocked(item, state.Level)
end

--[[
	Validates a requested loadout (hostile input). Returns a fresh Loadout, or nil + reason + detail.
	Checks: table with three short string ids -> items exist -> each fits its slot -> owned ->
	sub/special compatible with the weapon. Extra payload keys are ignored.
]]
function Ownership.validateLoadout(state: OwnerState, payload: any, catalog: Catalog?): (Loadout?, RejectReason?, string?)
	local resolved = resolveCatalog(catalog)
	if type(payload) ~= "table" then
		return nil, "Malformed", "payload is not a table"
	end
	local picked: { [string]: CatalogItem } = {}
	for _, slot in Ownership.Slots do
		local id = payload[slot.Slot]
		if type(id) ~= "string" or #id == 0 or #id > resolved.MaxIdLength then
			return nil, "Malformed", slot.Slot .. " must be an item id"
		end
		local item = resolved.Items[id]
		if item == nil then
			return nil, "UnknownItem", slot.Slot .. " " .. id
		end
		if item.Kind ~= slot.Kind then
			return nil, "WrongSlot", string.format("%s %s is a %s", slot.Slot, id, item.Kind)
		end
		picked[slot.Slot] = item
	end
	for _, slot in Ownership.Slots do
		local item = picked[slot.Slot]
		if not Ownership.owns(state, item.Id, resolved) then
			return nil, "NotOwned", item.Id
		end
	end
	local weapon = picked.WeaponId
	local subs = weapon.CompatibleSubWeapons
	if subs ~= nil and table.find(subs, picked.SubWeaponId.Id) == nil then
		return nil, "Incompatible", picked.SubWeaponId.Id .. " with " .. weapon.Id
	end
	local specials = weapon.CompatibleSpecials
	if specials ~= nil and table.find(specials, picked.SpecialId.Id) == nil then
		return nil, "Incompatible", picked.SpecialId.Id .. " with " .. weapon.Id
	end
	return {
		WeaponId = picked.WeaponId.Id,
		SubWeaponId = picked.SubWeaponId.Id,
		SpecialId = picked.SpecialId.Id,
	},
		nil,
		nil
end

-- Owned items of one kind, by SortOrder.
local function ownedOfKind(state: OwnerState, kind: string, resolved: Catalog): { CatalogItem }
	local list = {}
	for id, item in resolved.Items do
		if item.Kind == kind and Ownership.owns(state, id, resolved) then
			table.insert(list, item)
		end
	end
	table.sort(list, function(a, b)
		return a.SortOrder < b.SortOrder
	end)
	return list
end

local function fits(weapon: CatalogItem, slotKind: string, id: string): boolean
	local allowed = if slotKind == "SubWeapon" then weapon.CompatibleSubWeapons else weapon.CompatibleSpecials
	return allowed == nil or table.find(allowed, id) ~= nil
end

--[[
	Returns a valid loadout close to `loadout` (keeps every still-valid pick, otherwise the weapon's
	kit, then the catalog default, then the first owned option) and whether anything changed.
	Used when catalog changes or level rules make a stored loadout invalid.
]]
function Ownership.repairLoadout(state: OwnerState, loadout: any, catalog: Catalog?): (Loadout, boolean)
	local resolved = resolveCatalog(catalog)
	local valid = Ownership.validateLoadout(state, loadout, resolved)
	if valid then
		return valid, false
	end
	local current: { [string]: any } = if type(loadout) == "table" then loadout else {}
	local default = resolved.DefaultLoadout

	local function usable(id: any, kind: string): CatalogItem?
		if type(id) ~= "string" then
			return nil
		end
		local item = resolved.Items[id]
		if item and item.Kind == kind and Ownership.owns(state, id, resolved) then
			return item
		end
		return nil
	end

	local weapon = usable(current.WeaponId, "Weapon") or usable(default.WeaponId, "Weapon")
	if weapon == nil then
		weapon = ownedOfKind(state, "Weapon", resolved)[1]
	end
	assert(weapon ~= nil, "Ownership.repairLoadout: the profile owns no weapon")

	local function pick(slot: string, kind: string, kitId: string?): string
		local candidates = { current[slot], kitId, (default :: any)[slot] }
		for index = 1, 3 do
			local item = usable(candidates[index], kind)
			if item and fits(weapon, kind, item.Id) then
				return item.Id
			end
		end
		for _, item in ownedOfKind(state, kind, resolved) do
			if fits(weapon, kind, item.Id) then
				return item.Id
			end
		end
		error(string.format("Ownership.repairLoadout: no owned %s fits %s", kind, weapon.Id))
	end

	local repaired: Loadout = {
		WeaponId = weapon.Id,
		SubWeaponId = pick("SubWeaponId", "SubWeapon", weapon.DefaultSubWeaponId),
		SpecialId = pick("SpecialId", "Special", weapon.DefaultSpecialId),
	}
	return repaired, true
end

-- Ids of start-owned / free level-unlocked items missing from the stored lists (by SortOrder).
function Ownership.pendingUnlocks(state: OwnerState, catalog: Catalog?): { string }
	local resolved = resolveCatalog(catalog)
	local pending = {}
	for id, item in resolved.Items do
		local list = storedList(state, item.Kind)
		if list ~= nil and isAutoUnlocked(item, state.Level) and table.find(list, id) == nil then
			table.insert(pending, item)
		end
	end
	table.sort(pending, function(a, b)
		if a.Kind ~= b.Kind then
			return a.Kind < b.Kind
		end
		return a.SortOrder < b.SortOrder
	end)
	local ids: { string } = {}
	for _, item in pending do
		table.insert(ids, item.Id)
	end
	return ids
end

-- Writes pending auto-unlocks into the stored lists. Mutates `profile`; returns the granted ids.
function Ownership.applyUnlocks(profile: OwnerState, catalog: Catalog?): { string }
	local resolved = resolveCatalog(catalog)
	local granted = Ownership.pendingUnlocks(profile, resolved)
	for _, id in granted do
		local list = storedList(profile, resolved.Items[id].Kind) :: { string }
		table.insert(list, id)
	end
	return granted
end

-- Grants a stored-kind item (rewards, events, admin). Mutates `profile`. Idempotent.
function Ownership.grant(profile: OwnerState, itemId: any, catalog: Catalog?): (boolean, string?)
	local resolved = resolveCatalog(catalog)
	local item = if type(itemId) == "string" then resolved.Items[itemId] else nil
	if item == nil then
		return false, "UnknownItem"
	end
	local list = storedList(profile, item.Kind)
	if list == nil then
		return false, "NotGrantable" -- subs/specials unlock by level only
	end
	if table.find(list, item.Id) == nil then
		table.insert(list, item.Id)
	end
	return true, nil
end

export type PurchaseState = OwnerState & { Currency: number }

-- Buys an item with currency. Mutates `profile`. Returns (true) or (false, reason).
function Ownership.purchase(profile: PurchaseState, itemId: any, catalog: Catalog?): (boolean, string?)
	local resolved = resolveCatalog(catalog)
	local item = if type(itemId) == "string" then resolved.Items[itemId] else nil
	if item == nil then
		return false, "UnknownItem"
	end
	local list = storedList(profile, item.Kind)
	if list == nil or item.Price <= 0 or isTitle(item) then -- (titles build) titles are not sold yet (D6)
		return false, "NotForSale"
	end
	if Ownership.owns(profile, item.Id, resolved) then
		return false, "AlreadyOwned"
	end
	if profile.Level < item.UnlockLevel then
		return false, "LevelTooLow"
	end
	if profile.Currency < item.Price then
		return false, "InsufficientFunds"
	end
	profile.Currency -= item.Price
	table.insert(list, item.Id)
	return true, nil
end

return Ownership
