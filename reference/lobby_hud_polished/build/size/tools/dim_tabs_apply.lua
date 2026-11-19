-- (2026-11-03, later) the user: "Make the bottom middle buttons visible at all times remove the transparency":
-- StarterGui.UI.LobbyScreen DimTabs = false (HudPolished 99498: resting tab icons 100 %, labels #E8F4FF; unset / true =
-- Figma's 27 % icons + grey labels). Undo: DimTabs = true (or remove it). DRY = true only reports.
local DRY = false
local gui = game:GetService("StarterGui").UI:FindFirstChild("LobbyScreen")
assert(gui ~= nil and gui:GetAttribute("Version") == "LobbyHUDNewPolished", "UI.LobbyScreen is not the LobbyHUDNewPolished template")
local line = "DimTabs " .. tostring(gui:GetAttribute("DimTabs")) .. " -> false"
if DRY then
	return "DRY RUN ok: " .. line
end
local CHS = game:GetService("ChangeHistoryService")
local rec = CHS:TryBeginRecording("LobbyHUD DimTabs false")
gui:SetAttribute("DimTabs", false)
if rec then
	CHS:FinishRecording(rec, Enum.FinishRecordingOperation.Commit)
end
return "applied: " .. line
