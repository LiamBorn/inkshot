--!strict
--[[
	SettingsConfig — defaults and valid ranges for every PlayerSettings field (Types/Player).

	One source of truth for the client (SettingsController clamps and edits) and the server
	(DataService validates, clamps and persists). Defaults follow INKWAVE @ 53b9aa3 DEFAULT_SETTINGS.
	Owner: Chat 00 (moved here from DataService/SettingsSchema, Chat 20). Changes: request via handoff.
	Chat 27B (additive): UiVolume (AudioController's UI bus), ColorblindInks (client-side ink remap to
	TeamConfig.ColorblindPalette, visuals only) and OnboardingDone (the first-time tips were dismissed).
	A field with Hidden = true is persisted like any other but is not a player-facing option: the
	SETTINGS screen never lists it, so its "reset this tab" never touches it either.
	(2026-10-10, user request, additive) CameraView: "Third" (default) or "First" person (CameraController/FirstPerson).
]]

local Immutable = require(script.Parent.Parent.Core.Immutable)

export type FieldSpec = {
	Kind: "number" | "boolean" | "enum",
	Default: any,
	Min: number?,
	Max: number?,
	Values: { string }?,
	Hidden: boolean?, -- (Chat 27B) persisted state, not a menu option (OnboardingDone)
}

return Immutable.deepFreeze({
	Version = 1,
	Fields = {
		MouseSensitivity = { Kind = "number", Default = 1, Min = 0.2, Max = 3 },
		GamepadSensitivity = { Kind = "number", Default = 1, Min = 0.2, Max = 3 },
		TouchSensitivity = { Kind = "number", Default = 1, Min = 0.2, Max = 3 },
		InvertY = { Kind = "boolean", Default = false },
		FieldOfView = { Kind = "number", Default = 82, Min = 65, Max = 100 }, -- horizontal degrees (Hor+)
		ToggleSquid = { Kind = "boolean", Default = false }, -- hold by default (GAMEPLAY.md Q10)
		AimAssist = { Kind = "boolean", Default = true }, -- gamepad/touch only
		CameraShake = { Kind = "number", Default = 1, Min = 0, Max = 1 },
		MasterVolume = { Kind = "number", Default = 0.8, Min = 0, Max = 1 },
		MusicVolume = { Kind = "number", Default = 0.6, Min = 0, Max = 1 },
		SfxVolume = { Kind = "number", Default = 0.85, Min = 0, Max = 1 },
		UiVolume = { Kind = "number", Default = 0.85, Min = 0, Max = 1 }, -- menu / interface sounds (UI bus)
		GraphicsQuality = { Kind = "enum", Default = "Auto", Values = { "Auto", "Low", "Medium", "High" } },
		ShowFps = { Kind = "boolean", Default = false },
		ColorblindInks = { Kind = "boolean", Default = false }, -- visuals only: gameplay never changes
		OnboardingDone = { Kind = "boolean", Default = false, Hidden = true }, -- first-time tips dismissed
		-- (2026-10-10, user request) Third = behind the character (default), First = through its eyes (CameraController)
		CameraView = { Kind = "enum", Default = "Third", Values = { "Third", "First" } },
	} :: { [string]: FieldSpec },
})
