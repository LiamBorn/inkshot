--!strict
--[[
	LoadoutModel — the InkShot Loadout screen's pure logic (InkShot Loadout build, Model session, 2026-10-15;
	reference/loadout_inkshot/PLAN.md §5, build/CONTRACT.md "LoadoutModel"; the user's decisions: all ★
	recommendations). No instances: specs test it on plain tables. It reuses LobbyController.WeaponsModel for the
	items order, owning, prices, stats, ability rows, skins, skin sources, kills and the card button kinds, and adds
	what the Figma Home / Select / Locked frames show (tile tiers, the 6 card rows with ▲ / ▼, the buttons, search,
	messages, the version line).

	  LoadoutModel.Slots                          { "Primary", "Secondary", "Utility" } (the slot cards, left to right)
	  LoadoutModel.AbilityKeys                    { "Ability1", "Ability2", "Ability3" } (1 = loadout.Special, 2-3 SOON)
	  LoadoutModel.Tiers                          itemId -> tile tier (Shared/Config/ItemRarity.Tiers + Random, as
	                                              EquipViewV2.Tiers builds it; tierOf falls back by price)
	  LoadoutModel.tierOf(id, ctx)                "Common" | "Uncommon" | "Rare" | "Epic" | "Legendary"
	  LoadoutModel.name(id, ctx)                  the display name (SOON slots: "Rain Cloud", "Splash")
	  LoadoutModel.shortName(name)                the tile name: drops a leading "Ink " ("Ink AK" -> "AK")
	  LoadoutModel.categoryOf(id, ctx)            "Primary" | "Secondary" | "Utility" | "Ability" (nil: not a Loadout item)
	  LoadoutModel.categoryOfSlot(slotKey)        "Ability1".."Ability3" -> "Ability", else the key itself
	  LoadoutModel.slotKeyOf(id, ctx)             the page a pick from another slot moves to ("Ability" -> "Ability1")
	  LoadoutModel.kindOf(id, ctx)                "Gun" | "Utility" | "Ability" | "Soon" (the card rows; the stage state)
	  LoadoutModel.slotItem(slotKey, loadout, ctx)          what a slot card / ability tile shows ("Soon1"/"Soon2" for 2-3)
	  LoadoutModel.list(slotKey, query, data, ctx, loadout?) the Select list: { Entry } — this slot's items first
	                                              (WeaponsModel.items order), then, only when query ~= "", the other
	                                              slots' matches ranked by matchTier (ties: slot order, then item order).
	                                              A query filters this slot's items too (they keep their order).
	  LoadoutModel.skinList(itemId, query, data, loadout, ctx) the skins list: { SkinEntry } (WeaponsModel.skins order)
	  LoadoutModel.card(id, skinId?, data, loadout, ctx)       the weapon card: Card (title, kills, tier, kind, 6 rows)
	  LoadoutModel.buttons(id, skinId?, view, ctx)             the Select buttons: { Button }, left to right
	  LoadoutModel.toast(kind, info)              (text, "Gold" | "Green" | "Red" | "White") — PLAN §5.5's messages
	  LoadoutModel.version(placeVersion, country, pingMs)  "v12544 (BETA) • United States • 34ms"
	  LoadoutModel.matchTier(label, query)        0 exact | 1 prefix | 2 word start | 3 substring | nil (case-insensitive;
	                                              copied from AdminController.PanelModel.matchTier)

	  Entry     = { Id, Name, ShortName, Tier, Category, InSlot, Owned, Equipped, Soon, Price, Affordable, Locked,
	                Match (the search tier; nil without a query) }
	  SkinEntry = { SkinId, Name, Tier (the skin's rarity; Default = Common), Owned, Equipped, Source = { Kind, Name },
	                New, Match }
	  Card      = { Id, SkinId, Name, Title ("Ink AK" / "Ink AK · Rice Paper"), Kills, ShowKills, Tier, Kind, Category,
	                Owned, Locked, Soon, Rows = { { Label, Value, Arrow = "Up" | "Down" | nil, Delta } x6 }, Passives }
	  Button    = { Role = "Equip" | "Preview" | "Skins" | "Buy", Face = "Green" | "Grey" | "Purple" | "Blue" | "Gold",
	                Text, Coin, Enabled, Kind, Armed?, Need?, Source? }

	Data = ProfileAdapter.LobbyData. Ctx = the Weapons screen's ctx (LobbyController binders[WeaponsScreen]: Catalog, Skins,
	Weapons, Stats, WeaponStats, Passives, Rarity, Crates, Bundles, SpecialConfig; optional AbilityKey = the KEY row's
	text). Loadout = the selected loadout { Primary, Secondary, Utility, Special, Skins }. view = { Data, Loadout,
	Purchase } (Purchase = ShopModel.Purchase, as WeaponsModel.button reads it).
]]

local WeaponsModel = require(script.Parent.WeaponsModel) :: any

local LoadoutModel = {}

export type Entry = {
	Id: string,
	Name: string,
	ShortName: string,
	Tier: string,
	Category: string,
	InSlot: boolean,
	Owned: boolean,
	Equipped: boolean,
	Soon: boolean,
	Price: number,
	Affordable: boolean,
	Locked: boolean,
	Match: number?,
}

export type SkinEntry = {
	SkinId: string,
	Name: string,
	Tier: string,
	Owned: boolean,
	Equipped: boolean,
	Source: { Kind: string, Name: string },
	New: boolean,
	Match: number?,
}

export type Row = { Label: string, Value: string, Arrow: string?, Delta: string? }

export type Card = {
	Id: string,
	SkinId: string?,
	Name: string,
	Title: string,
	Kills: number,
	ShowKills: boolean,
	Tier: string,
	Kind: string,
	Category: string?,
	Owned: boolean,
	Locked: boolean,
	Soon: boolean,
	Rows: { Row },
	Passives: { any },
}

export type Button = {
	Role: string,
	Face: string,
	Text: string,
	Coin: boolean,
	Enabled: boolean,
	Kind: string,
	Armed: boolean?, -- Buy: the purchase waits for its second press ("SURE?")
	Need: number?, -- Buy: coins still missing (0 = affordable)
	Source: { Kind: string, Name: string }?, -- a locked skin's source (IN CRATES / IN BUNDLE)
}

LoadoutModel.Slots = table.freeze({ "Primary", "Secondary", "Utility" })
LoadoutModel.AbilityKeys = table.freeze({ "Ability1", "Ability2", "Ability3" })
-- the categories in the search's order (matches from the other slots are appended in this order)
LoadoutModel.Categories = table.freeze({ "Primary", "Secondary", "Utility", "Ability" })
LoadoutModel.Roles = table.freeze({ "Equip", "Preview", "Skins", "Buy" })
LoadoutModel.DefaultSkin = WeaponsModel.DefaultSkin
LoadoutModel.None = "—"

-- (D8 A) Ability 2-3 have no abilities yet: WeaponsModel's two SOON slots, shown with the user's Figma icons
LoadoutModel.SoonOf = table.freeze({ Ability2 = "Soon1", Ability3 = "Soon2" } :: { [string]: string })
LoadoutModel.SoonNames = table.freeze({ Soon1 = "Rain Cloud", Soon2 = "Splash" } :: { [string]: string })

-- (LoadoutSelect D5 A, 2026-10-17) Shared/Config/ItemRarity: every weapon's and ability's ItemCatalog Rarity field (the
-- user sets them there); nil if it can't be required, and then the copies below keep the 2026-10-17 tiers.
local ItemRarity: any = (function(): any
	local shared = game:GetService("ReplicatedStorage"):FindFirstChild("Shared")
	local config = if shared ~= nil then shared:FindFirstChild("Config") else nil
	local module = if config ~= nil then config:FindFirstChild("ItemRarity") else nil
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, value = pcall(require, module)
	return if ok and type(value) == "table" and type(value.Tiers) == "table" then value else nil
end)()

-- Tile colour per item: ItemRarity.Tiers (every arsenal weapon and special) plus the Random tile, the same table
-- EquipController.EquipViewV2.Tiers builds (the spec Lobby/LoadoutModel checks both read ItemRarity). An item missing
-- here gets its price tier.
LoadoutModel.Tiers = table.freeze((function(): { [string]: string }
	local tiers: { [string]: string } = { Random = "Common" }
	local source: { [string]: string } = if ItemRarity ~= nil
		then ItemRarity.Tiers
		else {
			InkAK = "Common",
			InkPistol = "Common",
			InkGrenade = "Common", -- starters
			InkBurstRifle = "Uncommon", -- 1,500
			InkShotgun = "Rare", -- 2,000
			InkSniper = "Epic", -- 3,000
			InkRPG = "Legendary", -- 3,500
			TidalSlam = "Rare",
			InkTempest = "Epic", -- abilities (free): picked for looks
		}
	for id, tier in source do
		tiers[id] = tier
	end
	return tiers
end)())

-- The fallback for an item missing from Tiers: the first step whose Below exceeds its coin price, else Legendary
-- (ItemRarity.PriceTiers: free, 1,500, 2,000, 3,000, 3,500; the copy is used only without ItemRarity).
LoadoutModel.PriceTiers = if ItemRarity ~= nil and type(ItemRarity.PriceTiers) == "table"
	then ItemRarity.PriceTiers
	else table.freeze({
		table.freeze({ Below = 1, Tier = "Common" }),
		table.freeze({ Below = 2000, Tier = "Uncommon" }),
		table.freeze({ Below = 3000, Tier = "Rare" }),
		table.freeze({ Below = 3500, Tier = "Epic" }),
	})

-- the search chip / equip message per category
LoadoutModel.SlotLabels = table.freeze({
	Primary = "PRIMARY",
	Secondary = "SECONDARY",
	Utility = "UTILITY",
	Ability = "ABILITY",
} :: { [string]: string })

-- The card's 6 rows per kind (PLAN §5.2; the Figma's duplicate FIRE MODE row became RANGE, C4).
LoadoutModel.RowLabels = table.freeze({
	Gun = table.freeze({ "DAMAGE PER SECOND", "DAMAGE", "HEADSHOT DAMAGE", "FIRE RATE", "RANGE", "FIRE MODE" }),
	Utility = table.freeze({ "DAMAGE", "BLAST RADIUS", "INK COST", "THROW SPEED", "FUSE", "TYPE" }),
	Ability = table.freeze({ "EFFECT", "DAMAGE", "AREA", "LASTS", "LOCK AFTER USE", "KEY" }),
	Soon = table.freeze({ "EFFECT", "DAMAGE", "AREA", "LASTS", "LOCK AFTER USE", "KEY" }),
} :: { [string]: { string } })

-- ▲ / ▼ per row: 1 = higher is better, -1 = lower is better, 0 = no arrow (PLAN §5.2)
LoadoutModel.Better = table.freeze({
	Gun = table.freeze({ 1, 1, 1, 1, 1, 0 }),
	Utility = table.freeze({ 1, 1, -1, 1, -1, 0 }),
	Ability = table.freeze({ 0, 0, 1, 0, 0, 0 }),
	Soon = table.freeze({ 0, 0, 0, 0, 0, 0 }),
} :: { [string]: { number } })

-- the EFFECT row per SpecialConfig Kind
LoadoutModel.Effects = table.freeze({ Slam = "LEAP + SLAM", Storm = "STORM CLOUD" } :: { [string]: string })
-- the KEY row (InputConfig: the Special is Four or Q with GameplayNew); ctx.AbilityKey overrides it (e.g. a pad glyph)
LoadoutModel.AbilityKey = "Q / 4"

-- The server's refusal reasons (a copy of LobbyController's PURCHASE_REASONS texts).
LoadoutModel.PurchaseReasons = table.freeze({
	InsufficientFunds = "Not enough coins",
	AlreadyOwned = "You already own it",
	NotForSale = "Not for sale",
	Busy = "Please wait a moment",
	PriceChanged = "The price changed - try again",
	NotLoaded = "Your profile is still loading",
} :: { [string]: string })

-- (D17 A) the version line's country: LocalizationService gives an ISO code; the common ones get their name
LoadoutModel.Countries = table.freeze({
	US = "United States",
	CA = "Canada",
	MX = "Mexico",
	BR = "Brazil",
	AR = "Argentina",
	CL = "Chile",
	CO = "Colombia",
	PE = "Peru",
	GB = "United Kingdom",
	IE = "Ireland",
	FR = "France",
	DE = "Germany",
	ES = "Spain",
	PT = "Portugal",
	IT = "Italy",
	NL = "Netherlands",
	BE = "Belgium",
	CH = "Switzerland",
	AT = "Austria",
	SE = "Sweden",
	NO = "Norway",
	DK = "Denmark",
	FI = "Finland",
	PL = "Poland",
	TR = "Turkey",
	RU = "Russia",
	UA = "Ukraine",
	AU = "Australia",
	NZ = "New Zealand",
	JP = "Japan",
	KR = "South Korea",
	CN = "China",
	IN = "India",
	PH = "Philippines",
	ID = "Indonesia",
	MY = "Malaysia",
	SG = "Singapore",
	TH = "Thailand",
	VN = "Vietnam",
	ZA = "South Africa",
	EG = "Egypt",
	SA = "Saudi Arabia",
	AE = "United Arab Emirates",
} :: { [string]: string })

local DOT = "·"
local BULLET = "•"
local NONE = LoadoutModel.None

local function num(value: any): number?
	return if type(value) == "number" and value == value and math.abs(value) ~= math.huge then value else nil
end

-- the card's number formats (WeaponsModel's: whole numbers bare, else one decimal; fmt2 up to two decimals)
local function fmt(value: number): string
	if math.abs(value - math.round(value)) < 0.05 then
		return tostring(math.round(value))
	end
	return string.format("%.1f", value)
end
local function fmt2(value: number): string
	local text = string.format("%.2f", value):gsub("0+$", ""):gsub("%.$", "")
	return text
end

local function trim(query: any): string
	if type(query) ~= "string" then
		return ""
	end
	return string.match(query, "^%s*(.-)%s*$") or ""
end

local function selectedLoadout(data: any): any
	local loadouts = if type(data) == "table" then data.Loadouts else nil
	local index = if type(data) == "table" then data.Selected else nil
	if type(loadouts) == "table" and type(index) == "number" and type(loadouts[index]) == "table" then
		return loadouts[index]
	end
	return {}
end

local function catalogEntry(ctx: any, id: string): any
	local catalog = ctx.Catalog
	return if type(catalog) == "table" then catalog[id] else nil
end

------------------------------------------------------------------------------------------------
-- Lookups
------------------------------------------------------------------------------------------------

function LoadoutModel.tierOf(id: string, ctx: any): string
	local tier = LoadoutModel.Tiers[id]
	if tier ~= nil then
		return tier
	end
	if WeaponsModel.isSoon(id) then
		return "Common"
	end
	local price = WeaponsModel.price(id, ctx)
	for _, step in LoadoutModel.PriceTiers do
		if price < step.Below then
			return step.Tier
		end
	end
	return "Legendary"
end

function LoadoutModel.name(id: string, ctx: any): string
	local soon = LoadoutModel.SoonNames[id]
	if soon ~= nil then
		return soon
	end
	return WeaponsModel.name(id, ctx)
end

function LoadoutModel.shortName(name: string): string
	return string.match(name, "^Ink%s+(.+)$") or name
end

function LoadoutModel.categoryOfSlot(slotKey: string): string
	return if string.sub(slotKey, 1, 7) == "Ability" then "Ability" else slotKey
end

function LoadoutModel.categoryOf(id: string, ctx: any): string?
	if WeaponsModel.isSoon(id) then
		return "Ability"
	end
	local slot = WeaponsModel.slotOf(id, ctx)
	if slot == "Special" then
		return "Ability"
	end
	if slot == "Primary" or slot == "Secondary" or slot == "Utility" then
		return slot
	end
	return nil
end

function LoadoutModel.slotKeyOf(id: string, ctx: any): string?
	local category = LoadoutModel.categoryOf(id, ctx)
	return if category == "Ability" then "Ability1" else category
end

function LoadoutModel.kindOf(id: string, ctx: any): string
	if WeaponsModel.isSoon(id) then
		return "Soon"
	end
	local entry = catalogEntry(ctx, id)
	if type(entry) == "table" and entry.Kind == "Special" then
		return "Ability"
	end
	local stats = ctx.WeaponStats
	if stats ~= nil then
		local definition, isSub = stats.definition(id, ctx.Stats or {})
		if definition ~= nil then
			return if isSub then "Utility" else "Gun"
		end
	end
	return "Soon" -- not a Loadout item: a card of dashes
end

function LoadoutModel.slotItem(slotKey: string, loadout: any, _ctx: any): string?
	local soon = LoadoutModel.SoonOf[slotKey]
	if soon ~= nil then
		return soon
	end
	if type(loadout) ~= "table" then
		return nil
	end
	if slotKey == "Ability1" then
		return loadout.Special
	end
	if slotKey == "Primary" or slotKey == "Secondary" or slotKey == "Utility" then
		return loadout[slotKey]
	end
	return nil
end

-- the loadout field and the equipped id of a category ("Ability" = the Special)
local function equippedIn(category: string?, loadout: any): string?
	if type(loadout) ~= "table" or category == nil then
		return nil
	end
	local value = if category == "Ability" then loadout.Special else loadout[category]
	return if type(value) == "string" then value else nil
end

-- the skin a loadout wears on this gun (nil when the gun is not in its slot)
local function equippedSkinOf(id: string, loadout: any, ctx: any): string?
	local slot = WeaponsModel.slotOf(id, ctx)
	if slot == nil or type(loadout) ~= "table" or loadout[slot] ~= id then
		return nil
	end
	local skins = loadout.Skins
	local skin = if type(skins) == "table" then skins[slot] else nil
	return if type(skin) == "string" then skin else LoadoutModel.DefaultSkin
end

local function ownsSkin(data: any, id: string, skinId: string): boolean
	if skinId == LoadoutModel.DefaultSkin then
		return true
	end
	local owned = data.Owned[id]
	return owned ~= nil and owned[skinId] == true
end

------------------------------------------------------------------------------------------------
-- Search (a copy of AdminController.PanelModel's matchTier / rank logic)
------------------------------------------------------------------------------------------------

local function isWordStart(label: string, position: number): boolean
	if position <= 1 then
		return true
	end
	local previous = string.sub(label, position - 1, position - 1)
	local current = string.sub(label, position, position)
	if not string.match(previous, "%w") then
		return string.match(current, "%w") ~= nil
	end
	if string.match(previous, "%l") and string.match(current, "%u") then
		return true -- camelCase: InkSniper -> "sniper"
	end
	if string.match(previous, "%a") and string.match(current, "%d") then
		return true
	end
	if string.match(previous, "%d") and string.match(current, "%a") then
		return true
	end
	return false
end

-- 0 exact, 1 prefix, 2 a word starts with it, 3 anywhere, nil no match (case-insensitive).
function LoadoutModel.matchTier(label: string, query: string): number?
	local l = string.lower(label)
	local q = string.lower(query)
	if q == "" then
		return 1
	end
	if l == q then
		return 0
	end
	if string.sub(l, 1, #q) == q then
		return 1
	end
	for position = 2, #l - #q + 1 do
		if string.sub(l, position, position + #q - 1) == q and isWordStart(label, position) then
			return 2
		end
	end
	if string.find(l, q, 1, true) ~= nil then
		return 3
	end
	return nil
end

-- An item's best tier for a query: its name, else its class line ("Launcher", "Assault Rifle") as an alias.
-- Returns (tier?, viaAlias): a name match beats an alias match of the same tier (PanelModel.rank).
local function matchItem(id: string, query: string, ctx: any): (number?, boolean)
	local best = LoadoutModel.matchTier(LoadoutModel.name(id, ctx), query)
	local viaAlias = false
	local class = WeaponsModel.Classes[id]
	if type(class) == "string" then
		local tier = LoadoutModel.matchTier(class, query)
		if tier ~= nil and (best == nil or tier < (best :: number)) then
			best = tier
			viaAlias = true
		end
	end
	return best, viaAlias
end

------------------------------------------------------------------------------------------------
-- Lists
------------------------------------------------------------------------------------------------

local function idsOf(category: string, data: any, ctx: any): { string }
	return WeaponsModel.items(if category == "Ability" then "Abilities" else category, data, ctx)
end

local function entryOf(id: string, category: string, inSlot: boolean, data: any, loadout: any, ctx: any, match: number?): Entry
	local soon = WeaponsModel.isSoon(id)
	local owned = WeaponsModel.owns(id, data, ctx)
	local price = WeaponsModel.price(id, ctx)
	local name = LoadoutModel.name(id, ctx)
	return {
		Id = id,
		Name = name,
		ShortName = LoadoutModel.shortName(name),
		Tier = LoadoutModel.tierOf(id, ctx),
		Category = category,
		InSlot = inSlot,
		Owned = owned,
		Equipped = not soon and WeaponsModel.equipped(id, loadout, ctx),
		Soon = soon,
		Price = price,
		Affordable = not owned and not soon and price > 0 and (num(data.Coins) or 0) >= price,
		Locked = not owned and not soon,
		Match = match,
	}
end

function LoadoutModel.list(slotKey: string, query: string?, data: any, ctx: any, loadout: any?): { Entry }
	local q = trim(query)
	local here = LoadoutModel.categoryOfSlot(slotKey)
	local worn = if loadout ~= nil then loadout else selectedLoadout(data)
	local list: { Entry } = {}
	for _, id in idsOf(here, data, ctx) do
		local tier: number? = nil
		if q ~= "" then
			tier = matchItem(id, q, ctx)
		end
		if q == "" or tier ~= nil then
			table.insert(list, entryOf(id, here, true, data, worn, ctx, tier))
		end
	end
	if q == "" then
		return list
	end
	type Hit = { Id: string, Category: string, Tier: number, Alias: boolean, Index: number }
	local hits: { Hit } = {}
	for _, category in LoadoutModel.Categories do
		if category ~= here then
			for _, id in idsOf(category, data, ctx) do
				local tier, viaAlias = matchItem(id, q, ctx)
				if tier ~= nil then
					table.insert(hits, { Id = id, Category = category, Tier = tier, Alias = viaAlias, Index = #hits + 1 })
				end
			end
		end
	end
	table.sort(hits, function(a: Hit, b: Hit): boolean
		if a.Tier ~= b.Tier then
			return a.Tier < b.Tier
		end
		if a.Alias ~= b.Alias then
			return not a.Alias
		end
		return a.Index < b.Index
	end)
	for _, hit in hits do
		table.insert(list, entryOf(hit.Id, hit.Category, false, data, worn, ctx, hit.Tier))
	end
	return list
end

function LoadoutModel.skinList(itemId: string, query: string?, data: any, loadout: any, ctx: any): { SkinEntry }
	local q = trim(query)
	local worn = equippedSkinOf(itemId, loadout, ctx)
	local list: { SkinEntry } = {}
	for _, skin in WeaponsModel.skins(itemId, data, ctx) do
		local tier: number? = nil
		if q ~= "" then
			tier = LoadoutModel.matchTier(skin.Name, q)
		end
		if q == "" or tier ~= nil then
			table.insert(list, {
				SkinId = skin.SkinId,
				Name = skin.Name,
				Tier = skin.Rarity or "Common",
				Owned = skin.Owned == true,
				Equipped = worn ~= nil and worn == skin.SkinId,
				Source = skin.Source,
				New = skin.New == true,
				Match = tier,
			})
		end
	end
	return list
end

------------------------------------------------------------------------------------------------
-- The card
------------------------------------------------------------------------------------------------

-- The item's definition with its equipped passives' mods (PassiveConfig.EffectsEnabled, as WeaponsModel.stats does),
-- and the plain one.
local function definitions(id: string, data: any, ctx: any): (any?, any?)
	local stats = ctx.WeaponStats
	if stats == nil then
		return nil, nil
	end
	local definition = stats.definition(id, ctx.Stats or {})
	if definition == nil then
		return nil, nil
	end
	local config = ctx.Passives
	local chosen: { any } = {}
	if config ~= nil and config.EffectsEnabled then
		for _, passiveId in WeaponsModel.equippedPassives(id, data) do
			local passive = config.find(id, passiveId)
			if passive ~= nil then
				table.insert(chosen, passive)
			end
		end
	end
	local modded = if #chosen > 0 then WeaponsModel.applyMods(definition, chosen) else definition
	return modded, definition
end

local function field(definition: any, path: string): number?
	local node = definition
	for _, key in string.split(path, ".") do
		if type(node) ~= "table" then
			return nil
		end
		node = node[key]
	end
	return num(node)
end

-- a passive's change of a row: "+19.6" / "-0.24" (nil when it changes nothing)
local function delta(now: number?, base: number?, format: ((number) -> string)?): string?
	if now == nil or base == nil or math.abs(now - base) <= 0.005 then
		return nil
	end
	local text = (format or fmt)(now - base)
	if text == "0" or text == "-0" then
		return nil
	end
	return (if now >= base then "+" else "") .. text
end

-- the rows of one item and the numbers its arrows compare (nil = no number)
local function rowsOf(id: string, kind: string, data: any, ctx: any): ({ Row }, { number? })
	local labels = LoadoutModel.RowLabels[kind] or LoadoutModel.RowLabels.Soon
	local rows: { Row } = {}
	local numbers: { number? } = {}
	local function add(index: number, value: string?, amount: number?, change: string?)
		rows[index] = { Label = labels[index], Value = value or NONE, Delta = change }
		numbers[index] = amount
	end
	if kind == "Gun" then
		local passiveIds = WeaponsModel.equippedPassives(id, data)
		local now = WeaponsModel.stats(id, ctx, passiveIds, true).Rows
		local base = WeaponsModel.stats(id, ctx, nil, true).Rows
		local def, plain = definitions(id, data, ctx)
		local function at(rowsList: { any }, index: number): any
			return rowsList[index] or {}
		end
		local rate, baseRate = num(at(now, 4).Number), num(at(base, 4).Number)
		local rpm = if rate ~= nil then math.round(rate * 60) else nil
		local baseRpm = if baseRate ~= nil then math.round(baseRate * 60) else nil
		local range, baseRange = field(def, "Range"), field(plain, "Range")
		add(1, at(now, 1).Value, num(at(now, 1).Number), delta(num(at(now, 1).Number), num(at(base, 1).Number)))
		add(2, at(now, 2).Value, num(at(now, 2).Number), delta(num(at(now, 2).Number), num(at(base, 2).Number)))
		add(3, at(now, 3).Value, num(at(now, 3).Number), delta(num(at(now, 3).Number), num(at(base, 3).Number)))
		add(4, if rpm ~= nil then tostring(rpm) .. " RPM" else nil, rpm, delta(rpm, baseRpm))
		add(5, if range ~= nil then fmt(range) .. " STUDS" else nil, range, delta(range, baseRange))
		add(6, at(now, 5).Value, nil, nil)
	elseif kind == "Utility" then
		local passiveIds = WeaponsModel.equippedPassives(id, data)
		local now = WeaponsModel.stats(id, ctx, passiveIds, true).Rows
		local def, plain = definitions(id, data, ctx)
		local damage, baseDamage = field(def, "Blast.DamageMax"), field(plain, "Blast.DamageMax")
		local radius, baseRadius = field(def, "Blast.Radius"), field(plain, "Blast.Radius")
		local cost, baseCost = field(def, "InkCost"), field(plain, "InkCost")
		local speed, baseSpeed = field(def, "Throw.Speed"), field(plain, "Throw.Speed")
		local fuse, baseFuse = field(def, "Fuse"), field(plain, "Fuse")
		add(1, (now[2] or {}).Value, damage, delta(damage, baseDamage))
		add(2, if radius ~= nil then fmt2(radius) .. " STUDS" else nil, radius, delta(radius, baseRadius, fmt2))
		add(3, if cost ~= nil then fmt(cost) .. " INK" else nil, cost, delta(cost, baseCost))
		add(4, if speed ~= nil then fmt(speed) else nil, speed, delta(speed, baseSpeed))
		add(5, if fuse ~= nil then fmt2(fuse) .. " s" else nil, fuse, delta(fuse, baseFuse, fmt2))
		add(6, (now[5] or {}).Value, nil, nil)
	elseif kind == "Ability" then
		local list = WeaponsModel.abilityRows(id, ctx)
		local function value(label: string): string?
			for _, row in list do
				if row.Label == label then
					return row.Value
				end
			end
			return nil
		end
		local config = ctx.SpecialConfig
		local specials = if type(config) == "table" then config.Specials else nil
		local special = if type(specials) == "table" then specials[id] else nil
		local known = type(special) == "table"
		local area: number? = nil
		if known then
			area = if special.Kind == "Storm" then field(special, "Cloud.Radius") else field(special, "Blast.Radius")
		end
		local fireMode = value("Fire Mode")
		add(1, if known then LoadoutModel.Effects[special.Kind] or (if fireMode ~= nil then string.upper(fireMode) else nil) else nil)
		add(2, value("Damage"))
		add(3, if area ~= nil then fmt2(area) .. " STUDS" else nil, area)
		add(4, if known then value("Lasts") or "INSTANT" else nil)
		add(5, value("Cooldown"))
		add(6, if known then (if type(ctx.AbilityKey) == "string" then ctx.AbilityKey else LoadoutModel.AbilityKey) else nil)
	else
		for index = 1, #labels do
			add(index, NONE)
		end
	end
	return rows, numbers
end

-- the number an arrow compares: rounded to what the card can tell apart (one decimal)
local function round1(value: number): number
	return math.round(value * 10)
end

function LoadoutModel.card(id: string, skinId: string?, data: any, loadout: any, ctx: any): Card
	local kind = LoadoutModel.kindOf(id, ctx)
	local soon = WeaponsModel.isSoon(id)
	local owned = WeaponsModel.owns(id, data, ctx)
	local name = LoadoutModel.name(id, ctx)
	local category = LoadoutModel.categoryOf(id, ctx)
	local title = name
	local skinOwned = true
	if skinId ~= nil and skinId ~= LoadoutModel.DefaultSkin then
		local skins = ctx.Skins
		local skin = if type(skins) == "table" then skins[skinId] else nil
		if type(skin) == "table" and skin.ItemId == id then
			title = name .. " " .. DOT .. " " .. (skin.DisplayName or skinId)
		end
		skinOwned = ownsSkin(data, id, skinId)
	end
	local locked = not soon and (not owned or not skinOwned)
	local rows, numbers = rowsOf(id, kind, data, ctx)
	-- ▲ / ▼ against the item equipped in the same category (same kind of card, not the same item)
	local other = equippedIn(category, if loadout ~= nil then loadout else selectedLoadout(data))
	if other ~= nil and other ~= id and LoadoutModel.kindOf(other, ctx) == kind then
		local _, theirs = rowsOf(other, kind, data, ctx)
		local better = LoadoutModel.Better[kind] or LoadoutModel.Better.Soon
		for index, row in rows do
			local mine, them = numbers[index], theirs[index]
			local sign = better[index] or 0
			if sign ~= 0 and mine ~= nil and them ~= nil then
				local difference = (round1(mine) - round1(them)) * sign
				row.Arrow = if difference > 0 then "Up" elseif difference < 0 then "Down" else nil
			end
		end
	end
	return {
		Id = id,
		SkinId = skinId,
		Name = name,
		Title = title,
		Kills = WeaponsModel.kills(data, id),
		ShowKills = not soon and not locked,
		Tier = LoadoutModel.tierOf(id, ctx),
		Kind = kind,
		Category = category,
		Owned = owned,
		Locked = locked,
		Soon = soon,
		Rows = rows,
		Passives = if soon or kind == "Ability" then {} else WeaponsModel.passives(id, data, ctx),
	}
end

------------------------------------------------------------------------------------------------
-- Buttons
------------------------------------------------------------------------------------------------

local function button(role: string, face: string, text: string, enabled: boolean, kind: string): Button
	return { Role = role, Face = face, Text = text, Coin = false, Enabled = enabled, Kind = kind }
end

local function previewButton(): Button
	return button("Preview", "Purple", "PREVIEW", true, "Preview")
end

function LoadoutModel.buttons(id: string, skinId: string?, view: any, ctx: any): { Button }
	local data = view.Data
	local worn = if view.Loadout ~= nil then view.Loadout else selectedLoadout(data)
	if WeaponsModel.isSoon(id) then
		return { button("Buy", "Grey", "SOON", false, "Soon") }
	end
	local kind = LoadoutModel.kindOf(id, ctx)
	if not WeaponsModel.owns(id, data, ctx) then
		local action = WeaponsModel.button(id, { Data = data, Loadout = worn, Purchase = view.Purchase }, ctx)
		local buy: Button
		if action.Kind == "Pending" then
			buy = button("Buy", "Gold", "BUYING...", false, "Pending")
		elseif action.Kind == "Soon" then
			buy = button("Buy", "Grey", "SOON", false, "Soon") -- not for sale (price 0)
		else
			local price = WeaponsModel.price(id, ctx)
			local purchase = view.Purchase or { Phase = "Idle" }
			local armed = purchase.ItemId == id and purchase.Phase == "Confirm"
			buy = {
				Role = "Buy",
				Face = "Gold",
				Text = if armed then "SURE?" else WeaponsModel.formatCoins(price),
				Coin = not armed,
				Enabled = true,
				Kind = action.Kind, -- "Buy" | "Confirm" | "Need" (WeaponsModel.button)
				Armed = armed,
				Need = math.max(0, price - (num(data.Coins) or 0)),
			}
		end
		return { buy, previewButton() }
	end
	if skinId ~= nil and kind == "Gun" then
		-- skins mode: the previewed skin's Equip (or where a locked one comes from), and WEAPONS back to the guns
		local first: Button
		if ownsSkin(data, id, skinId) then
			local action = WeaponsModel.button(id, { Data = data, Loadout = worn, Purchase = view.Purchase, Skin = skinId }, ctx)
			first = if action.Kind == "Equipped"
				then button("Equip", "Grey", "EQUIPPED", false, "Equipped")
				else button("Equip", "Green", "EQUIP", true, action.Kind)
		else
			local action = WeaponsModel.button(id, { Data = data, Loadout = worn, Purchase = view.Purchase, Skin = skinId }, ctx)
			local source = WeaponsModel.skinSource(skinId, ctx)
			local text = if source.Kind == "Bundle" then "IN BUNDLE" elseif source.Kind == "Crate" then "IN CRATES" else "LOCKED"
			first = button("Equip", "Grey", text, true, action.Kind) -- "Source" | "Bundle": a press shows toast("Source")
			first.Source = source
		end
		return { first, button("Skins", "Blue", "WEAPONS", true, "Weapons") }
	end
	-- items mode: a gun counts as equipped whatever skin it wears
	local list: { Button } = {}
	if WeaponsModel.equipped(id, worn, ctx) then
		table.insert(list, button("Equip", "Grey", "EQUIPPED", false, "Equipped"))
	else
		table.insert(list, button("Equip", "Green", "EQUIP", true, "Equip"))
	end
	table.insert(list, previewButton())
	if kind == "Gun" then
		table.insert(list, button("Skins", "Blue", "SKINS", true, "Skins"))
	end
	return list
end

------------------------------------------------------------------------------------------------
-- Messages and the version line
------------------------------------------------------------------------------------------------

local function sourceText(source: any): string
	local kind = if type(source) == "table" then source.Kind else nil
	local name = if type(source) == "table" and type(source.Name) == "string" then source.Name else ""
	if kind == "Crate" then
		return "Drops from the " .. name
	elseif kind == "Bundle" then
		if string.find(string.lower(name), "bundle", 1, true) ~= nil then
			return "Comes with the " .. name .. " (Shop)"
		end
		return "Comes with the " .. name .. " bundle (Shop)"
	elseif kind == "Coins" then
		return "Sold in the Shop for " .. name .. " coins"
	end
	return "You don't own this skin yet"
end

local function poorText(need: any): string
	local missing = num(need)
	if missing == nil or missing <= 0 then
		return "Not enough coins"
	end
	return "Not enough coins " .. DOT .. " you need " .. WeaponsModel.formatCoins(missing) .. " more"
end

--[[
	kind -> info:
	  "Bought"       { Name }               "Ink Shotgun unlocked!"                             Gold
	  "Equipped"     { Slot }               "Equipped to PRIMARY" / "... ABILITY 1 (your Special)"  Green
	                                        (Slot = a slot key, a category or "Special")
	  "SkinEquipped" { SkinName, Name }     "Rice Paper skin on Ink AK"                          Green
	  "Poor"         { Need }               "Not enough coins · you need 400 more"               Red
	  "Refused"      { Reason, Need?, Text? } the server's reason (PurchaseReasons; InsufficientFunds with a Need
	                                        reads like "Poor"), else Text, else "Purchase failed" Red
	  "Source"       { Source = {Kind, Name} } "Drops from the Koi Crate" / "Comes with the ... (Shop)" Gold
	  "Crate"        { Name }   "Bundle" { Name }   the same two texts from a name             Gold
	  "Currency"     -                      "Coin & gem store: coming soon"                      White
	  "Soon"         -                      "More abilities are on the way"                      White
	  "SoonSlot"     -                      "Ability slots 2 and 3 open when new abilities arrive" White
	  "NotSaved"     { Reason? }            "Loadout not saved (Reason)"                         Red
	  anything else  { Text? }              Text                                                 White
]]
function LoadoutModel.toast(kind: string, info: any?): (string, string)
	local i: any = if type(info) == "table" then info else {}
	if kind == "Bought" then
		return tostring(i.Name or "Item") .. " unlocked!", "Gold"
	elseif kind == "Equipped" then
		local slot = if type(i.Slot) == "string" then i.Slot elseif type(i.SlotKey) == "string" then i.SlotKey else ""
		if slot == "Special" or LoadoutModel.categoryOfSlot(slot) == "Ability" then
			return "Equipped to ABILITY 1 (your Special)", "Green"
		end
		return "Equipped to " .. (LoadoutModel.SlotLabels[slot] or string.upper(slot)), "Green"
	elseif kind == "SkinEquipped" then
		return tostring(i.SkinName or "Default") .. " skin on " .. tostring(i.Name or "your gun"), "Green"
	elseif kind == "Poor" then
		return poorText(i.Need), "Red"
	elseif kind == "Refused" then
		local reason = if type(i.Reason) == "string" then i.Reason else nil
		if reason == "InsufficientFunds" and num(i.Need) ~= nil then
			return poorText(i.Need), "Red"
		end
		local text = if reason ~= nil then LoadoutModel.PurchaseReasons[reason] else nil
		return text or (if type(i.Text) == "string" then i.Text else "Purchase failed"), "Red"
	elseif kind == "Source" then
		return sourceText(i.Source), "Gold"
	elseif kind == "Crate" or kind == "Bundle" then
		return sourceText({ Kind = kind, Name = i.Name }), "Gold"
	elseif kind == "Currency" then
		return "Coin & gem store: coming soon", "White"
	elseif kind == "Soon" then
		return "More abilities are on the way", "White"
	elseif kind == "SoonSlot" then
		return "Ability slots 2 and 3 open when new abilities arrive", "White"
	elseif kind == "NotSaved" then
		return "Loadout not saved" .. (if type(i.Reason) == "string" then " (" .. i.Reason .. ")" else ""), "Red"
	end
	return (if type(i.Text) == "string" then i.Text else ""), "White"
end

-- (D17 A) "v<place version> (BETA) • <country> • <ping>ms"; a missing country or ping leaves its part out.
function LoadoutModel.version(placeVersion: number?, country: string?, pingMs: number?): string
	local parts = { "v" .. tostring(math.max(0, math.floor(num(placeVersion) or 0))) .. " (BETA)" }
	if type(country) == "string" then
		local code = trim(country)
		if code ~= "" then
			table.insert(parts, LoadoutModel.Countries[string.upper(code)] or code)
		end
	end
	local ping = num(pingMs)
	if ping ~= nil and ping >= 0 then
		table.insert(parts, tostring(math.round(ping)) .. "ms")
	end
	return table.concat(parts, " " .. BULLET .. " ")
end

return LoadoutModel
