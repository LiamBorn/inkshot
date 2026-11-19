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
local META = {Screen="GameplayHUDNewScreen_Import",Folder="Drafts",Center=true,TextFrames=true,Insets="DeviceSafeInsets",Figma="965:1066 GameplayHUDNew"}
local PLAN = {
{i=1,p=0,k="F",n="AllyPoints",cx=731.4,cy=234,w=214.7,h=148},
{i=2,p=1,k="L",n="RimEdge",img="R1",cx=113.9,cy=74.5,w=208,h=155},
{i=3,p=1,k="L",n="Rim",img="R2",cx=113.9,cy=74,w=204,h=150},
{i=4,p=1,k="L",n="Body",img="R3",cx=111.4,cy=73.4,w=180,h=136},
{i=5,p=1,k="T",n="Score",cx=111.5,cy=94.7,w=100,h=40.4,r=7.1,ts=40.4,t="75",tstroke={10,7,18,0,3},tshadow={0,2,10,7,18,0}},
{i=6,p=1,k="T",n="Label",cx=111.1,cy=47.9,w=142.3,h=34.7,r=7.1,ts=34.7,t="Points",tstroke={10,7,18,0,3},tshadow={0,2,10,7,18,0}},
{i=7,p=1,k="L",n="Drop1",img="R4",cx=71.5,cy=140.3,w=19,h=19},
{i=8,p=1,k="L",n="Drop2",img="R5",cx=7.5,cy=94.1,w=19,h=19},
{i=9,p=1,k="L",n="Drop3",img="R6",cx=140.8,cy=136.6,w=28,h=27},
{i=10,p=1,k="L",n="Drop4",img="R7",cx=196,cy=62.2,w=19,h=19},
{i=11,p=0,k="F",n="EnemyPoints",cx=1159.4,cy=234,w=214.7,h=148},
{i=12,p=11,k="L",n="RimEdge",img="R8",cx=113.9,cy=74.5,w=208,h=155},
{i=13,p=11,k="L",n="Rim",img="R9",cx=113.9,cy=74,w=204,h=150},
{i=14,p=11,k="L",n="Body",img="R10",cx=111,cy=74.5,w=180,h=139},
{i=15,p=11,k="T",n="Score",cx=111.5,cy=94.7,w=100,h=40.4,r=-7,ts=40.4,t="75",tstroke={10,7,18,0,3},tshadow={0,2,10,7,18,0}},
{i=16,p=11,k="T",n="Label",cx=111.1,cy=47.9,w=142.3,h=34.7,r=-7,ts=34.7,t="Points",tstroke={10,7,18,0,3},tshadow={0,2,10,7,18,0}},
{i=17,p=11,k="L",n="Drop1",img="R11",cx=71.5,cy=140.3,w=19,h=19},
{i=18,p=11,k="L",n="Drop2",img="R12",cx=7.5,cy=94.1,w=19,h=19},
{i=19,p=11,k="L",n="Drop3",img="R13",cx=140.8,cy=136.6,w=28,h=27},
{i=20,p=11,k="L",n="Drop4",img="R14",cx=196,cy=62.2,w=19,h=19},
{i=21,p=0,k="F",n="Top",cx=946,cy=85,w=1504,h=150},
{i=22,p=21,k="F",n="Score",cx=765.5,cy=57,w=1399,h=60},
{i=23,p=22,k="F",n="Bar",cx=699.5,cy=29.5,w=1399,h=27,bg={0,0,0,0},corner=10},
{i=24,p=22,k="F",n="Pill",cx=686,cy=30,w=176,h=60,bg={0,0,0,0},corner=31},
{i=25,p=22,k="F",n="Clock",cx=686,cy=30,w=108,h=58},
{i=26,p=25,k="L",n="Icon",cx=21.2,cy=29.2,w=42.4,h=42.4,shadows={{0,0,5,0,0,0,0,0,0}},fill="dc764c6d:FILL",img="R15"},
{i=27,p=25,k="T",n="Time",cx=78,cy=29,w=90,h=40.4,ts=40.4,t="1:27",tstroke={0,0,0,0,2.5},tshadow={0,0,0,0,0,0}},
{i=28,p=21,k="F",n="Ally",cx=324,cy=75,w=648,h=150},
{i=29,p=28,k="F",n="Ally5",cx=162,cy=73.5,w=108,h=147},
{i=30,p=29,k="F",n="HP",cx=53.5,cy=104.5,w=81,h=7},
{i=31,p=30,k="F",n="Track",cx=40.5,cy=3.5,w=81,h=7,bg={0,0,0,0},stroke={0,0,0,0,1.5,"O"},corner=11},
{i=32,p=30,k="F",n="Fill",cx=26.5,cy=3.5,w=53,h=7,grad={rot=90,keys={{0,218,250,25,0},{1,106,241,5,0}}},stroke={255,255,255,0.7,1.5,"I"},corner=11},
{i=33,p=29,k="F",n="Splat",cx=52.5,cy=54.1,w=99,h=79.1},
{i=34,p=33,k="L",n="RimEdge",img="R17",cx=55.1,cy=40,w=88,h=86},
{i=35,p=33,k="L",n="Rim",img="R18",cx=55.1,cy=40,w=84,h=82},
{i=36,p=33,k="L",n="Body",img="R19",cx=53.9,cy=39.4,w=74,h=74},
{i=37,p=33,k="F",n="Well",cx=50.5,cy=38.9,w=35,h=35,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,3,"O"},corner=31,clip=1},
{i=38,p=37,k="L",n="Avatar",img="R20",cx=18,cy=28,w=58,h=58},
{i=39,p=33,k="L",n="Drop1",img="R21",cx=5,cy=49.9,w=14,h=15},
{i=40,p=33,k="L",n="Drop2",img="R22",cx=21,cy=72.9,w=14,h=15},
{i=41,p=33,k="L",n="Drop3",img="R23",cx=73,cy=71.9,w=14,h=15},
{i=42,p=33,k="L",n="Drop4",img="R24",cx=94,cy=31.9,w=14,h=15},
{i=43,p=29,k="T",n="Rank",cx=33.5,cy=18.5,w=46.4,h=27.7,ts=27.7,t="#5",tstroke={10,7,18,0,2.7},tshadow={0,2,10,7,18,0}},
{i=44,p=29,k="T",n="Kills",cx=53.5,cy=127.5,w=64,h=37,ts=37,t="31",tstroke={10,7,18,0,3.6},tshadow={0,2,10,7,18,0}},
{i=45,p=28,k="F",n="Ally3",cx=378,cy=76.5,w=108,h=147},
{i=46,p=45,k="F",n="HP",cx=53.5,cy=104.5,w=81,h=7},
{i=47,p=46,k="F",n="Track",cx=40.5,cy=3.5,w=81,h=7,bg={0,0,0,0},stroke={0,0,0,0,1.5,"O"},corner=11},
{i=48,p=46,k="F",n="Fill",cx=26.5,cy=3.5,w=53,h=7,grad={rot=90,keys={{0,218,250,25,0},{1,106,241,5,0}}},stroke={255,255,255,0.7,1.5,"I"},corner=11},
{i=49,p=45,k="F",n="Splat",cx=52.5,cy=54.1,w=99,h=79.1},
{i=50,p=49,k="L",n="RimEdge",img="R26",cx=55.1,cy=40,w=88,h=86},
{i=51,p=49,k="L",n="Rim",img="R27",cx=55.1,cy=40,w=84,h=82},
{i=52,p=49,k="L",n="Body",img="R28",cx=53.9,cy=39.4,w=74,h=74},
{i=53,p=49,k="F",n="Well",cx=50.5,cy=38.9,w=35,h=35,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,3,"O"},corner=31,clip=1},
{i=54,p=53,k="L",n="Avatar",img="R29",cx=18,cy=28,w=58,h=58},
{i=55,p=49,k="L",n="Drop1",img="R30",cx=5,cy=49.9,w=14,h=15},
{i=56,p=49,k="L",n="Drop2",img="R31",cx=21,cy=72.9,w=14,h=15},
{i=57,p=49,k="L",n="Drop3",img="R32",cx=73,cy=71.9,w=14,h=15},
{i=58,p=49,k="L",n="Drop4",img="R33",cx=94,cy=31.9,w=14,h=15},
{i=59,p=45,k="T",n="Rank",cx=33.5,cy=18.5,w=46.4,h=27.7,ts=27.7,t="#3",tstroke={10,7,18,0,2.7},tshadow={0,2,10,7,18,0}},
{i=60,p=45,k="T",n="Kills",cx=53.5,cy=127.5,w=64,h=37,ts=37,t="31",tstroke={10,7,18,0,3.6},tshadow={0,2,10,7,18,0}},
{i=61,p=28,k="F",n="Ally4",cx=270,cy=76.5,w=108,h=147},
{i=62,p=61,k="F",n="HP",cx=53.5,cy=104.5,w=81,h=7},
{i=63,p=62,k="F",n="Track",cx=40.5,cy=3.5,w=81,h=7,bg={0,0,0,0},stroke={0,0,0,0,1.5,"O"},corner=11},
{i=64,p=62,k="F",n="Fill",cx=26.5,cy=3.5,w=53,h=7,grad={rot=90,keys={{0,218,250,25,0},{1,106,241,5,0}}},stroke={255,255,255,0.7,1.5,"I"},corner=11},
{i=65,p=61,k="F",n="Splat",cx=52.5,cy=54.1,w=99,h=79.1},
{i=66,p=65,k="L",n="RimEdge",img="R35",cx=55.1,cy=40,w=88,h=86},
{i=67,p=65,k="L",n="Rim",img="R36",cx=55.1,cy=40,w=84,h=82},
{i=68,p=65,k="L",n="Body",img="R37",cx=53.9,cy=39.4,w=74,h=74},
{i=69,p=65,k="F",n="Well",cx=50.5,cy=38.9,w=35,h=35,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,3,"O"},corner=31,clip=1},
{i=70,p=69,k="L",n="Avatar",img="R38",cx=18,cy=28,w=58,h=58},
{i=71,p=65,k="L",n="Drop1",img="R39",cx=5,cy=49.9,w=14,h=15},
{i=72,p=65,k="L",n="Drop2",img="R40",cx=21,cy=72.9,w=14,h=15},
{i=73,p=65,k="L",n="Drop3",img="R41",cx=73,cy=71.9,w=14,h=15},
{i=74,p=65,k="L",n="Drop4",img="R42",cx=94,cy=31.9,w=14,h=15},
{i=75,p=61,k="T",n="Rank",cx=33,cy=18.5,w=46.4,h=27.7,ts=27.7,t="#4",tstroke={10,7,18,0,2.7},tshadow={0,2,10,7,18,0}},
{i=76,p=61,k="T",n="Kills",cx=53.5,cy=127.5,w=64,h=37,ts=37,t="31",tstroke={10,7,18,0,3.6},tshadow={0,2,10,7,18,0}},
{i=77,p=28,k="F",n="Ally1",cx=594,cy=76.5,w=108,h=147},
{i=78,p=77,k="F",n="HP",cx=53.5,cy=104.5,w=81,h=7},
{i=79,p=78,k="F",n="Track",cx=40.5,cy=3.5,w=81,h=7,bg={0,0,0,0},stroke={0,0,0,0,1.5,"O"},corner=11},
{i=80,p=78,k="F",n="Fill",cx=26.5,cy=3.5,w=53,h=7,grad={rot=90,keys={{0,218,250,25,0},{1,106,241,5,0}}},stroke={255,255,255,0.7,1.5,"I"},corner=11},
{i=81,p=77,k="F",n="Splat",cx=52.5,cy=54.1,w=99,h=79.1},
{i=82,p=81,k="L",n="RimEdge",img="R44",cx=55.1,cy=40,w=88,h=86},
{i=83,p=81,k="L",n="Rim",img="R45",cx=55.1,cy=40,w=84,h=82},
{i=84,p=81,k="L",n="Body",img="R46",cx=53.9,cy=39.4,w=74,h=74},
{i=85,p=81,k="F",n="Well",cx=50.5,cy=38.9,w=35,h=35,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,3,"O"},corner=31,clip=1},
{i=86,p=85,k="L",n="Avatar",img="R47",cx=18,cy=28,w=58,h=58},
{i=87,p=81,k="L",n="Drop1",img="R48",cx=5,cy=49.9,w=14,h=15},
{i=88,p=81,k="L",n="Drop2",img="R49",cx=21,cy=72.9,w=14,h=15},
{i=89,p=81,k="L",n="Drop3",img="R50",cx=73,cy=71.9,w=14,h=15},
{i=90,p=81,k="L",n="Drop4",img="R51",cx=94,cy=31.9,w=14,h=15},
{i=91,p=77,k="T",n="Rank",cx=33,cy=18.5,w=46.4,h=27.7,ts=27.7,t="#1",tstroke={10,7,18,0,2.7},tshadow={0,2,10,7,18,0}},
{i=92,p=77,k="T",n="Kills",cx=53.5,cy=127.5,w=64,h=37,ts=37,t="31",tstroke={10,7,18,0,3.6},tshadow={0,2,10,7,18,0}},
{i=93,p=28,k="F",n="Ally2",cx=486,cy=76.5,w=108,h=147},
{i=94,p=93,k="F",n="HP",cx=53.5,cy=104.5,w=81,h=7},
{i=95,p=94,k="F",n="Track",cx=40.5,cy=3.5,w=81,h=7,bg={0,0,0,0},stroke={0,0,0,0,1.5,"O"},corner=11},
{i=96,p=94,k="F",n="Fill",cx=26.5,cy=3.5,w=53,h=7,grad={rot=90,keys={{0,218,250,25,0},{1,106,241,5,0}}},stroke={255,255,255,0.7,1.5,"I"},corner=11},
{i=97,p=93,k="F",n="Splat",cx=52.5,cy=54.1,w=99,h=79.1},
{i=98,p=97,k="L",n="RimEdge",img="R53",cx=55.1,cy=40,w=88,h=86},
{i=99,p=97,k="L",n="Rim",img="R54",cx=55.1,cy=40,w=84,h=82},
{i=100,p=97,k="L",n="Body",img="R55",cx=53.9,cy=39.4,w=74,h=74},
{i=101,p=97,k="F",n="Well",cx=50.5,cy=38.9,w=35,h=35,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,3,"O"},corner=31,clip=1},
{i=102,p=101,k="L",n="Avatar",img="R56",cx=18,cy=28,w=58,h=58},
{i=103,p=97,k="L",n="Drop1",img="R57",cx=5,cy=49.9,w=14,h=15},
{i=104,p=97,k="L",n="Drop2",img="R58",cx=21,cy=72.9,w=14,h=15},
{i=105,p=97,k="L",n="Drop3",img="R59",cx=73,cy=71.9,w=14,h=15},
{i=106,p=97,k="L",n="Drop4",img="R60",cx=94,cy=31.9,w=14,h=15},
{i=107,p=93,k="T",n="Rank",cx=33.5,cy=18.5,w=46.4,h=27.7,ts=27.7,t="#2",tstroke={10,7,18,0,2.7},tshadow={0,2,10,7,18,0}},
{i=108,p=93,k="T",n="Kills",cx=53.5,cy=127.5,w=64,h=37,ts=37,t="31",tstroke={10,7,18,0,3.6},tshadow={0,2,10,7,18,0}},
{i=109,p=28,k="F",n="Ally6",cx=54,cy=76.5,w=108,h=147},
{i=110,p=109,k="F",n="HP",cx=53.5,cy=104.5,w=81,h=7},
{i=111,p=110,k="F",n="Track",cx=40.5,cy=3.5,w=81,h=7,bg={0,0,0,0},stroke={0,0,0,0,1.5,"O"},corner=11},
{i=112,p=110,k="F",n="Fill",cx=26.5,cy=3.5,w=53,h=7,grad={rot=90,keys={{0,218,250,25,0},{1,106,241,5,0}}},stroke={255,255,255,0.7,1.5,"I"},corner=11},
{i=113,p=109,k="F",n="Splat",cx=52.5,cy=54.1,w=99,h=79.1},
{i=114,p=113,k="L",n="RimEdge",img="R62",cx=55.1,cy=40,w=88,h=86},
{i=115,p=113,k="L",n="Rim",img="R63",cx=55.1,cy=40,w=84,h=82},
{i=116,p=113,k="L",n="Body",img="R64",cx=53.9,cy=39.4,w=74,h=74},
{i=117,p=113,k="F",n="Well",cx=50.5,cy=38.9,w=35,h=35,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,3,"O"},corner=31,clip=1},
{i=118,p=117,k="L",n="Avatar",img="R65",cx=18,cy=28,w=58,h=58},
{i=119,p=113,k="L",n="Drop1",img="R66",cx=5,cy=49.9,w=14,h=15},
{i=120,p=113,k="L",n="Drop2",img="R67",cx=21,cy=72.9,w=14,h=15},
{i=121,p=113,k="L",n="Drop3",img="R68",cx=73,cy=71.9,w=14,h=15},
{i=122,p=113,k="L",n="Drop4",img="R69",cx=94,cy=31.9,w=14,h=15},
{i=123,p=109,k="T",n="Rank",cx=33,cy=18.5,w=46.4,h=27.7,ts=27.7,t="#10",tstroke={10,7,18,0,2.7},tshadow={0,2,10,7,18,0}},
{i=124,p=109,k="T",n="Kills",cx=53.5,cy=127.5,w=64,h=37,ts=37,t="31",tstroke={10,7,18,0,3.6},tshadow={0,2,10,7,18,0}},
{i=125,p=21,k="F",n="Enemy",cx=1180,cy=76.5,w=648,h=147},
{i=126,p=125,k="F",n="Enemy1",cx=54,cy=73.5,w=108,h=147},
{i=127,p=126,k="F",n="HP",cx=53.5,cy=104.5,w=81,h=7},
{i=128,p=127,k="F",n="Track",cx=40.5,cy=3.5,w=81,h=7,bg={0,0,0,0},stroke={0,0,0,0,1.5,"O"},corner=11},
{i=129,p=127,k="F",n="Fill",cx=26.5,cy=3.5,w=53,h=7,grad={rot=90,keys={{0,218,250,25,0},{1,106,241,5,0}}},stroke={255,255,255,0.7,1.5,"I"},corner=11},
{i=130,p=126,k="F",n="Splat",cx=55,cy=54.1,w=96,h=79.1},
{i=131,p=130,k="L",n="RimEdge",img="R71",cx=51.1,cy=40,w=88,h=86},
{i=132,p=130,k="L",n="Rim",img="R72",cx=51.1,cy=40,w=84,h=82},
{i=133,p=130,k="L",n="Body",img="R73",cx=49.9,cy=39.4,w=74,h=74},
{i=134,p=130,k="F",n="Well",cx=46.5,cy=38.9,w=35,h=35,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,3,"O"},corner=31,clip=1},
{i=135,p=134,k="L",n="Avatar",img="R74",cx=18,cy=28,w=58,h=58},
{i=136,p=130,k="L",n="Drop2",img="R75",cx=17,cy=72.9,w=14,h=15},
{i=137,p=130,k="L",n="Drop4",img="R76",cx=91,cy=34.9,w=14,h=15},
{i=138,p=130,k="L",n="Drop3",img="R77",cx=69,cy=73.9,w=14,h=15},
{i=139,p=130,k="L",n="Drop1",img="R78",cx=5,cy=45.9,w=14,h=15},
{i=140,p=126,k="T",n="Rank",cx=33,cy=18.5,w=46.4,h=27.7,ts=27.7,t="#1",tstroke={10,7,18,0,2.7},tshadow={0,2,10,7,18,0}},
{i=141,p=126,k="T",n="Kills",cx=53.5,cy=127.5,w=64,h=37,ts=37,t="31",tstroke={10,7,18,0,3.6},tshadow={0,2,10,7,18,0}},
{i=142,p=125,k="F",n="Enemy2",cx=162,cy=73.5,w=108,h=147},
{i=143,p=142,k="F",n="HP",cx=53.5,cy=104.5,w=81,h=7},
{i=144,p=143,k="F",n="Track",cx=40.5,cy=3.5,w=81,h=7,bg={0,0,0,0},stroke={0,0,0,0,1.5,"O"},corner=11},
{i=145,p=143,k="F",n="Fill",cx=26.5,cy=3.5,w=53,h=7,grad={rot=90,keys={{0,218,250,25,0},{1,106,241,5,0}}},stroke={255,255,255,0.7,1.5,"I"},corner=11},
{i=146,p=142,k="F",n="Splat",cx=55,cy=54.1,w=96,h=79.1},
{i=147,p=146,k="L",n="RimEdge",img="R80",cx=51.1,cy=40,w=88,h=86},
{i=148,p=146,k="L",n="Rim",img="R81",cx=51.1,cy=40,w=84,h=82},
{i=149,p=146,k="L",n="Body",img="R82",cx=49.9,cy=39.4,w=74,h=74},
{i=150,p=146,k="F",n="Well",cx=46.5,cy=38.9,w=35,h=35,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,3,"O"},corner=31,clip=1},
{i=151,p=150,k="L",n="Avatar",img="R83",cx=18,cy=28,w=58,h=58},
{i=152,p=146,k="L",n="Drop2",img="R84",cx=17,cy=72.9,w=14,h=15},
{i=153,p=146,k="L",n="Drop4",img="R85",cx=91,cy=34.9,w=14,h=15},
{i=154,p=146,k="L",n="Drop3",img="R86",cx=69,cy=73.9,w=14,h=15},
{i=155,p=146,k="L",n="Drop1",img="R87",cx=5,cy=45.9,w=14,h=15},
{i=156,p=142,k="T",n="Rank",cx=33.5,cy=18.5,w=46.4,h=27.7,ts=27.7,t="#2",tstroke={10,7,18,0,2.7},tshadow={0,2,10,7,18,0}},
{i=157,p=142,k="T",n="Kills",cx=53.5,cy=127.5,w=64,h=37,ts=37,t="31",tstroke={10,7,18,0,3.6},tshadow={0,2,10,7,18,0}},
{i=158,p=125,k="F",n="Enemy3",cx=270,cy=73.5,w=108,h=147},
{i=159,p=158,k="F",n="HP",cx=53.5,cy=104.5,w=81,h=7},
{i=160,p=159,k="F",n="Track",cx=40.5,cy=3.5,w=81,h=7,bg={0,0,0,0},stroke={0,0,0,0,1.5,"O"},corner=11},
{i=161,p=159,k="F",n="Fill",cx=26.5,cy=3.5,w=53,h=7,grad={rot=90,keys={{0,218,250,25,0},{1,106,241,5,0}}},stroke={255,255,255,0.7,1.5,"I"},corner=11},
{i=162,p=158,k="F",n="Splat",cx=55,cy=54.1,w=96,h=79.1},
{i=163,p=162,k="L",n="RimEdge",img="R89",cx=51.1,cy=40,w=88,h=86},
{i=164,p=162,k="L",n="Rim",img="R90",cx=51.1,cy=40,w=84,h=82},
{i=165,p=162,k="L",n="Body",img="R91",cx=49.9,cy=39.4,w=74,h=74},
{i=166,p=162,k="F",n="Well",cx=46.5,cy=38.9,w=35,h=35,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,3,"O"},corner=31,clip=1},
{i=167,p=166,k="L",n="Avatar",img="R92",cx=18,cy=28,w=58,h=58},
{i=168,p=162,k="L",n="Drop2",img="R93",cx=17,cy=72.9,w=14,h=15},
{i=169,p=162,k="L",n="Drop4",img="R94",cx=91,cy=34.9,w=14,h=15},
{i=170,p=162,k="L",n="Drop3",img="R95",cx=69,cy=73.9,w=14,h=15},
{i=171,p=162,k="L",n="Drop1",img="R96",cx=5,cy=45.9,w=14,h=15},
{i=172,p=158,k="T",n="Rank",cx=33.5,cy=18.5,w=46.4,h=27.7,ts=27.7,t="#3",tstroke={10,7,18,0,2.7},tshadow={0,2,10,7,18,0}},
{i=173,p=158,k="T",n="Kills",cx=53.5,cy=127.5,w=64,h=37,ts=37,t="31",tstroke={10,7,18,0,3.6},tshadow={0,2,10,7,18,0}},
{i=174,p=125,k="F",n="Enemy4",cx=378,cy=73.5,w=108,h=147},
{i=175,p=174,k="F",n="HP",cx=53.5,cy=104.5,w=81,h=7},
{i=176,p=175,k="F",n="Track",cx=40.5,cy=3.5,w=81,h=7,bg={0,0,0,0},stroke={0,0,0,0,1.5,"O"},corner=11},
{i=177,p=175,k="F",n="Fill",cx=26.5,cy=3.5,w=53,h=7,grad={rot=90,keys={{0,218,250,25,0},{1,106,241,5,0}}},stroke={255,255,255,0.7,1.5,"I"},corner=11},
{i=178,p=174,k="F",n="Splat",cx=55,cy=54.1,w=96,h=79.1},
{i=179,p=178,k="L",n="RimEdge",img="R98",cx=51.1,cy=40,w=88,h=86},
{i=180,p=178,k="L",n="Rim",img="R99",cx=51.1,cy=40,w=84,h=82},
{i=181,p=178,k="L",n="Body",img="R100",cx=49.9,cy=39.4,w=74,h=74},
{i=182,p=178,k="F",n="Well",cx=46.5,cy=38.9,w=35,h=35,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,3,"O"},corner=31,clip=1},
{i=183,p=182,k="L",n="Avatar",img="R101",cx=18,cy=28,w=58,h=58},
{i=184,p=178,k="L",n="Drop2",img="R102",cx=17,cy=72.9,w=14,h=15},
{i=185,p=178,k="L",n="Drop4",img="R103",cx=91,cy=34.9,w=14,h=15},
{i=186,p=178,k="L",n="Drop3",img="R104",cx=69,cy=73.9,w=14,h=15},
{i=187,p=178,k="L",n="Drop1",img="R105",cx=5,cy=45.9,w=14,h=15},
{i=188,p=174,k="T",n="Rank",cx=33,cy=18.5,w=46.4,h=27.7,ts=27.7,t="#4",tstroke={10,7,18,0,2.7},tshadow={0,2,10,7,18,0}},
{i=189,p=174,k="T",n="Kills",cx=53.5,cy=127.5,w=64,h=37,ts=37,t="31",tstroke={10,7,18,0,3.6},tshadow={0,2,10,7,18,0}},
{i=190,p=125,k="F",n="Enemy5",cx=486,cy=73.5,w=108,h=147},
{i=191,p=190,k="F",n="HP",cx=53.5,cy=104.5,w=81,h=7},
{i=192,p=191,k="F",n="Track",cx=40.5,cy=3.5,w=81,h=7,bg={0,0,0,0},stroke={0,0,0,0,1.5,"O"},corner=11},
{i=193,p=191,k="F",n="Fill",cx=26.5,cy=3.5,w=53,h=7,grad={rot=90,keys={{0,218,250,25,0},{1,106,241,5,0}}},stroke={255,255,255,0.7,1.5,"I"},corner=11},
{i=194,p=190,k="F",n="Splat",cx=55,cy=54.1,w=96,h=79.1},
{i=195,p=194,k="L",n="RimEdge",img="R107",cx=51.1,cy=40,w=88,h=86},
{i=196,p=194,k="L",n="Rim",img="R108",cx=51.1,cy=40,w=84,h=82},
{i=197,p=194,k="L",n="Body",img="R109",cx=49.9,cy=39.4,w=74,h=74},
{i=198,p=194,k="F",n="Well",cx=46.5,cy=38.9,w=35,h=35,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,3,"O"},corner=31,clip=1},
{i=199,p=198,k="L",n="Avatar",img="R110",cx=18,cy=28,w=58,h=58},
{i=200,p=194,k="L",n="Drop2",img="R111",cx=17,cy=72.9,w=14,h=15},
{i=201,p=194,k="L",n="Drop4",img="R112",cx=91,cy=34.9,w=14,h=15},
{i=202,p=194,k="L",n="Drop3",img="R113",cx=69,cy=73.9,w=14,h=15},
{i=203,p=194,k="L",n="Drop1",img="R114",cx=5,cy=45.9,w=14,h=15},
{i=204,p=190,k="T",n="Rank",cx=33,cy=18.5,w=46.4,h=27.7,ts=27.7,t="#10",tstroke={10,7,18,0,2.7},tshadow={0,2,10,7,18,0}},
{i=205,p=190,k="T",n="Kills",cx=53.5,cy=127.5,w=64,h=37,ts=37,t="31",tstroke={10,7,18,0,3.6},tshadow={0,2,10,7,18,0}},
{i=206,p=125,k="F",n="Enemy6",cx=594,cy=73.5,w=108,h=147},
{i=207,p=206,k="F",n="HP",cx=53.5,cy=104.5,w=81,h=7},
{i=208,p=207,k="F",n="Track",cx=40.5,cy=3.5,w=81,h=7,bg={0,0,0,0},stroke={0,0,0,0,1.5,"O"},corner=11},
{i=209,p=207,k="F",n="Fill",cx=26.5,cy=3.5,w=53,h=7,grad={rot=90,keys={{0,218,250,25,0},{1,106,241,5,0}}},stroke={255,255,255,0.7,1.5,"I"},corner=11},
{i=210,p=206,k="F",n="Splat",cx=55,cy=54.1,w=96,h=79.1},
{i=211,p=210,k="L",n="RimEdge",img="R116",cx=51.1,cy=40,w=88,h=86},
{i=212,p=210,k="L",n="Rim",img="R117",cx=51.1,cy=40,w=84,h=82},
{i=213,p=210,k="L",n="Body",img="R118",cx=49.9,cy=39.4,w=74,h=74},
{i=214,p=210,k="F",n="Well",cx=46.5,cy=38.9,w=35,h=35,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,3,"O"},corner=31,clip=1},
{i=215,p=214,k="L",n="Avatar",img="R119",cx=18,cy=28,w=58,h=58},
{i=216,p=210,k="L",n="Drop2",img="R120",cx=17,cy=72.9,w=14,h=15},
{i=217,p=210,k="L",n="Drop4",img="R121",cx=91,cy=34.9,w=14,h=15},
{i=218,p=210,k="L",n="Drop3",img="R122",cx=69,cy=73.9,w=14,h=15},
{i=219,p=210,k="L",n="Drop1",img="R123",cx=5,cy=45.9,w=14,h=15},
{i=220,p=206,k="T",n="Rank",cx=33,cy=18.5,w=46.4,h=27.7,ts=27.7,t="#10",tstroke={10,7,18,0,2.7},tshadow={0,2,10,7,18,0}},
{i=221,p=206,k="T",n="Kills",cx=53.5,cy=127.5,w=64,h=37,ts=37,t="31",tstroke={10,7,18,0,3.6},tshadow={0,2,10,7,18,0}},
{i=222,p=0,k="F",n="CoinFeed",cx=945.6,cy=860,w=257.3,h=70.1},
{i=223,p=222,k="F",n="Line1",cx=129.5,cy=16.3,w=186.1,h=30.7},
{i=224,p=223,k="F",n="Icon",cx=17.3,cy=15.4,w=34.6,h=30.7},
{i=225,p=224,k="L",n="Art",img="R124",cx=17.5,cy=16.5,w=37,h=35},
{i=226,p=223,k="T",n="Text",cx=197.85,cy=16.7,w=320,h=25.1,ts=25.1,grad={rot=90,keys={{0,255,255,255,0},{1,241,226,216,0}}},ax="L",t="[+75 Coins] Kill",tstroke={0,0,0,0.72,1},tshadow={0,1.8,0,0,0,0.58}},
{i=227,p=222,k="F",n="Line2",cx=125.8,cy=52.8,w=251.6,h=32.6},
{i=228,p=227,k="F",n="Icon",cx=16.3,cy=16.3,w=32.6,h=32.6},
{i=229,p=228,k="L",n="Art",img="R125",cx=16.5,cy=17,w=35,h=36},
{i=230,p=227,k="T",n="Text",cx=201.55,cy=16.5,w=320,h=24.7,ts=24.7,grad={rot=90,keys={{0,255,255,255,0},{1,241,226,216,0}}},ax="L",t="[+25 Coins] Headshot",tstroke={0,0,0,0.72,1},tshadow={0,1.8,0,0,0,0.58}},
{i=231,p=0,k="F",n="GunSlots",cx=1615.5,cy=966,w=529,h=110},
{i=232,p=231,k="B",n="Slot3",cx=474,cy=55,w=110,h=110},
{i=233,p=232,k="L",n="Base",r=-90,img="R126",cx=55,cy=55,w=112,h=112},
{i=234,p=232,k="L",n="Render",r=-12,cx=57.2,cy=28.6,w=132,h=136.4,fill="6449d453:FILL",img="R127"},
{i=237,p=231,k="B",n="Slot2",cx=351,cy=60,w=100,h=100},
{i=238,p=237,k="L",n="Base",r=-90,img="R128",cx=50,cy=50,w=102,h=102},
{i=239,p=237,k="L",n="Render",r=-12,cx=52,cy=26,w=120,h=124,fill="6449d453:FILL",img="R129"},
{i=242,p=231,k="B",n="Slot1",cx=233,cy=60,w=100,h=100},
{i=243,p=242,k="L",n="Base",r=-90,img="R130",cx=50,cy=50,w=102,h=102},
{i=244,p=242,k="L",n="Render",r=-12,cx=52,cy=26,w=120,h=124,fill="6449d453:FILL",img="R131"},
{i=247,p=231,k="F",n="WeaponName",cx=-38,cy=95.5,w=420,h=29},
{i=248,p=247,k="F",n="Legendary",cx=210,cy=14.5,w=420,h=29},
{i=249,p=248,k="L",n="Bar",img="R132",cx=334,cy=18.5,w=204,h=39},
{i=250,p=248,k="T",n="Text",cx=217.15,cy=14.3,w=420,h=27.4,ts=27.4,grad={rot=0,keys={{0,255,234,0,0},{0.5,255,128,0,0},{1,255,234,0,0}}},ax="R",t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=251,p=247,k="F",n="Epic",v=0,cx=210,cy=14.5,w=420,h=29},
{i=252,p=251,k="L",n="Bar",img="R133",cx=334,cy=18.5,w=204,h=39},
{i=253,p=251,k="T",n="Text",cx=217.15,cy=14.3,w=420,h=27.4,ts=27.4,grad={rot=0,keys={{0,255,0,238,0},{0.5,153,0,255,0},{1,255,0,238,0}}},ax="R",t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=254,p=247,k="F",n="Rare",v=0,cx=210,cy=14.5,w=420,h=29},
{i=255,p=254,k="L",n="Bar",img="R134",cx=334,cy=18.5,w=204,h=39},
{i=256,p=254,k="T",n="Text",cx=217.15,cy=14.3,w=420,h=27.4,ts=27.4,grad={rot=0,keys={{0,110,255,243,0},{0.5,0,149,255,0},{1,110,255,243,0}}},ax="R",t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=257,p=247,k="F",n="Uncommon",v=0,cx=210,cy=14.5,w=420,h=29},
{i=258,p=257,k="L",n="Bar",img="R135",cx=334,cy=18.5,w=204,h=39},
{i=259,p=257,k="T",n="Text",cx=217.15,cy=14.3,w=420,h=27.4,ts=27.4,grad={rot=0,keys={{0,112,255,145,0},{0.5,0,188,44,0},{1,112,255,145,0}}},ax="R",t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=260,p=247,k="F",n="Common",v=0,cx=210,cy=14.5,w=420,h=29},
{i=261,p=260,k="L",n="Bar",img="R136",cx=334,cy=18.5,w=204,h=39},
{i=262,p=260,k="T",n="Text",cx=217.15,cy=14.3,w=420,h=27.4,ts=27.4,grad={rot=0,keys={{0,255,255,255,0},{0.5,156,156,156,0},{1,224,224,224,0}}},ax="R",t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=389,p=231,k="F",n="Numbers",cx=264.5,cy=55,w=529,h=110},
{i=386,p=389,k="T",n="Num1",cx=271,cy=27,w=20,h=23.1,ts=23.1,t="1",tstroke={10,7,18,0,2.5},tshadow={0,1,0,0,0,0.4}},
{i=387,p=389,k="T",n="Num2",cx=387.5,cy=27,w=20,h=23.1,ts=23.1,t="2",tstroke={10,7,18,0,2.5},tshadow={0,1,0,0,0,0.4}},
{i=388,p=389,k="T",n="Num3",cx=515.5,cy=17,w=20,h=23.1,ts=23.1,t="3",tstroke={10,7,18,0,2.5},tshadow={0,1,0,0,0,0.4}},
{i=263,p=0,k="F",n="Version",cx=945.1,cy=1055.5,w=328,h=24},
{i=264,p=263,k="T",n="Label",cx=164,cy=12.1,w=520,h=23.1,ts=23.1,color={0,0,0,0.62},t="v12544 (BETA) • United States • 31ms"},
{i=265,p=0,k="F",n="Player",cx=214,cy=830,w=400,h=382},
{i=266,p=265,k="L",n="Track",tint={46,46,46},img="R137",cx=200,cy=357.1,w=402,h=52},
{i=267,p=265,k="L",n="Trail",tint={185,253,129},img="R138",cx=167.5,cy=357.1,w=337,h=52},
{i=268,p=265,k="L",n="Fill",tint={154,251,74},img="R139",cx=158,cy=357.1,w=318,h=52},
{i=269,p=265,k="T",n="Cur",cx=37.8,cy=357.1,w=49.6,h=28.9,ts=28.9,ax="L",t="200",tshadow={0,0,0,0,0,0}},
{i=270,p=265,k="T",n="Slash",cx=64.9,cy=357.1,w=17.8,h=28.9,ts=28.9,ax="L",t="/",tshadow={0,0,0,0,0,0}},
{i=271,p=265,k="T",n="Max",cx=93.8,cy=357.1,w=49.6,h=28.9,ts=28.9,ax="L",t="200",tshadow={0,0,0,0,0,0}},
{i=272,p=265,k="F",n="MapCard",cx=125,cy=166,w=250,h=332},
{i=273,p=272,k="L",n="Card",img="R140",cx=125,cy=169.5,w=252,h=327},
{i=274,p=272,k="F",n="Pill",cx=126.5,cy=25,w=187,h=50,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,2.57,"O"},corner=26,clip=1},
{i=275,p=274,k="F",n="Outline",cx=93.5,cy=25,w=184.4,h=47.4,stroke={255,255,255,0.9,1.28,"O"},corner=71},
{i=276,p=275,k="T",n="MAP",cx=119.2,cy=23.7,w=81.4,h=40.4,ts=40.4,t="MAP",tstroke={0,0,0,0,4}},
{i=277,p=272,k="F",n="Key",cx=55,cy=25,w=48,h=50},
{i=278,p=277,k="F",n="Keycap",cx=24,cy=25,w=48,h=50,grad={rot=90,keys={{0,255,255,255,0},{1,222,218,240,0}}},stroke={10,7,18,0,3,"O"},corner=10,shadows={{0,3,0,0,93,86,126,0,0}}},
{i=279,p=278,k="T",n="Key",cx=24,cy=25,w=27.3,h=30,ts=30,color={28,23,51,0},t="M"},
{i=280,p=0,k="F",n="Countdown",cx=945.5,cy=223.5,w=175,h=175},
{i=281,p=280,k="T",n="Count",cx=87.6,cy=87,w=104.7,h=115.5,ts=115.5,t="10",tstroke={10,7,18,0,8},tshadow={0,4,10,7,18,0}},
{i=282,p=280,k="L",n="Ring",tint={216,255,202},img="R141",cx=87.5,cy=87.5,w=217,h=217},
{i=283,p=0,k="L",n="IncomingShot",img="R142",cx=946,cy=472.5,w=302,h=77},
{i=284,p=0,k="F",n="Leading",cx=102,cy=77.9,w=184,h=97.8},
{i=285,p=284,k="F",n="Bg",cx=92,cy=48.9,w=175,h=60,r=-13,grad={rot=90,keys={{0,225,255,152,0},{0.5,175,255,0,0},{1,114,204,0,0}}},corner=19},
{i=286,p=284,k="T",n="Label",cx=92,cy=48.4,w=134.4,h=37,r=-13,ts=37,t="Leading!",tstroke={10,7,18,0,3.6},tshadow={0,2,10,7,18,0}},
{i=287,p=0,k="F",n="Callout",cx=957,cy=356.5,w=666,h=91},
{i=288,p=287,k="T",n="Team",cx=-10.7,cy=45.5,w=320,h=86.6,ts=86.6,grad={rot=90,keys={{0,255,138,240,0},{0.5,255,71,231,0},{1,246,3,214,0}}},ax="R",t="Pink",tshadow={0,2,110,0,96,0.25}},
{i=289,p=287,k="T",n="Rest",cx=575.3,cy=45.5,w=900,h=86.6,ts=86.6,ax="L",t="Took Your Flag!",tshadow={0,2,10,7,18,0.25}},
{i=290,p=0,k="F",n="Abilities",cx=946,cy=966,w=364,h=110},
{i=291,p=290,k="B",n="AbilityX",cx=55,cy=55,w=110,h=110},
{i=293,p=291,k="L",n="Base",r=-90,img="R143",cx=55,cy=55,w=112,h=112},
{i=377,p=291,k="F",n="Clip",cx=55,cy=55,w=110,h=110,corner=5,clip=1},
{i=378,p=377,k="F",n="Cooldown",cx=55,cy=69.5,w=110,h=81,grad={rot=90,keys={{0,38,38,38,0.25},{1,11,11,11,0.25}}},corner=5},
{i=379,p=291,k="L",n="Icon",cx=55,cy=24,w=126,h=116},
{i=294,p=291,k="F",n="Names",cx=54.5,cy=89.5,w=87,h=15},
{i=295,p=294,k="F",n="Legendary",v=0,cx=43.5,cy=10.5,w=87,h=15},
{i=298,p=294,k="F",n="Epic",v=0,cx=43.5,cy=7.5,w=87,h=15},
{i=301,p=294,k="F",n="Rare",v=0,cx=43.5,cy=7.5,w=87,h=15},
{i=304,p=294,k="F",n="Uncommon",v=0,cx=43.5,cy=7.5,w=87,h=15},
{i=307,p=294,k="F",n="Common",cx=43.5,cy=7.5,w=87,h=15},
{i=296,p=295,k="L",n="Bar",img="R144",cx=43.5,cy=10,w=119,h=36},
{i=297,p=295,k="T",n="Text",cx=43.5,cy=7.3,w=96.2,h=13.9,ts=13.9,grad={rot=0,keys={{0,255,234,0,0},{0.5,255,128,0,0},{1,255,234,0,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1},tshadow={0,2,0,0,0,0.58}},
{i=299,p=298,k="L",n="Bar",img="R145",cx=43.5,cy=10,w=119,h=36},
{i=300,p=298,k="T",n="Text",cx=43.5,cy=7.3,w=96.2,h=13.9,ts=13.9,grad={rot=0,keys={{0,255,0,238,0},{0.5,153,0,255,0},{1,255,0,238,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1},tshadow={0,2,0,0,0,0.58}},
{i=302,p=301,k="L",n="Bar",img="R146",cx=43.5,cy=10,w=119,h=36},
{i=303,p=301,k="T",n="Text",cx=43.5,cy=7.3,w=96.2,h=13.9,ts=13.9,grad={rot=0,keys={{0,110,255,243,0},{0.5,0,149,255,0},{1,110,255,243,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=305,p=304,k="L",n="Bar",img="R147",cx=43.5,cy=10,w=119,h=36},
{i=306,p=304,k="T",n="Text",cx=43.5,cy=7.3,w=96.2,h=13.9,ts=13.9,grad={rot=0,keys={{0,112,255,145,0},{0.5,0,188,44,0},{1,112,255,145,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=308,p=307,k="L",n="Bar",img="R148",cx=43.5,cy=10,w=119,h=36},
{i=309,p=307,k="T",n="Text",cx=43.5,cy=7.3,w=96.2,h=13.9,ts=13.9,grad={rot=0,keys={{0,255,255,255,0},{0.5,156,156,156,0},{1,224,224,224,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=313,p=291,k="T",n="Count",cx=54.5,cy=54.5,w=64,h=40.4,ts=40.4,t="7",tstroke={10,7,18,0,2.5}},
{i=310,p=291,k="T",n="Key",cx=96.5,cy=14.5,w=24,h=23.1,ts=23.1,t="X",tstroke={10,7,18,0,2.5}},
{i=314,p=290,k="B",n="AbilityG",cx=182,cy=55,w=110,h=110},
{i=316,p=314,k="L",n="Base",r=-90,img="R149",cx=55,cy=55,w=112,h=112},
{i=380,p=314,k="F",n="Clip",cx=55,cy=55,w=110,h=110,corner=5,clip=1},
{i=381,p=380,k="F",n="Cooldown",cx=55,cy=55,w=110,h=110,grad={rot=90,keys={{0,38,38,38,0.25},{1,11,11,11,0.25}}},corner=5},
{i=382,p=314,k="L",n="Icon",cx=55,cy=24,w=126,h=116},
{i=317,p=314,k="F",n="Names",cx=54.5,cy=89.5,w=87,h=15},
{i=318,p=317,k="F",n="Legendary",v=0,cx=43.5,cy=10.5,w=87,h=15},
{i=321,p=317,k="F",n="Epic",v=0,cx=43.5,cy=7.5,w=87,h=15},
{i=324,p=317,k="F",n="Rare",v=0,cx=43.5,cy=7.5,w=87,h=15},
{i=327,p=317,k="F",n="Uncommon",v=0,cx=43.5,cy=7.5,w=87,h=15},
{i=330,p=317,k="F",n="Common",cx=43.5,cy=7.5,w=87,h=15},
{i=319,p=318,k="L",n="Bar",img="R150",cx=43.5,cy=10,w=119,h=36},
{i=320,p=318,k="T",n="Text",cx=43.5,cy=7.3,w=96.2,h=13.9,ts=13.9,grad={rot=0,keys={{0,255,234,0,0},{0.5,255,128,0,0},{1,255,234,0,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1},tshadow={0,2,0,0,0,0.58}},
{i=322,p=321,k="L",n="Bar",img="R151",cx=43.5,cy=10,w=119,h=36},
{i=323,p=321,k="T",n="Text",cx=43.5,cy=7.3,w=96.2,h=13.9,ts=13.9,grad={rot=0,keys={{0,255,0,238,0},{0.5,153,0,255,0},{1,255,0,238,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1},tshadow={0,2,0,0,0,0.58}},
{i=325,p=324,k="L",n="Bar",img="R152",cx=43.5,cy=10,w=119,h=36},
{i=326,p=324,k="T",n="Text",cx=43.5,cy=7.3,w=96.2,h=13.9,ts=13.9,grad={rot=0,keys={{0,110,255,243,0},{0.5,0,149,255,0},{1,110,255,243,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=328,p=327,k="L",n="Bar",img="R153",cx=43.5,cy=10,w=119,h=36},
{i=329,p=327,k="T",n="Text",cx=43.5,cy=7.3,w=96.2,h=13.9,ts=13.9,grad={rot=0,keys={{0,112,255,145,0},{0.5,0,188,44,0},{1,112,255,145,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=331,p=330,k="L",n="Bar",img="R154",cx=43.5,cy=10,w=119,h=36},
{i=332,p=330,k="T",n="Text",cx=43.5,cy=7.3,w=96.2,h=13.9,ts=13.9,grad={rot=0,keys={{0,255,255,255,0},{0.5,156,156,156,0},{1,224,224,224,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=336,p=314,k="T",n="Count",cx=55,cy=55,w=64,h=40.4,ts=40.4,t="10",tstroke={10,7,18,0,2.5}},
{i=333,p=314,k="T",n="Key",cx=96.5,cy=14.5,w=24,h=23.1,ts=23.1,t="G",tstroke={10,7,18,0,2.5}},
{i=337,p=290,k="B",n="AbilityZ",cx=309,cy=55,w=110,h=110},
{i=339,p=337,k="L",n="Base",r=-90,img="R155",cx=55,cy=55,w=112,h=112},
{i=383,p=337,k="F",n="Clip",cx=55,cy=55,w=110,h=110,corner=5,clip=1},
{i=384,p=383,k="F",n="Cooldown",cx=55,cy=87,w=110,h=46,grad={rot=90,keys={{0,38,38,38,0.25},{1,11,11,11,0.25}}},corner=5},
{i=385,p=337,k="L",n="Icon",cx=55,cy=24,w=126,h=116},
{i=340,p=337,k="F",n="Names",cx=54.5,cy=89.5,w=87,h=15},
{i=341,p=340,k="F",n="Legendary",v=0,cx=43.5,cy=10.5,w=87,h=15},
{i=344,p=340,k="F",n="Epic",v=0,cx=43.5,cy=7.5,w=87,h=15},
{i=347,p=340,k="F",n="Rare",v=0,cx=43.5,cy=7.5,w=87,h=15},
{i=350,p=340,k="F",n="Uncommon",v=0,cx=43.5,cy=7.5,w=87,h=15},
{i=353,p=340,k="F",n="Common",cx=43.5,cy=7.5,w=87,h=15},
{i=342,p=341,k="L",n="Bar",img="R156",cx=43.5,cy=10,w=119,h=36},
{i=343,p=341,k="T",n="Text",cx=43.5,cy=7.3,w=96.2,h=13.9,ts=13.9,grad={rot=0,keys={{0,255,234,0,0},{0.5,255,128,0,0},{1,255,234,0,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1},tshadow={0,2,0,0,0,0.58}},
{i=345,p=344,k="L",n="Bar",img="R157",cx=43.5,cy=10,w=119,h=36},
{i=346,p=344,k="T",n="Text",cx=43.5,cy=7.3,w=96.2,h=13.9,ts=13.9,grad={rot=0,keys={{0,255,0,238,0},{0.5,153,0,255,0},{1,255,0,238,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1},tshadow={0,2,0,0,0,0.58}},
{i=348,p=347,k="L",n="Bar",img="R158",cx=43.5,cy=10,w=119,h=36},
{i=349,p=347,k="T",n="Text",cx=43.5,cy=7.3,w=96.2,h=13.9,ts=13.9,grad={rot=0,keys={{0,110,255,243,0},{0.5,0,149,255,0},{1,110,255,243,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=351,p=350,k="L",n="Bar",img="R159",cx=43.5,cy=10,w=119,h=36},
{i=352,p=350,k="T",n="Text",cx=43.5,cy=7.3,w=96.2,h=13.9,ts=13.9,grad={rot=0,keys={{0,112,255,145,0},{0.5,0,188,44,0},{1,112,255,145,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=354,p=353,k="L",n="Bar",img="R160",cx=43.5,cy=10,w=119,h=36},
{i=355,p=353,k="T",n="Text",cx=43.5,cy=7.3,w=96.2,h=13.9,ts=13.9,grad={rot=0,keys={{0,255,255,255,0},{0.5,156,156,156,0},{1,224,224,224,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=359,p=337,k="T",n="Count",cx=54.5,cy=54.5,w=64,h=40.4,ts=40.4,t="4",tstroke={10,7,18,0,2.5}},
{i=356,p=337,k="T",n="Key",cx=96.5,cy=14.5,w=24,h=23.1,ts=23.1,t="Z",tstroke={10,7,18,0,2.5}},
{i=360,p=0,k="F",n="KeyBar",cx=1691.8,cy=1046.1,w=374.9,h=30.3},
{i=361,p=360,k="F",n="BoardBtn",cx=42.9,cy=16.9,w=85.9,h=26.2},
{i=362,p=361,k="T",n="BoardLabel",cx=25.5,cy=14.3,w=58.1,h=23.1,ts=23.1,color={238,238,238,0},t="Score",tstroke={0,0,0,0.72,1},tshadow={0,1.5,0,0,0,0.58}},
{i=363,p=361,k="F",n="BoardKey",cx=72.9,cy=9.6,w=25.9,h=19.2,grad={rot=90,keys={{0,255,255,255,0.8},{1,255,255,255,0.96}}},stroke={255,255,255,0.25,2,"I"},corner=4,shadows={{0,2,0,0,0,0,0,0.72,0},{0,1,0,0,255,255,255,0.75,1}}},
{i=364,p=363,k="T",n="Key",cx=13,cy=10.4,w=18.8,h=8.9,ts=8.9,color={255,255,255,0.2},t="TAB"},
{i=365,p=360,k="F",n="MeleeBtn",cx=140.8,cy=14.8,w=90,h=29.6},
{i=366,p=365,k="T",n="MeleeLabel",cx=27.5,cy=17.7,w=62.3,h=23.1,ts=23.1,color={238,238,238,0},t="Melee",tstroke={0,0,0,0.72,1},tshadow={0,1.5,0,0,0,0.58}},
{i=367,p=365,k="F",n="MeleeKey",cx=77,cy=12.5,w=25.9,h=25,grad={rot=90,keys={{0,255,255,255,0},{1,203,203,203,0}}},stroke={0,0,0,0.75,1.5,"I"},corner=4,shadows={{0,2,0,0,0,0,0,0.68,0},{0,-2,0,0,0,0,0,0.78,1}}},
{i=368,p=367,k="T",n="Key",cx=13.7,cy=12.7,w=13.5,h=16.6,ts=16.6,color={90,90,90,0},t="F"},
{i=369,p=360,k="F",n="EmoteBtn",cx=237.2,cy=15.6,w=79.5,h=29.3},
{i=370,p=369,k="T",n="EmoteLabel",cx=15.3,cy=17.4,w=64,h=23.1,ts=23.1,color={238,238,238,0},ax="R",t="Emote",tstroke={0,0,0,0.72,1},tshadow={0,1.5,0,0,0,0.58}},
{i=371,p=369,k="F",n="EmoteKey",cx=66.5,cy=12,w=25.9,h=24,grad={rot=90,keys={{0,255,255,255,0.8},{1,255,255,255,0.96}}},stroke={255,255,255,0.25,2,"I"},corner=4,shadows={{0,2,0,0,0,0,0,0.72,0},{0,1,0,0,255,255,255,0.75,1}}},
{i=372,p=371,k="T",n="Key",cx=13.3,cy=12.4,w=12.5,h=14.4,ts=14.4,color={255,255,255,0.2},t="B"},
{i=373,p=360,k="F",n="MenuBtn",cx=332.3,cy=15.4,w=85.1,h=29},
{i=374,p=373,k="T",n="MenuLabel",cx=25,cy=17.1,w=57,h=23.1,ts=23.1,color={238,238,238,0},t="Menu",tstroke={0,0,0,0.72,1},tshadow={0,1.5,0,0,0,0.58}},
{i=375,p=373,k="F",n="MenuKey",cx=72.6,cy=12.5,w=25,h=25,grad={rot=90,keys={{0,255,255,255,0.8},{1,255,255,255,0.96}}},stroke={255,255,255,0.25,2,"I"},corner=4,shadows={{0,2,0,0,0,0,0,0.72,0},{0,1,0,0,255,255,255,0.75,1}}},
{i=376,p=375,k="T",n="Key",cx=13.5,cy=12.9,w=15.7,h=14.4,ts=14.4,color={255,255,255,0.2},t="K"}
}
local ASSETS = {R1="rbxassetid://86822316909898",R2="rbxassetid://140048419535020",R3="rbxassetid://139922694604094",R4="rbxassetid://83241730927113",R5="rbxassetid://83241730927113",R6="rbxassetid://85319810478113",R7="rbxassetid://83241730927113",R8="rbxassetid://86822316909898",R9="rbxassetid://139071311429958",R10="rbxassetid://113121568644691",R11="rbxassetid://94996255827922",R12="rbxassetid://94996255827922",R13="rbxassetid://79146640401218",R14="rbxassetid://94996255827922",R15="rbxassetid://138144578708548",R17="rbxassetid://83142236986858",R18="rbxassetid://79823204150780",R19="rbxassetid://102743207407274",R20="rbxassetid://78966307950911",R21="rbxassetid://126879318452923",R22="rbxassetid://126879318452923",R23="rbxassetid://126879318452923",R24="rbxassetid://126879318452923",R26="rbxassetid://83142236986858",R27="rbxassetid://79823204150780",R28="rbxassetid://102743207407274",R29="rbxassetid://78966307950911",R30="rbxassetid://126879318452923",R31="rbxassetid://126879318452923",R32="rbxassetid://126879318452923",R33="rbxassetid://126879318452923",R35="rbxassetid://83142236986858",R36="rbxassetid://79823204150780",R37="rbxassetid://102743207407274",R38="rbxassetid://78966307950911",R39="rbxassetid://126879318452923",R40="rbxassetid://126879318452923",R41="rbxassetid://126879318452923",R42="rbxassetid://126879318452923",R44="rbxassetid://83142236986858",R45="rbxassetid://79823204150780",R46="rbxassetid://102743207407274",R47="rbxassetid://78966307950911",R48="rbxassetid://126879318452923",R49="rbxassetid://126879318452923",R50="rbxassetid://126879318452923",R51="rbxassetid://126879318452923",R53="rbxassetid://83142236986858",R54="rbxassetid://79823204150780",R55="rbxassetid://102743207407274",R56="rbxassetid://78966307950911",R57="rbxassetid://126879318452923",R58="rbxassetid://126879318452923",R59="rbxassetid://126879318452923",R60="rbxassetid://126879318452923",R62="rbxassetid://83142236986858",R63="rbxassetid://79823204150780",R64="rbxassetid://102743207407274",R65="rbxassetid://78966307950911",R66="rbxassetid://126879318452923",R67="rbxassetid://126879318452923",R68="rbxassetid://126879318452923",R69="rbxassetid://126879318452923",R71="rbxassetid://83142236986858",R72="rbxassetid://111615554365376",R73="rbxassetid://116030524356052",R74="rbxassetid://78966307950911",R75="rbxassetid://87830102188921",R76="rbxassetid://87830102188921",R77="rbxassetid://87830102188921",R78="rbxassetid://87830102188921",R80="rbxassetid://83142236986858",R81="rbxassetid://111615554365376",R82="rbxassetid://116030524356052",R83="rbxassetid://78966307950911",R84="rbxassetid://87830102188921",R85="rbxassetid://87830102188921",R86="rbxassetid://87830102188921",R87="rbxassetid://87830102188921",R89="rbxassetid://83142236986858",R90="rbxassetid://111615554365376",R91="rbxassetid://116030524356052",R92="rbxassetid://78966307950911",R93="rbxassetid://87830102188921",R94="rbxassetid://87830102188921",R95="rbxassetid://87830102188921",R96="rbxassetid://87830102188921",R98="rbxassetid://83142236986858",R99="rbxassetid://111615554365376",R100="rbxassetid://116030524356052",R101="rbxassetid://78966307950911",R102="rbxassetid://87830102188921",R103="rbxassetid://87830102188921",R104="rbxassetid://87830102188921",R105="rbxassetid://87830102188921",R107="rbxassetid://83142236986858",R108="rbxassetid://111615554365376",R109="rbxassetid://116030524356052",R110="rbxassetid://78966307950911",R111="rbxassetid://87830102188921",R112="rbxassetid://87830102188921",R113="rbxassetid://87830102188921",R114="rbxassetid://87830102188921",R116="rbxassetid://83142236986858",R117="rbxassetid://111615554365376",R118="rbxassetid://116030524356052",R119="rbxassetid://78966307950911",R120="rbxassetid://87830102188921",R121="rbxassetid://87830102188921",R122="rbxassetid://87830102188921",R123="rbxassetid://87830102188921",R124="rbxassetid://99973107622119",R125="rbxassetid://80477072316444",R126="rbxassetid://123090203895555",R127="rbxassetid://98217654222893",R128="rbxassetid://121945345332209",R129="rbxassetid://98217654222893",R130="rbxassetid://121945345332209",R131="rbxassetid://98217654222893",R132="rbxassetid://138605903913470",R133="rbxassetid://79078604950743",R134="rbxassetid://135631540720649",R135="rbxassetid://72784110804880",R136="rbxassetid://91699276001971",R137="rbxassetid://91384094828512",R138="rbxassetid://79747119053155",R139="rbxassetid://83417262052792",R140="rbxassetid://104518462065503",R141="rbxassetid://98853179022457",R142="rbxassetid://117768724975517",R143="rbxassetid://102226341035642",R144="rbxassetid://80488063328597",R145="rbxassetid://75552761529949",R146="rbxassetid://105901873215146",R147="rbxassetid://112807170980558",R148="rbxassetid://93888432059945",R149="rbxassetid://119481784885235",R150="rbxassetid://80488063328597",R151="rbxassetid://75552761529949",R152="rbxassetid://105901873215146",R153="rbxassetid://112807170980558",R154="rbxassetid://93888432059945",R155="rbxassetid://77737513384990",R156="rbxassetid://80488063328597",R157="rbxassetid://75552761529949",R158="rbxassetid://105901873215146",R159="rbxassetid://112807170980558",R160="rbxassetid://93888432059945"}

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
