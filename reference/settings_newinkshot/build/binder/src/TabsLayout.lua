--!strict
--[[
	TabsLayout — the five tabs of the NewInkShot Settings screen (Figma Splatoon UI › NewInkShot: GENERAL 2400:367, VISUALS
	2400:728, KEYBINDS 2400:1131, CROSSHAIR 2400:1386, AUDIO 2400:1602), their rows in the plan's order, and the value maths the
	rows use. User, 2026-11-18: "Build it" (reference/settings_newinkshot/PLAN.md §4, every ★ of §8; the wording and the
	order are the preview's SN.DESC / SN.EXTRA / SN.KEYS / SN.MORE_KEYS / SN.PAD tables, the videos the user approved).
	Read by Menus.Screens.SettingsTabs; record: reference/settings_newinkshot/build/binder/CHANGES.md.

	Rows (in order): each tab's frame rows (★ D10 USE ITEM → SHOOT, ★ D14 the four 🔧 rows left out), then the live rows the
	frames drop (★ D13), KEYBINDS = the frame's 8 binds then the other 10 live binds (§4b). A row:
	  { Id, Kind = "Slider" | "Toggle" | "Drop" | "Key" | "Swatch", Title, Caption?, Field?, Fields? (Swatch: R, G, B),
	    Step?, Format? ("Int" | "Dec2" | "Pct"), Invert? (shown = 1 - stored), OnValue? / OffValue? (a Toggle over a number),
	    Options? ({ { Label, Value } }: a Drop), Action? (Key: a KeyBinds action), Pad? (the fixed pad button), Devices?,
	    Info = { Title, Text }, Frame? (one of the user's frame rows) }
	Ranges and defaults are SettingsConfig's (read at run time, never copied): a row whose field is missing (a 🆕 field not
	pushed yet) or Hidden is simply not listed, so the screen works before and after the systems push (hide until available).

	  TabsLayout.Tabs                        the five tabs { Id, Label, Rows }
	  TabsLayout.HIDDEN                      the 🔧 rows kept out (★ D14) and why
	  TabsLayout.tabs(device)                the tabs a device lists (no KEYBINDS on touch, ★ D15)
	  TabsLayout.rows(tabId, device, opts?)  the rows a device lists; opts { Fields?, Binds?, Studio?, CanPickR15? }
	  TabsLayout.bindingRows(fields?)        SettingsLayout-shaped rows for every field the tabs edit (SettingsBinding.new)
	  TabsLayout.shown(row, stored)          the value the row shows (Invert)       TabsLayout.stored(row, shown)
	  TabsLayout.fraction(row, stored)       0..1 on the track                       TabsLayout.valueAt(row, fraction) -> stored
	  TabsLayout.nudge(row, stored, dir)     one step (stored)                       TabsLayout.format(row, stored) -> text
	  TabsLayout.isOn(row, stored)           TabsLayout.toggled(row, on) -> stored   TabsLayout.optionIndex(row, stored)
	  TabsLayout.limits(row, fields?)        { Min, Max, Default, Step } of the stored value
	  TabsLayout.padText(actionId)           the fixed pad button ("—" when none)
	Nothing here runs by itself.
	Owner: the build's binder helper (2026-11-18).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SettingsConfig = require(ReplicatedStorage.Shared.Config.SettingsConfig)

export type Option = { Label: string, Value: any }
export type Row = {
	Id: string,
	Kind: string,
	Title: string,
	Caption: string?,
	Field: string?,
	Fields: { string }?,
	Step: number?,
	Format: string?,
	Invert: boolean?,
	OnValue: any?,
	OffValue: any?,
	Options: { Option }?,
	Action: string?,
	Pad: string?,
	Devices: { string }?,
	Info: { Title: string, Text: string },
	Frame: boolean?,
	Pick: string?,
}
export type Tab = { Id: string, Label: string, Rows: { Row } }

local TabsLayout = {}

local function slider(id: string, field: string, title: string, caption: string, step: number, format: string, text: string, extra: { [string]: any }?): Row
	local row: { [string]: any } = { Id = id, Kind = "Slider", Field = field, Title = title, Caption = caption, Step = step, Format = format,
		Info = { Title = title, Text = text } }
	if extra ~= nil then
		for k, v in extra do
			row[k] = v
		end
	end
	return table.freeze(row) :: any
end
local function toggle(id: string, field: string, title: string, caption: string, text: string, extra: { [string]: any }?): Row
	local row: { [string]: any } = { Id = id, Kind = "Toggle", Field = field, Title = title, Caption = caption, Info = { Title = title, Text = text } }
	if extra ~= nil then
		for k, v in extra do
			row[k] = v
		end
	end
	return table.freeze(row) :: any
end
local function drop(id: string, field: string, title: string, caption: string, options: { Option }, text: string, extra: { [string]: any }?): Row
	local row: { [string]: any } = { Id = id, Kind = "Drop", Field = field, Title = title, Caption = caption, Options = table.freeze(options),
		Info = { Title = title, Text = text } }
	if extra ~= nil then
		for k, v in extra do
			row[k] = v
		end
	end
	return table.freeze(row) :: any
end
local function key(action: string, title: string, pad: string, text: string, frame: boolean?): Row
	return table.freeze({ Id = "Key." .. action, Kind = "Key", Action = action, Title = title, Pad = pad, Frame = frame,
		Devices = { "KeyboardMouse", "Gamepad" }, Info = { Title = title, Text = text } }) :: any
end
local function opt(label: string, value: any): Option
	return table.freeze({ Label = label, Value = value }) :: any
end

local KBM, PADTOUCH, TOUCH = { "KeyboardMouse" }, { "Gamepad", "Touch" }, { "Touch" }

TabsLayout.Tabs = table.freeze({
	table.freeze({
		Id = "General",
		Label = "GENERAL",
		Rows = table.freeze({
			slider("FieldOfView", "FieldOfView", "FIELD OF VIEW", "ADJUST THE FIELD OF VIEW", 1, "Int",
				"See more of the arena around you.\nIn first person the game adds 30°.", { Frame = true }),
			slider("GamepadSensitivity", "GamepadSensitivity", "CONTROLLER SENSITIVITY", "ADJUSTS SENSITIVITY ON CONTROLLER", 0.05, "Dec2",
				"How fast the camera turns with\nthe right stick.", { Frame = true }),
			slider("ControllerDeadzone", "ControllerDeadzone", "CONTROLLER DEADZONE", "ADJUSTS THE DEADZONE FOR CONTROLLER", 0.01, "Dec2",
				"How far the stick moves before\nthe camera turns. Raise it if your\ncamera drifts.", { Frame = true }),
			toggle("ScrollWheelEquip", "ScrollWheelEquip", "SCROLL WHEEL EQUIP", "SCROLL UP OR DOWN TO EQUIP ITEMS",
				"Roll the mouse wheel to switch\nbetween your weapon slots.", { Frame = true }),
			toggle("ToggleMatchInfo", "ToggleMatchInfo", "TOGGLE MATCH INFO", "PRESS ONCE TO OPEN OR CLOSE MATCH INFO",
				"When enabled, pressing the Match\nInfo bind toggles the screen. When\ndisabled, hold the bind to keep it\nopen.", { Frame = true }),
			-- the live rows the frame drops (★ D13)
			slider("MouseSensitivity", "MouseSensitivity", "MOUSE SENSITIVITY", "HOW FAST THE CAMERA TURNS WITH THE MOUSE", 0.05, "Dec2",
				"How fast the camera turns with\nthe mouse.", { Devices = KBM }),
			slider("TouchSensitivity", "TouchSensitivity", "TOUCH SENSITIVITY", "HOW FAST THE CAMERA TURNS WHEN YOU DRAG", 0.05, "Dec2",
				"How fast the camera turns when\nyou drag.", { Devices = TOUCH }),
			slider("AimSensitivity", "AimSensitivity", "AIM SENSITIVITY", "CAMERA SPEED WHILE AIMING", 0.05, "Dec2", "Camera speed while you aim."),
			slider("AimFovScale", "AimFovScale", "AIM ZOOM", "HOW FAR AIMING ZOOMS IN", 0.05, "Dec2", "How far aiming zooms in."),
			toggle("InvertY", "InvertY", "INVERT CAMERA", "FLIP UP AND DOWN", "Flip the camera's up and down."),
			drop("ToggleAim", "ToggleAim", "AIM MODE", "HOLD OR TAP TO AIM", { opt("HOLD", false), opt("TOGGLE", true) },
				"Hold to aim, or tap to aim and\ntap again to stop.", { Devices = KBM }),
			toggle("AimAssist", "AimAssist", "AIM ASSIST", "HELPS YOUR AIM ON A PAD OR A SCREEN",
				"Slows the crosshair over enemies\non a pad or a touch screen.", { Devices = PADTOUCH }),
			toggle("ToggleSquid", "ToggleSquid", "TOGGLE SQUID", "TAP TO SWIM INSTEAD OF HOLDING", "Tap to dive and swim instead of\nholding the key."),
			-- CAMERA VIEW edits whichever field SettingsLayout lists (MatchView while matches are first person, else CameraView)
			drop("CameraView", "MatchView", "CAMERA VIEW", "FIRST OR THIRD PERSON IN MATCHES", { opt("1ST PERSON", "First"), opt("3RD PERSON", "Third") },
				"First or third person in matches.", { Pick = "CameraView" }),
			slider("UiScale", "UiScale", "UI SCALE", "MAKE THE MENUS AND HUD BIGGER OR SMALLER", 0.05, "Pct", "Make the menus and HUD bigger\nor smaller."),
			drop("PartyInvites", "PartyInvites", "PARTY INVITES", "WHO CAN INVITE YOU", { opt("EVERYONE", "Everyone"), opt("FRIENDS", "Friends"), opt("NOBODY", "Nobody") },
				"Who can invite you to a party."),
			drop("AvatarRig", "AvatarRig", "AVATAR TYPE", "CLASSIC R6 OR R15", { opt("R6", "R6"), opt("R15", "R15") },
				"Classic R6 body, or R15 with\nelbows and knees.", { Pick = "AvatarRig" }),
		}),
	}),
	table.freeze({
		Id = "Visuals",
		Label = "VISUALS",
		Rows = table.freeze({
			toggle("Shadows", "Shadows", "SHADOWS", "ENABLE OR DISABLE SHADOWS IN THE GAME", "Turn off for a big FPS boost.", { Frame = true }),
			toggle("ReducedVignettes", "ReducedVignettes", "REDUCED VIGNETTES", "SOFTER EDGES WHEN HURT OR IN ENEMY INK",
				"Softens the dark and red edges\nthat show when you're hurt or\nstanding in enemy ink.", { Frame = true }),
			toggle("ShowDeathEffects", "ShowDeathEffects", "SHOW DEATH EFFECTS", "PLAY THE INK BURST WHEN SOMEONE IS SPLATTED",
				"Plays the ink burst when a player\nis splatted.", { Frame = true }),
			-- ★ D20 DYNAMIC / COLOR-BLIND = the live ColorblindInks
			drop("ColorblindInks", "ColorblindInks", "PREFERRED TEAM COLOR", "CHOOSE THE COLOR USED FOR YOUR TEAM",
				{ opt("DYNAMIC", false), opt("COLOR-BLIND", true) },
				"Dynamic uses the match's colours.\nColor-blind shows your ink yellow\nand everyone else's blue.", { Frame = true }),
			toggle("ShowNametags", "ShowNametags", "SHOW NAMETAGS", "SHOW NAMES ABOVE OTHER PLAYERS", "Names above other players.", { Frame = true }),
			-- ★ D21 STACKED (today) · STATIC (one running total) · OFF
			drop("DamageMarkerType", "DamageMarkerType", "DAMAGE MARKER TYPE", "CHOOSE YOUR DAMAGE NUMBER STYLE",
				{ opt("STACKED", "Stacked"), opt("STATIC", "Static"), opt("OFF", "Off") },
				"Stacked shows every hit; Static\nkeeps one running total.", { Frame = true }),
			drop("GraphicsQuality", "GraphicsQuality", "GRAPHICS QUALITY", "AUTO PICKS FOR YOUR DEVICE",
				{ opt("AUTO", "Auto"), opt("LOW", "Low"), opt("MEDIUM", "Medium"), opt("HIGH", "High") },
				"Auto picks the best look your\ndevice can run."),
			drop("Particles", "Particles", "PARTICLES", "HOW MANY EFFECT PARTICLES PLAY", { opt("LOW", "Low"), opt("MEDIUM", "Medium"), opt("HIGH", "High") },
				"How many effect particles play."),
			-- CameraShake is a 0..1 strength; the frame's toggle: on = full (1), off = none (0)
			toggle("CameraShake", "CameraShake", "CAMERA SHAKE", "SHAKE ON HITS AND BLASTS", "Shake the camera on hits and\nblasts.",
				{ OnValue = 1, OffValue = 0 }),
			toggle("ShowFps", "ShowFps", "SHOW FPS", "FRAME RATE IN MATCHES", "Your frame rate, in matches."),
		}),
	}),
	table.freeze({
		Id = "Keybinds",
		Label = "KEYBINDS",
		Rows = table.freeze({
			key("Zoom", "AIM DOWN SIGHTS", "L3", "Zoom in for a steadier shot.", true),
			key("Jump", "JUMP", "A", "Propel your character into the air to\nnavigate obstacles or dodge attacks.", true),
			key("Fire", "SHOOT", "RT", "Fire your weapon.", true), -- ★ D10 (the frame's USE ITEM)
			key("Inspect", "INSPECT ITEM", "▼", "Take a closer look at the weapon\nin your hands.", true),
			key("Reload", "RELOAD", "X", "Refill your ink tank.", true),
			key("Slide", "SLIDE", "LB", "Slide along the ground while\nrunning.", true),
			key("Slot1", "SLOT 1", "◀", "Equip your primary.", true),
			key("Slot2", "SLOT 2", "▲", "Equip your secondary.", true),
			key("Slot3", "SLOT 3", "▶", "Equip your utility."),
			key("SubWeapon", "GRENADE", "B", "Throw your grenade."),
			key("Melee", "MELEE", "R3", "Swing at close range."),
			key("Squid", "SQUID FORM", "LT", "Dive into your ink and swim."),
			key("Special", "SPECIAL", "Y", "Use your special when it's\ncharged."),
			key("Emote", "EMOTE", "▼ HOLD", "Open the emote wheel."),
			key("Map", "MAP", "VIEW", "Open the map."),
			key("Leaderboard", "MATCH INFO", "—", "The scoreboard. Hold it, or tap\nit with TOGGLE MATCH INFO on."),
			key("Lobby", "LOBBY", "—", "Back to the lobby when you're\nsplatted."),
			key("FreeCursor", "FREE CURSOR", "—", "Free the mouse in a match."),
		}),
	}),
	table.freeze({
		Id = "Crosshair",
		Label = "CROSSHAIR",
		Rows = table.freeze({
			table.freeze({ Id = "CrosshairColor", Kind = "Swatch", Fields = { "CrosshairR", "CrosshairG", "CrosshairB" }, Title = "COLOR",
				Frame = true, Info = { Title = "COLOR", Text = "The colour of your crosshair." } }) :: any,
			toggle("OverrideSpecial", "OverrideSpecial", "OVERRIDE SPECIAL", "ENABLE OR DISABLE THE OVERRIDE",
				"When enabled, the special\ncrosshairs will be overridden with\nthe default one.", { Frame = true }),
			slider("CrosshairDot", "CrosshairDot", "DOT SIZE", "THE CENTRE DOT", 1, "Int", "The crosshair's centre dot."),
			slider("CrosshairWidth", "CrosshairWidth", "LINE WIDTH", "HOW THICK THE LINES ARE", 1, "Int", "How thick the crosshair lines are."),
			slider("CrosshairLength", "CrosshairLength", "LINE LENGTH", "HOW LONG THE LINES ARE", 1, "Int", "How long the crosshair lines are."),
			toggle("CrosshairOutline", "CrosshairOutline", "OUTLINE", "A DARK EDGE AROUND THE CROSSHAIR", "A dark edge around the crosshair."),
			-- the stored value is the outline's transparency: the row shows its opacity (1 - T)
			slider("CrosshairOutlineT", "CrosshairOutlineT", "OUTLINE OPACITY", "HOW STRONG THE EDGE IS", 0.05, "Pct", "How strong the dark edge is.",
				{ Invert = true }),
		}),
	}),
	table.freeze({
		Id = "Audio",
		Label = "AUDIO",
		Rows = table.freeze({
			slider("MasterVolume", "MasterVolume", "MASTER VOLUME", "ADJUST THE VOLUME OF ALL SOUNDS", 0.05, "Pct", "How loud everything is.", { Frame = true }),
			slider("MusicVolume", "MusicVolume", "MUSIC VOLUME", "ADJUST THE VOLUME OF THE MUSIC", 0.05, "Pct",
				"Change how loud the lobby music\nand other songs are", { Frame = true }),
			slider("SfxVolume", "SfxVolume", "SOUND EFFECTS VOLUME", "ADJUST THE VOLUME OF SOUND EFFECTS", 0.05, "Pct",
				"How loud shots, splats and the\nmenus are.", { Frame = true }),
			slider("WeaponsVolume", "WeaponsVolume", "WEAPONS VOLUME", "SHOTS AND RELOADS", 0.05, "Pct", "Shots and reloads."),
			slider("MovementVolume", "MovementVolume", "MOVEMENT VOLUME", "STEPS, JUMPS AND SWIMMING", 0.05, "Pct", "Steps, jumps and swimming."),
			slider("UiVolume", "UiVolume", "UI SOUNDS", "MENU CLICKS AND POP-UPS", 0.05, "Pct", "Menu clicks and pop-ups."),
			toggle("HitSounds", "HitSounds", "HIT SOUNDS", "THE DING WHEN YOU HIT SOMEONE", "The ding when you hit someone."),
			toggle("MuteInBackground", "MuteInBackground", "MUTE IN BACKGROUND", "SILENT WHEN ROBLOX ISN'T IN FRONT",
				"Silent while Roblox isn't the\nwindow in front."),
		}),
	}),
})

-- ★ D14: rows whose system does not exist yet (kept in Figma with visible = false; listed here so specs can check)
TabsLayout.HIDDEN = table.freeze({
	["AUTO FIRE"] = "needs an auto-trigger, a semi-auto rule and a device policy",
	["SAFE AREA"] = "needs one shared title-safe rule across the layouts",
	["SHOW VERIFIED BADGE"] = "no badge is drawn anywhere yet",
	["VISUALIZE SOUND EFFECTS"] = "needs a sound-indicator ring",
})

local FIELDS: { [string]: any } = SettingsConfig.Fields :: any

-- the fixed pad button of a KeyBinds action (FinalLayout reads InputConfig; the plan's text when it is missing)
local finalLayout: any = nil
function TabsLayout.padText(actionId: string): string
	if finalLayout == nil then
		local ok, module = pcall(function(): any
			return (require :: any)(script.Parent.FinalLayout)
		end)
		finalLayout = if ok and type(module) == "table" then module else false
	end
	if finalLayout and type(finalLayout.padGlyph) == "function" then
		local ok, text = pcall(finalLayout.padGlyph, actionId)
		if ok and type(text) == "string" and text ~= "" then
			return text
		end
	end
	for _, tab in TabsLayout.Tabs do
		for _, row in tab.Rows do
			if row.Action == actionId and row.Pad ~= nil then
				return row.Pad
			end
		end
	end
	return "—"
end

-- the tabs a device lists (★ D15: no KEYBINDS tab on touch: no binds there today)
function TabsLayout.tabs(device: string): { Tab }
	local list = {}
	for _, tab in TabsLayout.Tabs do
		if not (tab.Id == "Keybinds" and device == "Touch") then
			table.insert(list, tab)
		end
	end
	return list
end

function TabsLayout.findTab(tabId: string): Tab?
	for _, tab in TabsLayout.Tabs do
		if tab.Id == tabId then
			return tab
		end
	end
	return nil
end

local function settingsLayout(): any
	local ok, module = pcall(function(): any
		return (require :: any)(script.Parent.SettingsLayout)
	end)
	return if ok and type(module) == "table" then module else nil
end

-- CAMERA VIEW: SettingsLayout's listed camera row (MatchView while matches are first person and the choice is on, else
-- CameraView unless it is unlisted too); nil = not listed
local function cameraField(fields: { [string]: any }, studio: boolean): string?
	local layout = settingsLayout()
	for _, name in { "MatchView", "CameraView" } do
		if fields[name] ~= nil and fields[name].Hidden ~= true then
			if layout == nil then
				return name
			end
			local row = layout.findRow(name)
			if row ~= nil and layout.isRowShown(row, "KeyboardMouse", studio) then
				return name
			end
		end
	end
	return nil
end

local function canPickR15(): boolean
	local player = Players.LocalPlayer
	if player == nil then
		return false
	end
	local ok, keys = pcall(function(): any
		return require(ReplicatedStorage.Shared.Types.Keys) :: any
	end)
	local name = if ok and type(keys) == "table" and type(keys.PlayerAttributes) == "table" then keys.PlayerAttributes.CanPickR15 else nil
	return player:GetAttribute(name or "CanPickR15") == true
end

-- the row as listed: CAMERA VIEW gets its live field (and the option values of that field)
local function resolve(row: Row, fields: { [string]: any }, studio: boolean): Row?
	if row.Pick == "CameraView" then
		local field = cameraField(fields, studio)
		if field == nil then
			return nil
		end
		if field == row.Field then
			return row
		end
		local copy = table.clone(row) :: any
		copy.Field = field
		return table.freeze(copy)
	end
	return row
end

-- The rows of tab `tabId` a device lists, in order. opts: Fields (SettingsConfig.Fields by default), Binds (KeyBinds.ById),
-- Studio (RunService:IsStudio() by default), CanPickR15 (the player attribute by default).
function TabsLayout.rows(tabId: string, device: string, opts: { [string]: any }?): { Row }
	local o = opts or {}
	local fields: { [string]: any } = o.Fields or FIELDS
	local binds: { [string]: any }? = o.Binds
	if binds == nil then
		local ok, module = pcall(function(): any
			return require(ReplicatedStorage.Shared.Input.KeyBinds) :: any
		end)
		binds = if ok and type(module) == "table" and type(module.ById) == "table" then module.ById else nil
	end
	local studio = if o.Studio ~= nil then o.Studio == true else game:GetService("RunService"):IsStudio()
	local rig = if o.CanPickR15 ~= nil then o.CanPickR15 == true else canPickR15()
	local tab = TabsLayout.findTab(tabId)
	local list: { Row } = {}
	if tab == nil then
		return list
	end
	if tabId == "Keybinds" and device == "Touch" then
		return list -- ★ D15
	end
	for _, base in tab.Rows do
		if base.Devices ~= nil and table.find(base.Devices, device) == nil then
			continue
		end
		if base.Pick == "AvatarRig" and not rig then
			continue
		end
		local row = resolve(base, fields, studio)
		if row == nil then
			continue
		end
		if row.Kind == "Key" then
			if binds ~= nil and binds[row.Action :: string] == nil then
				continue -- the action is not in this build (a rollback of the inputs)
			end
		elseif row.Kind == "Swatch" then
			local ok = true
			for _, name in row.Fields or {} do
				if fields[name] == nil or fields[name].Hidden == true then
					ok = false
				end
			end
			if not ok then
				continue
			end
		else
			local spec = fields[row.Field :: string]
			if spec == nil or spec.Hidden == true then
				continue -- hide until available (a 🆕 field not pushed yet)
			end
		end
		table.insert(list, row)
	end
	return list
end

-- { Min, Max, Default, Step } of the stored value (SettingsConfig's range, the row's step)
function TabsLayout.limits(row: Row, fields: { [string]: any }?): { Min: number, Max: number, Default: any, Step: number }
	local spec = (fields or FIELDS)[row.Field or ""] or {}
	return { Min = spec.Min or 0, Max = spec.Max or 1, Default = spec.Default, Step = row.Step or 0.05 }
end

local function snapTo(value: number, min: number, max: number, step: number): number
	local snapped = min + math.floor((value - min) / step + 0.5) * step
	snapped = math.floor(snapped * 1e6 + 0.5) / 1e6
	return math.clamp(snapped, min, max)
end

-- the value a slider shows for a stored value (OUTLINE OPACITY shows 1 - its transparency)
function TabsLayout.shown(row: Row, stored: any): number
	local v = if type(stored) == "number" then stored else 0
	return if row.Invert then 1 - v else v
end
function TabsLayout.stored(row: Row, shown: number): number
	return if row.Invert then 1 - shown else shown
end

-- 0..1 position on the track (of the shown value)
function TabsLayout.fraction(row: Row, stored: any, fields: { [string]: any }?): number
	local L = TabsLayout.limits(row, fields)
	local lo, hi = L.Min, L.Max
	if row.Invert then
		lo, hi = 1 - L.Max, 1 - L.Min
	end
	if hi <= lo then
		return 0
	end
	return math.clamp((TabsLayout.shown(row, stored) - lo) / (hi - lo), 0, 1)
end

-- the stored value at track position `fraction`, snapped to the step
function TabsLayout.valueAt(row: Row, fraction: number, fields: { [string]: any }?): number
	local L = TabsLayout.limits(row, fields)
	local f = math.clamp(if fraction == fraction then fraction else 0, 0, 1)
	if row.Invert then
		local shown = snapTo((1 - L.Max) + (L.Max - L.Min) * f, 1 - L.Max, 1 - L.Min, L.Step)
		return snapTo(1 - shown, L.Min, L.Max, 1e-6)
	end
	return snapTo(L.Min + (L.Max - L.Min) * f, L.Min, L.Max, L.Step)
end

-- one step along the track (+1 = right: more of what the row shows)
function TabsLayout.nudge(row: Row, stored: any, direction: number, fields: { [string]: any }?): number
	local L = TabsLayout.limits(row, fields)
	local sign = if direction < 0 then -1 else 1
	local current = if type(stored) == "number" then stored else (L.Default or L.Min)
	if row.Invert then
		local shown = snapTo((1 - current) + sign * L.Step, 1 - L.Max, 1 - L.Min, L.Step)
		return snapTo(1 - shown, L.Min, L.Max, 1e-6)
	end
	return snapTo(current + sign * L.Step, L.Min, L.Max, L.Step)
end

-- the value box's words, in game units (★ D7: 82 · 1.00 · 0.11 · 80%)
function TabsLayout.format(row: Row, stored: any): string
	local kind = row.Kind
	if kind == "Toggle" then
		return if TabsLayout.isOn(row, stored) then "ON" else "OFF"
	elseif kind == "Drop" then
		local index = TabsLayout.optionIndex(row, stored)
		local options = row.Options or {}
		return if index ~= nil then options[index].Label else string.upper(tostring(stored))
	end
	local v = TabsLayout.shown(row, stored)
	if row.Format == "Int" then
		return tostring(math.floor(v + 0.5))
	elseif row.Format == "Pct" then
		return tostring(math.floor(v * 100 + 0.5)) .. "%"
	end
	return string.format("%.2f", v)
end

function TabsLayout.isOn(row: Row, stored: any): boolean
	if row.OnValue ~= nil then
		return type(stored) == "number" and stored > 1e-3
	end
	return stored == true
end
function TabsLayout.toggled(row: Row, on: boolean): any
	if row.OnValue ~= nil then
		return if on then row.OnValue else row.OffValue
	end
	return on
end

function TabsLayout.optionIndex(row: Row, stored: any): number?
	for index, option in row.Options or {} do
		if option.Value == stored then
			return index
		end
	end
	return nil
end

-- SettingsLayout-shaped rows (Key, Kind, Step, Min, Max, Default, Values) for every field the five tabs can edit: the
-- screen's own SettingsBinding over the app's settings source (so a 🆕 field works even before SettingsLayout lists it)
function TabsLayout.bindingRows(fields: { [string]: any }?): { any }
	local use = fields or FIELDS
	local seen: { [string]: boolean } = {}
	local rows = {}
	local function add(name: string, step: number?)
		local spec = use[name]
		if spec == nil or spec.Hidden == true or seen[name] then
			return
		end
		seen[name] = true
		local kind = if spec.Kind == "number" then "Slider" elseif spec.Kind == "boolean" then "Toggle" else "Choice"
		table.insert(rows, table.freeze({
			Key = name,
			Label = name,
			Hint = "",
			Kind = kind,
			Format = if kind == "Slider" then "Number" else nil,
			Step = if kind == "Slider" then (step or 1e-6) else nil,
			Min = spec.Min,
			Max = spec.Max,
			Default = spec.Default,
			Values = if spec.Values ~= nil then table.clone(spec.Values) else nil,
		}))
	end
	for _, tab in TabsLayout.Tabs do
		for _, row in tab.Rows do
			if row.Kind == "Swatch" then
				for _, name in row.Fields or {} do
					add(name, 1)
				end
			elseif row.Field ~= nil then
				add(row.Field, if row.Kind == "Slider" then row.Step else nil)
				if row.Pick == "CameraView" then
					add("CameraView", nil)
				end
			end
		end
	end
	return rows
end

return table.freeze(TabsLayout)
