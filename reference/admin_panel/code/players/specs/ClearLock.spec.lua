--!strict
--[[
	Specials/ClearLock (players helper, admin panel 2026-10-08; CONTRACT.md §1 wave 2, PLAN §6 charge):
	SpecialService:ClearLock lifts the 5 s spawn / use lock at once (LockedUntil and the replicated
	SpecialLockedUntil cleared) and leaves the gauge as it is, so the charge command (SetCharge 1 + ClearLock)
	gives a full special that is usable straight away. Edit mode on fresh module copies (the TestRunner's
	FreshRequire): the copy of CharacterService is not initialised, so GetCombatant stands in for one fake
	bot combatant while a test runs and is put back afterwards. No SpecialEvent is fired.
	Skipped in a running game: the live services must never be patched.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local ATTRIBUTES = Keys.CombatantAttributes
local FAKE_ID = 987201
local UNKNOWN_ID = 987299

return function(t: TestKit.Context)
	if RunService:IsRunning() then
		t.skip("SpecialService:ClearLock (Edit mode only: the live services are never patched)", function() end)
		return
	end
	local Services = ServerScriptService.Server.Services
	local CharacterService = (require :: any)(Services.CharacterService)
	local SpecialService = (require :: any)(Services.SpecialService)

	local saved: any = nil
	local folder: Folder? = nil

	t.beforeEach(function()
		local record = Instance.new("Folder")
		record.Name = "ClearLockSpec"
		folder = record
		local combatant = { Id = FAKE_ID, Name = "ClearLockSpec", Player = nil, Record = record }
		saved = rawget(CharacterService, "GetCombatant")
		CharacterService.GetCombatant = function(_self: any, id: number): any
			return if id == FAKE_ID then combatant else nil
		end
	end)

	t.afterEach(function()
		CharacterService.GetCombatant = saved
		saved = nil
		if folder ~= nil then
			folder:Destroy()
			folder = nil
		end
	end)

	t.describe("SpecialService:ClearLock", function()
		t.it("clears the lock and the replicated SpecialLockedUntil", function()
			local untilTime = Workspace:GetServerTimeNow() + 5
			SpecialService:_SetLockedUntil(FAKE_ID, untilTime)
			t.expect(SpecialService:GetLockedUntil(FAKE_ID)).toBe(untilTime)
			t.expect((folder :: Folder):GetAttribute(ATTRIBUTES.SpecialLockedUntil)).toBe(untilTime)
			SpecialService:ClearLock(FAKE_ID)
			t.expect(SpecialService:GetLockedUntil(FAKE_ID)).toBeNil()
			t.expect((folder :: Folder):GetAttribute(ATTRIBUTES.SpecialLockedUntil)).toBeNil()
		end)

		t.it("charge (SetCharge 1 + ClearLock) leaves a full, ready, unlocked special", function()
			SpecialService:SetCharge(FAKE_ID, 0)
			SpecialService:_SetLockedUntil(FAKE_ID, Workspace:GetServerTimeNow() + 5)
			SpecialService:SetCharge(FAKE_ID, 1)
			SpecialService:ClearLock(FAKE_ID)
			t.expect(SpecialService:GetLockedUntil(FAKE_ID)).toBeNil()
			t.expect(SpecialService:GetCharge(FAKE_ID)).toBe(1)
			t.expect(SpecialService:IsReady(FAKE_ID)).toBe(true)
			local record = folder :: Folder
			t.expect(record:GetAttribute(ATTRIBUTES.SpecialLockedUntil)).toBeNil()
			t.expect(record:GetAttribute(ATTRIBUTES.SpecialReady)).toBe(true)
			t.expect(record:GetAttribute(ATTRIBUTES.SpecialCharge)).toBe(1)
		end)

		t.it("never fills or drains the gauge by itself", function()
			SpecialService:SetCharge(FAKE_ID, 0.5)
			SpecialService:_SetLockedUntil(FAKE_ID, Workspace:GetServerTimeNow() + 5)
			SpecialService:ClearLock(FAKE_ID)
			t.expect(SpecialService:GetCharge(FAKE_ID)).toBeCloseTo(0.5, 0.01)
			t.expect(SpecialService:IsReady(FAKE_ID)).toBe(false)
			SpecialService:ClearLock(FAKE_ID) -- already clear: nothing changes
			t.expect(SpecialService:GetLockedUntil(FAKE_ID)).toBeNil()
			t.expect(SpecialService:GetCharge(FAKE_ID)).toBeCloseTo(0.5, 0.01)
		end)

		t.it("ignores an unknown combatant", function()
			SpecialService:ClearLock(UNKNOWN_ID)
			t.expect(SpecialService:GetLockedUntil(UNKNOWN_ID)).toBeNil()
		end)
	end)
end
