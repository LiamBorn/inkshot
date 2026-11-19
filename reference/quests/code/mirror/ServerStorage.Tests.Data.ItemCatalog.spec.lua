--!strict
-- ItemCatalog and ProgressionConfig integrity (Chat 20). Weapon showroom (stream A, 2026-10-08): the TEST
-- BUNDLE's premium Koi skins (Rarity, BundleId, no coin price, never in the coin shop) and the coin-shop and
-- loadout rules InventoryService.Arsenal applies to premium skins.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local BundleCatalog = require(ReplicatedStorage.Shared.Config.BundleCatalog)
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

		t.it("has the TEST BUNDLE's two Koi skins; every arsenal item also shows the free Default skin, which is not an item", function()
			t.expect(ItemCatalog.DefaultSkinId).toBe("Default")
			-- (weapon showroom, 2026-10-08) the first real skins; the Ivory / Dark MeshParts stay the two halves
			-- of ONE model (user, 2026-10-04), never skins
			t.expect(ItemCatalog.Skins).toEqual(KOI_SKINS)
			for _, id in ItemCatalog.Arsenal do
				t.expect(ItemCatalog.DefaultSkinOf(id)).toBe("Default")
				local expected = if id == "InkAK" then { "InkAK_Koi" } elseif id == "InkPistol" then { "InkPistol_Koi" } else {}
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
			-- (weapon showroom) every ownable key, premium skins after their weapon
			t.expect(ItemCatalog.CatalogKeys()).toEqual({
				"InkAK",
				"InkAK_Koi",
				"InkBurstRifle",
				"InkShotgun",
				"InkSniper",
				"InkPistol",
				"InkPistol_Koi",
				"InkGrenade",
				"InkRPG",
			})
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
				t.expect(skin.Premium).toBe(true)
				t.expect(ItemCatalog.IsPremium(skinId)).toBe(true)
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
