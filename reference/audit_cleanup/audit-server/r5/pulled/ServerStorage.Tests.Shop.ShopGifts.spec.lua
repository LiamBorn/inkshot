--!strict
--[[
	Shop/ShopGifts (Shop v2, shop2-server, 2026-11-11; reference/shop_v2/build/CONTRACT.md §4.7, record
	reference/shop_v2/build/server/CHANGES.md): gifts of daily deals and packs (D34) through StoreService/Store on a
	ProfileManager + Inventory over one MockDataStore (the Data/StoreService harness) with its own test shop:
	  * a deal gift: PendingGift holds the deal's ref ("Deal:<id>"), its rarity tier's gift product is prompted, the
	    receipt's token is delivered at once to a recipient in this server (the skin + the missing base gun, receipt
	    "gift:<id>", GiftReceived with Kind / Id) and the buyer's StoreResult names DealId and RecipientName;
	  * a pack gift: the recipient's gems / coins land once; a replayed receipt grants nothing;
	  * an offline recipient: a GiftInbox entry { PurchaseId, Kind, Id, BundleId = ref, ... } claimed on their next join;
	    an 11-05 entry (no Kind) still claims as a bundle;
	  * refusals before any prompt (SelfGift, RecipientOwns, NotOnSale, NoProduct, unknown ids, TooManyGifts), a cancelled
	    prompt, Studio test gifts (gift product 0: no prompt, Simulated), a deal tier receipt with no pending deal
	    (RefundGems, Reason "Refunded");
	  * GiftCheck (the picker's OWNED rows, D41) and GiftInbox's old / new entry formats.
	Owner: Shop v2, shop2-server.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Services = ServerScriptService.Server.Services
local BundleCatalog = require(ReplicatedStorage.Shared.Config.BundleCatalog)
local Gems = require(Services.DataService.Gems)
local GiftInbox = require(Services.StoreService.GiftInbox)
local ProfileSchema = require(Services.DataService.ProfileSchema)
local Store = require(Services.StoreService.Store)
local StoreConfig = require(Services.StoreService.StoreConfig)
local Support = require(script.Parent.Parent.Data.Support)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local GRANTED = Enum.ProductPurchaseDecision.PurchaseGranted
local DAY = 86400

local SKINS: { [string]: any } = table.freeze({
	InkAK_Koi = { Id = "InkAK_Koi", ItemId = "InkAK", DisplayName = "Koi AK", SortOrder = 1, Price = 0, Value = 0 },
	InkPistol_Koi = { Id = "InkPistol_Koi", ItemId = "InkPistol", DisplayName = "Koi Pistol", SortOrder = 1, Price = 0, Value = 0 },
	InkSniper_Koi = { Id = "InkSniper_Koi", ItemId = "InkSniper", DisplayName = "Koi Sniper", SortOrder = 1, Price = 0, Value = 0 },
})

-- One bundle (for the 11-05 inbox entry): the Koi AK.
local function bundles(now: number): any
	local list: { [string]: any } = {
		Koi = {
			Id = "Koi",
			DisplayName = "KOI",
			CardImage = "",
			ValueText = "",
			Items = { { ItemId = "InkAK", SkinId = "InkAK_Koi" } },
			ProductId = 1001,
			GiftProductId = 1002,
			StartsAt = now - DAY,
			EndsAt = now + DAY,
			Limited = true,
		},
	}
	local fake: any = { Order = { "Koi" }, Bundles = list, isOnSale = BundleCatalog.isOnSale }
	function fake.get(id: string?): any
		return if id ~= nil then list[id] else nil
	end
	function fake.ofProduct(productId: number): (any, string?)
		if productId == 1001 then
			return list.Koi, "Buy"
		elseif productId == 1002 then
			return list.Koi, "Gift"
		end
		return nil, nil
	end
	return fake
end

-- A ShopCatalog-shaped test shop: deals of two tiers (gift products per tier), a gem and a coin pack (gift products
-- per pack), and gift-product-less ones for the NoProduct / Studio paths.
local function shop(today: number): any
	local function deal(id: string, itemId: string, skinId: string, rarity: string): any
		return { Id = id, Kind = "Skin", ItemId = itemId, SkinId = skinId, Rarity = rarity, ProductId = 0, ListPrice = 349, RefundGems = 1762 }
	end
	local deals: { [string]: any } = {
		DealAK = deal("DealAK", "InkAK", "InkAK_Koi", "Epic"),
		DealSniper = deal("DealSniper", "InkSniper", "InkSniper_Koi", "Rare"),
		DealPistol = deal("DealPistol", "InkPistol", "InkPistol_Koi", "Common"), -- its tier has no gift product
		DealOld = deal("DealOld", "InkPistol", "InkPistol_Koi", "Epic"),
	}
	local packs: { [string]: any } = {
		Gems500 = { Id = "Gems500", Currency = "Gems", Gems = 500, Coins = 0, Amount = 500, ProductId = 0, ListPrice = 99, GiftProductId = 9001 },
		Coins5000 = { Id = "Coins5000", Currency = "Coins", Gems = 0, Coins = 5000, Amount = 5000, ProductId = 0, ListPrice = 99, GiftProductId = 9002 },
		Gems6500 = { Id = "Gems6500", Currency = "Gems", Gems = 6500, Coins = 0, Amount = 6500, ProductId = 0, ListPrice = 899, GiftProductId = 0 },
	}
	local tiers: { [string]: number } = { Epic = 9101, Rare = 9102, Common = 0 }
	local fake: any = {
		PackOrder = { "Gems500" },
		AllPackOrder = { "Gems500", "Coins5000", "Gems6500" },
		DealPrices = { Common = 149, Rare = 279, Epic = 349 },
	}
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
			return { "DealAK", "DealSniper", "DealPistol" }
		end
		return { "DealOld" }
	end
	function fake.ofProduct(_productId: number): (any, string?)
		return nil, nil
	end
	function fake.giftProductId(kind: string, id: string): number
		if kind == "Deal" then
			local entry = deals[id]
			return if entry ~= nil then tiers[entry.Rarity] or 0 else 0
		elseif kind == "Pack" then
			local entry = packs[id]
			return if entry ~= nil then entry.GiftProductId else 0
		end
		return 0
	end
	function fake.ofGiftProduct(productId: number): (string?, any)
		if productId == 0 then
			return nil, nil
		end
		for _, entry in packs do
			if entry.GiftProductId == productId then
				return "Pack", entry
			end
		end
		for tier, id in tiers do
			if id == productId then
				return "Deal", tier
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
		GetPlayers = function(): { any }
			local list = {}
			for _, player in env.Players do
				table.insert(list, player)
			end
			return list
		end,
		NameOf = function(userId: number): string?
			return if userId > 5000 then "Friend" .. userId else nil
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

local function leave(env: any, userId: number)
	env.Players[userId] = nil
end

local function receipt(player: any, productId: number, purchaseId: string): any
	return { PlayerId = player.UserId, ProductId = productId, PurchaseId = purchaseId, CurrencySpent = 349 }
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
	t.describe("gifts of deals and packs (D34)", function()
		t.it("gifts a deal to a player here: the tier's prompt, the token, the skin + base gun at once, DealId + RecipientName", function()
			local env = setup()
			local alpha = join(env, 1)
			local bravo = join(env, 2)
			local now = env.Server.Clock.Now()
			local ok, reason = env.Store:HandleRequestAsync(alpha, { Kind = "Gift", DealId = "DealSniper", RecipientUserId = 2 })
			t.expect(ok).toBe(true)
			t.expect(reason).toBe("Prompted")
			t.expect(env.Prompts[1].ProductId).toBe(9102) -- the Rare tier's gift product
			t.expect(dataOf(env, alpha).PendingGift).toEqual({ BundleId = "Deal:DealSniper", RecipientUserId = 2, Expires = now + StoreConfig.PendingGiftSeconds })
			env.Store:OnPromptFinished(alpha, 9102, true)
			t.expect(env.Store:ProcessReceipt(receipt(alpha, 9102, "g-1"))).toBe(GRANTED)
			local buyer = dataOf(env, alpha)
			t.expect(buyer.Receipts).toEqual({ "g-1" })
			t.expect(buyer.GiftTokens).toEqual({}) -- spent on the delivery
			t.expect(buyer.PendingGift).toBeNil()
			t.expect(env.Inv.Inventory:Owns(alpha, "InkSniper_Koi")).toBe(false)
			t.expect(env.Inv.Inventory:Owns(bravo, "InkSniper_Koi")).toBe(true)
			t.expect(env.Inv.Inventory:Owns(bravo, "InkSniper")).toBe(true) -- the base gun came with it
			t.expect(dataOf(env, bravo).Receipts).toEqual({ "gift:g-1" })
			local received = last(notes(env, bravo, "GiftReceived"))
			t.expect(received.Kind).toBe("Deal")
			t.expect(received.Id).toBe("DealSniper")
			t.expect(received.BundleId).toBeNil() -- 11-05 readers skip it
			t.expect(received.FromUserId).toBe(1)
			t.expect(received.FromName).toBe("Player1")
			t.expect(last(notes(env, alpha, "StoreResult"))).toEqual({
				Kind = "Gift",
				Action = "Gift",
				DealId = "DealSniper",
				Ok = true,
				RecipientUserId = 2,
				RecipientName = "Player2",
			})
			-- the receipt again: nothing more for anyone
			t.expect(env.Store:ProcessReceipt(receipt(alpha, 9102, "g-1"))).toBe(GRANTED)
			t.expect(#notes(env, bravo, "GiftReceived")).toBe(1)
		end)

		t.it("gifts packs: the recipient's gems / coins land once", function()
			local env = setup()
			local alpha = join(env, 1)
			local bravo = join(env, 2)
			t.expect((env.Store:HandleRequestAsync(alpha, { Kind = "Gift", PackId = "Coins5000", RecipientUserId = 2 }))).toBe(true)
			t.expect(env.Prompts[1].ProductId).toBe(9002)
			env.Store:OnPromptFinished(alpha, 9002, true)
			t.expect(env.Store:ProcessReceipt(receipt(alpha, 9002, "p-1"))).toBe(GRANTED)
			t.expect(dataOf(env, bravo).Currency).toBe(5000)
			t.expect(last(notes(env, bravo, "GiftReceived")).Coins).toBe(5000)
			t.expect(last(notes(env, alpha, "StoreResult")).PackId).toBe("Coins5000")
			t.expect(last(notes(env, alpha, "StoreResult")).Ok).toBe(true)
			t.expect((env.Store:HandleRequestAsync(alpha, { Kind = "Gift", PackId = "Gems500", RecipientUserId = 2 }))).toBe(true)
			env.Store:OnPromptFinished(alpha, 9001, true)
			t.expect(env.Store:ProcessReceipt(receipt(alpha, 9001, "p-2"))).toBe(GRANTED)
			t.expect(env.Store:ProcessReceipt(receipt(alpha, 9001, "p-2"))).toBe(GRANTED) -- a replay
			t.expect(Gems.get(dataOf(env, bravo))).toBe(500)
			t.expect(last(notes(env, bravo, "GiftReceived")).Gems).toBe(500)
			t.expect(Gems.get(dataOf(env, alpha))).toBe(0) -- the buyer gets nothing but the gift
			t.expect(dataOf(env, bravo).Receipts).toEqual({ "gift:p-1", "gift:p-2" })
		end)

		t.it("puts a gift for someone offline in their inbox (Kind / Id / ref), claimed on their next join; 11-05 entries too", function()
			local env = setup()
			local alpha = join(env, 1)
			t.expect((env.Store:HandleRequestAsync(alpha, { Kind = "Gift", DealId = "DealAK", RecipientUserId = 5005 }))).toBe(true)
			env.Store:OnPromptFinished(alpha, 9101, true)
			t.expect(env.Store:ProcessReceipt(receipt(alpha, 9101, "g-4"))).toBe(GRANTED)
			t.expect(dataOf(env, alpha).GiftTokens).toEqual({})
			local inbox = env.Server.Store:Peek(StoreConfig.InboxKeyPrefix .. "5005")
			t.expect(#inbox.Entries).toBe(1)
			local entry = inbox.Entries[1]
			t.expect(entry.PurchaseId).toBe("g-4")
			t.expect(entry.Kind).toBe("Deal")
			t.expect(entry.Id).toBe("DealAK")
			t.expect(entry.BundleId).toBe("Deal:DealAK") -- an 11-05 server keeps it (no such bundle)
			t.expect(entry.FromUserId).toBe(1)
			t.expect(last(notes(env, alpha, "StoreResult")).RecipientName).toBe("Friend5005")
			-- an 11-05 entry (bundle, no Kind) waits beside it
			local added = GiftInbox.addAsync(env.Server.Store, StoreConfig.InboxKeyPrefix .. "5005", {
				PurchaseId = "old-1",
				BundleId = "Koi",
				FromUserId = 1,
				FromName = "Player1",
				At = 5,
			} :: any, { Wait = function(_seconds: number) end })
			t.expect(added).toBe(true)
			local friend = join(env, 5005)
			t.expect(env.Store:ClaimInboxAsync(friend)).toBe(2)
			t.expect(env.Inv.Inventory:Owns(friend, "InkAK_Koi")).toBe(true)
			local claimed = notes(env, friend, "GiftReceived")
			t.expect(#claimed).toBe(2)
			t.expect(claimed[1].Kind).toBe("Deal")
			t.expect(claimed[2].BundleId).toBe("Koi")
			t.expect(claimed[2].Kind).toBe("Bundle")
			t.expect(claimed[2].AsToken).toBe(true) -- the deal's copy came first, so the bundle became their gift to send
			t.expect(#env.Server.Store:Peek(StoreConfig.InboxKeyPrefix .. "5005").Entries).toBe(0)
			t.expect(env.Store:ClaimInboxAsync(friend)).toBe(0) -- idempotent
		end)

		t.it("refuses before any prompt: self, an owner, another day's deal, no gift product, unknown ids, too many tokens", function()
			local env = setup()
			local alpha = join(env, 1)
			local bravo = join(env, 2)
			t.expect(env.Store:ProcessShopReceiptFor(receipt(bravo, 0, "own-1"), "Deal", env.Store._shop.deal("DealSniper"))).toBe(GRANTED)
			local cases: { { Payload: any, Reason: string } } = {
				{ Payload = { Kind = "Gift", DealId = "DealAK", RecipientUserId = 1 }, Reason = "SelfGift" },
				{ Payload = { Kind = "Gift", DealId = "DealSniper", RecipientUserId = 2 }, Reason = "RecipientOwns" },
				{ Payload = { Kind = "Gift", DealId = "DealOld", RecipientUserId = 2 }, Reason = "NotOnSale" },
				{ Payload = { Kind = "Gift", DealId = "DealPistol", RecipientUserId = 2 }, Reason = "NoProduct" },
				{ Payload = { Kind = "Gift", PackId = "Gems6500", RecipientUserId = 2 }, Reason = "NoProduct" },
				{ Payload = { Kind = "Gift", DealId = "QaNoSuchDeal", RecipientUserId = 2 }, Reason = "UnknownDeal" },
				{ Payload = { Kind = "Gift", PackId = "QaNoSuchPack", RecipientUserId = 2 }, Reason = "UnknownPack" },
				{ Payload = { Kind = "Gift", PackId = "Gems500", RecipientUserId = 777 }, Reason = "UnknownRecipient" },
				{ Payload = { Kind = "Gift", PackId = "Gems500" }, Reason = "NoRecipient" },
			}
			for _, case in cases do
				local ok, reason = env.Store:HandleRequestAsync(alpha, case.Payload)
				t.expect(ok).toBe(false)
				t.expect(reason).toBe(case.Reason)
				local answer = last(notes(env, alpha, "StoreResult"))
				t.expect(answer.Kind).toBe("Gift")
				t.expect(answer.Reason).toBe(case.Reason)
				t.expect(answer.BundleId).toBeNil()
				t.expect(answer.DealId or answer.PackId).toBe(case.Payload.DealId or case.Payload.PackId)
			end
			t.expect(#env.Prompts).toBe(0)
			t.expect(#env.Reports).toBe(2) -- only the unknown ids look hostile
			t.expect(dataOf(env, alpha).PendingGift).toBeNil()
			-- MaxGiftTokens undelivered tokens are the limit
			env.Server.Manager:Update(alpha, function(profile)
				for index = 1, ProfileSchema.MaxGiftTokens do
					table.insert(profile.GiftTokens, { BundleId = "Pack:Gems500", PurchaseId = "t-" .. index, At = 1, RecipientUserId = 777 })
				end
			end)
			t.expect((select(2, env.Store:HandleRequestAsync(alpha, { Kind = "Gift", PackId = "Coins5000", RecipientUserId = 2 })))).toBe("TooManyGifts")
		end)

		t.it("answers a closed gift prompt Cancelled with DealId and forgets the PendingGift", function()
			local env = setup()
			local alpha = join(env, 1)
			join(env, 2)
			t.expect((env.Store:HandleRequestAsync(alpha, { Kind = "Gift", DealId = "DealAK", RecipientUserId = 2 }))).toBe(true)
			t.expect(dataOf(env, alpha).PendingGift).never.toBeNil()
			env.Store:OnPromptFinished(alpha, 9101, false)
			t.expect(last(notes(env, alpha, "StoreResult"))).toEqual({ Kind = "Gift", Action = "Gift", DealId = "DealAK", Ok = false, Reason = "Cancelled", RecipientUserId = 2 })
			t.expect(dataOf(env, alpha).PendingGift).toBeNil()
		end)

		t.it("runs Studio test gifts of a gift product 0 through the real path: no prompt, delivered, Simulated", function()
			local env = setup()
			local alpha = join(env, 1)
			local bravo = join(env, 2)
			env.Studio = true
			local ok, reason = env.Store:HandleRequestAsync(alpha, { Kind = "Gift", PackId = "Gems6500", RecipientUserId = 2 })
			t.expect(ok).toBe(true)
			t.expect(reason).toBe("Simulated")
			t.expect(#env.Prompts).toBe(0)
			t.expect(Gems.get(dataOf(env, bravo))).toBe(6500)
			local answer = last(notes(env, alpha, "StoreResult"))
			t.expect(answer.PackId).toBe("Gems6500")
			t.expect(answer.Ok).toBe(true)
			t.expect(answer.Simulated).toBe(true)
			t.expect((env.Store:HandleRequestAsync(alpha, { Kind = "Gift", DealId = "DealPistol", RecipientUserId = 2 }))).toBe(true)
			t.expect(env.Inv.Inventory:Owns(bravo, "InkPistol_Koi")).toBe(true)
		end)

		t.it("pays the tier's RefundGems for a deal tier receipt with no pending deal gift (no Robux lost)", function()
			local env = setup()
			local alpha = join(env, 1)
			t.expect(env.Store:ProcessReceipt(receipt(alpha, 9101, "lost-1"))).toBe(GRANTED)
			local data = dataOf(env, alpha)
			t.expect(Gems.get(data)).toBe(math.floor(349 * 500 / 99))
			t.expect(data.GiftTokens).toEqual({})
			t.expect(last(notes(env, alpha, "StoreResult"))).toEqual({ Kind = "Gift", Action = "Gift", Ok = false, Reason = "Refunded", Gems = 1762, Balance = 1762 })
			t.expect(env.Store:ProcessReceipt(receipt(alpha, 9101, "lost-1"))).toBe(GRANTED) -- a replay pays nothing more
			t.expect(Gems.get(dataOf(env, alpha))).toBe(1762)
		end)

		t.it("keeps a paid gift with the buyer when the recipient came to own the deal, and sends it on request later", function()
			local env = setup()
			local alpha = join(env, 1)
			local bravo = join(env, 2)
			t.expect((env.Store:HandleRequestAsync(alpha, { Kind = "Gift", DealId = "DealAK", RecipientUserId = 2 }))).toBe(true)
			env.Store:OnPromptFinished(alpha, 9101, true)
			-- bravo gets the skin before the receipt arrives
			t.expect(env.Store:ProcessShopReceiptFor(receipt(bravo, 0, "own-2"), "Deal", env.Store._shop.deal("DealAK"))).toBe(GRANTED)
			t.expect(env.Store:ProcessReceipt(receipt(alpha, 9101, "g-9"))).toBe(GRANTED)
			local answer = last(notes(env, alpha, "StoreResult"))
			t.expect(answer.Ok).toBe(false)
			t.expect(answer.Reason).toBe("GiftKept")
			t.expect(answer.Detail).toBe("RecipientOwns")
			t.expect(dataOf(env, alpha).GiftTokens).toEqual({ { BundleId = "Deal:DealAK", PurchaseId = "g-9", At = env.Server.Clock.Now() } })
			local charlie = join(env, 3)
			local ok, reason = env.Store:HandleRequestAsync(alpha, { Kind = "Gift", DealId = "DealAK", RecipientUserId = 3 })
			t.expect(ok).toBe(true)
			t.expect(reason).toBe("Handled") -- the kept token, no new purchase
			t.expect(#env.Prompts).toBe(1)
			t.expect(env.Inv.Inventory:Owns(charlie, "InkAK_Koi")).toBe(true)
			t.expect(dataOf(env, alpha).GiftTokens).toEqual({})
		end)

		t.it("(audit 2026-11-12, server_meta#26) a paid gift receipt still fits when the buyer holds MaxGiftTokens tokens", function()
			local env = setup()
			local alpha = join(env, 1)
			local bravo = join(env, 2)
			t.expect((env.Store:HandleRequestAsync(alpha, { Kind = "Gift", PackId = "Coins5000", RecipientUserId = 2 }))).toBe(true)
			env.Store:OnPromptFinished(alpha, 9002, true)
			-- the buyer's tokens filled up while the prompt was open
			env.Server.Manager:Update(alpha, function(profile)
				for index = 1, ProfileSchema.MaxGiftTokens do
					table.insert(profile.GiftTokens, { BundleId = "Pack:Gems500", PurchaseId = "t-" .. index, At = 1, RecipientUserId = 777 })
				end
			end)
			t.expect(ProfileSchema.MaxGiftTokensStored > ProfileSchema.MaxGiftTokens).toBe(true)
			t.expect(env.Store:ProcessReceipt(receipt(alpha, 9002, "p-full"))).toBe(GRANTED)
			t.expect(dataOf(env, bravo).Currency).toBe(5000) -- delivered
		end)

		t.it("(audit 2026-11-12, server_meta#28) looks up a recipient outside this server at most once per GiftLookupGap s", function()
			local env = setup()
			local alpha = join(env, 1)
			t.expect((env.Store:HandleRequestAsync(alpha, { Kind = "Gift", DealId = "DealAK", RecipientUserId = 5005 }))).toBe(true)
			env.Store:OnPromptFinished(alpha, 9101, false) -- closed without buying
			t.expect((select(2, env.Store:HandleRequestAsync(alpha, { Kind = "Gift", DealId = "DealAK", RecipientUserId = 5006 })))).toBe("TryAgain")
			join(env, 2)
			t.expect((env.Store:HandleRequestAsync(alpha, { Kind = "Gift", DealId = "DealAK", RecipientUserId = 2 }))).toBe(true) -- here: no lookup
			env.Store:OnPromptFinished(alpha, 9101, false)
			env.Server.Clock.Wait(3)
			t.expect((env.Store:HandleRequestAsync(alpha, { Kind = "Gift", DealId = "DealAK", RecipientUserId = 5006 }))).toBe(true)
		end)
	end)

	t.describe("GiftCheck (D41)", function()
		t.it("names the owners in this server by user id; packs are never owned; an unknown item is nobody's (reported)", function()
			local env = setup()
			local alpha = join(env, 1)
			local bravo = join(env, 2)
			join(env, 3)
			t.expect(env.Store:ProcessShopReceiptFor(receipt(bravo, 0, "own-3"), "Deal", env.Store._shop.deal("DealSniper"))).toBe(GRANTED)
			t.expect(env.Store:GiftCheck(alpha, { Kind = "Deal", Id = "DealSniper" })).toEqual({ ["2"] = true })
			t.expect(last(notes(env, alpha, "GiftCheck"))).toEqual({ Kind = "Deal", Id = "DealSniper", Owned = { ["2"] = true } })
			t.expect(env.Store:GiftCheck(alpha, { Kind = "Pack", Id = "Gems500" })).toEqual({})
			t.expect(env.Store:GiftCheck(alpha, { Kind = "Bundle", Id = "Koi" })).toEqual({})
			t.expect(#env.Reports).toBe(0)
			t.expect(env.Store:GiftCheck(alpha, { Kind = "Deal", Id = "QaNoSuchDeal" })).toEqual({})
			t.expect(#env.Reports).toBe(1)
			t.expect(last(notes(env, alpha, "GiftCheck")).Owned).toEqual({})
			leave(env, 2)
			t.expect(env.Store:GiftCheck(alpha, { Kind = "Deal", Id = "DealSniper" })).toEqual({}) -- only players here
		end)
	end)

	t.describe("GiftInbox entries (old and new)", function()
		t.it("keeps 11-05 entries and Kind / Id entries; drops a Kind without an Id or an unknown Kind", function()
			local old = { PurchaseId = "a", BundleId = "Koi", FromUserId = 1, FromName = "A", At = 1 }
			local new = { PurchaseId = "b", BundleId = "Deal:DealAK", Kind = "Deal", Id = "DealAK", FromUserId = 1, FromName = "A", At = 1 }
			t.expect(GiftInbox.validEntry(old)).toBe(true)
			t.expect(GiftInbox.validEntry(new)).toBe(true)
			t.expect(GiftInbox.validEntry({ PurchaseId = "c", BundleId = "Pack:Gems500", Kind = "Pack", FromUserId = 1, FromName = "A", At = 1 })).toBe(false)
			t.expect(GiftInbox.validEntry({ PurchaseId = "d", BundleId = "X", Kind = "Offer", Id = "NeonArcade", FromUserId = 1, FromName = "A", At = 1 })).toBe(false)
			t.expect(GiftInbox.validEntry({ PurchaseId = "e", Kind = "Deal", Id = "DealAK", FromUserId = 1, FromName = "A", At = 1 })).toBe(false) -- BundleId stays required
			local record = GiftInbox.normalize({ Format = 1, Entries = { old, new } }, 2) :: any
			t.expect(#record.Entries).toBe(2)
			t.expect(record.Entries[1].Kind).toBeNil()
			t.expect(record.Entries[2].Kind).toBe("Deal")
			t.expect(record.Entries[2].Id).toBe("DealAK")
			t.expect(Store.parseGiftRef("Deal:DealAK")).toBe("Deal")
			t.expect(select(2, Store.parseGiftRef("Pack:Coins5000"))).toBe("Coins5000")
			t.expect(Store.parseGiftRef("Koi")).toBe("Bundle")
			t.expect(Store.giftRef("Pack", "Gems500")).toBe("Pack:Gems500")
			t.expect(Store.giftRef("Bundle", "Koi")).toBe("Koi")
		end)
	end)
end
