--!strict
--[[
	Specials/UseLock (2026-10-16, GameplayHUDNew D9; reference/gameplay_hud_new/build/server/CHANGES.md): the special is
	locked SpecialConfig.Lock.UseSeconds (10 s) after a use (from the moment it ends or is cut short) and Lock.Seconds
	(5 s) after a spawn; a spawn never cuts a running use lock short; UseSeconds nil (the rollback) falls back to
	Lock.Seconds; the admin power "InfSpecial" is never locked. Replicated as SpecialLockedUntil (ServerTime), which the
	HUD's X ability slot counts down.
	Edit mode on fresh module copies (the TestRunner's FreshRequire), like Specials/ClearLock: the copy of
	CharacterService is not initialised, so GetCombatant stands in for two fake bot combatants while a test runs and is
	put back afterwards. SpecialService:_LockAfter runs the same lock a spawn / a use runs.
	Skipped in a running game: the live services must never be patched.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local SpecialConfig = require(ReplicatedStorage.Shared.Config.SpecialConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local ATTRIBUTES = Keys.CombatantAttributes
local FAKE_ID = 987401
local ADMIN_ID = 987402

return function(t: TestKit.Context)
	t.describe("SpecialConfig.Lock", function()
		t.it("locks 5 s after a spawn and 10 s after a use", function()
			t.expect(SpecialConfig.Lock.Seconds).toBe(5)
			t.expect((SpecialConfig.Lock :: any).UseSeconds).toBe(10)
		end)
	end)

	if RunService:IsRunning() then
		t.skip("SpecialService use lock (Edit mode only: the live services are never patched)", function() end)
		return
	end
	local Services = ServerScriptService.Server.Services
	local CharacterService = (require :: any)(Services.CharacterService)
	local SpecialService = (require :: any)(Services.SpecialService)
	local Powers = (require :: any)(Services.AdminService.Powers)

	local saved: any = nil
	local folders: { [number]: Folder } = {}

	local function lockedAttribute(id: number): any
		return folders[id]:GetAttribute(ATTRIBUTES.SpecialLockedUntil)
	end

	t.beforeEach(function()
		Powers._Reset()
		local combatants: { [number]: any } = {}
		for _, id in { FAKE_ID, ADMIN_ID } do
			local record = Instance.new("Folder")
			record.Name = "UseLockSpec" .. id
			folders[id] = record
			combatants[id] = { Id = id, Name = "UseLockSpec", Player = nil, Kind = "Bot", Record = record }
		end
		saved = rawget(CharacterService, "GetCombatant")
		CharacterService.GetCombatant = function(_self: any, id: number): any
			return combatants[id]
		end
	end)

	t.afterEach(function()
		SpecialService:_SetLockedUntil(FAKE_ID, nil)
		SpecialService:_SetLockedUntil(ADMIN_ID, nil)
		CharacterService.GetCombatant = saved
		saved = nil
		for id, folder in folders do
			folder:Destroy()
			folders[id] = nil
		end
		Powers._Reset()
	end)

	t.describe("SpecialService:GetLockSeconds", function()
		t.it("reads the spawn and the use lock from SpecialConfig.Lock", function()
			t.expect(SpecialService:GetLockSeconds("Spawn")).toBe(SpecialConfig.Lock.Seconds)
			t.expect(SpecialService:GetLockSeconds("Use")).toBe(10)
		end)

		t.it("falls back to Lock.Seconds when UseSeconds is missing or not a number >= 0 (the rollback)", function()
			t.expect(SpecialService:GetLockSeconds("Use", { Seconds = 5 })).toBe(5)
			t.expect(SpecialService:GetLockSeconds("Use", { Seconds = 5, UseSeconds = -1 })).toBe(5)
			t.expect(SpecialService:GetLockSeconds("Use", { Seconds = 5, UseSeconds = "10" })).toBe(5)
			t.expect(SpecialService:GetLockSeconds("Use", { Seconds = 5, UseSeconds = 7 })).toBe(7)
			t.expect(SpecialService:GetLockSeconds("Spawn", { Seconds = 4, UseSeconds = 7 })).toBe(4)
		end)
	end)

	t.describe("the lock after a use / a spawn", function()
		t.it("a use locks for UseSeconds from its end, replicated as SpecialLockedUntil", function()
			local ended = Workspace:GetServerTimeNow()
			SpecialService:_LockAfter(FAKE_ID, "Use", ended)
			t.expect(SpecialService:GetLockedUntil(FAKE_ID)).toBeCloseTo(ended + 10, 1e-6)
			t.expect(lockedAttribute(FAKE_ID)).toBe(SpecialService:GetLockedUntil(FAKE_ID))
		end)

		t.it("a spawn locks for Lock.Seconds", function()
			local spawned = Workspace:GetServerTimeNow()
			SpecialService:_LockAfter(FAKE_ID, "Spawn", spawned)
			t.expect(SpecialService:GetLockedUntil(FAKE_ID)).toBeCloseTo(spawned + 5, 1e-6)
			t.expect(lockedAttribute(FAKE_ID)).toBe(SpecialService:GetLockedUntil(FAKE_ID))
		end)

		t.it("a spawn never cuts a running use lock short; a later one extends it", function()
			local ended = Workspace:GetServerTimeNow()
			SpecialService:_LockAfter(FAKE_ID, "Use", ended)
			SpecialService:_LockAfter(FAKE_ID, "Spawn", ended + 2) -- 2 + 5 < 10: the use lock stays
			t.expect(SpecialService:GetLockedUntil(FAKE_ID)).toBeCloseTo(ended + 10, 1e-6)
			SpecialService:_LockAfter(FAKE_ID, "Spawn", ended + 6) -- 6 + 5 > 10: the spawn lock wins
			t.expect(SpecialService:GetLockedUntil(FAKE_ID)).toBeCloseTo(ended + 11, 1e-6)
			t.expect(lockedAttribute(FAKE_ID)).toBe(SpecialService:GetLockedUntil(FAKE_ID))
		end)

		t.it("a spawn after the use lock ran out locks for Lock.Seconds again", function()
			local ended = Workspace:GetServerTimeNow() - 20
			SpecialService:_LockAfter(FAKE_ID, "Use", ended)
			local spawned = ended + 12
			SpecialService:_LockAfter(FAKE_ID, "Spawn", spawned)
			t.expect(SpecialService:GetLockedUntil(FAKE_ID)).toBeCloseTo(spawned + 5, 1e-6)
		end)

		t.it("a use after a spawn lock replaces it with the use lock", function()
			local spawned = Workspace:GetServerTimeNow()
			SpecialService:_LockAfter(FAKE_ID, "Spawn", spawned)
			SpecialService:_LockAfter(FAKE_ID, "Use", spawned + 1)
			t.expect(SpecialService:GetLockedUntil(FAKE_ID)).toBeCloseTo(spawned + 11, 1e-6)
		end)

		t.it("the admin power InfSpecial is never locked (gauge full)", function()
			Powers.SetForCombatant(ADMIN_ID, "InfSpecial", true)
			SpecialService:SetCharge(ADMIN_ID, 0)
			SpecialService:_LockAfter(ADMIN_ID, "Use", Workspace:GetServerTimeNow())
			t.expect(SpecialService:GetLockedUntil(ADMIN_ID)).toBeNil()
			t.expect(lockedAttribute(ADMIN_ID)).toBeNil()
			t.expect(SpecialService:IsReady(ADMIN_ID)).toBe(true)
			-- someone else's power changes nothing: the other combatant is locked for UseSeconds
			local ended = Workspace:GetServerTimeNow()
			SpecialService:_LockAfter(FAKE_ID, "Use", ended)
			t.expect(SpecialService:GetLockedUntil(FAKE_ID)).toBeCloseTo(ended + 10, 1e-6)
		end)
	end)
end
