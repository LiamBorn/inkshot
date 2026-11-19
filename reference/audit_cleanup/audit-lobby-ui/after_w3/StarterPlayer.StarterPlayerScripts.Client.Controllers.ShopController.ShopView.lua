--!strict
--[[
	ShopController.ShopView — the FinalShop's data, pure (Shop build, session shop-controller, 2026-11-04;
	reference/shop/build/CONTRACT.md §4.6, §5.2, PLAN.md §4, D6, D9, D10, D18). User request 2026-11-04: "Look at the
	entire plan and implement it into Studio ... Make sure all the features that are from the plan are working with Studio".

	Builds the ShopView the binder draws (ShopFinal:SetShop, CONTRACT §5.2) from
	  * ShopCatalog (shop-systems: Featured, DealPool, Packs, dealsFor, dayIndex, secondsToReset, shortTime,
	    StudioTestPurchases); missing -> ShopView.Fallback (today's bundle, three SOON deals, the plan's packs),
	  * BundleCatalog (the Featured bundle: its name, items, product id, EndsAt),
	  * the server's StoreCatalog Notify (ShopView.readStore: Bundles / Deals / Packs entries { PriceRobux?, OnSale?, Owned?,
	    Purchasable? }),
	  * the profile (LobbyController:GetData(): Coins, Gems, Owned skins),
	  * the controller's state (the open prompt's key -> "Wait", skins owned since the last sync, the badge).
	Price states (PriceView.State): "Owned" (✓ OWNED, D9; packs never) > "Soon" (no store, not on sale, or product id 0 on a
	live server: D10) > "Wait" (this key's prompt is open) > "Buy" ("R$ 799": the store's PriceRobux, else the catalog's
	ListPrice). Studio with ShopCatalog.StudioTestPurchases and product id 0: "Buy" with the ListPrice text, Test = true
	(the Studio stand-in prompt, then the server's StoreSimulate path; CONTRACT §6).
	Keys (CONTRACT §5.1): "Featured", "Deal1".."Deal3", "Pack1".."Pack3" (left to right on the board).

	  ShopView.build(input) -> (View, { [key]: Target })    the view + what each key buys / inspects
	  ShopView.readStore(data) -> Store                      a StoreCatalog Notify's Data
	  ShopView.readResult(data) -> Result                    a StoreResult Notify's Data
	  ShopView.matches(target, result) -> boolean            the result answers this key's open purchase
	  ShopView.phaseOf(result) -> Phase                      "Granted" | "Cancelled" | "Failed" | "Soon"
	  ShopView.reasonText(reason?) -> string?                the notice line of a refusal (nil: none, e.g. Cancelled)
	  ShopView.dealsOf(targets) / ShopView.badge(deals, day, last?) -> number   D18: today's deals new since the last
	                                                        visit, not owned
	  ShopView.seenDay(seen) -> number?  ShopView.seenKey(day) -> "Shop:20761"  ShopView.lastVisit(catalog, seenDay?,
	                                                        session?) -> Visit?   D18's visit kept in the profile's Seen
	  ShopView.dayIndex / secondsToReset / shortTime(catalog, ...)   ShopCatalog's, else the same maths here
	  ShopView.robux(n) -> "R$ 1,149"   ShopView.groups(n) -> "1,149"
	Nothing here touches instances, services or the network.
	Owner: Shop build, shop-controller (reference/shop/build/controller/CHANGES.md).
]]

export type PriceState = "Buy" | "Owned" | "Soon" | "Wait"
export type PriceView = { Text: string, State: PriceState, Robux: number?, Test: boolean }
export type Phase = "Granted" | "Cancelled" | "Failed" | "Soon"

export type StoreEntry = { PriceRobux: number?, OnSale: boolean?, Owned: boolean?, Purchasable: boolean? }
export type Store = {
	Known: boolean,
	Bundles: { [string]: StoreEntry },
	Deals: { [string]: StoreEntry },
	Packs: { [string]: StoreEntry },
	StudioTest: boolean?, -- the server takes id-0 test purchases (Studio); nil = not said
	Day: number?, -- the server's UTC day
	-- Shop v2 (2026-11-11, additive)
	Offers: { [string]: StoreEntry }?, -- the gem offers (OnSale)
	Policy: { PaidRandomItemsRestricted: boolean? }?, -- D36 PolicyService (nil = not said yet: crates stay hidden)
}

export type Result = {
	Ok: boolean,
	Reason: string?,
	Kind: string?, -- "Buy" | "Deal" | "Pack" (or today's Action "Buy" | "Gift")
	Action: string?,
	BundleId: string?,
	DealId: string?,
	PackId: string?,
	Gems: number?, -- a pack's gems granted, or a deal's refund (Reason "Refunded")
	Balance: number?, -- the gem total after it
	Simulated: boolean, -- the Studio test path granted it
	-- Shop v2 (2026-11-11, additive; reference/shop_v2/build/CONTRACT.md §4.7)
	OfferId: string?, -- a gem offer (Kind "Offer"): Gems is then negative (spent)
	Need: number?, -- "NotEnough": the gems missing
	Coins: number?, -- a coin pack's coins granted
	CoinBalance: number?, -- the coin total after it
	Granted: { [string]: any }?, -- a gem offer's grant { Kind = "Crate" | "Consumable", Id, Count }
	RecipientUserId: number?, -- a gift's recipient
	RecipientName: string?,
}

export type Target = {
	Key: string,
	Kind: "Featured" | "Deal" | "Pack",
	Id: string, -- the bundle id (Featured), the DealId, the PackId
	Name: string,
	Request: { [string]: any }, -- RequestStorePurchase's payload
	ProductId: number,
	BundleId: string?, -- a bundle (the Featured, or a deal that is a bundle)
	ItemId: string?, -- a deal that is one skin
	SkinId: string?,
	Gems: number?, -- a pack
	OwnKey: string, -- the controller's "owned since the last sync" mark
	Placeholder: boolean, -- a SOON stand-in for a missing deal (never bought, never counted by the badge)
	Price: PriceView,
	Inspect: { [string]: any }?, -- LobbyController:OpenShowroom's request (nil: nothing to inspect, e.g. packs)
}

export type Input = {
	Catalog: any?, -- ShopCatalog (nil -> ShopView.Fallback)
	Bundles: any?, -- BundleCatalog
	Store: Store?,
	Data: any?, -- LobbyData (Coins, Gems, Owned, Source)
	Now: number, -- unix seconds (server-synced), FakeDay's offset already added
	Studio: boolean,
	Ready: boolean, -- RequestStorePurchase exists
	Pending: string?, -- the key whose prompt is open
	Owned: { [string]: boolean }?, -- OwnKeys owned since the last sync (a grant's StoreResult came first)
	Badge: number?,
	GemsShown: number?, -- the gems counter (the profile's + a just-granted pack until the profile catches up)
}

local DAY = 86400

local ShopView = {}

ShopView.Keys = table.freeze({ "Featured", "Deal1", "Deal2", "Deal3", "Pack1", "Pack2", "Pack3" })
ShopView.OwnedText = "✓ OWNED"
ShopView.SoonText = "SOON"
ShopView.NoPriceText = "R$ —"
ShopView.RefreshPrefix = "REFRESH IN "
ShopView.EndsPrefix = "ENDS IN "
ShopView.SeenPrefix = "Shop:" -- (D18) the profile's Seen key of the last Shop visit: "Shop:<UTC day>" (RequestMarkSeen)

-- A StoreResult reason -> the notice line (the binder's Toast). nil = no line (a cancel says enough by itself).
local REASONS: { [string]: string } = {
	Failed = "Purchase didn't go through, you weren't charged",
	Busy = "Please wait a moment",
	RateLimited = "Please wait a moment",
	NotLoaded = "Your profile is still loading",
	UnknownBundle = "This isn't available",
	UnknownDeal = "This deal isn't available",
	UnknownPack = "This pack isn't available",
	Unavailable = "The store isn't available right now",
	NotOnSale = "This isn't on sale right now",
	AlreadyOwned = "You already own this",
	NoProduct = "This can't be bought yet",
	TryAgain = "Something went wrong - try again",
	UpdateFailed = "Something went wrong - try again",
	PromptFailed = "The purchase window didn't open - try again",
	Timeout = "No answer from the store - try again",
	Processing = "Your purchase is still being processed - it will arrive shortly",
	NotInLobby = "The Shop is open in the lobby",
	NotToday = "That deal has ended - here are today's",
	Open = "Finish the purchase that's open first",
	Refunded = "You owned it already - your gems are back",
}
ShopView.Reasons = table.freeze(REASONS)

local function str(value: any): string?
	return if type(value) == "string" and value ~= "" then value else nil
end

local function num(value: any): number?
	return if type(value) == "number" and value == value and math.abs(value) ~= math.huge then value else nil
end

-- "1149" -> "1,149"
function ShopView.groups(value: number): string
	local whole = tostring(math.floor(math.max(0, value) + 0.5))
	local formatted = whole
	while true do
		local nextText, count = string.gsub(formatted, "^(%d+)(%d%d%d)", "%1,%2")
		formatted = nextText
		if count == 0 then
			break
		end
	end
	return formatted
end

function ShopView.robux(value: number?): string
	local n = num(value)
	if n == nil then
		return ShopView.NoPriceText
	end
	return "R$ " .. ShopView.groups(n)
end

-- ShopCatalog's day maths when it has them (the server uses the same module), else the UTC day here.
function ShopView.dayIndex(catalog: any, unix: number): number
	if type(catalog) == "table" and type(catalog.dayIndex) == "function" then
		local ok, value = pcall(catalog.dayIndex, unix)
		if ok and num(value) ~= nil then
			return value
		end
	end
	return unix // DAY
end

function ShopView.secondsToReset(catalog: any, unix: number): number
	if type(catalog) == "table" and type(catalog.secondsToReset) == "function" then
		local ok, value = pcall(catalog.secondsToReset, unix)
		if ok and num(value) ~= nil then
			return math.max(0, value)
		end
	end
	return DAY - (math.floor(unix) % DAY)
end

-- "2D 14H" (a day or more), "5H 12M" (under a day), "12M" (under an hour; the last minute reads "1M"), "0M" at 0
-- (CONTRACT §4.7): ShopCatalog.shortTime when it exists, else the same rule here.
function ShopView.shortTime(catalog: any, seconds: number): string
	if type(catalog) == "table" and type(catalog.shortTime) == "function" then
		local ok, value = pcall(catalog.shortTime, seconds)
		if ok and type(value) == "string" then
			return value
		end
	end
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

-- A ShopCatalog text function of `unix` (refreshText / endsText), nil when it has none.
local function catalogText(catalog: any, name: string, unix: number): string?
	if type(catalog) ~= "table" or type(catalog[name]) ~= "function" then
		return nil
	end
	local ok, value = pcall(catalog[name], unix)
	return if ok and type(value) == "string" then value else nil
end

------------------------------------------------------------------------------------------------
-- The catalog, read tolerantly (shop-systems' ShopCatalog; maps or arrays)
------------------------------------------------------------------------------------------------

-- Until shop-systems' ShopCatalog is in the place: today's bundle as the Featured, three SOON deals and the plan's packs
-- (D4, D6 ladder), every product id 0 (SOON on a live server).
ShopView.Fallback = table.freeze({
	Fallback = true,
	Featured = table.freeze({
		BundleId = "TestBundle",
		OldPriceText = "1,149",
		DiscountText = "-30%",
		IncludesText = "INCLUDES 2 WEAPON SKINS",
		ListPrice = 799,
	}),
	DealPool = table.freeze({}),
	Packs = table.freeze({
		table.freeze({ Id = "Gems500", Gems = 500, Sub = "Currency", ProductId = 0, ListPrice = 99 }),
		table.freeze({ Id = "Gems1200", Gems = 1200, Sub = "+20% bonus", Tag = "POPULAR", ProductId = 0, ListPrice = 219 }),
		table.freeze({ Id = "Gems3000", Gems = 3000, Sub = "+50% bonus", Tag = "BEST VALUE", ProductId = 0, ListPrice = 479 }),
	}),
	StudioTestPurchases = false,
})

local function bundleOf(bundles: any, id: string?): any
	if id == nil or type(bundles) ~= "table" then
		return nil
	end
	if type(bundles.get) == "function" then
		local ok, bundle = pcall(bundles.get, id)
		if ok and type(bundle) == "table" then
			return bundle
		end
	end
	local map = bundles.Bundles
	return if type(map) == "table" and type(map[id]) == "table" then map[id] else nil
end

local function rawDeal(catalog: any, id: string): any
	if type(catalog.deal) == "function" then
		local ok, entry = pcall(catalog.deal, id)
		if ok and type(entry) == "table" then
			return entry
		end
	end
	local pool = catalog.DealPool
	if type(pool) ~= "table" then
		return nil
	end
	if type(pool[id]) == "table" then
		return pool[id]
	end
	for _, entry in ipairs(pool) do
		if type(entry) == "table" and entry.Id == id then
			return entry
		end
	end
	return nil
end

export type Deal = {
	Id: string,
	Name: string,
	Sub: string,
	Tag: string?,
	Rarity: string?, -- "UNCOMMON" (ShopCatalog RarityTag)
	Item: string?,
	ProductId: number,
	ListPrice: number?,
	ItemId: string?,
	SkinId: string?,
	BundleId: string?,
	Placeholder: boolean,
}

function ShopView.deal(catalog: any, id: string): Deal?
	local raw = if type(catalog) == "table" then rawDeal(catalog, id) else nil
	if raw == nil then
		return nil
	end
	return {
		Id = id,
		Name = str(raw.Name) or str(raw.DisplayName) or str(raw.Title) or id,
		Sub = str(raw.Sub) or str(raw.SubLine) or str(raw.Subtitle) or "WEAPON SKIN",
		Tag = str(raw.Tag),
		Rarity = str(raw.RarityTag) or (if str(raw.Rarity) ~= nil then string.upper(raw.Rarity) else nil),
		Item = str(raw.Item) or str(raw.Image) or str(raw.ItemImage),
		ProductId = num(raw.ProductId) or 0,
		ListPrice = num(raw.ListPrice),
		ItemId = str(raw.ItemId),
		SkinId = str(raw.SkinId),
		BundleId = str(raw.BundleId),
		Placeholder = false,
	}
end

-- Today's three deals (ShopCatalog.dealsFor(day)); a missing one is a SOON placeholder so the row always has three.
function ShopView.deals(catalog: any, day: number): { Deal }
	local ids: { string } = {}
	if type(catalog) == "table" and type(catalog.dealsFor) == "function" then
		local ok, list = pcall(catalog.dealsFor, day)
		if ok and type(list) == "table" then
			for _, id in ipairs(list) do
				if type(id) == "string" then
					table.insert(ids, id)
				elseif type(id) == "table" and type(id.Id) == "string" then
					table.insert(ids, id.Id)
				end
			end
		end
	end
	local out: { Deal } = {}
	for index = 1, 3 do
		local id = ids[index]
		local entry = if id ~= nil then ShopView.deal(catalog, id) else nil
		out[index] = entry or {
			Id = "Soon" .. index,
			Name = "COMING SOON",
			Sub = "DAILY DEAL",
			Tag = nil,
			Rarity = nil,
			Item = nil,
			ProductId = 0,
			ListPrice = nil,
			ItemId = nil,
			SkinId = nil,
			BundleId = nil,
			Placeholder = true,
		}
	end
	return out
end

export type Pack = {
	Id: string,
	Gems: number,
	Name: string,
	Sub: string,
	Tag: string?,
	Item: string?,
	ProductId: number,
	ListPrice: number?,
}

function ShopView.packs(catalog: any): { Pack }
	local raw: { any } = {}
	local source = if type(catalog) == "table" then catalog.Packs else nil
	if type(source) == "table" then
		if #source > 0 then
			for _, entry in ipairs(source) do
				table.insert(raw, entry)
			end
		else
			local order = if type(catalog.PackOrder) == "table" then catalog.PackOrder else nil
			if order ~= nil then
				for _, id in ipairs(order) do
					local entry = source[id]
					if type(entry) == "table" then
						local copy = table.clone(entry)
						copy.Id = copy.Id or id
						table.insert(raw, copy)
					end
				end
			else
				for id, entry in source do
					if type(entry) == "table" then
						local copy = table.clone(entry)
						copy.Id = copy.Id or id
						table.insert(raw, copy)
					end
				end
				table.sort(raw, function(a: any, b: any): boolean
					return (num(a.Gems) or 0) < (num(b.Gems) or 0)
				end)
			end
		end
	end
	local out: { Pack } = {}
	for index = 1, 3 do
		local entry = raw[index] or ShopView.Fallback.Packs[index]
		local gems = math.max(0, math.floor(num(entry.Gems) or 0))
		out[index] = {
			Id = str(entry.Id) or ("Pack" .. index),
			Gems = gems,
			Name = str(entry.Name) or str(entry.DisplayName) or (ShopView.groups(gems) .. " Gems"),
			Sub = str(entry.Sub) or str(entry.Bonus) or str(entry.BonusText) or "Currency",
			Tag = str(entry.Tag),
			Item = str(entry.Item) or str(entry.Image),
			ProductId = num(entry.ProductId) or 0,
			ListPrice = num(entry.ListPrice),
		}
	end
	return out
end

------------------------------------------------------------------------------------------------
-- The server's answers
------------------------------------------------------------------------------------------------

local function readEntries(raw: any): { [string]: StoreEntry }
	local out: { [string]: StoreEntry } = {}
	if type(raw) ~= "table" then
		return out
	end
	for id, entry in raw do
		if type(id) == "string" and type(entry) == "table" then
			out[id] = {
				PriceRobux = num(entry.PriceRobux),
				OnSale = if type(entry.OnSale) == "boolean" then entry.OnSale else nil,
				Owned = if type(entry.Owned) == "boolean" then entry.Owned else nil,
				Purchasable = if type(entry.Purchasable) == "boolean" then entry.Purchasable else nil,
				Giftable = if type(entry.Giftable) == "boolean" then entry.Giftable else nil, -- (Shop v2, additive)
			}
		end
	end
	return out
end

function ShopView.emptyStore(): Store
	return { Known = false, Bundles = {}, Deals = {}, Packs = {}, StudioTest = nil, Day = nil }
end

function ShopView.readStore(data: any): Store
	local info = if type(data) == "table" then data else {}
	return {
		Known = true,
		Bundles = readEntries(info.Bundles),
		Deals = readEntries(info.Deals),
		Packs = readEntries(info.Packs),
		StudioTest = if type(info.StudioTest) == "boolean" then info.StudioTest else nil,
		Day = num(info.Day),
		Offers = if type(info.Offers) == "table" then readEntries(info.Offers) else nil,
		Policy = if type(info.Policy) == "table"
			then {
				PaidRandomItemsRestricted = if type(info.Policy.PaidRandomItemsRestricted) == "boolean"
					then info.Policy.PaidRandomItemsRestricted
					else nil,
			}
			else nil,
	}
end

function ShopView.readResult(data: any): Result
	local info = if type(data) == "table" then data else {}
	return {
		Ok = info.Ok == true,
		Reason = str(info.Reason),
		Kind = str(info.Kind),
		Action = str(info.Action),
		BundleId = str(info.BundleId),
		DealId = str(info.DealId),
		PackId = str(info.PackId),
		Gems = num(info.Gems),
		Balance = num(info.Balance),
		Simulated = info.Simulated == true,
		OfferId = str(info.OfferId),
		Need = num(info.Need),
		Coins = num(info.Coins),
		CoinBalance = num(info.CoinBalance),
		Granted = if type(info.Granted) == "table" then info.Granted else nil,
		RecipientUserId = num(info.RecipientUserId),
		RecipientName = str(info.RecipientName),
	}
end

-- Does this StoreResult answer `target`'s open purchase? A gift's never does. Without any id (a refusal read before the
-- request's id) it answers the one open purchase.
function ShopView.matches(target: Target, result: Result): boolean
	if result.Action == "Gift" or result.Kind == "Gift" then
		return false
	end
	if result.PackId ~= nil then
		return target.Kind == "Pack" and target.Id == result.PackId
	end
	if result.DealId ~= nil then
		return target.Kind == "Deal" and target.Id == result.DealId
	end
	if result.BundleId ~= nil then
		return target.BundleId == result.BundleId
	end
	return true
end

function ShopView.phaseOf(result: Result): Phase
	if result.Ok then
		return "Granted"
	elseif result.Reason == "Cancelled" then
		return "Cancelled"
	elseif result.Reason == "NoProduct" then
		return "Soon" -- the product isn't created yet: "soon", not an error (StoreButtons' rule)
	end
	return "Failed"
end

function ShopView.reasonText(reason: string?): string?
	if reason == "Cancelled" then
		return nil
	end
	if reason == nil then
		return REASONS.Failed
	end
	return REASONS[reason] or REASONS.Failed
end

------------------------------------------------------------------------------------------------
-- Ownership and prices
------------------------------------------------------------------------------------------------

local function ownsSkin(data: any, itemId: string?, skinId: string?): boolean
	if type(data) ~= "table" or type(data.Owned) ~= "table" or itemId == nil or skinId == nil then
		return false
	end
	local skins = data.Owned[itemId]
	return type(skins) == "table" and skins[skinId] == true
end

local function ownsBundle(data: any, bundle: any): boolean
	if type(bundle) ~= "table" or type(bundle.Items) ~= "table" or #bundle.Items == 0 then
		return false
	end
	if type(data) ~= "table" or data.Source == "None" then
		return false
	end
	for _, item in bundle.Items do
		if not ownsSkin(data, item.ItemId, item.SkinId) then
			return false
		end
	end
	return true
end

export type PriceArgs = {
	ProductId: number,
	ListPrice: number?,
	Entry: StoreEntry?,
	Owned: boolean,
	Pending: boolean,
	Ready: boolean,
	Studio: boolean,
	TestPurchases: boolean, -- ShopCatalog.StudioTestPurchases and the server didn't say no (StoreCatalog StudioTest)
	OnSale: boolean?,
}

function ShopView.price(args: PriceArgs): PriceView
	if args.Owned then
		return { Text = ShopView.OwnedText, State = "Owned", Robux = nil, Test = false }
	end
	local test = args.ProductId == 0 and args.Studio and args.TestPurchases
	local entry = args.Entry
	local soon = not args.Ready
		or args.OnSale == false
		or (args.ProductId == 0 and not test)
		or (not test and entry ~= nil and (entry.OnSale == false or entry.Purchasable == false))
	if soon then
		return { Text = ShopView.SoonText, State = "Soon", Robux = nil, Test = false }
	end
	-- (2026-11-12, audit client_ui_meta#5) the store's price or none ("R$ —"); the catalog's ListPrice only for a Studio
	-- test purchase (it could differ from the price in Roblox's own prompt)
	local robux = if test then args.ListPrice elseif entry ~= nil then entry.PriceRobux else nil
	return {
		Text = ShopView.robux(robux),
		State = if args.Pending then "Wait" else "Buy",
		Robux = robux,
		Test = test,
	}
end

------------------------------------------------------------------------------------------------
-- The view
------------------------------------------------------------------------------------------------

local function featuredBundle(catalog: any, bundles: any, now: number): (any, any)
	local featured = if type(catalog) == "table" and type(catalog.Featured) == "table" then catalog.Featured else ShopView.Fallback.Featured
	local bundle = bundleOf(bundles, str(featured.BundleId))
	if bundle == nil and type(bundles) == "table" and type(bundles.Order) == "table" then
		bundle = bundleOf(bundles, bundles.Order[1])
	end
	return featured, bundle
end

-- The view (CONTRACT §5.2) and the purchase / inspect target of every key.
function ShopView.build(input: Input): ({ [string]: any }, { [string]: Target })
	local catalog = input.Catalog or ShopView.Fallback
	local store = input.Store or ShopView.emptyStore()
	local data = input.Data
	local owned = input.Owned or {}
	local now = input.Now
	local day = ShopView.dayIndex(catalog, now)
	local testPurchases = catalog.StudioTestPurchases == true and store.StudioTest ~= false
	local targets: { [string]: Target } = {}

	local function priceFor(key: string, productId: number, listPrice: number?, entry: StoreEntry?, isOwned: boolean, onSale: boolean?): PriceView
		return ShopView.price({
			ProductId = productId,
			ListPrice = listPrice,
			Entry = entry,
			Owned = isOwned,
			Pending = input.Pending == key,
			Ready = input.Ready,
			Studio = input.Studio,
			TestPurchases = testPurchases,
			OnSale = onSale,
		})
	end

	-- the Featured (D2: the live bundle + its new fields)
	local featured, bundle = featuredBundle(catalog, input.Bundles, now)
	local bundleId = if bundle ~= nil then str(bundle.Id) else str(featured.BundleId)
	local bundleEntry = if bundleId ~= nil then store.Bundles[bundleId] else nil
	local featuredOwned = (bundleId ~= nil and owned["Bundle:" .. bundleId] == true)
		or (bundleEntry ~= nil and bundleEntry.Owned == true)
		or ((bundleEntry == nil or bundleEntry.Owned == nil) and ownsBundle(data, bundle))
	local endsAt = num(featured.EndsAt) or (if bundle ~= nil then num(bundle.EndsAt) else nil)
	local startsAt = if bundle ~= nil then num(bundle.StartsAt) else nil
	local onSale = if endsAt ~= nil and now >= endsAt then false elseif startsAt ~= nil and now < startsAt then false else nil
	local featuredPrice = priceFor(
		"Featured",
		if bundle ~= nil then num(bundle.ProductId) or 0 else 0,
		num(featured.ListPrice),
		bundleEntry,
		featuredOwned,
		onSale
	)
	local itemCount = if bundle ~= nil and type(bundle.Items) == "table" then #bundle.Items else 0
	local firstItem = if bundle ~= nil and type(bundle.Items) == "table" then bundle.Items[1] else nil
	local featuredView = {
		Key = "Featured",
		Id = bundleId,
		Title = str(featured.Title) or (if bundle ~= nil then str(bundle.DisplayName) else nil) or "FEATURED",
		Subtitle = str(featured.Subtitle) or str(featured.SubtitleText) or (if bundle ~= nil then str(bundle.ValueText) else nil) or "",
		Rarity = str(featured.RarityTag) or (if str(featured.Rarity) ~= nil then string.upper(featured.Rarity) else nil) or "LEGENDARY",
		Includes = str(featured.IncludesText) or str(featured.Includes) or (if itemCount > 0
			then string.format("INCLUDES %d WEAPON SKIN%s", itemCount, if itemCount == 1 then "" else "S")
			else ""),
		EndsText = catalogText(catalog, "endsText", now)
			or (if endsAt ~= nil and now < endsAt then ShopView.EndsPrefix .. ShopView.shortTime(catalog, endsAt - now) else ""),
		OldPrice = str(featured.OldPriceText) or "",
		Discount = str(featured.DiscountText) or "",
		Tags = if type(featured.Tags) == "table" then featured.Tags else nil,
		Art = str(featured.Art),
		Price = featuredPrice,
	}
	if bundleId ~= nil then
		targets.Featured = {
			Key = "Featured",
			Kind = "Featured",
			Id = bundleId,
			Name = featuredView.Title,
			Request = { Kind = "Buy", BundleId = bundleId },
			ProductId = if bundle ~= nil then num(bundle.ProductId) or 0 else 0,
			BundleId = bundleId,
			ItemId = if firstItem ~= nil then firstItem.ItemId else nil,
			SkinId = if firstItem ~= nil then firstItem.SkinId else nil,
			Gems = nil,
			OwnKey = "Bundle:" .. bundleId,
			Placeholder = false,
			Price = featuredPrice,
			Inspect = if bundle ~= nil then { BundleId = bundleId } else nil,
		}
	end

	-- the daily deals (D3: three a day, the same for everyone, new at 00:00 UTC)
	local deals = ShopView.deals(catalog, day)
	local dealViews = {}
	for index, deal in deals do
		local key = "Deal" .. index
		local entry = store.Deals[deal.Id]
		local dealBundle = if deal.BundleId ~= nil then bundleOf(input.Bundles, deal.BundleId) else nil
		local isOwned = owned["Deal:" .. deal.Id] == true
			or (deal.BundleId ~= nil and owned["Bundle:" .. deal.BundleId] == true)
			or (entry ~= nil and entry.Owned == true)
			or ((entry == nil or entry.Owned == nil) and (if dealBundle ~= nil
				then ownsBundle(data, dealBundle)
				else ownsSkin(data, deal.ItemId, deal.SkinId)))
		local placeholder = deal.Placeholder
		local price = if placeholder
			then { Text = ShopView.SoonText, State = "Soon" :: PriceState, Robux = nil, Test = false }
			else priceFor(key, deal.ProductId, deal.ListPrice, entry, isOwned, nil)
		dealViews[index] = {
			Key = key,
			Id = deal.Id,
			Name = deal.Name,
			Sub = deal.Sub,
			Tag = deal.Tag,
			Rarity = deal.Rarity,
			Item = deal.Item,
			Price = price,
		}
		local inspect: { [string]: any }? = nil
		if deal.BundleId ~= nil then
			inspect = { BundleId = deal.BundleId }
		elseif deal.ItemId ~= nil then
			inspect = { ItemId = deal.ItemId, SkinId = deal.SkinId, Name = deal.Name }
		end
		targets[key] = {
			Key = key,
			Kind = "Deal",
			Id = deal.Id,
			Name = deal.Name,
			Request = { Kind = "Deal", DealId = deal.Id },
			ProductId = deal.ProductId,
			BundleId = deal.BundleId,
			ItemId = deal.ItemId,
			SkinId = deal.SkinId,
			Gems = nil,
			OwnKey = "Deal:" .. deal.Id,
			Placeholder = placeholder,
			Price = price,
			Inspect = if placeholder then nil else inspect,
		}
	end

	-- the currency packs (D4 gems; bought again and again: never owned)
	local packs = ShopView.packs(catalog)
	local packViews = {}
	for index, pack in packs do
		local key = "Pack" .. index
		local price = priceFor(key, pack.ProductId, pack.ListPrice, store.Packs[pack.Id], false, nil)
		packViews[index] = {
			Key = key,
			Id = pack.Id,
			Name = pack.Name,
			Sub = pack.Sub,
			Tag = pack.Tag,
			Item = pack.Item,
			Gems = pack.Gems,
			Price = price,
		}
		targets[key] = {
			Key = key,
			Kind = "Pack",
			Id = pack.Id,
			Name = pack.Name,
			Request = { Kind = "Pack", PackId = pack.Id },
			ProductId = pack.ProductId,
			BundleId = nil,
			ItemId = nil,
			SkinId = nil,
			Gems = pack.Gems,
			OwnKey = "Pack:" .. pack.Id,
			Placeholder = false,
			Price = price,
			Inspect = nil,
		}
	end

	local coins = if type(data) == "table" then math.max(0, math.floor(num(data.Coins) or 0)) else 0
	local gems = input.GemsShown or (if type(data) == "table" then math.max(0, math.floor(num(data.Gems) or 0)) else 0)
	local view = {
		Day = day,
		Featured = featuredView,
		Deals = dealViews,
		Packs = packViews,
		RefreshText = catalogText(catalog, "refreshText", now)
			or ShopView.RefreshPrefix .. ShopView.shortTime(catalog, ShopView.secondsToReset(catalog, now)),
		Coins = coins,
		Gems = gems,
		Badge = input.Badge or 0,
	}
	return view, targets
end

-- A short text of everything the binder draws: SetShop is sent only when it changes (timer texts change once a minute).
function ShopView.signature(view: { [string]: any }): string
	local parts = { tostring(view.Day), view.RefreshText, tostring(view.Coins), tostring(view.Gems), tostring(view.Badge) }
	local featured = view.Featured
	if featured ~= nil then
		table.insert(parts, featured.EndsText)
		table.insert(parts, tostring(featured.Id))
		table.insert(parts, featured.Price.State .. featured.Price.Text)
	end
	for _, list in { view.Deals, view.Packs } do
		for _, card in list do
			table.insert(parts, card.Id .. ":" .. card.Price.State .. card.Price.Text)
		end
	end
	return table.concat(parts, "|")
end

------------------------------------------------------------------------------------------------
-- D18: the SHOP badge
------------------------------------------------------------------------------------------------

export type Visit = { Day: number, Ids: { string } }

export type BadgeDeal = { Id: string, Owned: boolean, Placeholder: boolean, Buyable: boolean }

-- The badge's inputs from a build: today's deals (Deal1..Deal3) as { Id, Owned, Placeholder, Buyable }.
function ShopView.dealsOf(targets: { [string]: Target }): { BadgeDeal }
	local out: { BadgeDeal } = {}
	for index = 1, 3 do
		local target = targets["Deal" .. index]
		if target ~= nil then
			local state = target.Price.State
			table.insert(out, {
				Id = target.Id,
				Owned = state == "Owned",
				Placeholder = target.Placeholder,
				Buyable = state == "Buy" or state == "Wait",
			})
		end
	end
	return out
end

-- Today's deals the player didn't see at their last visit, can buy and doesn't own (a visit today, or a later day: 0).
-- No visit known: every such deal of today. SOON deals (no product yet, as on today's live servers) and placeholders never
-- count: no red badge on a Shop that has nothing to buy (as Lobby Minimal D9's "no badge on a Shop that is coming soon").
function ShopView.badge(deals: { BadgeDeal }, day: number, last: Visit?): number
	if last ~= nil and last.Day >= day then
		return 0
	end
	local before: { [string]: boolean } = {}
	if last ~= nil then
		for _, id in last.Ids do
			before[id] = true
		end
	end
	local count = 0
	for _, deal in deals do
		if not before[deal.Id] and not deal.Placeholder and not deal.Owned and deal.Buyable ~= false then
			count += 1
		end
	end
	return count
end

-- (D18, persisted) the day of the newest "Shop:<day>" key in the profile's Seen (LobbyData.Seen: a set; a list too), nil
-- without one (never visited, or a server that doesn't keep Shop keys yet).
function ShopView.seenDay(seen: any): number?
	if type(seen) ~= "table" then
		return nil
	end
	local best: number? = nil
	for key, value in seen do
		local text = if type(value) == "string" then value elseif type(key) == "string" and value == true then key else nil
		local digits = if text ~= nil then string.match(text, "^" .. ShopView.SeenPrefix .. "(%d+)$") else nil
		local day = if digits ~= nil then tonumber(digits) else nil
		if day ~= nil and (best == nil or day > (best :: number)) then
			best = day
		end
	end
	return best
end

function ShopView.seenKey(day: number): string
	return ShopView.SeenPrefix .. tostring(math.floor(day))
end

-- The last visit: the profile's (its day's deals from ShopCatalog.dealsFor) or this session's, whichever is newer.
function ShopView.lastVisit(catalog: any, seenDay: number?, session: Visit?): Visit?
	if seenDay == nil or (session ~= nil and session.Day >= seenDay) then
		return session
	end
	local ids: { string } = {}
	for _, deal in ShopView.deals(catalog, seenDay) do
		if not deal.Placeholder then
			table.insert(ids, deal.Id)
		end
	end
	return { Day = seenDay, Ids = ids }
end

------------------------------------------------------------------------------------------------
-- Shop v2: the two-screen page (lead, 2026-11-11; reference/shop_v2/build/CONTRACT.md §4.6, §5.2; PLAN.md §4, D30-D49).
-- User request 2026-11-11: "Build it" (the Shop v2 plan). ShopView.build above is the 11-05 view that the ShopFinal
-- rollback draws, unchanged; the page's view is ShopView.buildPage below (sections built from data: 3 deals, the gem
-- offers, 5 gem packs, 5 coin packs; gift buttons; the D48 NEW rule; prices in Robux or gems).
--   ShopView.buildPage(input) -> (PageView, { [key]: Target })   ShopView.pageSignature(view) -> string
--   ShopView.matchesPage(target, result, gift) -> boolean          ShopView.pageReasonText(reason?) -> string?
--   ShopView.confirmOf(target, balance, crates) -> ConfirmView     ShopView.toastOf(target, result?) -> ToastView
--   ShopView.offers(catalog) / pagePacks(catalog, "Gems" | "Coins") / seenDays(seen) / isNewDeal(...) / rarityName(x)
------------------------------------------------------------------------------------------------

ShopView.PageVersion = 2
ShopView.Sections = table.freeze({ "Deals", "Offers", "GemPacks", "CoinPacks" })
ShopView.SectionTitles = table.freeze({
	Deals = "DAILY DEALS",
	Offers = "CRATES & BOOSTS",
	GemPacks = "GEM PACKS",
	CoinPacks = "COIN PACKS",
})
ShopView.KeyPrefix = table.freeze({ Deals = "Deal", Offers = "Offer", GemPacks = "GemPack", CoinPacks = "CoinPack" })
ShopView.NewTag = "NEW"
ShopView.SeenDaysMax = 64 -- (D48) the most recent Shop visits the NEW rule reads

local PAGE_REASONS: { [string]: string } = {
	NotEnough = "Not enough gems",
	Restricted = "Crates aren't available on your account",
	Full = "You can't hold any more of these",
	UnknownOffer = "This isn't available",
	SelfGift = "You can't send a gift to yourself",
	RecipientOwns = "They already own this",
	UnknownRecipient = "That player wasn't found",
	NoGiftProduct = "This can't be gifted yet",
	NotGiftable = "This can't be gifted yet",
	TooManyGifts = "Too many gifts are waiting - try again later",
	NoRecipient = "Pick who gets the gift",
	GiftKept = "It couldn't be delivered - the gift is saved for you to send again",
}
-- (2026-11-12, audit: StoreService's "BalanceFull", server_meta #29) a pack that would pass the balance cap: the Full line
PAGE_REASONS.BalanceFull = PAGE_REASONS.Full
ShopView.PageReasons = table.freeze(PAGE_REASONS)

-- A gift's refusal line: "NoProduct" means the gift product isn't made yet (not the item's own product).
function ShopView.giftReasonText(reason: string?): string?
	if reason == "NoProduct" then
		return PAGE_REASONS.NoGiftProduct
	end
	return ShopView.pageReasonText(reason)
end

-- A refusal's notice line on the page: the page's own reasons first, then the 11-05 ones.
function ShopView.pageReasonText(reason: string?): string?
	if reason ~= nil and PAGE_REASONS[reason] ~= nil then
		return PAGE_REASONS[reason]
	end
	return ShopView.reasonText(reason)
end

local RARITY_NAMES: { [string]: string } = {
	common = "Common",
	uncommon = "Uncommon",
	rare = "Rare",
	epic = "Epic",
	legendary = "Legendary",
}

-- "EPIC" / "epic" / "Epic" -> "Epic"; anything else -> nil
function ShopView.rarityName(value: any): string?
	if type(value) ~= "string" then
		return nil
	end
	return RARITY_NAMES[string.lower(value)]
end

-- (D48) every "Shop:<day>" visit in the profile's Seen (a set or a list), newest first, at most SeenDaysMax.
function ShopView.seenDays(seen: any): { number }
	local days: { number } = {}
	if type(seen) ~= "table" then
		return days
	end
	local found: { [number]: boolean } = {}
	for key, value in seen do
		local text = if type(value) == "string" then value elseif type(key) == "string" and value == true then key else nil
		local digits = if text ~= nil then string.match(text, "^" .. ShopView.SeenPrefix .. "(%d+)$") else nil
		local day = if digits ~= nil then tonumber(digits) else nil
		if day ~= nil and not found[day] then
			found[day] = true
			table.insert(days, day)
		end
	end
	table.sort(days, function(a: number, b: number): boolean
		return a > b
	end)
	while #days > ShopView.SeenDaysMax do
		table.remove(days)
	end
	return days
end

-- (D48) NEW = a deal you haven't seen before: it was in none of the deals of your Shop visits before today, so a deal
-- stays NEW all through its first day in your rotation. `memo` caches ShopCatalog.dealsFor per day for one build.
function ShopView.isNewDeal(catalog: any, dealId: string, today: number, days: { number }, memo: { [number]: { [string]: boolean } }?): boolean
	if type(catalog) ~= "table" or type(catalog.dealsFor) ~= "function" then
		return false
	end
	local cache = memo or {}
	for _, day in days do
		if day < today then
			local set = cache[day]
			if set == nil then
				local fresh: { [string]: boolean } = {}
				local ok, list = pcall(catalog.dealsFor, day)
				if ok and type(list) == "table" then
					for _, id in ipairs(list) do
						local text = if type(id) == "string" then id elseif type(id) == "table" then id.Id else nil
						if type(text) == "string" then
							fresh[text] = true
						end
					end
				end
				cache[day] = fresh
				set = fresh
			end
			if (set :: { [string]: boolean })[dealId] then
				return false
			end
		end
	end
	return true
end

-- A catalog list: arrays as they are; maps in `order`'s order, else sorted by `sortKey` (then id).
local function listOf(source: any, order: any, sortKey: string?): { any }
	local out: { any } = {}
	if type(source) ~= "table" then
		return out
	end
	if #source > 0 then
		for _, entry in ipairs(source) do
			if type(entry) == "table" then
				table.insert(out, entry)
			end
		end
		return out
	end
	if type(order) == "table" then
		for _, id in ipairs(order) do
			local entry = source[id]
			if type(entry) == "table" then
				local copy = table.clone(entry)
				copy.Id = copy.Id or id
				table.insert(out, copy)
			end
		end
		return out
	end
	for id, entry in source do
		if type(entry) == "table" then
			local copy = table.clone(entry)
			copy.Id = copy.Id or id
			table.insert(out, copy)
		end
	end
	table.sort(out, function(a: any, b: any): boolean
		local oa = num(a.Order) or num(a.SortOrder)
		local ob = num(b.Order) or num(b.SortOrder)
		if oa ~= nil and ob ~= nil and oa ~= ob then
			return oa < ob
		end
		local x = if sortKey ~= nil then num(a[sortKey]) or 0 else 0
		local y = if sortKey ~= nil then num(b[sortKey]) or 0 else 0
		if x ~= y then
			return x < y
		end
		return tostring(a.Id) < tostring(b.Id)
	end)
	return out
end

export type Offer = {
	Id: string,
	Kind: string, -- "Crate" | "Consumable"
	ItemId: string, -- the CrateId / ConsumableId
	Count: number,
	Gems: number,
	Name: string,
	Sub: string,
	Rarity: string, -- the card colour (D47)
	Tag: string?,
	CountText: string?,
	Random: boolean, -- a paid random item (D36: hidden where PolicyService restricts them)
	Image: string?,
	Template: string?, -- Templates.Items.<name> (the frame's picture)
	Fallback: boolean, -- the plan's row while ShopCatalog has no Offers (SOON)
}

-- The plan's offers (D31, D49; CrateConfig.Value / 10 gems) while ShopCatalog has none: SOON until the server sells them.
local FALLBACK_OFFERS = {
	{ Id = "NeonArcade", Kind = "Crate", ItemId = "NeonArcade", Count = 1, Gems = 300, Name = "Neon Arcade Crate", Sub = "Weapon Skin Crate", Rarity = "Uncommon", Random = true },
	{ Id = "CosmicVault", Kind = "Crate", ItemId = "CosmicVault", Count = 1, Gems = 600, Name = "Cosmic Vault Crate", Sub = "Weapon Skin Crate", Rarity = "Epic", Tag = "POPULAR", Random = true },
	{ Id = "QuestReroll5", Kind = "Consumable", ItemId = "QuestReroll", Count = 5, Gems = 250, Name = "Quest Reroll", Sub = "Swaps a weekly quest", Rarity = "Rare", Tag = "BEST VALUE", Random = false },
}

local function readOffer(entry: any, fallback: boolean): Offer
	local id = str(entry.Id) or str(entry.OfferId) or "Offer"
	local kind = str(entry.Kind)
		or (if str(entry.CrateId) ~= nil then "Crate" elseif str(entry.ConsumableId) ~= nil then "Consumable" else "Consumable")
	local itemId = str(entry.CrateId) or str(entry.ConsumableId) or str(entry.ItemId) or id
	local count = math.max(1, math.floor(num(entry.Count) or num(entry.Amount) or 1))
	return {
		Id = id,
		Kind = kind,
		ItemId = itemId,
		Count = count,
		Gems = math.max(0, math.floor(num(entry.Gems) or num(entry.PriceGems) or num(entry.Price) or 0)),
		Name = str(entry.Name) or str(entry.DisplayName) or id,
		Sub = str(entry.Sub) or "",
		Rarity = ShopView.rarityName(entry.Rarity)
			or ShopView.rarityName(entry.CardRarity)
			or ShopView.rarityName(entry.Color)
			or ShopView.rarityName(entry.Colour)
			or "Rare",
		Tag = str(entry.Tag),
		CountText = str(entry.CountText) or (if count > 1 then "x" .. tostring(count) else nil),
		Random = entry.Random == true or kind == "Crate",
		Image = str(entry.Image) or str(entry.Icon),
		Template = str(entry.Template) or itemId,
		Fallback = fallback,
	}
end

function ShopView.offers(catalog: any): { Offer }
	local raw = if type(catalog) == "table" then listOf(catalog.Offers, catalog.OfferOrder, "Gems") else {}
	local out: { Offer } = {}
	if #raw == 0 then
		for _, entry in FALLBACK_OFFERS do
			table.insert(out, readOffer(entry, true))
		end
		return out
	end
	for _, entry in raw do
		table.insert(out, readOffer(entry, false))
	end
	return out
end

export type PagePack = {
	Id: string,
	Currency: string, -- "Gems" | "Coins"
	Amount: number,
	Name: string,
	Sub: string,
	Tag: string?,
	Rarity: string,
	Wide: boolean,
	ProductId: number,
	ListPrice: number?,
	Fallback: boolean,
}

-- The frame's ladder (D45, D46) while ShopCatalog lacks a row: SOON until the server sells it.
local FALLBACK_PACKS: { [string]: { { any } } } = {
	Gems = {
		{ "Gems500", 500, 99, "Gem Pack" },
		{ "Gems1200", 1200, 219, "+8% Bonus" },
		{ "Gems3000", 3000, 479, "+24% Bonus", "POPULAR" },
		{ "Gems6500", 6500, 899, "+43% Bonus" },
		{ "Gems15000", 15000, 1799, "+65% Bonus", "BEST VALUE" },
	},
	Coins = {
		{ "Coins5000", 5000, 99, "Coin Pack" },
		{ "Coins12000", 12000, 219, "+8% Bonus" },
		{ "Coins30000", 30000, 479, "+24% Bonus", "POPULAR" },
		{ "Coins65000", 65000, 899, "+43% Bonus" },
		{ "Coins150000", 150000, 1799, "+65% Bonus", "BEST VALUE" },
	},
}

local function currencyOf(entry: any): string
	local text = str(entry.Currency)
	if text == "Coins" or text == "Gems" then
		return text
	end
	return if num(entry.Coins) ~= nil and num(entry.Gems) == nil then "Coins" else "Gems"
end

-- Every gem pack or every coin pack in page order (5 each in the frame; the 5th is the wide Best Value card).
function ShopView.pagePacks(catalog: any, currency: string): { PagePack }
	local rows: { any } = {}
	if type(catalog) == "table" then
		if currency == "Coins" and type(catalog.CoinPacks) == "table" then
			rows = listOf(catalog.CoinPacks, catalog.CoinPackOrder, "Coins")
		elseif currency == "Gems" and type(catalog.GemPacks) == "table" then
			rows = listOf(catalog.GemPacks, catalog.GemPackOrder, "Gems") -- shop2-server: all five (Packs + PackOrder = the 11-05 three)
		end
		if #rows == 0 then
			for _, entry in listOf(catalog.Packs, catalog.PackOrder, "Gems") do
				if currencyOf(entry) == currency then
					table.insert(rows, entry)
				end
			end
		end
	end
	local out: { PagePack } = {}
	local fallback = #rows == 0
	local unit = if currency == "Coins" then " Coins" else " Gems"
	if fallback then
		for index, row in FALLBACK_PACKS[currency] or {} do
			table.insert(out, {
				Id = row[1],
				Currency = currency,
				Amount = row[2],
				Name = ShopView.groups(row[2]) .. unit,
				Sub = row[4],
				Tag = row[5],
				Rarity = if currency == "Coins" then "Legendary" else "Rare",
				Wide = index == 5,
				ProductId = 0,
				ListPrice = row[3],
				Fallback = true,
			})
		end
		return out
	end
	for index, entry in rows do
		local amount = math.max(0, math.floor(num(entry[currency]) or num(entry.Amount) or num(entry.Gems) or num(entry.Coins) or 0))
		table.insert(out, {
			Id = str(entry.Id) or (currency .. index),
			Currency = currency,
			Amount = amount,
			Name = str(entry.PageName) or str(entry.Name) or str(entry.DisplayName) or (ShopView.groups(amount) .. unit),
			Sub = str(entry.PageSub) or str(entry.Sub) or str(entry.Bonus) or str(entry.BonusText) or "",
			-- a row with page copy owns its tag: no PageTag = no tag (the 11-05 Tag stays for the rollback only)
			Tag = if entry.PageName ~= nil or entry.PageSub ~= nil then str(entry.PageTag) else str(entry.Tag),
			Rarity = ShopView.rarityName(entry.Rarity)
				or ShopView.rarityName(entry.CardRarity)
				or ShopView.rarityName(entry.Color)
				or (if currency == "Coins" then "Legendary" else "Rare"),
			Wide = entry.Wide == true or (entry.Wide == nil and index == 5),
			ProductId = num(entry.ProductId) or 0,
			ListPrice = num(entry.ListPrice),
			Fallback = false,
		})
	end
	return out
end

-- Can `kind` ("Bundle" | "Deal" | "Pack") `id` be gifted from here (shop2-server's ShopCatalog.giftable: its gift
-- product exists, or Studio test purchases)? No such function: no gift buttons (D34, hidden until usable).
function ShopView.giftable(catalog: any, kind: string, id: string?, studio: boolean): boolean
	if id == nil or type(catalog) ~= "table" or type(catalog.giftable) ~= "function" then
		return false
	end
	local ok, value = pcall(catalog.giftable, kind, id, studio)
	return ok and value == true
end

-- The gift product a gift prompt opens (to match MarketplaceService's answer); 0 = unknown / Studio test.
function ShopView.giftProduct(catalog: any, kind: string, id: string?): number
	if id == nil or type(catalog) ~= "table" then
		return 0
	end
	for _, name in { "giftProductId", "giftProductOf", "giftProduct" } do
		local fn = catalog[name]
		if type(fn) == "function" then
			local ok, value = pcall(fn, kind, id)
			if ok and num(value) ~= nil then
				return value
			end
		end
	end
	return 0
end

local function soonPrice(currency: string): { [string]: any }
	return { Text = ShopView.SoonText, State = "Soon", Robux = nil, Test = false, Currency = currency }
end

local function pagePrice(price: PriceView, currency: string): { [string]: any }
	local out = table.clone(price) :: any
	out.Currency = currency
	return out
end

-- The page's view (CONTRACT §5.2) and every key's target (purchase, gift, inspect). Input = ShopView.build's plus
-- Items (ItemCatalog: the frame's case for skin / gun names), Crates (CrateConfig), CrateIcons, Consumables
-- (ConsumableConfig), SeenDays (D48), CoinsShown (the coin hold), Gifts (false = every gift button hidden).
function ShopView.buildPage(input: any): ({ [string]: any }, { [string]: Target })
	local base, baseTargets = ShopView.build(input)
	local catalog = input.Catalog or ShopView.Fallback
	local store: Store = input.Store or ShopView.emptyStore()
	local data = input.Data
	local day = base.Day
	local testPurchases = catalog.StudioTestPurchases == true and store.StudioTest ~= false
	local studioGifts = input.Studio == true and testPurchases
	local giftsOn = input.Gifts ~= false
	local items = input.Items
	local seenDays: { number } = input.SeenDays or {}
	local memo: { [number]: { [string]: boolean } } = {}
	local targets: { [string]: Target } = {}

	local function giftView(kind: string, id: string?, state: string, placeholder: boolean): { [string]: any }
		-- the server's word first (StoreCatalog Deals / Packs [id].Giftable), else ShopCatalog.giftable. Not Bundles: their
		-- Giftable keeps its 11-05 meaning (a real gift product only), while Studio test gifts of the bundle are accepted
		local entries = if kind == "Deal" then store.Deals elseif kind == "Pack" then store.Packs else nil
		local entry = if entries ~= nil and id ~= nil then (entries :: any)[id] else nil
		local said = if entry ~= nil then entry.Giftable else nil
		local ready = giftsOn
			and input.Ready == true
			and not placeholder
			and state ~= "Soon"
			and (if said ~= nil then said == true else ShopView.giftable(catalog, kind, id, studioGifts))
		return { State = if ready then "Ready" else "Hidden" }
	end

	local function withGift(target: any, kind: string, id: string?, field: string)
		if id == nil then
			return
		end
		target.GiftKind = kind
		target.GiftRequest = { Kind = "Gift", [field] = id }
		target.GiftProductId = ShopView.giftProduct(catalog, kind, id)
	end

	-- the Featured (the 11-05 card, plus its gift button: D34 "the Featured bundle first, live today")
	local featured = table.clone(base.Featured) :: any
	featured.Price = pagePrice(base.Featured.Price, "Robux")
	-- the page's copy (PLAN §3: "KOI" / "SKIN BUNDLE"; ShopCatalog.Featured.Page*, the 11-05 fields stay for the rollback)
	local featuredRaw = if type(catalog.Featured) == "table" then catalog.Featured else nil
	if featuredRaw ~= nil then
		featured.Title = str(featuredRaw.PageTitle) or featured.Title
		featured.Subtitle = str(featuredRaw.PageSubtitle) or featured.Subtitle
		featured.Includes = str(featuredRaw.PageIncludes) or featured.Includes
	end
	local featuredTarget = baseTargets.Featured
	if featuredTarget ~= nil then
		local t = table.clone(featuredTarget) :: any
		t.Section = "Featured"
		t.Currency = "Robux"
		withGift(t, "Bundle", featuredTarget.BundleId, "BundleId")
		targets.Featured = t
		featured.Gift = giftView("Bundle", featuredTarget.BundleId, featuredTarget.Price.State, false)
	else
		featured.Gift = { State = "Hidden" }
	end

	-- DAILY DEALS (D3 rotation; D47 rarity colours; D48 NEW; the frame's case "Golden Carp" / "Ink Sniper skin")
	local dealCards = {}
	for index = 1, 3 do
		local key = "Deal" .. index
		local card = base.Deals[index]
		local target = baseTargets[key]
		if card ~= nil and target ~= nil then
			local raw = if not target.Placeholder then rawDeal(catalog, target.Id) else nil
			local rarity = ShopView.rarityName(if raw ~= nil then raw.Rarity else nil) or ShopView.rarityName(card.Rarity) or "Rare"
			local name, sub = card.Name, card.Sub
			if type(items) == "table" and not target.Placeholder then
				local skins = items.Skins
				local skin = if type(skins) == "table" and target.SkinId ~= nil then skins[target.SkinId] else nil
				if type(skin) == "table" and str(skin.DisplayName) ~= nil then
					name = skin.DisplayName
				end
				local guns = items.Items
				local gun = if type(guns) == "table" and target.ItemId ~= nil then guns[target.ItemId] else nil
				if type(gun) == "table" and str(gun.DisplayName) ~= nil then
					sub = gun.DisplayName .. " skin"
				end
			end
			if raw ~= nil then
				name = str(raw.PageName) or name -- shop2-server's page copy wins
				sub = str(raw.PageSub) or sub
			end
			local state = target.Price.State
			local tag: string? = nil
			if rarity == "Epic" then
				tag = "EPIC"
			elseif rarity == "Legendary" then
				tag = "LEGENDARY"
			elseif not target.Placeholder and state ~= "Owned" and ShopView.isNewDeal(catalog, target.Id, day, seenDays, memo) then
				tag = ShopView.NewTag
			end
			local t = table.clone(target) :: any
			t.Section = "Deals"
			t.Currency = "Robux"
			t.Rarity = rarity
			withGift(t, "Deal", target.Id, "DealId")
			targets[key] = t
			table.insert(dealCards, {
				Key = key,
				Kind = "Deal",
				Id = target.Id,
				Name = name,
				Sub = sub,
				Tag = tag,
				Rarity = rarity,
				Wide = false,
				Shine = rarity == "Legendary",
				Item = if target.ItemId ~= nil and target.SkinId ~= nil
					then { WeaponId = target.ItemId, SkinId = target.SkinId }
					else { Image = card.Item },
				Price = pagePrice(target.Price, "Robux"),
				Gift = giftView("Deal", target.Id, state, target.Placeholder),
			})
		end
	end

	-- CRATES & BOOSTS for gems (D31; D36 crates hidden where paid random items are restricted, and until the server says)
	local policy = store.Policy
	local restricted = not (policy ~= nil and policy.PaidRandomItemsRestricted == false)
	local crateIcons = input.CrateIcons
	local consumables = input.Consumables
	local offerCards = {}
	local offerIndex = 0
	for _, offer in ShopView.offers(catalog) do
		if not (offer.Random and restricted) then
			offerIndex += 1
			local key = "Offer" .. offerIndex
			local image = offer.Image
			if image == nil and offer.Kind == "Crate" and type(crateIcons) == "table" then
				image = str(crateIcons[offer.ItemId])
			end
			if image == nil and offer.Kind ~= "Crate" and type(consumables) == "table" and type(consumables.Items) == "table" then
				local entry = consumables.Items[offer.ItemId]
				image = if type(entry) == "table" then str(entry.Icon) else nil
			end
			local entry = if store.Offers ~= nil then (store.Offers :: { [string]: StoreEntry })[offer.Id] else nil
			local soon = input.Ready ~= true
				or offer.Fallback
				or (entry ~= nil and (entry.OnSale == false or entry.Purchasable == false))
			local price = if soon
				then soonPrice("Gems")
				else {
					Text = ShopView.groups(offer.Gems),
					State = if input.Pending == key then "Wait" else "Buy",
					Robux = nil,
					Test = false,
					Currency = "Gems",
					Gems = offer.Gems,
				}
			local itemView = { Template = offer.Template, Image = image }
			local resolved = table.clone(offer) :: any
			resolved.Image = image
			targets[key] = {
				Key = key,
				Kind = "Offer",
				Id = offer.Id,
				Name = offer.Name,
				Request = { Kind = "Offer", OfferId = offer.Id },
				ProductId = 0,
				BundleId = nil,
				ItemId = offer.ItemId,
				SkinId = nil,
				Gems = offer.Gems,
				OwnKey = "Offer:" .. offer.Id,
				Placeholder = offer.Fallback,
				Price = price :: any,
				Inspect = nil,
				Section = "Offers",
				Currency = "Gems",
				Offer = resolved,
				Item = itemView,
				Rarity = offer.Rarity,
			} :: any
			table.insert(offerCards, {
				Key = key,
				Kind = "Offer",
				Id = offer.Id,
				Name = offer.Name,
				Sub = offer.Sub,
				Tag = offer.Tag,
				Rarity = offer.Rarity,
				Wide = false,
				Shine = offer.Rarity == "Legendary",
				Count = offer.CountText,
				Item = itemView,
				Price = price,
				Gift = { State = "Hidden" }, -- (CONTRACT §6) gem gifts aren't in this build: hidden until usable
			})
		end
	end

	-- GEM PACKS and COIN PACKS (D45 Robux products; the 5th is the wide Best Value card; coin packs shine, D38)
	local function packCards(currency: string, section: string): { any }
		local list = {}
		for index, pack in ShopView.pagePacks(catalog, currency) do
			local key = ShopView.KeyPrefix[section] .. tostring(index)
			local price = if pack.Fallback
				then soonPrice("Robux")
				else pagePrice(
					ShopView.price({
						ProductId = pack.ProductId,
						ListPrice = pack.ListPrice,
						Entry = store.Packs[pack.Id],
						Owned = false,
						Pending = input.Pending == key,
						Ready = input.Ready == true,
						Studio = input.Studio == true,
						TestPurchases = testPurchases,
						OnSale = nil,
					}),
					"Robux"
				)
			local t = {
				Key = key,
				Kind = "Pack",
				Id = pack.Id,
				Name = pack.Name,
				Request = { Kind = "Pack", PackId = pack.Id },
				ProductId = pack.ProductId,
				BundleId = nil,
				ItemId = nil,
				SkinId = nil,
				Gems = if currency == "Gems" then pack.Amount else nil,
				Coins = if currency == "Coins" then pack.Amount else nil,
				OwnKey = "Pack:" .. pack.Id,
				Placeholder = pack.Fallback,
				Price = price,
				Inspect = nil,
				Section = section,
				Currency = currency,
				Rarity = pack.Rarity,
			} :: any
			withGift(t, "Pack", pack.Id, "PackId")
			targets[key] = t
			table.insert(list, {
				Key = key,
				Kind = if currency == "Coins" then "CoinPack" else "GemPack",
				Id = pack.Id,
				Name = pack.Name,
				Sub = pack.Sub,
				Tag = pack.Tag,
				Rarity = pack.Rarity,
				Wide = pack.Wide,
				Shine = pack.Rarity == "Legendary",
				Amount = pack.Amount,
				Item = { Pile = (if currency == "Coins" then "Coin" else "Gem") .. tostring(math.min(index, 5)) },
				Price = price,
				Gift = giftView("Pack", pack.Id, price.State, pack.Fallback),
			})
		end
		return list
	end

	local titles: { [string]: string } = table.clone(ShopView.SectionTitles) :: any
	if type(catalog.Sections) == "table" then
		for _, entry in ipairs(catalog.Sections) do
			if type(entry) == "table" and type(entry.Id) == "string" and str(entry.Title) ~= nil then
				titles[entry.Id] = entry.Title
			end
		end
	end

	local coins = input.CoinsShown
		or (if type(data) == "table" then math.max(0, math.floor(num(data.Coins) or 0)) else 0)
	local view = {
		Version = ShopView.PageVersion,
		Day = day,
		RefreshText = base.RefreshText,
		Coins = coins,
		Gems = base.Gems,
		Badge = base.Badge,
		Featured = featured,
		Sections = {
			{ Id = "Deals", Title = titles.Deals, Refresh = base.RefreshText, Cards = dealCards },
			{ Id = "Offers", Title = titles.Offers, Cards = offerCards },
			{ Id = "GemPacks", Title = titles.GemPacks, Cards = packCards("Gems", "GemPacks") },
			{ Id = "CoinPacks", Title = titles.CoinPacks, Cards = packCards("Coins", "CoinPacks") },
		},
		Restricted = restricted,
	}
	return view, targets
end

-- Everything the page draws, as one string: SetShop goes out only when it changes.
function ShopView.pageSignature(view: { [string]: any }): string
	local parts = { tostring(view.Day), tostring(view.RefreshText), tostring(view.Coins), tostring(view.Gems), tostring(view.Badge) }
	local featured = view.Featured
	if featured ~= nil then
		table.insert(parts, tostring(featured.EndsText))
		table.insert(parts, tostring(featured.Id))
		table.insert(parts, featured.Price.State .. featured.Price.Text)
		table.insert(parts, if featured.Gift ~= nil then tostring(featured.Gift.State) else "-")
	end
	for _, section in view.Sections or {} do
		table.insert(parts, section.Id .. "#" .. tostring(#section.Cards))
		for _, card in section.Cards do
			table.insert(parts, table.concat({
				card.Key,
				tostring(card.Id),
				card.Price.State .. card.Price.Text,
				if card.Gift ~= nil then tostring(card.Gift.State) else "-",
				tostring(card.Tag),
			}, ":"))
		end
	end
	return table.concat(parts, "|")
end

-- Does this StoreResult answer `target`'s open purchase (gift = the open purchase is a gift)?
function ShopView.matchesPage(target: any, result: Result, gift: boolean): boolean
	local isGift = result.Kind == "Gift" or result.Action == "Gift"
	if isGift ~= gift then
		return false
	end
	if result.OfferId ~= nil then
		return target.Kind == "Offer" and target.Id == result.OfferId
	end
	if result.PackId ~= nil then
		return target.Kind == "Pack" and target.Id == result.PackId
	end
	if result.DealId ~= nil then
		return target.Kind == "Deal" and target.Id == result.DealId
	end
	if result.BundleId ~= nil then
		return target.BundleId == result.BundleId
	end
	if result.Kind == "Offer" then
		return target.Kind == "Offer"
	end
	return true
end

-- The BUY WITH GEMS confirm (D36): the item, its price, your balance, and the odds for crates (CrateConfig.oddsOf).
function ShopView.confirmOf(target: any, balance: number, crates: any): { [string]: any }
	local offer = target.Offer or {}
	local odds: { { [string]: any } }? = nil
	if offer.Kind == "Crate" and type(crates) == "table" and type(crates.oddsOf) == "function" then
		local ok, list = pcall(crates.oddsOf, offer.ItemId)
		if ok and type(list) == "table" then
			local rows = {}
			for _, row in ipairs(list) do
				if type(row) == "table" then
					table.insert(rows, {
						Rarity = ShopView.rarityName(row.Tier) or tostring(row.Tier),
						Percent = num(row.Percent) or 0,
					})
				end
			end
			odds = rows
		end
	end
	-- (2026-11-12, audit D5) the roll's own table when it is there: tier rows with each skin's chance, and the refund
	local refund: number? = nil
	if offer.Kind == "Crate" and type(crates) == "table" and type(crates.finalOdds) == "function" then
		local ok, list = pcall(crates.finalOdds, offer.ItemId)
		if ok and type(list) == "table" and #list > 0 then
			local rows: { any }, byTier: { [string]: any } = {}, {}
			for _, row in ipairs(list) do
				if type(row) == "table" and type(row.Tier) == "string" and type(row.Percent) == "number" then
					local r = byTier[row.Tier]
					if r == nil then
						r = { Rarity = ShopView.rarityName(row.Tier) or tostring(row.Tier), Percent = 0, Skins = 0, Each = row.Percent }
						byTier[row.Tier] = r
						table.insert(rows, r)
					elseif r.Each ~= nil and math.abs(r.Each - row.Percent) > 1e-9 then
						r.Each = nil -- the tier's skins differ: no single "each"
					end
					r.Percent += row.Percent
					r.Skins += 1
				end
			end
			odds = rows
		end
		if type(crates.refundOf) == "function" then
			local okRefund, coins = pcall(crates.refundOf, offer.ItemId)
			refund = if okRefund then num(coins) else nil
		end
	end
	return {
		Key = target.Key,
		Name = target.Name,
		Item = target.Item,
		Image = offer.Image,
		Template = offer.Template,
		Rarity = offer.Rarity or target.Rarity,
		Count = offer.CountText,
		Price = offer.Gems or target.Gems or 0,
		Balance = balance,
		Odds = odds,
		Refund = refund, -- (audit D5) coins for a duplicate skin
	}
end

-- (D39) the toast after a gem purchase: "+1 Cosmic Vault Crate · added to your Inventory" with OPEN (crates) / USE.
function ShopView.toastOf(target: any, result: Result?): { [string]: any }
	local offer = target.Offer or {}
	local granted = if result ~= nil then result.Granted else nil
	local count = math.max(1, math.floor((if granted ~= nil then num(granted.Count) else nil) or offer.Count or 1))
	local name = offer.Name or target.Name or "Item"
	if offer.Kind == "Crate" then
		return {
			Icon = offer.Image,
			Template = offer.Template,
			Line1 = string.format("+%d %s", count, name),
			Line2 = "added to your Inventory",
			Action = "OPEN",
			ActionKey = "OpenCrate:" .. tostring(offer.ItemId),
		}
	end
	return {
		Icon = offer.Image,
		Template = offer.Template,
		Line1 = string.format("+%d %s%s", count, name, if count == 1 then "" else "s"),
		Line2 = "added to your Inventory",
		Action = "USE",
		ActionKey = "UseItem:" .. tostring(offer.ItemId),
	}
end

return table.freeze(ShopView)
