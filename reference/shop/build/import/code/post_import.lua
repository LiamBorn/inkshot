-- post-build for ShopScreen_Import: (1) the FitLine labels lose their UITextSizeConstraint (BigText bug);
-- (2) every K_SPLAT picture draws like Figma's FILL (cover-crop) so the non-square splats aren't squashed.
local gui = game.StarterGui.UI.Drafts.ShopScreen_Import
local removed, cropped = 0, 0
for _, d in gui:GetDescendants() do
	if d:IsA("UITextSizeConstraint") and d.Parent:IsA("TextLabel") and d.Parent:GetAttribute("FitLine") then
		d:Destroy()
		removed += 1
	elseif d:IsA("ImageLabel") and d.Image == "rbxassetid://97457283276672" then
		d.ScaleType = Enum.ScaleType.Crop
		cropped += 1
	end
end
gui:SetAttribute("Note", "Raw import of Figma FinalShop 1598:738 (shop-import, 2026-11-04); runtime template = Drafts.WeaponShopScreen_Final; notes reference/shop/build/import/README.md")
-- (then: Board.Pattern drawn on exactly the board, Size 1,1 / Position 0.5,0.5; plan line w=1920,h=1080)
return "UITextSizeConstraints removed: " .. removed .. " | splats set to Crop: " .. cropped
