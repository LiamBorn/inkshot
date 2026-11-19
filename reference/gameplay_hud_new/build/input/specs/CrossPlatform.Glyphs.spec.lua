--!strict
-- Device-aware prompt glyphs: every action names a real input on keyboard/mouse, Xbox-style and
-- PlayStation-style pads and touch, derived from the live InputConfig bindings.
-- (2026-10-14, GameplayNew HUD; reference/gameplay_new_live/input) Emote B / d-pad down, Slide C / LB, Melee F / R3 (RS
-- on Xbox), the Special 4 + Q / Y alone; SlotPrevious is the wheel's alone (a pad cycles with RB, which wraps).
-- (2026-10-16, GameplayHUDNew HUD; reference/gameplay_hud_new/build/input) the Special X alone / Y (4 + Q with
-- InputConfig's HudNewInput = false).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Glyphs = require(ReplicatedStorage.Shared.Input.Glyphs)
local InputConfig = require(ReplicatedStorage.Shared.Config.InputConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

-- (2026-10-11) Super Jump targets past the d-pad (SuperJump4..SuperJump9, teammate pins 4-9) are keyboard only: the
-- held map has no free pad button for them, and the pad's map cursor (right stick + A) picks any pin.
local function keyboardOnlyTarget(action: string): boolean
	for _, spec in InputConfig.Actions do
		if spec.Name == action then
			return spec.SuperJumpIndex ~= nil and spec.Trigger == nil and #spec.Buttons == 0
		end
	end
	return false
end

-- (2026-10-14, GameplayNew) a slot cycle step with no pad input (the wheel's; RB wraps through every slot on a pad)
local function wheelOnlyStep(action: string): boolean
	for _, spec in InputConfig.Actions do
		if spec.Name == action then
			return spec.SlotDelta ~= nil and spec.Trigger == nil and #spec.Buttons == 0
		end
	end
	return false
end

local GAMEPLAY_NEW = InputConfig.GameplayNew == true
local HUD_NEW = InputConfig.HudNew == true -- (2026-10-16, GameplayHUDNew)

local function texts(list: { Glyphs.Glyph }): { string }
	local out: { string } = {}
	for _, glyph in list do
		table.insert(out, glyph.Text)
	end
	return out
end

return function(t: TestKit.Context)
	t.describe("coverage", function()
		t.it("has a named glyph for every action on every device and pad style", function()
			for _, action in Glyphs.Actions do
				for _, device in Glyphs.Devices do
					for _, style in Glyphs.Styles do
						if device == "Gamepad" and (keyboardOnlyTarget(action) or wheelOnlyStep(action)) then
							-- (2026-10-11) no pad glyph: the key caps hide (Text ""), For refuses (2026-10-14: SlotPrevious too)
							t.expect(#Glyphs.All(action, "Gamepad", style :: Glyphs.PadStyle)).toBe(0)
							t.expect(Glyphs.Text(action, "Gamepad", style :: Glyphs.PadStyle)).toBe("")
							continue
						end
						local glyph = Glyphs.For(action, device :: Glyphs.Device, style :: Glyphs.PadStyle)
						t.expect(glyph.Action).toBe(action)
						t.expect(glyph.Device).toBe(device)
						if glyph.Text == "" or glyph.Label == "" then
							t.fail(string.format("%s / %s / %s has an empty glyph", action, device, style))
						end
						if device == "Gamepad" then
							t.expect(glyph.Style).toBe(style)
							t.expect(glyph.KeyCode).never.toBeNil() -- for GetImageForKeyCode
						end
					end
				end
			end
		end)

		t.it("covers every InputConfig action plus Move, Look and the menu actions", function()
			local covered: { [string]: boolean } = {}
			for _, action in Glyphs.Actions do
				covered[action] = true
			end
			for _, spec in InputConfig.Actions do
				t.expect(covered[spec.Name]).toBe(true)
			end
			for _, action in { "Move", "Look", "Confirm", "Back" } do
				t.expect(covered[action]).toBe(true)
			end
		end)

		t.it("names only inputs that are really bound to the action in InputConfig", function()
			for _, spec in InputConfig.Actions do
				for _, glyph in Glyphs.All(spec.Name, "KeyboardMouse") do
					-- (wave H, Chat 32) the mouse wheel cycles weapon slots (InputController reads it directly)
					local wheel = glyph.InputType == Enum.UserInputType.MouseWheel and spec.SlotDelta ~= nil
					local bound = wheel
						or (glyph.KeyCode ~= nil and table.find(spec.Keys, glyph.KeyCode) ~= nil)
						or (glyph.InputType ~= nil and table.find(spec.MouseButtons, glyph.InputType) ~= nil)
					if not bound then
						t.fail(spec.Name .. ": keyboard glyph " .. glyph.Text .. " is not bound")
					end
				end
				for _, glyph in Glyphs.All(spec.Name, "Gamepad") do
					local keyCode = glyph.KeyCode :: Enum.KeyCode
					local trigger = (spec.Trigger == "Right" and keyCode == Enum.KeyCode.ButtonR2)
						or (spec.Trigger == "Left" and keyCode == Enum.KeyCode.ButtonL2)
					if not trigger and table.find(spec.Buttons, keyCode) == nil then
						t.fail(spec.Name .. ": pad glyph " .. glyph.Text .. " is not bound")
					end
				end
			end
		end)
	end)

	t.describe("keyboard / mouse", function()
		t.it("matches the INKWAVE keys (GAMEPLAY.md §6)", function()
			local expected: { [string]: string } = {
				Fire = "LMB",
				Squid = "SHIFT",
				Jump = "SPACE",
				SubWeapon = "G", -- 2026-10-07: the user moved the grenade to G (RMB zooms)
				Zoom = "RMB",
				-- (2026-10-14, GameplayNew) 4 first, Q too; F is the melee's. (2026-10-16, GameplayHUDNew) X alone
				Special = if HUD_NEW then "X" elseif GAMEPLAY_NEW then "4" else "F",
				Map = "M", -- wave H: M first (Tab is meant for the scoreboard, WAVE_H §4.8)
				SuperJump1 = "1",
				SuperJump4 = "4",
				SuperJump9 = "9", -- (2026-10-11) every teammate pin 1-9 has its number key
				SuperJump0 = "0", -- (2026-10-11) the base (it was SuperJump4 on 4)
				Move = "WASD",
				Look = "MOUSE",
				Confirm = "ENTER",
				Back = "BACKSPACE",
			}
			if GAMEPLAY_NEW then -- (2026-10-14) the new HUD's keys
				expected.Emote = "B"
				expected.Slide = "C"
				expected.Melee = "F"
			end
			for action, text in expected do
				t.expect(Glyphs.Text(action, "KeyboardMouse")).toBe(text)
			end
			t.expect(texts(Glyphs.All("SubWeapon", "KeyboardMouse"))).toEqual({ "G" })
			t.expect(texts(Glyphs.All("Zoom", "KeyboardMouse"))).toEqual({ "RMB" })
			t.expect(texts(Glyphs.All("Special", "KeyboardMouse"))).toEqual(
				if HUD_NEW then { "X" } elseif GAMEPLAY_NEW then { "4", "Q" } else { "F", "Q" }
			)
		end)
	end)

	t.describe("gamepad", function()
		t.it("uses Xbox names by default", function()
			local expected: { [string]: string } = {
				Fire = "RT",
				Squid = "LT",
				Jump = "A",
				SubWeapon = "B", -- wave H (Chat 32): RB cycles weapon slots
				Zoom = "LS", -- 2026-10-07: a left-stick click toggles the zoom
				Special = "Y",
				Map = "VIEW",
				SuperJump1 = "LEFT",
				SuperJump2 = "UP",
				SuperJump0 = "DOWN", -- (2026-10-11) the base
				Move = "LS",
				Look = "RS",
				Confirm = "A",
				Back = "B",
			}
			if GAMEPLAY_NEW then -- (2026-10-14) the new HUD's pad buttons (d-pad down held = Emote, tapped = Inspect)
				expected.Emote = "DOWN"
				expected.Slide = "LB"
				expected.Melee = "RS"
			end
			for action, text in expected do
				t.expect(Glyphs.Text(action, "Gamepad")).toBe(text)
				t.expect(Glyphs.Text(action, "Gamepad", "Xbox")).toBe(text)
			end
			-- (2026-10-14, GameplayNew) R3 is the melee's now
			t.expect(texts(Glyphs.All("Special", "Gamepad"))).toEqual(if GAMEPLAY_NEW then { "Y" } else { "Y", "RS" })
			t.expect(Glyphs.For("SuperJump3", "Gamepad").Symbol).toBe("→")
			t.expect(Glyphs.For("Fire", "Gamepad").KeyCode).toBe(Enum.KeyCode.ButtonR2)
			t.expect(Glyphs.For("Jump", "Gamepad").Kind).toBe("Face")
		end)

		t.it("uses PlayStation names and shapes for PlayStation pads", function()
			local expected: { [string]: string } = {
				Fire = "R2",
				Squid = "L2",
				Jump = "CROSS",
				SubWeapon = "CIRCLE", -- wave H (Chat 32): R1 cycles weapon slots
				Zoom = "L3",
				Special = "TRIANGLE",
				Map = "TOUCHPAD",
				Confirm = "CROSS",
				Back = "CIRCLE",
			}
			if GAMEPLAY_NEW then -- (2026-10-14) the new HUD's pad buttons
				expected.Emote = "DOWN"
				expected.Slide = "L1"
				expected.Melee = "R3"
			end
			for action, text in expected do
				t.expect(Glyphs.Text(action, "Gamepad", "PlayStation")).toBe(text)
			end
			t.expect(Glyphs.For("Jump", "Gamepad", "PlayStation").Symbol).toBe("✕")
			t.expect(Glyphs.For("Special", "Gamepad", "PlayStation").Symbol).toBe("△")
			t.expect(texts(Glyphs.All("Special", "Gamepad", "PlayStation"))).toEqual(if GAMEPLAY_NEW then { "TRIANGLE" } else { "TRIANGLE", "R3" })
			t.expect(Glyphs.For("Back", "Gamepad", "PlayStation").Label).toBe("Circle button")
		end)
	end)

	t.describe("touch", function()
		t.it("names the on-screen controls", function()
			local expected: { [string]: string } = {
				Fire = "FIRE",
				Squid = "SQUID",
				Jump = "JUMP",
				SubWeapon = "BOMB",
				Zoom = "ZOOM",
				Special = "SPECIAL",
				Map = "MAP",
				Move = "STICK",
				Look = "DRAG",
				SuperJump2 = "PIN",
			}
			if GAMEPLAY_NEW then -- (2026-10-14) MobileController's EMOTE, SLIDE and MELEE
				expected.Emote = "EMOTE"
				expected.Slide = "SLIDE"
				expected.Melee = "MELEE"
			end
			for action, text in expected do
				t.expect(Glyphs.Text(action, "Touch")).toBe(text)
			end
			t.expect(Glyphs.For("Fire", "Touch").Kind).toBe("Touch")
		end)
	end)

	t.describe("pad style detection", function()
		t.it("reads UserInputService:GetStringForKeyCode answers", function()
			t.expect(Glyphs.DetectPadStyle(nil)).toBe("Xbox")
			t.expect(Glyphs.DetectPadStyle(function(_keyCode: Enum.KeyCode): string
				return "ButtonCross"
			end)).toBe("PlayStation")
			t.expect(Glyphs.DetectPadStyle(function(keyCode: Enum.KeyCode): string
				return if keyCode == Enum.KeyCode.ButtonA then "" else "ButtonTouchpad"
			end)).toBe("PlayStation")
			t.expect(Glyphs.DetectPadStyle(function(_keyCode: Enum.KeyCode): string
				return "ButtonA"
			end)).toBe("Xbox")
			t.expect(Glyphs.DetectPadStyle(function(_keyCode: Enum.KeyCode): string
				error("no pad")
			end)).toBe("Xbox")
		end)

		t.it("does not trust names that could be raw KeyCode names", function()
			t.expect(Glyphs.StyleFromKeyString("ButtonL1")).toBeNil()
			t.expect(Glyphs.StyleFromKeyString("ButtonR2")).toBeNil()
			t.expect(Glyphs.StyleFromKeyString("ButtonTriangle")).toBe("PlayStation")
			t.expect(Glyphs.StyleFromKeyString("ButtonRB")).toBe("Xbox")
			t.expect(Glyphs.StyleFromKeyString(nil)).toBeNil()
		end)
	end)

	t.describe("ForKeyCode and validation", function()
		t.it("names any key or pad input", function()
			t.expect((Glyphs.ForKeyCode(Enum.KeyCode.ButtonA) :: Glyphs.Glyph).Text).toBe("A")
			t.expect((Glyphs.ForKeyCode(Enum.KeyCode.ButtonA, "PlayStation") :: Glyphs.Glyph).Text).toBe("CROSS")
			t.expect((Glyphs.ForKeyCode(Enum.KeyCode.LeftShift) :: Glyphs.Glyph).Text).toBe("SHIFT")
			t.expect((Glyphs.ForKeyCode(Enum.KeyCode.G) :: Glyphs.Glyph).Text).toBe("G")
			t.expect(Glyphs.ForKeyCode(Enum.KeyCode.Unknown)).toBeNil()
		end)

		t.it("errors on unknown actions, devices, styles and arguments", function()
			t.expect(function()
				Glyphs.For("Dance", "Gamepad")
			end).toThrow("unknown action")
			t.expect(function()
				Glyphs.For("Fire", "Joystick" :: any)
			end).toThrow("unknown device")
			t.expect(function()
				Glyphs.For("Fire", "Gamepad", "Switch" :: any)
			end).toThrow("unknown pad style")
			t.expect(function()
				Glyphs.ForKeyCode("A" :: any)
			end).toThrow("Enum.KeyCode")
		end)
	end)
end
