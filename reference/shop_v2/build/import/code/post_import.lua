-- post-build for StarterGui.UI.Drafts.ShopScreen_PageImport (shop2-import 2026-11-11): FitLine labels lose the builder's
-- UITextSizeConstraint; every K_SPLAT picture draws like Figma's FILL (Crop); the Note.
local gui = game.StarterGui.UI.Drafts.ShopScreen_PageImport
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
gui:SetAttribute("Note", "Raw import of Figma FinalShop 1598:738 (1920 x 2160 board, shop2-import 2026-11-11); runtime template = Drafts.WeaponShopScreen_Page; notes reference/shop_v2/build/import/CHANGES.md")
return "post_import: UITextSizeConstraints removed " .. removed .. " | splats Crop " .. cropped
