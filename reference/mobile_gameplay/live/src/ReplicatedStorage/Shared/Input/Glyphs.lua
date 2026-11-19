--!strict
--[[
	Glyphs — device-aware prompt glyphs for every input action, so prompts, key caps and help screens
	name the right input on keyboard/mouse, Xbox-style pads, PlayStation-style pads and touch.

	Keyboard/mouse and gamepad glyphs are derived from the live bindings in Config/InputConfig (the
	first key, then mouse button, is primary; for pads the analog trigger, then the buttons), so a
	rebinding there changes every prompt. Touch glyphs name the on-screen control (MobileController).
	Menu actions (Confirm, Back) follow Roblox GUI selection (pad A / B).

	Glyph fields
		Text     short ASCII key-cap text: "F", "SHIFT", "LMB", "RT", "R2", "A", "CROSS", "FIRE"
		Symbol   the unicode form when one exists (PlayStation shapes, d-pad arrows); the UI decides
		         whether its font renders it, else it shows Text
		Label    long name for settings / help ("Left Shift", "Right Trigger", "Cross button")
		KeyCode  the Enum.KeyCode behind a key / pad glyph: pass it to
		         UserInputService:GetImageForKeyCode for the platform's own button art
		Color    face-button colour hint (Xbox A green, PlayStation Cross blue, ...)

	API
		Glyphs.For(action, device, style?): Glyph          primary glyph (style defaults to "Xbox")
		Glyphs.All(action, device, style?): { Glyph }      every bound input, primary first
		Glyphs.Text(action, device, style?): string        For(...).Text
		Glyphs.ForKeyCode(keyCode, style?): Glyph?          any key / mouse-less pad input (Action = "")
		Glyphs.StyleFromKeyString(text): PadStyle?          "ButtonCross" -> "PlayStation", "ButtonA" -> "Xbox"
		Glyphs.DetectPadStyle(getString?): PadStyle         pass UserInputService:GetStringForKeyCode on
		                                                    the client; nil / unknown -> "Xbox"
		Glyphs.Actions, Glyphs.Devices, Glyphs.Styles       what is covered
	Pure: no services are touched; the client passes UserInputService functions in.
	(2026-10-15, key rebinding; reference/settings_inkshot/build/rebind/CHANGES.md) Keyboard / mouse glyphs follow the
	keys in force: an action rebound in Shared/Input/KeyBinds lists its keys in KeyBinds' order (main, then spare);
	the others keep InputConfig's (so nothing changes until something is rebound).
	Owner: Chat 23.
]]

local InputConfig = require(script.Parent.Parent.Config.InputConfig)
local KeyBinds = require(script.Parent.KeyBinds) -- (2026-10-15, key rebinding)

export type Device = "KeyboardMouse" | "Gamepad" | "Touch"
export type PadStyle = "Xbox" | "PlayStation"
export type GlyphKind = "Key" | "Mouse" | "Face" | "Shoulder" | "Trigger" | "Stick" | "DPad" | "System" | "Touch"

export type Glyph = {
	Action: string,
	Device: Device,
	Style: PadStyle?,
	Kind: GlyphKind,
	Text: string,
	Symbol: string?,
	Label: string,
	KeyCode: Enum.KeyCode?,
	InputType: Enum.UserInputType?,
	Color: Color3?,
}

type PadInfo = { Kind: GlyphKind, Text: string, Symbol: string?, Label: string, Color: Color3? }
type KeyInfo = { Text: string, Label: string, Symbol: string? }

local Glyphs = {}

Glyphs.Devices = table.freeze({ "KeyboardMouse", "Gamepad", "Touch" } :: { Device })
Glyphs.Styles = table.freeze({ "Xbox", "PlayStation" } :: { PadStyle })

local DEFAULT_STYLE: PadStyle = "Xbox"

-- Pad buttons per style. Colours are the conventional face-button hues (hints only).
local function pad(kind: GlyphKind, text: string, label: string, symbol: string?, color: Color3?): PadInfo
	return { Kind = kind, Text = text, Label = label, Symbol = symbol, Color = color }
end

local XBOX: { [Enum.KeyCode]: PadInfo } = {
	[Enum.KeyCode.ButtonA] = pad("Face", "A", "A button", nil, Color3.fromRGB(96, 184, 52)),
	[Enum.KeyCode.ButtonB] = pad("Face", "B", "B button", nil, Color3.fromRGB(226, 60, 50)),
	[Enum.KeyCode.ButtonX] = pad("Face", "X", "X button", nil, Color3.fromRGB(46, 128, 230)),
	[Enum.KeyCode.ButtonY] = pad("Face", "Y", "Y button", nil, Color3.fromRGB(246, 196, 40)),
	[Enum.KeyCode.ButtonL1] = pad("Shoulder", "LB", "Left Bumper"),
	[Enum.KeyCode.ButtonR1] = pad("Shoulder", "RB", "Right Bumper"),
	[Enum.KeyCode.ButtonL2] = pad("Trigger", "LT", "Left Trigger"),
	[Enum.KeyCode.ButtonR2] = pad("Trigger", "RT", "Right Trigger"),
	[Enum.KeyCode.ButtonL3] = pad("Stick", "LS", "Left Stick (press)"),
	[Enum.KeyCode.ButtonR3] = pad("Stick", "RS", "Right Stick (press)"),
	[Enum.KeyCode.Thumbstick1] = pad("Stick", "LS", "Left Stick"),
	[Enum.KeyCode.Thumbstick2] = pad("Stick", "RS", "Right Stick"),
	[Enum.KeyCode.ButtonSelect] = pad("System", "VIEW", "View button"),
	[Enum.KeyCode.ButtonStart] = pad("System", "MENU", "Menu button"),
	[Enum.KeyCode.DPadLeft] = pad("DPad", "LEFT", "D-pad Left", "←"),
	[Enum.KeyCode.DPadUp] = pad("DPad", "UP", "D-pad Up", "↑"),
	[Enum.KeyCode.DPadRight] = pad("DPad", "RIGHT", "D-pad Right", "→"),
	[Enum.KeyCode.DPadDown] = pad("DPad", "DOWN", "D-pad Down", "↓"),
}

local PLAYSTATION: { [Enum.KeyCode]: PadInfo } = {
	[Enum.KeyCode.ButtonA] = pad("Face", "CROSS", "Cross button", "✕", Color3.fromRGB(124, 150, 230)),
	[Enum.KeyCode.ButtonB] = pad("Face", "CIRCLE", "Circle button", "○", Color3.fromRGB(236, 90, 90)),
	[Enum.KeyCode.ButtonX] = pad("Face", "SQUARE", "Square button", "□", Color3.fromRGB(226, 130, 200)),
	[Enum.KeyCode.ButtonY] = pad("Face", "TRIANGLE", "Triangle button", "△", Color3.fromRGB(64, 200, 170)),
	[Enum.KeyCode.ButtonL1] = pad("Shoulder", "L1", "L1 button"),
	[Enum.KeyCode.ButtonR1] = pad("Shoulder", "R1", "R1 button"),
	[Enum.KeyCode.ButtonL2] = pad("Trigger", "L2", "L2 trigger"),
	[Enum.KeyCode.ButtonR2] = pad("Trigger", "R2", "R2 trigger"),
	[Enum.KeyCode.ButtonL3] = pad("Stick", "L3", "L3 (left stick press)"),
	[Enum.KeyCode.ButtonR3] = pad("Stick", "R3", "R3 (right stick press)"),
	[Enum.KeyCode.Thumbstick1] = pad("Stick", "LS", "Left stick"),
	[Enum.KeyCode.Thumbstick2] = pad("Stick", "RS", "Right stick"),
	-- Roblox reports the PlayStation touch pad press as ButtonSelect (Create/Share is reserved).
	[Enum.KeyCode.ButtonSelect] = pad("System", "TOUCHPAD", "Touch pad button"),
	[Enum.KeyCode.ButtonStart] = pad("System", "OPTIONS", "Options button"),
	[Enum.KeyCode.DPadLeft] = pad("DPad", "LEFT", "Left button", "←"),
	[Enum.KeyCode.DPadUp] = pad("DPad", "UP", "Up button", "↑"),
	[Enum.KeyCode.DPadRight] = pad("DPad", "RIGHT", "Right button", "→"),
	[Enum.KeyCode.DPadDown] = pad("DPad", "DOWN", "Down button", "↓"),
}

local PAD: { [PadStyle]: { [Enum.KeyCode]: PadInfo } } = {
	Xbox = XBOX,
	PlayStation = PLAYSTATION,
}

-- UserInputService:GetStringForKeyCode results that identify the connected pad family. Only names
-- that cannot be a raw KeyCode name are listed (ButtonL1 / ButtonR2 ... are ambiguous).
local STYLE_BY_STRING: { [string]: PadStyle } = {
	ButtonA = "Xbox",
	ButtonB = "Xbox",
	ButtonX = "Xbox",
	ButtonY = "Xbox",
	ButtonLB = "Xbox",
	ButtonRB = "Xbox",
	ButtonLT = "Xbox",
	ButtonRT = "Xbox",
	ButtonLS = "Xbox",
	ButtonRS = "Xbox",
	ButtonView = "Xbox",
	ButtonMenu = "Xbox",
	ButtonCross = "PlayStation",
	ButtonCircle = "PlayStation",
	ButtonSquare = "PlayStation",
	ButtonTriangle = "PlayStation",
	ButtonOptions = "PlayStation",
	ButtonTouchpad = "PlayStation",
	ButtonShare = "PlayStation",
	ButtonCreate = "PlayStation",
}

-- Keyboard names that differ from the KeyCode name.
local KEYS: { [Enum.KeyCode]: KeyInfo } = {
	[Enum.KeyCode.LeftShift] = { Text = "SHIFT", Label = "Left Shift" },
	[Enum.KeyCode.RightShift] = { Text = "SHIFT", Label = "Right Shift" },
	[Enum.KeyCode.LeftControl] = { Text = "CTRL", Label = "Left Ctrl" },
	[Enum.KeyCode.RightControl] = { Text = "CTRL", Label = "Right Ctrl" },
	[Enum.KeyCode.LeftAlt] = { Text = "ALT", Label = "Left Alt" },
	[Enum.KeyCode.RightAlt] = { Text = "ALT", Label = "Right Alt" },
	[Enum.KeyCode.Space] = { Text = "SPACE", Label = "Space" },
	[Enum.KeyCode.Tab] = { Text = "TAB", Label = "Tab" },
	[Enum.KeyCode.Return] = { Text = "ENTER", Label = "Enter" },
	[Enum.KeyCode.Backspace] = { Text = "BACKSPACE", Label = "Backspace" },
	[Enum.KeyCode.Escape] = { Text = "ESC", Label = "Escape" },
	[Enum.KeyCode.CapsLock] = { Text = "CAPS", Label = "Caps Lock" },
	[Enum.KeyCode.Up] = { Text = "UP", Symbol = "↑", Label = "Up Arrow" },
	[Enum.KeyCode.Down] = { Text = "DOWN", Symbol = "↓", Label = "Down Arrow" },
	[Enum.KeyCode.Left] = { Text = "LEFT", Symbol = "←", Label = "Left Arrow" },
	[Enum.KeyCode.Right] = { Text = "RIGHT", Symbol = "→", Label = "Right Arrow" },
	[Enum.KeyCode.Zero] = { Text = "0", Label = "0" },
	[Enum.KeyCode.One] = { Text = "1", Label = "1" },
	[Enum.KeyCode.Two] = { Text = "2", Label = "2" },
	[Enum.KeyCode.Three] = { Text = "3", Label = "3" },
	[Enum.KeyCode.Four] = { Text = "4", Label = "4" },
	[Enum.KeyCode.Five] = { Text = "5", Label = "5" },
	[Enum.KeyCode.Six] = { Text = "6", Label = "6" },
	[Enum.KeyCode.Seven] = { Text = "7", Label = "7" },
	[Enum.KeyCode.Eight] = { Text = "8", Label = "8" },
	[Enum.KeyCode.Nine] = { Text = "9", Label = "9" },
}

local MOUSE: { [Enum.UserInputType]: KeyInfo } = {
	[Enum.UserInputType.MouseButton1] = { Text = "LMB", Label = "Left Mouse Button" },
	[Enum.UserInputType.MouseButton2] = { Text = "RMB", Label = "Right Mouse Button" },
	[Enum.UserInputType.MouseButton3] = { Text = "MMB", Label = "Middle Mouse Button" },
	[Enum.UserInputType.MouseWheel] = { Text = "WHEEL", Label = "Mouse Wheel" }, -- wave H: slot cycling
}

-- On-screen touch controls (MobileController) and touch gestures.
local TOUCH: { [string]: KeyInfo } = {
	Move = { Text = "STICK", Label = "Move stick (left side)" },
	Look = { Text = "DRAG", Label = "Drag on the right side" },
	Fire = { Text = "FIRE", Label = "Fire button" },
	Squid = { Text = "SQUID", Label = "Squid button" },
	Jump = { Text = "JUMP", Label = "Jump button" },
	SubWeapon = { Text = "BOMB", Label = "Bomb button (hold to aim, release to throw)" },
	Special = { Text = "SPECIAL", Label = "Special button" },
	Map = { Text = "MAP", Label = "Tap the minimap" },
	Confirm = { Text = "TAP", Label = "Tap" },
	Back = { Text = "BACK", Label = "Back button" },
	-- Wave H (Chat 32): the HUD's tappable weapon slot items (Chat 34's GameplayHUDScreen) and the
	-- Reload button (MobileController).
	Slot1 = { Text = "1", Label = "Tap weapon slot 1 on the HUD" },
	Slot2 = { Text = "2", Label = "Tap weapon slot 2 on the HUD" },
	Slot3 = { Text = "3", Label = "Tap weapon slot 3 on the HUD" },
	SlotNext = { Text = "SLOTS", Label = "Tap a weapon slot on the HUD" },
	SlotPrevious = { Text = "SLOTS", Label = "Tap a weapon slot on the HUD" },
	Reload = { Text = "RELOAD", Label = "Reload button" },
	-- (2026-10-07) aim down the sights (MobileController's ZOOM button; a tap toggles it)
	Zoom = { Text = "ZOOM", Label = "Zoom button (tap to zoom in, tap again to zoom out)" },
	-- (2026-10-10, gun inspect) the gun inspect (MobileController's INSPECT button after the SETTINGS gear)
	Inspect = { Text = "INSPECT", Label = "Inspect button (next to the settings gear)" },
	-- (2026-10-14, GameplayNew HUD) MobileController's EMOTE (under the map card), MELEE and SLIDE (right cluster)
	Emote = { Text = "EMOTE", Label = "Emote button (under the map card)" },
	Slide = { Text = "SLIDE", Label = "Slide button" },
	Melee = { Text = "MELEE", Label = "Quick melee button" },
}
local TOUCH_SUPER_JUMP: KeyInfo = { Text = "PIN", Label = "Tap a teammate pin on the map" }

-- Menu navigation actions (Roblox GUI selection): not in InputConfig.
local MENU_KEYS: { [string]: { Enum.KeyCode } } = {
	Confirm = { Enum.KeyCode.Return },
	Back = { Enum.KeyCode.Backspace },
}
local MENU_BUTTONS: { [string]: { Enum.KeyCode } } = {
	Confirm = { Enum.KeyCode.ButtonA },
	Back = { Enum.KeyCode.ButtonB },
}

local TRIGGER_KEYCODE: { [string]: Enum.KeyCode } = {
	Left = Enum.KeyCode.ButtonL2,
	Right = Enum.KeyCode.ButtonR2,
}

-- Per action: the keyboard/mouse inputs and pad KeyCodes, primary first.
type Binding = { Keys: { Enum.KeyCode }, Mouse: { Enum.UserInputType }, Pad: { Enum.KeyCode } }

local bindings: { [string]: Binding } = {}
local actions: { string } = { "Move", "Look" }

for _, spec in InputConfig.Actions do
	local pad: { Enum.KeyCode } = {}
	local trigger = spec.Trigger
	if trigger ~= nil then
		table.insert(pad, TRIGGER_KEYCODE[trigger])
	end
	for _, button in spec.Buttons do
		table.insert(pad, button)
	end
	local mouse = table.clone(spec.MouseButtons)
	-- Wave H (Chat 32): the mouse wheel cycles weapon slots (InputController, not a bound button).
	if spec.SlotDelta ~= nil and InputConfig.Mouse.WheelCyclesSlots then
		table.insert(mouse, Enum.UserInputType.MouseWheel)
	end
	bindings[spec.Name] = { Keys = table.clone(spec.Keys), Mouse = mouse, Pad = pad }
	table.insert(actions, spec.Name)
end
for _, name in { "Confirm", "Back" } do
	bindings[name] = { Keys = MENU_KEYS[name], Mouse = {}, Pad = MENU_BUTTONS[name] }
	table.insert(actions, name)
end

Glyphs.Actions = table.freeze(table.clone(actions))

local function isDevice(value: any): boolean
	return value == "KeyboardMouse" or value == "Gamepad" or value == "Touch"
end

local function resolveStyle(style: any): PadStyle
	if style == nil then
		return DEFAULT_STYLE
	elseif style == "Xbox" or style == "PlayStation" then
		return style
	end
	error(string.format("Glyphs: unknown pad style %s", tostring(style)), 3)
end

local function keyGlyph(action: string, keyCode: Enum.KeyCode): Glyph
	local info = KEYS[keyCode]
	local text = if info ~= nil then info.Text else string.upper(keyCode.Name)
	return {
		Action = action,
		Device = "KeyboardMouse",
		Style = nil,
		Kind = "Key",
		Text = text,
		Symbol = if info ~= nil then info.Symbol else nil,
		Label = if info ~= nil then info.Label else keyCode.Name,
		KeyCode = keyCode,
		InputType = Enum.UserInputType.Keyboard,
		Color = nil,
	}
end

local function mouseGlyph(action: string, inputType: Enum.UserInputType): Glyph
	local info = MOUSE[inputType]
	return {
		Action = action,
		Device = "KeyboardMouse",
		Style = nil,
		Kind = "Mouse",
		Text = if info ~= nil then info.Text else string.upper(inputType.Name),
		Symbol = nil,
		Label = if info ~= nil then info.Label else inputType.Name,
		KeyCode = nil,
		InputType = inputType,
		Color = nil,
	}
end

local function padGlyph(action: string, keyCode: Enum.KeyCode, style: PadStyle): Glyph?
	local info = PAD[style][keyCode]
	if info == nil then
		return nil
	end
	return {
		Action = action,
		Device = "Gamepad",
		Style = style,
		Kind = info.Kind,
		Text = info.Text,
		Symbol = info.Symbol,
		Label = info.Label,
		KeyCode = keyCode,
		InputType = Enum.UserInputType.Gamepad1,
		Color = info.Color,
	}
end

local function touchGlyph(action: string, info: KeyInfo): Glyph
	return {
		Action = action,
		Device = "Touch",
		Style = nil,
		Kind = "Touch",
		Text = info.Text,
		Symbol = nil,
		Label = info.Label,
		KeyCode = nil,
		InputType = Enum.UserInputType.Touch,
		Color = nil,
	}
end

local function keyboardList(action: string): { Glyph }
	if action == "Move" then
		return {
			{
				Action = action,
				Device = "KeyboardMouse",
				Style = nil,
				Kind = "Key",
				Text = "WASD",
				Symbol = nil,
				Label = "W A S D / arrow keys",
				KeyCode = Enum.KeyCode.W,
				InputType = Enum.UserInputType.Keyboard,
				Color = nil,
			},
		}
	elseif action == "Look" then
		return {
			{
				Action = action,
				Device = "KeyboardMouse",
				Style = nil,
				Kind = "Mouse",
				Text = "MOUSE",
				Symbol = nil,
				Label = "Mouse",
				KeyCode = nil,
				InputType = Enum.UserInputType.MouseMovement,
				Color = nil,
			},
		}
	end
	local binding = bindings[action]
	local list: { Glyph } = {}
	-- (2026-10-15, key rebinding) a rebound action: its keys in force, main first
	local rebound = KeyBinds.GlyphInputs(action)
	if rebound ~= nil then
		for _, input in rebound do
			if input.EnumType == Enum.KeyCode then
				table.insert(list, keyGlyph(action, input :: any))
			else
				table.insert(list, mouseGlyph(action, input :: any))
			end
		end
		return list
	end
	for _, keyCode in binding.Keys do
		table.insert(list, keyGlyph(action, keyCode))
	end
	for _, inputType in binding.Mouse do
		table.insert(list, mouseGlyph(action, inputType))
	end
	return list
end

local function padList(action: string, style: PadStyle): { Glyph }
	local keyCodes: { Enum.KeyCode }
	if action == "Move" then
		keyCodes = { Enum.KeyCode.Thumbstick1 }
	elseif action == "Look" then
		keyCodes = { Enum.KeyCode.Thumbstick2 }
	else
		keyCodes = bindings[action].Pad
	end
	local list: { Glyph } = {}
	for _, keyCode in keyCodes do
		local glyph = padGlyph(action, keyCode, style)
		if glyph ~= nil then
			table.insert(list, glyph)
		end
	end
	return list
end

local function touchList(action: string): { Glyph }
	local info = TOUCH[action]
	if info == nil and string.sub(action, 1, 9) == "SuperJump" then
		info = TOUCH_SUPER_JUMP
	end
	if info == nil then
		return {}
	end
	return { touchGlyph(action, info) }
end

local function checkAction(action: any, method: string)
	if type(action) ~= "string" or (bindings[action] == nil and action ~= "Move" and action ~= "Look") then
		error(string.format("Glyphs.%s: unknown action %s", method, tostring(action)), 3)
	end
end

-- Every glyph bound to `action` on `device`, primary first (empty when the device has none).
function Glyphs.All(action: string, device: Device, style: PadStyle?): { Glyph }
	checkAction(action, "All")
	if not isDevice(device) then
		error(string.format("Glyphs.All: unknown device %s", tostring(device)), 2)
	end
	if device == "KeyboardMouse" then
		return keyboardList(action)
	elseif device == "Gamepad" then
		return padList(action, resolveStyle(style))
	end
	return touchList(action)
end

-- The primary glyph of `action` on `device`. Errors when the device has no binding for it.
function Glyphs.For(action: string, device: Device, style: PadStyle?): Glyph
	checkAction(action, "For")
	if not isDevice(device) then
		error(string.format("Glyphs.For: unknown device %s", tostring(device)), 2)
	end
	local list = Glyphs.All(action, device, style)
	local first = list[1]
	if first == nil then
		error(string.format("Glyphs.For: %s has no %s binding", action, device), 2)
	end
	return first
end

-- The primary key-cap text of `action` on `device` ("" when there is none).
function Glyphs.Text(action: string, device: Device, style: PadStyle?): string
	checkAction(action, "Text")
	local first = Glyphs.All(action, device, style)[1]
	return if first ~= nil then first.Text else ""
end

-- A glyph for any keyboard key or pad input (Action = ""), e.g. for rebinding screens.
function Glyphs.ForKeyCode(keyCode: Enum.KeyCode, style: PadStyle?): Glyph?
	if typeof(keyCode) ~= "EnumItem" or keyCode.EnumType ~= Enum.KeyCode then
		error(string.format("Glyphs.ForKeyCode: expected an Enum.KeyCode (got %s)", tostring(keyCode)), 2)
	end
	local pad = padGlyph("", keyCode, resolveStyle(style))
	if pad ~= nil then
		return pad
	end
	if keyCode == Enum.KeyCode.Unknown then
		return nil
	end
	return keyGlyph("", keyCode)
end

-- The pad family for a UserInputService:GetStringForKeyCode result ("ButtonCross" -> PlayStation).
function Glyphs.StyleFromKeyString(text: string?): PadStyle?
	if type(text) ~= "string" then
		return nil
	end
	return STYLE_BY_STRING[text]
end

--[[
	The connected pad family. `getString` is UserInputService:GetStringForKeyCode (bound by the
	caller: `function(k) return UserInputService:GetStringForKeyCode(k) end`); Roblox answers with the
	platform's own button names. Unknown answers and errors fall back to Xbox.
]]
function Glyphs.DetectPadStyle(getString: ((Enum.KeyCode) -> string)?): PadStyle
	if getString == nil then
		return DEFAULT_STYLE
	end
	for _, keyCode in { Enum.KeyCode.ButtonA, Enum.KeyCode.ButtonSelect } do
		local ok, text = pcall(getString, keyCode)
		if ok then
			local style = Glyphs.StyleFromKeyString(text)
			if style ~= nil then
				return style :: PadStyle
			end
		end
	end
	return DEFAULT_STYLE
end

return table.freeze(Glyphs)
