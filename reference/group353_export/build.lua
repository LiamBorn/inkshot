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
-- The planner leaves defaults out: v=1, r=0, imgT=0, multi=0, font FredokaOne, ax C, white text and
-- the white base under a gradient.
local META = { Screen = "TeamDeathmatchHUDScreen", Figma = "Group 353 (358:146)" }
local PLAN = {
{i=1,p=0,k="F",n="ModeLabel",cx=319,cy=88,w=326,h=36},
{i=2,p=1,k="L",n="Star",img="R1",cx=14.2,cy=19.3,w=37,h=38},
{i=3,p=1,k="T",n="Mode",cx=187,cy=18,w=298.7,h=34.7,ts=34.7,t="TEAM DEATHMATCH",tstroke={10,7,18,0,3.3},tshadow={0,2,10,7,18,0}},
{i=4,p=0,k="F",n="Crosshair",cx=960,cy=540,w=200,h=200},
{i=5,p=4,k="L",n="Reticle",img="R2",cx=100,cy=100,w=102,h=102},
{i=6,p=4,k="F",n="Points",cx=27.6,cy=20.5,w=62.1,h=50.6,r=-5},
{i=7,p=6,k="T",n="Points",cx=31.1,cy=25.3,w=62.3,h=39.3,ts=39.3,color={213,205,205,0},t="+2p",tstroke={10,7,18,0,3.8},tshadow={0,2,10,7,18,0}},
{i=8,p=0,k="F",n="Controls",cx=1799,cy=616,w=168,h=226},
{i=9,p=8,k="F",n="EmoteKey",cx=95,cy=23,w=146,h=46},
{i=10,p=9,k="T",n="Label",cx=44,cy=23,w=97.3,h=34.7,ts=34.7,t="Emote",tstroke={10,7,18,0,3.3},tshadow={0,2,10,7,18,0}},
{i=11,p=9,k="F",n="Keycap",cx=123,cy=23,w=46,h=46,grad={rot=90,keys={{0,255,255,255,0},{1,222,218,240,0}}},stroke={10,7,18,0,3,"O"},corner=10},
{i=12,p=11,k="T",n="Key",cx=23,cy=23,w=21,h=30,ts=30,color={28,23,51,0},t="B"},
{i=13,p=8,k="F",n="SettingsKey",cx=84,cy=83,w=168,h=46},
{i=14,p=13,k="T",n="Label",cx=55,cy=23,w=120.6,h=34.7,ts=34.7,t="Settings",tstroke={10,7,18,0,3.3},tshadow={0,2,10,7,18,0}},
{i=15,p=13,k="F",n="Keycap",cx=145,cy=23,w=46,h=46,grad={rot=90,keys={{0,255,255,255,0},{1,222,218,240,0}}},stroke={10,7,18,0,3,"O"},corner=10},
{i=16,p=15,k="T",n="Key",cx=23,cy=23,w=21,h=30,ts=30,color={28,23,51,0},t="K"},
{i=17,p=8,k="F",n="SlideKey",cx=106,cy=143,w=124,h=46},
{i=18,p=17,k="T",n="Label",cx=33,cy=23,w=74,h=34.7,ts=34.7,t="Slide",tstroke={10,7,18,0,3.3},tshadow={0,2,10,7,18,0}},
{i=19,p=17,k="F",n="Keycap",cx=101,cy=23,w=46,h=46,grad={rot=90,keys={{0,255,255,255,0},{1,222,218,240,0}}},stroke={10,7,18,0,3,"O"},corner=10},
{i=20,p=19,k="T",n="Key",cx=23,cy=23,w=22,h=30,ts=30,color={28,23,51,0},t="C"},
{i=21,p=8,k="F",n="InspectKey",cx=90,cy=203,w=156,h=46},
{i=22,p=21,k="T",n="Label",cx=49,cy=23,w=107.9,h=34.7,ts=34.7,t="Inspect",tstroke={10,7,18,0,3.3},tshadow={0,2,10,7,18,0}},
{i=23,p=21,k="F",n="Keycap",cx=133,cy=23,w=46,h=46,grad={rot=90,keys={{0,255,255,255,0},{1,222,218,240,0}}},stroke={10,7,18,0,3,"O"},corner=10},
{i=24,p=23,k="T",n="Key",cx=23,cy=23,w=24.1,h=30,ts=30,color={28,23,51,0},t="V"},
{i=25,p=0,k="F",n="Actions",cx=1744,cy=956,w=240,h=166},
{i=26,p=25,k="F",n="ReloadKey",cx=164.5,cy=23,w=151,h=46},
{i=27,p=26,k="T",n="Label",cx=46.5,cy=23,w=102.6,h=34.7,ts=34.7,t="Reload",tstroke={10,7,18,0,3.3},tshadow={0,2,10,7,18,0}},
{i=28,p=26,k="F",n="Keycap",cx=128,cy=23,w=46,h=46,grad={rot=90,keys={{0,255,255,255,0},{1,222,218,240,0}}},stroke={10,7,18,0,3,"O"},corner=10},
{i=29,p=28,k="T",n="Key",cx=23,cy=23,w=21,h=30,ts=30,color={28,23,51,0},t="R"},
{i=30,p=25,k="F",n="MapKey",cx=181,cy=83,w=118,h=46},
{i=31,p=30,k="T",n="Label",cx=29,cy=23,w=65.5,h=34.7,ts=34.7,t="Map",tstroke={10,7,18,0,3.3},tshadow={0,2,10,7,18,0}},
{i=32,p=30,k="F",n="Keycap",cx=94,cy=23,w=48,h=46,grad={rot=90,keys={{0,255,255,255,0},{1,222,218,240,0}}},stroke={10,7,18,0,3,"O"},corner=10},
{i=33,p=32,k="T",n="Key",cx=24,cy=23,w=27.3,h=30,ts=30,color={28,23,51,0},t="M"},
{i=34,p=25,k="F",n="ScoreboardKey",cx=120,cy=143,w=240,h=46},
{i=35,p=34,k="T",n="Label",cx=77.5,cy=23,w=168.3,h=34.7,ts=34.7,t="Scoreboard",tstroke={10,7,18,0,3.3},tshadow={0,2,10,7,18,0}},
{i=36,p=34,k="F",n="Keycap",cx=203.5,cy=23,w=73,h=46,grad={rot=90,keys={{0,255,255,255,0},{1,222,218,240,0}}},stroke={10,7,18,0,3,"O"},corner=10,shadows={{0,3,0,0,93,86,126,0,0}}},
{i=37,p=36,k="T",n="Key",cx=36.5,cy=23,w=53.8,h=30,ts=30,color={28,23,51,0},t="TAB"},
{i=38,p=0,k="F",n="Top",cx=1022.5,cy=162.5,w=1131,h=239},
{i=39,p=38,k="F",n="TopBar",cx=502.7,cy=45,w=919.3,h=90},
{i=40,p=39,k="F",n="Timer",cx=460,cy=45,w=322.3,h=90},
{i=41,p=40,k="L",n="Art",img="R3",cx=161.4,cy=45,w=334,h=98},
{i=42,p=40,k="T",n="Time",cx=165.3,cy=42.2,w=80.3,h=46.2,ts=46.2,ax="L",t="6:67",tstroke={96,96,96,0,3.8},tshadow={0,3,31,31,31,0}},
{i=43,p=39,k="F",n="MagentaScore",cx=758.2,cy=45.4,w=322.3,h=89.3},
{i=44,p=43,k="L",n="Art",img="R4",cx=161.4,cy=45,w=334,h=98},
{i=45,p=43,k="F",n="Score",cx=161.2,cy=44.5,w=37,h=48},
{i=46,p=45,k="T",n="Text",cx=18.5,cy=24,w=43.2,h=46.2,ts=46.2,t="17",tstroke={96,96,96,0,3.8},tshadow={0,3,31,31,31,0}},
{i=47,p=39,k="F",n="LimeScore",cx=161.2,cy=45.4,w=322.3,h=89.3},
{i=48,p=47,k="L",n="Art",img="R5",cx=161.4,cy=45,w=334,h=98},
{i=49,p=47,k="F",n="Score",cx=160.7,cy=48,w=43,h=48},
{i=50,p=49,k="T",n="Text",cx=21.5,cy=24,w=49.6,h=46.2,ts=46.2,t="25",tstroke={66,64,64,0,3.8},tshadow={0,3,0,0,0,0}},
{i=51,p=38,k="F",n="GoalLabel",cx=1054.5,cy=45,w=153,h=36},
{i=52,p=51,k="T",n="Goal",cx=76.5,cy=18,w=166.2,h=34.7,ts=34.7,t="First to 100",tstroke={10,7,18,0,3.3},tshadow={0,2,10,7,18,0}},
{i=53,p=38,k="F",n="Roster",cx=501,cy=165.5,w=1002,h=147},
{i=54,p=53,k="F",n="LimePlayer1",cx=46.5,cy=73.5,w=93,h=147},
{i=55,p=54,k="L",n="Badge",img="R6",cx=48,cy=61,w=92,h=92},
{i=56,p=54,k="T",n="Rank",cx=8.3,cy=21,w=17.8,h=39.3,r=-5,ts=39.3,color={213,205,205,0},t="1",tstroke={10,7,18,0,3.8},tshadow={0,2,10,7,18,0}},
{i=57,p=54,k="T",n="Score",cx=47.5,cy=126.5,w=39,h=39.3,ts=39.3,color={213,205,205,0},t="10",tstroke={10,7,18,0,3.8},tshadow={0,2,10,7,18,0}},
{i=58,p=53,k="F",n="LimePlayer2",cx=149,cy=73.5,w=90,h=147},
{i=59,p=58,k="L",n="Badge",img="R7",cx=45,cy=61,w=92,h=92},
{i=60,p=58,k="T",n="Rank",cx=8.3,cy=21,w=17.8,h=39.3,r=-5,ts=39.3,color={213,205,205,0},t="1",tstroke={10,7,18,0,3.8},tshadow={0,2,10,7,18,0}},
{i=61,p=58,k="T",n="Score",cx=47.5,cy=126.5,w=39,h=39.3,ts=39.3,color={213,205,205,0},t="10",tstroke={10,7,18,0,3.8},tshadow={0,2,10,7,18,0}},
{i=62,p=53,k="F",n="LimePlayer3",cx=250,cy=73.5,w=90,h=147},
{i=63,p=62,k="L",n="Badge",img="R8",cx=45,cy=61,w=92,h=92},
{i=64,p=62,k="T",n="Rank",cx=8.3,cy=21,w=17.8,h=39.3,r=-5,ts=39.3,color={213,205,205,0},t="1",tstroke={10,7,18,0,3.8},tshadow={0,2,10,7,18,0}},
{i=65,p=62,k="T",n="Score",cx=47.5,cy=126.5,w=39,h=39.3,ts=39.3,color={213,205,205,0},t="10",tstroke={10,7,18,0,3.8},tshadow={0,2,10,7,18,0}},
{i=66,p=53,k="F",n="LimePlayer4",cx=351,cy=73.5,w=90,h=147},
{i=67,p=66,k="L",n="Badge",img="R9",cx=45,cy=61,w=92,h=92},
{i=68,p=66,k="T",n="Rank",cx=8.3,cy=21,w=17.8,h=39.3,r=-5,ts=39.3,color={213,205,205,0},t="1",tstroke={10,7,18,0,3.8},tshadow={0,2,10,7,18,0}},
{i=69,p=66,k="T",n="Score",cx=47.5,cy=126.5,w=39,h=39.3,ts=39.3,color={213,205,205,0},t="10",tstroke={10,7,18,0,3.8},tshadow={0,2,10,7,18,0}},
{i=70,p=53,k="F",n="LimePlayer5",cx=452,cy=73.5,w=90,h=147},
{i=71,p=70,k="L",n="Badge",img="R10",cx=45,cy=61,w=92,h=92},
{i=72,p=70,k="T",n="Rank",cx=8.3,cy=21,w=17.8,h=39.3,r=-5,ts=39.3,color={213,205,205,0},t="1",tstroke={10,7,18,0,3.8},tshadow={0,2,10,7,18,0}},
{i=73,p=70,k="T",n="Score",cx=47.5,cy=126.5,w=39,h=39.3,ts=39.3,color={213,205,205,0},t="10",tstroke={10,7,18,0,3.8},tshadow={0,2,10,7,18,0}},
{i=74,p=53,k="F",n="MagentaPlayer1",cx=553,cy=73.5,w=90,h=147},
{i=75,p=74,k="L",n="Badge",img="R11",cx=45,cy=61,w=92,h=92},
{i=76,p=74,k="T",n="Rank",cx=8.3,cy=21,w=17.8,h=39.3,r=-5,ts=39.3,color={213,205,205,0},t="1",tstroke={10,7,18,0,3.8},tshadow={0,2,10,7,18,0}},
{i=77,p=74,k="T",n="Score",cx=47.5,cy=126.5,w=39,h=39.3,ts=39.3,color={213,205,205,0},t="10",tstroke={10,7,18,0,3.8},tshadow={0,2,10,7,18,0}},
{i=78,p=53,k="F",n="MagentaPlayer2",cx=654,cy=73.5,w=90,h=147},
{i=79,p=78,k="L",n="Badge",img="R12",cx=45,cy=61,w=92,h=92},
{i=80,p=78,k="T",n="Rank",cx=8.3,cy=21,w=17.8,h=39.3,r=-5,ts=39.3,color={213,205,205,0},t="1",tstroke={10,7,18,0,3.8},tshadow={0,2,10,7,18,0}},
{i=81,p=78,k="T",n="Score",cx=47.5,cy=126.5,w=39,h=39.3,ts=39.3,color={213,205,205,0},t="10",tstroke={10,7,18,0,3.8},tshadow={0,2,10,7,18,0}},
{i=82,p=53,k="F",n="MagentaPlayer3",cx=755,cy=73.5,w=90,h=147},
{i=83,p=82,k="L",n="Badge",img="R13",cx=45,cy=61,w=92,h=92},
{i=84,p=82,k="T",n="Rank",cx=8.3,cy=21,w=17.8,h=39.3,r=-5,ts=39.3,color={213,205,205,0},t="1",tstroke={10,7,18,0,3.8},tshadow={0,2,10,7,18,0}},
{i=85,p=82,k="T",n="Score",cx=47.5,cy=126.5,w=39,h=39.3,ts=39.3,color={213,205,205,0},t="10",tstroke={10,7,18,0,3.8},tshadow={0,2,10,7,18,0}},
{i=86,p=53,k="F",n="MagentaPlayer4",cx=856,cy=73.5,w=90,h=147},
{i=87,p=86,k="L",n="Badge",img="R14",cx=45,cy=61,w=92,h=92},
{i=88,p=86,k="T",n="Rank",cx=8.3,cy=21,w=17.8,h=39.3,r=-5,ts=39.3,color={213,205,205,0},t="1",tstroke={10,7,18,0,3.8},tshadow={0,2,10,7,18,0}},
{i=89,p=86,k="T",n="Score",cx=47.5,cy=126.5,w=39,h=39.3,ts=39.3,color={213,205,205,0},t="10",tstroke={10,7,18,0,3.8},tshadow={0,2,10,7,18,0}},
{i=90,p=53,k="F",n="MagentaPlayer5",cx=957,cy=73.5,w=90,h=147},
{i=91,p=90,k="L",n="Badge",img="R15",cx=45,cy=61,w=92,h=92},
{i=92,p=90,k="T",n="Rank",cx=8.3,cy=21,w=17.8,h=39.3,r=-5,ts=39.3,color={213,205,205,0},t="1",tstroke={10,7,18,0,3.8},tshadow={0,2,10,7,18,0}},
{i=93,p=90,k="T",n="Score",cx=47.5,cy=126.5,w=39,h=39.3,ts=39.3,color={213,205,205,0},t="10",tstroke={10,7,18,0,3.8},tshadow={0,2,10,7,18,0}},
{i=94,p=0,k="F",n="KillFeed",cx=1701.5,cy=204,w=363,h=106},
{i=95,p=94,k="F",n="Kill1",cx=181.5,cy=25,w=363,h=50},
{i=96,p=95,k="F",n="Glow",cx=180,cy=25,w=360,h=50,grad={rot=180,keys={{0,0,0,0,1},{0.4,0,0,0,0.5},{0.6,0,0,0,0.5},{1,0,0,0,1}}}},
{i=97,p=95,k="F",n="Band",cx=181.3,cy=24.9,w=362.6,h=42.4,grad={rot=180,keys={{0,0,0,0,1},{0.4,0,0,0,0.5},{0.6,0,0,0,0.5},{1,0,0,0,1}}}},
{i=98,p=95,k="T",n="Killer",cx=60.3,cy=24.6,w=120.6,h=28.9,ts=28.9,ax="L",t="LiamBorn"},
{i=99,p=95,k="T",n="Victim",cx=291.7,cy=24.6,w=169.4,h=28.9,ts=28.9,ax="L",t="NightKillerYT"},
{i=100,p=94,k="F",n="Kill2",cx=181.5,cy=81,w=363,h=50},
{i=101,p=100,k="F",n="Glow",cx=180,cy=25,w=360,h=50,grad={rot=180,keys={{0,0,0,0,1},{0.4,0,0,0,0.5},{0.6,0,0,0,0.5},{1,0,0,0,1}}}},
{i=102,p=100,k="F",n="Band",cx=181.3,cy=24.9,w=362.6,h=42.4,grad={rot=180,keys={{0,0,0,0,1},{0.4,0,0,0,0.5},{0.6,0,0,0,0.5},{1,0,0,0,1}}}},
{i=103,p=100,k="T",n="Killer",cx=60.3,cy=24.6,w=120.6,h=28.9,ts=28.9,ax="L",t="LiamBorn"},
{i=104,p=100,k="T",n="Victim",cx=291.7,cy=24.6,w=169.4,h=28.9,ts=28.9,ax="L",t="NightKillerYT"},
{i=105,p=0,k="F",n="InkTank",cx=61,cy=539.5,w=40,h=405},
{i=106,p=105,k="F",n="Bar",cx=20,cy=202.5,w=405,h=40,r=-90,grad={rot=90,keys={{0,13,10,24,0},{1,27,22,49,0}}},stroke={10,7,18,0,4,"O"},corner=20,shadows={{0,5,0,0,0,0,0,0.5,0}},clip=1},
{i=107,p=106,k="F",n="Fill",cx=60.8,cy=20,w=121.5,h=40,bg={171,171,171,0},corner=20,clip=1},
{i=108,p=107,k="F",n="Gloss",cx=61,cy=10,w=86,h=6,bg={255,255,255,0.4},corner=3},
{i=109,p=0,k="F",n="Loadout",cx=309.5,cy=945,w=537,h=192},
{i=110,p=109,k="B",n="Item1Btn",cx=75,cy=75,w=150,h=150},
{i=111,p=110,k="L",n="Tile",img="R16",cx=75,cy=75,w=152,h=152},
{i=112,p=110,k="L",n="Icon",cx=74.5,cy=74.5,w=89,h=93,img="R17"},
{i=113,p=109,k="B",n="Item2Btn",cx=235,cy=75,w=150,h=150},
{i=114,p=113,k="L",n="Tile",img="R18",cx=75,cy=75,w=152,h=152},
{i=115,p=113,k="L",n="Icon",cx=74.5,cy=74.5,w=89,h=93,img="R19"},
{i=116,p=109,k="B",n="Item3Btn",cx=395,cy=75,w=150,h=150},
{i=117,p=116,k="L",n="Tile",img="R20",cx=75,cy=75,w=152,h=152},
{i=118,p=116,k="L",n="Icon",cx=74.5,cy=74.5,w=89,h=93,img="R21"},
{i=119,p=109,k="F",n="HealthBar",cx=268.5,cy=175.5,w=537,h=33,grad={rot=90,keys={{0,13,10,24,0},{1,27,22,49,0}}},stroke={10,7,18,0,4,"O"},corner=20,shadows={{0,5,0,0,0,0,0,0.5,0}},clip=1},
{i=120,p=119,k="F",n="Fill",cx=80.6,cy=16.5,w=161.1,h=33,bg={171,171,171,0},corner=20,clip=1},
{i=121,p=120,k="F",n="Gloss",cx=80.5,cy=10,w=125,h=6,bg={255,255,255,0.4},corner=3},
}
local ASSETS = { R1 = "rbxassetid://107562958726544", R2 = "rbxassetid://84573574770331", R3 = "rbxassetid://96874506767713", R4 = "rbxassetid://82556010862783", R5 = "rbxassetid://88375499787270", R6 = "rbxassetid://94300224473860", R7 = "rbxassetid://82831341741625", R8 = "rbxassetid://82831341741625", R9 = "rbxassetid://82831341741625", R10 = "rbxassetid://82831341741625", R11 = "rbxassetid://82831341741625", R12 = "rbxassetid://82831341741625", R13 = "rbxassetid://82831341741625", R14 = "rbxassetid://82831341741625", R15 = "rbxassetid://82831341741625", R16 = "rbxassetid://104341475096740", R17 = "rbxassetid://84082884130591", R18 = "rbxassetid://104341475096740", R19 = "rbxassetid://84082884130591", R20 = "rbxassetid://104341475096740", R21 = "rbxassetid://84082884130591" }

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
assert(folder:FindFirstChild(META.Screen) == nil, "StarterGui.UI." .. META.Screen .. " already exists")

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
	if parent.top and e.k ~= "D" then
		if e.w >= DW - 20 and e.h >= DH - 20 then
			inst.AnchorPoint = Vector2.new(0.5, 0.5)
			inst.Position = UDim2.fromScale(e.cx / DW, e.cy / DH)
			inst.Size = UDim2.fromScale(e.w / DW, e.h / DH)
		else
			local ax, ay = edge(e.cx - e.w / 2, e.w, DW), edge(e.cy - e.h / 2, e.h, DH)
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

local function textLabel(e, parent, shadow)
	local label = Instance.new("TextLabel")
	label.Name = uniqueName(parent, if shadow then e.n .. "Shadow" else e.n)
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
return gui:GetFullName() .. " built: " .. table.concat(summary, ", ") .. (if #missing > 0 then " | MISSING ASSETS: " .. table.concat(missing, ",") else "")
