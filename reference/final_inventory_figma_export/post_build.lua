-- FInalInventory (1606:1144) post-build (Studio Edit mode), inv-import 2026-11-04. Run once after build.lua.
-- 1. The figma_import BigText bug: a FitLine label keeps its UITextSizeConstraint (MaxTextSize 100), which caps
--    the text again under the Scaler's BigText UIScale on screens where the line is taller than 100 px. Remove it.
-- 2. Background (Base Color + Pattern) moves from the Board to the Screen and fills it at any aspect: BaseColor
--    full size, Pattern full size with ScaleType Crop (covers like the Figma frame), ZIndex 0 under the Board.
-- 3. The shared white voter splat (130896131250780) draws with ScaleType Crop, as Figma FILLs it into its rect.
-- 4. Attributes on the ScreenGui: Note (where the record is), Figma, DesignWidth / DesignHeight stay.
local gui = game.StarterGui.UI.Drafts.InventoryScreen_FinalImport
local removed = 0
for _, d in gui:GetDescendants() do
	if d:IsA("UITextSizeConstraint") and d.Parent:IsA("TextLabel") and d.Parent:GetAttribute("FitLine") then
		d:Destroy()
		removed += 1
	end
end
local screen = gui.Screen
local board = screen.Board
local bg = board:FindFirstChild("Background")
assert(bg, "Board.Background missing")
bg.Parent = screen
bg.AnchorPoint = Vector2.new(0.5, 0.5)
bg.Position = UDim2.fromScale(0.5, 0.5)
bg.Size = UDim2.fromScale(1, 1)
bg.ZIndex = 0
local aspect = bg:FindFirstChildOfClass("UIAspectRatioConstraint")
if aspect then
	aspect:Destroy()
end
for _, name in { "BaseColor", "Pattern" } do
	local part = bg[name]
	part.AnchorPoint = Vector2.new(0.5, 0.5)
	part.Position = UDim2.fromScale(0.5, 0.5)
	part.Size = UDim2.fromScale(1, 1)
end
bg.Pattern.ScaleType = Enum.ScaleType.Crop
board.ZIndex = 1
local crops = 0
for _, d in gui:GetDescendants() do
	if d:IsA("ImageLabel") and d.Image == "rbxassetid://130896131250780" then
		d.ScaleType = Enum.ScaleType.Crop
		crops += 1
	end
end
gui:SetAttribute("Note", "Figma import of FInalInventory 1606:1144 (inv-import 2026-11-04): reference/final_inventory_figma_export/README.md. The runtime template is Drafts.InventoryScreen_Final.")
local off = 0
for _, d in gui:GetDescendants() do
	if d:IsA("GuiObject") and d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
		off += 1
	end
end
return string.format("UITextSizeConstraints removed: %d | Background -> Screen (Crop) | splats Crop: %d | anchors off: %d", removed, crops, off)
