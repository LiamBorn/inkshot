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
local META = {Screen="LeaderboardQuestsScreen",Folder="Drafts",Center=true,TextFrames=true,Insets="DeviceSafeInsets",Figma="Splatoon UI › Gameplay HUD › Leaderbord&Quests (668:146)"}
local PLAN = {
{i=1,p=0,k="F",n="Weapons",cx=1744,cy=777,w=300,h=400},
{i=2,p=0,k="F",n="Quests",cx=533,cy=540,w=300,h=472},
{i=3,p=2,k="F",n="Panel",cx=150,cy=236,w=300,h=472,grad={rot=90,keys={{0,42,34,70,0.05},{1,21,16,41,0.05}}},stroke={10,7,18,0,3,"O"},corner=18,shadows={{0,4,0,0,19,15,38,0,0}},clip=1},
{i=4,p=3,k="L",n="Shine",cx=150,cy=236,w=300,h=472,imgT=0.86,corner=18,img="R1"},
{i=5,p=3,k="T",n="Title",cx=85.3,cy=26.8,w=170.4,h=46.2,r=-5,ts=46.2,t="QUESTS!",tstroke={10,7,18,0,3.3},tshadow={0,2,10,7,18,0}},
{i=6,p=3,k="T",n="Subtitle",cx=92.5,cy=83,w=200.1,h=23.1,ts=23.1,color={238,238,238,0.25},t="Pick a landing spot"},
{i=7,p=3,k="T",n="Timer",cx=149.5,cy=412.5,w=185,h=49,ts=23.1,multi=1,color={238,238,238,0.25},t="7D 23H 59S\nTill reset"},
{i=8,p=3,k="F",n="Quest1",cx=150,cy=153,w=300,h=90},
{i=9,p=8,k="F",n="Band",cx=150,cy=45,w=300,h=90,bg={255,255,255,0.95},corner=9},
{i=10,p=8,k="F",n="Progress",cx=98,cy=65,w=180,h=20},
{i=11,p=10,k="F",n="Bar",cx=90,cy=10,w=180,h=20,grad={rot=90,keys={{0,58,58,58,0},{1,80,80,80,0}}},stroke={10,7,18,0,2,"O"},corner=14.4,clip=1},
{i=12,p=11,k="F",n="Fill",cx=27,cy=10,w=54,h=20,grad={rot=90,keys={{0,200,251,74,0},{0.45,174,238,34,0},{1,111,191,10,0}}},corner=14.4,clip=1},
{i=13,p=12,k="F",n="Gloss",cx=27,cy=7.2,w=28.1,h=4.3,bg={255,255,255,0.4},corner=2.16},
{i=14,p=11,k="T",n="Count",cx=93,cy=10,w=37.9,h=17.3,ts=17.3,ax="L",t="5/20"},
{i=15,p=8,k="T",n="Description",cx=96.5,cy=27.5,w=177,h=55,ts=17.3,ax="L",multi=1,t="Get 20 kills with a random picked up enemy gun",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=16,p=8,k="L",n="Sunburst",cx=246.5,cy=45,w=91,h=90,img="R2"},
{i=17,p=8,k="L",n="Coin",cx=246,cy=45,w=66,h=66,img="R3"},
{i=18,p=8,k="T",n="Reward",cx=250.5,cy=75,w=72.9,h=17.3,ts=17.3,ax="L",t="500 Coins",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=19,p=3,k="F",n="Quest2",cx=150,cy=248,w=300,h=90},
{i=20,p=19,k="F",n="Band",cx=150,cy=45,w=300,h=90,bg={255,255,255,0.95},corner=9},
{i=21,p=19,k="F",n="Progress",cx=98,cy=65,w=180,h=20},
{i=22,p=21,k="F",n="Bar",cx=90,cy=10,w=180,h=20,grad={rot=90,keys={{0,58,58,58,0},{1,80,80,80,0}}},stroke={10,7,18,0,2,"O"},corner=14.4,clip=1},
{i=23,p=22,k="F",n="Fill",cx=27,cy=10,w=54,h=20,grad={rot=90,keys={{0,200,251,74,0},{0.45,174,238,34,0},{1,111,191,10,0}}},corner=14.4,clip=1},
{i=24,p=23,k="F",n="Gloss",cx=27,cy=7.2,w=28.1,h=4.3,bg={255,255,255,0.4},corner=2.16},
{i=25,p=22,k="T",n="Count",cx=93,cy=10,w=37.9,h=17.3,ts=17.3,ax="L",t="5/20"},
{i=26,p=19,k="T",n="Description",cx=96.5,cy=27.5,w=177,h=55,ts=17.3,ax="L",multi=1,t="Get 20 kills with a random picked up enemy gun",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=27,p=19,k="L",n="Sunburst",cx=246.5,cy=45,w=91,h=90,img="R4"},
{i=28,p=19,k="L",n="Coin",cx=246,cy=45,w=66,h=66,img="R5"},
{i=29,p=19,k="T",n="Reward",cx=250.5,cy=75,w=72.9,h=17.3,ts=17.3,ax="L",t="500 Coins",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=30,p=3,k="F",n="Quest3",cx=150,cy=342,w=300,h=90},
{i=31,p=30,k="F",n="Band",cx=150,cy=45,w=300,h=90,bg={255,255,255,0.95},corner=9},
{i=32,p=30,k="F",n="Progress",cx=98,cy=65,w=180,h=20},
{i=33,p=32,k="F",n="Bar",cx=90,cy=10,w=180,h=20,grad={rot=90,keys={{0,58,58,58,0},{1,80,80,80,0}}},stroke={10,7,18,0,2,"O"},corner=14.4,clip=1},
{i=34,p=33,k="F",n="Fill",cx=27,cy=10,w=54,h=20,grad={rot=90,keys={{0,200,251,74,0},{0.45,174,238,34,0},{1,111,191,10,0}}},corner=14.4,clip=1},
{i=35,p=34,k="F",n="Gloss",cx=27,cy=7.2,w=28.1,h=4.3,bg={255,255,255,0.4},corner=2.16},
{i=36,p=33,k="T",n="Count",cx=93,cy=10,w=37.9,h=17.3,ts=17.3,ax="L",t="5/20"},
{i=37,p=30,k="T",n="Description",cx=96.5,cy=27.5,w=177,h=55,ts=17.3,ax="L",multi=1,t="Get 20 kills with a random picked up enemy gun",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=38,p=30,k="L",n="Sunburst",cx=246.5,cy=45,w=91,h=90,img="R6"},
{i=39,p=30,k="L",n="Coin",cx=246,cy=45,w=66,h=66,img="R7"},
{i=40,p=30,k="T",n="Reward",cx=250.5,cy=75,w=72.9,h=17.3,ts=17.3,ax="L",t="500 Coins",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=41,p=0,k="F",n="Leaderboard",cx=1163,cy=540,w=900,h=700},
{i=42,p=41,k="F",n="Panel",cx=450,cy=350,w=900,h=700,grad={rot=90,keys={{0,42,34,70,0.05},{1,21,16,41,0.05}}},stroke={10,7,18,0,3,"O"},corner=18,shadows={{0,4,0,0,19,15,38,0,0}},clip=1},
{i=43,p=42,k="L",n="Shine",cx=450,cy=350,w=900,h=700,imgT=0.86,corner=18,img="R8"},
{i=44,p=42,k="F",n="Row1",cx=450.5,cy=159,w=849,h=50},
{i=45,p=44,k="F",n="Bar",cx=424.5,cy=25,w=849,h=50,grad={rot=90,keys={{0,42,34,70,0.05},{1,21,16,41,0.05}}},stroke={10,7,18,0,4,"O"},corner=12,clip=1},
{i=46,p=45,k="F",n="Outline",cx=424.5,cy=25,w=845,h=46,stroke={255,255,255,0.9,2,"O"},corner=10},
{i=47,p=45,k="T",n="Player",cx=124.0,cy=25,w=230,h=40.4,ts=40.4,ax="L",t="LiamBorn",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=48,p=45,k="T",n="Score",cx=271.5,cy=25,w=140,h=40.4,ts=40.4,t="1,203",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=49,p=45,k="T",n="Kills",cx=442.0,cy=25,w=100,h=40.4,ts=40.4,t="34",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=50,p=45,k="T",n="Deaths",cx=582.0,cy=25,w=100,h=40.4,ts=40.4,t="2",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=51,p=45,k="T",n="Assists",cx=757.0,cy=25,w=100,h=40.4,ts=40.4,t="23",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=52,p=42,k="F",n="Row2",cx=450.5,cy=230,w=849,h=50},
{i=53,p=52,k="F",n="Bar",cx=424.5,cy=25,w=849,h=50,grad={rot=90,keys={{0,42,34,70,0.05},{1,21,16,41,0.05}}},stroke={10,7,18,0,4,"O"},corner=12,clip=1},
{i=54,p=53,k="F",n="Outline",cx=424.5,cy=25,w=845,h=46,stroke={255,255,255,0.9,2,"O"},corner=10},
{i=55,p=53,k="T",n="Player",cx=124.0,cy=25,w=230,h=40.4,ts=40.4,ax="L",t="LiamBorn",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=56,p=53,k="T",n="Score",cx=271.5,cy=25,w=140,h=40.4,ts=40.4,t="1,203",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=57,p=53,k="T",n="Kills",cx=442.0,cy=25,w=100,h=40.4,ts=40.4,t="34",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=58,p=53,k="T",n="Deaths",cx=582.0,cy=25,w=100,h=40.4,ts=40.4,t="2",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=59,p=53,k="T",n="Assists",cx=757.0,cy=25,w=100,h=40.4,ts=40.4,t="23",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=60,p=42,k="F",n="Row3",cx=450.5,cy=301,w=849,h=50},
{i=61,p=60,k="F",n="Bar",cx=424.5,cy=25,w=849,h=50,grad={rot=90,keys={{0,42,34,70,0.05},{1,21,16,41,0.05}}},stroke={10,7,18,0,4,"O"},corner=12,clip=1},
{i=62,p=61,k="F",n="Outline",cx=424.5,cy=25,w=845,h=46,stroke={255,255,255,0.9,2,"O"},corner=10},
{i=63,p=61,k="T",n="Player",cx=124.0,cy=25,w=230,h=40.4,ts=40.4,ax="L",t="LiamBorn",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=64,p=61,k="T",n="Score",cx=271.5,cy=25,w=140,h=40.4,ts=40.4,t="1,203",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=65,p=61,k="T",n="Kills",cx=442.0,cy=25,w=100,h=40.4,ts=40.4,t="34",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=66,p=61,k="T",n="Deaths",cx=582.0,cy=25,w=100,h=40.4,ts=40.4,t="2",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=67,p=61,k="T",n="Assists",cx=757.0,cy=25,w=100,h=40.4,ts=40.4,t="23",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=68,p=42,k="F",n="Row4",cx=450.5,cy=372,w=849,h=50},
{i=69,p=68,k="F",n="Bar",cx=424.5,cy=25,w=849,h=50,grad={rot=90,keys={{0,42,34,70,0.05},{1,21,16,41,0.05}}},stroke={10,7,18,0,4,"O"},corner=12,clip=1},
{i=70,p=69,k="F",n="Outline",cx=424.5,cy=25,w=845,h=46,stroke={255,255,255,0.9,2,"O"},corner=10},
{i=71,p=69,k="T",n="Player",cx=124.0,cy=25,w=230,h=40.4,ts=40.4,ax="L",t="LiamBorn",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=72,p=69,k="T",n="Score",cx=271.5,cy=25,w=140,h=40.4,ts=40.4,t="1,203",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=73,p=69,k="T",n="Kills",cx=442.0,cy=25,w=100,h=40.4,ts=40.4,t="34",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=74,p=69,k="T",n="Deaths",cx=582.0,cy=25,w=100,h=40.4,ts=40.4,t="2",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=75,p=69,k="T",n="Assists",cx=757.0,cy=25,w=100,h=40.4,ts=40.4,t="23",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=76,p=42,k="F",n="Row5",cx=450.5,cy=443,w=849,h=50},
{i=77,p=76,k="F",n="Bar",cx=424.5,cy=25,w=849,h=50,grad={rot=90,keys={{0,42,34,70,0.05},{1,21,16,41,0.05}}},stroke={10,7,18,0,4,"O"},corner=12,clip=1},
{i=78,p=77,k="F",n="Outline",cx=424.5,cy=25,w=845,h=46,stroke={255,255,255,0.9,2,"O"},corner=10},
{i=79,p=77,k="T",n="Player",cx=124.0,cy=25,w=230,h=40.4,ts=40.4,ax="L",t="LiamBorn",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=80,p=77,k="T",n="Score",cx=271.5,cy=25,w=140,h=40.4,ts=40.4,t="1,203",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=81,p=77,k="T",n="Kills",cx=442.0,cy=25,w=100,h=40.4,ts=40.4,t="34",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=82,p=77,k="T",n="Deaths",cx=582.0,cy=25,w=100,h=40.4,ts=40.4,t="2",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=83,p=77,k="T",n="Assists",cx=757.0,cy=25,w=100,h=40.4,ts=40.4,t="23",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=84,p=42,k="F",n="Row6",cx=450.5,cy=514,w=849,h=50},
{i=85,p=84,k="F",n="Bar",cx=424.5,cy=25,w=849,h=50,grad={rot=90,keys={{0,42,34,70,0.05},{1,21,16,41,0.05}}},stroke={10,7,18,0,4,"O"},corner=12,clip=1},
{i=86,p=85,k="F",n="Outline",cx=424.5,cy=25,w=845,h=46,stroke={255,255,255,0.9,2,"O"},corner=10},
{i=87,p=85,k="T",n="Player",cx=124.0,cy=25,w=230,h=40.4,ts=40.4,ax="L",t="LiamBorn",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=88,p=85,k="T",n="Score",cx=271.5,cy=25,w=140,h=40.4,ts=40.4,t="1,203",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=89,p=85,k="T",n="Kills",cx=442.0,cy=25,w=100,h=40.4,ts=40.4,t="34",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=90,p=85,k="T",n="Deaths",cx=582.0,cy=25,w=100,h=40.4,ts=40.4,t="2",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=91,p=85,k="T",n="Assists",cx=757.0,cy=25,w=100,h=40.4,ts=40.4,t="23",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=92,p=42,k="F",n="Row7",cx=450.5,cy=585,w=849,h=50},
{i=93,p=92,k="F",n="Bar",cx=424.5,cy=25,w=849,h=50,grad={rot=90,keys={{0,42,34,70,0.05},{1,21,16,41,0.05}}},stroke={10,7,18,0,4,"O"},corner=12,clip=1},
{i=94,p=93,k="F",n="Outline",cx=424.5,cy=25,w=845,h=46,stroke={255,255,255,0.9,2,"O"},corner=10},
{i=95,p=93,k="T",n="Player",cx=124.0,cy=25,w=230,h=40.4,ts=40.4,ax="L",t="LiamBorn",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=96,p=93,k="T",n="Score",cx=271.5,cy=25,w=140,h=40.4,ts=40.4,t="1,203",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=97,p=93,k="T",n="Kills",cx=442.0,cy=25,w=100,h=40.4,ts=40.4,t="34",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=98,p=93,k="T",n="Deaths",cx=582.0,cy=25,w=100,h=40.4,ts=40.4,t="2",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=99,p=93,k="T",n="Assists",cx=757.0,cy=25,w=100,h=40.4,ts=40.4,t="23",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=100,p=42,k="F",n="Row8",cx=450.5,cy=656,w=849,h=50},
{i=101,p=100,k="F",n="Bar",cx=424.5,cy=25,w=849,h=50,grad={rot=90,keys={{0,42,34,70,0.05},{1,21,16,41,0.05}}},stroke={10,7,18,0,4,"O"},corner=12,clip=1},
{i=102,p=101,k="F",n="Outline",cx=424.5,cy=25,w=845,h=46,stroke={255,255,255,0.9,2,"O"},corner=10},
{i=103,p=101,k="T",n="Player",cx=124.0,cy=25,w=230,h=40.4,ts=40.4,ax="L",t="LiamBorn",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=104,p=101,k="T",n="Score",cx=271.5,cy=25,w=140,h=40.4,ts=40.4,t="1,203",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=105,p=101,k="T",n="Kills",cx=442.0,cy=25,w=100,h=40.4,ts=40.4,t="34",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=106,p=101,k="T",n="Deaths",cx=582.0,cy=25,w=100,h=40.4,ts=40.4,t="2",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=107,p=101,k="T",n="Assists",cx=757.0,cy=25,w=100,h=40.4,ts=40.4,t="23",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=108,p=41,k="F",n="Header",cx=450.5,cy=52,w=849,h=50},
{i=109,p=108,k="F",n="Bar",cx=424.5,cy=25,w=849,h=50,grad={rot=90,keys={{0,42,34,70,0.05},{1,21,16,41,0.05}}},stroke={10,7,18,0,4,"O"},corner=12,clip=1},
{i=110,p=109,k="F",n="Outline",cx=424.5,cy=25,w=845,h=46,stroke={255,255,255,0.9,2,"O"},corner=10},
{i=111,p=109,k="T",n="Player",cx=66.7,cy=25,w=115.3,h=40.4,ts=40.4,ax="L",t="Player",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=112,p=109,k="T",n="Score",cx=275.5,cy=25,w=98.3,h=40.4,ts=40.4,t="Score",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=113,p=109,k="T",n="Kills",cx=441.0,cy=25,w=74,h=40.4,ts=40.4,t="Kills",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=114,p=109,k="T",n="Deaths",cx=579.0,cy=25,w=122.7,h=40.4,ts=40.4,t="Deaths",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=115,p=109,k="T",n="Assists",cx=740.5,cy=25,w=123.8,h=40.4,ts=40.4,t="Assists",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}}
}
local ASSETS = {R1="rbxassetid://108212137542607",R2="rbxassetid://83756531369186",R3="rbxassetid://116014710724627",R4="rbxassetid://83756531369186",R5="rbxassetid://116014710724627",R6="rbxassetid://83756531369186",R7="rbxassetid://116014710724627",R8="rbxassetid://123769593471661"}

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
