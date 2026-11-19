-- FinalInventory rollback (2026-11-04, reference/final_inventory/build/lead/CHANGES.md). Edit datamodel, run inline
-- with execute_luau. Removes the ScreenGui attribute Look from the live StarterGui.UI.InventoryScreen, so the dispatcher
-- binds the Lobby Minimal Inventory again (as before the swap). The Final frame stays in the screen, hidden (the binder
-- that shows it no longer binds); swap.lua sets Look = "Final" again. No code change either way.
local CHS = game:GetService("ChangeHistoryService")
local live = game:GetService("StarterGui"):WaitForChild("UI"):FindFirstChild("InventoryScreen")
assert(live ~= nil, "rollback: StarterGui.UI.InventoryScreen is missing")
local recording = CHS:TryBeginRecording("FinalInventory rollback")
local ok, err = pcall(function()
	live:SetAttribute("Look", nil)
	local final = live:FindFirstChild("Final")
	if final ~= nil and final:IsA("GuiObject") then
		final.Visible = false
	end
end)
if recording then
	CHS:FinishRecording(recording, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
assert(ok, "rollback failed: " .. tostring(err))
return "rolled back: Look=" .. tostring(live:GetAttribute("Look")) .. " (the Lobby Minimal Inventory binds on the next play)"
