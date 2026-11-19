local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local ss = game:GetService("ServerStorage")
local sv = ss:FindFirstChild('SV2Push')
if sv == nil then sv = Instance.new("StringValue"); sv.Name = 'SV2Push'; sv.Archivable = false; sv.Parent = ss end
local chunk = [=[		OnSale = true,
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
]=]
if #chunk ~= 11721 or sum(chunk) ~= 808729804 then return "chunk 3 mismatch " .. #chunk .. " " .. sum(chunk) end
if #sv.Value ~= 24990 then return "holder has " .. #sv.Value .. " bytes, expected 24990 (send the chunks in order)" end
sv.Value = sv.Value .. chunk
return "chunk 3/3 ok, holder " .. #sv.Value
