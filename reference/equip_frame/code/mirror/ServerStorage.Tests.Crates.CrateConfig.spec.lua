--!strict
--[[
	Crates/CrateConfig (skin crates build, helper A, 2026-10-12; reference/skin_crates/build/CONTRACT.md §0, §1 A, §2): the
	four crates (Koi Crate added 2026-10-12, helper KA, build/KOI_CONTRACT.md: Style "Koi", the other three "Default") and their odds (sum 100, every tier with odds has a skin and every skin's tier has odds, no Mythic odds
	today: user decision 2026-10-12), refunds (half the crate's Value), the limits, the skin ids, and that every crate skin
	is an ItemCatalog skin of its crate (not premium, never in the coin shop, an ownable catalog key) with a placeholder
	ReplicatedStorage.WeaponSkins look that fits its gun (no SkinLook.problems) and matches CrateConfig's Look.
	Owner: skin crates build, helper A, 2026-10-12.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CrateConfig = require(ReplicatedStorage.Shared.Config.CrateConfig)
local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)
local Rarity = require(ReplicatedStorage.Shared.Config.Rarity)
local SkinLook = require(ReplicatedStorage.Shared.Weapons.SkinLook)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local PARTS = { "Ivory", "Dark" }

return function(t: TestKit.Context)
	t.describe("crates", function()
		t.it("are Street Paint, Neon Arcade, Cosmic Vault and Koi Crate in order, with their values and styles", function()
			local ids: { string } = {}
			for index, crate in CrateConfig.List do
				table.insert(ids, crate.Id)
				t.expect(crate.SortOrder).toBe(index)
				t.expect(CrateConfig.ById[crate.Id]).toBe(crate)
				t.expect(CrateConfig.IsCrate(crate.Id)).toBe(true)
				t.expect(#crate.DisplayName > 0 and #crate.ShortName > 0).toBe(true)
				t.expect(#crate.Skins).toBe(12)
			end
			t.expect(ids).toEqual({ "StreetPaint", "NeonArcade", "CosmicVault", "KoiCrate" })
			t.expect(#CrateConfig.List).toBe(4)
			t.expect(CrateConfig.ById.StreetPaint.Value).toBe(1500)
			t.expect(CrateConfig.ById.NeonArcade.Value).toBe(3000)
			t.expect(CrateConfig.ById.CosmicVault.Value).toBe(6000)
			t.expect(CrateConfig.ById.KoiCrate.Value).toBe(5000)
			-- (Koi Crate, KOI_CONTRACT) the opening style: the Koi Crate has its own show, the others the Default one
			t.expect(CrateConfig.ById.StreetPaint.Style).toBe("Default")
			t.expect(CrateConfig.ById.NeonArcade.Style).toBe("Default")
			t.expect(CrateConfig.ById.CosmicVault.Style).toBe("Default")
			t.expect(CrateConfig.ById.KoiCrate.Style).toBe("Koi")
			t.expect(CrateConfig.ById.KoiCrate.DisplayName).toBe("Koi Crate")
			t.expect(CrateConfig.ById.KoiCrate.Accent:ToHex()).toBe("ff3b3b")
			t.expect(CrateConfig.IsCrate("Nope")).toBe(false)
			t.expect(CrateConfig.IsCrate(nil)).toBe(false)
			t.expect(CrateConfig.IsCrate(7)).toBe(false)
		end)

		t.it("have odds that sum to 100, Common first, only for tiers they have skins of", function()
			for _, crate in CrateConfig.List do
				local total = 0
				local last = 0
				for _, row in CrateConfig.oddsOf(crate.Id) do
					total += row.Percent
					t.expect(row.Percent > 0).toBe(true)
					t.expect(CrateConfig.tierOrder(row.Tier) > last).toBe(true)
					last = CrateConfig.tierOrder(row.Tier)
					t.expect(#CrateConfig.skinsOf(crate.Id, row.Tier) > 0).toBe(true)
				end
				t.expect(math.abs(total - 100) < 1e-6).toBe(true)
				-- and the other way round: every skin's tier can be rolled
				for _, skin in crate.Skins do
					t.expect((crate.Odds :: any)[skin.Rarity] ~= nil and (crate.Odds :: any)[skin.Rarity] > 0).toBe(true)
				end
			end
			t.expect(CrateConfig.oddsOf("Nope")).toEqual({})
			t.expect(CrateConfig.skinsOf("Nope", "Common")).toEqual({})
		end)

		t.it("can't roll Mythic today (no crate holds a Mythic skin), though the tier list knows it", function()
			for _, crate in CrateConfig.List do
				for _, row in CrateConfig.oddsOf(crate.Id) do
					t.expect(row.Tier ~= "Mythic").toBe(true)
				end
				t.expect(#CrateConfig.skinsOf(crate.Id, "Mythic")).toBe(0)
			end
			for _, skin in CrateConfig.Skins do
				t.expect(Rarity.Tiers[skin.Rarity]).never.toBeNil() -- Rarity.lua has no Mythic yet (CONTRACT §0)
			end
			t.expect(CrateConfig.Tiers).toEqual({ "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic" })
			t.expect(CrateConfig.tierOrder("Mythic")).toBe(6)
			t.expect(CrateConfig.tierOrder("Common")).toBe(1)
			t.expect(CrateConfig.tierOrder("Nope")).toBe(1)
			t.expect(CrateConfig.tierOrder(nil)).toBe(1)
		end)

		t.it("(Koi) the Koi Crate rolls C35 / U30 / R18 / E11 / L6 over its 12 Koi Garden skins, no Mythic", function()
			t.expect(CrateConfig.oddsOf("KoiCrate")).toEqual({
				{ Tier = "Common", Percent = 35 },
				{ Tier = "Uncommon", Percent = 30 },
				{ Tier = "Rare", Percent = 18 },
				{ Tier = "Epic", Percent = 11 },
				{ Tier = "Legendary", Percent = 6 },
			})
			local perTier: { [string]: number } = {}
			for _, skin in CrateConfig.ById.KoiCrate.Skins do
				perTier[skin.Rarity] = (perTier[skin.Rarity] or 0) + 1
				t.expect(skin.CrateId).toBe("KoiCrate")
			end
			t.expect(perTier).toEqual({ Common = 4, Uncommon = 3, Rare = 2, Epic = 1, Legendary = 2 })
			t.expect(#CrateConfig.skinsOf("KoiCrate", "Mythic")).toBe(0)
			t.expect(CrateConfig.SkinById.InkAK_KoiPond.Rarity).toBe("Legendary")
			t.expect(CrateConfig.SkinById.InkBurstRifle_DragonGate.Rarity).toBe("Legendary")
			t.expect(CrateConfig.SkinById.InkPistol_RiverStone.CrateId).toBe("KoiCrate")
		end)

		t.it("refund a duplicate with half the crate's Value (floored); unknown crates refund 0", function()
			t.expect(CrateConfig.RefundFraction).toBe(0.5)
			for _, crate in CrateConfig.List do
				t.expect(CrateConfig.refundOf(crate.Id)).toBe(math.floor(crate.Value / 2))
			end
			t.expect(CrateConfig.refundOf("StreetPaint")).toBe(750)
			t.expect(CrateConfig.refundOf("KoiCrate")).toBe(2500)
			t.expect(CrateConfig.refundOf("Nope")).toBe(0)
		end)

		t.it("have the agreed limits and timing, and are frozen", function()
			t.expect(CrateConfig.MaxOpen).toBe(10)
			t.expect(CrateConfig.MaxOwned).toBe(999)
			t.expect(CrateConfig.MaxGive).toBe(100)
			t.expect(CrateConfig.LogSize).toBe(50)
			t.expect(CrateConfig.FeedTier).toBe(CrateConfig.tierOrder("Legendary"))
			t.expect(CrateConfig.Timing.Thumps).toEqual({ 0.35, 0.95, 1.5 })
			t.expect(table.isfrozen(CrateConfig)).toBe(true)
			t.expect(table.isfrozen(CrateConfig.List)).toBe(true)
			t.expect(table.isfrozen(CrateConfig.Skins)).toBe(true)
			t.expect(table.isfrozen(CrateConfig.ById.StreetPaint)).toBe(true)
		end)
	end)

	t.describe("crate skins", function()
		t.it("are named <ItemId>_<Name without spaces or dashes>, unique, short, skins of loadout guns", function()
			local seen: { [string]: boolean } = {}
			local count = 0
			for _, crate in CrateConfig.List do
				for _, skin in crate.Skins do
					count += 1
					t.expect(skin.SkinId).toBe(skin.ItemId .. "_" .. string.gsub(skin.Name, "[%s%-]", ""))
					t.expect(seen[skin.SkinId]).toBeNil()
					seen[skin.SkinId] = true
					t.expect(skin.CrateId).toBe(crate.Id)
					t.expect(CrateConfig.SkinById[skin.SkinId]).toBe(skin)
					t.expect(#skin.SkinId <= ItemCatalog.MaxIdLength).toBe(true)
					t.expect(ItemCatalog.SlotOf(skin.ItemId)).never.toBeNil()
				end
			end
			t.expect(count).toBe(48) -- 12 per crate, 4 crates (Koi Garden added 2026-10-12)
			t.expect(#CrateConfig.Skins).toBe(48)
		end)

		t.it("are ItemCatalog skins of their crate: not premium, never in the coin shop, ownable catalog keys", function()
			local shop = ItemCatalog.ShopKeys()
			local catalog = ItemCatalog.CatalogKeys()
			for _, crateSkin in CrateConfig.Skins do
				local skin = ItemCatalog.Skins[crateSkin.SkinId]
				t.expect(skin).never.toBeNil()
				t.expect(skin.Crate).toBe(crateSkin.CrateId)
				t.expect(skin.ItemId).toBe(crateSkin.ItemId)
				t.expect(skin.Rarity).toBe(crateSkin.Rarity)
				t.expect(skin.Premium).toBe(false)
				t.expect(skin.Price).toBe(0)
				t.expect(ItemCatalog.IsCrateSkin(crateSkin.SkinId)).toBe(true)
				t.expect(table.find(shop, crateSkin.SkinId)).toBeNil()
				t.expect(table.find(catalog, crateSkin.SkinId)).never.toBeNil()
			end
		end)

		t.it("each have a placeholder WeaponSkins look that fits the gun, matches CrateConfig's Look and drops the palette", function()
			local models = ReplicatedStorage:FindFirstChild("WeaponModels")
			t.expect(models).never.toBeNil()
			for _, crateSkin in CrateConfig.Skins do
				local look = SkinLook.find(crateSkin.SkinId)
				t.expect(look).never.toBeNil()
				local folder = look :: Instance
				t.expect(folder:GetAttribute("ItemId")).toBe(crateSkin.ItemId)
				local model = (models :: Instance):FindFirstChild(crateSkin.ItemId) :: Model
				t.expect(model).never.toBeNil()
				t.expect(SkinLook.problems(folder, model)).toEqual({})
				if folder:GetAttribute("CratePlaceholder") == true then
					for _, partName in PARTS do
						local config = folder:FindFirstChild(partName)
						t.expect(config ~= nil and config:IsA("Configuration")).toBe(true)
						local partLook = (crateSkin.Look :: any)[partName]
						local color = (config :: Instance):GetAttribute("Color")
						t.expect(typeof(color) == "Color3" and (color :: Color3):ToHex()).toBe(partLook.Color:ToHex())
						t.expect((config :: Instance):GetAttribute("Material")).toBe(partLook.Material)
						t.expect((config :: Instance):GetAttribute("TextureID")).toBe("")
					end
				end
			end
		end)

		t.it("look different from each other on the same gun", function()
			local seen: { [string]: string } = {}
			for _, skin in CrateConfig.Skins do
				local key = string.format(
					"%s|%s|%s|%s|%s",
					skin.ItemId,
					skin.Look.Ivory.Color:ToHex(),
					skin.Look.Ivory.Material,
					skin.Look.Dark.Color:ToHex(),
					skin.Look.Dark.Material
				)
				if seen[key] ~= nil then
					t.fail(skin.SkinId .. " looks like " .. seen[key])
				end
				seen[key] = skin.SkinId
			end
		end)
	end)
end
