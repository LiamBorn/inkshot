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
local META = {Screen="InventoryScreen_PagesImport",Folder="Drafts",Center=true,Board=true,TextFrames=true,Insets="DeviceSafeInsets",Figma="1606:1144 FInalInventory"}
local PLAN = {
{i=1,p=0,k="F",n="Wells",cx=960,cy=542.9,w=1041.2,h=789.8},
{i=2,p=1,k="L",n="Well1",tint={0,0,0},img="R1",cx=97.2,cy=120.6,w=194.4,h=241.2,imgT=0.84},
{i=3,p=1,k="L",n="Well2",tint={0,0,0},img="R2",cx=308.88,cy=120.6,w=194.4,h=241.2,imgT=0.84},
{i=4,p=1,k="L",n="Well3",tint={0,0,0},img="R3",cx=520.56,cy=120.6,w=194.4,h=241.2,imgT=0.84},
{i=5,p=1,k="L",n="Well4",tint={0,0,0},img="R4",cx=732.24,cy=120.6,w=194.4,h=241.2,imgT=0.84},
{i=6,p=1,k="L",n="Well5",tint={0,0,0},img="R5",cx=943.92,cy=120.6,w=194.4,h=241.2,imgT=0.84},
{i=7,p=1,k="L",n="Well6",tint={0,0,0},img="R6",cx=97.2,cy=394.92,w=194.4,h=241.2,imgT=0.84},
{i=8,p=1,k="L",n="Well7",tint={0,0,0},img="R7",cx=308.88,cy=394.92,w=194.4,h=241.2,imgT=0.84},
{i=9,p=1,k="L",n="Well8",tint={0,0,0},img="R8",cx=520.6,cy=394.92,w=194.4,h=241.2,imgT=0.84},
{i=10,p=1,k="L",n="Well9",tint={0,0,0},img="R9",cx=732.28,cy=394.92,w=194.4,h=241.2,imgT=0.84},
{i=11,p=1,k="L",n="Well10",tint={0,0,0},img="R10",cx=943.96,cy=394.92,w=194.4,h=241.2,imgT=0.84},
{i=12,p=1,k="L",n="Well11",tint={0,0,0},img="R11",cx=97.24,cy=669.24,w=194.4,h=241.2,imgT=0.84},
{i=13,p=1,k="L",n="Well12",tint={0,0,0},img="R12",cx=308.92,cy=669.24,w=194.4,h=241.2,imgT=0.84},
{i=14,p=1,k="L",n="Well13",tint={0,0,0},img="R13",cx=520.6,cy=669.24,w=194.4,h=241.2,imgT=0.84},
{i=15,p=1,k="L",n="Well14",tint={0,0,0},img="R14",cx=732.28,cy=669.24,w=194.4,h=241.2,imgT=0.84},
{i=16,p=1,k="L",n="Well15",tint={0,0,0},img="R15",cx=943.96,cy=669.24,w=194.4,h=241.2,imgT=0.84},
{i=17,p=0,k="F",n="Empty",v=0,cx=983,cy=515.3,w=415,h=115},
{i=18,p=17,k="T",n="Sub",cx=207.5,cy=14.5,w=443.9,h=27.7,ts=27.7,color={255,227,227,0},t="Open crates and play Missions to fill it"},
{i=19,p=17,k="B",n="ShopBtn",cx=207.5,cy=83.8,w=198.8,h=62.5},
{i=20,p=19,k="L",n="Art",img="R16",cx=99.5,cy=36.5,w=216,h=80},
{i=21,p=19,k="T",n="Label",cx=99.4,cy=31,w=150,h=35.8,ts=35.8,t="SHOP"},
{i=22,p=0,k="F",n="Popup",v=0,cx=1008,cy=515.1,w=704,h=376.2},
{i=23,p=22,k="L",n="Box",img="R17",cx=318,cy=226.3,w=661,h=334},
{i=24,p=22,k="B",n="CloseBtn",cx=636.5,cy=67.5,w=135,h=135},
{i=25,p=24,k="L",n="Art",img="R18",cx=67.5,cy=67.5,w=117.68,h=115.36,r=-10.41,tint={243,73,73}},
{i=26,p=24,k="T",n="X",cx=68.2,cy=67.3,w=29.8,h=40.4,ts=40.4,t="X"},
{i=27,p=22,k="L",n="Art",cx=326.9,cy=213.5,w=147.8,h=145,fill="55fd3ef6:FILL",img="R19"},
{i=28,p=22,k="T",n="Owned",cx=327.5,cy=259.2,w=120,h=40.4,ts=40.4,color={207,207,207,0},t="x7"},
{i=29,p=22,k="T",n="Title",cx=327.5,cy=107.2,w=420,h=46.2,ts=46.2,t="Koi Crate"},
{i=30,p=22,k="F",n="Desc",v=0,cx=135.5,cy=322.5,w=159,h=50},
{i=31,p=30,k="L",n="Bg",tint={46,46,46},img="R20",cx=79.5,cy=25,w=161,h=52},
{i=32,p=30,k="T",n="Label",cx=79.5,cy=25,w=115,h=34,ts=18.5,multi=1,color={207,207,207,0},t="Doubles coins\n30 min each use"},
{i=33,p=22,k="F",n="Open1Selected",v=0,cx=169.9,cy=325.3,w=148.8,h=125.7,r=-2},
{i=34,p=33,k="L",n="Art",img="R21",cx=109.5,cy=64,w=89,h=64},
{i=35,p=33,k="L",n="Texture",img="R22",cx=109.5,cy=60,w=77,h=52},
{i=36,p=33,k="T",n="Label",cx=109.5,cy=60,w=64,h=28.9,ts=28.9,t="x1"},
{i=37,p=33,k="L",n="Splat",img="R23",cx=62.84,cy=62.89,w=81.33,h=79.73,r=-30.5,tint={73,243,101}},
{i=38,p=22,k="B",n="Open1",cx=205,cy=322.5,w=75,h=50},
{i=39,p=38,k="L",n="Art",img="R24",cx=37.5,cy=29,w=89,h=64},
{i=40,p=38,k="T",n="Label",cx=37.5,cy=25,w=64,h=28.9,ts=28.9,t="x1"},
{i=41,p=22,k="F",n="Open2Selected",v=0,cx=304.5,cy=325.3,w=144,h=119.7},
{i=42,p=41,k="L",n="Art",img="R25",cx=106.5,cy=61,w=89,h=64},
{i=43,p=41,k="L",n="Texture",img="R26",cx=106.5,cy=57,w=77,h=52},
{i=44,p=41,k="T",n="Label",cx=106,cy=57,w=64,h=28.9,ts=28.9,t="x5"},
{i=45,p=41,k="L",n="Splat",img="R27",cx=59.84,cy=59.87,w=81.33,h=79.73,r=-30.5,tint={73,243,101}},
{i=46,p=22,k="F",n="Open3Selected",v=0,cx=368.5,cy=325.3,w=144,h=119.7},
{i=47,p=46,k="L",n="Art",img="R28",cx=106.5,cy=61,w=89,h=64},
{i=48,p=46,k="L",n="Texture",img="R29",cx=106.5,cy=57,w=77,h=52},
{i=49,p=46,k="T",n="Label",cx=106.5,cy=57,w=64,h=28.9,ts=28.9,t="x7"},
{i=50,p=46,k="L",n="Splat",img="R30",cx=59.84,cy=59.87,w=81.33,h=79.73,r=-30.5,tint={73,243,101}},
{i=51,p=22,k="B",n="Open2",cx=304,cy=322.5,w=75,h=50},
{i=52,p=51,k="L",n="Art",img="R31",cx=37.5,cy=29,w=89,h=64},
{i=53,p=51,k="T",n="Label",cx=37,cy=25,w=64,h=28.9,ts=28.9,t="x5"},
{i=54,p=22,k="B",n="Open3",cx=403,cy=322.5,w=75,h=50},
{i=55,p=54,k="L",n="Art",img="R32",cx=37.5,cy=29,w=89,h=64},
{i=56,p=54,k="T",n="Label",cx=37.5,cy=25,w=64,h=28.9,ts=28.9,t="x7"},
{i=57,p=22,k="F",n="SkinState",v=0,cx=304,cy=243.3,w=382,h=208.5},
{i=58,p=57,k="B",n="InspectBtn",cx=79.5,cy=183.5,w=159,h=50},
{i=59,p=58,k="L",n="Art",img="R33",cx=79.5,cy=29,w=173,h=64},
{i=60,p=58,k="T",n="Label",cx=79.5,cy=25,w=107.9,h=28.9,ts=28.9,t="INSPECT"},
{i=61,p=57,k="B",n="PreviewBtn",v=0,cx=79.5,cy=183.5,w=159,h=50},
{i=62,p=61,k="L",n="Art",img="R34",cx=79.5,cy=29,w=173,h=64},
{i=63,p=61,k="T",n="Label",cx=79.5,cy=25,w=118.5,h=28.9,ts=28.9,t="PREVIEW"},
{i=64,p=57,k="B",n="EquipBtn",cx=302.5,cy=183.5,w=159,h=50},
{i=65,p=64,k="L",n="Art",img="R35",cx=79.5,cy=29,w=173,h=64,tint={73,243,101}},
{i=66,p=64,k="T",n="Label",cx=79.5,cy=25,w=80.3,h=28.9,ts=28.9,t="EQUIP"},
{i=67,p=57,k="B",n="EquippedBtn",v=0,cx=302.5,cy=183.5,w=159,h=50},
{i=68,p=67,k="L",n="Art",img="R36",cx=79.5,cy=29,w=173,h=64,tint={46,46,46}},
{i=69,p=67,k="T",n="Label",cx=79.5,cy=25,w=129.1,h=28.9,ts=28.9,color={207,207,207,0},t="EQUIPPED"},
{i=70,p=57,k="T",n="Rarity",cx=214.5,cy=122.3,w=380,h=31.2,ts=31.2,color={245,143,1,0},t="Legendary · Ink Burst Rifle"},
{i=71,p=57,k="L",n="Gun",cx=214,cy=53,w=308,h=106,fill="fa6994b0:FIT",img="R37"},
{i=72,p=0,k="F",n="PagerSplats",v=0,cx=952.9,cy=1006,w=403.8,h=143},
{i=73,p=72,k="L",n="PrevSplat",img="R38",cx=71.5,cy=71.5,w=94.15,h=92.29,r=14,tint={244,180,180}},
{i=74,p=72,k="L",n="NextSplat",img="R39",cx=346.5,cy=71.5,w=94.15,h=92.29,r=-14,tint={244,180,180}},
{i=75,p=0,k="F",n="Pager",cx=960,cy=1010.1,w=350,h=76.2,op=0.35},
{i=76,p=75,k="F",n="Count",cx=174.7,cy=38.1,w=187.3,h=76.2},
{i=77,p=76,k="L",n="Pill",tint={244,180,180},img="R40",cx=93.9,cy=38.5,w=189,h=79},
{i=78,p=76,k="T",n="Label",cx=93.5,cy=38,w=202.2,h=46.2,ts=46.2,color={122,58,58,0},t="1/3"},
{i=79,p=75,k="B",n="NextBtn",cx=312.5,cy=38,w=75,h=76},
{i=80,p=79,k="F",n="Box",cx=37.5,cy=38,w=75,h=76,bg={244,180,180,0}},
{i=81,p=79,k="T",n="Label",cx=37.5,cy=38,w=83.5,h=46.2,ts=46.2,color={122,58,58,0},t=">"},
{i=82,p=75,k="B",n="PrevBtn",cx=37.5,cy=38,w=75,h=76,r=180},
{i=83,p=82,k="F",n="Box",cx=37.5,cy=38,w=75,h=76,bg={244,180,180,0}},
{i=84,p=82,k="T",n="Label",cx=37.5,cy=38,w=83.5,h=46.2,ts=46.2,color={122,58,58,0},t=">"},
{i=85,p=0,k="F",n="Background",cx=960,cy=540,w=1920,h=1080},
{i=86,p=85,k="F",n="BaseColor",cx=960,cy=540,w=1920,h=1080,bg={255,92,92,0}},
{i=87,p=85,k="L",n="Pattern",img="R41",cx=960,cy=540,w=1920,h=1080},
{i=88,p=0,k="F",n="Grid",cx=943.4,cy=526.4,w=1074.3,h=823},
{i=89,p=88,k="F",n="Row1",cx=537.2,cy=137.2,w=1074.2,h=274.3},
{i=90,p=89,k="B",n="Card1",cx=113.8,cy=137.2,w=227.5,h=274.3},
{i=91,p=90,k="L",n="Art",img="R42",cx=133.12,cy=158.12,w=240,h=290},
{i=92,p=90,k="T",n="ItemName",cx=130.32,cy=224.3,w=176.4,h=17.1,ts=17.1,t="Cosmic Vault Crate"},
{i=93,p=90,k="T",n="Subtitle",cx=130.32,cy=239.9,w=176.4,h=12.6,ts=12.6,color={207,207,207,0},t="Weapon Skin Crate"},
{i=94,p=90,k="F",n="Count",cx=36,cy=36,w=72,h=72},
{i=95,p=94,k="L",n="Art",img="R43",cx=36,cy=36,w=62.76,h=61.53,r=-10.41,tint={73,243,101}},
{i=96,p=94,k="T",n="Label",cx=37,cy=36,w=60,h=25,ts=25,t="x12"},
{i=97,p=90,k="L",n="Item",cx=130.3,cy=154.4,w=106.4,h=104.4,fill="304a46f9:FILL",img="R44"},
{i=98,p=89,k="B",n="Card2",cx=325.4,cy=137.2,w=227.5,h=274.3},
{i=99,p=98,k="L",n="Art",img="R45",cx=133.12,cy=158.12,w=240,h=290},
{i=100,p=98,k="T",n="ItemName",cx=130.32,cy=224.3,w=176.4,h=17.1,ts=17.1,t="Koi Crate"},
{i=101,p=98,k="T",n="Subtitle",cx=130.32,cy=239.9,w=176.4,h=12.6,ts=12.6,color={207,207,207,0},t="Weapon Skin Crate"},
{i=102,p=98,k="F",n="Count",cx=36,cy=36,w=72,h=72},
{i=103,p=102,k="L",n="Art",img="R46",cx=36,cy=36,w=62.76,h=61.53,r=-10.41,tint={73,243,101}},
{i=104,p=102,k="T",n="Label",cx=36,cy=36,w=60,h=25,ts=25,t="x7"},
{i=105,p=98,k="L",n="Item",cx=130.3,cy=154.4,w=106.4,h=104.4,fill="55fd3ef6:FILL",img="R47"},
{i=106,p=89,k="B",n="Card3",cx=537.1,cy=137.2,w=227.5,h=274.3},
{i=107,p=106,k="L",n="Art",img="R48",cx=133.12,cy=158.12,w=240,h=290},
{i=108,p=106,k="T",n="ItemName",cx=130.32,cy=224.3,w=176.4,h=17.1,ts=17.1,t="Neon Arcade Crate"},
{i=109,p=106,k="T",n="Subtitle",cx=130.32,cy=239.9,w=176.4,h=12.6,ts=12.6,color={207,207,207,0},t="Weapon Skin Crate"},
{i=110,p=106,k="F",n="Count",cx=36,cy=36,w=72,h=72},
{i=111,p=110,k="L",n="Art",img="R49",cx=36,cy=36,w=62.76,h=61.53,r=-10.41,tint={73,243,101}},
{i=112,p=110,k="T",n="Label",cx=36.1,cy=36,w=60,h=25,ts=25,t="x3"},
{i=113,p=106,k="L",n="Item",cx=130.3,cy=154.4,w=106.4,h=104.4,fill="9bb6fe21:FILL",img="R50"},
{i=114,p=89,k="B",n="Card4",cx=748.8,cy=137.2,w=227.5,h=274.3},
{i=115,p=114,k="L",n="Art",img="R51",cx=133.12,cy=158.12,w=240,h=290},
{i=116,p=114,k="T",n="ItemName",cx=130.32,cy=224.3,w=176.4,h=17.1,ts=17.1,t="Street Paint Crate"},
{i=117,p=114,k="T",n="Subtitle",cx=130.32,cy=239.9,w=176.4,h=12.6,ts=12.6,color={207,207,207,0},t="Weapon Skin Crate"},
{i=118,p=114,k="F",n="Count",cx=36,cy=36,w=72,h=72},
{i=119,p=118,k="L",n="Art",img="R52",cx=36,cy=36,w=62.76,h=61.53,r=-10.41,tint={73,243,101}},
{i=120,p=118,k="T",n="Label",cx=35.9,cy=36,w=60,h=25,ts=25,t="x1"},
{i=121,p=114,k="L",n="Item",cx=130.3,cy=154.4,w=106.4,h=104.4,fill="f600a6b0:FILL",img="R53"},
{i=122,p=89,k="B",n="Card5",cx=960.5,cy=137.2,w=227.5,h=274.3},
{i=123,p=122,k="L",n="Art",img="R54",cx=133.12,cy=158.12,w=240,h=290},
{i=124,p=122,k="T",n="ItemName",cx=130.32,cy=224.3,w=176.4,h=17.1,ts=17.1,t="2× XP Boost"},
{i=125,p=122,k="T",n="Subtitle",cx=130.32,cy=239.9,w=176.4,h=12.6,ts=12.6,color={207,207,207,0},t="Doubles XP for 30 min"},
{i=126,p=122,k="F",n="Count",cx=36,cy=36,w=72,h=72},
{i=127,p=126,k="L",n="Art",img="R55",cx=36,cy=36,w=62.76,h=61.53,r=-10.41,tint={73,243,101}},
{i=128,p=126,k="T",n="Label",cx=36.1,cy=36,w=60,h=25,ts=25,t="x2"},
{i=129,p=122,k="L",n="Item",cx=130.3,cy=154.4,w=106.4,h=104.4,fill="3ca373c7:FILL",img="R56"},
{i=130,p=89,k="B",n="SelectedCard",v=0,cx=325.4,cy=137.2,w=227.5,h=274.3},
{i=131,p=130,k="L",n="Art",img="R57",cx=133.12,cy=158.12,w=240,h=290},
{i=132,p=130,k="T",n="ItemName",cx=130.32,cy=224.3,w=176.4,h=17.1,ts=17.1,t="Koi Crate"},
{i=133,p=130,k="T",n="Subtitle",cx=130.32,cy=239.9,w=176.4,h=12.6,ts=12.6,color={207,207,207,0},t="Weapon Skin Crate"},
{i=134,p=130,k="F",n="Count",cx=36,cy=36,w=72,h=72},
{i=135,p=134,k="L",n="Art",img="R58",cx=36,cy=36,w=62.76,h=61.53,r=-10.41,tint={73,243,101}},
{i=136,p=134,k="T",n="Label",cx=36,cy=36,w=60,h=25,ts=25,t="x7"},
{i=137,p=130,k="L",n="Item",cx=130.3,cy=154.4,w=106.4,h=104.4,fill="55fd3ef6:FILL",img="R59"},
{i=138,p=88,k="F",n="Row2",cx=537.1,cy=411.5,w=1074.2,h=274.3},
{i=139,p=138,k="B",n="Card6",cx=113.8,cy=137.2,w=227.5,h=274.3},
{i=140,p=139,k="L",n="Art",img="R60",cx=133.12,cy=158.12,w=240,h=290},
{i=141,p=139,k="T",n="ItemName",cx=130.32,cy=224.3,w=176.4,h=17.1,ts=17.1,t="2× Coin Boost"},
{i=142,p=139,k="T",n="Subtitle",cx=130.32,cy=239.9,w=176.4,h=12.6,ts=12.6,color={207,207,207,0},t="Doubles coins for 30 min"},
{i=143,p=139,k="F",n="Count",cx=36,cy=36,w=72,h=72},
{i=144,p=143,k="L",n="Art",img="R61",cx=36,cy=36,w=62.76,h=61.53,r=-10.41,tint={73,243,101}},
{i=145,p=143,k="T",n="Label",cx=37.1,cy=36,w=60,h=25,ts=25,t="x5"},
{i=146,p=139,k="L",n="Item",cx=130.3,cy=154.4,w=106.4,h=104.4,fill="88132c9e:FILL",img="R62"},
{i=147,p=138,k="B",n="Card7",cx=325.4,cy=137.2,w=227.5,h=274.3},
{i=148,p=147,k="L",n="Art",img="R63",cx=133.12,cy=158.12,w=240,h=290},
{i=149,p=147,k="T",n="ItemName",cx=130.32,cy=224.3,w=176.4,h=17.1,ts=17.1,t="Quest Reroll"},
{i=150,p=147,k="T",n="Subtitle",cx=130.32,cy=239.9,w=176.4,h=12.6,ts=12.6,color={207,207,207,0},t="Swaps a weekly quest"},
{i=151,p=147,k="F",n="Count",cx=36,cy=36,w=72,h=72},
{i=152,p=151,k="L",n="Art",img="R64",cx=36,cy=36,w=62.76,h=61.53,r=-10.41,tint={73,243,101}},
{i=153,p=151,k="T",n="Label",cx=35.9,cy=36,w=60,h=25,ts=25,t="x1"},
{i=154,p=147,k="L",n="Item",cx=130.3,cy=154.4,w=106.4,h=104.4,fill="8648c807:FILL",img="R65"},
{i=155,p=138,k="B",n="SpareRare",v=0,cx=537.1,cy=137.2,w=227.5,h=274.3},
{i=156,p=155,k="L",n="Art",img="R66",cx=133.12,cy=158.12,w=240,h=290},
{i=157,p=155,k="T",n="ItemName",cx=130.32,cy=224.3,w=176.4,h=17.1,ts=17.1,t="Koi Crate"},
{i=158,p=155,k="T",n="Subtitle",cx=130.32,cy=239.9,w=176.4,h=12.6,ts=12.6,color={207,207,207,0},t="Weapon Skin Crate"},
{i=159,p=155,k="F",n="Count",cx=36,cy=36,w=72,h=72},
{i=160,p=159,k="L",n="Art",img="R67",cx=36,cy=36,w=62.76,h=61.53,r=-10.41,tint={73,243,101}},
{i=161,p=159,k="T",n="Label",cx=36.6,cy=36.2,w=60,h=20.8,ts=20.8,t="x1"},
{i=162,p=155,k="L",n="Item",cx=130.3,cy=154.4,w=106.4,h=104.4,fill="55fd3ef6:FILL",img="R68"},
{i=163,p=138,k="B",n="SpareEpic",v=0,cx=748.8,cy=137.2,w=227.5,h=274.3},
{i=164,p=163,k="L",n="Art",img="R69",cx=133.12,cy=158.12,w=240,h=290},
{i=165,p=163,k="T",n="ItemName",cx=130.32,cy=224.3,w=176.4,h=17.1,ts=17.1,t="Koi Crate"},
{i=166,p=163,k="T",n="Subtitle",cx=130.32,cy=239.9,w=176.4,h=12.6,ts=12.6,color={207,207,207,0},t="Weapon Skin Crate"},
{i=167,p=163,k="F",n="Count",cx=36,cy=36,w=72,h=72},
{i=168,p=167,k="L",n="Art",img="R70",cx=36,cy=36,w=62.76,h=61.53,r=-10.41,tint={73,243,101}},
{i=169,p=167,k="T",n="Label",cx=36.6,cy=36.2,w=60,h=20.8,ts=20.8,t="x1"},
{i=170,p=163,k="L",n="Item",cx=130.3,cy=154.4,w=106.4,h=104.4,fill="55fd3ef6:FILL",img="R71"},
{i=171,p=138,k="B",n="Card8",cx=537.1,cy=137.2,w=227.5,h=274.3},
{i=172,p=171,k="L",n="Art",img="R72",cx=133.12,cy=158.12,w=240,h=290},
{i=173,p=171,k="T",n="ItemName",cx=130.32,cy=224.3,w=176.4,h=17.1,ts=17.1,t="Dragon Gate"},
{i=174,p=171,k="T",n="Subtitle",cx=130.32,cy=239.9,w=176.4,h=12.6,ts=12.6,color={207,207,207,0},t="Ink Burst Rifle skin"},
{i=175,p=171,k="F",n="Count",cx=36,cy=36,w=72,h=72},
{i=176,p=175,k="L",n="Art",img="R73",cx=36,cy=36,w=62.76,h=61.53,r=-10.41,tint={73,243,101}},
{i=177,p=175,k="T",n="Label",cx=36,cy=36,w=60,h=25,ts=25,t="x1"},
{i=178,p=171,k="L",n="Item",cx=130.3,cy=155.1,w=174.4,h=100,fill="fa6994b0:FIT",img="R74"},
{i=179,p=138,k="B",n="Card9",cx=748.8,cy=137.2,w=227.5,h=274.3},
{i=180,p=179,k="L",n="Art",img="R75",cx=133.12,cy=158.12,w=240,h=290},
{i=181,p=179,k="T",n="ItemName",cx=130.32,cy=224.3,w=176.4,h=17.1,ts=17.1,t="Wildstyle"},
{i=182,p=179,k="T",n="Subtitle",cx=130.32,cy=239.9,w=176.4,h=12.6,ts=12.6,color={73,243,101,0},t="Equipped"},
{i=183,p=179,k="F",n="Count",cx=36,cy=36,w=72,h=72},
{i=184,p=183,k="L",n="Art",img="R76",cx=36,cy=36,w=62.76,h=61.53,r=-10.41,tint={73,243,101}},
{i=185,p=183,k="T",n="Label",cx=36,cy=36,w=60,h=25,ts=25,t="x1"},
{i=186,p=179,k="L",n="Item",cx=130.3,cy=155.1,w=174.4,h=100,fill="521b5faf:FIT",img="R77"},
{i=187,p=138,k="B",n="Card10",cx=960.4,cy=137.2,w=227.5,h=274.3},
{i=188,p=187,k="L",n="Art",img="R78",cx=133.12,cy=158.12,w=240,h=290},
{i=189,p=187,k="T",n="ItemName",cx=130.32,cy=224.3,w=176.4,h=17.1,ts=17.1,t="Throw-Up"},
{i=190,p=187,k="T",n="Subtitle",cx=130.32,cy=239.9,w=176.4,h=12.6,ts=12.6,color={73,243,101,0},t="Equipped"},
{i=191,p=187,k="F",n="Count",cx=36,cy=36,w=72,h=72},
{i=192,p=191,k="L",n="Art",img="R79",cx=36,cy=36,w=62.76,h=61.53,r=-10.41,tint={73,243,101}},
{i=193,p=191,k="T",n="Label",cx=36,cy=36,w=60,h=25,ts=25,t="x1"},
{i=194,p=187,k="L",n="Item",cx=130.3,cy=155.1,w=174.4,h=100,fill="489b6e25:FIT",img="R80"},
{i=195,p=88,k="F",n="Row3",cx=537.1,cy=685.8,w=1074.2,h=274.3},
{i=196,p=195,k="B",n="Card11",cx=113.8,cy=137.2,w=227.5,h=274.3},
{i=197,p=196,k="L",n="Art",img="R81",cx=133.12,cy=158.12,w=240,h=290},
{i=198,p=196,k="T",n="ItemName",cx=130.32,cy=224.3,w=176.4,h=17.1,ts=17.1,t="Tide Pool"},
{i=199,p=196,k="T",n="Subtitle",cx=130.32,cy=239.9,w=176.4,h=12.6,ts=12.6,color={207,207,207,0},t="Ink AK skin"},
{i=200,p=196,k="F",n="Count",cx=36,cy=36,w=72,h=72},
{i=201,p=200,k="L",n="Art",img="R82",cx=36,cy=36,w=62.76,h=61.53,r=-10.41,tint={73,243,101}},
{i=202,p=200,k="T",n="Label",cx=36,cy=36,w=60,h=25,ts=25,t="x1"},
{i=203,p=196,k="L",n="Item",cx=130.3,cy=155.1,w=174.4,h=100,fill="ac8a3271:FIT",img="R83"},
{i=204,p=195,k="B",n="Card12",cx=325.4,cy=137.2,w=227.5,h=274.3},
{i=205,p=204,k="L",n="Art",img="R84",cx=133.12,cy=158.12,w=240,h=290},
{i=206,p=204,k="T",n="ItemName",cx=130.32,cy=224.3,w=176.4,h=17.1,ts=17.1,t="Bubble Letters"},
{i=207,p=204,k="T",n="Subtitle",cx=130.32,cy=239.9,w=176.4,h=12.6,ts=12.6,color={207,207,207,0},t="Ink Shotgun skin"},
{i=208,p=204,k="F",n="Count",cx=36,cy=36,w=72,h=72},
{i=209,p=208,k="L",n="Art",img="R85",cx=36,cy=36,w=62.76,h=61.53,r=-10.41,tint={73,243,101}},
{i=210,p=208,k="T",n="Label",cx=36,cy=36,w=60,h=25,ts=25,t="x1"},
{i=211,p=204,k="L",n="Item",cx=130.3,cy=155.1,w=174.4,h=100,fill="7f14f8fa:FIT",img="R86"},
{i=212,p=195,k="B",n="Card13",cx=537.1,cy=137.2,w=227.5,h=274.3},
{i=213,p=212,k="L",n="Art",img="R87",cx=133.12,cy=158.12,w=240,h=290},
{i=214,p=212,k="T",n="ItemName",cx=130.32,cy=224.3,w=176.4,h=17.1,ts=17.1,t="Hazard Tape"},
{i=215,p=212,k="T",n="Subtitle",cx=130.32,cy=239.9,w=176.4,h=12.6,ts=12.6,color={207,207,207,0},t="Ink RPG skin"},
{i=216,p=212,k="F",n="Count",cx=36,cy=36,w=72,h=72},
{i=217,p=216,k="L",n="Art",img="R88",cx=36,cy=36,w=62.76,h=61.53,r=-10.41,tint={73,243,101}},
{i=218,p=216,k="T",n="Label",cx=36,cy=36,w=60,h=25,ts=25,t="x1"},
{i=219,p=212,k="L",n="Item",cx=130.3,cy=155.1,w=174.4,h=100,fill="1eb742bd:FIT",img="R89"},
{i=220,p=195,k="B",n="Card14",cx=748.8,cy=137.2,w=227.5,h=274.3},
{i=221,p=220,k="L",n="Art",img="R90",cx=133.12,cy=158.12,w=240,h=290},
{i=222,p=220,k="T",n="ItemName",cx=130.32,cy=224.3,w=176.4,h=17.1,ts=17.1,t="Cherry Blossom"},
{i=223,p=220,k="T",n="Subtitle",cx=130.32,cy=239.9,w=176.4,h=12.6,ts=12.6,color={207,207,207,0},t="Ink Burst Rifle skin"},
{i=224,p=220,k="F",n="Count",cx=36,cy=36,w=72,h=72},
{i=225,p=224,k="L",n="Art",img="R91",cx=36,cy=36,w=62.76,h=61.53,r=-10.41,tint={73,243,101}},
{i=226,p=224,k="T",n="Label",cx=36,cy=36,w=60,h=25,ts=25,t="x1"},
{i=227,p=220,k="L",n="Item",cx=130.3,cy=155.1,w=174.4,h=100,fill="0b07300b:FIT",img="R92"},
{i=228,p=195,k="B",n="Card15",cx=960.5,cy=137.2,w=227.5,h=274.3},
{i=229,p=228,k="L",n="Art",img="R93",cx=133.12,cy=158.12,w=240,h=290},
{i=230,p=228,k="T",n="ItemName",cx=130.32,cy=224.3,w=176.4,h=17.1,ts=17.1,t="Tide"},
{i=231,p=228,k="T",n="Subtitle",cx=130.32,cy=239.9,w=176.4,h=12.6,ts=12.6,color={207,207,207,0},t="Ink Sniper skin"},
{i=232,p=228,k="F",n="Count",cx=36,cy=36,w=72,h=72},
{i=233,p=232,k="L",n="Art",img="R94",cx=36,cy=36,w=62.76,h=61.53,r=-10.41,tint={73,243,101}},
{i=234,p=232,k="T",n="Label",cx=36,cy=36,w=60,h=25,ts=25,t="x1"},
{i=235,p=228,k="L",n="Item",cx=130.3,cy=155.1,w=174.4,h=100,fill="6101e3d9:FIT",img="R95"},
{i=236,p=0,k="F",n="Left",cx=149.7,cy=1011.7,w=265.3,h=83.5},
{i=237,p=236,k="B",n="BackBtn",cx=132.7,cy=41.7,w=265.3,h=83.5},
{i=238,p=237,k="L",n="Art",tint={255,61,94},img="R96",cx=133,cy=42,w=268,h=86},
{i=239,p=237,k="T",n="Label",cx=132.9,cy=42.2,w=128.8,h=46.2,ts=46.2,t="BACK"},
{i=240,p=0,k="F",n="Right",cx=1639,cy=54.5,w=450,h=61},
{i=241,p=240,k="F",n="Coins",cx=109,cy=31.8,w=218,h=49.6},
{i=242,p=241,k="L",n="Holder",imgT=0.1,tint={14,14,14},img="R97",cx=122.1,cy=24.8,w=195,h=45},
{i=243,p=241,k="B",n="PlusBtn",cx=196.7,cy=24.6,w=34.7,h=34.7},
{i=244,p=243,k="L",n="Art",img="R98",cx=17.5,cy=17.5,w=37,h=37},
{i=245,p=243,k="L",n="Plus",tint={26,26,26},img="R99",cx=17.6,cy=17.7,w=18,h=18},
{i=246,p=241,k="T",n="Amount",cx=110.3,cy=24.7,w=133.2,h=34.7,ts=34.7,t="999,999"},
{i=247,p=241,k="L",n="Icon",cx=24.8,cy=24.8,w=49.6,h=49.6,fill="268adc1d:FILL",img="R100"},
{i=248,p=240,k="F",n="Gems",cx=338,cy=30.5,w=224,h=61},
{i=249,p=248,k="L",n="Holder",imgT=0.1,tint={14,14,14},img="R101",cx=127.7,cy=31.1,w=196,h=46},
{i=250,p=248,k="B",n="PlusBtn",cx=200.4,cy=30.1,w=34.4,h=34.4},
{i=251,p=250,k="L",n="Art",img="R102",cx=17.5,cy=17.5,w=37,h=37},
{i=252,p=250,k="L",n="Plus",tint={26,26,26},img="R103",cx=17.6,cy=17.7,w=18,h=18},
{i=253,p=248,k="T",n="Amount",cx=115.7,cy=30.1,w=111.1,h=34.7,ts=34.7,t="999,999"},
{i=254,p=248,k="L",n="Icon",cx=30.5,cy=30.5,w=49.8,h=49.8,r=15,fill="bce7b4e2:SHEET",img="R104"}
}
local ASSETS = {R1="rbxassetid://140570978454955",R2="rbxassetid://140570978454955",R3="rbxassetid://140570978454955",R4="rbxassetid://140570978454955",R5="rbxassetid://140570978454955",R6="rbxassetid://140570978454955",R7="rbxassetid://140570978454955",R8="rbxassetid://140570978454955",R9="rbxassetid://140570978454955",R10="rbxassetid://140570978454955",R11="rbxassetid://140570978454955",R12="rbxassetid://140570978454955",R13="rbxassetid://140570978454955",R14="rbxassetid://140570978454955",R15="rbxassetid://140570978454955",R16="rbxassetid://81175865978892",R17="rbxassetid://93649113031180",R18="rbxassetid://130896131250780",R19="rbxassetid://122159265557802",R20="rbxassetid://134139734667547",R21="rbxassetid://131222382270895",R22="rbxassetid://90298137536821",R23="rbxassetid://130896131250780",R24="rbxassetid://92318617183074",R25="rbxassetid://131222382270895",R26="rbxassetid://90298137536821",R27="rbxassetid://130896131250780",R28="rbxassetid://131222382270895",R29="rbxassetid://90298137536821",R30="rbxassetid://130896131250780",R31="rbxassetid://92318617183074",R32="rbxassetid://92318617183074",R33="rbxassetid://83324982282280",R34="rbxassetid://83324982282280",R35="rbxassetid://87882435959916",R36="rbxassetid://87882435959916",R37="rbxassetid://74726058706410",R38="rbxassetid://130896131250780",R39="rbxassetid://130896131250780",R40="rbxassetid://136011501296242",R41="rbxassetid://106587551658859",R42="rbxassetid://125384781719541",R43="rbxassetid://130896131250780",R44="rbxassetid://115322042204599",R45="rbxassetid://104681376277833",R46="rbxassetid://130896131250780",R47="rbxassetid://122159265557802",R48="rbxassetid://85974871726522",R49="rbxassetid://130896131250780",R50="rbxassetid://79018485690502",R51="rbxassetid://138281118978481",R52="rbxassetid://130896131250780",R53="rbxassetid://85112491309744",R54="rbxassetid://133181840500495",R55="rbxassetid://130896131250780",R56="rbxassetid://135220210397084",R57="rbxassetid://86654568081276",R58="rbxassetid://130896131250780",R59="rbxassetid://122159265557802",R60="rbxassetid://133181840500495",R61="rbxassetid://130896131250780",R62="rbxassetid://86548851700660",R63="rbxassetid://133181840500495",R64="rbxassetid://130896131250780",R65="rbxassetid://123975603345765",R66="rbxassetid://133181840500495",R67="rbxassetid://130896131250780",R68="rbxassetid://122159265557802",R69="rbxassetid://125384781719541",R70="rbxassetid://130896131250780",R71="rbxassetid://122159265557802",R72="rbxassetid://104681376277833",R73="rbxassetid://130896131250780",R74="rbxassetid://100063184557460",R75="rbxassetid://104681376277833",R76="rbxassetid://130896131250780",R77="rbxassetid://81086324031346",R78="rbxassetid://125384781719541",R79="rbxassetid://130896131250780",R80="rbxassetid://114209599720339",R81="rbxassetid://133181840500495",R82="rbxassetid://130896131250780",R83="rbxassetid://94893455284936",R84="rbxassetid://133181840500495",R85="rbxassetid://130896131250780",R86="rbxassetid://90369566119123",R87="rbxassetid://133181840500495",R88="rbxassetid://130896131250780",R89="rbxassetid://80233352026723",R90="rbxassetid://85974871726522",R91="rbxassetid://130896131250780",R92="rbxassetid://106231282476586",R93="rbxassetid://85974871726522",R94="rbxassetid://130896131250780",R95="rbxassetid://140256033276485",R96="rbxassetid://136020789390784",R97="rbxassetid://84243658160584",R98="rbxassetid://99429369803652",R99="rbxassetid://113292739733879",R100="rbxassetid://93848657319439",R101="rbxassetid://138792083254063",R102="rbxassetid://98687008227841",R103="rbxassetid://113292739733879",R104="rbxassetid://136366662359174"}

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
