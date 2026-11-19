-- (2026-11-03, later) the user, on the open top bar: "Scale it to be a bit bigger": StarterGui.UI.LobbyScreen
-- TopBarSize 1.4 -> 1.6 (HudCorner 91466 keeps the leaderboard 8 top bar px under the pill at rest, so it moves down
-- ~13 design px on PC). StatusSize stays 1.25. Undo: TopBarSize 1.4. DRY = true only reports.
local DRY = false
local gui = game:GetService("StarterGui").UI:FindFirstChild("LobbyScreen")
assert(gui ~= nil and gui:GetAttribute("Version") == "LobbyHUDNewPolished", "UI.LobbyScreen is not the LobbyHUDNewPolished template")
local line = string.format("TopBarSize %s -> 1.6 (StatusSize %s)", tostring(gui:GetAttribute("TopBarSize")), tostring(gui:GetAttribute("StatusSize")))
if DRY then
	return "DRY RUN ok: " .. line
end
local CHS = game:GetService("ChangeHistoryService")
local rec = CHS:TryBeginRecording("LobbyHUD TopBarSize 1.6")
gui:SetAttribute("TopBarSize", 1.6)
if rec then
	CHS:FinishRecording(rec, Enum.FinishRecordingOperation.Commit)
end
return "applied: " .. line
