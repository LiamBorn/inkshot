--[[
	Inventory build (2026-10-13) — builds the TEMP Inventory frame StarterGui.UI.Drafts.InventoryScreen from the live
	InkShot parts (reference/inventory/PLAN.md §2): Settings' Heading (title splat), tab pills and CloseBtn, the Weapon
	Shop's Currency, BackBtn, panel art (Halftone / Splatter / Shine) and lime button face; everything else native.
	Layout = the preview's 1920x1080 design (reference/inventory/preview/src/inventory.js) inside an aspect-locked Stage.
	Run from Studio (Edit): loadstring(HttpService:GetAsync(url))()  -> returns a summary string.
	The binder (InventoryController.InventoryScreen) finds parts by these names; runtime rows come from Screen.Templates.
]]

local UI = game:GetService("StarterGui"):WaitForChild("UI")
local Drafts = UI:WaitForChild("Drafts")
local SRC_SETTINGS = UI:FindFirstChild("SettingsScreen") or Drafts:FindFirstChild("SettingsScreen")
local SRC_SHOP = UI:FindFirstChild("WeaponShopScreen") or Drafts:FindFirstChild("WeaponShopScreen")
assert(SRC_SETTINGS and SRC_SHOP, "Settings / WeaponShop templates missing")

local FONT = Font.new("rbxasset://fonts/families/FredokaOne.json")
local OUTLINE = Color3.fromRGB(10, 7, 18)
local WHITE = Color3.new(1, 1, 1)
local MUTED = Color3.fromRGB(176, 172, 214)
local ART = {
	Lock = "rbxassetid://136957181147772",
	Check = "rbxassetid://94297137960352",
	Sparkle1 = "rbxassetid://87915535746677",
	Sparkle2 = "rbxassetid://131736108857190",
	Magnifier = "rbxassetid://92372084656505",
	Coin = "rbxassetid://70980319228237",
	Halftone = "rbxassetid://74079943993671",
	Splatter = "rbxassetid://92008053144829",
	Shine = "rbxassetid://112085067851033",
	Splat1 = "rbxassetid://100490368720940",
	Splat3 = "rbxassetid://89322531316842",
}
local GRAD = {
	Lime = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(200, 251, 74)), ColorSequenceKeypoint.new(0.45, Color3.fromRGB(174, 238, 34)), ColorSequenceKeypoint.new(1, Color3.fromRGB(111, 191, 10)) }),
	Blue = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(126, 206, 255)), ColorSequenceKeypoint.new(0.5, Color3.fromRGB(44, 140, 250)), ColorSequenceKeypoint.new(1, Color3.fromRGB(22, 86, 214)) }),
	Dark = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(42, 34, 70)), ColorSequenceKeypoint.new(1, Color3.fromRGB(21, 16, 41)) }),
	Grey = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(150, 148, 172)), ColorSequenceKeypoint.new(1, Color3.fromRGB(92, 90, 116)) }),
	Navy = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(42, 34, 70)), ColorSequenceKeypoint.new(1, Color3.fromRGB(21, 16, 41)) }),
	Jelly = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(160, 222, 255)), ColorSequenceKeypoint.new(0.45, Color3.fromRGB(86, 186, 255)), ColorSequenceKeypoint.new(1, Color3.fromRGB(20, 92, 230)) }),
}

-- ------------------------------------------------------------------------------------------- helpers
-- every box is authored in its parent's design pixels (pw x ph): centre-anchored, scale-sized
local function place(inst: GuiObject, pw: number, ph: number, x: number, y: number, w: number, h: number)
	inst.AnchorPoint = Vector2.new(0.5, 0.5)
	inst.Position = UDim2.fromScale((x + w / 2) / pw, (y + h / 2) / ph)
	inst.Size = UDim2.fromScale(w / pw, h / ph)
end
local function frame(name: string, parent: Instance, z: number?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.ZIndex = z or 1
	f.Parent = parent
	return f
end
local function corner(parent: Instance, scale: number?, px: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = if px then UDim.new(0, px) else UDim.new(scale or 0.2, 0)
	c.Parent = parent
	return c
end
local function stroke(parent: Instance, thickness: number, color: Color3?, contextual: boolean?, transparency: number?)
	local s = Instance.new("UIStroke")
	s.Thickness = thickness
	s.Color = color or OUTLINE
	s.Transparency = transparency or 0
	s.ApplyStrokeMode = if contextual then Enum.ApplyStrokeMode.Contextual else Enum.ApplyStrokeMode.Border
	s.LineJoinMode = Enum.LineJoinMode.Round
	s:SetAttribute("BaseThickness", thickness)
	s.Parent = parent
	return s
end
local function gradient(parent: Instance, seq: ColorSequence, rotation: number?)
	local g = Instance.new("UIGradient")
	g.Color = seq
	g.Rotation = rotation or 90
	g.Parent = parent
	return g
end
local function fill(parent: Instance, color: Color3, transparency: number?)
	local p = parent :: any
	p.BackgroundColor3 = color
	p.BackgroundTransparency = transparency or 0
end
local function label(name: string, parent: Instance, text: string, o: { [string]: any }?): TextLabel
	o = o or {}
	local l = Instance.new("TextLabel")
	l.Name = name
	l.BackgroundTransparency = 1
	l.FontFace = FONT
	l.Text = text
	l.TextColor3 = (o :: any).Color or WHITE
	l.TextXAlignment = (o :: any).Align or Enum.TextXAlignment.Center
	l.TextYAlignment = Enum.TextYAlignment.Center
	-- TextWrapped before TextScaled: writing TextWrapped = false afterwards turns TextScaled off
	l.TextWrapped = (o :: any).Wrap == true
	l.TextScaled = true
	if (o :: any).Wrap ~= true then
		l:SetAttribute("FitLine", true) -- UiScale: one-line labels taller than 100 px are drawn at 100 and enlarged
	end
	l.ZIndex = (o :: any).Z or 1
	l.Size = UDim2.fromScale(1, 1)
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.Position = UDim2.fromScale(0.5, 0.5)
	if (o :: any).Stroke then
		stroke(l, (o :: any).Stroke, (o :: any).StrokeColor, true)
	end
	l.Parent = parent
	return l
end
-- the game's "Text + Shadow" title (UiScale keeps the Shadow copy in sync)
local function title(name: string, parent: Instance, text: string, strokePx: number, z: number?, color: Color3?): Frame
	local holder = frame(name, parent, z)
	local shadow = label("Shadow", holder, text, { Color = OUTLINE, Stroke = strokePx, Z = 1 })
	shadow.Position = UDim2.fromScale(0.5, 0.56)
	label("Text", holder, text, { Color = color or WHITE, Stroke = strokePx, Z = 2 })
	return holder
end
local function image(name: string, parent: Instance, img: string, z: number?, transparency: number?): ImageLabel
	local i = Instance.new("ImageLabel")
	i.Name = name
	i.BackgroundTransparency = 1
	i.Image = img
	i.ImageTransparency = transparency or 0
	i.ScaleType = Enum.ScaleType.Fit
	i.ZIndex = z or 1
	i.Size = UDim2.fromScale(1, 1)
	i.AnchorPoint = Vector2.new(0.5, 0.5)
	i.Position = UDim2.fromScale(0.5, 0.5)
	i.Parent = parent
	return i
end
local function aspect(parent: Instance, ratio: number)
	local a = Instance.new("UIAspectRatioConstraint")
	a.AspectRatio = ratio
	a.Parent = parent
end
-- a glossy pill button: a clone of Settings' tab (Face with gradient, stroke, shadow, shine, bubbles, gloss, outline)
local TAB_SRC = SRC_SETTINGS.Screen.Tabs.AudioBtn
local function pillButton(name: string, parent: Instance, seq: ColorSequence, z: number?): ImageButton
	local b = TAB_SRC:Clone()
	b.Name = name
	b.ZIndex = z or 2
	local face = b:FindFirstChild("Face") :: Frame
	face.Position = UDim2.fromScale(0.5, 0.5)
	face.Size = UDim2.fromScale(1, 1)
	local g = face:FindFirstChildOfClass("UIGradient")
	if g then
		g.Color = seq
	end
	local old = face:FindFirstChild("Title")
	if old then
		old:Destroy()
	end
	b.Parent = parent
	return b
end

-- ------------------------------------------------------------------------------------------- root
local old = Drafts:FindFirstChild("InventoryScreen")
if old then
	old:Destroy()
end
local gui = Instance.new("ScreenGui")
gui.Name = "InventoryScreen"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Enabled = false
gui:SetAttribute("Design", "InventoryTemp")
gui:SetAttribute("DesignWidth", 1920) -- UiScale / UiScreens.spec: every registered screen has a design size
gui:SetAttribute("DesignHeight", 1080)
gui:SetAttribute("BuiltBy", "reference/inventory/build/C/template/build_template.lua")

local backdrop = frame("Backdrop", gui, 0)
fill(backdrop, Color3.fromRGB(14, 10, 36), 0.4)
backdrop.Size = UDim2.fromScale(1, 1)
backdrop.Active = true

local screen = frame("Screen", gui, 1)
screen.AnchorPoint = Vector2.new(0.5, 0.5)
screen.Position = UDim2.fromScale(0.5, 0.5)
screen.Size = UDim2.fromScale(1, 1)

-- the design stage: 1920x1080, aspect-locked, centred (letterboxed on other aspects)
local stage = frame("Stage", screen, 1)
stage.AnchorPoint = Vector2.new(0.5, 0.5)
stage.Position = UDim2.fromScale(0.5, 0.5)
stage.Size = UDim2.fromScale(1, 1)
aspect(stage, 1920 / 1080)
local W, H = 1920, 1080

-- ---- Heading (Settings' title splat, retitled)
local heading = SRC_SETTINGS.Screen.Heading:Clone()
heading.Parent = stage
place(heading, W, H, 52, 34, 568, 207)
heading.Rotation = -2
for _, d in heading:GetDescendants() do
	if d:IsA("TextLabel") then
		d.Text = "INVENTORY"
		d.TextWrapped = false -- the 9-letter word must not wrap
		d.TextScaled = true
	end
end
-- Settings' label is 0.62 of the splat (128 design px): FitLine would draw at 100 px and enlarge, clipping "INVENTORY".
-- 0.46 (95 px) stays under 100 px.
local headingLabel = heading:FindFirstChild("Label")
if headingLabel and headingLabel:IsA("GuiObject") then
	headingLabel.Size = UDim2.fromScale(headingLabel.Size.X.Scale, 0.46)
end

-- ---- Tabs (Settings' pills): ALL / CRATES / CONSUMABLES
local tabs = frame("Tabs", stage, 2)
place(tabs, W, H, 640, 112, 750, 66)
tabs:SetAttribute("SelectedGradient", GRAD.Lime)
tabs:SetAttribute("IdleGradient", GRAD.Dark)
local tabDefs = { { "AllBtn", "ALL", 170 }, { "CratesBtn", "CRATES", 230 }, { "ConsumablesBtn", "CONSUMABLES", 318 } }
local tx = 0
for i, def in tabDefs do
	local b = pillButton(def[1], tabs, if i == 1 then GRAD.Lime else GRAD.Dark, 2)
	place(b, 750, 66, tx, 0, def[3], 66)
	tx += def[3] + 16
	local t = title("Title", b:FindFirstChild("Face") :: Instance, def[2], 3, 8)
	place(t, def[3], 66, 16, 14, def[3] - 32, 38)
	b:SetAttribute("Tab", if i == 1 then "All" elseif i == 2 then "Crate" else "Consumable")
end

-- ---- Currency (the Shop's)
local currency = SRC_SHOP.Screen.Currency:Clone()
currency.Parent = stage
place(currency, W, H, 1560, 88, 330, 148)

-- ---- Panel: a native jelly rim around the Shop panel's art (halftone, splatter, shine)
local panel = frame("Panel", stage, 2)
place(panel, W, H, 110, 252, 1700, 688)
local rim = frame("Rim", panel, 1)
place(rim, 1700, 688, -18, -18, 1736, 724)
fill(rim, WHITE)
gradient(rim, GRAD.Jelly, 90)
corner(rim, nil, 48)
stroke(rim, 5, OUTLINE)
local rimGloss = frame("Gloss", rim, 2)
place(rimGloss, 1736, 724, 8, 6, 1720, 712)
corner(rimGloss, nil, 44)
stroke(rimGloss, 3, WHITE, false, 0.35)
local body = frame("Body", panel, 3)
place(body, 1700, 688, 0, 0, 1700, 688)
fill(body, WHITE)
gradient(body, GRAD.Navy, 90)
corner(body, nil, 32)
stroke(body, 4, OUTLINE)
body.ClipsDescendants = true
image("Halftone", body, ART.Halftone, 1, 0.9).ScaleType = Enum.ScaleType.Stretch
image("Splatter", body, ART.Splatter, 2, 0.95).ScaleType = Enum.ScaleType.Stretch
image("Shine", body, ART.Shine, 3, 0.95).ScaleType = Enum.ScaleType.Stretch
local bubbles = frame("Bubbles", panel, 4)
bubbles.Size = UDim2.fromScale(1, 1)
bubbles.Position = UDim2.fromScale(0.5, 0.5)
bubbles.AnchorPoint = Vector2.new(0.5, 0.5)
for i, b in { { -24, -26, 44 }, { 30, -34, 22 }, { 1690, 196, 32 }, { 1696, 240, 16 }, { 1660, 680, 24 } } do
	local o = frame("Bubble" .. i, bubbles, 4)
	place(o, 1700, 688, b[1], b[2], b[3], b[3])
	fill(o, WHITE)
	gradient(o, GRAD.Jelly, 135)
	corner(o, 0.5)
	stroke(o, 3, OUTLINE)
	local hi = frame("Hi", o, 5)
	place(hi, b[3], b[3], b[3] * 0.18, b[3] * 0.14, b[3] * 0.36, b[3] * 0.24)
	fill(hi, WHITE, 0.15)
	corner(hi, 0.5)
end
-- the grid scrolls inside the body
local grid = Instance.new("ScrollingFrame")
grid.Name = "Grid"
grid.BackgroundTransparency = 1
grid.BorderSizePixel = 0
grid.ScrollBarThickness = 8
grid.ScrollBarImageColor3 = WHITE
grid.ScrollBarImageTransparency = 0.2
grid.ScrollingDirection = Enum.ScrollingDirection.Y
grid.CanvasSize = UDim2.fromScale(0, 1)
grid.ZIndex = 5
grid.Parent = panel
place(grid, 1700, 688, 28, 18, 1644, 652)

-- ---- Back (the Shop's)
local back = SRC_SHOP.Screen.BackBtn:Clone()
back.Parent = stage
place(back, W, H, 34, 966, 300, 83)

-- ---- footer hint
local footer = frame("Footer", stage, 2)
place(footer, W, H, 960, 984, 840, 40)
local fl = label("Text", footer, "Crates open on the lobby plate - everyone nearby gets to watch!", { Color = MUTED, Stroke = 2.5, Align = Enum.TextXAlignment.Right })
fl.TextScaled = true

-- ---- empty / notice line (in the panel)
local notice = frame("Empty", panel, 6)
place(notice, 1700, 688, 300, 300, 1100, 60)
notice.Visible = false
label("Text", notice, "Nothing here yet - finish weekly quests and open crates to fill your inventory!", { Color = MUTED, Stroke = 2.5 })

-- ---------------------------------------------------------------------------------------------- the pop-up
local dim = frame("PopupDim", screen, 20)
fill(dim, Color3.fromRGB(8, 6, 22), 0.38)
dim.Size = UDim2.fromScale(1, 1)
dim.Position = UDim2.fromScale(0.5, 0.5)
dim.AnchorPoint = Vector2.new(0.5, 0.5)
dim.Visible = false
dim.Active = true

-- the pop-up gets its own aspect-locked stage ABOVE the dim (the dim covers the letterbox too)
local popupStage = frame("PopupStage", screen, 21)
popupStage.AnchorPoint = Vector2.new(0.5, 0.5)
popupStage.Position = UDim2.fromScale(0.5, 0.5)
popupStage.Size = UDim2.fromScale(1, 1)
aspect(popupStage, 1920 / 1080)
local popup = frame("Popup", popupStage, 21)
popup.Size = UDim2.fromScale(1, 1)
popup.Position = UDim2.fromScale(0.5, 0.5)
popup.AnchorPoint = Vector2.new(0.5, 0.5)
popup.Visible = false
local CW, CH = 920, 684
local card = frame("Card", popup, 21)
place(card, W, H, 500, 196, CW, CH)
local cardScale = Instance.new("UIScale")
cardScale.Name = "Pose"
cardScale.Parent = card
local crim = frame("Rim", card, 21)
place(crim, CW, CH, -16, -16, CW + 32, CH + 32)
fill(crim, WHITE)
gradient(crim, GRAD.Jelly, 90)
corner(crim, nil, 52)
stroke(crim, 5, OUTLINE)
local crimGloss = frame("Gloss", crim, 22)
place(crimGloss, CW + 32, CH + 32, 7, 6, CW + 18, CH + 20)
corner(crimGloss, nil, 48)
stroke(crimGloss, 3, WHITE, false, 0.35)
local cbody = frame("Body", card, 23)
place(cbody, CW, CH, 0, 0, CW, CH)
fill(cbody, WHITE)
gradient(cbody, GRAD.Navy, 90)
corner(cbody, nil, 36)
stroke(cbody, 4, OUTLINE)
cbody.ClipsDescendants = true
image("Halftone", cbody, ART.Halftone, 23, 0.9).ScaleType = Enum.ScaleType.Stretch
image("Shine", cbody, ART.Shine, 23, 0.95).ScaleType = Enum.ScaleType.Stretch

local function view(name: string): Frame
	local v = frame(name, card, 24)
	place(v, CW, CH, 0, 0, CW, CH)
	return v
end
local function header(v: Frame, text: string, sub: string)
	local t = title("Title", v, text, 6, 26)
	place(t, CW, CH, 120, 22, CW - 240, 74)
	local s = frame("Sub", v, 26)
	place(s, CW, CH, 120, 100, CW - 240, 28)
	label("Text", s, sub, { Color = MUTED, Stroke = 2.5, Z = 26 })
end
-- a showcase box: rays, ink glow, the item (a ViewportFrame or an image goes in Item), sparkles, OWN pill
local function showcase(v: Frame)
	local S = frame("Showcase", v, 25)
	place(S, CW, CH, 36, 138, 404, 362)
	fill(S, Color3.fromRGB(8, 6, 24), 0.45)
	corner(S, nil, 28)
	S.ClipsDescendants = true
	local rays = frame("Rays", S, 25)
	place(rays, 404, 362, -198, -219, 800, 800)
	for i = 1, 8 do
		local r = frame("Ray" .. i, rays, 25)
		place(r, 800, 800, 370, 0, 60, 800)
		r.Rotation = (i - 1) * 22.5
		fill(r, WHITE, 0.86)
	end
	local glow = image("Glow", S, ART.Splat3, 26, 0.55)
	place(glow, 404, 362, 62, 40, 280, 280)
	local item = frame("Item", S, 27)
	place(item, 404, 362, 42, 30, 320, 270)
	for i, p in { { 46, 40, 34, ART.Sparkle1 }, { 330, 64, 28, ART.Sparkle2 }, { 300, 230, 24, ART.Sparkle1 } } do
		local sp = image("Sparkle" .. i, S, p[4], 28, 0)
		place(sp, 404, 362, p[1], p[2], p[3], p[3])
	end
	local own = frame("Own", S, 29)
	place(own, 404, 362, 82, 304, 240, 46)
	fill(own, Color3.fromRGB(10, 8, 28), 0.15)
	corner(own, 0.5)
	stroke(own, 3, WHITE, false, 0.3)
	local ot = title("Title", own, "YOU OWN x0", 2.5, 30)
	place(ot, 240, 46, 14, 6, 212, 34)
	return S
end
-- a card button: a pill with a small line over a big line (OPEN / x5), optional lock + NEED line + icon
local function cardButton(name: string, parent: Instance, x: number, y: number, w: number, h: number, seq: ColorSequence, small: string, big: string, withIcon: boolean?)
	local b = pillButton(name, parent, seq, 30)
	place(b, CW, CH, x, y, w, h)
	local face = b:FindFirstChild("Face") :: Instance
	local left = if withIcon then 74 else 12
	local s = title("Small", face, small, 2.5, 9)
	place(s, w, h, left, 12, w - left - 12, 26)
	local bigT = title("Big", face, big, 4.5, 9)
	place(bigT, w, h, left, 36, w - left - 12, 50)
	if withIcon then
		local ic = image("Icon", face, ART.Magnifier, 9)
		place(ic, w, h, 16, 24, 52, 46)
	end
	local lock = image("Lock", b, ART.Lock, 12)
	place(lock, w, h, w - 42, -18, 50, 50)
	lock.Visible = false
	local need = frame("Need", b, 12)
	place(need, w, h, 18, h - 6, w - 36, 30)
	fill(need, OUTLINE, 0.1)
	corner(need, 0.5)
	label("Text", need, "NEED 1 MORE", { Color = Color3.fromRGB(255, 160, 160), Stroke = 0, Z = 13 })
	need.Visible = false
	return b
end

-- ---- CrateView
local cv = view("CrateView")
header(cv, "KOI CRATE", "12 SKINS INSIDE  -  OPENS ON THE LOBBY PLATE")
showcase(cv)
local odds = frame("Odds", cv, 25)
place(odds, CW, CH, 468, 138, 424, 360)
local oh = title("Header", odds, "DROP ODDS", 3, 26)
place(oh, 424, 360, 0, 0, 200, 40)
oh:FindFirstChild("Text"):SetAttribute("Align", "Left")
for _, n in { "Text", "Shadow" } do
	(oh:FindFirstChild(n) :: TextLabel).TextXAlignment = Enum.TextXAlignment.Left
end
for i = 1, 5 do
	local row = frame("Row" .. i, odds, 26)
	place(row, 424, 360, 0, 52 + (i - 1) * 54, 424, 42)
	local pill = frame("Pill", row, 26)
	place(pill, 424, 42, 0, 2, 160, 36)
	fill(pill, WHITE)
	corner(pill, 0.5)
	stroke(pill, 3, OUTLINE)
	local pl = label("Text", pill, "COMMON", { Color = Color3.fromRGB(20, 14, 34), Z = 27 })
	pl.Size = UDim2.fromScale(0.86, 0.66)
	local track = frame("Track", row, 26)
	place(track, 424, 42, 178, 13, 160, 16)
	fill(track, Color3.new(0, 0, 0), 0.55)
	corner(track, 0.5)
	local f = frame("Fill", track, 27)
	f.AnchorPoint = Vector2.new(0, 0.5)
	f.Position = UDim2.fromScale(0, 0.5)
	f.Size = UDim2.fromScale(0.5, 1)
	fill(f, WHITE)
	corner(f, 0.5)
	local pct = frame("Pct", row, 26)
	place(pct, 424, 42, 344, 2, 80, 38)
	local pt = label("Text", pct, "35%", { Stroke = 3, Align = Enum.TextXAlignment.Right, Z = 27 })
	pt.TextXAlignment = Enum.TextXAlignment.Right
end
local refund = frame("Refund", odds, 26)
place(refund, 424, 360, 0, 322, 424, 36)
local coin = image("Coin", refund, ART.Coin, 26)
place(coin, 424, 36, 0, 0, 36, 36)
local rt = frame("Line", refund, 26)
place(rt, 424, 36, 44, 2, 380, 32)
local rtl = label("Text", rt, "Already own the skin? +2,500 coins", { Color = MUTED, Stroke = 2.5, Z = 27 })
rtl.TextXAlignment = Enum.TextXAlignment.Left
local buttons = frame("Buttons", cv, 30)
place(buttons, CW, CH, 0, 0, CW, CH)
cardButton("ContentsBtn", buttons, 36, 526, 252, 96, GRAD.Blue, "CONTENTS", "VIEW", true)
cardButton("Open1Btn", buttons, 308, 526, 186, 96, GRAD.Lime, "OPEN", "x1")
cardButton("Open5Btn", buttons, 507, 526, 186, 96, GRAD.Lime, "OPEN", "x5")
cardButton("Open10Btn", buttons, 706, 526, 186, 96, GRAD.Lime, "OPEN", "x10")
local hint = frame("Hint", cv, 26)
place(hint, CW, CH, 60, 640, CW - 120, 28)
label("Text", hint, "Crates open on the lobby plate - everyone nearby gets to watch!", { Color = MUTED, Stroke = 2, Z = 26 })

-- ---- ContentsView
local tv = view("ContentsView")
tv.Visible = false
header(tv, "WHAT'S INSIDE", "Koi Crate  -  12 skins  -  odds per crate")
local backPill = pillButton("BackPill", tv, GRAD.Blue, 30)
place(backPill, CW, CH, 30, 26, 120, 60)
local bpt = title("Title", backPill:FindFirstChild("Face") :: Instance, "< BACK", 3, 9)
place(bpt, 120, 60, 10, 12, 100, 36)
local list = Instance.new("ScrollingFrame")
list.Name = "List"
list.BackgroundColor3 = Color3.fromRGB(8, 6, 24)
list.BackgroundTransparency = 0.5
list.BorderSizePixel = 0
list.ScrollBarThickness = 10
list.ScrollBarImageColor3 = WHITE
list.ScrollingDirection = Enum.ScrollingDirection.Y
list.CanvasSize = UDim2.fromScale(0, 2)
list.ZIndex = 25
list.Parent = tv
place(list, CW, CH, 36, 138, 848, 470)
corner(list, nil, 22)
local fine = frame("Fineprint", tv, 26)
place(fine, CW, CH, 36, 616, 848, 52)
local ft = label("Text", fine, "A crate rolls a rarity first, then one skin of that rarity. A skin you already own pays coins instead. Odds are the same for everyone.", { Color = MUTED, Wrap = true, Z = 26 })
ft.TextWrapped = true

-- ---- ConsumableView
local uv = view("ConsumableView")
uv.Visible = false
header(uv, "2x XP BOOST", "BOOST  -  WORKS IN EVERY MODE")
showcase(uv)
local what = frame("What", uv, 25)
place(what, CW, CH, 468, 138, 424, 360)
local wh = title("Header", what, "WHAT IT DOES", 3, 26)
place(wh, 424, 360, 0, 0, 240, 40)
for _, n in { "Text", "Shadow" } do
	(wh:FindFirstChild(n) :: TextLabel).TextXAlignment = Enum.TextXAlignment.Left
end
local desc = frame("Desc", what, 26)
place(desc, 424, 360, 0, 50, 424, 170)
local dl = label("Text", desc, "Double XP from every match you play for 30 minutes.", { Stroke = 2, Wrap = true, Z = 26, Color = Color3.fromRGB(230, 228, 250) })
dl.TextXAlignment = Enum.TextXAlignment.Left
dl.TextYAlignment = Enum.TextYAlignment.Top
local status = frame("Status", what, 26)
place(status, 424, 360, 0, 236, 424, 46)
fill(status, Color3.new(0, 0, 0), 0.55)
corner(status, 0.5)
local sf = frame("Fill", status, 27)
sf.AnchorPoint = Vector2.new(0, 0.5)
sf.Position = UDim2.fromScale(0.01, 0.5)
sf.Size = UDim2.fromScale(0, 0.82)
fill(sf, WHITE)
gradient(sf, GRAD.Lime, 90)
corner(sf, 0.5)
local slt = frame("Label", status, 28)
place(slt, 424, 46, 10, 4, 404, 38)
label("Text", slt, "LASTS 30:00  -  NOT ACTIVE", { Stroke = 2.5, Z = 28 })
cardButton("UseBtn", uv, 310, 526, 300, 96, GRAD.Lime, "USE", "x1")
local stamp = frame("Stamp", uv, 40)
place(stamp, CW, CH, 106, 250, 264, 80)
fill(stamp, WHITE)
gradient(stamp, GRAD.Lime, 90)
corner(stamp, 0.3)
stroke(stamp, 5, OUTLINE)
stamp.Rotation = -10
stamp.Visible = false
local stt = title("Title", stamp, "ACTIVE!", 5, 41)
place(stt, 264, 80, 14, 8, 236, 64)

-- the close button (Settings'), over the card's corner
local close = SRC_SETTINGS.Screen.CloseBtn:Clone()
close.Parent = card
close.ZIndex = 45
place(close, CW, CH, CW - 64, -54, 112, 118)
for _, d in close:GetDescendants() do
	if d:IsA("GuiObject") then
		d.ZIndex = 45 + d.ZIndex
	end
end

-- ---------------------------------------------------------------------------------------------- templates
local templates = frame("Templates", screen, 1)
templates.Visible = false
templates.Size = UDim2.fromScale(1, 1)

-- Section: "---- CRATES (26) ----"   (design 1644 x 52 in the grid)
local section = frame("Section", templates, 6)
section.Size = UDim2.fromScale(1, 0.08)
local sw, sh = 1644, 52
local rl = frame("RuleL", section, 6)
place(rl, sw, sh, 40, 22, 600, 5)
fill(rl, WHITE, 0.45)
corner(rl, 0.5)
local rr = frame("RuleR", section, 6)
place(rr, sw, sh, 1004, 22, 600, 5)
fill(rr, WHITE, 0.45)
corner(rr, 0.5)
local sl = frame("Label", section, 7)
place(sl, sw, sh, 652, 4, 300, 44)
label("Text", sl, "CRATES", { Stroke = 3.5, Z = 7 })
local badge = frame("Badge", section, 7)
place(badge, sw, sh, 940, 9, 56, 34)
fill(badge, Color3.fromRGB(255, 51, 51))
corner(badge, 0.5)
stroke(badge, 3, OUTLINE)
local bl = label("Count", badge, "0", { Stroke = 2.5, Z = 8 })
bl.Size = UDim2.fromScale(0.8, 0.8)

-- Tile (206 x 232): ImageButton hit area; Body holds the card; Hover = UiFx's hover state layer (yellow outline)
local TW, TH = 206, 232
local tile = Instance.new("ImageButton")
tile.Name = "Tile"
tile.BackgroundTransparency = 1
tile.Image = ""
tile.AutoButtonColor = false
tile.Size = UDim2.fromScale(0.125, 0.33)
tile.ZIndex = 6
tile:SetAttribute("DripStyle", "Ooze")
tile.Parent = templates
local hover = frame("Hover", tile, 5)
place(hover, TW, TH, -10, -10, TW + 20, TH + 20)
fill(hover, Color3.fromRGB(255, 226, 64), 0.05)
corner(hover, nil, 34)
hover.Visible = false
for i, x in { 0.28, 0.7 } do
	local d = frame("Drip" .. i, tile, 4)
	place(d, TW, TH, TW * x - 9, TH - 14, 18, 40)
	fill(d, WHITE)
	corner(d, 0.5)
	stroke(d, 3, OUTLINE)
end
local tb = frame("Body", tile, 6)
place(tb, TW, TH, 0, 0, TW, TH)
local tpose = Instance.new("UIScale")
tpose.Name = "Pose"
tpose.Parent = tb
local card2 = frame("Card", tb, 6)
place(card2, TW, TH, 0, 0, TW, TH)
fill(card2, WHITE)
gradient(card2, ColorSequence.new(Color3.fromRGB(255, 96, 92), Color3.fromRGB(128, 12, 32)), 90)
corner(card2, nil, 24)
stroke(card2, 5, OUTLINE)
card2.ClipsDescendants = true
local trays = frame("Rays", card2, 6)
place(trays, TW, TH, -147, -197, 500, 500)
for i = 1, 9 do
	local r = frame("Ray" .. i, trays, 6)
	place(r, 500, 500, 226, 0, 48, 500)
	r.Rotation = (i - 1) * 20
	fill(r, WHITE, 0.88)
end
image("Halftone", card2, ART.Halftone, 7, 0.82).ScaleType = Enum.ScaleType.Stretch
local gloss = frame("Gloss", card2, 8)
place(gloss, TW, TH, 0, 0, TW, 70)
fill(gloss, WHITE)
local gg = Instance.new("UIGradient")
gg.Rotation = 90
gg.Transparency = NumberSequence.new(0.68, 1)
gg.Parent = gloss
local rimLine = frame("RimLine", tb, 9)
place(rimLine, TW, TH, 3, 3, TW - 6, TH - 6)
corner(rimLine, nil, 21)
stroke(rimLine, 3, WHITE, false, 0.45)
local icon = frame("Icon", tb, 10)
place(icon, TW, TH, 14, 12, TW - 28, TH - 80)
local band = frame("NameBand", tb, 11)
place(band, TW, TH, 9, TH - 60, TW - 18, 50)
fill(band, Color3.fromRGB(10, 8, 28), 0.5)
corner(band, nil, 16)
local nm = frame("ItemName", tb, 12)
place(nm, TW, TH, 18, TH - 56, TW - 36, 42)
label("Text", nm, "Koi Crate", { Stroke = 3, Z = 12 })
local count = frame("Count", tb, 13)
place(count, TW, TH, TW - 128, TH - 126, 120, 64)
local ct = title("Title", count, "x7", 5.5, 13)
ct.Size = UDim2.fromScale(1, 1)
ct.Position = UDim2.fromScale(0.5, 0.5)
ct.AnchorPoint = Vector2.new(0.5, 0.5)
for _, n in { "Text", "Shadow" } do
	(ct:FindFirstChild(n) :: TextLabel).TextXAlignment = Enum.TextXAlignment.Right
end
count.Rotation = -7
local new = frame("New", tb, 14)
place(new, TW, TH, -8, -12, 80, 38)
fill(new, Color3.fromRGB(236, 40, 64))
corner(new, 0.5)
stroke(new, 3, OUTLINE)
new.Rotation = -12
label("Text", new, "NEW", { Stroke = 2.5, Z = 15 }).Size = UDim2.fromScale(0.8, 0.8)
new.Visible = false
local timer = frame("Timer", tb, 14)
place(timer, TW, TH, TW - 102, -12, 108, 38)
fill(timer, WHITE)
gradient(timer, GRAD.Lime, 90)
corner(timer, 0.5)
stroke(timer, 3, OUTLINE)
label("Text", timer, "29:59", { Stroke = 2.5, Z = 15 }).Size = UDim2.fromScale(0.82, 0.8)
timer.Visible = false

-- Well (an empty slot)
local well = frame("Well", templates, 5)
well.Size = UDim2.fromScale(0.125, 0.33)
fill(well, Color3.fromRGB(10, 8, 28), 0.5)
corner(well, nil, 24)
stroke(well, 3, WHITE, false, 0.92)

-- TierRow (848 x 60 in the list)
local LW = 848
local tier = frame("TierRow", templates, 26)
tier.Size = UDim2.new(1, 0, 0, 60)
local chev = frame("Chevron", tier, 26)
place(chev, LW, 60, 22, 20, 20, 20)
label("Text", chev, "v", { Color = Color3.fromRGB(230, 228, 250), Z = 26 })
local tp = frame("Pill", tier, 26)
place(tp, LW, 60, 54, 10, 204, 40)
fill(tp, WHITE)
corner(tp, 0.5)
stroke(tp, 3, OUTLINE)
label("Text", tp, "LEGENDARY", { Color = Color3.fromRGB(20, 14, 34), Z = 27 }).Size = UDim2.fromScale(0.86, 0.7)
local ti = frame("Info", tier, 26)
place(ti, LW, 60, 274, 12, 340, 36)
local til = label("Text", ti, "6%  -  2 skins", { Color = MUTED, Stroke = 2.5, Z = 26 })
til.TextXAlignment = Enum.TextXAlignment.Left
local ts = frame("Stars", tier, 26)
place(ts, LW, 60, LW - 230, 12, 200, 36)
local tsl = label("Text", ts, "*****", { Stroke = 2, Z = 26 })
tsl.TextXAlignment = Enum.TextXAlignment.Right

-- SkinRow (848 x 80)
local row = frame("SkinRow", templates, 26)
row.Size = UDim2.new(1, 0, 0, 80)
local hl = frame("Highlight", row, 25)
place(hl, LW, 80, 10, 3, LW - 34, 74)
fill(hl, WHITE, 0.92)
corner(hl, nil, 16)
hl.Visible = false
local rw = frame("Well", row, 26)
place(rw, LW, 80, 22, 6, 138, 68)
fill(rw, Color3.fromRGB(20, 18, 40))
corner(rw, nil, 14)
stroke(rw, 3, WHITE)
local rgun = frame("Gun", rw, 27)
place(rgun, 138, 68, 6, 4, 126, 60)
local rn = frame("SkinName", row, 26)
place(rn, LW, 80, 178, 6, 420, 40)
local rnl = label("Text", rn, "Koi Pond", { Stroke = 3, Z = 26 })
rnl.TextXAlignment = Enum.TextXAlignment.Left
local rs = frame("Sub", row, 26)
place(rs, LW, 80, 178, 46, 420, 26)
local rsl = label("Text", rs, "Ink AK skin", { Color = MUTED, Z = 26 })
rsl.TextXAlignment = Enum.TextXAlignment.Left
local rp = frame("Pct", row, 26)
place(rp, LW, 80, LW - 214, 10, 180, 42)
local rpl = label("Text", rp, "3%", { Stroke = 3, Z = 26 })
rpl.TextXAlignment = Enum.TextXAlignment.Right
local ro = frame("Owned", row, 26)
place(ro, LW, 80, LW - 268, 50, 234, 24)
ro.Visible = false
local rcheck = image("Check", ro, ART.Check, 26)
place(rcheck, 234, 24, 0, 0, 24, 24)
local rot = frame("Line", ro, 26)
place(rot, 234, 24, 28, 0, 206, 24)
local rotl = label("Text", rot, "OWNED  -  +2,500", { Color = Color3.fromRGB(170, 240, 120), Z = 26 })
rotl.TextXAlignment = Enum.TextXAlignment.Right

gui.Parent = Drafts
local n = 0
for _ in gui:GetDescendants() do
	n += 1
end
return "built Drafts.InventoryScreen: " .. n .. " descendants"
