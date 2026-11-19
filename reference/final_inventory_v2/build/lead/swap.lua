-- FinalInventory PAGES swap (2026-11-11, reference/final_inventory_v2/build/lead/CHANGES.md). Edit datamodel, run inline
-- with execute_luau (Studio's HttpService refuses localhost today). Copies the runtime template's `Pages` frame from
-- StarterGui.UI.Drafts.InventoryScreen_Pages into the live StarterGui.UI.InventoryScreen (beside Screen = v2, Minimal =
-- Lobby Minimal and Final = the 11-05 look) and sets the ScreenGui attribute Look = "Pages", so the dispatcher
-- InventoryController.InventoryScreen binds InventoryScreenPages. The draft stays in Drafts as the source copy.
-- Refuses unless the Pages binder exists (else the dispatcher would fall back to Final anyway) and the Final frame is
-- still there (the rollback look). Undo: rollback.lua (Look = "Final").
local CHS = game:GetService("ChangeHistoryService")
local ui = game:GetService("StarterGui"):WaitForChild("UI")
local live = ui:FindFirstChild("InventoryScreen")
local draft = ui.Drafts:FindFirstChild("InventoryScreen_Pages")
local IC = game:GetService("StarterPlayer").StarterPlayerScripts.Client.Controllers:FindFirstChild("InventoryController")
assert(live ~= nil and live:IsA("ScreenGui"), "swap: StarterGui.UI.InventoryScreen is missing")
assert(draft ~= nil and draft:FindFirstChild("Pages") ~= nil, "swap: Drafts.InventoryScreen_Pages.Pages is missing")
assert(live:FindFirstChild("Final") ~= nil, "swap: the live screen has no Final frame (the rollback look)")
assert(IC ~= nil and IC:FindFirstChild("InventoryScreenPages") ~= nil, "swap: InventoryController.InventoryScreenPages is missing")
local DRY = false -- true: check only
local old = live:FindFirstChild("Pages")
local report = { "before: Look=" .. tostring(live:GetAttribute("Look")) }
if DRY then
	return "dry run OK: " .. table.concat(report, " | ") .. (if old ~= nil then " | would replace an older Pages frame" else "")
end
local recording = CHS:TryBeginRecording("FinalInventory pages swap")
local ok, err = pcall(function()
	if old ~= nil then
		old.Name = "Pages_old"
		old.Parent = nil
		table.insert(report, "replaced an older Pages frame")
	end
	local pages = draft.Pages:Clone()
	pages.Visible = false -- the binder shows it
	pages.Parent = live
	live:SetAttribute("Look", "Pages")
	live:SetAttribute("PagesFigma", "1606:1144 FInalInventory (11-11 pages)")
	if old ~= nil then
		old:Destroy()
	end
end)
if recording then
	CHS:FinishRecording(recording, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
if not ok then
	if old ~= nil and old.Parent == nil then
		old.Name = "Pages"
		old.Parent = live
	end
	error("swap failed: " .. tostring(err))
end
local n = 0
for _, d in live.Pages:GetDescendants() do
	if d:IsA("GuiObject") then
		n += 1
	end
end
local names = {}
for _, c in live:GetChildren() do
	table.insert(names, c.Name)
end
table.insert(report, string.format("live InventoryScreen: Look=%s, Pages with %d GuiObjects, children %s",
	tostring(live:GetAttribute("Look")), n, table.concat(names, ",")))
return table.concat(report, " | ")
