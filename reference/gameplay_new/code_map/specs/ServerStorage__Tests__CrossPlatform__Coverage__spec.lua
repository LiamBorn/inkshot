--!strict
-- Cross-platform coverage: every gameplay action is reachable on keyboard/mouse, gamepad and touch;
-- the touch controls feed real InputController actions; in the Menu context no pad input is taken
-- by gameplay bindings, so Roblox GUI selection (d-pad / stick to move, A to press, B to go back)
-- gets it — InputController passes (never sinks) inputs of disabled actions and turns
-- GuiService.AutoSelectGuiEnabled on only in Menu.
-- (2026-10-10, gun inspect) The touch layer's real HUD buttons (TouchConfig.HudButtonActions: INSPECT) count as
-- touch controls; the round buttons stay seven.
-- (2026-10-11, the map pins every teammate) The Super Jump targets past the d-pad (SuperJump4..SuperJump9, teammate
-- pins 4-9) are keyboard only: on a pad the map cursor (right stick + A) picks any pin; the d-pad keeps teammates 1-3
-- and the base (SuperJump0).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local InputConfig = require(ReplicatedStorage.Shared.Config.InputConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local TouchConfig = require(ReplicatedStorage.Shared.Config.TouchConfig)

local InputFolder = StarterPlayer.StarterPlayerScripts.Client.Controllers.InputController
local InputBindings = require(InputFolder.InputBindings)
local InputProcessor = require(InputFolder.InputProcessor)

local PAD = Enum.UserInputType.Gamepad1
local KEYBOARD = Enum.UserInputType.Keyboard

-- (2026-10-11) a Super Jump target with no pad input (picked with the map cursor there)
local function keyboardOnlyTarget(spec: InputConfig.ActionBinding): boolean
	return spec.SuperJumpIndex ~= nil and spec.Trigger == nil and #spec.Buttons == 0
end

-- Gamepad inputs Roblox GUI selection uses in menus.
local NAVIGATION_BUTTONS = {
	Enum.KeyCode.DPadUp,
	Enum.KeyCode.DPadDown,
	Enum.KeyCode.DPadLeft,
	Enum.KeyCode.DPadRight,
	Enum.KeyCode.ButtonA,
	Enum.KeyCode.ButtonB,
	Enum.KeyCode.ButtonX,
	Enum.KeyCode.ButtonY,
	Enum.KeyCode.ButtonL1,
	Enum.KeyCode.ButtonR1,
	Enum.KeyCode.ButtonSelect,
	Enum.KeyCode.ButtonStart,
	Enum.KeyCode.ButtonR3,
}

local function newProcessor(): (InputProcessor.InputProcessor, { string })
	local events: { string } = {}
	local processor = InputProcessor.new({
		OnAction = function(action: string, pressed: boolean)
			table.insert(events, (if pressed then "+" else "-") .. action)
		end,
		OnDevice = function() end,
		OnMove = function(vector: Vector2)
			table.insert(events, string.format("move:%.2f,%.2f", vector.X, vector.Y))
		end,
	}, "Gamepad")
	return processor, events
end

local function touchActions(): { [string]: boolean }
	local actions: { [string]: boolean } = { Map = true } -- the MAP target (minimap corner)
	for _, spec in TouchConfig.Buttons do
		actions[spec.Action] = true
	end
	for _, action in TouchConfig.MapUiActions do
		actions[action] = true
	end
	-- (2026-10-10, gun inspect) the touch layer's real HUD buttons (INSPECT after SETTINGS)
	for _, action in TouchConfig.HudButtonActions do
		actions[action] = true
	end
	-- Wave H (Chat 32 / 34): touch picks weapon slots on the match HUD (GameplayHUDScreen's tappable Item
	-- buttons -> WeaponController:SwitchSlot), so the slot actions and the slot cycle (LB / RB, the wheel)
	-- are reachable there.
	for _, spec in InputConfig.Actions do
		if spec.SlotIndex ~= nil or spec.SlotDelta ~= nil then
			actions[spec.Name] = true
		end
	end
	return actions
end

return function(t: TestKit.Context)
	t.describe("every action on every device", function()
		t.it("binds each button action on keyboard/mouse and gamepad", function()
			for _, spec in InputConfig.Actions do
				-- wave H: the slot cycle actions are the mouse wheel on keyboard/mouse (InputProcessor:HandleWheel)
				local wheel = spec.SlotDelta ~= nil and InputConfig.Mouse.WheelCyclesSlots == true
				if #spec.Keys + #spec.MouseButtons == 0 and not wheel then
					t.fail(spec.Name .. " has no keyboard/mouse binding")
				end
				if spec.Trigger == nil and #spec.Buttons == 0 and not keyboardOnlyTarget(spec) then
					t.fail(spec.Name .. " has no gamepad binding")
				end
			end
			t.expect(#InputConfig.MoveKeys).toBeGreaterThan(0)
		end)

		t.it("reaches each button action on touch (buttons, MAP target or the map UI)", function()
			local reachable = touchActions()
			for _, action in InputBindings.Actions do
				if not reachable[action] then
					t.fail(action .. " has no touch control")
				end
			end
		end)

		t.it("feeds only real InputController actions from the touch buttons", function()
			for name, spec in TouchConfig.Buttons do
				if not InputBindings.IsAction(spec.Action) then
					t.fail(name .. " feeds unknown action " .. spec.Action)
				end
				t.expect(table.find(TouchConfig.ButtonOrder, name)).never.toBeNil()
			end
			t.expect(#TouchConfig.ButtonOrder).toBe(7) -- wave H: + Reload (slots: the HUD's Item buttons); 2026-10-07: + Zoom
			-- (2026-10-10, gun inspect) the HUD buttons (INSPECT) feed real actions too, none of them a round button's
			for _, action in TouchConfig.HudButtonActions do
				if not InputBindings.IsAction(action) then
					t.fail("the touch HUD button for " .. action .. " feeds an unknown action")
				end
				for name, spec in TouchConfig.Buttons do
					if spec.Action == action then
						t.fail(action .. " has a round button (" .. name .. ") and a HUD button")
					end
				end
			end
			t.expect(table.find(TouchConfig.HudButtonActions, TouchConfig.Inspect.Action)).never.toBeNil()
		end)

		t.it("keeps the d-pad on teammates 1-3 and the base; keyboard-only targets are teammates 4-9", function()
			local byIndex: { [number]: InputConfig.ActionBinding } = {}
			for _, spec in InputConfig.Actions do
				local index = spec.SuperJumpIndex
				if index ~= nil then
					byIndex[index] = spec
					if keyboardOnlyTarget(spec) and (index < 4 or index > 9) then
						t.fail(spec.Name .. " needs a pad button (only teammates 4-9 are picked with the map cursor)")
					end
				end
			end
			local pads = { [1] = Enum.KeyCode.DPadLeft, [2] = Enum.KeyCode.DPadUp, [3] = Enum.KeyCode.DPadRight, [0] = Enum.KeyCode.DPadDown }
			for index = 0, 9 do
				local spec = byIndex[index]
				t.expect(spec).never.toBeNil()
				if spec ~= nil and pads[index] ~= nil then
					t.expect(spec.Buttons).toEqual({ pads[index] })
				end
			end
		end)

		t.it("produces every button action from the gamepad in gameplay", function()
			for _, spec in InputConfig.Actions do
				local processor, events = newProcessor()
				if keyboardOnlyTarget(spec) then
					-- (2026-10-11) its number key on the held map (a pad picks it with the map cursor)
					processor:HandleButton(KEYBOARD, Enum.KeyCode.M, true, 0)
					processor:HandleButton(KEYBOARD, spec.Keys[1], true, 0)
					t.expect(table.find(events, "+" .. spec.Name)).never.toBeNil()
					continue
				end
				if spec.SuperJumpIndex ~= nil then
					processor:HandleButton(PAD, Enum.KeyCode.ButtonSelect, true, 0) -- hold the map
				end
				if spec.Trigger ~= nil then
					processor:SetTrigger(spec.Trigger, 1, 0)
				else
					processor:HandleButton(PAD, spec.Buttons[1], true, 0)
				end
				t.expect(table.find(events, "+" .. spec.Name)).never.toBeNil()
			end
		end)

		t.it("moves with the left stick and looks with the right stick", function()
			local processor, events = newProcessor()
			processor:SetStick("Left", Vector2.new(0, 1))
			t.expect(events[#events]).toBe("move:0.00,1.00")
			processor:SetStick("Right", Vector2.new(1, 0))
			processor:Update(0.1)
			t.expect(processor:ConsumeLookDelta().X).toBeLessThan(0) -- turned right
		end)
	end)

	t.describe("menu navigation", function()
		t.it("leaves every navigation button to GUI selection in the Menu context", function()
			local processor, events = newProcessor()
			processor:SetContext("Menu", 0)
			for _, keyCode in NAVIGATION_BUTTONS do
				local _, action = InputBindings.Resolve(PAD, keyCode)
				if action ~= nil and processor:IsActionEnabled(action) then
					t.fail(keyCode.Name .. " is taken by " .. action .. " in menus")
				end
				processor:HandleButton(PAD, keyCode, true, 0)
				processor:HandleButton(PAD, keyCode, false, 0)
			end
			processor:SetTrigger("Right", 1, 0)
			processor:SetTrigger("Left", 1, 0)
			processor:SetStick("Left", Vector2.new(0, 1))
			t.expect(events).toEqual({})
			t.expect(processor:GetMoveVector()).toEqual(Vector2.zero)
		end)

		t.it("gives the pad back to gameplay when the menu closes", function()
			local processor, events = newProcessor()
			processor:SetContext("Menu", 0)
			processor:SetContext("Gameplay", 0)
			processor:HandleButton(PAD, Enum.KeyCode.ButtonA, true, 0)
			t.expect(events).toEqual({ "+Jump" })
		end)

		t.it("never lets the d-pad pick Super Jump targets outside the held map (it picks weapon slots)", function()
			local processor, events = newProcessor()
			processor:HandleButton(PAD, Enum.KeyCode.DPadUp, true, 0)
			t.expect(events).toEqual({ "+Slot2" }) -- wave H: d-pad left / up / right = slots 1 / 2 / 3
			processor:HandleButton(PAD, Enum.KeyCode.DPadUp, false, 0)
			processor:HandleButton(PAD, Enum.KeyCode.ButtonSelect, true, 0)
			processor:HandleButton(PAD, Enum.KeyCode.DPadUp, true, 0)
			t.expect(events).toEqual({ "+Slot2", "-Slot2", "+Map", "+SuperJump2" })
		end)
	end)
end
