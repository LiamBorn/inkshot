--!strict
-- Audit/Server (2026-11-13, round 4): the 75 Developer Products created 2026-11-13 are in the configs
-- (reference/audit_cleanup/products/products.tsv): every deal of the pool and every gem / coin pack has its own product and
-- gift product, every deal rarity tier has its gift product, and the Koi bundle has both. Every id is non-zero and unique,
-- and each one resolves to what it sells: ShopCatalog.ofProduct (deals, packs), ShopCatalog.ofGiftProduct (pack gifts,
-- deal tiers), ShopCatalog.giftProductId (Deal / Pack / Bundle) and BundleCatalog.ofProduct (Buy / Gift).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BundleCatalog = require(ReplicatedStorage.Shared.Config.BundleCatalog)
local ShopCatalog = require(ReplicatedStorage.Shared.Config.ShopCatalog)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local TIERS = { "Common", "Uncommon", "Rare", "Epic", "Legendary" }

return function(t: TestKit.Context)
	t.describe("Developer Product ids (created 2026-11-13)", function()
		t.it("75 ids, every one non-zero and unique: 48 deals, 10 packs, 10 pack gifts, 5 deal tiers, the bundle's 2", function()
			local seen: { [number]: string } = {}
			local count = 0
			local function add(id: number, label: string)
				t.expect(type(id) == "number" and id > 0).toBe(true)
				if seen[id] ~= nil then
					error(string.format("product %d is used twice: %s and %s", id, seen[id], label))
				end
				seen[id] = label
				count += 1
			end
			t.expect(#ShopCatalog.DealOrder).toBe(48)
			for _, id in ShopCatalog.DealOrder do
				add(ShopCatalog.DealPool[id].ProductId, "deal " .. id)
			end
			t.expect(#ShopCatalog.AllPackOrder).toBe(10)
			for _, id in ShopCatalog.AllPackOrder do
				add(ShopCatalog.Packs[id].ProductId, "pack " .. id)
				add(ShopCatalog.Packs[id].GiftProductId, "pack gift " .. id)
			end
			for _, tier in TIERS do
				add(ShopCatalog.DealGiftProducts[tier], "deal gift " .. tier)
			end
			local bundle = BundleCatalog.get("TestBundle") :: BundleCatalog.Bundle
			add(bundle.ProductId, "bundle")
			add(bundle.GiftProductId, "bundle gift")
			t.expect(count).toBe(75)
		end)

		t.it("every deal sells through its own product and gifts through its tier's", function()
			for _, id in ShopCatalog.DealOrder do
				local deal = ShopCatalog.DealPool[id]
				local found, kind = ShopCatalog.ofProduct(deal.ProductId)
				t.expect(kind).toBe("Deal")
				t.expect((found :: any).Id).toBe(id)
				t.expect(deal.GiftProductId).toBe(ShopCatalog.DealGiftProducts[deal.Rarity])
				t.expect(ShopCatalog.giftProductId("Deal", id)).toBe(deal.GiftProductId)
				t.expect(ShopCatalog.giftable("Deal", id, false)).toBe(true) -- live servers show the gift button now
			end
			for _, tier in TIERS do
				local kind, what = ShopCatalog.ofGiftProduct(ShopCatalog.DealGiftProducts[tier])
				t.expect(kind).toBe("Deal")
				t.expect(what).toBe(tier)
			end
		end)

		t.it("every gem and coin pack sells and gifts through its own products", function()
			for _, id in ShopCatalog.AllPackOrder do
				local pack = ShopCatalog.Packs[id]
				local found, kind = ShopCatalog.ofProduct(pack.ProductId)
				t.expect(kind).toBe("Pack")
				t.expect((found :: any).Id).toBe(id)
				local giftKind, giftPack = ShopCatalog.ofGiftProduct(pack.GiftProductId)
				t.expect(giftKind).toBe("Pack")
				t.expect((giftPack :: any).Id).toBe(id)
				t.expect(ShopCatalog.giftProductId("Pack", id)).toBe(pack.GiftProductId)
				t.expect(ShopCatalog.canBuy(pack.ProductId, false)).toBe(true) -- live servers sell it now (no SOON)
				t.expect(ShopCatalog.studioTest(pack.ProductId, true)).toBe(false) -- Studio prompts the real product too
			end
		end)

		t.it("the Koi bundle (and the Featured card) sell and gift through the bundle's products", function()
			local bundle = BundleCatalog.get("TestBundle") :: BundleCatalog.Bundle
			local bought, how = BundleCatalog.ofProduct(bundle.ProductId)
			t.expect((bought :: any).Id).toBe("TestBundle")
			t.expect(how).toBe("Buy")
			local gifted, giftHow = BundleCatalog.ofProduct(bundle.GiftProductId)
			t.expect((gifted :: any).Id).toBe("TestBundle")
			t.expect(giftHow).toBe("Gift")
			t.expect(ShopCatalog.giftProductId("Bundle", "TestBundle")).toBe(bundle.GiftProductId)
			t.expect(ShopCatalog.Featured.BundleId).toBe("TestBundle")
			t.expect(ShopCatalog.Featured.GiftProductId).toBe(bundle.GiftProductId)
			-- a bundle product is never read as a deal or a pack, and the other way round
			t.expect((ShopCatalog.ofProduct(bundle.ProductId))).toBeNil()
			t.expect((ShopCatalog.ofGiftProduct(bundle.GiftProductId))).toBeNil()
			t.expect((BundleCatalog.ofProduct(ShopCatalog.Packs[ShopCatalog.AllPackOrder[1]].ProductId))).toBeNil()
		end)
	end)
end
