-- FinalV5 piece D (damage numbers), 2026-11-18: the CombatTextScreen template's switch attributes. Idempotent; paste inline
-- in Edit (HTTP is blocked). Nothing else in the template changes: the Video look's number (VideoHit) is built in code
-- by CombatTextScreen at its first use, like PopHit.
--   DamageNumbers.Look       stays "Pop" (the rollback, and what Hud/HudScreens expects)
--   DamageNumbers.AutoVideo  true = the Video look comes on by itself while the GameplayHUDScreen beside this screen is
--                            FinalV5 (CombatTextScreen.VideoHuds); false = Pop stays on FinalV5 too (the numbers-only
--                            rollback). Absent = true.
--   DamageNumbers.VideoNote  what the switch does, for whoever opens the template
local holder = game.StarterGui.UI.CombatTextScreen.Screen.DamageNumbers
assert(holder:GetAttribute("Look") == "Pop", "DamageNumbers.Look is " .. tostring(holder:GetAttribute("Look")))
holder:SetAttribute("AutoVideo", true)
holder:SetAttribute("VideoNote", "2026-11-18 FinalV5 (reference/gameplay_ui_build/damage/CHANGES.md): the Video look"
	.. " (Luckiest Guy, one running total per enemy, pink body / cream -> yellow headshot, x1.25 pop + white flash, settles"
	.. " to x0.65, holds 1.5 s, fades 0.2 s; the splat pinned in its hit colour) comes on BY ITSELF while the"
	.. " GameplayHUDScreen beside this screen has Version FinalV5. Look = \"Video\" forces it beside any HUD;"
	.. " AutoVideo = false keeps Pop on FinalV5 too (the rollback of the numbers alone); the HUD's own rollback"
	.. " (FinalV4) brings Pop back with no attribute to set.")
return string.format("DamageNumbers: Look=%s AutoVideo=%s VideoNote=%d chars", tostring(holder:GetAttribute("Look")),
	tostring(holder:GetAttribute("AutoVideo")), #tostring(holder:GetAttribute("VideoNote")))
