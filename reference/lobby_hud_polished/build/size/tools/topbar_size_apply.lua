-- (2026-11-03, later) the user: "make the Settings Button with all the buttons above the leaderboard just a little bit
-- bigger": StarterGui.UI.LobbyScreen TopBarSize 1.25 -> 1.4, StatusSize 1.25 (new: the status line keeps its size; it
-- followed TopBarSize). 1.4 is the most the gear can grow before it reaches the leaderboard's header (12 design px apart).
-- Undo: TopBarSize 1.25 and remove StatusSize. DRY = true only reports.
local DRY = false
local gui = game:GetService("StarterGui").UI:FindFirstChild("LobbyScreen")
assert(gui ~= nil and gui:GetAttribute("Version") == "LobbyHUDNewPolished", "UI.LobbyScreen is not the LobbyHUDNewPolished template")
local line = string.format("TopBarSize %s -> 1.4, StatusSize %s -> 1.25", tostring(gui:GetAttribute("TopBarSize")), tostring(gui:GetAttribute("StatusSize")))
if DRY then
	return "DRY RUN ok: " .. line
end
local CHS = game:GetService("ChangeHistoryService")
local rec = CHS:TryBeginRecording("LobbyHUD TopBarSize 1.4")
gui:SetAttribute("TopBarSize", 1.4)
gui:SetAttribute("StatusSize", 1.25)
if rec then
	CHS:FinishRecording(rec, Enum.FinishRecordingOperation.Commit)
end
return "applied: " .. line
