local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local ss = game:GetService("ServerStorage")
local sv = ss:FindFirstChild('SV2Push')
if sv == nil then sv = Instance.new("StringValue"); sv.Name = 'SV2Push'; sv.Archivable = false; sv.Parent = ss end
local chunk = [=[					seen[productId] = owner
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
]=]
if #chunk ~= 12180 or sum(chunk) ~= 3947256608 then return "chunk 2 mismatch " .. #chunk .. " " .. sum(chunk) end
if #sv.Value ~= 12574 then return "holder has " .. #sv.Value .. " bytes, expected 12574 (send the chunks in order)" end
sv.Value = sv.Value .. chunk
return "chunk 2/2 ok, holder " .. #sv.Value
