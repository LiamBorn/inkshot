--!strict
--[[
	Shop/ShopController (Shop build, session shop-controller, 2026-11-04; reference/shop/build/CONTRACT.md §4.6, §5, §6):
	the pure ShopView (the view from a catalog + bundles + the store + the profile, the price states, the answers, the
	short times, the D18 badge) and the controller's flows on a stand-in environment and binder (:UseEnv / :UseBinder):
	Bind, every buy path (Featured / deal / pack, SOON, owned, busy, spacing, the Studio stand-in prompt), the results
	(StoreResult, Roblox's PromptProductPurchaseFinished, the prompt timeout), the timers, the 00:00 UTC flip, the badge,
	OpenAtPacks, Inspect. Edit mode: no Studio state touched, nothing sent.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local ShopController = require(Controllers.ShopController) :: any
local ShopView = require(Controllers.ShopController.ShopView) :: any

local ME = 4242
local DAY = 86400
local DAY_START = 20000 * DAY -- an even UTC day (the fake catalog's deals A, B, C)
local NOW = DAY_START + DAY - (5 * 3600 + 12 * 60) -- REFRESH IN 5H 12M

-- ShopCatalog.shortTime's rule (shop-systems, 2026-11-04): padded, the last minute reads "1M", "0M" at 0
local function shortTime(seconds: number): string
	local s = if seconds == seconds and seconds > 0 then math.floor(seconds) else 0
	local days, hours, minutes = s // DAY, (s % DAY) // 3600, (s % 3600) // 60
	if days > 0 then
		return string.format("%dD %02dH", days, hours)
	elseif hours > 0 then
		return string.format("%dH %02dM", hours, minutes)
	elseif s > 0 then
		return string.format("%dM", math.max(1, minutes))
	end
	return "0M"
end

-- A ShopCatalog stand-in (CONTRACT §4.7): even days A, B, C; odd days D, E, C.
local function fakeCatalog(test: boolean?): any
	return {
		Featured = {
			BundleId = "TestBundle",
			OldPriceText = "1,149",
			DiscountText = "-30%",
			IncludesText = "INCLUDES 2 WEAPON SKINS",
			ListPrice = 799,
		},
		DealPool = {
			DealA = { Name = "CACTUS GUN", Sub = "WEAPON SKIN", Tag = "EPIC", Item = "rbxassetid://11", ItemId = "InkAK", SkinId = "InkAK_Cactus", ProductId = 111, ListPrice = 149 },
			DealB = { Name = "KOI BUNDLE", Sub = "BUNDLE", Tag = "NEW", BundleId = "TestBundle", ProductId = 0, ListPrice = 449 },
			DealC = { Name = "BUB GUM", Sub = "WEAPON SKIN", ItemId = "InkPistol", SkinId = "InkPistol_Gum", ProductId = 333, ListPrice = 299 },
			DealD = { Name = "DUNE", ItemId = "InkAK", SkinId = "InkAK_Dune", ProductId = 444, ListPrice = 199 },
			DealE = { Name = "FROST", ItemId = "InkAK", SkinId = "InkAK_Frost", ProductId = 555, ListPrice = 249 },
		},
		Packs = {
			{ Id = "Gems500", Gems = 500, Sub = "Currency", ProductId = 501, ListPrice = 99 },
			{ Id = "Gems1200", Gems = 1200, Sub = "+20% bonus", Tag = "POPULAR", ProductId = 0, ListPrice = 219 },
			{ Id = "Gems3000", Gems = 3000, Sub = "+50% bonus", Tag = "BEST VALUE", ProductId = 503, ListPrice = 479 },
		},
		dealsFor = function(day: number): { string }
			return if day % 2 == 0 then { "DealA", "DealB", "DealC" } else { "DealD", "DealE", "DealC" }
		end,
		dayIndex = function(unix: number): number
			return unix // DAY
		end,
		secondsToReset = function(unix: number): number
			return DAY - (math.floor(unix) % DAY)
		end,
		shortTime = shortTime,
		StudioTestPurchases = test == true,
	}
end

local function fakeBundles(): any
	local bundles = {
		TestBundle = {
			Id = "TestBundle",
			DisplayName = "TEST BUNDLE",
			ValueText = "4x Value",
			CardImage = "rbxassetid://9",
			Items = {
				{ ItemId = "InkAK", SkinId = "InkAK_Koi" },
				{ ItemId = "InkPistol", SkinId = "InkPistol_Koi" },
			},
			ProductId = 700,
			GiftProductId = 701,
			StartsAt = NOW - 10 * DAY,
			EndsAt = NOW + 2 * DAY + 14 * 3600 + 600, -- ENDS IN 2D 14H
		},
	}
	return {
		Order = { "TestBundle" },
		Bundles = bundles,
		get = function(id: string?): any
			return if id ~= nil then bundles[id] else nil
		end,
	}
end

local function lobbyData(extra: any?): any
	local data: any = { Source = "v4", Coins = 143879, Gems = 0, Owned = { InkAK = { Default = true } } }
	for key, value in (extra or {}) :: any do
		data[key] = value
	end
	return data
end

-- A stand-in binder: records every call.
local function fakeBinder(): any
	local b = { Calls = {} :: { { any } }, Views = {} :: { any } }
	local function record(name: string)
		return function(self: any, ...: any)
			table.insert(self.Calls, { name, ... })
		end
	end
	b.SetShop = function(self: any, v: any)
		table.insert(self.Views, v)
		table.insert(self.Calls, { "SetShop", v })
	end
	b.SetCounters = record("SetCounters")
	b.Purchase = record("Purchase")
	b.PointAtPacks = record("PointAtPacks")
	b.Notice = record("Notice")
	b.SetActions = record("SetActions")
	b.SetDevice = record("SetDevice")
	b.Refit = record("Refit")
	b.Inspect = function(_self: any): any
		return { Design = "Stand-in" }
	end
	function b.count(self: any, name: string): number
		local n = 0
		for _, entry in self.Calls do
			if entry[1] == name then
				n += 1
			end
		end
		return n
	end
	function b.last(self: any, name: string): { any }?
		for i = #self.Calls, 1, -1 do
			if self.Calls[i][1] == name then
				return self.Calls[i]
			end
		end
		return nil
	end
	function b.view(self: any): any
		return self.Views[#self.Views]
	end
	return b
end

local function world(): (any, any)
	local w = {
		Unix = NOW,
		Clock = 1000,
		Studio = false,
		Ready = true,
		Live = true,
		Revealed = true,
		Catalog = fakeCatalog(false) :: any,
		Bundles = fakeBundles(),
		Data = lobbyData() :: any,
		Fired = {} :: { { any } },
		FireOk = true,
		StandIns = {} :: { any },
		StandInOpen = false,
		Opens = {} :: { string },
		Rooms = {} :: { any },
		Lobby = nil :: any,
	}
	w.Lobby = {
		OpenScreen = function(_self: any, screen: string): boolean
			table.insert(w.Opens, screen)
			return true
		end,
		OpenShowroom = function(_self: any, request: any): boolean
			table.insert(w.Rooms, request)
			return true
		end,
	}
	local env = {
		Unix = function(): number
			return w.Unix
		end,
		Clock = function(): number
			return w.Clock
		end,
		IsStudio = function(): boolean
			return w.Studio
		end,
		UserId = function(): number
			return ME
		end,
		Catalog = function(): any
			return w.Catalog
		end,
		Bundles = function(): any
			return w.Bundles
		end,
		Data = function(): any
			return w.Data
		end,
		StoreReady = function(): boolean
			return w.Ready
		end,
		Fire = function(name: string, payload: any): (boolean, string?)
			table.insert(w.Fired, { name, payload })
			return w.FireOk, if w.FireOk then nil else "unknown message"
		end,
		Lobby = function(): any
			return w.Lobby
		end,
		IsLive = function(): boolean
			return w.Live
		end,
		Revealed = function(): boolean
			return w.Revealed
		end,
		Gui = function(): any
			return nil
		end,
		StandIn = function(args: any): any
			table.insert(w.StandIns, args)
			w.StandInOpen = true
			return {
				Close = function(_self: any)
					w.StandInOpen = false
				end,
				Press = function(_self: any, choice: string): boolean
					if choice == "Buy" then
						args.OnBuy()
					else
						args.OnCancel()
					end
					return true
				end,
			}
		end,
		Motion = function(): any
			return nil
		end,
	}
	return w, env
end

local function build(w: any, extra: any?): (any, any)
	local input: any = {
		Catalog = w.Catalog,
		Bundles = w.Bundles,
		Store = ShopView.emptyStore(),
		Data = w.Data,
		Now = w.Unix,
		Studio = w.Studio,
		Ready = w.Ready,
	}
	for key, value in (extra or {}) :: any do
		input[key] = value
	end
	return ShopView.build(input)
end

local function storeResult(data: any): any
	return { Kind = "StoreResult", Data = data }
end

return function(t: TestKit.Context)
	t.describe("ShopController.ShopView", function()
		t.it("formats prices and short times", function()
			t.expect(ShopView.groups(1149)).toBe("1,149")
			t.expect(ShopView.groups(143879)).toBe("143,879")
			t.expect(ShopView.groups(99)).toBe("99")
			t.expect(ShopView.robux(799)).toBe("R$ 799")
			t.expect(ShopView.robux(1149)).toBe("R$ 1,149")
			t.expect(ShopView.robux(nil)).toBe(ShopView.NoPriceText)
			-- the controller's own maths when ShopCatalog has none
			t.expect(ShopView.shortTime(nil, 2 * DAY + 14 * 3600 + 59)).toBe("2D 14H")
			t.expect(ShopView.shortTime(nil, 5 * 3600 + 12 * 60 + 30)).toBe("5H 12M")
			t.expect(ShopView.shortTime(nil, 12 * 60 + 5)).toBe("12M")
			t.expect(ShopView.shortTime(nil, 72 * DAY + 3600 + 5)).toBe("72D 01H")
			t.expect(ShopView.shortTime(nil, 30)).toBe("1M")
			t.expect(ShopView.shortTime(nil, -5)).toBe("0M")
			t.expect(ShopView.dayIndex(nil, DAY_START + 5)).toBe(20000)
			t.expect(ShopView.secondsToReset(nil, DAY_START + 10)).toBe(DAY - 10)
			-- ShopCatalog's when it has them
			local catalog = { shortTime = function(): string
				return "X"
			end, dayIndex = function(): number
				return 7
			end }
			t.expect(ShopView.shortTime(catalog, 100)).toBe("X")
			t.expect(ShopView.dayIndex(catalog, 100)).toBe(7)
		end)

		t.it("builds the view of CONTRACT §5.2 from the catalog, the bundle and the profile", function()
			local w = world()
			local view, targets = build(w)
			t.expect(view.Day).toBe(20000)
			t.expect(view.RefreshText).toBe("REFRESH IN 5H 12M")
			t.expect(view.Coins).toBe(143879)
			t.expect(view.Gems).toBe(0)
			local f = view.Featured
			t.expect(f.Key).toBe("Featured")
			t.expect(f.Title).toBe("TEST BUNDLE")
			t.expect(f.Subtitle).toBe("4x Value")
			t.expect(f.Rarity).toBe("LEGENDARY")
			t.expect(f.Includes).toBe("INCLUDES 2 WEAPON SKINS")
			t.expect(f.EndsText).toBe("ENDS IN 2D 14H")
			t.expect(f.OldPrice).toBe("1,149")
			t.expect(f.Discount).toBe("-30%")
			t.expect(f.Price.Text).toBe(ShopView.NoPriceText) -- (2026-11-12, audit client_ui_meta#5) no store price: no ListPrice
			t.expect(f.Price.State).toBe("Buy")
			t.expect(#view.Deals).toBe(3)
			t.expect(view.Deals[1].Key).toBe("Deal1")
			t.expect(view.Deals[1].Id).toBe("DealA")
			t.expect(view.Deals[1].Name).toBe("CACTUS GUN")
			t.expect(view.Deals[1].Tag).toBe("EPIC")
			t.expect(view.Deals[1].Item).toBe("rbxassetid://11")
			t.expect(view.Deals[1].Price.Text).toBe(ShopView.NoPriceText) -- (audit client_ui_meta#5)
			t.expect(view.Deals[3].Price.Text).toBe(ShopView.NoPriceText)
			t.expect(#view.Packs).toBe(3)
			t.expect(view.Packs[1].Name).toBe("500 Gems")
			t.expect(view.Packs[2].Name).toBe("1,200 Gems")
			t.expect(view.Packs[3].Name).toBe("3,000 Gems")
			t.expect(view.Packs[3].Gems).toBe(3000)
			t.expect(view.Packs[3].Tag).toBe("BEST VALUE")
			t.expect(view.Packs[1].Price.Text).toBe(ShopView.NoPriceText) -- (audit client_ui_meta#5)
			-- the requests each key sends
			t.expect(targets.Featured.Request).toEqual({ Kind = "Buy", BundleId = "TestBundle" })
			t.expect(targets.Deal1.Request).toEqual({ Kind = "Deal", DealId = "DealA" })
			t.expect(targets.Pack3.Request).toEqual({ Kind = "Pack", PackId = "Gems3000" })
			t.expect(targets.Pack3.Gems).toBe(3000)
			-- what Inspect opens: the bundle room, a skin's try-out, nothing for packs
			t.expect(targets.Featured.Inspect).toEqual({ BundleId = "TestBundle" })
			t.expect(targets.Deal1.Inspect).toEqual({ ItemId = "InkAK", SkinId = "InkAK_Cactus", Name = "CACTUS GUN" })
			t.expect(targets.Deal2.Inspect).toEqual({ BundleId = "TestBundle" })
			t.expect(targets.Pack1.Inspect).toBeNil()
		end)

		t.it("puts every price in its state: Buy, Owned, Soon (product id 0 live, no store), Wait, the Studio test", function()
			local w = world()
			-- the store's own price wins over the list price
			local store = ShopView.readStore({ Bundles = { TestBundle = { PriceRobux = 749, OnSale = true, Owned = false, Purchasable = true } } })
			local view = build(w, { Store = store })
			t.expect(view.Featured.Price.Text).toBe("R$ 749")
			-- live: product id 0 = SOON (D10)
			view = build(w)
			t.expect(view.Deals[2].Price.State).toBe("Soon")
			t.expect(view.Deals[2].Price.Text).toBe("SOON")
			t.expect(view.Packs[2].Price.State).toBe("Soon")
			-- Studio with StudioTestPurchases: the ListPrice text, buyable, Test
			w.Studio = true
			w.Catalog = fakeCatalog(true)
			view = build(w)
			t.expect(view.Deals[2].Price.State).toBe("Buy")
			t.expect(view.Deals[2].Price.Text).toBe("R$ 449")
			t.expect(view.Deals[2].Price.Test).toBe(true)
			t.expect(view.Packs[2].Price.Text).toBe("R$ 219")
			t.expect(view.Deals[1].Price.Test).toBe(false) -- a real product id: Roblox's own prompt
			-- Studio without the switch: SOON as live
			w.Catalog = fakeCatalog(false)
			view = build(w)
			t.expect(view.Deals[2].Price.State).toBe("Soon")
			w.Studio = false
			-- no store request yet: SOON everywhere
			view = build(w, { Ready = false })
			t.expect(view.Featured.Price.State).toBe("Soon")
			t.expect(view.Deals[1].Price.State).toBe("Soon")
			t.expect(view.Packs[1].Price.State).toBe("Soon")
			-- the open prompt's key waits
			view = build(w, { Pending = "Pack1" })
			t.expect(view.Packs[1].Price.State).toBe("Wait")
			t.expect(view.Packs[1].Price.Text).toBe(ShopView.NoPriceText) -- (audit client_ui_meta#5)
			t.expect(view.Packs[3].Price.State).toBe("Buy")
			-- owned: the profile owns every skin of the bundle / the deal's skin; the store says so; a local mark
			w.Data = lobbyData({ Owned = { InkAK = { InkAK_Koi = true, InkAK_Cactus = true }, InkPistol = { InkPistol_Koi = true } } })
			view = build(w)
			t.expect(view.Featured.Price.State).toBe("Owned")
			t.expect(view.Featured.Price.Text).toBe(ShopView.OwnedText)
			t.expect(view.Deals[1].Price.State).toBe("Owned")
			t.expect(view.Deals[2].Price.State).toBe("Owned") -- the bundle deal
			t.expect(view.Deals[3].Price.State).toBe("Buy")
			w.Data = lobbyData()
			view = build(w, { Owned = { ["Deal:DealC"] = true } })
			t.expect(view.Deals[3].Price.State).toBe("Owned")
			store = ShopView.readStore({ Bundles = { TestBundle = { Owned = true } } })
			view = build(w, { Store = store })
			t.expect(view.Featured.Price.State).toBe("Owned")
			-- the store says it can't be bought (not on sale): SOON
			store = ShopView.readStore({ Bundles = { TestBundle = { Owned = false, OnSale = false, Purchasable = false } } })
			view = build(w, { Store = store })
			t.expect(view.Featured.Price.State).toBe("Soon")
			-- packs are never owned
			view = build(w, { Owned = { ["Pack:Gems500"] = true } })
			t.expect(view.Packs[1].Price.State).toBe("Buy")
		end)

		t.it("falls back without ShopCatalog: today's bundle, three SOON deals, the plan's packs", function()
			local w = world()
			w.Catalog = nil
			local view, targets = build(w)
			t.expect(view.Featured.Title).toBe("TEST BUNDLE")
			t.expect(#view.Deals).toBe(3)
			for index = 1, 3 do
				t.expect(view.Deals[index].Price.State).toBe("Soon")
				t.expect(targets["Deal" .. index].Placeholder).toBe(true)
				t.expect(targets["Deal" .. index].Inspect).toBeNil()
			end
			t.expect(view.Packs[1].Name).toBe("500 Gems")
			t.expect(view.Packs[3].Gems).toBe(3000)
			t.expect(view.Packs[1].Price.State).toBe("Soon") -- product id 0, live
			-- a map of packs with PackOrder, and an array of deals with Id, read the same
			local catalog = fakeCatalog(false)
			catalog.Packs = { B = { Gems = 1200, ProductId = 2 }, A = { Gems = 500, ProductId = 1 }, C = { Gems = 3000, ProductId = 3 } }
			catalog.PackOrder = { "A", "B", "C" }
			catalog.DealPool = { { Id = "DealA", Name = "X", ProductId = 1 }, { Id = "DealB", Name = "Y", ProductId = 2 }, { Id = "DealC", Name = "Z", ProductId = 3 } }
			w.Catalog = catalog
			view = build(w)
			t.expect(view.Packs[2].Gems).toBe(1200)
			t.expect(view.Packs[2].Id).toBe("B")
			t.expect(view.Deals[3].Name).toBe("Z")
		end)

		t.it("reads the store's answers and matches them to the open purchase", function()
			local w = world()
			local _, targets = build(w)
			local r = ShopView.readResult({ Ok = true, Kind = "Pack", PackId = "Gems500", Gems = 500 })
			t.expect(r.Ok).toBe(true)
			t.expect(r.Gems).toBe(500)
			t.expect(ShopView.matches(targets.Pack1, r)).toBe(true)
			t.expect(ShopView.matches(targets.Pack2, r)).toBe(false)
			t.expect(ShopView.matches(targets.Deal1, r)).toBe(false)
			t.expect(ShopView.matches(targets.Featured, ShopView.readResult({ Ok = true, Action = "Buy", BundleId = "TestBundle" }))).toBe(true)
			t.expect(ShopView.matches(targets.Deal2, ShopView.readResult({ Ok = true, BundleId = "TestBundle" }))).toBe(true)
			t.expect(ShopView.matches(targets.Deal1, ShopView.readResult({ Ok = false, DealId = "DealA", Reason = "Busy" }))).toBe(true)
			t.expect(ShopView.matches(targets.Featured, ShopView.readResult({ Ok = false, Reason = "Busy" }))).toBe(true) -- no id: the open one
			t.expect(ShopView.matches(targets.Featured, ShopView.readResult({ Ok = true, Action = "Gift", BundleId = "TestBundle" }))).toBe(false)
			t.expect(ShopView.phaseOf(ShopView.readResult({ Ok = true }))).toBe("Granted")
			t.expect(ShopView.phaseOf(ShopView.readResult({ Ok = false, Reason = "Cancelled" }))).toBe("Cancelled")
			t.expect(ShopView.phaseOf(ShopView.readResult({ Ok = false, Reason = "NoProduct" }))).toBe("Soon")
			t.expect(ShopView.phaseOf(ShopView.readResult({ Ok = false, Reason = "Failed" }))).toBe("Failed")
			t.expect(ShopView.reasonText("Cancelled")).toBeNil()
			t.expect(ShopView.reasonText("Busy")).toBe("Please wait a moment")
			t.expect(ShopView.reasonText("Brand new")).toBe(ShopView.reasonText("Failed"))
			local store = ShopView.readStore({ Bundles = { X = { PriceRobux = 5, Owned = "no" } }, Packs = { Gems500 = { PriceRobux = 99 } } })
			t.expect(store.Known).toBe(true)
			t.expect(store.Bundles.X.PriceRobux).toBe(5)
			t.expect(store.Bundles.X.Owned).toBeNil()
			t.expect(store.Packs.Gems500.PriceRobux).toBe(99)
		end)

		t.it("counts the D18 badge: today's deals new since the last visit, not owned", function()
			local deals = {
				{ Id = "DealA", Owned = false, Placeholder = false },
				{ Id = "DealB", Owned = true, Placeholder = false },
				{ Id = "DealC", Owned = false, Placeholder = false },
			}
			t.expect(ShopView.badge(deals, 5, nil)).toBe(2) -- never visited: every unowned deal
			t.expect(ShopView.badge(deals, 5, { Day = 5, Ids = {} })).toBe(0) -- visited today
			t.expect(ShopView.badge(deals, 5, { Day = 4, Ids = { "DealC", "DealZ" } })).toBe(1) -- C was there yesterday
			t.expect(ShopView.badge({ { Id = "Soon1", Owned = false, Placeholder = true } }, 5, nil)).toBe(0)
			-- nothing to buy yet (SOON: no product on a live server): no badge
			t.expect(ShopView.badge({ { Id = "DealA", Owned = false, Placeholder = false, Buyable = false } }, 5, nil)).toBe(0)
			-- from a build: B is SOON live (product id 0), A and C count
			local w = world()
			local _, targets = build(w)
			local list = ShopView.dealsOf(targets)
			t.expect(#list).toBe(3)
			t.expect(list[2].Buyable).toBe(false)
			t.expect(ShopView.badge(list, 20000, nil)).toBe(2)
			t.expect(ShopView.badge(list, 20000, { Day = 20001, Ids = {} })).toBe(0) -- a later day: no badge
		end)

		t.it("reads D18's visit from the profile's Seen keys (Shop:<day>), the newest one", function()
			t.expect(ShopView.seenKey(20761)).toBe("Shop:20761")
			t.expect(ShopView.seenDay({ ["Skin:InkAK_Koi"] = true, ["Shop:20000"] = true, ["Shop:19998"] = true })).toBe(20000)
			t.expect(ShopView.seenDay({ "Passive:InkAK.QuickMag", "Shop:5" })).toBe(5) -- the profile's own list
			t.expect(ShopView.seenDay({ ["Shop:abc"] = true, ["Shopping:7"] = true, ["Shop:9x"] = true })).toBeNil()
			t.expect(ShopView.seenDay({})).toBeNil()
			t.expect(ShopView.seenDay(nil)).toBeNil()
			-- the last visit: the profile's day with that day's deals, unless the session's is newer
			local catalog = fakeCatalog(false)
			local visit = ShopView.lastVisit(catalog, 19999, nil) :: any
			t.expect(visit.Day).toBe(19999)
			t.expect(visit.Ids).toEqual({ "DealD", "DealE", "DealC" })
			local session = { Day = 20000, Ids = { "DealA" } }
			t.expect(ShopView.lastVisit(catalog, 19999, session)).toBe(session)
			t.expect(ShopView.lastVisit(catalog, nil, session)).toBe(session)
			t.expect(ShopView.lastVisit(catalog, nil, nil)).toBeNil()
		end)
	end)

	t.describe("ShopController", function()
		local w: any, env: any, binder: any

		t.beforeEach(function()
			w, env = world()
			binder = fakeBinder()
			ShopController:UseEnv(env)
			ShopController:UseBinder(binder)
		end)

		t.afterEach(function()
			ShopController:Stop()
			ShopController.PersistVisit = true
		end)

		-- the Shop up and in view, no calls recorded yet (its first view's RequestMarkSeen cleared too)
		local function open()
			ShopController:SetShown(true)
			ShopController:Step(0, w.Clock)
			table.clear(binder.Calls)
			table.clear(w.Fired)
		end

		local function marks(): { any }
			local out = {}
			for _, entry in w.Fired do
				if entry[1] == "RequestMarkSeen" then
					table.insert(out, entry[2])
				end
			end
			return out
		end

		local function purchases(): { { any } }
			local out = {}
			for _, entry in binder.Calls do
				if entry[1] == "Purchase" then
					table.insert(out, entry)
				end
			end
			return out
		end

		t.it("is a client Loader unit after UiScreens that never yields on require", function()
			t.expect(ShopController.Name).toBe("ShopController")
			t.expect(table.find(ShopController.Dependencies, "UiScreens")).never.toBeNil()
			for _, name in { "Init", "Start", "Bind", "Open", "OpenAtPacks", "Buy", "InspectItem", "GetBadge", "GetState", "Inspect", "Step", "HandleBack", "IsLive" } do
				t.expect(type(ShopController[name])).toBe("function")
			end
			t.expect(ShopController.BadgeChanged).never.toBeNil()
			t.expect(ShopController.ScreenName).toBe("WeaponShopScreen")
		end)

		t.it("Bind gives the binder its actions and the data at once", function()
			ShopController:UseBinder(nil)
			local b = fakeBinder()
			local actions = ShopController:Bind(b)
			for _, name in { "OnBuy", "OnInspect", "OnPlus", "OnBack" } do
				t.expect(type(actions[name])).toBe("function")
			end
			t.expect(b:last("SetActions")[2]).toBe(actions)
			t.expect(b:count("SetShop")).toBe(1)
			t.expect(b:view().Featured.Title).toBe("TEST BUNDLE")
			t.expect(b:last("SetCounters")).toEqual({ "SetCounters", 143879, 0 })
			-- the actions drive the controller
			t.expect(actions.OnBack()).toBe(false) -- nothing to cancel: the binder closes itself
			actions.OnBuy("Pack1")
			t.expect(w.Fired[1]).toEqual({ "RequestStorePurchase", { Kind = "Pack", PackId = "Gems500" } })
			actions.OnPlus("Gems")
			t.expect(b:count("PointAtPacks")).toBe(1)
			actions.OnInspect("Featured")
			t.expect(w.Rooms).toEqual({}) -- a purchase is open: no room
		end)

		t.it("buys the Featured, a deal and a pack with the right requests", function()
			open()
			t.expect((ShopController:Buy("Featured"))).toBe(true)
			t.expect(w.Fired[1]).toEqual({ "RequestStorePurchase", { Kind = "Buy", BundleId = "TestBundle" } })
			t.expect(purchases()[1]).toEqual({ "Purchase", "Featured", "Prompt", { Kind = "Featured", Studio = false } })
			t.expect(binder:view().Featured.Price.State).toBe("Wait")
			ShopController:HandleNotify(storeResult({ Ok = false, Action = "Buy", BundleId = "TestBundle", Reason = "Cancelled" }))
			t.expect(binder:last("Purchase")[3]).toBe("Cancelled")
			t.expect(binder:view().Featured.Price.State).toBe("Buy")
			w.Clock += 1.5 -- past the spacing
			t.expect((ShopController:Buy("Deal1"))).toBe(true)
			t.expect(w.Fired[2]).toEqual({ "RequestStorePurchase", { Kind = "Deal", DealId = "DealA" } })
			ShopController:HandleNotify(storeResult({ Ok = true, Kind = "Deal", DealId = "DealA" }))
			local granted = binder:last("Purchase")
			t.expect(granted[2]).toBe("Deal1")
			t.expect(granted[3]).toBe("Granted")
			t.expect(granted[4].Owned).toBe(true)
			t.expect(binder:view().Deals[1].Price.State).toBe("Owned") -- ✓ OWNED before the catalog says so
			w.Clock += 1.5
			t.expect((ShopController:Buy("Pack3"))).toBe(true)
			t.expect(w.Fired[3]).toEqual({ "RequestStorePurchase", { Kind = "Pack", PackId = "Gems3000" } })
			ShopController:HandleNotify(storeResult({ Ok = true, Kind = "Pack", PackId = "Gems3000", Gems = 3000 }))
			granted = binder:last("Purchase")
			t.expect(granted[3]).toBe("Granted")
			t.expect(granted[4].Gems).toBe(3000)
			-- the gems show at once and stay until the profile has them
			t.expect(binder:last("SetCounters")).toEqual({ "SetCounters", 143879, 3000 })
			w.Data = lobbyData({ Gems = 3000 })
			w.Clock += 1
			ShopController:Step(0, w.Clock)
			t.expect(ShopController:Inspect().GemsHold).toBeNil()
			t.expect(binder:view().Packs[3].Price.State).toBe("Buy") -- packs can be bought again
		end)

		t.it("keeps the gem counter at its old total while a purchase is pending, when the profile has the gems first", function()
			-- (lead, 2026-11-05 live playtest) the profile reached the client ~1.2 s before the store's answer: the counter counted
			-- up at once, then the landing gems counted again (570 -> 1,070 -> 1,385 -> 1,070)
			open()
			t.expect((ShopController:Buy("Pack1"))).toBe(true)
			t.expect(binder:view().Gems).toBe(0)
			w.Data = lobbyData({ Gems = 500 })
			ShopController:HandleProfile()
			ShopController:Step(0, w.Clock)
			t.expect(binder:view().Gems).toBe(0) -- held: the binder counts the gems in as they land (E6 / E7)
			t.expect(binder:count("SetCounters")).toBe(0)
			ShopController:HandleNotify(storeResult({ Ok = true, Kind = "Pack", PackId = "Gems500", Gems = 500 }))
			t.expect(binder:last("Purchase")[3]).toBe("Granted")
			t.expect(binder:last("Purchase")[4].Gems).toBe(500)
			t.expect(binder:last("SetCounters")).toEqual({ "SetCounters", 143879, 500 })
			-- the Purchase call comes first: the binder's flight holds the new total and lands on it
			local purchaseAt, countersAt = 0, 0
			for i, entry in binder.Calls do
				if entry[1] == "Purchase" and entry[3] == "Granted" then
					purchaseAt = i
				elseif entry[1] == "SetCounters" and entry[3] == 500 then
					countersAt = i
				end
			end
			t.expect(purchaseAt > 0 and purchaseAt < countersAt).toBe(true)
		end)

		t.it("answers SOON, owned, busy and spacing presses without a request", function()
			open()
			t.expect(select(2, ShopController:Buy("Deal2"))).toBe("Soon") -- product id 0 on a live server
			t.expect(purchases()[1]).toEqual({ "Purchase", "Deal2", "Soon", { Kind = "Deal", Text = ShopView.reasonText("NoProduct") } })
			w.Data = lobbyData({ Owned = { InkAK = { InkAK_Cactus = true } } })
			ShopController:Step(0, w.Clock + 1)
			t.expect(select(2, ShopController:Buy("Deal1"))).toBe("Owned")
			t.expect(binder:last("Notice")[2]).toBe(ShopView.reasonText("AlreadyOwned"))
			t.expect(select(2, ShopController:Buy("Nope"))).toBe("Unknown")
			t.expect((ShopController:Buy("Pack1"))).toBe(true)
			t.expect(select(2, ShopController:Buy("Pack1"))).toBe("Waiting") -- its own price again: ignored
			t.expect(select(2, ShopController:Buy("Pack3"))).toBe("Busy") -- another one: refused
			t.expect(binder:last("Purchase")[4].Reason).toBe("Busy")
			t.expect(#w.Fired).toBe(1)
			ShopController:HandlePromptFinished(ME, 501, false) -- Roblox's prompt closed: cancelled at once
			t.expect(binder:last("Purchase")[3]).toBe("Cancelled")
			t.expect(select(2, ShopController:Buy("Pack3"))).toBe("Busy") -- under a second after the last request
			t.expect(binder:last("Purchase")[4].Text).toBe("Please wait a moment")
			t.expect(#w.Fired).toBe(1)
			w.Clock += 1.1
			t.expect((ShopController:Buy("Pack3"))).toBe(true)
			t.expect(#w.Fired).toBe(2)
			-- the profile not loaded
			ShopController:HandleNotify(storeResult({ Ok = false, PackId = "Gems3000", Reason = "Failed" }))
			w.Clock += 2
			w.Data = { Source = "None", Coins = 0, Owned = {} }
			t.expect(select(2, ShopController:Buy("Pack1"))).toBe("NotLoaded")
		end)

		t.it("turns the store's answers, Roblox's prompt and the timeout into Purchase phases", function()
			open()
			-- a refusal with its notice line
			ShopController:Buy("Deal3")
			ShopController:HandleNotify(storeResult({ Ok = false, DealId = "DealC", Reason = "NotOnSale" }))
			local failed = binder:last("Purchase")
			t.expect(failed[3]).toBe("Failed")
			t.expect(failed[4].Text).toBe(ShopView.reasonText("NotOnSale"))
			-- NoProduct: SOON, not an error
			w.Clock += 2
			ShopController:Buy("Deal3")
			ShopController:HandleNotify(storeResult({ Ok = false, DealId = "DealC", Reason = "NoProduct" }))
			t.expect(binder:last("Purchase")[3]).toBe("Soon")
			-- another key's answer doesn't close this one; a gift's never does
			w.Clock += 2
			ShopController:Buy("Pack1")
			ShopController:HandleNotify(storeResult({ Ok = true, PackId = "Gems3000", Gems = 3000 }))
			ShopController:HandleNotify(storeResult({ Ok = false, Action = "Gift", BundleId = "TestBundle", Reason = "Cancelled" }))
			t.expect(ShopController:GetState().Pending).toBe("Pack1")
			-- Roblox's prompt said purchased: the grant is awaited, then it lands
			ShopController:HandlePromptFinished(ME, 999, false) -- another product: ignored
			ShopController:HandlePromptFinished(ME, 501, true)
			t.expect(ShopController:Inspect().Pending.Phase).toBe("Paid")
			ShopController:HandleNotify(storeResult({ Ok = true, Kind = "Pack", PackId = "Gems500", Gems = 500 }))
			t.expect(binder:last("Purchase")[3]).toBe("Granted")
			-- no answer at all: cancelled after the prompt timeout
			w.Clock += 2
			ShopController:Buy("Deal1")
			ShopController:Step(0, w.Clock + ShopController.PromptTimeout - 1)
			t.expect(ShopController:GetState().Pending).toBe("Deal1")
			ShopController:Step(0, w.Clock + ShopController.PromptTimeout + 0.1)
			local timedOut = binder:last("Purchase")
			t.expect(timedOut[3]).toBe("Cancelled")
			t.expect(timedOut[4].Reason).toBe("Timeout")
			t.expect(ShopController:GetState().Pending).toBeNil()
			-- paid but the grant never came: a "still processing" line, the price free again
			w.Clock += ShopController.PromptTimeout + 2
			ShopController:Buy("Deal1")
			ShopController:HandlePromptFinished(ME, 111, true)
			ShopController:Step(0, w.Clock + ShopController.GrantWait + 0.1)
			t.expect(binder:last("Purchase")[4].Reason).toBe("Processing")
			-- a grant answered after that (or bought elsewhere) still reads owned
			ShopController:HandleNotify(storeResult({ Ok = true, Kind = "Deal", DealId = "DealA" }))
			t.expect(binder:view().Deals[1].Price.State).toBe("Owned")
			-- the request couldn't be sent
			w.Clock += 200
			w.FireOk = false
			ShopController:Buy("Deal3")
			t.expect(binder:last("Purchase")[3]).toBe("Failed")
			t.expect(binder:last("Purchase")[4].Reason).toBe("Unavailable")
		end)

		t.it("reads a deal refunded in gems (owned meanwhile) and a pack's Balance", function()
			open()
			ShopController:Buy("Deal1")
			ShopController:HandleNotify(storeResult({ Ok = true, Kind = "Deal", Action = "Buy", DealId = "DealA", Reason = "Refunded", Gems = 149, Balance = 149 }))
			local granted = binder:last("Purchase")
			t.expect(granted[3]).toBe("Granted")
			t.expect(granted[4].Owned).toBe(true)
			t.expect(granted[4].Refunded).toBe(true)
			t.expect(granted[4].Gems).toBe(149)
			t.expect(granted[4].Text).toBe(ShopView.reasonText("Refunded"))
			t.expect(binder:last("SetCounters")).toEqual({ "SetCounters", 143879, 149 })
			t.expect(binder:view().Deals[1].Price.State).toBe("Owned")
			w.Clock += 2
			ShopController:Buy("Pack1")
			ShopController:HandleNotify(storeResult({ Ok = true, Kind = "Pack", Action = "Buy", PackId = "Gems500", Gems = 500, Balance = 649, Simulated = true }))
			t.expect(binder:last("Purchase")[4].Gems).toBe(500)
			t.expect(binder:last("Purchase")[4].Simulated).toBe(true)
			t.expect(binder:last("SetCounters")).toEqual({ "SetCounters", 143879, 649 })
			-- the hold ends when it runs out, even if the profile never says so
			ShopController:Step(0, w.Clock + ShopController.GemsHold + 1)
			t.expect(binder:last("SetCounters")).toEqual({ "SetCounters", 143879, 0 })
		end)

		t.it("follows the server's StudioTest switch in Studio", function()
			w.Studio = true
			w.Catalog = fakeCatalog(true)
			ShopController:Step(0, w.Clock)
			t.expect(binder:view().Deals[2].Price.State).toBe("Buy")
			ShopController:HandleNotify({ Kind = "StoreCatalog", Data = { Bundles = {}, Deals = {}, Packs = {}, StudioTest = false, Day = 20000 } })
			t.expect(binder:view().Deals[2].Price.State).toBe("Soon")
			ShopController:HandleNotify({ Kind = "StoreCatalog", Data = { StudioTest = true } })
			t.expect(binder:view().Deals[2].Price.State).toBe("Buy")
		end)

		t.it("runs a Studio test purchase through the stand-in prompt (product id 0 + StudioTestPurchases)", function()
			w.Studio = true
			w.Catalog = fakeCatalog(true)
			ShopController:Step(0, w.Clock)
			open()
			t.expect((ShopController:Buy("Deal2"))).toBe(true)
			t.expect(purchases()[1]).toEqual({ "Purchase", "Deal2", "Prompt", { Kind = "Deal", Studio = true } })
			t.expect(#w.StandIns).toBe(0) -- it comes PromptDelay after the press
			ShopController:Step(0, w.Clock + ShopController.PromptDelay + 0.01)
			t.expect(#w.StandIns).toBe(1)
			t.expect(w.StandIns[1].Name).toBe("KOI BUNDLE")
			t.expect(w.StandIns[1].PriceText).toBe("R$ 449")
			-- CANCEL never reaches the server
			w.StandIns[1].OnCancel()
			t.expect(binder:last("Purchase")[3]).toBe("Cancelled")
			t.expect(w.StandInOpen).toBe(false)
			t.expect(#w.Fired).toBe(0)
			-- Back / B cancels it too (the binder asks first)
			ShopController:Buy("Deal2")
			ShopController:Step(0, w.Clock + 1)
			t.expect(ShopController:HandleBack()).toBe(true)
			t.expect(binder:last("Purchase")[3]).toBe("Cancelled")
			t.expect(ShopController:HandleBack()).toBe(false)
			-- BUY sends the normal request; the server's StoreSimulate path answers
			ShopController:Buy("Pack2")
			ShopController:Step(0, w.Clock + 1)
			w.StandIns[#w.StandIns].OnBuy()
			t.expect(w.Fired[1]).toEqual({ "RequestStorePurchase", { Kind = "Pack", PackId = "Gems1200" } })
			t.expect(w.StandInOpen).toBe(false)
			ShopController:HandleNotify(storeResult({ Ok = true, Kind = "Pack", PackId = "Gems1200", Gems = 1200 }))
			t.expect(binder:last("Purchase")[3]).toBe("Granted")
			t.expect(binder:last("Purchase")[4].Gems).toBe(1200)
			-- the Shop going away takes an open stand-in with it
			w.Clock += 2
			ShopController:Buy("Deal2")
			ShopController:Step(0, w.Clock + 1)
			t.expect(w.StandInOpen).toBe(true)
			ShopController:SetShown(false)
			t.expect(w.StandInOpen).toBe(false)
			t.expect(binder:last("Purchase")[3]).toBe("Cancelled")
		end)

		t.it("ticks the timers each second and sends the view only when it changes", function()
			open()
			ShopController:Step(0, w.Clock + 1)
			t.expect(binder:count("SetShop")).toBe(0) -- nothing changed within the minute
			w.Unix += 60
			ShopController:Step(0, w.Clock + 2)
			t.expect(binder:count("SetShop")).toBe(1)
			t.expect(binder:view().RefreshText).toBe("REFRESH IN 5H 11M")
			t.expect(binder:view().Featured.EndsText).toBe("ENDS IN 2D 14H")
			-- the profile changed: rebuilt on the next frame, counters too
			w.Data = lobbyData({ Coins = 150000 })
			ShopController:HandleProfile()
			ShopController:Step(0, w.Clock + 2.1)
			t.expect(binder:last("SetCounters")).toEqual({ "SetCounters", 150000, 0 })
		end)

		t.it("flips the deals at 00:00 UTC (a new Day for the binder's M7)", function()
			open()
			w.Unix = DAY_START + DAY - 1
			ShopController:Step(0, w.Clock + 1)
			t.expect(binder:view().Day).toBe(20000)
			t.expect(binder:view().RefreshText).toBe("REFRESH IN 1M")
			w.Unix = DAY_START + DAY + 1
			ShopController:Step(0, w.Clock + 2)
			local view = binder:view()
			t.expect(view.Day).toBe(20001)
			t.expect(view.Deals[1].Id).toBe("DealD")
			t.expect(view.Deals[2].Id).toBe("DealE")
			t.expect(view.RefreshText).toBe("REFRESH IN 23H 59M")
			-- a purchase open on a deal that flipped away still answers on its own key
			w.Clock += 5
			ShopController:Buy("Deal3")
			t.expect(w.Fired[#w.Fired][2]).toEqual({ Kind = "Deal", DealId = "DealC" })
		end)

		t.it("counts the badge from the deals and clears it on a visit, then counts the next day's new ones", function()
			local seen: { number } = {}
			local connection = ShopController.BadgeChanged:Connect(function(n: number)
				table.insert(seen, n)
			end)
			ShopController:Step(0, w.Clock)
			t.expect(ShopController:GetBadge()).toBe(2) -- never visited: A and C (B is SOON on a live server)
			w.Data = lobbyData({ Owned = { InkAK = { InkAK_Cactus = true } } }) -- deal A owned meanwhile
			ShopController:Step(0, w.Clock + 1)
			t.expect(ShopController:GetBadge()).toBe(1)
			t.expect(seen[#seen]).toBe(1)
			ShopController:SetShown(true)
			t.expect(ShopController:GetBadge()).toBe(0)
			t.expect(seen[#seen]).toBe(0)
			ShopController:SetShown(false)
			w.Unix = DAY_START + DAY + 10 -- the next day: D, E new, C was there at the visit
			ShopController:Step(0, w.Clock + 2)
			t.expect(ShopController:GetBadge()).toBe(2)
			t.expect(seen[#seen]).toBe(2)
			-- the day flips while the Shop is up: it's seen
			ShopController:SetShown(true)
			w.Unix = DAY_START + 2 * DAY + 10
			ShopController:Step(0, w.Clock + 3)
			t.expect(ShopController:GetBadge()).toBe(0)
			connection:Disconnect()
		end)

		t.it("keeps D18's visit in the profile: RequestMarkSeen Shop:<day> once a day, the badge from the Seen keys", function()
			-- the profile visited yesterday: today's buyable deals that weren't there count (A; C was there yesterday, B is
			-- SOON live; the real rotation never repeats a deal from the day before)
			w.Data = lobbyData({ Seen = { ["Shop:19999"] = true, ["Skin:InkAK_Koi"] = true } })
			ShopController:Step(0, w.Clock)
			t.expect(ShopController:GetBadge()).toBe(1)
			-- the Shop comes into view: the visit goes to the profile once, the badge clears at once
			ShopController:SetShown(true)
			t.expect(ShopController:GetBadge()).toBe(0)
			t.expect(marks()).toEqual({ { Keys = { "Shop:20000" } } })
			ShopController:SetShown(false)
			ShopController:SetShown(true)
			ShopController:Step(0, w.Clock + 1)
			t.expect(#marks()).toBe(1) -- once a day
			ShopController:SetShown(false)
			-- a rejoin (a fresh session) the same day: the profile's Shop:<today> keeps the badge at 0, nothing is sent
			ShopController:Stop()
			ShopController:UseEnv(env)
			ShopController:UseBinder(binder)
			table.clear(w.Fired)
			w.Data = lobbyData({ Seen = { ["Shop:20000"] = true } })
			ShopController:Step(0, w.Clock + 2)
			t.expect(ShopController:GetBadge()).toBe(0)
			ShopController:SetShown(true)
			t.expect(#marks()).toBe(0)
			-- the day flips while the Shop is up: the new day is marked
			w.Unix = DAY_START + DAY + 10
			ShopController:Step(0, w.Clock + 3)
			t.expect(marks()).toEqual({ { Keys = { "Shop:20001" } } })
			ShopController:SetShown(false)
			-- the next day without a visit: the deals that weren't at the last visit count again (A; C was there)
			w.Data = lobbyData({ Seen = { ["Shop:20001"] = true } })
			w.Unix = DAY_START + 2 * DAY + 10
			ShopController:Step(0, w.Clock + 4)
			t.expect(ShopController:GetBadge()).toBe(1)
		end)

		t.it("sends no visit before the profile is loaded; PersistVisit off keeps it to the session", function()
			-- no profile yet: the session remembers the visit, nothing is sent until the profile is there
			w.Data = { Source = "None", Coins = 0, Owned = {} }
			ShopController:SetShown(true)
			t.expect(#marks()).toBe(0)
			t.expect(ShopController:GetBadge()).toBe(0)
			w.Data = lobbyData()
			ShopController:Step(0, w.Clock + 1)
			t.expect(marks()).toEqual({ { Keys = { "Shop:20000" } } })
			-- the switch off: this session only
			ShopController:Stop()
			ShopController:UseEnv(env)
			ShopController:UseBinder(binder)
			table.clear(w.Fired)
			ShopController.PersistVisit = false
			ShopController:SetShown(true)
			t.expect(#marks()).toBe(0)
			t.expect(ShopController:GetBadge()).toBe(0)
			ShopController.PersistVisit = true
		end)

		t.it("OpenAtPacks opens the Shop and points at CURRENCY PACKS once it is in view", function()
			w.Live = false
			t.expect(ShopController:OpenAtPacks()).toBe(false) -- the Group 364 template: the caller keeps its Soon!
			t.expect(#w.Opens).toBe(0)
			w.Live = true
			t.expect(ShopController:OpenAtPacks()).toBe(true)
			t.expect(w.Opens).toEqual({ "Shop" })
			t.expect(binder:count("PointAtPacks")).toBe(0)
			-- the flow shows it under the open wipe: not yet in view
			w.Revealed = false
			ShopController:SetShown(true)
			ShopController:Step(0, w.Clock + 0.3)
			t.expect(binder:count("PointAtPacks")).toBe(0)
			w.Revealed = true
			ShopController:Step(0, w.Clock + 0.5) -- the hole opens
			ShopController:Step(0, w.Clock + 0.5 + ShopController.PointDelay - 0.05)
			t.expect(binder:count("PointAtPacks")).toBe(0)
			ShopController:Step(0, w.Clock + 0.5 + ShopController.PointDelay + 0.01)
			t.expect(binder:count("PointAtPacks")).toBe(1)
			ShopController:Step(0, w.Clock + 3)
			t.expect(binder:count("PointAtPacks")).toBe(1) -- once
			-- already up: at once, no second open
			w.Clock += 5
			t.expect(ShopController:OpenAtPacks()).toBe(true)
			t.expect(binder:count("PointAtPacks")).toBe(2)
			t.expect(#w.Opens).toBe(1)
			-- the Shop never comes: given up
			ShopController:SetShown(false)
			t.expect(ShopController:OpenAtPacks()).toBe(true)
			ShopController:Step(0, w.Clock + ShopController.PointTimeout + 1)
			t.expect(ShopController:Inspect().PointPending).toBe(false)
		end)

		t.it("Open goes through the lobby flow, once", function()
			t.expect(ShopController:Open()).toBe(true)
			t.expect(w.Opens).toEqual({ "Shop" })
			ShopController:SetShown(true)
			t.expect(ShopController:Open()).toBe(true)
			t.expect(#w.Opens).toBe(1)
			w.Lobby = nil
			ShopController:SetShown(false)
			t.expect(ShopController:Open()).toBe(false)
		end)

		t.it("inspects the Featured (bundle room) and a skin deal (try-out), back to the Shop", function()
			open()
			t.expect(ShopController:InspectItem("Featured")).toBe(true)
			t.expect(w.Rooms[1]).toEqual({ BundleId = "TestBundle" })
			t.expect(ShopController:InspectItem("Deal1")).toBe(true)
			t.expect(w.Rooms[2]).toEqual({ ItemId = "InkAK", SkinId = "InkAK_Cactus", Name = "CACTUS GUN" })
			t.expect(ShopController:InspectItem("Pack1")).toBe(false)
			t.expect(#w.Rooms).toBe(2)
			-- no showroom entry yet (the lobby without OpenShowroom): a notice, nothing opens
			w.Lobby = { OpenScreen = w.Lobby.OpenScreen }
			t.expect(ShopController:InspectItem("Featured")).toBe(false)
			t.expect(binder:last("Notice")[2]).toBe("Inspect opens soon")
		end)

		t.it("reports its state for the DevBridge", function()
			open()
			local state = ShopController:Inspect()
			t.expect(state.Live).toBe(true)
			t.expect(state.Bound).toBe(true)
			t.expect(state.Shown).toBe(true)
			t.expect(state.Catalog).toBe("ShopCatalog")
			t.expect(state.Targets.Featured.Text).toBe(ShopView.NoPriceText) -- (audit client_ui_meta#5) no store price yet
			t.expect(state.Binder.Design).toBe("Stand-in")
			t.expect(ShopController:GetState().Day).toBe(20000)
		end)

		if ReplicatedStorage.Shared.Config:FindFirstChild("ShopCatalog") ~= nil then
			t.it("builds a full view from the place's ShopCatalog", function()
				local catalog = require(ReplicatedStorage.Shared.Config:FindFirstChild("ShopCatalog") :: ModuleScript) :: any
				local BundleCatalog = require(ReplicatedStorage.Shared.Config.BundleCatalog) :: any
				local view, targets = ShopView.build({
					Catalog = catalog,
					Bundles = BundleCatalog,
					Store = ShopView.emptyStore(),
					Data = lobbyData(),
					Now = os.time(),
					Studio = true,
					Ready = true,
				})
				t.expect(#view.Deals).toBe(3)
				t.expect(#view.Packs).toBe(3)
				for _, key in ShopView.Keys do
					t.expect(targets[key]).never.toBeNil()
					t.expect(type(targets[key].Price.Text)).toBe("string")
				end
				t.expect(string.sub(view.RefreshText, 1, 11)).toBe("REFRESH IN ")
			end)
		else
			t.skip("builds a full view from the place's ShopCatalog (not in the place yet)", function() end)
		end
	end)
end
