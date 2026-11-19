-- (2026-11-05, later) the user: "1. Remove the red notification bubbles around the icons on the bottom bar 2. Move the
-- currency, bottom bar, and spawn button down more": StarterGui.UI.LobbyScreen gui Badges = false (HudPolished never
-- shows a badge) and BottomDrop = 18 (design px: the bar + SPAWN + party together and the coins sit lower, scaled
-- with their sizes, capped above the bottom edge). Undo: remove both attributes. DRY = true only reports.
local DRY = false
local gui = game:GetService("StarterGui").UI:FindFirstChild("LobbyScreen")
assert(gui ~= nil and gui:GetAttribute("Version") == "LobbyHUDNewPolished", "UI.LobbyScreen is not the LobbyHUDNewPolished template")
local line = "Badges " .. tostring(gui:GetAttribute("Badges")) .. " -> false, BottomDrop " .. tostring(gui:GetAttribute("BottomDrop")) .. " -> 18"
if DRY then
	return "DRY RUN ok: " .. line
end
local CHS = game:GetService("ChangeHistoryService")
local rec = CHS:TryBeginRecording("LobbyHUD Badges false + BottomDrop 18")
gui:SetAttribute("Badges", false)
gui:SetAttribute("BottomDrop", 18)
if rec then
	CHS:FinishRecording(rec, Enum.FinishRecordingOperation.Commit)
end
return "applied: " .. line
