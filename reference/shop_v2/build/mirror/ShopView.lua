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
	local robux = if not test and entry ~= nil and entry.PriceRobux ~= nil then entry.PriceRobux else args.ListPrice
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

return table.freeze(ShopView)
