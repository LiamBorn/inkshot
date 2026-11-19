-- FinalV5 swap (2026-11-18, reference/gameplay_ui_build/CHANGES.md): Drafts.GameplayHUDScreen_FinalV5 goes live as
-- UI.GameplayHUDScreen; the FinalV4 template is parked as Drafts.GameplayHUDScreen_FinalV4 (rollback.lua swaps back).
-- No code change: every binder change is feature-detected on the template. Run in Edit (paste inline; HTTP is blocked).
local UI = game.StarterGui.UI
local live = UI:FindFirstChild("GameplayHUDScreen")
local draft = UI.Drafts:FindFirstChild("GameplayHUDScreen_FinalV5")
assert(live and live:GetAttribute("Version") == "FinalV4", "live is not FinalV4: " .. tostring(live and live:GetAttribute("Version")))
assert(draft and draft:GetAttribute("Version") == "FinalV5", "no FinalV5 draft")
assert(not UI.Drafts:FindFirstChild("GameplayHUDScreen_FinalV4"), "a parked FinalV4 already exists")
local enabled = live.Enabled
live.Name = "GameplayHUDScreen_FinalV4"
live.Enabled = false
live.Parent = UI.Drafts
draft.Name = "GameplayHUDScreen"
draft.Enabled = enabled
draft.Parent = UI
return "swapped: live = " .. tostring(UI.GameplayHUDScreen:GetAttribute("Version")) .. ", parked = " .. tostring(UI.Drafts.GameplayHUDScreen_FinalV4:GetAttribute("Version"))
