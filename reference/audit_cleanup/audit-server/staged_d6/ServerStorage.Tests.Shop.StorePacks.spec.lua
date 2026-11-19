--!strict
--[[
	Shop/StorePacks (Shop build, shop-systems, 2026-11-04; reference/shop/build/CONTRACT.md §4.7, §6; record
	reference/shop/build/systems/CHANGES.md): gem packs and daily deals through StoreService/Store on a ProfileManager +
	Inventory over one MockDataStore with a fake clock (the Data/StoreService harness): requests are checked before any
	prompt (unknown ids reported, a deal not today's, owned, NoProduct, a misconfigured deal), the ONE ProcessReceipt
	grants a pack's gems / a deal's skin (+ base weapon) once per PurchaseId in one saved update (a deal owned meanwhile
	pays its RefundGems instead; a replay grants nothing; a failed save is NotProcessedYet), the Studio test path (a
	product id 0 runs a fake receipt through the real handler, StoreResult Simulated = true; off = NoProduct, as on live
	servers), the StoreCatalog's packs / deals, the RequestStorePurchase validator, StoreSimulate / StoreReset for packs and
	deals, the shared gem rule (DataService/Gems) and the D18 Shop visit key (InventoryService/Passives: one "Shop:<day>"
	Seen key, the newest). Uses its own test skins, bundles, packs and deals.
	Owner: Shop build, shop-systems.
	(Shop v2, shop2-server, 2026-11-11) The catalog's Giftable on packs and deals. Coin packs, offers and gifts of deals /
	packs: Tests/Shop/ShopGems and Tests/Shop/ShopGifts.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Services = ServerScriptService.Server.Services
local BundleCatalog = require(ReplicatedStorage.Shared.Config.BundleCatalog)
local RequestSchemas = require(ReplicatedStorage.Shared.Networking.RequestSchemas)
local Gems = require(Services.DataService.Gems)
local ProfileSchema = require(Services.DataService.ProfileSchema)
local Store = require(Services.StoreService.Store)
local StoreConfig = require(Services.StoreService.StoreConfig)
local Support = require(script.Parent.Parent.Data.Support)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local GRANTED = Enum.ProductPurchaseDecision.PurchaseGranted
local NOT_YET = Enum.ProductPurchaseDecision.NotProcessedYet
local DAY = 86400

-- Test skins: the starter guns' Koi (the AK and the Pistol are owned from the start) and the Sniper's (not a starter).
local SKINS: { [string]: any } = table.freeze({
	InkAK_Koi = { Id = "InkAK_Koi", ItemId = "InkAK", DisplayName = "Koi AK", SortOrder = 1, Price = 0, Value = 0 },
	InkPistol_Koi = { Id = "InkPistol_Koi", ItemId = "InkPistol", DisplayName = "Koi Pistol", SortOrder = 1, Price = 0, Value = 0 },
	InkSniper_Koi = { Id = "InkSniper_Koi", ItemId = "InkSniper", DisplayName = "Koi Sniper", SortOrder = 1, Price = 0, Value = 0 },
})

-- Two bundles: a real product and one not created yet (the Studio test path's Featured).
local function bundles(now: number): any
	local function bundle(id: string, product: number): any
		return {
			Id = id,
			DisplayName = string.upper(id),
			CardImage = "",
			ValueText = "",
			Items = { { ItemId = "InkAK", SkinId = "InkAK_Koi" } },
			ProductId = product,
			GiftProductId = 0,
			StartsAt = now - DAY,
			EndsAt = now + DAY,
			Limited = true,
		}
	end
	local list: { [string]: any } = { Koi = bundle("Koi", 1001), Free = bundle("Free", 0) }
	local order = { "Koi", "Free" }
	local fake: any = { Order = order, Bundles = list, isOnSale = BundleCatalog.isOnSale }
	function fake.get(id: string?): any
		return if id ~= nil then list[id] else nil
	end
	function fake.ofProduct(productId: number): (any, string?)
		for _, id in order do
			if productId ~= 0 and list[id].ProductId == productId then
				return list[id], "Buy"
			end
		end
		return nil, nil
	end
	return fake
end

-- A ShopCatalog-shaped table: two packs (one not created yet) and today's deals; DealOld is another day's.
local function shop(today: number): any
	local packs: { [string]: any } = {
		Gems500 = { Id = "Gems500", Gems = 500, ProductId = 7001, ListPrice = 99 },
		GemsTest = { Id = "GemsTest", Gems = 100, ProductId = 0, ListPrice = 19 },
	}
	local function deal(id: string, itemId: string, skinId: string, product: number): any
		return { Id = id, Kind = "Skin", ItemId = itemId, SkinId = skinId, ProductId = product, ListPrice = 199, RefundGems = 1005 }
	end
	local deals: { [string]: any } = {
		DealAK = deal("DealAK", "InkAK", "InkAK_Koi", 8001),
		DealSniper = deal("DealSniper", "InkSniper", "InkSniper_Koi", 8002),
		DealFree = deal("DealFree", "InkPistol", "InkPistol_Koi", 0),
		DealOld = deal("DealOld", "InkPistol", "InkPistol_Koi", 8003),
		DealBroken = deal("DealBroken", "InkRPG", "InkRPG_Nope", 8004),
	}
	local fake: any = { PackOrder = { "Gems500", "GemsTest" } }
	function fake.pack(id: string?): any
		return if id ~= nil then packs[id] else nil
	end
	function fake.deal(id: string?): any
		return if id ~= nil then deals[id] else nil
	end
	function fake.dayIndex(unix: number): number
		return math.floor(unix / DAY)
	end
	function fake.dealsAt(unix: number): { string }
		if math.floor(unix / DAY) == today then
			return { "DealAK", "DealSniper", "DealFree", "DealBroken" }
		end
		return { "DealOld" }
	end
	function fake.ofProduct(productId: number): (any, string?)
		if productId == 0 then
			return nil, nil
		end
		for _, entry in packs do
			if entry.ProductId == productId then
				return entry, "Pack"
			end
		end
		for _, entry in deals do
			if entry.ProductId == productId then
				return entry, "Deal"
			end
		end
		return nil, nil
	end
	return fake
end

local function setup(): any
	local inv = Support.inventory(nil, SKINS)
	local server = inv.Server
	local manager = server.Manager
	local config = table.clone(StoreConfig) :: any
	config.ReceiptLoadWait = 0
	local env: any = {
		Inv = inv,
		Server = server,
		Players = {},
		Prompts = {},
		Notes = {},
		Reports = {},
		Logs = {},
		Prices = { [7001] = 99, [8001] = 149 },
		PromptOk = true,
		SaveFails = 0,
		Studio = false,
	}
	local now = server.Clock.Now()
	env.Today = math.floor(now / DAY)
	local ids = 0
	env.Store = Store.new({
		Data = {
			GetData = function(player: any): any
				return manager:GetData(player)
			end,
			Update = function(player: any, mutator: (any) -> ()): (boolean, string?)
				return manager:Update(player, mutator)
			end,
			SaveAsync = function(player: any): boolean
				if env.SaveFails > 0 then
					env.SaveFails -= 1
					return false
				end
				local profile = manager:Get(player)
				return profile ~= nil and (manager:SaveAsync(profile, "Manual", false))
			end,
			IsSaved = function(player: any): boolean
				local profile = manager:Get(player)
				return profile ~= nil and profile.SavedRevision >= profile.Revision
			end,
			CanPersist = function(player: any): boolean
				local profile = manager:Get(player)
				return profile ~= nil and not profile.ReadOnly and not profile.Temporary
			end,
			RequestSave = function(player: any)
				manager:RequestSave(player)
			end,
		},
		Inventory = inv.Inventory,
		Market = {
			Prompt = function(player: any, productId: number): (boolean, string?)
				table.insert(env.Prompts, { Player = player, ProductId = productId })
				return env.PromptOk, if env.PromptOk then nil else "prompt failed"
			end,
			PriceOf = function(productId: number): number?
				return env.Prices[productId]
			end,
		},
		GetStore = function(): any
			return server.Store
		end,
		GetPlayer = function(userId: number): any
			return env.Players[userId]
		end,
		Notify = function(player: any, payload: any)
			table.insert(env.Notes, { Player = player, Kind = payload.Kind, Data = payload.Data })
		end,
		Report = function(player: any, category: string, severity: string, detail: string?)
			table.insert(env.Reports, { Player = player, Category = category, Severity = severity, Detail = detail })
		end,
		Catalog = bundles(now),
		Shop = shop(env.Today),
		StudioTest = function(): boolean
			return env.Studio
		end,
		Skins = SKINS,
		Config = config,
		Now = server.Clock.Now,
		Clock = server.Clock.Clock,
		Wait = server.Clock.Wait,
		Spawn = function(fn: () -> ())
			fn()
		end,
		NewId = function(): string
			ids += 1
			return "sim-" .. ids
		end,
		Log = Support.recordingLogger(env.Logs),
	})
	return env
end

local function join(env: any, userId: number): any
	local player = Support.join(env.Inv, userId)
	env.Players[userId] = player
	return player
end

local function receipt(player: any, productId: number, purchaseId: string): any
	return { PlayerId = player.UserId, ProductId = productId, PurchaseId = purchaseId, CurrencySpent = 99 }
end

local function dataOf(env: any, player: any): any
	return env.Server.Manager:GetData(player)
end

local function notes(env: any, player: any, kind: string): { any }
	local list: { any } = {}
	for _, note in env.Notes do
		if note.Player == player and note.Kind == kind then
			table.insert(list, note.Data)
		end
	end
	return list
end

local function last(list: { any }): any
	return list[#list]
end

return function(t: TestKit.Context)
	t.describe("pack and deal requests", function()
		t.it("prompts a pack's product, is busy until the prompt closes, and answers a closed prompt", function()
			local env = setup()
			local alpha = join(env, 1)
			local ok, reason = env.Store:HandleRequestAsync(alpha, { Kind = "Pack", PackId = "Gems500" })
			t.expect(ok).toBe(true)
			t.expect(reason).toBe("Prompted")
			t.expect(#env.Prompts).toBe(1)
			t.expect(env.Prompts[1].ProductId).toBe(7001)
			t.expect((select(2, env.Store:HandleRequestAsync(alpha, { Kind = "Deal", DealId = "DealAK" })))).toBe("Busy")
			t.expect(last(notes(env, alpha, "StoreResult"))).toEqual({ Kind = "Deal", Action = "Buy", DealId = "DealAK", Ok = false, Reason = "Busy" })
			env.Store:OnPromptFinished(alpha, 7001, false)
			t.expect(last(notes(env, alpha, "StoreResult"))).toEqual({ Kind = "Pack", Action = "Buy", PackId = "Gems500", Ok = false, Reason = "Cancelled" })
			t.expect(Gems.get(dataOf(env, alpha))).toBe(0)
			local _, again = env.Store:HandleRequestAsync(alpha, { Kind = "Deal", DealId = "DealAK" })
			t.expect(again).toBe("Prompted")
			t.expect(env.Prompts[2].ProductId).toBe(8001)
		end)

		t.it("refuses before any prompt: unknown ids (reported), another day's deal, owned, NoProduct, misconfigured", function()
			local env = setup()
			local alpha = join(env, 1)
			t.expect(env.Store:ProcessReceipt(receipt(alpha, 8002, "own-1"))).toBe(GRANTED) -- now owns the Sniper skin
			local cases: { { Payload: any, Reason: string } } = {
				{ Payload = { Kind = "Pack", PackId = "QaNoSuchPack" }, Reason = "UnknownPack" },
				{ Payload = { Kind = "Deal", DealId = "QaNoSuchDeal" }, Reason = "UnknownDeal" },
				{ Payload = { Kind = "Deal", DealId = "DealOld" }, Reason = "NotOnSale" },
				{ Payload = { Kind = "Deal", DealId = "DealSniper" }, Reason = "AlreadyOwned" },
				{ Payload = { Kind = "Pack", PackId = "GemsTest" }, Reason = "NoProduct" },
				{ Payload = { Kind = "Deal", DealId = "DealFree" }, Reason = "NoProduct" },
				{ Payload = { Kind = "Deal", DealId = "DealBroken" }, Reason = "Unavailable" },
			}
			for _, case in cases do
				local ok, reason = env.Store:HandleRequestAsync(alpha, case.Payload)
				t.expect(ok).toBe(false)
				t.expect(reason).toBe(case.Reason)
				local answer = last(notes(env, alpha, "StoreResult"))
				t.expect(answer.Reason).toBe(case.Reason)
				t.expect(answer.Kind).toBe(case.Payload.Kind)
				t.expect(answer.Ok).toBe(false)
			end
			t.expect(#env.Prompts).toBe(0)
			t.expect(#env.Reports).toBe(2) -- only the unknown ids look hostile
			t.expect(env.Reports[1].Category).toBe("Store.Request")
			t.expect(env.Reports[1].Severity).toBe("Low")
			t.expect(Gems.get(dataOf(env, alpha))).toBe(0)
		end)
	end)

	t.describe("receipts", function()
		t.it("grants a pack's gems once, with its receipt, in one update saved before PurchaseGranted", function()
			local env = setup()
			local alpha = join(env, 1)
			local profile = env.Server.Manager:Get(alpha)
			local before = profile.Revision
			t.expect(env.Store:ProcessReceipt(receipt(alpha, 7001, "p-1"))).toBe(GRANTED)
			t.expect(profile.Revision).toBe(before + 1) -- ONE profile update
			t.expect(Gems.get(profile.Data)).toBe(500)
			t.expect(profile.Data.Receipts).toEqual({ "p-1" })
			local saved = env.Server.Store:Peek("Player_1")
			t.expect(saved.Profile.Gems).toBe(500) -- saved before PurchaseGranted
			t.expect(saved.Profile.Receipts).toEqual({ "p-1" })
			t.expect(last(notes(env, alpha, "StoreResult"))).toEqual({ Kind = "Pack", Action = "Buy", PackId = "Gems500", Ok = true, Gems = 500, Balance = 500 })
			t.expect(last(notes(env, alpha, "StoreCatalog"))).never.toBeNil()
			-- the receipt again: nothing more
			local revision = profile.Revision
			t.expect(env.Store:ProcessReceipt(receipt(alpha, 7001, "p-1"))).toBe(GRANTED)
			t.expect(profile.Revision).toBe(revision)
			t.expect(Gems.get(profile.Data)).toBe(500)
			t.expect(#notes(env, alpha, "StoreResult")).toBe(1)
			-- a pack can be bought again: a new receipt is new gems
			t.expect(env.Store:ProcessReceipt(receipt(alpha, 7001, "p-2"))).toBe(GRANTED)
			t.expect(Gems.get(profile.Data)).toBe(1000)
			t.expect(last(notes(env, alpha, "StoreResult")).Balance).toBe(1000)
		end)

		t.it("saves before PurchaseGranted: a failed save is NotProcessedYet, the retry grants nothing twice", function()
			local env = setup()
			local alpha = join(env, 1)
			env.SaveFails = 1
			t.expect(env.Store:ProcessReceipt(receipt(alpha, 7001, "p-9"))).toBe(NOT_YET)
			t.expect(Gems.get(dataOf(env, alpha))).toBe(500) -- applied in memory, not acknowledged
			t.expect(#notes(env, alpha, "StoreResult")).toBe(0)
			t.expect(env.Store:ProcessReceipt(receipt(alpha, 7001, "p-9"))).toBe(GRANTED)
			t.expect(Gems.get(dataOf(env, alpha))).toBe(500)
			t.expect(env.Server.Store:Peek("Player_1").Profile.Gems).toBe(500)
			local results = notes(env, alpha, "StoreResult")
			t.expect(#results).toBe(1) -- answered once, by the retry
			t.expect(results[1].Gems).toBe(500)
		end)

		t.it("grants a deal's skin and its missing base weapon once, numbered", function()
			local env = setup()
			local alpha = join(env, 1)
			t.expect(env.Inv.Inventory:Owns(alpha, "InkSniper")).toBe(false)
			t.expect(env.Store:ProcessReceipt(receipt(alpha, 8002, "d-1"))).toBe(GRANTED)
			local result = last(notes(env, alpha, "StoreResult"))
			t.expect(result.Kind).toBe("Deal")
			t.expect(result.Action).toBe("Buy")
			t.expect(result.DealId).toBe("DealSniper")
			t.expect(result.Ok).toBe(true)
			t.expect(result.Granted).toEqual({ "InkSniper", "InkSniper_Koi" })
			t.expect(result.Serials).toEqual({ InkSniper = 1, InkSniper_Koi = 1 })
			t.expect(result.Gems).toBeNil()
			t.expect(result.Balance).toBe(0)
			t.expect(env.Inv.Inventory:Owns(alpha, "InkSniper_Koi")).toBe(true)
			t.expect(dataOf(env, alpha).Receipts).toEqual({ "d-1" })
			local copies = Support.copies(dataOf(env, alpha))
			t.expect(env.Store:ProcessReceipt(receipt(alpha, 8002, "d-1"))).toBe(GRANTED) -- a replay
			t.expect(Support.copies(dataOf(env, alpha))).toEqual(copies)
			t.expect(#notes(env, alpha, "StoreResult")).toBe(1)
			-- a starter gun's deal: only the skin
			t.expect(env.Store:ProcessReceipt(receipt(alpha, 8001, "d-2"))).toBe(GRANTED)
			t.expect(last(notes(env, alpha, "StoreResult")).Granted).toEqual({ "InkAK_Koi" })
		end)

		t.it("pays a deal owned meanwhile in gems instead of a second copy (no Robux lost to a race)", function()
			local env = setup()
			local alpha = join(env, 1)
			t.expect(env.Store:ProcessReceipt(receipt(alpha, 8002, "d-1"))).toBe(GRANTED)
			local copies = Support.copies(dataOf(env, alpha))
			t.expect(env.Store:ProcessReceipt(receipt(alpha, 8002, "d-2"))).toBe(GRANTED)
			local result = last(notes(env, alpha, "StoreResult"))
			t.expect(result.Ok).toBe(true)
			t.expect(result.Reason).toBe("Refunded")
			t.expect(result.Gems).toBe(1005)
			t.expect(result.Balance).toBe(1005)
			t.expect(result.Granted).toEqual({})
			t.expect(Support.copies(dataOf(env, alpha))).toEqual(copies)
			t.expect(Gems.get(dataOf(env, alpha))).toBe(1005)
			t.expect(dataOf(env, alpha).Receipts).toEqual({ "d-1", "d-2" })
		end)

		t.it("grants a deal's receipt whatever today's deals are (it was paid), and waits for the buyer's profile", function()
			local env = setup()
			local ghost = Support.fakePlayer(7)
			t.expect(env.Store:ProcessReceipt(receipt(ghost, 8003, "o-1"))).toBe(NOT_YET) -- not in this server
			env.Players[7] = ghost
			t.expect(env.Store:ProcessReceipt(receipt(ghost, 8003, "o-1"))).toBe(NOT_YET) -- here, profile not loaded
			local player = join(env, 7)
			t.expect(env.Store:ProcessReceipt(receipt(player, 8003, "o-1"))).toBe(GRANTED) -- DealOld is not today's
			t.expect(env.Inv.Inventory:Owns(player, "InkPistol_Koi")).toBe(true)
			t.expect(env.Store:ProcessReceipt(receipt(player, 9999, "o-2"))).toBe(NOT_YET) -- nothing sells it
			t.expect(env.Store:ProcessReceipt(receipt(player, 8004, "o-3"))).toBe(NOT_YET) -- a misconfigured deal
			t.expect(dataOf(env, player).Receipts).toEqual({ "o-1" })
		end)
	end)

	t.describe("Studio test purchases (CONTRACT §6)", function()
		t.it("runs a product id 0 through the real receipt handler in Studio, answered with Simulated = true", function()
			local env = setup()
			env.Studio = true
			local alpha = join(env, 1)
			local ok, reason = env.Store:HandleRequestAsync(alpha, { Kind = "Pack", PackId = "GemsTest" })
			t.expect(ok).toBe(true)
			t.expect(reason).toBe("Simulated")
			t.expect(#env.Prompts).toBe(0) -- no Roblox prompt: the client shows its stand-in before it asks
			t.expect(last(notes(env, alpha, "StoreResult"))).toEqual({
				Kind = "Pack",
				Action = "Buy",
				PackId = "GemsTest",
				Ok = true,
				Gems = 100,
				Balance = 100,
				Simulated = true,
			})
			t.expect(dataOf(env, alpha).Receipts).toEqual({ "studio-sim-1" })
			local _, deal = env.Store:HandleRequestAsync(alpha, { Kind = "Deal", DealId = "DealFree" })
			t.expect(deal).toBe("Simulated")
			local dealResult = last(notes(env, alpha, "StoreResult"))
			t.expect(dealResult.Simulated).toBe(true)
			t.expect(dealResult.Granted).toEqual({ "InkPistol_Koi" })
			t.expect(env.Inv.Inventory:Owns(alpha, "InkPistol_Koi")).toBe(true)
			-- the Featured bundle whose product id is 0
			local _, buy = env.Store:HandleRequestAsync(alpha, { Kind = "Buy", BundleId = "Free" })
			t.expect(buy).toBe("Simulated")
			local bundleResult = last(notes(env, alpha, "StoreResult"))
			t.expect(bundleResult.Kind).toBe("Buy")
			t.expect(bundleResult.BundleId).toBe("Free")
			t.expect(bundleResult.Ok).toBe(true)
			t.expect(bundleResult.Simulated).toBe(true)
			t.expect(env.Inv.Inventory:Owns(alpha, "InkAK_Koi")).toBe(true)
			-- a real product id still prompts in Studio
			local _, real = env.Store:HandleRequestAsync(alpha, { Kind = "Pack", PackId = "Gems500" })
			t.expect(real).toBe("Prompted")
		end)

		t.it("keeps refusing product id 0 with NoProduct when the test switch is off (live servers)", function()
			local env = setup()
			local alpha = join(env, 1)
			for _, payload in { { Kind = "Pack", PackId = "GemsTest" }, { Kind = "Deal", DealId = "DealFree" }, { Kind = "Buy", BundleId = "Free" } } do
				local ok, reason = env.Store:HandleRequestAsync(alpha, payload)
				t.expect(ok).toBe(false)
				t.expect(reason).toBe("NoProduct")
				t.expect(last(notes(env, alpha, "StoreResult")).Simulated).toBeNil()
			end
			t.expect(#env.Prompts).toBe(0)
			t.expect(Gems.get(dataOf(env, alpha))).toBe(0)
			t.expect(dataOf(env, alpha).Receipts).toEqual({})
			-- a Store built without the switch (the default) never tests
			local plain = Store.new({ Data = {} :: any, Inventory = {} :: any, Market = {} :: any, GetPlayer = function(_userId: number): any
				return nil
			end })
			t.expect((plain :: any)._studioTest()).toBe(false)
			-- the live wiring: only a Studio server with ShopCatalog.StudioTestPurchases on runs test purchases
			local source = (Services.StoreService :: any).Source
			t.expect(string.find(source, "RunService:IsStudio() and ShopCatalog.StudioTestPurchases == true", 1, true)).never.toBeNil()
		end)
	end)

	t.describe("catalog", function()
		t.it("tells each player the packs and today's deals: price, ownership, whether they can be bought", function()
			local env = setup()
			local alpha = join(env, 1)
			local catalog = env.Store:CatalogFor(alpha)
			-- (Shop v2) + Giftable: these test packs and deals have no gift product, so only Studio could test a gift
			t.expect(catalog.Packs.Gems500).toEqual({ PriceRobux = 99, Purchasable = true, Giftable = false })
			t.expect(catalog.Packs.GemsTest).toEqual({ Purchasable = false, Giftable = false }) -- no product, no price
			t.expect(catalog.Deals.DealAK).toEqual({ PriceRobux = 149, Owned = false, Purchasable = true, Giftable = false })
			t.expect(catalog.Deals.DealFree).toEqual({ Owned = false, Purchasable = false, Giftable = false })
			t.expect(catalog.Deals.DealBroken.Purchasable).toBe(false)
			t.expect(catalog.Deals.DealOld).toBeNil() -- not today's
			t.expect(catalog.Day).toBe(env.Today)
			t.expect(catalog.StudioTest).toBe(false)
			t.expect(catalog.Bundles.Koi).never.toBeNil()
			env.Store:ProcessReceipt(receipt(alpha, 8001, "d-1"))
			local after = env.Store:CatalogFor(alpha).Deals.DealAK
			t.expect(after.Owned).toBe(true)
			t.expect(after.Purchasable).toBe(false)
			env.Studio = true
			local studio = env.Store:CatalogFor(alpha)
			t.expect(studio.StudioTest).toBe(true)
			t.expect(studio.Packs.GemsTest.Purchasable).toBe(true)
			t.expect(studio.Deals.DealFree.Purchasable).toBe(true)
			t.expect(studio.Packs.Gems500.Giftable).toBe(true) -- (Shop v2) Studio tests gift products that are still 0
			t.expect(studio.Deals.DealAK.Giftable).toBe(true)
			t.expect(studio.Deals.DealBroken.Giftable).toBe(false) -- misconfigured: never
		end)
	end)

	t.describe("RequestStorePurchase validator", function()
		t.it("takes exactly the id each Kind needs, as before for bundles", function()
			local validate = RequestSchemas.Validators.RequestStorePurchase
			local good: { any } = {
				{ Kind = "Buy", BundleId = "TestBundle" },
				{ Kind = "Gift", BundleId = "TestBundle", RecipientUserId = -2 },
				{ Kind = "Buy", BundleId = "TestBundle", RecipientUserId = 5 }, -- as before: allowed, ignored
				{ Kind = "Pack", PackId = "Gems500" },
				{ Kind = "Deal", DealId = "InkAK_Chalk" },
			}
			for _, payload in good do
				t.expect((validate(payload))).toBe(true)
			end
			local bad: { any } = {
				{ Kind = "Pack" },
				{ Kind = "Deal" },
				{ Kind = "Buy" },
				{ Kind = "Pack", PackId = "Gems500", BundleId = "TestBundle" },
				{ Kind = "Deal", DealId = "X", PackId = "Y" },
				{ Kind = "Buy", BundleId = "TestBundle", DealId = "X" },
				{ Kind = "Pack", PackId = "Gems500", RecipientUserId = 5 },
				{ Kind = "Deal", DealId = "X", RecipientUserId = 5 },
				{ Kind = "Pack", PackId = "" },
				{ Kind = "Pack", PackId = string.rep("a", 65) },
				{ Kind = "Pack", PackId = 5 },
				{ Kind = "Pack", PackId = "Gems500", Extra = true },
				{ Kind = "Shards", PackId = "Gems500" },
				"not a table",
			}
			for _, payload in bad do
				t.expect((validate(payload))).toBe(false)
			end
		end)
	end)

	t.describe("Studio tools", function()
		t.it("simulates pack and deal receipts (a replay grants nothing) and resets them", function()
			local env = setup()
			local alpha = join(env, 1)
			local first = env.Store:SimulateAsync(alpha, { Kind = "Pack", PackId = "Gems500" })
			t.expect(first.Ok).toBe(true)
			t.expect(first.Decision).toBe("PurchaseGranted")
			t.expect(first.Gems).toBe(500)
			local again = env.Store:SimulateAsync(alpha, { Kind = "Pack", PackId = "Gems500", PurchaseId = first.PurchaseId })
			t.expect(again.Gems).toBe(500)
			t.expect(again.Receipts).toBe(1)
			local deal = env.Store:SimulateAsync(alpha, { Kind = "Deal", DealId = "DealSniper" })
			t.expect(deal.Ok).toBe(true)
			t.expect(deal.Owned).toBe(true)
			t.expect(env.Store:SimulateAsync(alpha, { Kind = "Pack", PackId = "Nope" }).Reason).toBe("UnknownPack")
			local packReset = env.Store:ResetAsync(alpha, { Kind = "Pack" })
			t.expect(packReset.Ok).toBe(true)
			t.expect(packReset.Gems).toBe(0)
			t.expect(Gems.get(dataOf(env, alpha))).toBe(0)
			local dealReset = env.Store:ResetAsync(alpha, { Kind = "Deal", DealId = "DealSniper" })
			t.expect(dealReset.Ok).toBe(true)
			t.expect(dealReset.Removed).toBe(1)
			t.expect(env.Inv.Inventory:Owns(alpha, "InkSniper_Koi")).toBe(false)
			t.expect(env.Inv.Inventory:Owns(alpha, "InkSniper")).toBe(true) -- base weapons stay
			t.expect(dataOf(env, alpha).Receipts).toEqual({})
		end)
	end)

	t.describe("the gem balance (DataService/Gems, shared with Missions)", function()
		t.it("grants, spends, refuses and clamps without touching a refused profile", function()
			t.expect(Gems.Max).toBe(ProfileSchema.MaxGems)
			local profile: any = {}
			t.expect(Gems.get(profile)).toBe(0) -- a profile saved before the field
			t.expect((Gems.add(profile, 500))).toBe(true)
			t.expect(profile.Gems).toBe(500)
			local ok, why = Gems.add(profile, -600)
			t.expect(ok).toBe(false)
			t.expect(why).toBe("NotEnough")
			t.expect(profile.Gems).toBe(500)
			t.expect((Gems.add(profile, -200))).toBe(true)
			t.expect(profile.Gems).toBe(300)
			for _, amount in { 1.5, 0 / 0, math.huge, -math.huge } do
				local added, reason = Gems.add(profile, amount)
				t.expect(added).toBe(false)
				t.expect(reason).toBe("BadAmount")
			end
			t.expect(profile.Gems).toBe(300)
			local empty: any = {}
			t.expect((Gems.add(empty, 0))).toBe(true)
			t.expect(empty.Gems).toBeNil() -- 0 changes nothing
			local rich: any = { Gems = Gems.Max - 10 }
			t.expect((Gems.add(rich, 500))).toBe(true)
			t.expect(rich.Gems).toBe(Gems.Max)
			t.expect((Gems.check(nil, 5))).toBe(false)
			t.expect(Gems.get({ Gems = -3 })).toBe(0)
			t.expect(Gems.get({ Gems = 2.5 })).toBe(0)
		end)

		t.it("is stored additively at v12: absent reads 0 without a repair, a bad value is repaired, the view carries it", function()
			local now = 1793750400
			local fresh = ProfileSchema.new(now)
			t.expect(fresh.Gems).toBe(0)
			t.expect((ProfileSchema.validate(fresh))).toBe(true)
			local old: any = ProfileSchema.new(now)
			old.Gems = nil
			t.expect((ProfileSchema.validate(old))).toBe(true)
			local data, repairs = ProfileSchema.reconcile(old, now)
			t.expect(data.Gems).toBe(0)
			t.expect(table.find(repairs, "Gems")).toBeNil()
			old.Gems = 12.7
			t.expect((ProfileSchema.validate(old))).toBe(false)
			local fixed, fixes = ProfileSchema.reconcile(old, now)
			t.expect(fixed.Gems).toBe(12)
			t.expect(table.find(fixes, "Gems")).never.toBeNil()
			old.Gems = ProfileSchema.MaxGems + 1
			t.expect((ProfileSchema.validate(old))).toBe(false)
			t.expect((ProfileSchema.toView(fixed, nil) :: any).Gems).toBe(12)
			t.expect(ProfileSchema.CurrentVersion).toBe(15) -- (live audit 2026-11-06) v13: a version-only bump so old servers refuse instead of dropping Gems; (audit 2026-11-13, decisions 1 and 6) v14 and v15 likewise
		end)
	end)

	t.describe("the Shop visit (D18: the profile's Seen key)", function()
		t.it("keeps one Shop:<day> key, the newest, through RequestMarkSeen's path and a reload", function()
			local env = setup()
			local alpha = join(env, 1)
			t.expect(env.Inv.Inventory:MarkSeen(alpha, { "Shop:20760" })).toBe(1)
			t.expect(env.Inv.Inventory:MarkSeen(alpha, { "Shop:20761", "Skin:InkAK_Koi" })).toBe(2)
			local seen = dataOf(env, alpha).Seen
			t.expect(table.find(seen, "Shop:20761")).never.toBeNil()
			t.expect(table.find(seen, "Skin:InkAK_Koi")).never.toBeNil()
			t.expect(table.find(seen, "Shop:20760")).toBeNil() -- the older visit is dropped
			t.expect(env.Inv.Inventory:MarkSeen(alpha, { "Shop:20759" })).toBe(0) -- an older day never comes back
			t.expect(env.Inv.Inventory:MarkSeen(alpha, { "Shop:20761" })).toBe(0) -- the same day twice
			t.expect(env.Inv.Inventory:MarkSeen(alpha, { "Shop:020762", "Shop:abc", "shop:20762" })).toBe(0) -- not canonical
			local shopKeys = 0
			for _, key in dataOf(env, alpha).Seen do
				if string.sub(key, 1, 5) == "Shop:" then
					shopKeys += 1
				end
			end
			t.expect(shopKeys).toBe(1)
			-- ProfileSchema keeps it through a reload (reconcile keeps unique short keys), and the owner view carries it
			local data = ProfileSchema.reconcile(dataOf(env, alpha), env.Server.Clock.Now())
			t.expect(table.find(data.Seen, "Shop:20761")).never.toBeNil()
			t.expect((ProfileSchema.validate(data))).toBe(true)
			t.expect(table.find((ProfileSchema.toView(data, nil) :: any).Seen, "Shop:20761")).never.toBeNil()
		end)
	end)
end
