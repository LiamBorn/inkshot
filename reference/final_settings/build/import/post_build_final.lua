-- FinalSettings · Build (1549:38) post-build (Studio Edit mode), run once after build.lua:
-- 1. the skill's post_build: FitLine labels lose their UITextSizeConstraint (it re-caps them at 100 px under BigText);
-- 2. Background leaves the Board and covers the whole Screen at any aspect (ScaleType Crop = the preview's
--    object-fit: cover), under the Board;
-- 3. the contract's ScreenGui attributes (Design, Note) and the live SettingsScreen's DisplayOrder.
local CHS = game:GetService("ChangeHistoryService")
local gui = game.StarterGui.UI.Drafts.SettingsScreen_Final
local out = {}
local rec = CHS:TryBeginRecording("SettingsScreen_Final post-build")
local ok, err = pcall(function()
	local removed = 0
	for _, d in gui:GetDescendants() do
		if d:IsA("UITextSizeConstraint") and d.Parent:IsA("TextLabel") and d.Parent:GetAttribute("FitLine") then
			d:Destroy()
			removed += 1
		end
	end
	table.insert(out, "UITextSizeConstraints removed: " .. removed)

	local screen = gui.Screen
	local board = screen.Board
	local bg = board:FindFirstChild("Background")
	assert(bg and bg:IsA("ImageLabel"), "Board.Background missing")
	bg.Parent = screen
	bg.AnchorPoint = Vector2.new(0.5, 0.5)
	bg.Position = UDim2.fromScale(0.5, 0.5)
	bg.Size = UDim2.fromScale(1, 1)
	bg.ScaleType = Enum.ScaleType.Crop
	bg.ZIndex = 0
	board.ZIndex = 1
	table.insert(out, "Background -> Screen (Crop, ZIndex 0)")

	gui:SetAttribute("Design", "Final")
	gui:SetAttribute("Note", "FinalSettings template: Figma 1549:38 'FinalSettings · Build' (InkShot page; a renamed copy of FinalSettings General 1467:618 plus row prototypes from Controls 1508:522 and Graphics 1508:229), imported 2026-11-02 for Menus.Screens.SettingsFinal. Tree, picture ids and checks: reference/final_settings/build/import/README.md")
	local live = game.StarterGui.UI:FindFirstChild("SettingsScreen")
	if live and live:IsA("ScreenGui") then
		gui.DisplayOrder = live.DisplayOrder
		table.insert(out, "DisplayOrder " .. gui.DisplayOrder .. " (as the live SettingsScreen)")
	end
end)
if rec then
	CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
if not ok then
	return "post-build failed: " .. tostring(err)
end
local off = 0
for _, d in gui:GetDescendants() do
	if d:IsA("GuiObject") and d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
		off += 1
	end
end
table.insert(out, "anchors not 0.5,0.5: " .. off)
table.insert(out, string.format("attrs Design=%s DesignWidth=%s DesignHeight=%s Figma=%s Enabled=%s IgnoreGuiInset=%s ZIndexBehavior=%s ScreenInsets=%s",
	tostring(gui:GetAttribute("Design")), tostring(gui:GetAttribute("DesignWidth")), tostring(gui:GetAttribute("DesignHeight")),
	tostring(gui:GetAttribute("Figma")), tostring(gui.Enabled), tostring(gui.IgnoreGuiInset), gui.ZIndexBehavior.Name, gui.ScreenInsets.Name))
return table.concat(out, "\n")
