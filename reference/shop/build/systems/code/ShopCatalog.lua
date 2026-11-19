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
	Nothing on this screen is random: every price buys one known item or gem count (PolicyService not needed here).
	Owner: Shop build, shop-systems (2026-11-04).
]]

local BundleCatalog = require(script.Parent.BundleCatalog)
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
}

export type Pack = {
	Id: string,
	Gems: number,
	Name: string, -- "1,200 Gems"
	Sub: string, -- the bonus line, "+8% Bonus" ("Currency" on the base pack)
	BonusPercent: number, -- gems per Robux over the base pack's, rounded (0 on the base pack)
	Tag: string?, -- "POPULAR" / "BEST VALUE" (the frame's tags)
	Item: string?, -- nil = the frame's placeholder art (D28)
	ProductId: number,
	ListPrice: number,
	PriceText: string,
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
local PACKS: { { Id: string, Gems: number, ListPrice: number, Tag: string? } } = {
	{ Id = "Gems500", Gems = 500, ListPrice = 99, Tag = nil },
	{ Id = "Gems1200", Gems = 1200, ListPrice = 219, Tag = "POPULAR" },
	{ Id = "Gems3000", Gems = 3000, ListPrice = 479, Tag = "BEST VALUE" },
}

-- Developer product ids. 0 / absent = not created yet (SOON live; Studio tests it).
local PACK_PRODUCT_IDS: { [string]: number } = {
	Gems500 = 0,
	Gems1200 = 0,
	Gems3000 = 0,
}
local DEAL_PRODUCT_IDS: { [string]: number } = {
	-- [SkinId] = productId, e.g. InkAK_Chalk = 1234567890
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
local packOrder: { string } = {}
for _, spec in PACKS do
	local bonus = math.floor(((spec.Gems / spec.ListPrice) / (BASE_PACK.Gems / BASE_PACK.ListPrice) - 1) * 100 + 0.5)
	packs[spec.Id] = table.freeze({
		Id = spec.Id,
		Gems = spec.Gems,
		Name = ShopCatalog.formatCount(spec.Gems) .. " Gems",
		Sub = if bonus > 0 then string.format("+%d%% Bonus", bonus) else "Currency",
		BonusPercent = math.max(0, bonus),
		Tag = spec.Tag,
		Item = nil,
		ProductId = PACK_PRODUCT_IDS[spec.Id] or 0,
		ListPrice = spec.ListPrice,
		PriceText = ShopCatalog.priceText(spec.ListPrice),
	} :: Pack)
	table.insert(packOrder, spec.Id)
end
ShopCatalog.Packs = table.freeze(packs)
ShopCatalog.PackOrder = table.freeze(packOrder)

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

-- The pack or deal a developer product sells (0 / unknown: nil).
function ShopCatalog.ofProduct(productId: number): (any, ("Pack" | "Deal")?)
	if type(productId) ~= "number" or productId == 0 then
		return nil, nil
	end
	for _, id in packOrder do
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

return table.freeze(ShopCatalog)
