--!strict
-- Lobby/WeaponsFinalModel (FinalWeapons build, wf-specs, 2026-11-04; reference/final_weapons/build/specs/CHANGES.md):
-- LobbyController.WeaponsFinalModel (wf-screen; API reference/final_weapons/build/screen/API.md), pure, on plain tables.
-- The four tabs and their items in order (PLAN §4, D2: owned first, then by price; Ability = Tidal Slam, Ink Tempest, then
-- the two SOON), every item's rarity (= ItemCatalog) and the frame's five plate / face colours (§5e, D3, no Mythic D4),
-- Lvl = 1 + floor(kills / 5) up to 50 (D6), the six stat rows per kind with the right panel's FIRE RATE / RANGE / FIRE
-- MODE (D7) against today's WeaponStats numbers (so a rebalance never breaks this spec), the D21 fixes (ability COOLDOWN
-- from SpecialConfig, KEY X, the RPG's sustained DPS + COOLDOWN), the skins' order (today's WeaponsMinModel) and stars
-- (Rarity.lua), the side buttons (D12), prices, passives (D10) and the plan's toast texts. Skipped until the module exists.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local LobbyController = StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController
local Config = ReplicatedStorage.Shared.Config

-- the frame's colours (PLAN §5e), plate / face
local HEX: { [string]: { string } } = {
	Common = { "4D4D4D", "E9E9E9" },
	Uncommon = { "44BE5A", "01F511" },
	Rare = { "4467BE", "0192F5" },
	Epic = { "7844BE", "BC01F5" },
	Legendary = { "C58C3C", "F58F01" },
	Soon = { "3A3A3A", "5B5B5B" },
}
local RARITY: { [string]: string } = {
	InkAK = "Common", InkBurstRifle = "Uncommon", InkShotgun = "Rare", InkSniper = "Epic", InkPistol = "Common",
	InkGrenade = "Common", InkRPG = "Legendary", TidalSlam = "Rare", InkTempest = "Epic",
}
local GUNS = { "InkAK", "InkBurstRifle", "InkShotgun", "InkSniper", "InkPistol" }

local function moduleScript(): ModuleScript?
	local m = LobbyController:FindFirstChild("WeaponsFinalModel")
	return if m ~= nil and m:IsA("ModuleScript") then m else nil
end

local function ctxOf(): any
	local weapons = (require(Config.WeaponConfig) :: any).Weapons
	return {
		Catalog = (require(Config.ItemCatalog) :: any).Items,
		Skins = (require(Config.ItemCatalog) :: any).Skins,
		Weapons = weapons,
		Stats = { Weapons = weapons, Subs = (require(Config.SubWeaponConfig) :: any).Subs, HeadMultiplier = 1.75, MaxInk = 100 },
		WeaponStats = require(LobbyController.WeaponStats),
		Passives = require(Config.PassiveConfig),
		Rarity = require(Config.Rarity),
		Crates = (require(Config.CrateConfig) :: any).ById,
		Bundles = (require(Config.BundleCatalog) :: any).Bundles,
		SpecialConfig = require(Config.SpecialConfig),
	}
end

-- a profile: the starter guns (Ink AK + Rice Paper, Ink Pistol, Ink Grenade), 2,600 coins, 38 AK / 163 Pistol kills
local function profile(o: { [string]: any }?): (any, any)
	local opts = o or {}
	local loadout = { Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam", Skins = {} }
	local data = {
		Coins = opts.Coins or 2600,
		Owned = opts.Owned or { InkAK = { Default = true, InkAK_RicePaper = true }, InkPistol = { Default = true }, InkGrenade = { Default = true } },
		Loadouts = { loadout },
		Selected = 1,
		WeaponKills = opts.Kills or { InkAK = 38, InkPistol = 163 },
		Passives = opts.Passives or { InkAK = { "QuickMag" } },
		Seen = {},
		SkinByGun = opts.SkinByGun or {},
	}
	return data, loadout
end

local function ids(list: { any }, field: string?): { string }
	local out = {}
	for i, e in list do
		out[i] = e[field or "Id"]
	end
	return out
end

local function num(text: any): number?
	if type(text) == "number" then
		return text
	end
	if type(text) ~= "string" then
		return nil
	end
	local plain = string.gsub(text, ",", "")
	return tonumber(string.match(plain, "%-?%d+%.?%d*"))
end

local function startsWith(text: any, prefix: string): boolean
	return type(text) == "string" and string.sub(string.upper(text), 1, #prefix) == prefix
end

local function rowStarting(rows: { any }, prefix: string): any?
	for _, r in rows do
		if startsWith(r.Label, prefix) then
			return r
		end
	end
	return nil
end

local function hex(c: any): string
	return if typeof(c) == "Color3" then string.upper((c :: Color3):ToHex()) else tostring(c)
end

return function(t: TestKit.Context)
	local mod = moduleScript()
	if mod == nil then
		t.skip("LobbyController.WeaponsFinalModel is not built yet (wf-screen)", function() end)
		return
	end
	local M = require(mod) :: any
	local Min = require(LobbyController.WeaponsMinModel) :: any
	local WeaponStats = require(LobbyController.WeaponStats) :: any
	local ItemCatalog = require(Config.ItemCatalog) :: any
	local Rarity = require(Config.Rarity) :: any
	local SpecialConfig = require(Config.SpecialConfig) :: any
	local WeaponConfig = require(Config.WeaponConfig) :: any
	local SubWeaponConfig = require(Config.SubWeaponConfig) :: any

	t.describe("tabs and items (PLAN §4, D2)", function()
		t.it("four tabs: PRIMARY · SECONDARY · UTILITY · ABILITY (the loadout's Special)", function()
			t.expect(M.Tabs).toEqual({ "Primary", "Secondary", "Utility", "Ability" })
			t.expect(M.TabLabels).toEqual({ "PRIMARY", "SECONDARY", "UTILITY", "ABILITY" })
		end)
		t.it("a new player's Primary tab: the Ink AK, then the locked guns by price", function()
			local data, loadout = profile()
			t.expect(ids(M.items(1, data, ctxOf(), loadout))).toEqual({ "InkAK", "InkBurstRifle", "InkShotgun", "InkSniper" })
		end)
		t.it("owned first: a bought Ink Shotgun moves ahead of the Burst Rifle", function()
			local data, loadout = profile({ Owned = { InkAK = { Default = true }, InkShotgun = { Default = true }, InkPistol = { Default = true }, InkGrenade = { Default = true } } })
			t.expect(ids(M.items(1, data, ctxOf(), loadout))).toEqual({ "InkAK", "InkShotgun", "InkBurstRifle", "InkSniper" })
		end)
		t.it("Secondary: the Ink Pistol · Utility: the Ink Grenade, the Ink RPG · Ability: Tidal Slam, Ink Tempest, then the two SOON", function()
			local data, loadout = profile()
			local ctx = ctxOf()
			t.expect(ids(M.items(2, data, ctx, loadout))).toEqual({ "InkPistol" })
			t.expect(ids(M.items(3, data, ctx, loadout))).toEqual({ "InkGrenade", "InkRPG" })
			t.expect(ids(M.items(4, data, ctx, loadout))).toEqual({ "TidalSlam", "InkTempest", "Soon1", "Soon2" })
		end)
		t.it("Primary, Secondary and Utility keep today's order (WeaponsMinModel.list) for any profile", function()
			local ctx = ctxOf()
			for _, owned in {
				{ InkAK = { Default = true }, InkPistol = { Default = true }, InkGrenade = { Default = true } },
				{ InkAK = { Default = true }, InkShotgun = { Default = true }, InkSniper = { Default = true }, InkPistol = { Default = true }, InkGrenade = { Default = true }, InkRPG = { Default = true } },
			} do
				local data, loadout = profile({ Owned = owned })
				for tab = 1, 3 do
					t.expect(ids(M.items(tab, data, ctx, loadout))).toEqual(ids(Min.list(tab, nil, data, ctx, loadout)))
				end
			end
		end)
		t.it("tabOf finds each item's tab; unknown ids are nil", function()
			local ctx = ctxOf()
			t.expect(M.tabOf("InkSniper", ctx)).toBe(1)
			t.expect(M.tabOf("InkPistol", ctx)).toBe(2)
			t.expect(M.tabOf("InkRPG", ctx)).toBe(3)
			t.expect(M.tabOf("TidalSlam", ctx)).toBe(4)
			t.expect(M.tabOf("NoSuchGun", ctx)).toBeNil()
		end)
		t.it("an item: owned / locked / SOON, kind, price, kills, level, in the loadout", function()
			local data, loadout = profile()
			local ctx = ctxOf()
			local ak = M.item("InkAK", data, ctx, loadout)
			t.expect(ak.Name).toBe("Ink AK")
			t.expect(ak.Owned).toBe(true)
			t.expect(ak.Locked).toBe(false)
			t.expect(ak.Soon).toBe(false)
			t.expect(ak.Kind).toBe("Gun")
			t.expect(ak.Kills).toBe(38)
			t.expect(ak.Lvl).toBe(8)
			t.expect(ak.LvlText).toBe("Lvl: 8")
			t.expect(ak.InLoadout).toBe(true)
			local sniper = M.item("InkSniper", data, ctx, loadout)
			t.expect(sniper.Owned).toBe(false)
			t.expect(sniper.Locked).toBe(true)
			t.expect(sniper.Price).toBe(ItemCatalog.Items.InkSniper.Arsenal.Price)
			t.expect(sniper.Kills).toBe(0)
			t.expect(sniper.LvlText).toBe("Lvl: 1")
			t.expect(M.item("InkGrenade", data, ctx, loadout).Kind).toBe("Utility")
			t.expect(M.item("TidalSlam", data, ctx, loadout).Kind).toBe("Ability")
			t.expect(M.item("TidalSlam", data, ctx, loadout).Locked).toBe(false) -- abilities are owned by level
			local soon = M.item("Soon1", data, ctx, loadout)
			t.expect(soon.Soon).toBe(true)
			t.expect(soon.Locked).toBe(false)
			t.expect(soon.Kind).toBe("Soon")
			t.expect(soon.Rarity).toBeNil()
			t.expect(soon.LvlText).toBe("SOON")
			t.expect(soon.Name).toBe("Rain Cloud")
			t.expect(M.item("Soon2", data, ctx, loadout).Name).toBe("Splash")
		end)
	end)

	t.describe("rarities and colours (§5e, D3, D4)", function()
		t.it("every item's rarity is ItemCatalog's", function()
			local data, loadout = profile()
			local ctx = ctxOf()
			for id, rarity in RARITY do
				t.expect(M.item(id, data, ctx, loadout).Rarity).toBe(rarity)
				t.expect(ItemCatalog.Items[id].Rarity).toBe(rarity)
			end
		end)
		t.it("the frame's five plate / face colours, SOON dark, no Mythic", function()
			t.expect(M.Rarities).toEqual({ "Common", "Uncommon", "Rare", "Epic", "Legendary" })
			for name, pair in HEX do
				t.expect(hex(M.Colors[name].Plate)).toBe(pair[1])
				t.expect(hex(M.Colors[name].Face)).toBe(pair[2])
				if name ~= "Soon" then
					local plate, face = M.colors(name)
					t.expect(hex(plate)).toBe(pair[1])
					t.expect(hex(face)).toBe(pair[2])
				end
			end
			t.expect(M.Colors.Mythic).toBeNil()
			local plate, face = M.colors(nil)
			t.expect(hex(plate)).toBe(HEX.Common[1])
			t.expect(hex(face)).toBe(HEX.Common[2])
		end)
		t.it("every tier can be picked across the four tabs (the user's point 4)", function()
			local data, loadout = profile()
			local ctx = ctxOf()
			local seen: { [string]: boolean } = {}
			for tab = 1, 4 do
				for _, item in M.items(tab, data, ctx, loadout) do
					if item.Rarity ~= nil then
						seen[item.Rarity] = true
					end
				end
			end
			t.expect(seen).toEqual({ Common = true, Uncommon = true, Rare = true, Epic = true, Legendary = true })
		end)
	end)

	t.describe("Lvl (D6)", function()
		t.it("1 + floor(kills / 5), up to 50", function()
			t.expect(M.MaxLevel).toBe(50)
			for kills, lvl in { [0] = 1, [4] = 1, [5] = 2, [38] = 8, [196] = 40, [244] = 49, [245] = 50, [246] = 50, [5000] = 50 } do
				t.expect(M.level(kills)).toBe(lvl)
			end
		end)
		t.it("the passive tiers (10 / 50 / 150 kills) fall at Lvl 3 / 11 / 31", function()
			t.expect(M.level(10)).toBe(3)
			t.expect(M.level(50)).toBe(11)
			t.expect(M.level(150)).toBe(31)
		end)
		t.it("no kills, nil or negative is Lvl 1; the tag reads 'Lvl: N'", function()
			t.expect(M.level(nil)).toBe(1)
			t.expect(M.level(-3)).toBe(1)
			t.expect(M.levelText(196)).toBe("Lvl: 40")
			t.expect(M.levelText(0)).toBe("Lvl: 1")
		end)
		t.it("each item's level comes from its own WeaponKills", function()
			local data, loadout = profile()
			local ctx = ctxOf()
			t.expect(M.kills("InkPistol", data)).toBe(163)
			t.expect(M.kills("InkSniper", data)).toBe(0)
			t.expect(M.item("InkPistol", data, ctx, loadout).Lvl).toBe(33)
			t.expect(M.item("InkAK", data, ctx, loadout).Lvl).toBe(8)
		end)
	end)

	t.describe("the stat rows (§4 Stats, D7)", function()
		t.it("a gun: DPS / DAMAGE / HEADSHOT DAMAGE left, FIRE RATE / RANGE / FIRE MODE right", function()
			local data = profile({ Passives = {} })
			local rows = M.stats("InkAK", data, ctxOf())
			t.expect(#rows).toBe(6)
			local want = { "DAMAGE PER SECOND", "DAMAGE", "HEADSHOT DAMAGE", "FIRE RATE", "RANGE", "FIRE MODE" }
			for i, prefix in want do
				t.expect(startsWith(rows[i].Label, prefix)).toBe(true)
				t.expect(type(rows[i].Value)).toBe("string")
			end
		end)
		t.it("every gun's six numbers are today's (WeaponStats from WeaponConfig / BalanceConfig)", function()
			local data = profile({ Passives = {} })
			local ctx = ctxOf()
			local stats = ctx.Stats
			for _, id in GUNS do
				local rows = M.stats(id, data, ctx)
				local def, isSub = WeaponStats.definition(id, stats)
				local old = WeaponStats.rows(id, stats)
				t.expect(num(rows[1].Value)).toBeCloseTo(num(old[1].Value) :: number, 0.051)
				t.expect(num(rows[2].Value)).toBe(num(old[2].Value))
				t.expect(num(rows[3].Value)).toBe(num(old[3].Value))
				local pellets = WeaponStats.pellets(def)
				if pellets > 1 then
					local v = rows[2].Value
					local shown = string.find(v, "×" .. pellets, 1, true) or string.find(v, "x" .. pellets, 1, true) or string.find(v, "x " .. pellets, 1, true)
					t.expect(shown).never.toBeNil()
				end
				t.expect(math.abs((num(rows[4].Value) :: number) - WeaponStats.fireRate(def) * 60) <= 1).toBe(true)
				t.expect(num(rows[5].Value)).toBe(def.Range)
				t.expect(rows[6].Value).toBe(string.upper(WeaponStats.fireMode(def, isSub)))
			end
		end)
		t.it("the grenade: MAX DAMAGE / BLAST RADIUS / INK COST · THROW SPEED / FUSE / TYPE", function()
			local data = profile()
			local rows = M.stats("InkGrenade", data, ctxOf())
			t.expect(#rows).toBe(6)
			for i, prefix in { "MAX DAMAGE", "BLAST RADIUS", "INK COST", "THROW SPEED", "FUSE", "TYPE" } do
				t.expect(startsWith(rows[i].Label, prefix)).toBe(true)
			end
			local sub = SubWeaponConfig.Subs.InkGrenade
			t.expect(num(rows[3].Value)).toBe(sub.InkCost)
			t.expect(num(rows[5].Value)).toBeCloseTo(sub.Fuse, 0.001)
			t.expect(rows[6].Value).toBe("THROW")
		end)
		t.it("a SOON ability shows dashes", function()
			local data = profile()
			for _, r in M.stats("Soon1", data, ctxOf()) do
				t.expect(num(r.Value)).toBeNil()
			end
		end)
	end)

	t.describe("the D21 fixes", function()
		t.it("an ability's COOLDOWN is SpecialConfig's (Tidal Slam 20 s, Ink Tempest 16 s), never the stale 10 s", function()
			local data = profile()
			local ctx = ctxOf()
			for _, id in { "TidalSlam", "InkTempest" } do
				local seconds = SpecialConfig.Specials[id].Cooldown
				t.expect(M.abilityCooldown(id, ctx)).toBe(seconds)
				local rows = M.stats(id, data, ctx)
				t.expect(#rows).toBe(6)
				local row = rowStarting(rows, "COOLDOWN")
				t.expect(row).never.toBeNil()
				t.expect(num((row :: any).Value)).toBe(seconds)
				t.expect(seconds ~= 10).toBe(true)
			end
			t.expect(M.abilityCooldown("InkAK", ctx)).toBeNil()
		end)
		t.it("an ability's KEY is X (KeyBinds), never 'Q / 4'", function()
			local data = profile()
			local ctx = ctxOf()
			t.expect(M.AbilityKey).toBe("X")
			for _, id in { "TidalSlam", "InkTempest" } do
				local row = rowStarting(M.stats(id, data, ctx), "KEY")
				t.expect(row).never.toBeNil()
				t.expect((row :: any).Value).toBe("X")
				for _, r in M.stats(id, data, ctx) do
					t.expect(string.find(r.Value, "Q", 1, true)).toBeNil()
				end
			end
		end)
		t.it("the RPG: sustained DPS = damage ÷ its cooldown, and a COOLDOWN row", function()
			local data = profile()
			local rpg = WeaponConfig.Weapons.InkRPG
			local rows = M.stats("InkRPG", data, ctxOf())
			t.expect(#rows).toBe(6)
			t.expect(startsWith(rows[1].Label, "DAMAGE PER SECOND")).toBe(true)
			t.expect(num(rows[1].Value)).toBeCloseTo(rpg.Damage / math.max(rpg.Cooldown, rpg.FireInterval), 0.051)
			local row = rowStarting(rows, "COOLDOWN")
			t.expect(row).never.toBeNil()
			t.expect(num((row :: any).Value)).toBe(rpg.Cooldown)
		end)
	end)

	t.describe("skins (D9)", function()
		t.it("the Ink AK's 14 looks in today's order: Default, owned (rarest first), locked (rarest first)", function()
			local data, loadout = profile()
			local ctx = ctxOf()
			local list = M.skins("InkAK", data, ctx, loadout)
			t.expect(#list).toBe(14)
			t.expect(ids(list, "SkinId")).toEqual(ids(Min.skins("InkAK", data, loadout, ctx), "SkinId"))
			t.expect(list[1].SkinId).toBe("Default")
			t.expect(list[2].SkinId).toBe("InkAK_RicePaper")
			t.expect(list[2].Owned).toBe(true)
			local rank: { [string]: number } = {}
			for i, r in Rarity.Order do
				rank[r] = i
			end
			local lastOwned = true
			local prev = math.huge
			for i = 2, #list do
				local s = list[i]
				if lastOwned and not s.Owned then
					lastOwned = false
					prev = math.huge
				end
				t.expect(s.Owned == lastOwned).toBe(true) -- owned ones come before every locked one
				t.expect(rank[s.Rarity] <= prev).toBe(true) -- rarest first in each group
				prev = rank[s.Rarity]
			end
		end)
		t.it("stars are Rarity.lua's: Common 1 … Legendary 5; none on Default", function()
			t.expect(M.Stars).toEqual({ Common = 1, Uncommon = 2, Rare = 3, Epic = 4, Legendary = 5 })
			local data, loadout = profile()
			for _, s in M.skins("InkAK", data, ctxOf(), loadout) do
				if s.SkinId == "Default" then
					t.expect(s.Stars).toBeNil()
				else
					t.expect(s.Stars).toBe(Rarity.get(s.Rarity).Stars)
				end
			end
		end)
		t.it("the worn skin: SkinByGun, else Default; one worn at a time", function()
			local ctx = ctxOf()
			local data, loadout = profile()
			t.expect(M.wornSkin("InkAK", data, ctx, loadout)).toBe("Default")
			local data2, loadout2 = profile({ SkinByGun = { InkAK = "InkAK_RicePaper" } })
			t.expect(M.wornSkin("InkAK", data2, ctx, loadout2)).toBe("InkAK_RicePaper")
			local worn = {}
			for _, s in M.skins("InkAK", data2, ctx, loadout2) do
				if s.Worn then
					table.insert(worn, s.SkinId)
				end
			end
			t.expect(worn).toEqual({ "InkAK_RicePaper" })
		end)
		t.it("a locked skin says where it comes from (the Koi Crate, the KOI SKIN BUNDLE)", function()
			local data, loadout = profile()
			local by: { [string]: any } = {}
			for _, s in M.skins("InkAK", data, ctxOf(), loadout) do
				by[s.SkinId] = s
			end
			t.expect(by.InkAK_KoiPond.SourceText).toBe("KOI CRATE")
			t.expect(by.InkAK_Koi.SourceText).toBe("KOI SKIN BUNDLE") -- (audit 2026-11-13, round 4) the catalog's name
		end)
		t.it("no skins for the grenade, the abilities or SOON", function()
			local data, loadout = profile()
			local ctx = ctxOf()
			for _, id in { "InkGrenade", "TidalSlam", "InkTempest", "Soon1" } do
				t.expect(#M.skins(id, data, ctx, loadout)).toBe(0)
			end
		end)
	end)

	t.describe("side buttons, prices (D12, D8)", function()
		t.it("a locked gun: BUY only", function()
			local data = profile()
			t.expect(M.side("InkBurstRifle", data, ctxOf())).toEqual({ Buy = true, Skins = false, Passives = false, Favorite = false })
			t.expect(M.side("InkRPG", data, ctxOf())).toEqual({ Buy = true, Skins = false, Passives = false, Favorite = false })
		end)
		t.it("an owned gun with skins and passives: EDIT (SKINS' button) + FAVORITE; PASSIVES waits in the skins view (2026-11-08)", function()
			local data = profile()
			t.expect(M.side("InkAK", data, ctxOf())).toEqual({ Buy = false, Skins = true, Passives = false, Favorite = true })
		end)
		t.it("in the SKINS view: EDIT reads ALL GUNS and PASSIVES takes FAVORITE's place", function()
			local data = profile()
			t.expect(M.side("InkAK", data, ctxOf(), "Skins")).toEqual({ Buy = false, Skins = true, Passives = true, Favorite = false })
		end)
		t.it("the grenade: EDIT (for its passives, it has no skins) + FAVORITE; nothing on the abilities or SOON", function()
			local data = profile()
			local ctx = ctxOf()
			local grenade = M.side("InkGrenade", data, ctx)
			t.expect(grenade.Skins).toBe(true)
			t.expect(grenade.Favorite).toBe(true)
			t.expect(grenade.Buy).toBe(false)
			for _, id in { "TidalSlam", "InkTempest", "Soon1", "Soon2" } do
				t.expect(M.side(id, data, ctx)).toEqual({ Buy = false, Skins = false, Passives = false, Favorite = false })
			end
		end)
		t.it("prices are the catalog's; need = what's still missing", function()
			local data = profile({ Coins = 2600 })
			local ctx = ctxOf()
			t.expect(M.price("InkSniper", ctx)).toBe(ItemCatalog.Items.InkSniper.Arsenal.Price)
			t.expect(M.price("InkBurstRifle", ctx)).toBe(ItemCatalog.Items.InkBurstRifle.Arsenal.Price)
			t.expect(M.price("InkAK", ctx)).toBe(0)
			t.expect(M.need("InkSniper", data, ctx)).toBe(math.max(0, ItemCatalog.Items.InkSniper.Arsenal.Price - 2600))
			t.expect(M.need("InkBurstRifle", data, ctx)).toBe(0)
		end)
	end)

	t.describe("passives (D10)", function()
		t.it("3 per gun, unlocked at 10 / 50 / 150 kills with it, the ones on marked", function()
			local data = profile()
			local list = M.passives("InkAK", data, ctxOf())
			t.expect(#list).toBe(3)
			t.expect(ids(list, "Need")).toEqual({ 10, 50, 150 } :: any)
			t.expect({ list[1].Unlocked, list[2].Unlocked, list[3].Unlocked }).toEqual({ true, false, false })
			local on = {}
			for _, p in list do
				if p.On then
					table.insert(on, p.Id)
				end
			end
			t.expect(on).toEqual({ "QuickMag" })
		end)
		t.it("163 kills unlock all three", function()
			local data = profile()
			for _, p in M.passives("InkPistol", data, ctxOf()) do
				t.expect(p.Unlocked).toBe(true)
			end
		end)
		t.it("no passives on the abilities or SOON", function()
			local data = profile()
			t.expect(#M.passives("TidalSlam", data, ctxOf())).toBe(0)
			t.expect(#M.passives("Soon1", data, ctxOf())).toBe(0)
		end)
	end)

	t.describe("texts", function()
		t.it("the plan's toasts", function()
			t.expect(M.toast("Bought", { Name = "Ink Sniper" })).toBe("INK SNIPER IS YOURS · pick it in your loadout when you join a match")
			t.expect(M.toast("Worn", { Name = "Ink AK", SkinName = "Koi Pond" })).toBe("Ink AK now wears Koi Pond")
			t.expect(M.toast("Soon")).toBe("Rain Cloud and Splash are on their way")
			t.expect(M.toast("Poor", { Need = 400 })).toBe("Not enough coins")
			t.expect(M.toast("CoinsSoon")).toBe("Buying coins - coming soon")
			t.expect(M.toast("GemsSoon")).toBe("Gems - coming soon")
		end)
		t.it("no Equip wording anywhere (the user's rule, 2026-10-29)", function()
			for _, kind in { "Bought", "Worn", "Soon", "Poor", "Source", "BuyFirst", "PassiveOn", "PassiveOff", "PassiveLocked", "PassiveFull", "CoinsSoon", "GemsSoon" } do
				local ok, text = pcall(M.toast, kind, { Name = "Ink AK", SkinName = "Koi Pond", Need = 50, Detail = "", Source = { Kind = "Crate", Name = "Koi Crate" } })
				if ok and type(text) == "string" then
					t.expect(string.find(string.lower(text), "equip", 1, true)).toBeNil()
				end
			end
		end)
	end)

	t.describe("purity", function()
		t.it("the model makes no instances and touches no services", function()
			local source = (mod :: ModuleScript).Source
			t.expect(string.find(source, "Instance.new", 1, true)).toBeNil()
			t.expect(string.find(source, "GetService(\"Players\")", 1, true)).toBeNil()
		end)
	end)
end
