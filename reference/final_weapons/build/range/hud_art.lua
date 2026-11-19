-- wf-range (2026-11-04): puts wf-import's FinalWeapons pictures (build/import/ASSETS.md) into the Range HUD built by
-- hud_build.lua (plain shapes -> ImageLabels, same names, same boxes). Re-runnable: it replaces whatever "Shape" is there.
local ART = {
	Panel = "rbxassetid://100954523936453", -- R52 Panel Right (#151515 + shadow, own colours)
	Ribbon = "rbxassetid://73818547078542", -- R53 red stat ribbon (own colours: red, white stroke, shadow)
	Back = "rbxassetid://96796258744524", -- R2 BACK shape, white (tint #FF3D5E)
	NameTag = "rbxassetid://130442682214352", -- R34 cyan name tag with its arrow (own colours)
	Tab = "rbxassetid://121446566697404", -- R38 tab shape, white (tint = the rarity face colour)
	Test = "rbxassetid://139412055926197", -- R44 TEST shape, white (tint #49F365 for BUY)
	Splat = "rbxassetid://97457283276672", -- S1 white Map Voting splat (the click splats)
}
local root = game.StarterGui.UI.GunPreviewScreen.Range
local board = root.Board

local function image(old, art, tint, x, y, w, h)
	local parent = old.Parent
	local img = Instance.new("ImageLabel")
	img.Name = old.Name
	img.Image = art
	img.ImageColor3 = tint
	img.ScaleType = Enum.ScaleType.Stretch
	img.BackgroundTransparency = 1
	img.BorderSizePixel = 0
	img.AnchorPoint = Vector2.new(0.5, 0.5)
	img.Position = if x then UDim2.fromOffset(x + w / 2, y + h / 2) else old.Position
	img.Size = if w then UDim2.fromOffset(w, h) else old.Size
	img.ZIndex = old.ZIndex
	img.LayoutOrder = old.LayoutOrder
	img:SetAttribute("Shape", true)
	old:Destroy()
	img.Parent = parent
	return img
end

-- the rarity chip: the tab shape tinted (the binder paints ImageColor3)
local chip = board.Chip
image(chip.Fill, ART.Tab, chip.Fill.BackgroundColor3)

-- the cyan name tag: its own colours, its own aspect (386 x 196 -> 180 x 91); the name fits the body, shrinking for long ones
local tag = board.NameTag
tag.Size = UDim2.fromOffset(180, 91)
tag.Position = UDim2.fromOffset(211 + 90, 96 + 45.5)
image(tag.Shape, ART.NameTag, Color3.new(1, 1, 1), 0, 0, 180, 91)
local label = tag.Label
label.ZIndex = 3
label.AnchorPoint = Vector2.new(0.5, 0.5)
label.Position = UDim2.fromOffset(78, 44)
label.Size = UDim2.fromOffset(124, 36)
label.TextScaled = true
local cap = label:FindFirstChildOfClass("UITextSizeConstraint") or Instance.new("UITextSizeConstraint")
cap.MaxTextSize = 32
cap.MinTextSize = 14
cap.Parent = label

-- the DPS meter: Panel Right (own colours) and three ribbons (own colours; the label keeps the -2.5 deg roll)
local meter = board.Meter
image(meter.Panel, ART.Panel, Color3.new(1, 1, 1))
for j = 1, 3 do
	local ribbon = meter["Row" .. j].Ribbon
	ribbon.Rotation = 0
	ribbon.Size = UDim2.fromOffset(186, 57)
	ribbon.Position = UDim2.fromOffset(22 + 98.5, 58 + 20)
	image(ribbon.Shape, ART.Ribbon, Color3.new(1, 1, 1), 0, 0, 186, 57)
	local t = ribbon.Label
	t.Size = UDim2.fromOffset(170, 40)
	t.Position = UDim2.fromOffset(93, 26)
	t.Rotation = -2.5
	t.ZIndex = 3
end

-- EXIT (your BACK shape, red) and BUY (the TEST shape, green); their click splats = the FinalWeapons white splat, tinted
local exit = board.Exit
image(exit.Shape, ART.Back, Color3.fromHex("FF3D5E"))
exit.Splat.Image = ART.Splat
local buy = board.Buy
image(buy.Shape, ART.Test, Color3.fromHex("49F365"))
buy.Splat.Image = ART.Splat
for _, b in { exit, buy } do
	for _, child in b:GetChildren() do
		if child:IsA("TextLabel") or child.Name == "Coin" then
			child.ZIndex = 3
		end
	end
end
root:SetAttribute("Art", "FinalWeapons pictures (build/import/ASSETS.md) via build/range/hud_art.lua")
local n = 0
for _, d in root:GetDescendants() do if d:IsA("ImageLabel") and d:GetAttribute("Shape") then n += 1 end end
return "Range HUD art applied: " .. n .. " shape pictures"
