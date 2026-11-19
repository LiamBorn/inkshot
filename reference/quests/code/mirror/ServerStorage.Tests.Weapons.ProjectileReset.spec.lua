--!strict
--[[
	Weapons/ProjectileReset (Chat 41) — a projectile still in flight when the paint session changes (a match's
	Loading / Resetting paint reset, a new map) is dropped: no impact paint, drips, hooks or damage in the next
	match. Edit mode on fresh module copies (the TestRunner's FreshRequire): ProjectileService's Init wiring to
	TurfGridService.SessionChanged (CharacterService's signals stubbed on the copy), a fake damage sink,
	projectiles high above the world (nothing to hit).
	Skipped in a running game (the live services must not be initialised twice): the live check is
	Weapons/Integration/ProjectileResetLive.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local function spec(seconds: number): any
	return {
		OwnerId = 424242,
		Origin = Vector3.new(0, 9000, 0),
		Velocity = Vector3.new(0, 0, 40),
		Params = { StraightTime = seconds, Gravity = 0, Drag = 0, Lifetime = seconds },
		PaintOwnerId = 1,
		ImpactPaint = { Radius = 2 },
		Damage = 30,
	}
end

return function(t: TestKit.Context)
	if RunService:IsRunning() then
		-- (the label must not contain "Integration": the Integration filter would count this Edit-only skip)
		t.skip("ProjectileService reset (Edit mode only; the live check is ProjectileResetLive)", function() end)
		return
	end
	local Services = ServerScriptService.Server.Services
	local ProjectileService = (require :: any)(Services.ProjectileService)
	local TurfGridService = (require :: any)(Services.TurfGridService)
	-- CharacterService creates its signals in Init (which needs Net and the place): stand-ins on this copy
	local CharacterService = (require :: any)(Services.CharacterService)
	for _, name in { "CharacterSpawned", "CharacterRemoving", "CombatantRemoving" } do
		if CharacterService[name] == nil then
			CharacterService[name] = Signal.new()
		end
	end

	t.describe("ProjectileService at a paint session change (Chat 41)", function()
		t.it("drops what is in flight at a reset or a new map, keeps what is fired afterwards", function()
			local damage = 0
			ProjectileService:Init()
			ProjectileService:_SetDamageSink(function(_request: any): any
				damage += 1
				return nil
			end)
			ProjectileService:_CancelInFlight("SpecSetup") -- nothing left over from other specs on this copy
			ProjectileService:ResetStats()
			local ok, problem = pcall(function()
				local before = { ProjectileService:Spawn(spec(30)), ProjectileService:Spawn(spec(30)) }
				for _, id in before do
					t.expect(ProjectileService:IsActive(id)).toBe(true)
				end
				TurfGridService:ResetPaint() -- a match's paint reset: SessionChanged
				for _, id in before do
					t.expect(ProjectileService:IsActive(id)).toBe(false)
				end
				t.expect(ProjectileService:GetStats().CancelledAtReset).toBe(2)
				-- fired after the reset: flies on, and a reset without anything in flight cancels nothing
				local after = ProjectileService:Spawn(spec(30))
				t.expect(ProjectileService:IsActive(after)).toBe(true)
				t.expect(ProjectileService:_CancelInFlight("Spec")).toBe(1)
				t.expect(ProjectileService:_CancelInFlight("Spec")).toBe(0)
				-- a cleared map (MapService unloading the registered map) is a new session too
				local again = ProjectileService:Spawn(spec(30))
				TurfGridService:ClearSurfaces()
				t.expect(ProjectileService:IsActive(again)).toBe(false)
				t.expect(ProjectileService:GetStats().CancelledAtReset).toBe(4)
				t.expect(damage).toBe(0)
			end)
			ProjectileService:_SetDamageSink(nil)
			ProjectileService:Stop()
			if not ok then
				error(problem, 0)
			end
		end)
	end)
end
