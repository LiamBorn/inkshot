--!strict
--[[
	InventoryModel — the Inventory screen's pure model (InkShot Inventory build, helper C1, 2026-10-13;
	reference/inventory/build/CONTRACT.md "C1", PLAN.md §2-4; the look and numbers are the preview's
	reference/inventory/preview/src/inventory.js). No instances, no clock: the binder (InventoryController.InventoryScreen)
	and the specs (Tests/Inventory/InventoryModel.spec) read it.

	Items
	  InventoryModel.items(state) -> { Item }       crates with a count (NEW first, then Value high -> low, then the
	                                                config order), then consumables with a count or a running boost
	                                                (ConsumableConfig Order)
	  InventoryModel.visible(items, tab) -> { Item }  the items a tab ("All" | "Crate" | "Consumable") shows
	  InventoryModel.setKey(items, tab) -> string   the tab + its item ids, sorted: the grid is rebuilt only when it changes
	  InventoryModel.consumables() -> Source        Shared.Config.ConsumableConfig (required lazily), else FALLBACK (the
	                                                contract's table, same icons) until the module exists
	  InventoryModel.lookOf(kind, id) -> Look       tile / card colours (the preview's CRATE_LOOK / CONSUMABLE_LOOK)
	  InventoryModel.tileName(displayName) -> string "Street Paint Crate" -> "Street Paint", "Koi Crate" stays
	Grid (design px of Panel.Grid, 1644 x 652; the preview's layout())
	  InventoryModel.layout(items, tab) -> Layout   sections, tiles and wells; "All" = one row per section, a single
	                                                kind = two rows; extra rows when a section overflows (the grid scrolls)
	Crate card / contents
	  InventoryModel.odds(crateId) -> { OddsRow }   the crate's tiers, Common first; Fill = share of the biggest tier
	  InventoryModel.contents(crateId, owned) -> Contents   tiers best first, each followed by its skins: per-skin
	                                                % = tier % / skins in the tier; OWNED + the duplicate refund
	  InventoryModel.percentText(n) -> string       "8.75%", "10%", "9.33%"
	  crateSub / contentsSub / refundText / finePrint / ownText / consumableSub / stampText / countText / commas
	Locks / clock
	  InventoryModel.openLock(count, n, busy) -> Lock   OPEN xN: NEED k MORE when count < n, OPENING while busy
	  InventoryModel.useLock(count, busy) -> Lock       USE x1: NONE LEFT at 0
	  InventoryModel.clock(seconds) -> string           "29:59", "1:05:00"
	  InventoryModel.boostLeft(item, boosts, now) -> number   whole seconds left (0 = off)
	  InventoryModel.boostStatus(item, boosts, now) -> Status?  the card's bar: text + fill (boosts only)
	v2 (2026-10-14, the Figma Inventory; reference/inventory_v2/PLAN.md)
	  InventoryModel.useCounts(item, have) -> { number }   the Use buttons: x1 / x5 / x10, or your max (no locked x10)
	  InventoryModel.slotCentre(i) / slotCell(i) / gridHeight(n) / wellCount(n)   the 6-column slot grid
	  InventoryModel.oddsList(crateId, owned) -> rows     Your Odds: skins best first, own %, "<Tier> Skin for <gun>"
	  InventoryModel.oddsHeight(n) / faceOf(tier) / Slots / OddsList / CrateIcons / Faces
	Owner: InkShot Inventory build, helper C1 (reference/inventory/build/C1/CHANGES.md).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CrateConfig = require(ReplicatedStorage.Shared.Config.CrateConfig)
local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)
local Rarity = require(ReplicatedStorage.Shared.Config.Rarity)

export type Kind = "Crate" | "Consumable"
export type Tab = "All" | "Crate" | "Consumable"

export type Look = { Top: Color3, Bottom: Color3, Rim: Color3 }

export type Item = {
	Id: string,
	Kind: Kind,
	Name: string, -- full name (card title)
	Label: string, -- tile name
	Count: number,
	New: boolean,
	Value: number, -- crates: CrateConfig Value (0 for consumables)
	Order: number,
	Icon: string?, -- consumables: the picture
	Look: Look,
	Boost: string?, -- consumables: "Xp" | "Coins" (the Boosts key)
	Minutes: number?,
	Desc: string?,
	Skins: number, -- crates: skins inside
}

export type State = {
	Crates: { [string]: number }?,
	Consumables: { [string]: number }?,
	Boosts: { [string]: number }?,
	Now: number?,
	Coins: number?,
	Gems: number?,
	OwnedSkins: { [string]: boolean }?,
	New: { [string]: boolean }?,
	Busy: boolean?,
}

export type Slot = {
	X: number, -- design px, top-left, in the grid
	Y: number,
	Col: number, -- 0-based
	Row: number, -- 0-based, within its section
	Section: number, -- 1-based
	Id: string?, -- tiles only
}

export type Section = { Kind: Kind, Label: string, Y: number, Count: number }

export type Layout = {
	Sections: { Section },
	Tiles: { Slot },
	Wells: { Slot },
	Height: number, -- design px of the grid's content (>= Grid.Height)
	Empty: boolean,
}

export type OddsRow = { Tier: string, Label: string, Percent: number, Text: string, Fill: number, Color: Color3 }

export type Row = {
	Kind: "Tier" | "Skin",
	Tier: string,
	Color: Color3,
	Height: number,
	Label: string?, -- tier rows
	Info: string?,
	Stars: number?,
	SkinId: string?, -- skin rows
	ItemId: string?,
	Name: string?,
	Sub: string?,
	Pct: string?,
	Owned: boolean?,
	OwnedText: string?,
}

export type Contents = { Rows: { Row }, Height: number, Skins: number }

export type Lock = { Locked: boolean, Need: number, Reason: string?, Text: string? }

export type Status = { Active: boolean, Text: string, Fill: number, Left: number }

export type ConsumableDef = {
	Id: string,
	Name: string,
	Kind: string,
	Boost: string?,
	Minutes: number?,
	Order: number,
	Icon: string?,
	Desc: string,
}

export type Source = { Items: { [string]: ConsumableDef }, List: { ConsumableDef }? }

local InventoryModel = {}

InventoryModel.Tabs = table.freeze({ "All", "Crate", "Consumable" } :: { Tab })

-- Panel.Grid's design pixels (the preview: PANEL 110,252 1700x688; tiles 206x232, gap 24, 7 columns, rows 262 apart).
InventoryModel.Grid = table.freeze({
	Width = 1644,
	Height = 652,
	Left = 29, -- (1700 - 7 * 206 - 6 * 24) / 2 - 28
	Top = 12,
	TileW = 206,
	TileH = 232,
	Gap = 24,
	Cols = 7,
	RowStep = 262, -- tile + 30
	SectionH = 52,
	SectionGap = 6,
})

-- Contents.List design pixels (848 x 470); rows 60 (tier) / 80 (skin), 8 px padding top and bottom.
InventoryModel.List = table.freeze({ Width = 848, Height = 470, TierH = 60, SkinH = 80, Pad = 8 })

InventoryModel.MythicColor = Color3.fromHex("#FFC93D")
InventoryModel.Gold = Color3.fromRGB(255, 209, 102)
InventoryModel.Dot = "  \u{00B7}  " -- the preview's " · " separator
InventoryModel.Times = "\u{00D7}" -- ×

local rgb = Color3.fromRGB

-- The preview's CRATE_LOOK / CONSUMABLE_LOOK: card gradient top / bottom and the rim line.
InventoryModel.Looks = table.freeze({
	Crate = table.freeze({
		KoiCrate = table.freeze({ Top = rgb(255, 96, 92), Bottom = rgb(128, 12, 32), Rim = rgb(255, 160, 150) }),
		CosmicVault = table.freeze({ Top = rgb(150, 104, 255), Bottom = rgb(36, 18, 104), Rim = rgb(255, 209, 102) }),
		NeonArcade = table.freeze({ Top = rgb(52, 214, 255), Bottom = rgb(52, 26, 150), Rim = rgb(255, 120, 230) }),
		StreetPaint = table.freeze({ Top = rgb(184, 240, 52), Bottom = rgb(40, 110, 14), Rim = rgb(236, 255, 170) }),
	} :: { [string]: Look }),
	Consumable = table.freeze({
		XpBoost = table.freeze({ Top = rgb(84, 226, 140), Bottom = rgb(12, 96, 60), Rim = rgb(190, 255, 210) }),
		CoinBoost = table.freeze({ Top = rgb(255, 206, 70), Bottom = rgb(176, 92, 8), Rim = rgb(255, 236, 170) }),
		QuestReroll = table.freeze({ Top = rgb(196, 132, 255), Bottom = rgb(70, 26, 150), Rim = rgb(230, 200, 255) }),
	} :: { [string]: Look }),
})

-- The contract's ConsumableConfig table (helper S's module wins as soon as it exists); icons uploaded 2026-10-13.
-- stylua: ignore
InventoryModel.FALLBACK = table.freeze({
	Items = table.freeze({
		XpBoost     = table.freeze({ Id = "XpBoost", Name = "2\u{00D7} XP Boost", Kind = "Boost", Boost = "Xp", Minutes = 30, Order = 1, Icon = "rbxassetid://101572024976062", Desc = "Double XP from every match you play for 30 minutes. Using another adds 30 more minutes." }),
		CoinBoost   = table.freeze({ Id = "CoinBoost", Name = "2\u{00D7} Coin Boost", Kind = "Boost", Boost = "Coins", Minutes = 30, Order = 2, Icon = "rbxassetid://76431255525009", Desc = "Double coins from every match (and every splat bonus) for 30 minutes." }),
		QuestReroll = table.freeze({ Id = "QuestReroll", Name = "Quest Reroll", Kind = "QuestReroll", Order = 3, Icon = "rbxassetid://135136708363230", Desc = "Swap one of this week's quests for a brand new one. Your progress on it resets." }),
	} :: { [string]: ConsumableDef }),
}) :: Source

------------------------------------------------------------------------------------------------
-- Small helpers
------------------------------------------------------------------------------------------------

local function count(value: any): number
	if type(value) ~= "number" or value ~= value or value == math.huge then
		return 0
	end
	return math.max(0, math.floor(value))
end
InventoryModel.count = count

-- "48250" -> "48,250"
function InventoryModel.commas(n: number): string
	local whole = math.floor(math.abs(n) + 0.5)
	local text = tostring(whole)
	local out = text
	while true do
		local replaced, k = string.gsub(out, "^(%d+)(%d%d%d)", "%1,%2")
		out = replaced
		if k == 0 then
			break
		end
	end
	return if n < 0 then "-" .. out else out
end

function InventoryModel.countText(n: number): string
	return InventoryModel.Times .. tostring(count(n))
end

-- A percentage with at most two decimals and no trailing zeros: 8.75 -> "8.75%", 10 -> "10%", 9.333 -> "9.33%".
function InventoryModel.percentText(n: number): string
	local text = string.format("%.2f", math.floor(n * 100 + 0.5) / 100)
	text = string.gsub(text, "0+$", "")
	text = string.gsub(text, "%.$", "")
	return text .. "%"
end

-- m:ss under an hour, h:mm:ss above.
function InventoryModel.clock(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	if s >= 3600 then
		return string.format("%d:%02d:%02d", s // 3600, (s % 3600) // 60, s % 60)
	end
	return string.format("%d:%02d", s // 60, s % 60)
end

function InventoryModel.tileName(displayName: string): string
	local short = string.match(displayName, "^(.-) Crate$")
	if short ~= nil and string.find(short, " ", 1, true) ~= nil then
		return short
	end
	return displayName
end

function InventoryModel.tierColor(tier: string): Color3
	local found = Rarity.Tiers[tier]
	if found ~= nil then
		return found.Color
	end
	return if tier == "Mythic" then InventoryModel.MythicColor else Rarity.Tiers.Common.Color
end

function InventoryModel.tierStars(tier: string): number
	local found = Rarity.Tiers[tier]
	if found ~= nil then
		return found.Stars
	end
	return if tier == "Mythic" then 6 else 1
end

local function gunName(itemId: string): string
	local item = (ItemCatalog.Items :: any)[itemId]
	if item ~= nil and type(item.DisplayName) == "string" then
		return item.DisplayName
	end
	return itemId
end
InventoryModel.gunName = gunName

------------------------------------------------------------------------------------------------
-- Consumables source and looks
------------------------------------------------------------------------------------------------

local cachedSource: Source? = nil

function InventoryModel.consumables(): Source
	if cachedSource ~= nil then
		return cachedSource
	end
	local shared = ReplicatedStorage:FindFirstChild("Shared")
	local config = if shared ~= nil then shared:FindFirstChild("Config") else nil
	local module = if config ~= nil then config:FindFirstChild("ConsumableConfig") else nil
	if module ~= nil and module:IsA("ModuleScript") then
		local ok, result = pcall(function(): any
			return (require :: any)(module)
		end)
		if ok and type(result) == "table" and type(result.Items) == "table" then
			cachedSource = result :: Source
			return result :: Source
		end
	end
	return InventoryModel.FALLBACK -- not cached: a late module is picked up next time
end

-- Specs: forget the cached source (or use a given one).
function InventoryModel.setSource(source: Source?)
	cachedSource = source
end

local function consumableList(source: Source): { ConsumableDef }
	local list: { ConsumableDef } = {}
	for id, def in source.Items do
		if type(def) == "table" then
			local copy = table.clone(def) :: any
			copy.Id = if type(def.Id) == "string" then def.Id else id
			table.insert(list, copy :: ConsumableDef)
		end
	end
	table.sort(list, function(a: ConsumableDef, b: ConsumableDef): boolean
		local oa, ob = tonumber(a.Order) or 99, tonumber(b.Order) or 99
		if oa ~= ob then
			return oa < ob
		end
		return a.Id < b.Id
	end)
	return list
end

function InventoryModel.lookOf(kind: Kind, id: string): Look
	local set = (InventoryModel.Looks :: any)[kind]
	local look = if set ~= nil then set[id] else nil
	if look ~= nil then
		return look
	end
	local accent = Color3.fromRGB(150, 150, 190)
	local crate = CrateConfig.ById[id]
	if crate ~= nil then
		accent = crate.Accent
	end
	return { Top = accent, Bottom = accent:Lerp(Color3.new(0, 0, 0), 0.6), Rim = accent:Lerp(Color3.new(1, 1, 1), 0.5) }
end

------------------------------------------------------------------------------------------------
-- Items
------------------------------------------------------------------------------------------------

function InventoryModel.boostUntil(boosts: { [string]: number }?, kind: string?): number
	if boosts == nil or kind == nil then
		return 0
	end
	local value = (boosts :: any)[kind]
	if type(value) ~= "number" or value ~= value or value == math.huge then
		return 0
	end
	return value
end

function InventoryModel.boostLeft(item: Item, boosts: { [string]: number }?, now: number): number
	if item.Boost == nil then
		return 0
	end
	return math.max(0, math.floor(InventoryModel.boostUntil(boosts, item.Boost) - now))
end

function InventoryModel.items(state: State): { Item }
	local crates = state.Crates or {}
	local consumables = state.Consumables or {}
	local new = state.New or {}
	local now = if type(state.Now) == "number" then state.Now else os.time()
	local out: { Item } = {}
	local crateItems: { Item } = {}
	for _, crate in CrateConfig.List do
		local n = count((crates :: any)[crate.Id])
		if n > 0 then
			table.insert(crateItems, {
				Id = crate.Id,
				Kind = "Crate",
				Name = crate.DisplayName,
				Label = InventoryModel.tileName(crate.DisplayName),
				Count = n,
				New = (new :: any)[crate.Id] == true,
				Value = crate.Value,
				Order = crate.SortOrder,
				Icon = nil,
				Look = InventoryModel.lookOf("Crate", crate.Id),
				Boost = nil,
				Minutes = nil,
				Desc = nil,
				Skins = #crate.Skins,
			})
		end
	end
	table.sort(crateItems, function(a: Item, b: Item): boolean
		if a.New ~= b.New then
			return a.New
		end
		if a.Value ~= b.Value then
			return a.Value > b.Value
		end
		return a.Order < b.Order
	end)
	for _, item in crateItems do
		table.insert(out, item)
	end
	for _, def in consumableList(InventoryModel.consumables()) do
		local n = count((consumables :: any)[def.Id])
		local boost = if def.Kind == "Boost" and type(def.Boost) == "string" then def.Boost else nil
		local running = boost ~= nil and InventoryModel.boostUntil(state.Boosts, boost) > now
		if n > 0 or running then
			table.insert(out, {
				Id = def.Id,
				Kind = "Consumable",
				Name = def.Name,
				Label = def.Name,
				Count = n,
				New = (new :: any)[def.Id] == true,
				Value = 0,
				Order = tonumber(def.Order) or 99,
				Icon = def.Icon,
				Look = InventoryModel.lookOf("Consumable", def.Id),
				Boost = boost,
				Minutes = if boost ~= nil then (tonumber(def.Minutes) or 30) else nil,
				Desc = def.Desc,
				Skins = 0,
			})
		end
	end
	return out
end

function InventoryModel.visible(items: { Item }, tab: string): { Item }
	if tab == "All" then
		return items
	end
	local out: { Item } = {}
	for _, item in items do
		if item.Kind == tab then
			table.insert(out, item)
		end
	end
	return out
end

function InventoryModel.setKey(items: { Item }, tab: string): string
	local ids: { string } = {}
	for _, item in InventoryModel.visible(items, tab) do
		table.insert(ids, item.Id)
	end
	table.sort(ids)
	return tab .. "|" .. table.concat(ids, ",")
end

-- Puts `items` in the order of `order` (ids; new ones go after, in their own order). Keeps the grid steady while a
-- NEW sticker clears.
function InventoryModel.keepOrder(items: { Item }, order: { string }): { Item }
	local rank: { [string]: number } = {}
	for i, id in order do
		rank[id] = i
	end
	local out = table.clone(items)
	local index: { [Item]: number } = {}
	for i, item in items do
		index[item] = i
	end
	table.sort(out, function(a: Item, b: Item): boolean
		local ra, rb = rank[a.Id] or (10000 + index[a]), rank[b.Id] or (10000 + index[b])
		return ra < rb
	end)
	return out
end

------------------------------------------------------------------------------------------------
-- Grid layout
------------------------------------------------------------------------------------------------

function InventoryModel.layout(items: { Item }, tab: string): Layout
	local G = InventoryModel.Grid
	local groups: { Kind } = if tab == "All" then { "Crate", "Consumable" } else { (tab :: any) :: Kind }
	local shown = InventoryModel.visible(items, tab)
	local out: Layout = { Sections = {}, Tiles = {}, Wells = {}, Height = G.Height, Empty = #shown == 0 }
	if out.Empty then
		return out
	end
	local y = G.Top
	for sectionIndex, kind in groups do
		local list: { Item } = {}
		local total = 0
		for _, item in shown do
			if item.Kind == kind then
				table.insert(list, item)
				total += item.Count
			end
		end
		table.insert(out.Sections, { Kind = kind, Label = if kind == "Crate" then "CRATES" else "CONSUMABLES", Y = y, Count = total })
		y += G.SectionH
		local rows = if tab == "All" then 1 else 2
		local slots = math.max(rows * G.Cols, math.ceil(#list / G.Cols) * G.Cols)
		for i = 0, slots - 1 do
			local col, row = i % G.Cols, i // G.Cols
			local slot: Slot = {
				X = G.Left + col * (G.TileW + G.Gap),
				Y = y + row * G.RowStep,
				Col = col,
				Row = row,
				Section = sectionIndex,
				Id = if i < #list then list[i + 1].Id else nil,
			}
			table.insert(if slot.Id ~= nil then out.Tiles else out.Wells, slot)
		end
		y += math.ceil(slots / G.Cols) * G.RowStep + G.SectionGap
	end
	out.Height = math.max(y, G.Height)
	return out
end

------------------------------------------------------------------------------------------------
-- Crate card and contents
------------------------------------------------------------------------------------------------

function InventoryModel.odds(crateId: string): { OddsRow }
	local rows: { OddsRow } = {}
	local list = CrateConfig.oddsOf(crateId)
	local top = 0
	for _, entry in list do
		top = math.max(top, entry.Percent)
	end
	for _, entry in list do
		table.insert(rows, {
			Tier = entry.Tier,
			Label = string.upper(entry.Tier),
			Percent = entry.Percent,
			Text = InventoryModel.percentText(entry.Percent),
			Fill = if top > 0 then entry.Percent / top else 0,
			Color = InventoryModel.tierColor(entry.Tier),
		})
	end
	return rows
end

function InventoryModel.refund(crateId: string): number
	return CrateConfig.refundOf(crateId)
end

function InventoryModel.contents(crateId: string, owned: { [string]: boolean }?): Contents
	local L = InventoryModel.List
	local crate = CrateConfig.ById[crateId]
	local out: Contents = { Rows = {}, Height = 2 * L.Pad, Skins = 0 }
	if crate == nil then
		return out
	end
	local refundText = "OWNED" .. InventoryModel.Dot .. "+" .. InventoryModel.commas(CrateConfig.refundOf(crateId))
	for index = #CrateConfig.Tiers, 1, -1 do
		local tier = CrateConfig.Tiers[index]
		local percent = (crate.Odds :: any)[tier]
		local skins = CrateConfig.skinsOf(crateId, tier)
		if type(percent) == "number" and percent > 0 and #skins > 0 then
			local color = InventoryModel.tierColor(tier)
			table.insert(out.Rows, {
				Kind = "Tier",
				Tier = tier,
				Color = color,
				Height = L.TierH,
				Label = string.upper(tier),
				Info = InventoryModel.percentText(percent) .. InventoryModel.Dot .. #skins .. (if #skins == 1 then " skin" else " skins"),
				Stars = InventoryModel.tierStars(tier),
			})
			out.Height += L.TierH
			for _, skin in skins do
				local has = owned ~= nil and owned[skin.SkinId] == true
				table.insert(out.Rows, {
					Kind = "Skin",
					Tier = tier,
					Color = color,
					Height = L.SkinH,
					SkinId = skin.SkinId,
					ItemId = skin.ItemId,
					Name = skin.Name,
					Sub = gunName(skin.ItemId) .. " skin",
					Pct = InventoryModel.percentText(percent / #skins),
					Owned = has,
					OwnedText = if has then refundText else nil,
				})
				out.Height += L.SkinH
				out.Skins += 1
			end
		end
	end
	return out
end

function InventoryModel.crateSub(crateId: string): string
	local crate = CrateConfig.ById[crateId]
	local n = if crate ~= nil then #crate.Skins else 0
	return n .. " SKINS INSIDE" .. InventoryModel.Dot .. "OPENS ON THE LOBBY PLATE"
end

function InventoryModel.contentsSub(crateId: string): string
	local crate = CrateConfig.ById[crateId]
	if crate == nil then
		return ""
	end
	return crate.DisplayName .. InventoryModel.Dot .. #crate.Skins .. " skins" .. InventoryModel.Dot .. "odds per crate"
end

function InventoryModel.refundText(crateId: string): string
	return "Already own the skin? +" .. InventoryModel.commas(CrateConfig.refundOf(crateId)) .. " coins"
end

function InventoryModel.finePrint(crateId: string): string
	return "A crate rolls a rarity first, then one skin of that rarity. A skin you already own pays "
		.. InventoryModel.commas(CrateConfig.refundOf(crateId))
		.. " coins instead. Odds are the same for everyone."
end

function InventoryModel.ownText(n: number): string
	return "YOU OWN " .. InventoryModel.countText(n)
end

function InventoryModel.consumableSub(item: Item): string
	return if item.Boost ~= nil then "BOOST" .. InventoryModel.Dot .. "WORKS IN EVERY MODE" else "QUEST ITEM"
end

function InventoryModel.stampText(item: Item): string
	return if item.Boost ~= nil then "ACTIVE!" else "REROLLED!"
end

InventoryModel.HintText = "Crates open on the lobby plate - everyone nearby gets to watch!"

------------------------------------------------------------------------------------------------
-- Locks, boosts
------------------------------------------------------------------------------------------------

function InventoryModel.openLock(have: number, n: number, busy: boolean?): Lock
	local owned = count(have)
	if owned < n then
		return { Locked = true, Need = n - owned, Reason = "Need", Text = "NEED " .. (n - owned) .. " MORE" }
	elseif busy == true then
		return { Locked = true, Need = 0, Reason = "Busy", Text = "OPENING" }
	end
	return { Locked = false, Need = 0, Reason = nil, Text = nil }
end

function InventoryModel.useLock(have: number, busy: boolean?): Lock
	if count(have) < 1 then
		return { Locked = true, Need = 1, Reason = "Need", Text = "NONE LEFT" }
	elseif busy == true then
		return { Locked = true, Need = 0, Reason = "Busy", Text = "WAIT" }
	end
	return { Locked = false, Need = 0, Reason = nil, Text = nil }
end

function InventoryModel.boostStatus(item: Item, boosts: { [string]: number }?, now: number): Status?
	if item.Boost == nil then
		return nil
	end
	local total = (item.Minutes or 30) * 60
	local left = InventoryModel.boostLeft(item, boosts, now)
	if left > 0 then
		return {
			Active = true,
			Text = "ACTIVE" .. InventoryModel.Dot .. InventoryModel.clock(left) .. " LEFT",
			Fill = math.clamp(left / total, 0, 1),
			Left = left,
		}
	end
	return { Active = false, Text = "LASTS " .. InventoryModel.clock(total) .. InventoryModel.Dot .. "NOT ACTIVE", Fill = 0, Left = 0 }
end

------------------------------------------------------------------------------------------------
-- v2: the Figma Inventory (2026-10-14, reference/inventory_v2/PLAN.md; binder InventoryController.InventoryScreenV2)
------------------------------------------------------------------------------------------------

-- The slot grid in Backpack.Grid design px (712 x 261: 8 px sides / 14 px top for the hover lift; the Figma slots are
-- 111 x 112, 117 x 127 apart, 6 per row; two rows show, more scroll).
InventoryModel.Slots = table.freeze({ Cols = 6, Rows = 2, PitchX = 117, PitchY = 127, X0 = 8, Y0 = 14, W = 111, H = 112, GridW = 712, GridH = 261 })
-- Your Odds: 55 px rows 62 px apart in OddsView.List (563 x 303 design px), then the fine print.
InventoryModel.OddsList = table.freeze({ Width = 563, Height = 303, RowW = 538, RowH = 55, Pitch = 62, FineGap = 6, FineH = 44 })
-- Crate pictures (D8): the Koi Crate is the Figma art; the other three are the preview's rendered crates. A crate
-- missing here gets the live 3D model in a ViewportFrame.
InventoryModel.CrateIcons = table.freeze({
	KoiCrate = "rbxassetid://84947905280829",
	StreetPaint = "rbxassetid://103799298909626",
	NeonArcade = "rbxassetid://103735045190258",
	CosmicVault = "rbxassetid://78237156454492",
})
-- Button faces baked per colour (the Figma Base face: Main gradient + its Glow / InnerLine / Shine pictures).
InventoryModel.Faces = table.freeze({
	Common = table.freeze({ Top = Color3.fromRGB(206, 210, 217), Bottom = Color3.fromRGB(117, 121, 127), Glow = "rbxassetid://109966683540813", Inner = "rbxassetid://113665502957891", Shine = "rbxassetid://72668195444332" }),
	Uncommon = table.freeze({ Top = Color3.fromRGB(162, 228, 167), Bottom = Color3.fromRGB(73, 139, 78), Glow = "rbxassetid://92749808169489", Inner = "rbxassetid://78446072146731", Shine = "rbxassetid://103298734180384" }),
	Rare = table.freeze({ Top = Color3.fromRGB(148, 193, 255), Bottom = Color3.fromRGB(58, 104, 166), Glow = "rbxassetid://136141937894447", Inner = "rbxassetid://119296475584700", Shine = "rbxassetid://108932588670147" }),
	Epic = table.freeze({ Top = Color3.fromRGB(209, 161, 255), Bottom = Color3.fromRGB(120, 72, 166), Glow = "rbxassetid://77484251001214", Inner = "rbxassetid://104766741916882", Shine = "rbxassetid://87656711600826" }),
	Legendary = table.freeze({ Top = Color3.fromRGB(240, 152, 157), Bottom = Color3.fromRGB(151, 62, 68), Glow = "rbxassetid://125027336226502", Inner = "rbxassetid://118526442022111", Shine = "rbxassetid://112215235817647" }),
	Mythic = table.freeze({ Top = Color3.fromRGB(255, 220, 129), Bottom = Color3.fromRGB(166, 131, 40), Glow = "rbxassetid://123805800044751", Inner = "rbxassetid://99137768350259", Shine = "rbxassetid://126187470962140" }),
	Grey = table.freeze({ Top = Color3.fromRGB(196, 196, 208), Bottom = Color3.fromRGB(92, 92, 112), Glow = "rbxassetid://91245490831203", Inner = "rbxassetid://95976148634319", Shine = "rbxassetid://91609978109714" }),
})

-- The Use buttons a crate card shows (the user's rule, 2026-10-14): x1, x5 and x10; when you own fewer than 10 the
-- last one is your max. x5 only shows while it isn't your max and you own at least five, so no button is ever
-- locked or doubled. Consumables: x1. Nothing when you own none.
function InventoryModel.useCounts(item: Item?, have: number): { number }
	local owned = count(have)
	if owned < 1 then
		return {}
	end
	if item ~= nil and item.Kind ~= "Crate" then
		return { 1 }
	end
	local max = math.min(owned, CrateConfig.MaxOpen or 10)
	local list = { 1 }
	if owned >= 5 and max ~= 5 then
		table.insert(list, 5)
	end
	if max > 1 then
		table.insert(list, max)
	end
	return list
end

-- Slot i's centre (1-based, in Grid design px) and the grid content's height for n slots (at least two rows).
function InventoryModel.slotCentre(index: number): (number, number)
	local S = InventoryModel.Slots
	local i = math.max(1, math.floor(index)) - 1
	local col, row = i % S.Cols, i // S.Cols
	return S.X0 + col * S.PitchX + S.W / 2, S.Y0 + row * S.PitchY + S.H / 2
end
function InventoryModel.slotCell(index: number): (number, number)
	local S = InventoryModel.Slots
	local i = math.max(1, math.floor(index)) - 1
	return i % S.Cols, i // S.Cols
end
function InventoryModel.gridHeight(n: number): number
	local S = InventoryModel.Slots
	local rows = math.max(S.Rows, math.ceil(math.max(n, 0) / S.Cols))
	return math.max(S.GridH, S.Y0 + (rows - 1) * S.PitchY + S.H + 8) -- 8 px under the last row, as in the design
end
-- Wells fill the visible rows (and the last row when the grid scrolls).
function InventoryModel.wellCount(n: number): number
	local S = InventoryModel.Slots
	local rows = math.max(S.Rows, math.ceil(math.max(n, 0) / S.Cols))
	return rows * S.Cols - math.max(n, 0)
end

-- Your Odds: every skin best first (Legendary ... Common), its own %, "<Tier> Skin for <gun>", OWNED.
export type OddsListRow = { Tier: string, Color: Color3, SkinId: string, ItemId: string, Name: string, Description: string, Pct: string, Owned: boolean }
function InventoryModel.oddsList(crateId: string, owned: { [string]: boolean }?): { OddsListRow }
	local rows: { OddsListRow } = {}
	for _, row in InventoryModel.contents(crateId, owned).Rows do
		if row.Kind == "Skin" then
			table.insert(rows, {
				Tier = row.Tier,
				Color = row.Color,
				SkinId = row.SkinId :: string,
				ItemId = row.ItemId :: string,
				Name = row.Name :: string,
				Description = row.Tier .. " Skin for " .. gunName(row.ItemId :: string),
				Pct = row.Pct :: string,
				Owned = row.Owned == true,
			})
		end
	end
	return rows
end
function InventoryModel.oddsHeight(rows: number): number
	local L = InventoryModel.OddsList
	return math.max(L.Height, rows * L.Pitch + L.FineGap + L.FineH)
end
-- The thumb face for a tier (unknown tiers look Common).
function InventoryModel.faceOf(tier: string): any
	return (InventoryModel.Faces :: any)[tier] or InventoryModel.Faces.Common
end

return table.freeze(InventoryModel)
