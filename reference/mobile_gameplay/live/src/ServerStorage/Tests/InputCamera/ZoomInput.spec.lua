--!strict
-- (2026-10-07) The zoom input (InputConfig Zoom; InputProcessor toggle sources): the right mouse button holds the
-- zoom, a left-stick click or the touch ZOOM button toggles it, a hold press takes over a toggle, and the map, a
-- menu, a locked phase, ReleaseAll and Unlatch clear a toggle. The quick grenade moved from RMB / E to G.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local InputConfig = require(ReplicatedStorage.Shared.Config.InputConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local InputFolder = StarterPlayer.StarterPlayerScripts.Client.Controllers.InputController
local InputBindings = require(InputFolder.InputBindings)
local InputProcessor = require(InputFolder.InputProcessor)

type Processor = InputProcessor.InputProcessor

local KEYBOARD = Enum.UserInputType.Keyboard
local PAD = Enum.UserInputType.Gamepad1
local MOUSE2 = Enum.UserInputType.MouseButton2
local UNKNOWN = Enum.KeyCode.Unknown

local function newProcessor(): (Processor, { string })
	local events: { string } = {}
	local processor = InputProcessor.new({
		OnAction = function(action: string, pressed: boolean)
			table.insert(events, (if pressed then "+" else "-") .. action)
		end,
		OnDevice = function() end,
		OnMove = function() end,
	}, "KeyboardMouse")
	return processor, events
end

local function rightMouse(processor: Processor, down: boolean, now: number)
	processor:HandleButton(MOUSE2, UNKNOWN, down, now)
end

local function stickClick(processor: Processor, now: number)
	processor:HandleButton(PAD, Enum.KeyCode.ButtonL3, true, now)
	processor:HandleButton(PAD, Enum.KeyCode.ButtonL3, false, now)
end

local function touchTap(processor: Processor, now: number)
	processor:SetVirtualAction("Zoom", true, now)
	processor:SetVirtualAction("Zoom", false, now)
end

local function map(processor: Processor, down: boolean, now: number)
	processor:HandleButton(KEYBOARD, Enum.KeyCode.M, down, now)
end

return function(t: TestKit.Context)
	t.describe("zoom input", function()
		t.it("binds RMB and the left-stick click to Zoom and the quick grenade to G (pad B) only", function()
			local info = InputBindings.GetInfo("Zoom")
			t.expect(info.Kind).toBe("Hold")
			local toggleOn = info.ToggleOn :: any
			t.expect(toggleOn.Gamepad).toBe(true)
			t.expect(toggleOn.Touch).toBe(true)
			t.expect(InputBindings.ResolveAll(MOUSE2, UNKNOWN)).toEqual({ "Zoom" })
			t.expect(InputBindings.ResolveAll(PAD, Enum.KeyCode.ButtonL3)).toEqual({ "Zoom" })
			t.expect(InputBindings.ResolveAll(KEYBOARD, Enum.KeyCode.G)).toEqual({ "SubWeapon" })
			t.expect(InputBindings.ResolveAll(PAD, Enum.KeyCode.ButtonB)).toEqual({ "SubWeapon" })
			t.expect(#InputBindings.ResolveAll(KEYBOARD, Enum.KeyCode.E)).toBe(0)
			for _, rules in InputConfig.Contexts do
				t.expect(type((rules :: any).Zoom)).toBe("boolean")
			end
			t.expect(InputBindings.IsEnabled("Gameplay", "Zoom")).toBe(true)
			for _, context in { "Map", "Menu", "Disabled" } do
				t.expect(InputBindings.IsEnabled(context :: any, "Zoom")).toBe(false)
			end
			for _, action in InputBindings.Actions do
				if action ~= "Zoom" then
					t.expect(InputBindings.GetInfo(action).ToggleOn).toBeNil() -- every other action still holds
				end
			end
		end)

		t.it("holds with the right mouse button", function()
			local processor, events = newProcessor()
			rightMouse(processor, true, 1)
			t.expect(processor:IsDown("Zoom")).toBe(true)
			t.expect(processor:IsLatched("Zoom")).toBe(false)
			rightMouse(processor, false, 2)
			t.expect(processor:IsDown("Zoom")).toBe(false)
			t.expect(events).toEqual({ "+Zoom", "-Zoom" })
		end)

		t.it("toggles with left-stick clicks and touch taps", function()
			local processor, events = newProcessor()
			stickClick(processor, 1)
			t.expect(processor:IsDown("Zoom")).toBe(true) -- released: still zoomed
			t.expect(processor:IsLatched("Zoom")).toBe(true)
			t.expect(processor:GetDevice()).toBe("Gamepad")
			t.expect(processor:IsPhysicalPress("Zoom")).toBe(true)
			stickClick(processor, 2)
			t.expect(processor:IsDown("Zoom")).toBe(false)
			touchTap(processor, 3)
			t.expect(processor:IsDown("Zoom")).toBe(true)
			t.expect(processor:GetDevice()).toBe("Touch")
			touchTap(processor, 4)
			t.expect(processor:IsDown("Zoom")).toBe(false)
			t.expect(events).toEqual({ "+Zoom", "-Zoom", "+Zoom", "-Zoom" })
		end)

		t.it("ignores a duplicate stick-click begin (one toggle per click)", function()
			local processor = newProcessor()
			processor:HandleButton(PAD, Enum.KeyCode.ButtonL3, true, 1)
			processor:HandleButton(PAD, Enum.KeyCode.ButtonL3, true, 1)
			t.expect(processor:IsDown("Zoom")).toBe(true)
			processor:HandleButton(PAD, Enum.KeyCode.ButtonL3, false, 2)
			t.expect(processor:IsDown("Zoom")).toBe(true)
		end)

		t.it("lets a right-click take over a toggled zoom", function()
			local processor, events = newProcessor()
			stickClick(processor, 1)
			rightMouse(processor, true, 2)
			t.expect(processor:IsLatched("Zoom")).toBe(false)
			t.expect(processor:IsDown("Zoom")).toBe(true)
			rightMouse(processor, false, 3)
			t.expect(processor:IsDown("Zoom")).toBe(false)
			t.expect(events).toEqual({ "+Zoom", "-Zoom" })
		end)

		t.it("clears a toggle when the map, a menu or a locked phase disables it, on ReleaseAll and on Unlatch", function()
			local processor = newProcessor()
			stickClick(processor, 1)
			map(processor, true, 2) -- holding the map blocks aiming
			t.expect(processor:IsDown("Zoom")).toBe(false)
			map(processor, false, 3)
			t.expect(processor:IsDown("Zoom")).toBe(false) -- closing the map does not zoom back in
			stickClick(processor, 4)
			processor:SetContext("Menu", 5)
			processor:SetContext("Gameplay", 6)
			t.expect(processor:IsDown("Zoom")).toBe(false)
			stickClick(processor, 7)
			processor:SetControlsLocked(true, 8)
			processor:SetControlsLocked(false, 9)
			t.expect(processor:IsDown("Zoom")).toBe(false)
			stickClick(processor, 10)
			processor:ReleaseAll(11)
			t.expect(processor:IsDown("Zoom")).toBe(false)
			stickClick(processor, 12)
			t.expect(processor:Unlatch("Zoom", 13)).toBe(true)
			t.expect(processor:IsDown("Zoom")).toBe(false)
			t.expect(processor:Unlatch("Zoom", 14)).toBe(false)
			-- Unlatch never releases a held right mouse button
			rightMouse(processor, true, 15)
			t.expect(processor:Unlatch("Zoom", 16)).toBe(false)
			t.expect(processor:IsDown("Zoom")).toBe(true)
			rightMouse(processor, false, 17)
			t.expect(processor:IsDown("Zoom")).toBe(false)
		end)

		t.it("never toggles while disabled (a stick click on the open map)", function()
			local processor = newProcessor()
			map(processor, true, 1)
			stickClick(processor, 2)
			map(processor, false, 3)
			t.expect(processor:IsDown("Zoom")).toBe(false)
			t.expect(processor:IsLatched("Zoom")).toBe(false)
		end)

		t.it("drops a disconnected pad's held stick click but keeps the toggle", function()
			local processor = newProcessor()
			processor:HandleButton(PAD, Enum.KeyCode.ButtonL3, true, 1)
			processor:ResetGamepad(2)
			t.expect(processor:IsDown("Zoom")).toBe(true)
			processor:HandleButton(PAD, Enum.KeyCode.ButtonL3, true, 3) -- a new click after reconnecting
			t.expect(processor:IsDown("Zoom")).toBe(false)
		end)
	end)
end
