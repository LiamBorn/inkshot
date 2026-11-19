--!strict
--[[
	Shop/ShopCatalog (Shop build, shop-systems, 2026-11-04; reference/shop/build/systems/CHANGES.md):
	ReplicatedStorage.Shared.Config.ShopCatalog. The daily rotation (3 distinct deals a day, the same for every caller and
	every call, none of the day before, each pool deal once per cycle, changing only at 00:00 UTC), the UTC day and its
	reset, the short timer text ("2D 14H" / "5H 12M" / "12M"), the price ladder (PLAN D6) and its texts, the Featured
	bundle's fields (D2), the deal pool (no bundle-only premium skins; every deal a catalog skin of an arsenal gun), the
	gem packs (D4), product lookups (0 = nothing; no product id twice across packs, deals and bundles) and the Studio test
	switch (CONTRACT §6). Pure: the place is only read.
	Owner: Shop build, shop-systems.
	(Shop v2, shop2-server, 2026-11-11; reference/shop_v2/build/CONTRACT.md §4.7, §5) The FinalShop page's data: the five
	gem packs and five coin packs (D45 / D46, the bonus lines, the page's copy and tags, Wide, Rarity, piles), the 11-05
	board's three packs unchanged (the rollback), CRATES & BOOSTS (D31 gems = CrateConfig Value / 10, D49 no Street Paint /
	Koi crate, D36 Random), the sections and keys, the Featured / deal page copy, gift products and giftable (D34), and no
	product id twice across packs, deals, bundles and gift products.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BundleCatalog = require(ReplicatedStorage.Shared.Config.BundleCatalog)
local ConsumableConfig = require(ReplicatedStorage.Shared.Config.ConsumableConfig)
local CrateConfig = require(ReplicatedStorage.Shared.Config.CrateConfig)
local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)
local ShopCatalog = require(ReplicatedStorage.Shared.Config.ShopCatalog) :: any
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local DAY = 86400
local NOV_4 = 1793750400 -- 2026-11-04 00:00 UTC (UTC day 20761)

-- The skins the pool should hold: every catalog skin of a visible arsenal gun that no bundle sells on its own.
local function eligibleSkins(): { [string]: boolean }
	local ids: { [string]: boolean } = {}
	for skinId, skin in (ItemCatalog :: any).Skins do
		local base = ItemCatalog.Items[skin.ItemId]
		if base ~= nil and not base.Hidden and not base.DevOnly and not base.Placeholder and skin.Premium ~= true and skin.BundleId == nil then
			ids[skinId] = true
		end
	end
	return ids
end

return function(t: TestKit.Context)
	t.describe("the UTC day", function()
		t.it("counts days from 1970-01-01 UTC and resets at 00:00 UTC", function()
			t.expect(ShopCatalog.dayIndex(NOV_4)).toBe(20761)
			t.expect(ShopCatalog.dayIndex(NOV_4 - 1)).toBe(20760)
			t.expect(ShopCatalog.dayIndex(NOV_4 + DAY - 1)).toBe(20761)
			t.expect(ShopCatalog.dayIndex(NOV_4 + 0.5)).toBe(20761) -- workspace:GetServerTimeNow() has fractions
			t.expect(ShopCatalog.resetsAt(NOV_4 + 5)).toBe(NOV_4 + DAY)
			t.expect(ShopCatalog.secondsToReset(NOV_4)).toBe(DAY)
			t.expect(ShopCatalog.secondsToReset(NOV_4 + DAY - 1)).toBe(1)
			t.expect(ShopCatalog.secondsToReset(NOV_4 + 18 * 3600 + 48 * 60)).toBe(5 * 3600 + 12 * 60)
			t.expect(ShopCatalog.refreshText(NOV_4 + 18 * 3600 + 48 * 60)).toBe("REFRESH IN 5H 12M")
		end)

		t.it("writes the short timer the way the frame does", function()
			local cases: { { any } } = {
				{ 0, "0M" },
				{ -5, "0M" },
				{ 0 / 0, "0M" },
				{ 1, "1M" }, -- the last minute reads 1M, never 0M while time is left
				{ 59, "1M" },
				{ 119, "1M" },
				{ 12 * 60, "12M" },
				{ 3599, "59M" },
				{ 3600, "1H 00M" },
				{ 3661, "1H 01M" },
				{ 5 * 3600 + 12 * 60, "5H 12M" },
				{ DAY - 1, "23H 59M" },
				{ DAY, "1D 00H" },
				{ 2 * DAY + 14 * 3600, "2D 14H" },
				{ 2 * DAY + 14 * 3600 + 59 * 60, "2D 14H" },
				{ math.huge, "999D 00H" },
			}
			for _, case in cases do
				t.expect(ShopCatalog.shortTime(case[1])).toBe(case[2])
			end
		end)

		t.it("says how long the Featured bundle stays on sale, and nothing once it is over", function()
			local bundle = BundleCatalog.get(ShopCatalog.Featured.BundleId) :: any
			t.expect(bundle).never.toBeNil()
			local inSale = bundle.EndsAt - (2 * DAY + 14 * 3600 + 30)
			t.expect(ShopCatalog.endsText(inSale)).toBe("ENDS IN 2D 14H")
			t.expect(ShopCatalog.endsText(bundle.EndsAt)).toBe("")
			t.expect(ShopCatalog.endsText(bundle.StartsAt - 1)).toBe("")
		end)
	end)

	t.describe("the daily deals (D3)", function()
		t.it("draws 3 distinct pool deals a day, the same on every call, never one of the day before", function()
			local before: { string }? = nil
			for day = 20761 - 400, 20761 + 400 do
				local deals = ShopCatalog.dealsFor(day)
				t.expect(#deals).toBe(3)
				t.expect(deals[1] ~= deals[2] and deals[1] ~= deals[3] and deals[2] ~= deals[3]).toBe(true)
				for _, id in deals do
					t.expect(ShopCatalog.DealPool[id]).never.toBeNil()
					if before ~= nil then
						t.expect(table.find(before, id)).toBeNil()
					end
				end
				t.expect(ShopCatalog.dealsFor(day)).toEqual(deals) -- stable for the day
				before = deals
			end
		end)

		t.it("depends on the day only: any order of calls, any time of the day, a fresh list every call", function()
			local forward: { [number]: { string } } = {}
			for day = 20750, 20770 do
				forward[day] = ShopCatalog.dealsFor(day)
			end
			for day = 20770, 20750, -1 do
				t.expect(ShopCatalog.dealsFor(day)).toEqual(forward[day])
			end
			t.expect(ShopCatalog.dealsAt(NOV_4)).toEqual(forward[20761])
			t.expect(ShopCatalog.dealsAt(NOV_4 + DAY - 1)).toEqual(forward[20761])
			t.expect(ShopCatalog.dealsAt(NOV_4 + DAY)).toEqual(forward[20762]) -- new at 00:00 UTC
			local mine = ShopCatalog.dealsFor(20761)
			mine[1] = "Changed"
			t.expect(ShopCatalog.dealsFor(20761)).toEqual(forward[20761])
			t.expect(ShopCatalog.isDealOn(forward[20761][2], NOV_4 + 3600)).toBe(true)
			t.expect(ShopCatalog.isDealOn(forward[20761][2], NOV_4 + DAY + 3600)).toBe(false)
		end)

		t.it("brings every pool deal back exactly once per cycle", function()
			local perCycle = ShopCatalog.DaysPerCycle
			t.expect(perCycle).toBe(#ShopCatalog.DealOrder // 3)
			for _, cycle in { 1297, 1298, 0, -1 } do
				local counts: { [string]: number } = {}
				for day = cycle * perCycle, cycle * perCycle + perCycle - 1 do
					for _, id in ShopCatalog.dealsFor(day) do
						counts[id] = (counts[id] or 0) + 1
					end
				end
				local distinct = 0
				for _, count in counts do
					distinct += 1
					t.expect(count).toBe(1)
				end
				t.expect(distinct).toBe(perCycle * 3)
			end
		end)
	end)

	t.describe("the pool and prices (D2, D6)", function()
		t.it("holds every eligible catalog skin, priced by rarity, with the card's texts", function()
			local wanted = eligibleSkins()
			local count = 0
			for id in wanted do
				count += 1
				t.expect(ShopCatalog.DealPool[id]).never.toBeNil()
			end
			t.expect(#ShopCatalog.DealOrder).toBe(count)
			t.expect(count).toBeGreaterThanOrEqual(9)
			local sorted = table.clone(ShopCatalog.DealOrder)
			table.sort(sorted)
			t.expect(ShopCatalog.DealOrder).toEqual(sorted)
			for _, id in ShopCatalog.DealOrder do
				local deal = ShopCatalog.DealPool[id]
				local skin = (ItemCatalog :: any).Skins[id]
				local base = ItemCatalog.Items[skin.ItemId]
				t.expect(wanted[id]).toBe(true)
				t.expect(deal.Id).toBe(id)
				t.expect(deal.Kind).toBe("Skin")
				t.expect(deal.SkinId).toBe(id)
				t.expect(deal.ItemId).toBe(skin.ItemId)
				t.expect(base.Arsenal).never.toBeNil()
				t.expect(deal.Name).toBe(string.upper(skin.DisplayName))
				t.expect(deal.Sub).toBe(string.upper(base.DisplayName) .. " SKIN")
				t.expect(deal.Rarity).toBe(skin.Rarity)
				t.expect(deal.RarityTag).toBe(string.upper(skin.Rarity))
				t.expect(deal.Tag).toBe(if skin.Rarity == "Epic" then "EPIC" elseif skin.Rarity == "Legendary" then "LEGENDARY" else nil)
				t.expect(deal.Item).toBeNil() -- no skin renders yet: the frame's placeholder (D28)
				t.expect(deal.ListPrice).toBe(ShopCatalog.DealPrices[skin.Rarity])
				t.expect(deal.ListPrice >= 149 and deal.ListPrice <= 449).toBe(true)
				t.expect(deal.PriceText).toBe("R$ " .. tostring(deal.ListPrice))
				t.expect(deal.RefundGems).toBe(math.floor(deal.ListPrice * 500 / 99))
				t.expect(deal.ProductId >= 0 and math.floor(deal.ProductId) == deal.ProductId).toBe(true)
			end
			for _, id in { "InkAK_Koi", "InkPistol_Koi" } do
				t.expect(ShopCatalog.DealPool[id]).toBeNil() -- the TEST BUNDLE's premium skins are sold in their bundle only
			end
			t.expect(ShopCatalog.DealPrices).toEqual({ Common = 149, Uncommon = 199, Rare = 279, Epic = 349, Legendary = 449 })
		end)

		t.it("sells three gem packs left to right at the plan's ladder, the bonus line from the prices", function()
			t.expect(ShopCatalog.PackOrder).toEqual({ "Gems500", "Gems1200", "Gems3000" })
			local expected = {
				Gems500 = { Gems = 500, ListPrice = 99, Name = "500 Gems", Sub = "Currency", BonusPercent = 0 },
				Gems1200 = { Gems = 1200, ListPrice = 219, Name = "1,200 Gems", Sub = "+8% Bonus", BonusPercent = 8, Tag = "POPULAR" },
				Gems3000 = { Gems = 3000, ListPrice = 479, Name = "3,000 Gems", Sub = "+24% Bonus", BonusPercent = 24, Tag = "BEST VALUE" },
			}
			local lastRate = 0
			for _, id in ShopCatalog.PackOrder do
				local pack = ShopCatalog.Packs[id]
				local want = (expected :: any)[id]
				t.expect(pack.Id).toBe(id)
				t.expect(pack.Gems).toBe(want.Gems)
				t.expect(pack.ListPrice).toBe(want.ListPrice)
				t.expect(pack.PriceText).toBe("R$ " .. tostring(want.ListPrice))
				t.expect(pack.Name).toBe(want.Name)
				t.expect(pack.Sub).toBe(want.Sub)
				t.expect(pack.BonusPercent).toBe(want.BonusPercent)
				t.expect(pack.Tag).toBe(want.Tag)
				t.expect(pack.Item).toBeNil()
				t.expect(pack.ProductId >= 0).toBe(true)
				local rate = pack.Gems / pack.ListPrice
				t.expect(rate > lastRate).toBe(true) -- a bigger pack is always the better deal
				lastRate = rate
				t.expect(ShopCatalog.pack(id)).toBe(pack)
			end
			t.expect(ShopCatalog.pack("Shards500")).toBeNil()
			t.expect(ShopCatalog.pack(nil)).toBeNil()
		end)

		t.it("features the live bundle with its struck price, discount, tags and what it includes (D2)", function()
			local featured = ShopCatalog.Featured
			local bundle = BundleCatalog.get(featured.BundleId) :: any
			t.expect(bundle).never.toBeNil()
			t.expect(featured.Key).toBe("Featured")
			t.expect(featured.Title).toBe(string.upper(bundle.DisplayName))
			t.expect(featured.ListPrice).toBe(799)
			t.expect(featured.PriceText).toBe("R$ 799")
			t.expect(featured.OldPrice).toBe(1149)
			t.expect(featured.OldPriceText).toBe("1,149")
			t.expect(featured.DiscountPercent).toBe(30)
			t.expect(featured.DiscountText).toBe("-30%")
			t.expect(featured.Tags[1]).toBe("FEATURED")
			t.expect(featured.Tags[2]).toBe(featured.RarityTag)
			t.expect(featured.RarityTag).toBe(string.upper(featured.Rarity))
			t.expect(featured.Art).toBeNil() -- the template's picture stays until a render exists
			-- "INCLUDES n WEAPON SKINS" from what the bundle really grants (+ the guns nobody starts with)
			local guns = 0
			local seen: { [string]: boolean } = {}
			for _, item in bundle.Items do
				local base = ItemCatalog.Items[item.ItemId]
				if base ~= nil and not base.StartOwned and not seen[item.ItemId] then
					seen[item.ItemId] = true
					guns += 1
				end
			end
			local skinsText = string.format("%d %s", #bundle.Items, if #bundle.Items == 1 then "WEAPON SKIN" else "WEAPON SKINS")
			local wantText = if guns > 0
				then string.format("INCLUDES %d %s + %s", guns, if guns == 1 then "WEAPON" else "WEAPONS", skinsText)
				else "INCLUDES " .. skinsText
			t.expect(featured.IncludesText).toBe(wantText)
			t.expect(ShopCatalog.featuredBundle()).toBe(bundle)
		end)

		t.it("formats counts and Robux prices", function()
			t.expect(ShopCatalog.formatCount(0)).toBe("0")
			t.expect(ShopCatalog.formatCount(999)).toBe("999")
			t.expect(ShopCatalog.formatCount(1000)).toBe("1,000")
			t.expect(ShopCatalog.formatCount(1234567)).toBe("1,234,567")
			t.expect(ShopCatalog.formatCount(-1500)).toBe("-1,500")
			t.expect(ShopCatalog.priceText(1149)).toBe("R$ 1,149")
		end)
	end)

	t.describe("products and the Studio test switch (D6, CONTRACT §6)", function()
		t.it("maps product ids to packs and deals (0 = not created), never an id twice across the store", function()
			t.expect((ShopCatalog.ofProduct(0))).toBeNil()
			local seen: { [number]: string } = {}
			local function claim(productId: number, owner: string)
				if productId ~= 0 then
					t.expect(seen[productId]).toBeNil()
					seen[productId] = owner
				end
			end
			for _, id in BundleCatalog.Order do
				local bundle = BundleCatalog.get(id) :: any
				claim(bundle.ProductId, id)
				claim(bundle.GiftProductId, id .. " (gift)")
			end
			for _, id in ShopCatalog.AllPackOrder do -- (Shop v2) every pack, gems and coins, and their gift products
				local pack = ShopCatalog.Packs[id]
				claim(pack.ProductId, id)
				claim(pack.GiftProductId, id .. " (gift)")
				if pack.ProductId ~= 0 then
					local entry, kind = ShopCatalog.ofProduct(pack.ProductId)
					t.expect(entry).toBe(pack)
					t.expect(kind).toBe("Pack")
				end
				if pack.GiftProductId ~= 0 then
					local kind, entry = ShopCatalog.ofGiftProduct(pack.GiftProductId)
					t.expect(kind).toBe("Pack")
					t.expect(entry).toBe(pack)
				end
			end
			for _, id in ShopCatalog.DealOrder do
				local deal = ShopCatalog.DealPool[id]
				claim(deal.ProductId, id)
				if deal.ProductId ~= 0 then
					local entry, kind = ShopCatalog.ofProduct(deal.ProductId)
					t.expect(entry).toBe(deal)
					t.expect(kind).toBe("Deal")
				end
			end
			-- (Shop v2) one gift product per deal rarity tier, shared by that tier's deals
			for tier, productId in ShopCatalog.DealGiftProducts do
				claim(productId, tier .. " deals (gift)")
				if productId ~= 0 then
					local kind, entry = ShopCatalog.ofGiftProduct(productId)
					t.expect(kind).toBe("Deal")
					t.expect(entry).toBe(tier)
				end
			end
			t.expect((ShopCatalog.ofGiftProduct(0))).toBeNil()
		end)

		t.it("lets Studio test a product whose id is still 0, and nothing else", function()
			t.expect(ShopCatalog.StudioTestPurchases).toBe(true)
			t.expect(ShopCatalog.studioTest(0, true)).toBe(true)
			t.expect(ShopCatalog.studioTest(0, false)).toBe(false) -- live servers: SOON / NoProduct
			t.expect(ShopCatalog.studioTest(12345, true)).toBe(false) -- a real product: Roblox's prompt
			t.expect(ShopCatalog.canBuy(0, false)).toBe(false)
			t.expect(ShopCatalog.canBuy(0, true)).toBe(true)
			t.expect(ShopCatalog.canBuy(12345, false)).toBe(true)
		end)

		t.it("is frozen data with the board's price keys", function()
			t.expect(table.isfrozen(ShopCatalog)).toBe(true)
			t.expect(table.isfrozen(ShopCatalog.DealPool)).toBe(true)
			t.expect(table.isfrozen(ShopCatalog.Packs)).toBe(true)
			t.expect(table.isfrozen(ShopCatalog.Featured)).toBe(true)
			t.expect(table.isfrozen(ShopCatalog.DealPool[ShopCatalog.DealOrder[1]])).toBe(true)
			t.expect(ShopCatalog.Keys).toEqual({
				Featured = "Featured",
				Deals = { "Deal1", "Deal2", "Deal3" },
				Packs = { "Pack1", "Pack2", "Pack3" },
			})
		end)
	end)

	t.describe("(Shop v2) the FinalShop page (CONTRACT §4.7, §5)", function()
		t.it("keeps the 11-05 board's three gem packs exactly (the ShopFinal rollback reads PackOrder)", function()
			t.expect(ShopCatalog.PackOrder).toEqual({ "Gems500", "Gems1200", "Gems3000" })
			t.expect(ShopCatalog.Packs.Gems500.Sub).toBe("Currency")
			t.expect(ShopCatalog.Packs.Gems500.Tag).toBeNil()
			t.expect(ShopCatalog.Packs.Gems1200.Tag).toBe("POPULAR")
			t.expect(ShopCatalog.Packs.Gems3000.Tag).toBe("BEST VALUE")
		end)

		t.it("sells five gem packs and five coin packs left to right with the frame's copy, tags and wide card (D45, D46)", function()
			t.expect(ShopCatalog.GemPackOrder).toEqual({ "Gems500", "Gems1200", "Gems3000", "Gems6500", "Gems15000" })
			t.expect(ShopCatalog.CoinPackOrder).toEqual({ "Coins5000", "Coins12000", "Coins30000", "Coins65000", "Coins150000" })
			t.expect(ShopCatalog.AllPackOrder).toEqual({
				"Gems500", "Gems1200", "Gems3000", "Gems6500", "Gems15000",
				"Coins5000", "Coins12000", "Coins30000", "Coins65000", "Coins150000",
			})
			local count = 0
			for _ in ShopCatalog.Packs do
				count += 1
			end
			t.expect(count).toBe(10)
			local prices = { 99, 219, 479, 899, 1799 }
			local gems = { 500, 1200, 3000, 6500, 15000 }
			local bonus = { 0, 8, 24, 43, 65 }
			local gemSubs = { "Gem Pack", "+8% Bonus", "+24% Bonus", "+43% Bonus", "+65% Bonus" }
			local coinSubs = { "Coin Pack", "+8% Bonus", "+24% Bonus", "+43% Bonus", "+65% Bonus" }
			local gemTags: { [number]: string } = { [3] = "POPULAR", [5] = "BEST VALUE" }
			for index = 1, 5 do
				local g = ShopCatalog.Packs[ShopCatalog.GemPackOrder[index]]
				local c = ShopCatalog.Packs[ShopCatalog.CoinPackOrder[index]]
				t.expect(ShopCatalog.GemPacks[index]).toBe(g)
				t.expect(ShopCatalog.CoinPacks[index]).toBe(c)
				-- gems
				t.expect(g.Currency).toBe("Gems")
				t.expect(g.Gems).toBe(gems[index])
				t.expect(g.Amount).toBe(gems[index])
				t.expect(g.Coins).toBe(0)
				t.expect(g.ListPrice).toBe(prices[index])
				t.expect(g.PriceText).toBe(ShopCatalog.priceText(prices[index]))
				t.expect(g.BonusPercent).toBe(bonus[index])
				t.expect(g.PageName).toBe(ShopCatalog.formatCount(gems[index]) .. " Gems")
				t.expect(g.PageSub).toBe(gemSubs[index])
				t.expect(g.PageTag).toBe(gemTags[index])
				t.expect(g.Rarity).toBe("Rare")
				t.expect(g.Wide).toBe(index == 5)
				t.expect(g.Pile).toBe("Gem" .. index)
				t.expect(g.ProductId >= 0 and g.GiftProductId >= 0).toBe(true)
				-- coins: 10 x the gems at the same prices
				t.expect(c.Currency).toBe("Coins")
				t.expect(c.Coins).toBe(gems[index] * 10)
				t.expect(c.Amount).toBe(gems[index] * 10)
				t.expect(c.Gems).toBe(0)
				t.expect(c.ListPrice).toBe(prices[index])
				t.expect(c.BonusPercent).toBe(bonus[index])
				t.expect(c.Name).toBe(ShopCatalog.formatCount(gems[index] * 10) .. " Coins")
				t.expect(c.PageName).toBe(c.Name)
				t.expect(c.PageSub).toBe(coinSubs[index])
				t.expect(c.PageTag).toBe(gemTags[index])
				t.expect(c.Tag).toBe(gemTags[index])
				t.expect(c.Rarity).toBe("Legendary") -- the orange cards shine (D38)
				t.expect(c.Wide).toBe(index == 5)
				t.expect(c.Pile).toBe("Coin" .. index)
				t.expect(ShopCatalog.pack(c.Id)).toBe(c)
				t.expect(table.isfrozen(g) and table.isfrozen(c)).toBe(true)
			end
			t.expect(ShopCatalog.Packs.Gems6500.Name).toBe("6,500 Gems")
			t.expect(ShopCatalog.Packs.Gems15000.PriceText).toBe("R$ 1,799")
			t.expect(ShopCatalog.Packs.Coins150000.PageName).toBe("150,000 Coins")
		end)

		t.it("sells CRATES & BOOSTS for gems: Neon Arcade 300, Cosmic Vault 600, Quest Reroll x5 250 (D31, D36, D49)", function()
			t.expect(ShopCatalog.OfferOrder).toEqual({ "NeonArcade", "CosmicVault", "QuestReroll5" })
			t.expect(#ShopCatalog.Offers).toBe(3)
			local neon, cosmic, reroll = ShopCatalog.Offers[1], ShopCatalog.Offers[2], ShopCatalog.Offers[3]
			for index, id in ShopCatalog.OfferOrder do
				t.expect(ShopCatalog.Offers[index].Id).toBe(id)
				t.expect(ShopCatalog.offer(id)).toBe(ShopCatalog.Offers[index])
				t.expect(ShopCatalog.Offers[index].OnSale).toBe(true)
				t.expect(table.isfrozen(ShopCatalog.Offers[index])).toBe(true)
			end
			t.expect(neon.Kind).toBe("Crate")
			t.expect(neon.CrateId).toBe("NeonArcade")
			t.expect(neon.ItemId).toBe("NeonArcade")
			t.expect(neon.Count).toBe(1)
			t.expect(neon.Gems).toBe(math.floor(CrateConfig.ById.NeonArcade.Value / ShopCatalog.OfferGemDivisor))
			t.expect(neon.Gems).toBe(300)
			t.expect(neon.PriceText).toBe("300")
			t.expect(neon.Name).toBe("Neon Arcade Crate")
			t.expect(neon.Sub).toBe("Weapon Skin Crate")
			t.expect(neon.Rarity).toBe("Uncommon")
			t.expect(neon.Tag).toBeNil()
			t.expect(neon.CountText).toBeNil()
			t.expect(neon.Random).toBe(true)
			t.expect(neon.Template).toBe("NeonArcade")
			t.expect(cosmic.Kind).toBe("Crate")
			t.expect(cosmic.Gems).toBe(math.floor(CrateConfig.ById.CosmicVault.Value / ShopCatalog.OfferGemDivisor))
			t.expect(cosmic.Gems).toBe(600)
			t.expect(cosmic.Name).toBe("Cosmic Vault Crate")
			t.expect(cosmic.Rarity).toBe("Epic")
			t.expect(cosmic.Tag).toBe("POPULAR")
			t.expect(cosmic.Random).toBe(true)
			t.expect(reroll.Kind).toBe("Consumable")
			t.expect(reroll.ConsumableId).toBe("QuestReroll")
			t.expect(reroll.CrateId).toBeNil()
			t.expect((ConsumableConfig.Items :: any).QuestReroll).never.toBeNil()
			t.expect(reroll.Count).toBe(5)
			t.expect(reroll.Gems).toBe(250)
			t.expect(reroll.CountText).toBe("x5")
			t.expect(reroll.Name).toBe("Quest Reroll")
			t.expect(reroll.Sub).toBe("Swaps a weekly quest")
			t.expect(reroll.Rarity).toBe("Rare")
			t.expect(reroll.Tag).toBe("BEST VALUE")
			t.expect(reroll.Random).toBe(false) -- a known item: no PolicyService gate
			t.expect(ShopCatalog.offer("StreetPaint")).toBeNil() -- D49: not in the Shop for now
			t.expect(ShopCatalog.offer("KoiCrate")).toBeNil()
			t.expect(ShopCatalog.offer(nil)).toBeNil()
		end)

		t.it("lists the page's four sections in order with their template frames and keys", function()
			local want = {
				{ Id = "Deals", Title = "DAILY DEALS", Frame = "DailyDeals", Kind = "Deal", Keys = { "Deal1", "Deal2", "Deal3" } },
				{ Id = "Offers", Title = "CRATES & BOOSTS", Frame = "CratesBoosts", Kind = "Offer", Keys = { "Offer1", "Offer2", "Offer3" } },
				{ Id = "GemPacks", Title = "GEM PACKS", Frame = "GemPacks", Kind = "GemPack", Keys = { "GemPack1", "GemPack2", "GemPack3", "GemPack4", "GemPack5" } },
				{ Id = "CoinPacks", Title = "COIN PACKS", Frame = "CoinPacks", Kind = "CoinPack", Keys = { "CoinPack1", "CoinPack2", "CoinPack3", "CoinPack4", "CoinPack5" } },
			}
			t.expect(ShopCatalog.Sections).toEqual(want)
			t.expect(ShopCatalog.PageKeys).toEqual({
				Featured = "Featured",
				Deals = want[1].Keys,
				Offers = want[2].Keys,
				GemPacks = want[3].Keys,
				CoinPacks = want[4].Keys,
			})
			t.expect(table.isfrozen(ShopCatalog.Sections) and table.isfrozen(ShopCatalog.Sections[1])).toBe(true)
		end)

		t.it("carries the page's copy: KOI / SKIN BUNDLE and the guns, deal names and subs (PLAN §3)", function()
			local featured = ShopCatalog.Featured
			local bundle = BundleCatalog.get(featured.BundleId) :: any
			t.expect(featured.PageTitle).toBe("KOI")
			t.expect(featured.PageSubtitle).toBe("SKIN BUNDLE")
			t.expect(featured.PageIncludes).toBe("INCLUDES INK AK \u{2022} INK PISTOL SKINS")
			t.expect(featured.GiftProductId).toBe(bundle.GiftProductId)
			t.expect(featured.Title).toBe(string.upper(bundle.DisplayName)) -- the 11-05 fields stay (the rollback)
			for _, id in ShopCatalog.DealOrder do
				local deal = ShopCatalog.DealPool[id]
				local skin = (ItemCatalog :: any).Skins[id]
				t.expect(deal.PageName).toBe(skin.DisplayName)
				t.expect(deal.PageSub).toBe(ItemCatalog.Items[skin.ItemId].DisplayName .. " skin")
				t.expect(deal.GiftProductId).toBe(ShopCatalog.DealGiftProducts[deal.Rarity])
			end
			local carp = 0
			for _, id in ShopCatalog.DealOrder do
				if ShopCatalog.DealPool[id].PageName == "Golden Carp" then
					carp += 1
					t.expect(ShopCatalog.DealPool[id].PageSub).toBe("Ink Sniper skin") -- the frame's card
				end
			end
			t.expect(carp).toBe(1)
		end)

		t.it("gifts bundles, deals and packs once their gift product exists, or in Studio's tests; never offers (D34)", function()
			local deal = ShopCatalog.DealOrder[1]
			t.expect(ShopCatalog.GiftKinds).toEqual({ "Bundle", "Deal", "Pack" })
			t.expect(ShopCatalog.giftProductId("Bundle", ShopCatalog.Featured.BundleId)).toBe(ShopCatalog.Featured.GiftProductId)
			t.expect(ShopCatalog.giftProductId("Deal", deal)).toBe(ShopCatalog.DealPool[deal].GiftProductId)
			t.expect(ShopCatalog.giftProductId("Pack", "Coins30000")).toBe(ShopCatalog.Packs.Coins30000.GiftProductId)
			t.expect(ShopCatalog.giftProductId("Offer", "NeonArcade")).toBe(0)
			t.expect(ShopCatalog.giftProductId("Pack", "Nope")).toBe(0)
			for _, case in { { "Bundle", ShopCatalog.Featured.BundleId }, { "Deal", deal }, { "Pack", "Gems500" }, { "Pack", "Coins150000" } } do
				local kind, id = case[1], case[2]
				t.expect(ShopCatalog.giftable(kind, id, true)).toBe(true) -- Studio tests a gift product that is still 0
				t.expect(ShopCatalog.giftable(kind, id, false)).toBe(ShopCatalog.giftProductId(kind, id) ~= 0)
			end
			t.expect(ShopCatalog.giftable("Offer", "NeonArcade", true)).toBe(false)
			t.expect(ShopCatalog.giftable("Deal", "NoSuchDeal", true)).toBe(false)
			t.expect(ShopCatalog.giftable("Pack", nil, true)).toBe(false)
			t.expect(ShopCatalog.giftable(nil, nil, true)).toBe(false)
		end)
	end)
end
