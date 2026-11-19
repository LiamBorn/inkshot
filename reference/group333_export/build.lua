--!nocheck
-- Figma -> Roblox screen builder (Studio Edit mode, through execute_luau; the placeholders are filled
-- per screen). Builds StarterGui.UI.<Screen> from planner.js's element list:
--   * every layer is its own instance (Frame / ImageLabel / ImageButton / TextLabel), sizes and
--     positions in scale of the parent, so anything can be resized, recoloured or given new images;
--   * top-level parts are anchored to their nearest screen edge with an aspect lock, or, with
--     META.Board, all sit on one centred 16:9 "Board" (screens whose parts line up across the
--     width), so the screen fits PC, mobile, tablet and console;
--   * outlines (UIStroke "BaseThickness") and shadows (UIShadow "BaseBlur" / "BaseOffset" /
--     "BaseSpread") are rescaled per screen by the Scaler LocalScript, which also keeps one-line
--     texts ("FitLine") at their size past Roblox's 100 px text limit and shows a button's
--     StateHovered / StatePressed layers;
--   * one-colour pictures are white images tinted with ImageColor3 (e.tint), so they can be recoloured.
-- The planner leaves defaults out: v=1, r=0, imgT=0, multi=0, font FredokaOne, ax C, white text and
-- the white base under a gradient.
local META = { Screen = "MapVotingScreen", Figma = "Group 333 (326:6290)" }
local PLAN = {
{i=1,p=0,k="F",n="VotePanel",cx=971.1,cy=553.3,w=1066.1,h=818.7},
{i=2,p=1,k="L",n="Drip1",img="R1",cx=93,cy=692.5,w=76,h=75},
{i=3,p=1,k="L",n="Drip2",img="R2",cx=134.5,cy=689,w=68,h=68},
{i=4,p=1,k="L",n="Drip3",img="R3",cx=289.7,cy=690,w=69,h=70},
{i=5,p=1,k="F",n="Trim",cx=535,cy=411.5,w=1016,h=731},
{i=6,p=5,k="L",n="Body",img="R4",cx=508.4,cy=320.4,w=1065,h=689},
{i=7,p=5,k="L",n="Jelly",img="R5",cx=508,cy=365.5,w=1018,h=733},
{i=8,p=5,k="L",n="Rim",tint={255,255,255},img="R6",cx=508,cy=320,w=1018,h=642},
{i=9,p=5,k="F",n="Panel",cx=496.5,cy=334.5,w=885,h=561,grad={rot=90,keys={{0,55,54,66,0.04},{1,29,27,41,0.04}}},stroke={10,7,18,0,3.42,"O"},corner=23.97,shadows={{0,6.85,0,0,0,0,0,0.4,0}}},
{i=10,p=9,k="L",n="Splatter",cx=442.5,cy=280.5,w=885,h=561,imgT=0.95,corner=23.97,img="R7"},
{i=11,p=9,k="L",n="Shine",cx=442.5,cy=280.5,w=885,h=561,imgT=0.95,corner=23.97,img="R8"},
{i=12,p=9,k="F",n="Outline",cx=442.5,cy=280.5,w=881.6,h=557.6,stroke={236,236,236,0.5,1.71,"O"},corner=22.26},
{i=13,p=1,k="B",n="CloseBtn",cx=1013,cy=85.8,w=106.1,h=109.6},
{i=14,p=13,k="L",n="Drip",img="R9",cx=69.2,cy=92.9,w=73,h=80},
{i=15,p=13,k="L",n="Face",img="R10",cx=52.9,cy=57.6,w=154,h=160},
{i=16,p=13,k="L",n="Icon",img="R11",cx=51.4,cy=50.5,w=50,h=50},
{i=17,p=13,k="L",n="StateHovered",v=0,tint={255,255,255},img="R12",cx=52.9,cy=63.6,w=154,h=160},
{i=18,p=13,k="L",n="StatePressed",v=0,tint={0,0,0},img="R13",cx=52.9,cy=63.6,w=154,h=160},
{i=19,p=1,k="F",n="Slots",cx=526.5,cy=372.5,w=849,h=493},
{i=20,p=19,k="F",n="Slot2",cx=645,cy=72.5,w=400,h=145,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,2.14,"O"},corner=13.7,shadows={{0,2.57,0,0,0,0,0,0.5,0}},clip=1},
{i=21,p=20,k="F",n="Outline",cx=200,cy=72.5,w=396.6,h=141.6,stroke={255,255,255,0.15,1.71,"O"},corner=11.98},
{i=22,p=21,k="L",n="Shine",cx=198.3,cy=70.8,w=396,h=141,imgT=0.95,corner=11,img="R14"},
{i=23,p=20,k="T",n="MapName",cx=65,cy=23,w=116.4,h=40.4,ts=40.4,color={254,254,254,0},t="Name",tstroke={10,7,18,0,4},tshadow={0,1.71,10,7,18,0}},
{i=24,p=20,k="F",n="Vote1",cx=50.5,cy=104.5,w=77,h=77},
{i=25,p=24,k="L",n="Splat",cx=38.5,cy=38.5,w=77,h=77,img="R15"},
{i=26,p=24,k="L",n="Icon",cx=40.2,cy=35.8,w=23.1,h=23.1,img="R16"},
{i=27,p=20,k="F",n="Vote2",cx=168.5,cy=96.5,w=85.1,h=85.1,r=-3},
{i=28,p=27,k="L",n="Splat",cx=42.5,cy=42.5,w=77,h=77,img="R17"},
{i=29,p=27,k="L",n="Icon",cx=44.2,cy=39.8,w=23.1,h=23.1,img="R18"},
{i=30,p=20,k="F",n="Vote3",cx=224.3,cy=47.3,w=93,h=93,r=6},
{i=31,p=30,k="L",n="Splat",cx=46.5,cy=46.5,w=77,h=77,img="R19"},
{i=32,p=30,k="L",n="Icon",cx=48.2,cy=43.8,w=23.1,h=23.1,img="R20"},
{i=33,p=19,k="F",n="Slot1",cx=200,cy=72.5,w=400,h=145,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,2.14,"O"},corner=13.7,shadows={{0,2.57,0,0,0,0,0,0.5,0}},clip=1},
{i=34,p=33,k="F",n="Outline",cx=200,cy=72.5,w=396.6,h=141.6,stroke={255,255,255,0.15,1.71,"O"},corner=11.98},
{i=35,p=34,k="L",n="Shine",cx=198.3,cy=70.8,w=396,h=141,imgT=0.95,corner=11,img="R21"},
{i=36,p=33,k="T",n="MapName",cx=65.5,cy=23,w=117.4,h=40.4,ts=40.4,color={254,254,254,0},t="Name",tstroke={10,7,18,0,4},tshadow={0,1.71,10,7,18,0}},
{i=37,p=19,k="F",n="Slot3",cx=204,cy=239.5,w=400,h=145,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,2.14,"O"},corner=13.7,shadows={{0,2.57,0,0,0,0,0,0.5,0}},clip=1},
{i=38,p=37,k="F",n="Outline",cx=200,cy=72.5,w=396.6,h=141.6,stroke={255,255,255,0.15,1.71,"O"},corner=11.98},
{i=39,p=38,k="L",n="Shine",cx=198.3,cy=70.8,w=396,h=141,imgT=0.95,corner=11,img="R22"},
{i=40,p=37,k="T",n="MapName",cx=63,cy=23,w=112.1,h=40.4,ts=40.4,color={254,254,254,0},t="Name",tstroke={10,7,18,0,4},tshadow={0,1.71,10,7,18,0}},
{i=41,p=19,k="F",n="Slot4",cx=649,cy=239.5,w=400,h=145,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,2.14,"O"},corner=13.7,shadows={{0,2.57,0,0,0,0,0,0.5,0}},clip=1},
{i=42,p=41,k="F",n="Outline",cx=200,cy=72.5,w=396.6,h=141.6,stroke={255,255,255,0.15,1.71,"O"},corner=11.98},
{i=43,p=42,k="L",n="Shine",cx=198.3,cy=70.8,w=396,h=141,imgT=0.95,corner=11,img="R23"},
{i=44,p=41,k="T",n="MapName",cx=71.5,cy=23,w=130.1,h=40.4,ts=40.4,color={254,254,254,0},t="Name",tstroke={10,7,18,0,4},tshadow={0,1.71,10,7,18,0}},
{i=45,p=19,k="F",n="Slot5",cx=204,cy=420.5,w=400,h=145,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,2.14,"O"},corner=13.7,shadows={{0,2.57,0,0,0,0,0,0.5,0}},clip=1},
{i=46,p=45,k="F",n="Outline",cx=200,cy=72.5,w=396.6,h=141.6,stroke={255,255,255,0.15,1.71,"O"},corner=11.98},
{i=47,p=46,k="L",n="Shine",cx=198.3,cy=70.8,w=396,h=141,imgT=0.95,corner=11,img="R24"},
{i=48,p=45,k="T",n="MapName",cx=66,cy=23,w=118.5,h=40.4,ts=40.4,color={254,254,254,0},t="Name",tstroke={10,7,18,0,4},tshadow={0,1.71,10,7,18,0}},
{i=49,p=19,k="F",n="Slot6",cx=649,cy=420.5,w=400,h=145,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,2.14,"O"},corner=13.7,shadows={{0,2.57,0,0,0,0,0,0.5,0}},clip=1},
{i=50,p=49,k="F",n="Outline",cx=200,cy=72.5,w=396.6,h=141.6,stroke={255,255,255,0.15,1.71,"O"},corner=11.98},
{i=51,p=50,k="L",n="Shine",cx=198.3,cy=70.8,w=396,h=141,imgT=0.95,corner=11,img="R25"},
{i=52,p=49,k="T",n="MapName",cx=68.5,cy=23,w=123.8,h=40.4,ts=40.4,color={254,254,254,0},t="Name",tstroke={10,7,18,0,4},tshadow={0,1.71,10,7,18,0}},
{i=53,p=1,k="T",n="Title",cx=223.5,cy=45.5,w=460.9,h=86.6,ts=86.6,color={254,254,254,0},t="Map Voting",tstroke={10,7,18,0,4},tshadow={0,1.71,10,7,18,0}},
{i=54,p=1,k="T",n="VoteCount",cx=487.5,cy=45.5,w=106.8,h=86.6,ts=86.6,color={254,254,254,0},t="(0)",tstroke={10,7,18,0,4},tshadow={0,1.71,10,7,18,0}},
}
local ASSETS = { R1 = "rbxassetid://104842086285745", R2 = "rbxassetid://101373760448036", R3 = "rbxassetid://75885399181374", R4 = "rbxassetid://93445442335448", R5 = "rbxassetid://71139417048745", R6 = "rbxassetid://107456441253577", R7 = "rbxassetid://113873364977978", R8 = "rbxassetid://102836086334852", R9 = "rbxassetid://139730239088190", R10 = "rbxassetid://136445437446099", R11 = "rbxassetid://71753878073767", R12 = "rbxassetid://112910099771525", R13 = "rbxassetid://130921588668385", R14 = "rbxassetid://88017242062137", R15 = "rbxassetid://104534234845221", R16 = "rbxassetid://87326375012900", R17 = "rbxassetid://104534234845221", R18 = "rbxassetid://87326375012900", R19 = "rbxassetid://104534234845221", R20 = "rbxassetid://87326375012900", R21 = "rbxassetid://88017242062137", R22 = "rbxassetid://88017242062137", R23 = "rbxassetid://88017242062137", R24 = "rbxassetid://88017242062137", R25 = "rbxassetid://88017242062137" }

local CHS = game:GetService("ChangeHistoryService")
local DW, DH = 1920, 1080
local WHITE = { 255, 255, 255, 0 }

local SCALER = [==[
-- Keeps pixel values proportional to the screen (the layout itself is in scale, inside aspect-locked
-- frames): UIStroke thickness from "BaseThickness" and UIShadow blur / offset / spread from
-- "BaseBlur" / "BaseOffset" / "BaseSpread", all authored at 1920x1080.
-- Roblox draws text at most 100 px tall. A one-line label ("FitLine") whose box is taller than that is
-- drawn at 100 px and enlarged by a "BigText" UIScale, so big titles keep their size on large screens.
-- Also shows a button's StateHovered / StatePressed layers while the pointer is over it / pressing it.
local gui = script.Parent
local DW = gui:GetAttribute("DesignWidth") or 1920
local DH = gui:GetAttribute("DesignHeight") or 1080
local MAX_TEXT = 100

local function factor()
	local s = gui.AbsoluteSize
	if s.X <= 0 or s.Y <= 0 then
		return 1
	end
	return math.min(s.X / DW, s.Y / DH)
end

local function apply(d, f)
	if d:IsA("UIStroke") then
		local base = d:GetAttribute("BaseThickness")
		if base then
			-- a label's BigText UIScale enlarges its outline as well
			local big = d.Parent and d.Parent:FindFirstChild("BigText")
			local k = if big and big:IsA("UIScale") then big.Scale else 1
			d.Thickness = math.max(base * f, if base > 0 then 0.75 else 0) / k
		end
	elseif d:IsA("UIShadow") then
		local blur = d:GetAttribute("BaseBlur")
		if blur then
			d.BlurRadius = UDim.new(0, math.round(blur * f)) -- UDim offsets are whole pixels (truncated)
		end
		local offset = d:GetAttribute("BaseOffset")
		if typeof(offset) == "Vector2" then
			d.Offset = UDim2.fromOffset(math.round(offset.X * f), math.round(offset.Y * f))
		end
		local spread = d:GetAttribute("BaseSpread")
		if spread then
			d.Spread = UDim2.fromOffset(math.round(spread * f), math.round(spread * f))
		end
	end
end

local function fitLine(label)
	local parent = label.Parent
	if parent == nil or not parent:IsA("GuiBase2d") then
		return
	end
	local base = label:GetAttribute("BaseSize")
	if typeof(base) ~= "UDim2" then
		base = label.Size
		label:SetAttribute("BaseSize", base)
	end
	local need = base.Y.Scale * parent.AbsoluteSize.Y + base.Y.Offset -- the box is one line tall
	local scale = label:FindFirstChild("BigText")
	if need <= MAX_TEXT then
		if scale then
			scale:Destroy()
			label.Size = base
		end
		label.TextScaled = true
	else
		local k = need / MAX_TEXT
		if scale == nil then
			scale = Instance.new("UIScale")
			scale.Name = "BigText"
			scale.Parent = label
		end
		scale.Scale = k
		label.Size = UDim2.new(base.X.Scale / k, base.X.Offset / k, base.Y.Scale / k, base.Y.Offset / k)
		label.TextScaled = false
		label.TextSize = MAX_TEXT
	end
	local f = factor()
	for _, child in label:GetChildren() do
		apply(child, f)
	end
end

local lines = {}
local function watchLine(label)
	if lines[label] then
		return
	end
	lines[label] = true
	local parent = label.Parent
	if parent and parent:IsA("GuiBase2d") then
		parent:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			fitLine(label)
		end)
	end
	fitLine(label)
end

local function applyAll()
	local f = factor()
	for _, d in gui:GetDescendants() do
		apply(d, f)
	end
end

gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(applyAll)
gui.DescendantAdded:Connect(function(d)
	if d:IsA("TextLabel") and d:GetAttribute("FitLine") then
		watchLine(d)
	end
	apply(d, factor())
end)
applyAll()
for _, d in gui:GetDescendants() do
	if d:IsA("TextLabel") and d:GetAttribute("FitLine") then
		watchLine(d)
	end
end

local function wire(button)
	local hovered = button:FindFirstChild("StateHovered")
	local pressed = button:FindFirstChild("StatePressed")
	if hovered == nil and pressed == nil then
		return
	end
	local function set(h, p)
		if hovered then
			hovered.Visible = h
		end
		if pressed then
			pressed.Visible = p
		end
	end
	button.MouseEnter:Connect(function()
		set(true, false)
	end)
	button.MouseLeave:Connect(function()
		set(false, false)
	end)
	button.MouseButton1Down:Connect(function()
		set(false, true)
	end)
	button.MouseButton1Up:Connect(function()
		set(true, false)
	end)
end
for _, d in gui:GetDescendants() do
	if d:IsA("GuiButton") then
		wire(d)
	end
end
]==]

local folder = game:GetService("StarterGui"):FindFirstChild("UI")
assert(folder, "StarterGui.UI is missing")
assert(folder:FindFirstChild(META.Screen) == nil, "StarterGui.UI." .. META.Screen .. " already exists")

local function rgb(t)
	return Color3.fromRGB(t[1], t[2], t[3])
end

local WEIGHT_WORDS = {
	{ "ExtraLight", Enum.FontWeight.ExtraLight },
	{ "ExtraBold", Enum.FontWeight.ExtraBold },
	{ "SemiBold", Enum.FontWeight.SemiBold },
	{ "Thin", Enum.FontWeight.Thin },
	{ "Light", Enum.FontWeight.Light },
	{ "Medium", Enum.FontWeight.Medium },
	{ "Black", Enum.FontWeight.Heavy },
	{ "Heavy", Enum.FontWeight.Heavy },
	{ "Bold", Enum.FontWeight.Bold },
}
local FONTS = {}
local function fontFor(key)
	if FONTS[key] then
		return FONTS[key]
	end
	local font
	if key == "FredokaOne" then
		font = Font.fromEnum(Enum.Font.FredokaOne)
	else
		local kind, rest = string.match(key, "^(%w+):(.*)$")
		local family = "rbxasset://fonts/families/BuilderSans.json"
		local style = rest or ""
		if kind == "Montserrat" then
			family = "rbxasset://fonts/families/Montserrat.json"
		elseif kind == "Other" then
			style = string.match(style, ":(.*)$") or ""
		end
		local weight = Enum.FontWeight.Regular
		for _, pair in WEIGHT_WORDS do
			if string.find(style, pair[1], 1, true) then
				weight = pair[2]
				break
			end
		end
		local italic = if string.find(style, "Italic", 1, true) then Enum.FontStyle.Italic else Enum.FontStyle.Normal
		font = Font.new(family, weight, italic)
	end
	FONTS[key] = font
	return font
end

local POSITIONS = { O = "Outer", C = "Center", I = "Inner" }
local function strokeOn(inst, s, text)
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(s[1], s[2], s[3])
	stroke.Transparency = s[4]
	stroke.Thickness = s[5]
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke:SetAttribute("BaseThickness", s[5])
	if text then
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	else
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		pcall(function()
			stroke.BorderStrokePosition = Enum.BorderStrokePosition[POSITIONS[s[6]] or "Outer"]
		end)
	end
	stroke.Parent = inst
end

local function gradientOn(inst, g)
	local colours, alphas = {}, {}
	for _, k in g.keys do
		local t = math.clamp(k[1], 0, 1)
		table.insert(colours, ColorSequenceKeypoint.new(t, Color3.fromRGB(k[2], k[3], k[4])))
		table.insert(alphas, NumberSequenceKeypoint.new(t, math.clamp(k[5], 0, 1)))
	end
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new(colours)
	gradient.Transparency = NumberSequence.new(alphas)
	gradient.Rotation = g.rot
	gradient.Parent = inst
end

-- Figma's spread grows each side, Roblox's Spread is the total growth (half per side). A drop shadow
-- in Figma is cast from the outline too, a UIShadow from the frame alone: add the outer stroke.
-- With several UIShadows the earlier one draws on top, and Figma lists effects bottom to top.
local function shadowsOn(inst, list, stroke)
	local outer = if stroke and stroke[6] == "O" then stroke[5] else 0
	for index, s in list do
		local inset = s[9] == 1
		local spread = math.round(2 * s[4] + (if inset then 0 else 2 * outer))
		local shadow = Instance.new("UIShadow")
		shadow.Offset = UDim2.fromOffset(math.round(s[1]), math.round(s[2]))
		shadow.BlurRadius = UDim.new(0, math.round(s[3]))
		shadow.Spread = UDim2.fromOffset(spread, spread)
		shadow.Color = Color3.fromRGB(s[5], s[6], s[7])
		shadow.Transparency = s[8]
		shadow.Inset = inset
		shadow.ZIndex = index - #list - 1
		shadow:SetAttribute("BaseOffset", Vector2.new(s[1], s[2]))
		shadow:SetAttribute("BaseBlur", s[3])
		shadow:SetAttribute("BaseSpread", spread)
		shadow.Parent = inst
	end
end

-- The screen edge a top-level part follows on other aspect ratios: an edge it touches, else the third
-- its centre is in.
local function edge(lo, size, total)
	if lo <= 1 then
		return 0
	elseif lo + size >= total - 1 then
		return 1
	end
	local c = lo + size / 2
	if c < total / 3 then
		return 0
	elseif c > total * 2 / 3 then
		return 1
	end
	return 0.5
end

local gui = Instance.new("ScreenGui")
gui.Name = META.Screen
gui.Enabled = false
gui.IgnoreGuiInset = true
gui.ScreenInsets = Enum.ScreenInsets[META.Insets or "DeviceSafeInsets"] -- "None": full-screen art reaches under notches
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.ResetOnSpawn = false
gui:SetAttribute("DesignWidth", DW)
gui:SetAttribute("DesignHeight", DH)
gui:SetAttribute("Figma", META.Figma)

local scaler = Instance.new("LocalScript")
scaler.Name = "Scaler"
scaler.Parent = gui -- (source set once the screen is in the place)

local screen = Instance.new("Frame")
screen.Name = "Screen"
screen.BackgroundTransparency = 1
screen.Size = UDim2.fromScale(1, 1)
screen.Parent = gui

local root = screen
if META.Board then
	root = Instance.new("Frame")
	root.Name = "Board"
	root.BackgroundTransparency = 1
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Position = UDim2.fromScale(0.5, 0.5)
	root.Size = UDim2.fromScale(1, 1)
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = DW / DH
	aspect.AspectType = Enum.AspectType.FitWithinMaxSize
	aspect.DominantAxis = Enum.DominantAxis.Width
	aspect.Parent = root
	root.Parent = screen
end

local made = { [0] = { inst = root, w = DW, h = DH, top = not META.Board, z = 0, names = {} } }
local counts = {}
local missing = {}

local function place(inst, e, parent, anchor)
	if parent.top and e.k ~= "D" then
		if e.w >= DW - 20 and e.h >= DH - 20 then
			inst.AnchorPoint = Vector2.new(0.5, 0.5)
			inst.Position = UDim2.fromScale(e.cx / DW, e.cy / DH)
			inst.Size = UDim2.fromScale(e.w / DW, e.h / DH)
		else
			local ax, ay = edge(e.cx - e.w / 2, e.w, DW), edge(e.cy - e.h / 2, e.h, DH)
			inst.AnchorPoint = Vector2.new(ax, ay)
			inst.Position = UDim2.fromScale((e.cx + (ax - 0.5) * e.w) / DW, (e.cy + (ay - 0.5) * e.h) / DH)
			inst.Size = UDim2.fromScale(e.w / DW, e.h / DH)
			local aspect = Instance.new("UIAspectRatioConstraint")
			aspect.AspectRatio = e.w / math.max(e.h, 0.01)
			aspect.AspectType = Enum.AspectType.FitWithinMaxSize
			aspect.DominantAxis = Enum.DominantAxis.Width
			aspect.Parent = inst
		end
	else
		inst.AnchorPoint = anchor
		inst.Position = UDim2.fromScale((e.cx + (anchor.X - 0.5) * e.w) / parent.w, (e.cy + (anchor.Y - 0.5) * e.h) / parent.h)
		inst.Size = UDim2.fromScale(e.w / parent.w, e.h / parent.h)
	end
	inst.Rotation = e.r or 0
end

local function uniqueName(parent, name)
	local names = parent.names
	local n = (names[name] or 0) + 1
	names[name] = n
	return if n == 1 then name else name .. n
end

local function textLabel(e, parent, shadow)
	local label = Instance.new("TextLabel")
	label.Name = uniqueName(parent, if shadow then e.n .. "Shadow" else e.n)
	label.BackgroundTransparency = 1
	label.BorderSizePixel = 0
	label.FontFace = fontFor(e.font or "FredokaOne")
	label.TextScaled = true -- (also wraps; never set TextWrapped = false after it: that turns TextScaled off)
	label.TextXAlignment = if e.ax == "L" then Enum.TextXAlignment.Left elseif e.ax == "R" then Enum.TextXAlignment.Right else Enum.TextXAlignment.Center
	label.TextYAlignment = Enum.TextYAlignment.Center
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = 100
	cap.Parent = label
	if e.multi ~= 1 then
		label:SetAttribute("FitLine", true) -- one line: the Scaler keeps it at size past 100 px
	end
	if shadow then
		local s = e.tshadow
		local plain = string.gsub(string.gsub(e.t, "<[^>]+>", ""), "&(%a+);", { lt = "<", gt = ">", amp = "&", quot = "\"", apos = "'" })
		label.Text = plain
		label.TextColor3 = Color3.fromRGB(s[3], s[4], s[5])
		label.TextTransparency = s[6]
		if e.tstroke then
			strokeOn(label, { s[3], s[4], s[5], s[6], e.tstroke[5] }, true)
		end
	else
		local color = e.color or WHITE
		label.RichText = e.rich == 1
		label.Text = e.t
		label.TextColor3 = rgb(color)
		label.TextTransparency = color[4]
		if e.grad then
			gradientOn(label, e.grad)
		end
		if e.tstroke then
			strokeOn(label, e.tstroke, true)
		end
	end
	return label
end

for _, e in PLAN do
	local parent = made[e.p] or made[0]
	local inst
	if e.k == "T" then
		local anchor = Vector2.new(if e.ax == "L" then 0 elseif e.ax == "R" then 1 else 0.5, 0.5)
		if e.tshadow then
			local shadow = textLabel(e, parent, true)
			local copy = table.clone(e)
			copy.cx += e.tshadow[1]
			copy.cy += e.tshadow[2]
			place(shadow, copy, parent, anchor)
			parent.z += 1
			shadow.ZIndex = parent.z
			shadow.Visible = e.v ~= 0
			shadow.Parent = parent.inst
		end
		inst = textLabel(e, parent, false)
		place(inst, e, parent, anchor)
	elseif e.k == "D" then
		inst = Instance.new("ImageLabel")
		inst.Name = uniqueName(parent, e.n)
		inst.AnchorPoint = Vector2.new(0.5, 0.5)
		inst.Position = UDim2.fromScale(0.5, 0.5)
		inst.Size = UDim2.fromScale(2, 2) -- also under notches / outside the safe area
		inst.BackgroundColor3 = Color3.fromRGB(24, 24, 26)
		inst.BackgroundTransparency = 0.3
		inst.BorderSizePixel = 0
		inst.Image = ""
		inst:SetAttribute("Note", "Figma used a blurred screenshot here; add any image, or keep it as a dim layer")
	else
		local class = if e.k == "B" then "ImageButton" elseif e.img or e.k == "L" then "ImageLabel" elseif e.op then "CanvasGroup" else "Frame"
		inst = Instance.new(class)
		inst.Name = uniqueName(parent, e.n)
		inst.BorderSizePixel = 0
		if e.bg then
			inst.BackgroundColor3 = rgb(e.bg)
			inst.BackgroundTransparency = e.bg[4]
		elseif e.grad then
			inst.BackgroundColor3 = Color3.new(1, 1, 1) -- the UIGradient colours it
			inst.BackgroundTransparency = 0
		else
			inst.BackgroundTransparency = 1
		end
		if inst:IsA("ImageLabel") or inst:IsA("ImageButton") then
			inst.ScaleType = Enum.ScaleType.Stretch
			if e.img then
				local asset = ASSETS[e.img]
				if asset then
					inst.Image = asset
				else
					table.insert(missing, e.img)
				end
			end
			inst.ImageTransparency = e.imgT or 0
			if e.tint then
				inst.ImageColor3 = rgb(e.tint) -- a white picture: recolour it here
			end
		end
		if inst:IsA("ImageButton") then
			inst.AutoButtonColor = false
		end
		if class == "CanvasGroup" then
			inst.GroupTransparency = 1 - e.op
		end
		if e.grad then
			gradientOn(inst, e.grad)
		end
		if e.corner then
			local corner = Instance.new("UICorner")
			corner.CornerRadius = if e.corner < 0 then UDim.new(0.5, 0) else UDim.new(math.min(e.corner / math.max(math.min(e.w, e.h), 0.01), 0.5), 0)
			corner.Parent = inst
		end
		if e.stroke then
			strokeOn(inst, e.stroke, false)
		end
		if e.shadows then
			shadowsOn(inst, e.shadows, e.stroke)
		end
		if e.clip == 1 and (e.r or 0) == 0 then -- (Roblox doesn't clip inside rotated frames)
			inst.ClipsDescendants = true
		end
		place(inst, e, parent, Vector2.new(0.5, 0.5))
	end
	if e.k == "D" then
		inst.ZIndex = 0
	else
		parent.z += 1
		inst.ZIndex = parent.z
	end
	inst.Visible = e.v ~= 0
	inst.Parent = if e.k == "D" then screen else parent.inst
	made[e.i] = { inst = inst, w = e.w, h = e.h, z = 0, names = {} }
	counts[inst.ClassName] = (counts[inst.ClassName] or 0) + 1
end

-- everything above only built unparented instances; the undo step covers adding the screen
local rec = CHS:TryBeginRecording("Import " .. META.Figma)
gui.Parent = folder
game:GetService("ScriptEditorService"):UpdateSourceAsync(scaler, function()
	return SCALER
end)
if rec then
	CHS:FinishRecording(rec, Enum.FinishRecordingOperation.Commit)
end

local summary = {}
for class, n in counts do
	table.insert(summary, class .. "=" .. n)
end
table.sort(summary)
return gui:GetFullName() .. " built: " .. table.concat(summary, ", ") .. (if #missing > 0 then " | MISSING ASSETS: " .. table.concat(missing, ",") else "")
