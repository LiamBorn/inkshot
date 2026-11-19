--!strict
--[[
	FlyConfig — admin fly mode tuning (CharacterDriver.StepFly / FlyVelocity, MovementController).
	The server turns fly on with the Player attribute Keys.PlayerAttributes.AdminFly; the keys are read
	raw by MovementController (InputConfig actions stay unchanged: the Glyphs and Coverage specs list
	every action). Move follows the camera in 3D; Up / Down add vertical; Fast picks FastSpeed.
	Owner: movement helper, admin panel 2026-10-08 (reference/admin_panel/CONTRACT.md §6).
]]

local Immutable = require(script.Parent.Parent.Core.Immutable)

export type FlyConfig = {
	Speed: number,
	FastSpeed: number,
	Acceleration: number,
	Keys: { Up: { Enum.KeyCode }, Down: { Enum.KeyCode }, Fast: { Enum.KeyCode } },
	Buttons: { Up: { Enum.KeyCode }, Down: { Enum.KeyCode }, Fast: { Enum.KeyCode } },
}

local config: FlyConfig = {
	Speed = 40, -- studs/s cruising (Run.TopSpeed is 24)
	FastSpeed = 110, -- studs/s while Fast is held
	Acceleration = 8, -- 1/s: the velocity eases toward the wanted one (63 % after 1/8 s)

	-- Keyboard (UserInputService:IsKeyDown). The Jump action (touch button, ButtonA) also goes up.
	Keys = {
		Up = { Enum.KeyCode.Space },
		Down = { Enum.KeyCode.LeftControl },
		Fast = { Enum.KeyCode.LeftShift },
	},
	-- Gamepad 1 (UserInputService:IsGamepadButtonDown); ButtonL3 is free in InputConfig.
	Buttons = {
		Up = { Enum.KeyCode.ButtonA },
		Down = { Enum.KeyCode.ButtonL3 },
		Fast = { Enum.KeyCode.ButtonL2 },
	},
}

return Immutable.deepFreeze(config)
