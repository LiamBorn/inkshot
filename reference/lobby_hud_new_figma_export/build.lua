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
local META = {Screen="LobbyScreen_LobbyHUDNewImport",Folder="Drafts",Center=true,TextFrames=true,Insets="DeviceSafeInsets",Figma="1049:606 LobbyHUDNew"}
local PLAN = {
{i=1,p=0,k="T",n="Version",cx=960,cy=1055.1,w=520,h=23.1,ts=23.1,color={0,0,0,0.62},t="v12544 (BETA) • United States • 31ms"},
{i=2,p=0,k="F",n="Hotbar",cx=960,cy=969.5,w=868,h=127},
{i=3,p=2,k="L",n="Plate",img="R1",cx=434,cy=63.5,w=870,h=129},
{i=4,p=2,k="F",n="Categories",cx=434,cy=80.3,w=868,h=160},
{i=5,p=4,k="B",n="LoadoutBtn",cx=78,cy=80,w=156,h=160},
{i=6,p=5,k="F",n="Blob",cx=78,cy=69.5,w=130,h=109},
{i=7,p=6,k="L",n="Bubble1",img="R2",cx=7.5,cy=41.8,w=19,h=21},
{i=8,p=6,k="L",n="Bubble2",img="R3",cx=10.1,cy=82.9,w=13,h=14},
{i=9,p=6,k="L",n="Bubble3",img="R4",cx=116.4,cy=84.9,w=17,h=19},
{i=10,p=6,k="L",n="Bubble4",img="R5",cx=124,cy=36.6,w=17,h=18},
{i=11,p=6,k="L",n="Body",img="R6",cx=65.3,cy=55,w=116,h=118},
{i=12,p=6,k="L",n="Rim",tint={255,255,255},img="R7",cx=65.3,cy=55,w=110,h=112},
{i=13,p=6,k="L",n="Swirls",img="R8",cx=64.9,cy=56.6,w=104,h=103},
{i=14,p=5,k="F",n="Badge",cx=116.5,cy=11.5,w=35,h=35},
{i=15,p=14,k="L",n="Dot",img="R9",cx=17.5,cy=17.5,w=37,h=37},
{i=16,p=14,k="T",n="Count",cx=17.5,cy=18,w=30,h=23.1,ts=23.1,t="2",tstroke={10,7,18,0,1.5}},
{i=17,p=5,k="T",n="Title",cx=78.5,cy=115,w=145,h=40.4,ts=40.4,t="Loadout",tstroke={10,7,18,0,3},tshadow={0,1,10,7,18,0}},
{i=18,p=5,k="L",n="Icon",cx=78,cy=65,w=110,h=74,fill="6986a40b:FILL",img="R10"},
{i=19,p=4,k="B",n="InventoryBtn",cx=256,cy=80,w=156,h=160},
{i=20,p=19,k="F",n="Blob",cx=78,cy=69.5,w=130,h=109},
{i=21,p=20,k="L",n="Bubble1",img="R11",cx=7.5,cy=41.8,w=19,h=21},
{i=22,p=20,k="L",n="Bubble2",img="R12",cx=10.1,cy=82.9,w=13,h=14},
{i=23,p=20,k="L",n="Bubble3",img="R13",cx=115.4,cy=85.9,w=17,h=19},
{i=24,p=20,k="L",n="Bubble4",img="R14",cx=124,cy=36.6,w=17,h=18},
{i=25,p=20,k="L",n="Body",img="R15",cx=65.3,cy=55,w=116,h=118},
{i=26,p=20,k="L",n="Rim",tint={255,255,255},img="R16",cx=65.3,cy=55,w=110,h=112},
{i=27,p=20,k="L",n="Swirls",img="R17",cx=64.9,cy=56.6,w=104,h=103},
{i=28,p=19,k="F",n="Badge",cx=116.5,cy=11.5,w=35,h=35},
{i=29,p=28,k="L",n="Dot",img="R18",cx=17.5,cy=17.5,w=37,h=37},
{i=30,p=28,k="T",n="Count",cx=17.5,cy=18,w=30,h=23.1,ts=23.1,t="2",tstroke={10,7,18,0,1.5}},
{i=31,p=19,k="T",n="Title",cx=78.5,cy=115,w=168.3,h=40.4,ts=40.4,t="Inventory",tstroke={10,7,18,0,3},tshadow={0,1,10,7,18,0}},
{i=32,p=19,k="L",n="Icon",cx=78,cy=64.5,w=110,h=73,fill="6d7fe844:FILL",img="R19"},
{i=33,p=4,k="B",n="ShopBtn",cx=434,cy=80,w=156,h=160},
{i=34,p=33,k="F",n="Blob",cx=78,cy=69.5,w=130,h=109},
{i=35,p=34,k="L",n="Bubble1",img="R20",cx=7.5,cy=41.8,w=19,h=21},
{i=36,p=34,k="L",n="Bubble2",img="R21",cx=10.1,cy=82.9,w=13,h=14},
{i=37,p=34,k="L",n="Bubble3",img="R22",cx=121.4,cy=92.9,w=17,h=19},
{i=38,p=34,k="L",n="Bubble4",img="R23",cx=124,cy=36.6,w=17,h=18},
{i=39,p=34,k="L",n="Body",img="R24",cx=65.3,cy=55,w=116,h=118},
{i=40,p=34,k="L",n="Rim",tint={255,255,255},img="R25",cx=65.3,cy=55,w=110,h=112},
{i=41,p=34,k="L",n="Swirls",img="R26",cx=64.9,cy=56.6,w=104,h=103},
{i=42,p=33,k="F",n="Badge",cx=116.5,cy=11.5,w=35,h=35},
{i=43,p=42,k="L",n="Dot",img="R27",cx=17.5,cy=17.5,w=37,h=37},
{i=44,p=42,k="T",n="Count",cx=17.5,cy=18,w=30,h=23.1,ts=23.1,t="2",tstroke={10,7,18,0,1.5}},
{i=45,p=33,k="T",n="Title",cx=78,cy=115,w=86.7,h=40.4,ts=40.4,t="Shop",tstroke={10,7,18,0,3},tshadow={0,1,10,7,18,0}},
{i=46,p=33,k="L",n="Icon",cx=78,cy=64.5,w=110,h=73,fill="7f64d66d:FILL",img="R28"},
{i=47,p=4,k="B",n="GamemodesBtn",cx=612,cy=80,w=156,h=160},
{i=48,p=47,k="F",n="Blob",cx=78,cy=69.5,w=130,h=109},
{i=49,p=48,k="L",n="Bubble1",img="R29",cx=7.5,cy=41.8,w=19,h=21},
{i=50,p=48,k="L",n="Bubble2",img="R30",cx=10.1,cy=82.9,w=13,h=14},
{i=51,p=48,k="L",n="Bubble3",img="R31",cx=120.4,cy=82.9,w=17,h=19},
{i=52,p=48,k="L",n="Bubble4",img="R32",cx=124,cy=36.6,w=17,h=18},
{i=53,p=48,k="L",n="Body",img="R33",cx=65.3,cy=55,w=116,h=118},
{i=54,p=48,k="L",n="Rim",tint={255,255,255},img="R34",cx=65.3,cy=55,w=110,h=112},
{i=55,p=48,k="L",n="Swirls",img="R35",cx=64.9,cy=56.6,w=104,h=103},
{i=56,p=47,k="F",n="Badge",cx=116.5,cy=11.5,w=35,h=35},
{i=57,p=56,k="L",n="Dot",img="R36",cx=17.5,cy=17.5,w=37,h=37},
{i=58,p=56,k="T",n="Count",cx=17.5,cy=18,w=30,h=23.1,ts=23.1,t="2",tstroke={10,7,18,0,1.5}},
{i=59,p=47,k="T",n="Title",cx=78.5,cy=115,w=208.6,h=40.4,ts=40.4,t="Gamemodes",tstroke={10,7,18,0,3},tshadow={0,1,10,7,18,0}},
{i=60,p=47,k="L",n="Icon",cx=78,cy=64.5,w=110,h=73,fill="477a0e12:FILL",img="R37"},
{i=61,p=4,k="B",n="PassBtn",cx=790,cy=80,w=156,h=160},
{i=62,p=61,k="F",n="Blob",cx=78,cy=69.5,w=130,h=109},
{i=63,p=62,k="L",n="Bubble1",img="R38",cx=7.5,cy=41.8,w=19,h=21},
{i=64,p=62,k="L",n="Bubble2",img="R39",cx=10.1,cy=82.9,w=13,h=14},
{i=65,p=62,k="L",n="Bubble3",img="R40",cx=121.4,cy=92.9,w=17,h=19},
{i=66,p=62,k="L",n="Bubble4",img="R41",cx=124,cy=36.6,w=17,h=18},
{i=67,p=62,k="L",n="Body",img="R42",cx=65.3,cy=55,w=116,h=118},
{i=68,p=62,k="L",n="Rim",tint={255,255,255},img="R43",cx=65.3,cy=55,w=110,h=112},
{i=69,p=62,k="L",n="Swirls",img="R44",cx=64.9,cy=56.6,w=104,h=103},
{i=70,p=61,k="F",n="Badge",cx=116.5,cy=11.5,w=35,h=35},
{i=71,p=70,k="L",n="Dot",img="R45",cx=17.5,cy=17.5,w=37,h=37},
{i=72,p=70,k="T",n="Count",cx=17.5,cy=18,w=30,h=23.1,ts=23.1,t="2",tstroke={10,7,18,0,1.5}},
{i=73,p=61,k="T",n="Title",cx=78.5,cy=115,w=81.4,h=40.4,ts=40.4,t="Pass",tstroke={10,7,18,0,3},tshadow={0,1,10,7,18,0}},
{i=74,p=61,k="L",n="Icon",cx=79,cy=70.5,w=110,h=73,fill="ac337030:FILL",img="R46"},
{i=75,p=0,k="B",n="SpawnBtn",cx=960,cy=828.1,w=300,h=136.1},
{i=76,p=75,k="F",n="Blob",cx=150,cy=68.1,w=300,h=136.1},
{i=77,p=76,k="L",n="Bubble1",img="R47",cx=12.5,cy=15.5,w=33,h=39},
{i=78,p=76,k="L",n="Bubble2",img="R48",cx=7.5,cy=43.6,w=13,h=15},
{i=79,p=76,k="L",n="Bubble3",img="R49",cx=280.3,cy=97.4,w=14,h=17},
{i=80,p=76,k="L",n="Bubble4",img="R50",cx=290.5,cy=49.6,w=28,h=34},
{i=81,p=76,k="L",n="Bubble5",img="R51",cx=215.2,cy=124.1,w=28,h=34},
{i=82,p=76,k="L",n="Bubble6",img="R52",cx=60.8,cy=124.1,w=28,h=34},
{i=83,p=76,k="L",n="Body",img="R53",cx=144.2,cy=63.8,w=270,h=124},
{i=84,p=76,k="L",n="Rim",img="R54",cx=144.2,cy=63.8,w=260,h=114},
{i=85,p=76,k="L",n="Swirls",img="R55",cx=144.3,cy=64.1,w=251,h=101},
{i=86,p=76,k="L",n="Shine",img="R56",cx=142.5,cy=61.7,w=248,h=91},
{i=87,p=75,k="T",n="Title",cx=144.5,cy=63.5,w=230,h=57.8,ts=57.8,t="SPAWN",tstroke={10,7,18,0,4},tshadow={0,2,10,7,18,0}},
{i=88,p=0,k="F",n="Currency",cx=155.5,cy=955.5,w=255,h=155},
{i=89,p=88,k="F",n="Coins",cx=127.5,cy=33,w=255,h=66},
{i=90,p=89,k="T",n="Counter",cx=179.95,cy=33,w=220,h=34.7,ts=34.7,ax="L",t="2,229,879",tstroke={10,7,18,0,3.3},tshadow={0,2,10,7,18,0}},
{i=91,p=89,k="L",n="Icon",cx=33,cy=33,w=66,h=66,fill="8739534e:FILL",img="R57"},
{i=92,p=89,k="B",n="AddBtn",cx=232,cy=28,w=46,h=46,grad={rot=90,keys={{0,255,232,119,0},{0.45,255,210,58,0},{1,240,165,22,0}}},stroke={10,7,18,0,3,"O"},corner=12,clip=1},
{i=93,p=92,k="L",n="Shine",cx=23,cy=23,w=46,h=46,imgT=0.88,corner=12,fill="3fc62a1d:SHEET",img="R58"},
{i=94,p=92,k="L",n="Icon",img="R59",cx=23,cy=23,w=32,h=32},
{i=95,p=92,k="F",n="Outline",cx=23,cy=23,w=42,h=42,stroke={255,246,196,0.15,2,"O"},corner=10},
{i=96,p=88,k="F",n="Gems",cx=127.5,cy=122,w=255,h=66},
{i=97,p=96,k="T",n="Counter",cx=180.05,cy=24,w=220,h=34.7,ts=34.7,ax="L",t="21,966",tstroke={10,7,18,0,3.3},tshadow={0,2,10,7,18,0}},
{i=98,p=96,k="L",n="Icon",cx=33,cy=33,w=66,h=66,fill="37618cf8:FILL",img="R60"},
{i=99,p=96,k="B",n="AddBtn",cx=232,cy=23,w=46,h=46,grad={rot=90,keys={{0,125,243,255,0},{0.45,47,212,245,0},{1,15,155,208,0}}},stroke={10,7,18,0,3,"O"},corner=12,clip=1},
{i=100,p=99,k="L",n="Shine",cx=23,cy=23,w=46,h=46,imgT=0.88,corner=12,fill="3fc62a1d:SHEET",img="R61"},
{i=101,p=99,k="L",n="Icon",img="R62",cx=23,cy=23,w=32,h=32},
{i=102,p=99,k="F",n="Outline",cx=23,cy=23,w=42,h=42,stroke={201,251,255,0.15,2,"O"},corner=10}
}
local ASSETS = {R1="rbxassetid://100019972276743",R2="rbxassetid://140331767124675",R3="rbxassetid://85667132983080",R4="rbxassetid://100296773433864",R5="rbxassetid://134811896784716",R6="rbxassetid://140578876986880",R7="rbxassetid://70937173405619",R8="rbxassetid://101423886031318",R9="rbxassetid://73960021636496",R10="rbxassetid://118247423631342",R11="rbxassetid://74168899083340",R12="rbxassetid://101125159236172",R13="rbxassetid://119368388032264",R14="rbxassetid://116750082018309",R15="rbxassetid://131523728701334",R16="rbxassetid://70937173405619",R17="rbxassetid://77643511195382",R18="rbxassetid://73960021636496",R19="rbxassetid://129209190631898",R20="rbxassetid://127580111070376",R21="rbxassetid://140128434114892",R22="rbxassetid://112943958661422",R23="rbxassetid://134752336047121",R24="rbxassetid://88789690847892",R25="rbxassetid://70937173405619",R26="rbxassetid://90888790456865",R27="rbxassetid://73960021636496",R28="rbxassetid://88495255795837",R29="rbxassetid://129040027525699",R30="rbxassetid://130698314010739",R31="rbxassetid://124316734247108",R32="rbxassetid://72290787899537",R33="rbxassetid://139732421077831",R34="rbxassetid://70937173405619",R35="rbxassetid://133533815576006",R36="rbxassetid://73960021636496",R37="rbxassetid://121914134635947",R38="rbxassetid://140538484229677",R39="rbxassetid://137872576778850",R40="rbxassetid://139114296171932",R41="rbxassetid://100714117093404",R42="rbxassetid://84108640204640",R43="rbxassetid://70937173405619",R44="rbxassetid://124092191807711",R45="rbxassetid://73960021636496",R46="rbxassetid://109766753752958",R47="rbxassetid://91672524815814",R48="rbxassetid://94313590489356",R49="rbxassetid://125847989460208",R50="rbxassetid://104903702732130",R51="rbxassetid://104903702732130",R52="rbxassetid://104903702732130",R53="rbxassetid://110600559455605",R54="rbxassetid://76021291896478",R55="rbxassetid://113818028648525",R56="rbxassetid://120474026717910",R57="rbxassetid://125777967907277",R58="rbxassetid://127876310720513",R59="rbxassetid://119963420303313",R60="rbxassetid://88923087115781",R61="rbxassetid://127876310720513",R62="rbxassetid://119963420303313"}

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
