--!strict
--[[
	WeaponsFinalModel — the FinalWeapons Weapons screen's pure data (FinalWeapons build, wf-screen, 2026-11-04;
	reference/final_weapons/PLAN.md §3 copy fixes, §4, §5e, §8 D2 D3 D6 D7 D9 D10 D12 D21 D28, every ★ applied;
	API: reference/final_weapons/build/screen/API.md). No instances: specs test it on plain tables. It reuses
	WeaponsModel (items, owning, prices, kills, passives, toggles), LoadoutModel (names, tiers, kinds, the card rows)
	and WeaponsMinModel (worn skin per gun, the skins order, passives rows) unchanged, and adds what the Figma frame
	shows: the card colours (the frame's five = ItemRarity), "Lvl" from kills (D6), the two stat panels (D7: the right
	one FIRE RATE / RANGE / FIRE MODE) with the D21 fixes (ability cooldown from SpecialConfig, key X, the RPG's
	sustained DPS + COOLDOWN), the side buttons' rule (D12: hidden until usable) and the screen's texts.

	Arguments are always (id, data, ctx, extra?). ctx = LobbyController's Weapons ctx (Catalog, Skins, Weapons, Stats,
	WeaponStats, Passives, Rarity, Crates, Bundles, SpecialConfig). data = ProfileAdapter.LobbyData. loadout (optional)
	= the selected loadout; default data.Loadouts[data.Selected].
	Owner: wf-screen (reference/final_weapons/build/screen/CHANGES.md).
]]

local LobbyController = script.Parent
local WeaponsModel = require(LobbyController.WeaponsModel) :: any
local LoadoutModel = require(LobbyController.LoadoutModel) :: any
local WeaponsMinModel = require(LobbyController.WeaponsMinModel) :: any

local Model = {}

Model.Tabs = table.freeze({ "Primary", "Secondary", "Utility", "Ability" })
Model.TabLabels = table.freeze({ "PRIMARY", "SECONDARY", "UTILITY", "ABILITY" })
Model.Rarities = table.freeze({ "Common", "Uncommon", "Rare", "Epic", "Legendary" }) -- no Mythic yet (D4)
Model.DefaultSkin = "Default"
Model.MaxLevel = 50
Model.KillsPerLevel = 5
-- (D21) the Special's key; (2026-11-13, audit Modular client_ui_lobby#46) read from Shared.Input.KeyBinds (the Special's
-- default binding: "X" today), "–" if it can't be read
Model.AbilityKey = (function(): string
	local ok, text = pcall(function(): string
		local KeyBinds = require(game:GetService("ReplicatedStorage").Shared.Input.KeyBinds) :: any
		return KeyBinds.DisplayName(KeyBinds.ById.Special.Default[1])
	end)
	return if ok and type(text) == "string" and text ~= "" then text else "–"
end)()
Model.None = "–"
Model.DOT = "·"

-- (D3) the frame's five card colours = the game's item rarities exactly (ItemRarity); skins use the same five;
-- SOON cards are dark (D28)
Model.Colors = table.freeze({
	Common = table.freeze({ Plate = Color3.fromHex("4d4d4d"), Face = Color3.fromHex("e9e9e9"), Accent = Color3.fromHex("d1d1d1") }),
	Uncommon = table.freeze({ Plate = Color3.fromHex("44be5a"), Face = Color3.fromHex("01f511"), Accent = Color3.fromHex("b1f1b5") }),
	Rare = table.freeze({ Plate = Color3.fromHex("4467be"), Face = Color3.fromHex("0192f5"), Accent = Color3.fromHex("b1d7f1") }),
	Epic = table.freeze({ Plate = Color3.fromHex("7844be"), Face = Color3.fromHex("bc01f5"), Accent = Color3.fromHex("e2b1f1") }),
	Legendary = table.freeze({ Plate = Color3.fromHex("c58c3c"), Face = Color3.fromHex("f58f01"), Accent = Color3.fromHex("f1d6b1") }),
	Soon = table.freeze({ Plate = Color3.fromHex("3a3a3a"), Face = Color3.fromHex("5b5b5b"), Accent = Color3.fromHex("8c8c8c") }),
} :: { [string]: { Plate: Color3, Face: Color3, Accent: Color3 } })

-- Rarity.lua's 1-5 stars (a skin's tag)
Model.Stars = table.freeze({ Common = 1, Uncommon = 2, Rare = 3, Epic = 4, Legendary = 5 } :: { [string]: number })

-- the stat panels' labels per kind: { Label, Short (touch, D15) }
Model.Labels = table.freeze({
	Gun = table.freeze({
		{ "DAMAGE PER SECOND", "DPS" },
		{ "DAMAGE", "DAMAGE" },
		{ "HEADSHOT DAMAGE", "HEADSHOT" },
		{ "FIRE RATE · RPM", "RPM" },
		{ "RANGE · STUDS", "RANGE" },
		{ "FIRE MODE", "MODE" },
	}),
	Utility = table.freeze({
		{ "MAX DAMAGE", "DAMAGE" },
		{ "BLAST RADIUS", "RADIUS" },
		{ "INK COST", "INK" },
		{ "THROW SPEED", "SPEED" },
		{ "FUSE", "FUSE" },
		{ "TYPE", "TYPE" },
	}),
	Ability = table.freeze({
		{ "MAX DAMAGE", "DAMAGE" },
		{ "AREA · STUDS", "AREA" },
		{ "LASTS", "LASTS" },
		{ "COOLDOWN", "COOLDOWN" },
		{ "EFFECT", "EFFECT" },
		{ "KEY", "KEY" },
	}),
} :: { [string]: { { string } } })
Model.CooldownLabel = table.freeze({ "COOLDOWN", "COOLDOWN" })

-- FIRE MODE words (WeaponStats.fireMode, upper case); a Blaster's "SINGLE" is its rocket
Model.FireModes = table.freeze({ SINGLE = "SINGLE", AUTO = "AUTO", BURST = "BURST", PUMP = "PUMP", CHARGE = "CHARGE", SEMI = "SEMI" } :: { [string]: string })
Model.Effects = table.freeze({ Slam = "SLAM", Storm = "STORM" } :: { [string]: string })

------------------------------------------------------------------------------------------------
-- helpers
------------------------------------------------------------------------------------------------

local function num(value: any): number?
	return if type(value) == "number" and value == value and math.abs(value) ~= math.huge then value else nil
end

local function fmtCoins(n: number): string
	return WeaponsModel.formatCoins(math.max(0, n))
end
Model.fmt = fmtCoins

-- whole numbers bare, else one decimal (WeaponsModel / LoadoutModel's card format)
local function fmt1(value: number): string
	if math.abs(value - math.round(value)) < 0.05 then
		return tostring(math.round(value))
	end
	return string.format("%.1f", value)
end

-- the profile with every table the old models index (specs pass partial tables)
local function norm(data: any): any
	local d: any = if type(data) == "table" then data else {}
	if type(d.Owned) == "table" and type(d.WeaponKills) == "table" and type(d.Passives) == "table" and type(d.Seen) == "table"
		and type(d.Loadouts) == "table" and num(d.Coins) ~= nil then
		return d
	end
	local copy = table.clone(d)
	copy.Owned = if type(d.Owned) == "table" then d.Owned else {}
	copy.WeaponKills = if type(d.WeaponKills) == "table" then d.WeaponKills else {}
	copy.Passives = if type(d.Passives) == "table" then d.Passives else {}
	copy.Seen = if type(d.Seen) == "table" then d.Seen else {}
	copy.Loadouts = if type(d.Loadouts) == "table" then d.Loadouts else {}
	copy.Selected = num(d.Selected) or 1
	copy.Coins = num(d.Coins) or 0
	return copy
end
Model.norm = norm

local function loadoutOf(data: any, loadout: any?): any
	if type(loadout) == "table" then
		return loadout
	end
	local d = norm(data)
	local index = num(d.Selected) or 1
	local chosen = d.Loadouts[index]
	return if type(chosen) == "table" then chosen else {}
end
Model.loadoutOf = loadoutOf

local function safe<T>(fn: any, fallback: T, ...: any): T
	local ok, value = pcall(fn, ...)
	if ok and value ~= nil then
		return value
	end
	return fallback
end

------------------------------------------------------------------------------------------------
-- small rules
------------------------------------------------------------------------------------------------

function Model.colors(rarity: string?): (Color3, Color3)
	local c = (if rarity ~= nil then Model.Colors[rarity] else nil) or Model.Colors.Common
	return c.Plate, c.Face
end

-- (2026-11-10) the card texture's corner accent: each rarity's light colour (your cards' Triangle fills)
function Model.accent(rarity: string?): Color3
	local c = (if rarity ~= nil then Model.Colors[rarity] else nil) or Model.Colors.Common
	return c.Accent
end

-- (D6) a level from that item's kills: 1 + floor(kills / 5), max 50 (the passive tiers fall at Lvl 3 / 11 / 31)
function Model.level(kills: number?): number
	local k = math.max(0, math.floor(num(kills) or 0))
	return math.min(Model.MaxLevel, 1 + math.floor(k / Model.KillsPerLevel))
end

function Model.levelText(kills: number?): string
	return "Lvl: " .. tostring(Model.level(kills))
end

function Model.kills(id: string, data: any): number
	return safe(WeaponsModel.kills, 0, norm(data), id)
end

function Model.price(id: string, ctx: any): number
	return safe(WeaponsModel.price, 0, id, ctx)
end

function Model.need(id: string, data: any, ctx: any): number
	return math.max(0, Model.price(id, ctx) - (num(norm(data).Coins) or 0))
end

function Model.tabOf(id: string, ctx: any): number?
	local ok, tab = pcall(WeaponsMinModel.tabOf, id, ctx)
	return if ok then tab else nil
end

function Model.isSoon(id: string): boolean
	return WeaponsModel.isSoon(id) == true
end

function Model.kindOf(id: string, ctx: any): string
	return safe(LoadoutModel.kindOf, "Soon", id, ctx)
end

function Model.name(id: string, ctx: any): string
	return safe(LoadoutModel.name, id, id, ctx)
end

function Model.rarityOf(id: string, ctx: any): string?
	if Model.isSoon(id) then
		return nil
	end
	return safe(LoadoutModel.tierOf, "Common", id, ctx)
end

local function rank(rarity: string?): number
	return (if rarity ~= nil then table.find(Model.Rarities, rarity) else nil) or 0
end

-- (D21) an ability's lock after use: SpecialConfig.Specials.<Id>.Cooldown (20 s / 16 s)
function Model.abilityCooldown(id: string, ctx: any): number?
	local config = if type(ctx) == "table" then ctx.SpecialConfig else nil
	local specials = if type(config) == "table" then config.Specials else nil
	local special = if type(specials) == "table" then specials[id] else nil
	return if type(special) == "table" then num(special.Cooldown) else nil
end

------------------------------------------------------------------------------------------------
-- Items (D2): the tab's items, owned first, then by price, then rarity, then today's order; SOON last
------------------------------------------------------------------------------------------------

export type Item = {
	Id: string,
	Name: string,
	Rarity: string?,
	Kind: string,
	Owned: boolean,
	Locked: boolean,
	Soon: boolean,
	Price: number,
	Kills: number,
	Lvl: number,
	LvlText: string,
	InLoadout: boolean,
}

function Model.item(id: string, data: any, ctx: any, loadout: any?): Item
	local d = norm(data)
	local soon = Model.isSoon(id)
	local owned = not soon and safe(WeaponsModel.owns, false, id, d, ctx) == true
	local kills = Model.kills(id, d)
	local worn = loadoutOf(d, loadout)
	return {
		Id = id,
		Name = Model.name(id, ctx),
		Rarity = Model.rarityOf(id, ctx),
		Kind = Model.kindOf(id, ctx),
		Owned = owned,
		Locked = not owned and not soon,
		Soon = soon,
		Price = Model.price(id, ctx),
		Kills = kills,
		Lvl = Model.level(kills),
		LvlText = if soon then "SOON" else Model.levelText(kills),
		InLoadout = owned and safe(WeaponsModel.equipped, false, id, worn, ctx) == true,
	}
end

function Model.items(tab: number | string, data: any, ctx: any, loadout: any?): { Item }
	local key = if type(tab) == "number" then Model.Tabs[tab] else tab
	if key == "Abilities" or key == "Special" then
		key = "Ability"
	end
	if key == nil or table.find(Model.Tabs, key) == nil then
		return {}
	end
	local d = norm(data)
	local ids = safe(WeaponsModel.items, {}, if key == "Ability" then "Abilities" else key, d, ctx)
	local list: { Item } = {}
	local order: { [string]: number } = {}
	for index, id in ids do
		order[id] = index
		table.insert(list, Model.item(id, d, ctx, loadout))
	end
	table.sort(list, function(a: Item, b: Item): boolean
		if a.Soon ~= b.Soon then
			return not a.Soon
		end
		if a.Owned ~= b.Owned then
			return a.Owned
		end
		if a.Price ~= b.Price then
			return a.Price < b.Price
		end
		local ra, rb = rank(a.Rarity), rank(b.Rarity)
		if ra ~= rb then
			return ra < rb
		end
		return (order[a.Id] or 0) < (order[b.Id] or 0)
	end)
	return list
end

------------------------------------------------------------------------------------------------
-- Stats (D7, D21): six rows, the left panel then the right
------------------------------------------------------------------------------------------------

export type StatRow = { Label: string, Short: string, Value: string }

local function row(labels: { string }, value: string?): StatRow
	return { Label = labels[1], Short = labels[2], Value = if value ~= nil and value ~= "" then value else Model.None }
end

-- the card's text without its unit words ("600 RPM" -> "600", "21 x8" -> "21×8", "0.95 s" -> "0.95s")
local function bare(value: any): string?
	if type(value) ~= "string" or value == "" or value == LoadoutModel.None then
		return nil
	end
	local text = value
	text = string.gsub(text, "%s*→.*$", "") -- "140 → 40" -> "140"
	text = string.gsub(text, "%s+RPM$", "")
	text = string.gsub(text, "%s+STUDS$", "")
	text = string.gsub(text, "%s+INK$", "")
	text = string.gsub(text, "%s+x(%d+)", "×%1")
	text = string.gsub(text, "%s+/s$", "/s")
	text = string.gsub(text, "(%d)%s+s$", "%1s")
	return text
end
Model.bare = bare

local function definitionOf(id: string, ctx: any): any?
	local stats = if type(ctx) == "table" then ctx.WeaponStats else nil
	if stats == nil then
		return nil
	end
	local ok, definition = pcall(stats.definition, id, ctx.Stats or {})
	return if ok then definition else nil
end

local function fireModeText(id: string, ctx: any, cardValue: string?): string?
	local definition = definitionOf(id, ctx)
	local word = if cardValue ~= nil then string.upper(cardValue) else nil
	if type(definition) == "table" and definition.Archetype == "Blaster" and (word == nil or word == "SINGLE") then
		return "ROCKET"
	end
	return word
end

function Model.stats(id: string, data: any, ctx: any): { StatRow }
	local d = norm(data)
	local kind = Model.kindOf(id, ctx)
	local rows: { StatRow } = {}
	if kind == "Soon" or Model.isSoon(id) then
		for i, labels in Model.Labels.Ability do
			rows[i] = row(labels, nil)
		end
		return rows
	end
	local ok, card = pcall(LoadoutModel.card, id, nil, d, {}, ctx)
	local cardRows = if ok and type(card) == "table" and type(card.Rows) == "table" then card.Rows else {}
	local function value(i: number): string?
		local r = cardRows[i]
		return if type(r) == "table" then bare(r.Value) else nil
	end
	if kind == "Gun" then
		local labels = Model.Labels.Gun
		local definition = definitionOf(id, ctx)
		local cooldown = if type(definition) == "table" then num(definition.Cooldown) else nil
		if cooldown ~= nil and cooldown > 0 then
			-- (D21) a gun with a cooldown (the RPG, 8 s): its sustained DPS, and COOLDOWN in place of FIRE RATE
			local stats = ctx.WeaponStats
			local pellets = if stats ~= nil then safe(stats.pellets, 1, definition) else 1
			local damage = num(definition.Damage) or 0
			local interval = num(definition.FireInterval) or 0
			local sustained = damage * pellets / math.max(cooldown, interval, 0.01)
			rows[1] = row(labels[1], fmt1(sustained))
			rows[2] = row(labels[2], value(2))
			rows[3] = row(labels[3], value(3))
			rows[4] = row(Model.CooldownLabel, fmt1(cooldown) .. "s")
			rows[5] = row(labels[5], value(5))
			rows[6] = row(labels[6], fireModeText(id, ctx, value(6)))
		else
			for i = 1, 5 do
				rows[i] = row(labels[i], value(i))
			end
			rows[6] = row(labels[6], fireModeText(id, ctx, value(6)))
		end
	elseif kind == "Utility" then
		local labels = Model.Labels.Utility
		for i = 1, 6 do
			local v = value(i)
			if i == 6 and v ~= nil then
				v = string.upper(v)
			end
			rows[i] = row(labels[i], v)
		end
	else
		-- an ability (D21): SpecialConfig numbers, the real cooldown, key X
		local labels = Model.Labels.Ability
		local config = if type(ctx) == "table" then ctx.SpecialConfig else nil
		local specials = if type(config) == "table" then config.Specials else nil
		local special = if type(specials) == "table" then specials[id] else nil
		local blast = type(special) == "table" and type(special.Blast) == "table"
		rows[1] = row(if blast then labels[1] else { "DAMAGE", "DAMAGE" }, value(2))
		rows[2] = row(labels[2], value(3))
		rows[3] = row(labels[3], value(4))
		local cooldown = Model.abilityCooldown(id, ctx)
		rows[4] = row(labels[4], if cooldown ~= nil then fmt1(cooldown) .. "s" else nil)
		local effect = if type(special) == "table" then Model.Effects[special.Kind] else nil
		rows[5] = row(labels[5], effect or value(1))
		rows[6] = row(labels[6], if type(special) == "table" then Model.AbilityKey else nil)
	end
	for i = 1, 6 do
		if rows[i] == nil then
			rows[i] = row({ "", "" }, nil)
		end
	end
	return rows
end

------------------------------------------------------------------------------------------------
-- Skins (D9) and passives (D10)
------------------------------------------------------------------------------------------------

export type Skin = {
	SkinId: string,
	Name: string,
	Rarity: string,
	Stars: number?,
	Owned: boolean,
	Worn: boolean,
	Source: { Kind: string, Name: string },
	SourceText: string,
}

-- a locked skin card's line: where it drops ("KOI CRATE", "TEST BUNDLE")
function Model.sourceText(source: any): string
	if type(source) ~= "table" or type(source.Name) ~= "string" then
		return ""
	end
	if source.Kind == "Crate" or source.Kind == "Bundle" then
		return string.upper(source.Name)
	elseif source.Kind == "Coins" then
		return source.Name
	end
	return ""
end

function Model.wornSkin(id: string, data: any, ctx: any, loadout: any?): string
	return safe(WeaponsMinModel.wornSkin, Model.DefaultSkin, id, norm(data), loadoutOf(data, loadout), ctx)
end

-- today's order (Default, owned rarest first, locked rarest first); {} with only Default (the grenade, abilities)
function Model.skins(id: string, data: any, ctx: any, loadout: any?): { Skin }
	local list = safe(WeaponsMinModel.skins, {}, id, norm(data), loadoutOf(data, loadout), ctx)
	local out: { Skin } = {}
	for _, s in list do
		local rarity = if type(s.Rarity) == "string" then s.Rarity else "Common"
		local source = if type(s.Source) == "table" then s.Source else { Kind = "None", Name = "" }
		table.insert(out, {
			SkinId = s.SkinId,
			Name = s.Name,
			Rarity = rarity,
			Stars = if s.SkinId == Model.DefaultSkin then nil else (Model.Stars[rarity] or 1),
			Owned = s.Owned == true,
			Worn = s.Worn == true,
			Source = source,
			SourceText = Model.sourceText(source),
		})
	end
	return out
end

export type Passive = { Id: string, Name: string, Text: string, Detail: string, Need: number, Have: number, Unlocked: boolean,
	On: boolean }

function Model.passives(id: string, data: any, ctx: any): { Passive }
	local list = safe(WeaponsMinModel.passives, {}, id, norm(data), ctx)
	local out: { Passive } = {}
	for _, p in list do
		table.insert(out, {
			Id = p.Id,
			Name = p.Name,
			Text = p.Text,
			Detail = p.Detail,
			Need = p.Need,
			Have = p.Have,
			Unlocked = p.Unlocked == true,
			On = p.On == true,
		})
	end
	return out
end

function Model.passiveCount(id: string, data: any): number
	return #safe(WeaponsModel.equippedPassives, {}, id, norm(data))
end

-- the new list after a press on passive `passiveId`, or (nil, reason) — WeaponsModel.toggle
function Model.toggle(id: string, passiveId: string, data: any, ctx: any): ({ string }?, string?)
	local ok, list, reason = pcall(WeaponsModel.toggle, id, passiveId, norm(data), ctx)
	if not ok then
		return nil, "Error"
	end
	return list, reason
end

------------------------------------------------------------------------------------------------
-- Side buttons (D12: hidden until usable)
------------------------------------------------------------------------------------------------

-- (2026-11-08, the reworked frame) the bottom row: FAVORITE | EDIT (SKINS' button, also for a gun with only passives) | PREVIEW,
-- the coin pill (BUY) on a locked item; in the skins view EDIT reads ALL GUNS and PASSIVES takes FAVORITE's place
function Model.side(id: string, data: any, ctx: any, view: string?): { Buy: boolean, Skins: boolean, Passives: boolean, Favorite: boolean }
	local d = norm(data)
	if view == "Skins" then
		return { Buy = false, Skins = true, Passives = #Model.passives(id, d, ctx) > 0, Favorite = false }
	end
	if Model.isSoon(id) then
		return { Buy = false, Skins = false, Passives = false, Favorite = false }
	end
	local owned = safe(WeaponsModel.owns, false, id, d, ctx) == true
	local kind = Model.kindOf(id, ctx)
	local weapon = kind == "Gun" or kind == "Utility"
	return {
		Buy = not owned and Model.price(id, ctx) > 0,
		Skins = owned and weapon and (#Model.skins(id, d, ctx) > 0 or #Model.passives(id, d, ctx) > 0),
		Passives = false,
		Favorite = owned and weapon,
	}
end

-- (2026-11-08) a locked card's line: "Ink Sniper" -> "SNIPER"
function Model.shortName(name: string?): string
	return (string.gsub(string.upper(name or ""), "^INK%s+", ""))
end

-- (2026-11-08) FAVORITE: LobbyData.Favorites = { [itemId] = true } (ProfileAdapter)
function Model.isFavorite(id: string, data: any): boolean
	local favorites = if type(data) == "table" then data.Favorites else nil
	return type(favorites) == "table" and favorites[id] == true
end

------------------------------------------------------------------------------------------------
-- Texts
------------------------------------------------------------------------------------------------

--[[
	kind -> info:
	  "Bought"   { Name }        "INK SNIPER IS YOURS · pick it in your loadout when you join a match" (no Equip, 10-29)
	  "Worn"     { Name, SkinName }   "Ink AK now wears Koi Pond"
	  "Soon"                     "Rain Cloud and Splash are on their way"
	  "Poor"     { Need }        "Not enough coins"           (the line under BUY)
	  "Source"   { Source }      "Drops from the Koi Crate" / "Comes with the TEST BUNDLE (Shop)"
	  "BuyFirst" { Name }        "Buy the Ink Sniper first to wear its skins"
	  "PassiveOn" / "PassiveOff" { Name, Detail }   "PassiveLocked" { Name, Need }   "PassiveFull"
	  "CoinsSoon" / "GemsSoon"   "Buying coins - coming soon" / "Gems - coming soon"
	  "TestSoon"                 "Rain Cloud can't be tested yet"
	  anything else { Text }     Text
]]
function Model.toast(kind: string, info: any?): string
	local i: any = if type(info) == "table" then info else {}
	if kind == "Bought" then
		return string.upper(tostring(i.Name or "It")) .. " IS YOURS " .. Model.DOT .. " pick it in your loadout when you join a match"
	elseif kind == "Worn" then
		return tostring(i.Name or "Your gun") .. " now wears " .. tostring(i.SkinName or "Default")
	elseif kind == "Soon" then
		local names = LoadoutModel.SoonNames or {}
		return tostring(names.Soon1 or "Rain Cloud") .. " and " .. tostring(names.Soon2 or "Splash") .. " are on their way"
	elseif kind == "Poor" then
		return "Not enough coins"
	elseif kind == "Source" then
		return safe(LoadoutModel.toast, "You don't own this skin yet", "Source", { Source = i.Source })
	elseif kind == "BuyFirst" then
		return "Buy the " .. tostring(i.Name or "gun") .. " first to wear its skins"
	elseif kind == "PassiveOn" or kind == "PassiveOff" or kind == "PassiveLocked" or kind == "PassiveFull" then
		return safe(WeaponsMinModel.toast, "", kind, i)
	elseif kind == "CoinsSoon" then
		return "Buying coins - coming soon"
	elseif kind == "GemsSoon" then
		return "Gems - coming soon"
	elseif kind == "TestSoon" then
		return tostring(i.Name or "It") .. " can't be tested yet"
	end
	return if type(i.Text) == "string" then i.Text else ""
end

-- the controller's Notice texts in this screen's words: (text, kind, boughtName?)
function Model.notice(text: string, kind: string?): (string, string, string?)
	local name = string.match(text, "^(.-) unlocked!")
	if name ~= nil and name ~= "" then
		return Model.toast("Bought", { Name = name }), "Good", name
	end
	return text, if kind == "Error" then "Error" elseif kind == "Good" then "Good" else "Info", nil
end

return table.freeze(Model)
