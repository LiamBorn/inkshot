--!strict
-- Audit/Server (2026-11-12) server_meta#1: a profile keeps the ids this build does not know. A stored profile holding an
-- unknown crate, consumable, boost kind, passive weapon / passive and an owned unknown worn title is loaded through
-- ProfileManager (MockDataStore), changed, saved on leave and loaded again on another "server": every unknown id is
-- still stored. The owner view lists known ids only, and the kinds kept are capped (known ids first).

local ServerScriptService = game:GetService("ServerScriptService")

local DataFolder = ServerScriptService.Server.Services.DataService
local MockDataStore = require(DataFolder.MockDataStore)
local ProfileSchema = require(DataFolder.ProfileSchema)
local Support = require(script.Parent.Parent.Parent.Data.Support)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local START = 1700000000

-- A current-version profile with ids no config of this build knows next to known ones.
local function storedProfile(): any
	local profile: any = ProfileSchema.new(START)
	profile.Crates = { StreetPaint = 2, FutureCrate = 3 }
	profile.Consumables = { XpBoost = 1, FutureTonic = 2 }
	profile.Boosts = { Xp = START + 600, Gems = START + 900 }
	profile.Passives = { InkAK = { "QuickMag", "FuturePassive" }, InkFuture = { "Overdrive" } }
	table.insert(profile.OwnedCosmetics, "FutureTitle")
	profile.EquippedTitle = "FutureTitle"
	return profile
end

return function(t: TestKit.Context)
	t.describe("ids this build does not know", function()
		t.it("survive a load, a change, the leave save and the next server's load", function()
			local store = MockDataStore.new("Shared")
			store:Seed("Player_501", {
				Format = 1,
				Profile = storedProfile(),
				CreatedAt = START,
				SavedAt = START,
				SaveCount = 1,
				LoadCount = 1,
			})
			local serverA = Support.harness({ Store = store, JobId = "job-A", Clock = Support.fakeClock(START + 10) })
			local player, profile = Support.load(serverA, 501)
			t.expect(profile.Data.Crates.FutureCrate).toBe(3)
			t.expect(profile.Data.Consumables.FutureTonic).toBe(2)
			t.expect(profile.Data.Boosts.Gems).toBe(START + 900)
			t.expect(profile.Data.Passives.InkFuture).toEqual({ "Overdrive" })
			t.expect(profile.Data.EquippedTitle).toBe("FutureTitle")
			Support.set(serverA, player, { Currency = 77 }) -- any later change still validates
			t.expect(serverA.Manager:ReleaseAsync(player, "Leave")).toBe(true)
			local saved = store:Peek("Player_501").Profile
			t.expect(saved.Crates).toEqual({ StreetPaint = 2, FutureCrate = 3 })
			t.expect(saved.Consumables).toEqual({ XpBoost = 1, FutureTonic = 2 })
			t.expect(saved.Boosts).toEqual({ Xp = START + 600, Gems = START + 900 })
			t.expect(saved.Passives).toEqual({ InkAK = { "QuickMag", "FuturePassive" }, InkFuture = { "Overdrive" } })
			t.expect(saved.EquippedTitle).toBe("FutureTitle")
			local serverB = Support.harness({ Store = store, JobId = "job-B", Clock = Support.fakeClock(START + 20) })
			local _, again = Support.load(serverB, 501)
			t.expect(again.Data.Crates.FutureCrate).toBe(3)
			t.expect(again.Data.Consumables.FutureTonic).toBe(2)
			t.expect(again.Data.Boosts.Gems).toBe(START + 900)
			t.expect(again.Data.Passives.InkFuture).toEqual({ "Overdrive" })
			t.expect(again.Data.EquippedTitle).toBe("FutureTitle")
			t.expect(again.Data.Currency).toBe(77)
		end)

		t.it("stay out of the owner view", function()
			local data = ProfileSchema.reconcile(storedProfile(), START)
			t.expect((ProfileSchema.validate(data))).toBe(true)
			local view = ProfileSchema.toView(data) :: any
			t.expect(view.Crates).toEqual({ StreetPaint = 2 })
			t.expect(view.Consumables).toEqual({ XpBoost = 1 })
			t.expect(view.Boosts).toEqual({ Xp = START + 600 })
			t.expect(view.Passives).toEqual({ InkAK = { "QuickMag" } })
			t.expect(view.EquippedTitle).toBe("")
		end)

		t.it("are capped, known ids first; a key that is not an id still goes", function()
			local profile: any = ProfileSchema.new(START)
			profile.Crates = { StreetPaint = 1, [7] = 4 }
			for index = 1, ProfileSchema.MaxCrateKinds + 5 do
				profile.Crates["Future" .. index] = 1
			end
			local data = ProfileSchema.reconcile(profile, START)
			local count = 0
			for _ in data.Crates do
				count += 1
			end
			t.expect(count).toBe(ProfileSchema.MaxCrateKinds)
			t.expect(data.Crates.StreetPaint).toBe(1)
			t.expect((data.Crates :: any)[7]).toBeNil()
			t.expect((ProfileSchema.validate(data))).toBe(true)
		end)

		t.it("never makes a known non-title cosmetic a worn title", function()
			local profile: any = ProfileSchema.new(START)
			table.insert(profile.OwnedCosmetics, "TentacleHair")
			profile.EquippedTitle = "TentacleHair"
			t.expect(ProfileSchema.reconcile(profile, START).EquippedTitle).toBe("")
			t.expect((ProfileSchema.validate(profile))).toBe(false)
		end)
	end)
end
