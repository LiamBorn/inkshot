--!strict
-- ItemCatalog and ProgressionConfig integrity (Chat 20).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)
local ProgressionConfig = require(ReplicatedStorage.Shared.Config.ProgressionConfig)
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

		t.it("has no sellable skins today: every arsenal item shows the free Default skin, which is not an item", function()
			t.expect(ItemCatalog.DefaultSkinId).toBe("Default")
			local skins = 0
			for _ in ItemCatalog.Skins do
				skins += 1
			end
			t.expect(skins).toBe(0) -- the Ivory / Dark MeshParts are the two halves of ONE model (user, 2026-10-04)
			for _, id in ItemCatalog.Arsenal do
				t.expect(ItemCatalog.DefaultSkinOf(id)).toBe("Default")
				t.expect(ItemCatalog.SkinsOf(id)).toEqual({})
			end
			t.expect(ItemCatalog.DefaultSkinOf("SwellRoller")).toBeNil()
			t.expect(ItemCatalog.Items.Default).toBeNil()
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
