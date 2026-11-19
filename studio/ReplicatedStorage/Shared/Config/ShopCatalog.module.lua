--!strict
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
	(The 11-05 board) Nothing on that board was random: every price bought one known item or gem count. Shop v2 sells
	crates for gems, which are paid random items: StoreService asks PolicyService first (D36) (audit 2026-11-13, round 5: server_meta#55).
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
local DEAL_PRICES: { [string]: number } = {
	Common = 149,
	Uncommon = 199,
	Rare = 279,
	Epic = 349,
	Legendary = 449,
}

-- The deals' corner tags (the frame's EPIC tag; Legendary skins say so).
local DEAL_TAGS: { [string]: string } = {
	Epic = "EPIC",
	Legendary = "LEGENDARY",
}

-- The currency packs, left to right (D4 gems, D6: 500 R$ 99, 1,200 R$ 219, 3,000 R$ 479; tags as in the frame).
-- (Shop v2, D46) + 6,500 R$ 899 and 15,000 R$ 1,799 (the wide card). Tag = the 11-05 board's tag (the first three are
-- the ShopFinal rollback's PackOrder); PageTag = the FinalShop page's (Figma 11-11).
local PACKS: { { Id: string, Gems: number, ListPrice: number, Tag: string?, PageTag: string? } } = {
	{ Id = "Gems500", Gems = 500, ListPrice = 99, Tag = nil },
	{ Id = "Gems1200", Gems = 1200, ListPrice = 219, Tag = "POPULAR" },
	{ Id = "Gems3000", Gems = 3000, ListPrice = 479, Tag = "BEST VALUE", PageTag = "POPULAR" },
	{ Id = "Gems6500", Gems = 6500, ListPrice = 899, Tag = nil },
	{ Id = "Gems15000", Gems = 15000, ListPrice = 1799, Tag = "BEST VALUE", PageTag = "BEST VALUE" },
}
local BOARD_PACKS = 3 -- the 11-05 board's packs (PackOrder): the first three

-- (Shop v2, D45 / D46) The coin packs, left to right: Robux products, 10 x the gem packs' amounts at the same prices.
local COIN_PACKS: { { Id: string, Coins: number, ListPrice: number, Tag: string? } } = {
	{ Id = "Coins5000", Coins = 5000, ListPrice = 99, Tag = nil },
	{ Id = "Coins12000", Coins = 12000, ListPrice = 219, Tag = nil },
	{ Id = "Coins30000", Coins = 30000, ListPrice = 479, Tag = "POPULAR" },
	{ Id = "Coins65000", Coins = 65000, ListPrice = 899, Tag = nil },
	{ Id = "Coins150000", Coins = 150000, ListPrice = 1799, Tag = "BEST VALUE" },
}

-- (Shop v2, D31 / D49) CRATES & BOOSTS, left to right, bought with gems: a crate costs its CrateConfig Value (coins) /
-- OFFER_GEM_DIVISOR (Neon Arcade 300, Cosmic Vault 600); Quest Reroll x5 costs 250 (D46).
local OFFER_GEM_DIVISOR = 10
local OFFERS: { { [string]: any } } = {
	{ Id = "NeonArcade", Kind = "Crate", ItemId = "NeonArcade", Count = 1, Name = "Neon Arcade Crate", Sub = "Weapon Skin Crate", Rarity = "Uncommon", Template = "NeonArcade" },
	{ Id = "CosmicVault", Kind = "Crate", ItemId = "CosmicVault", Count = 1, Name = "Cosmic Vault Crate", Sub = "Weapon Skin Crate", Rarity = "Epic", Tag = "POPULAR", Template = "CosmicVault" },
	{ Id = "QuestReroll5", Kind = "Consumable", ItemId = "QuestReroll", Count = 5, Gems = 250, Name = "Quest Reroll", Sub = "Swaps a weekly quest", Rarity = "Rare", Tag = "BEST VALUE", Template = "QuestReroll" },
}

-- Developer product ids. 0 / absent = not created yet (SOON live; Studio tests it).
-- (audit 2026-11-13, round 4) filled with the 75 Developer Products created 2026-11-13 (fixed prices, Managed pricing off;
-- reference/audit_cleanup/products/products.tsv): every deal, pack and gift below, and the bundle's two (BundleCatalog).
local PACK_PRODUCT_IDS: { [string]: number } = {
	Gems500 = 3730871956,
	Gems1200 = 3730872071,
	Gems3000 = 3730872128,
	Gems6500 = 3730872159, -- (Shop v2)
	Gems15000 = 3730872374,
	Coins5000 = 3730872437,
	Coins12000 = 3730872478,
	Coins30000 = 3730872521,
	Coins65000 = 3730872568,
	Coins150000 = 3730872630,
}
local DEAL_PRODUCT_IDS: { [string]: number } = {
	-- [SkinId] = productId: one product per deal skin
	InkAK_ButtonBlue = 3730873486,
	InkAK_Chalk = 3730873518,
	InkAK_CometGrey = 3730873578,
	InkAK_DripStripes = 3730874613,
	InkAK_EventHorizon = 3730876795,
	InkAK_HiScore = 3730876857,
	InkAK_KoiPond = 3730876969,
	InkAK_Meteorite = 3730875421,
	InkAK_PixelCamo = 3730874686,
	InkAK_RicePaper = 3730873637,
	InkAK_TidePool = 3730876045,
	InkAK_Wildstyle = 3730877044,
	InkBurstRifle_BrickRed = 3730873720,
	InkBurstRifle_CherryBlossom = 3730874813,
	InkBurstRifle_DragonGate = 3730877150,
	InkBurstRifle_Overclock = 3730877304,
	InkBurstRifle_Scanline = 3730874939,
	InkBurstRifle_Starfield = 3730874987,
	InkBurstRifle_ThrowUp = 3730876466,
	InkPistol_Aurora = 3730875046,
	InkPistol_CabinetBlack = 3730873775,
	InkPistol_HoloChip = 3730875869,
	InkPistol_MoonDust = 3730873864,
	InkPistol_PaperLantern = 3730875099,
	InkPistol_PrimerGrey = 3730873956,
	InkPistol_RiverStone = 3730874033,
	InkPistol_Stencil = 3730875150,
	InkPistol_Supernova = 3730876567,
	InkRPG_GridRunner = 3730875209,
	InkRPG_HazardTape = 3730876190,
	InkRPG_InkWash = 3730874102,
	InkRPG_Satellite = 3730874155,
	InkShotgun_Bamboo = 3730874189,
	InkShotgun_BubbleLetters = 3730876236,
	InkShotgun_GildedComet = 3730876301,
	InkShotgun_JoystickRed = 3730874228,
	InkShotgun_Lotus = 3730876353,
	InkShotgun_NeonTube = 3730876409,
	InkShotgun_NightSky = 3730874270,
	InkShotgun_TrafficCone = 3730874345,
	InkSniper_CheckerTag = 3730875264,
	InkSniper_GoldenCarp = 3730876653,
	InkSniper_Masterpiece = 3730877402,
	InkSniper_Nebula = 3730877500,
	InkSniper_OrbitRings = 3730875321,
	InkSniper_Synthwave = 3730876721,
	InkSniper_Tide = 3730875359,
	InkSniper_TokenGold = 3730874535,
}
-- (Shop v2, D34) Gift products: one per pack, and one per deal rarity tier (every deal of a tier costs the same; the
-- buyer's PendingGift names the deal). 0 = not created yet: live servers hide the gift button, Studio tests it.
local PACK_GIFT_PRODUCT_IDS: { [string]: number } = {
	Gems500 = 3730872689,
	Gems1200 = 3730872752,
	Gems3000 = 3730872847,
	Gems6500 = 3730872877,
	Gems15000 = 3730872924,
	Coins5000 = 3730872960,
	Coins12000 = 3730872996,
	Coins30000 = 3730873027,
	Coins65000 = 3730873080,
	Coins150000 = 3730873124,
}
local DEAL_GIFT_PRODUCT_IDS: { [string]: number } = {
	Common = 3730873164,
	Uncommon = 3730873223,
	Rare = 3730873275,
	Epic = 3730873315,
	Legendary = 3730873375,
}

------------------------------------------------------------------------------------------------
-- Formatting
------------------------------------------------------------------------------------------------

local ShopCatalog = {}

ShopCatalog.StudioTestPurchases = true
ShopCatalog.DealsPerDay = DEALS_PER_DAY
ShopCatalog.DealPrices = table.freeze(table.clone(DEAL_PRICES))
ShopCatalog.Keys = table.freeze({
	Featured = "Featured",
	Deals = table.freeze({ "Deal1", "Deal2", "Deal3" }),
	Packs = table.freeze({ "Pack1", "Pack2", "Pack3" }),
})
ShopCatalog.OfferGemDivisor = OFFER_GEM_DIVISOR -- (Shop v2) crate gems = CrateConfig Value / this
ShopCatalog.GiftKinds = table.freeze({ "Bundle", "Deal", "Pack" }) -- (Shop v2, D34) what can be gifted (not offers)
ShopCatalog.DealGiftProducts = table.freeze(table.clone(DEAL_GIFT_PRODUCT_IDS)) -- (Shop v2) rarity tier -> product

function ShopCatalog.formatCount(n: number): string
	local whole = if n == n and n > -math.huge and n < math.huge then math.floor(n + 0.5) else 0
	local negative = whole < 0
	local digits = tostring(math.abs(whole))
	local formatted = digits
	while true do
		local grouped, count = string.gsub(formatted, "^(%d+)(%d%d%d)", "%1,%2")
		formatted = grouped
		if count == 0 then
			break
		end
	end
	return if negative then "-" .. formatted else formatted
end

function ShopCatalog.priceText(robux: number): string
	return "R$ " .. ShopCatalog.formatCount(robux)
end

-- "2D 14H" (a day or more), "5H 12M" (under a day), "12M" (under an hour; the last minute reads "1M"), "0M" at 0.
function ShopCatalog.shortTime(seconds: number): string
	local s = if seconds == seconds and seconds > 0 then math.floor(math.min(seconds, 999 * DAY)) else 0
	local days = s // DAY
	local hours = (s % DAY) // 3600
	local minutes = (s % 3600) // 60
	if days > 0 then
		return string.format("%dD %02dH", days, hours)
	elseif hours > 0 then
		return string.format("%dH %02dM", hours, minutes)
	elseif s > 0 then
		return string.format("%dM", math.max(1, minutes))
	end
	return "0M"
end

------------------------------------------------------------------------------------------------
-- The UTC day
------------------------------------------------------------------------------------------------

function ShopCatalog.dayIndex(unix: number): number
	return math.floor(unix / DAY)
end

function ShopCatalog.resetsAt(unix: number): number
	return (ShopCatalog.dayIndex(unix) + 1) * DAY
end

function ShopCatalog.secondsToReset(unix: number): number
	return ShopCatalog.resetsAt(unix) - unix
end

function ShopCatalog.refreshText(unix: number): string
	return "REFRESH IN " .. ShopCatalog.shortTime(ShopCatalog.secondsToReset(unix))
end

------------------------------------------------------------------------------------------------
-- The pool
------------------------------------------------------------------------------------------------

local function upper(text: string): string
	return string.upper(text)
end

-- Gems one Robux buys in the base pack (the refund rate of a deal owned meanwhile).
local BASE_PACK = PACKS[1]
local function gemsFor(robux: number): number
	return math.floor(robux * BASE_PACK.Gems / BASE_PACK.ListPrice)
end

local dealPool: { [string]: Deal } = {}
local dealOrder: { string } = {}
for skinId, skin in (ItemCatalog :: any).Skins do
	local base = ItemCatalog.Items[skin.ItemId]
	local usable = base ~= nil and not base.Hidden and not base.DevOnly and not base.Placeholder
	-- bundle-only premium skins are sold in their bundle (the Featured), never as a deal
	if usable and skin.Premium ~= true and skin.BundleId == nil and DEAL_PRICES[skin.Rarity] ~= nil then
		local price = DEAL_PRICES[skin.Rarity]
		dealPool[skinId] = table.freeze({
			Id = skinId,
			Kind = "Skin",
			ItemId = skin.ItemId,
			SkinId = skinId,
			Name = upper(skin.DisplayName),
			Sub = upper(base.DisplayName) .. " SKIN",
			Rarity = skin.Rarity,
			RarityTag = upper(skin.Rarity),
			Tag = DEAL_TAGS[skin.Rarity],
			Item = nil,
			ProductId = DEAL_PRODUCT_IDS[skinId] or 0,
			ListPrice = price,
			PriceText = ShopCatalog.priceText(price),
			RefundGems = gemsFor(price),
			PageName = skin.DisplayName, -- (Shop v2) the page's copy: "Golden Carp", "Ink Sniper skin"
			PageSub = base.DisplayName .. " skin",
			GiftProductId = DEAL_GIFT_PRODUCT_IDS[skin.Rarity] or 0,
		} :: Deal)
		table.insert(dealOrder, skinId)
	end
end
table.sort(dealOrder)

ShopCatalog.DealPool = table.freeze(dealPool)
ShopCatalog.DealOrder = table.freeze(dealOrder)
-- Days until every deal has come back once (3 a day, each once per cycle).
ShopCatalog.DaysPerCycle = #dealOrder // DEALS_PER_DAY

local packs: { [string]: Pack } = {}
local packOrder: { string } = {} -- the 11-05 board's three (the rollback reads exactly these)
local gemPackOrder: { string } = {} -- (Shop v2) the page's rows
local coinPackOrder: { string } = {}
local allPackOrder: { string } = {}

-- One pack: `amount` of `currency` for `price` Robux, its bonus line from its rate over the row's base pack (the first).
-- The 11-05 fields keep their 11-05 values; the page's copy is in PageName / PageSub / PageTag.
local function packRow(
	id: string,
	currency: "Gems" | "Coins",
	amount: number,
	price: number,
	base: { amount: number, price: number },
	tag: string?,
	pageTag: string?,
	index: number,
	count: number
): Pack
	local bonus = math.floor(((amount / price) / (base.amount / base.price) - 1) * 100 + 0.5)
	local bonusText = if bonus > 0 then string.format("+%d%% Bonus", bonus) else nil
	local name = ShopCatalog.formatCount(amount) .. (if currency == "Coins" then " Coins" else " Gems")
	return table.freeze({
		Id = id,
		Gems = if currency == "Gems" then amount else 0,
		Name = name,
		Sub = bonusText or (if currency == "Coins" then "Coin Pack" else "Currency"),
		BonusPercent = math.max(0, bonus),
		Tag = tag,
		Item = nil,
		ProductId = PACK_PRODUCT_IDS[id] or 0,
		ListPrice = price,
		PriceText = ShopCatalog.priceText(price),
		Currency = currency,
		Amount = amount,
		Coins = if currency == "Coins" then amount else 0,
		Rarity = if currency == "Coins" then "Legendary" else "Rare",
		Wide = index == count,
		Pile = (if currency == "Coins" then "Coin" else "Gem") .. tostring(index),
		PageName = name,
		PageSub = bonusText or (if currency == "Coins" then "Coin Pack" else "Gem Pack"),
		PageTag = pageTag,
		GiftProductId = PACK_GIFT_PRODUCT_IDS[id] or 0,
	} :: Pack)
end

for index, spec in PACKS do
	packs[spec.Id] = packRow(spec.Id, "Gems", spec.Gems, spec.ListPrice, { amount = BASE_PACK.Gems, price = BASE_PACK.ListPrice }, spec.Tag, spec.PageTag, index, #PACKS)
	if index <= BOARD_PACKS then
		table.insert(packOrder, spec.Id)
	end
	table.insert(gemPackOrder, spec.Id)
	table.insert(allPackOrder, spec.Id)
end
local BASE_COINS = COIN_PACKS[1]
for index, spec in COIN_PACKS do
	packs[spec.Id] = packRow(spec.Id, "Coins", spec.Coins, spec.ListPrice, { amount = BASE_COINS.Coins, price = BASE_COINS.ListPrice }, spec.Tag, spec.Tag, index, #COIN_PACKS)
	table.insert(coinPackOrder, spec.Id)
	table.insert(allPackOrder, spec.Id)
end
ShopCatalog.Packs = table.freeze(packs)
ShopCatalog.PackOrder = table.freeze(packOrder)
ShopCatalog.GemPackOrder = table.freeze(gemPackOrder)
ShopCatalog.CoinPackOrder = table.freeze(coinPackOrder)
ShopCatalog.AllPackOrder = table.freeze(allPackOrder)
local function packList(order: { string }): { Pack }
	local list: { Pack } = {}
	for _, id in order do
		table.insert(list, packs[id])
	end
	return table.freeze(list)
end
ShopCatalog.GemPacks = packList(gemPackOrder)
ShopCatalog.CoinPacks = packList(coinPackOrder)

------------------------------------------------------------------------------------------------
-- (Shop v2) CRATES & BOOSTS: offers bought with gems (D31, D36, D49)
------------------------------------------------------------------------------------------------

local offers: { [string]: Offer } = {}
local offerList: { Offer } = {}
local offerOrder: { string } = {}
for _, spec in OFFERS do
	local crate = if spec.Kind == "Crate" then CrateConfig.ById[spec.ItemId] else nil
	local item = if spec.Kind == "Consumable" then (ConsumableConfig.Items :: any)[spec.ItemId] else nil
	if crate == nil and item == nil then
		continue -- not in this place's configs: the card stays hidden rather than sell nothing
	end
	local gems: number = if crate ~= nil then math.floor(crate.Value / OFFER_GEM_DIVISOR) else spec.Gems
	local offer: Offer = table.freeze({
		Id = spec.Id,
		Kind = spec.Kind,
		CrateId = if crate ~= nil then spec.ItemId else nil,
		ConsumableId = if item ~= nil then spec.ItemId else nil,
		ItemId = spec.ItemId,
		Count = spec.Count,
		Gems = gems,
		PriceText = ShopCatalog.formatCount(gems),
		Name = spec.Name,
		Sub = spec.Sub,
		Rarity = spec.Rarity,
		Tag = spec.Tag,
		CountText = if spec.Count > 1 then "x" .. tostring(spec.Count) else nil,
		Random = crate ~= nil,
		Template = spec.Template,
		OnSale = true,
	} :: Offer)
	offers[spec.Id] = offer
	table.insert(offerList, offer)
	table.insert(offerOrder, spec.Id)
end
ShopCatalog.Offers = table.freeze(offerList)
ShopCatalog.OfferOrder = table.freeze(offerOrder)

------------------------------------------------------------------------------------------------
-- (Shop v2) The page's sections and keys (CONTRACT §5.1)
------------------------------------------------------------------------------------------------

local function keys(prefix: string, count: number): { string }
	local list: { string } = {}
	for index = 1, count do
		table.insert(list, prefix .. tostring(index))
	end
	return table.freeze(list)
end

ShopCatalog.PageKeys = table.freeze({
	Featured = "Featured",
	Deals = keys("Deal", DEALS_PER_DAY),
	Offers = keys("Offer", #offerOrder),
	GemPacks = keys("GemPack", #gemPackOrder),
	CoinPacks = keys("CoinPack", #coinPackOrder),
})
ShopCatalog.Sections = table.freeze({
	table.freeze({ Id = "Deals", Title = "DAILY DEALS", Frame = "DailyDeals", Kind = "Deal", Keys = ShopCatalog.PageKeys.Deals }),
	table.freeze({ Id = "Offers", Title = "CRATES & BOOSTS", Frame = "CratesBoosts", Kind = "Offer", Keys = ShopCatalog.PageKeys.Offers }),
	table.freeze({ Id = "GemPacks", Title = "GEM PACKS", Frame = "GemPacks", Kind = "GemPack", Keys = ShopCatalog.PageKeys.GemPacks }),
	table.freeze({ Id = "CoinPacks", Title = "COIN PACKS", Frame = "CoinPacks", Kind = "CoinPack", Keys = ShopCatalog.PageKeys.CoinPacks }),
})

------------------------------------------------------------------------------------------------
-- The Featured bundle
------------------------------------------------------------------------------------------------

local RARITY_ORDER = { "Common", "Uncommon", "Rare", "Epic", "Legendary" }

local function featured(): Featured
	local bundle = BundleCatalog.get(FEATURED_BUNDLE)
	local skins: { [string]: any } = (ItemCatalog :: any).Skins
	local best = 1
	local skinCount = 0
	local names: { [string]: boolean } = {}
	local nameCount = 0
	local lastName = ""
	local weapons: { [string]: boolean } = {}
	local weaponCount = 0
	local gunNames: { string } = {} -- (Shop v2) the page's "INCLUDES INK AK • INK PISTOL SKINS", in bundle order
	local gunSeen: { [string]: boolean } = {}
	for _, item in (if bundle ~= nil then bundle.Items else {}) do
		local skin = skins[item.SkinId]
		skinCount += 1
		if skin ~= nil then
			best = math.max(best, table.find(RARITY_ORDER, skin.Rarity) or 1)
			if not names[skin.DisplayName] then
				names[skin.DisplayName] = true
				nameCount += 1
				lastName = skin.DisplayName
			end
		end
		local gun = ItemCatalog.Items[item.ItemId]
		if gun ~= nil and not gunSeen[item.ItemId] then
			gunSeen[item.ItemId] = true
			table.insert(gunNames, upper(gun.DisplayName))
		end
		local base = ItemCatalog.Items[item.ItemId]
		-- a gun nobody starts with comes in the bundle too (StoreService grants a missing base weapon, S11)
		if base ~= nil and not base.StartOwned and not weapons[item.ItemId] then
			weapons[item.ItemId] = true
			weaponCount += 1
		end
	end
	local parts: { string } = {}
	if weaponCount > 0 then
		table.insert(parts, string.format("%d %s", weaponCount, if weaponCount == 1 then "WEAPON" else "WEAPONS"))
	end
	table.insert(parts, string.format("%d %s", skinCount, if skinCount == 1 then "WEAPON SKIN" else "WEAPON SKINS"))
	local rarity = RARITY_ORDER[best]
	local discount = math.floor((1 - FEATURED_PRICE / FEATURED_OLD_PRICE) * 100 + 0.5)
	return table.freeze({
		Key = "Featured",
		BundleId = FEATURED_BUNDLE,
		Title = if bundle ~= nil then upper(bundle.DisplayName) else FEATURED_BUNDLE,
		Subtitle = if nameCount == 1 then upper(lastName) .. " SKIN BUNDLE" else "SKIN BUNDLE",
		Rarity = rarity,
		RarityTag = upper(rarity),
		Tags = table.freeze({ "FEATURED", upper(rarity) }),
		IncludesText = "INCLUDES " .. table.concat(parts, " + "),
		ListPrice = FEATURED_PRICE,
		PriceText = ShopCatalog.priceText(FEATURED_PRICE),
		OldPrice = FEATURED_OLD_PRICE,
		OldPriceText = ShopCatalog.formatCount(FEATURED_OLD_PRICE),
		DiscountPercent = discount,
		DiscountText = string.format("-%d%%", discount),
		Art = nil,
		-- (Shop v2) the page's copy (PLAN §3: "KOI" / "SKIN BUNDLE"; BundleCatalog keeps its name, several specs read it)
		PageTitle = if nameCount == 1 then upper(lastName) elseif bundle ~= nil then upper(bundle.DisplayName) else FEATURED_BUNDLE,
		PageSubtitle = "SKIN BUNDLE",
		PageIncludes = "INCLUDES " .. table.concat(gunNames, " \u{2022} ") .. (if skinCount == 1 then " SKIN" else " SKINS"),
		GiftProductId = if bundle ~= nil then bundle.GiftProductId else 0,
	} :: Featured)
end

ShopCatalog.Featured = featured()

function ShopCatalog.featuredBundle(): BundleCatalog.Bundle?
	return BundleCatalog.get(ShopCatalog.Featured.BundleId)
end

-- "ENDS IN 2D 14H" while the Featured bundle is on sale at `unix`, else "".
function ShopCatalog.endsText(unix: number): string
	local bundle = ShopCatalog.featuredBundle()
	if bundle == nil or not BundleCatalog.isOnSale(bundle, unix) then
		return ""
	end
	return "ENDS IN " .. ShopCatalog.shortTime(BundleCatalog.secondsLeft(bundle, unix))
end

------------------------------------------------------------------------------------------------
-- The daily rotation (D3: 3 a day, the same for everyone, new at 00:00 UTC)
------------------------------------------------------------------------------------------------

local MODULUS = 2147483647 -- the Park-Miller generator: state * 48271 stays below 2^47, exact in a double
local MULTIPLIER = 48271

-- The base order shuffled for one cycle (Fisher-Yates on a seed made from the cycle number).
local function shuffled(cycle: number): { string }
	local list = table.clone(dealOrder)
	local state = (cycle * 2654435761 + 1013904223) % MODULUS
	if state == 0 then
		state = 1
	end
	for _ = 1, 3 do
		state = (state * MULTIPLIER) % MODULUS
	end
	for i = #list, 2, -1 do
		state = (state * MULTIPLIER) % MODULUS
		local j = 1 + state % i
		list[i], list[j] = list[j], list[i]
	end
	return list
end

--[[
	One cycle's order: day k of the cycle sells entries 3k+1..3k+3, so no deal repeats inside a cycle. Its first day also
	avoids the previous cycle's last day: a clash is swapped with the first middle entry that is not one of those (the
	last day's entries are never moved, so the next cycle sees the same last day the previous one had).
]]
local function cycleOrder(cycle: number): { string }
	local list = shuffled(cycle)
	local used = ShopCatalog.DaysPerCycle * DEALS_PER_DAY
	if used >= 3 * DEALS_PER_DAY then
		local before = shuffled(cycle - 1)
		local last: { [string]: boolean } = {}
		for index = used - DEALS_PER_DAY + 1, used do
			last[before[index]] = true
		end
		local probe = DEALS_PER_DAY + 1
		for index = 1, DEALS_PER_DAY do
			if last[list[index]] then
				while probe <= used - DEALS_PER_DAY and last[list[probe]] do
					probe += 1
				end
				if probe <= used - DEALS_PER_DAY then
					list[index], list[probe] = list[probe], list[index]
					probe += 1
				end
			end
		end
	end
	return list
end

function ShopCatalog.dealsFor(day: number): { string }
	local perCycle = ShopCatalog.DaysPerCycle
	if perCycle <= 0 then
		return table.clone(dealOrder) -- fewer than 3 deals: all of them, every day
	end
	local whole = math.floor(day)
	local cycle = whole // perCycle
	local position = whole - cycle * perCycle
	local list = cycleOrder(cycle)
	local picks: { string } = {}
	for index = position * DEALS_PER_DAY + 1, position * DEALS_PER_DAY + DEALS_PER_DAY do
		table.insert(picks, list[index])
	end
	return picks
end

function ShopCatalog.dealsAt(unix: number): { string }
	return ShopCatalog.dealsFor(ShopCatalog.dayIndex(unix))
end

function ShopCatalog.isDealOn(dealId: string, unix: number): boolean
	return table.find(ShopCatalog.dealsAt(unix), dealId) ~= nil
end

------------------------------------------------------------------------------------------------
-- Lookups
------------------------------------------------------------------------------------------------

function ShopCatalog.deal(id: string?): Deal?
	if type(id) ~= "string" then
		return nil
	end
	return dealPool[id]
end

function ShopCatalog.pack(id: string?): Pack?
	if type(id) ~= "string" then
		return nil
	end
	return packs[id]
end

-- (Shop v2) A CRATES & BOOSTS offer, or nil.
function ShopCatalog.offer(id: string?): Offer?
	if type(id) ~= "string" then
		return nil
	end
	return offers[id]
end

-- The pack or deal a developer product sells (0 / unknown: nil). (Shop v2) Every pack: gems and coins.
function ShopCatalog.ofProduct(productId: number): (any, ("Pack" | "Deal")?)
	if type(productId) ~= "number" or productId == 0 then
		return nil, nil
	end
	for _, id in allPackOrder do
		if packs[id].ProductId == productId then
			return packs[id], "Pack"
		end
	end
	for _, id in dealOrder do
		if dealPool[id].ProductId == productId then
			return dealPool[id], "Deal"
		end
	end
	return nil, nil
end

-- A product that is not created yet and that Studio may test (StudioTestPurchases; servers pass RunService:IsStudio()).
function ShopCatalog.studioTest(productId: number, isStudio: boolean): boolean
	return productId == 0 and isStudio and ShopCatalog.StudioTestPurchases == true
end

-- The price can be pressed: the product exists, or Studio may test it.
function ShopCatalog.canBuy(productId: number, isStudio: boolean): boolean
	return productId ~= 0 or ShopCatalog.studioTest(productId, isStudio)
end

------------------------------------------------------------------------------------------------
-- (Shop v2) Gifts (D34): bundles, deals and packs; offers are never gifted in this build
------------------------------------------------------------------------------------------------

-- The gift product of a bundle / deal / pack (0 = not created yet, or not giftable).
function ShopCatalog.giftProductId(kind: string?, id: string?): number
	if kind == "Bundle" then
		local bundle = if type(id) == "string" then BundleCatalog.get(id) else nil
		return if bundle ~= nil then bundle.GiftProductId else 0
	elseif kind == "Deal" then
		local deal = ShopCatalog.deal(id)
		return if deal ~= nil then deal.GiftProductId else 0
	elseif kind == "Pack" then
		local pack = ShopCatalog.pack(id)
		return if pack ~= nil then pack.GiftProductId else 0
	end
	return 0
end

-- Whether the gift button can show: the item exists and its gift product does, or `studio` (a Studio server with
-- StudioTestPurchases; the client passes StoreCatalog.StudioTest) tests a gift product that is still 0. The server
-- checks the rest (on sale, the recipient, ownership).
function ShopCatalog.giftable(kind: string?, id: string?, studio: boolean?): boolean
	local exists = (kind == "Bundle" and type(id) == "string" and BundleCatalog.get(id) ~= nil)
		or (kind == "Deal" and ShopCatalog.deal(id) ~= nil)
		or (kind == "Pack" and ShopCatalog.pack(id) ~= nil)
	if not exists then
		return false
	end
	return ShopCatalog.giftProductId(kind, id) ~= 0 or (studio == true and ShopCatalog.StudioTestPurchases == true)
end

-- What a gift product sells: ("Pack", the pack) or ("Deal", the rarity tier: the buyer's PendingGift names the deal).
-- 0 / unknown: nil. Bundle gift products are BundleCatalog's (BundleCatalog.ofProduct).
function ShopCatalog.ofGiftProduct(productId: number): (("Pack" | "Deal")?, any)
	if type(productId) ~= "number" or productId == 0 then
		return nil, nil
	end
	for _, id in allPackOrder do
		if packs[id].GiftProductId == productId then
			return "Pack", packs[id]
		end
	end
	for _, tier in RARITY_ORDER do
		if DEAL_GIFT_PRODUCT_IDS[tier] == productId then
			return "Deal", tier
		end
	end
	return nil, nil
end

return table.freeze(ShopCatalog)
