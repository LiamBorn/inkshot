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
local META = {Screen="InventoryScreen_Import",Folder="Drafts",Center=true,Board=true,TextFrames=true,Insets="DeviceSafeInsets",Figma="797:159 Inventory"}
local PLAN = {
{i=1,p=0,k="F",n="Heading",cx=958,cy=195.5,w=696,h=155},
{i=2,p=1,k="F",n="Plate",cx=348,cy=77.5,w=696,h=155,bg={0,0,0,0.15},corner=20},
{i=3,p=1,k="L",n="Icon",cx=67.5,cy=77.4,w=135,h=110.4,img="R1"},
{i=4,p=1,k="T",n="Title",cx=344,cy=30.3,w=420,h=57.8,ts=57.8,ax="L",t="Inventory"},
{i=5,p=1,k="T",n="Description",cx=401.1,cy=102,w=504.1,h=62,ts=28.9,multi=1,color={133,133,133,0},t="Extra cases, consumables, cosmetics, and etc are stored here to be redeem "},
{i=6,p=0,k="F",n="CrateCard",cx=910,cy=839,w=600,h=400},
{i=7,p=6,k="F",n="Plate",cx=300,cy=200,w=600,h=400,bg={0,0,0,0.1},corner=20},
{i=8,p=6,k="T",n="Title",cx=300,cy=30.3,w=330,h=57.8,ts=57.8,t="Koi Crate"},
{i=9,p=6,k="L",n="Icon",cx=300,cy=199.5,w=250,h=167,img="R2"},
{i=10,p=6,k="T",n="Count",cx=450,cy=116.2,w=100,h=52,ts=52,ax="L",t="x2",tstroke={0,0,0,0,2}},
{i=11,p=6,k="B",n="CloseBtn",cx=528,cy=41,w=120,h=60},
{i=12,p=11,k="F",n="OuterLine",cx=60,cy=30,w=120,h=60,stroke={0,0,0,0,2.5,"O"},corner=4},
{i=13,p=11,k="L",n="Glow",img="R3",cx=60,cy=30,w=142,h=82},
{i=14,p=11,k="F",n="Main",cx=60,cy=30,w=120,h=60,grad={rot=90,keys={{0,255,124,131,0},{1,217,0,12,0}}},corner=4},
{i=15,p=11,k="L",n="InnerLine",img="R4",cx=60,cy=30,w=122,h=62},
{i=16,p=11,k="L",n="Shine",img="R5",cx=60,cy=30,w=122,h=62},
{i=17,p=11,k="L",n="Icon",img="R6",cx=60,cy=30,w=50,h=50},
{i=18,p=6,k="B",n="ContentsBtn",cx=96,cy=332,w=120,h=60},
{i=19,p=18,k="F",n="OuterLine",cx=60,cy=30,w=120,h=60,stroke={0,0,0,0,2.5,"O"},corner=4},
{i=20,p=18,k="L",n="Glow",img="R7",cx=60,cy=30,w=142,h=82},
{i=21,p=18,k="F",n="Main",cx=60,cy=30,w=120,h=60,grad={rot=90,keys={{0,124,251,255,0},{1,0,72,255,0}}},corner=4},
{i=22,p=18,k="L",n="InnerLine",img="R8",cx=60,cy=30,w=122,h=62},
{i=23,p=18,k="L",n="Shine",img="R9",cx=60,cy=30,w=122,h=62},
{i=24,p=18,k="T",n="Caption",cx=59.5,cy=9.1,w=70.8,h=17.3,ts=17.3,color={97,97,97,0},t="Contents"},
{i=25,p=18,k="T",n="Label",cx=60,cy=33,w=74,h=34.7,ts=34.7,t="View"},
{i=26,p=6,k="B",n="Use1Btn",cx=232,cy=332,w=120,h=60},
{i=27,p=26,k="F",n="OuterLine",cx=60,cy=30,w=120,h=60,stroke={0,0,0,0,2.5,"O"},corner=4},
{i=28,p=26,k="L",n="Glow",img="R10",cx=60,cy=30,w=142,h=82},
{i=29,p=26,k="F",n="Main",cx=60,cy=30,w=120,h=60,grad={rot=90,keys={{0,133,255,124,0},{1,0,137,2,0}}},corner=4},
{i=30,p=26,k="L",n="InnerLine",img="R11",cx=60,cy=30,w=122,h=62},
{i=31,p=26,k="L",n="Shine",img="R12",cx=60,cy=30,w=122,h=62},
{i=32,p=26,k="T",n="Caption",cx=59.5,cy=9.1,w=30.5,h=17.3,ts=17.3,color={97,97,97,0},t="Use"},
{i=33,p=26,k="T",n="Label",cx=60,cy=33,w=74,h=34.7,ts=34.7,t="x1"},
{i=34,p=6,k="B",n="Use5Btn",cx=368,cy=332,w=120,h=60},
{i=35,p=34,k="F",n="OuterLine",cx=60,cy=30,w=120,h=60,stroke={0,0,0,0,2.5,"O"},corner=4},
{i=36,p=34,k="L",n="Glow",img="R13",cx=60,cy=30,w=142,h=82},
{i=37,p=34,k="F",n="Main",cx=60,cy=30,w=120,h=60,grad={rot=90,keys={{0,133,255,124,0},{1,0,137,2,0}}},corner=4},
{i=38,p=34,k="L",n="InnerLine",img="R14",cx=60,cy=30,w=122,h=62},
{i=39,p=34,k="L",n="Shine",img="R15",cx=60,cy=30,w=122,h=62},
{i=40,p=34,k="T",n="Caption",cx=59.5,cy=9.1,w=30.5,h=17.3,ts=17.3,color={97,97,97,0},t="Use"},
{i=41,p=34,k="T",n="Label",cx=60,cy=33,w=74,h=34.7,ts=34.7,t="x5"},
{i=42,p=6,k="B",n="Use10Btn",cx=504,cy=332,w=120,h=60},
{i=43,p=42,k="F",n="OuterLine",cx=60,cy=30,w=120,h=60,stroke={0,0,0,0,2.5,"O"},corner=4},
{i=44,p=42,k="L",n="Glow",img="R16",cx=60,cy=30,w=142,h=82},
{i=45,p=42,k="F",n="Main",cx=60,cy=30,w=120,h=60,grad={rot=90,keys={{0,133,255,124,0},{1,0,137,2,0}}},corner=4},
{i=46,p=42,k="L",n="InnerLine",img="R17",cx=60,cy=30,w=122,h=62},
{i=47,p=42,k="L",n="Shine",img="R18",cx=60,cy=30,w=122,h=62},
{i=48,p=42,k="T",n="Caption",cx=59.5,cy=9.1,w=30.5,h=17.3,ts=17.3,color={97,97,97,0},t="Use"},
{i=49,p=42,k="T",n="Label",cx=60,cy=33,w=74,h=34.7,ts=34.7,t="x10"},
{i=50,p=0,k="B",n="CloseBtn",cx=1378,cy=178,w=120,h=60},
{i=51,p=50,k="F",n="OuterLine",cx=60,cy=30,w=120,h=60,stroke={0,0,0,0,2.5,"O"},corner=4},
{i=52,p=50,k="L",n="Glow",img="R19",cx=60,cy=30,w=142,h=82},
{i=53,p=50,k="F",n="Main",cx=60,cy=30,w=120,h=60,grad={rot=90,keys={{0,255,124,131,0},{1,217,0,12,0}}},corner=4},
{i=54,p=50,k="L",n="InnerLine",img="R20",cx=60,cy=30,w=122,h=62},
{i=55,p=50,k="L",n="Shine",img="R21",cx=60,cy=30,w=122,h=62},
{i=56,p=50,k="L",n="Icon",img="R22",cx=60,cy=30,w=50,h=50},
{i=57,p=0,k="F",n="SideBar",cx=112.5,cy=844,w=85,h=388},
{i=58,p=57,k="B",n="SideBtn1",cx=42.5,cy=42.5,w=85,h=85,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,3,"O"},corner=74,clip=1},
{i=59,p=58,k="L",n="Icon",cx=43,cy=43,w=70,h=70,img="R23"},
{i=60,p=57,k="B",n="SideBtn2",cx=42.5,cy=143.5,w=85,h=85,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,3,"O"},corner=74,clip=1},
{i=61,p=60,k="L",n="Icon",cx=43,cy=43,w=70,h=70,img="R24"},
{i=62,p=57,k="B",n="SideBtn3",cx=42.5,cy=244.5,w=85,h=85,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,3,"O"},corner=74,clip=1},
{i=63,p=62,k="L",n="Icon",cx=43,cy=43,w=70,h=70,img="R25"},
{i=64,p=57,k="B",n="ProfileBtn",cx=42.5,cy=345.5,w=85,h=85,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,3,"O"},corner=76,clip=1},
{i=65,p=64,k="L",n="Icon",img="R26",cx=42.5,cy=59,w=77,h=86},
{i=66,p=0,k="F",n="Grid",cx=958,cy=407.5,w=696,h=239},
{i=67,p=66,k="F",n="Row1",cx=348,cy=56,w=696,h=112},
{i=68,p=67,k="B",n="Slot1",cx=55.5,cy=56,w=111,h=112},
{i=69,p=68,k="L",n="Card",img="R27",cx=50,cy=62,w=102,h=102},
{i=70,p=68,k="L",n="Icon",cx=50,cy=61.5,w=100,h=67,img="R28"},
{i=71,p=68,k="T",n="ItemName",cx=54.5,cy=95.1,w=93,h=23.1,ts=23.1,ax="L",t="Koi Crate",tstroke={0,0,0,0,2}},
{i=72,p=68,k="T",n="Count",cx=89,cy=12.1,w=48,h=23.1,ts=23.1,ax="R",t="x2",tstroke={0,0,0,0,2}},
{i=73,p=67,k="B",n="Slot2",cx=172.5,cy=56,w=111,h=112},
{i=74,p=73,k="L",n="Card",img="R29",cx=50,cy=62,w=102,h=102},
{i=75,p=73,k="L",n="Icon",cx=50,cy=61.5,w=100,h=67,img="R30"},
{i=76,p=73,k="T",n="ItemName",cx=54.5,cy=95.1,w=93,h=23.1,ts=23.1,ax="L",t="Koi Crate",tstroke={0,0,0,0,2}},
{i=77,p=73,k="T",n="Count",cx=89,cy=12.1,w=48,h=23.1,ts=23.1,ax="R",t="x2",tstroke={0,0,0,0,2}},
{i=78,p=67,k="B",n="Slot3",cx=289.5,cy=56,w=111,h=112},
{i=79,p=78,k="L",n="Card",img="R31",cx=50,cy=62,w=102,h=102},
{i=80,p=78,k="L",n="Icon",cx=50,cy=61.5,w=100,h=67,img="R32"},
{i=81,p=78,k="T",n="ItemName",cx=54.5,cy=95.1,w=93,h=23.1,ts=23.1,ax="L",t="Koi Crate",tstroke={0,0,0,0,2}},
{i=82,p=78,k="T",n="Count",cx=89,cy=12.1,w=48,h=23.1,ts=23.1,ax="R",t="x2",tstroke={0,0,0,0,2}},
{i=83,p=67,k="B",n="Slot4",cx=406.5,cy=56,w=111,h=112},
{i=84,p=83,k="L",n="Card",img="R33",cx=50,cy=62,w=102,h=102},
{i=85,p=83,k="L",n="Icon",cx=50,cy=61.5,w=100,h=67,img="R34"},
{i=86,p=83,k="T",n="ItemName",cx=54.5,cy=95.1,w=93,h=23.1,ts=23.1,ax="L",t="Koi Crate",tstroke={0,0,0,0,2}},
{i=87,p=83,k="T",n="Count",cx=89,cy=12.1,w=48,h=23.1,ts=23.1,ax="R",t="x2",tstroke={0,0,0,0,2}},
{i=88,p=67,k="B",n="Slot5",cx=523.5,cy=56,w=111,h=112},
{i=89,p=88,k="L",n="Card",img="R35",cx=50,cy=62,w=102,h=102},
{i=90,p=88,k="L",n="Icon",cx=50,cy=61.5,w=100,h=67,img="R36"},
{i=91,p=88,k="T",n="ItemName",cx=54.5,cy=95.1,w=93,h=23.1,ts=23.1,ax="L",t="Koi Crate",tstroke={0,0,0,0,2}},
{i=92,p=88,k="T",n="Count",cx=89,cy=12.1,w=48,h=23.1,ts=23.1,ax="R",t="x2",tstroke={0,0,0,0,2}},
{i=93,p=67,k="B",n="Slot6",cx=640.5,cy=56,w=111,h=112},
{i=94,p=93,k="L",n="Card",img="R37",cx=50,cy=62,w=102,h=102},
{i=95,p=93,k="L",n="Icon",cx=50,cy=61.5,w=100,h=67,img="R38"},
{i=96,p=93,k="T",n="ItemName",cx=54.5,cy=95.1,w=93,h=23.1,ts=23.1,ax="L",t="Koi Crate",tstroke={0,0,0,0,2}},
{i=97,p=93,k="T",n="Count",cx=89,cy=12.1,w=48,h=23.1,ts=23.1,ax="R",t="x2",tstroke={0,0,0,0,2}},
{i=98,p=66,k="F",n="Row2",cx=348,cy=183,w=696,h=112},
{i=99,p=98,k="B",n="Slot7",cx=55.5,cy=56,w=111,h=112},
{i=100,p=99,k="L",n="Card",img="R39",cx=50,cy=62,w=102,h=102},
{i=101,p=99,k="L",n="Icon",cx=50,cy=61.5,w=100,h=67,img="R40"},
{i=102,p=99,k="T",n="ItemName",cx=54.5,cy=95.1,w=93,h=23.1,ts=23.1,ax="L",t="Koi Crate",tstroke={0,0,0,0,2}},
{i=103,p=99,k="T",n="Count",cx=89,cy=12.1,w=48,h=23.1,ts=23.1,ax="R",t="x2",tstroke={0,0,0,0,2}},
{i=104,p=98,k="B",n="Slot8",cx=172.5,cy=56,w=111,h=112},
{i=105,p=104,k="L",n="Card",img="R41",cx=50,cy=62,w=102,h=102},
{i=106,p=104,k="L",n="Icon",cx=50,cy=61.5,w=100,h=67,img="R42"},
{i=107,p=104,k="T",n="ItemName",cx=54.5,cy=95.1,w=93,h=23.1,ts=23.1,ax="L",t="Koi Crate",tstroke={0,0,0,0,2}},
{i=108,p=104,k="T",n="Count",cx=89,cy=12.1,w=48,h=23.1,ts=23.1,ax="R",t="x2",tstroke={0,0,0,0,2}},
{i=109,p=98,k="B",n="Slot9",cx=289.5,cy=56,w=111,h=112},
{i=110,p=109,k="L",n="Card",img="R43",cx=50,cy=62,w=102,h=102},
{i=111,p=109,k="L",n="Icon",cx=50,cy=61.5,w=100,h=67,img="R44"},
{i=112,p=109,k="T",n="ItemName",cx=54.5,cy=95.1,w=93,h=23.1,ts=23.1,ax="L",t="Koi Crate",tstroke={0,0,0,0,2}},
{i=113,p=109,k="T",n="Count",cx=89,cy=12.1,w=48,h=23.1,ts=23.1,ax="R",t="x2",tstroke={0,0,0,0,2}},
{i=114,p=98,k="B",n="Slot10",cx=406.5,cy=56,w=111,h=112},
{i=115,p=114,k="L",n="Card",img="R45",cx=50,cy=62,w=102,h=102},
{i=116,p=114,k="L",n="Icon",cx=50,cy=61.5,w=100,h=67,img="R46"},
{i=117,p=114,k="T",n="ItemName",cx=54.5,cy=95.1,w=93,h=23.1,ts=23.1,ax="L",t="Koi Crate",tstroke={0,0,0,0,2}},
{i=118,p=114,k="T",n="Count",cx=89,cy=12.1,w=48,h=23.1,ts=23.1,ax="R",t="x2",tstroke={0,0,0,0,2}},
{i=119,p=98,k="B",n="Slot11",cx=523.5,cy=56,w=111,h=112},
{i=120,p=119,k="L",n="Card",img="R47",cx=50,cy=62,w=102,h=102},
{i=121,p=119,k="L",n="Icon",cx=50,cy=61.5,w=100,h=67,img="R48"},
{i=122,p=119,k="T",n="ItemName",cx=54.5,cy=95.1,w=93,h=23.1,ts=23.1,ax="L",t="Koi Crate",tstroke={0,0,0,0,2}},
{i=123,p=119,k="T",n="Count",cx=89,cy=12.1,w=48,h=23.1,ts=23.1,ax="R",t="x2",tstroke={0,0,0,0,2}},
{i=124,p=98,k="B",n="Slot12",cx=640.5,cy=56,w=111,h=112},
{i=125,p=124,k="L",n="Card",img="R49",cx=50,cy=62,w=102,h=102},
{i=126,p=124,k="L",n="Icon",cx=50,cy=61.5,w=100,h=67,img="R50"},
{i=127,p=124,k="T",n="ItemName",cx=54.5,cy=95.1,w=93,h=23.1,ts=23.1,ax="L",t="Koi Crate",tstroke={0,0,0,0,2}},
{i=128,p=124,k="T",n="Count",cx=89,cy=12.1,w=48,h=23.1,ts=23.1,ax="R",t="x2",tstroke={0,0,0,0,2}},
{i=129,p=0,k="F",n="OddsCard",cx=1563,cy=839,w=600,h=400},
{i=130,p=129,k="F",n="Plate",cx=300,cy=200,w=600,h=400,bg={0,0,0,0.1},corner=20},
{i=131,p=129,k="T",n="Title",cx=261.8,cy=30.3,w=473.6,h=57.8,ts=57.8,ax="L",t="Your Odds"},
{i=132,p=129,k="B",n="CloseBtn",cx=528,cy=41,w=120,h=60},
{i=133,p=132,k="F",n="OuterLine",cx=60,cy=30,w=120,h=60,stroke={0,0,0,0,2.5,"O"},corner=4},
{i=134,p=132,k="L",n="Glow",img="R51",cx=60,cy=30,w=142,h=82},
{i=135,p=132,k="F",n="Main",cx=60,cy=30,w=120,h=60,grad={rot=90,keys={{0,255,124,131,0},{1,217,0,12,0}}},corner=4},
{i=136,p=132,k="L",n="InnerLine",img="R52",cx=60,cy=30,w=122,h=62},
{i=137,p=132,k="L",n="Shine",img="R53",cx=60,cy=30,w=122,h=62},
{i=138,p=132,k="L",n="Icon",img="R54",cx=60,cy=30,w=50,h=50},
{i=139,p=129,k="F",n="List",cx=306.5,cy=234.5,w=563,h=303},
{i=140,p=139,k="F",n="Row1",cx=269,cy=27.5,w=538,h=55},
{i=141,p=140,k="F",n="Plate",cx=269,cy=27.5,w=538,h=55,grad={rot=180,keys={{0,74,74,74,0},{1,176,176,176,1}}},corner=5},
{i=142,p=140,k="F",n="Thumb",cx=58,cy=27.5,w=80,h=43},
{i=143,p=142,k="F",n="Back",cx=40,cy=21.5,w=80,h=43},
{i=144,p=143,k="F",n="OuterLine",cx=40,cy=21.5,w=80,h=43,stroke={0,0,0,0,2.5,"O"},corner=4},
{i=145,p=143,k="L",n="Glow",img="R55",cx=40,cy=21.5,w=102,h=65},
{i=146,p=143,k="F",n="Main",cx=40,cy=21.5,w=80,h=43,grad={rot=90,keys={{0,124,251,255,0},{1,0,72,255,0}}},corner=4},
{i=147,p=143,k="L",n="InnerLine",img="R56",cx=40,cy=21.5,w=82,h=45},
{i=148,p=143,k="L",n="Shine",img="R57",cx=40,cy=21.5,w=82,h=45},
{i=149,p=142,k="L",n="Icon",cx=41.2,cy=21.4,w=54.9,h=36.6,img="R58"},
{i=150,p=140,k="F",n="Info",cx=324.5,cy=30.5,w=421,h=49},
{i=151,p=150,k="L",n="Highlight",img="R59",cx=33,cy=11.5,w=98,h=39},
{i=152,p=150,k="T",n="WeaponName",cx=100,cy=12.1,w=200,h=23.1,ts=23.1,ax="L",grad={rot=0,keys={{0,110,255,243,0},{0.01,110,255,243,0},{0.5,0,149,255,0},{1,110,255,243,0}}},t="AK - 47",tstroke={0,0,0,0,2}},
{i=153,p=150,k="T",n="Description",cx=150,cy=37.1,w=300,h=23.1,ts=23.1,ax="L",color={159,159,159,0},t="Rare Skin for this weapon"},
{i=154,p=150,k="T",n="Chance",cx=373,cy=21,w=100,h=40.4,ts=40.4,ax="R",t="2.67%"},
{i=155,p=139,k="F",n="Row2",cx=269,cy=89.5,w=538,h=55},
{i=156,p=155,k="F",n="Plate",cx=269,cy=27.5,w=538,h=55,grad={rot=180,keys={{0,74,74,74,0},{1,176,176,176,1}}},corner=5},
{i=157,p=155,k="F",n="Thumb",cx=58,cy=27.5,w=80,h=43},
{i=158,p=157,k="F",n="Back",cx=40,cy=21.5,w=80,h=43},
{i=159,p=158,k="F",n="OuterLine",cx=40,cy=21.5,w=80,h=43,stroke={0,0,0,0,2.5,"O"},corner=4},
{i=160,p=158,k="L",n="Glow",img="R60",cx=40,cy=21.5,w=102,h=65},
{i=161,p=158,k="F",n="Main",cx=40,cy=21.5,w=80,h=43,grad={rot=90,keys={{0,124,251,255,0},{1,0,72,255,0}}},corner=4},
{i=162,p=158,k="L",n="InnerLine",img="R61",cx=40,cy=21.5,w=82,h=45},
{i=163,p=158,k="L",n="Shine",img="R62",cx=40,cy=21.5,w=82,h=45},
{i=164,p=157,k="L",n="Icon",cx=41.2,cy=21.4,w=54.9,h=36.6,img="R63"},
{i=165,p=155,k="F",n="Info",cx=324.5,cy=30.5,w=421,h=49},
{i=166,p=165,k="L",n="Highlight",img="R64",cx=33,cy=11.5,w=98,h=39},
{i=167,p=165,k="T",n="WeaponName",cx=100,cy=12.1,w=200,h=23.1,ts=23.1,ax="L",grad={rot=0,keys={{0,110,255,243,0},{0.01,110,255,243,0},{0.5,0,149,255,0},{1,110,255,243,0}}},t="AK - 47",tstroke={0,0,0,0,2}},
{i=168,p=165,k="T",n="Description",cx=150,cy=37.1,w=300,h=23.1,ts=23.1,ax="L",color={159,159,159,0},t="Rare Skin for this weapon"},
{i=169,p=165,k="T",n="Chance",cx=373,cy=21,w=100,h=40.4,ts=40.4,ax="R",t="2.67%"},
{i=170,p=139,k="F",n="Row3",cx=269,cy=151.5,w=538,h=55},
{i=171,p=170,k="F",n="Plate",cx=269,cy=27.5,w=538,h=55,grad={rot=180,keys={{0,74,74,74,0},{1,176,176,176,1}}},corner=5},
{i=172,p=170,k="F",n="Thumb",cx=58,cy=27.5,w=80,h=43},
{i=173,p=172,k="F",n="Back",cx=40,cy=21.5,w=80,h=43},
{i=174,p=173,k="F",n="OuterLine",cx=40,cy=21.5,w=80,h=43,stroke={0,0,0,0,2.5,"O"},corner=4},
{i=175,p=173,k="L",n="Glow",img="R65",cx=40,cy=21.5,w=102,h=65},
{i=176,p=173,k="F",n="Main",cx=40,cy=21.5,w=80,h=43,grad={rot=90,keys={{0,124,251,255,0},{1,0,72,255,0}}},corner=4},
{i=177,p=173,k="L",n="InnerLine",img="R66",cx=40,cy=21.5,w=82,h=45},
{i=178,p=173,k="L",n="Shine",img="R67",cx=40,cy=21.5,w=82,h=45},
{i=179,p=172,k="L",n="Icon",cx=41.2,cy=21.4,w=54.9,h=36.6,img="R68"},
{i=180,p=170,k="F",n="Info",cx=324.5,cy=30.5,w=421,h=49},
{i=181,p=180,k="L",n="Highlight",img="R69",cx=33,cy=11.5,w=98,h=39},
{i=182,p=180,k="T",n="WeaponName",cx=100,cy=12.1,w=200,h=23.1,ts=23.1,ax="L",grad={rot=0,keys={{0,110,255,243,0},{0.01,110,255,243,0},{0.5,0,149,255,0},{1,110,255,243,0}}},t="AK - 47",tstroke={0,0,0,0,2}},
{i=183,p=180,k="T",n="Description",cx=150,cy=37.1,w=300,h=23.1,ts=23.1,ax="L",color={159,159,159,0},t="Rare Skin for this weapon"},
{i=184,p=180,k="T",n="Chance",cx=373,cy=21,w=100,h=40.4,ts=40.4,ax="R",t="2.67%"},
{i=185,p=139,k="F",n="Row4",cx=269,cy=213.5,w=538,h=55},
{i=186,p=185,k="F",n="Plate",cx=269,cy=27.5,w=538,h=55,grad={rot=180,keys={{0,74,74,74,0},{1,176,176,176,1}}},corner=5},
{i=187,p=185,k="F",n="Thumb",cx=58,cy=27.5,w=80,h=43},
{i=188,p=187,k="F",n="Back",cx=40,cy=21.5,w=80,h=43},
{i=189,p=188,k="F",n="OuterLine",cx=40,cy=21.5,w=80,h=43,stroke={0,0,0,0,2.5,"O"},corner=4},
{i=190,p=188,k="L",n="Glow",img="R70",cx=40,cy=21.5,w=102,h=65},
{i=191,p=188,k="F",n="Main",cx=40,cy=21.5,w=80,h=43,grad={rot=90,keys={{0,124,251,255,0},{1,0,72,255,0}}},corner=4},
{i=192,p=188,k="L",n="InnerLine",img="R71",cx=40,cy=21.5,w=82,h=45},
{i=193,p=188,k="L",n="Shine",img="R72",cx=40,cy=21.5,w=82,h=45},
{i=194,p=187,k="L",n="Icon",cx=41.2,cy=21.4,w=54.9,h=36.6,img="R73"},
{i=195,p=185,k="F",n="Info",cx=324.5,cy=30.5,w=421,h=49},
{i=196,p=195,k="L",n="Highlight",img="R74",cx=33,cy=11.5,w=98,h=39},
{i=197,p=195,k="T",n="WeaponName",cx=100,cy=12.1,w=200,h=23.1,ts=23.1,ax="L",grad={rot=0,keys={{0,110,255,243,0},{0.01,110,255,243,0},{0.5,0,149,255,0},{1,110,255,243,0}}},t="AK - 47",tstroke={0,0,0,0,2}},
{i=198,p=195,k="T",n="Description",cx=150,cy=37.1,w=300,h=23.1,ts=23.1,ax="L",color={159,159,159,0},t="Rare Skin for this weapon"},
{i=199,p=195,k="T",n="Chance",cx=373,cy=21,w=100,h=40.4,ts=40.4,ax="R",t="2.67%"},
{i=200,p=139,k="F",n="Row5",cx=269,cy=275.5,w=538,h=55},
{i=201,p=200,k="F",n="Plate",cx=269,cy=27.5,w=538,h=55,grad={rot=180,keys={{0,74,74,74,0},{1,176,176,176,1}}},corner=5},
{i=202,p=200,k="F",n="Thumb",cx=58,cy=27.5,w=80,h=43},
{i=203,p=202,k="F",n="Back",cx=40,cy=21.5,w=80,h=43},
{i=204,p=203,k="F",n="OuterLine",cx=40,cy=21.5,w=80,h=43,stroke={0,0,0,0,2.5,"O"},corner=4},
{i=205,p=203,k="L",n="Glow",img="R75",cx=40,cy=21.5,w=102,h=65},
{i=206,p=203,k="F",n="Main",cx=40,cy=21.5,w=80,h=43,grad={rot=90,keys={{0,124,251,255,0},{1,0,72,255,0}}},corner=4},
{i=207,p=203,k="L",n="InnerLine",img="R76",cx=40,cy=21.5,w=82,h=45},
{i=208,p=203,k="L",n="Shine",img="R77",cx=40,cy=21.5,w=82,h=45},
{i=209,p=202,k="L",n="Icon",cx=41.2,cy=21.4,w=54.9,h=36.6,img="R78"},
{i=210,p=200,k="F",n="Info",cx=324.5,cy=30.5,w=421,h=49},
{i=211,p=210,k="L",n="Highlight",img="R79",cx=33,cy=11.5,w=98,h=39},
{i=212,p=210,k="T",n="WeaponName",cx=100,cy=12.1,w=200,h=23.1,ts=23.1,ax="L",grad={rot=0,keys={{0,110,255,243,0},{0.01,110,255,243,0},{0.5,0,149,255,0},{1,110,255,243,0}}},t="AK - 47",tstroke={0,0,0,0,2}},
{i=213,p=210,k="T",n="Description",cx=150,cy=37.1,w=300,h=23.1,ts=23.1,ax="L",color={159,159,159,0},t="Rare Skin for this weapon"},
{i=214,p=210,k="T",n="Chance",cx=373,cy=21,w=100,h=40.4,ts=40.4,ax="R",t="2.67%"},
{i=215,p=139,k="F",n="ScrollBar",cx=555.5,cy=59,w=15,h=106,bg={255,255,255,0},corner=10}
}
local ASSETS = {R1="rbxassetid://90150929715405",R2="rbxassetid://84947905280829",R3="rbxassetid://117737696585750",R4="rbxassetid://98292212274517",R5="rbxassetid://130620987260314",R6="rbxassetid://135398451642091",R7="rbxassetid://122026429802342",R8="rbxassetid://85922957455515",R9="rbxassetid://128082005652414",R10="rbxassetid://88889632781673",R11="rbxassetid://131126443926150",R12="rbxassetid://102808344424804",R13="rbxassetid://88889632781673",R14="rbxassetid://131126443926150",R15="rbxassetid://102808344424804",R16="rbxassetid://88889632781673",R17="rbxassetid://131126443926150",R18="rbxassetid://102808344424804",R19="rbxassetid://117737696585750",R20="rbxassetid://98292212274517",R21="rbxassetid://130620987260314",R22="rbxassetid://135398451642091",R23="rbxassetid://112082668819440",R24="rbxassetid://112082668819440",R25="rbxassetid://112082668819440",R26="rbxassetid://92063369713669",R27="rbxassetid://131926911594769",R28="rbxassetid://84947905280829",R29="rbxassetid://131926911594769",R30="rbxassetid://84947905280829",R31="rbxassetid://131926911594769",R32="rbxassetid://84947905280829",R33="rbxassetid://131926911594769",R34="rbxassetid://84947905280829",R35="rbxassetid://131926911594769",R36="rbxassetid://84947905280829",R37="rbxassetid://131926911594769",R38="rbxassetid://84947905280829",R39="rbxassetid://131926911594769",R40="rbxassetid://84947905280829",R41="rbxassetid://131926911594769",R42="rbxassetid://84947905280829",R43="rbxassetid://131926911594769",R44="rbxassetid://84947905280829",R45="rbxassetid://131926911594769",R46="rbxassetid://84947905280829",R47="rbxassetid://131926911594769",R48="rbxassetid://84947905280829",R49="rbxassetid://131926911594769",R50="rbxassetid://84947905280829",R51="rbxassetid://117737696585750",R52="rbxassetid://98292212274517",R53="rbxassetid://130620987260314",R54="rbxassetid://135398451642091",R55="rbxassetid://138337591847125",R56="rbxassetid://95761662137773",R57="rbxassetid://122403200466898",R58="rbxassetid://84947905280829",R59="rbxassetid://123713155504696",R60="rbxassetid://138337591847125",R61="rbxassetid://95761662137773",R62="rbxassetid://122403200466898",R63="rbxassetid://84947905280829",R64="rbxassetid://123713155504696",R65="rbxassetid://138337591847125",R66="rbxassetid://95761662137773",R67="rbxassetid://122403200466898",R68="rbxassetid://84947905280829",R69="rbxassetid://123713155504696",R70="rbxassetid://138337591847125",R71="rbxassetid://95761662137773",R72="rbxassetid://122403200466898",R73="rbxassetid://84947905280829",R74="rbxassetid://123713155504696",R75="rbxassetid://138337591847125",R76="rbxassetid://95761662137773",R77="rbxassetid://122403200466898",R78="rbxassetid://84947905280829",R79="rbxassetid://123713155504696"}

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
