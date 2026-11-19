-- (2026-11-12, build/missions/CHANGES.md) Roll the Missions Panel back: UI.LobbyScreen (with Screen.Missions) ->
-- Drafts.LobbyScreen_PolishedMissions, Drafts.LobbyScreen_PolishedNoMissions -> UI.LobbyScreen. No code change needed
-- (HudPolished binds no panel when the template has no Screen.Missions). Edit mode only. DRY = true only reports.
local DRY = true
local UI = game:GetService("StarterGui"):WaitForChild("UI")
local drafts = UI:WaitForChild("Drafts")
local live = UI:FindFirstChild("LobbyScreen")
local old = drafts:FindFirstChild("LobbyScreen_PolishedNoMissions")
assert(live ~= nil and (live :: any).Screen:FindFirstChild("Missions") ~= nil, "UI.LobbyScreen has no Missions Panel")
assert(old ~= nil, "Drafts.LobbyScreen_PolishedNoMissions missing")
assert(drafts:FindFirstChild("LobbyScreen_PolishedMissions") == nil, "Drafts.LobbyScreen_PolishedMissions already exists")
if DRY then
	return "DRY RUN ok: would put the lobby without the Missions Panel back"
end
local CHS = game:GetService("ChangeHistoryService")
local rec = CHS:TryBeginRecording("LobbyHUD: Missions Panel rollback")
local enabled = live.Enabled
live.Enabled = false
live.Name = "LobbyScreen_PolishedMissions"
live.Parent = drafts
old.Name = "LobbyScreen"
old.Enabled = enabled
old.Parent = UI
if rec then
	CHS:FinishRecording(rec, Enum.FinishRecordingOperation.Commit)
end
return "ROLLED BACK: the lobby without the Missions Panel is live"
