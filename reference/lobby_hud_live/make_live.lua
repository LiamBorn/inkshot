--[[
	make_live.lua (Lobby HUD build, 2026-10-12): the LobyHUD screen becomes the live lobby.
	  StarterGui.UI.LobbyScreen (Figma Group 367)  -> StarterGui.UI.Drafts.LobbyScreen_Group367 (parked, the rollback)
	  StarterGui.UI.Drafts.LobbyHUDScreen          -> StarterGui.UI.LobbyScreen
	The name LobbyScreen (Keys.UiScreens / ScreenPolicy / the specs) is unchanged. Refuses unless the live screen is
	Group 367 (Screen.BottomPlates), the draft is LobyHUD (Screen.Hotbar) and nothing is parked under that name yet.
	One ChangeHistory step (pcall). Rollback: rollback.lua.
]]
local CHS = game:GetService("ChangeHistoryService")
local UI = game.StarterGui.UI
local live = UI:FindFirstChild("LobbyScreen")
local draft = UI.Drafts:FindFirstChild("LobbyHUDScreen")
assert(live and live.Screen:FindFirstChild("BottomPlates"), "the live lobby is not Group 367")
assert(draft and draft.Screen:FindFirstChild("Hotbar"), "Drafts.LobbyHUDScreen is missing")
assert(UI.Drafts:FindFirstChild("LobbyScreen_Group367") == nil, "Drafts.LobbyScreen_Group367 already exists")
local rec = CHS:TryBeginRecording("Lobby HUD live")
local ok, err = pcall(function()
	live.Enabled = false
	live.Name = "LobbyScreen_Group367"
	live.Parent = UI.Drafts
	draft.Name = "LobbyScreen"
	draft.Enabled = false -- as the screen it replaces (UiScreens shows it)
	draft:SetAttribute("FigmaNode", "Splatoon UI › Gameplay HUD › LobyHUD (708:146)")
	draft:SetAttribute("LiveSince", "2026-10-12")
	draft.Parent = UI
end)
if rec then
	CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
if not ok then
	error(err)
end
return "live: " .. UI.LobbyScreen:GetAttribute("FigmaNode") .. " | parked: " .. UI.Drafts.LobbyScreen_Group367:GetAttribute("FigmaNode")
