-- (2026-11-17, later) Drafts.GamemodesScreen_Selector was DELETED at the user's request ("Delete the old picker"):
-- rebuild it first (reference/gamemode_selector/build/import/code/build_selector.lua) or restore a place version.
-- Select A Mode rollback (2026-11-17): the live picker back to the 11-13 GamemodeSelector.
-- UI.GamemodesScreen (Version=SelectAMode) -> Drafts.GamemodesScreen_SelectAMode; Drafts.GamemodesScreen_Selector
-- (Version=GamemodeSelector) -> UI.GamemodesScreen. GamemodesController's dispatcher line for "SelectAMode" stays (it
-- binds only a gui with that Version); GamemodesMinimal.spec's finder keeps working either way.
local CHS = game:GetService("ChangeHistoryService")
local ui = game:GetService("StarterGui"):FindFirstChild("UI")
assert(ui ~= nil, "no StarterGui.UI")
local drafts = ui:FindFirstChild("Drafts")
assert(drafts ~= nil, "no StarterGui.UI.Drafts")
local outgoing = ui:FindFirstChild("GamemodesScreen")
local incoming = drafts:FindFirstChild("GamemodesScreen_Selector")
assert(outgoing ~= nil and outgoing:IsA("ScreenGui") and outgoing:GetAttribute("Version") == "SelectAMode",
	"UI.GamemodesScreen is not the Select A Mode screen")
assert(incoming ~= nil and incoming:IsA("ScreenGui") and incoming:GetAttribute("Version") == "GamemodeSelector",
	"Drafts.GamemodesScreen_Selector is missing")
assert(drafts:FindFirstChild("GamemodesScreen_SelectAMode") == nil, "Drafts.GamemodesScreen_SelectAMode already exists")
local rec = CHS:TryBeginRecording("Select A Mode rollback")
local ok, err = pcall(function()
	local enabled, reset, order = outgoing.Enabled, outgoing.ResetOnSpawn, outgoing.DisplayOrder
	outgoing.Name = "GamemodesScreen_SelectAMode"
	outgoing.Parent = drafts
	incoming.Enabled = enabled
	incoming.ResetOnSpawn = reset
	incoming.DisplayOrder = order
	incoming.Name = "GamemodesScreen"
	incoming.Parent = ui
end)
if rec then
	CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
assert(ok, err)
return "rolled back: the GamemodeSelector is UI.GamemodesScreen again"
