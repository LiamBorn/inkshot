--!strict
-- Wave H inventory (Chat 35; Chat 20's legacy cosmetic rules kept): the post-load sync (starter items,
-- cosmetic level unlocks, numbering every copy with a serial from the exists counter and counting it),
-- numbering when the global key fails, grants (items, hidden weapons, future skins), ownership queries
-- and net worth.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)
local DataConfig = require(ServerScriptService.Server.Services.DataService.DataConfig)
local Ownership = require(ServerScriptService.Server.Services.InventoryService.Ownership)
local ProfileV3 = require(script.Parent.Fixtures.ProfileV3)
local Support = require(script.Parent.Support)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local STARTER_COPIES = { "InkAK#1", "InkGrenade#1", "InkPistol#1" }

return function(t: TestKit.Context)
	t.describe("legacy cosmetic rules (Ownership)", function()
		t.it("derives sub/special ownership from the level and auto-unlocks free cosmetics", function()
			local owner = { Level = 1, OwnedWeapons = {}, OwnedCosmetics = {} }
			t.expect(Ownership.owns(owner, "InkGrenade")).toBe(true)
			t.expect(Ownership.owns(owner, "TidalSlam")).toBe(true)
			t.expect(Ownership.owns(owner, "BucketHat")).toBe(false) -- must be bought
			t.expect(Ownership.owns(owner, "Nope")).toBe(false)
			t.expect(Ownership.owns(owner, 42)).toBe(false)
			t.expect(Ownership.pendingUnlocks({ Level = 1, OwnedWeapons = { "InkAK", "InkPistol" }, OwnedCosmetics = { "TentacleHair", "RoundEyes", "InkTee" } })).toEqual({})
		end)
	end)

	t.describe("SyncUnlocks", function()
		t.it("numbers a new profile's starter copies with serials and counts them in exists", function()
			local env = Support.inventory()
			local _, profile = Support.join(env, 1)
			t.expect(Support.copies(profile.Data)).toEqual(STARTER_COPIES)
			for _, key in ItemCatalog.StarterItems do
				t.expect(env.Exists:GetCount(key)).toBe(1)
			end
			t.expect(env.Indices[1].Index).toBe(1) -- LoadoutIndex published
			-- a second player gets the next serials
			local _, second = Support.join(env, 2)
			t.expect(Support.copies(second.Data)).toEqual({ "InkAK#2", "InkGrenade#2", "InkPistol#2" })
			t.expect(env.Exists:GetCount("InkAK")).toBe(2)
		end)

		t.it("numbers every copy of the migrated golden profile (no skin items) without charging it", function()
			local env = Support.inventory()
			env.Server.Store:Seed("Player_7", ProfileV3())
			local player, profile = Support.join(env, 7)
			t.expect(Support.copies(profile.Data)).toEqual({
				"GyreSplatling#1",
				"InkAK#1",
				"InkBurstRifle#1",
				"InkGrenade#1",
				"InkPistol#1",
				"InkRPG#1",
				"InkShotgun#1",
				"InkSniper#1",
				"SwellRoller#1",
				"TidebucketSlosher#1",
			})
			t.expect(profile.Data.Currency).toBe(30297) -- nothing was charged
			t.expect(env.Exists:GetCount("SwellRoller")).toBe(1) -- hidden items are counted too
			t.expect(env.Inventory:GetLoadout(player).Utility).toBe("InkRPG")
			t.expect(env.Inventory:GetLoadout(player).Skins).toEqual({ Primary = "Default", Secondary = "Default", Utility = "Default" })
			t.expect(env.Inventory:GetNetWorth(player)).toBe(1500 + 2000 + 3000 + 3500) -- the priced weapons it owns
		end)

		t.it("restores missing starter copies and writes free cosmetic unlocks", function()
			local env = Support.inventory()
			local player, profile = Support.join(env, 1)
			Support.set(env.Server, player, { Inventory = { Items = {}, NextId = 4 }, OwnedCosmetics = {}, Level = 4 })
			local granted = env.Inventory:SyncUnlocks(player)
			t.expect(granted).toEqual({
				"InkAK",
				"InkPistol",
				"InkGrenade",
				"TentacleHair",
				"TopknotHair",
				"RoundEyes",
				"InkTee",
			})
			t.expect(Support.copies(profile.Data)).toEqual({ "InkAK#2", "InkGrenade#2", "InkPistol#2" })
			t.expect(table.find(profile.Data.OwnedCosmetics, "SquidHoodie")).toBeNil() -- level 3 but priced
			t.expect(env.Inventory:SyncUnlocks(player)).toEqual({})
		end)

		t.it("keeps copies unnumbered (Serial 0, not counted) while the global key fails, numbers them later", function()
			local env = Support.inventory()
			local player, profile = Support.load(env.Server, 1)
			env.Server.Store:FailNext(DataConfig.RetryAttempts) -- every attempt of the counter's write fails
			env.Inventory:SyncUnlocks(player)
			for _, copy in profile.Data.Inventory.Items do
				t.expect(copy.Serial).toBe(0)
			end
			t.expect(env.Exists:GetCount("InkAK")).toBe(0)
			t.expect(env.Exists:GetStats().Failures).toBe(1)
			-- the store recovers: the next numbering pass gives every copy a serial and counts it
			t.expect(env.Inventory:NumberCopiesAsync(player)).toBe(0)
			t.expect(Support.copies(profile.Data)).toEqual(STARTER_COPIES)
			t.expect(env.Exists:GetCount("InkAK")).toBe(1)
		end)

		t.it("does nothing for players whose profile is not loaded", function()
			local env = Support.inventory()
			t.expect(env.Inventory:SyncUnlocks(Support.fakePlayer(404))).toEqual({})
			t.expect(env.Inventory:NumberCopiesAsync(Support.fakePlayer(404))).toBe(0)
		end)
	end)

	t.describe("grants and ownership", function()
		t.it("grants items and hidden weapons (idempotent) and cosmetics; never specials or the free default skin", function()
			local env = Support.inventory()
			local player, profile = Support.join(env, 1)
			t.expect((env.Inventory:GrantItem(player, "InkSniper", "event"))).toBe(true)
			t.expect(env.Inventory:Owns(player, "InkSniper")).toBe(true)
			local revision = profile.Revision
			t.expect((env.Inventory:GrantItem(player, "InkSniper", "event"))).toBe(true) -- idempotent: no update
			t.expect(profile.Revision).toBe(revision)
			t.expect((env.Inventory:GrantItem(player, "SwellRoller", "admin"))).toBe(true)
			t.expect((env.Inventory:GrantItem(player, "BucketHat", "event"))).toBe(true)
			t.expect(Support.copies(profile.Data)).toEqual({ "InkAK#1", "InkGrenade#1", "InkPistol#1", "InkSniper#1", "SwellRoller#1" })
			t.expect(table.find(profile.Data.OwnedCosmetics, "BucketHat")).never.toBeNil()
			t.expect(select(2, env.Inventory:GrantItem(player, "InkTempest", "event"))).toBe("NotGrantable")
			t.expect(select(2, env.Inventory:GrantItem(player, "Nope", "event"))).toBe("UnknownItem")
			t.expect(select(2, env.Inventory:GrantItem(player, "InkAK", "event", "Default"))).toBe("UnknownSkin")
			t.expect(env.Inventory:Owns(player, "Default")).toBe(false) -- the default skin is never an item
		end)

		t.it("grants a future skin (with its item when missing), numbered and counted per skin id", function()
			local env = Support.inventory(nil, Support.FUTURE_SKINS)
			local player, profile = Support.join(env, 1)
			t.expect((env.Inventory:GrantItem(player, "InkSniper", "event", "InkSniper_Gold"))).toBe(true)
			t.expect(Support.copies(profile.Data)).toEqual({
				"InkAK#1",
				"InkGrenade#1",
				"InkPistol#1",
				"InkSniper#1",
				"InkSniper_Gold#1",
			})
			t.expect(env.Inventory:Owns(player, "InkSniper_Gold")).toBe(true)
			t.expect(env.Exists:GetCount("InkSniper_Gold")).toBe(1)
			t.expect(select(2, env.Inventory:GrantItem(player, "InkAK", "event", "InkSniper_Gold"))).toBe("UnknownSkin")
			t.expect(env.Inventory:GetNetWorth(player)).toBe(3000) -- the real catalog values (no skins in it today)
		end)

		t.it("answers Owns for items, specials by level and cosmetics", function()
			local env = Support.inventory()
			local player = Support.join(env, 1)
			t.expect(env.Inventory:Owns(player, "InkAK")).toBe(true)
			t.expect(env.Inventory:Owns(player, "InkGrenade")).toBe(true)
			t.expect(env.Inventory:Owns(player, "InkShotgun")).toBe(false)
			t.expect(env.Inventory:Owns(player, "TidalSlam")).toBe(true)
			t.expect(env.Inventory:Owns(player, "InkTempest")).toBe(true) -- every launch special: level 1
			t.expect(env.Inventory:Owns(player, "TentacleHair")).toBe(true)
			t.expect(env.Inventory:Owns(player, "Nope")).toBe(false)
			t.expect(env.Inventory:Owns(Support.fakePlayer(404), "InkAK")).toBe(false)
		end)

		t.it("values starter items at 0 (net worth counts priced copies only)", function()
			local env = Support.inventory()
			local player = Support.join(env, 1)
			t.expect(env.Inventory:GetNetWorth(player)).toBe(0)
			env.Inventory:GrantItem(player, "InkShotgun", "event")
			t.expect(env.Inventory:GetNetWorth(player)).toBe(ItemCatalog.ValueOf("InkShotgun"))
		end)
	end)
end
