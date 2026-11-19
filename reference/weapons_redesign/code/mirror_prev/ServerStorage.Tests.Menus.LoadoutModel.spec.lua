--!strict
-- Loadout validation (Menus/Model/LoadoutModel): ownership and validation give the same answer
-- and reason as the server's InventoryService/Ownership for every catalog combination, grid
-- states, weapon picks keep or repair the kit, stat bars, and the equip round trip.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)
local Ownership = require(ServerScriptService.Server.Services.InventoryService.Ownership)
local LoadoutModel =
	require(StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.Menus.Model.LoadoutModel)

local function profile(level: number, weapons: { string }?): any
	return {
		Level = level,
		OwnedWeapons = weapons or {},
		OwnedCosmetics = {},
		Loadout = table.clone(ItemCatalog.DefaultLoadout),
	}
end

local function idsOfKind(kind: string): { string }
	local ids = {}
	for id, item in ItemCatalog.Items do
		if item.Kind == kind then
			table.insert(ids, id)
		end
	end
	table.sort(ids)
	return ids
end

return function(t: TestKit.Context)
	t.describe("parity with InventoryService/Ownership", function()
		t.it("owns() agrees for every item at every level, stored or not", function()
			for level = 1, 9 do
				for _, stored in { {}, { "InkSniper" }, { "SwellRoller", "GyreSplatling" } } do
					local state = profile(level, stored)
					for id in ItemCatalog.Items do
						t.expect(LoadoutModel.owns(state, id)).toBe(Ownership.owns(state, id))
					end
				end
			end
			t.expect(LoadoutModel.owns(profile(1), "NotAnItem")).toBe(false)
			t.expect(LoadoutModel.owns(profile(1), 42)).toBe(false)
		end)

		t.it("validate() returns the same loadout or reason for every weapon x sub x special combination", function()
			local weapons = idsOfKind("Weapon")
			local subs = idsOfKind("SubWeapon")
			local specials = idsOfKind("Special")
			local checked = 0
			for _, level in { 1, 2, 4, 7 } do
				local state = profile(level, if level == 2 then { "InkSniper" } else nil)
				for _, weapon in weapons do
					for _, sub in subs do
						for _, special in specials do
							local request = { WeaponId = weapon, SubWeaponId = sub, SpecialId = special }
							local mine, myReason = LoadoutModel.validate(state, request)
							local theirs, theirReason = Ownership.validateLoadout(state, request)
							t.expect(myReason).toBe(theirReason)
							t.expect(mine).toEqual(theirs)
							checked += 1
						end
					end
				end
			end
			t.expect(checked).toBeGreaterThan(50)
		end)

		t.it("rejects malformed, unknown and wrong-slot payloads with the server's reasons", function()
			local state = profile(10)
			local cases: { any } = {
				"not a table",
				{ WeaponId = "InkAK", SubWeaponId = "InkGrenade" },
				{ WeaponId = "InkAK", SubWeaponId = "InkGrenade", SpecialId = "Nope" },
				{ WeaponId = "InkGrenade", SubWeaponId = "InkGrenade", SpecialId = "TidalSlam" },
				{ WeaponId = "InkAK", SubWeaponId = "InkGrenade", SpecialId = string.rep("x", 80) },
				{ WeaponId = "InkAK", SubWeaponId = "TidalSlam", SpecialId = "InkTempest" },
			}
			for _, request in cases do
				local _, myReason = LoadoutModel.validate(state, request)
				local _, theirReason = Ownership.validateLoadout(state, request)
				t.expect(myReason).never.toBeNil()
				t.expect(myReason).toBe(theirReason)
			end
		end)
	end)

	t.describe("grid", function()
		t.it("lists weapons by unlock order with equipped / owned / locked states", function()
			local state = profile(3)
			local list = LoadoutModel.items(state, "Weapon", ItemCatalog.DefaultLoadout)
			t.expect(#list).toBe(#idsOfKind("Weapon"))
			t.expect(list[1].Id).toBe("InkAK")
			t.expect(list[1].State).toBe("Equipped")
			t.expect(list[2].State).toBe("Owned") -- Swell Roller, level 2
			t.expect(list[#list].Id).toBe("InkRPG")
			t.expect(list[#list].State).toBe("Locked")
			t.expect(list[#list].UnlockLevel).toBe(8)
			for _, view in list do
				t.expect(view.Name ~= "").toBe(true)
				t.expect(view.Description ~= "").toBe(true)
			end
		end)

		t.it("marks specials by their UnlockLevel (every launch special is free at level 1)", function()
			local list = LoadoutModel.items(profile(1), "Special", ItemCatalog.DefaultLoadout)
			local states: { [string]: string } = {}
			for _, view in list do
				local expected = if view.Id == ItemCatalog.DefaultLoadout.SpecialId
					then "Equipped"
					elseif view.UnlockLevel <= 1 then "Owned"
					else "Locked"
				t.expect(view.State).toBe(expected)
				states[view.Id] = view.State
			end
			t.expect(states.TidalSlam).toBe("Equipped")
			-- A special above the level shows as locked (same rule as the server's owns()).
			local locked = LoadoutModel.items({ Level = 0, OwnedWeapons = {}, OwnedCosmetics = {} }, "Special", ItemCatalog.DefaultLoadout)
			for _, view in locked do
				t.expect(view.State).toBe("Locked")
			end
		end)

		t.it("shows weapons without shipped behaviour as coming soon (not equippable)", function()
			local implemented = function(weaponId: string): boolean
				return weaponId == "InkAK"
			end
			local list = LoadoutModel.items(profile(9), "Weapon", ItemCatalog.DefaultLoadout, implemented)
			for _, view in list do
				t.expect(view.Implemented).toBe(view.Id == "InkAK")
				t.expect(view.Equippable).toBe(false) -- InkAK is already equipped, the rest are not ready
			end
			local raising = function(_weaponId: string): boolean
				error("registry broke")
			end
			for _, view in LoadoutModel.items(profile(9), "Weapon", ItemCatalog.DefaultLoadout, raising) do
				t.expect(view.Implemented).toBe(false)
			end
			-- Without a check every owned, fitting, unequipped item is equippable.
			local open = LoadoutModel.items(profile(9), "Weapon", ItemCatalog.DefaultLoadout)
			t.expect(open[2].Equippable).toBe(true)
			t.expect(open[1].Equippable).toBe(false)
		end)

		t.it("picking a weapon keeps a fitting kit; subs and specials replace their slot only", function()
			local base = { WeaponId = "InkAK", SubWeaponId = "InkGrenade", SpecialId = "InkTempest" }
			local roller = LoadoutModel.withItem(base, "SwellRoller") :: any
			t.expect(roller).toEqual({ WeaponId = "SwellRoller", SubWeaponId = "InkGrenade", SpecialId = "InkTempest" })
			local special = LoadoutModel.withItem(base, "TidalSlam") :: any
			t.expect(special.SpecialId).toBe("TidalSlam")
			t.expect(special.WeaponId).toBe("InkAK")
			t.expect(LoadoutModel.withItem(base, "BucketHat")).toBeNil()
			t.expect(LoadoutModel.withItem(base, "Nope")).toBeNil()
		end)

		t.it("falls back to the default loadout before the profile arrives", function()
			t.expect(LoadoutModel.current(nil)).toEqual(ItemCatalog.DefaultLoadout)
			local custom = profile(5)
			custom.Loadout = { WeaponId = "InkShotgun", SubWeaponId = "InkGrenade", SpecialId = "InkTempest" }
			t.expect(LoadoutModel.current(custom).WeaponId).toBe("InkShotgun")
		end)

		t.it("names the next weapon unlock", function()
			local nextUnlock = LoadoutModel.nextUnlock(profile(3))
			t.expect(nextUnlock).never.toBeNil()
			t.expect((nextUnlock :: any).Id).toBe("InkShotgun")
			t.expect(LoadoutModel.nextUnlock(profile(99))).toBeNil()
		end)
	end)

	t.describe("stat bars", function()
		t.it("uses the INKWAVE display values without a weapon config", function()
			local stats = LoadoutModel.stats("InkSniper", nil)
			t.expect(#stats).toBe(5)
			t.expect(stats[1].Id).toBe("Range")
			t.expect(stats[1].Value).toBe(1)
			for id in ItemCatalog.Items do
				if ItemCatalog.Items[id].Kind == "Weapon" then
					for _, line in LoadoutModel.stats(id, nil) do
						t.expect(line.Value > 0 and line.Value <= 1).toBe(true)
					end
				end
			end
		end)

		t.it("prefers WeaponConfig Stats when a config provides them, clamped", function()
			local config = { Weapons = { InkAK = { Stats = { Range = 0.9, Damage = 3, Rate = -1 } } } }
			local stats = LoadoutModel.stats("InkAK", config)
			t.expect(stats[1].Value).toBe(0.9)
			t.expect(stats[2].Value).toBe(1)
			t.expect(stats[3].Value).toBe(0)
			t.expect(stats[4].Value).toBe(0) -- missing in the config
			local unknown = LoadoutModel.stats("Mystery", nil)
			t.expect(unknown[1].Value).toBe(0)
		end)

		t.it("reads hard numbers from WeaponConfig (range in metres, damage, rate, special)", function()
			local config = { Weapons = { InkAK = { Range = 50, Damage = 36, FireInterval = 0.1, SpecialPoints = 190 } } }
			local facts = LoadoutModel.facts("InkAK", config)
			local byId: { [string]: string } = {}
			for _, fact in facts do
				byId[fact.Id] = fact.Value
			end
			t.expect(byId.Range).toBe("12.5 m")
			t.expect(byId.Damage).toBe("36")
			t.expect(byId.Rate).toBe("10")
			t.expect(byId.Special).toBe("190p")
			t.expect(#LoadoutModel.facts("InkAK", nil)).toBe(0)
			t.expect(#LoadoutModel.facts("InkAK", { Weapons = { InkAK = { Range = 0 / 0 } } })).toBe(0)
			local slow = LoadoutModel.facts("X", { X = { FireInterval = 0.62 } })
			t.expect(slow[1].Value).toBe("1.6")
		end)

		t.it("has facts for every weapon in the real WeaponConfig when it exists", function()
			local module = ReplicatedStorage.Shared.Config:FindFirstChild("WeaponConfig")
			if module == nil then
				return
			end
			local config = require(module :: ModuleScript) :: any
			for id, entry in ItemCatalog.Items do
				if entry.Kind == "Weapon" then
					t.expect(#LoadoutModel.facts(id, config)).toBeGreaterThan(1)
				end
			end
		end)
	end)

	t.describe("equip round trip", function()
		local wanted = { WeaponId = "SwellRoller", SubWeaponId = "InkGrenade", SpecialId = "TidalSlam" }

		t.it("confirms when PlayerDataSync carries the requested loadout", function()
			local tracker = LoadoutModel.newTracker()
			LoadoutModel.request(tracker, wanted, 10)
			t.expect(tracker.Status).toBe("Pending")
			t.expect(LoadoutModel.onProfile(tracker, ItemCatalog.DefaultLoadout)).toBe(false) -- crossed sync
			t.expect(tracker.Status).toBe("Pending")
			t.expect(LoadoutModel.onProfile(tracker, wanted)).toBe(true)
			t.expect(tracker.Status).toBe("Confirmed")
			t.expect(tracker.Resolved).toEqual(wanted)
		end)

		t.it("rejects after the timeout and remembers what the server kept", function()
			local tracker = LoadoutModel.newTracker()
			LoadoutModel.request(tracker, wanted, 10)
			LoadoutModel.onProfile(tracker, ItemCatalog.DefaultLoadout)
			t.expect(LoadoutModel.step(tracker, 10 + LoadoutModel.ConfirmTimeout - 0.1)).toBe(false)
			t.expect(LoadoutModel.step(tracker, 10 + LoadoutModel.ConfirmTimeout)).toBe(true)
			t.expect(tracker.Status).toBe("Rejected")
			t.expect(tracker.Resolved).toEqual(ItemCatalog.DefaultLoadout)
			t.expect(LoadoutModel.onProfile(tracker, wanted)).toBe(false) -- nothing pending any more
		end)

		t.it("compares loadouts slot by slot", function()
			t.expect(LoadoutModel.same(wanted, table.clone(wanted))).toBe(true)
			t.expect(LoadoutModel.same(wanted, ItemCatalog.DefaultLoadout)).toBe(false)
			t.expect(LoadoutModel.same(nil, nil)).toBe(true)
			t.expect(LoadoutModel.same(wanted, nil)).toBe(false)
		end)
	end)
end
