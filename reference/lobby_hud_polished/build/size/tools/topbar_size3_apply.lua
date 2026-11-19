-- (2026-11-03, evening) the user: "Make the settings bar just a little bit bigger": StarterGui.UI.LobbyScreen TopBarSize
-- 1.6 -> 1.75 (HudCorner keeps the leaderboard 8 top bar px under the pill). Undo: TopBarSize 1.6. DRY = true only reports.
local DRY = false
local gui = game:GetService("StarterGui").UI:FindFirstChild("LobbyScreen")
assert(gui ~= nil and gui:GetAttribute("Version") == "LobbyHUDNewPolished", "UI.LobbyScreen is not the LobbyHUDNewPolished template")
local line = "TopBarSize " .. tostring(gui:GetAttribute("TopBarSize")) .. " -> 1.75"
if DRY then
	return "DRY RUN ok: " .. line
end
local CHS = game:GetService("ChangeHistoryService")
local rec = CHS:TryBeginRecording("LobbyHUD TopBarSize 1.75")
gui:SetAttribute("TopBarSize", 1.75)
if rec then
	CHS:FinishRecording(rec, Enum.FinishRecordingOperation.Commit)
end
return "applied: " .. line
