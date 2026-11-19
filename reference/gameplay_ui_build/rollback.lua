-- FinalV5 rollback (2026-11-18): Drafts.GameplayHUDScreen_FinalV4 goes back live; FinalV5 is parked as
-- Drafts.GameplayHUDScreen_FinalV5. No code change (FinalV4 binds the 11-09 HUD exactly as before). swap.lua redoes it.
local UI = game.StarterGui.UI
local live = UI:FindFirstChild("GameplayHUDScreen")
local parked = UI.Drafts:FindFirstChild("GameplayHUDScreen_FinalV4")
assert(live and live:GetAttribute("Version") == "FinalV5", "live is not FinalV5: " .. tostring(live and live:GetAttribute("Version")))
assert(parked and parked:GetAttribute("Version") == "FinalV4", "no parked FinalV4")
assert(not UI.Drafts:FindFirstChild("GameplayHUDScreen_FinalV5"), "a parked FinalV5 already exists")
local enabled = live.Enabled
live.Name = "GameplayHUDScreen_FinalV5"
live.Enabled = false
live.Parent = UI.Drafts
parked.Name = "GameplayHUDScreen"
parked.Enabled = enabled
parked.Parent = UI
return "rolled back: live = " .. tostring(UI.GameplayHUDScreen:GetAttribute("Version"))
