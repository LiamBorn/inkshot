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
local META = {Screen="FinalGameplayHUDScreen_Import",Folder="Drafts",Center=true,TextFrames=true,Insets="DeviceSafeInsets",Figma="1059:1884 FinalGameplayHUD"}
local PLAN = {
{i=1,p=0,k="F",n="Minimap",cx=145.4,cy=181.7,w=232.3,h=256.7},
{i=2,p=1,k="F",n="Outline",cx=116.2,cy=116.2,w=232.3,h=232.3,bg={10,7,18,0},corner=-1,shadows={{0,4,0,0,10,7,18,0.65,0}}},
{i=3,p=1,k="F",n="MapPlate",cx=115.3,cy=229.2,w=165,h=55},
{i=4,p=3,k="L",n="Panel",img="R1",cx=88.9,cy=27.5,w=148,h=54},
{i=5,p=3,k="L",n="Gloss",img="R2",cx=88.6,cy=27,w=146,h=52},
{i=6,p=3,k="F",n="Key",cx=27.5,cy=27.5,w=55,h=55},
{i=7,p=6,k="F",n="Cap",cx=27.5,cy=27.5,w=55,h=55,bg={8,8,11,0},corner=-1},
{i=8,p=6,k="T",n="Letter",cx=28,cy=27,w=33.7,h=39.6,ts=39.6,t="M"},
{i=9,p=3,k="T",n="Label",cx=105.2,cy=27,w=80.3,h=39.6,ts=39.6,ax="L",t="MAP"},
{i=10,p=0,k="F",n="Timer",cx=959.6,cy=71.4,w=256.3,h=122.9},
{i=11,p=10,k="L",n="Panel",img="R3",cx=128.4,cy=61.5,w=256,h=126},
{i=12,p=10,k="T",n="Clock",cx=128.55,cy=45.4,w=200,h=61.9,ts=61.9,t="01:51"},
{i=13,p=10,k="T",n="Mode",cx=123.1,cy=96.4,w=61.2,h=29.3,ts=29.3,ax="L",t="TDM"},
{i=14,p=10,k="L",n="ModeIcon",img="R4",cx=162.7,cy=99.2,w=28,h=28},
{i=15,p=0,k="F",n="TagCounter",cx=1767.2,cy=85.4,w=241,h=73.1},
{i=16,p=15,k="L",n="Panel",img="R5",cx=144.8,cy=31.8,w=185,h=59},
{i=17,p=15,k="L",n="Gloss",img="R6",cx=147.2,cy=31.7,w=188,h=57},
{i=18,p=15,k="L",n="Icon",img="R7",cx=32.75,cy=33.75,w=75,h=77},
{i=20,p=15,k="T",n="Kills",cx=132.3,cy=28.3,w=96,h=45.9,ts=45.9,t="19",tstroke={10,10,18,0,1.5},tshadow={0,2.62,10,10,18,0.1}},
{i=21,p=15,k="T",n="Streak",cx=132.3,cy=58.9,w=140,h=26.5,ts=26.5,color={255,222,54,0},t="2 Streak",tstroke={10,10,18,0,2.2},tshadow={0,1.66,10,10,18,0.1}},
{i=22,p=0,k="F",n="Top10",cx=974.9,cy=227.8,w=673,h=108.5},
{i=23,p=22,k="F",n="Card1",cx=51.6,cy=52.3,w=135.6,h=135.6},
{i=24,p=23,k="F",n="Splat",cx=72.4,cy=67.9,w=101.9,h=99.2},
{i=25,p=24,k="L",n="RimEdge",img="R8",cx=51,cy=50,w=109,h=107},
{i=26,p=24,k="L",n="Rim",img="R9",cx=51,cy=50,w=104,h=102},
{i=27,p=24,k="L",n="Body",img="R10",cx=49.8,cy=49.3,w=92,h=92},
{i=28,p=24,k="F",n="Well",cx=45.7,cy=48.8,w=43.9,h=43.9,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,3.77,"O"},corner=38.91,clip=1},
{i=29,p=23,k="L",n="Avatar",cx=67.2,cy=67.2,w=44.7,h=44.7,stroke={10,8,18,0,2.68,"O"},corner=-1,fill="af7b97c8:SHEET",img="R11"},
{i=30,p=23,k="T",n="Kills",cx=89.6,cy=101.3,w=63.4,h=44.7,ts=44.7,ax="L",color={162,240,12,0},t="154",tstroke={10,10,18,0,2.6},tshadow={0,2.62,10,10,18,0.1}},
{i=31,p=22,k="F",n="Card2",cx=153.3,cy=53.7,w=116.4,h=116.4},
{i=32,p=31,k="F",n="Splat",cx=62.2,cy=58.3,w=87.5,h=85.2},
{i=33,p=32,k="L",n="RimEdge",img="R12",cx=43.8,cy=42.8,w=94,h=92},
{i=34,p=32,k="L",n="Rim",img="R13",cx=44,cy=43,w=90,h=88},
{i=35,p=32,k="L",n="Body",img="R14",cx=42.6,cy=42.2,w=79,h=79},
{i=36,p=32,k="F",n="Well",cx=39.3,cy=41.9,w=37.7,h=37.7,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,3.23,"O"},corner=33.41,clip=1},
{i=37,p=31,k="L",n="Avatar",cx=57.7,cy=57.7,w=38.4,h=38.4,stroke={10,8,18,0,2.3,"O"},corner=-1,fill="9a04fe2c:SHEET",img="R15"},
{i=38,p=31,k="T",n="Kills",cx=90.8,cy=82.3,w=64,h=38.1,ts=38.1,ax="L",color={162,240,12,0},t="60",tstroke={10,10,18,0,2.6},tshadow={0,1.98,10,10,18,0.1}},
{i=39,p=31,k="T",n="Rank",cx=52.05,cy=29.4,w=62,h=27.7,ts=27.7,ax="L",t="2nd",tstroke={10,10,18,0,2.2},tshadow={0,1.58,10,10,18,0.1}},
{i=40,p=22,k="F",n="Card3",cx=242,cy=54.2,w=120.2,h=120.2},
{i=41,p=40,k="F",n="Splat",cx=64.2,cy=60.2,w=90.4,h=88},
{i=42,p=41,k="L",n="RimEdge",img="R16",cx=45.3,cy=44.3,w=97,h=95},
{i=43,p=41,k="L",n="Rim",img="R17",cx=45.5,cy=44.5,w=93,h=91},
{i=44,p=41,k="L",n="Body",img="R18",cx=44.2,cy=43.8,w=82,h=82},
{i=45,p=41,k="F",n="Well",cx=40.6,cy=43.3,w=39,h=39,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,3.34,"O"},corner=34.51,clip=1},
{i=46,p=40,k="L",n="Avatar",cx=59.6,cy=59.6,w=39.7,h=39.7,stroke={10,8,18,0,2.38,"O"},corner=-1,fill="a78101b4:SHEET",img="R19"},
{i=47,p=40,k="T",n="Kills",cx=96.65,cy=84.5,w=60,h=36.2,ts=36.2,ax="L",color={253,58,228,0},t="51",tstroke={10,10,18,0,2.6},tshadow={0,2.06,10,10,18,0.1}},
{i=48,p=40,k="T",n="Rank",cx=52.75,cy=29.3,w=62,h=29.5,ts=29.5,ax="L",t="3rd",tstroke={10,10,18,0,2.2},tshadow={0,1.75,10,10,18,0.1}},
{i=49,p=22,k="F",n="Card4",cx=330.3,cy=54.6,w=120.2,h=120.2},
{i=50,p=49,k="F",n="Splat",cx=64.2,cy=60.2,w=90.4,h=88},
{i=51,p=50,k="L",n="RimEdge",img="R20",cx=45.3,cy=44.3,w=97,h=95},
{i=52,p=50,k="L",n="Rim",img="R21",cx=45.5,cy=44.5,w=93,h=91},
{i=53,p=50,k="L",n="Body",img="R22",cx=44.2,cy=43.8,w=82,h=82},
{i=54,p=50,k="F",n="Well",cx=40.6,cy=43.3,w=39,h=39,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,3.34,"O"},corner=34.51,clip=1},
{i=55,p=49,k="L",n="Avatar",cx=59.6,cy=59.6,w=39.7,h=39.7,stroke={10,8,18,0,2.38,"O"},corner=-1,fill="16adc701:SHEET",img="R23"},
{i=56,p=49,k="T",n="Kills",cx=98,cy=84.8,w=56,h=33.4,ts=33.4,ax="L",color={253,58,228,0},t="19",tstroke={10,10,18,0,2.6},tshadow={0,1.9,10,10,18,0.1}},
{i=57,p=49,k="T",n="Rank",cx=52.4,cy=31.3,w=62,h=29.5,ts=29.5,ax="L",t="4th",tstroke={10,10,18,0,2.2},tshadow={0,1.75,10,10,18,0.1}},
{i=58,p=22,k="F",n="Card5",cx=420.6,cy=53.7,w=120.2,h=120.2},
{i=59,p=58,k="F",n="Splat",cx=64.2,cy=60.2,w=90.4,h=88},
{i=60,p=59,k="L",n="RimEdge",img="R24",cx=45.3,cy=44.3,w=97,h=95},
{i=61,p=59,k="L",n="Rim",img="R25",cx=45.5,cy=44.5,w=93,h=91},
{i=62,p=59,k="L",n="Body",img="R26",cx=44.2,cy=43.8,w=82,h=82},
{i=63,p=59,k="F",n="Well",cx=40.6,cy=43.3,w=39,h=39,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,3.34,"O"},corner=34.51,clip=1},
{i=64,p=58,k="L",n="Avatar",cx=59.6,cy=59.6,w=39.7,h=39.7,stroke={10,8,18,0,2.38,"O"},corner=-1,fill="b6005b52:SHEET",img="R27"},
{i=65,p=58,k="T",n="Kills",cx=116.7,cy=84.9,w=60,h=38.8,ts=38.8,ax="L",color={162,240,12,0},t="1",tstroke={10,10,18,0,2.6},tshadow={0,2.02,10,10,18,0.1}},
{i=66,p=58,k="T",n="Rank",cx=52.15,cy=31.3,w=62,h=29.5,ts=29.5,ax="L",t="5th",tstroke={10,10,18,0,2.2},tshadow={0,1.75,10,10,18,0.1}},
{i=67,p=22,k="F",n="Card6",cx=508.4,cy=54.2,w=120.2,h=120.2},
{i=68,p=67,k="F",n="Splat",cx=64.2,cy=60.2,w=90.4,h=88},
{i=69,p=68,k="L",n="RimEdge",img="R28",cx=45.3,cy=44.3,w=97,h=95},
{i=70,p=68,k="L",n="Rim",img="R29",cx=45.5,cy=44.5,w=93,h=91},
{i=71,p=68,k="L",n="Body",img="R30",cx=44.2,cy=43.8,w=82,h=82},
{i=72,p=68,k="F",n="Well",cx=40.6,cy=43.3,w=39,h=39,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,3.34,"O"},corner=34.51,clip=1},
{i=73,p=67,k="L",n="Avatar",cx=59.6,cy=59.6,w=39.7,h=39.7,stroke={10,8,18,0,2.38,"O"},corner=-1,fill="2fd7fc19:SHEET",img="R31"},
{i=74,p=67,k="T",n="Kills",cx=112.75,cy=84.7,w=60,h=38.1,ts=38.1,ax="L",color={162,240,12,0},t="9",tstroke={10,10,18,0,2.6},tshadow={0,1.98,10,10,18,0.1}},
{i=75,p=67,k="T",n="Rank",cx=52.35,cy=31.8,w=62,h=29.5,ts=29.5,ax="L",t="6th",tstroke={10,10,18,0,2.2},tshadow={0,1.75,10,10,18,0.1}},
{i=76,p=22,k="F",n="Card7",cx=598.2,cy=53.7,w=120.2,h=120.2},
{i=77,p=76,k="F",n="Splat",cx=64.2,cy=60.2,w=90.4,h=88},
{i=78,p=77,k="L",n="RimEdge",img="R32",cx=45.3,cy=44.3,w=97,h=95},
{i=79,p=77,k="L",n="Rim",img="R33",cx=45.5,cy=44.5,w=93,h=91},
{i=80,p=77,k="L",n="Body",img="R34",cx=44.2,cy=43.8,w=82,h=82},
{i=81,p=77,k="F",n="Well",cx=40.6,cy=43.3,w=39,h=39,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,3.34,"O"},corner=34.51,clip=1},
{i=82,p=76,k="L",n="Avatar",cx=59.6,cy=59.6,w=39.7,h=39.7,stroke={10,8,18,0,2.38,"O"},corner=-1,fill="255e43f9:SHEET",img="R35"},
{i=83,p=76,k="T",n="Kills",cx=117.6,cy=85.2,w=60,h=37.3,ts=37.3,ax="L",color={253,58,228,0},t="1",tstroke={10,10,18,0,2.6},tshadow={0,1.94,10,10,18,0.1}},
{i=84,p=76,k="T",n="Rank",cx=52.55,cy=31.3,w=62,h=29.5,ts=29.5,ax="L",t="7th",tstroke={10,10,18,0,2.2},tshadow={0,1.75,10,10,18,0.1}},
{i=85,p=22,k="L",n="Trophy",img="R36",cx=20,cy=20.95,w=42,h=44},
{i=87,p=0,k="F",n="CoinFeed",cx=963.8,cy=791,w=288,h=220.8},
{i=108,p=87,k="F",n="Unit",cx=141.2,cy=19.9,w=354,h=89},
{i=109,p=108,k="F",n="Plate",cx=177,cy=44.5,w=354,h=89},
{i=110,p=109,k="L",n="Drop1",img="R42",cx=55.2,cy=8.5,w=22,h=19},
{i=111,p=109,k="L",n="Drop2",img="R43",cx=108.2,cy=19.3,w=17,h=11},
{i=112,p=109,k="L",n="Drop3",img="R44",cx=134.6,cy=71.3,w=15,h=12},
{i=113,p=109,k="L",n="Drop4",img="R45",cx=261.3,cy=26.3,w=15,h=11},
{i=114,p=109,k="L",n="Drop5",img="R46",cx=347.4,cy=47,w=17,h=13},
{i=115,p=109,k="L",n="Outline",tint={180,25,0},img="R47",cx=173.5,cy=49.4,w=349,h=83},
{i=116,p=109,k="L",n="Body",img="R48",cx=173.7,cy=49.4,w=345,h=81},
{i=117,p=109,k="L",n="Bar",img="R49",cx=187,cy=49.3,w=299,h=57},
{i=118,p=109,k="L",n="Waves",img="R50",cx=186.2,cy=54.5,w=284,h=14},
{i=119,p=109,k="L",n="BarLine",tint={228,63,0},img="R51",cx=185.7,cy=46.2,w=289,h=35},
{i=120,p=109,k="L",n="Gloss",img="R52",cx=172.7,cy=48.9,w=340,h=76},
{i=123,p=108,k="L",n="Coin",cx=53.5,cy=43.5,w=45,h=45,fill="8739534e:FILL",img="R53"},
{i=121,p=108,k="T",n="Amount",cx=117,cy=42.4,w=78,h=44.7,ts=44.7,ax="L",color={255,222,54,0},t="915",tstroke={10,10,18,0,3},tshadow={0,2.62,10,10,18,0.1}},
{i=122,p=108,k="T",n="Reason",cx=246.2,cy=43.3,w=172,h=28.2,ts=28.2,ax="L",t="Tagged Eva!",tstroke={10,10,18,0,2},tshadow={0,1.5,10,10,18,0.1}},
{i=88,p=87,k="F",n="Bonus1",cx=132.4,cy=63.5,w=150.5,h=32.2},
{i=89,p=88,k="T",n="Amount",cx=60,cy=16.4,w=56,h=31,ts=31,ax="L",color={255,222,54,0},t="75",tstroke={10,10,18,0,2.2},tshadow={0,1.61,10,10,18,0.1}},
{i=90,p=88,k="T",n="Reason",cx=187.45,cy=17.3,w=210,h=18.9,ts=18.9,ax="L",t="Regicide!",tstroke={10,10,18,0,1.6},tshadow={0,1.5,10,10,18,0.1}},
{i=91,p=88,k="L",n="Coin",cx=16,cy=16,w=32,h=32,fill="8739534e:FILL",img="R37"},
{i=92,p=87,k="F",n="Bonus2",cx=130.6,cy=98.4,w=192.9,h=32},
{i=93,p=92,k="T",n="Amount",cx=60.7,cy=16.8,w=56,h=28.1,ts=28.1,ax="L",color={255,222,54,0},t="100",tstroke={10,10,18,0,2.2},tshadow={0,1.58,10,10,18,0.1}},
{i=94,p=92,k="T",n="Reason",cx=197.9,cy=17.7,w=210,h=18.4,ts=18.4,ax="L",t="2 Tag Streak!",tstroke={10,10,18,0,1.6},tshadow={0,1.5,10,10,18,0.1}},
{i=95,p=92,k="L",n="Coin",cx=16,cy=16,w=32,h=32,fill="8739534e:FILL",img="R38"},
{i=96,p=87,k="F",n="Bonus3",cx=129.8,cy=133.5,w=225.3,h=32.3},
{i=97,p=96,k="T",n="Amount",cx=62,cy=16.3,w=56,h=30.5,ts=30.5,ax="L",color={255,222,54,0},t="20",tstroke={10,10,18,0,2.2},tshadow={0,1.58,10,10,18,0.1}},
{i=98,p=96,k="T",n="Reason",cx=188.35,cy=18.7,w=210,h=19.6,ts=19.6,ax="L",t="Gun Level 4 Bonus",tstroke={10,10,18,0,1.6},tshadow={0,1.5,10,10,18,0.1}},
{i=99,p=96,k="L",n="Coin",cx=16,cy=16,w=32,h=32,fill="8739534e:FILL",img="R39"},
{i=100,p=87,k="F",n="Hist1",cx=126.8,cy=169,w=195.3,h=37.2,op=0.42},
{i=101,p=100,k="T",n="Amount",cx=64.9,cy=18.6,w=56,h=35.1,ts=35.1,ax="L",color={255,222,54,0},t="150",tstroke={10,10,18,0,2.2},tshadow={0,2.06,10,10,18,0.1}},
{i=102,p=100,k="T",n="Reason",cx=207.3,cy=18.3,w=210,h=19.6,ts=19.6,ax="L",t="Tagged Eva!",tstroke={10,10,18,0,1.6},tshadow={0,1.5,10,10,18,0.1}},
{i=103,p=100,k="L",n="Coin",cx=18.5,cy=18.5,w=37,h=37,fill="8739534e:FILL",img="R40"},
{i=104,p=87,k="F",n="Hist2",cx=127.8,cy=204.4,w=277.4,h=34,op=0.22},
{i=105,p=104,k="T",n="Amount",cx=61.65,cy=17,w=56,h=32.5,ts=32.5,ax="L",color={255,222,54,0},t="200",tstroke={10,10,18,0,2.2},tshadow={0,1.9,10,10,18,0.1}},
{i=106,p=104,k="T",n="Reason",cx=199.4,cy=17.7,w=210,h=20.1,ts=20.1,ax="L",t="Took down Eva's Drone!",tstroke={10,10,18,0,1.6},tshadow={0,1.5,10,10,18,0.1}},
{i=107,p=104,k="L",n="Coin",cx=17,cy=17,w=34,h=34,fill="8739534e:FILL",img="R41"},
{i=124,p=0,k="F",n="KillFeed",cx=186,cy=964.9,w=289.9,h=137.7},
{i=125,p=124,k="F",n="Kill1",cx=138.3,cy=15.8,w=274.6,h=31.6},
{i=126,p=125,k="L",n="Strip",img="R54",cx=137.5,cy=15,w=268,h=33},
{i=127,p=125,k="L",n="Gloss",img="R55",cx=137.6,cy=14.7,w=266,h=31},
{i=128,p=125,k="T",n="Attacker",cx=91.3,cy=15.3,w=147.1,h=25.2,font="Other:Nunito:ExtraBold",ts=25.2,ax="L",color={56,217,255,0},t="Eva_cookie24"},
{i=129,p=125,k="L",n="Arrow",tint={56,217,255},img="R56",cx=167.4,cy=15.1,w=18,h=15},
{i=130,p=125,k="T",n="Victim",cx=224.4,cy=13.3,w=84.6,h=21.1,font="Other:Nunito:ExtraBold",ts=21.1,ax="L",color={255,61,110,0},t="Ottolu12"},
{i=131,p=124,k="F",n="Kill2",cx=127.2,cy=50.4,w=252.5,h=30.7},
{i=132,p=131,k="L",n="Strip",img="R57",cx=126.4,cy=15.5,w=246,h=34},
{i=133,p=131,k="L",n="Gloss",img="R58",cx=126.4,cy=15.3,w=243,h=31},
{i=134,p=131,k="T",n="Attacker",cx=70.1,cy=13.8,w=99.4,h=23.5,font="Other:Nunito:ExtraBold Italic",ts=23.5,ax="L",color={255,222,54,0},t="LiamBorn"},
{i=135,p=131,k="L",n="Arrow",tint={56,217,255},img="R59",cx=126.1,cy=15.6,w=18,h=16},
{i=136,p=131,k="T",n="Victim",cx=191.1,cy=14.7,w=107.9,h=23.9,font="Other:Nunito:ExtraBold",ts=23.9,ax="L",color={56,217,255,0},t="bot_jeams"},
{i=137,p=124,k="F",n="Kill3",cx=137.8,cy=86.8,w=275.5,h=31.6},
{i=138,p=137,k="L",n="Strip",img="R60",cx=137.9,cy=15.5,w=269,h=34},
{i=139,p=137,k="L",n="Gloss",img="R61",cx=138.1,cy=14.8,w=266,h=31},
{i=140,p=137,k="T",n="Attacker",cx=91.3,cy=15.3,w=147.1,h=25.2,font="Other:Nunito:ExtraBold",ts=25.2,ax="L",color={56,217,255,0},t="Eva_cookie24"},
{i=141,p=137,k="L",n="Arrow",tint={56,217,255},img="R62",cx=167.4,cy=15.1,w=18,h=15},
{i=142,p=137,k="T",n="Victim",cx=224.3,cy=13.5,w=83.5,h=20.9,font="Other:Nunito:ExtraBold",ts=20.9,ax="L",color={255,61,110,0},t="Ottolu12"},
{i=143,p=124,k="F",n="Kill4",cx=145,cy=122.4,w=289.9,h=30.7},
{i=144,p=143,k="L",n="Strip",img="R63",cx=145.4,cy=15.5,w=284,h=34},
{i=145,p=143,k="L",n="Gloss",img="R64",cx=145.4,cy=15.3,w=281,h=31},
{i=146,p=143,k="T",n="Attacker",cx=70.1,cy=14.3,w=99.4,h=23.5,font="Other:Nunito:ExtraBold Italic",ts=23.5,ax="L",color={255,222,54,0},t="LiamBorn"},
{i=147,p=143,k="L",n="Arrow",tint={56,217,255},img="R65",cx=127,cy=15.6,w=18,h=16},
{i=148,p=143,k="T",n="Victim",cx=210.9,cy=14.6,w=148.2,h=25.6,font="Other:Nunito:ExtraBold",ts=25.6,ax="L",color={56,217,255,0},t="Eva_cookie24"},
{i=149,p=0,k="F",n="Currency",cx=1754.2,cy=540.1,w=265,h=52.8},
{i=150,p=149,k="L",n="Panel",img="R66",cx=142.8,cy=26.5,w=233,h=54},
{i=151,p=149,k="L",n="Gloss",img="R67",cx=151.2,cy=26.3,w=228,h=52},
{i=152,p=149,k="L",n="CoinBack",tint={8,8,11},img="R68",cx=28.5,cy=26.5,w=59,h=55},
{i=153,p=149,k="L",n="Coin",cx=27.7,cy=25.8,w=45,h=45,fill="8739534e:FILL",img="R69"},
{i=154,p=149,k="T",n="Amount",cx=170.7,cy=26.3,w=165,h=39.6,ts=39.6,ax="L",t="100,460"},
{i=155,p=0,k="F",n="PointsL",cx=718.4,cy=90,w=214.7,h=148},
{i=156,p=155,k="L",n="RimEdge",img="R70",cx=113.9,cy=74.5,w=208,h=155},
{i=157,p=155,k="L",n="Rim",img="R71",cx=113.9,cy=74,w=204,h=150},
{i=158,p=155,k="L",n="Body",img="R72",cx=111.4,cy=73.4,w=180,h=136},
{i=159,p=155,k="T",n="Score",cx=111.5,cy=94.7,w=92,h=40.4,r=7.1,ts=40.4,t="75",tstroke={10,7,18,0,3},tshadow={0,2,10,7,18,0}},
{i=160,p=155,k="T",n="Label",cx=111.1,cy=47.9,w=142.3,h=34.7,r=7.1,ts=34.7,t="Points",tstroke={10,7,18,0,3},tshadow={0,2,10,7,18,0}},
{i=161,p=155,k="L",n="Drop1",img="R73",cx=71.5,cy=140.3,w=19,h=19},
{i=162,p=155,k="L",n="Drop2",img="R74",cx=7.5,cy=94.1,w=19,h=19},
{i=163,p=155,k="L",n="Drop3",img="R75",cx=140.8,cy=136.6,w=28,h=27},
{i=164,p=155,k="L",n="Drop4",img="R76",cx=196,cy=62.2,w=19,h=19},
{i=165,p=0,k="F",n="PointsR",cx=1201.4,cy=90,w=214.7,h=148},
{i=166,p=165,k="L",n="RimEdge",img="R77",cx=113.9,cy=74.5,w=208,h=155},
{i=167,p=165,k="L",n="Rim",img="R78",cx=113.9,cy=74,w=204,h=150},
{i=168,p=165,k="L",n="Body",img="R79",cx=111,cy=74.5,w=180,h=139},
{i=169,p=165,k="T",n="Score",cx=111.5,cy=94.7,w=92,h=40.4,r=-7,ts=40.4,t="75",tstroke={10,7,18,0,3},tshadow={0,2,10,7,18,0}},
{i=170,p=165,k="T",n="Label",cx=111.1,cy=47.9,w=142.3,h=34.7,r=-7,ts=34.7,t="Points",tstroke={10,7,18,0,3},tshadow={0,2,10,7,18,0}},
{i=171,p=165,k="L",n="Drop1",img="R80",cx=71.5,cy=140.3,w=19,h=19},
{i=172,p=165,k="L",n="Drop2",img="R81",cx=7.5,cy=94.1,w=19,h=19},
{i=173,p=165,k="L",n="Drop3",img="R82",cx=140.8,cy=136.6,w=28,h=27},
{i=174,p=165,k="L",n="Drop4",img="R83",cx=196,cy=62.2,w=19,h=19},
{i=175,p=0,k="F",n="Announcement",cx=966.5,cy=334.5,w=685,h=99},
{i=176,p=175,k="F",n="Plate",cx=342.5,cy=49.5,w=685,h=99},
{i=177,p=176,k="L",n="Drop1",img="R84",cx=106.9,cy=9.5,w=41,h=21},
{i=178,p=176,k="L",n="Drop2",img="R85",cx=208.9,cy=21.5,w=30,h=12},
{i=179,p=176,k="L",n="Drop3",img="R86",cx=260.4,cy=79.7,w=27,h=14},
{i=180,p=176,k="L",n="Drop4",img="R87",cx=505.5,cy=29.2,w=27,h=12},
{i=181,p=176,k="L",n="Drop5",img="R88",cx=671.8,cy=52.7,w=30,h=15},
{i=182,p=176,k="L",n="Outline",tint={180,25,0},img="R89",cx=335.5,cy=54.9,w=673,h=92},
{i=183,p=176,k="L",n="Body",img="R90",cx=336.3,cy=54.5,w=666,h=89},
{i=184,p=176,k="L",n="Bar",img="R91",cx=361.5,cy=54.7,w=576,h=63},
{i=185,p=176,k="L",n="Waves",img="R92",cx=359.9,cy=60.9,w=547,h=16},
{i=186,p=176,k="L",n="BarLine",tint={228,63,0},img="R93",cx=359.2,cy=51.5,w=557,h=39},
{i=187,p=176,k="L",n="Gloss",img="R94",cx=334.2,cy=54.2,w=656,h=84},
{i=188,p=175,k="T",n="Line",cx=360.5,cy=50.8,w=560,h=28.2,ts=28.2,t="LIAMBORN IS ON A 5 KILL STREAK",tstroke={10,10,18,0,2},tshadow={0,1.5,10,10,18,0.1}}
}
local ASSETS = {R1="rbxassetid://111232166492996",R2="rbxassetid://86962764807053",R3="rbxassetid://101142535338644",R4="rbxassetid://79349595390545",R5="rbxassetid://107186294048895",R6="rbxassetid://132943344109731",R7="rbxassetid://118455499620034",R8="rbxassetid://112439496497647",R9="rbxassetid://115866689403121",R10="rbxassetid://79799152341770",R11="rbxassetid://76252964202359",R12="rbxassetid://89827992609840",R13="rbxassetid://80599297378065",R14="rbxassetid://110246562893625",R15="rbxassetid://99781320750760",R16="rbxassetid://127823029203184",R17="rbxassetid://140515335191252",R18="rbxassetid://105525518751660",R19="rbxassetid://93089585923541",R20="rbxassetid://127823029203184",R21="rbxassetid://140515335191252",R22="rbxassetid://105525518751660",R23="rbxassetid://107767095918233",R24="rbxassetid://127823029203184",R25="rbxassetid://73691068261138",R26="rbxassetid://85879504669567",R27="rbxassetid://105683184242006",R28="rbxassetid://127823029203184",R29="rbxassetid://73691068261138",R30="rbxassetid://85879504669567",R31="rbxassetid://73132210254561",R32="rbxassetid://127823029203184",R33="rbxassetid://140515335191252",R34="rbxassetid://105525518751660",R35="rbxassetid://131773355668599",R36="rbxassetid://72810883155034",R37="rbxassetid://125777967907277",R38="rbxassetid://125777967907277",R39="rbxassetid://125777967907277",R40="rbxassetid://125777967907277",R41="rbxassetid://125777967907277",R42="rbxassetid://113330415586844",R43="rbxassetid://86915219233709",R44="rbxassetid://106663010780689",R45="rbxassetid://119997680469616",R46="rbxassetid://116939124183421",R47="rbxassetid://92460848961803",R48="rbxassetid://121746202169139",R49="rbxassetid://139181567900765",R50="rbxassetid://99397823256171",R51="rbxassetid://98279109917809",R52="rbxassetid://75956849257315",R53="rbxassetid://125777967907277",R54="rbxassetid://89220869307698",R55="rbxassetid://97844348022961",R56="rbxassetid://90770875768819",R57="rbxassetid://129824014927986",R58="rbxassetid://112160631423544",R59="rbxassetid://88431299161255",R60="rbxassetid://117798836776470",R61="rbxassetid://97844348022961",R62="rbxassetid://90770875768819",R63="rbxassetid://98968689562114",R64="rbxassetid://116487622305914",R65="rbxassetid://88431299161255",R66="rbxassetid://114238258756473",R67="rbxassetid://107640497821661",R68="rbxassetid://87101936803049",R69="rbxassetid://125777967907277",R70="rbxassetid://95051245663343",R71="rbxassetid://72923838108075",R72="rbxassetid://99578584894331",R73="rbxassetid://115108495968405",R74="rbxassetid://115108495968405",R75="rbxassetid://109703031882945",R76="rbxassetid://115108495968405",R77="rbxassetid://95051245663343",R78="rbxassetid://124140556466077",R79="rbxassetid://71731020331771",R80="rbxassetid://133502542710075",R81="rbxassetid://133502542710075",R82="rbxassetid://97370143485192",R83="rbxassetid://133502542710075",R84="rbxassetid://112020350461713",R85="rbxassetid://86691144463566",R86="rbxassetid://136815460527582",R87="rbxassetid://132367443156279",R88="rbxassetid://126619595020609",R89="rbxassetid://87975650912507",R90="rbxassetid://80358880763799",R91="rbxassetid://115578643329154",R92="rbxassetid://115656949580498",R93="rbxassetid://81038634950102",R94="rbxassetid://118556381739876"}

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
