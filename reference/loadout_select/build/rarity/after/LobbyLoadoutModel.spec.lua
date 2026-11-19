--!strict
-- Lobby/LoadoutModel (2026-10-15, InkShot Loadout build, Model session): the Loadout screen's pure logic
-- (LobbyController.LoadoutModel; reference/loadout_inkshot/PLAN.md §5, build/CONTRACT.md) against the real configs
-- (ItemCatalog, WeaponConfig, SubWeaponConfig, SpecialConfig, PassiveConfig, Rarity, CrateConfig, BundleCatalog) with
-- fake Data / Loadout / Purchase views, no instances: tile tiers (ItemRarity's, as Equip v2's), lookups, search ranking, the
-- Select list, the skins list, the 6 card rows with ▲ / ▼ and passive deltas, the buttons, the messages, the version.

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
local ItemRarity = require(Config.ItemRarity) :: any -- (LoadoutSelect D5 A) every weapon's and ability's tier
local CrateConfig = require(Config.CrateConfig)
local BundleCatalog = require(Config.BundleCatalog)
local PlayerConfig = require(Config.PlayerConfig)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local Lobby = Controllers.LobbyController
local LoadoutModel = require(Lobby.LoadoutModel) :: any
local WeaponsModel = require(Lobby.WeaponsModel) :: any
local WeaponStats = require(Lobby.WeaponStats)
local ShopModel = require(Lobby.ShopModel)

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
local BULLET = "\u{2022}" -- "•"
local NONE = "\u{2014}" -- "—"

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
local function makeCtx(passives: any?, extra: { [string]: any }?): any
	local ctx: { [string]: any } = {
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
	for key, value in extra or {} do
		ctx[key] = value
	end
	return ctx
end

-- PassiveConfig with EffectsEnabled forced either way.
local function effects(on: boolean): any
	return setmetatable({ EffectsEnabled = on }, { __index = PASSIVES })
end

local function loadout(fields: { [string]: any }?): any
	local l: { [string]: any } = { Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam", Skins = {} }
	for key, value in fields or {} do
		l[key] = value
	end
	return l
end

-- A fake ProfileAdapter.LobbyData: Items = owned guns (default skin), Skins = owned skin ids, Loadout = loadout 1.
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
	return {
		Coins = o.Coins or 0,
		Owned = owned,
		WeaponKills = o.Kills,
		Passives = o.Passives or {},
		Seen = {},
		Loadouts = { o.Loadout or loadout(), loadout(), loadout(), loadout() },
		Selected = 1,
	}
end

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

local function ids(list: { any }): { string }
	local out: { string } = {}
	for _, entry in list do
		table.insert(out, entry.Id or entry.SkinId)
	end
	return out
end
local function values(rows: { any }): { string }
	local out: { string } = {}
	for _, row in rows do
		table.insert(out, row.Value)
	end
	return out
end
local function labels(rows: { any }): { string }
	local out: { string } = {}
	for _, row in rows do
		table.insert(out, row.Label)
	end
	return out
end
local function arrows(rows: { any }): { [number]: any }
	local out: { [number]: any } = {}
	for index, row in rows do
		out[index] = if row.Arrow == nil then false else row.Arrow
	end
	return out
end
local function find(list: { any }, id: string): any
	for _, entry in list do
		if entry.Id == id or entry.SkinId == id then
			return entry
		end
	end
	return nil
end

local function guns(): { string }
	local list: { string } = {}
	for _, id in ARSENAL do
		if WEAPONS[id] ~= nil then
			table.insert(list, id)
		end
	end
	table.sort(list)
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
local function crateSkin(itemId: string): string
	return skinsOf(itemId, function(skin: any): boolean
		return type(skin.Crate) == "string"
	end)[1]
end
local function bundleSkin(itemId: string): string
	return skinsOf(itemId, function(skin: any): boolean
		return type(skin.BundleId) == "string"
	end)[1]
end

-- The card's numbers worked out from WeaponConfig (the formulas of WeaponStats / WeaponsModel.stats).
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
		head = w.Damage
	else
		local own = if type(w.Zones) == "table" then w.Zones.Head else nil
		head = math.max(1, math.floor(w.Damage * (own or HEAD) + 0.5))
	end
	return { Rate = rate, Pellets = pellets, Damage = w.Damage, Head = head, DPS = w.Damage * pellets * rate, Range = w.Range }
end
local MODES: { [string]: string } = {
	InkAK = "AUTO",
	InkBurstRifle = "BURST",
	InkShotgun = "PUMP",
	InkSniper = "CHARGE",
	InkPistol = "SEMI",
	InkRPG = "SINGLE",
}
local function arrowOf(mine: number, theirs: number, sign: number): any
	local difference = (math.round(mine * 10) - math.round(theirs * 10)) * sign
	return if difference > 0 then "Up" elseif difference < 0 then "Down" else false
end

-- A twin of the Ink AK (same WeaponConfig numbers, its own id and price) for the equal-numbers and price-tier cases.
local function twinCtx(): any
	local catalog = setmetatable({
		TwinAK = { Id = "TwinAK", Kind = "Weapon", DisplayName = "Ink Twin AK", Arsenal = { Slot = "Primary", Price = 500, Starter = false, ShopOrder = 99 } },
	}, { __index = CATALOG })
	local weapons = setmetatable({ TwinAK = WEAPONS.InkAK }, { __index = WEAPONS })
	return makeCtx(nil, { Catalog = catalog, Weapons = weapons, Stats = { Weapons = weapons, Subs = SUBS, HeadMultiplier = HEAD, MaxInk = MAX_INK } })
end

return function(t: TestKit.Context)
	t.describe("constants and lookups", function()
		t.it("slot cards, ability tiles, search order, button roles", function()
			t.expect(LoadoutModel.Slots).toEqual({ "Primary", "Secondary", "Utility" })
			t.expect(LoadoutModel.AbilityKeys).toEqual({ "Ability1", "Ability2", "Ability3" })
			t.expect(LoadoutModel.Categories).toEqual({ "Primary", "Secondary", "Utility", "Ability" })
			t.expect(LoadoutModel.Roles).toEqual({ "Equip", "Preview", "Skins", "Buy" })
			t.expect(LoadoutModel.DefaultSkin).toBe(WeaponsModel.DefaultSkin)
			t.expect(LoadoutModel.SoonOf).toEqual({ Ability2 = "Soon1", Ability3 = "Soon2" })
			for _, soon in WeaponsModel.SoonAbilities do
				t.expect(LoadoutModel.SoonNames[soon]).toBeA("string")
			end
		end)

		t.it("Tiers: LoadoutModel.Tiers and the live EquipViewV2.Tiers both read ItemRarity (+ the Random tile)", function()
			-- (LoadoutSelect D5 A, 2026-10-17) every arsenal weapon and special: its ItemCatalog Rarity field, via ItemRarity
			local expected: { [string]: string } = { Random = "Common" }
			for id, tier in ItemRarity.Tiers do
				expected[id] = tier
			end
			for _, id in ARSENAL do
				t.expect(expected[id]).toBe(ItemRarity.of(id))
			end
			t.expect(expected.TidalSlam).toBe(ItemRarity.of("TidalSlam"))
			t.expect(expected.InkTempest).toBe(ItemRarity.of("InkTempest"))
			local copy: { [string]: string } = {}
			for id, tier in LoadoutModel.Tiers do
				copy[id] = tier
			end
			t.expect(copy).toEqual(expected)
			local ok, view = pcall(require, Controllers.EquipController.EquipViewV2)
			t.expect(ok).toBe(true)
			local live: { [string]: string } = {}
			for id, tier in (view :: any).Tiers do
				live[id] = tier
			end
			t.expect(live).toEqual(expected)
			-- the price fallback is ItemRarity's rule
			t.expect(LoadoutModel.PriceTiers).toEqual(ItemRarity.PriceTiers)
		end)

		t.it("tierOf: the Tiers table first (each item's ItemRarity tier); SOON slots and unknown ids are Common", function()
			local ctx = makeCtx()
			for id, tier in LoadoutModel.Tiers do
				t.expect(LoadoutModel.tierOf(id, ctx)).toBe(tier)
			end
			t.expect(LoadoutModel.tierOf("Soon1", ctx)).toBe("Common")
			t.expect(LoadoutModel.tierOf("Soon2", ctx)).toBe("Common")
			t.expect(LoadoutModel.tierOf("NoSuchGun", ctx)).toBe("Common") -- no price: the first step
			for _, id in STARTERS do
				t.expect(LoadoutModel.tierOf(id, ctx)).toBe(ItemRarity.of(id))
			end
			for _, id in ARSENAL do
				t.expect(table.find(Rarity.Order :: any, LoadoutModel.tierOf(id, ctx))).never.toBeNil()
			end
		end)

		t.it("tierOf: the price fallback steps at 1, 2,000, 3,000, 3,500 (ItemRarity's price rule)", function()
			local catalog: { [string]: any } = {}
			for price, _ in { [0] = true, [1] = true, [1999] = true, [2000] = true, [2999] = true, [3000] = true, [3499] = true, [3500] = true, [99999] = true } do
				catalog["Fake" .. price] = { Kind = "Weapon", Arsenal = { Slot = "Primary", Price = price } }
			end
			local ctx = makeCtx(nil, { Catalog = catalog })
			t.expect(LoadoutModel.tierOf("Fake0", ctx)).toBe("Common")
			t.expect(LoadoutModel.tierOf("Fake1", ctx)).toBe("Uncommon")
			t.expect(LoadoutModel.tierOf("Fake1999", ctx)).toBe("Uncommon")
			t.expect(LoadoutModel.tierOf("Fake2000", ctx)).toBe("Rare")
			t.expect(LoadoutModel.tierOf("Fake2999", ctx)).toBe("Rare")
			t.expect(LoadoutModel.tierOf("Fake3000", ctx)).toBe("Epic")
			t.expect(LoadoutModel.tierOf("Fake3499", ctx)).toBe("Epic")
			t.expect(LoadoutModel.tierOf("Fake3500", ctx)).toBe("Legendary")
			t.expect(LoadoutModel.tierOf("Fake99999", ctx)).toBe("Legendary")
			-- at every arsenal gun's price the fallback is ItemRarity's price rule (LoadoutSelect D5 A: the item's own tier is
			-- its ItemCatalog Rarity field, which the user may set away from its price)
			local real = makeCtx()
			for _, id in ARSENAL do
				local price = WeaponsModel.price(id, real)
				catalog["Same" .. id] = { Kind = "Weapon", Arsenal = { Slot = "Primary", Price = price } }
				t.expect(LoadoutModel.tierOf("Same" .. id, ctx)).toBe(ItemRarity.byPrice(price))
			end
			t.expect(LoadoutModel.tierOf("TwinAK", twinCtx())).toBe("Uncommon") -- 500 coins, not in the table
		end)

		t.it("name and shortName: catalog names, the SOON slots' icons, a leading \"Ink \" dropped", function()
			local ctx = makeCtx()
			for _, id in ARSENAL do
				t.expect(LoadoutModel.name(id, ctx)).toBe(CATALOG[id].DisplayName)
			end
			t.expect(LoadoutModel.name("TidalSlam", ctx)).toBe(CATALOG.TidalSlam.DisplayName)
			t.expect(LoadoutModel.name("Soon1", ctx)).toBe("Rain Cloud")
			t.expect(LoadoutModel.name("Soon2", ctx)).toBe("Splash")
			t.expect(LoadoutModel.name("NoSuchGun", ctx)).toBe("NoSuchGun")
			t.expect(LoadoutModel.shortName("Ink AK")).toBe("AK")
			t.expect(LoadoutModel.shortName("Ink Burst Rifle")).toBe("Burst Rifle")
			t.expect(LoadoutModel.shortName("Ink Tempest")).toBe("Tempest")
			t.expect(LoadoutModel.shortName("Tidal Slam")).toBe("Tidal Slam")
			t.expect(LoadoutModel.shortName("Inkling Blaster")).toBe("Inkling Blaster") -- only the word "Ink"
			t.expect(LoadoutModel.shortName("Ink")).toBe("Ink")
		end)

		t.it("categoryOf: the arsenal slot, Ability for specials and SOON, nil for anything else", function()
			local ctx = makeCtx()
			for _, id in ARSENAL do
				t.expect(LoadoutModel.categoryOf(id, ctx)).toBe(CATALOG[id].Arsenal.Slot)
			end
			t.expect(LoadoutModel.categoryOf("InkRPG", ctx)).toBe("Utility")
			t.expect(LoadoutModel.categoryOf("TidalSlam", ctx)).toBe("Ability")
			t.expect(LoadoutModel.categoryOf("InkTempest", ctx)).toBe("Ability")
			t.expect(LoadoutModel.categoryOf("Soon1", ctx)).toBe("Ability")
			for _, id in { "SwellRoller", "TentacleHair", "NoSuchGun", "Random" } do
				t.expect(LoadoutModel.categoryOf(id, ctx)).toBeNil()
			end
		end)

		t.it("categoryOfSlot and slotKeyOf: the three ability tiles share the Ability list", function()
			t.expect(LoadoutModel.categoryOfSlot("Primary")).toBe("Primary")
			t.expect(LoadoutModel.categoryOfSlot("Utility")).toBe("Utility")
			for _, key in LoadoutModel.AbilityKeys do
				t.expect(LoadoutModel.categoryOfSlot(key)).toBe("Ability")
			end
			local ctx = makeCtx()
			t.expect(LoadoutModel.slotKeyOf("InkSniper", ctx)).toBe("Primary")
			t.expect(LoadoutModel.slotKeyOf("InkPistol", ctx)).toBe("Secondary")
			t.expect(LoadoutModel.slotKeyOf("InkRPG", ctx)).toBe("Utility")
			t.expect(LoadoutModel.slotKeyOf("InkTempest", ctx)).toBe("Ability1")
			t.expect(LoadoutModel.slotKeyOf("Soon2", ctx)).toBe("Ability1")
			t.expect(LoadoutModel.slotKeyOf("NoSuchGun", ctx)).toBeNil()
		end)

		t.it("kindOf: guns (the RPG too), the grenade, abilities, SOON and unknown ids", function()
			local ctx = makeCtx()
			for _, id in guns() do
				t.expect(LoadoutModel.kindOf(id, ctx)).toBe("Gun")
			end
			t.expect(LoadoutModel.kindOf("InkRPG", ctx)).toBe("Gun")
			t.expect(LoadoutModel.kindOf("InkGrenade", ctx)).toBe("Utility")
			t.expect(LoadoutModel.kindOf("TidalSlam", ctx)).toBe("Ability")
			t.expect(LoadoutModel.kindOf("InkTempest", ctx)).toBe("Ability")
			t.expect(LoadoutModel.kindOf("Soon1", ctx)).toBe("Soon")
			t.expect(LoadoutModel.kindOf("NoSuchGun", ctx)).toBe("Soon")
		end)

		t.it("slotItem: the slot cards, Ability 1 = the Special, 2-3 = the SOON slots", function()
			local ctx = makeCtx()
			local l = loadout({ Primary = "InkSniper", Utility = "InkRPG", Special = "InkTempest" })
			t.expect(LoadoutModel.slotItem("Primary", l, ctx)).toBe("InkSniper")
			t.expect(LoadoutModel.slotItem("Secondary", l, ctx)).toBe("InkPistol")
			t.expect(LoadoutModel.slotItem("Utility", l, ctx)).toBe("InkRPG")
			t.expect(LoadoutModel.slotItem("Ability1", l, ctx)).toBe("InkTempest")
			t.expect(LoadoutModel.slotItem("Ability2", l, ctx)).toBe("Soon1")
			t.expect(LoadoutModel.slotItem("Ability3", l, ctx)).toBe("Soon2")
			t.expect(LoadoutModel.slotItem("Special", l, ctx)).toBeNil()
			t.expect(LoadoutModel.slotItem("Skins", l, ctx)).toBeNil()
			t.expect(LoadoutModel.slotItem("Primary", nil, ctx)).toBeNil()
			t.expect(LoadoutModel.slotItem("Ability2", nil, ctx)).toBe("Soon1")
		end)
	end)

	t.describe("matchTier (PanelModel's ranking)", function()
		t.it("exact 0, prefix 1, word start 2, substring 3, no match nil", function()
			t.expect(LoadoutModel.matchTier("Ink AK", "ink ak")).toBe(0)
			t.expect(LoadoutModel.matchTier("Ink AK", "ink")).toBe(1)
			t.expect(LoadoutModel.matchTier("Ink Burst Rifle", "rifle")).toBe(2)
			t.expect(LoadoutModel.matchTier("Ink Sniper", "iper")).toBe(3)
			t.expect(LoadoutModel.matchTier("Ink Sniper", "rpg")).toBeNil()
			t.expect(LoadoutModel.matchTier("Ink Burst Rifle", "r")).toBe(2) -- a later word start beats an earlier substring
		end)

		t.it("case-insensitive; camelCase and digit word starts; an empty query is a prefix", function()
			t.expect(LoadoutModel.matchTier("INK AK", "Ink Ak")).toBe(0)
			t.expect(LoadoutModel.matchTier("InkSniper", "sniper")).toBe(2)
			t.expect(LoadoutModel.matchTier("Mk2Rifle", "rifle")).toBe(2)
			t.expect(LoadoutModel.matchTier("Mk2Rifle", "2")).toBe(2)
			t.expect(LoadoutModel.matchTier("Ink AK", "")).toBe(1)
			t.expect(LoadoutModel.matchTier("Ink Tempest", "pest")).toBe(3)
		end)
	end)

	t.describe("the Select list", function()
		t.it("each slot lists WeaponsModel.items in its order, all InSlot", function()
			local ctx = makeCtx()
			local data = profile({ Items = { "InkAK", "InkPistol", "InkGrenade", "InkSniper" } })
			for _, slotKey in { "Primary", "Secondary", "Utility" } do
				local list = LoadoutModel.list(slotKey, "", data, ctx)
				t.expect(ids(list)).toEqual(WeaponsModel.items(slotKey, data, ctx))
				for _, entry in list do
					t.expect(entry.InSlot).toBe(true)
					t.expect(entry.Category).toBe(slotKey)
				end
			end
			-- owned first: the Ink Sniper moves up behind the Ink AK
			local primary = ids(LoadoutModel.list("Primary", "", data, ctx))
			t.expect(primary[1]).toBe("InkAK")
			t.expect(primary[2]).toBe("InkSniper")
		end)

		t.it("the three ability tiles list the specials, then Rain Cloud and Splash (SOON, never locked)", function()
			local ctx = makeCtx()
			local data = profile()
			local expected = WeaponsModel.items("Abilities", data, ctx)
			for _, key in LoadoutModel.AbilityKeys do
				t.expect(ids(LoadoutModel.list(key, "", data, ctx))).toEqual(expected)
			end
			local list = LoadoutModel.list("Ability1", "", data, ctx)
			local rain, splash = find(list, "Soon1"), find(list, "Soon2")
			t.expect(rain.Name).toBe("Rain Cloud")
			t.expect(splash.Name).toBe("Splash")
			for _, soon in { rain, splash } do
				t.expect(soon.Soon).toBe(true)
				t.expect(soon.Owned).toBe(false)
				t.expect(soon.Locked).toBe(false)
				t.expect(soon.Equipped).toBe(false)
				t.expect(soon.Affordable).toBe(false)
				t.expect(soon.Category).toBe("Ability")
			end
			local slam = find(list, "TidalSlam")
			t.expect(slam.Owned).toBe(true)
			t.expect(slam.Equipped).toBe(true)
			t.expect(slam.Tier).toBe(ItemRarity.of("TidalSlam"))
			t.expect(find(list, "InkTempest").Equipped).toBe(false)
		end)

		t.it("an owned starter: owned, equipped, free, not locked; its tier and short name", function()
			local ctx = makeCtx()
			local list = LoadoutModel.list("Primary", "", profile(), ctx)
			local ak = find(list, "InkAK")
			t.expect(ak).toEqual({
				Id = "InkAK",
				Name = CATALOG.InkAK.DisplayName,
				ShortName = "AK",
				Tier = ItemRarity.of("InkAK"),
				Category = "Primary",
				InSlot = true,
				Owned = true,
				Equipped = true,
				Soon = false,
				Price = 0,
				Affordable = false,
				Locked = false,
			})
		end)

		t.it("unowned guns: locked with their price; Affordable only with enough coins", function()
			local ctx = makeCtx()
			local price = WeaponsModel.price("InkSniper", ctx)
			local poor = find(LoadoutModel.list("Primary", "", profile({ Coins = price - 1 }), ctx), "InkSniper")
			t.expect(poor.Owned).toBe(false)
			t.expect(poor.Locked).toBe(true)
			t.expect(poor.Price).toBe(price)
			t.expect(poor.Affordable).toBe(false)
			t.expect(poor.Equipped).toBe(false)
			t.expect(poor.Tier).toBe(ItemRarity.of("InkSniper"))
			local rich = find(LoadoutModel.list("Primary", "", profile({ Coins = price }), ctx), "InkSniper")
			t.expect(rich.Affordable).toBe(true)
			t.expect(rich.Locked).toBe(true)
			local rpg = find(LoadoutModel.list("Utility", "", profile({ Coins = 99999 }), ctx), "InkRPG")
			t.expect(rpg.Tier).toBe(ItemRarity.of("InkRPG"))
			t.expect(rpg.ShortName).toBe("RPG")
		end)

		t.it("Equipped reads the selected loadout; a loadout argument overrides it", function()
			local ctx = makeCtx()
			local data = profile({ Items = { "InkAK", "InkPistol", "InkGrenade", "InkRPG" }, Loadout = loadout({ Utility = "InkRPG" }) })
			local list = LoadoutModel.list("Utility", "", data, ctx)
			t.expect(find(list, "InkRPG").Equipped).toBe(true)
			t.expect(find(list, "InkGrenade").Equipped).toBe(false)
			data.Selected = 2 -- loadout 2 keeps the grenade
			list = LoadoutModel.list("Utility", "", data, ctx)
			t.expect(find(list, "InkGrenade").Equipped).toBe(true)
			list = LoadoutModel.list("Utility", "", data, ctx, loadout({ Utility = "InkRPG" }))
			t.expect(find(list, "InkRPG").Equipped).toBe(true)
			-- a profile without loadouts equips nothing
			local bare = profile()
			bare.Loadouts = nil
			for _, entry in LoadoutModel.list("Primary", "", bare, ctx) do
				t.expect(entry.Equipped).toBe(false)
			end
		end)

		t.it("without a query only this slot is listed", function()
			local ctx = makeCtx()
			for _, slotKey in { "Primary", "Secondary", "Utility", "Ability1" } do
				for _, entry in LoadoutModel.list(slotKey, "", profile(), ctx) do
					t.expect(entry.InSlot).toBe(true)
					t.expect(entry.Match).toBeNil()
				end
				t.expect(#LoadoutModel.list(slotKey, "   ", profile(), ctx)).toBe(#LoadoutModel.list(slotKey, "", profile(), ctx))
			end
		end)

		t.it("a query filters this slot (order kept) and appends the other slots' matches", function()
			local ctx = makeCtx()
			local data = profile()
			-- "burst": only the Burst Rifle stays in Primary
			t.expect(ids(LoadoutModel.list("Primary", "burst", data, ctx))).toEqual({ "InkBurstRifle" })
			-- "sniper" from Secondary: nothing here, the Ink Sniper from Primary with its slot
			local list = LoadoutModel.list("Secondary", "sniper", data, ctx)
			t.expect(ids(list)).toEqual({ "InkSniper" })
			t.expect(list[1].InSlot).toBe(false)
			t.expect(list[1].Category).toBe("Primary")
			-- "ink" from Primary: all four Primary guns in place, then every other "Ink ..." item in slot order
			list = LoadoutModel.list("Primary", "ink", data, ctx)
			local expected = WeaponsModel.items("Primary", data, ctx)
			for _, category in { "Secondary", "Utility", "Abilities" } do
				for _, id in WeaponsModel.items(category, data, ctx) do
					if string.find(string.lower(LoadoutModel.name(id, ctx)), "ink", 1, true) == 1 then
						table.insert(expected, id)
					end
				end
			end
			t.expect(ids(list)).toEqual(expected)
		end)

		t.it("other slots' matches rank exact, prefix, word start, substring (names before aliases)", function()
			local ctx = makeCtx()
			local data = profile()
			-- "r" from the ability list: Rain Cloud here; then word starts (Burst Rifle, RPG), the AK by its class
			-- "Assault Rifle", then substrings (Sniper, Grenade)
			t.expect(ids(LoadoutModel.list("Ability1", "r", data, ctx))).toEqual({ "Soon1", "InkBurstRifle", "InkRPG", "InkAK", "InkSniper", "InkGrenade" })
			for _, query in { "i", "in", "s", "a", "pist", "ink a", "tidal" } do
				for _, slotKey in { "Primary", "Secondary", "Utility", "Ability1" } do
					local list = LoadoutModel.list(slotKey, query, data, ctx)
					local outside = false
					local last = -1
					for _, entry in list do
						t.expect(entry.Match).never.toBeNil()
						if entry.InSlot then
							t.expect(outside).toBe(false) -- this slot's items come first
						else
							outside = true
							t.expect(entry.Match >= last).toBe(true)
							last = entry.Match
						end
					end
				end
			end
		end)

		t.it("a query is trimmed and case-insensitive; no match lists nothing", function()
			local ctx = makeCtx()
			local data = profile()
			t.expect(ids(LoadoutModel.list("Secondary", "  SNIPER  ", data, ctx))).toEqual({ "InkSniper" })
			t.expect(ids(LoadoutModel.list("Primary", "Ink AK", data, ctx))).toEqual({ "InkAK" })
			t.expect(LoadoutModel.list("Primary", "Ink AK", data, ctx)[1].Match).toBe(0)
			t.expect(LoadoutModel.list("Primary", "zzz", data, ctx)).toEqual({})
			t.expect(#LoadoutModel.list("Primary", nil, data, ctx)).toBe(#WeaponsModel.items("Primary", data, ctx))
		end)

		t.it("class lines are aliases: \"launcher\" finds the RPG, \"assault\" the AK, \"special\" both abilities", function()
			local ctx = makeCtx()
			local data = profile()
			t.expect(ids(LoadoutModel.list("Primary", "launcher", data, ctx))).toEqual({ "InkRPG" })
			t.expect(ids(LoadoutModel.list("Secondary", "assault", data, ctx))).toEqual({ "InkAK" })
			local specials = ids(LoadoutModel.list("Primary", "special", data, ctx))
			table.sort(specials)
			t.expect(specials).toEqual({ "InkTempest", "TidalSlam" })
			-- "pistol": the Ink Pistol's name is a word start (2), its class "Pistol" an exact alias (0): the best tier counts
			local list = LoadoutModel.list("Primary", "pistol", data, ctx)
			t.expect(ids(list)).toEqual({ "InkPistol" })
			t.expect(list[1].Match).toBe(0)
		end)

		t.it("the hidden old weapons and cosmetics are never listed, even when searched", function()
			local ctx = makeCtx()
			for _, query in { "roller", "slosher", "splatling", "tentacle", "hat" } do
				for _, entry in LoadoutModel.list("Primary", query, profile(), ctx) do
					t.expect(CATALOG[entry.Id] == nil or not CATALOG[entry.Id].Hidden).toBe(true)
					t.expect(LoadoutModel.categoryOf(entry.Id, ctx)).never.toBeNil()
				end
			end
			t.expect(LoadoutModel.list("Primary", "roller", profile(), ctx)).toEqual({})
		end)
	end)

	t.describe("the skins list", function()
		t.it("WeaponsModel.skins order: Default first (Common); rarity tiers, owned, sources", function()
			local ctx = makeCtx()
			local koi = bundleSkin("InkAK")
			local data = profile({ Skins = { koi } })
			local list = LoadoutModel.skinList("InkAK", "", data, loadout(), ctx)
			local expected = WeaponsModel.skins("InkAK", data, ctx)
			t.expect(#list).toBe(#expected)
			for index, skin in expected do
				local entry = list[index]
				t.expect(entry.SkinId).toBe(skin.SkinId)
				t.expect(entry.Name).toBe(skin.Name)
				t.expect(entry.Owned).toBe(skin.Owned)
				t.expect(entry.Source).toEqual(skin.Source)
				t.expect(entry.Tier).toBe(skin.Rarity or "Common")
			end
			t.expect(list[1].SkinId).toBe("Default")
			t.expect(list[1].Tier).toBe("Common")
			t.expect(list[1].Owned).toBe(true)
			t.expect(find(list, koi).Tier).toBe(SKINS[koi].Rarity)
			t.expect(find(list, crateSkin("InkAK")).Source.Kind).toBe("Crate")
			t.expect(find(list, koi).New).toBe(true) -- owned and not seen
		end)

		t.it("Equipped = the skin the loadout wears on this gun (Default when none)", function()
			local ctx = makeCtx()
			local koi = bundleSkin("InkAK")
			local data = profile({ Skins = { koi } })
			local wearing = LoadoutModel.skinList("InkAK", "", data, loadout({ Skins = { Primary = koi } }), ctx)
			t.expect(find(wearing, koi).Equipped).toBe(true)
			t.expect(find(wearing, "Default").Equipped).toBe(false)
			local plain = LoadoutModel.skinList("InkAK", "", data, loadout(), ctx)
			t.expect(find(plain, "Default").Equipped).toBe(true)
			t.expect(find(plain, koi).Equipped).toBe(false)
		end)

		t.it("a gun that is not in its slot wears no skin", function()
			local ctx = makeCtx()
			local data = profile({ Items = { "InkAK", "InkPistol", "InkGrenade", "InkSniper" } })
			for _, entry in LoadoutModel.skinList("InkSniper", "", data, loadout(), ctx) do
				t.expect(entry.Equipped).toBe(false)
			end
		end)

		t.it("a query filters skins by name, in order", function()
			local ctx = makeCtx()
			local koi = bundleSkin("InkAK")
			local list = LoadoutModel.skinList("InkAK", "koi", profile(), loadout(), ctx)
			t.expect(#list).toBeGreaterThan(0)
			for _, entry in list do
				t.expect(string.find(string.lower(entry.Name), "koi", 1, true)).never.toBeNil()
				t.expect(entry.Match).never.toBeNil()
			end
			t.expect(find(list, koi)).never.toBeNil()
			t.expect(ids(LoadoutModel.skinList("InkAK", "default", profile(), loadout(), ctx))).toEqual({ "Default" })
			t.expect(LoadoutModel.skinList("InkAK", "zzz", profile(), loadout(), ctx)).toEqual({})
		end)

		t.it("the grenade and the abilities only have their Default", function()
			local ctx = makeCtx()
			t.expect(ids(LoadoutModel.skinList("InkGrenade", "", profile(), loadout(), ctx))).toEqual({ "Default" })
			t.expect(ids(LoadoutModel.skinList("TidalSlam", "", profile(), loadout(), ctx))).toEqual({ "Default" })
		end)
	end)

	t.describe("the weapon card", function()
		t.it("gun rows: the six labels with WeaponConfig's numbers for every arsenal gun", function()
			local ctx = makeCtx()
			local data = profile({ Items = ARSENAL })
			for _, id in guns() do
				local e = expectedGun(id)
				local pellets = if e.Pellets > 1 then " x" .. tostring(e.Pellets) else ""
				local card = LoadoutModel.card(id, nil, data, loadout(), ctx)
				t.expect(card.Kind).toBe("Gun")
				t.expect(labels(card.Rows)).toEqual({ "DAMAGE PER SECOND", "DAMAGE", "HEADSHOT DAMAGE", "FIRE RATE", "RANGE", "FIRE MODE" })
				t.expect(values(card.Rows)).toEqual({
					fmt(e.DPS),
					fmt(e.Damage) .. pellets,
					fmt(e.Head) .. pellets,
					tostring(math.round(e.Rate * 60)) .. " RPM",
					fmt(e.Range) .. " STUDS",
					MODES[id],
				})
				for _, row in card.Rows do
					t.expect(row.Delta).toBeNil() -- no passives equipped
				end
			end
		end)

		t.it("the Ink AK reads 600 RPM over 64 studs; the shotgun's pellets show as x8", function()
			local ctx = makeCtx()
			local ak = LoadoutModel.card("InkAK", nil, profile(), loadout(), ctx)
			t.expect(ak.Rows[4].Value).toBe(tostring(math.round(60 / WEAPONS.InkAK.FireInterval)) .. " RPM")
			t.expect(ak.Rows[5].Value).toBe(fmt(WEAPONS.InkAK.Range) .. " STUDS")
			local shotgun = LoadoutModel.card("InkShotgun", nil, profile(), loadout(), ctx)
			t.expect(string.find(shotgun.Rows[2].Value, " x" .. tostring(WEAPONS.InkShotgun.Pellets.Count), 1, true)).never.toBeNil()
			t.expect(shotgun.Rows[6].Value).toBe("PUMP")
		end)

		t.it("grenade rows: damage, blast radius, ink cost, throw speed, fuse, THROW", function()
			local g = SUBS.InkGrenade
			local card = LoadoutModel.card("InkGrenade", nil, profile(), loadout(), makeCtx())
			t.expect(card.Kind).toBe("Utility")
			t.expect(labels(card.Rows)).toEqual({ "DAMAGE", "BLAST RADIUS", "INK COST", "THROW SPEED", "FUSE", "TYPE" })
			t.expect(values(card.Rows)).toEqual({
				fmt(g.Blast.DamageMax) .. " " .. ARROW .. " " .. fmt(g.Blast.DamageMin),
				fmt2(g.Blast.Radius) .. " STUDS",
				fmt(g.InkCost) .. " INK",
				fmt(g.Throw.Speed),
				fmt2(g.Fuse) .. " s",
				"THROW",
			})
		end)

		t.it("Tidal Slam rows: effect, damage, area, instant, lock, key", function()
			local slam = SPECIALS.Specials.TidalSlam
			local card = LoadoutModel.card("TidalSlam", nil, profile(), loadout(), makeCtx())
			t.expect(card.Kind).toBe("Ability")
			t.expect(labels(card.Rows)).toEqual({ "EFFECT", "DAMAGE", "AREA", "LASTS", "LOCK AFTER USE", "KEY" })
			t.expect(values(card.Rows)).toEqual({
				"LEAP + SLAM",
				fmt(slam.Blast.DamageMax) .. " " .. ARROW .. " " .. fmt(slam.Blast.DamageMin),
				fmt2(slam.Blast.Radius) .. " STUDS",
				"INSTANT",
				fmt(SPECIALS.Lock.Seconds) .. " s",
				"Q / 4",
			})
		end)

		t.it("Ink Tempest rows: storm cloud, damage a second, area, duration, lock, key", function()
			local storm = SPECIALS.Specials.InkTempest
			local card = LoadoutModel.card("InkTempest", nil, profile(), loadout(), makeCtx())
			t.expect(values(card.Rows)).toEqual({
				"STORM CLOUD",
				fmt(storm.Damage.PerSecond) .. " /s",
				fmt2(storm.Cloud.Radius) .. " STUDS",
				fmt2(storm.Cloud.Duration) .. " s",
				fmt(SPECIALS.Lock.Seconds) .. " s",
				"Q / 4",
			})
		end)

		t.it("the KEY row follows ctx.AbilityKey", function()
			local card = LoadoutModel.card("TidalSlam", nil, profile(), loadout(), makeCtx(nil, { AbilityKey = "Y" }))
			t.expect(card.Rows[6].Value).toBe("Y")
		end)

		t.it("SOON cards: six dashes, no kills, no padlock, no arrows", function()
			local ctx = makeCtx()
			for _, soon in { "Soon1", "Soon2" } do
				local card = LoadoutModel.card(soon, nil, profile({ Kills = { [soon] = 3 } }), loadout(), ctx)
				t.expect(card.Kind).toBe("Soon")
				t.expect(card.Soon).toBe(true)
				t.expect(card.Locked).toBe(false)
				t.expect(card.ShowKills).toBe(false)
				t.expect(card.Title).toBe(LoadoutModel.SoonNames[soon])
				t.expect(card.Category).toBe("Ability")
				t.expect(labels(card.Rows)).toEqual(LoadoutModel.RowLabels.Soon)
				t.expect(values(card.Rows)).toEqual({ NONE, NONE, NONE, NONE, NONE, NONE })
				t.expect(arrows(card.Rows)).toEqual({ false, false, false, false, false, false })
				t.expect(card.Passives).toEqual({})
			end
		end)

		t.it("the title names a previewed skin; Default and other guns' skins keep the plain name", function()
			local ctx = makeCtx()
			local koi = bundleSkin("InkAK")
			local data = profile({ Skins = { koi } })
			t.expect(LoadoutModel.card("InkAK", nil, data, loadout(), ctx).Title).toBe(CATALOG.InkAK.DisplayName)
			t.expect(LoadoutModel.card("InkAK", "Default", data, loadout(), ctx).Title).toBe(CATALOG.InkAK.DisplayName)
			local card = LoadoutModel.card("InkAK", koi, data, loadout(), ctx)
			t.expect(card.Title).toBe(CATALOG.InkAK.DisplayName .. " " .. DOT .. " " .. SKINS[koi].DisplayName)
			t.expect(card.SkinId).toBe(koi)
			t.expect(card.Name).toBe(CATALOG.InkAK.DisplayName)
			t.expect(LoadoutModel.card("InkPistol", koi, data, loadout(), ctx).Title).toBe(CATALOG.InkPistol.DisplayName)
		end)

		t.it("kills: WeaponKills for any item; shown only for owned, unlocked, non-SOON items", function()
			local ctx = makeCtx()
			local data = profile({ Kills = { InkAK = 1243, InkSniper = 5, TidalSlam = 74 } })
			local ak = LoadoutModel.card("InkAK", nil, data, loadout(), ctx)
			t.expect(ak.Kills).toBe(1243)
			t.expect(ak.ShowKills).toBe(true)
			t.expect(ak.Owned).toBe(true)
			t.expect(ak.Locked).toBe(false)
			local sniper = LoadoutModel.card("InkSniper", nil, data, loadout(), ctx)
			t.expect(sniper.Kills).toBe(5)
			t.expect(sniper.ShowKills).toBe(false)
			t.expect(sniper.Locked).toBe(true)
			local slam = LoadoutModel.card("TidalSlam", nil, data, loadout(), ctx)
			t.expect(slam.Kills).toBe(74)
			t.expect(slam.ShowKills).toBe(true)
			t.expect(LoadoutModel.card("InkPistol", nil, data, loadout(), ctx).Kills).toBe(0)
		end)

		t.it("a locked skin locks the card: padlock on, kills hidden", function()
			local ctx = makeCtx()
			local skin = crateSkin("InkAK")
			local card = LoadoutModel.card("InkAK", skin, profile({ Kills = { InkAK = 9 } }), loadout(), ctx)
			t.expect(card.Owned).toBe(true) -- the gun
			t.expect(card.Locked).toBe(true) -- the skin
			t.expect(card.ShowKills).toBe(false)
			local owned = LoadoutModel.card("InkAK", skin, profile({ Skins = { skin }, Kills = { InkAK = 9 } }), loadout(), ctx)
			t.expect(owned.Locked).toBe(false)
			t.expect(owned.ShowKills).toBe(true)
		end)

		t.it("tier, kind and category on every card", function()
			local ctx = makeCtx()
			local cases: { { any } } = {
				{ "InkAK", ItemRarity.of("InkAK"), "Gun", "Primary" },
				{ "InkSniper", ItemRarity.of("InkSniper"), "Gun", "Primary" },
				{ "InkPistol", ItemRarity.of("InkPistol"), "Gun", "Secondary" },
				{ "InkRPG", ItemRarity.of("InkRPG"), "Gun", "Utility" },
				{ "InkGrenade", ItemRarity.of("InkGrenade"), "Utility", "Utility" },
				{ "InkTempest", ItemRarity.of("InkTempest"), "Ability", "Ability" },
				{ "Soon1", "Common", "Soon", "Ability" },
			}
			for _, case in cases do
				local card = LoadoutModel.card(case[1], nil, profile(), loadout(), ctx)
				t.expect(card.Id).toBe(case[1])
				t.expect(card.Tier).toBe(case[2])
				t.expect(card.Kind).toBe(case[3])
				t.expect(card.Category).toBe(case[4])
			end
		end)

		t.it("arrows: an unowned gun against the equipped one (higher is better; fire mode none)", function()
			local ctx = makeCtx()
			for _, id in { "InkSniper", "InkShotgun", "InkBurstRifle" } do
				local mine, theirs = expectedGun(id), expectedGun("InkAK")
				local card = LoadoutModel.card(id, nil, profile(), loadout(), ctx)
				t.expect(arrows(card.Rows)).toEqual({
					arrowOf(mine.DPS, theirs.DPS, 1),
					arrowOf(mine.Damage * mine.Pellets, theirs.Damage * theirs.Pellets, 1),
					arrowOf(mine.Head * mine.Pellets, theirs.Head * theirs.Pellets, 1),
					arrowOf(math.round(mine.Rate * 60), math.round(theirs.Rate * 60), 1),
					arrowOf(mine.Range, theirs.Range, 1),
					false,
				})
			end
			-- the slow, strong, long-range sniper against the AK
			local sniper = LoadoutModel.card("InkSniper", nil, profile(), loadout(), ctx)
			t.expect(arrows(sniper.Rows)).toEqual({ "Down", "Up", "Up", "Down", "Up", false })
		end)

		t.it("no arrows for the equipped item itself, or across kinds (the RPG against the grenade)", function()
			local ctx = makeCtx()
			local data = profile({ Items = ARSENAL })
			for _, id in { "InkAK", "InkPistol", "InkGrenade", "TidalSlam" } do
				t.expect(arrows(LoadoutModel.card(id, nil, data, loadout(), ctx).Rows)).toEqual({ false, false, false, false, false, false })
			end
			t.expect(arrows(LoadoutModel.card("InkRPG", nil, data, loadout(), ctx).Rows)).toEqual({ false, false, false, false, false, false })
			t.expect(arrows(LoadoutModel.card("InkGrenade", nil, data, loadout({ Utility = "InkRPG" }), ctx).Rows)).toEqual({ false, false, false, false, false, false })
			-- the comparison follows the given loadout: the AK against an equipped sniper flips the arrows
			local flipped = LoadoutModel.card("InkAK", nil, data, loadout({ Primary = "InkSniper" }), ctx)
			t.expect(arrows(flipped.Rows)).toEqual({ "Up", "Down", "Down", "Up", "Down", false })
		end)

		t.it("no arrow where the numbers are equal (a twin of the Ink AK)", function()
			local ctx = twinCtx()
			local data = profile()
			data.Owned.TwinAK = { Default = true }
			local card = LoadoutModel.card("TwinAK", nil, data, loadout(), ctx)
			t.expect(card.Kind).toBe("Gun")
			t.expect(values(card.Rows)).toEqual(values(LoadoutModel.card("InkAK", nil, data, loadout(), ctx).Rows))
			t.expect(arrows(card.Rows)).toEqual({ false, false, false, false, false, false })
		end)

		t.it("ability arrows: AREA only (Ink Tempest against Tidal Slam)", function()
			local ctx = makeCtx()
			local storm, slam = SPECIALS.Specials.InkTempest, SPECIALS.Specials.TidalSlam
			local card = LoadoutModel.card("InkTempest", nil, profile(), loadout(), ctx)
			t.expect(arrows(card.Rows)).toEqual({ false, false, arrowOf(storm.Cloud.Radius, slam.Blast.Radius, 1), false, false, false })
			local back = LoadoutModel.card("TidalSlam", nil, profile(), loadout({ Special = "InkTempest" }), ctx)
			t.expect(arrows(back.Rows)).toEqual({ false, false, arrowOf(slam.Blast.Radius, storm.Cloud.Radius, 1), false, false, false })
		end)

		t.it("passive deltas: the RPG's Long Flight range, the grenade's Long Throw and Short Fuse", function()
			local ctx = makeCtx(effects(true))
			local data = profile({ Items = ARSENAL, Passives = { InkRPG = { "LongFlight" }, InkGrenade = { "LongThrow", "ShortFuse" } } })
			local longFlight = (PASSIVES.find("InkRPG", "LongFlight"))
			local rpg = WeaponsModel.applyMods(WEAPONS.InkRPG, { longFlight })
			local card = LoadoutModel.card("InkRPG", nil, data, loadout(), ctx)
			t.expect(card.Rows[5].Value).toBe(fmt(rpg.Range) .. " STUDS")
			t.expect(card.Rows[5].Delta).toBe("+" .. fmt(rpg.Range - WEAPONS.InkRPG.Range))
			local grenade = WeaponsModel.applyMods(SUBS.InkGrenade, { (PASSIVES.find("InkGrenade", "LongThrow")), (PASSIVES.find("InkGrenade", "ShortFuse")) })
			local g = LoadoutModel.card("InkGrenade", nil, data, loadout(), ctx)
			t.expect(g.Rows[4].Value).toBe(fmt(grenade.Throw.Speed))
			t.expect(g.Rows[4].Delta).toBe("+" .. fmt(grenade.Throw.Speed - SUBS.InkGrenade.Throw.Speed))
			t.expect(g.Rows[5].Value).toBe(fmt2(grenade.Fuse) .. " s")
			t.expect(g.Rows[5].Delta).toBe(fmt2(grenade.Fuse - SUBS.InkGrenade.Fuse))
			t.expect(string.sub(g.Rows[5].Delta, 1, 1)).toBe("-")
			t.expect(g.Rows[1].Delta).toBeNil()
			-- with the effects off the card shows the plain numbers
			local off = LoadoutModel.card("InkRPG", nil, data, loadout(), makeCtx(effects(false)))
			t.expect(off.Rows[5].Value).toBe(fmt(WEAPONS.InkRPG.Range) .. " STUDS")
			t.expect(off.Rows[5].Delta).toBeNil()
		end)

		t.it("Passives: the gun's three tiles (WeaponsModel.passives); none for abilities", function()
			local ctx = makeCtx()
			local data = profile({ Kills = { InkAK = 60 } })
			local card = LoadoutModel.card("InkAK", nil, data, loadout(), ctx)
			t.expect(#card.Passives).toBe(#WeaponsModel.passives("InkAK", data, ctx))
			t.expect(#card.Passives).toBe(3)
			t.expect(card.Passives[2].Unlocked).toBe(true)
			t.expect(card.Passives[3].Unlocked).toBe(false)
			t.expect(LoadoutModel.card("TidalSlam", nil, data, loadout(), ctx).Passives).toEqual({})
		end)
	end)

	t.describe("the Select buttons", function()
		local function view(data: any, fields: { [string]: any }?): any
			local v: { [string]: any } = { Data = data, Loadout = data.Loadouts[data.Selected], Purchase = ShopModel.idle() }
			for key, value in fields or {} do
				v[key] = value
			end
			return v
		end
		local function roles(list: { any }): { string }
			local out: { string } = {}
			for _, b in list do
				table.insert(out, b.Role)
			end
			return out
		end

		t.it("an owned gun: EQUIP (green), PREVIEW (purple), SKINS (blue)", function()
			local ctx = makeCtx()
			local data = profile({ Items = { "InkAK", "InkPistol", "InkGrenade", "InkSniper" } })
			local list = LoadoutModel.buttons("InkSniper", nil, view(data), ctx)
			t.expect(list).toEqual({
				{ Role = "Equip", Face = "Green", Text = "EQUIP", Coin = false, Enabled = true, Kind = "Equip" },
				{ Role = "Preview", Face = "Purple", Text = "PREVIEW", Coin = false, Enabled = true, Kind = "Preview" },
				{ Role = "Skins", Face = "Blue", Text = "SKINS", Coin = false, Enabled = true, Kind = "Skins" },
			})
		end)

		t.it("the equipped gun reads EQUIPPED (grey, off) whatever skin it wears", function()
			local ctx = makeCtx()
			local koi = bundleSkin("InkAK")
			local data = profile({ Skins = { koi }, Loadout = loadout({ Skins = { Primary = koi } }) })
			local first = LoadoutModel.buttons("InkAK", nil, view(data), ctx)[1]
			t.expect(first).toEqual({ Role = "Equip", Face = "Grey", Text = "EQUIPPED", Coin = false, Enabled = false, Kind = "Equipped" })
			t.expect(roles(LoadoutModel.buttons("InkAK", nil, view(data), ctx))).toEqual({ "Equip", "Preview", "Skins" })
		end)

		t.it("an owned grenade or ability: Equip and Preview, no Skins", function()
			local ctx = makeCtx()
			local data = profile()
			t.expect(roles(LoadoutModel.buttons("InkGrenade", nil, view(data), ctx))).toEqual({ "Equip", "Preview" })
			t.expect(LoadoutModel.buttons("InkGrenade", nil, view(data), ctx)[1].Kind).toBe("Equipped")
			local slam = LoadoutModel.buttons("TidalSlam", nil, view(data), ctx)
			t.expect(roles(slam)).toEqual({ "Equip", "Preview" })
			t.expect(slam[1].Text).toBe("EQUIPPED")
			local tempest = LoadoutModel.buttons("InkTempest", nil, view(data), ctx)
			t.expect(tempest[1]).toEqual({ Role = "Equip", Face = "Green", Text = "EQUIP", Coin = false, Enabled = true, Kind = "Equip" })
			t.expect(roles(tempest)).toEqual({ "Equip", "Preview" })
		end)

		t.it("an unowned gun: the gold price with a coin, then PREVIEW", function()
			local ctx = makeCtx()
			local price = WeaponsModel.price("InkSniper", ctx)
			local list = LoadoutModel.buttons("InkSniper", nil, view(profile({ Coins = price + 10 })), ctx)
			t.expect(list).toEqual({
				{ Role = "Buy", Face = "Gold", Text = WeaponsModel.formatCoins(price), Coin = true, Enabled = true, Kind = "Buy", Armed = false, Need = 0 },
				{ Role = "Preview", Face = "Purple", Text = "PREVIEW", Coin = false, Enabled = true, Kind = "Preview" },
			})
			t.expect(list[1].Text).toBe("3,000")
		end)

		t.it("SURE? while its purchase waits for the second press; another item's confirm doesn't arm it", function()
			local ctx = makeCtx()
			local data = profile({ Coins = 99999 })
			local confirm = ShopModel.press(ShopModel.idle(), shopEntry("InkSniper"), 0)
			t.expect(confirm.Phase).toBe("Confirm")
			local buy = LoadoutModel.buttons("InkSniper", nil, view(data, { Purchase = confirm }), ctx)[1]
			t.expect(buy.Text).toBe("SURE?")
			t.expect(buy.Coin).toBe(false)
			t.expect(buy.Armed).toBe(true)
			t.expect(buy.Kind).toBe("Confirm")
			t.expect(buy.Enabled).toBe(true)
			local other = LoadoutModel.buttons("InkShotgun", nil, view(data, { Purchase = confirm }), ctx)[1]
			t.expect(other.Text).toBe(WeaponsModel.formatCoins(WeaponsModel.price("InkShotgun", ctx)))
			t.expect(other.Armed).toBe(false)
			t.expect(other.Kind).toBe("Buy")
		end)

		t.it("not enough coins: Kind Need, the price stays, Need = the coins missing (SURE? once armed)", function()
			local ctx = makeCtx()
			local price = WeaponsModel.price("InkSniper", ctx)
			local data = profile({ Coins = price - 400 })
			local buy = LoadoutModel.buttons("InkSniper", nil, view(data), ctx)[1]
			t.expect(buy.Kind).toBe("Need")
			t.expect(buy.Text).toBe(WeaponsModel.formatCoins(price))
			t.expect(buy.Coin).toBe(true)
			t.expect(buy.Enabled).toBe(true)
			t.expect(buy.Need).toBe(400)
			local armed = LoadoutModel.buttons("InkSniper", nil, view(data, { Purchase = ShopModel.press(ShopModel.idle(), shopEntry("InkSniper"), 0) }), ctx)[1]
			t.expect(armed.Text).toBe("SURE?")
			t.expect(armed.Armed).toBe(true)
			t.expect(armed.Kind).toBe("Need")
			t.expect(armed.Need).toBe(400)
		end)

		t.it("BUYING... (off) while the purchase is pending", function()
			local ctx = makeCtx()
			local entry = shopEntry("InkSniper")
			local purchase = ShopModel.press(ShopModel.idle(), entry, 0)
			purchase = ShopModel.press(purchase, entry, 0.5)
			t.expect(purchase.Phase).toBe("Pending")
			local list = LoadoutModel.buttons("InkSniper", nil, view(profile({ Coins = 99999 }), { Purchase = purchase }), ctx)
			t.expect(list[1]).toEqual({ Role = "Buy", Face = "Gold", Text = "BUYING...", Coin = false, Enabled = false, Kind = "Pending" })
			t.expect(list[2].Role).toBe("Preview")
		end)

		t.it("skins mode: EQUIP / EQUIPPED for owned skins, then WEAPONS", function()
			local ctx = makeCtx()
			local koi = bundleSkin("InkAK")
			local data = profile({ Skins = { koi } })
			local list = LoadoutModel.buttons("InkAK", koi, view(data), ctx)
			t.expect(list).toEqual({
				{ Role = "Equip", Face = "Green", Text = "EQUIP", Coin = false, Enabled = true, Kind = "Equip" },
				{ Role = "Skins", Face = "Blue", Text = "WEAPONS", Coin = false, Enabled = true, Kind = "Weapons" },
			})
			t.expect(LoadoutModel.buttons("InkAK", "Default", view(data), ctx)[1].Text).toBe("EQUIPPED")
			local wearing = profile({ Skins = { koi }, Loadout = loadout({ Skins = { Primary = koi } }) })
			t.expect(LoadoutModel.buttons("InkAK", koi, view(wearing), ctx)[1].Kind).toBe("Equipped")
			t.expect(LoadoutModel.buttons("InkAK", "Default", view(wearing), ctx)[1].Text).toBe("EQUIP")
		end)

		t.it("skins mode: a locked crate skin reads IN CRATES, a bundle skin IN BUNDLE (grey, pressable)", function()
			local ctx = makeCtx()
			local data = profile()
			local crate = LoadoutModel.buttons("InkAK", crateSkin("InkAK"), view(data), ctx)
			t.expect(crate[1].Role).toBe("Equip")
			t.expect(crate[1].Face).toBe("Grey")
			t.expect(crate[1].Text).toBe("IN CRATES")
			t.expect(crate[1].Enabled).toBe(true)
			t.expect(crate[1].Kind).toBe("Source")
			t.expect(crate[1].Source).toEqual(WeaponsModel.skinSource(crateSkin("InkAK"), ctx))
			t.expect(crate[2].Text).toBe("WEAPONS")
			local bundle = LoadoutModel.buttons("InkAK", bundleSkin("InkAK"), view(data), ctx)
			t.expect(bundle[1].Text).toBe("IN BUNDLE")
			t.expect(bundle[1].Kind).toBe("Bundle")
			t.expect(bundle[1].Source.Kind).toBe("Bundle")
		end)

		t.it("SOON items: one grey SOON, off", function()
			local ctx = makeCtx()
			for _, soon in { "Soon1", "Soon2" } do
				t.expect(LoadoutModel.buttons(soon, nil, view(profile()), ctx)).toEqual({
					{ Role = "Buy", Face = "Grey", Text = "SOON", Coin = false, Enabled = false, Kind = "Soon" },
				})
			end
		end)

		t.it("skins mode only for owned guns; the loadout falls back to the selected one", function()
			local ctx = makeCtx()
			local data = profile()
			t.expect(roles(LoadoutModel.buttons("InkSniper", crateSkin("InkSniper"), view(data), ctx))).toEqual({ "Buy", "Preview" })
			t.expect(roles(LoadoutModel.buttons("InkGrenade", "Default", view(data), ctx))).toEqual({ "Equip", "Preview" })
			t.expect(LoadoutModel.buttons("InkAK", nil, { Data = data }, ctx)[1].Kind).toBe("Equipped")
		end)
	end)

	t.describe("messages", function()
		t.it("bought and equipped", function()
			local text, colour = LoadoutModel.toast("Bought", { Name = "Ink Shotgun" })
			t.expect(text).toBe("Ink Shotgun unlocked!")
			t.expect(colour).toBe("Gold")
			text, colour = LoadoutModel.toast("Equipped", { Slot = "Primary" })
			t.expect(text).toBe("Equipped to PRIMARY")
			t.expect(colour).toBe("Green")
			t.expect((LoadoutModel.toast("Equipped", { Slot = "Secondary" }))).toBe("Equipped to SECONDARY")
			t.expect((LoadoutModel.toast("Equipped", { SlotKey = "Utility" }))).toBe("Equipped to UTILITY")
			for _, slot in { "Ability1", "Ability", "Special" } do
				t.expect((LoadoutModel.toast("Equipped", { Slot = slot }))).toBe("Equipped to ABILITY 1 (your Special)")
			end
			text, colour = LoadoutModel.toast("SkinEquipped", { SkinName = "Rice Paper", Name = "Ink AK" })
			t.expect(text).toBe("Rice Paper skin on Ink AK")
			t.expect(colour).toBe("Green")
		end)

		t.it("money: not enough coins (with what is missing) and the server's reasons", function()
			local text, colour = LoadoutModel.toast("Poor", { Need = 400 })
			t.expect(text).toBe("Not enough coins " .. DOT .. " you need 400 more")
			t.expect(colour).toBe("Red")
			t.expect((LoadoutModel.toast("Poor", { Need = 1500 }))).toBe("Not enough coins " .. DOT .. " you need 1,500 more")
			t.expect((LoadoutModel.toast("Poor", {}))).toBe("Not enough coins")
			for reason, expected in LoadoutModel.PurchaseReasons do
				text, colour = LoadoutModel.toast("Refused", { Reason = reason })
				t.expect(text).toBe(expected)
				t.expect(colour).toBe("Red")
			end
			t.expect(LoadoutModel.PurchaseReasons.InsufficientFunds).toBe("Not enough coins")
			t.expect((LoadoutModel.toast("Refused", { Reason = "InsufficientFunds", Need = 50 }))).toBe("Not enough coins " .. DOT .. " you need 50 more")
			t.expect((LoadoutModel.toast("Refused", { Reason = "Weird" }))).toBe("Purchase failed")
			t.expect((LoadoutModel.toast("Refused", { Text = "Server says no" }))).toBe("Server says no")
			text, colour = LoadoutModel.toast("NotSaved", { Reason = "NotOwned" })
			t.expect(text).toBe("Loadout not saved (NotOwned)")
			t.expect(colour).toBe("Red")
		end)

		t.it("where a locked skin comes from (crate, bundle)", function()
			local ctx = makeCtx()
			local crateSource = WeaponsModel.skinSource(crateSkin("InkAK"), ctx)
			local text, colour = LoadoutModel.toast("Source", { Source = crateSource })
			t.expect(text).toBe("Drops from the " .. crateSource.Name)
			t.expect(colour).toBe("Gold")
			local bundleSource = WeaponsModel.skinSource(bundleSkin("InkAK"), ctx)
			local bundleText = LoadoutModel.toast("Source", { Source = bundleSource })
			t.expect(string.find(bundleText, bundleSource.Name, 1, true)).never.toBeNil()
			t.expect(string.sub(bundleText, 1, 15)).toBe("Comes with the ")
			t.expect((LoadoutModel.toast("Crate", { Name = "Koi Crate" }))).toBe("Drops from the Koi Crate")
			t.expect((LoadoutModel.toast("Bundle", { Name = "Koi" }))).toBe("Comes with the Koi bundle (Shop)")
			t.expect((LoadoutModel.toast("Bundle", { Name = "TEST BUNDLE" }))).toBe("Comes with the TEST BUNDLE (Shop)")
		end)

		t.it("white notes: currency, SOON, ability slots 2-3; unknown kinds pass their text", function()
			local cases: { { string } } = {
				{ "Currency", "Coin & gem store: coming soon" },
				{ "Soon", "More abilities are on the way" },
				{ "SoonSlot", "Ability slots 2 and 3 open when new abilities arrive" },
			}
			for _, case in cases do
				local text, colour = LoadoutModel.toast(case[1])
				t.expect(text).toBe(case[2])
				t.expect(colour).toBe("White")
			end
			local text, colour = LoadoutModel.toast("Whatever", { Text = "hi" })
			t.expect(text).toBe("hi")
			t.expect(colour).toBe("White")
			t.expect((LoadoutModel.toast("Whatever"))).toBe("")
		end)
	end)

	t.describe("the version line", function()
		t.it("v<place version> (BETA) • <country> • <ping>ms", function()
			t.expect(LoadoutModel.version(12544, "United States", 34)).toBe("v12544 (BETA) " .. BULLET .. " United States " .. BULLET .. " 34ms")
			t.expect(LoadoutModel.version(12544, "US", 33.6)).toBe("v12544 (BETA) " .. BULLET .. " United States " .. BULLET .. " 34ms")
			t.expect(LoadoutModel.version(12544.7, "gb", 0)).toBe("v12544 (BETA) " .. BULLET .. " United Kingdom " .. BULLET .. " 0ms")
		end)

		t.it("missing parts are left out; unknown codes show as given", function()
			t.expect(LoadoutModel.version(0, nil, nil)).toBe("v0 (BETA)")
			t.expect(LoadoutModel.version(nil, "", 20)).toBe("v0 (BETA) " .. BULLET .. " 20ms")
			t.expect(LoadoutModel.version(12544, "XQ", -1)).toBe("v12544 (BETA) " .. BULLET .. " XQ")
			t.expect(LoadoutModel.version(12544, "  ", 0 / 0)).toBe("v12544 (BETA)")
			t.expect(LoadoutModel.version(-5, "Narnia", 12.4)).toBe("v0 (BETA) " .. BULLET .. " Narnia " .. BULLET .. " 12ms")
		end)
	end)
end
