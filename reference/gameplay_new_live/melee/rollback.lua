-- Quick Melee rollback (GameplayNew melee, 2026-10-14). Run in Studio (Edit mode, execute_luau or the command bar).
--
-- SOFT (recommended, instant, nothing deleted): MeleeConfig's attribute Enabled = false. The client never swings
-- (WeaponController:TryMelee returns false, reason "Disabled"; the F / R3 / MELEE press does nothing) and the server
-- refuses every RequestMelee ("Disabled"). Set it back to true (or remove it) to turn the melee on again.
local config = game:GetService("ReplicatedStorage").Shared.Config.MeleeConfig
config:SetAttribute("Enabled", false)
return "MeleeConfig.Enabled = " .. tostring(config:GetAttribute("Enabled"))

-- HARD (only if the code itself must go): reverse every hunk in reference/gameplay_new_live/melee/hunks/*.py
-- (multi_edit with old_string = new, new_string = old, after a fresh script_read), then delete the new scripts:
--   ReplicatedStorage.Shared.Config.MeleeConfig, ReplicatedStorage.Shared.Weapons.MeleeMath,
--   ReplicatedStorage.Shared.Characters.MeleeMotion, ServerScriptService.Server.Services.WeaponService.Melee,
--   ServerStorage.Tests.Weapons["Melee.spec"].
-- The before/ folder holds the exact pre-melee sources (checksums in CHANGES.md) for a whole-file restore when no
-- other session has edited those scripts since.
