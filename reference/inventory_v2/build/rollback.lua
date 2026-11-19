-- Inventory v2 rollback: the temp frame back as StarterGui.UI.InventoryScreen, the Figma Inventory back to
-- Drafts.InventoryScreen_V2. No code change needed: InventoryController.InventoryScreen (the dispatcher) binds
-- InventoryScreenV1 for the temp frame. Undo with swap.lua.
local CHS = game:GetService("ChangeHistoryService")
local ui = game.StarterGui.UI
local drafts = ui.Drafts
local live = ui:FindFirstChild("InventoryScreen")
local temp = drafts:FindFirstChild("InventoryScreen_Temp")
assert(live ~= nil and live:GetAttribute("Version") == "InventoryV2", "the live InventoryScreen is not the v2 one")
assert(temp ~= nil and temp:GetAttribute("Design") == "InventoryTemp", "Drafts.InventoryScreen_Temp is missing")
assert(drafts:FindFirstChild("InventoryScreen_V2") == nil, "Drafts.InventoryScreen_V2 already exists")
local rec = CHS:TryBeginRecording("Inventory v2 rollback")
local ok, err = pcall(function()
	live.Name = "InventoryScreen_V2"
	live.Parent = drafts
	temp.Enabled = false
	temp.Name = "InventoryScreen"
	temp.Parent = ui
end)
if rec then
	CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
assert(ok, err)
return "rolled back: live " .. tostring(ui.InventoryScreen:GetAttribute("Design"))
