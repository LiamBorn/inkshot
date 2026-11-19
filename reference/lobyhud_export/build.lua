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
local META = {Screen="LobbyHUDScreen",Folder="Drafts",Center=true,TextFrames=true,Insets="DeviceSafeInsets",Figma="708:146 LobyHUD"}
local PLAN = {
{i=1,p=0,k="B",n="SpawnBtn",cx=960,cy=842.4,w=350,h=158.8},
{i=2,p=1,k="F",n="Blob",cx=175,cy=79.4,w=350,h=158.8},
{i=3,p=2,k="L",n="Bubble1",img="R1",cx=14.5,cy=18,w=37,h=44},
{i=4,p=2,k="L",n="Bubble2",img="R2",cx=8.6,cy=51.1,w=14,h=17},
{i=5,p=2,k="L",n="Bubble3",img="R3",cx=326.9,cy=113.3,w=15,h=18},
{i=6,p=2,k="L",n="Bubble4",img="R4",cx=338.7,cy=57.7,w=31,h=38},
{i=7,p=2,k="L",n="Bubble5",img="R5",cx=250.9,cy=144.6,w=31,h=38},
{i=8,p=2,k="L",n="Bubble6",img="R6",cx=70.8,cy=144.6,w=31,h=38},
{i=9,p=2,k="L",n="Body",img="R7",cx=167.7,cy=74.6,w=312,h=143},
{i=10,p=2,k="L",n="Rim",img="R8",cx=167.7,cy=74.6,w=302,h=133},
{i=11,p=2,k="L",n="Swirls",img="R9",cx=168.1,cy=75.1,w=292,h=118},
{i=12,p=2,k="L",n="Shine",img="R10",cx=165.7,cy=72.1,w=288,h=106},
{i=13,p=1,k="T",n="Title",cx=167.5,cy=74.5,w=260,h=57.8,ts=57.8,t="SPAWN",tstroke={10,7,18,0,4},tshadow={0,2,10,7,18,0}},
{i=14,p=0,k="F",n="Players",cx=1693.5,cy=200.5,w=355,h=243},
{i=15,p=14,k="F",n="Heading",cx=177.5,cy=22.5,w=355,h=45},
{i=16,p=15,k="F",n="Plate",cx=177.5,cy=22.5,w=355,h=45,bg={40,40,40,0.25},corner=5},
{i=17,p=15,k="T",n="Title",cx=137,cy=23,w=200,h=28.9,ts=28.9,ax="L",t="Players",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=18,p=15,k="L",n="Trophy",cx=312.5,cy=23,w=33,h=30,img="R11"},
{i=19,p=14,k="F",n="Row1",cx=177.5,cy=63,w=355,h=30},
{i=20,p=19,k="F",n="Plate",cx=177.5,cy=15,w=355,h=30,bg={40,40,40,0.25},corner=5},
{i=21,p=19,k="T",n="PlayerName",cx=152,cy=15,w=230,h=23.1,ts=23.1,ax="L",t="NightKillerYT",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=22,p=19,k="T",n="Score",cx=312.5,cy=15,w=60,h=23.1,ts=23.1,t="50",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=23,p=14,k="F",n="Row2",cx=177.5,cy=96,w=355,h=30},
{i=24,p=23,k="F",n="Plate",cx=177.5,cy=15,w=355,h=30,bg={40,40,40,0.25},corner=5},
{i=25,p=23,k="T",n="PlayerName",cx=152,cy=15,w=230,h=23.1,ts=23.1,ax="L",t="NightKillerYT",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=26,p=23,k="T",n="Score",cx=312.5,cy=15,w=60,h=23.1,ts=23.1,t="50",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=27,p=14,k="F",n="Row3",cx=177.5,cy=129,w=355,h=30},
{i=28,p=27,k="F",n="Plate",cx=177.5,cy=15,w=355,h=30,bg={40,40,40,0.25},corner=5},
{i=29,p=27,k="T",n="PlayerName",cx=152,cy=15,w=230,h=23.1,ts=23.1,ax="L",t="NightKillerYT",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=30,p=27,k="T",n="Score",cx=312.5,cy=15,w=60,h=23.1,ts=23.1,t="50",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=31,p=14,k="F",n="Row4",cx=177.5,cy=162,w=355,h=30},
{i=32,p=31,k="F",n="Plate",cx=177.5,cy=15,w=355,h=30,bg={40,40,40,0.25},corner=5},
{i=33,p=31,k="T",n="PlayerName",cx=152,cy=15,w=230,h=23.1,ts=23.1,ax="L",t="NightKillerYT",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=34,p=31,k="T",n="Score",cx=312.5,cy=15,w=60,h=23.1,ts=23.1,t="50",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=35,p=14,k="F",n="Row5",cx=177.5,cy=195,w=355,h=30},
{i=36,p=35,k="F",n="Plate",cx=177.5,cy=15,w=355,h=30,bg={40,40,40,0.25},corner=5},
{i=37,p=35,k="T",n="PlayerName",cx=152,cy=15,w=230,h=23.1,ts=23.1,ax="L",t="NightKillerYT",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=38,p=35,k="T",n="Score",cx=312.5,cy=15,w=60,h=23.1,ts=23.1,t="50",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=39,p=14,k="F",n="Row6",cx=177.5,cy=228,w=355,h=30},
{i=40,p=39,k="F",n="Plate",cx=177.5,cy=15,w=355,h=30,bg={40,40,40,0.25},corner=5},
{i=41,p=39,k="T",n="PlayerName",cx=152,cy=15,w=230,h=23.1,ts=23.1,ax="L",t="NightKillerYT",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=42,p=39,k="T",n="Score",cx=312.5,cy=15,w=60,h=23.1,ts=23.1,t="50",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=43,p=0,k="F",n="Currency",cx=200,cy=987,w=330,h=148},
{i=44,p=43,k="F",n="Gems",cx=163,cy=35,w=326,h=66},
{i=45,p=44,k="F",n="Bar",cx=193,cy=33,w=266,h=54,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,3,"O"},corner=27,shadows={{0,4,0,0,0,0,0,0.5,0}},clip=1},
{i=46,p=45,k="F",n="Outline",cx=133,cy=27,w=262,h=50,stroke={47,212,245,0.3,2,"O"},corner=25},
{i=47,p=44,k="T",n="Counter",cx=224.7,cy=33,w=205.4,h=34.7,ts=34.7,ax="L",t="21,966",tstroke={10,7,18,0,3.3},tshadow={0,2,10,7,18,0}},
{i=48,p=44,k="L",n="Icon",cx=85,cy=33,w=66,h=66,img="R12"},
{i=49,p=44,k="B",n="AddBtn",cx=23,cy=33,w=46,h=46,grad={rot=90,keys={{0,125,243,255,0},{0.45,47,212,245,0},{1,15,155,208,0}}},stroke={10,7,18,0,3,"O"},corner=12,shadows={{0,3,0,0,4,63,87,0,0}},clip=1},
{i=50,p=49,k="L",n="Shine",cx=23,cy=23,w=46,h=46,imgT=0.88,corner=12,img="R13"},
{i=51,p=49,k="L",n="Icon",img="R14",cx=23,cy=23,w=32,h=32},
{i=52,p=49,k="F",n="Outline",cx=23,cy=23,w=42,h=42,stroke={201,251,255,0.15,2,"O"},corner=10},
{i=53,p=43,k="F",n="Coins",cx=163,cy=113,w=326,h=66},
{i=54,p=53,k="F",n="Bar",cx=193,cy=33,w=266,h=54,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,3,"O"},corner=27,shadows={{0,4,0,0,0,0,0,0.5,0}},clip=1},
{i=55,p=54,k="F",n="Outline",cx=133,cy=27,w=262,h=50,stroke={255,210,58,0.3,2,"O"},corner=25},
{i=56,p=53,k="T",n="Counter",cx=224.7,cy=33,w=205.4,h=34.7,ts=34.7,ax="L",t="2,229,879",tstroke={10,7,18,0,3.3},tshadow={0,2,10,7,18,0}},
{i=57,p=53,k="L",n="Icon",cx=85,cy=33,w=66,h=66,img="R15"},
{i=58,p=53,k="B",n="AddBtn",cx=23,cy=33,w=46,h=46,grad={rot=90,keys={{0,255,232,119,0},{0.45,255,210,58,0},{1,240,165,22,0}}},stroke={10,7,18,0,3,"O"},corner=12,shadows={{0,3,0,0,106,66,0,0,0}},clip=1},
{i=59,p=58,k="L",n="Shine",cx=23,cy=23,w=46,h=46,imgT=0.88,corner=12,img="R16"},
{i=60,p=58,k="L",n="Icon",img="R17",cx=23,cy=23,w=32,h=32},
{i=61,p=58,k="F",n="Outline",cx=23,cy=23,w=42,h=42,stroke={255,246,196,0.15,2,"O"},corner=10},
{i=62,p=0,k="F",n="Hotbar",cx=959.5,cy=991.5,w=915,h=139},
{i=63,p=62,k="L",n="Plate",img="R18",cx=457.9,cy=92.5,w=913,h=95},
{i=64,p=62,k="F",n="Categories",cx=458,cy=80,w=868,h=160},
{i=65,p=64,k="B",n="LoadoutBtn",cx=78,cy=80,w=156,h=160},
{i=66,p=65,k="F",n="Blob",cx=78,cy=69.5,w=130,h=109},
{i=67,p=66,k="L",n="Bubble1",img="R19",cx=7.5,cy=41.8,w=19,h=21},
{i=68,p=66,k="L",n="Bubble2",img="R20",cx=10.1,cy=82.9,w=13,h=14},
{i=69,p=66,k="L",n="Bubble3",img="R21",cx=116.4,cy=84.9,w=17,h=19},
{i=70,p=66,k="L",n="Bubble4",img="R22",cx=124,cy=36.6,w=17,h=18},
{i=71,p=66,k="L",n="Body",img="R23",cx=65.3,cy=55,w=116,h=118},
{i=72,p=66,k="L",n="Rim",tint={255,255,255},img="R24",cx=65.3,cy=55,w=110,h=112},
{i=73,p=66,k="L",n="Swirls",img="R25",cx=64.9,cy=56.6,w=104,h=103},
{i=74,p=65,k="L",n="Icon",cx=78,cy=65,w=110,h=74,img="R26"},
{i=75,p=65,k="T",n="Title",cx=78.5,cy=115,w=156,h=40.4,ts=40.4,t="Loadout",tstroke={10,7,18,0,3},tshadow={0,1,10,7,18,0}},
{i=76,p=65,k="F",n="Badge",cx=116.5,cy=11.5,w=35,h=35},
{i=77,p=76,k="L",n="Dot",img="R27",cx=17.5,cy=17.5,w=37,h=37},
{i=78,p=76,k="T",n="Count",cx=18,cy=18,w=28,h=23.1,ts=23.1,t="2",tstroke={10,7,18,0,1.5}},
{i=79,p=64,k="B",n="InventoryBtn",cx=256,cy=80,w=156,h=160},
{i=80,p=79,k="F",n="Blob",cx=78,cy=69.5,w=130,h=109},
{i=81,p=80,k="L",n="Bubble1",img="R28",cx=7.5,cy=41.8,w=19,h=21},
{i=82,p=80,k="L",n="Bubble2",img="R29",cx=10.1,cy=82.9,w=13,h=14},
{i=83,p=80,k="L",n="Bubble3",img="R30",cx=115.4,cy=85.9,w=17,h=19},
{i=84,p=80,k="L",n="Bubble4",img="R31",cx=124,cy=36.6,w=17,h=18},
{i=85,p=80,k="L",n="Body",img="R32",cx=65.3,cy=55,w=116,h=118},
{i=86,p=80,k="L",n="Rim",tint={255,255,255},img="R33",cx=65.3,cy=55,w=110,h=112},
{i=87,p=80,k="L",n="Swirls",img="R34",cx=64.9,cy=56.6,w=104,h=103},
{i=88,p=79,k="L",n="Icon",cx=78,cy=64.5,w=110,h=73,img="R35"},
{i=89,p=79,k="T",n="Title",cx=78.5,cy=115,w=168.3,h=40.4,ts=40.4,t="Inventory",tstroke={10,7,18,0,3},tshadow={0,1,10,7,18,0}},
{i=90,p=79,k="F",n="Badge",cx=116.5,cy=11.5,w=35,h=35},
{i=91,p=90,k="L",n="Dot",img="R36",cx=17.5,cy=17.5,w=37,h=37},
{i=92,p=90,k="T",n="Count",cx=18,cy=18,w=28,h=23.1,ts=23.1,t="2",tstroke={10,7,18,0,1.5}},
{i=93,p=64,k="B",n="ShopBtn",cx=434,cy=80,w=156,h=160},
{i=94,p=93,k="F",n="Blob",cx=78,cy=69.5,w=130,h=109},
{i=95,p=94,k="L",n="Bubble1",img="R37",cx=7.5,cy=41.8,w=19,h=21},
{i=96,p=94,k="L",n="Bubble2",img="R38",cx=10.1,cy=82.9,w=13,h=14},
{i=97,p=94,k="L",n="Bubble3",img="R39",cx=121.4,cy=92.9,w=17,h=19},
{i=98,p=94,k="L",n="Bubble4",img="R40",cx=124,cy=36.6,w=17,h=18},
{i=99,p=94,k="L",n="Body",img="R41",cx=65.3,cy=55,w=116,h=118},
{i=100,p=94,k="L",n="Rim",tint={255,255,255},img="R42",cx=65.3,cy=55,w=110,h=112},
{i=101,p=94,k="L",n="Swirls",img="R43",cx=64.9,cy=56.6,w=104,h=103},
{i=102,p=93,k="L",n="Icon",cx=78,cy=64.5,w=110,h=73,img="R44"},
{i=103,p=93,k="T",n="Title",cx=78,cy=115,w=156,h=40.4,ts=40.4,t="Shop",tstroke={10,7,18,0,3},tshadow={0,1,10,7,18,0}},
{i=104,p=93,k="F",n="Badge",cx=116.5,cy=11.5,w=35,h=35},
{i=105,p=104,k="L",n="Dot",img="R45",cx=17.5,cy=17.5,w=37,h=37},
{i=106,p=104,k="T",n="Count",cx=18,cy=18,w=28,h=23.1,ts=23.1,t="2",tstroke={10,7,18,0,1.5}},
{i=107,p=64,k="B",n="GamemodesBtn",cx=612,cy=80,w=156,h=160},
{i=108,p=107,k="F",n="Blob",cx=78,cy=69.5,w=130,h=109},
{i=109,p=108,k="L",n="Bubble1",img="R46",cx=7.5,cy=41.8,w=19,h=21},
{i=110,p=108,k="L",n="Bubble2",img="R47",cx=10.1,cy=82.9,w=13,h=14},
{i=111,p=108,k="L",n="Bubble3",img="R48",cx=120.4,cy=82.9,w=17,h=19},
{i=112,p=108,k="L",n="Bubble4",img="R49",cx=124,cy=36.6,w=17,h=18},
{i=113,p=108,k="L",n="Body",img="R50",cx=65.3,cy=55,w=116,h=118},
{i=114,p=108,k="L",n="Rim",tint={255,255,255},img="R51",cx=65.3,cy=55,w=110,h=112},
{i=115,p=108,k="L",n="Swirls",img="R52",cx=64.9,cy=56.6,w=104,h=103},
{i=116,p=107,k="L",n="Icon",cx=78,cy=64.5,w=110,h=73,img="R53"},
{i=117,p=107,k="T",n="Title",cx=78.5,cy=115,w=208.6,h=40.4,ts=40.4,t="Gamemodes",tstroke={10,7,18,0,3},tshadow={0,1,10,7,18,0}},
{i=118,p=107,k="F",n="Badge",cx=116.5,cy=11.5,w=35,h=35},
{i=119,p=118,k="L",n="Dot",img="R54",cx=17.5,cy=17.5,w=37,h=37},
{i=120,p=118,k="T",n="Count",cx=18,cy=18,w=28,h=23.1,ts=23.1,t="2",tstroke={10,7,18,0,1.5}},
{i=121,p=64,k="B",n="PassBtn",cx=790,cy=80,w=156,h=160},
{i=122,p=121,k="F",n="Blob",cx=78,cy=69.5,w=130,h=109},
{i=123,p=122,k="L",n="Bubble1",img="R55",cx=7.5,cy=41.8,w=19,h=21},
{i=124,p=122,k="L",n="Bubble2",img="R56",cx=10.1,cy=82.9,w=13,h=14},
{i=125,p=122,k="L",n="Bubble3",img="R57",cx=121.4,cy=92.9,w=17,h=19},
{i=126,p=122,k="L",n="Bubble4",img="R58",cx=124,cy=36.6,w=17,h=18},
{i=127,p=122,k="L",n="Body",img="R59",cx=65.3,cy=55,w=116,h=118},
{i=128,p=122,k="L",n="Rim",tint={255,255,255},img="R60",cx=65.3,cy=55,w=110,h=112},
{i=129,p=122,k="L",n="Swirls",img="R61",cx=64.9,cy=56.6,w=104,h=103},
{i=130,p=121,k="L",n="Icon",cx=79,cy=70.5,w=110,h=73,img="R62"},
{i=131,p=121,k="T",n="Title",cx=78.5,cy=115,w=156,h=40.4,ts=40.4,t="Pass",tstroke={10,7,18,0,3},tshadow={0,1,10,7,18,0}},
{i=132,p=121,k="F",n="Badge",cx=116.5,cy=11.5,w=35,h=35},
{i=133,p=132,k="L",n="Dot",img="R63",cx=17.5,cy=17.5,w=37,h=37},
{i=134,p=132,k="T",n="Count",cx=18,cy=18,w=28,h=23.1,ts=23.1,t="2",tstroke={10,7,18,0,1.5}}
}
local ASSETS = {R1="rbxassetid://95950604624316",R2="rbxassetid://131905133463707",R3="rbxassetid://71179381063233",R4="rbxassetid://102322346817630",R5="rbxassetid://102322346817630",R6="rbxassetid://102322346817630",R7="rbxassetid://92518904166128",R8="rbxassetid://75464132957331",R9="rbxassetid://122772327467409",R10="rbxassetid://129023299284801",R11="rbxassetid://115395724921870",R12="rbxassetid://94068548149288",R13="rbxassetid://98182048205516",R14="rbxassetid://119963420303313",R15="rbxassetid://125570331206927",R16="rbxassetid://98182048205516",R17="rbxassetid://119963420303313",R18="rbxassetid://91684861206602",R19="rbxassetid://101131138043093",R20="rbxassetid://116620884266895",R21="rbxassetid://83684151670114",R22="rbxassetid://90107540850712",R23="rbxassetid://79905757496564",R24="rbxassetid://70937173405619",R25="rbxassetid://112910438214983",R26="rbxassetid://118455603653957",R27="rbxassetid://73960021636496",R28="rbxassetid://122544629206949",R29="rbxassetid://125649532980853",R30="rbxassetid://109062510463846",R31="rbxassetid://80160889153780",R32="rbxassetid://88917956429833",R33="rbxassetid://70937173405619",R34="rbxassetid://130412110498304",R35="rbxassetid://112444834999068",R36="rbxassetid://73960021636496",R37="rbxassetid://99763006618759",R38="rbxassetid://76105599359240",R39="rbxassetid://116108405145576",R40="rbxassetid://106409525082411",R41="rbxassetid://135194650883626",R42="rbxassetid://70937173405619",R43="rbxassetid://118372762166971",R44="rbxassetid://130833016912795",R45="rbxassetid://73960021636496",R46="rbxassetid://133356515223531",R47="rbxassetid://94418322527846",R48="rbxassetid://75569310189231",R49="rbxassetid://78925715328222",R50="rbxassetid://101858977770971",R51="rbxassetid://70937173405619",R52="rbxassetid://94073771944359",R53="rbxassetid://99403174360639",R54="rbxassetid://73960021636496",R55="rbxassetid://81375356953912",R56="rbxassetid://100880401637904",R57="rbxassetid://121598009334403",R58="rbxassetid://100559094773958",R59="rbxassetid://84477729735516",R60="rbxassetid://70937173405619",R61="rbxassetid://102190158520901",R62="rbxassetid://111765396018067",R63="rbxassetid://73960021636496"}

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
