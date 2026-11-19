-- FinalInventory swap (2026-11-04, reference/final_inventory/build/lead/CHANGES.md). Edit datamodel, run inline with
-- execute_luau (Studio's HttpService refuses localhost today). Copies the runtime template's `Final` frame from
-- StarterGui.UI.Drafts.InventoryScreen_Final into the live StarterGui.UI.InventoryScreen (beside Screen = v2 and
-- Minimal = Lobby Minimal) and sets the ScreenGui attribute Look = "Final", so InventoryController.InventoryScreen
-- (the dispatcher) binds InventoryScreenFinal. The draft stays in Drafts as the source copy. Undo: rollback.lua.
local CHS = game:GetService("ChangeHistoryService")
local ui = game:GetService("StarterGui"):WaitForChild("UI")
local live = ui:FindFirstChild("InventoryScreen")
local draft = ui.Drafts:FindFirstChild("InventoryScreen_Final")
assert(live ~= nil and live:IsA("ScreenGui"), "swap: StarterGui.UI.InventoryScreen is missing")
assert(draft ~= nil and draft:FindFirstChild("Final") ~= nil, "swap: Drafts.InventoryScreen_Final.Final is missing")
assert(live:FindFirstChild("Minimal") ~= nil, "swap: the live screen has no Minimal frame (the rollback look)")
local old = live:FindFirstChild("Final")
local report = {}
local recording = CHS:TryBeginRecording("FinalInventory swap")
local ok, err = pcall(function()
	if old ~= nil then
		old.Name = "Final_old"
		old.Parent = nil
		table.insert(report, "replaced an older Final frame")
	end
	local final = draft.Final:Clone()
	final.Visible = false -- the binder shows it
	final.Parent = live
	live:SetAttribute("Look", "Final")
	live:SetAttribute("FinalFigma", "1606:1144 FInalInventory")
	if old ~= nil then
		old:Destroy()
	end
end)
if recording then
	CHS:FinishRecording(recording, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
if not ok then
	if old ~= nil and old.Parent == nil then
		old.Name = "Final"
		old.Parent = live
	end
	error("swap failed: " .. tostring(err))
end
local n = 0
for _, d in live.Final:GetDescendants() do
	if d:IsA("GuiObject") then
		n += 1
	end
end
table.insert(report, string.format("live InventoryScreen: Look=%s, Final with %d GuiObjects, children %s",
	tostring(live:GetAttribute("Look")), n, table.concat((function()
		local names = {}
		for _, c in live:GetChildren() do
			table.insert(names, c.Name)
		end
		return names
	end)(), ",")))
return table.concat(report, " | ")
