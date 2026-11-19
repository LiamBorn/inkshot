-- Lobby Minimal Inventory: build StarterGui.UI.Drafts.LobbyMinimal.InventoryScreen.Minimal (Edit, once; lm-inventory
-- 2026-10-29, reference/lobby_minimal/build/inventory/CHANGES.md). The layout is code: InventoryScreenMin.buildTemplate
-- (MinimalKit builders) + InventoryScreenMin.layout("Desktop"). Refuses to overwrite: an existing Minimal is renamed
-- Minimal_old, the new one is built and checked, then the old one is destroyed.
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)().new()
local Min = F:Require(game.StarterPlayer.StarterPlayerScripts.Client.Controllers.InventoryController.InventoryScreenMin)

local ui = game.StarterGui:FindFirstChild("UI")
assert(ui, "StarterGui.UI is missing")
local drafts = ui:FindFirstChild("Drafts")
assert(drafts, "StarterGui.UI.Drafts is missing")
local recording = ChangeHistoryService:TryBeginRecording("LobbyMinimal Inventory template")
local ok, result = pcall(function()
	local lm = drafts:FindFirstChild("LobbyMinimal")
	if lm == nil then
		lm = Instance.new("Folder")
		lm.Name = "LobbyMinimal"
		lm.Parent = drafts
	end
	local holder = lm:FindFirstChild("InventoryScreen")
	if holder == nil then
		holder = Instance.new("Folder")
		holder.Name = "InventoryScreen"
		holder.Parent = lm
	end
	holder:SetAttribute("Note", "Lobby Minimal Inventory draft: the lead's swap moves Minimal into StarterGui.UI.InventoryScreen (beside Screen)")
	local old = holder:FindFirstChild("Minimal")
	if old then
		old.Name = "Minimal_old"
	end
	local root = Min.buildTemplate(holder)
	local n, bad = 0, 0
	for _, d in root:GetDescendants() do
		if d:IsA("GuiObject") then
			n += 1
			if d.AnchorPoint ~= Vector2.new(0.5, 0.5) and d.Parent:FindFirstChildOfClass("UIListLayout") == nil then
				bad += 1
			end
		end
	end
	assert(bad == 0, bad .. " GuiObjects are not anchored 0.5, 0.5")
	if old then
		old:Destroy()
	end
	return root:GetFullName() .. " built: " .. n .. " GuiObjects, " .. #root:GetDescendants() .. " descendants"
end)
if recording then
	ChangeHistoryService:FinishRecording(recording, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
if not ok then
	error(result)
end
return result
