local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local ss = game:GetService("ServerStorage")
local sv = ss:FindFirstChild('SV2Push')
if sv == nil then sv = Instance.new("StringValue"); sv.Name = 'SV2Push'; sv.Archivable = false; sv.Parent = ss end
local chunk = [=[--!strict
--[[
	ShopCatalog — the Shop screen's catalog (Figma FinalShop 1598:738; Shop build, shop-systems, 2026-11-04;
	reference/shop/PLAN.md §3 copy fixes, §8 D2-D6 / D10 / D18; reference/shop/build/CONTRACT.md §4.7, §5, §6; record
	reference/shop/build/systems/CHANGES.md). Pure, frozen data + helpers, read by the server's StoreService (requests,
	receipts, prices) and by the client's ShopController (the ShopView).

	Every price is a Robux developer product (D6). A product id of 0 means "not created yet": live servers refuse it
	("NoProduct", the price reads SOON, D10); in Studio, StudioTestPurchases lets a click run the whole flow through the
	real receipt handler (CONTRACT §6). ListPrice is the plan's starting ladder (D6), shown in Studio while ids are 0;
	the real price is the product's own (StoreCatalog's PriceRobux) once it exists. Fill the ids in PACK_PRODUCT_IDS and
	DEAL_PRODUCT_IDS below (Creator Dashboard > Monetization > Developer Products; one product per pack and per deal).

	  ShopCatalog.Featured                    the FEATURED card (D2): the live bundle (BundleCatalog BundleId) + Title,
	                                          Subtitle, Rarity, RarityTag, Tags, IncludesText (from what it grants),
	                                          ListPrice / PriceText, OldPrice / OldPriceText, DiscountPercent /
	                                          DiscountText, Art (nil = the template's picture stays, D2 stand-in)
	  ShopCatalog.DealPool[dealId] -> Deal    the skins that can be a daily deal (ItemCatalog SKINS, no bundle-only
	                                          premium skins): Name, Sub, Rarity, RarityTag, Tag, Item (nil = the frame's
	                                          placeholder art, D28), ProductId, ListPrice, PriceText, RefundGems
	  ShopCatalog.DealOrder                   every deal id, sorted (the rotation's base order)
	  ShopCatalog.Packs[packId] -> Pack       the CURRENCY PACKS (D4): Gems500 / Gems1200 / Gems3000 with Gems, Name, Sub
	                                          (the bonus line), Tag, Item, ProductId, ListPrice, PriceText, BonusPercent
	  ShopCatalog.PackOrder                   { "Gems500", "Gems1200", "Gems3000" } (left to right)
	  ShopCatalog.Keys                        the board's price keys (CONTRACT §5.1)
	  ShopCatalog.StudioTestPurchases         true: Studio may test products whose id is 0 (server: RunService:IsStudio())
	  ShopCatalog.dayIndex(unix) -> number            the UTC day (days since 1970-01-01); deals change at 00:00 UTC (D3)
	  ShopCatalog.resetsAt(unix) -> number            the next 00:00 UTC
	  ShopCatalog.secondsToReset(unix) -> number      seconds until then (0 < s <= 86400)
	  ShopCatalog.dealsFor(dayIndex) -> { DealId }    that day's 3 deals, the same for everyone (a UTC-day seed, no
	                                                  repeats in a day, none of the day before; every deal comes back once
	                                                  per DaysPerCycle days)
	  ShopCatalog.dealsAt(unix) -> { DealId }         dealsFor(dayIndex(unix))
	  ShopCatalog.isDealOn(dealId, unix) -> boolean   whether it is one of that day's deals
	  ShopCatalog.shortTime(seconds) -> string        "2D 14H" / "5H 12M" / "12M" (the last minute reads "1M"; 0: "0M")
	  ShopCatalog.refreshText(unix) -> string         "REFRESH IN 5H 12M"
	  ShopCatalog.endsText(unix) -> string            "ENDS IN 2D 14H" (the Featured bundle's sale; "" once over)
	  ShopCatalog.formatCount(n) -> string            "1,149"
	  ShopCatalog.priceText(robux) -> string          "R$ 799"
	  ShopCatalog.deal(id?) / pack(id?)               the entry or nil
	  ShopCatalog.featuredBundle() -> Bundle?         the Featured's BundleCatalog bundle
	  ShopCatalog.ofProduct(productId) -> (Pack | Deal | nil, "Pack" | "Deal" | nil)   0 = nothing
	  ShopCatalog.studioTest(productId, isStudio) -> boolean   a product id 0 Studio may test (StudioTestPurchases)
	  ShopCatalog.canBuy(productId, isStudio) -> boolean       the product exists, or Studio may test it
	Nothing on this screen is random: every price buys one known item or gem count (PolicyService not needed here).
	Owner: Shop build, shop-systems (2026-11-04).

	(Shop v2, shop2-server, 2026-11-11; reference/shop_v2/PLAN.md §8 D31 / D34 / D36 / D44-D46 / D49,
	reference/shop_v2/build/CONTRACT.md §4.7, §5; record reference/shop_v2/build/server/CHANGES.md) The two-screen FinalShop
	page ("ShopPage"). Every 11-05 field and function above is unchanged (the ShopFinal design, the rollback, still reads
	Keys, PackOrder = the three gem packs, Featured, DealPool, dealsFor ...); the page reads these:
	  ShopCatalog.Sections                    the page's sections in order: { Id, Title, Frame (the template's section
	                                          frame), Kind ("Deal" | "Offer" | "GemPack" | "CoinPack"), Keys }
	  ShopCatalog.PageKeys                    { Featured, Deals, Offers, GemPacks, CoinPacks } (CONTRACT §5.1)
	  ShopCatalog.Packs[packId]               now every pack: the five gem packs (Currency "Gems") AND the five coin packs
	                                          (Currency "Coins", D45: Robux products, coins = gems x 10 at the same
	                                          prices). Every pack adds Currency, Amount, Coins (0 on a gem pack; Gems is 0
	                                          on a coin pack), Rarity (the card colour: "Rare" gems / "Legendary" coins,
	                                          D47), Wide (the 5th of a row), Pile ("Gem1" .. "Coin5": Templates.Piles),
	                                          PageName / PageSub / PageTag (the page's copy; the 11-05 Name / Sub / Tag stay
	                                          for the rollback) and GiftProductId (0 = not created yet)
	  ShopCatalog.GemPackOrder / CoinPackOrder / AllPackOrder    pack ids left to right (All = the gems, then the coins)
	  ShopCatalog.GemPacks / CoinPacks        the same packs as arrays
	  ShopCatalog.Offers                      CRATES & BOOSTS as an array in the frame's order (D31 gems; D49 no Street
	                                          Paint / Koi crate): { Id, Kind "Crate" | "Consumable", CrateId |
	                                          ConsumableId, ItemId, Count, Gems (the price), PriceText "300", Name, Sub,
	                                          Rarity, Tag, CountText "x5", Random (crates: paid random items, D36),
	                                          Template (Templates.Items), OnSale }
	  ShopCatalog.OfferOrder / offer(id)      the offer ids / one offer (nil when unknown)
	  DealPool entries add PageName ("Golden Carp"), PageSub ("Ink Sniper skin") and GiftProductId (one gift product per
	  rarity tier); Featured adds PageTitle "KOI", PageSubtitle "SKIN BUNDLE", PageIncludes "INCLUDES INK AK \u{2022} INK
	  PISTOL SKINS" (the PLAN §3 copy fix, on the page only: BundleCatalog keeps "TEST BUNDLE") and GiftProductId
	  ShopCatalog.giftProductId(kind, id) -> number      kind "Bundle" | "Deal" | "Pack"; 0 = none (offers: always 0)
	  ShopCatalog.giftable(kind, id, studio) -> boolean  it exists and its gift product does, or `studio` (a Studio
	                                                     server with StudioTestPurchases) tests it; offers: never (D34)
	  ShopCatalog.ofGiftProduct(productId) -> ("Pack", Pack) | ("Deal", tier) | nil      a pack's / a deal tier's gift
	                                                     product (bundle gift products are BundleCatalog's)
	  ShopCatalog.ofProduct(productId) now finds every pack (gem and coin)
	Crates ARE random: a crate offer is a paid random item, so StoreService refuses it ("Restricted") for players whose
	PolicyService says paid random items are restricted (D36).
]]

local BundleCatalog = require(script.Parent.BundleCatalog)
local ConsumableConfig = require(script.Parent.ConsumableConfig) -- (Shop v2) the Quest Reroll offer
local CrateConfig = require(script.Parent.CrateConfig) -- (Shop v2) crate offers: gems = Value / OFFER_GEM_DIVISOR
local ItemCatalog = require(script.Parent.ItemCatalog)

export type Deal = {
	Id: string, -- the deal id (= the skin id)
	Kind: "Skin",
	ItemId: string, -- the gun (its base weapon comes with the skin when the buyer lacks it, as bundles do)
	SkinId: string,
	Name: string, -- the card's name, "CHALK"
	Sub: string, -- the card's sub line, "INK AK SKIN"
	Rarity: string, -- ItemCatalog rarity tier ("Common" .. "Legendary")
	RarityTag: string, -- "COMMON" .. "LEGENDARY"
	Tag: string?, -- the card's corner tag: "EPIC" / "LEGENDARY" for those tiers, else nil
	Item: string?, -- the item picture; nil = the frame's placeholder art (no skin renders exist yet, D28)
	ProductId: number, -- 0 = not created yet
	ListPrice: number, -- Robux (D6 ladder by rarity)
	PriceText: string, -- "R$ 149"
	RefundGems: number, -- gems granted instead when the buyer came to own the skin between the prompt and the receipt
	PageName: string, -- (Shop v2) the page card's name, "Golden Carp"
	PageSub: string, -- (Shop v2) "Ink Sniper skin"
	GiftProductId: number, -- (Shop v2) its rarity tier's gift product (DEAL_GIFT_PRODUCT_IDS); 0 = not created yet
}

export type Pack = {
	Id: string,
	Gems: number, -- gems granted (0 on a coin pack)
	Name: string, -- "1,200 Gems"
	Sub: string, -- the bonus line, "+8% Bonus" ("Currency" on the base pack)
	BonusPercent: number, -- gems per Robux over the base pack's, rounded (0 on the base pack)
	Tag: string?, -- "POPULAR" / "BEST VALUE" (the frame's tags)
	Item: string?, -- nil = the frame's placeholder art (D28)
	ProductId: number,
	ListPrice: number,
	PriceText: string,
	-- (Shop v2, 2026-11-11) the page's fields
	Currency: "Gems" | "Coins", -- what it grants (D45: coin packs are Robux products too)
	Amount: number, -- gems or coins granted
	Coins: number, -- coins granted (0 on a gem pack)
	Rarity: string, -- the card colour (D47): "Rare" (gems) / "Legendary" (coins: they shine, D38)
	Wide: boolean, -- the row's 5th card (Templates.CardWide)
	Pile: string, -- the pile picture, Templates.Piles "Gem1" .. "Gem5" / "Coin1" .. "Coin5"
	PageName: string, -- "1,200 Gems"
	PageSub: string, -- "+8% Bonus" ("Gem Pack" / "Coin Pack" on the base packs)
	PageTag: string?, -- the page's corner tag (Figma 11-11: 3,000 Gems POPULAR, 15,000 Gems BEST VALUE)
	GiftProductId: number, -- 0 = not created yet
}

-- (Shop v2) A CRATES & BOOSTS card, bought with gems (D31).
export type Offer = {
	Id: string,
	Kind: "Crate" | "Consumable",
	CrateId: string?, -- crates (CrateConfig id)
	ConsumableId: string?, -- consumables (ConsumableConfig id)
	ItemId: string, -- the crate / consumable id either way
	Count: number, -- how many one purchase grants
	Gems: number, -- the price in gems
	PriceText: string, -- "300"
	Name: string,
	Sub: string,
	Rarity: string, -- the card colour (D47)
	Tag: string?,
	CountText: string?, -- "x5" (the count splat; nil for one)
	Random: boolean, -- a paid random item (crates): refused where PolicyService restricts them (D36)
	Template: string, -- the item picture, Templates.Items "NeonArcade" / "CosmicVault" / "QuestReroll"
	OnSale: boolean,
}

export type Featured = {
	Key: string, -- "Featured"
	BundleId: string,
	Title: string,
	Subtitle: string,
	Rarity: string,
	RarityTag: string,
	Tags: { string },
	IncludesText: string,
	ListPrice: number,
	PriceText: string,
	OldPrice: number,
	OldPriceText: string,
	DiscountPercent: number,
	DiscountText: string,
	Art: string?, -- nil = the template's picture stays until a render of the bundle exists (D2)
	PageTitle: string, -- (Shop v2) "KOI": the bundle's skins' shared name (else Title)
	PageSubtitle: string, -- (Shop v2) "SKIN BUNDLE"
	PageIncludes: string, -- (Shop v2) "INCLUDES INK AK \u{2022} INK PISTOL SKINS" (the gun names, a bullet between)
	GiftProductId: number, -- (Shop v2) the bundle's gift product (BundleCatalog); 0 = not created yet
}

local DAY = 86400
local DEALS_PER_DAY = 3

------------------------------------------------------------------------------------------------
-- Data the user sets (D6: prices are yours; ids from the Creator Dashboard)
------------------------------------------------------------------------------------------------

-- The FEATURED card: the live bundle and its price ladder (D2, D6: R$ 799, struck from 1,149).
local FEATURED_BUNDLE = "TestBundle"
local FEATURED_PRICE = 799
local FEATURED_OLD_PRICE = 1149

-- Daily deal prices by rarity (D6: skins R$ 149-449).
]=]
if #chunk ~= 12499 or sum(chunk) ~= 1319045492 then return "chunk 1 mismatch " .. #chunk .. " " .. sum(chunk) end
sv.Value = chunk
return "chunk 1/3 ok, holder " .. #sv.Value
