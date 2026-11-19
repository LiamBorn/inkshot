--!strict
--[[
	Data/StoreService (weapon showroom, 2026-10-08; PLAN §§9-10): the Robux store's server logic (StoreService/Store)
	on a ProfileManager + Inventory over one MockDataStore with a fake clock: requests are checked before any prompt
	(unknown bundle, off sale, owned, NoProduct, recipients), ProcessReceipt grants once per PurchaseId, waits for a
	loaded profile (NotProcessedYet), includes the base weapon (S11), saves before PurchaseGranted, gift tokens are
	granted first and delivered to a recipient in the server or their GiftInbox (claimed once on join), a failed
	delivery keeps the token with the buyer, the StoreCatalog answer, Inventory.GrantCopiesAsync and the Studio
	simulate / reset tools. Uses its own test skins and bundles (the real catalog's skins are stream A's).
	(Shop build, shop-systems, 2026-11-04) Every StoreResult now also names its request's Kind (a bundle's = its Action);
	the exact-shape checks below carry it. Packs and daily deals: Tests/Shop/StorePacks.
	Owner: weapon showroom stream B.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Services = ServerScriptService.Server.Services
local BundleCatalog = require(ReplicatedStorage.Shared.Config.BundleCatalog)
local MockDataStore = require(Services.DataService.MockDataStore)
local GiftInbox = require(Services.StoreService.GiftInbox)
local ProfileSchema = require(Services.DataService.ProfileSchema) -- (audit 2026-11-12)
local Store = require(Services.StoreService.Store)
local StoreConfig = require(Services.StoreService.StoreConfig)
local Support = require(script.Parent.Support)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local GRANTED = Enum.ProductPurchaseDecision.PurchaseGranted
local NOT_YET = Enum.ProductPurchaseDecision.NotProcessedYet
local DAY = 86400

-- Premium test skins: two on the starter guns (the Test Bundle's shape) and one on the Ink Sniper (not a starter).
local SKINS: { [string]: any } = table.freeze({
	InkAK_Koi = { Id = "InkAK_Koi", ItemId = "InkAK", DisplayName = "Koi AK", SortOrder = 1, Price = 0, Value = 0 },
	InkPistol_Koi = { Id = "InkPistol_Koi", ItemId = "InkPistol", DisplayName = "Koi Pistol", SortOrder = 1, Price = 0, Value = 0 },
	InkSniper_Koi = { Id = "InkSniper_Koi", ItemId = "InkSniper", DisplayName = "Koi Sniper", SortOrder = 1, Price = 0, Value = 0 },
})

local function bundle(id: string, items: { any }, product: number, gift: number, startsAt: number, endsAt: number): any
	return {
		Id = id,
		DisplayName = string.upper(id),
		CardImage = "",
		ValueText = "",
		Items = items,
		ProductId = product,
		GiftProductId = gift,
		StartsAt = startsAt,
		EndsAt = endsAt,
		Limited = true,
	}
end

-- A BundleCatalog-shaped table over test bundles.
local function catalog(now: number): any
	local bundles: { [string]: any } = {
		Koi = bundle("Koi", { { ItemId = "InkAK", SkinId = "InkAK_Koi" }, { ItemId = "InkPistol", SkinId = "InkPistol_Koi" } }, 1001, 1002, now - DAY, now + DAY),
		Sniper = bundle("Sniper", { { ItemId = "InkSniper", SkinId = "InkSniper_Koi" } }, 2001, 2002, now - DAY, now + DAY),
		Free = bundle("Free", { { ItemId = "InkAK", SkinId = "InkAK_Koi" } }, 0, 0, now - DAY, now + DAY), -- products not created
		Old = bundle("Old", { { ItemId = "InkPistol", SkinId = "InkPistol_Koi" } }, 3001, 3002, now - 2 * DAY, now - DAY),
		Broken = bundle("Broken", { { ItemId = "InkRPG", SkinId = "InkRPG_Nope" } }, 4001, 4002, now - DAY, now + DAY),
	}
	local order = { "Koi", "Sniper", "Free", "Old", "Broken" }
	local fake: any = { Order = order, Bundles = bundles, isOnSale = BundleCatalog.isOnSale }
	function fake.get(id: string?): any
		return if id ~= nil then bundles[id] else nil
	end
	function fake.ofProduct(productId: number): (any, string?)
		for _, id in order do
			local entry = bundles[id]
			if productId ~= 0 and entry.ProductId == productId then
				return entry, "Buy"
			elseif productId ~= 0 and entry.GiftProductId == productId then
				return entry, "Gift"
			end
		end
		return nil, nil
	end
	return fake
end

local function setup(overrides: { [string]: any }?): any
	local inv = Support.inventory(nil, SKINS)
	local server = inv.Server
	local manager = server.Manager
	local config = table.clone(StoreConfig) :: any
	config.ReceiptLoadWait = 0
	for key, value in overrides or {} do
		config[key] = value
	end
	local env: any = {
		Inv = inv,
		Server = server,
		Players = {},
		Prompts = {},
		Notes = {},
		Reports = {},
		Logs = {},
		Names = { [5005] = "OfflineFriend" },
		Prices = { [1001] = 160 },
		PromptOk = true,
		SaveFails = 0,
	}
	env.Catalog = catalog(server.Clock.Now())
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
		NameOf = function(userId: number): string?
			return env.Names[userId]
		end,
		Notify = function(player: any, payload: any)
			table.insert(env.Notes, { Player = player, Kind = payload.Kind, Data = payload.Data })
		end,
		Report = function(player: any, category: string, severity: string, detail: string?)
			table.insert(env.Reports, { Player = player, Category = category, Severity = severity, Detail = detail })
		end,
		Catalog = env.Catalog,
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
	return { PlayerId = player.UserId, ProductId = productId, PurchaseId = purchaseId, CurrencySpent = 160 }
end

local function dataOf(env: any, player: any): any
	return env.Server.Manager:GetData(player)
end

-- The Notify notes of one kind sent to `player`.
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
	t.describe("requests", function()
		t.it("prompts the bundle's product after checking a Buy, and is busy until the prompt closes", function()
			local env = setup()
			local alpha = join(env, 1)
			local ok, reason = env.Store:HandleRequestAsync(alpha, { Kind = "Buy", BundleId = "Koi" })
			t.expect(reason).toBe("Prompted")
			t.expect(ok).toBe(true)
			t.expect(#env.Prompts).toBe(1)
			t.expect(env.Prompts[1].ProductId).toBe(1001)
			t.expect((select(2, env.Store:HandleRequestAsync(alpha, { Kind = "Buy", BundleId = "Koi" })))).toBe("Busy")
			t.expect(last(notes(env, alpha, "StoreResult")).Reason).toBe("Busy")
			env.Store:OnPromptFinished(alpha, 1001, false)
			local cancelled = last(notes(env, alpha, "StoreResult"))
			t.expect(cancelled).toEqual({ BundleId = "Koi", Action = "Buy", Kind = "Buy", Ok = false, Reason = "Cancelled" })
			t.expect((select(2, env.Store:HandleRequestAsync(alpha, { Kind = "Buy", BundleId = "Koi" })))).toBe("Prompted")
			t.expect(#env.Prompts).toBe(2)
		end)

		t.it("refuses before any prompt: unknown (reported), off sale, NoProduct, misconfigured, already owned", function()
			local env = setup()
			local alpha = join(env, 1)
			local cases: { { Bundle: any, Reason: string } } = {
				{ Bundle = "QaNoSuchBundle", Reason = "UnknownBundle" },
				{ Bundle = "Old", Reason = "NotOnSale" },
				{ Bundle = "Free", Reason = "NoProduct" },
				{ Bundle = "Broken", Reason = "Unavailable" },
				{ Bundle = "Koi", Reason = "AlreadyOwned" }, -- after the receipt below
			}
			for _, case in cases do
				if case.Bundle == "Koi" then
					t.expect(env.Store:ProcessReceipt(receipt(alpha, 1001, "owned-1"))).toBe(GRANTED)
				end
				local ok, reason = env.Store:HandleRequestAsync(alpha, { Kind = "Buy", BundleId = case.Bundle })
				t.expect(ok).toBe(false)
				t.expect(reason).toBe(case.Reason)
				t.expect(last(notes(env, alpha, "StoreResult")).Reason).toBe(case.Reason)
			end
			t.expect(#env.Prompts).toBe(0)
			t.expect(#env.Reports).toBe(1) -- only the unknown bundle looks hostile
			t.expect(env.Reports[1].Category).toBe("Store.Request")
			t.expect(env.Reports[1].Severity).toBe("Low")
			t.expect(dataOf(env, alpha).PendingGift).toBeNil()
		end)

		t.it("refuses gifts to nobody, to yourself, to unknown users and to owners", function()
			local env = setup()
			local alpha = join(env, 1)
			local bravo = join(env, 2)
			t.expect(env.Store:ProcessReceipt(receipt(bravo, 1001, "bravo-1"))).toBe(GRANTED)
			local cases: { { Recipient: any, Reason: string } } = {
				{ Recipient = nil, Reason = "NoRecipient" },
				{ Recipient = 1, Reason = "SelfGift" },
				{ Recipient = 0, Reason = "UnknownRecipient" },
				{ Recipient = 777, Reason = "UnknownRecipient" }, -- no such user (the name lookup fails)
				{ Recipient = -9, Reason = "UnknownRecipient" }, -- a Studio test id that is not in the server
				{ Recipient = 2, Reason = "RecipientOwns" },
			}
			for _, case in cases do
				local _, reason = env.Store:HandleRequestAsync(alpha, { Kind = "Gift", BundleId = "Koi", RecipientUserId = case.Recipient })
				t.expect(reason).toBe(case.Reason)
			end
			t.expect(#env.Prompts).toBe(0)
			t.expect(dataOf(env, alpha).PendingGift).toBeNil()
			local _, reason = env.Store:HandleRequestAsync(alpha, { Kind = "Gift", BundleId = "Free", RecipientUserId = 2 })
			t.expect(reason).toBe("NoProduct")
		end)

		t.it("remembers the recipient as PendingGift, prompts the gift product, and forgets it when the prompt closes", function()
			local env = setup()
			local alpha = join(env, 1)
			join(env, 2)
			local now = env.Server.Clock.Now()
			local _, reason = env.Store:HandleRequestAsync(alpha, { Kind = "Gift", BundleId = "Koi", RecipientUserId = 2 })
			t.expect(reason).toBe("Prompted")
			t.expect(env.Prompts[1].ProductId).toBe(1002)
			t.expect(dataOf(env, alpha).PendingGift).toEqual({ BundleId = "Koi", RecipientUserId = 2, Expires = now + StoreConfig.PendingGiftSeconds })
			env.Store:OnPromptFinished(alpha, 1002, false)
			t.expect(dataOf(env, alpha).PendingGift).toBeNil()
			t.expect(last(notes(env, alpha, "StoreResult"))).toEqual({
				BundleId = "Koi",
				Action = "Gift",
				Kind = "Gift",
				Ok = false,
				Reason = "Cancelled",
				RecipientUserId = 2,
			})
		end)

		t.it("checks an offline recipient by name and by their saved profile", function()
			local env = setup()
			local alpha = join(env, 1)
			local _, first = env.Store:HandleRequestAsync(alpha, { Kind = "Gift", BundleId = "Sniper", RecipientUserId = 5005 })
			t.expect(first).toBe("Prompted") -- never played: owns nothing
			env.Store:OnPromptFinished(alpha, 2002, false)
			-- their saved profile (any version) already holds the Koi skins
			local now = env.Server.Clock.Now()
			env.Server.Store:Seed("Player_5005", {
				Format = 1,
				Profile = {
					SchemaVersion = 4,
					Inventory = {
						Items = {
							i1 = { ItemId = "InkAK", Serial = 1, AcquiredAt = now },
							i2 = { ItemId = "InkAK", SkinId = "InkAK_Koi", Serial = 4, AcquiredAt = now },
							i3 = { ItemId = "InkPistol", SkinId = "InkPistol_Koi", Serial = 4, AcquiredAt = now },
						},
						NextId = 4,
					},
				},
			})
			env.Server.Clock.Wait(3) -- (audit 2026-11-12, server_meta#28) one lookup of a recipient elsewhere per GiftLookupGap s
			local _, second = env.Store:HandleRequestAsync(alpha, { Kind = "Gift", BundleId = "Koi", RecipientUserId = 5005 })
			t.expect(second).toBe("RecipientOwns")
			env.Server.Clock.Wait(3)
			env.Server.Store:FailNext(1)
			local _, third = env.Store:HandleRequestAsync(alpha, { Kind = "Gift", BundleId = "Sniper", RecipientUserId = 5005 })
			t.expect(third).toBe("TryAgain") -- their saved data could not be read
		end)
	end)

	t.describe("receipts", function()
		t.it("(audit 2026-11-12, server_meta#25) a bought bundle owned meanwhile becomes a token up to MaxGiftTokensStored, never nothing", function()
			local env = setup()
			local alpha = join(env, 1)
			t.expect(env.Store:ProcessReceipt(receipt(alpha, 1001, "own-1"))).toBe(GRANTED) -- owns Koi now
			env.Server.Manager:Update(alpha, function(profile)
				for index = 1, ProfileSchema.MaxGiftTokensStored do
					table.insert(profile.GiftTokens, { BundleId = "Koi", PurchaseId = "t-" .. index, At = 1 })
				end
			end)
			t.expect(env.Store:ProcessReceipt(receipt(alpha, 1001, "p-full"))).toBe(NOT_YET) -- left for later, never granted as nothing
			t.expect(table.find(dataOf(env, alpha).Receipts, "p-full")).toBeNil()
			env.Server.Manager:Update(alpha, function(profile)
				for _ = 1, ProfileSchema.MaxGiftTokensStored - ProfileSchema.MaxGiftTokens do
					table.remove(profile.GiftTokens)
				end
			end)
			t.expect(env.Store:ProcessReceipt(receipt(alpha, 1001, "p-full"))).toBe(GRANTED) -- MaxGiftTokens held: it still fits
			t.expect(#dataOf(env, alpha).GiftTokens).toBe(ProfileSchema.MaxGiftTokens + 1)
		end)

		t.it("grants once: the copies, numbered, and the receipt in one saved update; a replay grants nothing more", function()
			local env = setup()
			local alpha = join(env, 1)
			local profile = env.Server.Manager:Get(alpha)
			local before = profile.Revision
			t.expect(env.Store:ProcessReceipt(receipt(alpha, 1001, "p-1"))).toBe(GRANTED)
			t.expect(profile.Revision).toBe(before + 1) -- ONE profile update
			local copies = Support.copies(profile.Data)
			t.expect(table.find(copies, "InkAK_Koi#1")).never.toBeNil()
			t.expect(table.find(copies, "InkPistol_Koi#1")).never.toBeNil()
			t.expect(profile.Data.Receipts).toEqual({ "p-1" })
			t.expect(env.Inv.Exists:GetCount("InkAK_Koi")).toBe(1)
			local saved = env.Server.Store:Peek("Player_1")
			t.expect(saved.Profile.Receipts).toEqual({ "p-1" }) -- saved before PurchaseGranted
			local result = last(notes(env, alpha, "StoreResult"))
			t.expect(result.Ok).toBe(true)
			t.expect(result.Action).toBe("Buy")
			t.expect(result.Granted).toEqual({ "InkAK_Koi", "InkPistol_Koi" })
			t.expect(result.Serials).toEqual({ InkAK_Koi = 1, InkPistol_Koi = 1 })
			t.expect(last(notes(env, alpha, "StoreCatalog")).Bundles.Koi.Owned).toBe(true)

			local revision = profile.Revision
			t.expect(env.Store:ProcessReceipt(receipt(alpha, 1001, "p-1"))).toBe(GRANTED)
			t.expect(profile.Revision).toBe(revision)
			t.expect(Support.copies(profile.Data)).toEqual(copies)
			t.expect(profile.Data.Receipts).toEqual({ "p-1" })
			t.expect(#notes(env, alpha, "StoreResult")).toBe(1)
			t.expect(env.Inv.Exists:GetCount("InkAK_Koi")).toBe(1)
		end)

		t.it("returns NotProcessedYet while the buyer is not here or not loaded, and for unknown products", function()
			local env = setup()
			local ghost = Support.fakePlayer(7)
			t.expect(env.Store:ProcessReceipt(receipt(ghost, 1001, "p-7"))).toBe(NOT_YET) -- not in this server
			env.Players[7] = ghost
			t.expect(env.Store:ProcessReceipt(receipt(ghost, 1001, "p-7"))).toBe(NOT_YET) -- here, profile not loaded
			local player = join(env, 7)
			t.expect(env.Store:ProcessReceipt(receipt(player, 9999, "p-8"))).toBe(NOT_YET) -- no bundle sells it
			t.expect(env.Store:ProcessReceipt({ PlayerId = 7 })).toBe(NOT_YET) -- malformed
			t.expect(env.Store:ProcessReceipt(receipt(player, 1001, "p-7"))).toBe(GRANTED) -- the retry after the load
			t.expect(dataOf(env, player).Receipts).toEqual({ "p-7" })
		end)

		t.it("includes the base weapon when the buyer does not own it (S11), each copy numbered", function()
			local env = setup()
			local alpha = join(env, 1)
			t.expect(env.Store:ProcessReceipt(receipt(alpha, 2001, "s-1"))).toBe(GRANTED)
			local result = last(notes(env, alpha, "StoreResult"))
			t.expect(result.Granted).toEqual({ "InkSniper", "InkSniper_Koi" })
			t.expect(result.Serials).toEqual({ InkSniper = 1, InkSniper_Koi = 1 })
			local copies = Support.copies(dataOf(env, alpha))
			t.expect(table.find(copies, "InkSniper#1")).never.toBeNil()
			t.expect(table.find(copies, "InkSniper_Koi#1")).never.toBeNil()
			t.expect(env.Inv.Inventory:Owns(alpha, "InkSniper")).toBe(true)
		end)

		t.it("saves before PurchaseGranted: a failed save is NotProcessedYet, the retry grants nothing twice", function()
			local env = setup()
			local alpha = join(env, 1)
			env.SaveFails = 1
			t.expect(env.Store:ProcessReceipt(receipt(alpha, 1001, "p-9"))).toBe(NOT_YET)
			t.expect(dataOf(env, alpha).Receipts).toEqual({ "p-9" }) -- applied in memory, not acknowledged
			t.expect(#notes(env, alpha, "StoreResult")).toBe(0)
			local copies = Support.copies(dataOf(env, alpha))
			t.expect(env.Store:ProcessReceipt(receipt(alpha, 1001, "p-9"))).toBe(GRANTED)
			t.expect(Support.copies(dataOf(env, alpha))).toEqual(copies)
			t.expect(env.Server.Store:Peek("Player_1").Profile.Receipts).toEqual({ "p-9" })
			local results = notes(env, alpha, "StoreResult")
			t.expect(#results).toBe(1) -- answered once, by the retry
			t.expect(results[1].Granted).toEqual({ "InkAK_Koi", "InkPistol_Koi" })
		end)

		t.it("turns a purchase of a bundle owned meanwhile into a gift token (no Robux lost to a race)", function()
			local env = setup()
			local alpha = join(env, 1)
			t.expect(env.Store:ProcessReceipt(receipt(alpha, 1001, "p-1"))).toBe(GRANTED)
			t.expect(env.Store:ProcessReceipt(receipt(alpha, 1001, "p-2"))).toBe(GRANTED)
			local result = last(notes(env, alpha, "StoreResult"))
			t.expect(result.Ok).toBe(true)
			t.expect(result.Granted).toEqual({})
			t.expect(result.Reason).toBe("GiftToken")
			t.expect(dataOf(env, alpha).GiftTokens).toEqual({ { BundleId = "Koi", PurchaseId = "p-2", At = env.Server.Clock.Now() } })
		end)
	end)

	t.describe("gifts", function()
		t.it("grants the buyer a token first, then delivers it to a recipient in this server and spends it", function()
			local env = setup()
			local alpha = join(env, 1)
			local bravo = join(env, 2)
			env.Store:HandleRequestAsync(alpha, { Kind = "Gift", BundleId = "Koi", RecipientUserId = 2 })
			t.expect(env.Store:ProcessReceipt(receipt(alpha, 1002, "g-1"))).toBe(GRANTED)
			local buyer = dataOf(env, alpha)
			t.expect(buyer.Receipts).toEqual({ "g-1" })
			t.expect(buyer.GiftTokens).toEqual({}) -- spent on the delivery
			t.expect(buyer.PendingGift).toBeNil()
			t.expect(env.Store:CatalogFor(alpha).Bundles.Koi.Owned).toBe(false) -- the buyer gets nothing but the gift
			local recipient = dataOf(env, bravo)
			t.expect(recipient.Receipts).toEqual({ "gift:g-1" })
			t.expect(env.Inv.Inventory:Owns(bravo, "InkAK_Koi")).toBe(true)
			t.expect(env.Inv.Inventory:Owns(bravo, "InkPistol_Koi")).toBe(true)
			local received = last(notes(env, bravo, "GiftReceived"))
			t.expect(received.BundleId).toBe("Koi")
			t.expect(received.FromUserId).toBe(1)
			t.expect(received.FromName).toBe("Player1")
			local result = last(notes(env, alpha, "StoreResult"))
			t.expect(result).toEqual({ BundleId = "Koi", Action = "Gift", Kind = "Gift", Ok = true, RecipientUserId = 2 })
			-- the receipt again: nothing more for anyone
			local copies = Support.copies(recipient)
			t.expect(env.Store:ProcessReceipt(receipt(alpha, 1002, "g-1"))).toBe(GRANTED)
			t.expect(Support.copies(dataOf(env, bravo))).toEqual(copies)
			t.expect(#notes(env, bravo, "GiftReceived")).toBe(1)
		end)

		t.it("keeps the token with the buyer when the delivery fails, and sends it with the next gift request", function()
			local env = setup()
			local alpha = join(env, 1)
			local bravo = join(env, 2)
			local charlie = join(env, 3)
			-- no pending gift (e.g. a receipt retried long after its prompt): kept, nobody named
			t.expect(env.Store:ProcessReceipt(receipt(alpha, 1002, "g-2"))).toBe(GRANTED)
			local kept = last(notes(env, alpha, "StoreResult"))
			t.expect(kept.Ok).toBe(false)
			t.expect(kept.Reason).toBe("GiftKept")
			t.expect(kept.Detail).toBe("NoRecipient")
			t.expect(dataOf(env, alpha).GiftTokens).toEqual({ { BundleId = "Koi", PurchaseId = "g-2", At = env.Server.Clock.Now() } })
			-- the recipient bought the bundle between the prompt and the receipt: kept, freed for someone else
			env.Store:HandleRequestAsync(alpha, { Kind = "Gift", BundleId = "Sniper", RecipientUserId = 2 })
			t.expect(env.Store:ProcessReceipt(receipt(bravo, 2001, "b-1"))).toBe(GRANTED)
			t.expect(env.Store:ProcessReceipt(receipt(alpha, 2002, "g-3"))).toBe(GRANTED)
			local owns = last(notes(env, alpha, "StoreResult"))
			t.expect(owns.Reason).toBe("GiftKept")
			t.expect(owns.Detail).toBe("RecipientOwns")
			t.expect(#dataOf(env, alpha).GiftTokens).toBe(2)
			for _, token in dataOf(env, alpha).GiftTokens do
				t.expect(token.RecipientUserId).toBeNil()
			end
			-- a gift request with a kept token sends it: no new prompt, no new purchase
			local prompts = #env.Prompts
			local ok, reason = env.Store:HandleRequestAsync(alpha, { Kind = "Gift", BundleId = "Koi", RecipientUserId = 3 })
			t.expect(ok).toBe(true)
			t.expect(reason).toBe("Handled")
			t.expect(#env.Prompts).toBe(prompts)
			t.expect(env.Inv.Inventory:Owns(charlie, "InkAK_Koi")).toBe(true)
			t.expect(dataOf(env, charlie).Receipts).toEqual({ "gift:g-2" })
			t.expect(#dataOf(env, alpha).GiftTokens).toBe(1) -- the Sniper token is still kept
			t.expect(last(notes(env, alpha, "StoreResult"))).toEqual({ BundleId = "Koi", Action = "Gift", Kind = "Gift", Ok = true, RecipientUserId = 3 })
		end)

		t.it("sends a gift for an offline recipient to their GiftInbox, claimed once on their next join", function()
			local env = setup()
			local alpha = join(env, 1)
			env.Store:HandleRequestAsync(alpha, { Kind = "Gift", BundleId = "Koi", RecipientUserId = 5005 })
			t.expect(env.Store:ProcessReceipt(receipt(alpha, 1002, "g-4"))).toBe(GRANTED)
			t.expect(dataOf(env, alpha).GiftTokens).toEqual({})
			t.expect(last(notes(env, alpha, "StoreResult")).Ok).toBe(true)
			local inbox = env.Server.Store:Peek(StoreConfig.InboxKeyPrefix .. "5005")
			t.expect(#inbox.Entries).toBe(1)
			t.expect(inbox.Entries[1].PurchaseId).toBe("g-4")
			t.expect(inbox.Entries[1].FromName).toBe("Player1")
			t.expect(env.Server.Store:GetUserIds(StoreConfig.InboxKeyPrefix .. "5005")).toEqual({ 5005 })

			local friend = join(env, 5005)
			t.expect(env.Store:ClaimInboxAsync(friend)).toBe(1)
			t.expect(env.Inv.Inventory:Owns(friend, "InkAK_Koi")).toBe(true)
			t.expect(dataOf(env, friend).Receipts).toEqual({ "gift:g-4" })
			t.expect(#env.Server.Store:Peek(StoreConfig.InboxKeyPrefix .. "5005").Entries).toBe(0)
			t.expect(last(notes(env, friend, "GiftReceived")).FromUserId).toBe(1)
			t.expect(env.Server.Store:Peek("Player_5005").Profile.Receipts).toEqual({ "gift:g-4" })
			-- claiming again changes nothing, even when the removal had not happened (the entry is back)
			local copies = Support.copies(dataOf(env, friend))
			env.Server.Store:Seed(StoreConfig.InboxKeyPrefix .. "5005", inbox)
			t.expect(env.Store:ClaimInboxAsync(friend)).toBe(0)
			t.expect(Support.copies(dataOf(env, friend))).toEqual(copies)
			t.expect(#env.Server.Store:Peek(StoreConfig.InboxKeyPrefix .. "5005").Entries).toBe(0)
			t.expect(#notes(env, friend, "GiftReceived")).toBe(1)
		end)

		t.it("keeps the token when the inbox cannot be written, and delivers it on the buyer's next join", function()
			local env = setup()
			local alpha = join(env, 1)
			env.Store:HandleRequestAsync(alpha, { Kind = "Gift", BundleId = "Koi", RecipientUserId = 5005 })
			env.Server.Store:Seed(StoreConfig.InboxKeyPrefix .. "5005", "not an inbox") -- never overwritten
			t.expect(env.Store:ProcessReceipt(receipt(alpha, 1002, "g-5"))).toBe(GRANTED)
			t.expect(last(notes(env, alpha, "StoreResult")).Detail).toBe("InboxFailed")
			t.expect(dataOf(env, alpha).GiftTokens[1].RecipientUserId).toBe(5005) -- still pending
			t.expect(env.Server.Store:Peek(StoreConfig.InboxKeyPrefix .. "5005")).toBe("not an inbox")
			env.Server.Store:Seed(StoreConfig.InboxKeyPrefix .. "5005", { Format = 1, Entries = {}, UpdatedAt = 0 })
			t.expect(env.Store:RetryTokensAsync(alpha)).toBe(1)
			t.expect(dataOf(env, alpha).GiftTokens).toEqual({})
			t.expect(#env.Server.Store:Peek(StoreConfig.InboxKeyPrefix .. "5005").Entries).toBe(1)
		end)

		t.it("turns an inbox gift for someone who owns the bundle into their gift token", function()
			local env = setup()
			local friend = join(env, 5005)
			t.expect(env.Store:ProcessReceipt(receipt(friend, 1001, "own-1"))).toBe(GRANTED)
			env.Server.Store:Seed(StoreConfig.InboxKeyPrefix .. "5005", {
				Format = 1,
				Entries = { { PurchaseId = "g-6", BundleId = "Koi", FromUserId = 1, FromName = "Player1", At = 5 } },
				UpdatedAt = 5,
			})
			t.expect(env.Store:ClaimInboxAsync(friend)).toBe(1)
			t.expect(dataOf(env, friend).GiftTokens).toEqual({ { BundleId = "Koi", PurchaseId = "g-6", At = env.Server.Clock.Now() } })
			t.expect(last(notes(env, friend, "GiftReceived")).AsToken).toBe(true)
		end)
	end)

	t.describe("catalog", function()
		t.it("tells each player the price, sale window, ownership and what they can buy or gift", function()
			local env = setup()
			local alpha = join(env, 1)
			local bundles = env.Store:CatalogFor(alpha).Bundles
			t.expect(bundles.Koi).toEqual({ PriceRobux = 160, OnSale = true, Owned = false, Purchasable = true, Giftable = true })
			t.expect(bundles.Free).toEqual({ OnSale = true, Owned = false, Purchasable = false, Giftable = false }) -- no product: no price
			t.expect(bundles.Old.OnSale).toBe(false)
			t.expect(bundles.Old.Purchasable).toBe(false)
			t.expect(bundles.Broken.Purchasable).toBe(false)
			env.Store:ProcessReceipt(receipt(alpha, 1001, "p-1"))
			local after = env.Store:CatalogFor(alpha).Bundles.Koi
			t.expect(after.Owned).toBe(true)
			t.expect(after.Purchasable).toBe(false)
			t.expect(after.Giftable).toBe(true)
		end)

		t.it("sends the catalog, claims the inbox and retries kept deliveries when a profile loads", function()
			local env = setup()
			local friend = join(env, 5005)
			env.Server.Store:Seed(StoreConfig.InboxKeyPrefix .. "5005", {
				Format = 1,
				Entries = { { PurchaseId = "g-7", BundleId = "Koi", FromUserId = 1, FromName = "Player1", At = 5 } },
				UpdatedAt = 5,
			})
			env.Store:OnProfileLoadedAsync(friend)
			t.expect(#notes(env, friend, "StoreCatalog")).toBe(3) -- on load, after the claimed gift, and again later
			t.expect(env.Inv.Inventory:Owns(friend, "InkAK_Koi")).toBe(true)
		end)
	end)

	t.describe("GiftInbox", function()
		local entry = { PurchaseId = "x1", BundleId = "Koi", FromUserId = 1, FromName = "Alpha", At = 5 }

		t.it("deduplicates by PurchaseId, refuses when full, removes claimed entries and drops bad ones", function()
			local record = GiftInbox.empty(10)
			local added, outcome = GiftInbox.withEntry(record, entry, 2, 11)
			t.expect(outcome).toBe("Added")
			t.expect(#added.Entries).toBe(1)
			t.expect(#record.Entries).toBe(0) -- pure
			t.expect((select(2, GiftInbox.withEntry(added, entry, 2, 12)))).toBe("Present")
			local second = table.clone(entry)
			second.PurchaseId = "x2"
			local two = GiftInbox.withEntry(added, second, 2, 12)
			local third = table.clone(entry)
			third.PurchaseId = "x3"
			t.expect((select(2, GiftInbox.withEntry(two, third, 2, 13)))).toBe("Full")
			local fewer, removed = GiftInbox.without(two, { "x1", "nope" }, 14)
			t.expect(removed).toBe(1)
			t.expect(fewer.Entries[1].PurchaseId).toBe("x2")
			t.expect(GiftInbox.normalize("garbage", 1)).toBeNil()
			t.expect(GiftInbox.normalize({ Format = 2, Entries = {} }, 1)).toBeNil() -- a newer server's record
			local clean = GiftInbox.normalize({ Format = 1, Entries = { entry, entry, { PurchaseId = 5 } } }, 1) :: any
			t.expect(#clean.Entries).toBe(1)
		end)

		t.it("writes with UpdateAsync, retries failures and never overwrites a value it cannot read", function()
			local store = MockDataStore.new("Inbox")
			local options = { Wait = function(_seconds: number) end, Attempts = 3 }
			store:FailNext(2)
			t.expect((GiftInbox.addAsync(store, "GiftInbox_8", entry, options))).toBe(true)
			t.expect((select(2, GiftInbox.addAsync(store, "GiftInbox_8", entry, options)))).toBe("Present")
			local ok, entries = GiftInbox.readAsync(store, "GiftInbox_8", options)
			t.expect(ok).toBe(true)
			t.expect(#(entries :: any)).toBe(1)
			t.expect(GiftInbox.removeAsync(store, "GiftInbox_8", { "x1" }, options)).toBe(true)
			t.expect(#store:Peek("GiftInbox_8").Entries).toBe(0)
			store:Seed("GiftInbox_9", "garbage")
			t.expect((select(2, GiftInbox.addAsync(store, "GiftInbox_9", entry, options)))).toBe("Unreadable")
			t.expect(store:Peek("GiftInbox_9")).toBe("garbage")
		end)
	end)

	t.describe("Inventory.GrantCopiesAsync", function()
		t.it("adds the copies and the caller's change in one update; a declined update applies and counts nothing", function()
			local env = Support.inventory(nil, SKINS)
			local player, profile = Support.join(env, 1)
			local ok, _, result = env.Inventory:GrantCopiesAsync(player, { { ItemId = "InkSniper" }, { ItemId = "InkSniper", SkinId = "InkSniper_Koi" } }, function(data: any): boolean
				table.insert(data.Receipts, "r-1")
				return true
			end)
			t.expect(ok).toBe(true)
			local grant = result :: any
			t.expect(grant.Applied).toBe(true)
			t.expect(grant.Keys).toEqual({ "InkSniper", "InkSniper_Koi" })
			t.expect(grant.Serials).toEqual({ InkSniper = 1, InkSniper_Koi = 1 })
			t.expect(profile.Data.Receipts).toEqual({ "r-1" })
			t.expect(env.Exists:GetCount("InkSniper_Koi")).toBe(1)
			local copies = Support.copies(profile.Data)
			local declined, _, nothing = env.Inventory:GrantCopiesAsync(player, { { ItemId = "InkShotgun" } }, function(_data: any): boolean
				return false
			end)
			t.expect(declined).toBe(true)
			t.expect((nothing :: any).Applied).toBe(false)
			t.expect(Support.copies(profile.Data)).toEqual(copies)
			t.expect(env.Exists:GetCount("InkShotgun")).toBe(0)
			t.expect(#env.Exists:GetPool("InkShotgun") >= 1).toBe(true) -- the reserved serial waits in the pool
			t.expect((select(2, env.Inventory:GrantCopiesAsync(Support.fakePlayer(404), {}, nil)))).toBe("NotLoaded")
		end)
	end)

	t.describe("Studio tools", function()
		t.it("simulates a purchase while the product id is still 0, replays it, and resets the test profile", function()
			local env = setup()
			local alpha = join(env, 1)
			local first = env.Store:SimulateAsync(alpha, { BundleId = "Free", Kind = "Buy" })
			t.expect(first.Ok).toBe(true)
			t.expect(first.Decision).toBe("PurchaseGranted")
			t.expect(first.Copies).toEqual({ "InkAK_Koi#1" })
			local again = env.Store:SimulateAsync(alpha, { BundleId = "Free", Kind = "Buy", PurchaseId = first.PurchaseId })
			t.expect(again.Ok).toBe(true)
			t.expect(again.Copies).toEqual({ "InkAK_Koi#1" })
			t.expect(again.Receipts).toBe(1)
			join(env, 2)
			local gift = env.Store:SimulateAsync(alpha, { BundleId = "Sniper", Kind = "Gift", RecipientUserId = 2 })
			t.expect(gift.Ok).toBe(true)
			t.expect(gift.GiftTokens).toBe(0) -- delivered
			t.expect(env.Inv.Inventory:Owns(env.Players[2], "InkSniper_Koi")).toBe(true)
			local reset = env.Store:ResetAsync(alpha, {})
			t.expect(reset.Ok).toBe(true)
			t.expect(reset.Removed).toBe(1)
			t.expect(dataOf(env, alpha).Receipts).toEqual({})
			t.expect(env.Inv.Inventory:Owns(alpha, "InkAK_Koi")).toBe(false)
			t.expect(env.Inv.Inventory:Owns(alpha, "InkAK")).toBe(true) -- base weapons stay
		end)
	end)
end
