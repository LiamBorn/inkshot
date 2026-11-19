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
local META = {Screen="GamemodesScreen_Import",Folder="Drafts",Center=true,Board=true,TextFrames=true,Insets="DeviceSafeInsets",Figma="962:26 Gamemodes"}
local PLAN = {
{i=1,p=0,k="F",n="Dim",cx=960,cy=540,w=1920,h=1080,bg={0,0,0,0.82}},
{i=2,p=0,k="F",n="CompetitiveHeader",cx=960,cy=129,w=1212,h=24},
{i=3,p=2,k="F",n="Icon",cx=509.4,cy=11,w=22,h=22},
{i=4,p=3,k="L",n="Art",img="R1",cx=11,cy=11,w=24,h=24},
{i=5,p=2,k="F",n="LineRight",cx=953,cy=11.5,w=518,h=3,grad={rot=0,keys={{0,226,210,255,0.05},{1,226,210,255,0.85}}},corner=2},
{i=6,p=2,k="F",n="LineLeft",cx=244,cy=10.5,w=488,h=3,grad={rot=180,keys={{0,226,210,255,0.05},{1,226,210,255,0.85}}},corner=2},
{i=7,p=2,k="T",n="Label",cx=606,cy=12.1,w=137.6,h=23.1,ts=23.1,grad={rot=90,keys={{0,234,220,255,0},{1,185,148,255,0}}},t="COMPETITIVE",tshadow={0,2,42,6,96,0.6}},
{i=8,p=0,k="F",n="ArcadeHeader",cx=960,cy=616,w=1212,h=24},
{i=9,p=8,k="F",n="LineRight",cx=953,cy=11.5,w=518,h=3,grad={rot=0,keys={{0,226,210,255,0.05},{1,226,210,255,0.85}}},corner=2},
{i=10,p=8,k="F",n="LineLeft",cx=244,cy=10.5,w=488,h=3,grad={rot=180,keys={{0,226,210,255,0.05},{1,226,210,255,0.85}}},corner=2},
{i=11,p=8,k="T",n="Label",cx=606,cy=12.1,w=137.6,h=23.1,ts=23.1,grad={rot=90,keys={{0,234,220,255,0},{1,185,148,255,0}}},t="COMPETITIVE",tshadow={0,2,42,6,96,0.6}},
{i=12,p=8,k="L",n="Icon",img="R2",cx=516,cy=9.5,w=22,h=21},
{i=13,p=0,k="F",n="Competitive",cx=960,cy=370,w=1212,h=436},
{i=14,p=13,k="B",n="RankedCard",cx=1047,cy=218,w=330,h=436,grad={rot=90,keys={{0,48,4,142,0},{0.5,154,44,242,0},{1,217,93,232,0}}},corner=8,shadows={{0,6,10,0,0,0,0,0.45,0},{0,0,18,0,176,74,248,0.65,0},{0,2,0,0,255,255,255,0.75,1},{0,-3,0,0,0,0,0,0.6,1}},clip=1},
{i=15,p=14,k="L",n="Rays",cx=165,cy=160,w=760,h=760,imgT=0.8,fill="d0545007:FILL",img="R3"},
{i=16,p=14,k="L",n="Checker",cx=165,cy=337.9,w=330,h=196.2,fill="5b88206c:SHEET",img="R4"},
{i=17,p=14,k="F",n="CheckerFade",cx=165,cy=337.9,w=330,h=196.2,grad={rot=90,keys={{0,154,44,242,0},{0.5,154,44,242,1},{1,154,44,242,1}}},corner=8},
{i=18,p=14,k="L",n="Sparkle1",img="R5",cx=44,cy=38,w=26,h=26},
{i=19,p=14,k="L",n="Sparkle2",img="R6",cx=284,cy=58,w=24,h=24},
{i=20,p=14,k="L",n="Sparkle3",img="R7",cx=34,cy=318,w=24,h=24},
{i=21,p=14,k="L",n="Sparkle4",img="R8",cx=304,cy=368,w=26,h=26},
{i=22,p=14,k="L",n="Sparkle5",img="R9",cx=164,cy=28,w=21,h=21},
{i=23,p=14,k="L",n="Specks",cx=165,cy=218,w=330,h=436,imgT=0.7,fill="ccde64c7:SHEET",img="R10"},
{i=24,p=14,k="F",n="RankEmblem",cx=165,cy=84,w=100,h=100},
{i=25,p=24,k="L",n="Art",img="R11",cx=50,cy=51.2,w=102,h=128},
{i=26,p=14,k="T",n="Title",cx=164.8,cy=176.2,w=259.5,h=63.4,font="Montserrat:Black",ts=63.4,t="RANKED",tstroke={26,4,64,0.05,4},tshadow={0,4,0,0,0,0.55}},
{i=27,p=14,k="T",n="Season",cx=166,cy=216.5,w=124.8,h=26.8,font="Montserrat:Black",ts=26.8,grad={rot=90,keys={{0,255,246,160,0},{1,255,194,26,0}}},t="SEASON 1",tstroke={58,26,0,0.1,2.5},tshadow={0,2,0,0,0,0.55}},
{i=28,p=14,k="F",n="LockShade",cx=165,cy=218,w=330,h=436,bg={10,2,20,0.55},corner=8},
{i=29,p=14,k="F",n="LockIcon",cx=165,cy=281,w=36,h=46},
{i=30,p=29,k="L",n="Art",img="R12",cx=18,cy=27,w=44,h=56},
{i=31,p=14,k="T",n="Requirement",cx=165.3,cy=333.7,w=262.6,h=21.9,font="Montserrat:Black",ts=21.9,t="UNLOCKED AT LEVEL 100",tstroke={0,0,0,0.15,2},tshadow={0,2,0,0,0,0.55}},
{i=32,p=14,k="F",n="Gloss",cx=165,cy=76.3,w=330,h=152.6,grad={rot=90,keys={{0,255,255,255,0.86},{1,255,255,255,1}}},corner=8},
{i=124,p=14,k="F",n="Border",cx=165,cy=218,w=330,h=436,stroke={0,0,0,0.15,3,"I"},corner=8},
{i=33,p=13,k="B",n="Duel1v1Card",cx=165,cy=218,w=330,h=436,grad={rot=90,keys={{0,122,140,255,0},{0.55,58,58,200,0},{1,22,10,90,0}}},corner=8,clip=1},
{i=34,p=33,k="L",n="Picture",cx=166.5,cy=217.5,w=327,h=431,corner=5,fill="27eac45c:SHEET",img="R13"},
{i=35,p=33,k="F",n="BottomShade",cx=165,cy=305.2,w=330,h=261.6,grad={rot=90,keys={{0,0,0,0,1},{1,0,0,0,0.38}}},corner=8},
{i=36,p=33,k="F",n="Gloss",cx=165,cy=76.3,w=330,h=152.6,grad={rot=90,keys={{0,255,255,255,0.84},{1,255,255,255,1}}},corner=8},
{i=37,p=33,k="T",n="Title",cx=167.9,cy=76.1,w=134.4,h=106.3,ts=106.3,t="1v1",tstroke={10,10,20,0.05,6.4},tshadow={0,6.44,0,0,0,0.55}},
{i=38,p=33,k="T",n="Subtitle",cx=165.7,cy=131,w=248.9,h=18.5,ts=18.5,t="Face one rival. Winner takes all!",tstroke={0,0,0,0.25,1.5},tshadow={0,1.5,0,0,0,0.55}},
{i=125,p=33,k="F",n="Border",cx=165,cy=218,w=330,h=436,stroke={0,0,0,0.15,3,"I"},corner=8},
{i=39,p=13,k="B",n="Duo2v2Card",cx=606,cy=106,w=520,h=212,grad={rot=90,keys={{0,156,230,255,0},{0.55,79,180,242,0},{1,46,138,58,0}}},corner=8,shadows={{0,6,10,0,0,0,0,0.45,0},{0,2,0,0,255,255,255,0.75,1},{0,-3,0,0,0,0,0,0.6,1}},clip=1},
{i=40,p=39,k="L",n="Picture",cx=260,cy=106,w=514,h=206,corner=5,fill="fca9a743:FILL",img="R14"},
{i=41,p=39,k="F",n="BottomShade",cx=260,cy=148.4,w=520,h=127.2,grad={rot=90,keys={{0,0,0,0,1},{1,0,0,0,0.38}}},corner=8},
{i=42,p=39,k="F",n="Gloss",cx=260,cy=37.1,w=520,h=74.2,grad={rot=90,keys={{0,255,255,255,0.84},{1,255,255,255,1}}},corner=8},
{i=43,p=39,k="T",n="Title",cx=261.3,cy=93.7,w=141.8,h=87.8,ts=87.8,t="2v2",tstroke={10,10,20,0.05,5.3},tshadow={0,5.32,0,0,0,0.55}},
{i=44,p=39,k="T",n="Subtitle",cx=260.9,cy=137.8,w=184.2,h=19.6,ts=19.6,t="Team up with a friend!",tstroke={0,0,0,0.25,1.5},tshadow={0,1.5,0,0,0,0.55}},
{i=126,p=39,k="F",n="Border",cx=260,cy=106,w=520,h=212,stroke={0,0,0,0.15,3,"I"},corner=8},
{i=45,p=13,k="B",n="Trio3v3Card",cx=472,cy=329,w=252,h=212,grad={rot=90,keys={{0,255,194,122,0},{0.55,240,116,42,0},{1,106,26,6,0}}},corner=8,shadows={{0,6,10,0,0,0,0,0.45,0},{0,2,0,0,255,255,255,0.75,1},{0,-3,0,0,0,0,0,0.6,1}},clip=1},
{i=46,p=45,k="L",n="Picture",cx=126,cy=106,w=246,h=206,corner=5,fill="669375f7:FILL",img="R15"},
{i=47,p=45,k="F",n="BottomShade",cx=126,cy=148.4,w=252,h=127.2,grad={rot=90,keys={{0,0,0,0,1},{1,0,0,0,0.38}}},corner=8},
{i=48,p=45,k="F",n="Gloss",cx=126,cy=37.1,w=252,h=74.2,grad={rot=90,keys={{0,255,255,255,0.84},{1,255,255,255,1}}},corner=8},
{i=49,p=45,k="T",n="Title",cx=127.4,cy=50.7,w=113.2,h=69.3,ts=69.3,t="3v3",tstroke={10,10,20,0,4.2},tshadow={0,4.2,0,0,0,0.55}},
{i=50,p=45,k="T",n="Subtitle",cx=126.2,cy=85.9,w=112.1,h=17.3,ts=17.3,t="Teams of three",tstroke={0,0,0,0.25,1.5},tshadow={0,1.5,0,0,0,0.55}},
{i=127,p=45,k="F",n="Border",cx=126,cy=106,w=252,h=212,stroke={0,0,0,0.15,3,"I"},corner=8},
{i=51,p=13,k="B",n="Squad4v4Card",cx=740,cy=330,w=252,h=212,grad={rot=90,keys={{0,127,242,226,0},{0.55,26,168,184,0},{1,6,42,74,0}}},corner=8,shadows={{0,6,10,0,0,0,0,0.45,0},{0,2,0,0,255,255,255,0.75,1},{0,-3,0,0,0,0,0,0.6,1}},clip=1},
{i=52,p=51,k="L",n="Picture",cx=126,cy=106,w=246,h=206,corner=5,fill="26ad5d5a:SHEET",img="R16"},
{i=53,p=51,k="F",n="BottomShade",cx=126,cy=148.4,w=252,h=127.2,grad={rot=90,keys={{0,0,0,0,1},{1,0,0,0,0.38}}},corner=8},
{i=54,p=51,k="F",n="Gloss",cx=126,cy=37.1,w=252,h=74.2,grad={rot=90,keys={{0,255,255,255,0.84},{1,255,255,255,1}}},corner=8},
{i=55,p=51,k="T",n="Title",cx=126.4,cy=51.2,w=111.1,h=69.3,ts=69.3,t="4v4",tstroke={10,10,20,0.05,4.2},tshadow={0,4.2,0,0,0,0.55}},
{i=56,p=51,k="T",n="Subtitle",cx=126.7,cy=85.9,w=103.6,h=17.3,ts=17.3,t="Teams of four",tstroke={0,0,0,0.25,1.5},tshadow={0,1.5,0,0,0,0.55}},
{i=128,p=51,k="F",n="Border",cx=126,cy=106,w=252,h=212,stroke={0,0,0,0.15,3,"I"},corner=8},
{i=57,p=0,k="F",n="Arcade",cx=960,cy=747,w=1212,h=210},
{i=58,p=57,k="B",n="GunGameCard",cx=196.5,cy=105,w=393,h=210,grad={rot=90,keys={{0,242,244,248,0},{0.55,174,180,194,0},{1,74,82,98,0}}},corner=8,shadows={{0,6,10,0,0,0,0,0.45,0},{0,2,0,0,255,255,255,0.75,1},{0,-3,0,0,0,0,0,0.6,1}},clip=1},
{i=59,p=58,k="L",n="Rays",cx=196.5,cy=94.5,w=668.1,h=668.1,imgT=0.78,fill="d0545007:FILL",img="R17"},
{i=60,p=58,k="L",n="Clouds",cx=196.5,cy=105,w=393,h=210,imgT=0.88,fill="cd248f05:FILL",img="R18"},
{i=61,p=58,k="F",n="Sniper",cx=206,cy=71,w=360,h=90},
{i=62,p=61,k="L",n="Art",img="R19",cx=180.3,cy=47.5,w=370,h=97},
{i=63,p=58,k="F",n="Pistol",cx=286,cy=130.8,w=100,h=61.5},
{i=64,p=63,k="L",n="Art",img="R20",cx=50.5,cy=33.5,w=109,h=69},
{i=65,p=58,k="F",n="Pistol2",cx=66,cy=142.5,w=80,h=49},
{i=66,p=65,k="L",n="Art",img="R21",cx=40.5,cy=27.5,w=89,h=57},
{i=67,p=58,k="L",n="Grain",cx=196.5,cy=105,w=393,h=210,imgT=0.94,fill="1d659dc6:SHEET",img="R22"},
{i=68,p=58,k="F",n="BottomShade",cx=196.5,cy=147,w=393,h=126,grad={rot=90,keys={{0,0,0,0,1},{1,0,0,0,0.38}}},corner=8},
{i=69,p=58,k="L",n="Halftone",cx=333,cy=60,w=120,h=120,imgT=0.88,fill="8510448f:FILL",img="R23"},
{i=70,p=58,k="F",n="Gloss",cx=196.5,cy=36.8,w=393,h=73.5,grad={rot=90,keys={{0,255,255,255,0.84},{1,255,255,255,1}}},corner=8},
{i=71,p=58,k="T",n="Title",cx=196.8,cy=78,w=299.7,h=61,font="Montserrat:Black",ts=61,t="Gun Game",tstroke={10,10,20,0.05,3.5},tshadow={0,3.5,0,0,0,0.55}},
{i=72,p=58,k="T",n="Subtitle",cx=196.7,cy=107.7,w=291.3,h=19.5,font="Montserrat:Bold",ts=19.5,t="Race to the final weapon to win!",tstroke={0,0,0,0.25,1.5},tshadow={0,1.5,0,0,0,0.55}},
{i=73,p=58,k="F",n="ArcadeChip",cx=339,cy=23,w=84,h=22,grad={rot=90,keys={{0,255,255,255,0},{1,220,220,220,0}}},stroke={0,0,0,0.5,1.5,"I"},corner=4,shadows={{0,2,0,0,0,0,0,0.55,0}}},
{i=129,p=58,k="F",n="Border",cx=196.5,cy=105,w=393,h=210,stroke={0,0,0,0.15,3,"I"},corner=8},
{i=74,p=73,k="T",n="Label",cx=42.8,cy=10.9,w=67.6,h=15.9,font="Montserrat:Black",ts=15.9,color={26,26,26,0},t="ARCADE"},
{i=75,p=57,k="B",n="TeamDeathmatchCard",cx=606,cy=105,w=394,h=210,grad={rot=90,keys={{0,106,122,242,0},{0.55,58,58,200,0},{1,20,20,106,0}}},corner=8,shadows={{0,6,10,0,0,0,0,0.45,0},{0,2,0,0,255,255,255,0.75,1},{0,-3,0,0,0,0,0,0.6,1}},clip=1},
{i=76,p=75,k="L",n="Rays",cx=197,cy=94.5,w=669.8,h=669.8,imgT=0.78,fill="d0545007:FILL",img="R24"},
{i=77,p=75,k="L",n="Clouds",cx=197,cy=105,w=394,h=210,imgT=0.88,fill="cd248f05:FILL",img="R25"},
{i=78,p=75,k="L",n="SplatYellow",imgT=0.05,tint={232,232,58},img="R26",cx=72,cy=93,w=192,h=192},
{i=79,p=75,k="L",n="SplatPurple",imgT=0.05,tint={176,32,216},img="R27",cx=332,cy=103,w=192,h=192},
{i=80,p=75,k="L",n="Player1",img="R28",cx=65.2,cy=170.8,w=69,h=82},
{i=81,p=75,k="L",n="Player2",img="R29",cx=107.2,cy=170.8,w=69,h=82},
{i=82,p=75,k="L",n="Player3",img="R30",cx=287.2,cy=170.8,w=69,h=82},
{i=83,p=75,k="L",n="Player4",img="R31",cx=329.2,cy=170.8,w=69,h=82},
{i=84,p=75,k="L",n="Grain",cx=197,cy=105,w=394,h=210,imgT=0.94,fill="1d659dc6:SHEET",img="R32"},
{i=85,p=75,k="F",n="BottomShade",cx=197,cy=147,w=394,h=126,grad={rot=90,keys={{0,0,0,0,1},{1,0,0,0,0.38}}},corner=8},
{i=86,p=75,k="L",n="Halftone",cx=334,cy=60,w=120,h=120,imgT=0.88,fill="8510448f:FILL",img="R33"},
{i=87,p=75,k="F",n="Gloss",cx=197,cy=36.8,w=394,h=73.5,grad={rot=90,keys={{0,255,255,255,0.84},{1,255,255,255,1}}},corner=8},
{i=88,p=75,k="T",n="Title",cx=197.7,cy=78.5,w=351.7,h=40.2,font="Montserrat:Black",ts=40.2,t="Team Deathmatch",tstroke={10,10,20,0.05,3},tshadow={0,3.08,0,0,0,0.55}},
{i=89,p=75,k="T",n="Subtitle",cx=197.9,cy=107.7,w=330.5,h=19.5,font="Montserrat:Bold",ts=19.5,t="The team with the most points wins!",tstroke={0,0,0,0.25,1.5},tshadow={0,1.5,0,0,0,0.55}},
{i=90,p=75,k="F",n="ArcadeChip",cx=340,cy=23,w=84,h=22,grad={rot=90,keys={{0,255,255,255,0},{1,220,220,220,0}}},stroke={0,0,0,0.5,1.5,"I"},corner=4,shadows={{0,2,0,0,0,0,0,0.55,0}}},
{i=130,p=75,k="F",n="Border",cx=197,cy=105,w=394,h=210,stroke={0,0,0,0.15,3,"I"},corner=8},
{i=91,p=90,k="T",n="Label",cx=42.8,cy=10.9,w=67.6,h=15.9,font="Montserrat:Black",ts=15.9,color={26,26,26,0},t="ARCADE"},
{i=92,p=57,k="B",n="FreeForAllCard",cx=1015.5,cy=105,w=393,h=210,grad={rot=90,keys={{0,122,204,255,0},{0.55,46,106,216,0},{1,14,26,90,0}}},corner=8,shadows={{0,6,10,0,0,0,0,0.45,0},{0,2,0,0,255,255,255,0.75,1},{0,-3,0,0,0,0,0,0.6,1}},clip=1},
{i=93,p=92,k="L",n="Rays",cx=196.5,cy=94.5,w=668.1,h=668.1,imgT=0.78,fill="d0545007:FILL",img="R34"},
{i=94,p=92,k="L",n="Clouds",cx=196.5,cy=105,w=393,h=210,imgT=0.88,fill="cd248f05:FILL",img="R35"},
{i=95,p=92,k="L",n="Splat1",imgT=0.15,tint={255,58,58},img="R36",cx=52,cy=53,w=72,h=72},
{i=96,p=92,k="L",n="Splat2",imgT=0.15,tint={255,138,30},img="R37",cx=157,cy=88,w=62,h=62},
{i=97,p=92,k="L",n="Splat3",imgT=0.15,tint={255,58,58},img="R38",cx=307,cy=58,w=82,h=82},
{i=98,p=92,k="L",n="Splat4",imgT=0.15,tint={255,74,200},img="R39",cx=377,cy=128,w=62,h=62},
{i=99,p=92,k="L",n="Player1",img="R40",cx=33.2,cy=172,w=67,h=80},
{i=100,p=92,k="L",n="Player2",img="R41",cx=89.2,cy=172,w=67,h=80},
{i=101,p=92,k="L",n="Player3",img="R42",cx=305.2,cy=172,w=67,h=80},
{i=102,p=92,k="L",n="Player4",img="R43",cx=361.2,cy=172,w=67,h=80},
{i=103,p=92,k="L",n="Grain",cx=196.5,cy=105,w=393,h=210,imgT=0.94,fill="1d659dc6:SHEET",img="R44"},
{i=104,p=92,k="F",n="BottomShade",cx=196.5,cy=147,w=393,h=126,grad={rot=90,keys={{0,0,0,0,1},{1,0,0,0,0.38}}},corner=8},
{i=105,p=92,k="L",n="Halftone",cx=333,cy=60,w=120,h=120,imgT=0.88,fill="8510448f:FILL",img="R45"},
{i=106,p=92,k="F",n="Gloss",cx=196.5,cy=36.8,w=393,h=73.5,grad={rot=90,keys={{0,255,255,255,0.84},{1,255,255,255,1}}},corner=8},
{i=107,p=92,k="T",n="Title",cx=196.8,cy=77.9,w=320.9,h=58.5,font="Montserrat:Black",ts=58.5,t="Free For All",tstroke={10,10,20,0.05,3.4},tshadow={0,3.36,0,0,0,0.55}},
{i=108,p=92,k="T",n="Subtitle",cx=197.4,cy=107.6,w=339,h=19.5,font="Montserrat:Bold",ts=19.5,t="The player with the most points wins!",tstroke={0,0,0,0.25,1.5},tshadow={0,1.5,0,0,0,0.55}},
{i=109,p=92,k="F",n="ArcadeChip",cx=339,cy=23,w=84,h=22,grad={rot=90,keys={{0,255,255,255,0},{1,220,220,220,0}}},stroke={0,0,0,0.5,1.5,"I"},corner=4,shadows={{0,2,0,0,0,0,0,0.55,0}}},
{i=131,p=92,k="F",n="Border",cx=196.5,cy=105,w=393,h=210,stroke={0,0,0,0.15,3,"I"},corner=8},
{i=110,p=109,k="T",n="Label",cx=42.8,cy=10.9,w=67.6,h=15.9,font="Montserrat:Black",ts=15.9,color={26,26,26,0},t="ARCADE"},
{i=111,p=0,k="B",n="BackBtn",cx=184,cy=986,w=180,h=68,grad={rot=90,keys={{0,232,32,42,0},{0.55,181,16,26,0},{1,122,6,16,0}}},corner=4,clip=1},
{i=112,p=111,k="F",n="Gloss",cx=90,cy=16.3,w=180,h=32.6,grad={rot=90,keys={{0,255,255,255,0.78},{1,255,255,255,1}}},corner=4},
{i=113,p=111,k="T",n="Label",cx=89.4,cy=34.3,w=74,h=30,ts=30,t="BACK",tstroke={42,2,4,0.15,2.5},tshadow={0,2,0,0,0,0.55}},
{i=114,p=0,k="T",n="Version",cx=960.2,cy=1057.1,w=520,h=20.7,font="Montserrat:Black Italic",ts=20.7,color={255,255,255,0.68},t="v12544 (BETA) • United States • 31ms"},
{i=115,p=0,k="F",n="Party",cx=960,cy=962.5,w=392,h=95},
{i=116,p=115,k="F",n="Me",cx=47.5,cy=47.5,w=95,h=95},
{i=132,p=116,k="F",n="Plate",cx=47.5,cy=47.5,w=95,h=95,grad={rot=90,keys={{0,38,38,38,0},{1,11,11,11,0}}},stroke={102,102,102,0,3,"I"},corner=5},
{i=117,p=116,k="L",n="Avatar",cx=47.5,cy=47.5,w=89.3,h=89.3,corner=2,fill="3defc764:FILL",img="R46"},
{i=118,p=115,k="B",n="Invite1",cx=146.5,cy=47.5,w=95,h=95},
{i=133,p=118,k="F",n="Plate",cx=47.5,cy=47.5,w=95,h=95,grad={rot=90,keys={{0,38,38,38,0},{1,11,11,11,0}}},stroke={102,102,102,0,3,"I"},corner=5},
{i=119,p=118,k="L",n="Plus",tint={106,106,106},img="R47",cx=46.3,cy=46.2,w=27,h=27},
{i=120,p=115,k="B",n="Invite2",cx=245.5,cy=47.5,w=95,h=95},
{i=134,p=120,k="F",n="Plate",cx=47.5,cy=47.5,w=95,h=95,grad={rot=90,keys={{0,38,38,38,0},{1,11,11,11,0}}},stroke={102,102,102,0,3,"I"},corner=5},
{i=121,p=120,k="L",n="Plus",tint={106,106,106},img="R48",cx=46.3,cy=46.2,w=27,h=27},
{i=122,p=115,k="B",n="Invite3",cx=344.5,cy=47.5,w=95,h=95},
{i=135,p=122,k="F",n="Plate",cx=47.5,cy=47.5,w=95,h=95,grad={rot=90,keys={{0,38,38,38,0},{1,11,11,11,0}}},stroke={102,102,102,0,3,"I"},corner=5},
{i=123,p=122,k="L",n="Plus",tint={106,106,106},img="R49",cx=46.3,cy=46.2,w=27,h=27}
}
local ASSETS = {R1="rbxassetid://135088857918783",R2="rbxassetid://103756653014390",R3="rbxassetid://107214188630562",R4="rbxassetid://125566154044323",R5="rbxassetid://136614466167733",R6="rbxassetid://86529257071539",R7="rbxassetid://81427243480759",R8="rbxassetid://130690445123120",R9="rbxassetid://135265348445463",R10="rbxassetid://78650689817272",R11="rbxassetid://92571127342137",R12="rbxassetid://112006767422264",R13="rbxassetid://109617928210732",R14="rbxassetid://103865891317288",R15="rbxassetid://136521336193411",R16="rbxassetid://96728404236374",R17="rbxassetid://116184011955092",R18="rbxassetid://80331364043648",R19="rbxassetid://137136207269620",R20="rbxassetid://82916536559845",R21="rbxassetid://132416914859675",R22="rbxassetid://131313175838890",R23="rbxassetid://80223874150265",R24="rbxassetid://116184011955092",R25="rbxassetid://82500654448681",R26="rbxassetid://133013893604591",R27="rbxassetid://95535022922522",R28="rbxassetid://82069570327093",R29="rbxassetid://82069570327093",R30="rbxassetid://137747712409184",R31="rbxassetid://137747712409184",R32="rbxassetid://119896586600626",R33="rbxassetid://80223874150265",R34="rbxassetid://116184011955092",R35="rbxassetid://80331364043648",R36="rbxassetid://72118974849673",R37="rbxassetid://87442161538434",R38="rbxassetid://82408751435098",R39="rbxassetid://91353959251020",R40="rbxassetid://84976773517075",R41="rbxassetid://102323029603763",R42="rbxassetid://91802441304323",R43="rbxassetid://125679347162173",R44="rbxassetid://131313175838890",R45="rbxassetid://80223874150265",R46="rbxassetid://132848446092332",R47="rbxassetid://80049929443490",R48="rbxassetid://80049929443490",R49="rbxassetid://80049929443490"}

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
