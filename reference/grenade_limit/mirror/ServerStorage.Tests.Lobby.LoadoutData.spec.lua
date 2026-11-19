--!strict
-- Lobby/LoadoutData (Chat 33): LoadoutRules (wave H slots, the picker's owned candidates, edits, the
-- RequestSaveLoadout payload against RequestSchemas, check / repair) and ProfileAdapter (profile v4 as
-- WAVE_H §4.5 describes it — a mock view until Chat 35 lands — and today's v3 view). Only the default skin
-- exists today ("Ivory" / "Dark" are the two halves of one gun model, read as the default); skin handling
-- is tested with a made-up future skin "Gold".

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)
local RequestSchemas = require(ReplicatedStorage.Shared.Networking.RequestSchemas)
local WeaponConfig = require(ReplicatedStorage.Shared.Config.WeaponConfig)
local WeaponSlots = require(ReplicatedStorage.Shared.Weapons.WeaponSlots)

local Lobby = StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController
local LoadoutRules = require(Lobby.LoadoutRules)
local ProfileAdapter = require(Lobby.ProfileAdapter)

local WEAPONS: { [string]: any } = WeaponConfig.Weapons :: any
local CATALOG: { [string]: any } = ItemCatalog.Items :: any

-- A profile v4 view as WAVE_H §4.5 describes it (Chat 35's real one replaces this mock).
local function v4View(): any
	return {
		SchemaVersion = 4,
		Level = 6,
		Currency = 1250,
		Loadouts = {
			{ Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam", Skins = { Primary = "Gold" } },
			{ Primary = "InkShotgun", Secondary = "InkPistol", Utility = "InkRPG", Special = "InkTempest", Skins = {} },
			nil,
			{ Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam" },
		} :: { any },
		SelectedLoadout = 2,
		Inventory = {
			Items = {
				a1 = { ItemId = "InkAK", SkinId = "Ivory", Serial = 41, AcquiredAt = 1 },
				a2 = { ItemId = "InkAK", SkinId = "Gold", Serial = 7, AcquiredAt = 2 },
				a3 = { ItemId = "InkPistol", SkinId = "Ivory", Serial = 99, AcquiredAt = 1 },
				a4 = { ItemId = "InkGrenade", SkinId = "Ivory", Serial = 12, AcquiredAt = 1 },
				a5 = { ItemId = "InkShotgun", Serial = 3, AcquiredAt = 3 }, -- no SkinId: the default skin
				a6 = { ItemId = "InkRPG", SkinId = "Ivory", Serial = 5, AcquiredAt = 4 },
				junk = "not an item",
			},
		},
		Favorites = { "InkAK" },
		NetWorth = 4300,
		Exists = { InkAK = 1500, ["InkAK/Gold"] = 210, ["InkShotgun:Ivory"] = 80, InkSniper = { Ivory = 30, Gold = 4 } },
	}
end

local function v3View(): any
	return {
		SchemaVersion = 3,
		Level = 3,
		Currency = 300,
		Loadout = { WeaponId = "InkBurstRifle", SubWeaponId = "InkGrenade", SpecialId = "InkTempest" },
		OwnedWeapons = { "InkAK", "InkPistol", "SwellRoller", "InkBurstRifle" },
		OwnedCosmetics = {},
	}
end

local function owns(list: { string }): LoadoutRules.Owns
	return function(itemId: string, skinId: string?): boolean
		local skin = LoadoutRules.normalSkin(skinId)
		if skin == LoadoutRules.DefaultSkin then
			return table.find(list, itemId) ~= nil
		end
		return table.find(list, itemId .. "/" .. skin) ~= nil
	end
end

return function(t: TestKit.Context)
	t.describe("LoadoutRules", function()
		t.it("puts the seven wave H items in their slots and the old weapons nowhere", function()
			t.expect(LoadoutRules.slotOf("InkAK", WEAPONS)).toBe("Primary")
			t.expect(LoadoutRules.slotOf("InkBurstRifle", WEAPONS)).toBe("Primary")
			t.expect(LoadoutRules.slotOf("InkShotgun", WEAPONS)).toBe("Primary")
			t.expect(LoadoutRules.slotOf("InkSniper", WEAPONS)).toBe("Primary")
			t.expect(LoadoutRules.slotOf("InkPistol", WEAPONS)).toBe("Secondary")
			t.expect(LoadoutRules.slotOf("InkGrenade", WEAPONS)).toBe("Utility")
			t.expect(LoadoutRules.slotOf("InkRPG", WEAPONS)).toBe("Utility")
			for _, old in { "SwellRoller", "TidebucketSlosher", "GyreSplatling", "Nope" } do
				t.expect(LoadoutRules.slotOf(old, WEAPONS)).toBeNil()
			end
			t.expect(#LoadoutRules.items(WEAPONS, nil)).toBe(7)
		end)

		t.it("reads a config slot when the arsenal config carries one (Chat 32)", function()
			local custom = { InkAK = { Slot = 2 }, InkSniper = { Slot = "Utility" }, NewGun = { Slot = 1 } }
			t.expect(LoadoutRules.slotOf("InkAK", custom)).toBe("Secondary")
			t.expect(LoadoutRules.slotOf("InkSniper", custom)).toBe("Utility")
			t.expect(LoadoutRules.slotOf("NewGun", custom)).toBe("Primary")
			t.expect(table.find(LoadoutRules.items(custom, nil), "NewGun")).never.toBeNil()
			local retired = { OldGun = { Slot = "Primary", Retired = true } }
			t.expect(LoadoutRules.slotOf("OldGun", retired)).toBeNil()
			t.expect(table.find(LoadoutRules.items(retired, nil), "OldGun")).toBeNil()
		end)

		t.it("agrees with Chat 32's WeaponSlots for every configured weapon (retired ones nowhere)", function()
			for id in WEAPONS do
				local expected = if WeaponSlots.IsRetired(id) then nil else WeaponSlots.SlotOf(id)
				if LoadoutRules.slotOf(id, WEAPONS) ~= expected then
					t.fail(string.format("%s: lobby slot %s, WeaponSlots %s", id, tostring(LoadoutRules.slotOf(id, WEAPONS)), tostring(expected)))
				end
			end
			t.expect(LoadoutRules.slotOf("InkGrenade", WEAPONS)).toBe(WeaponSlots.SlotOf("InkGrenade"))
		end)

		t.it("offers only owned items of the slot, in catalog order", function()
			local function order(id: string): number?
				local item = CATALOG[id]
				return if item ~= nil then item.SortOrder else nil
			end
			local mine = owns({ "InkSniper", "InkAK", "InkPistol", "InkRPG" })
			t.expect(LoadoutRules.candidates("Primary", mine, WEAPONS, order)).toEqual({ "InkAK", "InkSniper" })
			t.expect(LoadoutRules.candidates("Secondary", mine, WEAPONS, order)).toEqual({ "InkPistol" })
			t.expect(LoadoutRules.candidates("Utility", mine, WEAPONS, order)).toEqual({ "InkRPG" })
		end)

		t.it("edits slots, skins and the special without touching the original", function()
			local base = LoadoutRules.copy(LoadoutRules.Default)
			local dark = LoadoutRules.withSkin(base, "Primary", "Gold")
			t.expect(LoadoutRules.skinIn(dark, "Primary")).toBe("Gold")
			t.expect(LoadoutRules.skinIn(base, "Primary")).toBe(LoadoutRules.DefaultSkin)
			local swapped = LoadoutRules.withItem(dark, "Primary", "InkSniper", nil)
			t.expect(swapped.Primary).toBe("InkSniper")
			t.expect(LoadoutRules.skinIn(swapped, "Primary")).toBe(LoadoutRules.DefaultSkin) -- a new item starts on its default skin
			local special = LoadoutRules.withSpecial(swapped, "InkTempest")
			t.expect(special.Special).toBe("InkTempest")
			t.expect(LoadoutRules.equal(base, LoadoutRules.copy(LoadoutRules.Default))).toBe(true)
			t.expect(LoadoutRules.equal(base, dark)).toBe(false)
			t.expect(LoadoutRules.cycle({ "A", "B", "C" }, "C", 1)).toBe("A")
			t.expect(LoadoutRules.cycle({ "A", "B", "C" }, "A", -1)).toBe("C")
			t.expect(LoadoutRules.cycle({ "A", "B" }, "Z", 1)).toBe("A")
			t.expect(LoadoutRules.cycle({}, "Z", 1)).toBeNil()
		end)

		t.it("builds RequestSaveLoadout payloads the server's schema accepts (default skins left out)", function()
			local validator = RequestSchemas.Validators.RequestSaveLoadout
			local plain = LoadoutRules.payload(1, LoadoutRules.Default)
			t.expect(plain.Skins).toBeNil()
			t.expect((validator(plain))).toBe(true)
			local dark = LoadoutRules.payload(4, LoadoutRules.withSkin(LoadoutRules.Default, "Utility", "Gold"))
			t.expect(dark.Index).toBe(4)
			t.expect((dark.Skins :: any).Utility).toBe("Gold")
			t.expect((validator(dark))).toBe(true)
		end)

		t.it("checks a loadout like the server and repairs what the profile does not own", function()
			local specials = { "TidalSlam", "InkTempest" }
			local mine = owns({ "InkAK", "InkPistol", "InkGrenade", "InkAK/Gold" })
			t.expect((LoadoutRules.check(LoadoutRules.Default, mine, WEAPONS, specials))).toBe(true)
			local wrongSlot = LoadoutRules.withItem(LoadoutRules.Default, "Secondary", "InkAK", nil)
			t.expect(select(2, LoadoutRules.check(wrongSlot, mine, WEAPONS, specials))).toBe("WrongSlot")
			local notOwned = LoadoutRules.withItem(LoadoutRules.Default, "Primary", "InkSniper", nil)
			t.expect(select(2, LoadoutRules.check(notOwned, mine, WEAPONS, specials))).toBe("NotOwned")
			local badSkin = LoadoutRules.withSkin(LoadoutRules.Default, "Secondary", "Gold")
			t.expect(select(2, LoadoutRules.check(badSkin, mine, WEAPONS, specials))).toBe("SkinNotOwned")
			local badSpecial = LoadoutRules.withSpecial(LoadoutRules.Default, "Nope")
			t.expect(select(2, LoadoutRules.check(badSpecial, mine, WEAPONS, specials))).toBe("UnknownSpecial")
			local repaired = LoadoutRules.repair(notOwned, mine, WEAPONS, specials)
			t.expect(repaired.Primary).toBe("InkAK")
			t.expect((LoadoutRules.check(LoadoutRules.repair(badSkin, mine, WEAPONS, specials), mine, WEAPONS, specials))).toBe(true)
			t.expect(LoadoutRules.repair(badSpecial, mine, WEAPONS, specials).Special).toBe("TidalSlam")
		end)
	end)

	t.describe("ProfileAdapter", function()
		t.it("reads profile v4: loadouts, selection, items with skins and serials, favorites, worth, exists", function()
			local data = ProfileAdapter.fromView(v4View(), { Weapons = WEAPONS, Catalog = CATALOG })
			t.expect(data.Source).toBe("v4")
			t.expect(#data.Loadouts).toBe(4)
			t.expect(data.Selected).toBe(2)
			t.expect(data.Loadouts[1].Skins.Primary).toBe("Gold")
			t.expect(data.Loadouts[2].Utility).toBe("InkRPG")
			t.expect(data.Loadouts[3].Primary).toBe("InkAK") -- a missing loadout is the default
			t.expect(data.Coins).toBe(1250)
			t.expect(data.NetWorth).toBe(4300)
			t.expect(ProfileAdapter.owns(data, "InkAK", nil)).toBe(true)
			t.expect(ProfileAdapter.owns(data, "InkAK", "Gold")).toBe(true)
			t.expect(ProfileAdapter.owns(data, "InkPistol", "Gold")).toBe(false)
			t.expect(ProfileAdapter.owns(data, "InkShotgun", "Ivory")).toBe(true) -- "Ivory" = the default skin
			t.expect(ProfileAdapter.owns(data, "InkSniper", nil)).toBe(false)
			t.expect(ProfileAdapter.owns(data, "TidalSlam", nil)).toBe(true) -- specials from their unlock level
			t.expect(ProfileAdapter.serial(data, "InkAK", "Gold")).toBe(7)
			t.expect(ProfileAdapter.serial(data, "InkShotgun", nil)).toBe(3)
			t.expect(data.Favorites.InkAK).toBe(true)
			t.expect(ProfileAdapter.exists(data, "InkAK", "Gold")).toBe(210)
			t.expect(ProfileAdapter.exists(data, "InkAK", nil)).toBe(1500) -- the item's count
			t.expect(ProfileAdapter.exists(data, "InkShotgun", "Ivory")).toBe(80) -- ":" keys accepted, "Ivory" = default
			t.expect(ProfileAdapter.exists(data, "InkSniper", "Gold")).toBe(4) -- nested tables accepted
			t.expect(ProfileAdapter.exists(data, "InkSniper", nil)).toBe(34) -- every skin
			t.expect(ProfileAdapter.exists(data, "InkSniper", LoadoutRules.DefaultSkin)).toBe(30)
			t.expect(ProfileAdapter.exists(data, "InkRPG", nil)).toBeNil()
			t.expect(ProfileAdapter.ownedSkins(data, "InkAK")).toEqual({ LoadoutRules.DefaultSkin, "Gold" })
			t.expect(ProfileAdapter.ownedSkins(data, "InkSniper")).toEqual({})
		end)

		t.it("reads Chat 35's owner view: the versioned Inventory block (coins, worth, loadouts, items, exists)", function()
			local view: any = {
				SchemaVersion = 4,
				Level = 12,
				Currency = 999, -- legacy field; the block's Coins win
				Loadout = { WeaponId = "InkAK", SubWeaponId = "InkGrenade", SpecialId = "TidalSlam" },
				OwnedWeapons = { "InkAK", "InkPistol", "InkSniper" },
				Inventory = {
					Version = 1,
					Coins = 4200,
					NetWorth = 3000,
					SelectedLoadout = 3,
					Loadouts = {
						{ Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam", Skins = { Primary = "Default", Secondary = "Default", Utility = "Default" } },
						{ Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam", Skins = {} },
						{ Primary = "InkSniper", Secondary = "InkPistol", Utility = "InkGrenade", Special = "InkTempest", Skins = {} },
						{ Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam", Skins = {} },
					} :: { any },
					Items = {
						{ Id = "i1", ItemId = "InkAK", Serial = 10 },
						{ Id = "i2", ItemId = "InkPistol", Serial = 11 },
						{ Id = "i3", ItemId = "InkGrenade", Serial = 12 },
						{ Id = "i4", ItemId = "InkSniper", Serial = 2 },
					},
					Favorites = { "i4" },
					Exists = { InkAK = 5100, InkSniper = 40 },
				},
			}
			local data = ProfileAdapter.fromView(view, { Weapons = WEAPONS, Catalog = CATALOG })
			t.expect(data.Source).toBe("v4")
			t.expect(data.Coins).toBe(4200)
			t.expect(data.NetWorth).toBe(3000)
			t.expect(data.Selected).toBe(3)
			t.expect(data.Loadouts[3].Primary).toBe("InkSniper")
			t.expect(data.Loadouts[1].Skins.Primary).toBeNil() -- "Default" is the default skin
			t.expect(ProfileAdapter.owns(data, "InkSniper", nil)).toBe(true)
			t.expect(ProfileAdapter.serial(data, "InkSniper", nil)).toBe(2)
			t.expect(ProfileAdapter.exists(data, "InkAK", nil)).toBe(5100)
			t.expect(data.Favorites.InkSniper).toBe(true) -- instance id "i4" -> its item
			t.expect(ProfileAdapter.owns(data, "InkRPG", nil)).toBe(false)
		end)

		t.it("accepts favorites as a set and a string-keyed loadout table", function()
			local view = v4View()
			view.Favorites = { InkPistol = true }
			view.Loadouts = { ["1"] = { Primary = "InkSniper", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam" } }
			view.SelectedLoadout = 9 -- out of range: ignored
			local data = ProfileAdapter.fromView(view, { Weapons = WEAPONS, Catalog = CATALOG })
			t.expect(data.Favorites.InkPistol).toBe(true)
			t.expect(data.Loadouts[1].Primary).toBe("InkSniper")
			t.expect(data.Selected).toBe(1)
		end)

		t.it("reads the old Ivory / Dark ids as the default skin (two halves of one gun, not skins)", function()
			local view = v4View()
			view.Inventory.Items = {
				{ ItemId = "InkAK", SkinId = "Ivory", Serial = 1 },
				{ ItemId = "InkAK", SkinId = "Dark", Serial = 2 },
				{ ItemId = "InkPistol", Serial = 3 },
			} :: { any }
			view.Loadouts[1].Skins = { Primary = "Dark", Secondary = "Ivory" }
			local data = ProfileAdapter.fromView(view, { Weapons = WEAPONS, Catalog = CATALOG })
			t.expect(ProfileAdapter.ownedSkins(data, "InkAK")).toEqual({ LoadoutRules.DefaultSkin })
			t.expect(ProfileAdapter.ownedSkins(data, "InkPistol")).toEqual({ LoadoutRules.DefaultSkin })
			t.expect(data.Loadouts[1].Skins.Primary).toBeNil()
			t.expect(LoadoutRules.payload(1, data.Loadouts[1]).Skins).toBeNil()
			t.expect(LoadoutRules.normalSkin("Dark")).toBe(LoadoutRules.DefaultSkin)
			t.expect(LoadoutRules.normalSkin(nil)).toBe(LoadoutRules.DefaultSkin)
			t.expect(LoadoutRules.normalSkin("Gold")).toBe("Gold")
		end)

		t.it("maps today's profile v3 onto four wave H loadouts with default skins", function()
			local data = ProfileAdapter.fromView(v3View(), { Weapons = WEAPONS, Catalog = CATALOG })
			t.expect(data.Source).toBe("v3")
			t.expect(data.Coins).toBe(300)
			t.expect(data.NetWorth).toBeNil()
			for index = 1, 4 do
				local loadout = data.Loadouts[index]
				t.expect(loadout.Primary).toBe("InkBurstRifle")
				t.expect(loadout.Secondary).toBe("InkPistol")
				t.expect(loadout.Utility).toBe("InkGrenade")
				t.expect(loadout.Special).toBe("InkTempest")
			end
			t.expect(ProfileAdapter.owns(data, "InkBurstRifle", "Ivory")).toBe(true)
			t.expect(ProfileAdapter.owns(data, "InkGrenade", nil)).toBe(true) -- the sub weapon by level
			t.expect(ProfileAdapter.owns(data, "InkSniper", nil)).toBe(false)
			-- a v3 loadout whose weapon left the arsenal falls back to the Ink AK
			local old = v3View()
			old.Loadout.WeaponId = "SwellRoller"
			t.expect(ProfileAdapter.fromView(old, { Weapons = WEAPONS, Catalog = CATALOG }).Loadouts[1].Primary).toBe("InkAK")
		end)

		t.it("survives a missing or broken view", function()
			for _, view in { nil :: any, 5, "x", {} } do
				local data = ProfileAdapter.fromView(view, { Weapons = WEAPONS, Catalog = CATALOG })
				t.expect(#data.Loadouts).toBe(4)
				t.expect(data.Selected).toBe(1)
				t.expect(data.Coins >= 0).toBe(true)
			end
			t.expect(ProfileAdapter.fromView(nil, nil).Source).toBe("None")
		end)
	end)
end
