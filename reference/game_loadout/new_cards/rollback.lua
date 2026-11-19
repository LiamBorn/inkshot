-- Loadout Select cards back to the 11-08 texture (run in Studio's command bar). The binder's accent tint does nothing without Accent.
local Card = game:GetService("StarterGui").UI.EquipScreen.Screen.Board.Content.Templates.Card
local WAS = {
	Normal = { Img = "rbxassetid://103493759067253", Pos = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.9543, 0.9543) },
	Highlight = { Img = "rbxassetid://99901390790005", Pos = UDim2.fromScale(0.5, 0.5057), Size = UDim2.fromScale(0.9543, 0.9657) },
}
for look, w in WAS do
	local t = Card[look].Texture
	local a = t:FindFirstChild("Accent")
	if a then a:Destroy() end
	t.Image, t.Position, t.Size = w.Img, w.Pos, w.Size
	t:SetAttribute("Note", nil)
end
print("Loadout cards: old texture back")
