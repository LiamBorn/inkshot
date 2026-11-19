--!strict
-- ItemCatalog and ProgressionConfig integrity (Chat 20). Weapon showroom (stream A, 2026-10-08): the TEST
-- BUNDLE's premium Koi skins (Rarity, BundleId, no coin price, never in the coin shop) and the coin-shop and
-- loadout rules InventoryService.Arsenal applies to premium skins. Skin crates build (helper A, 2026-10-12): the 36 crate
-- skins generated from Shared/Config/CrateConfig (no coin price, not premium, never in the coin shop, never free).
-- (Koi Crate, helper KA, 2026-10-12) now 48 crate skins (the Koi Crate's 12 Koi Garden skins), 50 skins in all.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local BundleCatalog = require(ReplicatedStorage.Shared.Config.BundleCatalog)
local CrateConfig = require(ReplicatedStorage.Shared.Config.CrateConfig)
local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)
local ProgressionConfig = require(ReplicatedStorage.Shared.Config.ProgressionConfig)
local Rarity = require(ReplicatedStorage.Shared.Config.Rarity)
local Arsenal = require(ServerScriptService.Server.Services.InventoryService.Arsenal)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local LAUNCH_WEAPONS = {
	InkAK = "Shooter",
	InkPistol = "Shooter",
	SwellRoller = "Roller",
	InkSniper = "Charger",
	InkShotgun = "Shooter",
	InkBurstRifle = "Shooter",
	TidebucketSlosher = "Slosher",
	GyreSplatling = "Splatling",
	InkRPG = "Blaster",
}

-- (weapon showroom) The premium skins of the TEST BUNDLE, as the catalog builds them.
local KOI_SKINS = {
	InkAK_Koi = {
		Id = "InkAK_Koi",
		ItemId = "InkAK",
		DisplayName = "Koi",
		SortOrder = 1,
		Price = 0,
		Value = 0,
		Rarity = "Legendary",
		BundleId = "TestBundle",
		Premium = true,
	},
	InkPistol_Koi = {
		Id = "InkPistol_Koi",
		ItemId = "InkPistol",
		DisplayName = "Koi",
		SortOrder = 1,
		Price = 0,
		Value = 0,
		Rarity = "Legendary",
		BundleId = "TestBundle",
		Premium = true,
	},
}

-- (skin crates build, 2026-10-12) The 48 crate skins, pinned in CrateConfig order: { SkinId, ItemId, Name, Rarity, Crate }.
-- SortOrder = 100 + (the crate's order - 1) * 20 + the skin's place in its crate (after the bundle skins' 1).
local CRATE_SKIN_ROWS: { { string } } = {
	{ "InkPistol_PrimerGrey", "InkPistol", "Primer Grey", "Common", "StreetPaint" },
	{ "InkShotgun_TrafficCone", "InkShotgun", "Traffic Cone", "Common", "StreetPaint" },
	{ "InkBurstRifle_BrickRed", "InkBurstRifle", "Brick Red", "Common", "StreetPaint" },
	{ "InkAK_Chalk", "InkAK", "Chalk", "Common", "StreetPaint" },
	{ "InkAK_DripStripes", "InkAK", "Drip Stripes", "Uncommon", "StreetPaint" },
	{ "InkSniper_CheckerTag", "InkSniper", "Checker Tag", "Uncommon", "StreetPaint" },
	{ "InkPistol_Stencil", "InkPistol", "Stencil", "Uncommon", "StreetPaint" },
	{ "InkShotgun_BubbleLetters", "InkShotgun", "Bubble Letters", "Rare", "StreetPaint" },
	{ "InkRPG_HazardTape", "InkRPG", "Hazard Tape", "Rare", "StreetPaint" },
	{ "InkBurstRifle_ThrowUp", "InkBurstRifle", "Throw-Up", "Epic", "StreetPaint" },
	{ "InkAK_Wildstyle", "InkAK", "Wildstyle", "Legendary", "StreetPaint" },
	{ "InkSniper_Masterpiece", "InkSniper", "Masterpiece", "Legendary", "StreetPaint" },
	{ "InkPistol_CabinetBlack", "InkPistol", "Cabinet Black", "Common", "NeonArcade" },
	{ "InkAK_ButtonBlue", "InkAK", "Button Blue", "Common", "NeonArcade" },
	{ "InkShotgun_JoystickRed", "InkShotgun", "Joystick Red", "Common", "NeonArcade" },
	{ "InkSniper_TokenGold", "InkSniper", "Token Gold", "Common", "NeonArcade" },
	{ "InkBurstRifle_Scanline", "InkBurstRifle", "Scanline", "Uncommon", "NeonArcade" },
	{ "InkAK_PixelCamo", "InkAK", "Pixel Camo", "Uncommon", "NeonArcade" },
	{ "InkRPG_GridRunner", "InkRPG", "Grid Runner", "Uncommon", "NeonArcade" },
	{ "InkShotgun_NeonTube", "InkShotgun", "Neon Tube", "Rare", "NeonArcade" },
	{ "InkPistol_HoloChip", "InkPistol", "Holo Chip", "Rare", "NeonArcade" },
	{ "InkSniper_Synthwave", "InkSniper", "Synthwave", "Epic", "NeonArcade" },
	{ "InkAK_HiScore", "InkAK", "Hi-Score", "Legendary", "NeonArcade" },
	{ "InkBurstRifle_Overclock", "InkBurstRifle", "Overclock", "Legendary", "NeonArcade" },
	{ "InkPistol_MoonDust", "InkPistol", "Moon Dust", "Common", "CosmicVault" },
	{ "InkShotgun_NightSky", "InkShotgun", "Night Sky", "Common", "CosmicVault" },
	{ "InkAK_CometGrey", "InkAK", "Comet Grey", "Common", "CosmicVault" },
	{ "InkRPG_Satellite", "InkRPG", "Satellite", "Common", "CosmicVault" },
	{ "InkBurstRifle_Starfield", "InkBurstRifle", "Starfield", "Uncommon", "CosmicVault" },
	{ "InkSniper_OrbitRings", "InkSniper", "Orbit Rings", "Uncommon", "CosmicVault" },
	{ "InkPistol_Aurora", "InkPistol", "Aurora", "Uncommon", "CosmicVault" },
	{ "InkAK_Meteorite", "InkAK", "Meteorite", "Rare", "CosmicVault" },
	{ "InkShotgun_GildedComet", "InkShotgun", "Gilded Comet", "Rare", "CosmicVault" },
	{ "InkPistol_Supernova", "InkPistol", "Supernova", "Epic", "CosmicVault" },
	{ "InkSniper_Nebula", "InkSniper", "Nebula", "Legendary", "CosmicVault" },
	{ "InkAK_EventHorizon", "InkAK", "Event Horizon", "Legendary", "CosmicVault" },
	-- (Koi Crate, 2026-10-12) the Koi Garden collection
	{ "InkPistol_RiverStone", "InkPistol", "River Stone", "Common", "KoiCrate" },
	{ "InkShotgun_Bamboo", "InkShotgun", "Bamboo", "Common", "KoiCrate" },
	{ "InkAK_RicePaper", "InkAK", "Rice Paper", "Common", "KoiCrate" },
	{ "InkRPG_InkWash", "InkRPG", "Ink Wash", "Common", "KoiCrate" },
	{ "InkBurstRifle_CherryBlossom", "InkBurstRifle", "Cherry Blossom", "Uncommon", "KoiCrate" },
	{ "InkSniper_Tide", "InkSniper", "Tide", "Uncommon", "KoiCrate" },
	{ "InkPistol_PaperLantern", "InkPistol", "Paper Lantern", "Uncommon", "KoiCrate" },
	{ "InkAK_TidePool", "InkAK", "Tide Pool", "Rare", "KoiCrate" },
	{ "InkShotgun_Lotus", "InkShotgun", "Lotus", "Rare", "KoiCrate" },
	{ "InkSniper_GoldenCarp", "InkSniper", "Golden Carp", "Epic", "KoiCrate" },
	{ "InkAK_KoiPond", "InkAK", "Koi Pond", "Legendary", "KoiCrate" },
	{ "InkBurstRifle_DragonGate", "InkBurstRifle", "Dragon Gate", "Legendary", "KoiCrate" },
}
local CRATE_ORDER: { [string]: number } = { StreetPaint = 1, NeonArcade = 2, CosmicVault = 3, KoiCrate = 4 }

-- Every catalog skin as the catalog builds it: the Koi skins plus the crate skins.
local function expectedSkins(): { [string]: any }
	local all: { [string]: any } = table.clone(KOI_SKINS)
	local place: { [string]: number } = {}
	for _, row in CRATE_SKIN_ROWS do
		local crate = row[5]
		place[crate] = (place[crate] or 0) + 1
		all[row[1]] = {
			Id = row[1],
			ItemId = row[2],
			DisplayName = row[3],
			SortOrder = 100 + (CRATE_ORDER[crate] - 1) * 20 + place[crate],
			Price = 0,
			Value = 0,
			Rarity = row[4],
			Premium = false,
			Crate = crate,
		}
	end
	return all
end

-- (weapon showroom; skin crates) Every ownable key: arsenal items, each followed by its skins by SortOrder.
local CATALOG_KEYS: { string } = {
	"InkAK",
	"InkAK_Koi",
	"InkAK_Chalk",
	"InkAK_DripStripes",
	"InkAK_Wildstyle",
	"InkAK_ButtonBlue",
	"InkAK_PixelCamo",
	"InkAK_HiScore",
	"InkAK_CometGrey",
	"InkAK_Meteorite",
	"InkAK_EventHorizon",
	"InkAK_RicePaper",
	"InkAK_TidePool",
	"InkAK_KoiPond",
	"InkBurstRifle",
	"InkBurstRifle_BrickRed",
	"InkBurstRifle_ThrowUp",
	"InkBurstRifle_Scanline",
	"InkBurstRifle_Overclock",
	"InkBurstRifle_Starfield",
	"InkBurstRifle_CherryBlossom",
	"InkBurstRifle_DragonGate",
	"InkShotgun",
	"InkShotgun_TrafficCone",
	"InkShotgun_BubbleLetters",
	"InkShotgun_JoystickRed",
	"InkShotgun_NeonTube",
	"InkShotgun_NightSky",
	"InkShotgun_GildedComet",
	"InkShotgun_Bamboo",
	"InkShotgun_Lotus",
	"InkSniper",
	"InkSniper_CheckerTag",
	"InkSniper_Masterpiece",
	"InkSniper_TokenGold",
	"InkSniper_Synthwave",
	"InkSniper_OrbitRings",
	"InkSniper_Nebula",
	"InkSniper_Tide",
	"InkSniper_GoldenCarp",
	"InkPistol",
	"InkPistol_Koi",
	"InkPistol_PrimerGrey",
	"InkPistol_Stencil",
	"InkPistol_CabinetBlack",
	"InkPistol_HoloChip",
	"InkPistol_MoonDust",
	"InkPistol_Aurora",
	"InkPistol_Supernova",
	"InkPistol_RiverStone",
	"InkPistol_PaperLantern",
	"InkGrenade",
	"InkRPG",
	"InkRPG_HazardTape",
	"InkRPG_GridRunner",
	"InkRPG_Satellite",
	"InkRPG_InkWash",
}

-- A stored (v4 shape) profile owning the starter items plus `extra` copies ({ ItemId, SkinId? }).
local function profileWith(extra: { { ItemId: string, SkinId: string? } }?): any
	local items: { [string]: any } = {}
	local copies: { { ItemId: string, SkinId: string? } } = {
		{ ItemId = "InkAK" },
		{ ItemId = "InkPistol" },
		{ ItemId = "InkGrenade" },
	}
	for _, copy in extra or {} do
		table.insert(copies, copy)
	end
	for index, copy in copies do
		items["i" .. index] = { ItemId = copy.ItemId, SkinId = copy.SkinId, Serial = index, AcquiredAt = 0 }
	end
	return {
		Level = 1,
		Currency = 1000000,
		OwnedCosmetics = {},
		Inventory = { NextId = #copies + 1, Items = items },
	}
end

-- GAMEPLAY.md §3 special per weapon.
local KIT_SPECIALS = {
	InkAK = "TidalSlam",
	InkPistol = "InkTempest",
	SwellRoller = "TidalSlam",
	InkSniper = "InkTempest",
	InkShotgun = "InkTempest",
	InkBurstRifle = "TidalSlam",
	TidebucketSlosher = "TidalSlam",
	GyreSplatling = "InkTempest",
	InkRPG = "InkTempest",
}

return function(t: TestKit.Context)
	t.describe("ItemCatalog", function()
		t.it("contains the 9 weapons (Ivory arsenal, 2026-10-03) with their archetypes and kits", function()
			local weapons = 0
			for id, item in ItemCatalog.Items do
				if item.Kind == "Weapon" then
					weapons += 1
					t.expect(LAUNCH_WEAPONS[id]).toBe(item.Archetype)
					t.expect(item.DefaultSubWeaponId).toBe("InkGrenade")
					t.expect(item.DefaultSpecialId).toBe(KIT_SPECIALS[id])
				end
			end
			t.expect(weapons).toBe(9)
		end)

		t.it("has the Ink Grenade, Tidal Slam and Ink Tempest with the right kinds", function()
			t.expect(ItemCatalog.Items.InkGrenade.Kind).toBe("SubWeapon")
			t.expect(ItemCatalog.Items.TidalSlam.Kind).toBe("Special")
			t.expect(ItemCatalog.Items.InkTempest.Kind).toBe("Special")
		end)

		t.it("keys every item by its own Id with sane unlock data", function()
			local sortOrders: { [string]: { [number]: boolean } } = {}
			for id, item in ItemCatalog.Items do
				t.expect(item.Id).toBe(id)
				t.expect(#id <= ItemCatalog.MaxIdLength).toBe(true)
				t.expect(item.UnlockLevel >= ProgressionConfig.Level.Start).toBe(true)
				t.expect(item.UnlockLevel <= ProgressionConfig.Level.Max).toBe(true)
				t.expect(item.Price >= 0).toBe(true)
				t.expect(#item.DisplayName > 0).toBe(true)
				local orders = sortOrders[item.Kind] or {}
				sortOrders[item.Kind] = orders
				t.expect(orders[item.SortOrder]).toBeNil()
				orders[item.SortOrder] = true
				if item.Kind == "Cosmetic" then
					t.expect(item.Slot).never.toBeNil()
				end
			end
		end)

		t.it("starts every profile with the default loadout owned and unlocked", function()
			local default = ItemCatalog.DefaultLoadout
			t.expect(default.WeaponId).toBe("InkAK")
			t.expect(default.SubWeaponId).toBe("InkGrenade")
			t.expect(default.SpecialId).toBe("TidalSlam")
			t.expect(ItemCatalog.Items.InkAK.StartOwned).toBe(true)
			t.expect(ItemCatalog.Items.InkGrenade.UnlockLevel).toBe(1)
			t.expect(ItemCatalog.Items.TidalSlam.UnlockLevel).toBe(1)
		end)

		t.it("references only existing subs and specials from weapons", function()
			for _, item in ItemCatalog.Items do
				if item.Kind == "Weapon" then
					local sub = ItemCatalog.Items[item.DefaultSubWeaponId :: string]
					local special = ItemCatalog.Items[item.DefaultSpecialId :: string]
					t.expect(sub and sub.Kind).toBe("SubWeapon")
					t.expect(special and special.Kind).toBe("Special")
				end
			end
		end)

		t.it("is frozen", function()
			t.expect(function()
				(ItemCatalog.Items :: any).Hack = {}
			end).toThrow()
		end)
	end)

	t.describe("wave H arsenal (Chat 35)", function()
		local SLOTS: { [string]: string } = {
			InkAK = "Primary",
			InkBurstRifle = "Primary",
			InkShotgun = "Primary",
			InkSniper = "Primary",
			InkPistol = "Secondary",
			InkGrenade = "Utility",
			InkRPG = "Utility",
		}

		t.it("offers exactly the 7 new items, each in its slot; the old INKWAVE weapons are hidden", function()
			local arsenal: { [string]: boolean } = {}
			for _, id in ItemCatalog.Arsenal do
				arsenal[id] = true
				local item = ItemCatalog.Items[id]
				t.expect(item.Arsenal).never.toBeNil()
				t.expect(item.Hidden).toBe(false)
				t.expect((item.Arsenal :: any).Slot).toBe(SLOTS[id])
				t.expect(ItemCatalog.SlotOf(id)).toBe(SLOTS[id])
			end
			t.expect(#ItemCatalog.Arsenal).toBe(7)
			for id in SLOTS do
				t.expect(arsenal[id]).toBe(true)
			end
			for _, id in { "SwellRoller", "TidebucketSlosher", "GyreSplatling" } do
				t.expect(ItemCatalog.Items[id].Hidden).toBe(true)
				t.expect(ItemCatalog.Items[id].Arsenal).toBeNil()
				t.expect(ItemCatalog.SlotOf(id)).toBeNil()
			end
			t.expect(ItemCatalog.SlotOf("TidalSlam")).toBeNil()
			t.expect(ItemCatalog.SlotNames).toEqual({ "Primary", "Secondary", "Utility" })
			t.expect(ItemCatalog.LoadoutCount).toBe(4)
		end)

		t.it("has the TEST BUNDLE's two Koi skins and the 48 crate skins; every arsenal item also shows the free Default skin, which is not an item", function()
			t.expect(ItemCatalog.DefaultSkinId).toBe("Default")
			-- (weapon showroom, 2026-10-08) the first real skins; the Ivory / Dark MeshParts stay the two halves
			-- of ONE model (user, 2026-10-04), never skins. (skin crates, 2026-10-12) plus the crate skins.
			t.expect(ItemCatalog.Skins).toEqual(expectedSkins())
			local skinCount = 0
			for _ in ItemCatalog.Skins do
				skinCount += 1
			end
			t.expect(skinCount).toBe(50) -- (Koi Crate, 2026-10-12) 2 bundle Koi skins + 48 crate skins
			t.expect(#CATALOG_KEYS).toBe(57)
			for _, id in ItemCatalog.Arsenal do
				t.expect(ItemCatalog.DefaultSkinOf(id)).toBe("Default")
				local expected: { string } = {}
				for _, key in CATALOG_KEYS do
					if string.sub(key, 1, #id + 1) == id .. "_" then
						table.insert(expected, key)
					end
				end
				t.expect(ItemCatalog.SkinsOf(id)).toEqual(expected)
			end
			t.expect(ItemCatalog.DefaultSkinOf("SwellRoller")).toBeNil()
			t.expect(ItemCatalog.Items.Default).toBeNil()
			t.expect(ItemCatalog.Skins.InkAK_Ivory).toBeNil()
			t.expect(ItemCatalog.Skins.InkAK_Dark).toBeNil()
			-- the plumbing for future skins: a skin table filtered per item, by SortOrder
			local future = {
				InkAK_Gold = { Id = "InkAK_Gold", ItemId = "InkAK", DisplayName = "Gold", SortOrder = 2, Price = 900, Value = 900 },
				InkAK_Neon = { Id = "InkAK_Neon", ItemId = "InkAK", DisplayName = "Neon", SortOrder = 1, Price = 500, Value = 500 },
				InkRPG_Gold = { Id = "InkRPG_Gold", ItemId = "InkRPG", DisplayName = "Gold", SortOrder = 1, Price = 900, Value = 900 },
			}
			t.expect(ItemCatalog.SkinsOf("InkAK", future)).toEqual({ "InkAK_Neon", "InkAK_Gold" })
		end)

		t.it("prices the shop (starters free; values = prices) and lists the shop keys in order", function()
			t.expect(ItemCatalog.StarterItems).toEqual({ "InkAK", "InkPistol", "InkGrenade" })
			t.expect(ItemCatalog.StarterLoadout).toEqual({
				Primary = "InkAK",
				Secondary = "InkPistol",
				Utility = "InkGrenade",
				Special = "TidalSlam",
			})
			local prices: { [string]: number } = {
				InkAK = 0,
				InkBurstRifle = 1500,
				InkShotgun = 2000,
				InkSniper = 3000,
				InkPistol = 0,
				InkGrenade = 0,
				InkRPG = 3500,
			}
			for _, id in ItemCatalog.Arsenal do
				local arsenal = ItemCatalog.Items[id].Arsenal :: any
				t.expect(arsenal.Price).toBe(prices[id])
				t.expect(arsenal.Starter).toBe(table.find(ItemCatalog.StarterItems, id) ~= nil)
				t.expect(arsenal.Price == 0).toBe(arsenal.Starter)
				t.expect(arsenal.Value).toBe(arsenal.Price)
				t.expect(ItemCatalog.ValueOf(id)).toBe(arsenal.Price)
			end
			t.expect(ItemCatalog.ValueOf("SwellRoller")).toBe(0)
			t.expect(ItemCatalog.ValueOf("Default")).toBe(0)
			t.expect(ItemCatalog.ValueOf("Nope")).toBe(0)
			t.expect(ItemCatalog.ShopKeys()).toEqual({
				"InkAK",
				"InkBurstRifle",
				"InkShotgun",
				"InkSniper",
				"InkPistol",
				"InkGrenade",
				"InkRPG",
			})
			t.expect(ItemCatalog.KeyOf("InkAK", nil)).toBe("InkAK")
			t.expect(ItemCatalog.KeyOf("InkAK", "InkAK_Gold")).toBe("InkAK_Gold")
			-- (weapon showroom) every ownable key, premium skins after their weapon; (skin crates) then its crate skins
			t.expect(ItemCatalog.CatalogKeys()).toEqual(CATALOG_KEYS)
		end)

		t.it("maps a slot loadout to the legacy one-weapon view", function()
			t.expect(ItemCatalog.LegacyLoadout({ Primary = "InkSniper", Utility = "InkGrenade", Special = "InkTempest" })).toEqual({
				WeaponId = "InkSniper",
				SubWeaponId = "InkGrenade",
				SpecialId = "InkTempest",
			})
			t.expect(ItemCatalog.LegacyLoadout({ Primary = "InkAK", Utility = "InkRPG", Special = "TidalSlam" }).SubWeaponId).toBe(
				ItemCatalog.DefaultLoadout.SubWeaponId
			)
		end)
	end)

	t.describe("premium skins (weapon showroom, 2026-10-08)", function()
		t.it("names a known rarity and the bundle that sells it; ids never collide with items or Default", function()
			for skinId, skin in ItemCatalog.Skins do
				t.expect(skin.Id).toBe(skinId)
				t.expect(skinId ~= ItemCatalog.DefaultSkinId).toBe(true)
				t.expect(ItemCatalog.Items[skinId]).toBeNil()
				t.expect(#skinId <= ItemCatalog.MaxIdLength).toBe(true)
				t.expect(#skin.DisplayName > 0).toBe(true)
				t.expect(ItemCatalog.SlotOf(skin.ItemId)).never.toBeNil() -- a skin of a loadout item
				t.expect(Rarity.Tiers[skin.Rarity :: string]).never.toBeNil()
				if skin.Premium then
					local bundle = BundleCatalog.get(skin.BundleId)
					t.expect(bundle).never.toBeNil()
					local listed = false
					for _, item in (bundle :: BundleCatalog.Bundle).Items do
						if item.SkinId == skinId then
							listed = true
							t.expect(item.ItemId).toBe(skin.ItemId)
						end
					end
					t.expect(listed).toBe(true)
				end
			end
		end)

		t.it("has no coin price or value and never shows in the coin shop", function()
			local shop: { [string]: boolean } = {}
			for _, key in ItemCatalog.ShopKeys() do
				shop[key] = true
			end
			for skinId, skin in ItemCatalog.Skins do
				if skin.Crate == nil then -- (skin crates) crate skins are not premium: see "crate skins" below
					t.expect(skin.Premium).toBe(true)
					t.expect(ItemCatalog.IsPremium(skinId)).toBe(true)
				end
				t.expect(skin.Price).toBe(0)
				t.expect(skin.Value).toBe(0)
				t.expect(ItemCatalog.ValueOf(skinId)).toBe(0)
				t.expect(shop[skinId]).toBeNil()
				t.expect(table.find(ItemCatalog.CatalogKeys(), skinId)).never.toBeNil()
			end
			t.expect(ItemCatalog.IsPremium("InkAK")).toBe(false)
			t.expect(ItemCatalog.IsPremium("Default")).toBe(false)
			t.expect(ItemCatalog.IsPremium("Nope")).toBe(false)
		end)

		t.it("refuses a coin purchase with NotForSale (owned or not, item owned or not, rich or not)", function()
			local function reason(profile: any, itemId: string, skinId: string): string?
				local plan, why = Arsenal.purchasePlan(profile, itemId, skinId)
				t.expect(plan).toBeNil()
				return why
			end
			local fresh = profileWith()
			t.expect(reason(fresh, "InkAK", "InkAK_Koi")).toBe("NotForSale")
			t.expect(reason(fresh, "InkPistol", "InkPistol_Koi")).toBe("NotForSale")
			local owner = profileWith({ { ItemId = "InkAK", SkinId = "InkAK_Koi" } })
			t.expect(reason(owner, "InkAK", "InkAK_Koi")).toBe("NotForSale")
			local noWeapon = profileWith()
			noWeapon.Inventory.Items.i1 = nil -- no Ink AK copy
			t.expect(reason(noWeapon, "InkAK", "InkAK_Koi")).toBe("NotForSale")
			local poor = profileWith()
			poor.Currency = 0
			t.expect(reason(poor, "InkAK", "InkAK_Koi")).toBe("NotForSale")
			t.expect(reason(fresh, "InkPistol", "InkAK_Koi")).toBe("UnknownSkin") -- another weapon's skin
			-- coin skins are still sold (the generic plumbing)
			local coinSkins = {
				InkAK_Gold = { Id = "InkAK_Gold", ItemId = "InkAK", DisplayName = "Gold", SortOrder = 1, Price = 900, Value = 900 },
			}
			local plan = Arsenal.purchasePlan(fresh, "InkAK", "InkAK_Gold", coinSkins :: any)
			t.expect(plan ~= nil and plan.Price).toBe(900)
		end)

		t.it("equips an owned premium skin on its own weapon; refuses it unowned or on another weapon", function()
			local owner = profileWith({ { ItemId = "InkAK", SkinId = "InkAK_Koi" }, { ItemId = "InkPistol", SkinId = "InkPistol_Koi" } })
			local payload: any = {
				Primary = "InkAK",
				Secondary = "InkPistol",
				Utility = "InkGrenade",
				Special = "TidalSlam",
				Skins = { Primary = "InkAK_Koi", Secondary = "InkPistol_Koi" },
			}
			local loadout, why = Arsenal.validateSlots(owner, payload)
			t.expect(why).toBeNil()
			t.expect((loadout :: any).Skins).toEqual({ Primary = "InkAK_Koi", Secondary = "InkPistol_Koi", Utility = "Default" })
			t.expect(Arsenal.canUseSkin(owner, "InkAK", "InkAK_Koi")).toBe(true)
			t.expect(Arsenal.owns(owner, "InkPistol_Koi")).toBe(true)
			local kept, changed = Arsenal.repairLoadout(owner, loadout)
			t.expect(changed).toBe(false)
			t.expect(kept.Skins.Primary).toBe("InkAK_Koi")

			local stranger = profileWith()
			t.expect(select(2, Arsenal.validateSlots(stranger, payload))).toBe("SkinNotOwned")
			t.expect(Arsenal.canUseSkin(stranger, "InkAK", "InkAK_Koi")).toBe(false)
			local repaired = Arsenal.repairLoadout(stranger, loadout)
			t.expect(repaired.Skins).toEqual({ Primary = "Default", Secondary = "Default", Utility = "Default" })
			local swapped = table.clone(payload)
			swapped.Skins = { Primary = "InkPistol_Koi" }
			t.expect(select(2, Arsenal.validateSlots(owner, swapped))).toBe("WrongSkin")
		end)

		t.it("numbers premium copies like any catalog key (serials come from the bundle grant)", function()
			local owner = profileWith({ { ItemId = "InkAK", SkinId = "InkAK_Koi" } })
			for _, copy in owner.Inventory.Items do
				if copy.SkinId == "InkAK_Koi" then
					copy.Serial = 0
				end
			end
			local pending = Arsenal.unnumbered(owner)
			local keys: { string } = {}
			for _, key in pending do
				table.insert(keys, key)
			end
			t.expect(keys).toEqual({ "InkAK_Koi" })
		end)
	end)

	t.describe("crate skins (skin crates build, 2026-10-12)", function()
		t.it("are generated from CrateConfig: same weapon, name, rarity and sort order, Crate = their crate, never premium", function()
			for _, crateSkin in CrateConfig.Skins do
				local skin = ItemCatalog.Skins[crateSkin.SkinId]
				t.expect(skin).never.toBeNil()
				t.expect(skin.ItemId).toBe(crateSkin.ItemId)
				t.expect(skin.DisplayName).toBe(crateSkin.Name)
				t.expect(skin.Rarity).toBe(crateSkin.Rarity)
				t.expect(skin.SortOrder).toBe(crateSkin.SortOrder)
				t.expect(skin.Crate).toBe(crateSkin.CrateId)
				t.expect(skin.Premium).toBe(false)
				t.expect(skin.BundleId).toBeNil()
				t.expect(ItemCatalog.IsCrateSkin(crateSkin.SkinId)).toBe(true)
				t.expect(ItemCatalog.IsPremium(crateSkin.SkinId)).toBe(false)
				-- not an item: the legacy "Price 0 = free unlock" rules (InventoryService/Ownership) never see it
				t.expect(ItemCatalog.Items[crateSkin.SkinId]).toBeNil()
				t.expect(ItemCatalog.SlotOf(skin.ItemId)).never.toBeNil() -- a skin of a loadout item
			end
			t.expect(#CrateConfig.Skins).toBe(#CRATE_SKIN_ROWS)
			local crateSkins = 0
			for skinId, skin in ItemCatalog.Skins do
				if skin.Crate ~= nil then
					crateSkins += 1
					t.expect(CrateConfig.SkinById[skinId]).never.toBeNil()
				end
			end
			t.expect(crateSkins).toBe(#CRATE_SKIN_ROWS)
			t.expect(ItemCatalog.IsCrateSkin("InkAK_Koi")).toBe(false)
			t.expect(ItemCatalog.IsCrateSkin("InkAK")).toBe(false)
			t.expect(ItemCatalog.IsCrateSkin("Default")).toBe(false)
			t.expect(ItemCatalog.IsCrateSkin("Nope")).toBe(false)
		end)

		t.it("have no coin price or value, never show in the coin shop and are ownable catalog keys", function()
			local shop = ItemCatalog.ShopKeys()
			local catalog = ItemCatalog.CatalogKeys()
			for _, crateSkin in CrateConfig.Skins do
				local skin = ItemCatalog.Skins[crateSkin.SkinId]
				t.expect(skin.Price).toBe(0)
				t.expect(skin.Value).toBe(0)
				t.expect(ItemCatalog.ValueOf(crateSkin.SkinId)).toBe(0)
				t.expect(table.find(shop, crateSkin.SkinId)).toBeNil()
				t.expect(table.find(catalog, crateSkin.SkinId)).never.toBeNil()
			end
		end)

		t.it("refuse a coin purchase (NotForSale; AlreadyOwned once owned), weapon owned or not, rich or not", function()
			local fresh = profileWith()
			for _, crateSkin in CrateConfig.Skins do
				local plan, why = Arsenal.purchasePlan(fresh, crateSkin.ItemId, crateSkin.SkinId)
				t.expect(plan).toBeNil()
				t.expect(why).toBe("NotForSale")
			end
			local owner = profileWith({ { ItemId = "InkAK", SkinId = "InkAK_Wildstyle" } })
			local plan, why = Arsenal.purchasePlan(owner, "InkAK", "InkAK_Wildstyle")
			t.expect(plan).toBeNil()
			t.expect(why).toBe("AlreadyOwned")
			t.expect((select(2, Arsenal.purchasePlan(fresh, "InkPistol", "InkAK_Wildstyle")))).toBe("UnknownSkin") -- another weapon's skin
		end)

		t.it("are never free: only a copy makes one usable (owning the weapon is not enough)", function()
			local stranger = profileWith()
			for _, crateSkin in CrateConfig.Skins do
				t.expect(Arsenal.owns(stranger, crateSkin.SkinId)).toBe(false)
				t.expect(Arsenal.canUseSkin(stranger, crateSkin.ItemId, crateSkin.SkinId)).toBe(false)
			end
			local owner = profileWith({ { ItemId = "InkAK", SkinId = "InkAK_Wildstyle" } })
			local payload: any = {
				Primary = "InkAK",
				Secondary = "InkPistol",
				Utility = "InkGrenade",
				Special = "TidalSlam",
				Skins = { Primary = "InkAK_Wildstyle" },
			}
			t.expect(select(2, Arsenal.validateSlots(stranger, payload))).toBe("SkinNotOwned")
			local loadout, why = Arsenal.validateSlots(owner, payload)
			t.expect(why).toBeNil()
			t.expect((loadout :: any).Skins).toEqual({ Primary = "InkAK_Wildstyle", Secondary = "Default", Utility = "Default" })
			t.expect(Arsenal.owns(owner, "InkAK_Wildstyle")).toBe(true)
			t.expect(Arsenal.canUseSkin(owner, "InkAK", "InkAK_Wildstyle")).toBe(true)
			t.expect(Arsenal.canUseSkin(owner, "InkAK", "InkAK_HiScore")).toBe(false) -- another crate skin of the same gun
			t.expect(Arsenal.canUseSkin(owner, "InkPistol", "InkAK_Wildstyle")).toBe(false)
			local repaired = Arsenal.repairLoadout(stranger, loadout)
			t.expect(repaired.Skins).toEqual({ Primary = "Default", Secondary = "Default", Utility = "Default" })
		end)
	end)

	t.describe("ProgressionConfig", function()
		t.it("uses the INKWAVE XP numbers", function()
			t.expect(ProgressionConfig.Xp.Win).toBe(1200)
			t.expect(ProgressionConfig.Xp.Loss).toBe(500)
			t.expect(ProgressionConfig.Xp.PerTurfPoint).toBe(1)
			t.expect(ProgressionConfig.Xp.PerSplat).toBe(40)
			t.expect(ProgressionConfig.Xp.DrawFactor).toBe(0.5)
		end)

		t.it("uses the INKWAVE level curve 800 + 350 * level", function()
			t.expect(ProgressionConfig.XpToNextLevel(1)).toBe(1150)
			t.expect(ProgressionConfig.XpToNextLevel(2)).toBe(1500)
			t.expect(ProgressionConfig.XpToNextLevel(10)).toBe(4300)
		end)

		t.it("contains only finite numbers", function()
			local function walk(value: any, path: string)
				if type(value) == "number" then
					t.expect(value == value and value ~= math.huge and value ~= -math.huge).toBe(true)
				elseif type(value) == "table" then
					for key, child in value do
						walk(child, path .. "." .. tostring(key))
					end
				end
			end
			walk(ProgressionConfig, "ProgressionConfig")
			walk(ItemCatalog, "ItemCatalog")
		end)
	end)
end
