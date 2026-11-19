--!strict
-- Weapons/WeaponTuning (2026-10-13, the user: "turn on the passive effects now"; reference/weapons_redesign/PLAN.md §5.4):
-- every passive's mods on its gun's derived definition, the memoised / frozen / order-free resolve, the unlock filter
-- the server uses, the record attribute codec, and Arsenal building its slots (magazine, reload, fire spacing, switch
-- time) from the derived definitions while plain arsenals stay as before.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PassiveConfig = require(ReplicatedStorage.Shared.Config.PassiveConfig) :: any
local SubWeaponConfig = require(ReplicatedStorage.Shared.Config.SubWeaponConfig) :: any
local WeaponConfig = require(ReplicatedStorage.Shared.Config.WeaponConfig) :: any
local Arsenal = require(ReplicatedStorage.Shared.Weapons.Arsenal)
local WeaponSlots = require(ReplicatedStorage.Shared.Weapons.WeaponSlots)
local WeaponTuning = require(ReplicatedStorage.Shared.Weapons.WeaponTuning)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local SWITCH = WeaponConfig.Framework.Slots.SwitchTime

local function near(t: TestKit.Context, actual: any, expected: number)
	t.expect(type(actual)).toBe("number")
	t.expect(math.abs(actual - expected) < 1e-6).toBe(true)
end

local function read(definition: any, path: string): any
	local node = definition
	for _, part in string.split(path, ".") do
		if type(node) ~= "table" then
			return nil
		end
		node = node[part]
	end
	return node
end

local function base(itemId: string): any
	return WeaponConfig.Weapons[itemId] or SubWeaponConfig.Subs[itemId]
end

return function(t: TestKit.Context)
	t.describe("WeaponTuning", function()
		t.it("is on (PassiveConfig.EffectsEnabled) and leaves a gun without passives on its plain definition", function()
			t.expect(PassiveConfig.EffectsEnabled).toBe(true)
			t.expect(WeaponTuning.Enabled()).toBe(true)
			for itemId in PassiveConfig.Weapons do
				t.expect(WeaponTuning.resolve(itemId, nil)).toBe(base(itemId))
				t.expect(WeaponTuning.resolve(itemId, {})).toBe(base(itemId))
				t.expect(WeaponTuning.resolve(itemId, { "NoSuchPassive" })).toBe(base(itemId))
			end
			t.expect(WeaponTuning.resolve("NoSuchGun", { "QuickMag" })).toBeNil()
			t.expect(WeaponTuning.base("InkAK")).toBe(WeaponConfig.Weapons.InkAK)
			t.expect(WeaponTuning.base("InkGrenade")).toBe(SubWeaponConfig.Subs.InkGrenade)
		end)

		t.it("applies every passive's mods to its own gun (x and +), nothing else changes", function()
			for itemId, list in PassiveConfig.Weapons do
				local plain = base(itemId)
				for _, passive in list do
					local derived = WeaponTuning.resolve(itemId, { passive.Id })
					t.expect(derived).never.toBe(plain)
					t.expect(table.isfrozen(derived)).toBe(true)
					for _, mod in passive.Mods do
						local before = read(plain, mod.Path)
						if before == nil and mod.Path == "SwitchTime" then
							before = SWITCH
						end
						local expected = if mod.Op == "+" then before + mod.Value else before * mod.Value
						near(t, read(derived, mod.Path), expected)
					end
					-- an untouched field keeps the plain value
					t.expect(derived.Id).toBe(plain.Id)
					t.expect(derived.InkCost).toBe(plain.InkCost)
				end
			end
		end)

		t.it("matches the numbers on the Weapons screen (PLAN §5.2)", function()
			local ak = WeaponTuning.resolve("InkAK", { "QuickMag", "DeepMag" })
			near(t, ak.Magazine.ReloadTime, WeaponConfig.Weapons.InkAK.Magazine.ReloadTime * 0.85)
			t.expect(ak.Magazine.Size).toBe(WeaponConfig.Weapons.InkAK.Magazine.Size + 6)
			local pistol = WeaponTuning.resolve("InkPistol", { "QuickDraw" })
			near(t, pistol.SwitchTime, SWITCH * 0.5)
			local grenade = WeaponTuning.resolve("InkGrenade", { "ShortFuse", "BigSplash" })
			near(t, grenade.Fuse, SubWeaponConfig.Subs.InkGrenade.Fuse * 0.75)
			near(t, grenade.Blast.Radius, SubWeaponConfig.Subs.InkGrenade.Blast.Radius * 1.1)
			local rpg = WeaponTuning.resolve("InkRPG", { "LongFlight" })
			near(t, rpg.Range, WeaponConfig.Weapons.InkRPG.Range * 1.2)
			near(t, rpg.Projectile.Lifetime, WeaponConfig.Weapons.InkRPG.Projectile.Lifetime * 1.2)
			-- the plain config is untouched
			t.expect(WeaponConfig.Weapons.InkAK.Magazine.Size).never.toBe(ak.Magazine.Size)
		end)

		t.it("memoises one frozen definition per set, whatever the order; caps at Slots and drops duplicates", function()
			local a = WeaponTuning.resolve("InkAK", { "QuickMag", "DeepMag" })
			local b = WeaponTuning.resolve("InkAK", { "DeepMag", "QuickMag" })
			t.expect(a).toBe(b)
			t.expect(WeaponTuning.effective("InkAK", { "QuickMag", "QuickMag", "DeepMag", "SteadyGrip" })).toEqual({ "QuickMag", "DeepMag" })
			t.expect(WeaponTuning.effective("InkAK", { "Choke", 5, "QuickMag" } :: any)).toEqual({ "QuickMag" })
			t.expect(WeaponTuning.effective(nil, { "QuickMag" })).toEqual({})
		end)

		t.it("unlocked: a profile's equipped passives that the gun's kills still unlock, in tier order", function()
			local passives = { InkAK = { "DeepMag", "QuickMag" }, InkSniper = { "HairTrigger" } }
			t.expect(WeaponTuning.unlocked(passives, { InkAK = 9 }, "InkAK")).toEqual({})
			t.expect(WeaponTuning.unlocked(passives, { InkAK = 10 }, "InkAK")).toEqual({ "QuickMag" })
			t.expect(WeaponTuning.unlocked(passives, { InkAK = 150 }, "InkAK")).toEqual({ "QuickMag", "DeepMag" })
			t.expect(WeaponTuning.unlocked(passives, nil, "InkSniper")).toEqual({})
			t.expect(WeaponTuning.unlocked(passives, { InkAK = 500 }, "InkPistol")).toEqual({})
			t.expect(WeaponTuning.unlocked(nil, { InkAK = 500 }, "InkAK")).toEqual({})
		end)

		t.it("encodes the record attribute and decodes any value", function()
			t.expect(WeaponTuning.Attribute("Primary")).toBe("Passives_Primary")
			t.expect(WeaponTuning.encode({ "QuickMag", "DeepMag" })).toBe("QuickMag,DeepMag")
			t.expect(WeaponTuning.encode(nil)).toBe("")
			t.expect(WeaponTuning.decode("QuickMag,DeepMag")).toEqual({ "QuickMag", "DeepMag" })
			t.expect(WeaponTuning.decode("")).toEqual({})
			t.expect(WeaponTuning.decode(nil)).toEqual({})
			t.expect(WeaponTuning.decode(42)).toEqual({})
		end)
	end)

	t.describe("Arsenal with passives", function()
		local slots: WeaponSlots.SlotLoadout = { Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade" } :: any

		t.it("builds each slot's magazine, fire spacing and switch time from its derived definition", function()
			local plain = Arsenal.new(slots)
			local tuned = Arsenal.new(slots, { Primary = { "QuickMag", "DeepMag" }, Secondary = { "QuickDraw" } })
			local ak = WeaponConfig.Weapons.InkAK
			t.expect(Arsenal.GetMagSize(plain, 1)).toBe(ak.Magazine.Size)
			t.expect(Arsenal.GetMagSize(tuned, 1)).toBe(ak.Magazine.Size + 6)
			t.expect(Arsenal.GetAmmo(tuned, 1)).toBe(ak.Magazine.Size + 6)
			near(t, (tuned.Slots[1].Magazine :: any).ReloadTime, ak.Magazine.ReloadTime * 0.85)
			t.expect(tuned.Slots[1].Passives).toEqual({ "QuickMag", "DeepMag" })
			t.expect(plain.Slots[1].Passives).toEqual({})
			t.expect(plain.Slots[2].SwitchTime).toBe(SWITCH)
			near(t, tuned.Slots[2].SwitchTime, SWITCH * 0.5)
			-- a passive of another gun in a slot does nothing
			local wrong = Arsenal.new(slots, { Primary = { "Choke" } })
			t.expect(Arsenal.GetMagSize(wrong, 1)).toBe(ak.Magazine.Size)
		end)

		t.it("Quick Draw: the pistol is ready after half the switch time; the plain one after all of it", function()
			local plain = Arsenal.new(slots)
			local tuned = Arsenal.new(slots, { Secondary = { "QuickDraw" } })
			t.expect((Arsenal.Switch(plain, 2, 10))).toBe(true)
			t.expect((Arsenal.Switch(tuned, 2, 10))).toBe(true)
			local half = 10 + SWITCH * 0.5 + 1e-3
			t.expect((Arsenal.IsReady(tuned, half))).toBe(true)
			t.expect((Arsenal.IsReady(plain, half))).toBe(false)
			t.expect((Arsenal.IsReady(plain, 10 + SWITCH + 1e-3))).toBe(true)
			-- switching back to the AK takes the AK's (plain) switch time
			t.expect((Arsenal.Switch(tuned, 1, 20))).toBe(true)
			t.expect((Arsenal.IsReady(tuned, 20 + SWITCH * 0.5 + 1e-3))).toBe(SWITCH * 0.5 + 1e-3 >= SWITCH)
		end)

		t.it("a refill keeps the bigger magazine", function()
			local tuned = Arsenal.new(slots, { Primary = { "DeepMag" } })
			Arsenal.Fire(tuned, 0)
			Arsenal.Refill(tuned)
			t.expect(Arsenal.GetAmmo(tuned, 1)).toBe(WeaponConfig.Weapons.InkAK.Magazine.Size + 6)
		end)
	end)
end
