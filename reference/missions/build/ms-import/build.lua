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
local META = {Screen="MissionsScreen_Import",Folder="Drafts",Center=true,Board=true,TextFrames=true,Insets="None",Figma="1598:407 FinalChallanges"}
local PLAN = {
{i=1,p=0,k="F",n="BaseColor",cx=960,cy=540,w=1920,h=1080,bg={255,200,92,0}},
{i=2,p=0,k="L",n="Pattern",img="R1",cx=960,cy=540,w=1922,h=1082},
{i=3,p=0,k="F",n="SplatsBehind",cx=1237.5,cy=606.5,w=1365,h=947},
{i=4,p=3,k="L",n="SplatTL",img="R2",cx=120,cy=120,w=242,h=242},
{i=5,p=3,k="L",n="SplatTR",img="R3",cx=1095.4,cy=113.4,w=162,h=162},
{i=6,p=3,k="L",n="SplatBR",img="R4",cx=1252,cy=848.5,w=230,h=201},
{i=7,p=0,k="F",n="Menu",cx=909.6,cy=548,w=1823.1,h=1105.9},
{i=8,p=7,k="F",n="RewardPanel",cx=381,cy=553,w=762.1,h=1105.9},
{i=9,p=8,k="L",n="Panel",img="R5",cx=283.6,cy=558.9,w=600,h=1139},
{i=10,p=8,k="L",n="SplatsOnBorder",img="R6",cx=678,cy=989,w=172,h=172},
{i=11,p=8,k="L",n="Rail",img="R7",cx=222,cy=545,w=442,h=1082},
{i=12,p=8,k="F",n="NextReward",cx=173.5,cy=162.8,w=342,h=66.4},
{i=13,p=12,k="T",n="NextLabel",cx=170.3,cy=10.7,w=169.4,h=22.2,ts=22.2,color={154,154,154,0},t="NEXT REWARD"},
{i=14,p=12,k="T",n="NextName",cx=171,cy=45.9,w=366.5,h=41.2,ts=41.2,t="KOI CRATE"},
{i=15,p=8,k="F",n="Ring",cx=172.9,cy=355.9,w=280.3,h=280.3},
{i=16,p=15,k="L",n="Track",tint={42,42,42},img="R8",cx=140.5,cy=140.5,w=283,h=283},
{i=17,p=15,k="L",n="Arc",img="R9",cx=140.2,cy=140.2,w=317,h=317},
{i=18,p=15,k="L",n="Portrait",cx=140.2,cy=140.2,w=199.7,h=199.7,corner=-1,fill="0b0f2b08:FILL",img="R10"},
{i=19,p=15,k="F",n="PortraitRing",cx=140.2,cy=140.2,w=199.7,h=199.7,stroke={255,255,255,0,3.84,"I"},corner=-1},
{i=20,p=8,k="F",n="CountPill",cx=173,cy=531,w=150,h=46},
{i=21,p=20,k="L",n="Art",img="R11",cx=75,cy=27,w=164,h=60},
{i=22,p=20,k="T",n="Label",cx=77,cy=23,w=158.8,h=40.4,ts=40.4,color={0,0,0,0},t="18/19"},
{i=23,p=8,k="F",n="ClaimableTag",cx=173,cy=592,w=272,h=46},
{i=24,p=23,k="F",n="Tag",cx=136,cy=23,w=272,h=46},
{i=25,p=24,k="L",n="Art",img="R12",cx=136,cy=27,w=286,h=60},
{i=26,p=24,k="T",n="Label",cx=139.6,cy=23,w=284.6,h=28.9,ts=28.9,t="2 Rewards Claimable!"},
{i=27,p=8,k="F",n="PeriodTabs",cx=228.3,cy=833.5,w=400,h=197},
{i=28,p=27,k="B",n="DailyBtn",cx=200,cy=51.5,w=400,h=103},
{i=29,p=28,k="L",n="Art",img="R13",cx=200,cy=51.5,w=432,h=135},
{i=30,p=28,k="L",n="Texture",img="R14",cx=200,cy=51.5,w=402,h=105},
{i=31,p=28,k="T",n="Label",cx=88.7,cy=51.7,w=169.3,h=57.8,ts=57.8,t="DAILY"},
{i=32,p=28,k="F",n="TimerPill",cx=276.5,cy=51.6,w=153.6,h=43.2},
{i=33,p=32,k="F",n="Pill",cx=76.8,cy=21.6,w=153.6,h=43.2,bg={19,19,19,0},corner=21.6},
{i=34,p=32,k="L",n="Clock",tint={255,255,255},img="R15",cx=26.4,cy=22.6,w=22,h=22},
{i=35,p=32,k="T",n="Time",cx=82.5,cy=21.8,w=81.4,h=23.8,ts=23.8,t="19H 14M"},
{i=36,p=27,k="B",n="ResetBtn",cx=175.7,cy=158,w=350,h=78},
{i=37,p=36,k="L",n="Art",img="R16",cx=175,cy=43,w=364,h=92},
{i=38,p=36,k="T",n="Label",cx=77.7,cy=38.7,w=168.7,h=46.2,ts=46.2,color={200,200,200,0},t="RESET"},
{i=39,p=36,k="F",n="Sure",v=0,cx=175,cy=39,w=350,h=78},
{i=40,p=39,k="L",n="Art",tint={255,61,94},img="R17",cx=175,cy=39,w=352,h=80},
{i=41,p=39,k="T",n="Label",cx=77.7,cy=38.7,w=168.7,h=46.2,ts=46.2,t="SURE?"},
{i=42,p=36,k="F",n="TimerPill",cx=261.8,cy=38.6,w=153.6,h=43.2},
{i=43,p=42,k="F",n="Pill",cx=76.8,cy=21.6,w=153.6,h=43.2,bg={19,19,19,0},corner=21.6},
{i=44,p=42,k="L",n="Clock",tint={255,255,255},img="R18",cx=26.4,cy=22.6,w=22,h=22},
{i=45,p=42,k="T",n="Time",cx=82.5,cy=21.8,w=81.4,h=23.8,ts=23.8,t="19H 14M"},
{i=46,p=7,k="F",n="SubTabs",cx=1235,cy=134,w=634,h=137.3},
{i=47,p=46,k="B",n="ChallengesBtn",cx=450.7,cy=68.7,w=366.7,h=137.3},
{i=48,p=47,k="L",n="TabSplat",img="R19",cx=69,cy=69,w=140,h=140},
{i=49,p=47,k="L",n="ArtOn",img="R20",cx=213.7,cy=72.2,w=338,h=107},
{i=50,p=47,k="L",n="Texture",img="R21",cx=213.7,cy=72.2,w=308,h=77},
{i=51,p=47,k="T",n="Label",cx=213.7,cy=72.2,w=328.4,h=46.2,ts=46.2,t="CHALLENGES"},
{i=52,p=46,k="B",n="RewardsBtn",cx=153,cy=74.7,w=306,h=70},
{i=53,p=52,k="L",n="ArtOff",img="R22",cx=153,cy=39,w=320,h=84},
{i=54,p=52,k="T",n="Label",cx=153,cy=35.5,w=201.2,h=46.2,ts=46.2,color={200,200,200,0},t="REWARDS"},
{i=55,p=7,k="F",n="List",cx=1248.1,cy=617.4,w=1150.1,h=826.8},
{i=56,p=55,k="F",n="Special",cx=575.1,cy=109.1,w=1150.1,h=218.1},
{i=57,p=56,k="F",n="SpecialTag",cx=144.5,cy=20,w=289,h=40.1},
{i=58,p=57,k="L",n="Art",img="R23",cx=144.5,cy=24.5,w=303,h=55},
{i=59,p=57,k="T",n="Label",cx=143.7,cy=19.5,w=224.5,h=23.1,ts=23.1,color={255,194,74,0},t="SPECIAL CHALLENGES"},
{i=60,p=56,k="F",n="SpecialRow1",cx=577.5,cy=89.5,w=1145.3,h=76.8},
{i=61,p=60,k="L",n="Card",img="R24",cx=572.7,cy=43.5,w=1159,h=91},
{i=62,p=60,k="T",n="Title",cx=403.3,cy=27.5,w=750,h=21.4,ts=21.4,ax="L",t="COMPLETE 3 DAILY CHALLENGES"},
{i=63,p=60,k="F",n="Progress",cx=335.3,cy=53.8,w=612.9,h=19},
{i=64,p=63,k="F",n="Bar",cx=287.5,cy=9.5,w=575,h=9.6,bg={21,21,21,0},corner=1.92},
{i=65,p=63,k="F",n="Fill",cx=35.9,cy=9.6,w=71,h=10,grad={rot=0,keys={{0,174,255,187,0},{1,73,243,101,0}}},corner=1.92},
{i=66,p=63,k="T",n="Count",cx=651.9,cy=9.6,w=130,h=18.3,ts=18.3,ax="L",t="0/3"},
{i=67,p=60,k="F",n="Chips",cx=1071.3,cy=40,w=60.3,h=24.2},
{i=68,p=67,k="F",n="Coin",cx=30.1,cy=12.1,w=60.3,h=24.2},
{i=69,p=68,k="T",n="Amount",cx=59.3,cy=12.3,w=64,h=23.1,ts=23.1,ax="L",t="500"},
{i=70,p=68,k="L",n="Icon",cx=11.5,cy=11.5,w=23,h=23,fill="268adc1d:FILL",img="R25"},
{i=71,p=60,k="B",n="ClaimBtn",v=0,cx=1050.9,cy=38.4,w=128,h=46},
{i=72,p=71,k="L",n="Art",img="R26",cx=64,cy=23,w=160,h=78},
{i=73,p=71,k="T",n="Label",cx=62,cy=25,w=67.6,h=23.1,ts=23.1,t="CLAIM"},
{i=74,p=71,k="F",n="Claimed",v=0,cx=64,cy=23,w=128,h=46},
{i=75,p=74,k="L",n="Art",tint={27,27,27},img="R27",cx=64,cy=23,w=130,h=48},
{i=76,p=74,k="T",n="Label",cx=73,cy=25,w=71.8,h=17.3,ts=17.3,color={143,143,143,0},t="CLAIMED"},
{i=77,p=74,k="L",n="Check",tint={143,143,143},img="R28",cx=28.7,cy=25.5,w=18,h=15},
{i=78,p=71,k="L",n="Splat",v=0,img="R29",cx=3.3,cy=28.6,w=88,h=79},
{i=79,p=56,k="F",n="SpecialRow2",cx=577.5,cy=179.7,w=1145.3,h=76.8},
{i=80,p=79,k="L",n="Card",img="R30",cx=572.7,cy=43.5,w=1159,h=91},
{i=81,p=79,k="T",n="Title",cx=403.2,cy=27.5,w=750,h=21.4,ts=21.4,ax="L",t="COMPLETE ALL 3 WEEKLY QUESTS"},
{i=82,p=79,k="F",n="Progress",cx=334,cy=53.8,w=610.4,h=19},
{i=83,p=82,k="F",n="Bar",cx=287.5,cy=9.5,w=575,h=9.6,bg={21,21,21,0},corner=1.92},
{i=84,p=82,k="F",n="Fill",cx=95.8,cy=9.5,w=191.7,h=9.6,grad={rot=0,keys={{0,174,255,187,0},{1,73,243,101,0}}},corner=1.92},
{i=85,p=82,k="T",n="Count",cx=652.4,cy=9.6,w=130,h=18.3,ts=18.3,ax="L",t="1/3"},
{i=86,p=79,k="F",n="Chips",cx=1036.3,cy=39.8,w=140.2,h=28.2},
{i=87,p=86,k="F",n="Coin",cx=116.6,cy=14.5,w=47.3,h=24.2},
{i=88,p=87,k="T",n="Amount",cx=59.3,cy=12.3,w=64,h=23.1,ts=23.1,ax="L",t="1K"},
{i=89,p=87,k="L",n="Icon",cx=11.5,cy=11.5,w=23,h=23,fill="268adc1d:FILL",img="R31"},
{i=90,p=86,k="F",n="Gem",cx=26.1,cy=14.1,w=52.2,h=28.2},
{i=91,p=90,k="T",n="Amount",cx=52.2,cy=14.7,w=44,h=23.1,ts=23.1,ax="L",t="25"},
{i=92,p=90,k="L",n="Icon",cx=14.1,cy=14.1,w=23,h=23,r=15,fill="bce7b4e2:SHEET",img="R32"},
{i=93,p=79,k="B",n="ClaimBtn",v=0,cx=1050.9,cy=38.4,w=128,h=46},
{i=94,p=93,k="L",n="Art",img="R33",cx=64,cy=23,w=160,h=78},
{i=95,p=93,k="T",n="Label",cx=62,cy=25,w=67.6,h=23.1,ts=23.1,t="CLAIM"},
{i=96,p=93,k="F",n="Claimed",v=0,cx=64,cy=23,w=128,h=46},
{i=97,p=96,k="L",n="Art",tint={27,27,27},img="R34",cx=64,cy=23,w=130,h=48},
{i=98,p=96,k="T",n="Label",cx=73,cy=25,w=71.8,h=17.3,ts=17.3,color={143,143,143,0},t="CLAIMED"},
{i=99,p=96,k="L",n="Check",tint={143,143,143},img="R35",cx=28.7,cy=25.5,w=18,h=15},
{i=100,p=93,k="L",n="Splat",v=0,img="R36",cx=3.3,cy=28.6,w=88,h=79},
{i=101,p=55,k="F",n="Daily",cx=576.1,cy=539.9,w=1148.1,h=573.8},
{i=102,p=101,k="F",n="DailyTag",cx=143.5,cy=19,w=287,h=38},
{i=103,p=102,k="F",n="Tag",cx=143.5,cy=19,w=287,h=38},
{i=104,p=103,k="L",n="Art",img="R37",cx=143.5,cy=19,w=319,h=70},
{i=105,p=103,k="T",n="Label",cx=143.5,cy=19,w=308.2,h=23.1,ts=23.1,t="DAILY CHALLENGES"},
{i=106,p=101,k="F",n="DailyRow1",cx=575.5,cy=89,w=1145.3,h=76.8},
{i=107,p=106,k="L",n="Card",img="R38",cx=572.7,cy=43.5,w=1159,h=91},
{i=108,p=106,k="F",n="ReadyStripe",cx=3.4,cy=38.4,w=6.7,h=76.8,bg={73,243,101,0}},
{i=109,p=106,k="T",n="Title",cx=403.3,cy=27.5,w=750,h=21.4,ts=21.4,ax="L",t="SPLAT 15 ENEMIES"},
{i=110,p=106,k="F",n="Progress",cx=340.5,cy=53.8,w=623.4,h=19},
{i=111,p=110,k="F",n="Bar",cx=287.5,cy=9.5,w=575,h=9.6,bg={21,21,21,0},corner=1.92},
{i=112,p=110,k="F",n="Fill",cx=287.5,cy=9.5,w=575,h=9.6,grad={rot=0,keys={{0,174,255,187,0},{1,73,243,101,0}}},corner=1.92,shadows={{0,0,7.68,0,73,243,101,0.5,0}}},
{i=113,p=110,k="T",n="Count",cx=652.4,cy=9.6,w=130,h=18.3,ts=18.3,ax="L",t="15/15"},
{i=114,p=106,k="F",n="Chips",cx=865.8,cy=38.5,w=137.3,h=28.2},
{i=115,p=114,k="F",n="Coin",cx=107.1,cy=14.5,w=60.3,h=24.2},
{i=116,p=115,k="T",n="Amount",cx=59.3,cy=12.3,w=64,h=23.1,ts=23.1,ax="L",t="250"},
{i=117,p=115,k="L",n="Icon",cx=11.5,cy=11.5,w=23,h=23,fill="268adc1d:FILL",img="R39"},
{i=118,p=114,k="F",n="Gem",cx=24.6,cy=14.1,w=49.2,h=28.2},
{i=119,p=118,k="T",n="Amount",cx=52.2,cy=14.7,w=44,h=23.1,ts=23.1,ax="L",t="10"},
{i=120,p=118,k="L",n="Icon",cx=14.1,cy=14.1,w=23,h=23,r=15,fill="bce7b4e2:SHEET",img="R40"},
{i=121,p=106,k="B",n="ClaimBtn",cx=1050.9,cy=38.4,w=128,h=46},
{i=122,p=121,k="L",n="Art",img="R41",cx=64,cy=23,w=160,h=78},
{i=123,p=121,k="T",n="Label",cx=62,cy=25,w=67.6,h=23.1,ts=23.1,t="CLAIM"},
{i=124,p=121,k="F",n="Claimed",v=0,cx=64,cy=23,w=128,h=46},
{i=125,p=124,k="L",n="Art",tint={27,27,27},img="R42",cx=64,cy=23,w=130,h=48},
{i=126,p=124,k="T",n="Label",cx=73,cy=25,w=71.8,h=17.3,ts=17.3,color={143,143,143,0},t="CLAIMED"},
{i=127,p=124,k="L",n="Check",tint={143,143,143},img="R43",cx=28.7,cy=25.5,w=18,h=15},
{i=128,p=121,k="L",n="Splat",v=0,img="R44",cx=3.3,cy=28.6,w=88,h=79},
{i=129,p=101,k="F",n="DailyRow2",cx=575.5,cy=178.2,w=1145.3,h=76.8},
{i=130,p=129,k="L",n="Card",img="R45",cx=572.7,cy=43.5,w=1159,h=91},
{i=131,p=129,k="T",n="Title",cx=403.5,cy=27.5,w=750,h=21.4,ts=21.4,ax="L",t="INK 1,000P OF TURF"},
{i=132,p=129,k="F",n="Progress",cx=356.1,cy=53.8,w=654.5,h=19},
{i=133,p=132,k="F",n="Bar",cx=287.5,cy=9.5,w=575,h=9.6,bg={21,21,21,0},corner=1.92},
{i=134,p=132,k="F",n="Fill",cx=38.8,cy=9.5,w=77.6,h=9.6,grad={rot=0,keys={{0,174,255,187,0},{1,73,243,101,0}}},corner=1.92},
{i=135,p=132,k="T",n="Count",cx=652.5,cy=9.6,w=130,h=18.3,ts=18.3,ax="L",t="135/1,000"},
{i=136,p=129,k="F",n="Chips",cx=1041.8,cy=36.2,w=137.2,h=28.2},
{i=137,p=136,k="F",n="Coin",cx=107.1,cy=14.5,w=60.3,h=24.2},
{i=138,p=137,k="T",n="Amount",cx=59.3,cy=12.3,w=64,h=23.1,ts=23.1,ax="L",t="250"},
{i=139,p=137,k="L",n="Icon",cx=11.5,cy=11.5,w=23,h=23,fill="268adc1d:FILL",img="R46"},
{i=140,p=136,k="F",n="Gem",cx=24.6,cy=14.1,w=49.2,h=28.2},
{i=141,p=140,k="T",n="Amount",cx=52.2,cy=14.7,w=44,h=23.1,ts=23.1,ax="L",t="10"},
{i=142,p=140,k="L",n="Icon",cx=14.1,cy=14.1,w=23,h=23,r=15,fill="bce7b4e2:SHEET",img="R47"},
{i=143,p=129,k="B",n="ClaimBtn",v=0,cx=1050.9,cy=38.4,w=128,h=46},
{i=144,p=143,k="L",n="Art",img="R48",cx=64,cy=23,w=160,h=78},
{i=145,p=143,k="T",n="Label",cx=62,cy=25,w=67.6,h=23.1,ts=23.1,t="CLAIM"},
{i=146,p=143,k="F",n="Claimed",v=0,cx=64,cy=23,w=128,h=46},
{i=147,p=146,k="L",n="Art",tint={27,27,27},img="R49",cx=64,cy=23,w=130,h=48},
{i=148,p=146,k="T",n="Label",cx=73,cy=25,w=71.8,h=17.3,ts=17.3,color={143,143,143,0},t="CLAIMED"},
{i=149,p=146,k="L",n="Check",tint={143,143,143},img="R50",cx=28.7,cy=25.5,w=18,h=15},
{i=150,p=143,k="L",n="Splat",v=0,img="R51",cx=3.3,cy=28.6,w=88,h=79},
{i=151,p=101,k="F",n="DailyRow3",cx=575.5,cy=267.5,w=1145.3,h=76.8},
{i=152,p=151,k="L",n="Card",img="R52",cx=572.7,cy=43.5,w=1159,h=91},
{i=153,p=151,k="T",n="Title",cx=402.8,cy=27.5,w=750,h=21.4,ts=21.4,ax="L",t="GET 5 HEAD-HIT SPLATS"},
{i=154,p=151,k="F",n="Progress",cx=334.8,cy=53.8,w=612,h=19},
{i=155,p=154,k="F",n="Bar",cx=287.5,cy=9.5,w=575,h=9.6,bg={21,21,21,0},corner=1.92},
{i=156,p=154,k="F",n="Fill",cx=230,cy=9.5,w=460,h=9.6,grad={rot=0,keys={{0,174,255,187,0},{1,73,243,101,0}}},corner=1.92},
{i=157,p=154,k="T",n="Count",cx=652,cy=9.6,w=130,h=18.3,ts=18.3,ax="L",t="4/5"},
{i=158,p=151,k="F",n="Chips",cx=1041.8,cy=36.2,w=137.2,h=28.2},
{i=159,p=158,k="F",n="Coin",cx=107.1,cy=14.5,w=60.3,h=24.2},
{i=160,p=159,k="T",n="Amount",cx=59.3,cy=12.3,w=64,h=23.1,ts=23.1,ax="L",t="250"},
{i=161,p=159,k="L",n="Icon",cx=11.5,cy=11.5,w=23,h=23,fill="268adc1d:FILL",img="R53"},
{i=162,p=158,k="F",n="Gem",cx=24.6,cy=14.1,w=49.2,h=28.2},
{i=163,p=162,k="T",n="Amount",cx=52.2,cy=14.7,w=44,h=23.1,ts=23.1,ax="L",t="10"},
{i=164,p=162,k="L",n="Icon",cx=14.1,cy=14.1,w=23,h=23,r=15,fill="bce7b4e2:SHEET",img="R54"},
{i=165,p=151,k="B",n="ClaimBtn",v=0,cx=1050.9,cy=38.4,w=128,h=46},
{i=166,p=165,k="L",n="Art",img="R55",cx=64,cy=23,w=160,h=78},
{i=167,p=165,k="T",n="Label",cx=62,cy=25,w=67.6,h=23.1,ts=23.1,t="CLAIM"},
{i=168,p=165,k="F",n="Claimed",v=0,cx=64,cy=23,w=128,h=46},
{i=169,p=168,k="L",n="Art",tint={27,27,27},img="R56",cx=64,cy=23,w=130,h=48},
{i=170,p=168,k="T",n="Label",cx=73,cy=25,w=71.8,h=17.3,ts=17.3,color={143,143,143,0},t="CLAIMED"},
{i=171,p=168,k="L",n="Check",tint={143,143,143},img="R57",cx=28.7,cy=25.5,w=18,h=15},
{i=172,p=165,k="L",n="Splat",v=0,img="R58",cx=3.3,cy=28.6,w=88,h=79},
{i=173,p=101,k="F",n="DailyRow4",cx=575.5,cy=356.8,w=1145.3,h=76.8},
{i=174,p=173,k="L",n="Card",img="R59",cx=572.7,cy=43.5,w=1159,h=91},
{i=175,p=173,k="T",n="Title",cx=402.8,cy=27.5,w=750,h=21.4,ts=21.4,ax="L",t="DEAL 2,500 DAMAGE"},
{i=176,p=173,k="F",n="Progress",cx=354.5,cy=53.8,w=651.4,h=19},
{i=177,p=176,k="F",n="Bar",cx=287.5,cy=9.5,w=575,h=9.6,bg={21,21,21,0},corner=1.92},
{i=178,p=176,k="F",n="Fill",cx=7.2,cy=9.5,w=14.4,h=9.6,grad={rot=0,keys={{0,174,255,187,0},{1,73,243,101,0}}},corner=1.92},
{i=179,p=176,k="T",n="Count",cx=652.4,cy=9.6,w=130,h=18.3,ts=18.3,ax="L",t="63/2,500"},
{i=180,p=173,k="F",n="Chips",cx=1041.8,cy=36.2,w=137.2,h=28.2},
{i=181,p=180,k="F",n="Coin",cx=107.1,cy=14.5,w=60.3,h=24.2},
{i=182,p=181,k="T",n="Amount",cx=59.3,cy=12.3,w=64,h=23.1,ts=23.1,ax="L",t="250"},
{i=183,p=181,k="L",n="Icon",cx=11.5,cy=11.5,w=23,h=23,fill="268adc1d:FILL",img="R60"},
{i=184,p=180,k="F",n="Gem",cx=24.6,cy=14.1,w=49.2,h=28.2},
{i=185,p=184,k="T",n="Amount",cx=52.2,cy=14.7,w=44,h=23.1,ts=23.1,ax="L",t="10"},
{i=186,p=184,k="L",n="Icon",cx=14.1,cy=14.1,w=23,h=23,r=15,fill="bce7b4e2:SHEET",img="R61"},
{i=187,p=173,k="B",n="ClaimBtn",v=0,cx=1050.9,cy=38.4,w=128,h=46},
{i=188,p=187,k="L",n="Art",img="R62",cx=64,cy=23,w=160,h=78},
{i=189,p=187,k="T",n="Label",cx=62,cy=25,w=67.6,h=23.1,ts=23.1,t="CLAIM"},
{i=190,p=187,k="F",n="Claimed",v=0,cx=64,cy=23,w=128,h=46},
{i=191,p=190,k="L",n="Art",tint={27,27,27},img="R63",cx=64,cy=23,w=130,h=48},
{i=192,p=190,k="T",n="Label",cx=73,cy=25,w=71.8,h=17.3,ts=17.3,color={143,143,143,0},t="CLAIMED"},
{i=193,p=190,k="L",n="Check",tint={143,143,143},img="R64",cx=28.7,cy=25.5,w=18,h=15},
{i=194,p=187,k="L",n="Splat",v=0,img="R65",cx=3.3,cy=28.6,w=88,h=79},
{i=195,p=101,k="F",n="DailyRow5",cx=575.5,cy=446.1,w=1145.3,h=76.8},
{i=196,p=195,k="L",n="Card",img="R66",cx=572.7,cy=43.5,w=1159,h=91},
{i=197,p=195,k="T",n="Title",cx=403.3,cy=27.5,w=750,h=21.4,ts=21.4,ax="L",t="EARN 500 COINS FROM ROUNDS"},
{i=198,p=195,k="F",n="Progress",cx=351.5,cy=53.8,w=645.4,h=19},
{i=199,p=198,k="F",n="Bar",cx=287.5,cy=9.5,w=575,h=9.6,bg={21,21,21,0},corner=1.92},
{i=200,p=198,k="F",n="Fill",cx=69,cy=9.5,w=138,h=9.6,grad={rot=0,keys={{0,174,255,187,0},{1,73,243,101,0}}},corner=1.92},
{i=201,p=198,k="T",n="Count",cx=652.4,cy=9.6,w=130,h=18.3,ts=18.3,ax="L",t="120/500"},
{i=202,p=195,k="F",n="Chips",cx=1041.8,cy=36.2,w=137.2,h=28.2},
{i=203,p=202,k="F",n="Coin",cx=107.1,cy=14.5,w=60.3,h=24.2},
{i=204,p=203,k="T",n="Amount",cx=59.3,cy=12.3,w=64,h=23.1,ts=23.1,ax="L",t="250"},
{i=205,p=203,k="L",n="Icon",cx=11.5,cy=11.5,w=23,h=23,fill="268adc1d:FILL",img="R67"},
{i=206,p=202,k="F",n="Gem",cx=24.6,cy=14.1,w=49.2,h=28.2},
{i=207,p=206,k="T",n="Amount",cx=52.2,cy=14.7,w=44,h=23.1,ts=23.1,ax="L",t="10"},
{i=208,p=206,k="L",n="Icon",cx=14.1,cy=14.1,w=23,h=23,r=15,fill="bce7b4e2:SHEET",img="R68"},
{i=209,p=195,k="B",n="ClaimBtn",v=0,cx=1050.9,cy=38.4,w=128,h=46},
{i=210,p=209,k="L",n="Art",img="R69",cx=64,cy=23,w=160,h=78},
{i=211,p=209,k="T",n="Label",cx=62,cy=25,w=67.6,h=23.1,ts=23.1,t="CLAIM"},
{i=212,p=209,k="F",n="Claimed",v=0,cx=64,cy=23,w=128,h=46},
{i=213,p=212,k="L",n="Art",tint={27,27,27},img="R70",cx=64,cy=23,w=130,h=48},
{i=214,p=212,k="T",n="Label",cx=73,cy=25,w=71.8,h=17.3,ts=17.3,color={143,143,143,0},t="CLAIMED"},
{i=215,p=212,k="L",n="Check",tint={143,143,143},img="R71",cx=28.7,cy=25.5,w=18,h=15},
{i=216,p=209,k="L",n="Splat",v=0,img="R72",cx=3.3,cy=28.6,w=88,h=79},
{i=217,p=101,k="F",n="DailyRow6",cx=575.5,cy=535.4,w=1145.3,h=76.8},
{i=218,p=217,k="L",n="Card",img="R73",cx=572.7,cy=43.5,w=1159,h=91},
{i=219,p=217,k="T",n="Title",cx=402.7,cy=27.5,w=750,h=21.4,ts=21.4,ax="L",t="BOUNCE OFF A JUMP PAD 10 TIMES"},
{i=220,p=217,k="F",n="Progress",cx=338.3,cy=53.8,w=619,h=19},
{i=221,p=220,k="F",n="Bar",cx=287.5,cy=9.5,w=575,h=9.6,bg={21,21,21,0},corner=1.92},
{i=222,p=220,k="F",n="Fill",cx=115,cy=9.5,w=230,h=9.6,grad={rot=0,keys={{0,174,255,187,0},{1,73,243,101,0}}},corner=1.92},
{i=223,p=220,k="T",n="Count",cx=652,cy=9.6,w=130,h=18.3,ts=18.3,ax="L",t="4/10"},
{i=224,p=217,k="F",n="Chips",cx=1041.8,cy=36.2,w=137.2,h=28.2},
{i=225,p=224,k="F",n="Coin",cx=107.1,cy=14.5,w=60.3,h=24.2},
{i=226,p=225,k="T",n="Amount",cx=59.3,cy=12.3,w=64,h=23.1,ts=23.1,ax="L",t="250"},
{i=227,p=225,k="L",n="Icon",cx=11.5,cy=11.5,w=23,h=23,fill="268adc1d:FILL",img="R74"},
{i=228,p=224,k="F",n="Gem",cx=24.6,cy=14.1,w=49.2,h=28.2},
{i=229,p=228,k="T",n="Amount",cx=52.2,cy=14.7,w=44,h=23.1,ts=23.1,ax="L",t="10"},
{i=230,p=228,k="L",n="Icon",cx=14.1,cy=14.1,w=23,h=23,r=15,fill="bce7b4e2:SHEET",img="R75"},
{i=231,p=217,k="B",n="ClaimBtn",v=0,cx=1050.9,cy=38.4,w=128,h=46},
{i=232,p=231,k="L",n="Art",img="R76",cx=64,cy=23,w=160,h=78},
{i=233,p=231,k="T",n="Label",cx=62,cy=25,w=67.6,h=23.1,ts=23.1,t="CLAIM"},
{i=234,p=231,k="F",n="Claimed",v=0,cx=64,cy=23,w=128,h=46},
{i=235,p=234,k="L",n="Art",tint={27,27,27},img="R77",cx=64,cy=23,w=130,h=48},
{i=236,p=234,k="T",n="Label",cx=73,cy=25,w=71.8,h=17.3,ts=17.3,color={143,143,143,0},t="CLAIMED"},
{i=237,p=234,k="L",n="Check",tint={143,143,143},img="R78",cx=28.7,cy=25.5,w=18,h=15},
{i=238,p=231,k="L",n="Splat",v=0,img="R79",cx=3.3,cy=28.6,w=88,h=79},
{i=239,p=0,k="B",n="BackBtn",cx=149.7,cy=1011.7,w=265.3,h=83.5},
{i=240,p=239,k="L",n="Art",tint={255,61,94},img="R80",cx=133,cy=42,w=268,h=86},
{i=241,p=239,k="T",n="Label",cx=132.9,cy=42.2,w=128.8,h=46.2,ts=46.2,t="BACK"},
{i=242,p=0,k="F",n="Gems",cx=1709,cy=48.5,w=224,h=61},
{i=243,p=242,k="L",n="Holder",imgT=0.1,tint={14,14,14},img="R81",cx=127.7,cy=31.1,w=196,h=46},
{i=244,p=242,k="B",n="PlusBtn",cx=200.4,cy=30.1,w=34.4,h=34.4},
{i=245,p=244,k="L",n="Holder",img="R82",cx=17.5,cy=17.5,w=37,h=37},
{i=246,p=244,k="L",n="Icon",tint={26,26,26},img="R83",cx=17.6,cy=17.7,w=18,h=18},
{i=247,p=242,k="T",n="Amount",cx=115.7,cy=30.1,w=111.1,h=34.7,ts=34.7,t="999,999"},
{i=248,p=242,k="L",n="Icon",cx=30.5,cy=30.5,w=49.8,h=49.8,r=15,fill="bce7b4e2:SHEET",img="R84"},
{i=249,p=0,k="F",n="Coins",cx=1480,cy=49.8,w=218,h=49.6},
{i=250,p=249,k="L",n="Holder",imgT=0.1,tint={14,14,14},img="R85",cx=122.1,cy=24.8,w=195,h=45},
{i=251,p=249,k="B",n="PlusBtn",cx=196.7,cy=24.6,w=34.7,h=34.7},
{i=252,p=251,k="L",n="Holder",img="R86",cx=17.5,cy=17.5,w=37,h=37},
{i=253,p=251,k="L",n="Icon",tint={26,26,26},img="R87",cx=17.6,cy=17.7,w=18,h=18},
{i=254,p=249,k="T",n="Amount",cx=110.3,cy=24.7,w=133.2,h=34.7,ts=34.7,t="999,999"},
{i=255,p=249,k="L",n="Icon",cx=24.8,cy=24.8,w=49.6,h=49.6,fill="268adc1d:FILL",img="R88"}
}
local ASSETS = {R1="rbxassetid://78746194294985",R2="rbxassetid://132336280736171",R3="rbxassetid://105730876961330",R4="rbxassetid://101415277940431",R5="rbxassetid://111920266275112",R6="rbxassetid://140129424769424",R7="rbxassetid://108878439066773",R8="rbxassetid://124179407732636",R9="rbxassetid://117326313839027",R10="rbxassetid://102181377715742",R11="rbxassetid://135380154446277",R12="rbxassetid://70993932226919",R13="rbxassetid://104582963256333",R14="rbxassetid://105189623157443",R15="rbxassetid://72489922024373",R16="rbxassetid://93904025305877",R17="rbxassetid://103626554416573",R18="rbxassetid://72489922024373",R19="rbxassetid://91652869881944",R20="rbxassetid://96250145801813",R21="rbxassetid://107791399129748",R22="rbxassetid://114347067808344",R23="rbxassetid://130085061113089",R24="rbxassetid://133746126955878",R25="rbxassetid://93848657319439",R26="rbxassetid://84218499474239",R27="rbxassetid://112298606582394",R28="rbxassetid://93429679852520",R29="rbxassetid://137690952043220",R30="rbxassetid://133746126955878",R31="rbxassetid://93848657319439",R32="rbxassetid://92952297424384",R33="rbxassetid://84218499474239",R34="rbxassetid://112298606582394",R35="rbxassetid://93429679852520",R36="rbxassetid://137690952043220",R37="rbxassetid://119988427658341",R38="rbxassetid://94756067980072",R39="rbxassetid://93848657319439",R40="rbxassetid://92952297424384",R41="rbxassetid://84218499474239",R42="rbxassetid://112298606582394",R43="rbxassetid://93429679852520",R44="rbxassetid://137690952043220",R45="rbxassetid://94756067980072",R46="rbxassetid://93848657319439",R47="rbxassetid://92952297424384",R48="rbxassetid://84218499474239",R49="rbxassetid://112298606582394",R50="rbxassetid://93429679852520",R51="rbxassetid://137690952043220",R52="rbxassetid://94756067980072",R53="rbxassetid://93848657319439",R54="rbxassetid://92952297424384",R55="rbxassetid://84218499474239",R56="rbxassetid://112298606582394",R57="rbxassetid://93429679852520",R58="rbxassetid://137690952043220",R59="rbxassetid://94756067980072",R60="rbxassetid://93848657319439",R61="rbxassetid://92952297424384",R62="rbxassetid://84218499474239",R63="rbxassetid://112298606582394",R64="rbxassetid://93429679852520",R65="rbxassetid://137690952043220",R66="rbxassetid://94756067980072",R67="rbxassetid://93848657319439",R68="rbxassetid://92952297424384",R69="rbxassetid://84218499474239",R70="rbxassetid://112298606582394",R71="rbxassetid://93429679852520",R72="rbxassetid://137690952043220",R73="rbxassetid://94756067980072",R74="rbxassetid://93848657319439",R75="rbxassetid://92952297424384",R76="rbxassetid://84218499474239",R77="rbxassetid://112298606582394",R78="rbxassetid://93429679852520",R79="rbxassetid://137690952043220",R80="rbxassetid://117076414121023",R81="rbxassetid://138792083254063",R82="rbxassetid://98687008227841",R83="rbxassetid://127302833953004",R84="rbxassetid://136366662359174",R85="rbxassetid://84243658160584",R86="rbxassetid://121092416302821",R87="rbxassetid://127302833953004",R88="rbxassetid://93848657319439"}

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
