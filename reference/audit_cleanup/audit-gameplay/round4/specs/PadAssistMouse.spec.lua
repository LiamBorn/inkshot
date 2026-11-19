--!strict
--[[
	Audit/Gameplay/PadAssistMouse (audit 2026-11-13, Round 4, cg#51; reference/audit_cleanup/audit-gameplay/CHANGES.md
	"Round 4"): InputProcessor:ConsumeLookDelta also says whether mouse movement fed the look (any size, even below the
	2 px device switch, so the device can stay Gamepad), and clears it. CameraController's NoPadAssistOnMouse switch reads
	it to give such a frame no pad assist (unset = off, today's).
]]

local StarterPlayer = game:GetService("StarterPlayer")

local InputProcessor = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.InputController.InputProcessor) :: any
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local function newProcessor(): any
	local processor = InputProcessor.new({
		OnAction = function() end,
		OnDevice = function() end,
		OnMove = function() end,
	}, "Gamepad")
	processor:SetHardware({ Mouse = true, Keyboard = true })
	return processor
end

return function(t: TestKit.Context)
	t.describe("ConsumeLookDelta's mouse flag (cg#51)", function()
		t.it("says a sub-2 px mouse move fed the look while the device stays Gamepad, then clears", function()
			local processor = newProcessor()
			processor:AddMouseDelta(Vector2.new(1, 0), 10)
			t.expect(processor:GetDevice()).toBe("Gamepad")
			local delta, fromMouse = processor:ConsumeLookDelta()
			t.expect(delta.Magnitude > 0).toBe(true)
			t.expect(fromMouse).toBe(true)
			local again, stillMouse = processor:ConsumeLookDelta()
			t.expect(again.Magnitude).toBe(0)
			t.expect(stillMouse).toBe(false)
		end)

		t.it("says nothing for look that did not come from the mouse", function()
			local processor = newProcessor()
			local _, fromMouse = processor:ConsumeLookDelta()
			t.expect(fromMouse).toBe(false)
			processor:AddVirtualLook(Vector2.new(0.01, 0))
			local _, fromTouch = processor:ConsumeLookDelta()
			t.expect(fromTouch).toBe(false)
		end)
	end)
end
