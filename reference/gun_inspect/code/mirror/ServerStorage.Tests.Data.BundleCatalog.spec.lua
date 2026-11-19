--!strict
--[[
	Data/BundleCatalog (weapon showroom, 2026-10-08; PLAN §§2, 9-10, 12.5): every Robux bundle is well formed, every
	skin it sells is an ItemCatalog skin of the item it is listed with, Premium, of this BundleId, with a Rarity tier
	and no coin price (never in the coin shop's ShopKeys, always in CatalogKeys), every premium skin belongs to a
	bundle, product ids resolve to one bundle, the card helpers (sale window, NEW!, countdown) behave, the Rarity tiers
	hold, and StoreService holds the game's only MarketplaceService.ProcessReceipt.
	Owner: weapon showroom stream B.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local BundleCatalog = require(ReplicatedStorage.Shared.Config.BundleCatalog)
local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)
local Rarity = require(ReplicatedStorage.Shared.Config.Rarity)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local DAY = 86400

local function whole(value: any): boolean
	return type(value) == "number" and value == value and math.floor(value) == value and value >= 0
end

local function readSource(item: Instance): string?
	local ok, source = pcall(function(): string
		return (item :: any).Source
	end)
	return if ok and type(source) == "string" then source else nil
end

-- Assignments to `.ProcessReceipt` outside comments.
local function receiptHandlersIn(source: string): number
	local code = string.gsub(source, "%-%-%[(=*)%[.-%]%1%]", "")
	local count = 0
	for line in string.gmatch(code .. "\n", "([^\n]*)\n") do
		local text = string.gsub(line, "%-%-.*$", "")
		for _ in string.gmatch(text, "%.ProcessReceipt%s*=[^=]") do
			count += 1
		end
	end
	return count
end

return function(t: TestKit.Context)
	t.describe("bundles", function()
		t.it("lists every bundle once, each well formed (card fields, items, products, sale window)", function()
			local count = 0
			for _ in BundleCatalog.Bundles do
				count += 1
			end
			t.expect(#BundleCatalog.Order).toBe(count)
			t.expect(count >= 1).toBe(true)
			local seen: { [string]: boolean } = {}
			for _, id in BundleCatalog.Order do
				t.expect(seen[id]).toBeNil()
				seen[id] = true
				local bundle = BundleCatalog.get(id) :: BundleCatalog.Bundle
				t.expect(bundle).never.toBeNil()
				t.expect(bundle.Id).toBe(id)
				t.expect(#bundle.DisplayName > 0).toBe(true)
				t.expect(#bundle.ValueText > 0).toBe(true)
				t.expect(string.sub(bundle.CardImage, 1, 13)).toBe("rbxassetid://")
				t.expect(#bundle.Items >= 1).toBe(true)
				t.expect(whole(bundle.ProductId)).toBe(true)
				t.expect(whole(bundle.GiftProductId)).toBe(true)
				if bundle.ProductId ~= 0 then
					t.expect(bundle.ProductId ~= bundle.GiftProductId).toBe(true)
				end
				t.expect(bundle.StartsAt < bundle.EndsAt).toBe(true)
				if bundle.NewUntil ~= nil then
					t.expect(bundle.NewUntil >= bundle.StartsAt).toBe(true)
				end
				t.expect(type(bundle.Limited)).toBe("boolean")
			end
		end)

		t.it("sells only premium ItemCatalog skins of the item they are listed with, each in one bundle", function()
			local shopKeys = ItemCatalog.ShopKeys()
			local catalogKeys = ItemCatalog.CatalogKeys()
			local owner: { [string]: string } = {}
			for _, id in BundleCatalog.Order do
				local bundle = BundleCatalog.get(id) :: BundleCatalog.Bundle
				for _, item in bundle.Items do
					local base = ItemCatalog.Items[item.ItemId]
					t.expect(base).never.toBeNil()
					t.expect(base.Arsenal).never.toBeNil()
					local skin = ItemCatalog.Skins[item.SkinId] :: any
					t.expect(skin).never.toBeNil()
					t.expect(skin.ItemId).toBe(item.ItemId)
					t.expect(skin.Premium).toBe(true)
					t.expect(skin.BundleId).toBe(id)
					t.expect(Rarity.Tiers[skin.Rarity]).never.toBeNil()
					t.expect(skin.Price).toBe(0) -- never sold for coins
					t.expect(ItemCatalog.IsPremium(item.SkinId)).toBe(true)
					t.expect(table.find(shopKeys, item.SkinId)).toBeNil()
					t.expect(table.find(catalogKeys, item.SkinId)).never.toBeNil()
					t.expect(owner[item.SkinId]).toBeNil()
					owner[item.SkinId] = id
					t.expect((BundleCatalog.ofSkin(item.SkinId) :: any).Id).toBe(id)
				end
			end
			-- and the other way round: every premium skin is sold by its bundle
			for skinId, skin in ItemCatalog.Skins do
				if (skin :: any).Premium then
					t.expect(owner[skinId]).toBe((skin :: any).BundleId)
				end
			end
		end)

		t.it("resolves every product id to exactly one bundle and action; 0 means no product", function()
			local seen: { [number]: string } = {}
			for _, id in BundleCatalog.Order do
				local bundle = BundleCatalog.get(id) :: BundleCatalog.Bundle
				for action, productId in { Buy = bundle.ProductId, Gift = bundle.GiftProductId } do
					if productId ~= 0 then
						t.expect(seen[productId]).toBeNil()
						seen[productId] = id
						local found, kind = BundleCatalog.ofProduct(productId)
						t.expect((found :: any).Id).toBe(id)
						t.expect(kind).toBe(action)
					end
				end
			end
			t.expect((BundleCatalog.ofProduct(0))).toBeNil()
			t.expect(BundleCatalog.get(nil)).toBeNil()
			t.expect(BundleCatalog.get("QaNoSuchBundle")).toBeNil()
		end)
	end)

	t.describe("card helpers", function()
		local sample: any = { StartsAt = 1000, EndsAt = 1000 + 30 * DAY, NewUntil = nil }

		t.it("is on sale from StartsAt until (not including) EndsAt", function()
			t.expect(BundleCatalog.isOnSale(sample, 999)).toBe(false)
			t.expect(BundleCatalog.isOnSale(sample, 1000)).toBe(true)
			t.expect(BundleCatalog.isOnSale(sample, sample.EndsAt - 1)).toBe(true)
			t.expect(BundleCatalog.isOnSale(sample, sample.EndsAt)).toBe(false)
		end)

		t.it("is NEW for NewDays after StartsAt unless NewUntil says otherwise", function()
			t.expect(BundleCatalog.isNew(sample, 1000)).toBe(true)
			t.expect(BundleCatalog.isNew(sample, 1000 + BundleCatalog.NewDays * DAY - 1)).toBe(true)
			t.expect(BundleCatalog.isNew(sample, 1000 + BundleCatalog.NewDays * DAY)).toBe(false)
			local custom = table.clone(sample)
			custom.NewUntil = 1000 + 60
			t.expect(BundleCatalog.isNew(custom, 1059)).toBe(true)
			t.expect(BundleCatalog.isNew(custom, 1060)).toBe(false)
		end)

		t.it("counts down in the card's format", function()
			t.expect(BundleCatalog.formatCountdown(100 * DAY + 43 * 60 + 23)).toBe("100D 00H 43M 23S")
			t.expect(BundleCatalog.formatCountdown(DAY + 2 * 3600 + 3 * 60 + 4.9)).toBe("1D 02H 03M 04S")
			t.expect(BundleCatalog.formatCountdown(-5)).toBe("0D 00H 00M 00S")
			t.expect(BundleCatalog.secondsLeft(sample, sample.EndsAt + 10)).toBe(0)
			t.expect(BundleCatalog.secondsLeft(sample, sample.EndsAt - 10)).toBe(10)
		end)
	end)

	t.describe("rarity", function()
		t.it("has five tiers, one to five stars, Common for unknown ids, the reference's coral Legendary", function()
			t.expect(Rarity.Order).toEqual({ "Common", "Uncommon", "Rare", "Epic", "Legendary" })
			for index, id in Rarity.Order do
				local tier = Rarity.get(id)
				t.expect(tier.Id).toBe(id)
				t.expect(tier.Stars).toBe(index)
			end
			t.expect(Rarity.get(nil).Id).toBe("Common")
			t.expect(Rarity.get("QaNoSuchTier").Id).toBe("Common")
			t.expect(Rarity.get("Legendary").Color).toEqual(Color3.fromRGB(232, 96, 104))
		end)
	end)

	local sample = ServerScriptService.Server.Services.DataService.ProfileSchema :: ModuleScript
	if readSource(sample) == nil then
		t.skip("one receipt handler (needs ModuleScript.Source: run in Edit mode)", function() end)
		return
	end
	t.describe("receipts", function()
		t.it("has exactly one MarketplaceService.ProcessReceipt: StoreService's", function()
			local roots: { Instance? } = {
				ServerScriptService:FindFirstChild("Server"),
				ReplicatedStorage:FindFirstChild("Shared"),
				ServerStorage:FindFirstChild("DevTools"),
				StarterPlayer:FindFirstChild("StarterPlayerScripts"),
			}
			local found: { string } = {}
			for _, root in roots do
				if root == nil then
					continue
				end
				local items = root:GetDescendants()
				table.insert(items, root)
				for _, item in items do
					if item:IsA("LuaSourceContainer") then
						local source = readSource(item)
						if source ~= nil and receiptHandlersIn(source) > 0 then
							table.insert(found, item:GetFullName())
						end
					end
				end
			end
			t.expect(found).toEqual({ "ServerScriptService.Server.Services.StoreService" })
		end)
	end)
end
