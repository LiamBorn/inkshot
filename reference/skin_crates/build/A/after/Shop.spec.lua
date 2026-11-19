--!strict
-- Wave H shop (Chat 35): Arsenal.purchasePlan rules, Inventory:Purchase (coins and copies in ONE profile
-- update, a serial reserved from the exists counter and counted, nothing applied or counted on any
-- refusal or failure), races (coins spent while the serial was reserved, a purchase in flight) and the
-- RequestPurchaseItem handler (violations, re-syncs, PurchaseResult answers).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)
local Arsenal = require(ServerScriptService.Server.Services.InventoryService.Arsenal)
local DataConfig = require(ServerScriptService.Server.Services.DataService.DataConfig)
local Support = require(script.Parent.Support)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local FUTURE = Support.FUTURE_SKINS -- future coin skins (the real catalog only has premium skins, 2026-10-08)

local function rich(env: Support.InventoryEnv, userId: number, coins: number?): (any, any)
	local player, profile = Support.join(env, userId)
	Support.set(env.Server, player, { Currency = coins or 20000 })
	return player, profile
end

return function(t: TestKit.Context)
	t.describe("prices and plans", function()
		t.it("sells the non-starter weapons for coins; starters are free; the catalog has no skins to sell for coins", function()
			local expectedPrices: { [string]: number } = { InkBurstRifle = 1500, InkShotgun = 2000, InkSniper = 3000, InkRPG = 3500 }
			for id, price in expectedPrices do
				t.expect((ItemCatalog.Items[id].Arsenal :: any).Price).toBe(price)
				t.expect(ItemCatalog.ValueOf(id)).toBe(price) -- value = price until RAP exists
			end
			for _, id in ItemCatalog.StarterItems do
				t.expect((ItemCatalog.Items[id].Arsenal :: any).Price).toBe(0)
			end
			-- (weapon showroom, 2026-10-08) the catalog's skins are the TEST BUNDLE's premium Koi skins: Robux only;
			-- (skin crates, 2026-10-12) and the crate skins: crates only. Neither is ever sold for coins.
			for skinId, skin in ItemCatalog.Skins do
				t.expect(skin.Premium == true or skin.Crate ~= nil).toBe(true)
				t.expect(skin.Price).toBe(0)
				t.expect(table.find(ItemCatalog.ShopKeys(), skinId)).toBeNil()
			end
		end)

		t.it("plans a weapon, a future skin, and refuses with reasons", function()
			local env = Support.inventory()
			local player = rich(env, 1, 3000)
			local data = env.Server.Manager:GetData(player)
			local weapon = Arsenal.purchasePlan(data, "InkSniper", nil) :: Arsenal.PurchasePlan
			t.expect(weapon.Price).toBe(3000)
			t.expect(weapon.Key).toBe("InkSniper")
			t.expect(weapon.Grants).toEqual({ { ItemId = "InkSniper" } })
			local skin = Arsenal.purchasePlan(data, "InkAK", "InkAK_Gold", FUTURE) :: Arsenal.PurchasePlan
			t.expect(skin.Price).toBe(900)
			t.expect(skin.Key).toBe("InkAK_Gold")
			t.expect(skin.Grants).toEqual({ { ItemId = "InkAK", SkinId = "InkAK_Gold" } })
			local function reason(itemId: any, skinId: any, skins: any?): string?
				return (select(2, Arsenal.purchasePlan(data, itemId, skinId, skins)))
			end
			t.expect(reason("Bazooka", nil)).toBe("UnknownItem")
			t.expect(reason(42, nil)).toBe("UnknownItem")
			t.expect(reason("SwellRoller", nil)).toBe("NotForSale") -- hidden
			t.expect(reason("TidalSlam", nil)).toBe("NotForSale")
			t.expect(reason("BucketHat", nil)).toBe("NotForSale")
			t.expect(reason("InkAK", nil)).toBe("AlreadyOwned") -- starters are owned from the start
			t.expect(reason("InkAK", "Default")).toBe("NotForSale") -- the free default skin is never an item
			t.expect(reason("InkAK", "InkAK_Ivory")).toBe("UnknownSkin") -- Ivory / Dark are model halves, not skins
			t.expect(reason("InkAK", "InkAK_Gold")).toBe("UnknownSkin") -- not a skin of the real catalog
			t.expect(reason("InkAK", "InkAK_Koi")).toBe("NotForSale") -- (weapon showroom) premium: Robux bundles only
			t.expect(reason("InkAK", "InkSniper_Gold", FUTURE)).toBe("UnknownSkin") -- another item's skin
			t.expect(reason("InkSniper", "InkSniper_Gold", FUTURE)).toBe("ItemNotOwned")
			t.expect(reason("InkPistol", "InkPistol_Promo", FUTURE)).toBe("NotForSale") -- a free skin is not sold
			t.expect(reason("InkRPG", nil)).toBe("InsufficientFunds")
		end)
	end)

	t.describe("Purchase", function()
		t.it("takes the coins and adds the numbered copy in one update, counts it and requests a save", function()
			local env = Support.inventory()
			local player, profile = rich(env, 1, 5000)
			local revision = profile.Revision
			local before = env.Exists:GetCount("InkSniper")
			local ok, reason, result = env.Inventory:Purchase(player, "InkSniper")
			t.expect(reason).toBeNil()
			t.expect(ok).toBe(true)
			t.expect(profile.Revision).toBe(revision + 1) -- ONE profile update
			t.expect(profile.Data.Currency).toBe(2000)
			local bought = result :: any
			t.expect(bought.ItemId).toBe("InkSniper")
			t.expect(bought.SkinId).toBeNil()
			t.expect(bought.Serial).toBe(1)
			t.expect(bought.Price).toBe(3000)
			t.expect(bought.Coins).toBe(2000)
			t.expect(profile.Data.Inventory.Items[bought.InstanceId].ItemId).toBe("InkSniper")
			t.expect(Support.copies(profile.Data)).toEqual({ "InkAK#1", "InkGrenade#1", "InkPistol#1", "InkSniper#1" })
			t.expect(env.Exists:GetCount("InkSniper")).toBe(before + 1)
			t.expect(env.Saves).toEqual({ player })
			t.expect(env.Inventory:GetNetWorth(player)).toBe(3000)
		end)

		t.it("sells a future skin of an owned item: its own copy, serial and exists count", function()
			local env = Support.inventory(nil, FUTURE)
			local player, profile = rich(env, 1, 1000)
			local ok, reason, result = env.Inventory:Purchase(player, "InkAK", "InkAK_Gold")
			t.expect(reason).toBeNil()
			t.expect(ok).toBe(true)
			t.expect((result :: any).SkinId).toBe("InkAK_Gold")
			t.expect((result :: any).Serial).toBe(1)
			t.expect(profile.Data.Currency).toBe(100)
			t.expect(env.Exists:GetCount("InkAK_Gold")).toBe(1)
			t.expect(env.Exists:GetCount("InkAK")).toBe(1) -- the item's own count is separate
			t.expect((select(2, env.Inventory:Purchase(player, "InkAK", "InkAK_Gold")))).toBe("AlreadyOwned")
		end)

		t.it("gives the next buyer of the same item the next serial, from the same global record", function()
			local env = Support.inventory()
			local alpha = rich(env, 1)
			local bravo = rich(env, 2)
			local _, _, first = env.Inventory:Purchase(alpha, "InkShotgun")
			local _, _, second = env.Inventory:Purchase(bravo, "InkShotgun")
			t.expect((first :: any).Serial).toBe(1)
			t.expect((second :: any).Serial).toBe(2)
			t.expect(env.Exists:GetCount("InkShotgun")).toBe(2)
			t.expect(env.Exists:FlushAsync(true)).toBe(true)
			local record = env.Server.Store:Peek(DataConfig.GlobalKey)
			t.expect(record.Items.InkShotgun.Exists).toBe(2)
			t.expect(record.Items.InkShotgun.Serial >= 2).toBe(true)
		end)

		t.it("changes nothing on refusals: already owned, insufficient coins, not for sale, unknown", function()
			local env = Support.inventory()
			local player, profile = rich(env, 1, 1000)
			local revision = profile.Revision
			local copies = Support.copies(profile.Data)
			local cases: { any } = {
				{ Item = "InkAK", Reason = "AlreadyOwned" },
				{ Item = "InkSniper", Reason = "InsufficientFunds" },
				{ Item = "SwellRoller", Reason = "NotForSale" },
				{ Item = "QaNoSuchItem", Skin = "QaNoSuchSkin", Reason = "UnknownItem" },
				{ Item = "InkPistol", Skin = "Default", Reason = "NotForSale" },
				{ Item = "InkPistol", Skin = "InkPistol_Koi", Reason = "NotForSale" }, -- (weapon showroom) premium skin
			}
			for _, case in cases do
				local ok, reason = env.Inventory:Purchase(player, case.Item, case.Skin)
				t.expect(ok).toBe(false)
				t.expect(reason).toBe(case.Reason)
			end
			t.expect(profile.Revision).toBe(revision)
			t.expect(profile.Data.Currency).toBe(1000)
			t.expect(Support.copies(profile.Data)).toEqual(copies)
			t.expect(env.Exists:GetCount("InkSniper")).toBe(0)
			t.expect(#env.Saves).toBe(0)
		end)

		t.it("re-checks on the stored profile: coins spent while the serial was reserved refuse the purchase", function()
			local env = Support.inventory()
			local player, profile = rich(env, 1, 3000)
			-- the reservation write is where the purchase yields: spend the coins right there
			local store = env.Server.Store :: any
			local original = store.UpdateAsync
			store.UpdateAsync = function(self: any, key: string, transform: any, userIds: any): any
				if key == DataConfig.GlobalKey then
					env.Server.Manager:Update(player, function(data)
						data.Currency = 100
					end)
				end
				return original(self, key, transform, userIds)
			end
			local ok, reason = env.Inventory:Purchase(player, "InkSniper")
			store.UpdateAsync = original
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("InsufficientFunds")
			t.expect(profile.Data.Currency).toBe(100)
			t.expect(env.Inventory:Owns(player, "InkSniper")).toBe(false)
			t.expect(env.Exists:GetCount("InkSniper")).toBe(0) -- the reserved serials went back to the pool
			t.expect(#env.Exists:GetPool("InkSniper") >= 1).toBe(true)
		end)

		t.it("refuses a second purchase while one is in flight (Busy)", function()
			local env = Support.inventory()
			local player, profile = rich(env, 1, 20000)
			local store = env.Server.Store :: any
			local original = store.UpdateAsync
			local nested: { any } = {}
			store.UpdateAsync = function(self: any, key: string, transform: any, userIds: any): any
				if key == DataConfig.GlobalKey and #nested == 0 then
					table.insert(nested, { env.Inventory:Purchase(player, "InkRPG") })
				end
				return original(self, key, transform, userIds)
			end
			local ok = env.Inventory:Purchase(player, "InkSniper")
			store.UpdateAsync = original
			t.expect(ok).toBe(true)
			t.expect(nested[1][1]).toBe(false)
			t.expect(nested[1][2]).toBe("Busy")
			t.expect(profile.Data.Currency).toBe(17000)
		end)

		t.it("still sells when the global key fails: the copy is numbered later, the coins are taken once", function()
			local env = Support.inventory()
			local player, profile = rich(env, 1, 5000)
			env.Server.Store:FailNext(DataConfig.RetryAttempts)
			local ok, _, result = env.Inventory:Purchase(player, "InkBurstRifle")
			t.expect(ok).toBe(true)
			t.expect(profile.Data.Currency).toBe(3500)
			-- the failed reservation left Serial 0; the numbering pass right after it reserved and numbered the copy
			t.expect((result :: any).Serial).toBe(0)
			t.expect(table.find(Support.copies(profile.Data), "InkBurstRifle#1")).never.toBeNil()
			t.expect(env.Exists:GetCount("InkBurstRifle")).toBe(1)
		end)

		t.it("applies nothing and counts nothing when the profile update fails (coins and copy together)", function()
			local env = Support.inventory()
			local player, profile = rich(env, 1, 5000)
			profile.LockLost = true -- DataService:Update refuses every change from now on
			local ok, reason = env.Inventory:Purchase(player, "InkShotgun")
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("UpdateFailed")
			t.expect(profile.Data.Currency).toBe(5000)
			t.expect(env.Inventory:Owns(player, "InkShotgun")).toBe(false)
			t.expect(env.Exists:GetCount("InkShotgun")).toBe(0)
			t.expect(#env.Exists:GetPool("InkShotgun")).toBe(1) -- the reserved serial waits for the next buyer
			profile.LockLost = false
			env.Server.Manager:ReleaseAsync(player, "Leave")
			t.expect((select(2, env.Inventory:Purchase(player, "InkShotgun")))).toBe("NotLoaded")
		end)
	end)

	t.describe("RequestPurchaseItem handler", function()
		t.it("answers PurchaseResult with the serial and coins", function()
			local env = Support.inventory()
			local player = rich(env, 1, 4000)
			local ok = env.Inventory:HandlePurchaseRequest(player, { ItemId = "InkRPG" })
			t.expect(ok).toBe(true)
			local note = env.Notes[#env.Notes]
			t.expect(note.Kind).toBe("PurchaseResult")
			t.expect(note.Data.Ok).toBe(true)
			t.expect(note.Data.ItemId).toBe("InkRPG")
			t.expect(note.Data.Serial).toBe(1)
			t.expect(note.Data.Coins).toBe(500)
			t.expect(note.Data.Price).toBe(3500)
			t.expect(type(note.Data.InstanceId)).toBe("string")
			t.expect(#env.Reports).toBe(0)
		end)

		t.it("reports hostile requests (unknown, not for sale) Low, never ordinary ones, and re-syncs", function()
			local env = Support.inventory()
			local player = rich(env, 1, 100)
			env.Inventory:HandlePurchaseRequest(player, { ItemId = "QaNoSuchItem", SkinId = "QaNoSuchSkin" })
			env.Inventory:HandlePurchaseRequest(player, { ItemId = "GyreSplatling" })
			env.Inventory:HandlePurchaseRequest(player, { ItemId = "InkSniper" }) -- not enough coins: a UI race
			env.Inventory:HandlePurchaseRequest(player, { ItemId = "InkAK" }) -- already owned: a UI race
			t.expect(#env.Reports).toBe(2)
			t.expect(env.Reports[1].Category).toBe("Inventory.Purchase")
			t.expect(env.Reports[1].Severity).toBe("Low")
			t.expect(#env.Syncs).toBe(4)
			local reasons: { string } = {}
			for _, note in env.Notes do
				t.expect(note.Data.Ok).toBe(false)
				table.insert(reasons, note.Data.Reason)
			end
			t.expect(reasons).toEqual({ "UnknownItem", "NotForSale", "InsufficientFunds", "AlreadyOwned" })
		end)

		t.it("ignores players whose profile is not loaded", function()
			local env = Support.inventory()
			Support.join(env, 1)
			local ok, reason = env.Inventory:HandlePurchaseRequest(Support.fakePlayer(404), { ItemId = "InkSniper" })
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("NotLoaded")
			t.expect(#env.Notes).toBe(0)
			t.expect(#env.Reports).toBe(0)
		end)
	end)
end
