--!strict
--[[
	Weapons/RefillAmmo (players helper, admin panel 2026-10-08; CONTRACT.md §1 wave 2, PLAN §6 refill):
	WeaponService:RefillAmmo fills every slot's magazine and cancels a running reload, through the
	spec-only _SetAmmo(id, math.huge, slot) it wraps. Edit mode on fresh module copies (the TestRunner's
	FreshRequire): the copy of CharacterService is not initialised, so GetCombatant / GetState / GetInk are
	stood in for one fake bot combatant while a test runs and put back afterwards.
	Skipped in a running game: the live services must never be patched.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local FAKE_ID = 987101
local UNKNOWN_ID = 987199
local STAND_INS = { "GetCombatant", "GetState", "GetInk" }

return function(t: TestKit.Context)
	if RunService:IsRunning() then
		t.skip("WeaponService:RefillAmmo (Edit mode only: the live services are never patched)", function() end)
		return
	end
	local Services = ServerScriptService.Server.Services
	local CharacterService = (require :: any)(Services.CharacterService)
	local WeaponService = (require :: any)(Services.WeaponService)

	local saved: { [string]: any } = {}
	local folder: Folder? = nil

	t.beforeEach(function()
		local record = Instance.new("Folder")
		record.Name = "RefillAmmoSpec"
		folder = record
		local combatant = { Id = FAKE_ID, Name = "RefillAmmoSpec", Player = nil, Record = record }
		for _, name in STAND_INS do
			saved[name] = rawget(CharacterService, name)
		end
		CharacterService.GetCombatant = function(_self: any, id: number): any
			return if id == FAKE_ID then combatant else nil
		end
		CharacterService.GetState = function(_self: any, _id: number): any
			return CharacterState.Id.KidGround
		end
		CharacterService.GetInk = function(_self: any, _id: number): number
			return 100
		end
	end)

	t.afterEach(function()
		for _, name in STAND_INS do
			CharacterService[name] = saved[name]
		end
		table.clear(saved)
		if folder ~= nil then
			folder:Destroy()
			folder = nil
		end
	end)

	t.describe("WeaponService:RefillAmmo", function()
		t.it("fills every slot's magazine and cancels the running reload", function()
			t.expect(WeaponService:Equip(FAKE_ID, { WeaponId = "InkAK", SubWeaponId = "", SpecialId = "" })).toBe(true)
			local before = WeaponService:GetArsenal(FAKE_ID)
			local magazines = 0
			for index, size in before.MagSize do
				if size > 0 then
					magazines += 1
					WeaponService:_SetAmmo(FAKE_ID, 0, index)
				end
			end
			t.expect(magazines).toBeGreaterThanOrEqual(2) -- the primary and the secondary
			local emptied = WeaponService:GetArsenal(FAKE_ID)
			for index, size in emptied.MagSize do
				if size > 0 then
					t.expect(emptied.Ammo[index]).toBe(0)
				end
			end
			-- a reload of the slot in hand is running
			local ok, reason = WeaponService:SubmitReload(FAKE_ID, {
				Seq = WeaponService:GetSequence(FAKE_ID, "Reload") + 1,
				Slot = emptied.ActiveSlot,
				ClientTime = Workspace:GetServerTimeNow(),
			})
			t.expect(reason).toBeNil()
			t.expect(ok).toBe(true)
			t.expect(WeaponService:IsReloading(FAKE_ID)).toBe(true)

			t.expect(WeaponService:RefillAmmo(FAKE_ID)).toBe(true)

			local after = WeaponService:GetArsenal(FAKE_ID)
			for index, size in after.MagSize do
				t.expect(after.Ammo[index]).toBe(size) -- full (0 = no magazine)
			end
			t.expect(after.Reloading).toBe(false)
			t.expect(WeaponService:IsReloading(FAKE_ID)).toBe(false)
			-- published at once: the active slot's replicated attributes
			local record = folder :: Folder
			t.expect(record:GetAttribute(Keys.CombatantAttributes.Ammo)).toBe(after.MagSize[after.ActiveSlot])
			t.expect(record:GetAttribute(Keys.CombatantAttributes.Reloading)).toBe(false)
		end)

		t.it("keeps the loadout and the slot in hand", function()
			t.expect(WeaponService:Equip(FAKE_ID, { WeaponId = "InkSniper", SubWeaponId = "", SpecialId = "" })).toBe(true)
			local slots = WeaponService:GetSlots(FAKE_ID)
			WeaponService:_SetAmmo(FAKE_ID, 0, 1)
			t.expect(WeaponService:RefillAmmo(FAKE_ID)).toBe(true)
			t.expect(WeaponService:GetSlots(FAKE_ID)).toEqual(slots)
			t.expect(WeaponService:GetActiveSlot(FAKE_ID)).toBe(1)
			local ammo, size = WeaponService:GetAmmo(FAKE_ID)
			t.expect(size).toBeGreaterThan(0)
			t.expect(ammo).toBe(size)
		end)

		t.it("answers false for a combatant without an arsenal and refuses a bad id", function()
			t.expect(WeaponService:RefillAmmo(UNKNOWN_ID)).toBe(false)
			t.expect(function()
				WeaponService:RefillAmmo("1" :: any)
			end).toThrow("RefillAmmo")
		end)
	end)
end
