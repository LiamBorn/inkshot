-- Builds ReplicatedFirst.LoadingGuiV2, the template of loading screen v2 (reference/loading_screen_v2/PLAN.md §3, §5).
-- Run in Edit mode (loadstring). Returns a summary. Refuses to overwrite an existing LoadingGuiV2 unless REPLACE is
-- true (Studio edits stay yours). Positions are 1920x1080 design px on a 16:9 aspect-locked Board; the runtime
-- (ReplicatedFirst.LoadingScreen.V2) finds every part by name and animates it from its resting look.
local REPLACE = ...
local ReplicatedFirst = game:GetService("ReplicatedFirst")
if ReplicatedFirst:FindFirstChild("LoadingGuiV2") and REPLACE ~= true then
	return "LoadingGuiV2 exists: not touched"
end

local A = {
	NL_N = "rbxassetid://134122149159867",
	NL_L = "rbxassetid://135323442212311",
	NL_N_Mask = "rbxassetid://101109486255694",
	NL_L_Mask = "rbxassetid://88158618245615",
	SoftGlow = "rbxassetid://107213789844223",
	LogoInk = "rbxassetid://99694588465624",
	LogoShot = "rbxassetid://119303392972192",
	LogoInkMask = "rbxassetid://76861210079725",
	LogoShotMask = "rbxassetid://97301684955533",
	Reticle = "rbxassetid://133741963976172",
	Vignette = "rbxassetid://136501142440976",
	Splat1 = "rbxassetid://100490368720940",
	Splat2 = "rbxassetid://99892032649095",
	Splat3 = "rbxassetid://89322531316842",
	Splat4 = "rbxassetid://109015510302567",
}
local FONT = Font.fromEnum(Enum.Font.FredokaOne)
local SIL = Color3.fromRGB(11, 9, 20)

local function new(class: string, props: { [string]: any }, parent: Instance?): any
	local o = Instance.new(class)
	if o:IsA("GuiObject") then
		o.AnchorPoint = Vector2.new(0.5, 0.5)
		o.BorderSizePixel = 0
	end
	for k, v in pairs(props) do
		(o :: any)[k] = v
	end
	o.Parent = parent
	return o
end
-- design px on the board
local function P(x: number, y: number): UDim2
	return UDim2.fromScale(x / 1920, y / 1080)
end
local function frame(name, x, y, w, h, parent, props)
	local p = { Name = name, Position = P(x, y), Size = P(w, h), BackgroundTransparency = 1 }
	for k, v in pairs(props or {}) do
		p[k] = v
	end
	return new("Frame", p, parent)
end
local function image(name, img, x, y, w, h, parent, props)
	local p = { Name = name, Image = img, Position = P(x, y), Size = P(w, h), BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Stretch }
	for k, v in pairs(props or {}) do
		p[k] = v
	end
	return new("ImageLabel", p, parent)
end
local function circle(name, x, y, d, color, parent, z)
	local c = frame(name, x, y, d, d, parent, { BackgroundTransparency = 1, BackgroundColor3 = color, ZIndex = z or 1 })
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, c)
	return c
end
local function text(name, value, x, y, w, h, size, color, parent, props)
	local p = {
		Name = name, Text = value, FontFace = FONT, TextColor3 = color, TextScaled = false, TextSize = size,
		BackgroundTransparency = 1, Position = P(x, y), Size = P(w, h), TextWrapped = true,
	}
	for k, v in pairs(props or {}) do
		p[k] = v
	end
	local t = new("TextLabel", p, parent)
	t:SetAttribute("BaseTextSize", size)
	return t
end

local gui = Instance.new("ScreenGui")
gui.Name = "LoadingGuiV2"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ScreenInsets = Enum.ScreenInsets.None
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 1000 -- above every ScreenPolicy layer (Transition = 70)
gui.Enabled = false
gui:SetAttribute("Style", "V2")
local fader = new("Frame", { Name = "Fader", Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Active = true }, gui)

-- Backdrop: navy -> plum, three drifting ink glows, v1's two faint splats, a vignette (full bleed, screen fractions)
local backdrop = new("Frame", { Name = "Backdrop", Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0, ZIndex = 1 }, fader)
new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(11, 12, 30), Color3.fromRGB(23, 14, 44)) }, backdrop)
local function backImage(name, img, x, y, h, color, transparency, rot, z)
	local l = new("ImageLabel", {
		Name = name, Image = img, Position = UDim2.fromScale(x, y), Size = UDim2.fromScale(h, h), BackgroundTransparency = 1,
		ImageColor3 = color, ImageTransparency = transparency, Rotation = rot or 0, ZIndex = z,
	}, backdrop)
	new("UIAspectRatioConstraint", { AspectRatio = 1, AspectType = Enum.AspectType.ScaleWithParentSize, DominantAxis = Enum.DominantAxis.Height }, l)
	return l
end
backImage("GlowA", A.SoftGlow, 430 / 1920, 330 / 1080, 1.4, Color3.fromRGB(46, 150, 255), 0.62, 0, 2)
backImage("GlowB", A.SoftGlow, 1500 / 1920, 760 / 1080, 1.3, Color3.fromRGB(196, 74, 255), 0.64, 0, 2)
backImage("GlowC", A.SoftGlow, 960 / 1920, 1060 / 1080, 1.05, Color3.fromRGB(92, 52, 255), 0.74, 0, 2)
backImage("InkLeft", A.Splat2, 0.1, 0.86, 0.7, Color3.fromRGB(43, 91, 215), 0.86, -20, 3)
backImage("InkRight", A.Splat4, 0.93, 0.2, 0.8, Color3.fromRGB(138, 60, 224), 0.86, 160, 3)
new("ImageLabel", { Name = "Vignette", Image = A.Vignette, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 4 }, backdrop)

local board = new("Frame", { Name = "Board", Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 5 }, fader)
new("UIAspectRatioConstraint", { AspectRatio = 16 / 9, AspectType = Enum.AspectType.FitWithinMaxSize, DominantAxis = Enum.DominantAxis.Width }, board)

-- The studio card: the group logo's N and L (the user's transparent NL logo, 640 px wide, centred at (960, 452))
local card = frame("Card", 960, 540, 1920, 1080, board, { ZIndex = 10 })
image("Spot", A.SoftGlow, 960, 452, 1100, 1100, card, { ImageColor3 = Color3.fromRGB(150, 120, 255), ImageTransparency = 1, ZIndex = 1 })
image("Bloom", A.SoftGlow, 960, 452, 900, 900, card, { ImageColor3 = Color3.fromRGB(170, 215, 255), ImageTransparency = 1, ZIndex = 2 })
local ring = frame("Ring", 960, 452, 500, 500, card, { ZIndex = 3 })
new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, ring)
local ringStroke = new("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = 18, Transparency = 1 }, ring)
ringStroke:SetAttribute("BaseThickness", 18)
local cardDrops = frame("Drops", 960, 540, 1920, 1080, card, { ZIndex = 4 })
for i = 1, 12 do
	circle("Drop" .. i, 960, 452, 22, if i % 3 == 1 then Color3.new(1, 1, 1) else Color3.fromRGB(90, 185, 255), cardDrops, 4)
end
local ghosts = frame("Ghosts", 960, 540, 1920, 1080, card, { ZIndex = 5 })
local LETTERS = {
	N = { x = 839.28, y = 453.55, w = 398.57, h = 375.61, art = A.NL_N, mask = A.NL_N_Mask, z = 7 },
	L = { x = 1131.70, y = 452.00, w = 296.61, h = 388.41, art = A.NL_L, mask = A.NL_L_Mask, z = 8 },
}
for _, name in { "N", "L" } do
	local d = LETTERS[name]
	for i = 1, 3 do
		image("Ghost" .. name .. i, d.mask, d.x, d.y, d.w, d.h, ghosts, { ImageColor3 = Color3.fromRGB(60, 50, 110), ImageTransparency = 1, ZIndex = 5 })
	end
	local letter = frame(name, d.x, d.y, d.w, d.h, card, { ZIndex = d.z })
	letter:SetAttribute("Home", Vector2.new(d.x, d.y))
	letter:SetAttribute("Box", Vector2.new(d.w, d.h))
	new("ImageLabel", { Name = "Rim", Image = d.mask, Position = UDim2.fromScale(0.5 - 3 / d.w, 0.5 - 3 / d.h), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ImageColor3 = Color3.fromRGB(96, 84, 170), ImageTransparency = 0.15, ZIndex = 1 }, letter)
	new("ImageLabel", { Name = "Sil", Image = d.mask, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ImageColor3 = SIL, ZIndex = 2 }, letter)
	local clip = new("Frame", { Name = "Clip", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.fromScale(1, 0), BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = 3 }, letter)
	clip.AnchorPoint = Vector2.new(0.5, 1)
	local art = new("ImageLabel", { Name = "Art", Image = d.art, Position = UDim2.fromScale(0.5, 1), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 3 }, clip)
	art.AnchorPoint = Vector2.new(0.5, 1)
	local shine = new("ImageLabel", { Name = "Shine", Image = d.mask, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ImageTransparency = 1, ZIndex = 4 }, letter)
	new("UIGradient", { Transparency = NumberSequence.new(1) }, shine)
end
text("Caption", "NightKillerYT  \u{00D7}  LiamBorn", 960, 722, 900, 44, 30, Color3.new(1, 1, 1), card, { TextTransparency = 1, ZIndex = 9 })

-- The game logo: v1's INKSHOT halves (960 x 384 at (960, 452))
local logo = frame("Logo", 960, 452, 960, 384, board, { ZIndex = 12 })
new("UIScale", { Name = "Zoom", Scale = 1 }, logo)
local function logoImage(name, img, x, y, w, h, props)
	local p = { Name = name, Image = img, Position = UDim2.fromScale(x, y), Size = UDim2.fromScale(w, h), BackgroundTransparency = 1 }
	for k, v in pairs(props) do
		p[k] = v
	end
	return new("ImageLabel", p, logo)
end
logoImage("GlowBlue", A.SoftGlow, 0.5 - 250 / 960, 0.5, 880 / 960, 880 / 384, { ImageColor3 = Color3.fromRGB(46, 150, 255), ImageTransparency = 1, ZIndex = 1 })
logoImage("GlowPurple", A.SoftGlow, 0.5 + 250 / 960, 0.5, 880 / 960, 880 / 384, { ImageColor3 = Color3.fromRGB(196, 74, 255), ImageTransparency = 1, ZIndex = 1 })
local logoDrops = new("Frame", { Name = "Drops", Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 2 }, logo)
for i = 1, 14 do
	local c = new("Frame", { Name = "Drop" .. i, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(20 / 960, 20 / 384), BackgroundTransparency = 1, BackgroundColor3 = if i % 2 == 1 then Color3.fromRGB(80, 170, 255) else Color3.fromRGB(205, 110, 255), ZIndex = 2 }, logoDrops)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, c)
end
for _, h in { { "Ink", A.LogoInk, A.LogoInkMask, 0.27736, 0.50441, 0.55472, 0.96847, 4 }, { "Shot", A.LogoShot, A.LogoShotMask, 0.70802, 0.5, 0.58396, 1, 3 } } do
	local half = new("Frame", { Name = h[1], Position = UDim2.fromScale(h[4], h[5]), Size = UDim2.fromScale(h[6], h[7]), BackgroundTransparency = 1, ZIndex = h[8] }, logo)
	new("ImageLabel", { Name = "Art", Image = h[2], Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ImageTransparency = 1, ZIndex = 1 }, half)
	local shine = new("ImageLabel", { Name = "Shine", Image = h[3], Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ImageTransparency = 1, ZIndex = 2 }, half)
	new("UIGradient", { Transparency = NumberSequence.new(1) }, shine)
end
logo:SetAttribute("OCentre", Vector2.new(0.75693, 0.51072))
logoImage("Reticle", A.Reticle, 0.75693, 0.51072, 0.19486, 0.48728, { ImageTransparency = 1, ZIndex = 6 })
local oButton = new("TextButton", { Name = "OButton", Text = "", AutoButtonColor = false, Position = UDim2.fromScale(0.75693, 0.51072), Size = UDim2.fromScale(0.16, 0.4), BackgroundTransparency = 1, ZIndex = 7 }, logo)
new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, oButton)

-- Easter egg: the ink splat that hits the screen when the crosshair is shot (hidden until then)
local splat = frame("Splat", 1490, 250, 380, 380, board, { ZIndex = 20 })
new("ImageLabel", { Name = "Main", Image = A.Splat3, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ImageColor3 = Color3.fromRGB(178, 70, 255), ImageTransparency = 1, Rotation = 25, ZIndex = 2 }, splat)
new("ImageLabel", { Name = "Hi", Image = A.Splat3, Position = UDim2.fromScale(0.5 - 30 / 380, 0.5 - 34 / 380), Size = UDim2.fromScale(110 / 380, 110 / 380), BackgroundTransparency = 1, ImageColor3 = Color3.fromRGB(235, 160, 255), ImageTransparency = 1, Rotation = 25, ZIndex = 3 }, splat)
for i, d in { { -70, 22 }, { 20, 26 }, { 95, 18 } } do
	local drip = new("Frame", { Name = "Drip" .. i, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5 + d[1] / 380, 0.5 + 60 / 380), Size = UDim2.fromScale(d[2] / 380, 0), BackgroundColor3 = Color3.fromRGB(178, 70, 255), BackgroundTransparency = 1, ZIndex = 1 }, splat)
	drip.AnchorPoint = Vector2.new(0.5, 0)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, drip)
	local blob = new("Frame", { Name = "Blob" .. i, Position = UDim2.fromScale(0.5 + d[1] / 380, 0.5 + 60 / 380), Size = UDim2.fromScale(d[2] * 1.25 / 380, d[2] * 1.25 / 380), BackgroundColor3 = Color3.fromRGB(178, 70, 255), BackgroundTransparency = 1, ZIndex = 1 }, splat)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, blob)
end
local splatDrops = frame("Drops", 960, 540, 1920, 1080, board, { ZIndex = 21 })
splatDrops.Name = "SplatDrops"
for i = 1, 12 do
	circle("Drop" .. i, 1490, 250, 20, if i % 2 == 1 then Color3.fromRGB(178, 70, 255) else Color3.fromRGB(230, 150, 255), splatDrops, 21)
end

-- The developer in the bottom-left corner: a dark silhouette of a dev's real avatar (rbxthumb, set at runtime)
local dev = frame("Dev", 230, 1002, 550, 550, board, { ZIndex = 30 })
new("ImageLabel", { Name = "Glow", Image = A.SoftGlow, Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromScale(0.9, 0.9), BackgroundTransparency = 1, ImageColor3 = Color3.fromRGB(70, 165, 255), ImageTransparency = 0.78, ZIndex = 1 }, dev)
new("ImageLabel", { Name = "Rim", Image = "", Position = UDim2.fromScale(0.5 - 5 / 550, 0.5 - 4 / 550), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ImageColor3 = Color3.fromRGB(70, 165, 255), ZIndex = 2 }, dev)
new("ImageLabel", { Name = "Sil", Image = "", Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ImageColor3 = SIL, ZIndex = 3 }, dev)
new("ImageLabel", { Name = "Color", Image = "", Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ImageTransparency = 1, ZIndex = 4 }, dev)
new("TextButton", { Name = "Hit", Text = "", AutoButtonColor = false, Position = UDim2.fromScale(0.45, 0.42), Size = UDim2.fromScale(0.55, 0.55), BackgroundTransparency = 1, ZIndex = 5 }, dev)
local devDrops = frame("DevDrops", 960, 540, 1920, 1080, board, { ZIndex = 31 })
for i = 1, 12 do
	circle("Drop" .. i, 196, 900, 18, if i % 2 == 1 then Color3.new(1, 1, 1) else Color3.fromRGB(70, 165, 255), devDrops, 31)
end

-- The speech bubble (sized to its line at runtime; anchored at its left middle, by the tail)
local bubble = new("Frame", { Name = "Bubble", Position = P(344, 1004), Size = P(600, 64), BackgroundTransparency = 1, ZIndex = 32, Active = true }, board)
bubble.AnchorPoint = Vector2.new(0, 0.5)
new("UIScale", { Name = "Pop", Scale = 1 }, bubble)
local shadow = new("Frame", { Name = "Shadow", Position = UDim2.new(0.5, 0, 0.5, 6), Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.65, ZIndex = 1 }, bubble)
new("UICorner", { Name = "Corner", CornerRadius = UDim.new(0, 26) }, shadow)
local pill = new("Frame", { Name = "Pill", Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0, ZIndex = 3 }, bubble)
new("UICorner", { Name = "Corner", CornerRadius = UDim.new(0, 26) }, pill)
local tail = new("Frame", { Name = "Tail", Position = UDim2.new(0, 4, 0.62, 0), Size = UDim2.fromOffset(28, 28), Rotation = 50, BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0, ZIndex = 2 }, bubble)
tail:SetAttribute("BaseSize", 28)
local line = text("Text", "", 0.5, 0.5, 1, 1, 30, Color3.fromRGB(23, 20, 42), bubble, { ZIndex = 4, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Center })
line.Position = UDim2.fromScale(0.5, 0.5)
line.Size = UDim2.new(1, -56, 1, -20)
local tag = text("Tag", "LIAM  \u{2022}  DEV", 0, -0.5, 400, 30, 22, Color3.fromRGB(70, 165, 255), bubble, { ZIndex = 4, TextXAlignment = Enum.TextXAlignment.Left })
tag.AnchorPoint = Vector2.new(0, 1)
tag.Position = UDim2.new(0, 8, 0, -6)
tag.Size = UDim2.fromScale(1.5, 0.5)

-- The loading block (bottom right): LOADING  64% / the ink bar / the status line
local loading = frame("Loading", 1650, 994, 440, 130, board, { ZIndex = 34 })
local function block(x, y) -- design px -> fraction of the loading block (x 1430..1870, y 929..1059)
	return UDim2.fromScale((x - 1430) / 440, (y - 929) / 130)
end
local label = text("Label", "LOADING", 0, 0, 300, 44, 36, Color3.new(1, 1, 1), loading, { ZIndex = 2, TextXAlignment = Enum.TextXAlignment.Left })
label.Position = block(1440 + 150, 946)
label.Size = UDim2.fromScale(300 / 440, 44 / 130)
local percent = text("Percent", "0%", 0, 0, 160, 44, 36, Color3.new(1, 1, 1), loading, { ZIndex = 2, TextXAlignment = Enum.TextXAlignment.Right })
percent.Position = block(1860 - 80, 946)
percent.Size = UDim2.fromScale(160 / 440, 44 / 130)
local bar = new("Frame", { Name = "Bar", Position = block(1650, 994), Size = UDim2.fromScale(420 / 440, 24 / 130), BackgroundColor3 = Color3.fromRGB(9, 10, 26), BackgroundTransparency = 0.08, ZIndex = 3 }, loading)
new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, bar)
local barStroke = new("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = 3, Transparency = 0.05, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, bar)
barStroke:SetAttribute("BaseThickness", 3)
local fill = new("Frame", { Name = "Fill", Position = UDim2.fromScale(4 / 420, 0.5), Size = UDim2.fromScale(0, 16 / 24), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0, ZIndex = 4 }, bar)
fill.AnchorPoint = Vector2.new(0, 0.5)
new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, fill)
new("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(46, 150, 255), Color3.fromRGB(196, 74, 255)) }, fill)
local stripes = new("Frame", { Name = "Stripes", Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.84, ZIndex = 5 }, fill)
new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, stripes)
new("UIGradient", { Transparency = NumberSequence.new(0) }, stripes)
local gloss = new("Frame", { Name = "Gloss", Position = UDim2.fromScale(0.5, 0.3), Size = UDim2.fromScale(0.98, 0.26), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.72, ZIndex = 6 }, fill)
new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, gloss)
local flash = new("Frame", { Name = "Flash", Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, ZIndex = 7 }, fill)
new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, flash)
local head = new("ImageLabel", { Name = "Head", Image = A.Splat1, Position = UDim2.fromScale(4 / 420, 0.5), Size = UDim2.fromScale(40 / 420, 40 / 24), BackgroundTransparency = 1, ImageColor3 = Color3.fromRGB(218, 120, 255), ImageTransparency = 1, ZIndex = 8 }, bar)
local status = text("Status", "Joining the server...", 0, 0, 420, 30, 23, Color3.new(1, 1, 1), loading, { ZIndex = 2, TextXAlignment = Enum.TextXAlignment.Left, TextTransparency = 0.34 })
status.Position = block(1650, 1036)
status.Size = UDim2.fromScale(420 / 440, 30 / 130)

local old = ReplicatedFirst:FindFirstChild("LoadingGuiV2")
if old then
	old:Destroy()
end
gui.Parent = ReplicatedFirst
return "built LoadingGuiV2: " .. #gui:GetDescendants() .. " descendants"
