--!strict
--[[
	AimSettings — (2026-10-15, InkShot Settings build, settings-zoom session; reference/settings_inkshot/build/zoom/CHANGES.md)
	the three aim settings of the InkShot Settings GENERAL tab, as small helpers for WeaponController (the zoom camera)
	and InputController (Toggle Aim):
		AimSensitivity  0.2-3 (1)  look speed while zoomed x this, on top of the FOV-matched zoom look scale
		                           (CameraController:GetZoomLookScale; the device sensitivity still applies under it)
		AimFovScale     0-1 (1)    the share of each gun's zoom FOV kick (WeaponConfig Zoom.FovKick) the camera uses:
		                           0 = no narrowing, 1 = the gun's own. Camera only: the server's zoom accuracy
		                           (Zoom.Factor / SpreadScale), the zoom's boom and a charger's charge zoom never read it
		ToggleAim       false      true: a right click (or a key Zoom is bound to) latches Zoom like the pad's stick click
		                           and the touch ZOOM button do (InputProcessor settings.ToggleAim)
	At the defaults the zoom is exactly as before.

	Rollback: this module's attribute AimSettingsEnabled = false ignores all three (the defaults apply; InputController
	re-applies Toggle Aim at once, WeaponController reads it every frame). nil / true = on.

		AimSettings.Attribute                                    "AimSettingsEnabled"
		AimSettings.IsEnabled(holder?): boolean                  holder's (default: this module's) AimSettingsEnabled ~= false
		AimSettings.SwitchChanged(callback): RBXScriptConnection the switch was flipped
		AimSettings.Read(getValue, enabled): (sensitivity, fovScale, toggleAim)
		                                                         the effective values: today's when off or for a field
		                                                         SettingsConfig lacks, a non-number = its default, numbers
		                                                         clamped to SettingsConfig's range
		AimSettings.Current(): (sensitivity, fovScale, toggleAim)
		                                                         Read(SettingsController:GetValue, IsEnabled()) (client only)
		AimSettings.ScaleKick(kick, fovScale): number            the zoom kick the camera uses (Zoom.ScaleKick)
		AimSettings.LookScale(matched, sensitivity): number      the zoomed look scale x the sensitivity (>= 0)
	Owner: settings-zoom session (2026-10-15). Spec: Tests/InputCamera/AimSettings.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SettingsConfig = require(ReplicatedStorage.Shared.Config.SettingsConfig)
local Zoom = require(ReplicatedStorage.Shared.Weapons.Zoom)

type Getter = (key: string) -> any

local ATTRIBUTE = "AimSettingsEnabled"
local FIELDS = SettingsConfig.Fields
-- today's zoom: the FOV-matched look speed, each gun's full kick, the mouse holds
local TODAY_SENSITIVITY = 1
local TODAY_FOV_SCALE = 1
local TODAY_TOGGLE_AIM = false

local liveGetter: Getter? = nil

local AimSettings = {}
AimSettings.Attribute = ATTRIBUTE

local function readNumber(getValue: Getter, key: string, today: number): number
	local spec = FIELDS[key]
	if spec == nil then
		return today
	end
	local value = getValue(key)
	if type(value) ~= "number" or value ~= value then
		return if type(spec.Default) == "number" then spec.Default else today
	end
	return math.clamp(value, spec.Min or value, spec.Max or value)
end

function AimSettings.IsEnabled(holder: Instance?): boolean
	local target: Instance = holder or script
	return target:GetAttribute(ATTRIBUTE) ~= false
end

function AimSettings.SwitchChanged(callback: () -> ()): RBXScriptConnection
	return script:GetAttributeChangedSignal(ATTRIBUTE):Connect(callback)
end

function AimSettings.Read(getValue: Getter, enabled: boolean): (number, number, boolean)
	if not enabled then
		return TODAY_SENSITIVITY, TODAY_FOV_SCALE, TODAY_TOGGLE_AIM
	end
	local toggleAim = if FIELDS.ToggleAim ~= nil then getValue("ToggleAim") == true else TODAY_TOGGLE_AIM
	return readNumber(getValue, "AimSensitivity", TODAY_SENSITIVITY), readNumber(getValue, "AimFovScale", TODAY_FOV_SCALE), toggleAim
end

function AimSettings.Current(): (number, number, boolean)
	if not AimSettings.IsEnabled() then
		return TODAY_SENSITIVITY, TODAY_FOV_SCALE, TODAY_TOGGLE_AIM
	end
	local getter = liveGetter
	if getter == nil then
		local SettingsController = require(script.Parent.Parent.SettingsController) :: any
		local function get(key: string): any
			return SettingsController:GetValue(key)
		end
		getter = get
		liveGetter = get
	end
	return AimSettings.Read(getter :: Getter, true)
end

function AimSettings.ScaleKick(kick: number, fovScale: number): number
	return Zoom.ScaleKick(kick, fovScale)
end

function AimSettings.LookScale(matched: number, sensitivity: number): number
	return math.max(matched * sensitivity, 0)
end

return table.freeze(AimSettings)
