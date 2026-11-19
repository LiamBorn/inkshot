--!strict
--[[
	QA-04 regression (Chat 26): the fire-rate state must belong to the weapon being fired. Before the
	fix, WeaponService:Equip kept the previous weapon's last shot time, so the first shots of a newly
	equipped slower weapon were refused as "FireRate" (and reported) when they came sooner than the
	NEW weapon's interval after the OLD weapon's last shot — every Gun Game step-up while firing
	(found by QA/Scenario/BotSoak: 5 Fire:FireRate rejects of real bots in a Gun Game).
	Live (playtest, Server datamodel, through the DevBridge); skipped in Edit mode:
		game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "QA/Regression/WeaponSwitchRate" })
]]

local Workspace = game:GetService("Workspace")

local Arena = require(script.Parent.Parent.Support.Arena)
local QaKit = require(script.Parent.Parent.Support.QaKit)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local KIT_SPRITZER = { WeaponId = "InkAK", SubWeaponId = "InkGrenade", SpecialId = "TidalSlam" }
local KIT_BLASTER = { WeaponId = "InkShotgun", SubWeaponId = "InkGrenade", SpecialId = "InkTempest" }

return function(t: TestKit.Context)
	if not QaKit.live() then
		t.skip("weapon switch fire rate (needs a running playtest)", function() end)
		return
	end

	local arena = Arena.new()
	local S = arena.S

	t.beforeEach(function()
		arena:Begin(1)
	end)

	t.afterEach(function()
		arena:Cleanup()
	end)

	local function groundNear(x: number, z: number): Vector3
		local map = Workspace:FindFirstChild("ActiveMap")
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { map :: Instance }
		local hit = Workspace:Raycast(Vector3.new(x, 120, z), Vector3.new(0, -400, 0), params)
		assert(hit ~= nil, "no ground")
		return hit.Position
	end

	t.it("the first shot of a newly equipped weapon is judged by that weapon's own interval", function()
		local id = arena:SpawnBot("QaSwitchShooter", 1, groundNear(-30, 30))
		local forward = Vector3.new(0, -0.2, -1).Unit
		t.expect(S.WeaponService:Equip(id, KIT_SPRITZER)).toBe(true)
		local ok, reason = arena:Fire(id, forward)
		t.expect(if ok then "ok" else tostring(reason)).toBe("ok")
		-- Step up at once (Gun Game): the Ink Shotgun has never fired, so its first shot is fine
		-- although the InkAK fired 0.78 s (the blaster's interval) ago or less.
		t.expect(S.WeaponService:Equip(id, KIT_BLASTER)).toBe(true)
		task.wait(0.05)
		local ok2, reason2 = arena:Fire(id, forward)
		t.expect(if ok2 then "ok" else tostring(reason2)).toBe("ok")
		-- The blaster's own interval still applies to its second shot.
		local ok3, reason3 = arena:Fire(id, forward)
		t.expect(ok3).toBe(false)
		t.expect(reason3).toBe("FireRate")
	end)
end
