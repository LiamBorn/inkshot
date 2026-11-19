--!strict
-- (2026-10-11, user request: "Remove the thing if you shoot and u stop for a second it starts auto reloading.
-- reloading is per each gun and keeps their ammo as it is okay.") Weapons/AutoReload: WeaponController's pure child
-- AutoReload decides when the gun in hand reloads without the player asking, and only an EMPTY magazine does. A
-- part-used magazine keeps its rounds however long the gun idles and across switches (the 2026-10-08 idle top-up
-- is gone), each slot keeps its own count, and only the player's reload (R / pad X / touch RELOAD), an emptied
-- magazine or a respawn refills. The client loop below runs the shared Arsenal rules the way
-- WeaponController.stepArsenal does (a due reload completes and is paid from the tank, the emptying shot's
-- scheduled reload starts, then AutoReload decides). Notes: reference/no_idle_reload.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local WeaponConfig = require(ReplicatedStorage.Shared.Config.WeaponConfig)
local Arsenal = require(ReplicatedStorage.Shared.Weapons.Arsenal)
local Magazine = require(ReplicatedStorage.Shared.Weapons.Magazine)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)
local WeaponSlots = require(ReplicatedStorage.Shared.Weapons.WeaponSlots)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local AutoReload = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.WeaponController.AutoReload)

local SWITCH = WeaponConfig.Framework.Slots.SwitchTime
local AUTO_DELAY = WeaponConfig.Framework.Magazine.AutoReloadDelay
local AK = WeaponData.Require("InkAK")
local PISTOL = WeaponData.Require("InkPistol")
local AK_MAG = assert(Magazine.Params(AK))
local PISTOL_MAG = assert(Magazine.Params(PISTOL))
local STEP = 0.1

-- AutoReload facts: an empty magazine in hand, nothing running or due, no recent try; `overrides` changes some.
local function facts(overrides: { [string]: any }?): any
	local base: { [string]: any } = { UsesMagazine = true, Ammo = 0, Reloading = false, Due = false, SinceTry = math.huge }
	for key, value in overrides or {} do
		base[key] = value
	end
	return base
end

local function mustSwitch(ok: boolean)
	assert(ok, "Arsenal.Switch refused")
end

-- One player's guns on the client (Ink AK / Ink Pistol / Ink Grenade, a full 100 ink tank; no tank regeneration).
local function client(): any
	local world: any = {
		Arsenal = Arsenal.new(WeaponSlots.Defaults()),
		Time = 100,
		Ink = 100,
		Due = nil, -- the emptying shot's automatic reload (WeaponController's pendingAutoReload)
		LastTry = -math.huge,
		AutoStarts = 0,
	}
	local function tryStart(at: number): boolean
		local a = world.Arsenal
		if Arsenal.CheckReload(a, a.Active, world.Ink, at, 0) then
			Arsenal.StartReload(a, at, true)
			world.AutoStarts += 1
			return true
		end
		return false
	end
	-- `seconds` of frames, like stepArsenal
	function world.Step(seconds: number)
		for _ = 1, math.max(1, math.floor(seconds / STEP + 0.5)) do
			world.Time += STEP
			local a = world.Arsenal
			local reload = a.Reload
			if reload ~= nil and world.Time >= reload.End then
				local _, cost = Arsenal.CompleteReload(a, world.Ink)
				world.Ink -= cost
			end
			local due = world.Due
			if due ~= nil and world.Time >= due then
				world.Due = nil
				tryStart(due)
			end
			if
				AutoReload.ShouldStart({
					UsesMagazine = Arsenal.UsesMagazine(a),
					Ammo = Arsenal.GetAmmo(a),
					Reloading = a.Reload ~= nil,
					Due = world.Due ~= nil,
					SinceTry = world.Time - world.LastTry,
				})
			then
				world.LastTry = world.Time
				tryStart(world.Time)
			end
		end
	end
	-- `rounds` trigger pulls `interval` apart (stops when the gun refuses)
	function world.Fire(rounds: number, interval: number)
		for _ = 1, rounds do
			local a = world.Arsenal
			if not Arsenal.CheckFire(a, world.Time) then
				break
			end
			local autoAt = Arsenal.Fire(a, world.Time)
			if autoAt ~= nil then
				world.Due = autoAt
			end
			world.Time += interval
		end
	end
	-- a 1 / 2 / 3 press, then the draw (WeaponController drops the previous slot's due reload)
	function world.Switch(index: number)
		mustSwitch((Arsenal.Switch(world.Arsenal, index, world.Time)))
		world.Due = nil
		world.Step(SWITCH + STEP)
	end
	-- the player's R: true when the reload starts
	function world.Reload(): boolean
		local a = world.Arsenal
		if Arsenal.CheckReload(a, a.Active, world.Ink, world.Time, 0) then
			Arsenal.StartReload(a, world.Time, false)
			return true
		end
		return false
	end
	function world.Ammo(index: number): number
		return Arsenal.GetAmmo(world.Arsenal, index)
	end
	return world
end

return function(t: TestKit.Context)
	t.describe("AutoReload", function()
		t.it("reloads an EMPTY magazine by itself, never a part-used or full one, every RetryInterval at most", function()
			t.expect(AutoReload.RetryInterval).toBe(0.5)
			t.expect(AutoReload.ShouldStart(facts())).toBe(true)
			for _, ammo in { 1, 2, 15, 29, 30 } do
				t.expect(AutoReload.ShouldStart(facts({ Ammo = ammo }))).toBe(false)
			end
			t.expect(AutoReload.ShouldStart(facts({ Reloading = true }))).toBe(false)
			t.expect(AutoReload.ShouldStart(facts({ Due = true }))).toBe(false) -- the emptying shot's reload is coming
			t.expect(AutoReload.ShouldStart(facts({ UsesMagazine = false }))).toBe(false) -- the grenade slot: tank only
			t.expect(AutoReload.ShouldStart(facts({ SinceTry = AutoReload.RetryInterval - 0.01 }))).toBe(false)
			t.expect(AutoReload.ShouldStart(facts({ SinceTry = AutoReload.RetryInterval }))).toBe(true)
		end)

		t.it("never reloads a part-used gun after a pause in firing (the idle top-up is gone)", function()
			local w = client()
			w.Fire(10, AK.FireInterval)
			t.expect(w.Ammo(1)).toBe(20)
			w.Step(30) -- half a minute idle, the trigger up
			t.expect(w.Ammo(1)).toBe(20)
			t.expect(w.Arsenal.Reload).toBeNil()
			t.expect(w.AutoStarts).toBe(0)
			t.expect(w.Ink).toBe(100) -- nothing was paid either
			w.Fire(19, AK.FireInterval) -- down to one round: still the player's call
			w.Step(10)
			t.expect(w.Ammo(1)).toBe(1)
			t.expect(w.AutoStarts).toBe(0)
		end)

		t.it("keeps each gun's own rounds across switches both ways, with no refill on the swap", function()
			local w = client()
			w.Fire(10, AK.FireInterval)
			w.Switch(2)
			t.expect(w.Arsenal.Active).toBe(2)
			t.expect(w.Ammo(1)).toBe(20)
			t.expect(w.Ammo(2)).toBe(PISTOL_MAG.Size) -- the pistol was never fired: full, not shared with the AK
			w.Fire(5, PISTOL.FireInterval)
			t.expect(w.Ammo(2)).toBe(PISTOL_MAG.Size - 5)
			w.Step(5)
			w.Switch(1)
			w.Step(10)
			t.expect(w.Ammo(1)).toBe(20) -- back exactly as it was
			t.expect(w.Ammo(2)).toBe(PISTOL_MAG.Size - 5)
			w.Switch(3) -- the grenade slot (no magazine), then the pistol again
			w.Step(5)
			w.Switch(2)
			w.Step(10)
			t.expect(w.Ammo(1)).toBe(20)
			t.expect(w.Ammo(2)).toBe(PISTOL_MAG.Size - 5)
			t.expect(w.AutoStarts).toBe(0)
			t.expect(w.Ink).toBe(100)
		end)

		t.it("lets the player reload the gun in hand only, paid from the tank; a switch mid-reload adds nothing", function()
			local w = client()
			w.Fire(10, AK.FireInterval)
			w.Switch(2)
			w.Fire(5, PISTOL.FireInterval)
			w.Switch(1)
			-- R, then a switch before it completes: the reload is dropped, nothing added or paid
			t.expect(w.Reload()).toBe(true)
			w.Step(AK_MAG.ReloadTime / 2)
			w.Switch(2)
			t.expect(w.Ammo(1)).toBe(20)
			t.expect(w.Ink).toBe(100)
			-- R on the pistol: only the pistol fills, for its own InkPerRound
			t.expect(w.Reload()).toBe(true)
			w.Step(PISTOL_MAG.ReloadTime + STEP)
			t.expect(w.Ammo(2)).toBe(PISTOL_MAG.Size)
			t.expect(w.Ammo(1)).toBe(20)
			t.expect(w.Ink).toBeCloseTo(100 - 5 * PISTOL_MAG.InkPerRound, 1e-9)
			t.expect(w.Reload()).toBe(false) -- a full gun has nothing to reload
			w.Switch(1)
			t.expect(w.Reload()).toBe(true)
			w.Step(AK_MAG.ReloadTime + STEP)
			t.expect(w.Ammo(1)).toBe(AK_MAG.Size)
			t.expect(w.Ink).toBeCloseTo(100 - 5 * PISTOL_MAG.InkPerRound - 10 * AK_MAG.InkPerRound, 1e-9)
			t.expect(w.AutoStarts).toBe(0)
		end)

		t.it("still reloads an emptied gun by itself: after its last shot, when switched into hand, once the tank can pay", function()
			local w = client()
			-- the emptying shot: AutoReloadDelay later, ReloadTime long
			w.Fire(AK_MAG.Size, AK.FireInterval)
			t.expect(w.Ammo(1)).toBe(0)
			w.Step(AUTO_DELAY + AK_MAG.ReloadTime + 2 * STEP)
			t.expect(w.Ammo(1)).toBe(AK_MAG.Size)
			t.expect(w.AutoStarts).toBe(1)
			t.expect(w.Ink).toBe(100 - AK_MAG.Size * AK_MAG.InkPerRound)
			-- an emptied pistol switched away at once, then back: it reloads once it is in hand again
			w.Switch(2)
			w.Fire(PISTOL_MAG.Size, PISTOL.FireInterval)
			t.expect(w.Ammo(2)).toBe(0)
			w.Switch(1)
			w.Step(3)
			t.expect(w.Ammo(2)).toBe(0) -- not in hand: it waits
			w.Switch(2)
			w.Step(AutoReload.RetryInterval + PISTOL_MAG.ReloadTime + 4 * STEP)
			t.expect(w.Ammo(2)).toBe(PISTOL_MAG.Size)
			t.expect(w.AutoStarts).toBe(2)
			-- a dry tank refuses it; once the tank holds rounds again (swimming refills it) it reloads
			w.Switch(1)
			w.Ink = 0
			w.Fire(AK_MAG.Size, AK.FireInterval)
			w.Step(3)
			t.expect(w.Ammo(1)).toBe(0)
			w.Ink = 100
			w.Step(AutoReload.RetryInterval + AK_MAG.ReloadTime + 4 * STEP)
			t.expect(w.Ammo(1)).toBe(AK_MAG.Size)
			t.expect(w.AutoStarts).toBe(3)
		end)

		t.it("refills every gun on slot 1 for a new life (respawn)", function()
			local w = client()
			w.Fire(10, AK.FireInterval)
			w.Switch(2)
			w.Fire(5, PISTOL.FireInterval)
			Arsenal.Refill(w.Arsenal)
			t.expect(w.Arsenal.Active).toBe(1)
			t.expect(w.Ammo(1)).toBe(AK_MAG.Size)
			t.expect(w.Ammo(2)).toBe(PISTOL_MAG.Size)
		end)
	end)
end
