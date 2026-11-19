-- HUD cleanup rollback (2026-10-28): puts the quest banner's CoverParts back to the list it had before the cleanup
-- (kept as CoverPartsPreFinal). Run in Edit with execute_luau or the command bar.
local q = game.StarterGui.UI.QuestCompletedScreen
local old = q:GetAttribute("CoverPartsPreFinal")
assert(type(old) == "string" and old ~= "", "no CoverPartsPreFinal on QuestCompletedScreen")
q:SetAttribute("CoverParts", old)
return "CoverParts = " .. old
