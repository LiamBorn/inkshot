-- (2026-11-06, build/play/CHANGES.md) Roll the PLAY button back to the jelly SPAWN: UI.LobbyScreen (SpawnDesign "Play") ->
-- Drafts.LobbyScreen_PolishedPlay, Drafts.LobbyScreen_PolishedJelly -> UI.LobbyScreen. No code change needed (without the
-- PLAY parts and attributes HudPolished draws the jelly exactly as before). Edit mode only. DRY = true only reports.
local DRY = true
local UI = game:GetService("StarterGui"):WaitForChild("UI")
local drafts = UI:WaitForChild("Drafts")
local live = UI:FindFirstChild("LobbyScreen")
local old = drafts:FindFirstChild("LobbyScreen_PolishedJelly")
assert(live ~= nil and live:GetAttribute("SpawnDesign") == "Play", "UI.LobbyScreen is not the PLAY version")
assert(old ~= nil, "Drafts.LobbyScreen_PolishedJelly missing")
assert(drafts:FindFirstChild("LobbyScreen_PolishedPlay") == nil, "Drafts.LobbyScreen_PolishedPlay already exists")
if DRY then
	return "DRY RUN ok: would put the jelly SPAWN back"
end
local CHS = game:GetService("ChangeHistoryService")
local rec = CHS:TryBeginRecording("LobbyHUD: PLAY button rollback")
local enabled = live.Enabled
live.Enabled = false
live.Name = "LobbyScreen_PolishedPlay"
live.Parent = drafts
old.Name = "LobbyScreen"
old.Enabled = enabled
old.Parent = UI
if rec then
	CHS:FinishRecording(rec, Enum.FinishRecordingOperation.Commit)
end
return "ROLLED BACK: the jelly SPAWN is live"
