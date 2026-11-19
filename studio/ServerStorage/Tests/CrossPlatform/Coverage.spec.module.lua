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
-- (2026-10-14, GameplayNew HUD; reference/gameplay_new_live/input) Emote (B / held d-pad down / EMOTE), Slide (C / LB /
-- SLIDE) and Melee (F / R3 / MELEE); the Special on 4 (Gameplay only) / Q / Y; SlotPrevious is the wheel alone (a pad
-- cycles with RB, which wraps, and picks slots on the d-pad). The round buttons are nine with MELEE and SLIDE.
-- (2026-10-16, GameplayHUDNew HUD; reference/gameplay_hud_new/build/input) the Special on X / Y (gameplay and the held
-- map); 4 and Q are free (4 = Super Jump pin 4 on the held map only); Z stays unbound (Ability 2 is SOON: a keyboard-only
-- action is not allowed). InputConfig's HudNewInput = false brings back the 4 / Q case.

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

-- (2026-10-14, GameplayNew) a slot cycle step with no pad button while another one has one: that step wraps through
-- every slot (RB: 1 -> 2 -> 3 -> 1; LB slides now), and the d-pad picks slots directly
local function padCycleWraps(spec: InputConfig.ActionBinding): boolean
	if spec.SlotDelta == nil or spec.Trigger ~= nil or #spec.Buttons > 0 then
		return false
	end
	for _, other in InputConfig.Actions do
		if other.SlotDelta ~= nil and other ~= spec and #other.Buttons > 0 then
			return true
		end
	end
	return false
end

local GAMEPLAY_NEW = InputConfig.GameplayNew == true
local HUD_NEW = InputConfig.HudNew == true -- (2026-10-16, GameplayHUDNew)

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
				if spec.Trigger == nil and #spec.Buttons == 0 and not keyboardOnlyTarget(spec) and not padCycleWraps(spec) then
					t.fail(spec.Name .. " has no gamepad binding")
				end
			end
			t.expect(#InputConfig.MoveKeys).toBeGreaterThan(0)
		end)

		-- (2026-10-16, InkShot Teleporting D2) the map opens the same way everywhere: a tap of M / View latches it (a hold
		-- peeks), the touch MAP target toggles its virtual source; the X closes it on every device (MapController.Close)
		t.it("(Teleporting) opens the map with a tap on keyboard and pad and the MAP target on touch", function()
			local info = InputBindings.GetInfo("Map")
			t.expect(info.Kind).toBe("Hold")
			local latch = info.TapLatch
			for _, opener in { { KEYBOARD, Enum.KeyCode.M }, { PAD, Enum.KeyCode.ButtonSelect } } do
				local processor = InputProcessor.new({
					OnAction = function() end,
					OnDevice = function() end,
					OnMove = function() end,
				})
				processor:HandleButton(opener[1], opener[2], true, 1)
				processor:HandleButton(opener[1], opener[2], false, 1.1)
				t.expect(processor:IsDown("Map")).toBe(latch ~= nil) -- latched open (held only with MapLatch = false)
				processor:HandleButton(opener[1], opener[2], true, 2)
				processor:HandleButton(opener[1], opener[2], false, 2.1)
				t.expect(processor:IsDown("Map")).toBe(false)
			end
			t.expect(touchActions().Map).toBe(true)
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
			-- wave H: + Reload (slots: the HUD's Item buttons); 2026-10-07: + Zoom; (2026-10-14, GameplayNew) + Melee, Slide
			t.expect(#TouchConfig.ButtonOrder).toBe(if GAMEPLAY_NEW then 9 else 7)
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
				if padCycleWraps(spec) then
					continue -- (2026-10-14, GameplayNew) the wheel's step: a pad cycles the other way round
				end
				if spec.SuperJumpIndex ~= nil then
					processor:HandleButton(PAD, Enum.KeyCode.ButtonSelect, true, 0) -- hold the map
				end
				if spec.Trigger ~= nil then
					processor:SetTrigger(spec.Trigger, 1, 0)
				else
					processor:HandleButton(PAD, spec.Buttons[1], true, 0)
					if spec.LongPress ~= nil then
						processor:Tick(spec.LongPress) -- (2026-10-14, GameplayNew) held long enough (Emote)
					elseif table.find(events, "+" .. spec.Name) == nil then
						processor:HandleButton(PAD, spec.Buttons[1], false, 0.1) -- (2026-10-14) a tap (Inspect)
					end
				end
				t.expect(table.find(events, "+" .. spec.Name)).never.toBeNil()
			end
		end)

		-- (2026-10-14, GameplayNew; PLAN.md D6 / D14) the new HUD's pad and key bindings
		local newCase = if GAMEPLAY_NEW then t.it else t.skip
		newCase("(GameplayNew) d-pad down: a tap inspects, a 0.3 s hold emotes, the held map picks the base", function()
			local processor, events = newProcessor()
			processor:HandleButton(PAD, Enum.KeyCode.DPadDown, true, 0)
			processor:Tick(0.2)
			t.expect(events).toEqual({}) -- not decided yet
			processor:HandleButton(PAD, Enum.KeyCode.DPadDown, false, 0.25)
			t.expect(events).toEqual({ "+Inspect", "-Inspect" })
			table.clear(events)
			processor:HandleButton(PAD, Enum.KeyCode.DPadDown, true, 1)
			processor:HandleButton(PAD, Enum.KeyCode.DPadDown, true, 1.05) -- a second binding's begin
			processor:Tick(1.29)
			t.expect(events).toEqual({})
			processor:Tick(1.31)
			t.expect(events).toEqual({ "+Emote" })
			processor:HandleButton(PAD, Enum.KeyCode.DPadDown, false, 2)
			processor:HandleButton(PAD, Enum.KeyCode.DPadDown, false, 2) -- a second binding's end
			t.expect(events).toEqual({ "+Emote", "-Emote" })
			table.clear(events)
			processor:HandleButton(PAD, Enum.KeyCode.ButtonSelect, true, 3) -- hold the map
			processor:HandleButton(PAD, Enum.KeyCode.DPadDown, true, 3)
			t.expect(events).toEqual({ "+Map", "+SuperJump0" }) -- at once: neither Inspect nor Emote is on there
			processor:HandleButton(PAD, Enum.KeyCode.DPadDown, false, 3.5)
			processor:Tick(4)
			t.expect(table.find(events, "+Emote")).toBeNil()
			-- a menu, a lost focus or a disconnect drops a pending press: no tap, no hold
			processor:HandleButton(PAD, Enum.KeyCode.ButtonSelect, false, 5)
			table.clear(events)
			processor:HandleButton(PAD, Enum.KeyCode.DPadDown, true, 6)
			processor:ReleaseAll(6.1)
			processor:Tick(7)
			processor:HandleButton(PAD, Enum.KeyCode.DPadDown, false, 7.1)
			t.expect(events).toEqual({})
		end)

		-- (2026-10-16, GameplayHUDNew D8) X is the Special; 4 is only Super Jump pin 4 (the held map), Q and Z are free
		local hudNewCase = if HUD_NEW then t.it else t.skip
		hudNewCase("(GameplayHUDNew) X and Y are the Special in gameplay and on the held map; 4 only picks pin 4, Q and Z nothing", function()
			local processor, events = newProcessor()
			processor:HandleButton(KEYBOARD, Enum.KeyCode.X, true, 0)
			processor:HandleButton(KEYBOARD, Enum.KeyCode.X, false, 0.1)
			processor:HandleButton(PAD, Enum.KeyCode.ButtonY, true, 0.2)
			processor:HandleButton(PAD, Enum.KeyCode.ButtonY, false, 0.3)
			t.expect(events).toEqual({ "+Special", "-Special", "+Special", "-Special" })
			table.clear(events)
			for index, keyCode in { Enum.KeyCode.Four, Enum.KeyCode.Q, Enum.KeyCode.Z } do
				processor:HandleButton(KEYBOARD, keyCode, true, 0.5 + index)
				processor:HandleButton(KEYBOARD, keyCode, false, 0.6 + index)
			end
			t.expect(events).toEqual({}) -- the gun row is slots 1-3: 4 picks nothing in gameplay
			t.expect(InputBindings.ResolveAll(KEYBOARD, Enum.KeyCode.X)).toEqual({ "Special" })
			t.expect(InputBindings.ResolveAll(KEYBOARD, Enum.KeyCode.Four)).toEqual({ "SuperJump4" })
			t.expect(InputBindings.ResolveAll(KEYBOARD, Enum.KeyCode.Q)).toEqual({})
			t.expect(InputBindings.ResolveAll(KEYBOARD, Enum.KeyCode.Z)).toEqual({})
			processor:HandleButton(KEYBOARD, Enum.KeyCode.M, true, 5) -- the held map
			processor:HandleButton(KEYBOARD, Enum.KeyCode.Four, true, 5.1)
			processor:HandleButton(KEYBOARD, Enum.KeyCode.Four, false, 5.2)
			processor:HandleButton(KEYBOARD, Enum.KeyCode.X, true, 5.3)
			t.expect(events).toEqual({ "+Map", "+SuperJump4", "-SuperJump4", "+Special" })
			-- G stays the grenade (pad B), F the quick melee
			table.clear(events)
			processor:HandleButton(KEYBOARD, Enum.KeyCode.M, false, 6)
			processor:HandleButton(KEYBOARD, Enum.KeyCode.X, false, 6.1)
			t.expect(InputBindings.ResolveAll(KEYBOARD, Enum.KeyCode.G)).toEqual({ "SubWeapon" })
			t.expect(InputBindings.ResolveAll(PAD, Enum.KeyCode.ButtonB)).toEqual({ "SubWeapon" })
			t.expect(InputBindings.ResolveAll(KEYBOARD, Enum.KeyCode.F)).toEqual({ "Melee" })
		end)

		local oldSpecialCase = if HUD_NEW then t.skip else newCase
		oldSpecialCase("(GameplayNew) 4 is the Special in gameplay and Super Jump pin 4 on the held map; Q and Y stay", function()
			local processor, events = newProcessor()
			processor:HandleButton(KEYBOARD, Enum.KeyCode.Four, true, 0)
			processor:HandleButton(KEYBOARD, Enum.KeyCode.Four, false, 0.1)
			processor:HandleButton(KEYBOARD, Enum.KeyCode.Q, true, 0.2)
			processor:HandleButton(KEYBOARD, Enum.KeyCode.Q, false, 0.3)
			processor:HandleButton(PAD, Enum.KeyCode.ButtonY, true, 0.4)
			processor:HandleButton(PAD, Enum.KeyCode.ButtonY, false, 0.5)
			t.expect(events).toEqual({ "+Special", "-Special", "+Special", "-Special", "+Special", "-Special" })
			table.clear(events)
			processor:HandleButton(KEYBOARD, Enum.KeyCode.M, true, 1) -- the held map
			processor:HandleButton(KEYBOARD, Enum.KeyCode.Four, true, 1.1)
			t.expect(events).toEqual({ "+Map", "+SuperJump4" })
			-- 4 still down: no Special when the map closes. (2026-10-16) Held 0.5 s: a peek, closed on the release (a tap
			-- latches the map open: InputConfig TapLatch)
			processor:HandleButton(KEYBOARD, Enum.KeyCode.M, false, 1.5)
			processor:HandleButton(KEYBOARD, Enum.KeyCode.Four, false, 1.6)
			t.expect(table.find(events, "+Special")).toBeNil()
			-- F and R3 are the quick melee's now, not the Special's
			table.clear(events)
			processor:HandleButton(KEYBOARD, Enum.KeyCode.F, true, 2)
			processor:HandleButton(PAD, Enum.KeyCode.ButtonR3, true, 2.1)
			t.expect(events).toEqual({ "+Melee" })
			t.expect(InputBindings.ResolveAll(KEYBOARD, Enum.KeyCode.F)).toEqual({ "Melee" })
			t.expect(InputBindings.ResolveAll(PAD, Enum.KeyCode.ButtonR3)).toEqual({ "Melee" })
		end)

		newCase("(GameplayNew) C / LB slide, B emotes, RB cycles; none of them on the held map or in menus", function()
			local processor, events = newProcessor()
			processor:HandleButton(KEYBOARD, Enum.KeyCode.C, true, 0)
			processor:HandleButton(PAD, Enum.KeyCode.ButtonL1, true, 0.1)
			processor:HandleButton(KEYBOARD, Enum.KeyCode.B, true, 0.2)
			processor:HandleButton(PAD, Enum.KeyCode.ButtonR1, true, 0.3)
			t.expect(events).toEqual({ "+Slide", "+Emote", "+SlotNext" })
			t.expect(InputBindings.ResolveAll(PAD, Enum.KeyCode.ButtonL1)).toEqual({ "Slide" })
			for _, spec in InputConfig.Actions do
				if spec.Name == "SlotPrevious" then
					t.expect(#spec.Buttons).toBe(0) -- the wheel up only
				end
			end
			t.expect(processor:HandleWheel(1, 1)).toBe("SlotPrevious") -- the wheel still cycles both ways
			t.expect(processor:HandleWheel(-1, 2)).toBe("SlotNext")
			for _, context in { "Map", "Menu", "Disabled" } do
				local rules = InputConfig.Contexts[context] :: any
				t.expect(rules.Emote == true or rules.Slide == true or rules.Melee == true).toBe(false)
			end
		end)

		newCase("(GameplayNew) suppressing Fire (Left Alt frees the cursor) releases it and lifting re-presses a held one", function()
			local processor, events = newProcessor()
			processor:SetTrigger("Right", 1, 0)
			t.expect(events).toEqual({ "+Fire" })
			processor:SetSuppressed("Fire", true, 1)
			t.expect(events).toEqual({ "+Fire", "-Fire" })
			t.expect(processor:IsActionEnabled("Fire")).toBe(false)
			processor:SetTrigger("Right", 0, 1.1)
			processor:SetTrigger("Right", 1, 1.2)
			t.expect(events).toEqual({ "+Fire", "-Fire" }) -- no shot while suppressed
			processor:SetSuppressed("Fire", false, 2)
			t.expect(events).toEqual({ "+Fire", "-Fire", "+Fire" })
			t.expect(processor:IsActionEnabled("Fire")).toBe(true)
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
