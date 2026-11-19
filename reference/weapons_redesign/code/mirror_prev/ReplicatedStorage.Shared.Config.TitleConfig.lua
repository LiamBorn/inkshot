--!strict
--[[
	TitleConfig — every title a player can own and wear over their head (reference/titles/PLAN.md §3, §3b, §4.1;
	reference/titles/build/CONTRACT.md §2). Pure data, deep-frozen. The look of each title is a client module
	(Client.UI.Titles.Looks.<Id>); this file only names, ranks and prices them.

	  TitleConfig.List          24 entries in plan order: Set 1 (10 standard titles), Set 2 (13 showcase titles),
	                            then Developer (developers only)
	  TitleConfig.ById          Id -> Entry
	  TitleConfig.None = ""     no title (the stored EquippedTitle and the TitleId attributes use it / nil)
	  TitleConfig.DeveloperId   "Developer"
	  TitleConfig.Slot          "Title": the ItemCatalog cosmetic slot of every title (owned in OwnedCosmetics)
	  TitleConfig.IsTitle(id)   true for a known title id

	Ownership: a title is an ItemCatalog cosmetic (Slot "Title", Hidden) owned through OwnedCosmetics; titles are never
	auto-unlocked (InventoryService/Ownership) and not sold yet (D6: the prices below are placeholders for the shop).
	The equipped title is the profile's EquippedTitle (schema v7). TitleService is the only writer of the TitleId
	attributes (Keys.PlayerAttributes / Keys.CombatantAttributes).
	Owner: titles build, helper A, 2026-10-12 (CONTRACT.md §2).
]]

local Immutable = require(script.Parent.Parent.Core.Immutable)

export type Rarity = "Common" | "Rare" | "Epic" | "Legendary" | "Mythic" | "Developer"
export type SizeClass = "Standard" | "Showcase"

export type Entry = {
	Id: string,
	DisplayName: string,
	Rarity: Rarity,
	Set: number, -- 1 = the first brief (and Developer), 2 = the showcase titles
	SizeClass: SizeClass, -- Standard (Set 1 + Developer) or Showcase (Set 2): the billboard size and LOD cap
	DevOnly: boolean, -- only TitleService.Developers may own or wear it
	SortOrder: number, -- plan order, 1..24
	Price: number, -- placeholder coins for the future shop (D6); 0 = never sold
}

-- Placeholder coin prices by rarity (D6; set for real when the shop is built).
local PRICES: { [Rarity]: number } = {
	Common = 500,
	Rare = 1500,
	Epic = 4500,
	Legendary = 10000,
	Mythic = 25000,
	Developer = 0,
}

-- { Id, DisplayName, Rarity } in plan order. Set 1: 01-10, Set 2: 11-23, then DEV.
local SET_1: { { string } } = {
	{ "FreshInk", "Fresh Ink", "Common" },
	{ "BubblegumPop", "Bubblegum Pop", "Rare" },
	{ "FrostGlint", "Frost Glint", "Rare" },
	{ "TidalWave", "Tidal Wave", "Epic" },
	{ "ToxicOoze", "Toxic Ooze", "Epic" },
	{ "Inferno", "Inferno", "Epic" },
	{ "GoldVolt", "Gold Volt", "Legendary" },
	{ "Glitch", "Glitch", "Legendary" },
	{ "HoloFoil", "Holo Foil", "Legendary" },
	{ "CosmicOrbit", "Cosmic Orbit", "Mythic" },
}

local SET_2: { { string } } = {
	{ "NebulaDrift", "Nebula Drift", "Epic" },
	{ "HighRoller", "High Roller", "Legendary" },
	{ "RoyalFireworks", "Royal Fireworks", "Epic" },
	{ "GoldRush", "Gold Rush", "Legendary" },
	{ "FangCrest", "Fang Crest", "Mythic" },
	{ "BloodMoon", "Blood Moon", "Legendary" },
	{ "Eclipse", "Eclipse", "Mythic" },
	{ "Hexfire", "Hexfire", "Epic" },
	{ "VoidShards", "Void Shards", "Legendary" },
	{ "AcidSplat", "Acid Splat", "Rare" },
	{ "SwampGas", "Swamp Gas", "Rare" },
	{ "StormVortex", "Storm Vortex", "Legendary" },
	{ "ShadowAura", "Shadow Aura", "Mythic" },
}

local DEVELOPER_ID = "Developer"

local list: { Entry } = {}
local byId: { [string]: Entry } = {}

local function add(id: string, displayName: string, rarity: Rarity, set: number, sizeClass: SizeClass, devOnly: boolean)
	assert(byId[id] == nil, "TitleConfig: duplicate id " .. id)
	local entry: Entry = {
		Id = id,
		DisplayName = displayName,
		Rarity = rarity,
		Set = set,
		SizeClass = sizeClass,
		DevOnly = devOnly,
		SortOrder = #list + 1,
		Price = PRICES[rarity],
	}
	table.insert(list, entry)
	byId[id] = entry
end

for _, row in SET_1 do
	add(row[1], row[2], row[3] :: Rarity, 1, "Standard", false)
end
for _, row in SET_2 do
	add(row[1], row[2], row[3] :: Rarity, 2, "Showcase", false)
end
add(DEVELOPER_ID, "Developer", "Developer", 1, "Standard", true)

local TitleConfig = {
	List = list,
	ById = byId,
	None = "",
	DeveloperId = DEVELOPER_ID,
	Slot = "Title",
	Prices = PRICES,
}

-- True for a known title id (anything else, "" included, is false).
function TitleConfig.IsTitle(id: any): boolean
	return type(id) == "string" and byId[id] ~= nil
end

return Immutable.deepFreeze(TitleConfig)
