-- (2026-11-18, build/newlobby/CHANGES.md) Swap the new lobby in (Figma NewInkShot 2214:2094):
--   1. UI.LobbyScreen (the white PLAY + Missions Panel lobby) -> Drafts.LobbyScreen_PolishedMissions (parked, Enabled
--      false); Drafts.LobbyScreen_NewLobby -> UI.LobbyScreen. Every gui attribute the live screen has is copied onto the
--      new one first, except the new lobby's own (OWN).
--   2. UI.MatchmakingScreen's Matching Bar in Luckiest Guy (the user: "Change the fonts within the Lobby to be Luckiest
--      Guy"): the 1v1 / status / clock labels, your Luckiest Guy X picture (Figma 2214:2094's Cancel Button X), gui
--      TextFont = "Luckiest" (MatchingBar then draws Figma's 60 / 30 / 40). The old values are kept on the parts
--      (FontBefore / ImageBefore / PositionBefore / SizeBefore) for rollback_newlobby.lua.
-- Edit mode only. DRY = true only reports.
local DRY = true
local UI = game:GetService("StarterGui"):WaitForChild("UI")
local drafts = UI:WaitForChild("Drafts")
local OWN = {
	Built = true, SpawnSize = true, SpawnDesign = true, LabelFont = true, TextFont = true, QuestsSize = true, QuestsPhoneSize = true,
	MissionsSize = true, MissionsPhoneSize = true, NewLobby = true,
}
local X_LG = "rbxassetid://102448782818403"
local live = UI:FindFirstChild("LobbyScreen")
local new = drafts:FindFirstChild("LobbyScreen_NewLobby")
assert(live ~= nil and live:GetAttribute("Version") == "LobbyHUDNewPolished", "UI.LobbyScreen is not LobbyHUDNewPolished")
assert((live :: any).Screen:FindFirstChild("Quests") == nil, "UI.LobbyScreen already has the Quest Progress")
assert(new ~= nil and (new :: any).Screen:FindFirstChild("Quests") ~= nil, "Drafts.LobbyScreen_NewLobby missing")
assert(drafts:FindFirstChild("LobbyScreen_PolishedMissions") == nil, "Drafts.LobbyScreen_PolishedMissions already exists")
local mm = UI:FindFirstChild("MatchmakingScreen")
local pose = if mm ~= nil and mm:FindFirstChild("Screen") ~= nil and (mm :: any).Screen:FindFirstChild("Bar") ~= nil then (mm :: any).Screen.Bar:FindFirstChild("Pose") else nil
assert(pose ~= nil, "no UI.MatchmakingScreen.Screen.Bar.Pose")
local labels = { pose.Card.Mode, pose.Panel.Status, pose.Panel.Clock }
local x = pose.CancelBtn.X :: ImageLabel
local synced = {}
for key, value in live:GetAttributes() do
	if not OWN[key] and new:GetAttribute(key) ~= value then
		table.insert(synced, key .. "=" .. tostring(value))
	end
end
local line = "attributes to copy from live: " .. (if #synced > 0 then table.concat(synced, ", ") else "none")
	.. " | Matching Bar: 3 labels -> Luckiest Guy, X " .. x.Image .. " -> " .. X_LG .. ", TextFont"
if DRY then
	return "DRY RUN ok | " .. line
end
local CHS = game:GetService("ChangeHistoryService")
local rec = CHS:TryBeginRecording("LobbyHUD: swap the new lobby in")
for key, value in live:GetAttributes() do
	if not OWN[key] then
		new:SetAttribute(key, value)
	end
end
local enabled = live.Enabled
live.Enabled = false
live.Name = "LobbyScreen_PolishedMissions"
live.Parent = drafts
new.Name = "LobbyScreen"
new.Enabled = enabled
new.Parent = UI
local LG = Font.fromEnum(Enum.Font.LuckiestGuy)
for _, label in labels do
	label:SetAttribute("FontBefore", label.FontFace.Family)
	label.FontFace = LG
end
x:SetAttribute("ImageBefore", x.Image)
x:SetAttribute("PositionBefore", x.Position)
x:SetAttribute("SizeBefore", x.Size)
x.Image = X_LG
-- the Figma X's ink + shadow box (1139.75, 137.44, 55.4 x 63.4) in the 150 px button centred on (1168, 165)
x.Position = UDim2.fromScale(0.5 - 0.55 / 150, 0.5 + 4.14 / 150)
x.Size = UDim2.fromScale(55.4 / 150, 63.4 / 150)
mm:SetAttribute("TextFont", "Luckiest")
if rec then
	CHS:FinishRecording(rec, Enum.FinishRecordingOperation.Commit)
end
return "SWAPPED | " .. line
