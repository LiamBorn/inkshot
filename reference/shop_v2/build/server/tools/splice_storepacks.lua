local function sum(src) local h = 0 for i = 1, #src do h = (h * 31 + string.byte(src, i)) % 4294967296 end return h end
local m = game.ServerStorage.Tests.Shop["StorePacks.spec"]
local src = m.Source
if #src ~= 27951 or sum(src) ~= 2109855005 then return "before mismatch " .. #src .. " " .. sum(src) end
local H = {
{ [====[	Owner: Shop build, shop-systems.
]]]====], [====[	Owner: Shop build, shop-systems.
	(Shop v2, shop2-server, 2026-11-11) The catalog's Giftable on packs and deals. Coin packs, offers and gifts of deals /
	packs: Tests/Shop/ShopGems and Tests/Shop/ShopGifts.
]]]====] },
{ [====[			local catalog = env.Store:CatalogFor(alpha)
			t.expect(catalog.Packs.Gems500).toEqual({ PriceRobux = 99, Purchasable = true })
			t.expect(catalog.Packs.GemsTest).toEqual({ Purchasable = false }) -- no product, no price
			t.expect(catalog.Deals.DealAK).toEqual({ PriceRobux = 149, Owned = false, Purchasable = true })
			t.expect(catalog.Deals.DealFree).toEqual({ Owned = false, Purchasable = false })
			t.expect(catalog.Deals.DealBroken.Purchasable).toBe(false)]====], [====[			local catalog = env.Store:CatalogFor(alpha)
			-- (Shop v2) + Giftable: these test packs and deals have no gift product, so only Studio could test a gift
			t.expect(catalog.Packs.Gems500).toEqual({ PriceRobux = 99, Purchasable = true, Giftable = false })
			t.expect(catalog.Packs.GemsTest).toEqual({ Purchasable = false, Giftable = false }) -- no product, no price
			t.expect(catalog.Deals.DealAK).toEqual({ PriceRobux = 149, Owned = false, Purchasable = true, Giftable = false })
			t.expect(catalog.Deals.DealFree).toEqual({ Owned = false, Purchasable = false, Giftable = false })
			t.expect(catalog.Deals.DealBroken.Purchasable).toBe(false)]====] },
{ [====[			t.expect(studio.Deals.DealFree.Purchasable).toBe(true)
		end)]====], [====[			t.expect(studio.Deals.DealFree.Purchasable).toBe(true)
			t.expect(studio.Packs.Gems500.Giftable).toBe(true) -- (Shop v2) Studio tests gift products that are still 0
			t.expect(studio.Deals.DealAK.Giftable).toBe(true)
			t.expect(studio.Deals.DealBroken.Giftable).toBe(false) -- misconfigured: never
		end)]====] },
}
for i, pair in H do
	local a, b = string.find(src, pair[1], 1, true)
	if not a or string.find(src, pair[1], b + 1, true) then return "hunk " .. i .. " not unique" end
	src = string.sub(src, 1, a - 1) .. pair[2] .. string.sub(src, b + 1)
end
if #src ~= 28553 or sum(src) ~= 2076817631 then return "after mismatch " .. #src .. " " .. sum(src) end
if not loadstring(src) then return "compile error" end
game:GetService("ScriptEditorService"):UpdateSourceAsync(m, function() return src end)
return m.Name .. " " .. #m.Source .. " " .. sum(m.Source)
