-- (2026-11-03, evening) the user: "Put the end of the Settings Bar aligned with the edge of the right side of the
-- Leaderboard. Just keep the same Y-Axis Position, just Change the X-Axis": StarterGui.UI.LobbyScreen TopBarAlign
-- "Leaderboard" (HudCorner grows the top bar from the leaderboard header's right edge, so the bar's right end stays in
-- line with it at any size; the status line follows). Undo: TopBarAlign "Figma" (or remove it). DRY = true only reports.
local DRY = false
local gui = game:GetService("StarterGui").UI:FindFirstChild("LobbyScreen")
assert(gui ~= nil and gui:GetAttribute("Version") == "LobbyHUDNewPolished", "UI.LobbyScreen is not the LobbyHUDNewPolished template")
local line = "TopBarAlign " .. tostring(gui:GetAttribute("TopBarAlign")) .. " -> Leaderboard"
if DRY then
	return "DRY RUN ok: " .. line
end
local CHS = game:GetService("ChangeHistoryService")
local rec = CHS:TryBeginRecording("LobbyHUD TopBarAlign Leaderboard")
gui:SetAttribute("TopBarAlign", "Leaderboard")
if rec then
	CHS:FinishRecording(rec, Enum.FinishRecordingOperation.Commit)
end
return "applied: " .. line
