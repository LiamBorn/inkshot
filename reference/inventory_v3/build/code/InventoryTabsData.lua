--!strict
--[[
	InventoryController.InventoryTabsData — what each tab of the INVENTORY "Tabs" look lists (INVENTORY tabs build,
	2026-11-17; reference/inventory_v3/PLAN.md §4 and §8 D4–D8, D12, D14–D16, D20, D27, D28; the user's Figma frame
	NewInkShot 2214:1093). Pure: no instances, no yields; the binder InventoryScreenTabs calls it on every state.

	  InventoryTabsData.Tabs                 { "All", "Crates", "Effects", "Emotes", "NameTag" } (the bar's order)
	  InventoryTabsData.Labels               { "ALL", "CRATES", "EFFECTS", "EMOTES", "NAME TAG" } (the user's words, 11-17)
	  InventoryTabsData.cards(state, tab) -> { TabCard }   the tab's cards in order (owned, then locked; never empty slots)
	  InventoryTabsData.defaultKey(cards, tab) -> string?  the card a tab opens on (its equipped one; else the first)
	  InventoryTabsData.slots(n, phone?) -> number          cards + empty slots: fill the last row of 3, never under 2 rows
	  InventoryTabsData.find(cards, key) -> (index?, TabCard?)
	  InventoryTabsData.actionOf(card) -> "OPEN" | "USE" | "EQUIP" | "UNEQUIP" | nil   (nil = no button: locked, emotes,
	                                         effects — their systems don't exist yet, D15; "hide what can't be used")
	What each tab holds (D4 / D5 / D15 / D16 / D27):
	  ALL      everything you own in the Pages order (InventoryModel.pagesCards: crates by value, boosts, skins newest first,
	           titles best rarity first), then the six emotes and GOO BURST; nothing locked
	  CRATES   the crates, then the boosts (D27: both are things you spend); crates / boosts you have none of don't show (D28)
	  EFFECTS  GOO BURST (today's death burst, everyone's, worn; the EFFECTS system is its own plan, D15)
	  EMOTES   the six match emotes (EmoteConfig: everyone owns them; owning / locking / equipping emotes is its own plan,
	           D15; "DEFAULT DANCE" in the frame = Dance, D20). No check, no button; the stage plays the one you pick
	  NAME TAG your titles (best rarity first), then the titles with an in-game source you don't own yet, locked, with
	           where they come from (D8: Fresh Ink = Missions tier 10, Tidal Wave = tier 16; rarest first)
	Card keys follow InventoryModel.pagesKey ("Crate:<id>", "Use:<id>", "Skin:<SkinId>", "Title:<id>") plus
	"Emote:<Name>" and "Effect:<Id>".
	Owner: INVENTORY tabs build (2026-11-17).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local IC = script.Parent
local InventoryModel = require(IC.InventoryModel) :: any
local CrateConfig = require(ReplicatedStorage.Shared.Config.CrateConfig) :: any
local TitleConfig = require(ReplicatedStorage.Shared.Config.TitleConfig) :: any

local EmoteConfig: any = nil
do
	local ok, module = pcall(function(): any
		return require(ReplicatedStorage.Shared.Config.EmoteConfig)
	end)
	if ok then
		EmoteConfig = module
	end
end

export type TabCard = {
	Key: string,
	Kind: string, -- "Crate" | "Use" | "Skin" | "Title" | "Emote" | "Effect"
	Id: string,
	Name: string, -- shown upper case (Luckiest Guy has capitals only)
	Desc: string, -- the item info's line
	Count: number,
	ShowCount: boolean, -- the green count splat (D12: crates, boosts, skins, titles; none on emotes, effects, locked)
	Rarity: string, -- the card: Common | Uncommon | Rare | Epic | Legendary
	RarityText: string,
	Owned: boolean,
	Equipped: boolean,
	New: boolean,
	SeenKey: string?,
	Icon: string?, -- crates / boosts: the picture
	ItemId: string?, -- skins: the gun
	SkinId: string?,
	GunName: string?,
	Toast: string?, -- boosts: the USE toast
}

local InventoryTabsData = {}

InventoryTabsData.Tabs = table.freeze({ "All", "Crates", "Effects", "Emotes", "NameTag" })
InventoryTabsData.Labels = table.freeze({ "ALL", "CRATES", "EFFECTS", "EMOTES", "NAME TAG" })
InventoryTabsData.Cols = 3
InventoryTabsData.MinRows = 2

-- emotes: the user's frame keeps "the classic" for Dance; the others read as what they are
-- stylua: ignore
InventoryTabsData.EmoteLines = table.freeze({
	Wave = "A match emote", Cheer = "A match emote", Dance = "the classic", Point = "A match emote",
	Laugh = "A match emote", Salute = "A match emote",
})
InventoryTabsData.EmoteDefault = "Dance" -- the EMOTES tab opens on it (the frame's selected card, D20)
-- effects: one, today's (D15)
InventoryTabsData.Effects = table.freeze({
	table.freeze({ Id = "GooBurst", Name = "GOO BURST", Desc = "Your splats burst into ink", Rarity = "Common" }),
})
-- the titles you can earn in game (D8), rarest first when locked
InventoryTabsData.TitleSources = table.freeze({
	TidalWave = "A Missions reward (tier 16)",
	FreshInk = "A Missions reward (tier 10)",
})
InventoryTabsData.TitleSourceOrder = table.freeze({ "TidalWave", "FreshInk" })

local function upper(s: any): string
	return string.upper(if type(s) == "string" then s else "")
end

local function crateDesc(crateId: string): string
	local n = 0
	local ok = pcall(function()
		for _, tier in InventoryModel.FinalTierOrder do
			n += #CrateConfig.skinsOf(crateId, tier)
		end
	end)
	if ok and n > 0 then
		return n .. " weapon skins inside"
	end
	return "Weapon skin crate"
end

local function useDesc(pc: any): string
	local ok, lines = pcall(InventoryModel.finalDesc, { Id = pc.Id, Kind = "Consumable", Count = pc.Count })
	if ok and type(lines) == "table" and type(lines[1]) == "string" and lines[1] ~= "" then
		return lines[1] .. (if type(lines[2]) == "string" and lines[2] ~= "" then " · " .. lines[2] else "")
	end
	return if type(pc.Subtitle) == "string" then pc.Subtitle else ""
end

local function fromPage(pc: any): TabCard
	local kind = pc.Kind
	local desc = ""
	if kind == "Crate" then
		desc = crateDesc(pc.Id)
	elseif kind == "Use" then
		desc = useDesc(pc)
	elseif kind == "Skin" then
		desc = (if type(pc.GunName) == "string" then pc.GunName else "Weapon") .. " skin"
	elseif kind == "Title" then
		desc = (if type(pc.RarityText) == "string" then pc.RarityText else "Common") .. " title"
	end
	return {
		Key = pc.Key,
		Kind = kind,
		Id = pc.Id,
		Name = upper(pc.Name),
		Desc = desc,
		Count = if type(pc.Count) == "number" then pc.Count else 1,
		ShowCount = true,
		Rarity = if type(pc.Rarity) == "string" then pc.Rarity else "Common",
		RarityText = if type(pc.RarityText) == "string" then pc.RarityText else "Common",
		Owned = true,
		Equipped = pc.Equipped == true,
		New = pc.New == true,
		SeenKey = pc.SeenKey,
		Icon = pc.Icon,
		ItemId = pc.ItemId,
		SkinId = pc.SkinId,
		GunName = pc.GunName,
		Toast = if kind == "Use" then upper(pc.Name) .. " ON" else nil,
	}
end

local function emoteCards(): { TabCard }
	local out: { TabCard } = {}
	local list = if EmoteConfig ~= nil and type(EmoteConfig.Emotes) == "table" then EmoteConfig.Emotes else {}
	for _, e in list do
		local name = if type(e) == "table" and type(e.Name) == "string" then e.Name else nil
		if name ~= nil then
			table.insert(out, {
				Key = "Emote:" .. name, Kind = "Emote", Id = name, Name = upper(name),
				Desc = InventoryTabsData.EmoteLines[name] or "A match emote", Count = 1, ShowCount = false,
				Rarity = "Common", RarityText = "Common", Owned = true, Equipped = false, New = false,
			})
		end
	end
	return out
end

local function effectCards(): { TabCard }
	local out: { TabCard } = {}
	for _, e in InventoryTabsData.Effects do
		table.insert(out, {
			Key = "Effect:" .. e.Id, Kind = "Effect", Id = e.Id, Name = e.Name, Desc = e.Desc, Count = 1, ShowCount = false,
			Rarity = e.Rarity, RarityText = e.Rarity, Owned = true, Equipped = true, New = false,
		})
	end
	return out
end

local function lockedTitles(owned: { [string]: any }?): { TabCard }
	local out: { TabCard } = {}
	for _, id in InventoryTabsData.TitleSourceOrder do
		local entry = TitleConfig.ById[id]
		if entry ~= nil and not (owned ~= nil and owned[id] == true) then
			local cardRarity = if entry.Rarity == "Mythic" or entry.Rarity == "Developer" then "Legendary" else entry.Rarity
			table.insert(out, {
				Key = InventoryModel.pagesKey("Title", id), Kind = "Title", Id = id, Name = upper(entry.DisplayName),
				Desc = InventoryTabsData.TitleSources[id], Count = 0, ShowCount = false, Rarity = cardRarity,
				RarityText = entry.Rarity, Owned = false, Equipped = false, New = false,
			})
		end
	end
	return out
end

-- the tab's cards in order; state = Flow.State (nil-safe)
function InventoryTabsData.cards(state: any, tab: string): { TabCard }
	local pages: { any } = {}
	if type(state) == "table" then
		local ok, result = pcall(InventoryModel.pagesCards, state)
		if ok and type(result) == "table" then
			pages = result
		end
	end
	local out: { TabCard } = {}
	if tab == "All" then
		for _, pc in pages do
			table.insert(out, fromPage(pc))
		end
		for _, c in emoteCards() do
			table.insert(out, c)
		end
		for _, c in effectCards() do
			table.insert(out, c)
		end
	elseif tab == "Crates" then
		for _, pc in pages do
			if pc.Kind == "Crate" or pc.Kind == "Use" then
				table.insert(out, fromPage(pc))
			end
		end
	elseif tab == "Effects" then
		out = effectCards()
	elseif tab == "Emotes" then
		out = emoteCards()
	elseif tab == "NameTag" then
		for _, pc in pages do
			if pc.Kind == "Title" then
				table.insert(out, fromPage(pc))
			end
		end
		local owned = if type(state) == "table" and type(state.Titles) == "table" then state.Titles else nil
		for _, c in lockedTitles(owned) do
			table.insert(out, c)
		end
	end
	return out
end

function InventoryTabsData.find(cards: { TabCard }, key: string?): (number?, TabCard?)
	if key == nil then
		return nil, nil
	end
	for i, c in cards do
		if c.Key == key then
			return i, c
		end
	end
	return nil, nil
end

-- the card a tab opens on: the equipped one on EFFECTS / NAME TAG, Dance on EMOTES, else the first
function InventoryTabsData.defaultKey(cards: { TabCard }, tab: string): string?
	if tab == "Emotes" then
		local _, c = InventoryTabsData.find(cards, "Emote:" .. InventoryTabsData.EmoteDefault)
		if c ~= nil then
			return c.Key
		end
	elseif tab == "NameTag" or tab == "Effects" then
		for _, c in cards do
			if c.Equipped then
				return c.Key
			end
		end
	end
	return if cards[1] ~= nil then cards[1].Key else nil
end

-- cards + empty slots (D6): fill the last row of 3, never fewer than two rows
function InventoryTabsData.slots(n: number): number
	local cols = InventoryTabsData.Cols
	return math.max(cols * InventoryTabsData.MinRows, math.ceil(math.max(n, 0) / cols) * cols)
end

function InventoryTabsData.actionOf(card: TabCard?): string?
	if card == nil or not card.Owned then
		return nil
	end
	if card.Kind == "Crate" then
		return if card.Count > 0 then "OPEN" else nil
	elseif card.Kind == "Use" then
		return if card.Count > 0 then "USE" else nil
	elseif card.Kind == "Skin" or card.Kind == "Title" then
		return if card.Equipped then "UNEQUIP" else "EQUIP"
	end
	return nil -- emotes / effects: no system to equip with yet (D15)
end

return table.freeze(InventoryTabsData)
