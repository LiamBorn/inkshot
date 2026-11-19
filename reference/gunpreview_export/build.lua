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
local META = {Screen="GunPreviewScreen",Folder="Drafts",Center=true,TextFrames=true,Insets="DeviceSafeInsets",Figma="Splatoon UI › Gameplay HUD › GunPreview (591:646) + Owned2Btn (592:882)"}
local PLAN = {
{i=1,p=0,k="F",n="StatsCard",cx=1630.5,cy=539.5,w=475,h=701},
{i=2,p=1,k="L",n="Frame",img="R1",cx=238,cy=351,w=486,h=710},
{i=3,p=1,k="F",n="Panel",cx=238,cy=361,w=380,h=610,grad={rot=90,keys={{0,42,34,70,0.05},{1,21,16,41,0.05}}},stroke={10,7,18,0,4,"O"},corner=28,shadows={{0,8,0,0,0,0,0,0.4,0}}},
{i=4,p=3,k="L",n="Halftone",cx=190,cy=305,w=380,h=610,imgT=0.93,corner=28,img="R2"},
{i=5,p=3,k="L",n="Splatter",cx=190,cy=305,w=380,h=610,imgT=0.95,corner=28,img="R3"},
{i=6,p=3,k="L",n="Shine",cx=190,cy=305,w=380,h=610,imgT=0.95,corner=28,img="R4"},
{i=7,p=3,k="T",n="Title",cx=190.5,cy=52.5,w=104.7,h=57.8,ts=57.8,t="MP5",tstroke={10,7,18,0,5.6},tshadow={0,4,10,7,18,0}},
{i=8,p=3,k="F",n="KillsChip",cx=184,cy=106,w=92,h=30,grad={rot=90,keys={{0,125,243,255,0},{0.45,47,212,245,0},{1,15,155,208,0}}},stroke={10,7,18,0,2.5,"O"},corner=16,shadows={{0,3,0,0,4,63,87,0,0}}},
{i=9,p=8,k="T",n="Counter",cx=46,cy=15,w=67.6,h=20.8,ts=20.8,t="0 KILLS",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=10,p=3,k="F",n="Stat1",cx=190,cy=151,w=340,h=34},
{i=11,p=10,k="F",n="Band",cx=170,cy=17,w=340,h=34,bg={255,255,255,0.95},corner=9},
{i=12,p=10,k="T",n="Label",cx=135.9,cy=17,w=247.8,h=20.8,ts=20.8,ax="L",t="Damage Per Second",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=13,p=10,k="T",n="Counter",cx=267.7,cy=17,w=120.6,h=23.1,ts=23.1,ax="R",color={174,238,34,0},t="507",tstroke={10,7,18,0,2.2},tshadow={0,1,10,7,18,0}},
{i=14,p=3,k="F",n="Stat2",cx=190,cy=188,w=316,h=24},
{i=15,p=14,k="T",n="Label",cx=123.9,cy=12,w=247.8,h=20.8,ts=20.8,ax="L",t="Damage",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=16,p=14,k="T",n="Counter",cx=255.7,cy=12,w=120.6,h=23.1,ts=23.1,ax="R",color={174,238,34,0},t="38",tstroke={10,7,18,0,2.2},tshadow={0,1,10,7,18,0}},
{i=17,p=3,k="F",n="Stat3",cx=190,cy=225,w=340,h=34},
{i=18,p=17,k="F",n="Band",cx=170,cy=17,w=340,h=34,bg={255,255,255,0.95},corner=9},
{i=19,p=17,k="T",n="Label",cx=135.9,cy=17,w=247.8,h=20.8,ts=20.8,ax="L",t="Head Damage",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=20,p=17,k="T",n="Counter",cx=267.7,cy=17,w=120.6,h=23.1,ts=23.1,ax="R",color={174,238,34,0},t="50",tstroke={10,7,18,0,2.2},tshadow={0,1,10,7,18,0}},
{i=21,p=3,k="F",n="Stat4",cx=190,cy=262,w=316,h=24},
{i=22,p=21,k="T",n="Label",cx=123.9,cy=12,w=247.8,h=20.8,ts=20.8,ax="L",t="Fire Rate (RPS)",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=23,p=21,k="T",n="Counter",cx=255.7,cy=12,w=120.6,h=23.1,ts=23.1,ax="R",color={174,238,34,0},t="13.3",tstroke={10,7,18,0,2.2},tshadow={0,1,10,7,18,0}},
{i=24,p=3,k="F",n="Stat5",cx=190,cy=299,w=340,h=34},
{i=25,p=24,k="F",n="Band",cx=170,cy=17,w=340,h=34,bg={255,255,255,0.95},corner=9},
{i=26,p=24,k="T",n="Label",cx=135.9,cy=17,w=247.8,h=20.8,ts=20.8,ax="L",t="Ammo",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=27,p=24,k="T",n="Counter",cx=267.7,cy=17,w=120.6,h=23.1,ts=23.1,ax="R",color={174,238,34,0},t="30 | 180",tstroke={10,7,18,0,2.2},tshadow={0,1,10,7,18,0}},
{i=28,p=3,k="F",n="Stat6",cx=190,cy=336,w=316,h=24},
{i=29,p=28,k="T",n="Label",cx=123.9,cy=12,w=247.8,h=20.8,ts=20.8,ax="L",t="Fire Mode",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=30,p=28,k="T",n="Counter",cx=255.7,cy=12,w=120.6,h=23.1,ts=23.1,ax="R",color={174,238,34,0},t="Auto",tstroke={10,7,18,0,2.2},tshadow={0,1,10,7,18,0}},
{i=31,p=3,k="F",n="Chart",cx=190,cy=478,w=340,h=220,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,2.5,"O"},corner=16,clip=1},
{i=32,p=31,k="F",n="Baseline",cx=170,cy=184.5,w=312,h=3,bg={58,51,96,0},corner=1.5},
{i=33,p=31,k="F",n="Shot1",cx=26,cy=172,w=24,h=22},
{i=34,p=33,k="F",n="Bar",cx=12,cy=19.5,w=24,h=5,grad={rot=90,keys={{0,255,232,119,0},{0.45,255,210,58,0},{1,240,165,22,0}}},stroke={10,7,18,0,2,"O"},corner=2.5,shadows={{0,3,0,0,106,66,0,0,0}},clip=1},
{i=35,p=33,k="T",n="Counter",cx=12,cy=8.5,w=19.4,h=16.2,ts=16.2,t="0",tstroke={10,7,18,0,1},tshadow={0,1,10,7,18,0}},
{i=36,p=31,k="F",n="Shot2",cx=58,cy=158.5,w=24,h=49},
{i=37,p=36,k="F",n="Bar",cx=12,cy=33,w=24,h=32,grad={rot=90,keys={{0,255,232,119,0},{0.45,255,210,58,0},{1,240,165,22,0}}},stroke={10,7,18,0,2,"O"},corner=6,shadows={{0,3,0,0,106,66,0,0,0}},clip=1},
{i=38,p=37,k="F",n="Gloss",cx=7,cy=16,w=4,h=22,bg={255,255,255,0.45},corner=2},
{i=39,p=36,k="T",n="Counter",cx=12,cy=8.5,w=19.4,h=16.2,ts=16.2,t="1",tstroke={10,7,18,0,1},tshadow={0,1,10,7,18,0}},
{i=40,p=31,k="F",n="Shot3",cx=90,cy=149.5,w=24,h=67},
{i=41,p=40,k="F",n="Bar",cx=12,cy=42,w=24,h=50,grad={rot=90,keys={{0,255,232,119,0},{0.45,255,210,58,0},{1,240,165,22,0}}},stroke={10,7,18,0,2,"O"},corner=6,shadows={{0,3,0,0,106,66,0,0,0}},clip=1},
{i=42,p=41,k="F",n="Gloss",cx=7,cy=25,w=4,h=40,bg={255,255,255,0.45},corner=2},
{i=43,p=40,k="T",n="Counter",cx=12,cy=8.5,w=19.4,h=16.2,ts=16.2,t="2",tstroke={10,7,18,0,1},tshadow={0,1,10,7,18,0}},
{i=44,p=31,k="F",n="Shot4",cx=122,cy=140.5,w=24,h=85},
{i=45,p=44,k="F",n="Bar",cx=12,cy=51,w=24,h=68,grad={rot=90,keys={{0,255,232,119,0},{0.45,255,210,58,0},{1,240,165,22,0}}},stroke={10,7,18,0,2,"O"},corner=6,shadows={{0,3,0,0,106,66,0,0,0}},clip=1},
{i=46,p=45,k="F",n="Gloss",cx=7,cy=34,w=4,h=58,bg={255,255,255,0.45},corner=2},
{i=47,p=44,k="T",n="Counter",cx=12,cy=8.5,w=19.4,h=16.2,ts=16.2,t="3",tstroke={10,7,18,0,1},tshadow={0,1,10,7,18,0}},
{i=48,p=31,k="F",n="Shot5",cx=154,cy=131.5,w=24,h=103},
{i=49,p=48,k="F",n="Bar",cx=12,cy=60,w=24,h=86,grad={rot=90,keys={{0,255,232,119,0},{0.45,255,210,58,0},{1,240,165,22,0}}},stroke={10,7,18,0,2,"O"},corner=6,shadows={{0,3,0,0,106,66,0,0,0}},clip=1},
{i=50,p=49,k="F",n="Gloss",cx=7,cy=43,w=4,h=76,bg={255,255,255,0.45},corner=2},
{i=51,p=48,k="T",n="Counter",cx=12,cy=8.5,w=19.4,h=16.2,ts=16.2,t="4",tstroke={10,7,18,0,1},tshadow={0,1,10,7,18,0}},
{i=52,p=31,k="F",n="Shot6",cx=186,cy=131.5,w=24,h=103},
{i=53,p=52,k="F",n="Bar",cx=12,cy=60,w=24,h=86,grad={rot=90,keys={{0,255,232,119,0},{0.45,255,210,58,0},{1,240,165,22,0}}},stroke={10,7,18,0,2,"O"},corner=6,shadows={{0,3,0,0,106,66,0,0,0}},clip=1},
{i=54,p=53,k="F",n="Gloss",cx=7,cy=43,w=4,h=76,bg={255,255,255,0.45},corner=2},
{i=55,p=52,k="T",n="Counter",cx=12,cy=8.5,w=19.4,h=16.2,ts=16.2,t="4",tstroke={10,7,18,0,1},tshadow={0,1,10,7,18,0}},
{i=56,p=31,k="F",n="Shot7",cx=218,cy=131.5,w=24,h=103},
{i=57,p=56,k="F",n="Bar",cx=12,cy=60,w=24,h=86,grad={rot=90,keys={{0,255,232,119,0},{0.45,255,210,58,0},{1,240,165,22,0}}},stroke={10,7,18,0,2,"O"},corner=6,shadows={{0,3,0,0,106,66,0,0,0}},clip=1},
{i=58,p=57,k="F",n="Gloss",cx=7,cy=43,w=4,h=76,bg={255,255,255,0.45},corner=2},
{i=59,p=56,k="T",n="Counter",cx=12,cy=8.5,w=19.4,h=16.2,ts=16.2,t="4",tstroke={10,7,18,0,1},tshadow={0,1,10,7,18,0}},
{i=60,p=31,k="F",n="Shot8",cx=250,cy=131.5,w=24,h=103},
{i=61,p=60,k="F",n="Bar",cx=12,cy=60,w=24,h=86,grad={rot=90,keys={{0,255,232,119,0},{0.45,255,210,58,0},{1,240,165,22,0}}},stroke={10,7,18,0,2,"O"},corner=6,shadows={{0,3,0,0,106,66,0,0,0}},clip=1},
{i=62,p=61,k="F",n="Gloss",cx=7,cy=43,w=4,h=76,bg={255,255,255,0.45},corner=2},
{i=63,p=60,k="T",n="Counter",cx=12,cy=8.5,w=19.4,h=16.2,ts=16.2,t="4",tstroke={10,7,18,0,1},tshadow={0,1,10,7,18,0}},
{i=64,p=31,k="F",n="Shot9",cx=282,cy=131.5,w=24,h=103},
{i=65,p=64,k="F",n="Bar",cx=12,cy=60,w=24,h=86,grad={rot=90,keys={{0,255,232,119,0},{0.45,255,210,58,0},{1,240,165,22,0}}},stroke={10,7,18,0,2,"O"},corner=6,shadows={{0,3,0,0,106,66,0,0,0}},clip=1},
{i=66,p=65,k="F",n="Gloss",cx=7,cy=43,w=4,h=76,bg={255,255,255,0.45},corner=2},
{i=67,p=64,k="T",n="Counter",cx=12,cy=8.5,w=19.4,h=16.2,ts=16.2,t="4",tstroke={10,7,18,0,1},tshadow={0,1,10,7,18,0}},
{i=68,p=31,k="F",n="Shot10",cx=314,cy=131.5,w=24,h=103},
{i=69,p=68,k="F",n="Bar",cx=12,cy=60,w=24,h=86,grad={rot=90,keys={{0,255,232,119,0},{0.45,255,210,58,0},{1,240,165,22,0}}},stroke={10,7,18,0,2,"O"},corner=6,shadows={{0,3,0,0,106,66,0,0,0}},clip=1},
{i=70,p=69,k="F",n="Gloss",cx=7,cy=43,w=4,h=76,bg={255,255,255,0.45},corner=2},
{i=71,p=68,k="T",n="Counter",cx=12,cy=8.5,w=19.4,h=16.2,ts=16.2,t="4",tstroke={10,7,18,0,1},tshadow={0,1,10,7,18,0}},
{i=72,p=31,k="T",n="Caption",cx=170.5,cy=198,w=157.7,h=23.1,ts=23.1,color={182,174,214,0},t="Spread Per Shot"},
{i=73,p=31,k="F",n="Outline",cx=170,cy=110,w=337,h=217,stroke={255,255,255,0.94,1.5,"O"},corner=14.5},
{i=74,p=3,k="F",n="Outline",cx=190,cy=305,w=376,h=606,stroke={31,147,255,0.5,2,"O"},corner=26},
{i=75,p=0,k="B",n="Passive2Btn",cx=1045,cy=971,w=124,h=124,grad={rot=90,keys={{0,13,10,24,0},{1,27,22,49,0}}},stroke={10,7,18,0,4,"O"},corner=22,shadows={{0,5,0,0,0,0,0,0.5,0}}},
{i=76,p=75,k="L",n="Shine",cx=62,cy=62,w=124,h=124,imgT=0.95,corner=22,img="R5"},
{i=77,p=75,k="F",n="Outline",cx=62,cy=62,w=120,h=120,stroke={255,255,255,0.88,2,"O"},corner=20},
{i=78,p=75,k="L",n="Render",cx=61.7,cy=61.7,w=110,h=110,r=-10,imgT=0.25,img="R6"},
{i=79,p=0,k="B",n="BackBtn",cx=236,cy=1012.5,w=300,h=83},
{i=80,p=79,k="L",n="Art",img="R7",cx=148.8,cy=40.3,w=314,h=99},
{i=81,p=79,k="T",n="Label",cx=149.7,cy=40.8,w=124.8,h=52,ts=52,t="BACK",tstroke={10,7,18,0,3.3},tshadow={0,2,10,7,18,0}},
{i=82,p=0,k="B",n="GiftBtn",cx=848,cy=853,w=58,h=58,grad={rot=90,keys={{0,125,243,255,0},{0.45,47,212,245,0},{1,15,155,208,0}}},stroke={10,7,18,0,3,"O"},corner=16,shadows={{0,4,0,0,4,63,87,0,0}},clip=1},
{i=83,p=82,k="L",n="Shine",cx=29,cy=29,w=58,h=58,imgT=0.86,corner=16,img="R8"},
{i=84,p=82,k="L",n="Icon",cx=29,cy=28,w=42,h=42,img="R9"},
{i=85,p=82,k="F",n="Outline",cx=29,cy=29,w=54,h=54,stroke={201,251,255,0.15,2,"O"},corner=14},
{i=86,p=0,k="B",n="PriceBtn",cx=999,cy=853,w=216,h=58,grad={rot=90,keys={{0,200,251,74,0},{0.45,174,238,34,0},{1,111,191,10,0}}},stroke={10,7,18,0,3,"O"},corner=17,shadows={{0,4,0,0,43,82,0,0,0}},clip=1},
{i=87,p=86,k="L",n="Shine",cx=108,cy=29,w=216,h=58,imgT=0.86,corner=17,img="R10"},
{i=88,p=86,k="F",n="Gloss",cx=48.5,cy=8.5,w=63,h=5,bg={255,255,255,0.4},corner=2.5},
{i=89,p=86,k="F",n="Outline",cx=108,cy=29,w=212,h=54,stroke={234,255,166,0.15,2,"O"},corner=15},
{i=90,p=86,k="F",n="Content",cx=108.5,cy=29,w=59,h=48},
{i=91,p=90,k="T",n="Price",cx=29.5,cy=24,w=66.5,h=46.2,ts=46.2,t="160",tstroke={10,7,18,0,3.3},tshadow={0,2,10,7,18,0}},
{i=92,p=0,k="B",n="Owned2Btn",cx=881,cy=971,w=124,h=124,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,3,"O"},corner=18,shadows={{0,4,0,0,0,0,0,0.5,0},{0,0,14,0,174,238,34,0.55,0}}},
{i=93,p=92,k="L",n="Shine",cx=62,cy=62,w=124,h=124,imgT=0.95,corner=18,img="R11"},
{i=94,p=92,k="L",n="Render",cx=61.7,cy=61.7,w=110,h=110,r=-10,img="R12"},
{i=95,p=92,k="F",n="Outline",cx=62,cy=62,w=118,h=118,stroke={174,238,34,0,3,"O"},corner=15},
{i=96,p=92,k="L",n="Check",img="R13",cx=124.5,cy=-0.5,w=37,h=37}
}
local ASSETS = {R1="rbxassetid://108609611625894",R2="rbxassetid://104890545958364",R3="rbxassetid://138807493943162",R4="rbxassetid://139829144099943",R5="rbxassetid://76297546289842",R6="rbxassetid://114715146844055",R7="rbxassetid://114610532381626",R8="rbxassetid://86097182918435",R9="rbxassetid://131698685984150",R10="rbxassetid://128346783198475",R11="rbxassetid://76297546289842",R12="rbxassetid://97131087672030",R13="rbxassetid://101183349604682"}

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
