-- GameplayHUDNew crosshair rollback (2026-10-16). Each switch is independent; run the lines you need in Studio
-- (Edit mode), then save/publish. They are attributes on the CrosshairRig module (cloned to every client).
local rig = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.CrosshairRig
rig:SetAttribute("SoftEdge", false) -- D23 off: the 10-12 navy outline (1.4 px, 0.2), sniper brackets 2.8
rig:SetAttribute("Bubbles", false) -- D24 off: no recharge bubbles
rig:SetAttribute("HitTint", false) -- D22 off: only the tick marks colour on a hit
-- Undo: rig:SetAttribute(name, nil). Full revert of the code: push build/crosshair/before/*.lua back (checksums in CHANGES.md).
return "crosshair switches off"
