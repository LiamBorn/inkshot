-- Select A Mode go-live (2026-11-17; adapted from the 11-13 Gamemode Selector swap.lua)
-- UI.GamemodesScreen (Version=GamemodeSelector) -> Drafts.GamemodesScreen_Selector (the rollback; its four specs keep
-- running on it there); Drafts.GamemodesScreen_SelectAMode (Version=SelectAMode) -> UI.GamemodesScreen (the same name
-- keeps Keys, ScreenPolicy 45 / Menu / OpenWipe, LobbyFlow, the 27-screen specs and TeleportScreen). Undo: rollback.lua.
local DRY = false
local CHS = game:GetService("ChangeHistoryService")
local ui = game:GetService("StarterGui"):FindFirstChild("UI")
assert(ui ~= nil, "no StarterGui.UI")
local drafts = ui:FindFirstChild("Drafts")
assert(drafts ~= nil, "no StarterGui.UI.Drafts")
local outgoing = ui:FindFirstChild("GamemodesScreen")
local incoming = drafts:FindFirstChild("GamemodesScreen_SelectAMode")
assert(outgoing ~= nil and outgoing:IsA("ScreenGui") and outgoing:GetAttribute("Version") == "GamemodeSelector",
	"UI.GamemodesScreen is not the expected one (Version = GamemodeSelector)")
assert(incoming ~= nil and incoming:IsA("ScreenGui") and incoming:GetAttribute("Version") == "SelectAMode",
	"Drafts.GamemodesScreen_SelectAMode is missing or not the expected one (Version = SelectAMode)")
assert(drafts:FindFirstChild("GamemodesScreen_Selector") == nil, "Drafts.GamemodesScreen_Selector already exists")
local plan = "UI.GamemodesScreen -> Drafts.GamemodesScreen_Selector; Drafts.GamemodesScreen_SelectAMode -> UI.GamemodesScreen"
if DRY then
	return "DRY RUN ok: would move " .. plan
end
local rec = CHS:TryBeginRecording("Select A Mode live")
local ok, err = pcall(function()
	local enabled, reset, order = outgoing.Enabled, outgoing.ResetOnSpawn, outgoing.DisplayOrder
	outgoing.Name = "GamemodesScreen_Selector"
	outgoing.Parent = drafts
	incoming.Enabled = enabled
	incoming.ResetOnSpawn = reset
	incoming.DisplayOrder = order
	incoming.Name = "GamemodesScreen"
	incoming:SetAttribute("LiveSince", "2026-11-17 (Select A Mode build; reference/select_a_mode_plan/build)")
	incoming.Parent = ui
end)
if rec then
	CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
assert(ok, err)
return "moved " .. plan
