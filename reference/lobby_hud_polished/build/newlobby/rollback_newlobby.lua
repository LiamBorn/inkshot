-- (2026-11-18, build/newlobby/CHANGES.md) Roll the new lobby back:
--   1. UI.LobbyScreen (with Screen.Quests) -> Drafts.LobbyScreen_NewLobby; Drafts.LobbyScreen_PolishedMissions (the white
--      PLAY + Missions Panel lobby) -> UI.LobbyScreen. No code change needed (HudPolished binds HudMissions when the
--      template has Screen.Missions and no Screen.Quests; the white PLAY's Fill has no ShineMask; LabelFont "Fredoka").
--   2. UI.MatchmakingScreen's Matching Bar back to FredokaOne and the old X (from FontBefore / ImageBefore /
--      PositionBefore / SizeBefore), gui TextFont removed.
-- Edit mode only. DRY = true only reports.
local DRY = true
local UI = game:GetService("StarterGui"):WaitForChild("UI")
local drafts = UI:WaitForChild("Drafts")
local live = UI:FindFirstChild("LobbyScreen")
local old = drafts:FindFirstChild("LobbyScreen_PolishedMissions")
assert(live ~= nil and (live :: any).Screen:FindFirstChild("Quests") ~= nil, "UI.LobbyScreen has no Quest Progress")
assert(old ~= nil, "Drafts.LobbyScreen_PolishedMissions missing")
assert(drafts:FindFirstChild("LobbyScreen_NewLobby") == nil, "Drafts.LobbyScreen_NewLobby already exists")
local mm = UI:FindFirstChild("MatchmakingScreen")
local pose = (mm :: any).Screen.Bar.Pose
local labels = { pose.Card.Mode, pose.Panel.Status, pose.Panel.Clock }
local x = pose.CancelBtn.X :: ImageLabel
if DRY then
	return "DRY RUN ok: would put the white PLAY + Missions Panel lobby back, and the Matching Bar's FredokaOne + old X (" .. tostring(x:GetAttribute("ImageBefore")) .. ")"
end
local CHS = game:GetService("ChangeHistoryService")
local rec = CHS:TryBeginRecording("LobbyHUD: new lobby rollback")
local enabled = live.Enabled
live.Enabled = false
live.Name = "LobbyScreen_NewLobby"
live.Parent = drafts
old.Name = "LobbyScreen"
old.Enabled = enabled
old.Parent = UI
for _, label in labels do
	local family = label:GetAttribute("FontBefore")
	label.FontFace = Font.new(if type(family) == "string" then family else "rbxasset://fonts/families/FredokaOne.json")
	label:SetAttribute("FontBefore", nil)
end
for _, key in { "Image", "Position", "Size" } do
	local before = x:GetAttribute(key .. "Before")
	if before ~= nil then
		(x :: any)[key] = before
		x:SetAttribute(key .. "Before", nil)
	end
end
mm:SetAttribute("TextFont", nil)
if rec then
	CHS:FinishRecording(rec, Enum.FinishRecordingOperation.Commit)
end
return "ROLLED BACK: the white PLAY + Missions Panel lobby is live; the Matching Bar is FredokaOne again"
