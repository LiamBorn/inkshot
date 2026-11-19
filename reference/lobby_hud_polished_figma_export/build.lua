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
local META = {Screen="LobbyScreen_PolishedImport",Folder="Drafts",Center=true,TextFrames=true,Insets="DeviceSafeInsets",Figma="1256:83 LobbyHUDNewPolished"}
local PLAN = {
{i=1,p=0,k="F",n="Hotbar",cx=961,cy=1001,w=656,h=102},
{i=2,p=1,k="L",n="Plate",img="R1",cx=328,cy=53.5,w=658,h=101},
{i=3,p=1,k="B",n="LoadoutBtn",cx=94,cy=48.9,w=124,h=97.8},
{i=4,p=3,k="L",n="Glow",img="R2",cx=54.5,cy=65,w=275,h=236},
{i=5,p=3,k="L",n="Shadow",cx=52.5,cy=52.5,w=85,h=89,imgT=0.7,fill="205215b1:FIT",img="R3"},
{i=6,p=3,k="L",n="Holder",cx=58.5,cy=40.5,w=85,h=89,fill="205215b1:FIT",img="R4"},
{i=128,p=3,k="L",n="IconShadow",cx=56,cy=15.8,w=116.3,h=78.2,fill="6986a40b:FIT",img="R5",imgT=0.55,tint={0,0,0}},
{i=7,p=3,k="L",n="Icon",cx=56,cy=12.8,w=116.3,h=78.2,fill="6986a40b:FIT",img="R5"},
{i=8,p=3,k="T",n="Title",cx=65.9,cy=90.1,w=96.5,h=20.79,ts=20.79,color={232,244,255,0},t="LOADOUT"},
{i=9,p=3,k="F",n="Badge",cx=116.5,cy=11.5,w=35,h=35},
{i=10,p=9,k="F",n="Dot",cx=17.5,cy=17.5,w=28.44,h=28.44,bg={255,51,51,0},corner=-1,stroke={10,7,18,0,2.19,"C"}},
{i=11,p=9,k="T",n="Count",cx=17.5,cy=18,w=26,h=23.1,ts=23.1,t="2",tstroke={10,7,18,0,1.5}},
{i=12,p=1,k="B",n="InventoryBtn",cx=208,cy=49,w=134,h=98},
{i=13,p=12,k="L",n="Icon",cx=76.7,cy=35.1,w=116.3,h=78.2,imgT=0.73,fill="6d7fe844:FIT",img="R7"},
{i=14,p=12,k="T",n="Title",cx=84.66,cy=90.1,w=112.4,h=20.79,ts=20.79,color={108,109,115,0},t="INVENTORY"},
{i=15,p=12,k="F",n="Badge",cx=140.1,cy=9.8,w=35,h=35},
{i=16,p=15,k="F",n="Dot",cx=17.5,cy=17.5,w=28.44,h=28.44,bg={255,51,51,0.73},corner=-1,stroke={10,7,18,0.73,2.19,"C"}},
{i=17,p=15,k="T",n="Count",cx=17.5,cy=18,w=26,h=23.1,ts=23.1,t="2",tstroke={10,7,18,0.73,1.5},color={255,255,255,0.73}},
{i=18,p=1,k="B",n="ShopBtn",cx=326.5,cy=48.9,w=124,h=97.8},
{i=19,p=18,k="L",n="Icon",cx=62,cy=39.7,w=116.3,h=78.2,imgT=0.73,fill="7f64d66d:FIT",img="R9"},
{i=20,p=18,k="T",n="Title",cx=63.44,cy=90.1,w=53,h=20.79,ts=20.79,color={108,109,115,0},t="SHOP"},
{i=21,p=18,k="F",n="Badge",cx=116,cy=11.5,w=35,h=35},
{i=22,p=21,k="F",n="Dot",cx=17.5,cy=17.5,w=28.44,h=28.44,bg={255,51,51,0.73},corner=-1,stroke={10,7,18,0.73,2.19,"C"}},
{i=23,p=21,k="T",n="Count",cx=17.5,cy=18,w=26,h=23.1,ts=23.1,t="2",tstroke={10,7,18,0.73,1.5},color={255,255,255,0.73}},
{i=24,p=1,k="B",n="GamemodesBtn",cx=442.7,cy=48.9,w=124,h=97.8},
{i=25,p=24,k="L",n="Icon",cx=62,cy=39.7,w=116.3,h=78.2,imgT=0.73,fill="477a0e12:FIT",img="R11"},
{i=26,p=24,k="T",n="Title",cx=64.46,cy=90.1,w=123.5,h=20.79,ts=20.79,color={108,109,115,0},t="GAMEMODES"},
{i=27,p=24,k="F",n="Badge",cx=116.8,cy=11.5,w=35,h=35},
{i=28,p=27,k="F",n="Dot",cx=17.5,cy=17.5,w=28.44,h=28.44,bg={255,51,51,0.73},corner=-1,stroke={10,7,18,0.73,2.19,"C"}},
{i=29,p=27,k="T",n="Count",cx=17.5,cy=18,w=26,h=23.1,ts=23.1,t="2",tstroke={10,7,18,0.73,1.5},color={255,255,255,0.73}},
{i=30,p=1,k="B",n="PassBtn",cx=562.9,cy=48.9,w=124,h=97.8},
{i=31,p=30,k="L",n="Icon",cx=62,cy=35.8,w=116.3,h=78.2,imgT=0.73,fill="ac337030:FIT",img="R13"},
{i=32,p=30,k="T",n="Title",cx=61.97,cy=90.1,w=50.6,h=20.79,ts=20.79,color={108,109,115,0},t="PASS"},
{i=33,p=30,k="F",n="Badge",cx=116.6,cy=11.5,w=35,h=35},
{i=34,p=33,k="F",n="Dot",cx=17.5,cy=17.5,w=28.44,h=28.44,bg={255,51,51,0.73},corner=-1,stroke={10,7,18,0.73,2.19,"C"}},
{i=35,p=33,k="T",n="Count",cx=17.5,cy=18,w=26,h=23.1,ts=23.1,t="2",tstroke={10,7,18,0.73,1.5},color={255,255,255,0.73}},
{i=36,p=0,k="B",n="SpawnBtn",cx=961,cy=873.3,w=250,h=110.7},
{i=37,p=36,k="F",n="Blob",cx=125,cy=55.3,w=250,h=110.7},
{i=38,p=37,k="L",n="Bubble1",img="R15",cx=10,cy=12.5,w=26,h=31},
{i=39,p=37,k="L",n="Bubble2",img="R16",cx=6.3,cy=35.9,w=11,h=13},
{i=40,p=37,k="L",n="Bubble3",img="R17",cx=234.3,cy=79.3,w=11,h=13},
{i=41,p=37,k="L",n="Bubble4",img="R18",cx=242.1,cy=40.3,w=22,h=27},
{i=42,p=37,k="L",n="Bubble5",img="R19",cx=178.5,cy=100.8,w=22,h=27},
{i=43,p=37,k="L",n="Bubble6",img="R20",cx=53,cy=100.8,w=22,h=27},
{i=44,p=37,k="L",n="Body",img="R21",cx=121,cy=51.8,w=219,h=100},
{i=45,p=37,k="L",n="Rim",img="R22",cx=121,cy=51.8,w=212,h=93},
{i=46,p=37,k="F",n="Shade",cx=113.8,cy=51.5,w=188.4,h=90},
{i=47,p=37,k="L",n="Swirls",img="R23",cx=120.7,cy=52.4,w=204,h=83},
{i=48,p=37,k="L",n="Shine",img="R24",cx=119.5,cy=50.5,w=202,h=75},
{i=49,p=36,k="T",n="Title",cx=120.1,cy=51.2,w=192,h=46.2,ts=46.2,t="SPAWN",tstroke={10,7,18,0,3},tshadow={0,2,10,7,18,0}},
{i=50,p=0,k="F",n="Status",cx=1470.4,cy=50,w=418.7,h=26},
{i=51,p=50,k="T",n="Region",cx=58.2,cy=11.9,w=116.4,h=19.9,font="Montserrat:ExtraBold",ts=19.9,ax="L",color={201,203,207,0.45},t="Los Angeles"},
{i=52,p=50,k="L",n="Pin",imgT=0.45,img="R25",cx=123.4,cy=14.5,w=17,h=23},
{i=53,p=50,k="T",n="Ping",cx=187.8,cy=12.8,w=67.6,h=25.7,font="Montserrat:ExtraBold",ts=25.7,ax="L",color={201,203,207,0.45},t="62ms"},
{i=54,p=50,k="T",n="Fps",cx=262.6,cy=12.8,w=86.7,h=25.7,font="Montserrat:ExtraBold",ts=25.7,ax="L",color={31,178,74,0.25},t="60 FPS"},
{i=55,p=50,k="T",n="Version",cx=364.3,cy=14.4,w=131.2,h=22.9,font="Montserrat:ExtraBold",ts=22.9,ax="L",color={201,203,207,0.45},t="Version 0.41"},
{i=56,p=0,k="F",n="Players",cx=1716,cy=200,w=340,h=246},
{i=57,p=56,k="F",n="Slot1",cx=167,cy=59,w=256,h=34},
{i=58,p=57,k="L",n="Bar",img="R26",cx=128.2,cy=19.1,w=266,h=44},
{i=59,p=57,k="T",n="Wins",cx=216.2,cy=16.9,w=50,h=17.3,ts=17.3,t="10"},
{i=60,p=57,k="T",n="PlayerName",cx=98.05,cy=16.9,w=174,h=17.3,ts=17.3,ax="L",t="LiamBorn"},
{i=61,p=56,k="F",n="Header",cx=167,cy=17,w=256,h=34},
{i=62,p=61,k="L",n="Bar",img="R27",cx=128.2,cy=19.1,w=266,h=44},
{i=63,p=61,k="T",n="Title",cx=102.05,cy=16.9,w=182,h=17.3,ts=17.3,ax="L",t="PLAYERS [25 / 25]"},
{i=64,p=61,k="L",n="Trophy",cx=216.1,cy=17,w=34,h=34,fill="7d8a1612:SHEET",img="R28"},
{i=65,p=56,k="F",n="Slot2",cx=164.5,cy=102,w=261,h=34},
{i=66,p=65,k="L",n="Bar",img="R29",cx=130.7,cy=19.1,w=271,h=44},
{i=67,p=65,k="T",n="PlayerName",cx=103.05,cy=16.9,w=174,h=17.3,ts=17.3,ax="L",t="LiamBorn"},
{i=68,p=65,k="T",n="Wins",cx=221.2,cy=16.9,w=50,h=17.3,ts=17.3,t="10"},
{i=69,p=56,k="F",n="Slot3",cx=173,cy=145,w=334,h=36},
{i=70,p=69,k="L",n="Bar",img="R30",cx=167.2,cy=20.1,w=344,h=46},
{i=71,p=69,k="T",n="PlayerName",cx=131.05,cy=17.9,w=174,h=17.3,ts=17.3,ax="L",color={20,20,24,0},t="LiamBorn"},
{i=72,p=69,k="T",n="Wins",cx=249.2,cy=17.9,w=50,h=17.3,ts=17.3,color={20,20,24,0},t="10"},
{i=73,p=56,k="F",n="Slot4",cx=164.5,cy=188,w=261,h=34},
{i=74,p=73,k="L",n="Bar",img="R31",cx=130.7,cy=19.1,w=271,h=44},
{i=75,p=73,k="T",n="PlayerName",cx=103.05,cy=16.9,w=174,h=17.3,ts=17.3,ax="L",t="LiamBorn"},
{i=76,p=73,k="T",n="Wins",cx=221.2,cy=16.9,w=50,h=17.3,ts=17.3,t="10"},
{i=77,p=56,k="F",n="Slot5",cx=165.5,cy=229,w=259,h=34},
{i=78,p=77,k="L",n="Bar",img="R32",cx=129.7,cy=19.1,w=269,h=44},
{i=79,p=77,k="T",n="PlayerName",cx=101.05,cy=16.9,w=174,h=17.3,ts=17.3,ax="L",t="LiamBorn"},
{i=80,p=77,k="T",n="Wins",cx=219.2,cy=16.9,w=50,h=17.3,ts=17.3,t="10"},
{i=81,p=56,k="B",n="Arrow",img="R33",cx=10.8,cy=20.7,w=37,h=44},
{i=82,p=0,k="F",n="TopBar",cx=1750.5,cy=61,w=207,h=64.1},
{i=83,p=82,k="F",n="Pill",cx=97,cy=17.05,w=194,h=34,bg={18,20,24,0.05},corner=17,shadows={{0,1.92,3.84,0,0,0,0,0.6,0}}},
{i=84,p=82,k="B",n="SettingsBtn",cx=145,cy=17.05,w=30,h=30},
{i=85,p=84,k="F",n="Hover",cx=15,cy=15,w=30,h=30,bg={201,201,201,0.25},corner=-1},
{i=86,p=84,k="L",n="Icon",cx=15,cy=14.9,w=30,h=30,fill="0fda8aee:FILL",img="R36"},
{i=87,p=82,k="B",n="CloseBtn",cx=177,cy=17.05,w=30,h=30},
{i=88,p=87,k="F",n="Hover",v=0,cx=15,cy=15,w=30,h=30,bg={201,201,201,0.25},corner=-1},
{i=89,p=87,k="T",n="Label",cx=15,cy=14.95,w=35.8,h=23.1,ts=23.1,t="X"},
{i=90,p=82,k="B",n="NewsBtn",cx=113,cy=17.05,w=30,h=30},
{i=91,p=90,k="F",n="Hover",v=0,cx=15,cy=15,w=30,h=30,bg={201,201,201,0.25},corner=-1},
{i=92,p=90,k="L",n="Icon",cx=15,cy=14.95,w=30,h=30,fill="1a34f347:FILL",img="R39"},
{i=93,p=82,k="B",n="DailyRewardsBtn",cx=81,cy=17.05,w=30,h=30},
{i=94,p=93,k="F",n="Hover",v=0,cx=15,cy=15,w=30,h=30,bg={201,201,201,0.25},corner=-1},
{i=95,p=93,k="L",n="Icon",cx=15,cy=14.95,w=30,h=30,fill="42ff47a9:FILL",img="R41"},
{i=96,p=82,k="B",n="CodesBtn",cx=49,cy=17.05,w=30,h=30},
{i=97,p=96,k="F",n="Hover",v=0,cx=15,cy=15,w=30,h=30,bg={201,201,201,0.25},corner=-1},
{i=98,p=96,k="L",n="Icon",cx=15,cy=14.95,w=24,h=24,fill="fed17886:FILL",img="R43"},
{i=99,p=82,k="B",n="PlaytimeRewardsBtn",cx=17,cy=17.05,w=30,h=30},
{i=100,p=99,k="F",n="Hover",v=0,cx=15,cy=15,w=30,h=30,bg={201,201,201,0.25},corner=-1},
{i=101,p=99,k="L",n="Icon",cx=15,cy=14.95,w=28,h=28,fill="cf90695e:FILL",img="R45"},
{i=102,p=82,k="F",n="Tip",cx=157,cy=48,w=100,h=32.1},
{i=103,p=102,k="F",n="Pill",cx=50,cy=20,w=100,h=24.2,bg={255,255,255,0},corner=15},
{i=104,p=102,k="T",n="Label",cx=50,cy=20,w=110,h=17.3,ts=17.3,color={0,0,0,0},t="Settings"},
{i=105,p=102,k="L",n="Pointer",tint={255,255,255},img="R46",cx=45.4,cy=3.6,w=18,h=11},
{i=106,p=0,k="F",n="Party",cx=1150,cy=868,w=106,h=50},
{i=107,p=106,k="F",n="Me",cx=25,cy=25,w=50,h=50,bg={26,26,26,0},corner=5,stroke={102,102,102,0,2,"I"},shadows={{0,7,5,0,0,0,0,0.65,0}}},
{i=109,p=107,k="L",n="Headshot",cx=25,cy=24,w=46,h=46,fill="3defc764:FILL",img="R48"},
{i=110,p=106,k="B",n="InviteBtn",cx=81,cy=25,w=50,h=50,bg={26,26,26,0},corner=5,stroke={102,102,102,0,2,"I"},shadows={{0,7,5,0,0,0,0,0.65,0}}},
{i=112,p=110,k="L",n="Plus",tint={106,106,106},img="R50",cx=25,cy=25,w=16,h=16},
{i=113,p=0,k="F",n="Currency",cx=154,cy=969.3,w=270,h=142.5},
{i=114,p=113,k="F",n="Coins",cx=138,cy=30,w=264,h=60},
{i=115,p=114,k="F",n="Holder",cx=147.5,cy=29.95,w=233,h=52,bg={14,14,14,0.1},corner=3.13},
{i=116,p=114,k="B",n="AddBtn",cx=238.2,cy=29.8,w=42,h=42,img="R52"},
{i=118,p=116,k="L",n="Icon",tint={26,26,26},img="R53",cx=21.7,cy=21.3,w=22,h=21},
{i=119,p=114,k="T",n="Counter",cx=133.6,cy=29.9,w=160.4,h=44.6,ts=44.6,t="999,999"},
{i=120,p=114,k="L",n="Icon",cx=30,cy=30,w=60,h=60,fill="268adc1d:FILL",img="R54"},
{i=121,p=113,k="F",n="Gems",cx=135,cy=105.8,w=270,h=73.5},
{i=122,p=121,k="F",n="Holder",cx=153.5,cy=36.9,w=233,h=52,bg={14,14,14,0.1},corner=3.13},
{i=123,p=121,k="B",n="AddBtn",cx=241.5,cy=36.3,w=41.4,h=41.4,img="R56"},
{i=125,p=123,k="L",n="Icon",tint={26,26,26},img="R57",cx=21.5,cy=21.1,w=22,h=21},
{i=126,p=121,k="T",n="Counter",cx=140,cy=36.5,w=141.8,h=44.6,ts=44.6,t="999,999"},
{i=127,p=121,k="L",n="Icon",cx=36.8,cy=36.8,w=60,h=60,r=15,fill="bce7b4e2:SHEET",img="R58"}
}
local ASSETS = {R1="rbxassetid://115164306027248",R2="rbxassetid://75267916021575",R3="rbxassetid://83099814038535",R4="rbxassetid://83099814038535",R5="rbxassetid://118247423631342",R7="rbxassetid://129209190631898",R9="rbxassetid://88495255795837",R11="rbxassetid://121914134635947",R13="rbxassetid://109766753752958",R15="rbxassetid://110547948718380",R16="rbxassetid://84209463061183",R17="rbxassetid://139477652120703",R18="rbxassetid://80127049845159",R19="rbxassetid://80127049845159",R20="rbxassetid://80127049845159",R21="rbxassetid://91804491133261",R22="rbxassetid://93011333767558",R23="rbxassetid://140061352423756",R24="rbxassetid://71438584118810",R25="rbxassetid://116317270625202",R26="rbxassetid://103194460355511",R27="rbxassetid://86824988123910",R28="rbxassetid://74266135015636",R29="rbxassetid://89435490100362",R30="rbxassetid://121936300807246",R31="rbxassetid://89435490100362",R32="rbxassetid://71078854003507",R33="rbxassetid://106895643467385",R36="rbxassetid://87269882894021",R39="rbxassetid://109752726061338",R41="rbxassetid://131606417600308",R43="rbxassetid://125271364512985",R45="rbxassetid://112055665226306",R46="rbxassetid://118827383288466",R48="rbxassetid://132848446092332",R50="rbxassetid://111394863007931",R52="rbxassetid://120074651072654",R53="rbxassetid://110793993585052",R54="rbxassetid://93848657319439",R56="rbxassetid://102149696488941",R57="rbxassetid://110793993585052",R58="rbxassetid://79625077946047"}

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
