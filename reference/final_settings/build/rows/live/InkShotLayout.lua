--!strict
--[[
	InkShotLayout — what the InkShot SETTINGS panel lists (Figma InkShotSettings1-4 → "InkShotSettings Build" 939:146;
	2026-10-15 user request "Now Build this with your recommendations"; plan reference/settings_inkshot/PLAN.md).
	Four tabs (GENERAL / CROSSHAIR / CONTROLS / CREDITS), their section headers and rows, each row's label, the info
	panel's title and description, and how its number is shown. Ranges, steps and defaults are never duplicated:
	a setting row reads Min / Max / Step / Default from SettingsLayout (SettingsConfig), so every screen and the
	server clamp the same way. CONTROLS rows come from Shared.Input.KeyBinds when the rebinding module exists
	(FALLBACK_BINDS otherwise, read-only).
	Owner: InkShot Settings build (2026-10-15; reference/settings_inkshot/build/coordinator/CHANGES.md).
]]

export type Display = "Number" | "Percent" | "Decimal"

export type Item = {
	Kind: "Header" | "Setting" | "Bind" | "Credit" | "Notice",
	Label: string,
	Key: string?, -- Setting: the SettingsConfig field
	DeviceKeys: { [string]: string }?, -- Setting: a field per input device (Camera Sensitivity)
	Title: string?, -- info panel header
	Info: string?, -- info panel description
	Display: Display?, -- Setting sliders: how the number is shown
	OnValue: any?, -- Toggle rows whose field is not a boolean (Camera View: ON = "Third")
	OffValue: any?,
	OptionLabels: { string }?, -- Choice rows: the pill texts, in SettingsConfig value order
	Devices: { string }?, -- shown only on these input devices (nil = every device)
	Action: string?, -- Bind: the KeyBinds action id
	Default: { string? }?, -- Bind: default keys (fallback list only)
	Role: string?, -- Credit: right-hand text
}

export type Tab = { Id: string, Label: string, Items: { Item } }

local function header(label: string): Item
	return { Kind = "Header", Label = label }
end

local function setting(key: string, label: string, title: string, info: string, extra: { [string]: any }?): Item
	local item: { [string]: any } = { Kind = "Setting", Key = key, Label = label, Title = title, Info = info }
	if extra ~= nil then
		for k, v in extra do
			item[k] = v
		end
	end
	return item :: any
end

local function credit(name: string, role: string): Item
	return { Kind = "Credit", Label = name, Role = role }
end

local InkShotLayout = {}

InkShotLayout.BindTip = "\n\nClick a box, then press a key or mouse button. Esc cancels. Backspace clears the second box."

-- CONTROLS without the rebinding module: today's keys, shown read-only.
InkShotLayout.FALLBACK_BINDS = {
	{ Group = "COMBAT", Action = "Fire", Label = "Shoot", Default = { "MouseButton1" }, Hint = "Fire your weapon. Hold to keep firing." },
	{ Group = "COMBAT", Action = "Zoom", Label = "Aim", Default = { "MouseButton2" }, Hint = "Zoom in with your gun (aim down sights)." },
	{ Group = "COMBAT", Action = "Reload", Label = "Reload", Default = { "R" }, Hint = "Refill your ink now instead of waiting." },
	{ Group = "COMBAT", Action = "Melee", Label = "Melee", Default = { "F" }, Hint = "Quick melee swing." },
	{ Group = "COMBAT", Action = "SubWeapon", Label = "Grenade", Default = { "G" }, Hint = "Throw a grenade (costs half your ink)." },
	{ Group = "COMBAT", Action = "Inspect", Label = "Inspect", Default = { "V" }, Hint = "Look over the gun in your hands." },
	{ Group = "MOVEMENT", Action = "Squid", Label = "Squid Form", Default = { "LeftShift", "RightShift" }, Hint = "Hold to turn into a squid and swim through your ink." },
	{ Group = "MOVEMENT", Action = "Jump", Label = "Jump", Default = { "Space" }, Hint = "Jump." },
	{ Group = "MOVEMENT", Action = "Slide", Label = "Crouch / Slide", Default = { "C", "LeftControl" }, Hint = "Slide while running." },
	{ Group = "EQUIPMENT", Action = "Slot1", Label = "Primary", Default = { "One" }, Hint = "Switch to your primary weapon." },
	{ Group = "EQUIPMENT", Action = "Slot2", Label = "Secondary", Default = { "Two" }, Hint = "Switch to your secondary weapon." },
	{ Group = "EQUIPMENT", Action = "Slot3", Label = "Utility", Default = { "Three" }, Hint = "Switch to your utility." },
	{ Group = "EQUIPMENT", Action = "Special", Label = "Special", Default = { "Four", "Q" }, Hint = "Use your Special when its gauge is full." },
	{ Group = "INTERFACE", Action = "Emote", Label = "Emote", Default = { "B" }, Hint = "Open the emote wheel." },
	-- (2026-10-16, Teleporting D2) a tap opens the map and it stays, a hold peeks
	{ Group = "INTERFACE", Action = "Map", Label = "Map", Default = { "M" }, Hint = "Tap to open the map, hold to peek." },
	{ Group = "INTERFACE", Action = "Leaderboard", Label = "Score-Board", Default = { "Tab" }, Hint = "Hold to see the score-board." },
	{ Group = "INTERFACE", Action = "Lobby", Label = "Lobby", Default = { "L" }, Hint = "Go back to the lobby." },
	{ Group = "INTERFACE", Action = "FreeCursor", Label = "Free Cursor", Default = { "LeftAlt" }, Hint = "Hold to free the mouse and click the HUD." },
}

local MIT_NOTICE = table.concat({
	"MIT License · Copyright (c) 2026 Jayden Davis",
	"",
	"Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the \"Software\"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:",
	"",
	"The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.",
	"",
	"THE SOFTWARE IS PROVIDED \"AS IS\", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.",
}, "\n")
InkShotLayout.MIT_NOTICE = MIT_NOTICE

InkShotLayout.Tabs = {
	{
		Id = "General",
		Label = "GENERAL",
		Items = {
			header("GAMEPLAY"),
			setting("MouseSensitivity", "Camera Sensitivity", "CAMERA SENSITIVITY",
				"How fast the camera turns.\n\nOn a controller or a phone this row sets that device's own speed.",
				{ DeviceKeys = { KeyboardMouse = "MouseSensitivity", Gamepad = "GamepadSensitivity", Touch = "TouchSensitivity" }, Display = "Decimal" }),
			setting("AimSensitivity", "Aiming Sensitivity", "AIMING SENSITIVITY",
				"Camera speed while you aim (zoomed in), on top of the speed above.\n\nLower it for steadier long shots.", { Display = "Decimal" }),
			setting("CameraView", "Third Person Camera", "THIRD PERSON CAMERA",
				"ON: the camera sits behind your character (the normal view).\n\nOFF: first person, from your character's eyes. Squid form, swimming and Super Jumps always use third person.",
				{ OnValue = "Third", OffValue = "First" }),
			setting("FieldOfView", "Field of View (FOV)", "FIELD OF VIEW",
				"How wide the camera sees, in degrees across the screen.\n\nHigher shows more of the map. Lower makes everything bigger.", { Display = "Number" }),
			setting("AimFovScale", "Aiming FOV Scale", "AIMING FOV SCALE",
				"How far each gun zooms in while you aim.\n\n1 = the gun's full zoom. 0 = no zoom at all.", { Display = "Decimal" }),
			setting("ToggleAim", "Toggle Aim", "TOGGLE AIM",
				"OFF: hold the right mouse button to aim.\n\nON: click once to start aiming, click again to stop.", { Devices = { "KeyboardMouse" } }),
			setting("InvertY", "Invert Camera Y", "INVERT CAMERA Y", "ON: moving up looks down."),
			setting("ToggleSquid", "Toggle Squid", "TOGGLE SQUID",
				"OFF: hold to stay a squid.\n\nON: press once to turn into a squid, press again to turn back."),
			setting("AimAssist", "Aim Assist", "AIM ASSIST",
				"While you aim, your aim slowly follows a nearby enemy. Controllers and phones only."),
			setting("CameraShake", "Camera Shake", "CAMERA SHAKE",
				"How much the camera shakes from blasts, landings and big hits. 0 turns it off.", { Display = "Percent" }),
			header("AUDIO"),
			setting("MasterVolume", "Master", "MASTER", "Volume of everything.", { Display = "Percent" }),
			setting("WeaponsVolume", "Weapons", "WEAPONS", "Shots, reloads, empty clicks and weapon switches.", { Display = "Percent" }),
			setting("MovementVolume", "Movement", "MOVEMENT", "Footsteps, jumps, landings, swimming and squid sounds.", { Display = "Percent" }),
			setting("SfxVolume", "Effects", "EFFECTS", "Everything else in the match: splats, paint, grenades, Specials, hits.", { Display = "Percent" }),
			setting("MusicVolume", "Music", "MUSIC", "Volume of the lobby and match music.", { Display = "Percent" }),
			setting("UiVolume", "Interface", "INTERFACE", "Button clicks, menus and call-outs.", { Display = "Percent" }),
			header("GRAPHICS"),
			setting("GraphicsQuality", "Quality", "QUALITY",
				"How detailed the ink and effects are. The match plays the same on every setting.\n\nAUTO follows your device.",
				{ OptionLabels = { "AUTO", "LOW", "MED", "HIGH" } }),
			setting("ShowFps", "Show FPS", "SHOW FPS", "Shows frames per second in the corner."),
			setting("ColorblindInks", "Colour-Blind Inks", "COLOUR-BLIND INKS",
				"Swaps the team inks for a pair that is easy to tell apart (looks only)."),
		},
	},
	{
		Id = "Crosshair",
		Label = "CROSSHAIR",
		Items = {
			header("SIZE"),
			setting("CrosshairDot", "Dot Thickness", "DOT THICKNESS", "Size of the centre dot.\n\n0 hides the dot.", { Display = "Number" }),
			setting("CrosshairWidth", "Bar Thickness", "BAR THICKNESS", "Thickness of the crosshair's lines.", { Display = "Number" }),
			setting("CrosshairLength", "Bar Length", "BAR LENGTH", "Adjusts the length of the crosshair's bars.\n\n0 hides the bars.", { Display = "Number" }),
			header("COLOR"),
			setting("CrosshairR", "Red", "RED", "How much red is in the crosshair.\n\n255 / 255 / 255 is white.", { Display = "Number" }),
			setting("CrosshairG", "Green", "GREEN", "How much green is in the crosshair.\n\n255 / 255 / 255 is white.", { Display = "Number" }),
			setting("CrosshairB", "Blue", "BLUE", "How much blue is in the crosshair.\n\n255 / 255 / 255 is white.", { Display = "Number" }),
			header("STROKE"),
			setting("CrosshairOutline", "Enabled", "STROKE", "A dark outline around the crosshair, so it stays readable on bright ink."),
			setting("CrosshairOutlineT", "Transparency", "STROKE TRANSPARENCY", "How see-through the outline is.\n\n0 = solid. 1 = invisible.", { Display = "Decimal" }),
		},
	},
	{
		Id = "Controls",
		Label = "CONTROLS",
		Items = {}, -- built from KeyBinds.Actions (or FALLBACK_BINDS) by the screen
	},
	{
		Id = "Credits",
		Label = "CREDITS",
		Items = {
			header("PRODUCTION"),
			credit("@NightKillerYT", "Co-Founder"),
			credit("@LiamBorn", "Co-Founder"),
			header("PROGRAMMING"),
			credit("@NightKillerYT", "Gameplay Programmer"),
			credit("@LiamBorn", "Gameplay Programmer"),
			header("3D/2D ART"),
			credit("@NightKillerYT", "3D Modeller"),
			credit("@NightKillerYT", "Map Builder"),
			credit("@LiamBorn", "UI Designer"),
			header("LICENSES"),
			credit("Gameplay reference: INKWAVE by Jayden Davis", "MIT License"),
			{ Kind = "Notice", Label = MIT_NOTICE },
			credit("Not affiliated with Nintendo", ""),
		},
	},
} :: { Tab }

-- The CONTROLS items for a list of bind actions ({ Group, Action, Label, Hint }), with a header per group.
function InkShotLayout.controlItems(actions: { any }): { Item }
	local items: { Item } = {}
	local lastGroup: string? = nil
	for _, action in actions do
		local group = tostring(action.Group or "CONTROLS")
		if group ~= lastGroup then
			table.insert(items, header(group))
			lastGroup = group
		end
		table.insert(items, {
			Kind = "Bind",
			Label = tostring(action.Label or action.Id or action.Action),
			Action = tostring(action.Id or action.Action),
			Title = string.upper(tostring(action.Label or action.Id or action.Action)),
			Info = tostring(action.Hint or "") .. InkShotLayout.BindTip,
			Default = action.Default,
		})
	end
	return items
end

-- How a setting's number is shown on its knob and min / max labels.
function InkShotLayout.formatNumber(display: Display?, value: number): string
	if display == "Percent" then
		return tostring(math.floor(value * 100 + 0.5))
	elseif display == "Number" then
		return tostring(math.floor(value + 0.5))
	end
	local text = string.format("%.2f", value)
	text = string.gsub(text, "0+$", "")
	text = string.gsub(text, "%.$", "")
	return text
end

-- Short key names for the key boxes (Enum.KeyCode / UserInputType names).
local KEY_TEXT: { [string]: string } = {
	MouseButton1 = "LMB", MouseButton2 = "RMB", MouseButton3 = "MMB",
	LeftShift = "SHIFT", RightShift = "RSHIFT", LeftControl = "LCTRL", RightControl = "RCTRL",
	LeftAlt = "ALT", RightAlt = "RALT", Space = "SPACE", Tab = "TAB", Return = "ENTER", Backspace = "BKSP",
	CapsLock = "CAPS", One = "1", Two = "2", Three = "3", Four = "4", Five = "5", Six = "6", Seven = "7", Eight = "8",
	Nine = "9", Zero = "0", Up = "UP", Down = "DOWN", Left = "LEFT", Right = "RIGHT",
}
function InkShotLayout.keyText(keyName: string?): string
	if keyName == nil or keyName == "" then
		return ""
	end
	return KEY_TEXT[keyName :: string] or string.upper(keyName :: string)
end

return table.freeze(InkShotLayout)
