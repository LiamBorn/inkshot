--!strict
--[[
	ItemRarity — the rarity of every weapon and ability (LoadoutSelect build, session ls-rarity, 2026-10-17;
	reference/loadout_select/PLAN.md §6 + D5 A / D6 A, build/CONTRACT.md "Rarity", record build/rarity/CHANGES.md).
	Pure data for the client screens and the specs.

	A tier comes from the item's `Rarity` field in Shared/Config/ItemCatalog (its RARITY table: change a tier there and
	every screen follows), else the coin-price rule below for an arsenal item without one, else Common. The looks are the
	user's Figma "Rarities" gradients (Splatoon UI › InkShot › LoadoutSelect, 1015:297), the same values as the match
	HUD's GunSlots.WeaponName.<Tier> gradients. Skins keep Shared/Config/Rarity's colours (D6 A).

	Read by EquipController.EquipViewV2.Tiers, LobbyController.LoadoutModel.Tiers / tierOf and
	UIController.MatchHud.Screens.GameplayHUDNew.tierOf (each keeps a copy of the 2026-10-17 tiers for when this module
	can't be required) and by the LoadoutSelect view (EquipController.EquipViewV3).

	  ItemRarity.Order                     { "Common", "Uncommon", "Rare", "Epic", "Legendary" }
	  ItemRarity.of(id?) -> Tier           the item's Rarity field (a catalog skin id: the skin's own Rarity), else the
	                                       price rule for an arsenal item, else "Common" (nil, "" and unknown ids too)
	  ItemRarity.ofItem(item?) -> Tier     the same for a catalog item record (Rarity field, arsenal price, Common)
	  ItemRarity.Tiers[itemId] -> Tier     of(id) for every arsenal weapon, every special and any item with a Rarity field
	  ItemRarity.PriceTiers                { { Below, Tier } }: the first step whose Below exceeds the coin price, else
	                                       Legendary (free Common, < 2,000 Uncommon, < 3,000 Rare, < 3,500 Epic)
	  ItemRarity.byPrice(coins) -> Tier    that rule
	  ItemRarity.isTier(value) -> boolean  whether value is one of Order
	  ItemRarity.rank(tier?) -> 1..5       its place in Order (unknown: 1)
	  ItemRarity.Gradient[tier]            ColorSequence: the name's three stops, left -> middle -> right (UIGradient
	                                       Rotation 0, keypoints 0 / 0.5 / 1)
	  ItemRarity.BarGradient[tier]         ColorSequence: the blurred bar under the name (Common's ends are white)
	  ItemRarity.Color[tier]               Color3: one ink per tier (a pick's landing splat and drips, PLAN D8 A; the
	                                       preview mock-up's colours)
]]

local ItemCatalog = require(script.Parent.ItemCatalog)

export type Tier = "Common" | "Uncommon" | "Rare" | "Epic" | "Legendary"

local ITEMS: { [string]: any } = ItemCatalog.Items :: any
local SKINS: { [string]: any } = (ItemCatalog :: any).Skins or {}

local ItemRarity = {}

ItemRarity.Order = table.freeze({ "Common", "Uncommon", "Rare", "Epic", "Legendary" } :: { Tier })

-- The price rule (Equip v2's shop-price tiers): free, 1,500, 2,000, 3,000 and 3,500 coins land on the five tiers.
ItemRarity.PriceTiers = table.freeze({
	table.freeze({ Below = 1, Tier = "Common" :: Tier }),
	table.freeze({ Below = 2000, Tier = "Uncommon" :: Tier }),
	table.freeze({ Below = 3000, Tier = "Rare" :: Tier }),
	table.freeze({ Below = 3500, Tier = "Epic" :: Tier }),
})

-- left, middle, right ("RRGGBB")
local function stops(left: string, middle: string, right: string): ColorSequence
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromHex(left)),
		ColorSequenceKeypoint.new(0.5, Color3.fromHex(middle)),
		ColorSequenceKeypoint.new(1, Color3.fromHex(right)),
	})
end

-- The Figma Rarities stack: bright, deep, bright.
ItemRarity.Gradient = table.freeze({
	Common = stops("FFFFFF", "9C9C9C", "E0E0E0"),
	Uncommon = stops("70FF91", "00BC2C", "70FF91"),
	Rare = stops("6EFFF3", "0095FF", "6EFFF3"),
	Epic = stops("FF00EE", "9900FF", "FF00EE"),
	Legendary = stops("FFEA00", "FF8000", "FFEA00"),
} :: { [string]: ColorSequence })

-- The bar under the name: the same stops, except Common's ends are white.
ItemRarity.BarGradient = table.freeze({
	Common = stops("FFFFFF", "9C9C9C", "FFFFFF"),
	Uncommon = stops("70FF91", "00BC2C", "70FF91"),
	Rare = stops("6EFFF3", "0095FF", "6EFFF3"),
	Epic = stops("FF00EE", "9900FF", "FF00EE"),
	Legendary = stops("FFEA00", "FF8000", "FFEA00"),
} :: { [string]: ColorSequence })

ItemRarity.Color = table.freeze({
	Common = Color3.fromRGB(222, 226, 234),
	Uncommon = Color3.fromRGB(62, 232, 102),
	Rare = Color3.fromRGB(44, 170, 255),
	Epic = Color3.fromRGB(196, 40, 255),
	Legendary = Color3.fromRGB(255, 176, 0),
} :: { [string]: Color3 })

function ItemRarity.isTier(value: any): boolean
	return type(value) == "string" and table.find(ItemRarity.Order, value :: any) ~= nil
end

function ItemRarity.rank(tier: string?): number
	return if tier ~= nil then table.find(ItemRarity.Order, tier :: any) or 1 else 1
end

function ItemRarity.byPrice(coins: number): Tier
	for _, step in ItemRarity.PriceTiers do
		if coins < step.Below then
			return step.Tier
		end
	end
	return "Legendary"
end

-- A catalog item record's tier: its Rarity field, else its arsenal coin price's tier, else Common.
function ItemRarity.ofItem(item: any): Tier
	if type(item) ~= "table" then
		return "Common"
	end
	if ItemRarity.isTier(item.Rarity) then
		return item.Rarity
	end
	local arsenal = item.Arsenal
	if type(arsenal) == "table" and type(arsenal.Price) == "number" then
		return ItemRarity.byPrice(arsenal.Price)
	end
	return "Common"
end

function ItemRarity.of(id: string?): Tier
	if type(id) ~= "string" or id == "" then
		return "Common"
	end
	local item = ITEMS[id]
	if type(item) == "table" then
		return ItemRarity.ofItem(item)
	end
	local skin = SKINS[id]
	if type(skin) == "table" and ItemRarity.isTier(skin.Rarity) then
		return skin.Rarity
	end
	return "Common"
end

-- Every arsenal weapon, special and item with a Rarity field -> its tier (the three readers' tables are built from it).
local tiers: { [string]: Tier } = {}
for id, item in ITEMS do
	if ItemRarity.isTier(item.Rarity) or item.Arsenal ~= nil or item.Kind == "Special" then
		tiers[id] = ItemRarity.of(id)
	end
end
ItemRarity.Tiers = table.freeze(tiers)

return table.freeze(ItemRarity)
