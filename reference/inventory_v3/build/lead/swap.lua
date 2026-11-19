-- INVENTORY tabs swap (2026-11-17, reference/inventory_v3/build/CHANGES.md). Edit datamodel, run inline with execute_luau
-- (Studio's HttpService refuses localhost). The user: "remove the current ... frame and replace it with the new one":
--   * the live Pages frame (the 11-12 look) leaves the live screen: it is parked, whole, as the ScreenGui
--     StarterGui.UI.Drafts.InventoryScreen_PagesParked (rollback.lua puts it back);
--   * the runtime template's Tabs frame (StarterGui.UI.Drafts.InventoryScreen_Tabs) is copied into the live
--     StarterGui.UI.InventoryScreen and Look = "Tabs", so InventoryController.InventoryScreen binds InventoryScreenTabs.
-- The older looks (Screen = v2, Minimal, Final) stay where they are, hidden. Refuses unless the Tabs binder and the
-- dispatcher's "Tabs" branch are in, and nothing is parked yet.
local CHS = game:GetService("ChangeHistoryService")
local ui = game:GetService("StarterGui"):WaitForChild("UI")
local live = ui:FindFirstChild("InventoryScreen")
local drafts = ui:FindFirstChild("Drafts")
local draft = if drafts then drafts:FindFirstChild("InventoryScreen_Tabs") else nil
local IC = game:GetService("StarterPlayer").StarterPlayerScripts.Client.Controllers:FindFirstChild("InventoryController")
assert(live ~= nil and live:IsA("ScreenGui"), "swap: StarterGui.UI.InventoryScreen is missing")
assert(draft ~= nil and draft:FindFirstChild("Tabs") ~= nil, "swap: Drafts.InventoryScreen_Tabs.Tabs is missing")
assert(IC ~= nil and IC:FindFirstChild("InventoryScreenTabs") ~= nil, "swap: InventoryController.InventoryScreenTabs is missing")
local dispatcher = IC:FindFirstChild("InventoryScreen")
assert(dispatcher ~= nil and string.find(dispatcher.Source, 'GetAttribute("Look") == "Tabs"', 1, true) ~= nil,
	"swap: the dispatcher has no Tabs branch")
assert(drafts:FindFirstChild("InventoryScreen_PagesParked") == nil, "swap: a parked Pages frame already exists")
local DRY = false -- true: check only
local report = { "before: Look=" .. tostring(live:GetAttribute("Look")) }
if DRY then
	return "dry run OK: " .. table.concat(report, " | ")
end
local recording = CHS:TryBeginRecording("INVENTORY tabs swap")
local parked: ScreenGui? = nil
local ok, err = pcall(function()
	local pages = live:FindFirstChild("Pages")
	if pages ~= nil then
		local holder = Instance.new("ScreenGui")
		holder.Name = "InventoryScreen_PagesParked"
		holder.Enabled = false
		holder.ResetOnSpawn = false
		holder.IgnoreGuiInset = live.IgnoreGuiInset
		holder.ScreenInsets = live.ScreenInsets
		holder.ZIndexBehavior = live.ZIndexBehavior
		holder:SetAttribute("Parked", "2026-11-17 INVENTORY tabs swap: the live 11-12 Pages look; rollback.lua puts it back")
		holder:SetAttribute("PreviousLook", live:GetAttribute("Look"))
		pages.Visible = false
		pages.Parent = holder
		holder.Parent = drafts
		parked = holder
		table.insert(report, "parked Pages as Drafts.InventoryScreen_PagesParked")
	end
	local old = live:FindFirstChild("Tabs")
	if old ~= nil then
		old:Destroy()
		table.insert(report, "replaced an older Tabs frame")
	end
	local tabs = draft.Tabs:Clone()
	tabs.Visible = false -- the binder shows it
	tabs.Parent = live
	live:SetAttribute("Look", "Tabs")
	live:SetAttribute("TabsFigma", "2214:1093 INVENTORY (Teleporting, NewInkShot), ★ picks 11-17")
end)
if recording then
	CHS:FinishRecording(recording, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
if not ok then
	-- put the Pages frame back if the swap broke half way
	if parked ~= nil and live:FindFirstChild("Pages") == nil and parked:FindFirstChild("Pages") ~= nil then
		parked.Pages.Parent = live
		parked:Destroy()
	end
	error("swap failed: " .. tostring(err))
end
local n = 0
for _, d in live.Tabs:GetDescendants() do
	if d:IsA("GuiObject") then
		n += 1
	end
end
local names = {}
for _, c in live:GetChildren() do
	table.insert(names, c.Name)
end
table.insert(report, string.format("live InventoryScreen: Look=%s, Tabs with %d GuiObjects, children %s",
	tostring(live:GetAttribute("Look")), n, table.concat(names, ",")))
return table.concat(report, " | ")
