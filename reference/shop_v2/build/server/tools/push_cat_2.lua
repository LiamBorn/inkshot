local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local ss = game:GetService("ServerStorage")
local sv = ss:FindFirstChild('SV2Push')
if sv == nil then sv = Instance.new("StringValue"); sv.Name = 'SV2Push'; sv.Archivable = false; sv.Parent = ss end
local chunk = [=[local DEAL_PRICES: { [string]: number } = {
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
local PACK_PRODUCT_IDS: { [string]: number } = {
	Gems500 = 0,
	Gems1200 = 0,
	Gems3000 = 0,
	Gems6500 = 0, -- (Shop v2)
	Gems15000 = 0,
	Coins5000 = 0,
	Coins12000 = 0,
	Coins30000 = 0,
	Coins65000 = 0,
	Coins150000 = 0,
}
local DEAL_PRODUCT_IDS: { [string]: number } = {
	-- [SkinId] = productId, e.g. InkAK_Chalk = 1234567890
}
-- (Shop v2, D34) Gift products: one per pack, and one per deal rarity tier (every deal of a tier costs the same; the
-- buyer's PendingGift names the deal). 0 = not created yet: live servers hide the gift button, Studio tests it.
local PACK_GIFT_PRODUCT_IDS: { [string]: number } = {
	Gems500 = 0,
	Gems1200 = 0,
	Gems3000 = 0,
	Gems6500 = 0,
	Gems15000 = 0,
	Coins5000 = 0,
	Coins12000 = 0,
	Coins30000 = 0,
	Coins65000 = 0,
	Coins150000 = 0,
}
local DEAL_GIFT_PRODUCT_IDS: { [string]: number } = {
	Common = 0,
	Uncommon = 0,
	Rare = 0,
	Epic = 0,
	Legendary = 0,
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
]=]
if #chunk ~= 12491 or sum(chunk) ~= 3492970705 then return "chunk 2 mismatch " .. #chunk .. " " .. sum(chunk) end
if #sv.Value ~= 12499 then return "holder has " .. #sv.Value .. " bytes, expected 12499 (send the chunks in order)" end
sv.Value = sv.Value .. chunk
return "chunk 2/3 ok, holder " .. #sv.Value
