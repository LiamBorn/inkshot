-- settings-zoom rollback (2026-10-15, InkShot Settings build): ignore Aiming Sensitivity, Aiming FOV Scale and Toggle Aim,
-- so the zoom is exactly what it was before (the settings stay saved; nothing reads them). Run in Studio Edit mode
-- (execute_luau or the command bar), then publish. In a running playtest, set the same attribute on the client copy
-- (Players.LocalPlayer.PlayerScripts.Client.Controllers.WeaponController.AimSettings): it applies at once.
-- Undo: set it back to true.
local module = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.WeaponController:FindFirstChild("AimSettings")
assert(module ~= nil, "WeaponController.AimSettings is missing")
module:SetAttribute("AimSettingsEnabled", false)
return "AimSettingsEnabled = false (today's zoom)"
