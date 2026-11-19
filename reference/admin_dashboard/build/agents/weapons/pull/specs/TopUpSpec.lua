--!strict
-- (2026-10-12, user request: "Make it so that if a user stops shooting the ink bar will automatically fill up")
-- Weapons/TopUp: Shared/Weapons/Arsenal.TopUp, which WeaponService runs every Heartbeat. Once the gun in hand has
-- fired (since it came into hand) and then not fired for Arsenal.TopUpDelay, it gains a round every
-- ReloadTime / Size seconds, each paid InkPerRound from the tank, with no reload state; a shot stops it; a gun
-- switched into hand keeps its rounds until it fires again (the 2026-10-11 rule, Weapons/AutoReload). Notes:
-- reference/crosshair_redesign/build/refill.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WeaponConfig = require(ReplicatedStorage.Shared.Config.WeaponConfig)
local Arsenal = require(ReplicatedStorage.Shared.Weapons.Arsenal)
local Magazine = require(ReplicatedStorage.Shared.Weapons.Magazine)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)
local WeaponSlots = require(ReplicatedStorage.Shared.Weapons.WeaponSlots)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local SWITCH = WeaponConfig.Framework.Slots.SwitchTime
local AK = WeaponData.Require("InkAK")
local AK_MAG = assert(Magazine.Params(AK))
local STEP = 1 / 60

-- One combatant on the server: Ink AK / Ink Pistol / Ink Grenade, a 100 ink tank (no regeneration here).
local function server(): any
	local world: any = { Arsenal = Arsenal.new(WeaponSlots.Defaults()), Time = 100, Ink = 100, Added = 0 }
	local function spend(cost: number): boolean
		if world.Ink + 1e-9 < cost then
			return false
		end
		world.Ink -= cost
		return true
	end
	-- `seconds` of Heartbeats, like WeaponService.stepReloads (no reload running here)
	function world.Step(seconds: number)
		for _ = 1, math.max(1, math.floor(seconds / STEP + 0.5)) do
			world.Time += STEP
			if world.Arsenal.Reload == nil then
				world.Added += Arsenal.TopUp(world.Arsenal, world.Time, world.Ink, spend)
			end
		end
	end
	function world.Fire(rounds: number, interval: number)
		for _ = 1, rounds do
			local a = world.Arsenal
			if not Arsenal.CheckFire(a, world.Time) then
				break
			end
			Arsenal.Fire(a, world.Time)
			world.Step(interval)
		end
	end
	function world.Ammo(index: number?): number
		return Arsenal.GetAmmo(world.Arsenal, index)
	end
	return world
end

return function(t: TestKit.Context)
	t.describe("TopUp", function()
		t.it("fills the stopped gun back up, a round every ReloadTime / Size from TopUpDelay, paid from the tank", function()
			t.expect(Arsenal.TopUpDelay).toBe(0.5)
			local w = server()
			w.Fire(10, AK.FireInterval)
			t.expect(w.Ammo(1)).toBe(AK_MAG.Size - 10 + w.Added)
			local before = w.Ammo(1)
			w.Step(Arsenal.TopUpDelay - 0.05) -- still waiting
			t.expect(w.Ammo(1)).toBe(before)
			local step = AK_MAG.ReloadTime / AK_MAG.Size
			w.Step(0.05 + step + STEP) -- the first round lands one step after the delay
			t.expect(w.Ammo(1) >= before + 1).toBe(true)
			w.Step(AK_MAG.ReloadTime) -- a whole magazine in one reload time at most
			t.expect(w.Ammo(1)).toBe(AK_MAG.Size)
			t.expect(w.Ink).toBeCloseTo(100 - 10 * AK_MAG.InkPerRound, 1e-6)
			t.expect(w.Arsenal.Reload).toBeNil() -- never a reload: nothing to wait for, no "RELOADING"
			w.Step(5)
			t.expect(w.Ammo(1)).toBe(AK_MAG.Size) -- a full magazine stays put
		end)

		t.it("stops on a shot and starts over TopUpDelay after the next one", function()
			local w = server()
			w.Fire(20, AK.FireInterval)
			w.Step(Arsenal.TopUpDelay + 0.3)
			local mid = w.Ammo(1)
			t.expect(mid > 10 and mid < AK_MAG.Size).toBe(true)
			w.Fire(1, 0) -- firing at any moment works: no reload state blocks it
			local after = w.Ammo(1)
			t.expect(after).toBe(mid - 1)
			w.Step(Arsenal.TopUpDelay - 0.05)
			t.expect(w.Ammo(1)).toBe(after)
			w.Step(1)
			t.expect(w.Ammo(1) > after).toBe(true)
		end)

		t.it("leaves a gun switched into hand as it is until it fires again (2026-10-11)", function()
			local w = server()
			w.Fire(5, AK.FireInterval)
			t.expect((Arsenal.Switch(w.Arsenal, 2, w.Time))).toBe(true)
			w.Step(SWITCH + 0.1)
			t.expect((Arsenal.Switch(w.Arsenal, 1, w.Time))).toBe(true)
			local kept = w.Ammo(1)
			w.Step(5)
			t.expect(w.Ammo(1)).toBe(kept)
			t.expect(w.Ammo(2)).toBe(Arsenal.GetMagSize(w.Arsenal, 2)) -- the pistol was never fired
			w.Fire(1, 0)
			w.Step(Arsenal.TopUpDelay + AK_MAG.ReloadTime + 0.1)
			t.expect(w.Ammo(1)).toBe(AK_MAG.Size)
		end)

		t.it("pays round by round and stops when the tank can't pay", function()
			local w = server()
			w.Fire(12, AK.FireInterval)
			w.Ink = 3.5 * AK_MAG.InkPerRound
			local before = w.Ammo(1)
			w.Step(Arsenal.TopUpDelay + AK_MAG.ReloadTime + 0.1)
			t.expect(w.Ammo(1)).toBe(before + 3)
			t.expect(w.Ink).toBeCloseTo(0.5 * AK_MAG.InkPerRound, 1e-6)
			w.Ink = 0
			w.Step(2)
			t.expect(w.Ammo(1)).toBe(before + 3)
		end)

		t.it("never touches an empty magazine, a running reload or a slot without a magazine", function()
			local w = server()
			w.Fire(AK_MAG.Size, AK.FireInterval)
			t.expect(w.Ammo(1)).toBe(0)
			w.Step(3)
			t.expect(w.Ammo(1)).toBe(0) -- the automatic reload owns an emptied magazine
			local a = Arsenal.new(WeaponSlots.Defaults())
			Arsenal.Fire(a, 10)
			Arsenal.StartReload(a, 10.1, false)
			t.expect(Arsenal.TopUp(a, 20, 100)).toBe(0)
			t.expect(Arsenal.GetAmmo(a)).toBe(AK_MAG.Size - 1)
			local g = Arsenal.new(WeaponSlots.Defaults())
			if g.Slots[3] ~= nil and g.Slots[3].Magazine == nil and Arsenal.Switch(g, 3, 0) then
				t.expect(Arsenal.TopUp(g, 50, 100)).toBe(0)
			end
		end)

		t.it("starts over on a respawn refill", function()
			local w = server()
			w.Fire(8, AK.FireInterval)
			Arsenal.Refill(w.Arsenal)
			t.expect(w.Ammo(1)).toBe(AK_MAG.Size)
			t.expect(w.Arsenal.Slots[1].TopUpNext).toBeNil()
			w.Step(3)
			t.expect(w.Ammo(1)).toBe(AK_MAG.Size)
		end)
	end)
end
