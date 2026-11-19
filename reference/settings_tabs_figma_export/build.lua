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
local META = {Screen="SettingsScreen_TabsImport",Folder="Drafts",Center=true,Board=true,TextFrames=true,Insets="DeviceSafeInsets",Figma="2427:3 SettingsKit (TEMP kit of the NewInkShot Settings boards 2400:367/728/1131/1386/1602)"}
local PLAN = {
{i=1,p=0,k="F",n="Window",cx=960,cy=540,w=1148.8,h=819.9},
{i=2,p=1,k="F",n="Tabs",cx=514.6,cy=85.3,w=1029.3,h=48.3},
{i=3,p=2,k="B",n="Tab1",cx=101.8,cy=24.2,w=203.5,h=48.3},
{i=4,p=3,k="L",n="Shadow",img="R1",cx=105.8,cy=29.3,w=208,h=53},
{i=5,p=3,k="L",n="Plate",imgT=0.58,tint={10,5,20},img="R2",cx=102,cy=24.5,w=206,h=51},
{i=6,p=3,k="T",n="Label",cx=102.52,cy=29,w=190,h=31.3,font="LuckiestGuy",ts=31.3,t="GENERAL",tshadow={2,2,28,10,23,0.2}},
{i=7,p=2,k="B",n="Tab2",cx=308.2,cy=24.2,w=203.5,h=48.3},
{i=8,p=7,k="L",n="Shadow",img="R3",cx=105.8,cy=29.3,w=208,h=53},
{i=9,p=7,k="L",n="Plate",imgT=0.58,tint={10,5,20},img="R4",cx=102,cy=24.5,w=206,h=51},
{i=10,p=7,k="T",n="Label",cx=103.02,cy=28.6,w=190,h=30.9,font="LuckiestGuy",ts=30.9,t="VISUALS",tshadow={2,2,28,10,23,0.2}},
{i=11,p=2,k="B",n="Tab3",cx=514.6,cy=24.2,w=203.5,h=48.3},
{i=12,p=11,k="L",n="Shadow",img="R5",cx=105.8,cy=29.3,w=208,h=53},
{i=13,p=11,k="L",n="Plate",imgT=0.58,tint={10,5,20},img="R6",cx=102,cy=24.5,w=206,h=51},
{i=14,p=11,k="T",n="Label",cx=102.34,cy=28.2,w=190,h=30.6,font="LuckiestGuy",ts=30.6,t="KEYBINDS",tshadow={2,2,28,10,23,0.2}},
{i=15,p=2,k="B",n="Tab4",cx=721,cy=24.2,w=203.5,h=48.3},
{i=16,p=15,k="L",n="Shadow",img="R7",cx=105.8,cy=29.3,w=208,h=53},
{i=17,p=15,k="L",n="Plate",imgT=0.58,tint={10,5,20},img="R8",cx=102,cy=24.5,w=206,h=51},
{i=18,p=15,k="T",n="Label",cx=102.16,cy=29.1,w=190,h=31.3,font="LuckiestGuy",ts=31.3,t="CROSSHAIR",tshadow={2,2,28,10,23,0.2}},
{i=19,p=2,k="B",n="Tab5",cx=924.6,cy=24.2,w=209.5,h=48.3},
{i=20,p=19,k="L",n="Shadow",img="R9",cx=108.8,cy=29.3,w=214,h=53},
{i=21,p=19,k="L",n="Plate",imgT=0.58,tint={10,5,20},img="R10",cx=105,cy=24.5,w=212,h=51},
{i=22,p=19,k="T",n="Label",cx=108.63,cy=28.4,w=190,h=30.6,font="LuckiestGuy",ts=30.6,t="AUDIO",tshadow={2,2,28,10,23,0.2}},
{i=23,p=1,k="B",n="Close",cx=1108.3,cy=36.9,w=81,h=73.8},
{i=24,p=23,k="L",n="Rim",tint={242,27,82},img="R11",cx=41,cy=37,w=84,h=76},
{i=25,p=23,k="L",n="Face",tint={194,17,67},img="R12",cx=40.9,cy=37.4,w=71,h=64},
{i=26,p=23,k="T",n="X",cx=43.6,cy=43.2,w=33.7,h=46,r=1.4,font="LuckiestGuy",ts=46,ax="L",t="X",tshadow={0,1.34,90,6,32,0.6}},
{i=27,p=1,k="F",n="List",cx=304.6,cy=473.8,w=535.7,h=692.2},
{i=28,p=27,k="F",n="Panel",cx=267.8,cy=346.1,w=535.7,h=692.2,bg={0,5,27,0.55}},
{i=29,p=27,k="F",n="Rows",cx=266.7,cy=237.8,w=521,h=448.8},
{i=30,p=29,k="F",n="SliderRow",cx=261.6,cy=58.5,w=514,h=108.5},
{i=31,p=30,k="L",n="Face",tint={53,53,69},img="R13",cx=257,cy=54.5,w=516,h=111},
{i=32,p=30,k="L",n="Rim",tint={74,73,94},img="R14",cx=257,cy=54.4,w=511,h=106},
{i=33,p=30,k="T",n="Title",cx=189.2,cy=30.5,w=340,h=29.5,font="LuckiestGuy",ts=29.5,ax="L",t="FIELD OF VIEW",tshadow={0,1.5,0,0,0,0.65}},
{i=34,p=30,k="T",n="Caption",cx=188.5,cy=50.3,w=340,h=18.5,font="Other:Inter:Bold",ts=18.5,ax="L",color={156,155,166,0},t="ADJUST THE FIELD OF VIEW"},
{i=35,p=30,k="B",n="Minus",cx=39.3,cy=81.1,w=34.1,h=29.8},
{i=36,p=35,k="L",n="Shape",tint={254,254,253},img="R15",cx=17.5,cy=15,w=37,h=32},
{i=37,p=35,k="F",n="Glyph",cx=17.3,cy=16.2,w=11.5,h=6.2,bg={2,4,20,0},corner=1.2},
{i=38,p=30,k="L",n="Track",tint={34,32,44},img="R16",cx=253.5,cy=80.8,w=379,h=32},
{i=39,p=30,k="F",n="Fill",cx=253.4,cy=80.4,w=376.8,h=29.3},
{i=40,p=39,k="L",n="Art",tint={255,255,255},img="R17",cx=188.5,cy=15,w=379,h=32},
{i=41,p=30,k="B",n="Plus",cx=467.1,cy=81,w=33.8,h=30},
{i=42,p=41,k="L",n="Shape",tint={254,254,253},img="R18",cx=17,cy=15,w=36,h=32},
{i=43,p=41,k="L",n="Glyph",tint={2,4,20},img="R19",cx=17.7,cy=16.8,w=17,h=17},
{i=44,p=30,k="F",n="ValueBox",cx=430.8,cy=35.1,w=113.4,h=46.2},
{i=45,p=44,k="L",n="Shadow",img="R20",cx=58.5,cy=25,w=114,h=47},
{i=46,p=44,k="L",n="Box",tint={255,255,255},img="R21",cx=55,cy=21.5,w=112,h=45},
{i=47,p=44,k="T",n="Value",cx=55,cy=20.6,w=100,h=30.5,font="Montserrat:ExtraBold",ts=30.5,color={6,7,7,0},t="82"},
{i=48,p=29,k="F",n="ToggleRow",cx=261.6,cy=160.8,w=514,h=73},
{i=49,p=48,k="L",n="Face",tint={53,53,69},img="R22",cx=257,cy=36.5,w=516,h=75},
{i=50,p=48,k="L",n="Rim",tint={74,73,94},img="R23",cx=257,cy=36.9,w=511,h=71},
{i=51,p=48,k="T",n="Title",cx=198.55,cy=30.5,w=360,h=25.9,font="LuckiestGuy",ts=25.9,ax="L",t="SCROLL WHEEL EQUIP",tshadow={0,1.5,0,0,0,0.65}},
{i=52,p=48,k="T",n="Caption",cx=198.35,cy=52,w=360,h=17.4,font="Other:Inter:Bold",ts=17.4,ax="L",color={156,155,166,0},t="SCROLL UP OR DOWN TO EQUIP ITEMS"},
{i=53,p=48,k="B",n="Toggle",cx=444.1,cy=35.9,w=109.7,h=47.3},
{i=54,p=53,k="L",n="Pill",tint={0,5,26},img="R24",cx=55,cy=24,w=112,h=50},
{i=55,p=53,k="L",n="KnobOn",img="R25",cx=80.9,cy=24,w=50,h=39},
{i=56,p=53,k="L",n="KnobOff",tint={245,1,124},img="R26",cx=30,cy=25.9,w=50,h=36},
{i=57,p=29,k="F",n="DropRow",cx=261.6,cy=245.3,w=514,h=73},
{i=58,p=57,k="L",n="Face",tint={53,53,69},img="R27",cx=257,cy=36.5,w=516,h=75},
{i=59,p=57,k="L",n="Rim",tint={74,73,94},img="R28",cx=257,cy=36.9,w=511,h=71},
{i=60,p=57,k="T",n="Title",cx=174.25,cy=29.7,w=310,h=27,font="LuckiestGuy",ts=27,ax="L",t="AIM MODE",tshadow={0,1.5,0,0,0,0.65}},
{i=61,p=57,k="T",n="Caption",cx=173.2,cy=51.5,w=310,h=16.9,font="Other:Inter:Bold",ts=16.9,ax="L",color={156,155,166,0},t="HOLD OR TAP TO AIM"},
{i=62,p=57,k="B",n="Dropdown",cx=411.3,cy=36.2,w=146.4,h=43.2},
{i=63,p=62,k="L",n="Shadow",img="R29",cx=77,cy=25.5,w=151,h=48},
{i=64,p=62,k="L",n="Box",tint={255,255,255},img="R30",cx=73.5,cy=22,w=149,h=46},
{i=65,p=62,k="T",n="Value",cx=63.55,cy=25.1,w=104,h=21,font="LuckiestGuy",ts=21,ax="L",color={4,5,25,0},t="HOLD"},
{i=66,p=62,k="L",n="Arrow",tint={4,5,25},img="R31",cx=126.6,cy=21.2,w=22,h=18},
{i=67,p=29,k="F",n="KeyRow",cx=261.6,cy=329.3,w=514,h=72},
{i=68,p=67,k="L",n="Face",tint={53,53,69},img="R32",cx=257,cy=36,w=516,h=74},
{i=69,p=67,k="L",n="Rim",tint={74,73,94},img="R33",cx=257,cy=36.4,w=511,h=70},
{i=70,p=67,k="T",n="Title",cx=144.9,cy=38.6,w=245,h=26.3,font="LuckiestGuy",ts=26.3,ax="L",t="SLIDE",tshadow={0,1.5,0,0,0,0.65}},
{i=71,p=67,k="T",n="Key1",cx=315.2,cy=41.4,w=66,h=31.3,font="LuckiestGuy",ts=31.3,t="C",tshadow={0,1.5,0,0,0,0.65}},
{i=72,p=67,k="T",n="Key2",cx=386,cy=41.1,w=66,h=24.9,font="LuckiestGuy",ts=24.9,t="LCTRL",tshadow={0,1.5,0,0,0,0.65}},
{i=73,p=67,k="B",n="Trash",cx=456.2,cy=36.6,w=25.4,h=27.2},
{i=74,p=73,k="L",n="Art",img="R34",cx=13,cy=14,w=28,h=30},
{i=75,p=29,k="F",n="SwatchRow",cx=261.6,cy=412.8,w=514,h=72},
{i=76,p=75,k="L",n="Face",tint={53,53,69},img="R35",cx=257,cy=36,w=516,h=74},
{i=77,p=75,k="L",n="Rim",tint={74,73,94},img="R36",cx=257,cy=36.4,w=511,h=70},
{i=78,p=75,k="T",n="Title",cx=187.6,cy=38.6,w=330,h=25.7,font="LuckiestGuy",ts=25.7,ax="L",t="COLOR",tshadow={0,1.5,0,0,0,0.65}},
{i=79,p=75,k="B",n="Swatch",cx=440,cy=39.3,w=75.5,h=44.6},
{i=80,p=79,k="L",n="Shadow",img="R37",cx=39.5,cy=24,w=76,h=45},
{i=81,p=79,k="L",n="Box",tint={255,255,255},img="R38",cx=36,cy=20.5,w=74,h=43},
{i=82,p=29,k="L",n="Outline73",tint={255,255,255},img="R39",cx=260.9,cy=162,w=527,h=89},
{i=83,p=29,k="L",n="Outline108",tint={255,255,255},img="R40",cx=261,cy=60,w=527,h=125},
{i=84,p=27,k="F",n="Thumb",cx=531.8,cy=164.1,w=7.7,h=328.1,bg={173,172,179,0}},
{i=85,p=1,k="F",n="Divider",cx=585.2,cy=473.8,w=7.7,h=692.2,bg={255,255,255,0.55}},
{i=86,p=1,k="F",n="Info",cx=790.7,cy=473.8,w=403.2,h=692.2},
{i=87,p=86,k="F",n="Panel",cx=201.6,cy=346.1,w=403.2,h=692.2,bg={0,5,27,0.55}},
{i=88,p=86,k="F",n="Preview",cx=201.8,cy=111.6,w=322.1,h=166.6},
{i=89,p=88,k="F",n="Box",cx=161,cy=83.3,w=322.1,h=166.6,bg={255,255,255,0},stroke={21,22,31,0.3,1.5,"O"},corner=3},
{i=90,p=86,k="T",n="Title",cx=202.6,cy=44.4,w=367,h=32.6,font="LuckiestGuy",ts=32.6,ax="L",t="TOGGLE MATCH INFO"},
{i=91,p=86,k="F",n="Underline",cx=202.6,cy=61.9,w=366.7,h=2.9,bg={255,255,255,0.71}},
{i=92,p=86,k="T",n="Description",cx=203.1,cy=117.1,w=367,h=89,font="Montserrat:SemiBold",ts=23.3,ax="L",multi=1,color={185,182,189,0},t="When enabled, pressing the Match\nInfo bind toggles the screen. When\ndisabled, hold the bind to keep it\nopen."},
{i=93,p=86,k="F",n="Foot",cx=201.6,cy=643.2,w=367.2,h=50},
{i=94,p=93,k="B",n="Lobby",cx=88.8,cy=25,w=177.6,h=50},
{i=95,p=94,k="L",n="Face",tint={53,53,69},img="R41",cx=89,cy=25,w=180,h=52},
{i=96,p=94,k="L",n="Rim",tint={74,73,94},img="R42",cx=88.9,cy=25.4,w=176,h=48},
{i=97,p=94,k="T",n="Label",cx=88.82,cy=25,w=160,h=23,font="LuckiestGuy",ts=23,t="LOBBY",tshadow={0,1.5,0,0,0,0.65}},
{i=98,p=93,k="B",n="ResetTab",cx=278.4,cy=25,w=177.6,h=50},
{i=99,p=98,k="L",n="Face",tint={53,53,69},img="R43",cx=89,cy=25,w=180,h=52},
{i=100,p=98,k="L",n="Rim",tint={74,73,94},img="R44",cx=88.9,cy=25.4,w=176,h=48},
{i=101,p=98,k="T",n="Label",cx=88.85,cy=25,w=160,h=23,font="LuckiestGuy",ts=23,t="RESET TAB",tshadow={0,1.5,0,0,0,0.65}}
}
local ASSETS = {R1="rbxassetid://119381116182920",R2="rbxassetid://138826841861755",R3="rbxassetid://119381116182920",R4="rbxassetid://138826841861755",R5="rbxassetid://119381116182920",R6="rbxassetid://138826841861755",R7="rbxassetid://119381116182920",R8="rbxassetid://138826841861755",R9="rbxassetid://119004461993707",R10="rbxassetid://137478820966860",R11="rbxassetid://117218415954144",R12="rbxassetid://73839928614048",R13="rbxassetid://77426768297375",R14="rbxassetid://101472526880331",R15="rbxassetid://126002796114600",R16="rbxassetid://93763161599379",R17="rbxassetid://93763161599379",R18="rbxassetid://87684069663628",R19="rbxassetid://126454093075993",R20="rbxassetid://97316145864385",R21="rbxassetid://113758627828484",R22="rbxassetid://125026850998944",R23="rbxassetid://110519292760402",R24="rbxassetid://139862419921024",R25="rbxassetid://97740489896058",R26="rbxassetid://102579656970101",R27="rbxassetid://125026850998944",R28="rbxassetid://110519292760402",R29="rbxassetid://73013583352059",R30="rbxassetid://128889422400870",R31="rbxassetid://89764385769469",R32="rbxassetid://77493747457960",R33="rbxassetid://111985374421513",R34="rbxassetid://94597783919734",R35="rbxassetid://77493747457960",R36="rbxassetid://111985374421513",R37="rbxassetid://138873042724755",R38="rbxassetid://95290928628193",R39="rbxassetid://97290787663222",R40="rbxassetid://117100583819181",R41="rbxassetid://85503346310230",R42="rbxassetid://124017772357124",R43="rbxassetid://85503346310230",R44="rbxassetid://124017772357124"}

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
	elseif key == "LuckiestGuy" then
		font = Font.fromEnum(Enum.Font.LuckiestGuy) -- same file as Figma's Luckiest Guy (TextSize = Figma size)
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
