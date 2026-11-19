--!strict
-- Wave H slots and magazines (Chat 32): Shared/Weapons/WeaponSlots (slot items, legacy loadout mapping,
-- cycling), Magazine (reload rounds and ink) and Arsenal (the switch / fire / reload rules WeaponService
-- enforces and WeaponController predicts), including the exploit cases the rules refuse: firing during the
-- switch or a reload, an empty magazine, an instant reload, switching back to skip a bolt, reloading a slot
-- that is not in hand, a reload paid by a tank that ran dry.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SubWeaponConfig = require(ReplicatedStorage.Shared.Config.SubWeaponConfig)
local WeaponConfig = require(ReplicatedStorage.Shared.Config.WeaponConfig)
local Arsenal = require(ReplicatedStorage.Shared.Weapons.Arsenal)
local Magazine = require(ReplicatedStorage.Shared.Weapons.Magazine)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)
local WeaponSlots = require(ReplicatedStorage.Shared.Weapons.WeaponSlots)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local SLOTS = WeaponConfig.Framework.Slots
local SWITCH = SLOTS.SwitchTime
local AK = WeaponData.Require("InkAK")
local SNIPER = WeaponData.Require("InkSniper")
local AK_MAG = assert(Magazine.Params(AK))
local SNIPER_MAG = assert(Magazine.Params(SNIPER))

local function defaults(): WeaponSlots.SlotLoadout
	return WeaponSlots.Defaults()
end

return function(t: TestKit.Context)
	t.describe("WeaponSlots", function()
		t.it("names slots 1-3 Primary / Secondary / Utility with the wave H defaults", function()
			t.expect(WeaponSlots.Names).toEqual({ "Primary", "Secondary", "Utility" })
			t.expect(WeaponSlots.IndexOf("Utility")).toBe(3)
			t.expect(WeaponSlots.NameOf(2)).toBe("Secondary")
			t.expect(WeaponSlots.NameOf(4)).toBeNil()
			t.expect(defaults()).toEqual({ Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade" })
		end)

		t.it("knows every arsenal item's kind and slot", function()
			local expected: { [string]: string } = {
				InkAK = "Primary",
				InkBurstRifle = "Primary",
				InkShotgun = "Primary",
				InkSniper = "Primary",
				InkPistol = "Secondary",
				InkRPG = "Utility",
				InkGrenade = "Utility",
			}
			for id, slot in expected do
				t.expect(WeaponSlots.SlotOf(id)).toBe(slot)
			end
			t.expect(WeaponSlots.KindOf("InkGrenade")).toBe("Throwable")
			t.expect(WeaponSlots.KindOf("InkRPG")).toBe("Weapon")
			t.expect(WeaponSlots.KindOf("NoSuchThing")).toBeNil()
			t.expect(WeaponSlots.KindOf("")).toBeNil()
			for _, retired in { "SwellRoller", "TidebucketSlosher", "GyreSplatling" } do
				t.expect(WeaponSlots.IsRetired(retired)).toBe(true)
			end
			t.expect(WeaponSlots.IsRetired("InkAK")).toBe(false)
		end)

		t.it("maps legacy loadouts: the weapon is the primary, a throwable sub the utility", function()
			local slots = WeaponSlots.FromLegacy({ WeaponId = "InkSniper", SubWeaponId = "InkGrenade", SpecialId = "InkTempest" })
			t.expect(slots.Primary).toBe("InkSniper")
			t.expect(slots.Secondary).toBe("InkPistol")
			t.expect(slots.Utility).toBe("InkGrenade")
			t.expect(slots.Special).toBe("InkTempest")
			-- "" keeps the current utility (legacy callers pass "" for "the kit")
			local current: WeaponSlots.SlotLoadout = { Primary = "InkAK", Secondary = "InkPistol", Utility = "InkRPG" }
			local kept = WeaponSlots.FromLegacy({ WeaponId = "SwellRoller", SubWeaponId = "", SpecialId = "" }, current)
			t.expect(kept.Primary).toBe("SwellRoller") -- modes (Gun Game) may still equip retired weapons
			t.expect(kept.Utility).toBe("InkRPG")
			t.expect(WeaponSlots.ToLegacy(kept)).toEqual({ WeaponId = "SwellRoller", SubWeaponId = "", SpecialId = "" })
			t.expect(WeaponSlots.ToLegacy(slots).SubWeaponId).toBe("InkGrenade")
		end)

		t.it("repairs unknown items slot by slot and compares loadouts with their skins", function()
			local repaired = WeaponSlots.Sanitize({ Primary = "Nope", Secondary = "InkGrenade", Utility = "", Skins = { Primary = "Dark", Bogus = "X" } })
			t.expect(repaired.Primary).toBe("InkAK")
			t.expect(repaired.Secondary).toBe("InkPistol") -- a throwable cannot be the secondary
			t.expect(repaired.Utility).toBe("InkGrenade")
			t.expect(repaired.Skins).toEqual({ Primary = "Dark" })
			t.expect(WeaponSlots.SkinOf(repaired, "Primary")).toBe("Dark")
			t.expect(WeaponSlots.SkinOf(repaired, "Secondary")).toBe(SLOTS.DefaultSkin)
			local copy = WeaponSlots.Sanitize(repaired)
			t.expect(WeaponSlots.Equal(repaired, copy)).toBe(true)
			copy.Skins = { Primary = "Ivory" }
			t.expect(WeaponSlots.Equal(repaired, copy)).toBe(false)
		end)

		t.it("cycles through the occupied slots, wrapping", function()
			t.expect(WeaponSlots.Cycle(1, 1)).toBe(2)
			t.expect(WeaponSlots.Cycle(3, 1)).toBe(1)
			t.expect(WeaponSlots.Cycle(1, -1)).toBe(3)
			t.expect(WeaponSlots.Cycle(1, 1, function(index: number): boolean
				return index ~= 2
			end)).toBe(3)
			t.expect(WeaponSlots.Cycle(2, 1, function(_index: number): boolean
				return false
			end)).toBe(2)
		end)
	end)

	t.describe("Magazine", function()
		t.it("gives every Ivory weapon a magazine and every retired weapon none", function()
			for _, id in { "InkAK", "InkBurstRifle", "InkShotgun", "InkSniper", "InkPistol", "InkRPG" } do
				local params = Magazine.Params(WeaponData.Require(id))
				t.expect(params).never.toBeNil()
				t.expect(WeaponData.Validate(WeaponData.Require(id))).toEqual({})
			end
			for _, id in { "SwellRoller", "TidebucketSlosher", "GyreSplatling" } do
				t.expect(Magazine.Params(WeaponData.Require(id))).toBeNil()
			end
			t.expect((SubWeaponConfig.Subs :: any).InkGrenade.InkCost).toBe(50) -- half the tank (2026-10-10, was 55 %), no magazine
		end)

		t.it("reloads the missing rounds, partially when the tank is low, never for less than a round", function()
			t.expect(Magazine.RoundsFor(AK_MAG, 0, 100)).toBe(30)
			t.expect(Magazine.InkFor(AK_MAG, 30)).toBe(30)
			t.expect(Magazine.RoundsFor(AK_MAG, 18, 100)).toBe(12)
			t.expect(Magazine.RoundsFor(AK_MAG, 0, 7.6)).toBe(7) -- a partial reload
			t.expect(Magazine.RoundsFor(SNIPER_MAG, 0, 13)).toBe(2) -- 6 ink per sniper round
			t.expect((Magazine.CanReload(AK_MAG, 30, 100))).toBe(false)
			t.expect((select(2, Magazine.CanReload(AK_MAG, 30, 100)))).toBe("Full")
			t.expect((select(2, Magazine.CanReload(SNIPER_MAG, 0, 5.9)))).toBe("NoInk")
			t.expect((Magazine.CanReload(SNIPER_MAG, 0, 6))).toBe(true)
			t.expect(Magazine.Reserve(AK_MAG, 74.9)).toBe(74)
			t.expect(Magazine.ReloadEndsAt(AK_MAG, 10)).toBe(10 + AK_MAG.ReloadTime)
			t.expect(Magazine.AutoReloadAt(10)).toBe(10 + WeaponConfig.Framework.Magazine.AutoReloadDelay)
		end)
	end)

	t.describe("Arsenal", function()
		t.it("starts full on slot 1 and fires one round per shot until the magazine is empty", function()
			local a = Arsenal.new(defaults())
			t.expect(a.Active).toBe(1)
			t.expect(Arsenal.GetAmmo(a)).toBe(30)
			t.expect(Arsenal.GetMagSize(a, 2)).toBe(12)
			t.expect(Arsenal.GetMagSize(a, 3)).toBe(0) -- the grenade: thrown from the tank
			t.expect(Arsenal.UsesMagazine(a, 3)).toBe(false)
			local time = 100
			for shot = 1, 29 do
				t.expect((Arsenal.CheckFire(a, time))).toBe(true)
				t.expect(Arsenal.Fire(a, time)).toBeNil()
				time += AK.FireInterval
				t.expect(Arsenal.GetAmmo(a)).toBe(30 - shot)
			end
			-- the 30th round empties the magazine: the automatic reload starts AutoReloadDelay later
			t.expect(Arsenal.Fire(a, time)).toBe(Magazine.AutoReloadAt(time))
			t.expect(Arsenal.GetAmmo(a)).toBe(0)
			t.expect((select(2, Arsenal.CheckFire(a, time + 1)))).toBe("NoAmmo")
		end)

		t.it("holds the trigger for the switch time and never lets a switch-back skip a bolt", function()
			local slots = defaults()
			slots.Primary = "InkSniper"
			local a = Arsenal.new(slots)
			t.expect(Arsenal.Fire(a, 50)).toBeNil()
			t.expect((Arsenal.Switch(a, 2, 50.05))).toBe(true)
			t.expect((select(2, Arsenal.CheckFire(a, 50.05 + SWITCH - 0.05)))).toBe("Switching")
			t.expect((Arsenal.CheckFire(a, 50.05 + SWITCH))).toBe(true)
			-- straight back to the sniper: the switch time AND the bolt (last shot + FireInterval)
			t.expect((Arsenal.Switch(a, 1, 50.1))).toBe(true)
			t.expect(a.ReadyAt).toBeCloseTo(math.max(50.1 + SWITCH, 50 + SNIPER.FireInterval), 1e-9)
			t.expect((select(2, Arsenal.CheckFire(a, a.ReadyAt - 0.01)))).toBe("Switching")
			t.expect((Arsenal.CheckFire(a, a.ReadyAt))).toBe(true)
			-- the same slot is a no-op; a bad index or an empty slot is refused
			local ready = a.ReadyAt
			t.expect((select(2, Arsenal.Switch(a, 1, 60)))).toBe("Same")
			t.expect(a.ReadyAt).toBe(ready)
			t.expect((select(2, Arsenal.Switch(a, 4, 60)))).toBe("BadSlot")
			t.expect((select(2, Arsenal.Switch(a, 1.5, 60)))).toBe("BadSlot")
			t.expect(Arsenal.GetAmmo(a, 1)).toBe(4) -- each slot keeps its magazine
		end)

		t.it("reloads the slot in hand only, after its last shot, and cancels on a switch", function()
			local a = Arsenal.new(defaults())
			for _ = 1, 10 do
				Arsenal.Fire(a, 20)
			end
			t.expect((select(2, Arsenal.CheckReload(a, 2, 100, 21)))).toBe("NotActive")
			t.expect((Arsenal.CheckReload(a, 1, 100, 21))).toBe(true)
			-- an "instant" reload: a start before the last shot is moved up to it
			local reload = Arsenal.StartReload(a, 19, false)
			t.expect(reload.Start).toBe(20)
			t.expect(reload.End).toBe(20 + AK_MAG.ReloadTime)
			t.expect((select(2, Arsenal.CheckFire(a, 20.5)))).toBe("Reloading")
			t.expect((select(2, Arsenal.CheckReload(a, 1, 100, 20.5)))).toBe("Reloading")
			t.expect(Arsenal.IsReloadDue(a, reload.End - 0.01)).toBe(false)
			t.expect(Arsenal.IsReloadDue(a, reload.End)).toBe(true)
			-- a switch cancels it: nothing is added, nothing is paid
			t.expect((Arsenal.Switch(a, 2, 21))).toBe(true)
			t.expect(a.Reload).toBeNil()
			t.expect(Arsenal.GetAmmo(a, 1)).toBe(20)
			-- the pistol is still being drawn, then full; the utility grenade has no magazine
			t.expect((select(2, Arsenal.CheckReload(a, 2, 100, 21)))).toBe("Switching")
			t.expect((select(2, Arsenal.CheckReload(a, 2, 100, 21 + SWITCH)))).toBe("Full")
			Arsenal.Switch(a, 3, 30)
			t.expect((select(2, Arsenal.CheckReload(a, 3, 100, 31)))).toBe("NoMagazine")
		end)

		t.it("refuses a reload during the switch time", function()
			local a = Arsenal.new(defaults())
			Arsenal.Fire(a, 1)
			Arsenal.Switch(a, 2, 2)
			Arsenal.Fire(a, 2 + SWITCH)
			Arsenal.Switch(a, 1, 3)
			t.expect((select(2, Arsenal.CheckReload(a, 1, 100, 3 + SWITCH - 0.1)))).toBe("Switching")
			t.expect((Arsenal.CheckReload(a, 1, 100, 3 + SWITCH))).toBe(true)
		end)

		t.it("pays a reload when it completes: partial with a low tank, nothing from a dry one", function()
			local a = Arsenal.new(defaults())
			for _ = 1, 30 do
				Arsenal.Fire(a, 5)
			end
			Arsenal.StartReload(a, 5.2, true)
			local rounds, cost = Arsenal.CompleteReload(a, 12.5)
			t.expect(rounds).toBe(12)
			t.expect(cost).toBe(12)
			t.expect(Arsenal.GetAmmo(a)).toBe(12)
			t.expect(a.Reload).toBeNil()
			-- the tank ran dry during the reload
			Arsenal.StartReload(a, 6, false)
			t.expect({ Arsenal.CompleteReload(a, 0.5) }).toEqual({ 0, 0 })
			t.expect(Arsenal.GetAmmo(a)).toBe(12)
			-- the payer refuses (the server's TryConsumeInk lost a race): nothing is added
			Arsenal.StartReload(a, 7, false)
			t.expect({ Arsenal.CompleteReload(a, 100, function(_cost: number): boolean
				return false
			end) }).toEqual({ 0, 0 })
			t.expect(Arsenal.GetAmmo(a)).toBe(12)
			Arsenal.StartReload(a, 8, false)
			local paid = 0
			local added = Arsenal.CompleteReload(a, 100, function(amount: number): boolean
				paid = amount
				return true
			end)
			t.expect(added).toBe(18)
			t.expect(paid).toBe(18)
			t.expect(Arsenal.GetAmmo(a)).toBe(30)
		end)

		t.it("refills every magazine on slot 1 for a new life", function()
			local a = Arsenal.new(defaults())
			Arsenal.Fire(a, 1)
			Arsenal.Switch(a, 2, 2)
			Arsenal.Fire(a, 3)
			Arsenal.StartReload(a, 3.5, false)
			Arsenal.Refill(a)
			t.expect(a.Active).toBe(1)
			t.expect(a.Reload).toBeNil()
			t.expect(Arsenal.GetAmmo(a, 1)).toBe(30)
			t.expect(Arsenal.GetAmmo(a, 2)).toBe(12)
			t.expect((Arsenal.CheckFire(a, 0))).toBe(true)
		end)
	end)
end
