--!strict
--[[
	Specials/InfSpecial (admin dashboard 2026-10-14, match helper; reference/admin_dashboard PLAN §5.2 N8): Infinite
	Special. A combatant with the admin power "InfSpecial" (AdminService.Powers, players and bots) is never locked and
	its gauge is full whenever its special is not running; the hooks (a use ending, a spawn, a splat, a match start,
	the power coming on, the 0.5 s check) all run the same refill, which SpecialService:_AdminRefill runs once here, and
	a weapon / special change (the record's WeaponId / SpecialId) refills through refreshCost. Without the power
	nothing changes: no refill, the lock stays.
	Edit mode on fresh module copies (the TestRunner's FreshRequire), like Specials/ClearLock: the copy of
	CharacterService is not initialised, so GetCombatant stands in for two fake combatants while a test runs.
	Skipped in a running game: the live services must never be patched.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local ATTRIBUTES = Keys.CombatantAttributes
local ADMIN_ID = 987311 -- has the power in the "with" tests
local OTHER_ID = 987312 -- never has it
-- (one test each: a record's WeaponId / SpecialId connections are made on its first use, so these start fresh)
local OTHER_CHANGE_ID = 987313
local ADMIN_CHANGE_ID = 987314

return function(t: TestKit.Context)
	if RunService:IsRunning() then
		t.skip("Infinite Special (Edit mode only: the live services are never patched)", function() end)
		return
	end
	local Services = ServerScriptService.Server.Services
	local CharacterService = (require :: any)(Services.CharacterService)
	local SpecialService = (require :: any)(Services.SpecialService)
	local Powers = (require :: any)(Services.AdminService.Powers)

	local saved: any = nil
	local folders: { [number]: Folder } = {}

	local function folderOf(id: number): Folder
		return folders[id]
	end

	t.beforeEach(function()
		Powers._Reset()
		local combatants: { [number]: any } = {}
		for _, id in { ADMIN_ID, OTHER_ID, OTHER_CHANGE_ID, ADMIN_CHANGE_ID } do
			local record = Instance.new("Folder")
			record.Name = "InfSpecialSpec" .. id
			folders[id] = record
			combatants[id] = { Id = id, Name = "InfSpecialSpec", Player = nil, Kind = "Bot", Record = record }
		end
		saved = rawget(CharacterService, "GetCombatant")
		CharacterService.GetCombatant = function(_self: any, id: number): any
			return combatants[id]
		end
	end)

	t.afterEach(function()
		CharacterService.GetCombatant = saved
		saved = nil
		for id, folder in folders do
			folder:Destroy()
			folders[id] = nil
		end
		Powers._Reset()
	end)

	t.describe("without the power", function()
		t.it("the refill does nothing: the lock and a part-charged gauge stay", function()
			local untilTime = Workspace:GetServerTimeNow() + 5
			SpecialService:SetCharge(OTHER_ID, 0.3)
			SpecialService:_SetLockedUntil(OTHER_ID, untilTime)
			t.expect(SpecialService:_AdminRefill(OTHER_ID)).toBe(false)
			t.expect(SpecialService:GetCharge(OTHER_ID)).toBeCloseTo(0.3, 0.01)
			t.expect(SpecialService:IsReady(OTHER_ID)).toBe(false)
			t.expect(SpecialService:GetLockedUntil(OTHER_ID)).toBe(untilTime)
			t.expect(folderOf(OTHER_ID):GetAttribute(ATTRIBUTES.SpecialLockedUntil)).toBe(untilTime)
		end)

		t.it("a special change keeps the gauge's points (refreshCost as before)", function()
			SpecialService:SetCharge(OTHER_CHANGE_ID, 0.25)
			local points = SpecialService:GetPoints(OTHER_CHANGE_ID)
			folderOf(OTHER_CHANGE_ID):SetAttribute(ATTRIBUTES.SpecialId, "TidalSlam")
			task.wait()
			-- the points stay (capped by the new cost, as SpecialGauge.SetCost always did); nothing refilled them
			t.expect(SpecialService:GetPoints(OTHER_CHANGE_ID)).toBe(math.min(points, SpecialService:GetCost(OTHER_CHANGE_ID)))
		end)

		t.it("someone else's power changes nothing for this combatant", function()
			Powers.SetForCombatant(ADMIN_ID, "InfSpecial", true)
			SpecialService:SetCharge(OTHER_ID, 0.4)
			t.expect(SpecialService:_AdminRefill(OTHER_ID)).toBe(false)
			t.expect(SpecialService:GetCharge(OTHER_ID)).toBeCloseTo(0.4, 0.01)
		end)
	end)

	t.describe("with the power", function()
		t.it("clears the lock and fills the gauge; SpecialReady / SpecialCharge / SpecialLockedUntil replicate", function()
			SpecialService:SetCharge(ADMIN_ID, 0)
			SpecialService:_SetLockedUntil(ADMIN_ID, Workspace:GetServerTimeNow() + 5)
			Powers.SetForCombatant(ADMIN_ID, "InfSpecial", true)
			t.expect(SpecialService:_AdminRefill(ADMIN_ID)).toBe(true)
			t.expect(SpecialService:GetLockedUntil(ADMIN_ID)).toBeNil()
			t.expect(SpecialService:GetCharge(ADMIN_ID)).toBe(1)
			t.expect(SpecialService:IsReady(ADMIN_ID)).toBe(true)
			local record = folderOf(ADMIN_ID)
			t.expect(record:GetAttribute(ATTRIBUTES.SpecialLockedUntil)).toBeNil()
			t.expect(record:GetAttribute(ATTRIBUTES.SpecialReady)).toBe(true)
			t.expect(record:GetAttribute(ATTRIBUTES.SpecialCharge)).toBe(1)
		end)

		t.it("a gauge that drops (the charge command, a splat's half) is full again at the next refill", function()
			Powers.SetForCombatant(ADMIN_ID, "InfSpecial", true)
			SpecialService:SetCharge(ADMIN_ID, 0.5)
			t.expect(SpecialService:_AdminRefill(ADMIN_ID)).toBe(true)
			t.expect(SpecialService:IsReady(ADMIN_ID)).toBe(true)
			t.expect(SpecialService:_AdminRefill(ADMIN_ID)).toBe(true) -- already full: stays full
			t.expect(SpecialService:GetCharge(ADMIN_ID)).toBe(1)
		end)

		t.it("a weapon / special change keeps it full (refreshCost)", function()
			SpecialService:SetCharge(ADMIN_CHANGE_ID, 0)
			SpecialService:_SetLockedUntil(ADMIN_CHANGE_ID, Workspace:GetServerTimeNow() + 5)
			Powers.SetForCombatant(ADMIN_CHANGE_ID, "InfSpecial", true)
			t.expect(SpecialService:IsReady(ADMIN_CHANGE_ID)).toBe(false) -- nothing ran yet (no hook)
			folderOf(ADMIN_CHANGE_ID):SetAttribute(ATTRIBUTES.SpecialId, "TidalSlam")
			task.wait()
			t.expect(SpecialService:IsReady(ADMIN_CHANGE_ID)).toBe(true)
			t.expect(SpecialService:GetLockedUntil(ADMIN_CHANGE_ID)).toBeNil()
		end)

		t.it("switched off: nothing is refilled any more, the gauge is left as it is", function()
			Powers.SetForCombatant(ADMIN_ID, "InfSpecial", true)
			t.expect(SpecialService:_AdminRefill(ADMIN_ID)).toBe(true)
			Powers.SetForCombatant(ADMIN_ID, "InfSpecial", false)
			SpecialService:SetCharge(ADMIN_ID, 0.2)
			t.expect(SpecialService:_AdminRefill(ADMIN_ID)).toBe(false)
			t.expect(SpecialService:GetCharge(ADMIN_ID)).toBeCloseTo(0.2, 0.01)
		end)

		t.it("ignores an unknown combatant", function()
			Powers.SetForCombatant(424242, "InfSpecial", true)
			t.expect(SpecialService:_AdminRefill(424242)).toBe(false)
		end)
	end)
end
