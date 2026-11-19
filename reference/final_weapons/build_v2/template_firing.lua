-- (2026-11-08) FiringRangeUI (Figma 1817:774) as a frame the Test Range HUD binds: StarterGui.UI.Drafts.FiringRangeUI_V1 (a ScreenGui holding
-- `Firing`), swapped into UI.GunPreviewScreen.Range by build_v2/lead/swap.lua. Scale + centre anchors + an aspect lock on every
-- section, so PC / wide screens need no code; Hud.touchLayout moves the sections on touch, Firing shrinks to 92 % on a pad.
-- Idempotent (rebuilds the draft). Old Range.Board stays, hidden, for rollback.
local UI = game.StarterGui.UI
local Drafts = UI.Drafts
local Range = UI.GunPreviewScreen.Range
local W = Drafts.WeaponsScreen_V3.Final.Board
local A = {
	panel144 = "rbxassetid://83219262336871",
	rarity = "rbxassetid://111633070472868",
	splat = "rbxassetid://97457283276672",
	coin = "rbxassetid://93848657319439",
}
local DARK = Color3.fromHex("171513")
local RED = Color3.fromHex("FF3D5E")
local WHITE = Color3.new(1, 1, 1)
local FREDOKA = Font.new("rbxasset://fonts/families/FredokaOne.json")

local prev = Drafts:FindFirstChild("FiringRangeUI_V1")
if prev then
	prev:Destroy()
end
local holder = Instance.new("ScreenGui")
holder.Name = "FiringRangeUI_V1"
holder.Enabled = false
holder.ResetOnSpawn = false
holder.IgnoreGuiInset = true
holder.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
holder.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

local F = Instance.new("Frame")
F.Name = "Firing"
F.AnchorPoint = Vector2.new(0.5, 0.5)
F.Position = UDim2.fromScale(0.5, 0.5)
F.Size = UDim2.fromScale(1, 1)
F.BackgroundTransparency = 1
F:SetAttribute("Figma", "FiringRangeUI 1817:774 (2026-11-08)")
F.Parent = holder

local function inner(o: GuiObject, x: number, y: number, w: number, h: number, pw: number, ph: number, parent: Instance?)
	o.AnchorPoint = Vector2.new(0.5, 0.5)
	o.Position = UDim2.fromScale((x + w / 2) / pw, (y + h / 2) / ph)
	o.Size = UDim2.fromScale(w / pw, h / ph)
	if parent ~= nil then
		o.Parent = parent
	end
	return o
end
local function sect(o: GuiObject, x: number, y: number, w: number, h: number)
	inner(o, x, y, w, h, 1920, 1080, F)
	local ar = Instance.new("UIAspectRatioConstraint")
	ar.AspectRatio = w / h
	ar.Parent = o
	return o
end
local function image(name: string, img: string, color: Color3, z: number, transparency: number?): ImageLabel
	local o = Instance.new("ImageLabel")
	o.Name = name
	o.Image = img
	o.ImageColor3 = color
	o.ImageTransparency = transparency or 0
	o.BackgroundTransparency = 1
	o.ZIndex = z
	return o
end
local function text(name: string, value: string, color: Color3, z: number, font: Font?): TextLabel
	local o = Instance.new("TextLabel")
	o.Name = name
	o.Text = value
	o.TextColor3 = color
	o.FontFace = font or FREDOKA
	o.TextScaled = true
	o.BackgroundTransparency = 1
	o.ZIndex = z
	return o
end
local function button(name: string): ImageButton
	local b = Instance.new("ImageButton")
	b.Name = name
	b.BackgroundTransparency = 1
	b.ImageTransparency = 1
	b.AutoButtonColor = false
	local pop = Instance.new("UIScale")
	pop.Name = "Pop"
	pop.Parent = b
	return b
end

---------------------------------------------------------------------------------------------------
-- BACK (the old EXIT), the coins and gems (the Weapons screen's art)
---------------------------------------------------------------------------------------------------
local back = sect(button("BackBtn"), 43, 964, 265.3, 83.5)
inner(image("Splat", A.splat, RED, 0, 1), 6 - 59.5, 41.75 - 59.5, 119, 119, 265.3, 83.5, back)
inner(image("Shape", W.BackBtn.Image, RED, 1), 0, 0, 265.3, 83.5, 265.3, 83.5, back)
inner(text("Label", "BACK", WHITE, 3), 74, 19, 117.8, 46.5, 265.3, 83.5, back)

local function currency(name: string, x: number, y: number, w: number, h: number)
	local c = W[name]:Clone()
	sect(c, x, y, w, h)
	for _, d in c:GetDescendants() do
		if d:IsA("TextLabel") then
			d:SetAttribute("FitLine", nil) -- this screen's Scaler has no fit-line pass: plain TextScaled
			d.TextScaled = true
		end
	end
	return c
end
currency("Coins", 1438, 22, 218, 49.5)
currency("Gems", 1664, 15, 224, 61)

---------------------------------------------------------------------------------------------------
-- FAVORITE, EDIT (and the coin pill in their place on a locked gun)
---------------------------------------------------------------------------------------------------
local favorite = sect(button("FavoriteBtn"), 852.8, 900.2, 144, 55)
inner(image("Splat", A.splat, WHITE, 0, 1), -112.2, -55.6, 168.3, 168.3, 144, 55, favorite).Rotation = 10.7
inner(image("Shape", A.panel144, DARK, 1), 0, 0, 144, 55, 144, 55, favorite)
inner(text("Label", "FAVORITE", WHITE, 3), 14, 14, 116, 27, 144, 55, favorite)

local edit = sect(button("EditBtn"), 1025.8, 899.2, 144, 55)
inner(image("Splat", A.splat, DARK, 0, 1), -60, -17.5, 90, 90, 144, 55, edit)
inner(image("Shape", A.panel144, DARK, 1), 0, 0, 144, 55, 144, 55, edit)
inner(text("Label", "EDIT", WHITE, 3), 14, 14, 116, 27, 144, 55, edit)

local buy = sect(button("BuyBtn"), 939.3, 899.7, 144, 55)
buy.Visible = false
inner(image("Splat", A.splat, DARK, 0, 1), -60, -17.5, 90, 90, 144, 55, buy)
inner(image("Shape", A.panel144, DARK, 1), 0, 0, 144, 55, 144, 55, buy)
inner(image("Coin", A.coin, WHITE, 2), 14, 11, 33, 33, 144, 55, buy)
local price = inner(text("Label", "1,000", WHITE, 3), 52, 10, 84, 35, 144, 55, buy)
price.TextXAlignment = Enum.TextXAlignment.Left

---------------------------------------------------------------------------------------------------
-- the weapon's info: name, rarity pill, kind, description
---------------------------------------------------------------------------------------------------
local info = Instance.new("Frame")
info.Name = "Info"
info.BackgroundTransparency = 1
sect(info, 1241.5, 457, 470, 148)
local IW, IH = 470, 148
local shadow = inner(text("ItemNameShadow", "ASSAULT RIFLE", Color3.new(0, 0, 0), 1), 0, 2, IW, 59, IW, IH, info)
shadow.TextTransparency = 0.65
local name = inner(text("ItemName", "ASSAULT RIFLE", WHITE, 2), 0, 0, IW, 59, IW, IH, info)
local grad = Instance.new("UIGradient")
grad.Color = ColorSequence.new(Color3.fromRGB(244, 244, 245), Color3.fromRGB(210, 211, 214))
grad.Rotation = 90
grad.Parent = name

local pill = Instance.new("Frame")
pill.Name = "Pill"
pill.BackgroundColor3 = WHITE
pill.ZIndex = 2
inner(pill, 143, 55.5, 153, 31, IW, IH, info)
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0.5, 0)
corner.Parent = pill
local pillGrad = Instance.new("UIGradient")
pillGrad.Color = ColorSequence.new(Color3.fromRGB(181, 183, 182), Color3.fromRGB(156, 157, 160))
pillGrad.Rotation = 90
pillGrad.Parent = pill
inner(image("Icon", A.rarity, WHITE, 3), 17.5, 7.5, 18, 18, 153, 31, pill)
local rarity = inner(text("Rarity", "COMMON", WHITE, 3, Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy, Enum.FontStyle.Italic)), 36.7, 3.4, 102, 24, 153, 31, pill)
rarity.TextXAlignment = Enum.TextXAlignment.Left

local kind = inner(text("ItemType", "WEAPON", Color3.fromRGB(205, 208, 211), 2), 311.8, 60.2, 81, 23, IW, IH, info)
kind.TextXAlignment = Enum.TextXAlignment.Left
local description = inner(text("Description", "Versatile automatic rifle for all ranges.", WHITE, 2), 0, 97, IW, 48, IW, IH, info)
description.TextWrapped = true
local maxSize = Instance.new("UITextSizeConstraint")
maxSize.Name = "Max"
maxSize.MaxTextSize = 17
maxSize.Parent = description

---------------------------------------------------------------------------------------------------
-- from the old HUD: the key bar and the notice line (kept: not in the Figma frame, but the range needs them)
---------------------------------------------------------------------------------------------------
local keys = Range.Board.Keys:Clone()
keys.Name = "Keys"
keys.AnchorPoint = Vector2.new(0.5, 0.5)
keys.Position = UDim2.fromScale(0.5, 1038 / 1080)
keys.Size = UDim2.fromOffset(1200, 44)
local keysScale = Instance.new("UIScale")
keysScale.Name = "Scale"
keysScale.Parent = keys
keys.Parent = F

local host = Instance.new("Frame")
host.Name = "NoticeHost"
host.BackgroundTransparency = 1
host.AnchorPoint = Vector2.new(0.5, 0.5)
host.Position = UDim2.fromScale(0.5, 868 / 1080)
host.Size = UDim2.fromOffset(600, 40)
host.Parent = F
local hostScale = Instance.new("UIScale")
hostScale.Name = "Scale"
hostScale.Parent = host
for label, y in { NoticeShadow = 22, Notice = 20 } do
	local n = Range.Board[label]:Clone()
	n.AnchorPoint = Vector2.new(0.5, 0.5)
	n.Position = UDim2.fromOffset(300, y)
	n.Size = UDim2.fromOffset(560, 34)
	n.Text = ""
	n.Parent = host
end

-- (2026-11-08, after the live check) the hall is bright: a thin dark outline keeps the white text readable
local function stroke(label: TextLabel, thickness: number, transparency: number)
	local s = label:FindFirstChildOfClass("UIStroke") or Instance.new("UIStroke")
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	s.Color = Color3.new(0, 0, 0)
	s.Thickness = thickness
	s.Transparency = transparency
	s.Parent = label
end
stroke(name, 1.5, 0.3)
stroke(kind, 1, 0.5)
stroke(description, 1, 0.5)
stroke(keys.KeyTemplate.Label, 1.6, 0.25)

holder.Parent = Drafts
local bad = 0
for _, d in holder:GetDescendants() do
	if d:IsA("GuiObject") and d.AnchorPoint ~= Vector2.new(0.5, 0.5) and not d:IsDescendantOf(keys) then
		bad += 1
	end
end
return "built FiringRangeUI_V1: " .. #holder:GetDescendants() .. " instances | anchors not 0.5 (outside the key bar): " .. bad
