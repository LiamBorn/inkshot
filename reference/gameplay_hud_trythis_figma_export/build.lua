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
local META = {Screen="GameplayHUDTrythisScreen_Import",Folder="Drafts",Center=true,TextFrames=true,Insets="DeviceSafeInsets",Figma="1059:1884 Trythis"}
local PLAN = {
{i=1,p=0,k="F",n="Top",cx=959.8,cy=152.7,w=1174.6,h=216.3},
{i=2,p=1,k="F",n="TimerPill",cx=593.8,cy=38.3,w=206.5,h=68,grad={rot=90,keys={{0,11,8,22,0.08},{1,25,20,48,0.08}}},stroke={10,7,18,0,3.16,"I"},corner=34,shadows={{0,3.79,0,0,10,7,18,0.65,0}}},
{i=3,p=1,k="L",n="ClockIcon",img="R1",cx=526,cy=39.3,w=34,h=38},
{i=4,p=1,k="T",n="Time",cx=611.7,cy=37.1,w=132,h=70.9,ts=70.9,t="2:14",tstroke={10,7,18,0,6.2},tshadow={0,4.93,10,7,18,0.15}},
{i=5,p=1,k="F",n="AllyScore",cx=52.2,cy=107.5,w=104.4,h=41.3,grad={rot=90,keys={{0,11,8,22,0.08},{1,25,20,48,0.08}}},stroke={10,7,18,0,3.16,"I"},corner=20.64,shadows={{0,3.79,0,0,10,7,18,0.65,0}}},
{i=6,p=5,k="T",n="Score",cx=52.6,cy=20.7,w=88,h=45.2,ts=45.2,t="43",tstroke={10,7,18,0,3.92},tshadow={0,3.16,10,7,18,0.15}},
{i=7,p=1,k="F",n="EnemyScore",cx=1122.4,cy=107.5,w=104.4,h=41.3,grad={rot=90,keys={{0,11,8,22,0.08},{1,25,20,48,0.08}}},stroke={10,7,18,0,3.16,"I"},corner=20.64,shadows={{0,3.79,0,0,10,7,18,0.65,0}}},
{i=8,p=7,k="T",n="Score",cx=53,cy=20.7,w=88,h=45.2,ts=45.2,t="75",tstroke={10,7,18,0,3.92},tshadow={0,3.16,10,7,18,0.15}},
{i=9,p=1,k="F",n="Meter",cx=587.7,cy=106.4,w=941.2,h=34.2,grad={rot=90,keys={{0,11,8,22,0.08},{1,25,20,48,0.08}}},stroke={10,7,18,0,3.16,"I"},corner=17,shadows={{0,3.79,0,0,10,7,18,0.65,0}}},
{i=10,p=9,k="F",n="AllyFill",cx=228.3,cy=17.1,w=446.6,h=24,grad={rot=90,keys={{0,255,141,242,0},{0.45,255,141,242,0},{0.46,253,58,228,0},{1,253,58,228,0}}},corner=12.14},
{i=11,p=9,k="F",n="EnemyFill",cx=715.4,cy=17.1,w=441.5,h=24,grad={rot=90,keys={{0,200,255,90,0},{0.45,200,255,90,0},{0.46,162,240,12,0},{1,162,240,12,0}}},corner=12.14},
{i=12,p=1,k="F",n="Ally",cx=344.6,cy=177.1,w=479.7,h=78.4},
{i=13,p=12,k="F",n="Ally10",cx=28.7,cy=39.2,w=57.4,h=78.4},
{i=14,p=13,k="F",n="Splat",cx=30.6,cy=28.8,w=43.1,h=42},
{i=15,p=14,k="L",n="RimEdge",img="R2",cx=21.9,cy=21.4,w=48,h=47},
{i=16,p=14,k="L",n="Rim",img="R3",cx=22,cy=21,w=46,h=44},
{i=17,p=14,k="L",n="Body",img="R4",cx=21,cy=20.8,w=40,h=40},
{i=18,p=14,k="F",n="Well",cx=19.4,cy=20.7,w=18.6,h=18.6,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,1.59,"O"},corner=16.47,clip=1},
{i=19,p=18,k="L",n="Avatar",img="R5",cx=9.7,cy=15,w=32,h=32},
{i=20,p=13,k="F",n="Track",cx=30,cy=56.7,w=34,h=6.1,bg={11,8,22,0},corner=3.16},
{i=21,p=13,k="F",n="Fill",cx=30,cy=56.7,w=34,h=6.1,bg={253,58,228,0},corner=3.16},
{i=22,p=13,k="T",n="Rank",cx=17.6,cy=9.6,w=27,h=14.7,ts=14.7,t="#10",tstroke={10,7,18,0,1.43},tshadow={0,1.06,10,7,18,0}},
{i=23,p=13,k="T",n="Kills",cx=28.7,cy=67.9,w=36,h=19.6,ts=19.6,t="31",tstroke={10,7,18,0,1.91},tshadow={0,1.06,10,7,18,0}},
{i=24,p=12,k="F",n="Ally9",cx=75.4,cy=39.2,w=57.4,h=78.4},
{i=25,p=24,k="F",n="Splat",cx=30.6,cy=28.8,w=43.1,h=42},
{i=26,p=25,k="L",n="RimEdge",img="R6",cx=21.9,cy=21.4,w=48,h=47},
{i=27,p=25,k="L",n="Rim",img="R7",cx=22,cy=21,w=46,h=44},
{i=28,p=25,k="L",n="Body",img="R8",cx=21,cy=20.8,w=40,h=40},
{i=29,p=25,k="F",n="Well",cx=19.4,cy=20.7,w=18.6,h=18.6,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,1.59,"O"},corner=16.47,clip=1},
{i=30,p=29,k="L",n="Avatar",img="R9",cx=9.7,cy=15,w=32,h=32},
{i=31,p=24,k="F",n="Track",cx=30,cy=56.7,w=34,h=6.1,bg={11,8,22,0},corner=3.16},
{i=32,p=24,k="F",n="Fill",cx=30,cy=56.7,w=34,h=6.1,bg={253,58,228,0},corner=3.16},
{i=33,p=24,k="T",n="Rank",cx=17.6,cy=9.6,w=27,h=14.7,ts=14.7,t="#9",tstroke={10,7,18,0,1.43},tshadow={0,1.06,10,7,18,0}},
{i=34,p=24,k="T",n="Kills",cx=28.7,cy=67.9,w=36,h=19.6,ts=19.6,t="31",tstroke={10,7,18,0,1.91},tshadow={0,1.06,10,7,18,0}},
{i=35,p=12,k="F",n="Ally8",cx=123.4,cy=39.2,w=57.4,h=78.4},
{i=36,p=35,k="F",n="Splat",cx=30.6,cy=28.8,w=43.1,h=42},
{i=37,p=36,k="L",n="RimEdge",img="R10",cx=21.9,cy=21.4,w=48,h=47},
{i=38,p=36,k="L",n="Rim",img="R11",cx=22,cy=21,w=46,h=44},
{i=39,p=36,k="L",n="Body",img="R12",cx=21,cy=20.8,w=40,h=40},
{i=40,p=36,k="F",n="Well",cx=19.4,cy=20.7,w=18.6,h=18.6,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,1.59,"O"},corner=16.47,clip=1},
{i=41,p=40,k="L",n="Avatar",img="R13",cx=9.7,cy=15,w=32,h=32},
{i=42,p=35,k="F",n="Track",cx=30,cy=56.7,w=34,h=6.1,bg={11,8,22,0},corner=3.16},
{i=43,p=35,k="F",n="Fill",cx=30,cy=56.7,w=34,h=6.1,bg={253,58,228,0},corner=3.16},
{i=44,p=35,k="T",n="Rank",cx=17.6,cy=9.6,w=27,h=14.7,ts=14.7,t="#8",tstroke={10,7,18,0,1.43},tshadow={0,1.06,10,7,18,0}},
{i=45,p=35,k="T",n="Kills",cx=28.7,cy=67.9,w=36,h=19.6,ts=19.6,t="31",tstroke={10,7,18,0,1.91},tshadow={0,1.06,10,7,18,0}},
{i=46,p=12,k="F",n="Ally7",cx=170.2,cy=39.2,w=57.4,h=78.4},
{i=47,p=46,k="F",n="Splat",cx=30.6,cy=28.8,w=43.1,h=42},
{i=48,p=47,k="L",n="RimEdge",img="R14",cx=21.9,cy=21.4,w=48,h=47},
{i=49,p=47,k="L",n="Rim",img="R15",cx=22,cy=21,w=46,h=44},
{i=50,p=47,k="L",n="Body",img="R16",cx=21,cy=20.8,w=40,h=40},
{i=51,p=47,k="F",n="Well",cx=19.4,cy=20.7,w=18.6,h=18.6,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,1.59,"O"},corner=16.47,clip=1},
{i=52,p=51,k="L",n="Avatar",img="R17",cx=9.7,cy=15,w=32,h=32},
{i=53,p=46,k="F",n="Track",cx=30,cy=56.7,w=34,h=6.1,bg={11,8,22,0},corner=3.16},
{i=54,p=46,k="F",n="Fill",cx=30,cy=56.7,w=34,h=6.1,bg={253,58,228,0},corner=3.16},
{i=55,p=46,k="T",n="Rank",cx=17.6,cy=9.6,w=27,h=14.7,ts=14.7,t="#7",tstroke={10,7,18,0,1.43},tshadow={0,1.06,10,7,18,0}},
{i=56,p=46,k="T",n="Kills",cx=28.7,cy=67.9,w=36,h=19.6,ts=19.6,t="31",tstroke={10,7,18,0,1.91},tshadow={0,1.06,10,7,18,0}},
{i=57,p=12,k="F",n="Ally6",cx=217,cy=39.2,w=57.4,h=78.4},
{i=58,p=57,k="F",n="Splat",cx=30.6,cy=28.8,w=43.1,h=42},
{i=59,p=58,k="L",n="RimEdge",img="R18",cx=21.9,cy=21.4,w=48,h=47},
{i=60,p=58,k="L",n="Rim",img="R19",cx=22,cy=21,w=46,h=44},
{i=61,p=58,k="L",n="Body",img="R20",cx=21,cy=20.8,w=40,h=40},
{i=62,p=58,k="F",n="Well",cx=19.4,cy=20.7,w=18.6,h=18.6,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,1.59,"O"},corner=16.47,clip=1},
{i=63,p=62,k="L",n="Avatar",img="R21",cx=9.7,cy=15,w=32,h=32},
{i=64,p=57,k="F",n="Track",cx=30,cy=56.7,w=34,h=6.1,bg={11,8,22,0},corner=3.16},
{i=65,p=57,k="F",n="Fill",cx=30,cy=56.7,w=34,h=6.1,bg={253,58,228,0},corner=3.16},
{i=66,p=57,k="T",n="Rank",cx=17.6,cy=9.6,w=27,h=14.7,ts=14.7,t="#6",tstroke={10,7,18,0,1.43},tshadow={0,1.06,10,7,18,0}},
{i=67,p=57,k="T",n="Kills",cx=28.7,cy=67.9,w=36,h=19.6,ts=19.6,t="31",tstroke={10,7,18,0,1.91},tshadow={0,1.06,10,7,18,0}},
{i=68,p=12,k="F",n="Ally5",cx=263.8,cy=39.2,w=57.4,h=78.4},
{i=69,p=68,k="F",n="Splat",cx=30.6,cy=28.8,w=43.1,h=42},
{i=70,p=69,k="L",n="RimEdge",img="R22",cx=21.9,cy=21.4,w=48,h=47},
{i=71,p=69,k="L",n="Rim",img="R23",cx=22,cy=21,w=46,h=44},
{i=72,p=69,k="L",n="Body",img="R24",cx=21,cy=20.8,w=40,h=40},
{i=73,p=69,k="F",n="Well",cx=19.4,cy=20.7,w=18.6,h=18.6,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,1.59,"O"},corner=16.47,clip=1},
{i=74,p=73,k="L",n="Avatar",img="R25",cx=9.7,cy=15,w=32,h=32},
{i=75,p=68,k="F",n="Track",cx=30,cy=56.7,w=34,h=6.1,bg={11,8,22,0},corner=3.16},
{i=76,p=68,k="F",n="Fill",cx=30,cy=56.7,w=34,h=6.1,bg={253,58,228,0},corner=3.16},
{i=77,p=68,k="T",n="Rank",cx=17.6,cy=9.6,w=27,h=14.7,ts=14.7,t="#5",tstroke={10,7,18,0,1.43},tshadow={0,1.06,10,7,18,0}},
{i=78,p=68,k="T",n="Kills",cx=28.7,cy=67.9,w=36,h=19.6,ts=19.6,t="31",tstroke={10,7,18,0,1.91},tshadow={0,1.06,10,7,18,0}},
{i=79,p=12,k="F",n="Ally4",cx=310.6,cy=39.2,w=57.4,h=78.4},
{i=80,p=79,k="F",n="Splat",cx=30.6,cy=28.8,w=43.1,h=42},
{i=81,p=80,k="L",n="RimEdge",img="R26",cx=21.9,cy=21.4,w=48,h=47},
{i=82,p=80,k="L",n="Rim",img="R27",cx=22,cy=21,w=46,h=44},
{i=83,p=80,k="L",n="Body",img="R28",cx=21,cy=20.8,w=40,h=40},
{i=84,p=80,k="F",n="Well",cx=19.4,cy=20.7,w=18.6,h=18.6,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,1.59,"O"},corner=16.47,clip=1},
{i=85,p=84,k="L",n="Avatar",img="R29",cx=9.7,cy=15,w=32,h=32},
{i=86,p=79,k="F",n="Track",cx=30,cy=56.7,w=34,h=6.1,bg={11,8,22,0},corner=3.16},
{i=87,p=79,k="F",n="Fill",cx=30,cy=56.7,w=34,h=6.1,bg={253,58,228,0},corner=3.16},
{i=88,p=79,k="T",n="Rank",cx=17.6,cy=9.6,w=27,h=14.7,ts=14.7,t="#4",tstroke={10,7,18,0,1.43},tshadow={0,1.06,10,7,18,0}},
{i=89,p=79,k="T",n="Kills",cx=28.7,cy=67.9,w=36,h=19.6,ts=19.6,t="31",tstroke={10,7,18,0,1.91},tshadow={0,1.06,10,7,18,0}},
{i=90,p=12,k="F",n="Ally3",cx=357.4,cy=39.2,w=57.4,h=78.4},
{i=91,p=90,k="F",n="Splat",cx=30.6,cy=28.8,w=43.1,h=42},
{i=92,p=91,k="L",n="RimEdge",img="R30",cx=21.9,cy=21.4,w=48,h=47},
{i=93,p=91,k="L",n="Rim",img="R31",cx=22,cy=21,w=46,h=44},
{i=94,p=91,k="L",n="Body",img="R32",cx=21,cy=20.8,w=40,h=40},
{i=95,p=91,k="F",n="Well",cx=19.4,cy=20.7,w=18.6,h=18.6,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,1.59,"O"},corner=16.47,clip=1},
{i=96,p=95,k="L",n="Avatar",img="R33",cx=9.7,cy=15,w=32,h=32},
{i=97,p=90,k="F",n="Track",cx=30,cy=56.7,w=34,h=6.1,bg={11,8,22,0},corner=3.16},
{i=98,p=90,k="F",n="Fill",cx=30,cy=56.7,w=34,h=6.1,bg={253,58,228,0},corner=3.16},
{i=99,p=90,k="T",n="Rank",cx=17.6,cy=9.6,w=27,h=14.7,ts=14.7,t="#3",tstroke={10,7,18,0,1.43},tshadow={0,1.06,10,7,18,0}},
{i=100,p=90,k="T",n="Kills",cx=28.7,cy=67.9,w=36,h=19.6,ts=19.6,t="31",tstroke={10,7,18,0,1.91},tshadow={0,1.06,10,7,18,0}},
{i=101,p=12,k="F",n="Ally2",cx=404.3,cy=39.2,w=57.4,h=78.4},
{i=102,p=101,k="F",n="Splat",cx=30.6,cy=28.8,w=43.1,h=42},
{i=103,p=102,k="L",n="RimEdge",img="R34",cx=21.9,cy=21.4,w=48,h=47},
{i=104,p=102,k="L",n="Rim",img="R35",cx=22,cy=21,w=46,h=44},
{i=105,p=102,k="L",n="Body",img="R36",cx=21,cy=20.8,w=40,h=40},
{i=106,p=102,k="F",n="Well",cx=19.4,cy=20.7,w=18.6,h=18.6,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,1.59,"O"},corner=16.47,clip=1},
{i=107,p=106,k="L",n="Avatar",img="R37",cx=9.7,cy=15,w=32,h=32},
{i=108,p=101,k="F",n="Track",cx=30,cy=56.7,w=34,h=6.1,bg={11,8,22,0},corner=3.16},
{i=109,p=101,k="F",n="Fill",cx=30,cy=56.7,w=34,h=6.1,bg={253,58,228,0},corner=3.16},
{i=110,p=101,k="T",n="Rank",cx=17.6,cy=9.6,w=27,h=14.7,ts=14.7,t="#2",tstroke={10,7,18,0,1.43},tshadow={0,1.06,10,7,18,0}},
{i=111,p=101,k="T",n="Kills",cx=28.7,cy=67.9,w=36,h=19.6,ts=19.6,t="31",tstroke={10,7,18,0,1.91},tshadow={0,1.06,10,7,18,0}},
{i=112,p=12,k="F",n="Ally1",cx=451.1,cy=39.2,w=57.4,h=78.4},
{i=113,p=112,k="F",n="Splat",cx=30.6,cy=28.8,w=43.1,h=42},
{i=114,p=113,k="L",n="RimEdge",img="R38",cx=21.9,cy=21.4,w=48,h=47},
{i=115,p=113,k="L",n="Rim",img="R39",cx=22,cy=21,w=46,h=44},
{i=116,p=113,k="L",n="Body",img="R40",cx=21,cy=20.8,w=40,h=40},
{i=117,p=113,k="F",n="Well",cx=19.4,cy=20.7,w=18.6,h=18.6,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,1.59,"O"},corner=16.47,clip=1},
{i=118,p=117,k="L",n="Avatar",img="R41",cx=9.7,cy=15,w=32,h=32},
{i=119,p=112,k="F",n="Track",cx=30,cy=56.7,w=34,h=6.1,bg={11,8,22,0},corner=3.16},
{i=120,p=112,k="F",n="Fill",cx=30,cy=56.7,w=34,h=6.1,bg={253,58,228,0},corner=3.16},
{i=121,p=112,k="T",n="Rank",cx=17.6,cy=9.6,w=27,h=14.7,ts=14.7,t="#1",tstroke={10,7,18,0,1.43},tshadow={0,1.06,10,7,18,0}},
{i=122,p=112,k="T",n="Kills",cx=28.7,cy=67.9,w=36,h=19.6,ts=19.6,t="31",tstroke={10,7,18,0,1.91},tshadow={0,1.06,10,7,18,0}},
{i=123,p=1,k="F",n="Enemy",cx=829.2,cy=177.1,w=479.7,h=78.4},
{i=124,p=123,k="F",n="Enemy10",cx=451.1,cy=39.2,w=57.4,h=78.4},
{i=125,p=124,k="F",n="Splat",cx=30.6,cy=28.8,w=43.1,h=42},
{i=126,p=125,k="L",n="RimEdge",img="R42",cx=21.9,cy=21.4,w=48,h=47},
{i=127,p=125,k="L",n="Rim",img="R43",cx=22,cy=21,w=46,h=44},
{i=128,p=125,k="L",n="Body",img="R44",cx=21,cy=20.8,w=40,h=40},
{i=129,p=125,k="F",n="Well",cx=19.4,cy=20.7,w=18.6,h=18.6,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,1.59,"O"},corner=16.47,clip=1},
{i=130,p=129,k="L",n="Avatar",img="R45",cx=9.7,cy=15,w=32,h=32},
{i=131,p=124,k="F",n="Track",cx=30,cy=56.7,w=34,h=6.1,bg={11,8,22,0},corner=3.16},
{i=132,p=124,k="F",n="Fill",cx=30,cy=56.7,w=34,h=6.1,bg={162,240,12,0},corner=3.16},
{i=133,p=124,k="T",n="Rank",cx=17.6,cy=9.6,w=27,h=14.7,ts=14.7,t="#10",tstroke={10,7,18,0,1.43},tshadow={0,1.06,10,7,18,0}},
{i=134,p=124,k="T",n="Kills",cx=28.7,cy=67.9,w=36,h=19.6,ts=19.6,t="31",tstroke={10,7,18,0,1.91},tshadow={0,1.06,10,7,18,0}},
{i=135,p=123,k="F",n="Enemy9",cx=404.4,cy=39.2,w=57.4,h=78.4},
{i=136,p=135,k="F",n="Splat",cx=30.6,cy=28.8,w=43.1,h=42},
{i=137,p=136,k="L",n="RimEdge",img="R46",cx=21.9,cy=21.4,w=48,h=47},
{i=138,p=136,k="L",n="Rim",img="R47",cx=22,cy=21,w=46,h=44},
{i=139,p=136,k="L",n="Body",img="R48",cx=21,cy=20.8,w=40,h=40},
{i=140,p=136,k="F",n="Well",cx=19.4,cy=20.7,w=18.6,h=18.6,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,1.59,"O"},corner=16.47,clip=1},
{i=141,p=140,k="L",n="Avatar",img="R49",cx=9.7,cy=15,w=32,h=32},
{i=142,p=135,k="F",n="Track",cx=30,cy=56.7,w=34,h=6.1,bg={11,8,22,0},corner=3.16},
{i=143,p=135,k="F",n="Fill",cx=30,cy=56.7,w=34,h=6.1,bg={162,240,12,0},corner=3.16},
{i=144,p=135,k="T",n="Rank",cx=17.6,cy=9.6,w=27,h=14.7,ts=14.7,t="#9",tstroke={10,7,18,0,1.43},tshadow={0,1.06,10,7,18,0}},
{i=145,p=135,k="T",n="Kills",cx=28.7,cy=67.9,w=36,h=19.6,ts=19.6,t="31",tstroke={10,7,18,0,1.91},tshadow={0,1.06,10,7,18,0}},
{i=146,p=123,k="F",n="Enemy8",cx=356.3,cy=39.2,w=57.4,h=78.4},
{i=147,p=146,k="F",n="Splat",cx=30.6,cy=28.8,w=43.1,h=42},
{i=148,p=147,k="L",n="RimEdge",img="R50",cx=21.9,cy=21.4,w=48,h=47},
{i=149,p=147,k="L",n="Rim",img="R51",cx=22,cy=21,w=46,h=44},
{i=150,p=147,k="L",n="Body",img="R52",cx=21,cy=20.8,w=40,h=40},
{i=151,p=147,k="F",n="Well",cx=19.4,cy=20.7,w=18.6,h=18.6,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,1.59,"O"},corner=16.47,clip=1},
{i=152,p=151,k="L",n="Avatar",img="R53",cx=9.7,cy=15,w=32,h=32},
{i=153,p=146,k="F",n="Track",cx=30,cy=56.7,w=34,h=6.1,bg={11,8,22,0},corner=3.16},
{i=154,p=146,k="F",n="Fill",cx=30,cy=56.7,w=34,h=6.1,bg={162,240,12,0},corner=3.16},
{i=155,p=146,k="T",n="Rank",cx=17.6,cy=9.6,w=27,h=14.7,ts=14.7,t="#8",tstroke={10,7,18,0,1.43},tshadow={0,1.06,10,7,18,0}},
{i=156,p=146,k="T",n="Kills",cx=28.7,cy=67.9,w=36,h=19.6,ts=19.6,t="31",tstroke={10,7,18,0,1.91},tshadow={0,1.06,10,7,18,0}},
{i=157,p=123,k="F",n="Enemy7",cx=309.5,cy=39.2,w=57.4,h=78.4},
{i=158,p=157,k="F",n="Splat",cx=30.6,cy=28.8,w=43.1,h=42},
{i=159,p=158,k="L",n="RimEdge",img="R54",cx=21.9,cy=21.4,w=48,h=47},
{i=160,p=158,k="L",n="Rim",img="R55",cx=22,cy=21,w=46,h=44},
{i=161,p=158,k="L",n="Body",img="R56",cx=21,cy=20.8,w=40,h=40},
{i=162,p=158,k="F",n="Well",cx=19.4,cy=20.7,w=18.6,h=18.6,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,1.59,"O"},corner=16.47,clip=1},
{i=163,p=162,k="L",n="Avatar",img="R57",cx=9.7,cy=15,w=32,h=32},
{i=164,p=157,k="F",n="Track",cx=30,cy=56.7,w=34,h=6.1,bg={11,8,22,0},corner=3.16},
{i=165,p=157,k="F",n="Fill",cx=30,cy=56.7,w=34,h=6.1,bg={162,240,12,0},corner=3.16},
{i=166,p=157,k="T",n="Rank",cx=17.6,cy=9.6,w=27,h=14.7,ts=14.7,t="#7",tstroke={10,7,18,0,1.43},tshadow={0,1.06,10,7,18,0}},
{i=167,p=157,k="T",n="Kills",cx=28.7,cy=67.9,w=36,h=19.6,ts=19.6,t="31",tstroke={10,7,18,0,1.91},tshadow={0,1.06,10,7,18,0}},
{i=168,p=123,k="F",n="Enemy6",cx=262.7,cy=39.2,w=57.4,h=78.4},
{i=169,p=168,k="F",n="Splat",cx=30.6,cy=28.8,w=43.1,h=42},
{i=170,p=169,k="L",n="RimEdge",img="R58",cx=21.9,cy=21.4,w=48,h=47},
{i=171,p=169,k="L",n="Rim",img="R59",cx=22,cy=21,w=46,h=44},
{i=172,p=169,k="L",n="Body",img="R60",cx=21,cy=20.8,w=40,h=40},
{i=173,p=169,k="F",n="Well",cx=19.4,cy=20.7,w=18.6,h=18.6,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,1.59,"O"},corner=16.47,clip=1},
{i=174,p=173,k="L",n="Avatar",img="R61",cx=9.7,cy=15,w=32,h=32},
{i=175,p=168,k="F",n="Track",cx=30,cy=56.7,w=34,h=6.1,bg={11,8,22,0},corner=3.16},
{i=176,p=168,k="F",n="Fill",cx=30,cy=56.7,w=34,h=6.1,bg={162,240,12,0},corner=3.16},
{i=177,p=168,k="T",n="Rank",cx=17.6,cy=9.6,w=27,h=14.7,ts=14.7,t="#6",tstroke={10,7,18,0,1.43},tshadow={0,1.06,10,7,18,0}},
{i=178,p=168,k="T",n="Kills",cx=28.7,cy=67.9,w=36,h=19.6,ts=19.6,t="31",tstroke={10,7,18,0,1.91},tshadow={0,1.06,10,7,18,0}},
{i=179,p=123,k="F",n="Enemy5",cx=215.9,cy=39.2,w=57.4,h=78.4},
{i=180,p=179,k="F",n="Splat",cx=30.6,cy=28.8,w=43.1,h=42},
{i=181,p=180,k="L",n="RimEdge",img="R62",cx=21.9,cy=21.4,w=48,h=47},
{i=182,p=180,k="L",n="Rim",img="R63",cx=22,cy=21,w=46,h=44},
{i=183,p=180,k="L",n="Body",img="R64",cx=21,cy=20.8,w=40,h=40},
{i=184,p=180,k="F",n="Well",cx=19.4,cy=20.7,w=18.6,h=18.6,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,1.59,"O"},corner=16.47,clip=1},
{i=185,p=184,k="L",n="Avatar",img="R65",cx=9.7,cy=15,w=32,h=32},
{i=186,p=179,k="F",n="Track",cx=30,cy=56.7,w=34,h=6.1,bg={11,8,22,0},corner=3.16},
{i=187,p=179,k="F",n="Fill",cx=30,cy=56.7,w=34,h=6.1,bg={162,240,12,0},corner=3.16},
{i=188,p=179,k="T",n="Rank",cx=17.6,cy=9.6,w=27,h=14.7,ts=14.7,t="#5",tstroke={10,7,18,0,1.43},tshadow={0,1.06,10,7,18,0}},
{i=189,p=179,k="T",n="Kills",cx=28.7,cy=67.9,w=36,h=19.6,ts=19.6,t="31",tstroke={10,7,18,0,1.91},tshadow={0,1.06,10,7,18,0}},
{i=190,p=123,k="F",n="Enemy4",cx=169.1,cy=39.2,w=57.4,h=78.4},
{i=191,p=190,k="F",n="Splat",cx=30.6,cy=28.8,w=43.1,h=42},
{i=192,p=191,k="L",n="RimEdge",img="R66",cx=21.9,cy=21.4,w=48,h=47},
{i=193,p=191,k="L",n="Rim",img="R67",cx=22,cy=21,w=46,h=44},
{i=194,p=191,k="L",n="Body",img="R68",cx=21,cy=20.8,w=40,h=40},
{i=195,p=191,k="F",n="Well",cx=19.4,cy=20.7,w=18.6,h=18.6,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,1.59,"O"},corner=16.47,clip=1},
{i=196,p=195,k="L",n="Avatar",img="R69",cx=9.7,cy=15,w=32,h=32},
{i=197,p=190,k="F",n="Track",cx=30,cy=56.7,w=34,h=6.1,bg={11,8,22,0},corner=3.16},
{i=198,p=190,k="F",n="Fill",cx=30,cy=56.7,w=34,h=6.1,bg={162,240,12,0},corner=3.16},
{i=199,p=190,k="T",n="Rank",cx=17.6,cy=9.6,w=27,h=14.7,ts=14.7,t="#4",tstroke={10,7,18,0,1.43},tshadow={0,1.06,10,7,18,0}},
{i=200,p=190,k="T",n="Kills",cx=28.7,cy=67.9,w=36,h=19.6,ts=19.6,t="31",tstroke={10,7,18,0,1.91},tshadow={0,1.06,10,7,18,0}},
{i=201,p=123,k="F",n="Enemy3",cx=122.3,cy=39.2,w=57.4,h=78.4},
{i=202,p=201,k="F",n="Splat",cx=30.6,cy=28.8,w=43.1,h=42},
{i=203,p=202,k="L",n="RimEdge",img="R70",cx=21.9,cy=21.4,w=48,h=47},
{i=204,p=202,k="L",n="Rim",img="R71",cx=22,cy=21,w=46,h=44},
{i=205,p=202,k="L",n="Body",img="R72",cx=21,cy=20.8,w=40,h=40},
{i=206,p=202,k="F",n="Well",cx=19.4,cy=20.7,w=18.6,h=18.6,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,1.59,"O"},corner=16.47,clip=1},
{i=207,p=206,k="L",n="Avatar",img="R73",cx=9.7,cy=15,w=32,h=32},
{i=208,p=201,k="F",n="Track",cx=30,cy=56.7,w=34,h=6.1,bg={11,8,22,0},corner=3.16},
{i=209,p=201,k="F",n="Fill",cx=30,cy=56.7,w=34,h=6.1,bg={162,240,12,0},corner=3.16},
{i=210,p=201,k="T",n="Rank",cx=17.6,cy=9.6,w=27,h=14.7,ts=14.7,t="#3",tstroke={10,7,18,0,1.43},tshadow={0,1.06,10,7,18,0}},
{i=211,p=201,k="T",n="Kills",cx=28.7,cy=67.9,w=36,h=19.6,ts=19.6,t="31",tstroke={10,7,18,0,1.91},tshadow={0,1.06,10,7,18,0}},
{i=212,p=123,k="F",n="Enemy2",cx=75.5,cy=39.2,w=57.4,h=78.4},
{i=213,p=212,k="F",n="Splat",cx=30.6,cy=28.8,w=43.1,h=42},
{i=214,p=213,k="L",n="RimEdge",img="R74",cx=21.9,cy=21.4,w=48,h=47},
{i=215,p=213,k="L",n="Rim",img="R75",cx=22,cy=21,w=46,h=44},
{i=216,p=213,k="L",n="Body",img="R76",cx=21,cy=20.8,w=40,h=40},
{i=217,p=213,k="F",n="Well",cx=19.4,cy=20.7,w=18.6,h=18.6,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,1.59,"O"},corner=16.47,clip=1},
{i=218,p=217,k="L",n="Avatar",img="R77",cx=9.7,cy=15,w=32,h=32},
{i=219,p=212,k="F",n="Track",cx=30,cy=56.7,w=34,h=6.1,bg={11,8,22,0},corner=3.16},
{i=220,p=212,k="F",n="Fill",cx=30,cy=56.7,w=34,h=6.1,bg={162,240,12,0},corner=3.16},
{i=221,p=212,k="T",n="Rank",cx=17.6,cy=9.6,w=27,h=14.7,ts=14.7,t="#2",tstroke={10,7,18,0,1.43},tshadow={0,1.06,10,7,18,0}},
{i=222,p=212,k="T",n="Kills",cx=28.7,cy=67.9,w=36,h=19.6,ts=19.6,t="31",tstroke={10,7,18,0,1.91},tshadow={0,1.06,10,7,18,0}},
{i=223,p=123,k="F",n="Enemy1",cx=28.7,cy=39.2,w=57.4,h=78.4},
{i=224,p=223,k="F",n="Splat",cx=30.6,cy=28.8,w=43.1,h=42},
{i=225,p=224,k="L",n="RimEdge",img="R78",cx=21.9,cy=21.4,w=48,h=47},
{i=226,p=224,k="L",n="Rim",img="R79",cx=22,cy=21,w=46,h=44},
{i=227,p=224,k="L",n="Body",img="R80",cx=21,cy=20.8,w=40,h=40},
{i=228,p=224,k="F",n="Well",cx=19.4,cy=20.7,w=18.6,h=18.6,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,1.59,"O"},corner=16.47,clip=1},
{i=229,p=228,k="L",n="Avatar",img="R81",cx=9.7,cy=15,w=32,h=32},
{i=230,p=223,k="F",n="Track",cx=30,cy=56.7,w=34,h=6.1,bg={11,8,22,0},corner=3.16},
{i=231,p=223,k="F",n="Fill",cx=30,cy=56.7,w=34,h=6.1,bg={162,240,12,0},corner=3.16},
{i=232,p=223,k="T",n="Rank",cx=17.6,cy=9.6,w=27,h=14.7,ts=14.7,t="#1",tstroke={10,7,18,0,1.43},tshadow={0,1.06,10,7,18,0}},
{i=233,p=223,k="T",n="Kills",cx=28.7,cy=67.9,w=36,h=19.6,ts=19.6,t="31",tstroke={10,7,18,0,1.91},tshadow={0,1.06,10,7,18,0}},
{i=234,p=1,k="F",n="Tick",cx=588.2,cy=106.3,w=5.1,h=29.1,bg={255,255,255,0},corner=2.53},
{i=235,p=0,k="F",n="Minimap",cx=223.8,cy=891.4,w=232.3,h=248.7},
{i=236,p=235,k="F",n="Outline",cx=116.2,cy=132.6,w=232.3,h=232.3,bg={10,7,18,0},corner=-1,shadows={{0,4,0,0,10,7,18,0.65,0}}},
{i=237,p=235,k="F",n="Pill",cx=124.7,cy=18.2,w=92.2,h=30.7,grad={rot=90,keys={{0,11,8,22,0.08},{1,25,20,48,0.08}}},stroke={10,7,18,0,2.5,"I"},corner=15.36,shadows={{0,3,0,0,10,7,18,0.65,0}}},
{i=238,p=237,k="T",n="Label",cx=57.9,cy=15,w=63.4,h=31,ts=31,t="MAP",tstroke={10,7,18,0,2.7},tshadow={0,2.1,10,7,18,0.15}},
{i=239,p=235,k="F",n="Keycap",cx=78.6,cy=18.2,w=34.6,h=36.5,grad={rot=90,keys={{0,255,255,255,0},{1,222,218,240,0}}},stroke={10,7,18,0,2.5,"I"},corner=8,shadows={{0,3,0,0,93,86,126,0,0}}},
{i=240,p=239,k="T",n="Key",cx=17.8,cy=17.7,w=25.2,h=28,ts=28,color={28,23,51,0},t="M"},
{i=241,p=0,k="F",n="Leading",cx=254.9,cy=164.9,w=272.8,h=239.1,r=-13},
{i=242,p=241,k="L",n="Splat",img="R82",cx=136.4,cy=119.6,w=216,h=156},
{i=243,p=241,k="L",n="Rim",img="R83",cx=136.4,cy=119.6,w=210,h=150},
{i=244,p=241,k="L",n="LeftGloss",tint={255,255,255},img="R84",cx=165.6,cy=159.1,w=10,h=45,r=-80.8},
{i=245,p=241,k="L",n="BottomGloss",tint={250,255,255},img="R85",cx=182.3,cy=85.2,w=23,h=19,r=62},
{i=246,p=241,k="L",n="TopGloss",tint={250,255,255},img="R86",cx=64,cy=155.7,w=21,h=12,r=137.2},
{i=247,p=241,k="L",n="Drop",img="R87",cx=44.9,cy=153.2,w=17,h=17},
{i=248,p=241,k="T",n="Label",cx=136.6,cy=119.4,w=146,h=40.4,ts=40.4,t="Leading!",tstroke={10,7,18,0,3.92},tshadow={0,3.16,10,7,18,0.15}}
}
local ASSETS = {R1="rbxassetid://74751522015199",R2="rbxassetid://93504704625246",R3="rbxassetid://133080121962391",R4="rbxassetid://129578896230724",R5="rbxassetid://127006283025520",R6="rbxassetid://93504704625246",R7="rbxassetid://133080121962391",R8="rbxassetid://129578896230724",R9="rbxassetid://127006283025520",R10="rbxassetid://93504704625246",R11="rbxassetid://133080121962391",R12="rbxassetid://129578896230724",R13="rbxassetid://127006283025520",R14="rbxassetid://93504704625246",R15="rbxassetid://133080121962391",R16="rbxassetid://129578896230724",R17="rbxassetid://127006283025520",R18="rbxassetid://93504704625246",R19="rbxassetid://133080121962391",R20="rbxassetid://129578896230724",R21="rbxassetid://127006283025520",R22="rbxassetid://93504704625246",R23="rbxassetid://133080121962391",R24="rbxassetid://129578896230724",R25="rbxassetid://127006283025520",R26="rbxassetid://93504704625246",R27="rbxassetid://133080121962391",R28="rbxassetid://129578896230724",R29="rbxassetid://127006283025520",R30="rbxassetid://93504704625246",R31="rbxassetid://133080121962391",R32="rbxassetid://129578896230724",R33="rbxassetid://127006283025520",R34="rbxassetid://93504704625246",R35="rbxassetid://133080121962391",R36="rbxassetid://129578896230724",R37="rbxassetid://127006283025520",R38="rbxassetid://93504704625246",R39="rbxassetid://133080121962391",R40="rbxassetid://129578896230724",R41="rbxassetid://127006283025520",R42="rbxassetid://93504704625246",R43="rbxassetid://102690665259208",R44="rbxassetid://94970421452738",R45="rbxassetid://127006283025520",R46="rbxassetid://93504704625246",R47="rbxassetid://102690665259208",R48="rbxassetid://94970421452738",R49="rbxassetid://127006283025520",R50="rbxassetid://93504704625246",R51="rbxassetid://102690665259208",R52="rbxassetid://94970421452738",R53="rbxassetid://127006283025520",R54="rbxassetid://93504704625246",R55="rbxassetid://102690665259208",R56="rbxassetid://94970421452738",R57="rbxassetid://127006283025520",R58="rbxassetid://93504704625246",R59="rbxassetid://102690665259208",R60="rbxassetid://94970421452738",R61="rbxassetid://127006283025520",R62="rbxassetid://93504704625246",R63="rbxassetid://102690665259208",R64="rbxassetid://94970421452738",R65="rbxassetid://127006283025520",R66="rbxassetid://93504704625246",R67="rbxassetid://102690665259208",R68="rbxassetid://94970421452738",R69="rbxassetid://127006283025520",R70="rbxassetid://93504704625246",R71="rbxassetid://102690665259208",R72="rbxassetid://94970421452738",R73="rbxassetid://127006283025520",R74="rbxassetid://93504704625246",R75="rbxassetid://102690665259208",R76="rbxassetid://94970421452738",R77="rbxassetid://127006283025520",R78="rbxassetid://93504704625246",R79="rbxassetid://102690665259208",R80="rbxassetid://94970421452738",R81="rbxassetid://127006283025520",R82="rbxassetid://88796617316401",R83="rbxassetid://83781475993928",R84="rbxassetid://83415243771435",R85="rbxassetid://72467466117612",R86="rbxassetid://114644414832341",R87="rbxassetid://118843399095913"}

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
