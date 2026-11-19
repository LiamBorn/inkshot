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
local META = {Screen="AdminDashboardScreen_Import",Folder="Drafts",Center=true,Board=true,TextFrames=true,Insets="DeviceSafeInsets",Figma="852:146 AdminPanel v2"}
local PLAN = {
{i=1,p=0,k="F",n="Rail",cx=455,cy=390.5,w=100,h=607},
{i=2,p=1,k="F",n="TabPlates",cx=50,cy=188,w=100,h=376},
{i=3,p=2,k="F",n="Plate1",cx=50,cy=34,w=100,h=68,bg={0,0,0,0.2},corner=10},
{i=4,p=2,k="F",n="Plate2",cx=50,cy=111,w=100,h=68,bg={0,0,0,0.2},corner=10},
{i=5,p=2,k="F",n="Plate3",cx=50,cy=188,w=100,h=68,bg={0,0,0,0.2},corner=10},
{i=6,p=2,k="F",n="Plate4",cx=50,cy=265,w=100,h=68,bg={0,0,0,0.2},corner=10},
{i=7,p=2,k="F",n="Plate5",cx=50,cy=342,w=100,h=68,bg={0,0,0,0.2},corner=10},
{i=8,p=1,k="F",n="Highlight",cx=50,cy=34,w=100,h=68,bg={255,255,255,0},corner=10},
{i=9,p=1,k="F",n="Tabs",cx=50,cy=188,w=100,h=376},
{i=10,p=9,k="B",n="TabPowersBtn",cx=50,cy=34,w=100,h=68},
{i=11,p=10,k="L",n="Icon",tint={0,0,0},img="R1",cx=50,cy=24,w=30,h=30},
{i=12,p=10,k="T",n="Label",cx=50,cy=51.1,w=110,h=17.3,ts=17.3,color={0,0,0,0},t="Powers"},
{i=13,p=9,k="B",n="TabPlayersBtn",cx=50,cy=111,w=100,h=68},
{i=14,p=13,k="L",n="Icon",tint={255,255,255},img="R2",cx=50,cy=24,w=30,h=30},
{i=15,p=13,k="T",n="Label",cx=50,cy=51.1,w=110,h=17.3,ts=17.3,t="Players"},
{i=16,p=9,k="B",n="TabMatchBtn",cx=50,cy=188,w=100,h=68},
{i=17,p=16,k="L",n="Icon",tint={255,255,255},img="R3",cx=50,cy=24,w=30,h=30},
{i=18,p=16,k="T",n="Label",cx=50,cy=51.1,w=110,h=17.3,ts=17.3,t="Match"},
{i=19,p=9,k="B",n="TabDataBtn",cx=50,cy=265,w=100,h=68},
{i=20,p=19,k="L",n="Icon",tint={255,255,255},img="R4",cx=50,cy=24,w=30,h=30},
{i=21,p=19,k="T",n="Label",cx=50,cy=51.1,w=110,h=17.3,ts=17.3,t="Data"},
{i=22,p=9,k="B",n="TabModerationBtn",cx=50,cy=342,w=100,h=68},
{i=23,p=22,k="L",n="Icon",tint={255,255,255},img="R5",cx=50,cy=24,w=30,h=30},
{i=24,p=22,k="T",n="Label",cx=50,cy=49.9,w=110,h=15,ts=15,t="Moderation"},
{i=25,p=1,k="B",n="CloseBtn",cx=50,cy=573,w=100,h=68},
{i=26,p=25,k="F",n="Plate",cx=50,cy=34,w=100,h=68,bg={0,0,0,0.2},corner=10},
{i=27,p=25,k="F",n="Keycap",cx=50,cy=23,w=28,h=28,bg={255,255,255,0},corner=6,shadows={{0,3,0,0,141,147,166,0,0}}},
{i=28,p=27,k="T",n="Key",cx=14,cy=14.9,w=33.7,h=20.8,ts=20.8,color={21,21,31,0},t="]"},
{i=29,p=25,k="T",n="Label",cx=50,cy=52.1,w=110,h=17.3,ts=17.3,t="Close"},
{i=30,p=0,k="F",n="Grid",cx=965,cy=390.5,w=892,h=607},
{i=31,p=30,k="F",n="RowL1",cx=214,cy=34,w=428,h=68},
{i=32,p=31,k="F",n="Plate",cx=214,cy=34,w=428,h=68,bg={0,0,0,0.2},corner=10},
{i=33,p=31,k="T",n="Title",cx=163,cy=16.3,w=290,h=31.2,ts=31.2,ax="L",t="Infinite Ink"},
{i=34,p=31,k="T",n="Sub",cx=163,cy=34.3,w=290,h=19.6,ts=19.6,ax="L",color={154,154,154,0},t="No need for recharging"},
{i=35,p=31,k="B",n="Switch",cx=358.5,cy=34,w=85,h=40,bg={255,255,255,0},corner=5},
{i=36,p=35,k="F",n="Off",cx=23,cy=20,w=30,h=30,bg={255,0,14,0},corner=5},
{i=37,p=35,k="F",n="On",cx=64,cy=20,w=30,h=30,bg={68,255,0,0.75},corner=5},
{i=38,p=30,k="F",n="RowL2",cx=214,cy=111,w=428,h=68},
{i=39,p=38,k="F",n="Plate",cx=214,cy=34,w=428,h=68,bg={0,0,0,0.2},corner=10},
{i=40,p=38,k="T",n="Title",cx=209.95,cy=16.3,w=384,h=31.2,ts=31.2,ax="L",t="Movement Speed"},
{i=41,p=38,k="T",n="Sub",cx=210.05,cy=34.3,w=384,h=19.6,ts=19.6,ax="L",color={154,154,154,0},t="Lets see how fast you can go"},
{i=42,p=38,k="F",n="Slider",cx=203.5,cy=56,w=371,h=18},
{i=43,p=42,k="F",n="Track",cx=163,cy=9.5,w=326,h=7,bg={0,0,0,0},stroke={0,0,0,0,1.5,"C"},corner=11},
{i=44,p=42,k="F",n="Fill",cx=32.6,cy=9.5,w=65.2,h=7,grad={rot=0,keys={{0,218,250,25,0},{1,106,241,5,0}}},stroke={255,255,255,0,1.5,"C"},corner=11},
{i=45,p=42,k="F",n="Knob",cx=65.2,cy=10,w=7,h=14,bg={255,255,255,0},stroke={0,0,0,0,1,"C"},corner=10},
{i=46,p=42,k="T",n="Value",cx=366.05,cy=9.1,w=60,h=17.3,ts=17.3,ax="L",t="1.00x"},
{i=47,p=30,k="F",n="RowL3",cx=214,cy=188,w=428,h=68},
{i=48,p=47,k="F",n="Plate",cx=214,cy=34,w=428,h=68,bg={0,0,0,0.2},corner=10},
{i=49,p=47,k="T",n="Title",cx=163,cy=16.3,w=290,h=31.2,ts=31.2,ax="L",t="Invincibility"},
{i=50,p=47,k="T",n="Sub",cx=162.95,cy=34.3,w=290,h=19.6,ts=19.6,ax="L",color={154,154,154,0},t="Whats the point in dying"},
{i=51,p=47,k="B",n="Switch",cx=358.5,cy=34,w=85,h=40,bg={255,255,255,0},corner=5},
{i=52,p=51,k="F",n="Off",cx=23,cy=20,w=30,h=30,bg={255,0,14,0},corner=5},
{i=53,p=51,k="F",n="On",cx=64,cy=20,w=30,h=30,bg={68,255,0,0.75},corner=5},
{i=54,p=30,k="F",n="RowL4",cx=214,cy=265,w=428,h=68},
{i=55,p=54,k="F",n="Plate",cx=214,cy=34,w=428,h=68,bg={0,0,0,0.2},corner=10},
{i=56,p=54,k="T",n="Title",cx=163,cy=16.3,w=290,h=31.2,ts=31.2,ax="L",t="Fly"},
{i=57,p=54,k="T",n="Sub",cx=162.95,cy=34.3,w=290,h=19.6,ts=19.6,ax="L",color={154,154,154,0},t="Space up, Ctrl down"},
{i=58,p=54,k="B",n="Switch",cx=358.5,cy=34,w=85,h=40,bg={255,255,255,0},corner=5},
{i=59,p=58,k="F",n="Off",cx=23,cy=20,w=30,h=30,bg={255,0,14,0},corner=5},
{i=60,p=58,k="F",n="On",cx=64,cy=20,w=30,h=30,bg={68,255,0,0.75},corner=5},
{i=61,p=30,k="F",n="RowL5",cx=214,cy=342,w=428,h=68},
{i=62,p=61,k="F",n="Plate",cx=214,cy=34,w=428,h=68,bg={0,0,0,0.2},corner=10},
{i=63,p=61,k="T",n="Title",cx=210,cy=16.3,w=384,h=31.2,ts=31.2,ax="L",t="Super Jump"},
{i=64,p=61,k="T",n="Sub",cx=210,cy=34.3,w=384,h=19.6,ts=19.6,ax="L",color={154,154,154,0},t="Bounce over everything"},
{i=65,p=61,k="F",n="Slider",cx=203.5,cy=56,w=371,h=18},
{i=66,p=65,k="F",n="Track",cx=163,cy=9.5,w=326,h=7,bg={0,0,0,0},stroke={0,0,0,0,1.5,"C"},corner=11},
{i=67,p=65,k="F",n="Fill",cx=3.5,cy=9.5,w=7,h=7,grad={rot=0,keys={{0,218,250,25,0},{1,106,241,5,0}}},stroke={255,255,255,0,1.5,"C"},corner=11},
{i=68,p=65,k="F",n="Knob",cx=7,cy=10,w=7,h=14,bg={255,255,255,0},stroke={0,0,0,0,1,"C"},corner=10},
{i=69,p=65,k="T",n="Value",cx=366.05,cy=9.1,w=60,h=17.3,ts=17.3,ax="L",t="1.00x"},
{i=70,p=30,k="F",n="RowL6",cx=214,cy=419,w=428,h=68},
{i=71,p=70,k="F",n="Plate",cx=214,cy=34,w=428,h=68,bg={0,0,0,0.2},corner=10},
{i=72,p=70,k="T",n="Title",cx=210.05,cy=16.3,w=384,h=31.2,ts=31.2,ax="L",t="Rapid Fire"},
{i=73,p=70,k="T",n="Sub",cx=209.95,cy=34.3,w=384,h=19.6,ts=19.6,ax="L",color={154,154,154,0},t="More ink, more often"},
{i=74,p=70,k="F",n="Slider",cx=203.5,cy=56,w=371,h=18},
{i=75,p=74,k="F",n="Track",cx=163,cy=9.5,w=326,h=7,bg={0,0,0,0},stroke={0,0,0,0,1.5,"C"},corner=11},
{i=76,p=74,k="F",n="Fill",cx=3.5,cy=9.5,w=7,h=7,grad={rot=0,keys={{0,218,250,25,0},{1,106,241,5,0}}},stroke={255,255,255,0,1.5,"C"},corner=11},
{i=77,p=74,k="F",n="Knob",cx=7,cy=10,w=7,h=14,bg={255,255,255,0},stroke={0,0,0,0,1,"C"},corner=10},
{i=78,p=74,k="T",n="Value",cx=366.05,cy=9.1,w=60,h=17.3,ts=17.3,ax="L",t="1.00x"},
{i=79,p=30,k="F",n="RowL7",cx=214,cy=496,w=428,h=68},
{i=80,p=79,k="F",n="Plate",cx=214,cy=34,w=428,h=68,bg={0,0,0,0.2},corner=10},
{i=81,p=79,k="T",n="Title",cx=163,cy=16.3,w=290,h=31.2,ts=31.2,ax="L",t="One-Shot Splats"},
{i=82,p=79,k="T",n="Sub",cx=163,cy=34.3,w=290,h=19.6,ts=19.6,ax="L",color={154,154,154,0},t="Every hit is a splat"},
{i=83,p=79,k="B",n="Switch",cx=358.5,cy=34,w=85,h=40,bg={255,255,255,0},corner=5},
{i=84,p=83,k="F",n="Off",cx=23,cy=20,w=30,h=30,bg={255,0,14,0},corner=5},
{i=85,p=83,k="F",n="On",cx=64,cy=20,w=30,h=30,bg={68,255,0,0.75},corner=5},
{i=86,p=30,k="F",n="RowL8",cx=214,cy=573,w=428,h=68},
{i=87,p=86,k="F",n="Plate",cx=214,cy=34,w=428,h=68,bg={0,0,0,0.2},corner=10},
{i=88,p=86,k="T",n="Title",cx=162.95,cy=16.3,w=290,h=31.2,ts=31.2,ax="L",t="Instant Respawn"},
{i=89,p=86,k="T",n="Sub",cx=162.95,cy=34.3,w=290,h=19.6,ts=19.6,ax="L",color={154,154,154,0},t="Skip the wait after a splat"},
{i=90,p=86,k="B",n="Switch",cx=358.5,cy=34,w=85,h=40,bg={255,255,255,0},corner=5},
{i=91,p=90,k="F",n="Off",cx=23,cy=20,w=30,h=30,bg={255,0,14,0},corner=5},
{i=92,p=90,k="F",n="On",cx=64,cy=20,w=30,h=30,bg={68,255,0,0.75},corner=5},
{i=93,p=30,k="F",n="RowR1",cx=678,cy=34,w=428,h=68},
{i=94,p=93,k="F",n="Plate",cx=214,cy=34,w=428,h=68,bg={0,0,0,0.2},corner=10},
{i=95,p=93,k="T",n="Title",cx=163,cy=16.3,w=290,h=31.2,ts=31.2,ax="L",t="Explosives?"},
{i=96,p=93,k="T",n="Sub",cx=163.05,cy=34.3,w=290,h=19.6,ts=19.6,ax="L",color={154,154,154,0},t="Time to explode a few people"},
{i=97,p=93,k="B",n="Switch",cx=358.5,cy=34,w=85,h=40,bg={255,255,255,0},corner=5},
{i=98,p=97,k="F",n="Off",cx=23,cy=20,w=30,h=30,bg={255,0,14,0},corner=5},
{i=99,p=97,k="F",n="On",cx=64,cy=20,w=30,h=30,bg={68,255,0,0.75},corner=5},
{i=100,p=30,k="F",n="RowR2",cx=678,cy=111,w=428,h=68},
{i=101,p=100,k="F",n="Plate",cx=214,cy=34,w=428,h=68,bg={0,0,0,0.2},corner=10},
{i=102,p=100,k="T",n="Title",cx=163.05,cy=16.3,w=290,h=31.2,ts=31.2,ax="L",t="Auto Aim"},
{i=103,p=100,k="T",n="Sub",cx=163,cy=34.3,w=290,h=19.6,ts=19.6,ax="L",color={154,154,154,0},t="Whats the point in aiming at people"},
{i=104,p=100,k="B",n="Switch",cx=358.5,cy=34,w=85,h=40,bg={255,255,255,0},corner=5},
{i=105,p=104,k="F",n="Off",cx=23,cy=20,w=30,h=30,bg={255,0,14,0},corner=5},
{i=106,p=104,k="F",n="On",cx=64,cy=20,w=30,h=30,bg={68,255,0,0.75},corner=5},
{i=107,p=30,k="F",n="RowR3",cx=678,cy=188,w=428,h=68},
{i=108,p=107,k="F",n="Plate",cx=214,cy=34,w=428,h=68,bg={0,0,0,0.2},corner=10},
{i=109,p=107,k="T",n="Title",cx=137.5,cy=16.3,w=239,h=31.2,ts=31.2,ax="L",t="Equip Weapon"},
{i=110,p=107,k="T",n="Sub",cx=137.45,cy=34.3,w=239,h=19.6,ts=19.6,ax="L",color={154,154,154,0},t="Pick a weapon, any weapon ;)"},
{i=111,p=107,k="B",n="Dropdown",cx=333,cy=34,w=136,h=40,bg={255,255,255,0},corner=5},
{i=112,p=111,k="T",n="Label",cx=58,cy=20.1,w=104,h=17.3,ts=17.3,ax="L",color={0,0,0,0},t="My Loadout"},
{i=113,p=111,k="L",n="Arrow",tint={0,0,0},img="R6",cx=122.5,cy=20.5,w=17,h=17},
{i=114,p=30,k="F",n="RowR4",cx=678,cy=265,w=428,h=68},
{i=115,p=114,k="F",n="Plate",cx=214,cy=34,w=428,h=68,bg={0,0,0,0.2},corner=10},
{i=116,p=114,k="T",n="Title",cx=163.05,cy=16.3,w=290,h=31.2,ts=31.2,ax="L",t="Infinite Special"},
{i=117,p=114,k="T",n="Sub",cx=163,cy=34.3,w=290,h=19.6,ts=19.6,ax="L",color={154,154,154,0},t="Special ready, every time"},
{i=118,p=114,k="B",n="Switch",cx=358.5,cy=34,w=85,h=40,bg={255,255,255,0},corner=5},
{i=119,p=118,k="F",n="Off",cx=23,cy=20,w=30,h=30,bg={255,0,14,0},corner=5},
{i=120,p=118,k="F",n="On",cx=64,cy=20,w=30,h=30,bg={68,255,0,0.75},corner=5},
{i=121,p=30,k="F",n="RowR5",cx=678,cy=342,w=428,h=68},
{i=122,p=121,k="F",n="Plate",cx=214,cy=34,w=428,h=68,bg={0,0,0,0.2},corner=10},
{i=123,p=121,k="T",n="Title",cx=163,cy=16.3,w=290,h=31.2,ts=31.2,ax="L",t="Big Ink"},
{i=124,p=121,k="T",n="Sub",cx=162.95,cy=34.3,w=290,h=19.6,ts=19.6,ax="L",color={154,154,154,0},t="Twice the splat, twice the turf"},
{i=125,p=121,k="B",n="Switch",cx=358.5,cy=34,w=85,h=40,bg={255,255,255,0},corner=5},
{i=126,p=125,k="F",n="Off",cx=23,cy=20,w=30,h=30,bg={255,0,14,0},corner=5},
{i=127,p=125,k="F",n="On",cx=64,cy=20,w=30,h=30,bg={68,255,0,0.75},corner=5},
{i=128,p=30,k="F",n="RowR6",cx=678,cy=419,w=428,h=68},
{i=129,p=128,k="F",n="Plate",cx=214,cy=34,w=428,h=68,bg={0,0,0,0.2},corner=10},
{i=130,p=128,k="T",n="Title",cx=137.55,cy=16.3,w=239,h=31.2,ts=31.2,ax="L",t="Name Tags"},
{i=131,p=128,k="T",n="Sub",cx=137.45,cy=34.3,w=239,h=19.6,ts=19.6,ax="L",color={154,154,154,0},t="See names through walls"},
{i=132,p=128,k="B",n="Dropdown",cx=333,cy=34,w=136,h=40,bg={255,255,255,0},corner=5},
{i=133,p=132,k="T",n="Label",cx=58,cy=20.1,w=104,h=17.3,ts=17.3,ax="L",color={0,0,0,0},t="Off"},
{i=134,p=132,k="L",n="Arrow",tint={0,0,0},img="R7",cx=122.5,cy=20.5,w=17,h=17},
{i=135,p=30,k="F",n="RowR7",cx=678,cy=496,w=428,h=68},
{i=136,p=135,k="F",n="Plate",cx=214,cy=34,w=428,h=68,bg={0,0,0,0.2},corner=10},
{i=137,p=135,k="T",n="Title",cx=137.5,cy=16.3,w=239,h=31.2,ts=31.2,ax="L",t="Spectate"},
{i=138,p=135,k="T",n="Sub",cx=137.55,cy=34.3,w=239,h=19.6,ts=19.6,ax="L",color={154,154,154,0},t="Watch anyone, from anywhere"},
{i=139,p=135,k="B",n="Dropdown",cx=333,cy=34,w=136,h=40,bg={255,255,255,0},corner=5},
{i=140,p=139,k="T",n="Label",cx=58,cy=20.1,w=104,h=17.3,ts=17.3,ax="L",color={0,0,0,0},t="Off"},
{i=141,p=139,k="L",n="Arrow",tint={0,0,0},img="R8",cx=122.5,cy=20.5,w=17,h=17},
{i=142,p=30,k="F",n="RowR8",cx=678,cy=573,w=428,h=68},
{i=143,p=142,k="F",n="Plate",cx=214,cy=34,w=428,h=68,bg={0,0,0,0.2},corner=10},
{i=144,p=142,k="T",n="Title",cx=104.55,cy=16.3,w=173,h=31.2,ts=31.2,ax="L",t="Quick Actions"},
{i=145,p=142,k="T",n="Sub",cx=104.5,cy=34.3,w=173,h=19.6,ts=19.6,ax="L",color={154,154,154,0},t="Patch yourself up"},
{i=146,p=142,k="F",n="Buttons",cx=300,cy=34,w=202,h=40},
{i=147,p=146,k="B",n="Btn1",cx=31,cy=20,w=62,h=40,bg={255,255,255,0},corner=5},
{i=148,p=147,k="T",n="Label",cx=31,cy=20.1,w=69.7,h=17.3,ts=17.3,color={0,0,0,0},t="Heal"},
{i=149,p=146,k="B",n="Btn2",cx=101,cy=20,w=62,h=40,bg={255,255,255,0},corner=5},
{i=150,p=149,k="T",n="Label",cx=31,cy=20.1,w=69.7,h=17.3,ts=17.3,color={0,0,0,0},t="Refill"},
{i=151,p=146,k="B",n="Btn3",cx=171,cy=20,w=62,h=40,bg={255,255,255,0},corner=5},
{i=152,p=151,k="T",n="Label",cx=31,cy=18.9,w=69.7,h=15,ts=15,color={0,0,0,0},t="Respawn"},
{i=153,p=0,k="F",n="Toast",cx=960,cy=724,w=420,h=46,bg={8,10,16,0.08},corner=23},
{i=154,p=153,k="F",n="Icon",cx=23.5,cy=23,w=31,h=31,bg={68,255,0,0},corner=15.5},
{i=155,p=154,k="L",n="Tick",tint={11,32,0},img="R9",cx=15.5,cy=15.5,w=19,h=19},
{i=156,p=153,k="T",n="Message",cx=227.95,cy=22.5,w=356,h=22,ts=22,ax="L",t="Infinite Ink on: you"},
{i=157,p=0,k="F",n="Templates",cx=965,cy=909.5,w=892,h=299},
{i=158,p=157,k="F",n="ToggleRow",cx=214,cy=34,w=428,h=68},
{i=159,p=158,k="F",n="Plate",cx=214,cy=34,w=428,h=68,bg={0,0,0,0.2},corner=10},
{i=160,p=158,k="F",n="Tint",cx=214,cy=34,w=428,h=68,grad={rot=0,keys={{0,68,255,0,0.83},{0.62,68,255,0,1},{1,68,255,0,1}}},corner=10},
{i=161,p=158,k="F",n="Edge",cx=3,cy=34,w=6,h=52,bg={68,255,0,0},corner=3},
{i=162,p=158,k="T",n="Title",cx=163,cy=16.3,w=290,h=31.2,ts=31.2,ax="L",t="Infinite Ink"},
{i=163,p=158,k="T",n="Sub",cx=163,cy=34.3,w=290,h=19.6,ts=19.6,ax="L",color={154,154,154,0},t="No need for recharging"},
{i=164,p=158,k="B",n="Switch",cx=358.5,cy=34,w=85,h=40,bg={255,255,255,0},corner=5},
{i=165,p=164,k="F",n="Off",cx=23,cy=20,w=30,h=30,bg={255,0,14,0.75},corner=5},
{i=166,p=164,k="F",n="On",cx=64,cy=20,w=30,h=30,bg={68,255,0,0},corner=5},
{i=167,p=157,k="F",n="SliderRow",cx=678,cy=34,w=428,h=68},
{i=168,p=167,k="F",n="Plate",cx=214,cy=34,w=428,h=68,bg={0,0,0,0.2},corner=10},
{i=169,p=167,k="T",n="Title",cx=209.95,cy=16.3,w=384,h=31.2,ts=31.2,ax="L",t="Movement Speed"},
{i=170,p=167,k="T",n="Sub",cx=210.05,cy=34.3,w=384,h=19.6,ts=19.6,ax="L",color={154,154,154,0},t="Lets see how fast you can go"},
{i=171,p=167,k="F",n="Slider",cx=204.5,cy=56,w=373,h=18},
{i=172,p=171,k="F",n="Track",cx=163,cy=9.5,w=326,h=7,bg={0,0,0,0},stroke={0,0,0,0,1.5,"C"},corner=11},
{i=173,p=171,k="F",n="Fill",cx=97.8,cy=9.5,w=195.6,h=7,grad={rot=0,keys={{0,218,250,25,0},{1,106,241,5,0}}},stroke={255,255,255,0,1.5,"C"},corner=11},
{i=174,p=171,k="F",n="Knob",cx=195.6,cy=10,w=7,h=14,bg={255,255,255,0},stroke={0,0,0,0,1,"C"},corner=10},
{i=175,p=171,k="T",n="Value",cx=366,cy=9.1,w=60,h=17.3,ts=17.3,ax="L",t="2.00x"},
{i=176,p=157,k="F",n="DropdownRow",cx=214,cy=111,w=428,h=68},
{i=177,p=176,k="F",n="Plate",cx=214,cy=34,w=428,h=68,bg={0,0,0,0.2},corner=10},
{i=178,p=176,k="T",n="Title",cx=137.5,cy=16.3,w=239,h=31.2,ts=31.2,ax="L",t="Equip Weapon"},
{i=179,p=176,k="T",n="Sub",cx=137.45,cy=34.3,w=239,h=19.6,ts=19.6,ax="L",color={154,154,154,0},t="Pick a weapon, any weapon ;)"},
{i=180,p=176,k="B",n="Dropdown",cx=333,cy=34,w=136,h=40,bg={255,255,255,0},corner=5},
{i=181,p=180,k="T",n="Label",cx=58,cy=20.1,w=104,h=17.3,ts=17.3,ax="L",color={0,0,0,0},t="Ink Sniper"},
{i=182,p=180,k="L",n="Arrow",tint={0,0,0},img="R10",cx=122.5,cy=20.5,w=17,h=17},
{i=183,p=157,k="F",n="ButtonsRow",cx=678,cy=111,w=428,h=68},
{i=184,p=183,k="F",n="Plate",cx=214,cy=34,w=428,h=68,bg={0,0,0,0.2},corner=10},
{i=185,p=183,k="T",n="Title",cx=104.5,cy=16.3,w=173,h=31.2,ts=31.2,ax="L",t="Patch Up"},
{i=186,p=183,k="T",n="Sub",cx=104.55,cy=34.3,w=173,h=19.6,ts=19.6,ax="L",color={154,154,154,0},t="Health, ink and special"},
{i=187,p=183,k="F",n="Buttons",cx=300,cy=34,w=202,h=40},
{i=188,p=187,k="B",n="Btn1",cx=31,cy=20,w=62,h=40,bg={255,255,255,0},corner=5},
{i=189,p=188,k="T",n="Label",cx=31,cy=20.1,w=69.7,h=17.3,ts=17.3,color={0,0,0,0},t="Heal"},
{i=190,p=187,k="B",n="Btn2",cx=101,cy=20,w=62,h=40,bg={255,255,255,0},corner=5},
{i=191,p=190,k="T",n="Label",cx=31,cy=20.1,w=69.7,h=17.3,ts=17.3,color={0,0,0,0},t="Refill"},
{i=192,p=187,k="B",n="Btn3",cx=171,cy=20,w=62,h=40,bg={255,255,255,0},corner=5},
{i=193,p=192,k="T",n="Label",cx=31,cy=20.1,w=69.7,h=17.3,ts=17.3,color={0,0,0,0},t="Charge"},
{i=194,p=157,k="F",n="StepperRow",cx=214,cy=188,w=428,h=68},
{i=195,p=194,k="F",n="Plate",cx=214,cy=34,w=428,h=68,bg={0,0,0,0.2},corner=10},
{i=196,p=194,k="T",n="Title",cx=130.55,cy=16.3,w=225,h=31.2,ts=31.2,ax="L",t="Round Timer"},
{i=197,p=194,k="T",n="Sub",cx=130.5,cy=34.3,w=225,h=19.6,ts=19.6,ax="L",color={154,154,154,0},t="Set the clock"},
{i=198,p=194,k="B",n="Stepper",cx=326,cy=34,w=150,h=40,bg={255,255,255,0},corner=5},
{i=199,p=198,k="T",n="Minus",cx=18,cy=19.3,w=42.2,h=25.4,ts=25.4,color={0,0,0,0},t="−"},
{i=200,p=198,k="F",n="Divider1",cx=36.5,cy=20,w=1,h=40,bg={221,221,221,0}},
{i=201,p=198,k="T",n="Value",cx=75.5,cy=20.1,w=85.6,h=17.3,ts=17.3,color={0,0,0,0},t="2:00"},
{i=202,p=198,k="F",n="Divider2",cx=114.5,cy=20,w=1,h=40,bg={221,221,221,0}},
{i=203,p=198,k="T",n="Plus",cx=132,cy=19.3,w=42.2,h=25.4,ts=25.4,color={0,0,0,0},t="+"},
{i=204,p=157,k="F",n="ConfirmRow",cx=678,cy=188,w=428,h=68},
{i=205,p=204,k="F",n="Plate",cx=214,cy=34,w=428,h=68,bg={0,0,0,0.2},corner=10},
{i=206,p=204,k="T",n="Title",cx=150.5,cy=16.3,w=265,h=31.2,ts=31.2,ax="L",t="End Round"},
{i=207,p=204,k="T",n="Sub",cx=150.5,cy=34.3,w=265,h=19.6,ts=19.6,ax="L",color={154,154,154,0},t="Results now, no rewards"},
{i=208,p=204,k="B",n="Confirm",cx=346,cy=34,w=110,h=40,bg={255,255,255,0},corner=5},
{i=209,p=208,k="T",n="Label",cx=55,cy=20.1,w=120.6,h=17.3,ts=17.3,color={0,0,0,0},t="End"},
{i=210,p=157,k="F",n="TextRow",cx=214,cy=265,w=428,h=68},
{i=211,p=210,k="F",n="Plate",cx=214,cy=34,w=428,h=68,bg={0,0,0,0.2},corner=10},
{i=212,p=210,k="T",n="Title",cx=93,cy=16.3,w=150,h=31.2,ts=31.2,ax="L",t="Announce"},
{i=213,p=210,k="T",n="Sub",cx=93.05,cy=34.3,w=150,h=19.6,ts=19.6,ax="L",color={154,154,154,0},t="To everyone"},
{i=214,p=210,k="F",n="Input",cx=252.5,cy=34,w=153,h=40,bg={255,255,255,0},corner=5},
{i=215,p=214,k="T",n="Placeholder",cx=67.2,cy=20.1,w=116.4,h=17.3,ts=17.3,ax="L",color={139,139,139,0},t="Type a message"},
{i=216,p=210,k="B",n="Send",cx=369,cy=34,w=64,h=40,bg={255,255,255,0},corner=5},
{i=217,p=216,k="T",n="Label",cx=32,cy=20.1,w=71.8,h=17.3,ts=17.3,color={0,0,0,0},t="Send"},
{i=218,p=157,k="F",n="EmptyRow",cx=678,cy=265,w=428,h=68},
{i=219,p=218,k="F",n="Plate",cx=214,cy=34,w=428,h=68,bg={0,0,0,0.2},corner=10},
{i=220,p=0,k="F",n="DropList",cx=1565,cy=212,w=250,h=104,bg={255,255,255,0},corner=8,shadows={{0,14,34,0,0,0,0,0.5,0}}},
{i=221,p=220,k="T",n="Header",cx=125,cy=18.3,w=222,h=13.9,ts=13.9,ax="L",color={138,138,138,0},t="ASSAULT RIFLES"},
{i=222,p=220,k="B",n="Item",cx=125,cy=47,w=250,h=34},
{i=223,p=222,k="F",n="Thumb",cx=39,cy=17,w=50,h=30,bg={35,44,63,0},corner=6},
{i=224,p=222,k="T",n="ItemName",cx=144,cy=16.7,w=140,h=18.5,ts=18.5,ax="L",color={0,0,0,0},t="Ink AK"},
{i=225,p=222,k="F",n="Current",cx=227,cy=17,w=10,h=10,bg={68,255,0,0},stroke={26,58,0,0,2,"C"},corner=5},
{i=226,p=220,k="B",n="ItemHover",cx=125,cy=81,w=250,h=34,bg={218,250,25,0}},
{i=227,p=226,k="F",n="Thumb",cx=39,cy=17,w=50,h=30,bg={35,44,63,0},corner=6},
{i=228,p=226,k="T",n="ItemName",cx=144.05,cy=16.7,w=140,h=18.5,ts=18.5,ax="L",color={0,0,0,0},t="Ink Burst Rifle"},
{i=229,p=0,k="F",n="AdminBadge",cx=1794,cy=225,w=108,h=146},
{i=230,p=229,k="L",n="Art",img="R11",cx=52,cy=60,w=106,h=106},
{i=231,p=229,k="T",n="KeyHint",cx=52,cy=128.2,w=114.2,h=34.7,ts=34.7,t="]",tstroke={32,32,46,0,5}},
{i=232,p=229,k="F",n="Count",cx=91,cy=17,w=34,h=34,bg={255,42,60,0},stroke={255,255,255,0,3,"O"},corner=17},
{i=233,p=232,k="T",n="Number",cx=17,cy=18.7,w=40,h=24.3,ts=24.3,t="4"},
{i=234,p=0,k="F",n="OnChip",cx=1780,cy=345,w=80,h=30,bg={184,255,46,0},stroke={29,29,43,0,3,"O"},corner=15},
{i=235,p=234,k="T",n="Label",cx=40,cy=16.5,w=88.8,h=22,ts=22,color={16,32,0,0},t="4 ON"}
}
local ASSETS = {R1="rbxassetid://120039115073296",R2="rbxassetid://130747507436201",R3="rbxassetid://92435109320082",R4="rbxassetid://103176613725030",R5="rbxassetid://90166941613453",R6="rbxassetid://129008105345820",R7="rbxassetid://129008105345820",R8="rbxassetid://129008105345820",R9="rbxassetid://110116275757390",R10="rbxassetid://129008105345820",R11="rbxassetid://125806927189789"}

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
