--!strict
-- Audit/Server (2026-11-13) server_meta#5, decision 1: the server-only PurchaseLog, profile schema v14 (Migrations v13ToV14,
-- a version-only bump). One row { At, PurchaseId, ProductId, Robux, Kind, Id, Grant } per Robux purchase, written by
-- StoreService/Store.logPurchase in the update that records the buyer's receipt: logPurchase appends, trims to
-- ProfileSchema.MaxPurchaseLog (the oldest go first) and always writes a valid row; reconcile keeps, trims and defaults the
-- log (absent = {} without a repair) and drops unreadable rows; validate refuses bad rows; the owner view never carries
-- it; a pack receipt through the real Store:ProcessReceipt logs one row with Robux = the receipt's CurrencySpent (a coin
-- pack too; no CurrencySpent = 0), and its replay logs nothing more.

local HttpService = game:GetService("HttpService")
local ServerScriptService = game:GetService("ServerScriptService")

local Services = ServerScriptService.Server.Services
local Migrations = require(Services.DataService.Migrations) :: any
local ProfileSchema = require(Services.DataService.ProfileSchema) :: any
local Store = require(Services.StoreService.Store) :: any
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local NOW = 1760000000
local GRANTED = Enum.ProductPurchaseDecision.PurchaseGranted
local ALICE: any = { Name = "Alice", UserId = 2001 }

-- A gem pack and a coin pack (ShopCatalog's shape, as Tests/Shop fakes it); no bundles, no deals.
local GEMS: any = { Id = "TestGems", Currency = "Gems", Gems = 500, Coins = 0, ProductId = 7001, GiftProductId = 0 }
local COINS: any = { Id = "TestCoins", Currency = "Coins", Gems = 0, Coins = 12000, ProductId = 7002, GiftProductId = 0 }

-- One valid log row (index: its time and purchase id).
local function row(index: number): any
	return { At = NOW + index, PurchaseId = "p-" .. index, ProductId = 7001, Robux = 99, Kind = "Pack", Id = "TestGems", Grant = "Gems:500" }
end

local function deepCopy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, child in value do
		copy[key] = deepCopy(child)
	end
	return copy
end

-- A DataService-shaped fake over ALICE's loaded profile: every Update runs on a copy that is kept only when
-- ProfileSchema.validate accepts it (as DataService:Update does); every save succeeds.
local function newData(): any
	local data: any = { Profile = ProfileSchema.new(NOW - 1000) }
	function data.GetData(_player: any): any
		return deepCopy(data.Profile)
	end
	function data.Update(_player: any, mutator: (any) -> ()): (boolean, string?)
		local working = deepCopy(data.Profile)
		local ok, err = pcall(mutator, working)
		if not ok then
			return false, "MutatorError: " .. tostring(err)
		end
		local valid, why = ProfileSchema.validate(working)
		if not valid then
			return false, "Invalid: " .. tostring(why)
		end
		data.Profile = working
		return true, nil
	end
	function data.SaveAsync(_player: any): boolean
		return true
	end
	function data.IsSaved(_player: any): boolean
		return true
	end
	function data.CanPersist(_player: any): boolean
		return true
	end
	return data
end

-- The real Store over the fake data, a shop of the two packs and an empty bundle catalog; warnings and errors go to `logs`.
local function newStore(data: any, logs: { string }): any
	local shop: any = { PackOrder = { GEMS.Id, COINS.Id } }
	function shop.pack(id: string?): any
		return if id == GEMS.Id then GEMS elseif id == COINS.Id then COINS else nil
	end
	function shop.deal(_id: string?): any
		return nil
	end
	function shop.dealsAt(_unix: number): { string }
		return {}
	end
	function shop.dayIndex(unix: number): number
		return math.floor(unix / 86400)
	end
	function shop.ofProduct(productId: number): (any, string?)
		if productId == GEMS.ProductId then
			return GEMS, "Pack"
		elseif productId == COINS.ProductId then
			return COINS, "Pack"
		end
		return nil, nil
	end
	local catalog: any = { Order = {} }
	function catalog.get(_id: string?): any
		return nil
	end
	function catalog.isOnSale(_bundle: any, _now: number): boolean
		return false
	end
	function catalog.ofProduct(_productId: number): (any, string?)
		return nil, nil
	end
	local function record(_self: any, format: string, ...: any)
		table.insert(logs, string.format(format, ...))
	end
	return Store.new({
		Data = data,
		Inventory = {
			GrantCopiesAsync = function(): (boolean, string?, any)
				return false, "unused", nil
			end,
		},
		Market = {
			Prompt = function(): (boolean, string?)
				return false, "unused"
			end,
			PriceOf = function(): number?
				return nil
			end,
		},
		GetPlayer = function(userId: number): any
			return if userId == ALICE.UserId then ALICE else nil
		end,
		Catalog = catalog,
		Shop = shop,
		Skins = {},
		Now = function(): number
			return NOW
		end,
		Log = { Info = function() end, Warn = record, Error = record },
	})
end

return function(t: TestKit.Context)
	t.describe("PurchaseLog (server_meta#5)", function()
		t.it("is profile schema v14 (now v15): a known field, empty on a new profile, as long as the receipts", function()
			t.expect(Migrations.CurrentVersion).toBe(15) -- (audit 2026-11-13, decision 6) v15 adds the ranked record
			t.expect(ProfileSchema.CurrentVersion).toBe(15)
			t.expect(table.find(ProfileSchema.knownFields(), "PurchaseLog") ~= nil).toBe(true)
			t.expect(ProfileSchema.new(NOW).PurchaseLog).toEqual({})
			t.expect(ProfileSchema.MaxPurchaseLog).toBe(ProfileSchema.MaxReceipts)
		end)

		t.it("Store.logPurchase appends and keeps the newest MaxPurchaseLog rows, oldest first", function()
			local profile = ProfileSchema.new(NOW)
			for index = 1, ProfileSchema.MaxPurchaseLog + 3 do
				Store.logPurchase(profile, row(index))
			end
			t.expect(#profile.PurchaseLog).toBe(ProfileSchema.MaxPurchaseLog)
			t.expect(profile.PurchaseLog[1]).toEqual(row(4))
			t.expect(profile.PurchaseLog[#profile.PurchaseLog]).toEqual(row(ProfileSchema.MaxPurchaseLog + 3))
			t.expect((ProfileSchema.validate(profile))).toBe(true)
		end)

		t.it("Store.logPurchase always writes a valid row: whole numbers (a bad one 0), text cut to PurchaseLogTextLength", function()
			local profile = ProfileSchema.new(NOW)
			profile.PurchaseLog = nil -- a migrated profile not reconciled yet: the log is made
			local long = string.rep("x", ProfileSchema.PurchaseLogTextLength + 10)
			Store.logPurchase(profile, { At = NOW + 0.5, PurchaseId = "p-odd", ProductId = 0 / 0, Robux = 79.9, Kind = "Deal", Id = long, Grant = "" })
			t.expect(profile.PurchaseLog).toEqual({
				{ At = NOW, PurchaseId = "p-odd", ProductId = 0, Robux = 79, Kind = "Deal", Id = string.sub(long, 1, ProfileSchema.PurchaseLogTextLength), Grant = "?" },
			})
			t.expect((ProfileSchema.validate(profile))).toBe(true)
		end)

		t.it("reconcile keeps the log, makes a missing one {} without a repair, drops unreadable rows and trims it", function()
			local profile = ProfileSchema.new(NOW)
			profile.PurchaseLog = { row(1), row(2) }
			local kept, keptRepairs = ProfileSchema.reconcile(profile, NOW)
			t.expect(kept.PurchaseLog).toEqual({ row(1), row(2) })
			t.expect(keptRepairs).toEqual({})
			local before = ProfileSchema.new(NOW)
			before.PurchaseLog = nil
			t.expect((ProfileSchema.validate(before))).toBe(true) -- absent is valid (Migrations.run output)
			local filled, filledRepairs = ProfileSchema.reconcile(before, NOW)
			t.expect(filled.PurchaseLog).toEqual({})
			t.expect(filledRepairs).toEqual({})
			local odd = row(3)
			odd.At = -5
			odd.Robux = 12.6
			odd.Extra = true
			local broken = ProfileSchema.new(NOW)
			broken.PurchaseLog = { row(1), "garbage", { At = NOW, Kind = "Pack" }, odd }
			local fixed, fixes = ProfileSchema.reconcile(broken, NOW)
			t.expect(fixed.PurchaseLog).toEqual({
				row(1),
				{ At = NOW, PurchaseId = "p-3", ProductId = 7001, Robux = 12, Kind = "Pack", Id = "TestGems", Grant = "Gems:500" },
			})
			t.expect(fixes).toEqual({ "PurchaseLog" })
			t.expect((ProfileSchema.validate(fixed))).toBe(true)
			local full = ProfileSchema.new(NOW)
			full.PurchaseLog = {}
			for index = 1, ProfileSchema.MaxPurchaseLog + 2 do
				table.insert(full.PurchaseLog, row(index))
			end
			local trimmed = ProfileSchema.reconcile(full, NOW)
			t.expect(#trimmed.PurchaseLog).toBe(ProfileSchema.MaxPurchaseLog)
			t.expect(trimmed.PurchaseLog[1]).toEqual(row(3))
			local garbage = ProfileSchema.new(NOW)
			garbage.PurchaseLog = 42
			t.expect(ProfileSchema.reconcile(garbage, NOW).PurchaseLog).toEqual({})
		end)

		t.it("validate refuses a log that is too long or holds a bad row", function()
			local function accepts(log: any): boolean
				local profile = ProfileSchema.new(NOW)
				profile.PurchaseLog = log
				return (ProfileSchema.validate(profile))
			end
			local function with(field: string, value: any): any
				local bad = row(1)
				bad[field] = value
				return { bad }
			end
			t.expect(accepts({ row(1), row(2) })).toBe(true)
			local long: { any } = {}
			for index = 1, ProfileSchema.MaxPurchaseLog + 1 do
				table.insert(long, row(index))
			end
			t.expect(accepts(long)).toBe(false)
			for index, bad in {
				"nope",
				{ "x" },
				{ [2] = row(1) },
				with("At", 0 / 0),
				with("PurchaseId", ""),
				with("ProductId", "7001"),
				with("Robux", -1),
				with("Robux", 1.5),
				with("Kind", nil),
				with("Grant", string.rep("g", ProfileSchema.PurchaseLogTextLength + 1)),
				with("Extra", true),
			} :: { any } do
				if accepts(bad) then
					t.fail("bad PurchaseLog case " .. index .. " was accepted")
				end
			end
		end)

		t.it("the owner view never carries the log (server-only)", function()
			local profile = ProfileSchema.new(NOW)
			local secret = row(1)
			secret.PurchaseId = "purchase-log-only"
			profile.PurchaseLog = { secret }
			t.expect((ProfileSchema.validate(profile))).toBe(true)
			local view = ProfileSchema.toView(profile, { Exists = {} }) :: any
			t.expect(view.PurchaseLog).toBeNil()
			t.expect((string.find(HttpService:JSONEncode(view), "purchase-log-only", 1, true))).toBeNil()
		end)

		t.it("a pack receipt logs one row with Robux = CurrencySpent in its grant's update; a replay logs nothing more", function()
			local data = newData()
			local logs: { string } = {}
			local store = newStore(data, logs)
			local receipt = { PlayerId = ALICE.UserId, ProductId = GEMS.ProductId, PurchaseId = "p-1", CurrencySpent = 99 }
			t.expect(store:ProcessReceipt(receipt)).toBe(GRANTED)
			t.expect(data.Profile.Gems).toBe(500)
			t.expect(data.Profile.Receipts).toEqual({ "p-1" })
			t.expect(data.Profile.PurchaseLog).toEqual({
				{ At = NOW, PurchaseId = "p-1", ProductId = 7001, Robux = 99, Kind = "Pack", Id = "TestGems", Grant = "Gems:500" },
			})
			t.expect(store:ProcessReceipt(receipt)).toBe(GRANTED) -- a replay: granted once, logged once
			t.expect(#data.Profile.PurchaseLog).toBe(1)
			t.expect(data.Profile.Gems).toBe(500)
			local coins = { PlayerId = ALICE.UserId, ProductId = COINS.ProductId, PurchaseId = "p-2", CurrencySpent = 449 }
			t.expect(store:ProcessReceipt(coins)).toBe(GRANTED)
			t.expect(data.Profile.Currency).toBe(12000)
			t.expect(data.Profile.PurchaseLog[2]).toEqual({
				At = NOW,
				PurchaseId = "p-2",
				ProductId = 7002,
				Robux = 449,
				Kind = "Pack",
				Id = "TestCoins",
				Grant = "Coins:12000",
			})
			t.expect(store:ProcessReceipt({ PlayerId = ALICE.UserId, ProductId = GEMS.ProductId, PurchaseId = "p-3" })).toBe(GRANTED)
			t.expect(data.Profile.PurchaseLog[3].Robux).toBe(0) -- no CurrencySpent: 0
			t.expect(logs).toEqual({})
			t.expect((ProfileSchema.validate(data.Profile))).toBe(true)
		end)
	end)
end
