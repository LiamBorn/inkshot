-- Inventory v2 go-live (2026-10-14): the temp frame -> Drafts.InventoryScreen_Temp, the Figma Inventory
-- (Drafts.InventoryScreen_V2) -> StarterGui.UI.InventoryScreen. Same name, so Keys.UiScreens / ScreenPolicy / the
-- screen-count specs stay valid; InventoryController.InventoryScreen (the dispatcher) binds V2 for it.
local CHS = game:GetService("ChangeHistoryService")
local ui = game.StarterGui.UI
local drafts = ui.Drafts
local live = ui:FindFirstChild("InventoryScreen")
local v2 = drafts:FindFirstChild("InventoryScreen_V2")
assert(live ~= nil and live:GetAttribute("Design") == "InventoryTemp", "the live InventoryScreen is not the temp frame")
assert(v2 ~= nil and v2:GetAttribute("Version") == "InventoryV2", "Drafts.InventoryScreen_V2 is missing")
assert(drafts:FindFirstChild("InventoryScreen_Temp") == nil, "Drafts.InventoryScreen_Temp already exists")
local rec = CHS:TryBeginRecording("Inventory v2 live")
local ok, err = pcall(function()
	live.Name = "InventoryScreen_Temp"
	live.Parent = drafts
	v2.Enabled = false
	v2.Name = "InventoryScreen"
	v2.Parent = ui
end)
if rec then
	CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
assert(ok, err)
return "live: " .. ui.InventoryScreen:GetAttribute("Version") .. "; parked: " .. drafts.InventoryScreen_Temp:GetAttribute("Design")
