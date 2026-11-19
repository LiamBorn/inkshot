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
-- META options: Folder (build into StarterGui.UI.<Folder>, e.g. "Drafts"); Center (every GuiObject gets
-- AnchorPoint 0.5, 0.5: positions are centres, top-level parts stay centred on their design spot with an
-- aspect lock); TextFrames (a text with a drop shadow becomes a Frame holding "Shadow" and "Text"
-- labels, the shape the game's screen code reads); Board; Insets.
-- The planner leaves defaults out: v=1, r=0, imgT=0, multi=0, font FredokaOne, ax C, white text and
-- the white base under a gradient.
local META = {Screen="EquipScreen_GameLoadoutImport",Folder="Drafts",Center=true,Board=true,TextFrames=true,Insets="DeviceSafeInsets",Figma="1848:98 GameLoadout"}
local PLAN = {
{i=1,p=0,k="F",n="Title",cx=960.5,cy=155.4,w=257,h=70.8},
{i=2,p=1,k="T",n="MapName",cx=128.5,cy=23.6,w=700,h=45,ts=45,t="Map: Junkyard",tstroke={14,11,36,0,3},tshadow={0,2,0,0,0,0.5}},
{i=3,p=1,k="T",n="Subtitle",cx=128.5,cy=61.4,w=320,h=18.3,ts=18.3,grad={rot=90,keys={{0,213,217,254,0},{1,227,232,255,0}}},t="Select Your Loadout!",tstroke={16,12,42,0,2.2},tshadow={0,1,0,0,0,0.6}},
{i=4,p=0,k="F",n="Slots",cx=175.6,cy=539.5,w=209.8,h=395},
{i=5,p=4,k="L",n="Glow",tint={190,160,250},img="R1",cx=147.3,cy=62.5,w=250,h=249},
{i=6,p=4,k="F",n="SlotLabel",cx=36.7,cy=71.9,w=73.3,h=43.7},
{i=7,p=6,k="T",n="SlotType",cx=55.3,cy=12.1,w=110,h=23.1,ts=23.1,ax="L",t="Primary",tstroke={10,9,24,0,2.4}},
{i=8,p=6,k="T",n="Status",cx=31.7,cy=36.6,w=63.4,h=13.1,ts=13.1,ax="L",color={221,214,253,0},t="Selecting...",tstroke={10,9,24,0,1.6}},
{i=9,p=4,k="B",n="Slot1",cx=147.1,cy=62.3,w=125.5,h=124.5},
{i=10,p=9,k="L",n="Border",img="R2",cx=63,cy=62.5,w=128,h=127},
{i=11,p=9,k="L",n="Panel",img="R3",cx=63.5,cy=60.5,w=104,h=103},
{i=12,p=9,k="L",n="Icon",cx=64,cy=61,w=88,h=83,fill="ffdfe73e:FILL",img="R4"},
{i=13,p=9,k="T",n="Key",cx=106.1,cy=25.1,w=10.4,h=17.4,font="Montserrat:Black Italic",ts=17.4,ax="L",t="1",tstroke={10,10,18,0,1.6}},
{i=14,p=4,k="B",n="Slot2",cx=146.8,cy=169.5,w=92,h=91},
{i=15,p=14,k="F",n="Base",cx=46,cy=45.5,w=92,h=91,bg={255,255,255,0.9},corner=7},
{i=16,p=14,k="L",n="Icon",cx=47.5,cy=47,w=48,h=53,fill="c2a382bc:FILL",img="R5"},
{i=17,p=14,k="T",n="Key",cx=85,cy=14.3,w=13.5,h=17.4,font="Montserrat:Black Italic",ts=17.4,ax="L",t="2",tstroke={10,10,18,0,1.6}},
{i=18,p=4,k="B",n="Slot3",cx=147.3,cy=270,w=81,h=80},
{i=19,p=18,k="F",n="Base",cx=40.5,cy=40,w=81,h=80,bg={255,255,255,0.9},corner=6},
{i=20,p=18,k="L",n="Icon",cx=41.5,cy=40.5,w=64,h=50,fill="53f85749:FILL",img="R6"},
{i=21,p=18,k="T",n="Key",cx=75.5,cy=12.4,w=11.4,h=13.1,font="Montserrat:Black Italic",ts=13.1,ax="L",t="3",tstroke={10,10,18,0,1.6}},
{i=22,p=4,k="B",n="Slot4",cx=146.8,cy=359.5,w=72,h=71},
{i=23,p=22,k="F",n="Base",cx=36,cy=35.5,w=72,h=71,bg={255,255,255,0.9},corner=6},
{i=24,p=22,k="L",n="Icon",cx=35.5,cy=36,w=44,h=41,fill="59925729:FILL",img="R7"},
{i=25,p=22,k="T",n="Key",cx=66.7,cy=11.4,w=13.5,h=13.9,font="Montserrat:Black Italic",ts=13.9,ax="L",t="4",tstroke={10,10,18,0,1.6}},
{i=26,p=0,k="F",n="Random",cx=960.3,cy=936.8,w=504.5,h=285.6},
{i=27,p=26,k="L",n="Panel",tint={255,255,255},img="R8",cx=252.5,cy=135.3,w=177,h=72},
{i=28,p=26,k="L",n="SplatLeft",img="R9",cx=142.8,cy=142.8,w=205,h=205,r=-50.7},
{i=29,p=26,k="L",n="SplatRight",img="R10",cx=361.7,cy=142.8,w=205,h=205,r=-129.3},
{i=30,p=26,k="T",n="Label",cx=252.5,cy=135.1,w=157.7,h=40.4,ts=40.4,color={0,0,0,0},t="RANDOM"},
{i=31,p=0,k="F",n="List",cx=972,cy=316.5,w=378,h=175},
{i=32,p=31,k="B",n="Card1",cx=87.5,cy=87.5,w=175,h=175},
{i=33,p=32,k="F",n="RaritiesBackground",cx=87.5,cy=87.5,w=175,h=175},
{i=34,p=33,k="L",n="Common",tint={77,77,77},img="R11",cx=87.5,cy=87.5,w=177,h=177},
{i=35,p=33,k="L",n="Uncommon",v=0,tint={68,190,90},img="R12",cx=87.5,cy=87.5,w=177,h=177},
{i=36,p=33,k="L",n="Rare",v=0,tint={68,103,190},img="R13",cx=87.5,cy=87.5,w=177,h=177},
{i=37,p=33,k="L",n="Epic",v=0,tint={120,68,190},img="R14",cx=87.5,cy=87.5,w=177,h=177},
{i=38,p=33,k="L",n="Legendary",v=0,tint={197,140,60},img="R15",cx=87.5,cy=87.5,w=177,h=177},
{i=39,p=32,k="F",n="RaritiesMain",cx=87.5,cy=87.5,w=165,h=165},
{i=40,p=39,k="L",n="Common",img="R16",cx=82.5,cy=84.5,w=179,h=179},
{i=41,p=39,k="L",n="Uncommon",v=0,img="R17",cx=82.5,cy=84.5,w=179,h=179},
{i=42,p=39,k="L",n="Rare",v=0,img="R18",cx=82.5,cy=84.5,w=179,h=179},
{i=43,p=39,k="L",n="Epic",v=0,img="R19",cx=82.5,cy=84.5,w=179,h=179},
{i=44,p=39,k="L",n="Legendary",v=0,img="R20",cx=82.5,cy=84.5,w=179,h=179},
{i=45,p=32,k="L",n="Shade",img="R21",cx=87.5,cy=87.5,w=167,h=167},
{i=46,p=32,k="L",n="Texture",img="R22",cx=87.5,cy=87.5,w=167,h=167},
{i=47,p=32,k="L",n="Render",cx=87.5,cy=72,w=150,h=74.8,fill="8927e5f5:FILL",img="R23"},
{i=48,p=32,k="T",n="Name",cx=87.5,cy=129.9,w=165,h=23,font="Montserrat:Black",ts=23,t="AK-47",tstroke={11,11,22,0,2.2},tshadow={0,1,0,0,0,0.6}},
{i=49,p=31,k="B",n="Card2",cx=290.5,cy=87.5,w=175,h=175},
{i=50,p=49,k="F",n="RaritiesBackground",cx=87.5,cy=87.5,w=175,h=175},
{i=51,p=50,k="L",n="Common",img="R24",cx=87.8,cy=87.9,w=184,h=184},
{i=52,p=50,k="L",n="Uncommon",v=0,img="R25",cx=87.8,cy=87.9,w=184,h=184},
{i=53,p=50,k="L",n="Rare",v=0,img="R26",cx=87.8,cy=87.9,w=184,h=184},
{i=54,p=50,k="L",n="Epic",v=0,img="R27",cx=87.8,cy=87.9,w=184,h=184},
{i=55,p=50,k="L",n="Legendary",v=0,img="R28",cx=87.8,cy=87.9,w=184,h=184},
{i=56,p=49,k="F",n="RaritiesMain",cx=87.5,cy=87.9,w=165,h=165.8},
{i=57,p=56,k="L",n="Common",img="R29",cx=82.5,cy=85,w=179,h=180},
{i=58,p=56,k="L",n="Uncommon",v=0,img="R30",cx=82.5,cy=85,w=179,h=180},
{i=59,p=56,k="L",n="Rare",v=0,img="R31",cx=82.5,cy=85,w=179,h=180},
{i=60,p=56,k="L",n="Epic",v=0,img="R32",cx=82.5,cy=85,w=179,h=180},
{i=61,p=56,k="L",n="Legendary",v=0,img="R33",cx=82.5,cy=85,w=179,h=180},
{i=62,p=49,k="L",n="Shade",img="R34",cx=87.5,cy=88,w=167,h=168},
{i=63,p=49,k="L",n="Texture",img="R35",cx=87.5,cy=88.5,w=167,h=169},
{i=64,p=49,k="L",n="Render",cx=87.5,cy=72,w=150,h=74.8,fill="8927e5f5:FILL",img="R36"},
{i=65,p=49,k="T",n="Name",cx=87.5,cy=129.9,w=165,h=23,font="Montserrat:Black",ts=23,t="AK-47",tstroke={11,11,22,0,2.2},tshadow={0,1,0,0,0,0.6}}
}
local ASSETS = {R1="rbxassetid://93374750203431",R2="rbxassetid://83988810849395",R3="rbxassetid://133853716955034",R4="rbxassetid://118314303897610",R5="rbxassetid://71316816975390",R6="rbxassetid://84241507864924",R7="rbxassetid://71476133711260",R8="rbxassetid://119318078085208",R9="rbxassetid://96471428579554",R10="rbxassetid://132476091325905",R11="rbxassetid://108671130861438",R12="rbxassetid://108671130861438",R13="rbxassetid://108671130861438",R14="rbxassetid://108671130861438",R15="rbxassetid://108671130861438",R16="rbxassetid://138084666724258",R17="rbxassetid://115112846744468",R18="rbxassetid://98332958106748",R19="rbxassetid://80780903961034",R20="rbxassetid://133235812041743",R21="rbxassetid://131766650316449",R22="rbxassetid://103493759067253",R23="rbxassetid://133403298013977",R24="rbxassetid://120967497683976",R25="rbxassetid://115783128122070",R26="rbxassetid://80193306193176",R27="rbxassetid://99642279558817",R28="rbxassetid://126154666554479",R29="rbxassetid://120383104742738",R30="rbxassetid://78286460556669",R31="rbxassetid://123000289482434",R32="rbxassetid://135394952671100",R33="rbxassetid://113769658055389",R34="rbxassetid://138172315985553",R35="rbxassetid://99901390790005",R36="rbxassetid://133403298013977"}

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
if META.Folder then
	folder = folder:FindFirstChild(META.Folder)
	assert(folder, "StarterGui.UI." .. META.Folder .. " is missing")
end
assert(folder:FindFirstChild(META.Screen) == nil, folder:GetFullName() .. "." .. META.Screen .. " already exists")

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
if META.Center then
	screen.AnchorPoint = Vector2.new(0.5, 0.5)
	screen.Position = UDim2.fromScale(0.5, 0.5)
end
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
	if META.Center then
		anchor = Vector2.new(0.5, 0.5)
	end
	if parent.top and e.k ~= "D" then
		if e.w >= DW - 20 and e.h >= DH - 20 then
			inst.AnchorPoint = Vector2.new(0.5, 0.5)
			inst.Position = UDim2.fromScale(e.cx / DW, e.cy / DH)
			inst.Size = UDim2.fromScale(e.w / DW, e.h / DH)
		else
			local ax, ay = 0.5, 0.5 -- META.Center: centred on its design spot
			if not META.Center then
				ax, ay = edge(e.cx - e.w / 2, e.w, DW), edge(e.cy - e.h / 2, e.h, DH)
			end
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

local function textLabel(e, parent, shadow, name)
	local label = Instance.new("TextLabel")
	label.Name = name or uniqueName(parent, if shadow then e.n .. "Shadow" else e.n)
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
		if META.TextFrames and e.tshadow then
			-- one Frame holding the drop-shadow copy and the text, so they move, scale and rotate together
			inst = Instance.new("Frame")
			inst.Name = uniqueName(parent, e.n)
			inst.BackgroundTransparency = 1
			inst.BorderSizePixel = 0
			place(inst, e, parent, anchor)
			local inner = { inst = inst, w = e.w, h = e.h, z = 0, names = {} }
			local shadow = textLabel(e, inner, true, "Shadow")
			place(shadow, { cx = e.w / 2 + e.tshadow[1], cy = e.h / 2 + e.tshadow[2], w = e.w, h = e.h, r = 0 }, inner, anchor)
			shadow.ZIndex = 1
			shadow.Parent = inst
			local text = textLabel(e, inner, false, "Text")
			place(text, { cx = e.w / 2, cy = e.h / 2, w = e.w, h = e.h, r = 0 }, inner, anchor)
			text.ZIndex = 2
			text.Parent = inst
			counts.TextLabel = (counts.TextLabel or 0) + 2
		else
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
		end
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
-- (pcall: a recording left open by an error blocks every later recording in the plugin until Studio restarts)
local rec = CHS:TryBeginRecording("Import " .. META.Figma)
local placed, placeError = pcall(function()
	gui.Parent = folder
	game:GetService("ScriptEditorService"):UpdateSourceAsync(scaler, function()
		return SCALER
	end)
end)
if rec then
	CHS:FinishRecording(rec, if placed then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
if not placed then
	gui:Destroy()
	error("build not placed: " .. tostring(placeError))
end

local summary = {}
for class, n in counts do
	table.insert(summary, class .. "=" .. n)
end
table.sort(summary)
local anchors = ""
if META.Center then -- every GuiObject must be anchored at its centre
	local off = {}
	for _, d in gui:GetDescendants() do
		if d:IsA("GuiObject") and d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
			table.insert(off, d:GetFullName())
		end
	end
	anchors = " | anchors not 0.5,0.5: " .. #off .. (if #off > 0 then " (" .. table.concat(off, ", ", 1, math.min(#off, 5)) .. ")" else "")
end
return gui:GetFullName() .. " built: " .. table.concat(summary, ", ") .. anchors .. (if #missing > 0 then " | MISSING ASSETS: " .. table.concat(missing, ",") else "")
