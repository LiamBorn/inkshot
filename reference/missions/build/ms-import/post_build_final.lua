-- FinalChallanges (1598:407) post-build for Drafts.MissionsScreen_Import (Studio Edit mode), run once after build.lua:
-- 1. the skill's post_build: FitLine labels lose their UITextSizeConstraint (it re-caps them at 100 px under BigText);
-- 2. BaseColor (#FFC85C) and Pattern leave the Board and cover the whole Screen at any aspect (Pattern ScaleType Crop =
--    Figma's FILL / the preview's object-fit: cover), under the Board (PLAN section 6: "the background art fills the
--    whole screen");
-- 3. gui attributes (Note).
local CHS = game:GetService("ChangeHistoryService")
local gui = game.StarterGui.UI.Drafts.MissionsScreen_Import
local out = {}
local rec = CHS:TryBeginRecording("MissionsScreen_Import post-build (ms-import)")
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
	for z, name in { "BaseColor", "Pattern" } do
		local part = board:FindFirstChild(name)
		assert(part, "Board." .. name .. " missing")
		part.Parent = screen
		part.AnchorPoint = Vector2.new(0.5, 0.5)
		part.Position = UDim2.fromScale(0.5, 0.5)
		part.Size = UDim2.fromScale(1, 1)
		if part:IsA("ImageLabel") then
			part.ScaleType = Enum.ScaleType.Crop
		end
		local aspect = part:FindFirstChildOfClass("UIAspectRatioConstraint")
		if aspect then
			aspect:Destroy()
		end
		part.ZIndex = z - 1
	end
	board.ZIndex = 2
	table.insert(out, "BaseColor + Pattern -> Screen (full screen, Pattern Crop), Board above")
	gui:SetAttribute("Note", "Import of the user's FinalChallanges (Figma 1598:407, board = its Base Color rect, D21) for the Missions build; the runtime template is Drafts.PassScreen_Missions. Tree, picture ids and checks: reference/missions/build/ms-import/README.md")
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
return table.concat(out, "\n")
