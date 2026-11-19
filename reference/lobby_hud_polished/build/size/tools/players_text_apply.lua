-- (2026-11-03, later) the user: "Make the font in the leaderboard a little bit bigger": StarterGui.UI.LobbyScreen
-- PlayersTextSize = 1.2 (HudCorner 91977: names, wins and the "PLAYERS [n / max]" title x1.2 inside their rows, each on
-- its row's centre line; the list itself keeps PlayersSize 1.3). Undo: remove PlayersTextSize (or set 1). DRY = true only reports.
local DRY = false
local gui = game:GetService("StarterGui").UI:FindFirstChild("LobbyScreen")
assert(gui ~= nil and gui:GetAttribute("Version") == "LobbyHUDNewPolished", "UI.LobbyScreen is not the LobbyHUDNewPolished template")
local line = "PlayersTextSize " .. tostring(gui:GetAttribute("PlayersTextSize")) .. " -> 1.2"
if DRY then
	return "DRY RUN ok: " .. line
end
local CHS = game:GetService("ChangeHistoryService")
local rec = CHS:TryBeginRecording("LobbyHUD PlayersTextSize 1.2")
gui:SetAttribute("PlayersTextSize", 1.2)
if rec then
	CHS:FinishRecording(rec, Enum.FinishRecordingOperation.Commit)
end
return "applied: " .. line
