-- INVENTORY tabs rollback (2026-11-17, reference/inventory_v3/build/CHANGES.md). Edit datamodel, run inline with
-- execute_luau. Puts the parked 11-12 Pages frame (StarterGui.UI.Drafts.InventoryScreen_PagesParked) back into the live
-- StarterGui.UI.InventoryScreen and sets Look = "Pages", so the dispatcher binds InventoryScreenPages again (live
-- 11-12 .. 11-17). The Tabs frame stays in the screen, hidden; swap.lua's steps bring it back. No code change either way
-- (the Tabs code is additive: with Look = "Pages" nothing calls it; Unequip is an extra action the Pages look never uses).
local CHS = game:GetService("ChangeHistoryService")
local ui = game:GetService("StarterGui"):WaitForChild("UI")
local live = ui:FindFirstChild("InventoryScreen")
local parked = ui:FindFirstChild("Drafts") and ui.Drafts:FindFirstChild("InventoryScreen_PagesParked")
assert(live ~= nil, "rollback: StarterGui.UI.InventoryScreen is missing")
assert(live:FindFirstChild("Pages") ~= nil or (parked ~= nil and parked:FindFirstChild("Pages") ~= nil),
	"rollback: no Pages frame (live or parked)")
local recording = CHS:TryBeginRecording("INVENTORY tabs rollback")
local ok, err = pcall(function()
	if live:FindFirstChild("Pages") == nil then
		local pages = parked.Pages
		pages.Visible = false
		pages.Parent = live
		parked:Destroy()
	end
	live:SetAttribute("Look", "Pages")
	local tabs = live:FindFirstChild("Tabs")
	if tabs ~= nil and tabs:IsA("GuiObject") then
		tabs.Visible = false
	end
end)
if recording then
	CHS:FinishRecording(recording, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
assert(ok, "rollback failed: " .. tostring(err))
return "rolled back: Look=" .. tostring(live:GetAttribute("Look")) .. " (the 11-12 Pages look binds on the next play)"
