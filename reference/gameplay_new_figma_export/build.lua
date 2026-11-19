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
local META = {Screen="GameplayNewScreen_Import",Folder="Drafts",Center=true,TextFrames=true,Insets="DeviceSafeInsets",Figma="753:492 GameplayNew"}
local PLAN = {
{i=1,p=0,k="F",n="Top",cx=954.5,cy=105.5,w=1277,h=191},
{i=2,p=1,k="F",n="Score",cx=644,cy=43,w=176,h=74},
{i=3,p=2,k="F",n="Pill",cx=88,cy=51,w=176,h=46,bg={0,0,0,0},corner=31},
{i=4,p=2,k="T",n="AllyScore",cx=25.95,cy=33.3,w=66,h=63.5,ts=63.5,grad={rot=90,keys={{0,200,251,74,0},{0.21,200,251,74,0},{0.5,174,238,35,0},{0.8,111,191,10,0},{1,111,191,10,0}}},ax="R",t="0",tstroke={0,0,0,0,3},tshadow={0,0,0,0,0,0}},
{i=5,p=2,k="T",n="Dash",cx=91.2,cy=33.3,w=28.4,h=63.5,ts=63.5,ax="L",t="-",tstroke={0,0,0,0,3}},
{i=6,p=2,k="T",n="EnemyScore",cx=149.05,cy=33.3,w=66,h=63.5,ts=63.5,ax="L",grad={rot=90,keys={{0,255,138,240,0},{0.21,255,138,240,0},{0.5,255,72,231,0},{0.8,246,3,214,0},{1,246,3,214,0}}},t="0",tstroke={0,0,0,0,3},tshadow={0,0,0,0,0,0}},
{i=7,p=2,k="T",n="Label",cx=87.5,cy=56.7,w=47.5,h=18.5,ts=18.5,t="Score"},
{i=8,p=1,k="F",n="Clock",cx=635.5,cy=120,w=113,h=72},
{i=9,p=8,k="L",n="Icon",cx=20.5,cy=20.5,w=41,h=41,shadows={{0,0,5,0,0,0,0,0,0}},fill="dc764c6d:FILL",img="R1"},
{i=10,p=8,k="T",n="Time",cx=78,cy=22.2,w=90,h=40.4,ts=40.4,t="1:27",tstroke={0,0,0,0,2.5},tshadow={0,0,0,0,0,0}},
{i=11,p=8,k="F",n="Tag",cx=60.5,cy=59.5,w=105,h=25},
{i=12,p=11,k="F",n="Bg",cx=52.5,cy=12.5,w=105,h=25,bg={255,255,255,0},stroke={0,0,0,0,2,"O"},corner=4,shadows={{0,2,0,0,0,0,0,0,0}}},
{i=13,p=11,k="T",n="Label",cx=52.5,cy=11.7,w=92,h=18.5,ts=18.5,color={0,0,0,0},t="Time Left"},
{i=14,p=1,k="F",n="Ally",cx=270,cy=75,w=540,h=150},
{i=15,p=14,k="F",n="Ally5",cx=54,cy=76.5,w=108,h=147},
{i=16,p=15,k="L",n="HP",blend="OVERLAY",img="R2",cx=53.5,cy=104.5,w=86,h=12},
{i=17,p=15,k="F",n="Splat",cx=52.5,cy=54.1,w=99,h=79.1},
{i=18,p=17,k="L",n="Rim",img="R3",cx=55.1,cy=40,w=88,h=86},
{i=19,p=17,k="L",n="Rim",img="R4",cx=55.1,cy=40,w=84,h=82},
{i=20,p=17,k="L",n="Body",img="R5",cx=53.9,cy=39.4,w=74,h=74},
{i=21,p=17,k="F",n="Well",cx=50.5,cy=38.9,w=35,h=35,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,3,"O"},corner=31,clip=1},
{i=22,p=21,k="L",n="Avatar",img="R6",cx=18,cy=28,w=58,h=58},
{i=23,p=17,k="L",n="Drop1",img="R7",cx=5,cy=49.9,w=14,h=15},
{i=24,p=17,k="L",n="Drop2",img="R8",cx=21,cy=72.9,w=14,h=15},
{i=25,p=17,k="L",n="Drop3",img="R9",cx=73,cy=71.9,w=14,h=15},
{i=26,p=17,k="L",n="Drop4",img="R10",cx=94,cy=31.9,w=14,h=15},
{i=27,p=15,k="T",n="Rank",cx=33,cy=18.5,w=46,h=27.7,ts=27.7,t="#1",tstroke={10,7,18,0,2.7},tshadow={0,2,10,7,18,0}},
{i=28,p=15,k="T",n="Kills",cx=53.5,cy=127.5,w=64,h=37,ts=37,t="31",tstroke={10,7,18,0,3.6},tshadow={0,2,10,7,18,0}},
{i=29,p=14,k="F",n="Ally3",cx=270,cy=76.5,w=108,h=147},
{i=30,p=29,k="L",n="HP",blend="OVERLAY",img="R11",cx=53.5,cy=104.5,w=86,h=12},
{i=31,p=29,k="F",n="Splat",cx=52.5,cy=54.1,w=99,h=79.1},
{i=32,p=31,k="L",n="Rim",img="R12",cx=55.1,cy=40,w=88,h=86},
{i=33,p=31,k="L",n="Rim",img="R13",cx=55.1,cy=40,w=84,h=82},
{i=34,p=31,k="L",n="Body",img="R14",cx=53.9,cy=39.4,w=74,h=74},
{i=35,p=31,k="F",n="Well",cx=50.5,cy=38.9,w=35,h=35,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,3,"O"},corner=31,clip=1},
{i=36,p=35,k="L",n="Avatar",img="R15",cx=18,cy=28,w=58,h=58},
{i=37,p=31,k="L",n="Drop1",img="R16",cx=5,cy=49.9,w=14,h=15},
{i=38,p=31,k="L",n="Drop2",img="R17",cx=21,cy=72.9,w=14,h=15},
{i=39,p=31,k="L",n="Drop3",img="R18",cx=73,cy=71.9,w=14,h=15},
{i=40,p=31,k="L",n="Drop4",img="R19",cx=94,cy=31.9,w=14,h=15},
{i=41,p=29,k="T",n="Rank",cx=33,cy=18.5,w=46,h=27.7,ts=27.7,t="#1",tstroke={10,7,18,0,2.7},tshadow={0,2,10,7,18,0}},
{i=42,p=29,k="T",n="Kills",cx=53.5,cy=127.5,w=64,h=37,ts=37,t="31",tstroke={10,7,18,0,3.6},tshadow={0,2,10,7,18,0}},
{i=43,p=14,k="F",n="Ally4",cx=162,cy=76.5,w=108,h=147},
{i=44,p=43,k="L",n="HP",blend="OVERLAY",img="R20",cx=53.5,cy=104.5,w=86,h=12},
{i=45,p=43,k="F",n="Splat",cx=52.5,cy=54.1,w=99,h=79.1},
{i=46,p=45,k="L",n="Rim",img="R21",cx=55.1,cy=40,w=88,h=86},
{i=47,p=45,k="L",n="Rim",img="R22",cx=55.1,cy=40,w=84,h=82},
{i=48,p=45,k="L",n="Body",img="R23",cx=53.9,cy=39.4,w=74,h=74},
{i=49,p=45,k="F",n="Well",cx=50.5,cy=38.9,w=35,h=35,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,3,"O"},corner=31,clip=1},
{i=50,p=49,k="L",n="Avatar",img="R24",cx=18,cy=28,w=58,h=58},
{i=51,p=45,k="L",n="Drop1",img="R25",cx=5,cy=49.9,w=14,h=15},
{i=52,p=45,k="L",n="Drop2",img="R26",cx=21,cy=72.9,w=14,h=15},
{i=53,p=45,k="L",n="Drop3",img="R27",cx=73,cy=71.9,w=14,h=15},
{i=54,p=45,k="L",n="Drop4",img="R28",cx=94,cy=31.9,w=14,h=15},
{i=55,p=43,k="T",n="Rank",cx=33,cy=18.5,w=46,h=27.7,ts=27.7,t="#1",tstroke={10,7,18,0,2.7},tshadow={0,2,10,7,18,0}},
{i=56,p=43,k="T",n="Kills",cx=53.5,cy=127.5,w=64,h=37,ts=37,t="31",tstroke={10,7,18,0,3.6},tshadow={0,2,10,7,18,0}},
{i=57,p=14,k="F",n="Ally1",cx=486,cy=76.5,w=108,h=147},
{i=58,p=57,k="L",n="HP",blend="OVERLAY",img="R29",cx=53.5,cy=104.5,w=86,h=12},
{i=59,p=57,k="F",n="Splat",cx=52.5,cy=54.1,w=99,h=79.1},
{i=60,p=59,k="L",n="Rim",img="R30",cx=55.1,cy=40,w=88,h=86},
{i=61,p=59,k="L",n="Rim",img="R31",cx=55.1,cy=40,w=84,h=82},
{i=62,p=59,k="L",n="Body",img="R32",cx=53.9,cy=39.4,w=74,h=74},
{i=63,p=59,k="F",n="Well",cx=50.5,cy=38.9,w=35,h=35,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,3,"O"},corner=31,clip=1},
{i=64,p=63,k="L",n="Avatar",img="R33",cx=18,cy=28,w=58,h=58},
{i=65,p=59,k="L",n="Drop1",img="R34",cx=5,cy=49.9,w=14,h=15},
{i=66,p=59,k="L",n="Drop2",img="R35",cx=21,cy=72.9,w=14,h=15},
{i=67,p=59,k="L",n="Drop3",img="R36",cx=73,cy=71.9,w=14,h=15},
{i=68,p=59,k="L",n="Drop4",img="R37",cx=94,cy=31.9,w=14,h=15},
{i=69,p=57,k="T",n="Rank",cx=33,cy=18.5,w=46,h=27.7,ts=27.7,t="#1",tstroke={10,7,18,0,2.7},tshadow={0,2,10,7,18,0}},
{i=70,p=57,k="T",n="Kills",cx=53.5,cy=127.5,w=64,h=37,ts=37,t="31",tstroke={10,7,18,0,3.6},tshadow={0,2,10,7,18,0}},
{i=71,p=14,k="F",n="Ally2",cx=378,cy=76.5,w=108,h=147},
{i=72,p=71,k="L",n="HP",blend="OVERLAY",img="R38",cx=53.5,cy=104.5,w=86,h=12},
{i=73,p=71,k="F",n="Splat",cx=52.5,cy=54.1,w=99,h=79.1},
{i=74,p=73,k="L",n="Rim",img="R39",cx=55.1,cy=40,w=88,h=86},
{i=75,p=73,k="L",n="Rim",img="R40",cx=55.1,cy=40,w=84,h=82},
{i=76,p=73,k="L",n="Body",img="R41",cx=53.9,cy=39.4,w=74,h=74},
{i=77,p=73,k="F",n="Well",cx=50.5,cy=38.9,w=35,h=35,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,3,"O"},corner=31,clip=1},
{i=78,p=77,k="L",n="Avatar",img="R42",cx=18,cy=28,w=58,h=58},
{i=79,p=73,k="L",n="Drop1",img="R43",cx=5,cy=49.9,w=14,h=15},
{i=80,p=73,k="L",n="Drop2",img="R44",cx=21,cy=72.9,w=14,h=15},
{i=81,p=73,k="L",n="Drop3",img="R45",cx=73,cy=71.9,w=14,h=15},
{i=82,p=73,k="L",n="Drop4",img="R46",cx=94,cy=31.9,w=14,h=15},
{i=83,p=71,k="T",n="Rank",cx=33,cy=18.5,w=46,h=27.7,ts=27.7,t="#1",tstroke={10,7,18,0,2.7},tshadow={0,2,10,7,18,0}},
{i=84,p=71,k="T",n="Kills",cx=53.5,cy=127.5,w=64,h=37,ts=37,t="31",tstroke={10,7,18,0,3.6},tshadow={0,2,10,7,18,0}},
{i=85,p=1,k="F",n="Enemy",cx=1007,cy=81,w=540,h=156},
{i=86,p=85,k="F",n="Enemy1",cx=54,cy=73.5,w=108,h=147},
{i=87,p=86,k="L",n="HP",blend="OVERLAY",img="R47",cx=53.5,cy=104.5,w=86,h=12},
{i=88,p=86,k="F",n="Splat",cx=55,cy=54.1,w=96,h=79.1},
{i=89,p=88,k="L",n="Rim",img="R48",cx=51.1,cy=40,w=88,h=86},
{i=90,p=88,k="L",n="Rim",img="R49",cx=51.1,cy=40,w=84,h=82},
{i=91,p=88,k="L",n="Body",img="R50",cx=49.9,cy=39.4,w=74,h=74},
{i=92,p=88,k="F",n="Well",cx=46.5,cy=38.9,w=35,h=35,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,3,"O"},corner=31,clip=1},
{i=93,p=92,k="L",n="Avatar",img="R51",cx=18,cy=28,w=58,h=58},
{i=94,p=88,k="L",n="Drop2",img="R52",cx=17,cy=72.9,w=14,h=15},
{i=95,p=88,k="L",n="Drop4",img="R53",cx=91,cy=34.9,w=14,h=15},
{i=96,p=88,k="L",n="Drop3",img="R54",cx=69,cy=73.9,w=14,h=15},
{i=97,p=88,k="L",n="Drop1",img="R55",cx=5,cy=45.9,w=14,h=15},
{i=98,p=86,k="T",n="Rank",cx=33,cy=18.5,w=46,h=27.7,ts=27.7,t="#1",tstroke={10,7,18,0,2.7},tshadow={0,2,10,7,18,0}},
{i=99,p=86,k="T",n="Kills",cx=53.5,cy=127.5,w=64,h=37,ts=37,t="31",tstroke={10,7,18,0,3.6},tshadow={0,2,10,7,18,0}},
{i=100,p=85,k="F",n="Enemy2",cx=162,cy=73.5,w=108,h=147},
{i=101,p=100,k="L",n="HP",blend="OVERLAY",img="R56",cx=53.5,cy=104.5,w=86,h=12},
{i=102,p=100,k="F",n="Splat",cx=55,cy=54.1,w=96,h=79.1},
{i=103,p=102,k="L",n="Rim",img="R57",cx=51.1,cy=40,w=88,h=86},
{i=104,p=102,k="L",n="Rim",img="R58",cx=51.1,cy=40,w=84,h=82},
{i=105,p=102,k="L",n="Body",img="R59",cx=49.9,cy=39.4,w=74,h=74},
{i=106,p=102,k="F",n="Well",cx=46.5,cy=38.9,w=35,h=35,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,3,"O"},corner=31,clip=1},
{i=107,p=106,k="L",n="Avatar",img="R60",cx=18,cy=28,w=58,h=58},
{i=108,p=102,k="L",n="Drop2",img="R61",cx=17,cy=72.9,w=14,h=15},
{i=109,p=102,k="L",n="Drop4",img="R62",cx=91,cy=34.9,w=14,h=15},
{i=110,p=102,k="L",n="Drop3",img="R63",cx=69,cy=73.9,w=14,h=15},
{i=111,p=102,k="L",n="Drop1",img="R64",cx=5,cy=45.9,w=14,h=15},
{i=112,p=100,k="T",n="Rank",cx=33,cy=18.5,w=46,h=27.7,ts=27.7,t="#1",tstroke={10,7,18,0,2.7},tshadow={0,2,10,7,18,0}},
{i=113,p=100,k="T",n="Kills",cx=53.5,cy=127.5,w=64,h=37,ts=37,t="31",tstroke={10,7,18,0,3.6},tshadow={0,2,10,7,18,0}},
{i=114,p=85,k="F",n="Enemy3",cx=270,cy=73.5,w=108,h=147},
{i=115,p=114,k="L",n="HP",blend="OVERLAY",img="R65",cx=53.5,cy=104.5,w=86,h=12},
{i=116,p=114,k="F",n="Splat",cx=55,cy=54.1,w=96,h=79.1},
{i=117,p=116,k="L",n="Rim",img="R66",cx=51.1,cy=40,w=88,h=86},
{i=118,p=116,k="L",n="Rim",img="R67",cx=51.1,cy=40,w=84,h=82},
{i=119,p=116,k="L",n="Body",img="R68",cx=49.9,cy=39.4,w=74,h=74},
{i=120,p=116,k="F",n="Well",cx=46.5,cy=38.9,w=35,h=35,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,3,"O"},corner=31,clip=1},
{i=121,p=120,k="L",n="Avatar",img="R69",cx=18,cy=28,w=58,h=58},
{i=122,p=116,k="L",n="Drop2",img="R70",cx=17,cy=72.9,w=14,h=15},
{i=123,p=116,k="L",n="Drop4",img="R71",cx=91,cy=34.9,w=14,h=15},
{i=124,p=116,k="L",n="Drop3",img="R72",cx=69,cy=73.9,w=14,h=15},
{i=125,p=116,k="L",n="Drop1",img="R73",cx=5,cy=45.9,w=14,h=15},
{i=126,p=114,k="T",n="Rank",cx=33,cy=18.5,w=46,h=27.7,ts=27.7,t="#1",tstroke={10,7,18,0,2.7},tshadow={0,2,10,7,18,0}},
{i=127,p=114,k="T",n="Kills",cx=53.5,cy=127.5,w=64,h=37,ts=37,t="31",tstroke={10,7,18,0,3.6},tshadow={0,2,10,7,18,0}},
{i=128,p=85,k="F",n="Enemy4",cx=378,cy=73.5,w=108,h=147},
{i=129,p=128,k="L",n="HP",blend="OVERLAY",img="R74",cx=53.5,cy=104.5,w=86,h=12},
{i=130,p=128,k="F",n="Splat",cx=55,cy=54.1,w=96,h=79.1},
{i=131,p=130,k="L",n="Rim",img="R75",cx=51.1,cy=40,w=88,h=86},
{i=132,p=130,k="L",n="Rim",img="R76",cx=51.1,cy=40,w=84,h=82},
{i=133,p=130,k="L",n="Body",img="R77",cx=49.9,cy=39.4,w=74,h=74},
{i=134,p=130,k="F",n="Well",cx=46.5,cy=38.9,w=35,h=35,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,3,"O"},corner=31,clip=1},
{i=135,p=134,k="L",n="Avatar",img="R78",cx=18,cy=28,w=58,h=58},
{i=136,p=130,k="L",n="Drop2",img="R79",cx=17,cy=72.9,w=14,h=15},
{i=137,p=130,k="L",n="Drop4",img="R80",cx=91,cy=34.9,w=14,h=15},
{i=138,p=130,k="L",n="Drop3",img="R81",cx=69,cy=73.9,w=14,h=15},
{i=139,p=130,k="L",n="Drop1",img="R82",cx=5,cy=45.9,w=14,h=15},
{i=140,p=128,k="T",n="Rank",cx=33,cy=18.5,w=46,h=27.7,ts=27.7,t="#1",tstroke={10,7,18,0,2.7},tshadow={0,2,10,7,18,0}},
{i=141,p=128,k="T",n="Kills",cx=53.5,cy=127.5,w=64,h=37,ts=37,t="31",tstroke={10,7,18,0,3.6},tshadow={0,2,10,7,18,0}},
{i=142,p=85,k="F",n="Enemy5",cx=486,cy=73.5,w=108,h=147},
{i=143,p=142,k="L",n="HP",blend="OVERLAY",img="R83",cx=53.5,cy=104.5,w=86,h=12},
{i=144,p=142,k="F",n="Splat",cx=55,cy=54.1,w=96,h=79.1},
{i=145,p=144,k="L",n="Rim",img="R84",cx=51.1,cy=40,w=88,h=86},
{i=146,p=144,k="L",n="Rim",img="R85",cx=51.1,cy=40,w=84,h=82},
{i=147,p=144,k="L",n="Body",img="R86",cx=49.9,cy=39.4,w=74,h=74},
{i=148,p=144,k="F",n="Well",cx=46.5,cy=38.9,w=35,h=35,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,3,"O"},corner=31,clip=1},
{i=149,p=148,k="L",n="Avatar",img="R87",cx=18,cy=28,w=58,h=58},
{i=150,p=144,k="L",n="Drop2",img="R88",cx=17,cy=72.9,w=14,h=15},
{i=151,p=144,k="L",n="Drop4",img="R89",cx=91,cy=34.9,w=14,h=15},
{i=152,p=144,k="L",n="Drop3",img="R90",cx=69,cy=73.9,w=14,h=15},
{i=153,p=144,k="L",n="Drop1",img="R91",cx=5,cy=45.9,w=14,h=15},
{i=154,p=142,k="T",n="Rank",cx=33,cy=18.5,w=46,h=27.7,ts=27.7,t="#1",tstroke={10,7,18,0,2.7},tshadow={0,2,10,7,18,0}},
{i=155,p=142,k="T",n="Kills",cx=53.5,cy=127.5,w=64,h=37,ts=37,t="31",tstroke={10,7,18,0,3.6},tshadow={0,2,10,7,18,0}},
{i=156,p=1,k="F",n="GameInfo",cx=639.5,cy=176,w=105,h=30},
{i=157,p=156,k="T",n="Size",cx=73,cy=15.1,w=64,h=28.9,ts=28.9,ax="R",t="5v5 ",tstroke={0,0,0,0,2.5}},
{i=158,p=156,k="T",n="Mode",cx=35,cy=15.1,w=70,h=28.9,ts=28.9,ax="L",grad={rot=90,keys={{0,255,225,0,0},{0.29,255,225,0,0},{0.79,255,119,0,0},{1,255,119,0,0}}},t="TDM",tstroke={0,0,0,0,2.5}},
{i=159,p=0,k="F",n="Player",cx=319,cy=993,w=568,h=100},
{i=160,p=159,k="F",n="Health",cx=338,cy=67.5,w=460,h=65},
{i=161,p=160,k="L",n="Plate",img="R92",cx=230,cy=38,w=58,h=462,r=90},
{i=162,p=160,k="F",n="HealthBar",cx=171,cy=46.5,w=322,h=15,grad={rot=90,keys={{0,13,10,24,0},{1,27,22,49,0}}},stroke={10,7,18,0,2.88,"O"},corner=14.4,shadows={{0,3.6,0,0,0,0,0,0.5,0}},clip=1},
{i=163,p=162,k="F",n="Trail",cx=48.3,cy=7.5,w=96.6,h=15,bg={224,255,146,0},corner=14.4,clip=1},
{i=164,p=163,k="F",n="Gloss",cx=48.5,cy=7.2,w=71.1,h=4.3,bg={255,255,255,0.4},corner=2.16},
{i=165,p=162,k="F",n="Fill",cx=42,cy=7.5,w=84,h=15,grad={rot=90,keys={{0,200,251,74,0},{0.45,174,238,34,0},{1,111,191,10,0}}},corner=14.4,clip=1},
{i=166,p=165,k="F",n="Gloss",cx=42,cy=7.2,w=58.1,h=4.3,bg={255,255,255,0.4},corner=2.16},
{i=167,p=160,k="F",n="HP",cx=391,cy=37.5,w=118,h=35},
{i=168,p=167,k="F",n="Pill",cx=59,cy=17.5,w=118,h=35,bg={255,255,255,0},corner=7},
{i=169,p=167,k="T",n="Max",cx=80,cy=18.1,w=40,h=23.1,ts=23.1,ax="R",color={0,0,0,0},t="200"},
{i=170,p=167,k="T",n="Slash",cx=56.3,cy=18.1,w=14.6,h=23.1,ts=23.1,ax="L",color={0,0,0,0},t="/"},
{i=171,p=167,k="T",n="Cur",cx=22,cy=17.3,w=46,h=25.4,ts=25.4,ax="R",grad={rot=90,keys={{0,218,250,25,0},{0.23,218,250,25,0},{0.83,107,241,5,0},{1,106,241,5,0}}},t="25",tstroke={0,0,0,0,2}},
{i=172,p=160,k="T",n="PlayerName",cx=95,cy=12.1,w=170,h=23.1,ts=23.1,ax="L",t="LiamBorn",tshadow={0,0,0,0,0,0}},
{i=173,p=160,k="T",n="Critical",cx=238,cy=27.7,w=170,h=18.5,ts=18.5,ax="R",grad={rot=90,keys={{0,255,70,70,0},{0.31,255,69,69,0},{0.78,217,0,0,0},{1,217,0,0,0}}},t="CRITICAL HEALTH!",tstroke={0,0,0,0,1.5},tshadow={0,0,0,0,0,0}},
{i=174,p=159,k="L",n="Pfp",img="R93",cx=50,cy=50.5,w=102,h=103},
{i=175,p=0,k="F",n="GunSlots",cx=1632.5,cy=922,w=515,h=128},
{i=176,p=175,k="B",n="Slot1",cx=64,cy=64,w=128,h=128},
{i=177,p=176,k="L",n="Shape",img="R94",cx=64.3,cy=64,w=126,h=130},
{i=178,p=176,k="L",n="Render",cx=63.5,cy=70.5,w=115,h=109,fill="6449d453:FILL",img="R95"},
{i=179,p=176,k="F",n="Badge",cx=16,cy=17,w=24,h=24},
{i=180,p=179,k="L",n="Bg",img="R96",cx=12,cy=12,w=30,h=30},
{i=181,p=179,k="T",n="Key",cx=14.2,cy=12.1,w=12.5,h=17.3,ts=17.3,ax="L",t="1"},
{i=182,p=175,k="B",n="Slot2",cx=193,cy=70.5,w=128,h=115},
{i=183,p=182,k="L",n="Shape",img="R97",cx=64.1,cy=57.5,w=125,h=117},
{i=184,p=182,k="L",n="Render",cx=63.6,cy=63.2,w=109.2,h=103.1,fill="6449d453:FILL",img="R98"},
{i=185,p=182,k="F",n="Badge",cx=19,cy=17,w=20,h=18},
{i=186,p=185,k="L",n="Bg",img="R99",cx=10,cy=9,w=26,h=24},
{i=187,p=185,k="T",n="Key",cx=11.7,cy=9.1,w=11.4,h=17.3,ts=17.3,ax="L",t="2"},
{i=188,p=175,k="B",n="Slot3",cx=322,cy=70.5,w=128,h=115},
{i=189,p=188,k="L",n="Shape",img="R100",cx=64.1,cy=57.5,w=125,h=117},
{i=190,p=188,k="L",n="Render",cx=63.6,cy=63.2,w=109.2,h=103.1,fill="6449d453:FILL",img="R101"},
{i=191,p=188,k="F",n="Badge",cx=19,cy=17,w=20,h=18},
{i=192,p=191,k="L",n="Bg",img="R102",cx=10,cy=9,w=26,h=24},
{i=193,p=191,k="T",n="Key",cx=11.7,cy=9.1,w=11.4,h=17.3,ts=17.3,ax="L",t="3"},
{i=194,p=175,k="B",n="Slot4",cx=451,cy=70.5,w=128,h=115},
{i=195,p=194,k="L",n="Shape",img="R103",cx=64.1,cy=57.5,w=125,h=117},
{i=196,p=194,k="L",n="Render",cx=63.6,cy=63.2,w=109.2,h=103.1,fill="6449d453:FILL",img="R104"},
{i=197,p=194,k="F",n="Badge",cx=19,cy=17,w=20,h=18},
{i=198,p=197,k="L",n="Bg",img="R105",cx=10,cy=9,w=26,h=24},
{i=199,p=197,k="T",n="Key",cx=11.7,cy=9.1,w=11.4,h=17.3,ts=17.3,ax="L",t="4"},
{i=200,p=0,k="F",n="KeyBar",cx=1622,cy=1018,w=494,h=50},
{i=201,p=200,k="L",n="Plate",img="R106",cx=247,cy=25.5,w=53,h=496,r=90},
{i=202,p=200,k="B",n="BoardBtn",cx=116,cy=25.5,w=176,h=25},
{i=203,p=202,k="F",n="Keycap",cx=145.5,cy=12.5,w=61,h=25},
{i=204,p=203,k="F",n="Cap",cx=30.5,cy=12.5,w=61,h=25,bg={255,255,255,0},stroke={0,0,0,0,2,"O"},corner=4,shadows={{0,2,0,0,0,0,0,0,0}}},
{i=205,p=203,k="T",n="Key",cx=30.5,cy=13.1,w=32.6,h=17.3,ts=17.3,color={0,0,0,0},t="TAB"},
{i=206,p=202,k="T",n="Label",cx=56.1,cy=12.9,w=112.1,h=20.8,ts=20.8,ax="L",t="Score-Board",tshadow={0,0,0,0,0,0}},
{i=207,p=200,k="B",n="ReloadBtn",cx=270,cy=25.5,w=92,h=25},
{i=208,p=207,k="F",n="Keycap",cx=79.5,cy=12.5,w=25,h=25},
{i=209,p=208,k="F",n="Cap",cx=12.5,cy=12.5,w=25,h=25,bg={255,255,255,0},stroke={0,0,0,0,2,"O"},corner=4,shadows={{0,2,0,0,0,0,0,0,0}}},
{i=210,p=208,k="T",n="Key",cx=13,cy=13.1,w=14.6,h=17.3,ts=17.3,color={0,0,0,0},t="R"},
{i=211,p=207,k="T",n="Label",cx=31.7,cy=12.9,w=63.4,h=20.8,ts=20.8,ax="L",t="Reload",tshadow={0,0,0,0,0,0}},
{i=212,p=200,k="B",n="MeleeBtn",cx=413,cy=25.5,w=134,h=25},
{i=213,p=212,k="F",n="Keycap",cx=121.5,cy=12.5,w=25,h=25},
{i=214,p=213,k="F",n="Cap",cx=12.5,cy=12.5,w=25,h=25,bg={255,255,255,0},stroke={0,0,0,0,2,"O"},corner=4,shadows={{0,2,0,0,0,0,0,0,0}}},
{i=215,p=213,k="T",n="Key",cx=13,cy=13.1,w=14.6,h=17.3,ts=17.3,color={0,0,0,0},t="F"},
{i=216,p=212,k="T",n="Label",cx=55,cy=12.9,w=110,h=20.8,ts=20.8,ax="L",t="Quick Melee",tshadow={0,0,0,0,0,0}},
{i=217,p=0,k="T",n="WeaponName",cx=1688.1,cy=845.2,w=420,h=40.4,ts=40.4,ax="R",t="Assault Rifle",tstroke={10,7,18,0,3}},
{i=218,p=0,k="F",n="Controls",cx=1806,cy=540,w=168,h=226},
{i=219,p=218,k="B",n="EmoteBtn",cx=95,cy=23,w=146,h=46},
{i=220,p=219,k="T",n="Label",cx=44,cy=23,w=97.3,h=34.7,ts=34.7,t="Emote",tstroke={10,7,18,0,3.3},tshadow={0,2,10,7,18,0}},
{i=221,p=219,k="F",n="Keycap",cx=123,cy=23,w=46,h=46,grad={rot=90,keys={{0,255,255,255,0},{1,222,218,240,0}}},stroke={10,7,18,0,3,"O"},corner=10,shadows={{0,3,0,0,0,0,0,0,0}}},
{i=222,p=221,k="T",n="Key",cx=23,cy=23,w=21,h=30,ts=30,color={0,0,0,0},t="B"},
{i=223,p=218,k="B",n="SettingsBtn",cx=84,cy=83,w=168,h=46},
{i=224,p=223,k="T",n="Label",cx=55,cy=23,w=120.6,h=34.7,ts=34.7,t="Settings",tstroke={10,7,18,0,3.3},tshadow={0,2,10,7,18,0}},
{i=225,p=223,k="F",n="Keycap",cx=145,cy=23,w=46,h=46,grad={rot=90,keys={{0,255,255,255,0},{1,222,218,240,0}}},stroke={10,7,18,0,3,"O"},corner=10,shadows={{0,3,0,0,0,0,0,0,0}}},
{i=226,p=225,k="T",n="Key",cx=23,cy=23,w=21,h=30,ts=30,color={0,0,0,0},t="K"},
{i=227,p=218,k="B",n="SlideBtn",cx=106,cy=143,w=124,h=46},
{i=228,p=227,k="T",n="Label",cx=33,cy=23,w=74,h=34.7,ts=34.7,t="Slide",tstroke={10,7,18,0,3.3},tshadow={0,2,10,7,18,0}},
{i=229,p=227,k="F",n="Keycap",cx=101,cy=23,w=46,h=46,grad={rot=90,keys={{0,255,255,255,0},{1,222,218,240,0}}},stroke={10,7,18,0,3,"O"},corner=6,shadows={{0,3,0,0,0,0,0,0,0}}},
{i=230,p=229,k="T",n="Key",cx=23,cy=23,w=22,h=30,ts=30,color={0,0,0,0},t="C"},
{i=231,p=218,k="B",n="InspectBtn",cx=90,cy=203,w=156,h=46},
{i=232,p=231,k="T",n="Label",cx=49,cy=23,w=107.9,h=34.7,ts=34.7,t="Inspect",tstroke={10,7,18,0,3.3},tshadow={0,2,10,7,18,0}},
{i=233,p=231,k="F",n="Keycap",cx=133,cy=23,w=46,h=46,grad={rot=90,keys={{0,255,255,255,0},{1,222,218,240,0}}},stroke={10,7,18,0,3,"O"},corner=6,shadows={{0,3,0,0,0,0,0,0,0}}},
{i=234,p=233,k="T",n="Key",cx=23,cy=23,w=24.1,h=30,ts=30,color={0,0,0,0},t="V"}
}
local ASSETS = {R1="rbxassetid://138144578708548",R2="rbxassetid://119926183787825",R3="rbxassetid://92467068475515",R4="rbxassetid://116465012581201",R5="rbxassetid://133648806988402",R6="rbxassetid://78966307950911",R7="rbxassetid://85671554954983",R8="rbxassetid://85671554954983",R9="rbxassetid://85671554954983",R10="rbxassetid://85671554954983",R11="rbxassetid://119926183787825",R12="rbxassetid://92467068475515",R13="rbxassetid://116465012581201",R14="rbxassetid://133648806988402",R15="rbxassetid://78966307950911",R16="rbxassetid://85671554954983",R17="rbxassetid://85671554954983",R18="rbxassetid://85671554954983",R19="rbxassetid://85671554954983",R20="rbxassetid://119926183787825",R21="rbxassetid://92467068475515",R22="rbxassetid://116465012581201",R23="rbxassetid://133648806988402",R24="rbxassetid://78966307950911",R25="rbxassetid://85671554954983",R26="rbxassetid://85671554954983",R27="rbxassetid://85671554954983",R28="rbxassetid://85671554954983",R29="rbxassetid://119926183787825",R30="rbxassetid://92467068475515",R31="rbxassetid://116465012581201",R32="rbxassetid://133648806988402",R33="rbxassetid://78966307950911",R34="rbxassetid://85671554954983",R35="rbxassetid://85671554954983",R36="rbxassetid://85671554954983",R37="rbxassetid://85671554954983",R38="rbxassetid://119926183787825",R39="rbxassetid://92467068475515",R40="rbxassetid://116465012581201",R41="rbxassetid://133648806988402",R42="rbxassetid://78966307950911",R43="rbxassetid://85671554954983",R44="rbxassetid://85671554954983",R45="rbxassetid://85671554954983",R46="rbxassetid://85671554954983",R47="rbxassetid://119926183787825",R48="rbxassetid://92467068475515",R49="rbxassetid://88867518868166",R50="rbxassetid://140306114969192",R51="rbxassetid://78966307950911",R52="rbxassetid://111721814744749",R53="rbxassetid://111721814744749",R54="rbxassetid://111721814744749",R55="rbxassetid://111721814744749",R56="rbxassetid://119926183787825",R57="rbxassetid://92467068475515",R58="rbxassetid://88867518868166",R59="rbxassetid://140306114969192",R60="rbxassetid://78966307950911",R61="rbxassetid://111721814744749",R62="rbxassetid://111721814744749",R63="rbxassetid://111721814744749",R64="rbxassetid://111721814744749",R65="rbxassetid://119926183787825",R66="rbxassetid://92467068475515",R67="rbxassetid://88867518868166",R68="rbxassetid://140306114969192",R69="rbxassetid://78966307950911",R70="rbxassetid://111721814744749",R71="rbxassetid://111721814744749",R72="rbxassetid://111721814744749",R73="rbxassetid://111721814744749",R74="rbxassetid://119926183787825",R75="rbxassetid://92467068475515",R76="rbxassetid://88867518868166",R77="rbxassetid://140306114969192",R78="rbxassetid://78966307950911",R79="rbxassetid://111721814744749",R80="rbxassetid://111721814744749",R81="rbxassetid://111721814744749",R82="rbxassetid://111721814744749",R83="rbxassetid://119926183787825",R84="rbxassetid://92467068475515",R85="rbxassetid://88867518868166",R86="rbxassetid://140306114969192",R87="rbxassetid://78966307950911",R88="rbxassetid://111721814744749",R89="rbxassetid://111721814744749",R90="rbxassetid://111721814744749",R91="rbxassetid://111721814744749",R92="rbxassetid://114196234112455",R93="rbxassetid://96269750817689",R94="rbxassetid://129600160836072",R95="rbxassetid://77984215010459",R96="rbxassetid://75065597213411",R97="rbxassetid://90544519954104",R98="rbxassetid://77984215010459",R99="rbxassetid://132300352780716",R100="rbxassetid://90544519954104",R101="rbxassetid://77984215010459",R102="rbxassetid://132300352780716",R103="rbxassetid://90544519954104",R104="rbxassetid://77984215010459",R105="rbxassetid://132300352780716",R106="rbxassetid://72532986272261"}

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
