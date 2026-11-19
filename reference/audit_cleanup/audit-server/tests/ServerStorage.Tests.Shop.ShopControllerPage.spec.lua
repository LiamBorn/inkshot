--!strict
--[[
	Shop/ShopControllerPage (Shop v2 build, lead, 2026-11-11; reference/shop_v2/build/CONTRACT.md §4.6, §5; PLAN.md D30-D49):
	the page view (ShopView.buildPage: four sections from data, keys, rarity colours, the D48 NEW rule, gem prices, the
	count splat, gift states, the D36 policy gate, fallbacks) and the controller's page flows on a stand-in environment and
	a Design = "Page" binder: gem offers (confirm with odds, BUY, the spend, the toast, not enough on both sides, cancel),
	coin packs (E15 hold), gifts (RequestGiftCheck, the picker rows, OWNED not pickable, search, the gift request, GiftSent),
	the "+" rows (D44), the toast's OPEN, and the 11-05 view for a binder without Design (the rollback). Edit mode only.
]]

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local ShopController = require(Controllers.ShopController) :: any
local ShopView = require(Controllers.ShopController.ShopView) :: any

local ME = 4242
local DAY = 86400
local TODAY = 20000
local NOW = TODAY * DAY + 12 * 3600

local function catalog(withPage: boolean?): any
	local c: any = {
		Featured = { BundleId = "TestBundle", OldPriceText = "1,149", DiscountText = "-30%", ListPrice = 799 },
		DealPool = {
			DealA = { Name = "GOLDEN CARP", Sub = "INK SNIPER SKIN", Rarity = "Epic", ItemId = "InkSniper", SkinId = "GoldenCarp", ProductId = 0, ListPrice = 349 },
			DealB = { Name = "LOTUS", Sub = "INK SHOTGUN SKIN", Rarity = "Rare", ItemId = "InkShotgun", SkinId = "Lotus", ProductId = 0, ListPrice = 279 },
			DealC = { Name = "STENCIL", Sub = "INK PISTOL SKIN", Rarity = "Uncommon", ItemId = "InkPistol", SkinId = "Stencil", ProductId = 0, ListPrice = 199 },
			DealD = { Name = "DUNE", Sub = "INK AK SKIN", Rarity = "Common", ItemId = "InkAK", SkinId = "Dune", ProductId = 0, ListPrice = 149 },
		},
		Packs = {
			{ Id = "Gems500", Gems = 500, Sub = "Gem Pack", ProductId = 0, ListPrice = 99 },
			{ Id = "Gems1200", Gems = 1200, Sub = "+8% Bonus", ProductId = 0, ListPrice = 219 },
			{ Id = "Gems3000", Gems = 3000, Sub = "+24% Bonus", Tag = "POPULAR", ProductId = 0, ListPrice = 479 },
		},
		dealsFor = function(day: number): { string }
			return if day == TODAY then { "DealA", "DealB", "DealC" } else { "DealC", "DealD", "DealB" }
		end,
		dayIndex = function(unix: number): number
			return unix // DAY
		end,
		secondsToReset = function(unix: number): number
			return DAY - (math.floor(unix) % DAY)
		end,
		StudioTestPurchases = true,
	}
	if withPage ~= false then
		table.insert(c.Packs, { Id = "Gems6500", Gems = 6500, Sub = "+43% Bonus", ProductId = 0, ListPrice = 899 })
		table.insert(c.Packs, { Id = "Gems15000", Gems = 15000, Sub = "+65% Bonus", Tag = "BEST VALUE", Wide = true, ProductId = 0, ListPrice = 1799 })
		c.CoinPacks = {
			{ Id = "Coins5000", Coins = 5000, Currency = "Coins", Sub = "Coin Pack", ProductId = 0, ListPrice = 99 },
			{ Id = "Coins12000", Coins = 12000, Currency = "Coins", Sub = "+8% Bonus", ProductId = 0, ListPrice = 219 },
			{ Id = "Coins30000", Coins = 30000, Currency = "Coins", Sub = "+24% Bonus", Tag = "POPULAR", ProductId = 0, ListPrice = 479 },
			{ Id = "Coins65000", Coins = 65000, Currency = "Coins", Sub = "+43% Bonus", ProductId = 0, ListPrice = 899 },
			{ Id = "Coins150000", Coins = 150000, Currency = "Coins", Sub = "+65% Bonus", Tag = "BEST VALUE", Wide = true, ProductId = 0, ListPrice = 1799 },
		}
		c.Offers = {
			{ Id = "NeonArcade", Kind = "Crate", CrateId = "NeonArcade", Count = 1, Gems = 300, Name = "Neon Arcade Crate", Sub = "Weapon Skin Crate", Rarity = "Uncommon", Random = true },
			{ Id = "CosmicVault", Kind = "Crate", CrateId = "CosmicVault", Count = 1, Gems = 600, Name = "Cosmic Vault Crate", Sub = "Weapon Skin Crate", Rarity = "Epic", Tag = "POPULAR", Random = true },
			{ Id = "QuestReroll5", Kind = "Consumable", ConsumableId = "QuestReroll", Count = 5, Gems = 250, Name = "Quest Reroll", Sub = "Swaps a weekly quest", Rarity = "Rare", Tag = "BEST VALUE", CountText = "x5" },
		}
		c.giftable = function(kind: string, _id: string, studio: boolean): boolean
			return studio and (kind == "Bundle" or kind == "Deal" or kind == "Pack")
		end
		c.giftProductId = function(_kind: string, _id: string): number
			return 0
		end
	end
	return c
end

local function bundles(): any
	local list = {
		TestBundle = {
			Id = "TestBundle",
			DisplayName = "KOI",
			Items = { { ItemId = "InkAK", SkinId = "InkAK_Koi" }, { ItemId = "InkPistol", SkinId = "InkPistol_Koi" } },
			ProductId = 0,
			GiftProductId = 0,
			StartsAt = NOW - 10 * DAY,
			EndsAt = NOW + 3 * DAY,
		},
	}
	return { Order = { "TestBundle" }, Bundles = list, get = function(id: string?): any
		return if id ~= nil then list[id] else nil
	end }
end

local ITEMS = {
	Skins = { GoldenCarp = { DisplayName = "Golden Carp" }, Lotus = { DisplayName = "Lotus" }, Stencil = { DisplayName = "Stencil" } },
	Items = { InkSniper = { DisplayName = "Ink Sniper" }, InkShotgun = { DisplayName = "Ink Shotgun" }, InkPistol = { DisplayName = "Ink Pistol" } },
}
local CRATES = {
	oddsOf = function(id: string): any
		return if id == "CosmicVault"
			then { { Tier = "Common", Percent = 35 }, { Tier = "Uncommon", Percent = 30 }, { Tier = "Rare", Percent = 18 }, { Tier = "Epic", Percent = 11 }, { Tier = "Legendary", Percent = 6 } }
			else { { Tier = "Common", Percent = 45 } }
	end,
}

local function pageBinder(design: string?): any
	local b: any = { Design = design, Calls = {}, Views = {} }
	setmetatable(b, {
		__index = function(_self: any, name: string): any
			if type(name) ~= "string" or string.sub(name, 1, 1) == "_" then
				return nil
			end
			return function(self: any, ...: any)
				table.insert(self.Calls, { name, ... })
				if name == "SetShop" then
					table.insert(self.Views, (...))
				end
			end
		end,
	})
	b.Inspect = function(): any
		return { Design = design or "Stand-in" }
	end
	b.last = function(self: any, name: string): { any }?
		for i = #self.Calls, 1, -1 do
			if self.Calls[i][1] == name then
				return self.Calls[i]
			end
		end
		return nil
	end
	b.count = function(self: any, name: string): number
		local n = 0
		for _, call in self.Calls do
			if call[1] == name then
				n += 1
			end
		end
		return n
	end
	b.view = function(self: any): any
		return self.Views[#self.Views]
	end
	return b
end

local function world(): (any, any)
	local w: any = {
		Unix = NOW,
		Clock = 1000,
		Studio = true,
		Catalog = catalog(),
		Data = { Source = "v13", Coins = 143879, Gems = 900, Owned = {}, Seen = { "Shop:19999" } },
		Fired = {},
		Inventory = 0,
		Others = { { UserId = 11, Name = "RexTheRoller", DisplayName = "Rex" }, { UserId = 12, Name = "SplatQueen", DisplayName = "Queen" } },
		Users = { InkDash = 77, MeMyself = ME },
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
		Bundles = bundles,
		Data = function(): any
			return w.Data
		end,
		StoreReady = function(): boolean
			return true
		end,
		Fire = function(name: string, payload: any): (boolean, string?)
			table.insert(w.Fired, { name, payload })
			return true, nil
		end,
		Lobby = function(): any
			return nil
		end,
		IsLive = function(): boolean
			return true
		end,
		Revealed = function(): boolean
			return true
		end,
		Gui = function(): any
			return nil
		end,
		StandIn = function(args: any): any
			w.StandIn = args
			return { Close = function() end, Press = function(_self: any, choice: string): boolean
				if choice == "Buy" then
					args.OnBuy()
				else
					args.OnCancel()
				end
				return true
			end }
		end,
		Motion = function(): any
			return nil
		end,
		Config = function(name: string): any
			return if name == "ItemCatalog" then ITEMS elseif name == "CrateConfig" then CRATES else nil
		end,
		CrateIcons = function(): any
			return { NeonArcade = "rbxassetid://1", CosmicVault = "rbxassetid://2" }
		end,
		Others = function(): any
			return w.Others
		end,
		FindUser = function(text: string): (number?, string?)
			local id = w.Users[text]
			return id, if id ~= nil then text else nil
		end,
		Spawn = function(fn: () -> ())
			fn()
		end,
		GiftCheckReady = function(): boolean
			return true
		end,
		OpenInventory = function(): boolean
			w.Inventory += 1
			return true
		end,
	}
	return w, env
end

local function notify(kind: string, data: any)
	ShopController:HandleNotify({ Kind = kind, Data = data })
end

local function section(view: any, id: string): any
	for _, s in view.Sections do
		if s.Id == id then
			return s
		end
	end
	return nil
end

local OPEN_POLICY = { Policy = { PaidRandomItemsRestricted = false } }

return function(t: TestKit.Context)
	t.describe("ShopView.buildPage", function()
		local function page(w: any, extra: any?): (any, any)
			local input: any = {
				Catalog = w.Catalog, Bundles = bundles(), Store = ShopView.readStore(OPEN_POLICY), Data = w.Data, Now = w.Unix,
				Studio = true, Ready = true, Items = ITEMS, Crates = CRATES, CrateIcons = { NeonArcade = "rbxassetid://1" },
				SeenDays = ShopView.seenDays(w.Data.Seen),
			}
			for key, value in (extra or {}) :: any do
				input[key] = value
			end
			return ShopView.buildPage(input)
		end

		t.it("builds the four sections of CONTRACT §5.2 with their keys, sizes and colours", function()
			local w = world()
			local view, targets = page(w)
			t.expect(view.Version).toBe(2)
			local ids = {}
			for _, s in view.Sections do
				table.insert(ids, s.Id .. ":" .. #s.Cards)
			end
			t.expect(ids).toEqual({ "Deals:3", "Offers:3", "GemPacks:5", "CoinPacks:5" })
			t.expect(section(view, "Deals").Title).toBe("DAILY DEALS")
			t.expect(section(view, "Offers").Title).toBe("CRATES & BOOSTS")
			local deal = section(view, "Deals").Cards[1]
			t.expect({ deal.Key, deal.Name, deal.Sub, deal.Rarity, deal.Tag, deal.Item.WeaponId, deal.Item.SkinId }).toEqual({ "Deal1", "Golden Carp", "Ink Sniper skin", "Epic", "EPIC", "InkSniper", "GoldenCarp" })
			local gems = section(view, "GemPacks").Cards
			t.expect({ gems[5].Key, gems[5].Wide, gems[5].Tag, gems[5].Rarity, gems[5].Item.Pile, gems[5].Amount }).toEqual({ "GemPack5", true, "BEST VALUE", "Rare", "Gem5", 15000 })
			t.expect(gems[1].Wide).toBe(false)
			local coins = section(view, "CoinPacks").Cards
			t.expect({ coins[2].Key, coins[2].Rarity, coins[2].Shine, coins[2].Price.Text, coins[2].Price.Currency }).toEqual({ "CoinPack2", "Legendary", true, "R$ 219", "Robux" })
			t.expect(targets.CoinPack2.Request).toEqual({ Kind = "Pack", PackId = "Coins12000" })
			t.expect(targets.CoinPack2.Currency).toBe("Coins")
			t.expect(targets.GemPack4.Gems).toBe(6500)
		end)

		t.it("prices crates and boosts in gems with the x5 splat and keeps their gift buttons hidden", function()
			local w = world()
			local view, targets = page(w)
			local offers = section(view, "Offers").Cards
			t.expect({ offers[2].Key, offers[2].Name, offers[2].Price.Text, offers[2].Price.Currency, offers[2].Price.State, offers[2].Tag }).toEqual({ "Offer2", "Cosmic Vault Crate", "600", "Gems", "Buy", "POPULAR" })
			t.expect(offers[3].Count).toBe("x5")
			t.expect(offers[1].Item.Image).toBe("rbxassetid://1")
			t.expect(offers[1].Item.Template).toBe("NeonArcade")
			for _, card in offers do
				t.expect(card.Gift.State).toBe("Hidden")
			end
			t.expect(targets.Offer3.Request).toEqual({ Kind = "Offer", OfferId = "QuestReroll5" })
		end)

		t.it("leaves the crates out until the server says paid random items are allowed (D36, fail closed)", function()
			local w = world()
			for _, store in { ShopView.emptyStore(), ShopView.readStore({ Policy = { PaidRandomItemsRestricted = true } }) } do
				local view, targets = page(w, { Store = store })
				local offers = section(view, "Offers").Cards
				t.expect(#offers).toBe(1)
				t.expect(offers[1].Key).toBe("Offer1")
				t.expect(offers[1].Id).toBe("QuestReroll5")
				t.expect(targets.Offer2).toBeNil()
				t.expect(view.Restricted).toBe(true)
			end
		end)

		t.it("tags NEW the deals you haven't seen at an earlier visit (D48); EPIC / LEGENDARY keep their tier tag", function()
			local w = world()
			-- day 19999's deals were C, D, B: today's A is Epic (EPIC), B and C were seen (no tag)
			local view = page(w)
			local tags = {}
			for _, card in section(view, "Deals").Cards do
				table.insert(tags, tostring(card.Tag))
			end
			t.expect(tags).toEqual({ "EPIC", "nil", "nil" })
			-- never visited before: every deal that isn't Epic / Legendary is NEW, all day long
			local fresh = page(w, { SeenDays = {} })
			local freshTags = {}
			for _, card in section(fresh, "Deals").Cards do
				table.insert(freshTags, tostring(card.Tag))
			end
			t.expect(freshTags).toEqual({ "EPIC", "NEW", "NEW" })
			-- a visit today doesn't take NEW away (its first day in your rotation)
			local today = page(w, { SeenDays = { TODAY } })
			t.expect(section(today, "Deals").Cards[3].Tag).toBe("NEW")
		end)

		t.it("shows gift buttons only where the item can be gifted (D34): Studio test gifts on, live without products off", function()
			local w = world()
			local view = page(w)
			t.expect(view.Featured.Gift.State).toBe("Ready")
			t.expect(section(view, "Deals").Cards[1].Gift.State).toBe("Ready")
			t.expect(section(view, "CoinPacks").Cards[1].Gift.State).toBe("Ready")
			local live = page(w, { Studio = false })
			t.expect(live.Featured.Gift.State).toBe("Hidden")
			t.expect(section(live, "GemPacks").Cards[1].Gift.State).toBe("Hidden")
			local off = page(w, { Gifts = false })
			t.expect(off.Featured.Gift.State).toBe("Hidden")
		end)

		t.it("falls back to SOON rows while ShopCatalog has no offers or coin packs", function()
			local w = world()
			w.Catalog = catalog(false)
			local view = page(w)
			t.expect(#section(view, "Offers").Cards).toBe(3) -- the plan's three rows, SOON until the server sells them
			for _, card in section(view, "Offers").Cards do
				t.expect(card.Price.State).toBe("Soon")
			end
			local coins = section(view, "CoinPacks").Cards
			t.expect(#coins).toBe(5)
			t.expect(coins[1].Price.State).toBe("Soon")
			t.expect(coins[5].Wide).toBe(true)
			t.expect(section(view, "GemPacks").Cards[3].Price.Text).toBe("R$ 479") -- the three 11-05 packs still sell
		end)
	end)

	t.describe("ShopController (page)", function()
		local w: any, env: any, binder: any

		t.beforeEach(function()
			w, env = world()
			binder = pageBinder("Page")
			ShopController:UseEnv(env)
			ShopController.PersistVisit = false
			ShopController:Bind(binder)
			notify("StoreCatalog", OPEN_POLICY)
			ShopController:SetShown(true)
			ShopController:Step(0, w.Clock)
			table.clear(binder.Calls)
			table.clear(w.Fired)
		end)

		t.afterEach(function()
			ShopController:Stop()
			ShopController.PersistVisit = true
		end)

		t.it("feeds the page binder a PageView, and a binder without Design the 11-05 view (the rollback)", function()
			t.expect(binder:view().Version).toBe(2)
			t.expect(#binder:view().Sections).toBe(4)
			local old = pageBinder(nil)
			ShopController:Bind(old)
			t.expect(old:view().Version).toBeNil()
			t.expect(#old:view().Deals).toBe(3)
			t.expect(#old:view().Packs).toBe(3)
		end)

		t.it("buys a crate with gems: confirm with the odds, BUY, the spend, the toast with OPEN (M16, D36, D39)", function()
			t.expect((ShopController:Buy("Offer2"))).toBe(true)
			local confirm = binder:last("ConfirmGems")
			t.expect(confirm[2]).toBe("Offer2")
			t.expect({ confirm[3].Name, confirm[3].Price, confirm[3].Balance, #confirm[3].Odds, confirm[3].Odds[5].Rarity, confirm[3].Odds[5].Percent }).toEqual({ "Cosmic Vault Crate", 600, 900, 5, "Legendary", 6 })
			t.expect(#w.Fired).toBe(0) -- nothing reaches the server before BUY
			t.expect(ShopController:Confirm("Offer2", true)).toBe(true)
			t.expect(w.Fired[1]).toEqual({ "RequestStorePurchase", { Kind = "Offer", OfferId = "CosmicVault" } })
			-- the profile drops first: the counter keeps 900 until the gems fly
			w.Data.Gems = 300
			ShopController:HandleProfile()
			ShopController:Step(0, w.Clock)
			t.expect(ShopController:GetState().View.Gems).toBe(900)
			notify("StoreResult", { Ok = true, Kind = "Offer", OfferId = "CosmicVault", Gems = -600, Balance = 300, Granted = { Kind = "Crate", Id = "CosmicVault", Count = 1 } })
			local granted = binder:last("Purchase")
			t.expect({ granted[2], granted[3], granted[4].Gems, granted[4].Balance }).toEqual({ "Offer2", "Granted", -600, 300 })
			local toast = binder:last("Toast")[2]
			t.expect({ toast.Line1, toast.Line2, toast.Action }).toEqual({ "+1 Cosmic Vault Crate", "added to your Inventory", "OPEN" })
			t.expect(binder:last("SetCounters")[3]).toBe(300)
			ShopController:ToastAction(toast.ActionKey)
			t.expect(w.Inventory).toBe(1)
		end)

		t.it("says how many gems are missing instead of confirming (D40), and reads the server's Need", function()
			w.Data.Gems = 100
			ShopController:HandleProfile()
			ShopController:Step(0, w.Clock + 1)
			t.expect((ShopController:Buy("Offer2"))).toBe(false)
			t.expect(binder:last("NotEnough")).toEqual({ "NotEnough", "Offer2", 500 })
			t.expect(binder:count("ConfirmGems")).toBe(0)
			t.expect(#w.Fired).toBe(0)
			-- enough on the client, the server disagrees
			w.Data.Gems = 900
			ShopController:HandleProfile()
			ShopController:Step(0, w.Clock + 2)
			ShopController:Buy("Offer1")
			w.Clock += 5
			ShopController:Confirm("Offer1", true)
			notify("StoreResult", { Ok = false, Kind = "Offer", OfferId = "NeonArcade", Reason = "NotEnough", Need = 40 })
			t.expect(binder:last("NotEnough")).toEqual({ "NotEnough", "Offer1", 40 })
			t.expect(ShopController:GetState().Pending).toBeNil()
		end)

		t.it("lets CANCEL put the price back flat without a request", function()
			ShopController:Buy("Offer3")
			t.expect(ShopController:Confirm("Offer3", false)).toBe(false)
			t.expect(binder:last("Purchase")).toEqual({ "Purchase", "Offer3", "Cancelled", { Kind = "Offer", Reason = "Cancelled" } })
			t.expect(#w.Fired).toBe(0)
			t.expect(ShopController:Confirm("Offer3", true)).toBe(false) -- the confirm is closed
		end)

		t.it("buys a coin pack and holds the coin counter until the profile has the coins (E15)", function()
			t.expect((ShopController:Buy("CoinPack2"))).toBe(true)
			w.Clock += 1
			ShopController:Step(0, w.Clock) -- the Studio stand-in
			t.expect(w.StandIn).never.toBeNil()
			w.StandIn.OnBuy()
			t.expect(w.Fired[1]).toEqual({ "RequestStorePurchase", { Kind = "Pack", PackId = "Coins12000" } })
			notify("StoreResult", { Ok = true, Kind = "Pack", PackId = "Coins12000", Coins = 12000, CoinBalance = 155879, Simulated = true })
			local granted = binder:last("Purchase")
			t.expect({ granted[3], granted[4].Coins, granted[4].Currency }).toEqual({ "Granted", 12000, "Coins" })
			t.expect(binder:last("SetCounters")[2]).toBe(155879)
		end)

		t.it("gifts a deal: who owns it, the picker, OWNED can't be picked, the gift request, GiftSent (M15, D41)", function()
			t.expect(ShopController:Gift("Deal2")).toBe(true)
			t.expect(w.Fired[1]).toEqual({ "RequestGiftCheck", { Kind = "Deal", Id = "DealB" } })
			local picker = binder:last("OpenGiftPicker")[3]
			t.expect(#picker.Rows).toBe(2)
			notify("GiftCheck", { Kind = "Deal", Id = "DealB", Owned = { ["11"] = true } })
			local rows = binder:last("UpdateGiftPicker")[2].Rows
			t.expect({ rows[1].Name, rows[1].Owned, rows[2].Owned }).toEqual({ "RexTheRoller", true, false })
			t.expect(ShopController:GiftPick("Deal2", 11)).toBe(false) -- owns it
			t.expect(ShopController:GiftPick("Deal2", 12)).toBe(true)
			t.expect(binder:count("CloseGiftPicker")).toBe(1)
			w.Clock += 1
			ShopController:Step(0, w.Clock) -- Studio: the stand-in prompt first
			t.expect(string.find(w.StandIn.Name, "SplatQueen", 1, true) ~= nil).toBe(true)
			w.StandIn.OnBuy()
			t.expect(w.Fired[#w.Fired]).toEqual({ "RequestStorePurchase", { Kind = "Gift", DealId = "DealB", RecipientUserId = 12 } })
			notify("StoreResult", { Ok = true, Kind = "Gift", DealId = "DealB", RecipientUserId = 12, RecipientName = "SplatQueen" })
			t.expect(binder:last("GiftSent")).toEqual({ "GiftSent", "Deal2", { Name = "SplatQueen" } })
			t.expect(binder:count("Purchase")).toBe(0) -- the price button never took part
		end)

		t.it("searches any username for the picker and refuses yourself", function()
			ShopController:Gift("Featured")
			t.expect(ShopController:GiftSearch("Featured", "ab")).toBe(false)
			t.expect(ShopController:GiftSearch("Featured", "@InkDash")).toBe(true)
			local rows = binder:last("UpdateGiftPicker")[2].Rows
			t.expect({ rows[3].UserId, rows[3].Searched }).toEqual({ 77, true })
			ShopController:GiftSearch("Featured", "MeMyself")
			t.expect(binder:last("UpdateGiftPicker")[2].Status).toBe(ShopView.pageReasonText("SelfGift"))
			t.expect(ShopController:GiftCancel("Featured")).toBe(true)
			t.expect(ShopController:Inspect().Gift).toBeNil()
		end)

		t.it("points each + at its own row (D44)", function()
			local actions = ShopController:Bind(binder)
			actions.OnPlus("Coins")
			t.expect(binder:last("PointAt")).toEqual({ "PointAt", "CoinPacks" })
			actions.OnPlus("Gems")
			t.expect(binder:last("PointAt")).toEqual({ "PointAt", "GemPacks" })
			t.expect(ShopController:OpenAtPacks("Coins")).toBe(true)
			ShopController:Step(0, w.Clock + 1)
			t.expect(binder:last("PointAt")).toEqual({ "PointAt", "CoinPacks" })
		end)
	end)
end
