-- GameplayHUDNew input rollback (2026-10-16): the Special back on 4 (Gameplay only) / Q, B always emotes.
-- Read when InputConfig loads, so it applies on the next join (or the next playtest). Undo: set it back to true.
game.ReplicatedStorage.Shared.Config.InputConfig:SetAttribute("HudNewInput", false)
return "HudNewInput = false"
