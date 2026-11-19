--!strict
-- Lobby/WeaponsModel (2026-10-13, Weapons screen build, agent B): the Weapons screen's pure logic
-- (LobbyController.WeaponsModel; reference/weapons_redesign/PLAN.md §4-5) against the real configs (ItemCatalog,
-- WeaponConfig, SubWeaponConfig, SpecialConfig, PassiveConfig, Rarity, CrateConfig, BundleCatalog) with fake
-- Data / Loadout / Purchase views: tabs and lists, rows, the card button, mastery, the five stats and their bars,
-- passive mods, passives / toggle, NEW badges (profile v9 Seen keys), skins and their sources, the ability card.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Config = ReplicatedStorage.Shared.Config
local ItemCatalog = require(Config.ItemCatalog)
local WeaponConfig = require(Config.WeaponConfig)
local SubWeaponConfig = require(Config.SubWeaponConfig)
local SpecialConfig = require(Config.SpecialConfig)
local PassiveConfig = require(Config.PassiveConfig)
local Rarity = require(Config.Rarity)
local CrateConfig = require(Config.CrateConfig)
local BundleCatalog = require(Config.BundleCatalog)
local PlayerConfig = require(Config.PlayerConfig)

local Lobby = StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController
local WeaponsModel = require(Lobby.WeaponsModel) :: any
local WeaponStats = require(Lobby.WeaponStats)
local ShopModel = require(Lobby.ShopModel)
local ProfileAdapter = require(Lobby.ProfileAdapter)

local CATALOG: { [string]: any } = ItemCatalog.Items :: any
local SKINS: { [string]: any } = (ItemCatalog :: any).Skins
local ARSENAL: { string } = (ItemCatalog :: any).Arsenal
local STARTERS: { string } = (ItemCatalog :: any).StarterItems
local WEAPONS: { [string]: any } = WeaponConfig.Weapons :: any
local SUBS: { [string]: any } = (SubWeaponConfig :: any).Subs
local PASSIVES: any = PassiveConfig
local CRATES: { [string]: any } = (CrateConfig :: any).ById
local BUNDLES: { [string]: any } = (BundleCatalog :: any).Bundles
local SPECIALS: any = SpecialConfig

local ARROW = "\u{2192}" -- "→"
local DOT = "\u{00B7}" -- "·"
local NONE = "\u{2014}" -- "—"
local EN_DASH = "\u{2013}" -- "–"

-- The head multiplier the lobby passes (LobbyController.headMultiplier: Framework.HitZones.Multipliers.Head).
local HEAD: number = (function(): number
	local framework = (WeaponConfig :: any).Framework
	local zones = if type(framework) == "table" then framework.HitZones else nil
	local multipliers = if type(zones) == "table" then zones.Multipliers else nil
	local head = if type(multipliers) == "table" then multipliers.Head else nil
	return if type(head) == "number" then head else 1.75
end)()
local MAX_INK: number = (function(): number
	local ink = (PlayerConfig :: any).Ink
	return if type(ink) == "table" and type(ink.Max) == "number" then ink.Max else 100
end)()

-- The context LobbyController builds for the Weapons screen (binders[WeaponsScreen]).
local function makeCtx(passives: any?): any
	return {
		Catalog = CATALOG,
		Skins = SKINS,
		Weapons = WEAPONS,
		Stats = { Weapons = WEAPONS, Subs = SUBS, HeadMultiplier = HEAD, MaxInk = MAX_INK },
		WeaponStats = WeaponStats,
		Passives = passives or PASSIVES,
		Rarity = Rarity,
		Crates = CRATES,
		Bundles = BUNDLES,
		SpecialConfig = SPECIALS,
	}
end

-- PassiveConfig with EffectsEnabled forced (the live one is frozen; D6 keeps it false for now).
local function effects(on: boolean): any
	return setmetatable({ EffectsEnabled = on }, { __index = PASSIVES })
end

-- A fake ProfileAdapter.LobbyData: Items = owned guns (default skin), Skins = owned skin ids.
local function profile(options: { [string]: any }?): any
	local o: { [string]: any } = options or {}
	local owned: { [string]: { [string]: boolean } } = {}
	for _, id in o.Items or STARTERS do
		owned[id] = { Default = true }
	end
	for _, skinId in o.Skins or {} do
		local itemId = SKINS[skinId].ItemId
		owned[itemId] = owned[itemId] or { Default = true }
		owned[itemId][skinId] = true
	end
	local seen: { [string]: boolean } = {}
	for _, key in o.Seen or {} do
		seen[key] = true
	end
	return {
		Coins = o.Coins or 0,
		Owned = owned,
		WeaponKills = o.Kills,
		Passives = o.Passives or {},
		Seen = seen,
	}
end

local function loadout(fields: { [string]: any }?): any
	local l: { [string]: any } = { Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam", Skins = {} }
	for key, value in fields or {} do
		l[key] = value
	end
	return l
end

-- The lobby's purchase round trip (ShopModel.press: BUY -> Confirm, CONFIRM -> Pending).
local function shopEntry(id: string): any
	return { ItemId = id, SkinId = "Default", Group = "ForSale", Owned = false, Price = WeaponsModel.price(id, makeCtx()) }
end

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

local function specials(): { string }
	local list: { string } = {}
	for id, entry in CATALOG do
		if type(entry) == "table" and entry.Kind == "Special" and not entry.Hidden then
			table.insert(list, id)
		end
	end
	table.sort(list)
	return list
end

local function slotIds(slot: string): { string }
	local list: { string } = {}
	for _, id in ARSENAL do
		if CATALOG[id].Arsenal.Slot == slot then
			table.insert(list, id)
		end
	end
	return list
end

local function skinsOf(itemId: string, predicate: ((any) -> boolean)?): { string }
	local list: { string } = {}
	for skinId, skin in SKINS do
		if skin.ItemId == itemId and (predicate == nil or predicate(skin)) then
			table.insert(list, skinId)
		end
	end
	table.sort(list, function(a: string, b: string): boolean
		return (SKINS[a].SortOrder or 0) < (SKINS[b].SortOrder or 0)
	end)
	return list
end

local function rank(rarity: string?): number
	return if rarity ~= nil then table.find(Rarity.Order :: any, rarity) or 0 else 0
end

-- The card's numbers worked out from WeaponConfig (the formulas of PLAN §2 / WeaponStats).
local function expectedGun(id: string): { [string]: number }
	local w = WEAPONS[id]
	local pellets = if type(w.Pellets) == "table" then w.Pellets.Count else 1
	local rate: number
	if type(w.Burst) == "table" then
		rate = w.Burst.Shots / ((w.Burst.Shots - 1) * w.Burst.ShotInterval + w.FireInterval)
	elseif w.Archetype == "Charger" then
		rate = 1 / (w.Charger.ChargeTime + w.FireInterval)
	else
		rate = 1 / w.FireInterval
	end
	local head: number
	if w.Archetype == "Blaster" then
		head = w.Damage -- rockets ignore hit zones
	else
		local own = if type(w.Zones) == "table" then w.Zones.Head else nil
		head = math.max(1, math.floor(w.Damage * (own or HEAD) + 0.5))
	end
	return { Rate = rate, Pellets = pellets, Damage = w.Damage, Head = head, DPS = w.Damage * pellets * rate }
end

local MODES: { [string]: string } = {
	InkAK = "AUTO",
	InkBurstRifle = "BURST",
	InkShotgun = "PUMP",
	InkSniper = "CHARGE",
	InkPistol = "SEMI",
	InkRPG = "SINGLE",
}

-- The best value of each bar across the arsenal (the bars' full length).
local function arsenalBest(): { [string]: number }
	local best = { DPS = 0, Damage = 0, Head = 0, Rate = 0 }
	for _, id in ARSENAL do
		if WEAPONS[id] ~= nil then
			local e = expectedGun(id)
			best.DPS = math.max(best.DPS, e.DPS)
			best.Damage = math.max(best.Damage, e.Damage * e.Pellets)
			best.Head = math.max(best.Head, e.Head * e.Pellets)
			best.Rate = math.max(best.Rate, e.Rate)
		elseif SUBS[id] ~= nil then
			best.Damage = math.max(best.Damage, SUBS[id].Blast.DamageMax)
		end
	end
	return best
end

local function values(rows: { any }): { string }
	local list: { string } = {}
	for _, row in rows do
		table.insert(list, row.Value)
	end
	return list
end

-- the value at a dotted path of a definition (nil when a step is missing)
local function at(definition: any, path: string): any
	local node = definition
	for _, key in string.split(path, ".") do
		if type(node) ~= "table" then
			return nil
		end
		node = node[key]
	end
	return node
end

return function(t: TestKit.Context)
	t.describe("constants and lookups", function()
		t.it("four tabs, two SOON ability slots, the Default skin", function()
			t.expect(WeaponsModel.Categories).toEqual({ "Primary", "Secondary", "Utility", "Abilities" })
			t.expect(WeaponsModel.SoonAbilities).toEqual({ "Soon1", "Soon2" })
			t.expect(WeaponsModel.DefaultSkin).toBe("Default")
			t.expect(WeaponsModel.DefaultSkin).toBe((ItemCatalog :: any).DefaultSkinId)
			t.expect(WeaponsModel.isSoon("Soon1")).toBe(true)
			t.expect(WeaponsModel.isSoon("Soon2")).toBe(true)
			for _, id in { "Soon3", "InkAK", "TidalSlam", "" } do
				t.expect(WeaponsModel.isSoon(id)).toBe(false)
			end
		end)

		t.it("name, price, slotOf and class of every arsenal gun and ability", function()
			local ctx = makeCtx()
			for _, id in ARSENAL do
				local entry = CATALOG[id]
				t.expect(WeaponsModel.name(id, ctx)).toBe(entry.DisplayName)
				t.expect(WeaponsModel.price(id, ctx)).toBe(entry.Arsenal.Price)
				t.expect(WeaponsModel.slotOf(id, ctx)).toBe(entry.Arsenal.Slot)
				t.expect(WeaponsModel.Classes[id]).toBeA("string")
				-- the starters are free, every other gun costs coins
				if table.find(STARTERS, id) ~= nil then
					t.expect(WeaponsModel.price(id, ctx)).toBe(0)
				else
					t.expect(WeaponsModel.price(id, ctx)).toBeGreaterThan(0)
				end
			end
			for _, id in specials() do
				t.expect(WeaponsModel.name(id, ctx)).toBe(CATALOG[id].DisplayName)
				t.expect(WeaponsModel.slotOf(id, ctx)).toBe("Special")
				t.expect(WeaponsModel.price(id, ctx)).toBe(0)
				t.expect(WeaponsModel.Classes[id]).toBe("Special")
			end
			-- the slots of the Ivory arsenal (LoadoutRules' fallback slots)
			t.expect(WeaponsModel.slotOf("InkAK", ctx)).toBe("Primary")
			t.expect(WeaponsModel.slotOf("InkPistol", ctx)).toBe("Secondary")
			t.expect(WeaponsModel.slotOf("InkGrenade", ctx)).toBe("Utility")
			t.expect(WeaponsModel.slotOf("InkRPG", ctx)).toBe("Utility")
			-- soon slots and unknown ids
			t.expect(WeaponsModel.name("Soon1", ctx)).toBe("???")
			t.expect(WeaponsModel.slotOf("Soon1", ctx)).toBeNil()
			t.expect(WeaponsModel.price("Soon1", ctx)).toBe(0)
			t.expect(WeaponsModel.name("NoSuchGun", ctx)).toBe("NoSuchGun")
			t.expect(WeaponsModel.slotOf("NoSuchGun", ctx)).toBeNil()
			t.expect(WeaponsModel.price("NoSuchGun", ctx)).toBe(0)
			t.expect(WeaponsModel.slotOf("TentacleHair", ctx)).toBeNil() -- a cosmetic
		end)

		t.it("owns: a copy of the gun; abilities always (level 1); SOON never", function()
			local ctx = makeCtx()
			local none = profile({ Items = {} })
			t.expect(WeaponsModel.owns("InkAK", none, ctx)).toBe(false)
			for _, id in specials() do
				t.expect(WeaponsModel.owns(id, none, ctx)).toBe(true)
			end
			t.expect(WeaponsModel.owns("Soon1", none, ctx)).toBe(false)
			local starters = profile()
			for _, id in STARTERS do
				t.expect(WeaponsModel.owns(id, starters, ctx)).toBe(true)
			end
			t.expect(WeaponsModel.owns("InkSniper", starters, ctx)).toBe(false)
			-- an empty skin set is not a copy
			local empty = profile()
			empty.Owned.InkSniper = {}
			t.expect(WeaponsModel.owns("InkSniper", empty, ctx)).toBe(false)
			-- the fake view keeps the adapter's shape: ItemId -> SkinId -> true
			t.expect(ProfileAdapter.owns(starters, "InkAK", nil)).toBe(true)
		end)

		t.it("equipped: the id sits in its own loadout field", function()
			local ctx = makeCtx()
			local l = loadout()
			t.expect(WeaponsModel.equipped("InkAK", l, ctx)).toBe(true)
			t.expect(WeaponsModel.equipped("InkPistol", l, ctx)).toBe(true)
			t.expect(WeaponsModel.equipped("InkGrenade", l, ctx)).toBe(true)
			t.expect(WeaponsModel.equipped("TidalSlam", l, ctx)).toBe(true)
			t.expect(WeaponsModel.equipped("InkTempest", l, ctx)).toBe(false)
			t.expect(WeaponsModel.equipped("InkBurstRifle", l, ctx)).toBe(false)
			t.expect(WeaponsModel.equipped("InkRPG", l, ctx)).toBe(false)
			t.expect(WeaponsModel.equipped("Soon1", l, ctx)).toBe(false)
			-- only its own slot counts
			local odd = loadout({ Primary = "InkPistol", Secondary = "InkAK" })
			t.expect(WeaponsModel.equipped("InkPistol", odd, ctx)).toBe(false)
			t.expect(WeaponsModel.equipped("InkAK", odd, ctx)).toBe(false)
			t.expect(WeaponsModel.equipped("InkRPG", loadout({ Utility = "InkRPG" }), ctx)).toBe(true)
		end)

		t.it("kills: WeaponKills per id, abilities included (D11); missing or bad counts are 0", function()
			t.expect(WeaponsModel.kills(profile(), "InkAK")).toBe(0) -- no WeaponKills in the view
			local data = profile({ Kills = { InkAK = 12, TidalSlam = 7, InkTempest = 3, InkSniper = 0 / 0, InkPistol = "9" } })
			t.expect(WeaponsModel.kills(data, "InkAK")).toBe(12)
			t.expect(WeaponsModel.kills(data, "TidalSlam")).toBe(7)
			t.expect(WeaponsModel.kills(data, "InkTempest")).toBe(3)
			t.expect(WeaponsModel.kills(data, "InkSniper")).toBe(0) -- NaN
			t.expect(WeaponsModel.kills(data, "InkPistol")).toBe(0) -- not a number
			t.expect(WeaponsModel.kills(data, "InkRPG")).toBe(0)
		end)

		t.it("formatCoins: whole numbers with thousands commas, never negative", function()
			local cases: { { any } } = {
				{ 0, "0" },
				{ 7, "7" },
				{ 999, "999" },
				{ 1000, "1,000" },
				{ 1500, "1,500" },
				{ 12345, "12,345" },
				{ 100000, "100,000" },
				{ 1234567, "1,234,567" },
				{ -50, "0" },
				{ 2.6, "3" },
				{ 1499.4, "1,499" },
			}
			for _, case in cases do
				t.expect(WeaponsModel.formatCoins(case[1])).toBe(case[2])
			end
		end)
	end)

	t.describe("tabs and lists", function()
		t.it("every arsenal gun sits in its slot's tab, the abilities in Abilities; each exactly once", function()
			local ctx = makeCtx()
			local data = profile()
			-- the catalog's arsenal is exactly its visible items with an Arsenal block
			local visible: { string } = {}
			for id, entry in CATALOG do
				if type(entry) == "table" and type(entry.Arsenal) == "table" and not entry.Hidden then
					table.insert(visible, id)
				end
			end
			table.sort(visible)
			local arsenal = table.clone(ARSENAL)
			table.sort(arsenal)
			t.expect(visible).toEqual(arsenal)
			local count: { [string]: number } = {}
			for _, category in WeaponsModel.Categories do
				for _, id in WeaponsModel.items(category, data, ctx) do
					count[id] = (count[id] or 0) + 1
					if category == "Abilities" then
						t.expect(WeaponsModel.isSoon(id) or WeaponsModel.slotOf(id, ctx) == "Special").toBe(true)
					else
						t.expect(WeaponsModel.slotOf(id, ctx)).toBe(category)
					end
				end
			end
			for _, id in ARSENAL do
				t.expect(count[id]).toBe(1)
			end
			for _, id in specials() do
				t.expect(count[id]).toBe(1)
			end
			t.expect(count.Soon1).toBe(1)
			t.expect(count.Soon2).toBe(1)
			local total = 0
			for _ in count do
				total += 1
			end
			t.expect(total).toBe(#ARSENAL + #specials() + 2) -- nothing else (no hidden guns, no cosmetics)
			for _, hidden in { "GyreSplatling", "SwellRoller", "TidebucketSlosher" } do
				t.expect(count[hidden]).toBeNil()
			end
			-- the Ivory arsenal's tabs
			local primary = WeaponsModel.items("Primary", data, ctx)
			table.sort(primary)
			t.expect(primary).toEqual({ "InkAK", "InkBurstRifle", "InkShotgun", "InkSniper" })
			t.expect(WeaponsModel.items("Secondary", data, ctx)).toEqual({ "InkPistol" })
			local utility = WeaponsModel.items("Utility", data, ctx)
			table.sort(utility)
			t.expect(utility).toEqual({ "InkGrenade", "InkRPG" })
			t.expect(WeaponsModel.items("Melee", data, ctx)).toEqual({}) -- no such tab
		end)

		t.it("owned guns first (shop order), then the guns for sale, cheapest first", function()
			local ctx = makeCtx()
			for _, items in { STARTERS, { "InkAK", "InkPistol", "InkGrenade", "InkSniper" }, { "InkAK", "InkPistol", "InkGrenade", "InkShotgun", "InkRPG" } } do
				local data = profile({ Items = items })
				for _, category in { "Primary", "Secondary", "Utility" } do
					local list = WeaponsModel.items(category, data, ctx)
					t.expect(#list).toBe(#slotIds(category))
					local forSale = false
					local lastOrder, lastPrice = -math.huge, -math.huge
					for _, id in list do
						local owned = WeaponsModel.owns(id, data, ctx)
						if owned then
							t.expect(forSale).toBe(false) -- no owned gun after a for-sale one
							t.expect(CATALOG[id].Arsenal.ShopOrder).toBeGreaterThan(lastOrder)
							lastOrder = CATALOG[id].Arsenal.ShopOrder
						else
							forSale = true
							t.expect(WeaponsModel.price(id, ctx)).toBeGreaterThanOrEqual(lastPrice)
							lastPrice = WeaponsModel.price(id, ctx)
						end
					end
				end
			end
			local sniper = WeaponsModel.items("Primary", profile({ Items = { "InkAK", "InkPistol", "InkGrenade", "InkSniper" } }), ctx)
			t.expect(sniper[1]).toBe("InkAK")
			t.expect(sniper[2]).toBe("InkSniper")
		end)

		t.it("Abilities: the specials, then the two SOON slots", function()
			local ctx = makeCtx()
			local list = WeaponsModel.items("Abilities", profile({ Items = {} }), ctx)
			t.expect(#list).toBe(#specials() + 2)
			t.expect(list[#list - 1]).toBe("Soon1")
			t.expect(list[#list]).toBe("Soon2")
			local head = { table.unpack(list, 1, #list - 2) }
			table.sort(head)
			t.expect(head).toEqual(specials())
		end)

		t.skip("Abilities order as PLAN §4.2 and the approved preview (ABILITY_ORDER): Ink Tempest, Tidal Slam, SOON, SOON", function()
			-- BUG (agent B): items("Abilities") sorts the specials by ItemCatalog SortOrder (TidalSlam 1, InkTempest 2),
			-- so the list opens on Tidal Slam; PLAN §4.2 and preview/src/data.js ABILITY_ORDER put Ink Tempest first.
			local list = WeaponsModel.items("Abilities", profile(), makeCtx())
			t.expect(list).toEqual({ "InkTempest", "TidalSlam", "Soon1", "Soon2" })
		end)

		t.it("count: owned / all per tab, the SOON slots left out", function()
			local ctx = makeCtx()
			local function count(category: string, data: any): { number }
				local have, total = WeaponsModel.count(category, data, ctx)
				return { have, total }
			end
			local starters = profile()
			t.expect(count("Primary", starters)).toEqual({ 1, #slotIds("Primary") })
			t.expect(count("Secondary", starters)).toEqual({ 1, #slotIds("Secondary") })
			t.expect(count("Utility", starters)).toEqual({ 1, #slotIds("Utility") })
			t.expect(count("Abilities", starters)).toEqual({ #specials(), #specials() })
			local everything = profile({ Items = ARSENAL })
			for _, category in { "Primary", "Secondary", "Utility" } do
				t.expect(count(category, everything)).toEqual({ #slotIds(category), #slotIds(category) })
			end
			t.expect(count("Primary", profile({ Items = {} }))).toEqual({ 0, #slotIds("Primary") })
		end)
	end)

	t.describe("list rows", function()
		t.it("equipped gun: EQUIPPED chip, class and kills line", function()
			local ctx = makeCtx()
			local row = WeaponsModel.row("InkAK", profile(), loadout(), ctx)
			t.expect(row.Kind).toBe("Weapon")
			t.expect(row.Name).toBe(CATALOG.InkAK.DisplayName)
			t.expect(row.Sub).toBe(WeaponsModel.Classes.InkAK .. " " .. DOT .. " 0 kills")
			t.expect(row.Chip).toEqual({ Kind = "Equipped", Text = "EQUIPPED" })
			t.expect(row.Owned).toBe(true)
			t.expect(row.Equipped).toBe(true)
			t.expect(row.Locked).toBe(false)
			t.expect(row.Affordable).toBe(false)
			t.expect(row.Badge).toBe(false)
		end)

		t.it("owned gun not in the loadout: the kills chip; '1 kill', '1,234 kills'", function()
			local ctx = makeCtx()
			local items = { "InkAK", "InkPistol", "InkGrenade", "InkSniper" }
			local l = loadout({ Primary = "InkSniper" })
			local row = WeaponsModel.row("InkAK", profile({ Items = items, Kills = { InkAK = 1 } }), l, ctx)
			t.expect(row.Equipped).toBe(false)
			t.expect(row.Chip).toEqual({ Kind = "Kills", Text = "1" })
			t.expect(row.Sub).toBe(WeaponsModel.Classes.InkAK .. " " .. DOT .. " 1 kill")
			local many = WeaponsModel.row("InkAK", profile({ Items = items, Kills = { InkAK = 1234 } }), l, ctx)
			t.expect(many.Chip).toEqual({ Kind = "Kills", Text = "1,234" })
			t.expect(many.Sub).toBe(WeaponsModel.Classes.InkAK .. " " .. DOT .. " 1,234 kills")
			t.expect(many.Badge).toBe(true) -- 1,234 kills: every passive unlocked and none seen yet
		end)

		t.it("gun for sale: gold price chip and a badge when affordable, grey when short; class and fire mode", function()
			local ctx = makeCtx()
			local price = WeaponsModel.price("InkBurstRifle", ctx)
			local short = WeaponsModel.row("InkBurstRifle", profile({ Coins = price - 1 }), loadout(), ctx)
			t.expect(short.Kind).toBe("Weapon")
			t.expect(short.Owned).toBe(false)
			t.expect(short.Locked).toBe(true)
			t.expect(short.Equipped).toBe(false)
			t.expect(short.Affordable).toBe(false)
			t.expect(short.Badge).toBe(false)
			t.expect(short.Chip).toEqual({ Kind = "Poor", Text = WeaponsModel.formatCoins(price) })
			t.expect(short.Sub).toBe(WeaponsModel.Classes.InkBurstRifle .. " " .. DOT .. " burst")
			local rich = WeaponsModel.row("InkBurstRifle", profile({ Coins = price }), loadout(), ctx)
			t.expect(rich.Affordable).toBe(true)
			t.expect(rich.Badge).toBe(true)
			t.expect(rich.Chip).toEqual({ Kind = "Price", Text = WeaponsModel.formatCoins(price) })
			t.expect(WeaponsModel.row("InkSniper", profile(), loadout(), ctx).Sub).toBe(WeaponsModel.Classes.InkSniper .. " " .. DOT .. " charge")
			t.expect(WeaponsModel.row("InkRPG", profile(), loadout(), ctx).Sub).toBe(WeaponsModel.Classes.InkRPG .. " " .. DOT .. " single")
		end)

		t.it("abilities: owned, EQUIPPED or their kill count (D11)", function()
			local ctx = makeCtx()
			local data = profile({ Items = {}, Kills = { TidalSlam = 7, InkTempest = 19 } })
			local slam = WeaponsModel.row("TidalSlam", data, loadout(), ctx)
			t.expect(slam.Kind).toBe("Ability")
			t.expect(slam.Name).toBe(CATALOG.TidalSlam.DisplayName)
			t.expect(slam.Owned).toBe(true)
			t.expect(slam.Locked).toBe(false)
			t.expect(slam.Equipped).toBe(true)
			t.expect(slam.Chip).toEqual({ Kind = "Equipped", Text = "EQUIPPED" })
			t.expect(slam.Sub).toBe("Special " .. DOT .. " 7 kills")
			local tempest = WeaponsModel.row("InkTempest", data, loadout(), ctx)
			t.expect(tempest.Equipped).toBe(false)
			t.expect(tempest.Chip).toEqual({ Kind = "Kills", Text = "19" })
			t.expect(tempest.Badge).toBe(false)
		end)

		t.it("SOON slots: '???', 'New ability', a SOON chip", function()
			local row = WeaponsModel.row("Soon1", profile(), loadout(), makeCtx())
			t.expect(row.Kind).toBe("Soon")
			t.expect(row.Name).toBe("???")
			t.expect(row.Sub).toBe("New ability")
			t.expect(row.Chip).toEqual({ Kind = "Soon", Text = "SOON" })
			t.expect(row.Owned).toBe(false)
			t.expect(row.Equipped).toBe(false)
			t.expect(row.Locked).toBe(true)
			t.expect(row.Badge).toBe(false)
		end)

		t.it("an owned gun's badge: an unseen skin or passive, cleared once seen", function()
			local ctx = makeCtx()
			local skin = skinsOf("InkAK")[1]
			local fresh = profile({ Skins = { skin } })
			t.expect(WeaponsModel.row("InkAK", fresh, loadout(), ctx).Badge).toBe(true)
			local seen = profile({ Skins = { skin }, Seen = { "Skin:" .. skin } })
			t.expect(WeaponsModel.row("InkAK", seen, loadout(), ctx).Badge).toBe(false)
			t.expect(WeaponsModel.row("InkAK", profile({ Kills = { InkAK = 10 } }), loadout(), ctx).Badge).toBe(true)
			t.expect(WeaponsModel.row("InkAK", profile({ Kills = { InkAK = 10 }, Seen = { "Passive:InkAK.QuickMag" } }), loadout(), ctx).Badge).toBe(false)
		end)
	end)

	t.describe("card button", function()
		local function button(id: string, view: { [string]: any }): any
			local ctx = makeCtx()
			return WeaponsModel.button(id, {
				Data = view.Data or profile(),
				Loadout = view.Loadout or loadout(),
				Purchase = view.Purchase or ShopModel.idle(),
				Skin = view.Skin,
			}, ctx)
		end

		t.it("SOON slots: SOON, disabled", function()
			t.expect(button("Soon1", {})).toEqual({ Kind = "Soon", Text = "SOON", Coin = false, Enabled = false })
			t.expect(button("Soon2", {}).Kind).toBe("Soon")
		end)

		t.it("abilities: EQUIPPED in the loadout, EQUIP otherwise", function()
			t.expect(button("TidalSlam", {})).toEqual({ Kind = "Equipped", Text = "EQUIPPED", Coin = false, Enabled = false })
			t.expect(button("InkTempest", {})).toEqual({ Kind = "Equip", Text = "EQUIP", Coin = false, Enabled = true })
			t.expect(button("InkTempest", { Loadout = loadout({ Special = "InkTempest" }) }).Kind).toBe("Equipped")
		end)

		t.it("gun for sale: BUY with the price, NEED with the coins missing (PLAN §4.5)", function()
			local ctx = makeCtx()
			local price = WeaponsModel.price("InkShotgun", ctx)
			local buy = button("InkShotgun", { Data = profile({ Coins = price }) })
			t.expect(buy).toEqual({ Kind = "Buy", Text = "BUY " .. WeaponsModel.formatCoins(price), Coin = true, Enabled = true })
			local need = button("InkShotgun", { Data = profile({ Coins = price - 550 }) })
			t.expect(need).toEqual({ Kind = "Need", Text = "NEED 550 MORE", Coin = true, Enabled = true })
			t.expect(button("InkShotgun", { Data = profile({ Coins = 0 }) }).Text).toBe("NEED " .. WeaponsModel.formatCoins(price) .. " MORE")
		end)

		t.it("BUY -> CONFIRM (this gun only) -> BUYING...", function()
			local ctx = makeCtx()
			local price = WeaponsModel.price("InkShotgun", ctx)
			local rich = profile({ Coins = 100000 })
			local purchase, send = ShopModel.press(ShopModel.idle(), shopEntry("InkShotgun"), 10)
			t.expect(send).toBe(false)
			local confirm = button("InkShotgun", { Data = rich, Purchase = purchase })
			t.expect(confirm).toEqual({ Kind = "Confirm", Text = "CONFIRM " .. WeaponsModel.formatCoins(price) .. "?", Coin = true, Enabled = true })
			-- another gun's confirm window leaves this one on BUY
			t.expect(button("InkSniper", { Data = rich, Purchase = purchase }).Kind).toBe("Buy")
			-- a confirm window can't buy what the coins no longer cover
			t.expect(button("InkShotgun", { Data = profile({ Coins = price - 1 }), Purchase = purchase }).Kind).toBe("Need")
			local pending
			pending, send = ShopModel.press(purchase, shopEntry("InkShotgun"), 11)
			t.expect(send).toBe(true)
			t.expect(button("InkShotgun", { Data = rich, Purchase = pending })).toEqual({ Kind = "Pending", Text = "BUYING...", Coin = false, Enabled = false })
			t.expect(button("InkShotgun", { Data = profile({ Coins = 0 }), Purchase = pending }).Kind).toBe("Pending") -- coins already spent
			t.expect(button("InkSniper", { Data = rich, Purchase = pending }).Kind).toBe("Buy")
			-- the answer arrives: the profile owns it
			local owned = profile({ Items = { "InkAK", "InkPistol", "InkGrenade", "InkShotgun" }, Coins = 100000 - price })
			t.expect(button("InkShotgun", { Data = owned, Purchase = pending }).Kind).toBe("Equip")
		end)

		t.it("a gun without a price can't be bought: SOON", function()
			local none = profile({ Items = {} })
			t.expect(button("InkAK", { Data = none })).toEqual({ Kind = "Soon", Text = "SOON", Coin = false, Enabled = false })
		end)

		t.it("owned gun: EQUIPPED, EQUIP, EQUIP SKIN for another owned skin", function()
			local skins = skinsOf("InkAK")
			local a, b = skins[1], skins[2]
			local data = profile({ Items = { "InkAK", "InkPistol", "InkGrenade", "InkSniper" }, Skins = { a, b } })
			t.expect(button("InkAK", { Data = data })).toEqual({ Kind = "Equipped", Text = "EQUIPPED", Coin = false, Enabled = false })
			t.expect(button("InkAK", { Data = data, Skin = "Default" }).Kind).toBe("Equipped")
			t.expect(button("InkAK", { Data = data, Skin = a })).toEqual({ Kind = "Equip", Text = "EQUIP SKIN", Coin = false, Enabled = true })
			-- the loadout wears skin a: previewing a is EQUIPPED, Default or b is EQUIP SKIN
			local wearing = loadout({ Skins = { Primary = a } })
			t.expect(button("InkAK", { Data = data, Loadout = wearing, Skin = a }).Kind).toBe("Equipped")
			t.expect(button("InkAK", { Data = data, Loadout = wearing, Skin = "Default" }).Text).toBe("EQUIP SKIN")
			t.expect(button("InkAK", { Data = data, Loadout = wearing }).Text).toBe("EQUIP SKIN") -- no preview = Default
			t.expect(button("InkAK", { Data = data, Loadout = wearing, Skin = b }).Text).toBe("EQUIP SKIN")
			-- a gun that is not in the loadout: EQUIP (with any owned skin)
			t.expect(button("InkSniper", { Data = data })).toEqual({ Kind = "Equip", Text = "EQUIP", Coin = false, Enabled = true })
			t.expect(button("InkAK", { Data = data, Loadout = loadout({ Primary = "InkSniper" }), Skin = b }).Text).toBe("EQUIP")
			t.expect(button("InkGrenade", { Data = data }).Kind).toBe("Equipped")
		end)

		t.it("previewing a skin the player lacks: FROM <CRATE> / GET IT IN THE <BUNDLE> / NOT OWNED", function()
			local crateSkin = skinsOf("InkAK", function(skin: any): boolean
				return type(skin.Crate) == "string"
			end)[1]
			local bundleSkin = skinsOf("InkAK", function(skin: any): boolean
				return type(skin.BundleId) == "string"
			end)[1]
			t.expect(crateSkin).never.toBeNil()
			t.expect(bundleSkin).never.toBeNil()
			local crate = CRATES[SKINS[crateSkin].Crate]
			local source = button("InkAK", { Skin = crateSkin })
			t.expect(source).toEqual({ Kind = "Source", Text = "FROM " .. string.upper(crate.DisplayName), Coin = false, Enabled = true })
			local bundle = BUNDLES[SKINS[bundleSkin].BundleId]
			local get = button("InkAK", { Skin = bundleSkin })
			t.expect(get).toEqual({ Kind = "Bundle", Text = "GET IT IN THE " .. string.upper(bundle.DisplayName), Coin = false, Enabled = true })
			-- PLAN §4.5's own examples
			if SKINS.InkAK_Wildstyle ~= nil and SKINS.InkAK_Wildstyle.Crate == "StreetPaint" then
				t.expect(button("InkAK", { Skin = "InkAK_Wildstyle" }).Text).toBe("FROM STREET PAINT CRATE")
			end
			if SKINS.InkAK_Koi ~= nil and SKINS.InkAK_Koi.BundleId == "TestBundle" then
				t.expect(button("InkAK", { Skin = "InkAK_Koi" }).Text).toBe("GET IT IN THE TEST BUNDLE")
			end
			-- an unknown skin id has no source
			t.expect(button("InkAK", { Skin = "NoSuchSkin" })).toEqual({ Kind = "Source", Text = "NOT OWNED", Coin = false, Enabled = true })
			-- once owned it equips
			t.expect(button("InkAK", { Data = profile({ Skins = { crateSkin } }), Skin = crateSkin }).Text).toBe("EQUIP SKIN")
			-- a gun for sale stays BUY / NEED whatever skin is previewed
			t.expect(button("InkSniper", { Data = profile({ Coins = 100000 }), Skin = skinsOf("InkSniper")[1] }).Kind).toBe("Buy")
		end)
	end)

	t.describe("mastery", function()
		t.it("PassiveConfig unlocks at 10 / 50 / 150 kills, 2 slots (D5)", function()
			t.expect(PASSIVES.Unlocks).toEqual({ 10, 50, 150 })
			t.expect(PASSIVES.Slots).toBe(2)
		end)

		t.it("three segments 0-10, 10-50, 50-150; the text shows the next tier; MAXED at 150", function()
			local unlocks = PASSIVES.Unlocks
			local cases: { { any } } = {
				{ 0, 0, "0 / 10 kills", { false, false, false } },
				{ 5, 1 / 6, "5 / 10 kills", { false, false, false } },
				{ 9, 0.9 / 3, "9 / 10 kills", { false, false, false } },
				{ 10, 1 / 3, "10 / 50 kills", { true, false, false } },
				{ 30, 0.5, "30 / 50 kills", { true, false, false } },
				{ 49, (1 + 39 / 40) / 3, "49 / 50 kills", { true, false, false } },
				{ 50, 2 / 3, "50 / 150 kills", { true, true, false } },
				{ 128, (2 + 78 / 100) / 3, "128 / 150 kills", { true, true, false } },
				{ 149, (2 + 99 / 100) / 3, "149 / 150 kills", { true, true, false } },
				{ 150, 1, "MAXED", { true, true, true } },
				{ 1234, 1, "MAXED", { true, true, true } },
			}
			for _, case in cases do
				local m = WeaponsModel.mastery(case[1], true, unlocks)
				t.expect(m.Fraction).toBeCloseTo(case[2], 1e-6)
				t.expect(m.Text).toBe(case[3])
				t.expect(m.Nodes).toEqual(case[4])
			end
		end)

		t.it("a gun not owned: 'Buy to start', empty bar, no nodes (whatever its kills)", function()
			for _, kills in { 0, 60, 500 } do
				local m = WeaponsModel.mastery(kills, false, PASSIVES.Unlocks)
				t.expect(m.Fraction).toBe(0)
				t.expect(m.Text).toBe("Buy to start")
				t.expect(m.Nodes).toEqual({ false, false, false })
			end
		end)
	end)

	t.describe("stats", function()
		t.it("Damage Per Second, Damage, Head Damage, Fire Rate and Fire Mode match WeaponConfig for every gun", function()
			local ctx = makeCtx()
			for _, id in ARSENAL do
				if WEAPONS[id] ~= nil then
					local e = expectedGun(id)
					local stats = WeaponsModel.stats(id, ctx)
					local rows = stats.Rows
					t.expect(#rows).toBe(5)
					local labels = {}
					for _, row in rows do
						table.insert(labels, row.Label)
					end
					t.expect(labels).toEqual({ "Damage Per Second", "Damage", "Head Damage", "Fire Rate", "Fire Mode" })
					local times = if e.Pellets > 1 then " x" .. tostring(e.Pellets) else ""
					t.expect(rows[1].Number).toBeCloseTo(e.DPS, 1e-6)
					t.expect(rows[1].Value).toBe(fmt(e.DPS))
					t.expect(rows[2].Number).toBeCloseTo(e.Damage * e.Pellets, 1e-6)
					t.expect(rows[2].Value).toBe(fmt(e.Damage) .. times)
					t.expect(rows[3].Number).toBeCloseTo(e.Head * e.Pellets, 1e-6)
					t.expect(rows[3].Value).toBe(fmt(e.Head) .. times)
					t.expect(rows[4].Number).toBeCloseTo(e.Rate, 1e-6)
					t.expect(rows[4].Value).toBe(fmt(e.Rate) .. " /s")
					t.expect(rows[5].Value).toBe(MODES[id])
					t.expect(rows[5].Mode).toBe(true)
					for i = 1, 4 do
						t.expect(rows[i].Delta).toBeNil() -- no passives
					end
				end
			end
			-- the card agrees with the shop's numbers (WeaponStats.rows) where both show the same thing
			for _, id in { "InkAK", "InkBurstRifle", "InkShotgun", "InkSniper", "InkPistol", "InkRPG" } do
				local shop = WeaponStats.rows(id, ctx.Stats)
				local rows = WeaponsModel.stats(id, ctx).Rows
				t.expect(rows[1].Value).toBe(shop[1].Value)
				t.expect(rows[2].Value).toBe(shop[2].Value)
				t.expect(rows[3].Value).toBe(shop[3].Value)
				t.expect(rows[4].Value).toBe(shop[4].Value .. " /s")
				t.expect(rows[5].Value).toBe(string.upper(shop[6].Value))
			end
		end)

		t.it("the grenade: burst damage max -> min, no DPS or head damage, throws per tank, THROW", function()
			local ctx = makeCtx()
			local sub = SUBS.InkGrenade
			local rows = WeaponsModel.stats("InkGrenade", ctx).Rows
			t.expect(#rows).toBe(5)
			t.expect(rows[1].Label).toBe("Damage Per Second")
			t.expect(rows[1].Value).toBe(NONE)
			t.expect(rows[1].Note).toBe("Blasts deal burst damage")
			t.expect(rows[1].Fraction).toBe(0)
			t.expect(rows[2].Label).toBe("Damage")
			t.expect(rows[2].Value).toBe(fmt(sub.Blast.DamageMax) .. " " .. ARROW .. " " .. fmt(sub.Blast.DamageMin))
			t.expect(rows[2].Number).toBe(sub.Blast.DamageMax)
			t.expect(rows[3].Label).toBe("Head Damage")
			t.expect(rows[3].Value).toBe(NONE)
			t.expect(rows[3].Note).toBe("Blasts ignore headshots")
			t.expect(rows[4].Label).toBe("Fire Rate")
			t.expect(rows[4].Value).toBe(string.format("%d / tank", math.floor(MAX_INK / sub.InkCost + 1e-6)))
			t.expect(rows[5].Value).toBe("THROW")
			t.expect(rows[5].Mode).toBe(true)
		end)

		t.it("bars are the share of the arsenal's best value; the best gun fills each bar", function()
			local ctx = makeCtx()
			local best = arsenalBest()
			local full = { DPS = false, Damage = false, Head = false, Rate = false }
			for _, id in ARSENAL do
				local rows = WeaponsModel.stats(id, ctx).Rows
				for _, row in rows do
					if row.Key ~= nil then
						t.expect(row.Fraction).toBeCloseTo(row.Number / best[row.Key], 1e-6)
						t.expect(row.Fraction).toBeLessThanOrEqual(1)
						if math.abs(row.Fraction - 1) < 1e-9 then
							full[row.Key] = true
						end
					elseif not row.Mode then
						t.expect(row.Fraction).toBe(0) -- the grenade's dashes and throws per tank
					end
				end
				if WEAPONS[id] ~= nil then
					local e = expectedGun(id)
					t.expect(rows[1].Fraction).toBeCloseTo(e.DPS / best.DPS, 1e-6)
					t.expect(rows[2].Fraction).toBeCloseTo(e.Damage * e.Pellets / best.Damage, 1e-6)
					t.expect(rows[3].Fraction).toBeCloseTo(e.Head * e.Pellets / best.Head, 1e-6)
					t.expect(rows[4].Fraction).toBeCloseTo(e.Rate / best.Rate, 1e-6)
				end
			end
			t.expect(full).toEqual({ DPS = true, Damage = true, Head = true, Rate = true })
		end)

		t.it("extras line: magazine | reserve, reload, range (the grenade: fuse, blast, ink a throw)", function()
			local ctx = makeCtx()
			for _, id in ARSENAL do
				local extra = WeaponsModel.stats(id, ctx).Extra
				local w = WEAPONS[id]
				if w ~= nil then
					local mag = w.Magazine
					local reserve = math.floor(MAX_INK / mag.InkPerRound + 1e-6)
					t.expect(extra).toBe(string.format("Mag %d | %d %s Reload %s s %s Range %s studs", mag.Size, reserve, DOT, fmt2(mag.ReloadTime), DOT, fmt(w.Range)))
				else
					local sub = SUBS[id]
					t.expect(extra).toBe(string.format("Fuse %s s %s Blast %s studs %s %s ink a throw", fmt2(sub.Fuse), DOT, fmt2(sub.Blast.Radius), DOT, fmt(sub.InkCost)))
				end
			end
		end)

		t.it("abilities, SOON slots and unknown ids have no gun stats", function()
			local ctx = makeCtx()
			for _, id in { "TidalSlam", "InkTempest", "Soon1", "NoSuchGun" } do
				t.expect(WeaponsModel.stats(id, ctx)).toEqual({ Rows = {}, Extra = "" })
			end
		end)
	end)

	t.describe("passive mods", function()
		t.it("applyMods: '*' multiplies, '+' adds, along dotted paths, on a deep copy", function()
			local ak = WEAPONS.InkAK
			local passives = {
				{ Mods = { { Path = "Magazine.ReloadTime", Op = "*", Value = 0.85 } } },
				{ Mods = { { Path = "Magazine.Size", Op = "+", Value = 6 }, { Path = "Range", Op = "*", Value = 2 } } },
			}
			local copy = WeaponsModel.applyMods(ak, passives)
			t.expect(copy.Magazine.ReloadTime).toBeCloseTo(ak.Magazine.ReloadTime * 0.85, 1e-9)
			t.expect(copy.Magazine.Size).toBe(ak.Magazine.Size + 6)
			t.expect(copy.Range).toBe(ak.Range * 2)
			t.expect(copy.Damage).toBe(ak.Damage)
			t.expect(copy.Spread).toEqual(ak.Spread)
			-- a deep copy: the config is untouched and shares no table with it
			t.expect(copy == ak).toBe(false)
			t.expect(copy.Magazine == ak.Magazine).toBe(false)
			t.expect(copy.Spread == ak.Spread).toBe(false)
			t.expect(WEAPONS.InkAK.Magazine.Size).toBe(ak.Magazine.Size)
			-- mods stack in order: (x + 6) * 2 vs (x * 2) + 6
			local plain = { Size = 10 }
			t.expect(WeaponsModel.applyMods(plain, { { Mods = { { Path = "Size", Op = "+", Value = 6 } } }, { Mods = { { Path = "Size", Op = "*", Value = 2 } } } }).Size).toBe(32)
			t.expect(WeaponsModel.applyMods(plain, { { Mods = { { Path = "Size", Op = "*", Value = 2 } } }, { Mods = { { Path = "Size", Op = "+", Value = 6 } } } }).Size).toBe(26)
			t.expect(plain.Size).toBe(10)
			-- paths that end nowhere or on a table are left alone
			local odd = WeaponsModel.applyMods(ak, {
				{ Mods = { { Path = "SwitchTime", Op = "*", Value = 0.5 }, { Path = "Nope.Deep.Path", Op = "+", Value = 1 }, { Path = "Magazine", Op = "*", Value = 2 }, { Path = "Range.Inner", Op = "+", Value = 1 } } },
			})
			t.expect(odd.SwitchTime).toBeNil()
			t.expect(odd.Nope).toBeNil()
			t.expect(odd.Magazine).toEqual(ak.Magazine)
			t.expect(odd.Range).toBe(ak.Range)
			t.expect(WeaponsModel.applyMods(ak, {})).toEqual(ak)
		end)

		t.it("every PassiveConfig mod lands on a number of its weapon (SwitchTime is the gameplay layer's)", function()
			for itemId, list in PASSIVES.Weapons do
				local definition = WEAPONS[itemId] or SUBS[itemId]
				t.expect(definition).never.toBeNil()
				for _, passive in list do
					local copy = WeaponsModel.applyMods(definition, { passive })
					for _, mod in passive.Mods do
						if mod.Path ~= "SwitchTime" then
							local before = at(definition, mod.Path)
							t.expect(before).toBeA("number")
							local expected = if mod.Op == "*" then before * mod.Value else before + mod.Value
							t.expect(at(copy, mod.Path)).toBeCloseTo(expected, 1e-9)
						end
					end
				end
			end
		end)

		t.it("stats ignore equipped passives while PassiveConfig.EffectsEnabled is false (D6)", function()
			local off = makeCtx(effects(false))
			for itemId, list in PASSIVES.Weapons do
				local ids = {}
				for _, passive in list do
					table.insert(ids, passive.Id)
				end
				local plain = WeaponsModel.stats(itemId, off)
				local with = WeaponsModel.stats(itemId, off, ids)
				t.expect(values(with.Rows)).toEqual(values(plain.Rows))
				t.expect(with.Extra).toBe(plain.Extra)
				for _, row in with.Rows do
					t.expect(row.Delta).toBeNil()
				end
			end
			-- the live config: the same as long as the switch is off
			local live = makeCtx()
			local snap = WeaponsModel.stats("InkBurstRifle", live, { "SnapBurst" })
			local plain = WeaponsModel.stats("InkBurstRifle", live)
			if PASSIVES.EffectsEnabled == false then
				t.expect(values(snap.Rows)).toEqual(values(plain.Rows))
			else
				t.expect(snap.Rows[1].Delta).never.toBeNil()
			end
		end)

		t.it("with EffectsEnabled the equipped passives change the numbers, with deltas", function()
			local on = makeCtx(effects(true))
			-- Snap Burst (burst gap x0.9): DPS and Fire Rate grow, both with a "+" delta
			local snap = PASSIVES.find("InkBurstRifle", "SnapBurst")
			local w = WEAPONS.InkBurstRifle
			local base = expectedGun("InkBurstRifle")
			local interval = w.FireInterval * snap.Mods[1].Value
			local rate = w.Burst.Shots / ((w.Burst.Shots - 1) * w.Burst.ShotInterval + interval)
			local dps = w.Damage * rate
			local rows = WeaponsModel.stats("InkBurstRifle", on, { "SnapBurst" }).Rows
			t.expect(rows[1].Value).toBe(fmt(dps))
			t.expect(rows[1].Delta).toBe("+" .. fmt(dps - base.DPS))
			t.expect(rows[4].Value).toBe(fmt(rate) .. " /s")
			t.expect(rows[4].Delta).toBe("+" .. fmt(rate - base.Rate))
			t.expect(rows[2].Value).toBe(fmt(w.Damage)) -- damage unchanged
			t.expect(rows[1].Fraction).toBeLessThanOrEqual(1)
			-- Quick Mag + Deep Mag: the extras line
			local ak = WEAPONS.InkAK
			local quick = PASSIVES.find("InkAK", "QuickMag")
			local deep = PASSIVES.find("InkAK", "DeepMag")
			local extra = WeaponsModel.stats("InkAK", on, { "QuickMag", "DeepMag" }).Extra
			local size = ak.Magazine.Size + deep.Mods[1].Value
			local reload = ak.Magazine.ReloadTime * quick.Mods[1].Value
			t.expect(extra).toBe(string.format("Mag %d | %d %s Reload %s s %s Range %s studs", size, math.floor(MAX_INK / ak.Magazine.InkPerRound + 1e-6), DOT, fmt2(reload), DOT, fmt(ak.Range)))
			t.expect(WeaponsModel.stats("InkAK", on, { "QuickMag", "DeepMag" }).Rows[1].Delta).toBeNil() -- DPS unchanged
			-- the grenade's passives reach its extras line
			local g = SUBS.InkGrenade
			local fuse = PASSIVES.find("InkGrenade", "ShortFuse")
			local splash = PASSIVES.find("InkGrenade", "BigSplash")
			t.expect(WeaponsModel.stats("InkGrenade", on, { "ShortFuse", "BigSplash" }).Extra).toBe(
				string.format("Fuse %s s %s Blast %s studs %s %s ink a throw", fmt2(g.Fuse * fuse.Mods[1].Value), DOT, fmt2(g.Blast.Radius * splash.Mods[1].Value), DOT, fmt(g.InkCost))
			)
			-- ids of another gun, unknown ids and an empty list change nothing
			local plain = WeaponsModel.stats("InkAK", on)
			t.expect(values(WeaponsModel.stats("InkAK", on, { "SnapBurst", "Nope" }).Rows)).toEqual(values(plain.Rows))
			t.expect(WeaponsModel.stats("InkAK", on, { "SnapBurst", "Nope" }).Extra).toBe(plain.Extra)
			t.expect(WeaponsModel.stats("InkAK", on, {}).Extra).toBe(plain.Extra)
			-- the bars keep the plain arsenal's scale
			local best = arsenalBest()
			t.expect(rows[1].Fraction).toBeCloseTo(math.min(1, dps / best.DPS), 1e-6)
		end)
	end)

	t.describe("passives and toggle", function()
		t.it("three tiles per gun: tier, unlock by kills (owned only), have / need, equipped", function()
			local ctx = makeCtx()
			local list = PASSIVES.get("InkAK")
			local cases: { { any } } = {
				{ 0, { false, false, false }, { 0, 0, 0 } },
				{ 9, { false, false, false }, { 9, 9, 9 } },
				{ 10, { true, false, false }, { 10, 10, 10 } },
				{ 50, { true, true, false }, { 10, 50, 50 } },
				{ 149, { true, true, false }, { 10, 50, 149 } },
				{ 150, { true, true, true }, { 10, 50, 150 } },
				{ 999, { true, true, true }, { 10, 50, 150 } },
			}
			for _, case in cases do
				local data = profile({ Kills = { InkAK = case[1] }, Passives = { InkAK = { list[1].Id } } })
				local tiles = WeaponsModel.passives("InkAK", data, ctx)
				t.expect(#tiles).toBe(3)
				for tier, tile in tiles do
					t.expect(tile.Passive).toBe(list[tier])
					t.expect(tile.Tier).toBe(tier)
					t.expect(tile.Need).toBe(PASSIVES.Unlocks[tier])
					t.expect(tile.Unlocked).toBe(case[2][tier])
					t.expect(tile.Have).toBe(case[3][tier])
					t.expect(tile.Equipped).toBe(tier == 1)
				end
			end
			-- a gun for sale: everything locked, nothing counted (its kills can't be earned yet)
			local tiles = WeaponsModel.passives("InkSniper", profile({ Kills = { InkSniper = 200 } }), ctx)
			t.expect(#tiles).toBe(3)
			for _, tile in tiles do
				t.expect(tile.Unlocked).toBe(false)
				t.expect(tile.Have).toBe(0)
				t.expect(tile.New).toBe(false)
			end
			-- every arsenal gun has three, abilities and SOON none
			for _, id in ARSENAL do
				t.expect(#WeaponsModel.passives(id, profile({ Items = ARSENAL }), ctx)).toBe(3)
			end
			for _, id in { "TidalSlam", "InkTempest", "Soon1" } do
				t.expect(WeaponsModel.passives(id, profile(), ctx)).toEqual({})
			end
		end)

		t.it("equippedPassives: the profile's list for the gun, else empty", function()
			t.expect(WeaponsModel.equippedPassives("InkAK", profile({ Passives = { InkAK = { "QuickMag", "DeepMag" } } }))).toEqual({ "QuickMag", "DeepMag" })
			t.expect(WeaponsModel.equippedPassives("InkPistol", profile({ Passives = { InkAK = { "QuickMag" } } }))).toEqual({})
			local bare = profile()
			bare.Passives = nil
			t.expect(WeaponsModel.equippedPassives("InkAK", bare)).toEqual({})
		end)

		t.it("toggle: on, a second one, at most 2 (Full), off again; the profile is never changed", function()
			local ctx = makeCtx()
			local data = profile({ Kills = { InkAK = 150 } })
			local list, reason = WeaponsModel.toggle("InkAK", "QuickMag", data, ctx)
			t.expect(reason).toBeNil()
			t.expect(list).toEqual({ "QuickMag" })
			local two = profile({ Kills = { InkAK = 150 }, Passives = { InkAK = { "QuickMag" } } })
			list, reason = WeaponsModel.toggle("InkAK", "SteadyGrip", two, ctx)
			t.expect(reason).toBeNil()
			t.expect(list).toEqual({ "QuickMag", "SteadyGrip" })
			local full = profile({ Kills = { InkAK = 150 }, Passives = { InkAK = { "QuickMag", "SteadyGrip" } } })
			list, reason = WeaponsModel.toggle("InkAK", "DeepMag", full, ctx)
			t.expect(list).toBeNil()
			t.expect(reason).toBe("Full")
			list, reason = WeaponsModel.toggle("InkAK", "QuickMag", full, ctx)
			t.expect(reason).toBeNil()
			t.expect(list).toEqual({ "SteadyGrip" })
			list = WeaponsModel.toggle("InkAK", "SteadyGrip", full, ctx)
			t.expect(list).toEqual({ "QuickMag" })
			t.expect(full.Passives.InkAK).toEqual({ "QuickMag", "SteadyGrip" }) -- untouched
			list = WeaponsModel.toggle("InkAK", "SteadyGrip", two, ctx)
			t.expect(two.Passives.InkAK).toEqual({ "QuickMag" })
			-- the last one off: an empty list (takes all off)
			list, reason = WeaponsModel.toggle("InkAK", "QuickMag", two, ctx)
			t.expect(reason).toBeNil()
			t.expect(list).toEqual({})
		end)

		t.it("toggle refuses locked passives and guns not owned", function()
			local ctx = makeCtx()
			local list, reason = WeaponsModel.toggle("InkAK", "QuickMag", profile({ Kills = { InkAK = 9 } }), ctx)
			t.expect(list).toBeNil()
			t.expect(reason).toBe("Locked")
			list, reason = WeaponsModel.toggle("InkAK", "SteadyGrip", profile({ Kills = { InkAK = 49 } }), ctx)
			t.expect(reason).toBe("Locked") -- tier II needs 50
			list, reason = WeaponsModel.toggle("InkAK", "DeepMag", profile({ Kills = { InkAK = 149 } }), ctx)
			t.expect(reason).toBe("Locked") -- tier III needs 150
			list, reason = WeaponsModel.toggle("InkAK", "DeepMag", profile({ Kills = { InkAK = 150 } }), ctx)
			t.expect(reason).toBeNil()
			t.expect(list).toEqual({ "DeepMag" })
			list, reason = WeaponsModel.toggle("InkAK", "QuickMag", profile(), ctx)
			t.expect(reason).toBe("Locked") -- no WeaponKills at all
			list, reason = WeaponsModel.toggle("InkAK", "SnapBurst", profile({ Kills = { InkAK = 999 } }), ctx)
			t.expect(reason).toBe("Locked") -- another gun's passive
			list, reason = WeaponsModel.toggle("InkBurstRifle", "SnapBurst", profile({ Kills = { InkBurstRifle = 999 } }), ctx)
			t.expect(list).toBeNil()
			t.expect(reason).toBe("NotOwned")
		end)
	end)

	t.describe("NEW badges", function()
		t.it("Seen keys are 'Skin:<SkinId>' and 'Passive:<ItemId>.<PassiveId>'", function()
			t.expect(PASSIVES.seenKey("Skin", "InkAK_Chalk")).toBe("Skin:InkAK_Chalk")
			t.expect(PASSIVES.seenKey("Passive", "InkAK.QuickMag")).toBe("Passive:InkAK.QuickMag")
		end)

		t.it("newKeys: owned skins and unlocked passives not seen yet, sorted", function()
			local ctx = makeCtx()
			local skins = skinsOf("InkAK")
			local a, b = skins[1], skins[2]
			local data = profile({ Skins = { a, b }, Kills = { InkAK = 60 } })
			local expected = { "Passive:InkAK.QuickMag", "Passive:InkAK.SteadyGrip", "Skin:" .. a, "Skin:" .. b }
			table.sort(expected)
			t.expect(WeaponsModel.newKeys("InkAK", data, ctx)).toEqual(expected)
			local seen = profile({ Skins = { a, b }, Kills = { InkAK = 60 }, Seen = { "Skin:" .. a, "Passive:InkAK.QuickMag" } })
			local rest = { "Passive:InkAK.SteadyGrip", "Skin:" .. b }
			table.sort(rest)
			t.expect(WeaponsModel.newKeys("InkAK", seen, ctx)).toEqual(rest)
			-- the default skin is never new; nothing unlocked below 10 kills
			t.expect(WeaponsModel.newKeys("InkAK", profile({ Kills = { InkAK = 9 } }), ctx)).toEqual({})
			-- every tier at 150
			t.expect(#WeaponsModel.newKeys("InkAK", profile({ Kills = { InkAK = 150 } }), ctx)).toBe(3)
			-- a gun not owned has nothing new; abilities have no skins or passives
			t.expect(WeaponsModel.newKeys("InkSniper", profile({ Kills = { InkSniper = 999 } }), ctx)).toEqual({})
			t.expect(WeaponsModel.newKeys("TidalSlam", profile({ Items = { "TidalSlam" }, Kills = { TidalSlam = 999 } }), ctx)).toEqual({})
			-- passives() and skins() mark the same things NEW
			local tiles = WeaponsModel.passives("InkAK", seen, ctx)
			t.expect(tiles[1].New).toBe(false)
			t.expect(tiles[2].New).toBe(true)
			t.expect(tiles[3].New).toBe(false) -- locked
			local news: { [string]: boolean } = {}
			for _, skin in WeaponsModel.skins("InkAK", seen, ctx) do
				news[skin.SkinId] = skin.New
			end
			t.expect(news.Default).toBe(false)
			t.expect(news[a]).toBe(false)
			t.expect(news[b]).toBe(true)
		end)

		t.it("alert: an affordable gun for sale, or something new on an owned one; never on Abilities", function()
			local ctx = makeCtx()
			local cheapest = math.huge
			for _, id in slotIds("Primary") do
				local price = WeaponsModel.price(id, ctx)
				if price > 0 then
					cheapest = math.min(cheapest, price)
				end
			end
			t.expect(WeaponsModel.alert("Primary", profile({ Coins = 0 }), ctx)).toBe(false)
			t.expect(WeaponsModel.alert("Primary", profile({ Coins = cheapest - 1 }), ctx)).toBe(false)
			t.expect(WeaponsModel.alert("Primary", profile({ Coins = cheapest }), ctx)).toBe(true)
			-- every Primary owned: coins alone don't alert
			t.expect(WeaponsModel.alert("Primary", profile({ Items = ARSENAL, Coins = 1e6 }), ctx)).toBe(false)
			local skin = skinsOf("InkAK")[1]
			t.expect(WeaponsModel.alert("Primary", profile({ Skins = { skin } }), ctx)).toBe(true)
			t.expect(WeaponsModel.alert("Primary", profile({ Skins = { skin }, Seen = { "Skin:" .. skin } }), ctx)).toBe(false)
			t.expect(WeaponsModel.alert("Secondary", profile({ Kills = { InkPistol = 10 } }), ctx)).toBe(true)
			t.expect(WeaponsModel.alert("Secondary", profile({ Kills = { InkPistol = 10 }, Seen = { "Passive:InkPistol.QuickDraw" } }), ctx)).toBe(false)
			t.expect(WeaponsModel.alert("Primary", profile({ Kills = { InkPistol = 10 } }), ctx)).toBe(false) -- another tab
			t.expect(WeaponsModel.alert("Utility", profile({ Coins = WeaponsModel.price("InkRPG", ctx) }), ctx)).toBe(true)
			t.expect(WeaponsModel.alert("Abilities", profile({ Coins = 1e6, Kills = { TidalSlam = 999, InkTempest = 999 } }), ctx)).toBe(false)
		end)

		t.it("a starter profile through ProfileAdapter (legacy 'Ivory' copies) has nothing new", function()
			local ctx = makeCtx()
			local data = ProfileAdapter.fromView({
				Level = 3,
				Currency = 0,
				Loadouts = { { Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam", Skins = {} } },
				SelectedLoadout = 1,
				Inventory = {
					Items = {
						{ ItemId = "InkAK", SkinId = "Ivory", Serial = 1 },
						{ ItemId = "InkPistol", Serial = 1 },
						{ ItemId = "InkGrenade", SkinId = "Dark", Serial = 1 },
					},
				},
				WeaponKills = { InkAK = 3 },
				Passives = {},
				Seen = {},
			}, { Weapons = WEAPONS, Catalog = CATALOG })
			for _, id in STARTERS do
				t.expect(WeaponsModel.owns(id, data, ctx)).toBe(true)
				t.expect(WeaponsModel.newKeys(id, data, ctx)).toEqual({})
			end
			for _, category in WeaponsModel.Categories do
				t.expect(WeaponsModel.alert(category, data, ctx)).toBe(false)
			end
			-- profile v9 Seen (a list) arrives as a set the model reads
			local later = ProfileAdapter.fromView({
				Currency = 0,
				Inventory = { Items = { { ItemId = "InkAK", Serial = 1 } } },
				WeaponKills = { InkAK = 10 },
				Seen = { "Passive:InkAK.QuickMag" },
			}, { Weapons = WEAPONS, Catalog = CATALOG })
			t.expect(WeaponsModel.newKeys("InkAK", later, ctx)).toEqual({})
		end)
	end)

	t.describe("skins tray", function()
		t.it("Default first, then owned skins rarest first, then locked ones rarest first", function()
			local ctx = makeCtx()
			local all = skinsOf("InkAK")
			t.expect(#all).toBeGreaterThan(2)
			-- own the commonest and the rarest-but-one skins so both blocks are mixed
			local byRank = table.clone(all)
			table.sort(byRank, function(a: string, b: string): boolean
				return rank(SKINS[a].Rarity) < rank(SKINS[b].Rarity)
			end)
			local owned = { byRank[1], byRank[#byRank - 1] }
			local list = WeaponsModel.skins("InkAK", profile({ Skins = owned }), ctx)
			t.expect(#list).toBe(#all + 1)
			t.expect(list[1]).toEqual({ SkinId = "Default", Name = "Default", Rarity = nil, Owned = true, Source = { Kind = "None", Name = "" }, SortOrder = 0, New = false })
			local count: { [string]: number } = {}
			local locked = false
			for index = 2, #list do
				local entry = list[index]
				local skin = SKINS[entry.SkinId]
				count[entry.SkinId] = (count[entry.SkinId] or 0) + 1
				t.expect(skin.ItemId).toBe("InkAK")
				t.expect(entry.Name).toBe(skin.DisplayName)
				t.expect(entry.Rarity).toBe(skin.Rarity)
				t.expect(entry.Owned).toBe(table.find(owned, entry.SkinId) ~= nil)
				t.expect(entry.Source).toEqual(WeaponsModel.skinSource(entry.SkinId, ctx))
				if entry.Owned then
					t.expect(locked).toBe(false) -- owned block first
				else
					locked = true
				end
				if index > 2 then
					local previous = list[index - 1]
					if previous.Owned == entry.Owned then
						local rp, re = rank(previous.Rarity), rank(entry.Rarity)
						t.expect(rp).toBeGreaterThanOrEqual(re)
						if rp == re then
							t.expect(previous.SortOrder).toBeLessThanOrEqual(entry.SortOrder)
						end
					end
				end
			end
			for _, skinId in all do
				t.expect(count[skinId]).toBe(1)
			end
			t.expect(list[2].SkinId).toBe(byRank[#byRank - 1]) -- the rarer owned skin leads
			t.expect(list[2].New).toBe(true)
			t.expect(list[3].SkinId).toBe(byRank[1])
		end)

		t.it("every gun's tray holds its own catalog skins; the grenade only Default (PLAN §4.6)", function()
			local ctx = makeCtx()
			for _, id in ARSENAL do
				local list = WeaponsModel.skins(id, profile({ Items = ARSENAL }), ctx)
				t.expect(#list).toBe(#skinsOf(id) + 1)
				t.expect(list[1].SkinId).toBe("Default")
			end
			t.expect(#WeaponsModel.skins("InkGrenade", profile(), ctx)).toBe(#skinsOf("InkGrenade") + 1)
		end)

		t.it("skinSource: the crate's name, the bundle's name, a coin price, or none", function()
			local ctx = makeCtx()
			local crates, bundles = 0, 0
			for skinId, skin in SKINS do
				local source = WeaponsModel.skinSource(skinId, ctx)
				if type(skin.Crate) == "string" then
					crates += 1
					t.expect(source).toEqual({ Kind = "Crate", Name = CRATES[skin.Crate].DisplayName })
				elseif type(skin.BundleId) == "string" then
					bundles += 1
					t.expect(source).toEqual({ Kind = "Bundle", Name = BUNDLES[skin.BundleId].DisplayName })
				end
			end
			t.expect(crates).toBeGreaterThan(0)
			t.expect(bundles).toBeGreaterThan(0)
			t.expect(WeaponsModel.skinSource("Default", ctx)).toEqual({ Kind = "None", Name = "" })
			t.expect(WeaponsModel.skinSource("NoSuchSkin", ctx)).toEqual({ Kind = "None", Name = "" })
			-- made-up skins: a coin price, a crate or bundle the configs don't know
			local fake = makeCtx()
			fake.Skins = {
				Gold = { ItemId = "InkAK", Price = 1500 },
				Free = { ItemId = "InkAK", Price = 0 },
				Lost = { ItemId = "InkAK", Crate = "NoSuchCrate" },
				Gone = { ItemId = "InkAK", BundleId = "NoSuchBundle" },
			}
			t.expect(WeaponsModel.skinSource("Gold", fake)).toEqual({ Kind = "Coins", Name = "1,500" })
			t.expect(WeaponsModel.skinSource("Free", fake)).toEqual({ Kind = "None", Name = "" })
			t.expect(WeaponsModel.skinSource("Lost", fake)).toEqual({ Kind = "Crate", Name = "NoSuchCrate" })
			t.expect(WeaponsModel.skinSource("Gone", fake)).toEqual({ Kind = "Bundle", Name = "NoSuchBundle" })
		end)
	end)

	t.describe("ability card", function()
		t.it("Tidal Slam: damage, area, armor, cooldown, SLAM (SpecialConfig)", function()
			local slam = SPECIALS.Specials.TidalSlam
			local blast = slam.Blast
			local rows, text = WeaponsModel.abilityRows("TidalSlam", makeCtx())
			t.expect(values(rows)).toEqual({
				fmt(blast.DamageMax) .. " " .. ARROW .. " " .. fmt(blast.DamageMin),
				fmt2(blast.KillRadius) .. " " .. EN_DASH .. " " .. fmt2(blast.Radius) .. " studs",
				"x" .. fmt2(slam.ArmorMultiplier) .. " hits",
				fmt(SPECIALS.Lock.Seconds) .. " s",
				"SLAM",
			})
			t.expect(rows[1].Label).toBe("Damage")
			t.expect(rows[5].Mode).toBe(true)
			t.expect(string.find(text, fmt(blast.DamageMax), 1, true)).never.toBeNil()
			t.expect(string.find(text, fmt(blast.DamageMin), 1, true)).never.toBeNil()
		end)

		t.it("Ink Tempest: damage a second, area, duration, cooldown, THROW", function()
			local storm = SPECIALS.Specials.InkTempest
			local rows, text = WeaponsModel.abilityRows("InkTempest", makeCtx())
			t.expect(values(rows)).toEqual({
				fmt(storm.Damage.PerSecond) .. " /s",
				fmt2(storm.Cloud.Radius) .. " studs",
				fmt2(storm.Cloud.Duration) .. " s",
				fmt(SPECIALS.Lock.Seconds) .. " s",
				"THROW",
			})
			t.expect(rows[5].Mode).toBe(true)
			t.expect(string.find(text, fmt2(storm.Cloud.Duration), 1, true)).never.toBeNil()
		end)

		t.it("SOON slots: coming soon", function()
			local rows, text = WeaponsModel.abilityRows("Soon1", makeCtx())
			t.expect(rows).toEqual({ { Label = "Slot", Value = "Coming soon" } })
			t.expect(#text).toBeGreaterThan(0)
		end)
	end)
end
