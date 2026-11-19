--!strict
--[[
	Shop/ShopGems (Shop v2, shop2-server, 2026-11-11; reference/shop_v2/build/CONTRACT.md §4.7, record
	reference/shop_v2/build/server/CHANGES.md): StoreService/Store on a ProfileManager + Inventory over one MockDataStore
	(the Data/StoreService harness) with the REAL ShopCatalog:
	  * CRATES & BOOSTS bought with gems (RequestStorePurchase Kind "Offer", D31): ONE profile update spends the price and
	    grants the crate / consumables; NotEnough (Need = price - balance), the 999 cap (Full) and unknown offers change
	    nothing; the answer carries Gems = -price, Balance (the gems after) and Granted; Busy while a Robux prompt is open;
	  * PolicyService (D36): a restricted player (or a failing policy: fail closed) is refused crates ("Restricted") but
	    can still buy the Quest Rerolls; StoreCatalog's Offers / Policy say so;
	  * coin packs (D45) and gem packs 4-5 (D46) through the pack receipt path: coins land in Currency once (capped at
	    CurrencyMax), StoreResult Coins + CoinBalance; Studio test purchases cover them (Simulated), live servers refuse
	    NoProduct; StoreCatalog lists all ten packs;
	  * the RequestStorePurchase validator's Offer / Gift shapes and the RequestGiftCheck validator.
	Owner: Shop v2, shop2-server.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Services = ServerScriptService.Server.Services
local BundleCatalog = require(ReplicatedStorage.Shared.Config.BundleCatalog)
local ProgressionConfig = require(ReplicatedStorage.Shared.Config.ProgressionConfig)
local RequestSchemas = require(ReplicatedStorage.Shared.Networking.RequestSchemas)
local ShopCatalog = require(ReplicatedStorage.Shared.Config.ShopCatalog) :: any
local Gems = require(Services.DataService.Gems)
local Store = require(Services.StoreService.Store)
local StoreConfig = require(Services.StoreService.StoreConfig)
local Support = require(script.Parent.Parent.Data.Support)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local GRANTED = Enum.ProductPurchaseDecision.PurchaseGranted

local SKINS: { [string]: any } = table.freeze({
	InkAK_Koi = { Id = "InkAK_Koi", ItemId = "InkAK", DisplayName = "Koi AK", SortOrder = 1, Price = 0, Value = 0 },
})

-- (audit 2026-11-13, round 4) the REAL ShopCatalog with every pack's product ids at 0, as it was before the products were created
-- (2026-11-13): the 0-id paths (Studio test purchases Simulated, NoProduct on live servers) stay covered
local function noPackProducts(): any
	local zeroed: { [string]: any } = {}
	for _, id in ShopCatalog.AllPackOrder do
		local copy = table.clone(ShopCatalog.pack(id))
		copy.ProductId = 0
		copy.GiftProductId = 0
		zeroed[id] = table.freeze(copy)
	end
	return setmetatable({
		pack = function(id: string?): any
			return if type(id) == "string" then zeroed[id] else nil
		end,
		giftProductId = function(kind: string?, id: string?): number
			return if kind == "Pack" then 0 else ShopCatalog.giftProductId(kind, id)
		end,
	}, { __index = ShopCatalog })
end

local function setup(options: { NoPackProducts: boolean? }?): any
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
		Updates = 0,
		Saves = 0,
		Studio = false,
		Restricted = false,
		PolicyError = false,
	}
	local ids = 0
	env.Store = Store.new({
		Data = {
			GetData = function(player: any): any
				return manager:GetData(player)
			end,
			Update = function(player: any, mutator: (any) -> ()): (boolean, string?)
				env.Updates += 1
				return manager:Update(player, mutator)
			end,
			SaveAsync = function(player: any): boolean
				env.Saves += 1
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
				return true, nil
			end,
			PriceOf = function(_productId: number): number?
				return nil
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
		Catalog = BundleCatalog,
		Shop = if options ~= nil and options.NoPackProducts then noPackProducts() else ShopCatalog, -- (audit 2026-11-13, round 4)
		StudioTest = function(): boolean
			return env.Studio
		end,
		Policy = function(_player: any): boolean
			if env.PolicyError then
				error("PolicyService is down")
			end
			return env.Restricted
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

local function dataOf(env: any, player: any): any
	return env.Server.Manager:GetData(player)
end

-- Sets profile fields directly (the harness's own write, not counted as the store's).
local function give(env: any, player: any, fields: { [string]: any })
	local ok, why = env.Server.Manager:Update(player, function(profile)
		for key, value in fields do
			if type(value) == "table" then
				profile[key] = table.clone(value)
			else
				profile[key] = value
			end
		end
	end)
	assert(ok, "give failed: " .. tostring(why))
end

local function results(env: any, player: any): { any }
	local list: { any } = {}
	for _, note in env.Notes do
		if note.Player == player and note.Kind == "StoreResult" then
			table.insert(list, note.Data)
		end
	end
	return list
end

local function last(list: { any }): any
	return list[#list]
end

local function count(bucket: any, id: string): number
	return if type(bucket) == "table" and type(bucket[id]) == "number" then bucket[id] else 0
end

return function(t: TestKit.Context)
	t.describe("buying with gems (Kind Offer, D31)", function()
		t.it("spends the price and grants the crate in ONE profile update; the answer says what was spent and the balance", function()
			local env = setup()
			local alpha = join(env, 1)
			give(env, alpha, { Gems = 900 })
			local before = env.Updates
			local ok, reason = env.Store:HandleRequestAsync(alpha, { Kind = "Offer", OfferId = "CosmicVault" })
			t.expect(ok).toBe(true)
			t.expect(reason).toBe("Bought")
			t.expect(env.Updates - before).toBe(1) -- one write: check, cap, spend, grant together
			t.expect(#env.Prompts).toBe(0) -- no Robux, no prompt
			local data = dataOf(env, alpha)
			t.expect(Gems.get(data)).toBe(300)
			t.expect(count(data.Crates, "CosmicVault")).toBe(1)
			t.expect(last(results(env, alpha))).toEqual({
				Kind = "Offer",
				Action = "Buy",
				OfferId = "CosmicVault",
				Ok = true,
				Gems = -600,
				Balance = 300,
				Granted = { Kind = "Crate", Id = "CosmicVault", Count = 1 },
			})
			-- the balance after is the next purchase's start
			t.expect((env.Store:HandleRequestAsync(alpha, { Kind = "Offer", OfferId = "NeonArcade" }))).toBe(true)
			t.expect(Gems.get(dataOf(env, alpha))).toBe(0)
			t.expect(last(results(env, alpha)).Balance).toBe(0)
			t.expect(count(dataOf(env, alpha).Crates, "NeonArcade")).toBe(1)
		end)

		t.it("grants a consumable offer's whole count (Quest Reroll x5) on top of what the player has", function()
			local env = setup()
			local alpha = join(env, 1)
			give(env, alpha, { Gems = 600, Consumables = { QuestReroll = 2 } })
			t.expect((env.Store:HandleRequestAsync(alpha, { Kind = "Offer", OfferId = "QuestReroll5" }))).toBe(true)
			local data = dataOf(env, alpha)
			t.expect(count(data.Consumables, "QuestReroll")).toBe(7)
			t.expect(Gems.get(data)).toBe(350)
			local answer = last(results(env, alpha))
			t.expect(answer.Gems).toBe(-250)
			t.expect(answer.Granted).toEqual({ Kind = "Consumable", Id = "QuestReroll", Count = 5 })
		end)

		t.it("refuses NotEnough with Need = price - balance and changes nothing", function()
			local env = setup()
			local alpha = join(env, 1)
			give(env, alpha, { Gems = 100 })
			local ok, reason = env.Store:HandleRequestAsync(alpha, { Kind = "Offer", OfferId = "NeonArcade" })
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("NotEnough")
			t.expect(last(results(env, alpha))).toEqual({ Kind = "Offer", Action = "Buy", OfferId = "NeonArcade", Ok = false, Reason = "NotEnough", Need = 200 })
			local data = dataOf(env, alpha)
			t.expect(Gems.get(data)).toBe(100)
			t.expect(count(data.Crates, "NeonArcade")).toBe(0)
			give(env, alpha, { Gems = 0 })
			env.Store:HandleRequestAsync(alpha, { Kind = "Offer", OfferId = "CosmicVault" })
			t.expect(last(results(env, alpha)).Need).toBe(600)
		end)

		t.it("refuses Full at the 999 cap (crates and consumables) and spends nothing", function()
			local env = setup()
			local alpha = join(env, 1)
			give(env, alpha, { Gems = 5000, Crates = { NeonArcade = 999 }, Consumables = { QuestReroll = 995 } })
			t.expect((select(2, env.Store:HandleRequestAsync(alpha, { Kind = "Offer", OfferId = "NeonArcade" })))).toBe("Full")
			t.expect((select(2, env.Store:HandleRequestAsync(alpha, { Kind = "Offer", OfferId = "QuestReroll5" })))).toBe("Full") -- 995 + 5 > 999
			local data = dataOf(env, alpha)
			t.expect(Gems.get(data)).toBe(5000)
			t.expect(count(data.Crates, "NeonArcade")).toBe(999)
			t.expect(count(data.Consumables, "QuestReroll")).toBe(995)
			give(env, alpha, { Consumables = { QuestReroll = 994 } })
			t.expect((env.Store:HandleRequestAsync(alpha, { Kind = "Offer", OfferId = "QuestReroll5" }))).toBe(true) -- exactly 999
			t.expect(count(dataOf(env, alpha).Consumables, "QuestReroll")).toBe(999)
		end)

		t.it("refuses an unknown offer (reported Low) and answers every refusal with a StoreResult", function()
			local env = setup()
			local alpha = join(env, 1)
			give(env, alpha, { Gems = 5000 })
			local ok, reason = env.Store:HandleRequestAsync(alpha, { Kind = "Offer", OfferId = "StreetPaint" }) -- D49: not sold
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("UnknownOffer")
			t.expect(last(results(env, alpha))).toEqual({ Kind = "Offer", Action = "Buy", OfferId = "StreetPaint", Ok = false, Reason = "UnknownOffer" })
			t.expect(#env.Reports).toBe(1)
			t.expect(env.Reports[1].Severity).toBe("Low")
			t.expect(Gems.get(dataOf(env, alpha))).toBe(5000)
		end)

		t.it("is Busy while a Robux prompt is open, then buys", function()
			local env = setup({ NoPackProducts = true }) -- (audit 2026-11-13, round 4) a pack without a product, as before
			local alpha = join(env, 1)
			give(env, alpha, { Gems = 300 })
			env.Studio = false
			local packOk = env.Store:HandleRequestAsync(alpha, { Kind = "Pack", PackId = "Gems500" })
			t.expect(packOk).toBe(false) -- the real packs have no product yet: NoProduct, nothing open
			env.Store._prompts[alpha] = { Kind = "Pack", BundleId = "Gems500", ProductId = 1, Until = math.huge }
			t.expect((select(2, env.Store:HandleRequestAsync(alpha, { Kind = "Offer", OfferId = "NeonArcade" })))).toBe("Busy")
			t.expect(Gems.get(dataOf(env, alpha))).toBe(300)
			env.Store:OnPromptFinished(alpha, 1, false)
			t.expect((env.Store:HandleRequestAsync(alpha, { Kind = "Offer", OfferId = "NeonArcade" }))).toBe(true)
		end)
	end)

	t.describe("PolicyService (D36)", function()
		t.it("refuses crates where paid random items are restricted, also when the policy fails (fail closed); rerolls still sell", function()
			local env = setup()
			local alpha = join(env, 1)
			give(env, alpha, { Gems = 2000 })
			env.Restricted = true
			t.expect((select(2, env.Store:HandleRequestAsync(alpha, { Kind = "Offer", OfferId = "NeonArcade" })))).toBe("Restricted")
			t.expect((select(2, env.Store:HandleRequestAsync(alpha, { Kind = "Offer", OfferId = "CosmicVault" })))).toBe("Restricted")
			t.expect(Gems.get(dataOf(env, alpha))).toBe(2000)
			t.expect((env.Store:HandleRequestAsync(alpha, { Kind = "Offer", OfferId = "QuestReroll5" }))).toBe(true)
			env.Restricted = false
			env.PolicyError = true
			t.expect((select(2, env.Store:HandleRequestAsync(alpha, { Kind = "Offer", OfferId = "NeonArcade" })))).toBe("Restricted")
			env.PolicyError = false
			t.expect((env.Store:HandleRequestAsync(alpha, { Kind = "Offer", OfferId = "NeonArcade" }))).toBe(true)
			t.expect(Gems.get(dataOf(env, alpha))).toBe(2000 - 250 - 300)
		end)

		t.it("tells the client: StoreCatalog Offers (crates off sale where restricted) and the Policy flag", function()
			local env = setup()
			local alpha = join(env, 1)
			local open = env.Store:CatalogFor(alpha)
			t.expect(open.Policy).toEqual({ PaidRandomItemsRestricted = false })
			t.expect(open.Offers).toEqual({
				NeonArcade = { OnSale = true, Gems = 300 },
				CosmicVault = { OnSale = true, Gems = 600 },
				QuestReroll5 = { OnSale = true, Gems = 250 },
			})
			env.Restricted = true
			local closed = env.Store:CatalogFor(alpha)
			t.expect(closed.Policy).toEqual({ PaidRandomItemsRestricted = true })
			t.expect(closed.Offers.NeonArcade.OnSale).toBe(false)
			t.expect(closed.Offers.CosmicVault.OnSale).toBe(false)
			t.expect(closed.Offers.QuestReroll5.OnSale).toBe(true)
			env.Restricted = false
			env.PolicyError = true
			t.expect(env.Store:CatalogFor(alpha).Policy.PaidRandomItemsRestricted).toBe(true)
		end)
	end)

	t.describe("coin packs and gem packs 4-5 (D45, D46)", function()
		t.it("grants a coin pack's coins to Currency once, in one saved update; StoreResult Coins + CoinBalance", function()
			local env = setup()
			local alpha = join(env, 1)
			give(env, alpha, { Currency = 1000, Gems = 7 })
			local pack = ShopCatalog.pack("Coins12000")
			local receipt = { PlayerId = alpha.UserId, ProductId = 0, PurchaseId = "c-1", CurrencySpent = 219 }
			t.expect(env.Store:ProcessShopReceiptFor(receipt, "Pack", pack)).toBe(GRANTED)
			local data = dataOf(env, alpha)
			t.expect(data.Currency).toBe(13000)
			t.expect(Gems.get(data)).toBe(7) -- gems untouched
			t.expect(data.Receipts).toEqual({ "c-1" })
			t.expect(env.Server.Store:Peek("Player_1").Profile.Currency).toBe(13000) -- saved before PurchaseGranted
			t.expect(last(results(env, alpha))).toEqual({ Kind = "Pack", Action = "Buy", PackId = "Coins12000", Ok = true, Coins = 12000, CoinBalance = 13000 })
			-- a replay grants nothing
			t.expect(env.Store:ProcessShopReceiptFor(receipt, "Pack", pack)).toBe(GRANTED)
			t.expect(dataOf(env, alpha).Currency).toBe(13000)
			-- gem packs keep their 11-05 answer (Gems + Balance)
			t.expect(env.Store:ProcessShopReceiptFor({ PlayerId = 1, ProductId = 0, PurchaseId = "g-1", CurrencySpent = 1799 }, "Pack", ShopCatalog.pack("Gems15000"))).toBe(GRANTED)
			t.expect(last(results(env, alpha))).toEqual({ Kind = "Pack", Action = "Buy", PackId = "Gems15000", Ok = true, Gems = 15000, Balance = 15007 })
		end)

		t.it("caps coins at CurrencyMax", function()
			local env = setup()
			local alpha = join(env, 1)
			give(env, alpha, { Currency = ProgressionConfig.CurrencyMax - 100 })
			t.expect(env.Store:ProcessShopReceiptFor({ PlayerId = 1, ProductId = 0, PurchaseId = "c-2", CurrencySpent = 1799 }, "Pack", ShopCatalog.pack("Coins150000"))).toBe(GRANTED)
			t.expect(dataOf(env, alpha).Currency).toBe(ProgressionConfig.CurrencyMax)
			t.expect(last(results(env, alpha)).CoinBalance).toBe(ProgressionConfig.CurrencyMax)
		end)

		t.it("(audit 2026-11-12, server_meta#29) refuses a pack that would pass the cap before its prompt (BalanceFull)", function()
			local env = setup()
			local alpha = join(env, 1)
			env.Studio = true -- even a Studio test purchase is refused first
			give(env, alpha, { Currency = ProgressionConfig.CurrencyMax - 100 })
			local ok, reason = env.Store:HandleRequestAsync(alpha, { Kind = "Pack", PackId = "Coins5000" })
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("BalanceFull")
			t.expect(dataOf(env, alpha).Currency).toBe(ProgressionConfig.CurrencyMax - 100)
			give(env, alpha, { Gems = Gems.Max - 10 })
			t.expect((select(2, env.Store:HandleRequestAsync(alpha, { Kind = "Pack", PackId = "Gems6500" })))).toBe("BalanceFull")
			t.expect(Gems.get(dataOf(env, alpha))).toBe(Gems.Max - 10)
			t.expect(#env.Prompts).toBe(0)
			give(env, alpha, { Currency = 0, Gems = 0 }) -- a pack that fits is sold as before
			t.expect((env.Store:HandleRequestAsync(alpha, { Kind = "Pack", PackId = "Coins5000" }))).toBe(true)
		end)

		t.it("runs Studio test purchases of coin packs and gem packs 4-5 (Simulated); live servers refuse NoProduct", function()
			local env = setup({ NoPackProducts = true }) -- (audit 2026-11-13, round 4) the 0-id paths, on the catalog before the products
			local alpha = join(env, 1)
			env.Studio = false
			for _, id in { "Coins5000", "Gems6500", "Gems15000" } do
				t.expect((select(2, env.Store:HandleRequestAsync(alpha, { Kind = "Pack", PackId = id })))).toBe("NoProduct")
			end
			env.Studio = true
			local ok, reason = env.Store:HandleRequestAsync(alpha, { Kind = "Pack", PackId = "Coins5000" })
			t.expect(ok).toBe(true)
			t.expect(reason).toBe("Simulated")
			t.expect(last(results(env, alpha)).Coins).toBe(5000)
			t.expect(last(results(env, alpha)).Simulated).toBe(true)
			t.expect((env.Store:HandleRequestAsync(alpha, { Kind = "Pack", PackId = "Gems6500" }))).toBe(true)
			t.expect((env.Store:HandleRequestAsync(alpha, { Kind = "Pack", PackId = "Gems15000" }))).toBe(true)
			local data = dataOf(env, alpha)
			t.expect(Gems.get(data)).toBe(21500)
			t.expect(#env.Prompts).toBe(0)
		end)

		t.it("lists all ten packs in StoreCatalog", function()
			local env = setup()
			local alpha = join(env, 1)
			local catalog = env.Store:CatalogFor(alpha)
			for _, id in ShopCatalog.AllPackOrder do
				t.expect(catalog.Packs[id]).toEqual({ Purchasable = true, Giftable = true }) -- (audit 2026-11-13, round 4) real products, live
			end
			env.Studio = true
			t.expect(env.Store:CatalogFor(alpha).Packs.Coins150000).toEqual({ Purchasable = true, Giftable = true })
		end)
	end)

	t.describe("validators", function()
		t.it("takes Offer with exactly an OfferId, gifts naming exactly one bundle / deal / pack, and RequestGiftCheck", function()
			local purchase = RequestSchemas.Validators.RequestStorePurchase
			for _, payload in {
				{ Kind = "Offer", OfferId = "NeonArcade" },
				{ Kind = "Gift", DealId = "InkAK_Chalk", RecipientUserId = 5 },
				{ Kind = "Gift", PackId = "Coins5000", RecipientUserId = -2 },
				{ Kind = "Gift", BundleId = "TestBundle", RecipientUserId = 5 },
				{ Kind = "Pack", PackId = "Coins150000" },
			} :: { any } do
				t.expect((purchase(payload))).toBe(true)
			end
			for _, payload in {
				{ Kind = "Offer" },
				{ Kind = "Offer", OfferId = "NeonArcade", PackId = "Gems500" },
				{ Kind = "Offer", OfferId = "NeonArcade", RecipientUserId = 5 },
				{ Kind = "Offer", OfferId = 5 },
				{ Kind = "Gift", RecipientUserId = 5 },
				{ Kind = "Gift", OfferId = "NeonArcade", RecipientUserId = 5 }, -- offers are never gifted
				{ Kind = "Gift", DealId = "X", PackId = "Y", RecipientUserId = 5 },
				{ Kind = "Gift", BundleId = "TestBundle", DealId = "X", RecipientUserId = 5 },
				{ Kind = "Buy", BundleId = "TestBundle", OfferId = "NeonArcade" },
			} :: { any } do
				t.expect((purchase(payload))).toBe(false)
			end
			local check = RequestSchemas.Validators.RequestGiftCheck
			t.expect((check({ Kind = "Bundle", Id = "TestBundle" }))).toBe(true)
			t.expect((check({ Kind = "Deal", Id = "InkAK_Chalk" }))).toBe(true)
			t.expect((check({ Kind = "Pack", Id = "Gems500" }))).toBe(true)
			for _, payload in {
				{ Kind = "Offer", Id = "NeonArcade" },
				{ Kind = "Deal" },
				{ Kind = "Deal", Id = "" },
				{ Kind = "Deal", Id = string.rep("a", 65) },
				{ Kind = "Deal", Id = "X", Extra = 1 },
				"Deal",
			} :: { any } do
				t.expect((check(payload))).toBe(false)
			end
		end)
	end)
end
