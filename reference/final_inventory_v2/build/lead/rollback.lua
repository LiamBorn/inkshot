-- FinalInventory PAGES rollback (2026-11-11, reference/final_inventory_v2/build/lead/CHANGES.md). Edit datamodel, run
-- inline with execute_luau. Sets the live StarterGui.UI.InventoryScreen's Look back to "Final", so the dispatcher binds
-- the 11-05 FinalInventory look again (live 11-05 .. 11-11). The Pages frame stays in the screen, hidden; swap.lua sets
-- Look = "Pages" again. No code change either way (the Pages code is additive and unused with Look = "Final").
local CHS = game:GetService("ChangeHistoryService")
local live = game:GetService("StarterGui"):WaitForChild("UI"):FindFirstChild("InventoryScreen")
assert(live ~= nil, "rollback: StarterGui.UI.InventoryScreen is missing")
assert(live:FindFirstChild("Final") ~= nil, "rollback: the Final frame is missing")
local recording = CHS:TryBeginRecording("FinalInventory pages rollback")
local ok, err = pcall(function()
	live:SetAttribute("Look", "Final")
	local pages = live:FindFirstChild("Pages")
	if pages ~= nil and pages:IsA("GuiObject") then
		pages.Visible = false
	end
end)
if recording then
	CHS:FinishRecording(recording, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
assert(ok, "rollback failed: " .. tostring(err))
return "rolled back: Look=" .. tostring(live:GetAttribute("Look")) .. " (the 11-05 Final look binds on the next play)"
