--!strict
--[[
	SettingsLayout — how the SETTINGS screen presents Shared/Config/SettingsConfig: groups (tabs),
	row labels and hints, and the pure slider / toggle / choice maths. Ranges and defaults are never
	duplicated here: every row reads Min / Max / Default / Values from SettingsConfig, so the menu,
	SettingsController and DataService always clamp identically.

	Every SettingsConfig field appears in exactly one group (Tests/Menus/SettingsBinding.spec), except
	Hidden ones (persisted state such as OnboardingDone, Chat 27B), which appear in none.
	Optional rows (Optional = true) are listed only while their field exists in SettingsConfig, so
	requested fields (e.g. ColorblindInks) show up without a menu change once they are added.
	(2026-10-11, user requests) Rows can be hidden, not just marked: HideOnOtherDevices rows (Aim assist: "only for
	console and Mobile Players. PC-users cannot use this. So it shouldnt appear at all") are left out for the other
	devices, and StudioOnly rows (Camera view: "should only be visible while in Studio but Not inside the game";
	CameraConfig.FirstPerson.StudioOnly) are left out outside Studio. isRowShown / shownRows say what a screen lists;
	the screens re-flow their rows when the device changes, and RESET only touches the rows shown.
	(2026-11-02, FinalSettings systems, additive) rows for the new fields: AUDIO Hit sounds / Mute in background, GRAPHICS
	Shadows / Particles / UI scale (Percent: 80-120 % in 5 % steps).
	(2026-11-06, bug fix: matches are first person only; reference/bugfix_2026-11-06/fp_only) Unlisted rows are never
	listed, on any screen or device (isRowShown): Camera view while CameraConfig.FirstPerson.ForceInMatch (the setting does
	nothing then; its saved value is kept for the rollback).
	(2026-11-10, user request; reference/camera_view_setting) the MatchView row "Camera view" (1ST PERSON / 3RD PERSON)
	after Field of view: listed while CameraConfig.FirstPerson.ForceInMatch and MatchViewChoice (Unlisted otherwise); the
	CameraView row stays unlisted while forced.
	(2026-11-18, NewInkShot Settings, systems helper; reference/settings_newinkshot/build/systems) rows for the eight new
	fields (Optional: listed once SettingsConfig has them): ACCESSIBILITY Toggle match info / Scroll wheel equip (mouse) /
	Controller deadzone (pad; Format Decimal: 0.00-0.50 in 0.01 steps, "0.11") / Reduced vignettes, GRAPHICS Show death
	effects / Show nametags / Damage marker type (STACKED / STATIC / OFF) / Override special crosshairs. The Controls and
	Camera groups keep their lists (Tests/Menus/SettingsVisibility pins them).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AvatarConfig = require(ReplicatedStorage.Shared.Config.AvatarConfig) -- (2026-11-08) AVATAR TYPE row
local CameraConfig = require(ReplicatedStorage.Shared.Config.CameraConfig)
local SettingsConfig = require(ReplicatedStorage.Shared.Config.SettingsConfig)

export type RowKind = "Slider" | "Toggle" | "Choice"
export type Format = "Multiplier" | "Percent" | "Degrees" | "Number" | "Decimal" -- (2026-10-15) Number: whole steps (crosshair); (2026-11-18) Decimal: 0.01 steps, two places

export type Row = {
	Key: string,
	Label: string,
	Hint: string,
	Kind: RowKind,
	Format: Format?,
	Step: number?,
	Min: number?,
	Max: number?,
	Default: any,
	Values: { string }?,
	ValueLabels: { [string]: string }?,
	Devices: { string }?, -- rows that only matter on some devices say so in the hint
	HideOnOtherDevices: boolean?, -- (2026-10-11) ... or are not listed at all on the other devices
	StudioOnly: boolean?, -- (2026-10-11) listed only in Roblox Studio
	Unlisted: boolean?, -- (2026-11-06) never listed (the setting is forced elsewhere)
}

export type Group = {
	Id: string,
	Label: string,
	Icon: string,
	Rows: { Row },
}

type RowSpec = {
	Key: string,
	Label: string,
	Hint: string,
	Format: Format?,
	ValueLabels: { [string]: string }?,
	Devices: { string }?,
	HideOnOtherDevices: boolean?, -- (2026-10-11) not listed for other devices (Devices)
	StudioOnly: boolean?, -- (2026-10-11) not listed outside Roblox Studio
	Unlisted: boolean?, -- (2026-11-06) never listed
	Optional: boolean?,
}

type GroupSpec = { Id: string, Label: string, Icon: string, Rows: { RowSpec } }

local STEP: { [Format]: number } = {
	Multiplier = 0.05,
	Percent = 0.05,
	Degrees = 1,
	Number = 1,
	Decimal = 0.01, -- (2026-11-18, NewInkShot Settings) Controller deadzone: 0.00-0.50
}

local GROUP_SPECS: { GroupSpec } = {
	{
		Id = "Controls",
		Label = "CONTROLS",
		Icon = "Gamepad",
		Rows = {
			{
				Key = "MouseSensitivity",
				Label = "Mouse sensitivity",
				Hint = "How far the camera turns per mouse movement",
				Format = "Multiplier",
				Devices = { "KeyboardMouse" },
			},
			{
				Key = "GamepadSensitivity",
				Label = "Controller sensitivity",
				Hint = "Right stick camera speed",
				Format = "Multiplier",
				Devices = { "Gamepad" },
			},
			{
				Key = "TouchSensitivity",
				Label = "Touch sensitivity",
				Hint = "Camera speed when you drag on the right side",
				Format = "Multiplier",
				Devices = { "Touch" },
			},
			{
				-- (2026-10-11, user request: "only for console and Mobile Players. PC-users cannot use this. So it shouldnt
				-- appear at all") hidden for mouse and keyboard (CameraController never assists them either)
				Key = "AimAssist",
				Label = "Aim assist",
				Hint = "While you aim, your aim slowly follows a nearby enemy",
				Devices = { "Gamepad", "Touch" },
				HideOnOtherDevices = true,
			},
			-- (2026-10-15, InkShot Settings) zoom settings
			{ Key = "AimSensitivity", Label = "Aiming sensitivity", Hint = "Camera speed while you aim", Format = "Multiplier" },
			{ Key = "ToggleAim", Label = "Toggle aim", Hint = "Click to aim instead of holding", Devices = { "KeyboardMouse" } },
		},
	},
	{
		Id = "Camera",
		Label = "CAMERA",
		Icon = "Camera",
		Rows = {
			{
				-- (2026-10-10, user request) third / first person (CameraController/FirstPerson)
				Key = "CameraView",
				Label = "Camera view",
				-- (2026-11-03, FPS template port) live for everyone now (CameraConfig.FirstPerson.StudioOnly = false)
				Hint = if CameraConfig.FirstPerson.StudioOnly == true
					then "Behind your character, or through its eyes (Studio testing only)"
					else "Behind your character, or through its eyes (P switches)",
				ValueLabels = { Third = "3RD PERSON", First = "1ST PERSON" },
				-- (2026-10-11, user request) Studio only; outside Studio the camera stays third person (FirstPerson.allowedView)
				StudioOnly = CameraConfig.FirstPerson.StudioOnly == true,
				-- (2026-11-06, user: "Remove the 3rd person entirely from the gameplay") matches are first person only while
				-- CameraConfig.FirstPerson.ForceInMatch: the row is not listed anywhere (false = listed again)
				Unlisted = CameraConfig.FirstPerson.ForceInMatch == true,
			},
			{ Key = "FieldOfView", Label = "Field of view", Hint = "Wider shows more of the stage", Format = "Degrees" },
			{
				-- (2026-11-10, user: "add to the settings to allow the player to be able to switch from 1st person to 3rd person") the match
				-- view while CameraConfig.FirstPerson.ForceInMatch (FirstPerson.allowedView), listed while MatchViewChoice too
				Key = "MatchView",
				Label = "Camera view",
				Hint = "Through your character's eyes, or behind it",
				ValueLabels = { First = "1ST PERSON", Third = "3RD PERSON" },
				Optional = true,
				Unlisted = not (CameraConfig.FirstPerson.ForceInMatch == true and CameraConfig.FirstPerson.MatchViewChoice == true),
			},
			{ Key = "InvertY", Label = "Invert camera Y", Hint = "Push up to look down" },
			{ Key = "AimFovScale", Label = "Aiming FOV scale", Hint = "How far each gun zooms in while you aim", Format = "Multiplier" },
		},
	},
	{
		Id = "Audio",
		Label = "AUDIO",
		Icon = "Speaker",
		Rows = {
			{ Key = "MasterVolume", Label = "Master volume", Hint = "Every sound in the game", Format = "Percent" },
			{ Key = "MusicVolume", Label = "Music volume", Hint = "Menu and match music", Format = "Percent" },
			{ Key = "SfxVolume", Label = "Effects volume", Hint = "Shots, splats, swims and callouts", Format = "Percent" },
			{ Key = "UiVolume", Label = "Interface volume", Hint = "Menu clicks, toggles and rewards", Format = "Percent" },
			{ Key = "WeaponsVolume", Label = "Weapons volume", Hint = "Shots, reloads and weapon switches", Format = "Percent" },
			{ Key = "MovementVolume", Label = "Movement volume", Hint = "Steps, jumps, swims and squid sounds", Format = "Percent" },
			-- (2026-11-02, FinalSettings) the hit-marker ticks and silence in the background
			{ Key = "HitSounds", Label = "Hit sounds", Hint = "Play a sound when your shots land" },
			{ Key = "MuteInBackground", Label = "Mute in background", Hint = "Silence the game when you tab out" },
		},
	},
	{
		Id = "Graphics",
		Label = "GRAPHICS",
		Icon = "Monitor",
		Rows = {
			{
				Key = "GraphicsQuality",
				Label = "Graphics quality",
				Hint = "Visual detail only: the match plays the same on every setting",
				ValueLabels = { Auto = "AUTO", Low = "LOW", Medium = "MEDIUM", High = "HIGH" },
			},
			{ Key = "ShowFps", Label = "Show FPS", Hint = "Frame-rate counter in the corner" },
			-- (2026-11-02, FinalSettings) shadows, the particle cap and the HUD / menu scale
			{ Key = "Shadows", Label = "Shadows", Hint = "Turn off for a big FPS boost" },
			{
				Key = "Particles",
				Label = "Particles",
				Hint = "Sparks, smoke and splash effects",
				ValueLabels = { Low = "LOW", Medium = "MEDIUM", High = "HIGH" },
			},
			{ Key = "UiScale", Label = "UI scale", Hint = "Make menus and the HUD bigger or smaller", Format = "Percent" },
			-- (2026-11-18, NewInkShot Settings) the 5-tab screen's VISUALS rows
			{ Key = "ShowDeathEffects", Label = "Show death effects", Hint = "The ink burst when a player is splatted", Optional = true },
			{ Key = "ShowNametags", Label = "Show nametags", Hint = "Names and titles over other players' heads", Optional = true },
			{
				Key = "DamageMarkerType",
				Label = "Damage marker type",
				Hint = "Your damage numbers: as they are, one running total per enemy, or none",
				ValueLabels = { Stacked = "STACKED", Static = "STATIC", Off = "OFF" },
				Optional = true,
			},
			-- (2026-10-15, InkShot Settings) the crosshair (shown on the CROSSHAIR tab of the InkShot panel)
			{ Key = "CrosshairDot", Label = "Crosshair dot", Hint = "Size of the centre dot", Format = "Number" },
			{ Key = "CrosshairWidth", Label = "Crosshair thickness", Hint = "Thickness of the crosshair lines", Format = "Number" },
			{ Key = "CrosshairLength", Label = "Crosshair length", Hint = "Length of the crosshair bars", Format = "Number" },
			{ Key = "CrosshairR", Label = "Crosshair red", Hint = "Red in the crosshair colour", Format = "Number" },
			{ Key = "CrosshairG", Label = "Crosshair green", Hint = "Green in the crosshair colour", Format = "Number" },
			{ Key = "CrosshairB", Label = "Crosshair blue", Hint = "Blue in the crosshair colour", Format = "Number" },
			{ Key = "CrosshairOutline", Label = "Crosshair outline", Hint = "Dark outline around the crosshair" },
			{ Key = "CrosshairOutlineT", Label = "Outline transparency", Hint = "How see-through the outline is", Format = "Percent" },
			-- (2026-11-18, NewInkShot Settings) CROSSHAIR > OVERRIDE SPECIAL
			{ Key = "OverrideSpecial", Label = "Override special crosshairs", Hint = "Every gun uses the default crosshair", Optional = true },
		},
	},
	{
		Id = "Accessibility",
		Label = "ACCESSIBILITY",
		Icon = "Eye",
		Rows = {
			{ Key = "ToggleSquid", Label = "Toggle squid form", Hint = "Tap to swap forms instead of holding" },
			-- (2026-11-18, NewInkShot Settings) the 5-tab screen's GENERAL rows (Controls / Camera keep their pinned lists)
			{
				Key = "ToggleMatchInfo",
				Label = "Toggle match info",
				Hint = "Press the Match Info key to open or close the score-board",
				Devices = { "KeyboardMouse" },
				Optional = true,
			},
			{ Key = "ScrollWheelEquip", Label = "Scroll wheel equip", Hint = "The mouse wheel switches weapons", Devices = { "KeyboardMouse" }, Optional = true },
			{
				Key = "ControllerDeadzone",
				Label = "Controller deadzone",
				Hint = "How far the right stick moves before the camera turns",
				Format = "Decimal",
				Devices = { "Gamepad" },
				Optional = true,
			},
			{ Key = "CameraShake", Label = "Camera shake", Hint = "Shake from blasts, landings and big hits", Format = "Percent" },
			-- (2026-11-18, NewInkShot Settings) VISUALS > REDUCED VIGNETTES
			{ Key = "ReducedVignettes", Label = "Reduced vignettes", Hint = "Softer darkening and colour at the screen's edges", Optional = true },
			{
				Key = "ColorblindInks",
				Label = "Colour-blind inks",
				Hint = "Your ink yellow, rivals blue: easy to tell apart (looks only)",
				Optional = true,
			},
			-- (2026-11-08, PartyUI round 2, D18) who may invite you to a party (FinalSettings lists it under GENERAL)
			{
				Key = "PartyInvites",
				Label = "Party invites",
				Hint = "Who can invite you to a party",
				ValueLabels = { Everyone = "EVERYONE", Friends = "FRIENDS", Nobody = "NOBODY" },
			},
			-- (2026-11-08, user request; reference/avatar_r6) R6 / R15 (FinalSettings lists it under GENERAL)
			{
				Key = "AvatarRig",
				Label = "Avatar type",
				Hint = "Classic R6 body, or R15 with elbows and knees",
				Unlisted = AvatarConfig.Rig.Enabled ~= true,
			},
		},
	},
}

local FIELDS: { [string]: SettingsConfig.FieldSpec } = SettingsConfig.Fields

local function buildRow(spec: RowSpec, field: SettingsConfig.FieldSpec): Row
	local kind: RowKind = if field.Kind == "number" then "Slider" elseif field.Kind == "boolean" then "Toggle" else "Choice"
	local format: Format? = spec.Format
	if kind == "Slider" and format == nil then
		format = "Multiplier"
	end
	return table.freeze({
		Key = spec.Key,
		Label = spec.Label,
		Hint = spec.Hint,
		Kind = kind,
		Format = if kind == "Slider" then format else nil,
		Step = if kind == "Slider" and format ~= nil then STEP[format] else nil,
		Min = field.Min,
		Max = field.Max,
		Default = field.Default,
		Values = if field.Values ~= nil then table.clone(field.Values) else nil,
		ValueLabels = spec.ValueLabels,
		Devices = spec.Devices,
		HideOnOtherDevices = if spec.HideOnOtherDevices == true then true else nil,
		StudioOnly = if spec.StudioOnly == true then true else nil,
		Unlisted = if spec.Unlisted == true then true else nil,
	})
end

local function buildGroups(fields: { [string]: SettingsConfig.FieldSpec }): { Group }
	local groups: { Group } = {}
	for _, groupSpec in GROUP_SPECS do
		local rows: { Row } = {}
		for _, rowSpec in groupSpec.Rows do
			-- Optional rows wait for their field; a required row whose field vanished from
			-- SettingsConfig is skipped rather than breaking the menu (the spec reports it).
			-- Hidden fields (persisted state such as OnboardingDone) are never rows.
			local field = fields[rowSpec.Key]
			if field ~= nil and field.Hidden ~= true then
				table.insert(rows, buildRow(rowSpec, field))
			end
		end
		table.insert(groups, table.freeze({ Id = groupSpec.Id, Label = groupSpec.Label, Icon = groupSpec.Icon, Rows = table.freeze(rows) }))
	end
	return groups
end

local SettingsLayout = {}

SettingsLayout.Groups = table.freeze(buildGroups(FIELDS))

-- Rebuilds the groups for another field table (specs use it to simulate added / removed fields).
function SettingsLayout.buildFor(fields: { [string]: SettingsConfig.FieldSpec }): { Group }
	return buildGroups(fields)
end

-- Every row key the layout knows -> "Required" | "Optional" (coverage checks).
function SettingsLayout.knownKeys(): { [string]: string }
	local keys: { [string]: string } = {}
	for _, groupSpec in GROUP_SPECS do
		for _, rowSpec in groupSpec.Rows do
			keys[rowSpec.Key] = if rowSpec.Optional then "Optional" else "Required"
		end
	end
	return keys
end

-- (Chat 27B) True for persisted fields that are not menu options (SettingsConfig Hidden = true).
function SettingsLayout.isHidden(key: string, fields: { [string]: SettingsConfig.FieldSpec }?): boolean
	local field = (fields or FIELDS)[key]
	return field ~= nil and field.Hidden == true
end

function SettingsLayout.findRow(key: string, groups: { Group }?): Row?
	for _, group in groups or SettingsLayout.Groups do
		for _, row in group.Rows do
			if row.Key == key then
				return row
			end
		end
	end
	return nil
end

-- 0..1 position of `value` on the slider.
function SettingsLayout.fraction(row: Row, value: number): number
	local min, max = row.Min or 0, row.Max or 1
	if max <= min or value ~= value then
		return 0
	end
	return math.clamp((value - min) / (max - min), 0, 1)
end

-- Snaps to the row's step (anchored at Min) and clamps into range.
function SettingsLayout.snap(row: Row, value: number): number
	local min, max = row.Min or -math.huge, row.Max or math.huge
	if value ~= value then
		return row.Default :: number
	end
	local step = row.Step
	local snapped = value
	if step ~= nil and step > 0 then
		local base = if min > -math.huge then min else 0
		snapped = base + math.floor((value - base) / step + 0.5) * step
		-- Remove float noise (0.30000000000000004 -> 0.3).
		snapped = math.floor(snapped * 1e6 + 0.5) / 1e6
	end
	return math.clamp(snapped, min, max)
end

-- The value at slider position `fraction` (0..1), snapped.
function SettingsLayout.valueAt(row: Row, fraction: number): number
	local min, max = row.Min or 0, row.Max or 1
	local t = math.clamp(if fraction == fraction then fraction else 0, 0, 1)
	return SettingsLayout.snap(row, min + (max - min) * t)
end

-- One step left (-1) or right (+1).
function SettingsLayout.nudge(row: Row, value: number, direction: number): number
	local step = row.Step or 0.05
	local sign = if direction < 0 then -1 else 1
	return SettingsLayout.snap(row, value + sign * step)
end

-- Next / previous value of a Choice row (wraps around).
function SettingsLayout.cycle(row: Row, value: string, direction: number): string
	local values = row.Values or {}
	if #values == 0 then
		return value
	end
	local index = table.find(values, value) or 1
	local nextIndex = ((index - 1 + (if direction < 0 then -1 else 1)) % #values) + 1
	return values[nextIndex]
end

function SettingsLayout.format(row: Row, value: any): string
	if row.Kind == "Toggle" then
		return if value == true then "ON" else "OFF"
	elseif row.Kind == "Choice" then
		local labels = row.ValueLabels
		local text = tostring(value)
		return if labels ~= nil and labels[text] ~= nil then labels[text] else string.upper(text)
	end
	local number = if type(value) == "number" then value else 0
	local format = row.Format
	if format == "Percent" then
		return string.format("%d%%", math.floor(number * 100 + 0.5))
	elseif format == "Degrees" then
		return string.format("%d°", math.floor(number + 0.5))
	elseif format == "Number" then
		return string.format("%d", math.floor(number + 0.5))
	elseif format == "Decimal" then
		return string.format("%.2f", number) -- (2026-11-18) Controller deadzone: "0.11"
	end
	return string.format("%.2fx", number)
end

-- True when the row is mainly for another input device (shown, but marked as such).
function SettingsLayout.isForOtherDevice(row: Row, device: string): boolean
	local devices = row.Devices
	return devices ~= nil and table.find(devices, device) == nil
end

-- (2026-10-11) Whether a screen lists `row` for a player on `device`. `studio`: running in Roblox Studio (nil = ask
-- RunService; the menus pass App.Studio). StudioOnly rows need Studio; HideOnOtherDevices rows need one of their Devices.
function SettingsLayout.isRowShown(row: Row, device: string, studio: boolean?): boolean
	if row.Unlisted == true then
		return false -- (2026-11-06) never listed
	end
	if row.StudioOnly == true then
		local inStudio = if studio ~= nil then studio else RunService:IsStudio()
		if not inStudio then
			return false
		end
	end
	if row.HideOnOtherDevices == true and SettingsLayout.isForOtherDevice(row, device) then
		return false
	end
	return true
end

-- (2026-10-11) The rows of `group` a screen lists for `device` (isRowShown), in order.
function SettingsLayout.shownRows(group: Group, device: string, studio: boolean?): { Row }
	local rows: { Row } = {}
	for _, row in group.Rows do
		if SettingsLayout.isRowShown(row, device, studio) then
			table.insert(rows, row)
		end
	end
	return rows
end

return table.freeze(SettingsLayout)
