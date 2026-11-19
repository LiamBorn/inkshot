-- FInalInventory pages (1606:1144) post-build (Studio Edit mode), inv2-import 2026-11-11. Run once after build.lua.
-- 1. The figma_import BigText bug: a FitLine label keeps its UITextSizeConstraint (MaxTextSize 100): remove it.
-- 2. Background (Base Color + Pattern) moves from the Board to the Screen and fills it at any aspect (Pattern Crop),
--    ZIndex 0 under the Board.
-- 3. The shared white voter splat (130896131250780) draws with ScaleType Crop, as Figma FILLs it into its rect.
-- 4. The Board's draw order as Figma's layers (the planner emits grouped sections last): Wells, Left, Right, Grid,
--    Empty, Popup, PagerSplats, Pager.
-- 5. Attribute Note on the ScreenGui.
local gui = game.StarterGui.UI.Drafts.InventoryScreen_PagesImport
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
local order = { "Wells", "Left", "Right", "Grid", "Empty", "Popup", "PagerSplats", "Pager" }
for z, name in order do
	local sec = board:FindFirstChild(name)
	assert(sec, "Board." .. name .. " missing")
	sec.ZIndex = z
end
gui:SetAttribute("Note", "Figma import of the reworked FInalInventory 1606:1144 (inv2-import 2026-11-11): reference/final_inventory_v2_figma_export/README.md. The runtime template is Drafts.InventoryScreen_Pages.")
local off = 0
for _, d in gui:GetDescendants() do
	if d:IsA("GuiObject") and d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
		off += 1
	end
end
return string.format("UITextSizeConstraints removed: %d | Background -> Screen (Crop) | splats Crop: %d | board order set | anchors off: %d", removed, crops, off)
