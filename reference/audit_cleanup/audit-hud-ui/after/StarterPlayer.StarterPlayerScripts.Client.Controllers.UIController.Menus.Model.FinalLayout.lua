--!strict
--[[
	FinalLayout — what the FinalSettings screen lists (Figma Splatoon UI › InkShot: FinalSettings 1467:618 GENERAL, Audio
	1508:44, Graphics 1508:229, Controls 1508:522). User request 2026-11-02: "Now implement the SettingsPlan into Studio
	under the WIP place", without the Account page. Plan: reference/final_settings/PLAN.md ("★ picks applied", §4, §8 D12).

	Four tabs { Id, Label, Title, Subtitle, Items }: General, Audio, Graphics, Controls (ACCOUNT is out, not built).
	Items use InkShotLayout's Item shape plus:
	  Kind "Preview"            the live crosshair preview row (GRAPHICS)
	  Desc / DeviceDesc         the grey second line (DeviceDesc: one per input device, e.g. Sensitivity)
	  Hint / PadHint            a header row's right-hand hint (mouse / touch, and on a pad)
	  Tint                      the R / G / B crosshair sliders' fill colour
	  XH                        the crosshair link the preview row reads ("dot", "width", "len", "r", "g", "b", "outline", "oo")
	  Values                    a picker over a field that is not an enum (Aim Mode: false / true = HOLD / TOGGLE)
	  PadGlyph                  a key bind's fixed pad button (InputConfig), shown instead of the key cap on a gamepad
	Display: "Number" | "Percent" | "Decimal" (0.05 steps, always 2 decimals: 1.00), as FinalRows.format; Invert = true
	shows Min + Max - value (OUTLINE OPACITY 80 over CrosshairOutlineT 0.2) and runs the track backwards.
	Ranges, steps and defaults are never duplicated: a setting row reads them from SettingsLayout
	(SettingsConfig), and values show in game units (D3). Rows whose field does not exist yet (the systems session's
	HitSounds / MuteInBackground / Shadows / Particles / UiScale) are skipped by the screen until it does.
	Hidden until their systems exist (not listed at all): Language (D7), Announcer (D8).
	Devices: Aim Mode is keyboard + mouse only; on a pad (and on touch, D12) Aim Assist takes its slot. Key binds are
	hidden on touch (D15) and show their fixed pad button on a gamepad (read-only there).
	Owner: FinalSettings build, screen session (2026-11-02; reference/final_settings/build/screen/CHANGES.md).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CameraConfig = require(ReplicatedStorage.Shared.Config.CameraConfig) -- (2026-11-06) ForceInMatch
local Keys = require(ReplicatedStorage.Shared.Types.Keys) -- (2026-11-13, audit shared#47) the AVATAR TYPE row's yes / no

export type Display = "Number" | "Percent" | "Decimal"

export type Item = {
	Kind: "Header" | "Setting" | "Bind" | "Preview",
	Label: string,
	Desc: string?,
	DeviceDesc: { [string]: string }?,
	Hint: string?,
	PadHint: string?,
	Key: string?,
	DeviceKeys: { [string]: string }?,
	Display: Display?,
	OnValue: any?,
	OffValue: any?,
	Values: { any }?,
	OptionLabels: { string }?,
	Devices: { string }?,
	Tint: Color3?,
	Invert: boolean?,
	XH: string?,
	Action: string?,
	Default: { string? }?,
	PadGlyph: string?,
}

export type Tab = { Id: string, Label: string, Title: string, Subtitle: string, Items: { Item } }

local function header(label: string, extra: { [string]: any }?): Item
	local item: { [string]: any } = { Kind = "Header", Label = label }
	for k, v in extra or {} do
		item[k] = v
	end
	return item :: any
end

local function setting(key: string, label: string, desc: string, extra: { [string]: any }?): Item
	local item: { [string]: any } = { Kind = "Setting", Key = key, Label = label, Desc = desc }
	for k, v in extra or {} do
		item[k] = v
	end
	return item :: any
end

local FinalLayout = {}

-- Rows the Figma pages show but the game can't back yet (PLAN §8): never listed.
FinalLayout.HIDDEN = table.freeze({ Language = "D7: until a second language exists", Announcer = "D8: until voice lines exist" })

local QUALITY = { "AUTO", "LOW", "MEDIUM", "HIGH" }
local BIND_DEVICES = { "KeyboardMouse", "Gamepad" } -- D15: no binds on touch

FinalLayout.Tabs = {
	{
		Id = "General",
		Label = "GENERAL",
		Title = "GENERAL",
		Subtitle = "Tune how InkShot looks, sounds and plays.",
		Items = {
			setting("MusicVolume", "MUSIC", "Background music volume", { Display = "Percent" }),
			setting("SfxVolume", "SOUND EFFECTS", "Jumps, slides, pickups and UI sounds", { Display = "Percent" }),
			setting("CameraShake", "CAMERA SHAKE", "Shake the camera on hits and landings", { OnValue = 1, OffValue = 0 }), -- D5
			setting("ShowFps", "SHOW FPS", "Display your frame rate in the corner"),
			setting("GraphicsQuality", "GRAPHICS QUALITY", "Lower it for smoother runs on older devices", { OptionLabels = QUALITY }), -- D4
			-- (2026-11-08, user request; reference/avatar_r6) the body you wear (the server decides: RigChoice, AvatarService)
			setting("AvatarRig", "AVATAR TYPE", "Classic R6 body, or R15 with elbows and knees", { OptionLabels = { "R6", "R15" } }),
			-- (2026-11-08, PartyUI round 2, D18) who may invite you to a party (the server enforces it: PartyCore TargetPrivate / TargetFriendsOnly)
			setting("PartyInvites", "PARTY INVITES", "Who can invite you to a party", { OptionLabels = { "EVERYONE", "FRIENDS", "NOBODY" } }),
		},
	},
	{
		Id = "Audio",
		Label = "AUDIO",
		Title = "AUDIO",
		Subtitle = "Set how loud the music, effects and voices are.",
		Items = {
			setting("MasterVolume", "MASTER VOLUME", "Turns every sound in the game up or down", { Display = "Percent" }),
			setting("MusicVolume", "MUSIC", "Background music volume", { Display = "Percent" }),
			setting("SfxVolume", "SOUND EFFECTS", "Jumps, slides, pickups and UI sounds", { Display = "Percent" }),
			setting("WeaponsVolume", "WEAPONS", "Shots, reloads and hits", { Display = "Percent" }),
			setting("MovementVolume", "MOVEMENT", "Footsteps, jumps, slides and swimming", { Display = "Percent" }),
			setting("UiVolume", "UI SOUNDS", "Clicks and menu sounds", { Display = "Percent" }),
			setting("HitSounds", "HIT SOUNDS", "Play a sound when your shots land"),
			setting("MuteInBackground", "MUTE IN BACKGROUND", "Silence the game when you tab out"),
		},
	},
	{
		Id = "Graphics",
		Label = "GRAPHICS",
		Title = "GRAPHICS",
		Subtitle = "Choose between a sharper picture and smoother play.",
		Items = {
			setting("GraphicsQuality", "GRAPHICS QUALITY", "Lower it for smoother runs on older devices", { OptionLabels = QUALITY }),
			setting("FieldOfView", "FIELD OF VIEW", "See more of the arena around you", { Display = "Number" }),
			setting("Shadows", "SHADOWS", "Turn off for a big FPS boost"),
			setting("Particles", "PARTICLES", "Sparks, smoke and splash effects", { OptionLabels = { "LOW", "MEDIUM", "HIGH" } }),
			setting("ColorblindInks", "COLORBLIND INKS", "Swap team inks for ones that are easier to tell apart"), -- D6
			setting("UiScale", "UI SCALE", "Make menus and the HUD bigger or smaller", { Display = "Percent" }),
			-- D12: the crosshair, kept as a section with a live preview
			header("CROSSHAIR"),
			{ Kind = "Preview", Label = "CROSSHAIR PREVIEW", Desc = "Every change shows here right away" },
			setting("CrosshairDot", "DOT SIZE", "The dot in the middle", { Display = "Number", XH = "dot" }),
			setting("CrosshairWidth", "LINE WIDTH", "How thick the four lines are", { Display = "Number", XH = "width" }),
			setting("CrosshairLength", "LINE LENGTH", "How long the four lines are", { Display = "Number", XH = "len" }),
			setting("CrosshairR", "RED", "Crosshair color: red", { Display = "Number", XH = "r", Tint = Color3.fromHex("ff5c6c") }),
			setting("CrosshairG", "GREEN", "Crosshair color: green", { Display = "Number", XH = "g", Tint = Color3.fromHex("49f365") }),
			setting("CrosshairB", "BLUE", "Crosshair color: blue", { Display = "Number", XH = "b", Tint = Color3.fromHex("4d8dff") }),
			setting("CrosshairOutline", "OUTLINE", "A dark edge so it shows on bright ink", { XH = "outline" }),
			setting("CrosshairOutlineT", "OUTLINE OPACITY", "How dark the edge is", { Display = "Percent", Invert = true, XH = "oo" }),
		},
	},
	{
		Id = "Controls",
		Label = "CONTROLS",
		Title = "CONTROLS",
		Subtitle = "Change how aiming feels and which keys do what.",
		Items = {
			setting("MouseSensitivity", "SENSITIVITY", "How fast the camera turns with your mouse", {
				DeviceKeys = { KeyboardMouse = "MouseSensitivity", Gamepad = "GamepadSensitivity", Touch = "TouchSensitivity" },
				DeviceDesc = { Gamepad = "How fast the camera turns with the right stick", Touch = "How fast the camera turns when you drag" },
				Display = "Decimal",
			}),
			setting("AimSensitivity", "AIM SENSITIVITY", "Camera speed while you are zoomed in", { Display = "Decimal" }),
			setting("InvertY", "INVERT CAMERA", "Flip the up and down look"),
			-- one slot: Aim Mode with a mouse, Aim Assist on a pad or a touch screen (PLAN §6, D12; 10-11: never on PC)
			setting("ToggleAim", "AIM MODE", "Hold right click to zoom, or tap to switch", {
				Values = { false, true },
				OptionLabels = { "HOLD", "TOGGLE" },
				Devices = { "KeyboardMouse" },
			}),
			setting("AimAssist", "AIM ASSIST", "Gently pulls your aim onto targets", { Devices = { "Gamepad", "Touch" } }),
			setting("AimFovScale", "AIM ZOOM", "How far the view zooms in when you aim", { Display = "Decimal" }),
			setting("ToggleSquid", "TOGGLE SQUID", "Tap to swim as a squid instead of holding"),
			-- (2026-11-03, FPS template port) 3RD PERSON / 1ST PERSON (SettingsLayout's labels); the P key flips it too
			-- (2026-11-06) not shown while CameraConfig.FirstPerson.ForceInMatch (SettingsLayout Unlisted: matches are 1st person)
			setting("CameraView", "CAMERA VIEW", "Play behind your character or through its eyes (P)"),
			-- (2026-11-10, user request; reference/camera_view_setting) 1ST PERSON / 3RD PERSON in matches: SettingsLayout's
			-- MatchView row, listed while CameraConfig.FirstPerson.MatchViewChoice (the P key stays off)
			setting("MatchView", "CAMERA VIEW", "Play through your character's eyes or from behind it", {
				OptionLabels = { "1ST PERSON", "3RD PERSON" },
			}),
			header("KEY BINDS", { Hint = "Click a key, then press a new one", PadHint = "Fixed on a controller", Devices = BIND_DEVICES }),
			-- the 18 binds are added from Shared.Input.KeyBinds (controlItems)
		},
	},
} :: { Tab }

-- The CONTROLS bind rows' grey line, by KeyBinds action id (the preview's wording).
FinalLayout.BIND_DESC = table.freeze({
	Fire = "Fire the weapon in your hand",
	Zoom = "Aim down the sights",
	Reload = "Refill the magazine from your ink tank",
	Melee = "A quick swing at close range",
	SubWeapon = "Hold to aim, let go to throw",
	Inspect = "Show off the gun in your hand",
	Squid = "Hold to swim as a squid",
	Jump = "Jump",
	Slide = "Drop into a fast slide",
	Slot1 = "Switch to your primary weapon",
	Slot2 = "Switch to your secondary weapon",
	Slot3 = "Switch to your utility",
	Special = "Use your special once it is charged",
	Emote = "Open the emote wheel",
	Map = "Open the stage map",
	Leaderboard = "Hold to show the score-board",
	Lobby = "Leave once splatted or after the round", -- (2026-11-10, weapon inspect build D2) alive: LOBBY in Settings
	FreeCursor = "Hold to free the mouse cursor",
	CameraView = "Switch between first and third person", -- (2026-11-03, FPS template port)
})

-- The 18 shipped binds when Shared.Input.KeyBinds is missing (read-only then).
FinalLayout.FALLBACK_BINDS = table.freeze({
	{ Id = "Fire", Label = "Shoot", Default = { "MouseButton1" } },
	{ Id = "Zoom", Label = "Aim", Default = { "MouseButton2" } },
	{ Id = "Reload", Label = "Reload", Default = { "R" } },
	{ Id = "Melee", Label = "Melee", Default = { "F" } },
	{ Id = "SubWeapon", Label = "Grenade", Default = { "G" } },
	{ Id = "Inspect", Label = "Inspect", Default = { "V" } },
	{ Id = "Squid", Label = "Squid Form", Default = { "LeftShift", "RightShift" } },
	{ Id = "Jump", Label = "Jump", Default = { "Space" } },
	{ Id = "Slide", Label = "Crouch / Slide", Default = { "C", "LeftControl" } },
	{ Id = "Slot1", Label = "Primary", Default = { "One" } },
	{ Id = "Slot2", Label = "Secondary", Default = { "Two" } },
	{ Id = "Slot3", Label = "Utility", Default = { "Three" } },
	{ Id = "Special", Label = "Special", Default = { "X" } },
	{ Id = "Emote", Label = "Emote", Default = { "B" } },
	{ Id = "Map", Label = "Map", Default = { "M" } },
	{ Id = "Leaderboard", Label = "Score-Board", Default = { "Tab" } },
	{ Id = "Lobby", Label = "Lobby", Default = { "L" } },
	{ Id = "FreeCursor", Label = "Free Cursor", Default = { "LeftAlt" } },
	{ Id = "CameraView", Label = "Camera View", Default = { "P" } }, -- (2026-11-03, FPS template port)
})

-- Pad button text for a KeyCode name (PLAN "★ picks applied": RT, L3, X, R3, B, ▼, LT, A, LB, ◀ ▲ ▶, Y, VIEW).
local PAD_TEXT: { [string]: string } = {
	ButtonA = "A", ButtonB = "B", ButtonX = "X", ButtonY = "Y",
	ButtonL1 = "LB", ButtonR1 = "RB", ButtonL2 = "LT", ButtonR2 = "RT", ButtonL3 = "L3", ButtonR3 = "R3",
	ButtonSelect = "VIEW", ButtonStart = "MENU",
	DPadUp = "▲", DPadDown = "▼", DPadLeft = "◀", DPadRight = "▶",
}
FinalLayout.PAD_TEXT = table.freeze(PAD_TEXT)
-- What the binds show when InputConfig can't be read (the shipped pad layout).
local PAD_FALLBACK: { [string]: string } = {
	Fire = "RT", Zoom = "L3", Reload = "X", Melee = "R3", SubWeapon = "B", Inspect = "▼", Squid = "LT", Jump = "A",
	Slide = "LB", Slot1 = "◀", Slot2 = "▲", Slot3 = "▶", Special = "Y", Emote = "▼", Map = "VIEW",
}

local inputConfig: any = nil
local function inputActions(): { any }
	if inputConfig == nil then
		local ok, config = pcall(function(): any
			return require(ReplicatedStorage.Shared.Config.InputConfig) :: any
		end)
		inputConfig = if ok and type(config) == "table" then config else false
	end
	return if inputConfig and type(inputConfig.Actions) == "table" then inputConfig.Actions else {}
end

-- The fixed pad button of a KeyBinds action ("—" when a pad has none: Score-Board, Lobby, Free Cursor).
function FinalLayout.padGlyph(actionId: string): string
	for _, action in inputActions() do
		if action.Name == actionId then
			if action.Trigger == "Right" then
				return "RT"
			elseif action.Trigger == "Left" then
				return "LT"
			end
			local first = action.Buttons and action.Buttons[1]
			if typeof(first) == "EnumItem" then
				return PAD_TEXT[first.Name] or first.Name
			end
			return "—"
		end
	end
	return PAD_FALLBACK[actionId] or "—"
end

-- The bind rows for KeyBinds.Actions (or FALLBACK_BINDS): label, grey line, default keys, fixed pad button.
-- (2026-11-06, bug fix: matches are first person only; reference/bugfix_2026-11-06/fp_only) binds never listed: the
-- 1st / 3rd person key (P) while CameraConfig.FirstPerson.ForceInMatch (it does nothing then; KeyBinds keeps its row so
-- stored binds stay valid).
function FinalLayout.unlistedBind(actionId: string): boolean
	return actionId == "CameraView" and CameraConfig.FirstPerson.ForceInMatch == true
end

function FinalLayout.controlItems(actions: { any }): { Item }
	local items: { Item } = {}
	for _, action in actions do
		local id = tostring(action.Id or action.Action)
		if FinalLayout.unlistedBind(id) then
			continue
		end
		table.insert(items, {
			Kind = "Bind",
			Label = string.upper(tostring(action.Label or id)),
			Desc = FinalLayout.BIND_DESC[id] or tostring(action.Hint or ""),
			Action = id,
			Default = action.Default,
			PadGlyph = FinalLayout.padGlyph(id),
			Devices = BIND_DEVICES,
		})
	end
	return items
end

-- (2026-11-08) The AVATAR TYPE row is only for players who may pick R15. (2026-11-13, audit shared#47) The server
-- decides (AvatarService: RigChoice with its server-only list, again on every IsAdmin change) and replicates a yes / no.
local function rigRowAllowed(): boolean
	local player = Players.LocalPlayer
	return player ~= nil and player:GetAttribute(Keys.PlayerAttributes.CanPickR15) == true
end

local function onDevice(item: Item, device: string): boolean
	if item.Key == "AvatarRig" and not rigRowAllowed() then
		return false
	end
	return item.Devices == nil or table.find(item.Devices, device) ~= nil
end

-- A tab's items for `device` ("KeyboardMouse" | "Gamepad" | "Touch"), in order: the device rules applied (Aim Mode /
-- Aim Assist share a slot; binds and their header only on keyboard + mouse and pads). `actions`: KeyBinds.Actions.
function FinalLayout.items(tab: Tab | number, device: string, actions: { any }?): { Item }
	local source: Tab = if type(tab) == "number" then FinalLayout.Tabs[tab] else tab
	local list: { Item } = {}
	for _, item in source.Items do
		if onDevice(item, device) then
			table.insert(list, item)
		end
	end
	if source.Id == "Controls" and table.find(BIND_DEVICES, device) ~= nil then
		for _, item in FinalLayout.controlItems(actions or FinalLayout.FALLBACK_BINDS :: any) do
			table.insert(list, item)
		end
	end
	return list
end

-- The SettingsConfig field a row edits on `device` (Sensitivity has one per device).
function FinalLayout.keyOf(item: Item, device: string): string?
	if item.DeviceKeys ~= nil then
		return item.DeviceKeys[device] or item.Key
	end
	return item.Key
end

function FinalLayout.descOf(item: Item, device: string): string
	if item.DeviceDesc ~= nil and item.DeviceDesc[device] ~= nil then
		return item.DeviceDesc[device]
	end
	return item.Desc or ""
end

-- FinalRows' kind for an item: Slider | Toggle | Picker | Stepper (pickers on touch, D13) | Key | Header | Preview.
-- `row` = the SettingsLayout row of a setting (its Kind: Slider | Toggle | Choice).
function FinalLayout.rowKind(item: Item, row: any?, device: string): string
	if item.Kind == "Header" then
		return "Header"
	elseif item.Kind == "Preview" then
		return "Preview"
	elseif item.Kind == "Bind" then
		return "Key"
	end
	local picker = if item.OnValue ~= nil then false else (item.Values ~= nil or (row ~= nil and row.Kind == "Choice"))
	if picker then
		return if device == "Touch" then "Stepper" else "Picker"
	elseif item.OnValue ~= nil or (row ~= nil and row.Kind == "Toggle") then
		return "Toggle"
	end
	return "Slider"
end

-- A picker's values in order (item.Values, else the field's enum values) and their labels.
function FinalLayout.optionValues(item: Item, row: any?): { any }
	if item.Values ~= nil then
		return item.Values
	end
	return if row ~= nil and row.Values ~= nil then row.Values else {}
end

function FinalLayout.optionLabels(item: Item, row: any?): { string }
	local values = FinalLayout.optionValues(item, row)
	local labels: { string } = {}
	for index, value in values do
		labels[index] = (item.OptionLabels and item.OptionLabels[index]) or string.upper(tostring(value))
	end
	return labels
end

-- How a slider's value reads on its row, in game units (D3); the same rule as FinalRows.format.
function FinalLayout.formatValue(item: Item, value: any, row: any?): string
	local number = if type(value) == "number" then value else 0
	if item.Invert then
		number = (if row ~= nil then (row.Min or 0) + (row.Max or 1) else 1) - number
	end
	local display = item.Display
	if display == "Percent" then
		return tostring(math.floor(number * 100 + 0.5))
	elseif display == "Decimal" then
		return string.format("%.2f", math.floor(number * 20 + 0.5) / 20)
	end
	return tostring(math.floor(number + 0.5))
end

-- Where a value sits on the track (0..1); Invert rows run backwards (full opacity = transparency 0 = right end).
function FinalLayout.fraction(item: Item, row: any, value: number): number
	local min, max = row.Min or 0, row.Max or 1
	local f = if max > min and value == value then math.clamp((value - min) / (max - min), 0, 1) else 0
	return if item.Invert then 1 - f else f
end

-- The field value at track position `f` (unsnapped: SettingsBinding snaps it to the row's step).
function FinalLayout.valueAt(item: Item, row: any, f: number): number
	local t = math.clamp(if f == f then f else 0, 0, 1)
	if item.Invert then
		t = 1 - t
	end
	local min, max = row.Min or 0, row.Max or 1
	return min + (max - min) * t
end

-- Every setting key the layout lists (any device), for coverage checks.
function FinalLayout.keys(): { string }
	local keys: { string } = {}
	local seen: { [string]: boolean } = {}
	local function add(key: string?)
		if key ~= nil and not seen[key] then
			seen[key] = true
			table.insert(keys, key)
		end
	end
	for _, tab in FinalLayout.Tabs do
		for _, item in tab.Items do
			add(item.Key)
			for _, key in item.DeviceKeys or {} do
				add(key)
			end
		end
	end
	return keys
end

return table.freeze(FinalLayout)
