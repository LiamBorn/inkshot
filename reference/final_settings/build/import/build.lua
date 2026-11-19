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
local META = {Screen="SettingsScreen_Final",Folder="Drafts",Center=true,Board=true,TextFrames=true,Insets="DeviceSafeInsets",Figma="1549:38 FinalSettings · Build"}
local PLAN = {
{i=1,p=0,k="L",n="Background",img="R1",cx=960,cy=540,w=1920,h=1080},
{i=2,p=0,k="L",n="Fades",img="R2",cx=960,cy=540,w=1920,h=1080},
{i=3,p=0,k="F",n="PanelSplats",cx=1150.6,cy=549.6,w=1500.6,h=1058.6},
{i=4,p=3,k="L",n="TopLeft",fill="c0c1118a:FILL",img="R3",cx=119.7,cy=119.7,w=190,h=190,r=18,tint={73,243,101}},
{i=5,p=3,k="L",n="TopRight",fill="c0c1118a:FILL",img="R4",cx=1239.7,cy=107.7,w=130,h=130,r=-75,tint={73,243,101}},
{i=6,p=3,k="L",n="BottomRight",fill="c0c1118a:FILL",img="R5",cx=1369.7,cy=927.7,w=190,h=190,r=-32,tint={73,243,101}},
{i=7,p=0,k="L",n="Panel",img="R6",cx=1200.9,cy=537.5,w=1402,h=819},
{i=8,p=0,k="L",n="BorderSplat",fill="c0c1118a:FILL",img="R7",cx=507,cy=940,w=120,h=120,r=40,tint={73,243,101}},
{i=9,p=0,k="F",n="Header",cx=1199.9,cy=210.5,w=1324,h=103.7},
{i=10,p=9,k="T",n="Title",cx=400.05,cy=29.7,w=800,h=56.6,ts=56.6,ax="L",t="GENERAL"},
{i=11,p=9,k="T",n="Subtitle",cx=453.3,cy=71.3,w=900,h=19.6,ts=19.6,ax="L",color={200,200,200,0},t="Tune how InkShot looks, sounds and plays."},
{i=12,p=9,k="F",n="Divider",cx=662.7,cy=102.7,w=1322.6,h=1.9,bg={51,51,51,0}},
{i=13,p=0,k="F",n="List",cx=1200.7,cy=545,w=1369.9,h=546,clip=1},
{i=14,p=13,k="F",n="Prototypes",v=0,cx=684.9,cy=274.3,w=1341.9,h=521.2},
{i=15,p=14,k="F",n="SliderRow",cx=670.9,cy=38.4,w=1341.9,h=76.8},
{i=16,p=15,k="F",n="Bg",cx=670.9,cy=38.4,w=1341.9,h=76.8,bg={38,38,38,0},shadows={{0,4.8,5.76,0,0,0,0,0.65,0}}},
{i=17,p=15,k="T",n="Title",cx=372.75,cy=28.7,w=700,h=27.7,ts=27.7,ax="L",t="MUSIC"},
{i=18,p=15,k="T",n="Desc",cx=374.65,cy=55.1,w=700,h=17.3,ts=17.3,ax="L",color={189,189,189,0},t="Background music volume"},
{i=19,p=15,k="F",n="Track",cx=1011.1,cy=37.9,w=445.1,h=10,bg={21,21,21,0},corner=4.8},
{i=20,p=15,k="F",n="Fill",cx=922.1,cy=37.9,w=267.1,h=10,grad={rot=0,keys={{0,179,255,192,0},{1,73,243,101,0}}},corner=4.8},
{i=21,p=15,k="F",n="Knob",cx=1056.1,cy=37.8,w=19.1,h=19.1,bg={255,255,255,0},corner=-1},
{i=22,p=15,k="T",n="Value",cx=1310.75,cy=38.5,w=60,h=26.6,ts=26.6,ax="L",t="60"},
{i=23,p=14,k="F",n="ToggleRow",cx=670.9,cy=119.2,w=1341.9,h=76.8},
{i=24,p=23,k="F",n="Bg",cx=670.9,cy=38.4,w=1341.9,h=76.8,bg={38,38,38,0},shadows={{0,4.8,5.76,0,0,0,0,0.65,0}}},
{i=25,p=23,k="T",n="Title",cx=373.45,cy=28.7,w=700,h=27.7,ts=27.7,ax="L",t="CAMERA SHAKE"},
{i=26,p=23,k="T",n="Desc",cx=375.55,cy=55.1,w=700,h=17.3,ts=17.3,ax="L",color={189,189,189,0},t="Shake the camera on hits and landings"},
{i=27,p=23,k="L",n="Glow",imgT=0.45,img="R8",cx=1260,cy=38.3,w=128,h=67,tint={73,243,101}},
{i=28,p=23,k="F",n="Pill",cx=1259.7,cy=37.9,w=102.5,h=41.3,bg={73,243,101,0},corner=20.64},
{i=29,p=23,k="F",n="Knob",cx=1290,cy=38,w=40.3,h=40,bg={255,255,255,0},corner=-1},
{i=30,p=23,k="T",n="OnLabel",cx=1241.2,cy=37.8,w=26.4,h=17.3,ts=17.3,ax="L",t="ON"},
{i=31,p=23,k="T",n="OffLabel",v=0,cx=1277.8,cy=38.2,w=36,h=17.3,ts=17.3,ax="L",color={189,189,189,0},t="OFF"},
{i=32,p=14,k="F",n="PickerRow",cx=670.9,cy=200,w=1341.9,h=76.8},
{i=33,p=32,k="F",n="Bg",cx=670.9,cy=38.4,w=1341.9,h=76.8,bg={38,38,38,0},shadows={{0,4.8,5.76,0,0,0,0,0.65,0}}},
{i=34,p=32,k="T",n="Title",cx=373.45,cy=28.7,w=700,h=27.7,ts=27.7,ax="L",t="GRAPHICS QUALITY"},
{i=35,p=32,k="T",n="Desc",cx=374.65,cy=55.1,w=700,h=17.3,ts=17.3,ax="L",color={189,189,189,0},t="Lower it for smoother runs on older devices"},
{i=36,p=32,k="B",n="Option",cx=1011.4,cy=37.9,w=112.2,h=45.1},
{i=37,p=36,k="L",n="Art",tint={26,26,26},img="R9",cx=56.5,cy=23,w=115,h=48},
{i=38,p=36,k="T",n="Label",cx=56.1,cy=22.5,w=104,h=19.6,ts=19.6,color={189,189,189,0},t="LOW"},
{i=39,p=32,k="B",n="OptionSelected",cx=875.1,cy=38.4,w=141,h=56},
{i=40,p=39,k="L",n="Glow",imgT=0.61,img="R10",cx=70.5,cy=28,w=173,h=88,tint={73,243,101}},
{i=41,p=39,k="L",n="Art",tint={73,243,101},img="R11",cx=70.5,cy=28,w=143,h=58},
{i=42,p=39,k="T",n="Label",cx=70.5,cy=27.5,w=133,h=30,ts=30,t="AUTO"},
{i=43,p=14,k="F",n="KeyRow",cx=670.9,cy=280.8,w=1341.9,h=76.8},
{i=44,p=43,k="F",n="Bg",cx=670.9,cy=38.4,w=1341.9,h=76.8,bg={38,38,38,0},shadows={{0,4.8,5.76,0,0,0,0,0.65,0}}},
{i=45,p=43,k="T",n="Title",cx=372.75,cy=28.7,w=700,h=27.7,ts=27.7,ax="L",t="SHOOT"},
{i=46,p=43,k="T",n="Desc",cx=374.7,cy=55.1,w=700,h=17.3,ts=17.3,ax="L",color={189,189,189,0},t="Fire the weapon in your hand"},
{i=47,p=43,k="B",n="Keycap",cx=1249.2,cy=38.4,w=124,h=49.8},
{i=48,p=47,k="L",n="Lip",tint={140,140,140},img="R12",cx=62,cy=27,w=126,h=48},
{i=49,p=47,k="L",n="Face",tint={255,255,255},img="R13",cx=62,cy=23,w=126,h=48},
{i=50,p=47,k="T",n="Label",cx=62,cy=22.9,w=116,h=22,ts=22,color={21,21,21,0},t="LMB"},
{i=51,p=14,k="F",n="HeaderRow",cx=671,cy=345.2,w=1341.9,h=44},
{i=52,p=51,k="T",n="Label",cx=222.75,cy=22.1,w=400,h=23.1,ts=23.1,ax="L",color={200,200,200,0},t="CROSSHAIR"},
{i=53,p=51,k="F",n="Rule",cx=736.8,cy=22,w=1166.1,h=1.9,bg={51,51,51,0}},
{i=54,p=51,k="T",n="Hint",v=0,cx=1069.9,cy=22.1,w=500,h=17.3,ts=17.3,color={138,138,138,0},ax="R",t="Click a key, then press a new one"},
{i=55,p=14,k="F",n="PreviewRow",cx=670.9,cy=446.2,w=1341.9,h=150},
{i=56,p=55,k="F",n="Bg",cx=670.9,cy=75,w=1341.9,h=150,bg={38,38,38,0},shadows={{0,4.8,5.76,0,0,0,0,0.65,0}}},
{i=57,p=55,k="T",n="Title",cx=372.75,cy=65.3,w=700,h=27.7,ts=27.7,ax="L",t="CROSSHAIR PREVIEW"},
{i=58,p=55,k="T",n="Desc",cx=374.7,cy=91.7,w=700,h=17.3,ts=17.3,ax="L",color={189,189,189,0},t="Every change shows here right away"},
{i=59,p=55,k="F",n="PreviewBox",cx=1151.2,cy=75,w=320,h=118,grad={rot=90,keys={{0,124,182,226,0},{1,58,100,140,0}}},stroke={255,255,255,0.82,1.5,"I"},corner=10,clip=1},
{i=60,p=59,k="F",n="Crosshair",cx=160,cy=59,w=52,h=52},
{i=61,p=60,k="F",n="LineLeft",cx=9,cy=26,w=18,h=6,bg={255,255,255,0},stroke={0,0,0,0.2,1.5,"O"},corner=1},
{i=62,p=60,k="F",n="LineRight",cx=43,cy=26,w=18,h=6,bg={255,255,255,0},stroke={0,0,0,0.2,1.5,"O"},corner=1},
{i=63,p=60,k="F",n="LineTop",cx=26,cy=9,w=6,h=18,bg={255,255,255,0},stroke={0,0,0,0.2,1.5,"O"},corner=1},
{i=64,p=60,k="F",n="LineBottom",cx=26,cy=43,w=6,h=18,bg={255,255,255,0},stroke={0,0,0,0.2,1.5,"O"},corner=1},
{i=65,p=60,k="F",n="Dot",cx=26,cy=26,w=6,h=6,bg={255,255,255,0},stroke={0,0,0,0.2,1.5,"O"},corner=-1},
{i=66,p=0,k="F",n="ScrollBar",cx=1880.6,cy=340.3,w=6,h=136.6,bg={255,255,255,0.65},corner=3},
{i=67,p=0,k="F",n="Footer",cx=1197.1,cy=873.8,w=1286.5,h=55.7},
{i=68,p=67,k="T",n="Version",cx=250,cy=28.6,w=500,h=17.3,ts=17.3,ax="L",color={106,106,106,0},t="V0 (BETA) • UNITED STATES"},
{i=69,p=67,k="B",n="Reset",cx=1013.7,cy=27.8,w=177,h=55.7},
{i=70,p=69,k="L",n="Art",img="R14",cx=88.5,cy=32,w=191,h=70,tint={38,38,38}},
{i=71,p=69,k="L",n="SureArt",v=0,tint={255,61,94},img="R15",cx=88.5,cy=28,w=179,h=58},
{i=72,p=69,k="T",n="Label",cx=88.5,cy=27.5,w=160,h=30,ts=30,color={200,200,200,0},t="RESET"},
{i=73,p=67,k="B",n="Save",cx=1198,cy=27.8,w=177,h=55.7},
{i=74,p=73,k="L",n="Glow",imgT=0.61,img="R16",cx=88.5,cy=28,w=209,h=88,tint={73,243,101}},
{i=75,p=73,k="L",n="Art",tint={73,243,101},img="R17",cx=88.5,cy=28,w=179,h=58},
{i=76,p=73,k="T",n="Label",cx=88.5,cy=27.5,w=160,h=30,ts=30,t="SAVE"},
{i=77,p=0,k="B",n="Back",cx=149.7,cy=1011.7,w=265.3,h=83.5},
{i=78,p=77,k="L",n="Art",tint={255,61,94},img="R18",cx=133,cy=42,w=268,h=86},
{i=79,p=77,k="T",n="Label",cx=132.9,cy=42.2,w=240,h=46.2,ts=46.2,t="BACK"},
{i=80,p=0,k="F",n="Rail",cx=217.53,cy=439.35,w=401.41,h=589.2},
{i=81,p=80,k="L",n="SelectedSplat",fill="c0c1118a:FILL",img="R19",cx=8.03,cy=66.05,w=147,h=147,r=-9,tint={73,243,101}},
{i=82,p=80,k="B",n="TabGeneral",cx=200.73,cy=72.05,w=401.4,h=144.1},
{i=83,p=82,k="L",n="Glow",img="R20",cx=201,cy=72.5,w=434,h=177,tint={73,243,101}},
{i=84,p=82,k="L",n="Inactive",v=0,img="R21",cx=201,cy=65,w=414,h=132,tint={26,26,26}},
{i=85,p=82,k="L",n="Active",img="R22",cx=201,cy=72.5,w=404,h=147},
{i=86,p=82,k="T",n="Label",cx=177.45,cy=75.3,w=300,h=46.2,ts=46.2,ax="L",t="GENERAL"},
{i=87,p=82,k="L",n="Arrow",img="R23",cx=361,cy=73.7,w=41,h=48},
{i=88,p=80,k="B",n="TabAudio",cx=200.73,cy=238.95,w=401.4,h=144.1},
{i=89,p=88,k="L",n="Glow",v=0,img="R24",cx=201,cy=72.5,w=434,h=177,tint={73,243,101}},
{i=90,p=88,k="L",n="Inactive",img="R25",cx=201,cy=65,w=414,h=132,tint={26,26,26}},
{i=91,p=88,k="L",n="Active",v=0,img="R26",cx=201,cy=72.5,w=404,h=147},
{i=92,p=88,k="T",n="Label",cx=201.1,cy=60.3,w=360,h=53.1,ts=53.1,color={200,200,200,0},t="AUDIO"},
{i=93,p=88,k="L",n="Arrow",v=0,img="R27",cx=361,cy=73.7,w=41,h=48},
{i=94,p=80,k="B",n="TabGraphics",cx=200.73,cy=378.15,w=401.4,h=144.1},
{i=95,p=94,k="L",n="Glow",v=0,img="R28",cx=201,cy=72.5,w=434,h=177,tint={73,243,101}},
{i=96,p=94,k="L",n="Inactive",img="R29",cx=201,cy=65,w=414,h=132,tint={26,26,26}},
{i=97,p=94,k="L",n="Active",v=0,img="R30",cx=201,cy=72.5,w=404,h=147},
{i=98,p=94,k="T",n="Label",cx=201.3,cy=60.3,w=360,h=53.1,ts=53.1,color={200,200,200,0},t="GRAPHICS"},
{i=99,p=94,k="L",n="Arrow",v=0,img="R31",cx=361,cy=73.7,w=41,h=48},
{i=100,p=80,k="B",n="TabControls",cx=200.73,cy=517.15,w=401.4,h=144.1},
{i=101,p=100,k="L",n="Glow",v=0,img="R32",cx=201,cy=72.5,w=434,h=177,tint={73,243,101}},
{i=102,p=100,k="L",n="Inactive",img="R33",cx=201,cy=65,w=414,h=132,tint={26,26,26}},
{i=103,p=100,k="L",n="Active",v=0,img="R34",cx=201,cy=72.5,w=404,h=147},
{i=104,p=100,k="T",n="Label",cx=200.3,cy=60.3,w=360,h=53.1,ts=53.1,color={200,200,200,0},t="CONTROLS"},
{i=105,p=100,k="L",n="Arrow",v=0,img="R35",cx=361,cy=73.7,w=41,h=48}
}
local ASSETS = {R1="rbxassetid://110647811248106",R2="rbxassetid://117812127000640",R3="rbxassetid://130896131250780",R4="rbxassetid://130896131250780",R5="rbxassetid://130896131250780",R6="rbxassetid://90444110589975",R7="rbxassetid://130896131250780",R8="rbxassetid://97135332749271",R9="rbxassetid://80566759778194",R10="rbxassetid://129600683908912",R11="rbxassetid://79273538849861",R12="rbxassetid://102511194958073",R13="rbxassetid://102511194958073",R14="rbxassetid://122113390874124",R15="rbxassetid://78669665099177",R16="rbxassetid://138103285086085",R17="rbxassetid://107433694705287",R18="rbxassetid://136020789390784",R19="rbxassetid://130896131250780",R20="rbxassetid://86842883508595",R21="rbxassetid://114880699656765",R22="rbxassetid://126200690575242",R23="rbxassetid://91502305127071",R24="rbxassetid://86842883508595",R25="rbxassetid://114880699656765",R26="rbxassetid://126200690575242",R27="rbxassetid://91502305127071",R28="rbxassetid://86842883508595",R29="rbxassetid://114880699656765",R30="rbxassetid://126200690575242",R31="rbxassetid://91502305127071",R32="rbxassetid://86842883508595",R33="rbxassetid://114880699656765",R34="rbxassetid://126200690575242",R35="rbxassetid://91502305127071"}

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
