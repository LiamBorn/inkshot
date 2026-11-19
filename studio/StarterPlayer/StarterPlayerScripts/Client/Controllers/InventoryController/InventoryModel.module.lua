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
	Min (2026-10-29, Lobby Minimal; reference/lobby_minimal/build/inventory/CHANGES.md)
	  MinLayout (desktop / phone boxes), minTab / minTotal / minHasNew / minTabText, minTiers, minSkins, minButtons,
	  minStatus, minMeta, minPanelMeta, minWhere, minQuests, minCells, minButtonRow, minBoostCap, minFine / minListFine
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
-- (2026-11-13, audit Modular client_ui_meta#34) each crate's Icon in CrateConfig (one owner)
InventoryModel.CrateIcons = (function(): { [string]: string }
	local out: { [string]: string } = {}
	for _, crate in CrateConfig.List do
		if type((crate :: any).Icon) == "string" then
			out[crate.Id] = (crate :: any).Icon
		end
	end
	return table.freeze(out)
end)()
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

------------------------------------------------------------------------------------------------
-- Min: the Lobby Minimal Inventory (2026-10-29; plan reference/lobby_minimal/screens/inventory/NOTES.md, decisions
-- I1-I13 all on their recommendation; binder InventoryController.InventoryScreenMin; record
-- reference/lobby_minimal/build/inventory/CHANGES.md). Two panes: the tab's owned items left, the selected item's
-- panel right. Nothing above this section changed.
------------------------------------------------------------------------------------------------

InventoryModel.MinTabs = table.freeze({ "Crate", "Consumable" } :: { Kind })
InventoryModel.MinTabTitle = table.freeze({ Crate = "Crates", Consumable = "Consumables" })
InventoryModel.MinSep = " \u{00B7} " -- " · "
InventoryModel.MinDash = "\u{2014}" -- "—"

-- Boxes in design px { x, y, w, h }. Desktop = the shell's Content (1792 x 832), Phone = its phone Content
-- (983 x 411). Card / Main / List / Picker / Foot boxes are inside their own parent (card, panel). nil = not shown.
local function box(x: number, y: number, w: number, h: number): { number }
	return table.freeze({ x, y, w, h })
end
InventoryModel.MinLayout = table.freeze({
	Desktop = table.freeze({
		Grid = box(0, 0, 1112, 832), Cols = 3, CardW = 360, CardH = 328, Gap = 16,
		Panel = box(1144, 0, 648, 832), Pad = 24,
		Empty = box(0, 300, 1792, 160),
		Card = table.freeze({ Picture = box(24, 24, 312, 200), New = box(16, 16, 54, 26), NewSize = 13,
			Name = box(24, 244, 236, 28), Count = box(260, 242, 76, 32), Meta = box(24, 280, 312, 22), MetaSize = 15,
			NameSize = 22 }),
		Main = table.freeze({ Picture = box(24, 24, 600, 220), Name = box(24, 260, 460, 34), Count = box(484, 258, 140, 36),
			Meta = box(24, 300, 600, 22), MetaSize = 15, Divider = box(24, 336, 600, 1), Label = box(24, 356, 300, 18),
			LabelSize = 13, Link = box(430, 346, 206, 40), LinkSize = 16, Rows = box(24, 392, 600, 44), Skins = true,
			Fine = box(24, 628, 600, 40), Desc = box(24, 388, 600, 80), DescSize = 18, Status = box(24, 476, 600, 84),
			Stack = box(24, 576, 600, 20), StatusSize = 13, LineSize = 15 }),
		List = table.freeze({ Back = box(12, 20, 112, 40), Title = box(24, 72, 600, 30), Sub = box(24, 104, 600, 20),
			Scroll = box(24, 144, 600, 556), RowH = 56, SmallSize = 15, ChipSize = 13, ChipW = 70 }),
		Picker = table.freeze({ Back = box(12, 20, 124, 40), Title = box(24, 72, 600, 30), Sub = box(24, 104, 600, 20),
			Quests = box(24, 152, 600, 240), RowH = 72, RowGap = 12, ProgressSize = 16 }),
		TabH = 48, BackSize = 16,
		Foot = table.freeze({ Where = box(24, 716, 600, 24), Buttons = box(24, 752, 600, 56), Gap = 12 }),
		Toast = table.freeze({ Bottom = 112 }),
	}),
	Phone = table.freeze({
		Grid = box(0, 0, 524, 411), Cols = 2, CardW = 256, CardH = 196, Gap = 12,
		Panel = box(540, 0, 443, 411), Pad = 20,
		Empty = box(0, 120, 983, 160),
		Card = table.freeze({ Picture = box(16, 12, 224, 104), New = box(10, 10, 64, 30), NewSize = 17,
			Name = box(16, 124, 170, 28), Count = box(186, 122, 54, 32), Meta = box(16, 158, 224, 24), MetaSize = 18,
			NameSize = 22 }),
		Main = table.freeze({ Picture = nil, Name = box(20, 16, 290, 34), Count = box(303, 14, 120, 36),
			Meta = box(20, 54, 403, 24), MetaSize = 18, Divider = box(20, 88, 403, 1), Label = box(20, 102, 240, 24),
			LabelSize = 17, Link = box(283, 86, 160, 56), LinkSize = 17, Rows = box(20, 142, 403, 34), Skins = false,
			Fine = nil, Desc = box(20, 132, 403, 78), DescSize = 18, Status = box(20, 220, 403, 76), Stack = nil,
			StatusSize = 17, LineSize = 17 }),
		List = table.freeze({ Back = box(8, 4, 124, 56), Title = nil, Sub = nil, Scroll = box(20, 66, 403, 258), RowH = 56,
			SmallSize = 17, ChipSize = 17, ChipW = 84 }),
		Picker = table.freeze({ Back = box(8, 4, 134, 56), Title = box(20, 64, 403, 28), Sub = nil,
			Quests = box(20, 98, 403, 184), RowH = 56, RowGap = 8, ProgressSize = 17 }),
		TabH = 56, BackSize = 17,
		Foot = table.freeze({ Where = nil, Buttons = box(20, 335, 403, 56), Gap = 10 }),
		Toast = table.freeze({ Bottom = 24 }),
	}),
})

-- The tab's items in the live order (NEW first, crates by value, then consumables).
function InventoryModel.minTab(items: { Item }, kind: Kind): { Item }
	local out: { Item } = {}
	for _, item in items do
		if item.Kind == kind then
			table.insert(out, item)
		end
	end
	return out
end

-- A tab's total (every owned crate / consumable) and whether it holds a NEW item.
function InventoryModel.minTotal(items: { Item }, kind: Kind): number
	local total = 0
	for _, item in items do
		if item.Kind == kind then
			total += count(item.Count)
		end
	end
	return total
end
function InventoryModel.minHasNew(items: { Item }, kind: Kind): boolean
	for _, item in items do
		if item.Kind == kind and item.New then
			return true
		end
	end
	return false
end

-- The tab label (RichText): "Crates 23" with the number in T3, plus an accent dot while the tab holds NEW items.
function InventoryModel.minTabText(kind: Kind, total: number, new: boolean): string
	local title = (InventoryModel.MinTabTitle :: any)[kind] or kind
	return title .. ' <font color="#6B7080">' .. tostring(count(total)) .. "</font>"
		.. (if new then ' <font color="#C5F23A">\u{2022}</font>' else "")
end

-- Odds by rarity, best first (I3): { Tier, Percent, Text "6%", Skins }; tiers without odds or skins are left out.
export type MinTier = { Tier: string, Percent: number, Text: string, Skins: number }
function InventoryModel.minTiers(crateId: string): { MinTier }
	local out: { MinTier } = {}
	local crate = CrateConfig.ById[crateId]
	if crate == nil then
		return out
	end
	for index = #CrateConfig.Tiers, 1, -1 do
		local tier = CrateConfig.Tiers[index]
		local percent = (crate.Odds :: any)[tier]
		local skins = CrateConfig.skinsOf(crateId, tier)
		if type(percent) == "number" and percent > 0 and #skins > 0 then
			table.insert(out, { Tier = tier, Percent = percent, Text = InventoryModel.percentText(percent), Skins = #skins })
		end
	end
	return out
end

-- Every skin, best first, with its own chance (I3 "See all"): { Tier, SkinId, ItemId, Name, Gun, Pct, Owned }.
export type MinSkin = { Tier: string, SkinId: string, ItemId: string, Name: string, Gun: string, Pct: string, Owned: boolean }
function InventoryModel.minSkins(crateId: string, owned: { [string]: boolean }?): { MinSkin }
	local out: { MinSkin } = {}
	for _, row in InventoryModel.contents(crateId, owned).Rows do
		if row.Kind == "Skin" then
			table.insert(out, {
				Tier = row.Tier,
				SkinId = row.SkinId :: string,
				ItemId = row.ItemId :: string,
				Name = row.Name :: string,
				Gun = gunName(row.ItemId :: string),
				Pct = row.Pct :: string,
				Owned = row.Owned == true,
			})
		end
	end
	return out
end

function InventoryModel.minSkinsLabel(crateId: string, phone: boolean?): string
	if phone then
		return "All skins"
	end
	local crate = CrateConfig.ById[crateId]
	local n = if crate ~= nil then #crate.Skins else 0
	return "See all " .. n .. " skins"
end

-- Text lines.
function InventoryModel.minFine(): string
	return "Each crate rolls a rarity first, then one skin of that rarity at even odds. Odds are the same for everyone."
end
function InventoryModel.minListFine(crateId: string): string
	return "Duplicates pay " .. InventoryModel.commas(CrateConfig.refundOf(crateId))
		.. " coins. A crate rolls a rarity first, then one skin of that rarity at even odds."
end
function InventoryModel.minPanelMeta(item: Item, phone: boolean?): string
	if item.Kind == "Crate" then
		return item.Skins .. " skins" .. InventoryModel.MinSep .. "duplicates pay "
			.. InventoryModel.commas(CrateConfig.refundOf(item.Id)) .. (if phone then "" else " coins")
	end
	return if item.Boost ~= nil then "Boost" .. InventoryModel.MinSep .. "works in every mode" else "Quest item"
end

-- The boost cap in seconds (ConsumableConfig.MaxBoostMinutes, 600 min).
function InventoryModel.minBoostCap(): number
	local source: any = InventoryModel.consumables()
	local minutes = if type(source.MaxBoostMinutes) == "number" then source.MaxBoostMinutes else 600
	return minutes * 60
end

-- A card's meta line: (text, accent?). Boosts that run read "Active · 29:55" in the accent colour.
function InventoryModel.minMeta(item: Item, boosts: { [string]: number }?, now: number): (string, boolean)
	if item.Kind == "Crate" then
		return item.Skins .. " skins", false
	end
	if item.Boost ~= nil then
		local left = InventoryModel.boostLeft(item, boosts, now)
		if left > 0 then
			return "Active" .. InventoryModel.MinSep .. InventoryModel.clock(left), true
		end
		return "Boost" .. InventoryModel.MinSep .. (item.Minutes or 30) .. " min", false
	end
	return "Quest item", false
end

-- The panel's status box for a boost (nil for anything else).
export type MinStatus = { Active: boolean, Label: string, Line: string, Time: string, Fill: number }
function InventoryModel.minStatus(item: Item, boosts: { [string]: number }?, now: number): MinStatus?
	if item.Boost == nil then
		return nil
	end
	local total = (item.Minutes or 30) * 60
	local left = InventoryModel.boostLeft(item, boosts, now)
	if left > 0 then
		return {
			Active = true,
			Label = "ACTIVE",
			Line = (if item.Boost == "Xp" then "2\u{00D7} XP" else "2\u{00D7} coins") .. " from every match",
			Time = InventoryModel.clock(left),
			Fill = math.clamp(left / total, 0, 1),
		}
	end
	return {
		Active = false,
		Label = "NOT ACTIVE",
		Line = "Lasts " .. InventoryModel.clock(total) .. " once you use it",
		Time = InventoryModel.clock(total),
		Fill = 0,
	}
end

-- The panel's bottom buttons: { Count, Text, Kind ("Primary" | "Disabled"), Action ("Open" | "Use" | "Pick") }.
-- Crates: Open x1 / x5 / x10, your max under 10 (useCounts, the user's 10-14 rule; I4 "Open"); disabled while an
-- opening runs (I5). Boosts: "Use", "Add 30 min" while it runs, "Maxed (10 h)" at the cap (I7). Quest Reroll:
-- "Choose a quest" (I6); the binder's picker then turns it into "Reroll".
export type MinButton = { Count: number, Text: string, Kind: string, Action: string }
function InventoryModel.minButtons(item: Item?, have: number, boosts: { [string]: number }?, now: number, busy: boolean?): { MinButton }
	local out: { MinButton } = {}
	if item == nil then
		return out
	end
	if item.Kind == "Crate" then
		for _, n in InventoryModel.useCounts(item, have) do
			table.insert(out, {
				Count = n,
				Text = "Open " .. InventoryModel.Times .. n,
				Kind = if busy then "Disabled" else "Primary",
				Action = "Open",
			})
		end
		return out
	end
	if count(have) < 1 then
		return out
	end
	if item.Boost ~= nil then
		local cap = InventoryModel.minBoostCap()
		local left = InventoryModel.boostLeft(item, boosts, now)
		if left >= cap - 1 then
			table.insert(out, { Count = 1, Text = "Maxed (" .. cap // 3600 .. " h)", Kind = "Disabled", Action = "Use" })
		elseif left > 0 then
			table.insert(out, { Count = 1, Text = "Add " .. (item.Minutes or 30) .. " min", Kind = "Primary", Action = "Use" })
		else
			table.insert(out, { Count = 1, Text = "Use", Kind = "Primary", Action = "Use" })
		end
		return out
	end
	table.insert(out, { Count = 1, Text = "Choose a quest", Kind = "Primary", Action = "Pick" })
	return out
end

-- The line above the buttons.
function InventoryModel.minWhere(item: Item?, busy: boolean?): string
	if item == nil then
		return ""
	end
	if item.Kind == "Crate" then
		return if busy
			then "Your crates are opening on the plate\u{2026}"
			else "Opens on the lobby plate " .. InventoryModel.MinDash .. " everyone nearby sees it"
	end
	if item.Boost ~= nil then
		return "The timer runs in real time, even while you're offline"
	end
	return "Pick which quest to swap " .. InventoryModel.MinDash .. " finished quests can't be rerolled"
end

-- The quest picker's rows from the view's QuestsView: { Slot, Text, Progress "3 / 10" | "Done", Done }.
export type MinQuest = { Slot: number, Text: string, Progress: string, Done: boolean }
function InventoryModel.minQuests(quests: any): { MinQuest }
	local out: { MinQuest } = {}
	if type(quests) ~= "table" or quests.Enabled == false or type(quests.Slots) ~= "table" then
		return out
	end
	for index, slot in quests.Slots do
		if type(slot) == "table" then
			local target = count(slot.Target)
			local progress = if target > 0 then math.min(count(slot.Progress), target) else count(slot.Progress)
			table.insert(out, {
				Slot = index,
				Text = if type(slot.Text) == "string" then slot.Text else "Quest " .. index,
				Progress = if slot.Done == true
					then "Done"
					else InventoryModel.commas(progress) .. " / " .. InventoryModel.commas(target),
				Done = slot.Done == true,
			})
		end
	end
	return out
end

-- Grid cells for n cards in a mode: { x, y } (top-left, in the grid's design px), and the content height.
function InventoryModel.minCells(n: number, mode: string): ({ { number } }, number)
	local L = (InventoryModel.MinLayout :: any)[mode] or InventoryModel.MinLayout.Desktop
	local cells: { { number } } = {}
	for i = 1, math.max(0, n) do
		local col, row = (i - 1) % L.Cols, (i - 1) // L.Cols
		table.insert(cells, { col * (L.CardW + L.Gap), row * (L.CardH + L.Gap) })
	end
	local rows = math.ceil(math.max(0, n) / L.Cols)
	local contentH = math.max(L.Grid[4], rows * L.CardH + math.max(0, rows - 1) * L.Gap)
	return cells, contentH
end

-- n buttons across a row of width w: { x, w } (x from the row's left).
function InventoryModel.minButtonRow(n: number, w: number, gap: number): { { number } }
	local out: { { number } } = {}
	if n < 1 then
		return out
	end
	local bw = (w - gap * (n - 1)) / n
	for i = 1, n do
		table.insert(out, { (i - 1) * (bw + gap), bw })
	end
	return out
end

------------------------------------------------------------------------------------------------
-- Final: the FinalInventory look (2026-11-04; Figma FInalInventory 1606:1144; plan reference/final_inventory/PLAN.md,
-- all 33 picks; contract reference/final_inventory/build/CONTRACT.md §4.6; binder InventoryController.InventoryScreenFinal;
-- record reference/final_inventory/build/specs/CHANGES.md; spec Tests/Inventory/InventoryModelFinal). One card per owned
-- item type in items() order, each in one of the user's five colours (D4); the pop-up's amounts (useCounts, D8) and its
-- CONTENTS list (D9, D20). Nothing above this section changed.
--   FinalColors[name] = { Face, Plate }   the five card colours: Grey, Green, Blue, Purple, Orange
--   FinalCardColor[id] = name            D4 (unknown crates Grey, unknown consumables Blue)
--   FinalTierOrder / FinalTierColor[tier]   D20: the list best first, Legendary Orange ... Common Grey
--   finalColor(item | id) -> { Name, Face, Plate }
--   finalSubtitle(item | id) -> string   "Weapon Skin Crate" / "Doubles XP for 30 min" / "Doubles coins for 30 min" /
--                                        "Swaps a weekly quest"
--   finalDesc(item | id) -> { line1, line2 }   a consumable's Desc panel ({ "", "" } for a crate)
--   finalAmounts(item | id, have?, opts?) -> { number }   the pop-up's buttons: useCounts' crate rule for crates and
--                                        boosts (x1, x5 once you own 5, your max up to 10 last: never an amount you
--                                        can't use, never two the same); Quest Reroll x1 only; have defaults to
--                                        item.Count. opts { Boosts, Now } (optional): a boost's amounts stop at the
--                                        uses that still add time before its 10 h cap, none once it's maxed (the
--                                        server refuses "Capped")
--   finalTiers(crateId, owned?) -> { FinalTier }   YOUR ODDS: the tiers best first (today's minTiers) with how many
--                                        you own, the colours, "2 skins · 1 owned", "6%" and the bar's share
--   finalCountText(n) -> string          "x12"
--   finalIcon(item | id) -> string?      crates: CrateIcons (Koi = the user's art); consumables: their Icon
------------------------------------------------------------------------------------------------

export type FinalColor = { Name: string, Face: Color3, Plate: Color3 }
export type FinalTier = {
	Tier: string, -- "Legendary"
	Label: string, -- "LEGENDARY"
	Color: Color3, -- the tier's face colour in the user's five: its text, bar and fill
	Plate: Color3,
	ColorName: string, -- "Orange"
	Skins: number, -- skins of this tier in the crate
	Owned: number, -- how many of them you own
	Chance: number, -- percent (6)
	Text: string, -- "6%"
	SkinsText: string, -- "2 skins · 1 owned" ("3% each · 1/2 owned" from CrateConfig.finalOdds, D5)
	Fill: number, -- Chance / the crate's commonest tier (the bar's share), 0..1
	Each: number?, -- (D5) each skin's chance in this tier, percent (CrateConfig.finalOdds); nil without it
	EachText: string?, -- (D5) "3%"
}

local function finalPair(face: string, plate: string): any
	return table.freeze({ Face = Color3.fromHex(face), Plate = Color3.fromHex(plate) })
end

-- The frame's five card colours (Rectangle 10895 = the face, Rectangle 10894 = the plate; the preview's RANK).
InventoryModel.FinalColors = table.freeze({
	Grey = finalPair("#E9E9E9", "#4D4D4D"),
	Green = finalPair("#01F511", "#44BE5A"),
	Blue = finalPair("#0192F5", "#4467BE"),
	Purple = finalPair("#BC01F5", "#7844BE"),
	Orange = finalPair("#F58F01", "#C58C3C"),
})
-- D20: the contents list in the same five, best first (the template's List.Row1..Row5). No crate holds a Mythic skin
-- (CrateConfig), so there is no Mythic row.
InventoryModel.FinalTierOrder = table.freeze({ "Legendary", "Epic", "Rare", "Uncommon", "Common" })
InventoryModel.FinalTierColor = table.freeze({
	Legendary = "Orange",
	Epic = "Purple",
	Rare = "Blue",
	Uncommon = "Green",
	Common = "Grey",
})
-- D4: each item's colour; (2026-11-13, audit Modular client_ui_meta#34) its Rarity's colour (FinalTierColor): a crate's
-- Rarity in CrateConfig, a consumable's in ConsumableConfig (one owner each); without one, finalColor's defaults
InventoryModel.FinalCardColor = (function(): { [string]: string }
	local out: { [string]: string } = {}
	for _, crate in CrateConfig.List do
		local color = (InventoryModel.FinalTierColor :: any)[(crate :: any).Rarity]
		if type(color) == "string" then
			out[crate.Id] = color
		end
	end
	for id, item in InventoryModel.consumables().Items do
		local color = (InventoryModel.FinalTierColor :: any)[(item :: any).Rarity]
		if type(color) == "string" then
			out[id] = color
		end
	end
	return table.freeze(out)
end)()
InventoryModel.FinalCrateSubtitle = "Weapon Skin Crate"

-- (id, kind) of an Item, a ConsumableDef or an id string; kind "Crate" | "Consumable"; (nil, nil) for anything else.
local function finalKind(item: any): (string?, string?)
	if type(item) == "string" then
		return item, if CrateConfig.IsCrate(item) then "Crate" else "Consumable"
	end
	if type(item) ~= "table" then
		return nil, nil
	end
	local id: string? = if type(item.Id) == "string" then item.Id else nil
	if item.Kind == "Crate" or item.Kind == "Consumable" then
		return id, item.Kind
	end
	if id ~= nil and CrateConfig.IsCrate(id) then
		return id, "Crate"
	end
	return id, "Consumable"
end

-- A consumable's boost ("Xp" | "Coins", nil for Quest Reroll) and its whole minutes per use (the item's own fields,
-- else its ConsumableConfig definition).
local function finalBoost(item: any, id: string?): (string?, number)
	local boost: any = if type(item) == "table" then item.Boost else nil
	local minutes: any = if type(item) == "table" then item.Minutes else nil
	if boost == nil and id ~= nil then
		local def = (InventoryModel.consumables().Items :: any)[id]
		if type(def) == "table" and def.Kind == "Boost" then
			boost = def.Boost
			minutes = if minutes ~= nil then minutes else def.Minutes
		end
	end
	local m = tonumber(minutes) or 30
	return (if boost == "Xp" or boost == "Coins" then boost else nil), math.max(1, math.floor(m + 0.5))
end

function InventoryModel.finalColor(item: any): FinalColor
	local id, kind = finalKind(item)
	local name: string? = if id ~= nil then (InventoryModel.FinalCardColor :: any)[id] else nil
	if name == nil then
		name = if kind == "Consumable" then "Blue" else "Grey"
	end
	local pair = (InventoryModel.FinalColors :: any)[name]
	return { Name = name :: string, Face = pair.Face, Plate = pair.Plate }
end

function InventoryModel.finalSubtitle(item: any): string
	local id, kind = finalKind(item)
	if kind == nil then
		return ""
	elseif kind == "Crate" then
		return InventoryModel.FinalCrateSubtitle
	end
	local boost, minutes = finalBoost(item, id)
	if boost == "Xp" then
		return "Doubles XP for " .. minutes .. " min"
	elseif boost == "Coins" then
		return "Doubles coins for " .. minutes .. " min"
	end
	return "Swaps a weekly quest"
end

function InventoryModel.finalDesc(item: any): { string }
	local id, kind = finalKind(item)
	if kind ~= "Consumable" then
		return { "", "" }
	end
	local boost, minutes = finalBoost(item, id)
	if boost == "Xp" then
		return { "Doubles XP", minutes .. " min each use" }
	elseif boost == "Coins" then
		return { "Doubles coins", minutes .. " min each use" }
	end
	return { "Swaps one", "weekly quest" }
end

-- Uses of a boost that still add time before its cap (math.huge without opts.Boosts, or for anything else).
local function finalRoom(boost: string?, minutes: number, opts: any): number
	if boost == nil or type(opts) ~= "table" or type(opts.Boosts) ~= "table" then
		return math.huge
	end
	local now = if type(opts.Now) == "number" then opts.Now else os.time()
	local left = math.max(0, math.floor(InventoryModel.boostUntil(opts.Boosts, boost) - now))
	local cap = InventoryModel.minBoostCap()
	if left >= cap - 1 then
		return 0 -- maxed (minButtons' "Maxed (10 h)")
	end
	return math.ceil((cap - left) / (minutes * 60))
end

function InventoryModel.finalAmounts(item: any, have: number?, opts: any?): { number }
	local n = count(if have ~= nil then have elseif type(item) == "table" then item.Count else 0)
	if n < 1 then
		return {}
	end
	local id, kind = finalKind(item)
	if kind == "Consumable" then
		local boost, minutes = finalBoost(item, id)
		if boost == nil then
			return { 1 } -- Quest Reroll: one at a time (the controller swaps the first unfinished quest)
		end
		n = math.min(n, finalRoom(boost, minutes, opts))
		if n < 1 then
			return {}
		end
	end
	return InventoryModel.useCounts(nil, n)
end

-- (2026-11-12, audit D5) the roll's own table, CrateConfig.finalOdds (one row per skin, Percent 0..100), by tier:
-- { [tier] = { Sum, Each, SkinIds } } (Each = nil when a tier's skins differ); nil while finalOdds is missing or empty
local function finalGroups(crateId: string): { [string]: any }?
	local finalOdds = (CrateConfig :: any).finalOdds
	if type(finalOdds) ~= "function" then
		return nil
	end
	local ok, rows = pcall(finalOdds, crateId)
	if not ok or type(rows) ~= "table" or #rows == 0 then
		return nil
	end
	local groups: { [string]: any } = {}
	for _, row in rows do
		if type(row) == "table" and type(row.Tier) == "string" and type(row.Percent) == "number" then
			local g = groups[row.Tier]
			if g == nil then
				g = { Sum = 0, Each = row.Percent, SkinIds = {} }
				groups[row.Tier] = g
			elseif g.Each ~= nil and math.abs(g.Each - row.Percent) > 1e-9 then
				g.Each = nil
			end
			g.Sum += row.Percent
			table.insert(g.SkinIds, row.SkinId)
		end
	end
	return groups
end

function InventoryModel.finalTiers(crateId: string, owned: { [string]: boolean }?): { FinalTier }
	local out: { FinalTier } = {}
	local crate = CrateConfig.ById[crateId]
	if crate == nil then
		return out
	end
	-- (audit D5) a tier's chance and its skins: the roll's table when it is there, else the crate's tier odds
	local groups = finalGroups(crateId)
	local function tierOf(tier: string): (number?, { any })
		if groups ~= nil then
			local g = groups[tier]
			return if g ~= nil then g.Sum else nil, if g ~= nil then g.SkinIds else {}
		end
		local ids = {}
		for _, skin in CrateConfig.skinsOf(crateId, tier) do
			table.insert(ids, skin.SkinId)
		end
		local percent = (crate.Odds :: any)[tier]
		return if type(percent) == "number" then percent else nil, ids
	end
	local top = 0
	for _, tier in InventoryModel.FinalTierOrder do
		local percent, ids = tierOf(tier)
		if percent ~= nil and #ids > 0 then
			top = math.max(top, percent)
		end
	end
	for _, tier in InventoryModel.FinalTierOrder do
		local percent, ids = tierOf(tier)
		if percent ~= nil and percent > 0 and #ids > 0 then
			local have = 0
			for _, id in ids do
				if owned ~= nil and (owned :: any)[id] == true then
					have += 1
				end
			end
			local name = (InventoryModel.FinalTierColor :: any)[tier] :: string
			local pair = (InventoryModel.FinalColors :: any)[name]
			local each = if groups ~= nil and groups[tier] ~= nil then groups[tier].Each else nil
			-- (audit D5) "8.75% each · 1/4 owned" (fits the 11-04 row's skins label); one skin or no finalOdds: as before
			local skinsText = if each ~= nil and #ids > 1
				then InventoryModel.percentText(each) .. " each" .. InventoryModel.MinSep .. have .. "/" .. #ids .. " owned"
				else #ids .. (if #ids == 1 then " skin" else " skins") .. InventoryModel.MinSep .. have .. " owned"
			table.insert(out, {
				Tier = tier,
				Label = string.upper(tier),
				Color = pair.Face,
				Plate = pair.Plate,
				ColorName = name,
				Skins = #ids,
				Owned = have,
				Chance = percent,
				Text = InventoryModel.percentText(percent),
				SkinsText = skinsText,
				Fill = if top > 0 then percent / top else 0,
				Each = each,
				EachText = if each ~= nil then InventoryModel.percentText(each) else nil,
			})
		end
	end
	return out
end

function InventoryModel.finalCountText(n: number): string
	return "x" .. tostring(count(n))
end

function InventoryModel.finalIcon(item: any): string?
	local id, kind = finalKind(item)
	if id == nil then
		return nil
	elseif kind == "Crate" then
		return (InventoryModel.CrateIcons :: any)[id]
	elseif type(item) == "table" and type(item.Icon) == "string" then
		return item.Icon
	end
	local def = (InventoryModel.consumables().Items :: any)[id]
	return if type(def) == "table" and type(def.Icon) == "string" then def.Icon else nil
end

------------------------------------------------------------------------------------------------
-- Pages: the FinalInventory with pages (2026-11-11, FinalInventory pages build, inv2-data; Figma FInalInventory 1606:1144
-- as reworked on 11-11; plan reference/final_inventory_v2/PLAN.md D2-D5, D16, D17; contract
-- reference/final_inventory_v2/build/CONTRACT.md §4.3; binder InventoryController.InventoryScreenPages; record
-- reference/final_inventory_v2/build/data/CHANGES.md; spec Tests/Inventory/InventoryModelPages). Everything a player owns
-- that has no other screen, one rarity card each (D2): crate stacks, consumable stacks, weapon skins and titles. Nothing
-- above this section changed.
--   PagesRarity[id] = rarity          D4: the stacks' card (Street Paint Common, Neon Arcade Uncommon, Cosmic Vault Epic,
--                                     Koi Legendary, every consumable Rare; an unknown crate Common). Skins use their
--                                     catalog Rarity, titles their TitleConfig one: Mythic and Developer on the Legendary
--                                     card (RarityText keeps "Mythic" / "Developer")
--   PagesCardRarities                 the five card rarities, lowest first
--   RarityColors[rarity] = { Face, Plate }   the five FinalColors pairs by card rarity (Common Grey, Uncommon Green, Rare
--                                     Blue, Epic Purple, Legendary Orange)
--   PagesTitleRank[rarity] = n        titles: best first (Developer 7, Mythic 6 ... Common 1)
--   pagesKey(kind, id) -> string      "Crate:<id>" | "Use:<id>" | "Skin:<SkinId>" | "Title:<id>"
--   pagesCards(state) -> { PageCard } D3: crates and consumables in items() order (crates NEW first, then Value high ->
--                                     low, then SortOrder; consumables by Order, a running boost keeps its card), then
--                                     skins newest first (AcquiredAt when every skin has one, else the copies' instance
--                                     numbers = the order they were acquired), then titles (they carry no time: best
--                                     rarity first, then TitleConfig order). Unknown ids are skipped, never an error.
--   pagesSplit(cards, perPage) -> { { PageCard } }   pages of perPage, in order; always at least one page (empty when
--                                     there are no cards: the Empty state on page 1/1)
--   pagesFind(cards, key) -> (index?, PageCard?)
--   pagesRarityLine(card) -> string   the pop-up's line: "Legendary · Ink Burst Rifle", "Mythic · Title"
------------------------------------------------------------------------------------------------

local TitleConfig = require(ReplicatedStorage.Shared.Config.TitleConfig) -- (pages) the titles' names, rarities, order

export type PageCard = {
	Key: string, -- pagesKey(Kind, Id)
	Kind: string, -- "Crate" | "Use" | "Skin" | "Title"
	Id: string, -- the crate / consumable / skin / title id
	Count: number, -- stacks: how many are held; skins and titles 1
	Rarity: string, -- the card: "Common" | "Uncommon" | "Rare" | "Epic" | "Legendary"
	RarityText: string, -- the rarity's own name ("Mythic" / "Developer" on a Legendary card)
	Name: string,
	Subtitle: string, -- "Weapon Skin Crate", a consumable's line, "<gun name> skin", "Title"; "Equipped" when worn
	Equipped: boolean, -- a skin worn on its gun (SkinByGun) / the worn title (EquippedTitle)
	New: boolean, -- stacks: the session's NEW (state.New); skins / titles: SeenKey is not in state.Seen
	SeenKey: string?, -- skins / titles: "Skin:<SkinId>" / "Title:<id>" (RequestMarkSeen)
	Icon: string?, -- stacks: the picture
	ItemId: string?, -- skins: the gun
	GunName: string?, -- skins: the gun's name ("Ink Burst Rifle")
	SkinId: string?, -- skins
}

InventoryModel.PagesRarity = table.freeze({
	StreetPaint = "Common",
	NeonArcade = "Uncommon",
	CosmicVault = "Epic",
	KoiCrate = "Legendary",
	XpBoost = "Rare",
	CoinBoost = "Rare",
	QuestReroll = "Rare",
})
InventoryModel.PagesCardRarities = table.freeze({ "Common", "Uncommon", "Rare", "Epic", "Legendary" })
InventoryModel.RarityColors = table.freeze({
	Common = (InventoryModel.FinalColors :: any).Grey,
	Uncommon = (InventoryModel.FinalColors :: any).Green,
	Rare = (InventoryModel.FinalColors :: any).Blue,
	Epic = (InventoryModel.FinalColors :: any).Purple,
	Legendary = (InventoryModel.FinalColors :: any).Orange,
})
InventoryModel.PagesTitleRank = table.freeze({
	Developer = 7,
	Mythic = 6,
	Legendary = 5,
	Epic = 4,
	Rare = 3,
	Uncommon = 2,
	Common = 1,
})
InventoryModel.PagesSkinSubtitle = " skin" -- "Ink AK" .. " skin"
InventoryModel.PagesTitleSubtitle = "Title"
InventoryModel.PagesEquipped = "Equipped"
InventoryModel.PagesPerPage = 15 -- pagesSplit's default (the PC board: 5 x 3)

-- A rarity name as the card it sits on: Mythic and Developer -> Legendary; anything unknown -> Common.
local PAGE_CARD_OF: { [string]: string } = {
	Common = "Common",
	Uncommon = "Uncommon",
	Rare = "Rare",
	Epic = "Epic",
	Legendary = "Legendary",
	Mythic = "Legendary",
	Developer = "Legendary",
}

local function pageRarity(text: any): (string, string)
	if type(text) == "string" and PAGE_CARD_OF[text] ~= nil then
		return PAGE_CARD_OF[text], text
	end
	return "Common", "Common"
end

local PAGE_KEY_PREFIX: { [string]: string } = { Crate = "Crate:", Use = "Use:", Skin = "Skin:", Title = "Title:" }

function InventoryModel.pagesKey(kind: string, id: string): string
	return (PAGE_KEY_PREFIX[kind] or (tostring(kind) .. ":")) .. tostring(id)
end

local function finiteOrNil(value: any): number?
	if type(value) == "number" and value == value and math.abs(value) ~= math.huge then
		return value
	end
	return nil
end

function InventoryModel.pagesCards(state: any): { PageCard }
	local cards: { PageCard } = {}
	if type(state) ~= "table" then
		return cards
	end
	-- the stacks, in items() order
	for _, item in ipairs(InventoryModel.items(state)) do
		local kind = if item.Kind == "Crate" then "Crate" else "Use"
		local rarity: string = (InventoryModel.PagesRarity :: any)[item.Id] or (if kind == "Crate" then "Common" else "Rare")
		table.insert(cards, {
			Key = InventoryModel.pagesKey(kind, item.Id),
			Kind = kind,
			Id = item.Id,
			Count = item.Count,
			Rarity = rarity,
			RarityText = rarity,
			Name = item.Name,
			Subtitle = InventoryModel.finalSubtitle(item),
			Equipped = false,
			New = item.New == true,
			SeenKey = nil,
			Icon = InventoryModel.finalIcon(item),
			ItemId = nil,
			GunName = nil,
			SkinId = nil,
		})
	end
	local seen: { [string]: any } = if type(state.Seen) == "table" then state.Seen else {}
	-- the skins, newest first
	local worn: { [string]: any } = if type(state.SkinByGun) == "table" then state.SkinByGun else {}
	local skins: { { Card: PageCard, At: number?, N: number } } = {}
	local timed = true
	for skinId, copy in (if type(state.Skins) == "table" then state.Skins else {}) :: { [any]: any } do
		local catalog = if type(skinId) == "string" then (ItemCatalog.Skins :: any)[skinId] else nil
		if catalog ~= nil then
			local gun: string = catalog.ItemId
			local gunText = gunName(gun)
			local rarity, text = pageRarity(catalog.Rarity)
			local equipped = worn[gun] == skinId
			local seenKey = InventoryModel.pagesKey("Skin", skinId)
			local at = if type(copy) == "table" then finiteOrNil(copy.AcquiredAt) else nil
			if at == nil then
				timed = false
			end
			table.insert(skins, {
				Card = {
					Key = seenKey,
					Kind = "Skin",
					Id = skinId,
					Count = 1,
					Rarity = rarity,
					RarityText = text,
					Name = if type(catalog.DisplayName) == "string" then catalog.DisplayName else skinId,
					Subtitle = if equipped then InventoryModel.PagesEquipped else gunText .. InventoryModel.PagesSkinSubtitle,
					Equipped = equipped,
					New = seen[seenKey] ~= true,
					SeenKey = seenKey,
					Icon = nil,
					ItemId = gun,
					GunName = gunText,
					SkinId = skinId,
				},
				At = at,
				N = (if type(copy) == "table" then finiteOrNil(copy.Instance) else nil) or 0,
			})
		end
	end
	table.sort(skins, function(a, b): boolean
		if timed and a.At ~= b.At then
			return (a.At :: number) > (b.At :: number)
		end
		if a.N ~= b.N then
			return a.N > b.N
		end
		return a.Card.Id < b.Card.Id
	end)
	for _, entry in skins do
		table.insert(cards, entry.Card)
	end
	-- the titles: best rarity first, then TitleConfig order
	local titles: { { Card: PageCard, Rank: number, Order: number } } = {}
	for id, owned in (if type(state.Titles) == "table" then state.Titles else {}) :: { [any]: any } do
		local entry = if owned == true and type(id) == "string" then (TitleConfig.ById :: any)[id] else nil
		if entry ~= nil then
			local rarity, text = pageRarity(entry.Rarity)
			local equipped = state.EquippedTitle == id
			local seenKey = InventoryModel.pagesKey("Title", id)
			table.insert(titles, {
				Card = {
					Key = seenKey,
					Kind = "Title",
					Id = id,
					Count = 1,
					Rarity = rarity,
					RarityText = text,
					Name = entry.DisplayName,
					Subtitle = if equipped then InventoryModel.PagesEquipped else InventoryModel.PagesTitleSubtitle,
					Equipped = equipped,
					New = seen[seenKey] ~= true,
					SeenKey = seenKey,
					Icon = nil,
					ItemId = nil,
					GunName = nil,
					SkinId = nil,
				},
				Rank = (InventoryModel.PagesTitleRank :: any)[text] or 0,
				Order = entry.SortOrder,
			})
		end
	end
	table.sort(titles, function(a, b): boolean
		if a.Rank ~= b.Rank then
			return a.Rank > b.Rank
		end
		if a.Order ~= b.Order then
			return a.Order < b.Order
		end
		return a.Card.Id < b.Card.Id
	end)
	for _, entry in titles do
		table.insert(cards, entry.Card)
	end
	return cards
end

function InventoryModel.pagesSplit(cards: { PageCard }, perPage: number?): { { PageCard } }
	local per = finiteOrNil(perPage) or InventoryModel.PagesPerPage
	per = math.max(1, math.floor(per))
	local pages: { { PageCard } } = { {} }
	if type(cards) ~= "table" then
		return pages
	end
	for _, card in ipairs(cards) do
		local page = pages[#pages]
		if #page >= per then
			page = {}
			table.insert(pages, page)
		end
		table.insert(page, card)
	end
	return pages
end

function InventoryModel.pagesFind(cards: { PageCard }, key: string): (number?, PageCard?)
	if type(cards) ~= "table" then
		return nil, nil
	end
	for index, card in ipairs(cards) do
		if card.Key == key then
			return index, card
		end
	end
	return nil, nil
end

function InventoryModel.pagesRarityLine(card: any): string
	if type(card) ~= "table" then
		return ""
	end
	local text: string = if type(card.RarityText) == "string" then card.RarityText
		elseif type(card.Rarity) == "string" then card.Rarity
		else ""
	local tail: any = if card.Kind == "Skin" then card.GunName
		elseif card.Kind == "Title" then InventoryModel.PagesTitleSubtitle
		else card.Subtitle
	if type(tail) ~= "string" or tail == "" then
		return text
	end
	return text .. InventoryModel.MinSep .. tail
end

return table.freeze(InventoryModel)
