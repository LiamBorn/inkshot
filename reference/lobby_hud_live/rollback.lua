--[[
	rollback.lua (Lobby HUD build, 2026-10-12): puts the Group 367 lobby back.
	  StarterGui.UI.LobbyScreen (LobyHUD)                 -> StarterGui.UI.Drafts.LobbyHUDScreen
	  StarterGui.UI.Drafts.LobbyScreen_Group367           -> StarterGui.UI.LobbyScreen
	The code needs no change: LobbyScreen.new feature-detects the layout (Screen.Hotbar -> LobbyScreen.Hud), and the
	LobbyController / InputRouting / DataService additions are harmless with the old screen. One ChangeHistory step.
]]
local CHS = game:GetService("ChangeHistoryService")
local UI = game.StarterGui.UI
local live = UI:FindFirstChild("LobbyScreen")
local parked = UI.Drafts:FindFirstChild("LobbyScreen_Group367")
assert(live and live.Screen:FindFirstChild("Hotbar"), "the live lobby is not LobyHUD")
assert(parked, "Drafts.LobbyScreen_Group367 is missing")
assert(UI.Drafts:FindFirstChild("LobbyHUDScreen") == nil, "Drafts.LobbyHUDScreen already exists")
local rec = CHS:TryBeginRecording("Lobby HUD rollback")
local ok, err = pcall(function()
	live.Name = "LobbyHUDScreen"
	live.Parent = UI.Drafts
	parked.Name = "LobbyScreen"
	parked.Parent = UI
end)
if rec then
	CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
if not ok then
	error(err)
end
return "rolled back: live " .. tostring(UI.LobbyScreen:GetAttribute("FigmaNode"))
