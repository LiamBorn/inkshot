--!strict
--[[
	ItemCatalog — every item a profile can own or equip: the 9 weapons, the sub weapon, the
	two specials and (placeholder) cosmetics, plus (wave H, Chat 35) the shop arsenal and its prices.
	2026-10-03 (Ivory arsenal): Spritzer -> Ink AK, Twinfin Dualies -> Ink Burst Rifle, Popper Blaster
	-> Ink Shotgun, Glint Charger -> Ink Sniper, Splat Bomb -> Ink Grenade, plus the new Ink RPG and Ink
	Pistol (stored profiles: DataService/Migrations step 2 -> 3). Shared so the server (InventoryService,
	DataService) and client UI (loadout / shop screens) agree on ids, names, slots and prices.

	Ids are the keys used by Types/Combat.Loadout and by WeaponConfig / SubWeaponConfig /
	SpecialConfig (Chats 07, 11, 12 must use these exact keys).

	WAVE H (Documentation/WAVE_H.md §4.5; profile schema v4) — what the game uses now:
	  * `Items[id].Arsenal` marks the 7 wave H items (Primary: Ink AK, Ink Burst Rifle, Ink Shotgun,
	    Ink Sniper; Secondary: Ink Pistol; Utility: Ink Grenade, Ink RPG). Only they can be equipped in
	    the 4 loadouts (`Arsenal.Slot`) and sold in the shop (`Arsenal.Price`, coins). Starter items
	    (`Arsenal.Starter`: Ink AK, Ink Pistol, Ink Grenade) are free and granted on the first load.
	  * `Items[id].Hidden`: the old INKWAVE weapons (Swell Roller, Tidebucket Slosher, Gyre Splatling)
	    are never offered in loadouts or the shop. Their code stays; profiles that owned them keep them.
	  * Skins (user decision 2026-10-04): the `Ivory` / `Dark` MeshParts of ReplicatedStorage.WeaponModels
	    are the two halves of ONE gun model, not skins. Every arsenal item has the free default skin
	    `DefaultSkinId` ("Default": the model as authored), which is never an inventory item. `Skins` holds the
	    catalog skins: `{ Id, ItemId, DisplayName, SortOrder, Price, Value, Rarity?, BundleId?, Premium? }`,
	    owned as copies with a SkinId and counted per skin id, exactly like items.
	  * Owning: a profile owns an arsenal item (or a future skin) when it holds a copy of it
	    (Inventory.Items; one copy of each). Specials are owned by level (`UnlockLevel`), never stored.
	  * Value (net worth) = `Value` of each owned item / skin (= the price until a RAP system exists).
	  * Slots come from WeaponConfig / SubWeaponConfig `Slot` (Chat 32) when declared, else the table
	    below (FALLBACK_SLOTS).
	Prices (coins; rewards: a win ~200-500, a loss ~100-300 per round): Burst Rifle 1500, Shotgun 2000,
	Sniper 3000, RPG 3500 (starters free).

	WEAPON SHOWROOM (2026-10-08, reference/weapon_showroom/PLAN.md §§6, 12): the first real skins, the TEST
	BUNDLE's Koi skins of the Ink AK and the Ink Pistol. A skin names its `Rarity` (Shared/Config/Rarity), its
	`BundleId` (Shared/Config/BundleCatalog) and whether it is `Premium`. A premium skin has no coin price: it
	comes only from its Robux bundle or a gift. It is never offered or sold for coins (ShopKeys leaves it out,
	ValueOf is 0, InventoryService refuses a coin purchase with NotForSale), and it is equipped like any owned
	skin. Its look is ReplicatedStorage.WeaponSkins.<SkinId>, drawn by Shared/Weapons/SkinLook.

	LEGACY (the v3 progression model, kept for the old menus' LoadoutModel and InventoryService/
	Ownership until they retire): `Price` / `UnlockLevel` / `StartOwned` of weapons describe the old
	free level unlocks, `DefaultLoadout` / `LoadoutSlots` the old one-weapon loadout. Wave H never reads
	them for weapons (it reads `Arsenal`). Cosmetics still use them (OwnedCosmetics).

	TITLES (titles build, helper A, 2026-10-12; reference/titles/build/CONTRACT.md §2): every Shared/Config/TitleConfig
	entry is a Cosmetic with Slot "Title" (TitleConfig.Slot), owned through OwnedCosmetics. Titles are Hidden (never in
	loadouts or the coin shop: ShopKeys / CatalogKeys list arsenal keys only), never StartOwned and never auto-unlocked
	(InventoryService/Ownership), and the Developer title is DevOnly. Price = TitleConfig's placeholder price (D6: not
	sold yet), or TITLE_NEVER_FREE for a title that is never sold (Developer), so the legacy "Price 0 = free unlock"
	rule never applies to a title. SortOrder = 100 + the title's plan order (cosmetic sort orders stay unique).

	SKIN CRATES (skin crates build, helper A, 2026-10-12; reference/skin_crates/build/CONTRACT.md §1 A): the crate skins
	are generated from Shared/Config/CrateConfig.Skins (one source of truth) as `{ ItemId, DisplayName = Name, SortOrder,
	Rarity, Crate = CrateId }`. A crate skin has no coin price and is not premium: crates are its only source. It is never
	sold (ShopKeys leaves it out; Arsenal.purchasePlan refuses Price 0 with NotForSale), never free (owned only as a
	copy: Arsenal.ownsSkin), worth 0 (ValueOf) and listed in CatalogKeys (Exists counts, serials). IsCrateSkin(key).
	Its look is the PLACEHOLDER ReplicatedStorage.WeaponSkins.<SkinId> (each skin gets its own model and VFX later).

	ITEM RARITY (LoadoutSelect build, ls-rarity, 2026-10-17; reference/loadout_select/PLAN.md §6, D5 A): every arsenal
	weapon and both specials name their `Rarity` ("Common" | "Uncommon" | "Rare" | "Epic" | "Legendary"), set from the
	RARITY table below: change a tier there. Shared/Config/ItemRarity reads it (an arsenal item without one gets its
	coin-price tier) for the name looks of the Equip / LoadoutSelect screen, the lobby Weapons screen and the match HUD.
	Skins keep their own `Rarity` (Shared/Config/Rarity).

	Owner: Chat 20 (Chat 35: wave H arsenal, prices, skin plumbing; weapon showroom stream A, 2026-10-08:
	premium skins; titles build helper A, 2026-10-12: title cosmetics; skin crates build helper A, 2026-10-12: crate
	skins; LoadoutSelect build ls-rarity, 2026-10-17: item rarity). Values are data; tune freely.
]]

local CrateConfig = require(script.Parent.CrateConfig)
local Immutable = require(script.Parent.Parent.Core.Immutable)
local SubWeaponConfig = require(script.Parent.SubWeaponConfig)
local TitleConfig = require(script.Parent.TitleConfig)
local WeaponConfig = require(script.Parent.WeaponConfig)

export type ItemKind = "Weapon" | "SubWeapon" | "Special" | "Cosmetic"

-- (wave H) The three weapon slots of a loadout.
export type LoadoutSlot = "Primary" | "Secondary" | "Utility"

-- (LoadoutSelect) A weapon's or ability's rarity: the look of its name (Shared/Config/ItemRarity).
export type ItemTier = "Common" | "Uncommon" | "Rare" | "Epic" | "Legendary"

-- (wave H) Shop / loadout data of an arsenal item.
export type ArsenalInfo = {
	Slot: LoadoutSlot,
	Price: number, -- coins in the shop; 0 = starter item (granted on the first load, never sold)
	Value: number, -- net worth contribution (= Price until a RAP system exists)
	Starter: boolean,
	ShopOrder: number,
}

-- (wave H) A catalog skin of an arsenal item. (Weapon showroom) Premium skins come from Robux bundles only.
export type CatalogSkin = {
	Id: string,
	ItemId: string,
	DisplayName: string,
	SortOrder: number,
	Price: number, -- coins; 0 = never sold for coins (every premium skin)
	Value: number, -- net worth (= Price until a RAP system exists; 0 for premium skins)
	Rarity: string?, -- (weapon showroom) a Shared/Config/Rarity tier id
	BundleId: string?, -- (weapon showroom) the Shared/Config/BundleCatalog bundle that sells it
	Premium: boolean?, -- (weapon showroom) Robux bundle or gift only: no coin price, never in the coin shop
	Crate: string?, -- (skin crates) the Shared/Config/CrateConfig crate that drops it: no coin price, never in the coin shop
}

export type CatalogItem = {
	Id: string,
	Kind: ItemKind,
	DisplayName: string,
	SortOrder: number,
	UnlockLevel: number, -- 1 = available from the start (legacy weapons: the old free unlock level)
	Price: number, -- legacy currency price; 0 = granted automatically at UnlockLevel (wave H: Arsenal.Price)
	StartOwned: boolean, -- legacy: granted to every new (and existing) profile
	Placeholder: boolean, -- content not final (art/design pending)
	Hidden: boolean, -- (wave H) never offered in loadouts or the shop (old INKWAVE weapons)
	Arsenal: ArsenalInfo?, -- (wave H) set for the 7 loadout / shop items
	Rarity: ItemTier?, -- (LoadoutSelect) arsenal weapons and specials: the look of the name (RARITY below)
	-- Weapons
	Archetype: string?, -- Types/Combat.ArchetypeId
	DefaultSubWeaponId: string?,
	DefaultSpecialId: string?,
	CompatibleSubWeapons: { string }?,
	CompatibleSpecials: { string }?,
	-- Cosmetics
	Slot: string?, -- "Hair" | "Hat" | "Eyes" | "Outfit" | "Title" (titles build: TitleConfig.Slot)
	DevOnly: boolean?, -- (titles build) only TitleService.Developers may own or wear it (the Developer title)
}

-- Wave H loadout slot of each arsenal item until WeaponConfig / SubWeaponConfig declare `Slot`.
local FALLBACK_SLOTS: { [string]: LoadoutSlot } = {
	InkAK = "Primary",
	InkBurstRifle = "Primary",
	InkShotgun = "Primary",
	InkSniper = "Primary",
	InkPistol = "Secondary",
	InkGrenade = "Utility",
	InkRPG = "Utility",
}

local SLOT_BY_INDEX: { LoadoutSlot } = { "Primary", "Secondary", "Utility" }

-- The free default skin of every arsenal item (the model as authored). Not an inventory item.
local DEFAULT_SKIN = "Default"

-- Arsenal economy: { coin price (0 = starter), starter, shop order }. Values equal prices (no RAP yet).
local ARSENAL: { [string]: { Price: number, Starter: boolean, ShopOrder: number } } = {
	InkAK = { Price = 0, Starter = true, ShopOrder = 1 },
	InkBurstRifle = { Price = 1500, Starter = false, ShopOrder = 2 },
	InkShotgun = { Price = 2000, Starter = false, ShopOrder = 3 },
	InkSniper = { Price = 3000, Starter = false, ShopOrder = 4 },
	InkPistol = { Price = 0, Starter = true, ShopOrder = 5 },
	InkGrenade = { Price = 0, Starter = true, ShopOrder = 6 },
	InkRPG = { Price = 3500, Starter = false, ShopOrder = 7 },
}
-- (2026-11-03, weapon balance; reference/weapon_balance) the shop prices can be overridden from Shared.Config.BalanceConfig
-- (its "Shop" block); its attribute Enabled = false restores these.
local balanceConfig = if script.Parent ~= nil then script.Parent:FindFirstChild("BalanceConfig") else nil
local balanceApply = if balanceConfig ~= nil then balanceConfig:FindFirstChild("Apply") else nil
if balanceApply ~= nil then -- (a copy of this module outside the Config folder keeps its own numbers)
	(require :: any)(balanceApply).apply("ItemCatalog", { Arsenal = ARSENAL })
end

-- (LoadoutSelect, 2026-10-17; PLAN D5 A) The rarity of every arsenal weapon and special: the look of its name in the
-- Equip / LoadoutSelect screen, the lobby Weapons screen and the match HUD (Shared/Config/ItemRarity). Change a tier
-- here. An arsenal item missing here gets its coin-price tier (ItemRarity.PriceTiers).
local RARITY: { [string]: ItemTier } = {
	InkAK = "Common",
	InkBurstRifle = "Uncommon",
	InkShotgun = "Rare",
	InkSniper = "Epic",
	InkPistol = "Common",
	InkGrenade = "Common",
	InkRPG = "Legendary",
	TidalSlam = "Rare", -- abilities (the Special, key X)
	InkTempest = "Epic",
}

-- Catalog skins (ids must not collide with item ids or DEFAULT_SKIN). A coin skin has a Price, e.g.
-- InkAK_Gold = { ItemId = "InkAK", DisplayName = "Ink AK Gold", SortOrder = 1, Price = 2500 }. (Weapon showroom)
-- A premium skin has Premium = true, its BundleId and Rarity, and no Price.
type SkinEntry = {
	ItemId: string,
	DisplayName: string,
	SortOrder: number,
	Price: number?,
	Rarity: string?,
	BundleId: string?,
	Premium: boolean?,
	Crate: string?, -- (skin crates) its CrateConfig crate id
}
local SKINS: { [string]: SkinEntry } = {
	-- The TEST BUNDLE (BundleCatalog.TestBundle), looks in ReplicatedStorage.WeaponSkins.<id>.
	InkAK_Koi = { ItemId = "InkAK", DisplayName = "Koi", SortOrder = 1, Rarity = "Legendary", BundleId = "TestBundle", Premium = true },
	InkPistol_Koi = {
		ItemId = "InkPistol",
		DisplayName = "Koi",
		SortOrder = 1,
		Rarity = "Legendary",
		BundleId = "TestBundle",
		Premium = true,
	},
}
-- (skin crates) The crate skins, generated from CrateConfig.Skins (ids "<ItemId>_<Name>", SortOrder after the bundle
-- skins). No Price, not Premium: crates are their only source.
for _, crateSkin in CrateConfig.Skins do
	assert(SKINS[crateSkin.SkinId] == nil, "ItemCatalog: a crate skin id collides with a catalog skin: " .. crateSkin.SkinId)
	SKINS[crateSkin.SkinId] = {
		ItemId = crateSkin.ItemId,
		DisplayName = crateSkin.Name,
		SortOrder = crateSkin.SortOrder,
		Rarity = crateSkin.Rarity,
		Crate = crateSkin.CrateId,
	}
end

local HIDDEN: { [string]: boolean } = {
	SwellRoller = true,
	TidebucketSlosher = true,
	GyreSplatling = true,
}

-- A declared `Slot` ("Primary" / "Secondary" / "Utility" or 1-3) normalised, or nil.
local function normalizeSlot(value: any): LoadoutSlot?
	if value == "Primary" or value == "Secondary" or value == "Utility" then
		return value
	end
	if type(value) == "number" then
		return SLOT_BY_INDEX[value]
	end
	return nil
end

local function slotOf(id: string): LoadoutSlot?
	local weapon = (WeaponConfig.Weapons :: any)[id]
	local declared: LoadoutSlot? = if type(weapon) == "table" then normalizeSlot(weapon.Slot) else nil
	if declared == nil then
		local sub = (SubWeaponConfig.Subs :: any)[id]
		declared = if type(sub) == "table" then normalizeSlot(sub.Slot) else nil
	end
	if declared ~= nil then
		return declared
	end
	return FALLBACK_SLOTS[id]
end

local function weapon(
	id: string,
	displayName: string,
	archetype: string,
	special: string,
	unlockLevel: number,
	sortOrder: number
): CatalogItem
	return {
		Id = id,
		Kind = "Weapon",
		DisplayName = displayName,
		SortOrder = sortOrder,
		UnlockLevel = unlockLevel,
		Price = 0,
		StartOwned = unlockLevel <= 1,
		Placeholder = false,
		Hidden = HIDDEN[id] == true,
		Archetype = archetype,
		DefaultSubWeaponId = "InkGrenade", -- every weapon carries the Ink Grenade (INKWAVE 53b9aa3's Splat Bomb)
		DefaultSpecialId = special,
	}
end

local function gear(id: string, kind: ItemKind, displayName: string, sortOrder: number): CatalogItem
	return {
		Id = id,
		Kind = kind,
		DisplayName = displayName,
		SortOrder = sortOrder,
		UnlockLevel = 1,
		Price = 0,
		StartOwned = false, -- subs/specials are unlocked by level, never stored
		Placeholder = false,
		Hidden = false,
	}
end

local function cosmetic(
	id: string,
	slot: string,
	displayName: string,
	unlockLevel: number,
	price: number,
	startOwned: boolean,
	sortOrder: number
): CatalogItem
	return {
		Id = id,
		Kind = "Cosmetic",
		DisplayName = displayName,
		SortOrder = sortOrder,
		UnlockLevel = unlockLevel,
		Price = price,
		StartOwned = startOwned,
		Placeholder = true,
		Hidden = false,
		Slot = slot,
	}
end

-- (titles build) The catalog price of a title that is never sold (TitleConfig Price 0: Developer). A cosmetic priced 0
-- counts as a free level unlock in the legacy rules that InventoryService/Arsenal.owns (InventoryService:Owns) and the
-- old menus' LoadoutModel still apply, so a title is never priced 0 here. = ProgressionConfig.CurrencyMax: more coins
-- than a profile can hold.
local TITLE_NEVER_FREE = 1000000000

-- (titles build) A TitleConfig entry as a catalog cosmetic: hidden, never start-owned, granted only.
local function title(entry: TitleConfig.Entry): CatalogItem
	return {
		Id = entry.Id,
		Kind = "Cosmetic",
		DisplayName = entry.DisplayName,
		SortOrder = 100 + entry.SortOrder,
		UnlockLevel = 1,
		Price = if entry.Price > 0 then entry.Price else TITLE_NEVER_FREE,
		StartOwned = false,
		Placeholder = false,
		Hidden = true,
		Slot = TitleConfig.Slot,
		DevOnly = entry.DevOnly,
	}
end

-- Launch arsenal (GAMEPLAY.md §3). Unlock order ramps from the all-rounder to precision weapons;
-- with the INKWAVE XP curve every weapon is unlocked after roughly ten matches.
local items: { CatalogItem } = {
	weapon("InkAK", "Ink AK", "Shooter", "TidalSlam", 1, 1),
	weapon("InkPistol", "Ink Pistol", "Shooter", "InkTempest", 1, 2),
	weapon("SwellRoller", "Swell Roller", "Roller", "TidalSlam", 2, 3),
	weapon("InkBurstRifle", "Ink Burst Rifle", "Shooter", "TidalSlam", 3, 4),
	weapon("InkShotgun", "Ink Shotgun", "Shooter", "InkTempest", 4, 5),
	weapon("TidebucketSlosher", "Tidebucket Slosher", "Slosher", "TidalSlam", 5, 6),
	weapon("GyreSplatling", "Gyre Splatling", "Splatling", "InkTempest", 6, 7),
	weapon("InkSniper", "Ink Sniper", "Charger", "InkTempest", 7, 8),
	weapon("InkRPG", "Ink RPG", "Blaster", "InkTempest", 8, 9),

	gear("InkGrenade", "SubWeapon", "Ink Grenade", 1),
	gear("TidalSlam", "Special", "Tidal Slam", 1),
	gear("InkTempest", "Special", "Ink Tempest", 2),

	-- Placeholder cosmetics until the locker (Chats 18/27) defines real ones.
	cosmetic("TentacleHair", "Hair", "Tentacle Hair", 1, 0, true, 1),
	cosmetic("TopknotHair", "Hair", "Topknot", 4, 0, false, 2),
	cosmetic("BucketHat", "Hat", "Bucket Hat", 1, 800, false, 3),
	cosmetic("DiverGoggles", "Hat", "Diver Goggles", 6, 1500, false, 4),
	cosmetic("RoundEyes", "Eyes", "Round Eyes", 1, 0, true, 5),
	cosmetic("InkTee", "Outfit", "Ink Tee", 1, 0, true, 6),
	cosmetic("SquidHoodie", "Outfit", "Squid Hoodie", 3, 1200, false, 7),
	cosmetic("SurfWetsuit", "Outfit", "Surf Wetsuit", 8, 0, false, 8),
}
-- (titles build) The titles, in plan order (Developer last).
for _, entry in TitleConfig.List do
	table.insert(items, title(entry))
end

local byId: { [string]: CatalogItem } = {}
for _, item in items do
	assert(byId[item.Id] == nil, "ItemCatalog: duplicate id " .. item.Id)
	byId[item.Id] = item
end
-- (LoadoutSelect) Each weapon's and special's Rarity (RARITY above; ItemRarity ignores a misspelt tier and the spec
-- Data/ItemRarity names it).
for id, tier in RARITY do
	local item = byId[id]
	if item ~= nil then
		item.Rarity = tier
	else
		warn("ItemCatalog: RARITY names an unknown item " .. id)
	end
end

-- Wave H arsenal blocks and the (future) skins.
local starterItems: { string } = {}
local arsenalIds: { string } = {}
for id in ARSENAL do
	table.insert(arsenalIds, id)
end
table.sort(arsenalIds, function(a: string, b: string): boolean
	return ARSENAL[a].ShopOrder < ARSENAL[b].ShopOrder
end)
for _, id in arsenalIds do
	local economy = ARSENAL[id]
	local item = byId[id]
	assert(item ~= nil, "ItemCatalog: arsenal item missing from Items: " .. id)
	assert(slotOf(id) ~= nil, "ItemCatalog: no loadout slot for " .. id)
	local arsenal: ArsenalInfo = {
		Slot = slotOf(id) :: LoadoutSlot,
		Price = economy.Price,
		Value = economy.Price,
		Starter = economy.Starter,
		ShopOrder = economy.ShopOrder,
	}
	item.Arsenal = arsenal
	if economy.Starter then
		table.insert(starterItems, id)
	end
end
for id in HIDDEN do
	assert(byId[id] ~= nil and byId[id].Arsenal == nil, "ItemCatalog: a hidden weapon must exist and not be arsenal: " .. id)
end
local skins: { [string]: CatalogSkin } = {}
for skinId, entry in SKINS do
	assert(byId[skinId] == nil and skinId ~= DEFAULT_SKIN, "ItemCatalog: a skin id collides with an item id: " .. skinId)
	assert(byId[entry.ItemId] ~= nil and byId[entry.ItemId].Arsenal ~= nil, "ItemCatalog: a skin needs an arsenal item: " .. skinId)
	local premium = entry.Premium == true
	assert(not premium or entry.Price == nil, "ItemCatalog: a premium skin has no coin price: " .. skinId)
	assert(entry.Crate == nil or (not premium and entry.Price == nil), "ItemCatalog: a crate skin is neither premium nor priced: " .. skinId)
	local price = if premium then 0 else entry.Price or 0
	skins[skinId] = {
		Id = skinId,
		ItemId = entry.ItemId,
		DisplayName = entry.DisplayName,
		SortOrder = entry.SortOrder,
		Price = price,
		Value = price,
		Rarity = entry.Rarity,
		BundleId = entry.BundleId,
		Premium = premium,
		Crate = entry.Crate,
	}
end

-- The wave H starter loadout (every new profile's four loadouts; repairs fall back to it).
local starterLoadout = {
	Primary = "InkAK",
	Secondary = "InkPistol",
	Utility = "InkGrenade",
	Special = "TidalSlam",
}

local ItemCatalog = {
	-- Every item by id.
	Items = byId,
	-- The loadout every new profile starts with (and the fallback for broken loadouts). LEGACY shape
	-- (Types/Combat.Loadout); wave H loadouts use StarterLoadout.
	DefaultLoadout = {
		WeaponId = "InkAK",
		SubWeaponId = "InkGrenade",
		SpecialId = "TidalSlam",
	},
	-- Loadout slot -> item kind (LEGACY one-weapon loadout).
	LoadoutSlots = {
		WeaponId = "Weapon" :: ItemKind,
		SubWeaponId = "SubWeapon" :: ItemKind,
		SpecialId = "Special" :: ItemKind,
	},
	MaxIdLength = 64,

	-- (wave H) Catalog skins by id (weapon showroom: the TEST BUNDLE's premium Koi skins).
	Skins = skins,
	-- (wave H) The free default skin of every arsenal item ("Default": the model as authored; not an item).
	DefaultSkinId = DEFAULT_SKIN,
	-- (wave H) Arsenal item ids in shop order.
	Arsenal = arsenalIds,
	-- (wave H) Items every profile owns from its first load.
	StarterItems = starterItems,
	-- (wave H) Slot ids of a loadout in slot order (WeaponSlot 1-3), and the number of loadouts.
	SlotNames = SLOT_BY_INDEX,
	LoadoutCount = 4,
	StarterLoadout = starterLoadout,
}

-- (wave H) The catalog key of an owned copy: the skin id for a skin, else the item id. Exists counts,
-- serials and values are per key.
function ItemCatalog.KeyOf(itemId: string, skinId: string?): string
	return skinId or itemId
end

-- (wave H) Net worth value of one copy of `key` (item id or skin id); 0 for unknown, free or premium keys.
function ItemCatalog.ValueOf(key: string): number
	local skin = skins[key]
	if skin ~= nil then
		return skin.Value
	end
	local item = byId[key]
	local arsenal = if item ~= nil then item.Arsenal else nil
	return if arsenal ~= nil then arsenal.Value else 0
end

-- (wave H) The loadout slot of an arsenal item that loadouts may use (nil: hidden, special, unknown...).
function ItemCatalog.SlotOf(itemId: string): LoadoutSlot?
	local item = byId[itemId]
	if item == nil or item.Hidden or item.Arsenal == nil then
		return nil
	end
	return (item.Arsenal :: ArsenalInfo).Slot
end

-- (wave H) The default skin of an arsenal item ("Default"), or nil for anything else.
function ItemCatalog.DefaultSkinOf(itemId: string): string?
	local item = byId[itemId]
	return if item ~= nil and item.Arsenal ~= nil then DEFAULT_SKIN else nil
end

-- (wave H) The catalog skins of an item, premium ones included (`skins` defaults to ItemCatalog.Skins), by
-- SortOrder.
function ItemCatalog.SkinsOf(itemId: string, catalogSkins: { [string]: CatalogSkin }?): { string }
	local list: { CatalogSkin } = {}
	for _, skin in catalogSkins or skins do
		if skin.ItemId == itemId then
			table.insert(list, skin)
		end
	end
	table.sort(list, function(a: CatalogSkin, b: CatalogSkin): boolean
		if a.SortOrder ~= b.SortOrder then
			return a.SortOrder < b.SortOrder
		end
		return a.Id < b.Id
	end)
	local ids: { string } = {}
	for _, skin in list do
		table.insert(ids, skin.Id)
	end
	return ids
end

--[[
	(wave H) The legacy one-weapon view (Types/Combat.Loadout) of a slot loadout, for code that predates
	slots: WeaponId = Primary, SubWeaponId = Utility when it is a sub weapon (else the legacy default
	sub), SpecialId = Special.
]]
function ItemCatalog.LegacyLoadout(slots: { Primary: string, Utility: string, Special: string }): {
	WeaponId: string,
	SubWeaponId: string,
	SpecialId: string,
}
	local utility = byId[slots.Utility]
	local sub = if utility ~= nil and utility.Kind == "SubWeapon" then utility.Id else ItemCatalog.DefaultLoadout.SubWeaponId
	return { WeaponId = slots.Primary, SubWeaponId = sub, SpecialId = slots.Special }
end

-- (wave H) Every key the coin shop and inventory show (arsenal items, each followed by its skins), in order.
-- (Weapon showroom) Premium skins are left out: they are never offered for coins (CatalogKeys lists them). (Skin
-- crates) So are crate skins: crates are their only source.
function ItemCatalog.ShopKeys(): { string }
	local keys: { string } = {}
	for _, id in arsenalIds do
		table.insert(keys, id)
		for _, skinId in ItemCatalog.SkinsOf(id) do
			if not skins[skinId].Premium and skins[skinId].Crate == nil then
				table.insert(keys, skinId)
			end
		end
	end
	return keys
end

-- (weapon showroom) Every key a profile can own: arsenal items, each followed by all its skins (premium and crate
-- skins too), by SortOrder.
function ItemCatalog.CatalogKeys(): { string }
	local keys: { string } = {}
	for _, id in arsenalIds do
		table.insert(keys, id)
		for _, skinId in ItemCatalog.SkinsOf(id) do
			table.insert(keys, skinId)
		end
	end
	return keys
end

-- (weapon showroom) Whether `key` is a premium skin: Robux bundle or gift only, never sold for coins.
function ItemCatalog.IsPremium(key: string): boolean
	local skin = skins[key]
	return skin ~= nil and skin.Premium == true
end

-- (skin crates) Whether `key` is a crate skin (Shared/Config/CrateConfig): crates are its only source; never sold or free.
function ItemCatalog.IsCrateSkin(key: string): boolean
	local skin = skins[key]
	return skin ~= nil and skin.Crate ~= nil
end

return Immutable.deepFreeze(ItemCatalog)
