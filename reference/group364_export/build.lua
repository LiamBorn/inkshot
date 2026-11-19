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
local META = {Screen="WeaponShopScreen_Group364",Folder="Drafts",Center=true,TextFrames=true,Insets="DeviceSafeInsets",Figma="Splatoon UI › Gameplay HUD › Group 364 (407:784)"}
local PLAN = {
{i=1,p=0,k="F",n="Tabs",cx=820,cy=82,w=1114,h=96},
{i=2,p=1,k="B",n="RiflesBtn",cx=105,cy=48,w=210,h=96},
{i=3,p=2,k="F",n="Face",cx=105,cy=30,w=210,h=60,grad={rot=90,keys={{0,42,34,70,0.05},{1,21,16,41,0.05}}},stroke={10,7,18,0,3,"O"},corner=16,shadows={{0,5,0,0,0,0,0,0.45,0}},clip=1},
{i=4,p=3,k="L",n="Shine",cx=105,cy=30,w=210,h=60,imgT=0.95,corner=16,img="R1"},
{i=5,p=3,k="F",n="Bubble",cx=17.5,cy=43.5,w=11,h=11,bg={255,255,255,0.7},corner=5.5},
{i=6,p=3,k="F",n="Bubble2",cx=29.5,cy=33.5,w=7,h=7,bg={255,255,255,0.78},corner=3.5},
{i=7,p=3,k="F",n="Gloss",cx=166,cy=10.5,w=44,h=5,bg={255,255,255,0.58},corner=2.5},
{i=8,p=3,k="F",n="GlossDot",cx=196.5,cy=10.5,w=5,h=5,bg={255,255,255,0.58},corner=2.5},
{i=9,p=3,k="T",n="Title",cx=105,cy=30.5,w=78.2,h=25.4,ts=25.4,t="RIFLES",tstroke={10,7,18,0,2.4},tshadow={0,2,10,7,18,0}},
{i=10,p=3,k="F",n="Outline",cx=105,cy=30,w=206,h=56,stroke={138,128,208,0.55,2,"O"},corner=14},
{i=11,p=1,k="B",n="SmgsBtn",cx=331,cy=48,w=210,h=96},
{i=12,p=11,k="F",n="Face",cx=105,cy=30,w=210,h=60,grad={rot=90,keys={{0,200,251,74,0},{0.45,174,238,34,0},{1,111,191,10,0}}},stroke={10,7,18,0,3,"O"},corner=16,shadows={{0,5,0,0,43,82,0,0,0},{0,0,24,0,174,238,34,0.45,0}},clip=1},
{i=13,p=12,k="L",n="Splatter",cx=105,cy=30,w=210,h=60,imgT=0.92,corner=16,img="R2"},
{i=14,p=12,k="L",n="Shine",cx=105,cy=30,w=210,h=60,imgT=0.86,corner=16,img="R3"},
{i=15,p=12,k="F",n="Bubble",cx=17.5,cy=43.5,w=11,h=11,bg={255,255,255,0.55},corner=5.5},
{i=16,p=12,k="F",n="Bubble2",cx=29.5,cy=33.5,w=7,h=7,bg={255,255,255,0.65},corner=3.5},
{i=17,p=12,k="F",n="Gloss",cx=166,cy=10.5,w=44,h=5,bg={255,255,255,0.25},corner=2.5},
{i=18,p=12,k="F",n="GlossDot",cx=196.5,cy=10.5,w=5,h=5,bg={255,255,255,0.25},corner=2.5},
{i=19,p=12,k="T",n="Title",cx=105,cy=30.5,w=65.5,h=25.4,ts=25.4,t="SMGS",tstroke={10,7,18,0,2.4},tshadow={0,2,10,7,18,0}},
{i=20,p=12,k="F",n="Outline",cx=105,cy=30,w=205,h=55,stroke={234,255,166,0.15,2.5,"O"},corner=13.5},
{i=21,p=1,k="B",n="ShotgunsBtn",cx=557,cy=48,w=210,h=96},
{i=22,p=21,k="F",n="Face",cx=105,cy=30,w=210,h=60,grad={rot=90,keys={{0,42,34,70,0.05},{1,21,16,41,0.05}}},stroke={10,7,18,0,3,"O"},corner=16,shadows={{0,5,0,0,0,0,0,0.45,0}},clip=1},
{i=23,p=22,k="L",n="Shine",cx=105,cy=30,w=210,h=60,imgT=0.95,corner=16,img="R4"},
{i=24,p=22,k="F",n="Bubble",cx=17.5,cy=43.5,w=11,h=11,bg={255,255,255,0.7},corner=5.5},
{i=25,p=22,k="F",n="Bubble2",cx=29.5,cy=33.5,w=7,h=7,bg={255,255,255,0.78},corner=3.5},
{i=26,p=22,k="F",n="Gloss",cx=166,cy=10.5,w=44,h=5,bg={255,255,255,0.58},corner=2.5},
{i=27,p=22,k="F",n="GlossDot",cx=196.5,cy=10.5,w=5,h=5,bg={255,255,255,0.58},corner=2.5},
{i=28,p=22,k="T",n="Title",cx=105.5,cy=30.5,w=121.7,h=25.4,ts=25.4,t="SHOTGUNS",tstroke={10,7,18,0,2.4},tshadow={0,2,10,7,18,0}},
{i=29,p=22,k="F",n="Outline",cx=105,cy=30,w=206,h=56,stroke={138,128,208,0.55,2,"O"},corner=14},
{i=30,p=1,k="B",n="SnipersBtn",cx=783,cy=48,w=210,h=96},
{i=31,p=30,k="F",n="Face",cx=105,cy=30,w=210,h=60,grad={rot=90,keys={{0,42,34,70,0.05},{1,21,16,41,0.05}}},stroke={10,7,18,0,3,"O"},corner=16,shadows={{0,5,0,0,0,0,0,0.45,0}},clip=1},
{i=32,p=31,k="L",n="Shine",cx=105,cy=30,w=210,h=60,imgT=0.95,corner=16,img="R5"},
{i=33,p=31,k="F",n="Bubble",cx=17.5,cy=43.5,w=11,h=11,bg={255,255,255,0.7},corner=5.5},
{i=34,p=31,k="F",n="Bubble2",cx=29.5,cy=33.5,w=7,h=7,bg={255,255,255,0.78},corner=3.5},
{i=35,p=31,k="F",n="Gloss",cx=166,cy=10.5,w=44,h=5,bg={255,255,255,0.58},corner=2.5},
{i=36,p=31,k="F",n="GlossDot",cx=196.5,cy=10.5,w=5,h=5,bg={255,255,255,0.58},corner=2.5},
{i=37,p=31,k="T",n="Title",cx=105,cy=30.5,w=93,h=25.4,ts=25.4,t="SNIPERS",tstroke={10,7,18,0,2.4},tshadow={0,2,10,7,18,0}},
{i=38,p=31,k="F",n="Outline",cx=105,cy=30,w=206,h=56,stroke={138,128,208,0.55,2,"O"},corner=14},
{i=39,p=1,k="B",n="MiscBtn",cx=1009,cy=48,w=210,h=96},
{i=40,p=39,k="F",n="Face",cx=105,cy=30,w=210,h=60,grad={rot=90,keys={{0,42,34,70,0.05},{1,21,16,41,0.05}}},stroke={10,7,18,0,3,"O"},corner=16,shadows={{0,5,0,0,0,0,0,0.45,0}},clip=1},
{i=41,p=40,k="L",n="Shine",cx=105,cy=30,w=210,h=60,imgT=0.95,corner=16,img="R6"},
{i=42,p=40,k="F",n="Bubble",cx=17.5,cy=43.5,w=11,h=11,bg={255,255,255,0.7},corner=5.5},
{i=43,p=40,k="F",n="Bubble2",cx=29.5,cy=33.5,w=7,h=7,bg={255,255,255,0.78},corner=3.5},
{i=44,p=40,k="F",n="Gloss",cx=166,cy=10.5,w=44,h=5,bg={255,255,255,0.58},corner=2.5},
{i=45,p=40,k="F",n="GlossDot",cx=196.5,cy=10.5,w=5,h=5,bg={255,255,255,0.58},corner=2.5},
{i=46,p=40,k="T",n="Title",cx=105.5,cy=30.5,w=55.9,h=25.4,ts=25.4,t="MISC",tstroke={10,7,18,0,2.4},tshadow={0,2,10,7,18,0}},
{i=47,p=40,k="F",n="Outline",cx=105,cy=30,w=206,h=56,stroke={138,128,208,0.55,2,"O"},corner=14},
{i=48,p=0,k="F",n="WeaponList",cx=288.4,cy=524.5,w=493.8,h=841},
{i=49,p=48,k="L",n="Jelly",img="R7",cx=247,cy=421,w=504,h=850},
{i=50,p=48,k="F",n="Panel",cx=244.5,cy=436,w=400,h=740,grad={rot=90,keys={{0,42,34,70,0.07},{1,21,16,41,0.07}}},stroke={10,7,18,0,4,"O"},corner=26,shadows={{0,8,0,0,0,0,0,0.4,0}},clip=1},
{i=51,p=50,k="L",n="Halftone",cx=200,cy=370,w=400,h=740,imgT=0.93,corner=26,img="R8"},
{i=52,p=50,k="L",n="Splatter",cx=200,cy=370,w=400,h=740,imgT=0.96,corner=26,img="R9"},
{i=53,p=50,k="L",n="Shine",cx=200,cy=370,w=400,h=740,imgT=0.96,corner=26,img="R10"},
{i=54,p=50,k="F",n="Outline",cx=200,cy=370,w=395,h=735,stroke={31,147,255,0.4,2.5,"O"},corner=23.5},
{i=55,p=48,k="F",n="Content",cx=244.5,cy=438,w=344,h=700,clip=1},
{i=56,p=55,k="F",n="OwnedHeader",cx=172,cy=28,w=318,h=31},
{i=57,p=56,k="F",n="LineLeft",cx=49,cy=15.5,w=98,h=3,bg={255,255,255,0.45},corner=1.5},
{i=58,p=56,k="T",n="Label",cx=159,cy=15.5,w=103.6,h=30,ts=30,t="OWNED",tstroke={10,7,18,0,2.9},tshadow={0,2,10,7,18,0}},
{i=59,p=56,k="F",n="LineRight",cx=269,cy=15.5,w=98,h=3,bg={255,255,255,0.45},corner=1.5},
{i=60,p=55,k="F",n="Owned",cx=172,cy=114,w=218,h=100},
{i=61,p=60,k="B",n="Owned1Btn",cx=50,cy=50,w=100,h=100,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,3,"O"},corner=18,shadows={{0,4,0,0,0,0,0,0.5,0}}},
{i=62,p=61,k="L",n="Shine",cx=50,cy=50,w=100,h=100,imgT=0.95,corner=18,img="R11"},
{i=63,p=61,k="L",n="Icon",img="R12",cx=50,cy=50,w=62,h=62},
{i=64,p=61,k="F",n="Outline",cx=50,cy=50,w=94,h=94,stroke={255,255,255,0.1,3,"O"},corner=15},
{i=65,p=60,k="B",n="Owned2Btn",cx=168,cy=50,w=100,h=100,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,3,"O"},corner=18,shadows={{0,4,0,0,0,0,0,0.5,0},{0,0,14,0,174,238,34,0.55,0}}},
{i=66,p=65,k="L",n="Shine",cx=50,cy=50,w=100,h=100,imgT=0.95,corner=18,img="R13"},
{i=67,p=65,k="L",n="Render",cx=50,cy=50,w=78,h=78,r=-10,img="R14"},
{i=68,p=65,k="F",n="Outline",cx=50,cy=50,w=94,h=94,stroke={174,238,34,0,3,"O"},corner=15},
{i=69,p=65,k="L",n="Check",img="R15",cx=90,cy=8,w=30,h=30},
{i=70,p=55,k="F",n="ForSaleHeader",cx=172,cy=200,w=318,h=31},
{i=71,p=70,k="F",n="LineLeft",cx=42.8,cy=15.5,w=85.5,h=3,bg={255,255,255,0.45},corner=1.5},
{i=72,p=70,k="T",n="Label",cx=159,cy=15.5,w=130.1,h=30,ts=30,t="FOR SALE",tstroke={10,7,18,0,2.9},tshadow={0,2,10,7,18,0}},
{i=73,p=70,k="F",n="LineRight",cx=275.3,cy=15.5,w=85.5,h=3,bg={255,255,255,0.45},corner=1.5},
{i=74,p=55,k="F",n="ForSale",cx=172,cy=345,w=336,h=218},
{i=75,p=74,k="B",n="ForSale1Btn",cx=50,cy=50,w=100,h=100,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,3,"O"},corner=18,shadows={{0,4,0,0,0,0,0,0.5,0}}},
{i=76,p=75,k="L",n="Shine",cx=50,cy=50,w=100,h=100,imgT=0.95,corner=18,img="R16"},
{i=77,p=75,k="L",n="Render",cx=50,cy=50,w=78,h=78,r=-10,imgT=0.25,img="R17"},
{i=78,p=75,k="F",n="Outline",cx=50,cy=50,w=94,h=94,stroke={255,255,255,0.1,3,"O"},corner=15},
{i=79,p=75,k="L",n="Lock",img="R18",cx=90,cy=8,w=30,h=30},
{i=80,p=74,k="B",n="ForSale2Btn",cx=168,cy=50,w=100,h=100,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,3,"O"},corner=18,shadows={{0,4,0,0,0,0,0,0.5,0}}},
{i=81,p=80,k="L",n="Shine",cx=50,cy=50,w=100,h=100,imgT=0.95,corner=18,img="R19"},
{i=82,p=80,k="L",n="Render",cx=50,cy=50,w=78,h=78,r=-10,imgT=0.25,img="R20"},
{i=83,p=80,k="F",n="Outline",cx=50,cy=50,w=94,h=94,stroke={255,255,255,0.1,3,"O"},corner=15},
{i=84,p=80,k="L",n="Lock",img="R21",cx=90,cy=8,w=30,h=30},
{i=85,p=74,k="B",n="ForSale3Btn",cx=286,cy=50,w=100,h=100,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,3,"O"},corner=18,shadows={{0,4,0,0,0,0,0,0.5,0}}},
{i=86,p=85,k="L",n="Shine",cx=50,cy=50,w=100,h=100,imgT=0.95,corner=18,img="R22"},
{i=87,p=85,k="L",n="Render",cx=50,cy=50,w=78,h=78,r=-10,imgT=0.25,img="R23"},
{i=88,p=85,k="F",n="Outline",cx=50,cy=50,w=94,h=94,stroke={255,255,255,0.1,3,"O"},corner=15},
{i=89,p=85,k="L",n="Lock",img="R24",cx=90,cy=8,w=30,h=30},
{i=90,p=74,k="B",n="ForSale4Btn",cx=50,cy=168,w=100,h=100,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,3,"O"},corner=18,shadows={{0,4,0,0,0,0,0,0.5,0}}},
{i=91,p=90,k="L",n="Shine",cx=50,cy=50,w=100,h=100,imgT=0.95,corner=18,img="R25"},
{i=92,p=90,k="L",n="Render",cx=50,cy=50,w=78,h=78,r=-10,imgT=0.25,img="R26"},
{i=93,p=90,k="F",n="Outline",cx=50,cy=50,w=94,h=94,stroke={255,255,255,0.1,3,"O"},corner=15},
{i=94,p=90,k="L",n="Lock",img="R27",cx=90,cy=8,w=30,h=30},
{i=95,p=74,k="B",n="ForSale5Btn",cx=168,cy=168,w=100,h=100,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,3,"O"},corner=18,shadows={{0,4,0,0,0,0,0,0.5,0}}},
{i=96,p=95,k="L",n="Shine",cx=50,cy=50,w=100,h=100,imgT=0.95,corner=18,img="R28"},
{i=97,p=95,k="L",n="Render",cx=50,cy=50,w=78,h=78,r=-10,imgT=0.25,img="R29"},
{i=98,p=95,k="F",n="Outline",cx=50,cy=50,w=94,h=94,stroke={255,255,255,0.1,3,"O"},corner=15},
{i=99,p=95,k="L",n="Lock",img="R30",cx=90,cy=8,w=30,h=30},
{i=100,p=74,k="B",n="ForSale6Btn",cx=286,cy=168,w=100,h=100,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,3,"O"},corner=18,shadows={{0,4,0,0,0,0,0,0.5,0}}},
{i=101,p=100,k="L",n="Shine",cx=50,cy=50,w=100,h=100,imgT=0.95,corner=18,img="R31"},
{i=102,p=100,k="L",n="Render",cx=50,cy=50,w=78,h=78,r=-10,imgT=0.25,img="R32"},
{i=103,p=100,k="F",n="Outline",cx=50,cy=50,w=94,h=94,stroke={255,255,255,0.1,3,"O"},corner=15},
{i=104,p=100,k="L",n="Lock",img="R33",cx=90,cy=8,w=30,h=30},
{i=105,p=55,k="F",n="NormalChestHeader",cx=172,cy=490,w=318,h=31},
{i=106,p=105,k="F",n="LineLeft",cx=25,cy=15.5,w=50,h=3,bg={255,255,255,0.45},corner=1.5},
{i=107,p=105,k="T",n="Label",cx=159,cy=15.5,w=205.4,h=30,ts=30,t="NORMAL CHEST",tstroke={10,7,18,0,2.9},tshadow={0,2,10,7,18,0}},
{i=108,p=105,k="F",n="LineRight",cx=293,cy=15.5,w=50,h=3,bg={255,255,255,0.45},corner=1.5},
{i=109,p=55,k="F",n="NormalChest",cx=172,cy=576,w=218,h=100},
{i=110,p=109,k="B",n="NormalChest1Btn",cx=50,cy=50,w=100,h=100,grad={rot=90,keys={{0,33,78,141,0},{1,24,39,78,0}}},stroke={10,7,18,0,3,"O"},corner=18,shadows={{0,4,0,0,0,0,0,0.5,0}}},
{i=111,p=110,k="L",n="Shine",cx=50,cy=50,w=100,h=100,imgT=0.95,corner=18,img="R34"},
{i=112,p=110,k="L",n="Render",cx=50,cy=50,w=78,h=78,r=-10,img="R35"},
{i=113,p=110,k="F",n="Outline",cx=50,cy=50,w=94,h=94,stroke={189,234,255,0,3,"O"},corner=15},
{i=114,p=110,k="L",n="Lock",img="R36",cx=90,cy=8,w=30,h=30},
{i=115,p=109,k="B",n="NormalChest2Btn",cx=168,cy=50,w=100,h=100,grad={rot=90,keys={{0,33,78,141,0},{1,24,39,78,0}}},stroke={10,7,18,0,3,"O"},corner=18,shadows={{0,4,0,0,0,0,0,0.5,0}}},
{i=116,p=115,k="L",n="Shine",cx=50,cy=50,w=100,h=100,imgT=0.95,corner=18,img="R37"},
{i=117,p=115,k="L",n="Render",cx=50,cy=50,w=78,h=78,r=-10,img="R38"},
{i=118,p=115,k="F",n="Outline",cx=50,cy=50,w=94,h=94,stroke={189,234,255,0,3,"O"},corner=15},
{i=119,p=115,k="L",n="Lock",img="R39",cx=90,cy=8,w=30,h=30},
{i=120,p=0,k="L",n="Render",cx=951.4,cy=495.8,w=520,h=520,r=6,img="R40"},
{i=121,p=0,k="F",n="Categories",cx=965,cy=976,w=868,h=160},
{i=122,p=121,k="B",n="FavoriteBtn",cx=78,cy=80,w=156,h=160},
{i=123,p=122,k="L",n="Blob",img="R41",cx=79,cy=69,w=160,h=138},
{i=124,p=122,k="L",n="Icon",cx=78,cy=56,w=104,h=104,img="R42"},
{i=125,p=122,k="F",n="Pill",cx=78,cy=135,w=140,h=38,grad={rot=90,keys={{0,42,34,70,0.05},{1,21,16,41,0.05}}},stroke={10,7,18,0,3,"O"},corner=19,shadows={{0,4,0,0,0,0,0,0.5,0}},clip=1},
{i=126,p=125,k="L",n="Shine",cx=70,cy=19,w=140,h=38,imgT=0.95,corner=19,img="R43"},
{i=127,p=125,k="F",n="Outline",cx=70,cy=19,w=135,h=33,stroke={255,198,26,0,2.5,"O"},corner=16.5},
{i=128,p=125,k="T",n="Title",cx=70,cy=19.5,w=86.7,h=19.6,ts=19.6,t="FAVORITE",tstroke={10,7,18,0,1.9},tshadow={0,1,10,7,18,0}},
{i=129,p=121,k="B",n="ContractsBtn",cx=256,cy=80,w=156,h=160},
{i=130,p=129,k="L",n="Blob",img="R44",cx=79,cy=69,w=160,h=138},
{i=131,p=129,k="L",n="Icon",cx=79,cy=63,w=104,h=104,img="R45"},
{i=132,p=129,k="F",n="Pill",cx=78,cy=135,w=140,h=38,grad={rot=90,keys={{0,42,34,70,0.05},{1,21,16,41,0.05}}},stroke={10,7,18,0,3,"O"},corner=19,shadows={{0,4,0,0,0,0,0,0.5,0}},clip=1},
{i=133,p=132,k="L",n="Shine",cx=70,cy=19,w=140,h=38,imgT=0.95,corner=19,img="R46"},
{i=134,p=132,k="F",n="Outline",cx=70,cy=19,w=135,h=33,stroke={255,138,31,0,2.5,"O"},corner=16.5},
{i=135,p=132,k="T",n="Title",cx=70,cy=19.5,w=107.9,h=19.6,ts=19.6,t="CONTRACTS",tstroke={10,7,18,0,1.9},tshadow={0,1,10,7,18,0}},
{i=136,p=121,k="B",n="CharmsBtn",cx=434,cy=80,w=156,h=160},
{i=137,p=136,k="L",n="Blob",img="R47",cx=79,cy=69,w=160,h=138},
{i=138,p=136,k="L",n="Icon",cx=79,cy=63,w=104,h=104,img="R48"},
{i=139,p=136,k="F",n="Pill",cx=78,cy=135,w=140,h=38,grad={rot=90,keys={{0,42,34,70,0.05},{1,21,16,41,0.05}}},stroke={10,7,18,0,3,"O"},corner=19,shadows={{0,4,0,0,0,0,0,0.5,0}},clip=1},
{i=140,p=139,k="L",n="Shine",cx=70,cy=19,w=140,h=38,imgT=0.95,corner=19,img="R49"},
{i=141,p=139,k="F",n="Outline",cx=70,cy=19,w=135,h=33,stroke={31,147,255,0,2.5,"O"},corner=16.5},
{i=142,p=139,k="T",n="Title",cx=70,cy=19.5,w=76.1,h=19.6,ts=19.6,t="CHARMS",tstroke={10,7,18,0,1.9},tshadow={0,1,10,7,18,0}},
{i=143,p=121,k="B",n="SkinsBtn",cx=612,cy=80,w=156,h=160},
{i=144,p=143,k="L",n="Blob",img="R50",cx=79,cy=69,w=160,h=138},
{i=145,p=143,k="F",n="Pill",cx=78,cy=135,w=140,h=38,grad={rot=90,keys={{0,42,34,70,0.05},{1,21,16,41,0.05}}},stroke={10,7,18,0,3,"O"},corner=19,shadows={{0,4,0,0,0,0,0,0.5,0}},clip=1},
{i=146,p=145,k="L",n="Shine",cx=70,cy=19,w=140,h=38,imgT=0.95,corner=19,img="R51"},
{i=147,p=145,k="F",n="Outline",cx=70,cy=19,w=135,h=33,stroke={141,60,255,0,2.5,"O"},corner=16.5},
{i=148,p=145,k="T",n="Title",cx=70.5,cy=19.5,w=51.7,h=19.6,ts=19.6,t="SKINS",tstroke={10,7,18,0,1.9},tshadow={0,1,10,7,18,0}},
{i=149,p=143,k="L",n="Icon",cx=79,cy=60,w=104,h=104,img="R52"},
{i=150,p=121,k="B",n="KillFxBtn",cx=790,cy=80,w=156,h=160},
{i=151,p=150,k="L",n="Blob",img="R53",cx=79,cy=69,w=160,h=138},
{i=152,p=150,k="F",n="Pill",cx=78,cy=135,w=140,h=38,grad={rot=90,keys={{0,42,34,70,0.05},{1,21,16,41,0.05}}},stroke={10,7,18,0,3,"O"},corner=19,shadows={{0,4,0,0,0,0,0,0.5,0}},clip=1},
{i=153,p=152,k="L",n="Shine",cx=70,cy=19,w=140,h=38,imgT=0.95,corner=19,img="R54"},
{i=154,p=152,k="F",n="Outline",cx=70,cy=19,w=135,h=33,stroke={189,255,43,0,2.5,"O"},corner=16.5},
{i=155,p=152,k="T",n="Title",cx=70,cy=19.5,w=67.6,h=19.6,ts=19.6,t="KILL FX",tstroke={10,7,18,0,1.9},tshadow={0,1,10,7,18,0}},
{i=156,p=150,k="L",n="Icon",cx=78,cy=63,w=104,h=104,img="R55"},
{i=157,p=0,k="B",n="BackBtn",cx=236,cy=1012.5,w=300,h=83},
{i=158,p=157,k="L",n="Art",img="R56",cx=148.8,cy=40.3,w=314,h=99},
{i=159,p=157,k="T",n="Title",cx=149.7,cy=40.8,w=124.8,h=52,ts=52,t="BACK",tstroke={10,7,18,0,3.3},tshadow={0,2,10,7,18,0}},
{i=160,p=0,k="F",n="StatsCard",cx=1652.5,cy=539.5,w=475,h=701},
{i=161,p=160,k="L",n="Art",img="R57",cx=238,cy=351,w=486,h=710},
{i=162,p=160,k="F",n="Panel",cx=238,cy=361,w=380,h=610,grad={rot=90,keys={{0,42,34,70,0.05},{1,21,16,41,0.05}}},stroke={10,7,18,0,4,"O"},corner=28,shadows={{0,8,0,0,0,0,0,0.4,0}}},
{i=163,p=162,k="L",n="Halftone",cx=190,cy=305,w=380,h=610,imgT=0.93,corner=28,img="R58"},
{i=164,p=162,k="L",n="Splatter",cx=190,cy=305,w=380,h=610,imgT=0.95,corner=28,img="R59"},
{i=165,p=162,k="L",n="Shine",cx=190,cy=305,w=380,h=610,imgT=0.95,corner=28,img="R60"},
{i=166,p=162,k="T",n="Title",cx=190.5,cy=52.5,w=104.7,h=57.8,ts=57.8,t="MP5",tstroke={10,7,18,0,5.6},tshadow={0,4,10,7,18,0}},
{i=167,p=162,k="F",n="KillsChip",cx=184,cy=106,w=92,h=30,grad={rot=90,keys={{0,125,243,255,0},{0.45,47,212,245,0},{1,15,155,208,0}}},stroke={10,7,18,0,2.5,"O"},corner=16,shadows={{0,3,0,0,4,63,87,0,0}}},
{i=168,p=167,k="T",n="Value",cx=46,cy=15,w=67.6,h=20.8,ts=20.8,t="0 KILLS",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=169,p=162,k="F",n="Stat1",cx=190,cy=151,w=340,h=34},
{i=170,p=169,k="F",n="Band",cx=170,cy=17,w=340,h=34,bg={255,255,255,0.95},corner=9},
{i=171,p=169,k="T",n="Label",cx=135.9,cy=17,w=247.8,h=20.8,ts=20.8,ax="L",t="Damage Per Second",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=172,p=169,k="T",n="Value",cx=267.7,cy=17,w=120.6,h=23.1,ts=23.1,ax="R",color={174,238,34,0},t="507",tstroke={10,7,18,0,2.2},tshadow={0,1,10,7,18,0}},
{i=173,p=162,k="F",n="Stat2",cx=190,cy=188,w=316,h=24},
{i=174,p=173,k="T",n="Label",cx=123.9,cy=12,w=247.8,h=20.8,ts=20.8,ax="L",t="Damage",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=175,p=173,k="T",n="Value",cx=255.7,cy=12,w=120.6,h=23.1,ts=23.1,ax="R",color={174,238,34,0},t="38",tstroke={10,7,18,0,2.2},tshadow={0,1,10,7,18,0}},
{i=176,p=162,k="F",n="Stat3",cx=190,cy=225,w=340,h=34},
{i=177,p=176,k="F",n="Band",cx=170,cy=17,w=340,h=34,bg={255,255,255,0.95},corner=9},
{i=178,p=176,k="T",n="Label",cx=135.9,cy=17,w=247.8,h=20.8,ts=20.8,ax="L",t="Head Damage",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=179,p=176,k="T",n="Value",cx=267.7,cy=17,w=120.6,h=23.1,ts=23.1,ax="R",color={174,238,34,0},t="50",tstroke={10,7,18,0,2.2},tshadow={0,1,10,7,18,0}},
{i=180,p=162,k="F",n="Stat4",cx=190,cy=262,w=316,h=24},
{i=181,p=180,k="T",n="Label",cx=123.9,cy=12,w=247.8,h=20.8,ts=20.8,ax="L",t="Fire Rate (RPS)",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=182,p=180,k="T",n="Value",cx=255.7,cy=12,w=120.6,h=23.1,ts=23.1,ax="R",color={174,238,34,0},t="13.3",tstroke={10,7,18,0,2.2},tshadow={0,1,10,7,18,0}},
{i=183,p=162,k="F",n="Stat5",cx=190,cy=299,w=340,h=34},
{i=184,p=183,k="F",n="Band",cx=170,cy=17,w=340,h=34,bg={255,255,255,0.95},corner=9},
{i=185,p=183,k="T",n="Label",cx=135.9,cy=17,w=247.8,h=20.8,ts=20.8,ax="L",t="Ammo",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=186,p=183,k="T",n="Value",cx=267.7,cy=17,w=120.6,h=23.1,ts=23.1,ax="R",color={174,238,34,0},t="30 | 180",tstroke={10,7,18,0,2.2},tshadow={0,1,10,7,18,0}},
{i=187,p=162,k="F",n="Stat6",cx=190,cy=336,w=316,h=24},
{i=188,p=187,k="T",n="Label",cx=123.9,cy=12,w=247.8,h=20.8,ts=20.8,ax="L",t="Fire Mode",tstroke={10,7,18,0,2},tshadow={0,1,10,7,18,0}},
{i=189,p=187,k="T",n="Value",cx=255.7,cy=12,w=120.6,h=23.1,ts=23.1,ax="R",color={174,238,34,0},t="Auto",tstroke={10,7,18,0,2.2},tshadow={0,1,10,7,18,0}},
{i=190,p=162,k="F",n="Chart",cx=190,cy=444,w=340,h=152,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,2.5,"O"},corner=16,clip=1},
{i=191,p=190,k="F",n="Baseline",cx=170,cy=113.5,w=312,h=3,bg={58,51,96,0},corner=1.5},
{i=192,p=190,k="F",n="Shot1",cx=26,cy=99.5,w=24,h=25},
{i=193,p=192,k="F",n="Bar",cx=12,cy=22.5,w=24,h=5,grad={rot=90,keys={{0,255,232,119,0},{0.45,255,210,58,0},{1,240,165,22,0}}},stroke={10,7,18,0,2,"O"},corner=2.5,shadows={{0,3,0,0,106,66,0,0,0}},clip=1},
{i=194,p=192,k="T",n="Value",cx=12,cy=8.5,w=19.4,h=16.2,ts=16.2,t="0",tstroke={10,7,18,0,1},tshadow={0,1,10,7,18,0}},
{i=195,p=190,k="F",n="Shot2",cx=58,cy=86,w=24,h=52},
{i=196,p=195,k="F",n="Bar",cx=12,cy=36,w=24,h=32,grad={rot=90,keys={{0,255,232,119,0},{0.45,255,210,58,0},{1,240,165,22,0}}},stroke={10,7,18,0,2,"O"},corner=6,shadows={{0,3,0,0,106,66,0,0,0}},clip=1},
{i=197,p=196,k="F",n="Gloss",cx=7,cy=16,w=4,h=22,bg={255,255,255,0.45},corner=2},
{i=198,p=195,k="T",n="Value",cx=12,cy=8.5,w=19.4,h=16.2,ts=16.2,t="1",tstroke={10,7,18,0,1},tshadow={0,1,10,7,18,0}},
{i=199,p=190,k="F",n="Shot3",cx=90,cy=77,w=24,h=70},
{i=200,p=199,k="F",n="Bar",cx=12,cy=45,w=24,h=50,grad={rot=90,keys={{0,255,232,119,0},{0.45,255,210,58,0},{1,240,165,22,0}}},stroke={10,7,18,0,2,"O"},corner=6,shadows={{0,3,0,0,106,66,0,0,0}},clip=1},
{i=201,p=200,k="F",n="Gloss",cx=7,cy=25,w=4,h=40,bg={255,255,255,0.45},corner=2},
{i=202,p=199,k="T",n="Value",cx=12,cy=8.5,w=19.4,h=16.2,ts=16.2,t="2",tstroke={10,7,18,0,1},tshadow={0,1,10,7,18,0}},
{i=203,p=190,k="F",n="Shot4",cx=122,cy=68,w=24,h=88},
{i=204,p=203,k="F",n="Bar",cx=12,cy=54,w=24,h=68,grad={rot=90,keys={{0,255,232,119,0},{0.45,255,210,58,0},{1,240,165,22,0}}},stroke={10,7,18,0,2,"O"},corner=6,shadows={{0,3,0,0,106,66,0,0,0}},clip=1},
{i=205,p=204,k="F",n="Gloss",cx=7,cy=34,w=4,h=58,bg={255,255,255,0.45},corner=2},
{i=206,p=203,k="T",n="Value",cx=12,cy=8.5,w=19.4,h=16.2,ts=16.2,t="3",tstroke={10,7,18,0,1},tshadow={0,1,10,7,18,0}},
{i=207,p=190,k="F",n="Shot5",cx=154,cy=59,w=24,h=106},
{i=208,p=207,k="F",n="Bar",cx=12,cy=63,w=24,h=86,grad={rot=90,keys={{0,255,232,119,0},{0.45,255,210,58,0},{1,240,165,22,0}}},stroke={10,7,18,0,2,"O"},corner=6,shadows={{0,3,0,0,106,66,0,0,0}},clip=1},
{i=209,p=208,k="F",n="Gloss",cx=7,cy=43,w=4,h=76,bg={255,255,255,0.45},corner=2},
{i=210,p=207,k="T",n="Value",cx=12,cy=8.5,w=19.4,h=16.2,ts=16.2,t="4",tstroke={10,7,18,0,1},tshadow={0,1,10,7,18,0}},
{i=211,p=190,k="F",n="Shot6",cx=186,cy=59,w=24,h=106},
{i=212,p=211,k="F",n="Bar",cx=12,cy=63,w=24,h=86,grad={rot=90,keys={{0,255,232,119,0},{0.45,255,210,58,0},{1,240,165,22,0}}},stroke={10,7,18,0,2,"O"},corner=6,shadows={{0,3,0,0,106,66,0,0,0}},clip=1},
{i=213,p=212,k="F",n="Gloss",cx=7,cy=43,w=4,h=76,bg={255,255,255,0.45},corner=2},
{i=214,p=211,k="T",n="Value",cx=12,cy=8.5,w=19.4,h=16.2,ts=16.2,t="4",tstroke={10,7,18,0,1},tshadow={0,1,10,7,18,0}},
{i=215,p=190,k="F",n="Shot7",cx=218,cy=59,w=24,h=106},
{i=216,p=215,k="F",n="Bar",cx=12,cy=63,w=24,h=86,grad={rot=90,keys={{0,255,232,119,0},{0.45,255,210,58,0},{1,240,165,22,0}}},stroke={10,7,18,0,2,"O"},corner=6,shadows={{0,3,0,0,106,66,0,0,0}},clip=1},
{i=217,p=216,k="F",n="Gloss",cx=7,cy=43,w=4,h=76,bg={255,255,255,0.45},corner=2},
{i=218,p=215,k="T",n="Value",cx=12,cy=8.5,w=19.4,h=16.2,ts=16.2,t="4",tstroke={10,7,18,0,1},tshadow={0,1,10,7,18,0}},
{i=219,p=190,k="F",n="Shot8",cx=250,cy=59,w=24,h=106},
{i=220,p=219,k="F",n="Bar",cx=12,cy=63,w=24,h=86,grad={rot=90,keys={{0,255,232,119,0},{0.45,255,210,58,0},{1,240,165,22,0}}},stroke={10,7,18,0,2,"O"},corner=6,shadows={{0,3,0,0,106,66,0,0,0}},clip=1},
{i=221,p=220,k="F",n="Gloss",cx=7,cy=43,w=4,h=76,bg={255,255,255,0.45},corner=2},
{i=222,p=219,k="T",n="Value",cx=12,cy=8.5,w=19.4,h=16.2,ts=16.2,t="4",tstroke={10,7,18,0,1},tshadow={0,1,10,7,18,0}},
{i=223,p=190,k="F",n="Shot9",cx=282,cy=59,w=24,h=106},
{i=224,p=223,k="F",n="Bar",cx=12,cy=63,w=24,h=86,grad={rot=90,keys={{0,255,232,119,0},{0.45,255,210,58,0},{1,240,165,22,0}}},stroke={10,7,18,0,2,"O"},corner=6,shadows={{0,3,0,0,106,66,0,0,0}},clip=1},
{i=225,p=224,k="F",n="Gloss",cx=7,cy=43,w=4,h=76,bg={255,255,255,0.45},corner=2},
{i=226,p=223,k="T",n="Value",cx=12,cy=8.5,w=19.4,h=16.2,ts=16.2,t="4",tstroke={10,7,18,0,1},tshadow={0,1,10,7,18,0}},
{i=227,p=190,k="F",n="Shot10",cx=314,cy=59,w=24,h=106},
{i=228,p=227,k="F",n="Bar",cx=12,cy=63,w=24,h=86,grad={rot=90,keys={{0,255,232,119,0},{0.45,255,210,58,0},{1,240,165,22,0}}},stroke={10,7,18,0,2,"O"},corner=6,shadows={{0,3,0,0,106,66,0,0,0}},clip=1},
{i=229,p=228,k="F",n="Gloss",cx=7,cy=43,w=4,h=76,bg={255,255,255,0.45},corner=2},
{i=230,p=227,k="T",n="Value",cx=12,cy=8.5,w=19.4,h=16.2,ts=16.2,t="4",tstroke={10,7,18,0,1},tshadow={0,1,10,7,18,0}},
{i=231,p=190,k="T",n="Caption",cx=170.5,cy=134,w=119.5,h=17.3,ts=17.3,color={182,174,214,0},t="Spread Per Shot"},
{i=232,p=190,k="F",n="Outline",cx=170,cy=76,w=337,h=149,stroke={255,255,255,0.94,1.5,"O"},corner=14.5},
{i=233,p=162,k="B",n="EquipBtn",cx=190,cy=581,w=340,h=98},
{i=234,p=233,k="F",n="Face",cx=170,cy=31,w=340,h=62,bg={43,82,0,0},stroke={10,7,18,0,3,"O"},corner=18,shadows={{0,5,0,0,0,0,0,0.5,0}},clip=1},
{i=235,p=234,k="L",n="Shine",cx=170,cy=31,w=340,h=62,imgT=0.94,corner=18,img="R61"},
{i=236,p=234,k="T",n="Title",cx=170,cy=31,w=143.9,h=32.3,ts=32.3,color={174,238,34,0},t="EQUIPPED",tstroke={10,7,18,0,3.1},tshadow={0,2,10,7,18,0}},
{i=237,p=234,k="F",n="Outline",cx=170,cy=31,w=335,h=57,stroke={174,238,34,0.1,2.5,"O"},corner=15.5},
{i=238,p=162,k="F",n="Outline",cx=190,cy=305,w=376,h=606,stroke={31,147,255,0.5,2,"O"},corner=26},
{i=239,p=0,k="F",n="Currency",cx=1725,cy=100,w=330,h=148},
{i=240,p=239,k="F",n="Gems",cx=163,cy=35,w=326,h=66},
{i=241,p=240,k="F",n="Bar",cx=193,cy=33,w=266,h=54,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,3,"O"},corner=27,shadows={{0,4,0,0,0,0,0,0.5,0}},clip=1},
{i=242,p=241,k="F",n="Outline",cx=133,cy=27,w=262,h=50,stroke={47,212,245,0.3,2,"O"},corner=25},
{i=243,p=240,k="T",n="Counter",cx=224.7,cy=33,w=205.4,h=34.7,ts=34.7,ax="L",t="21,966",tstroke={10,7,18,0,3.3},tshadow={0,2,10,7,18,0}},
{i=244,p=240,k="L",n="Icon",cx=85,cy=33,w=66,h=66,img="R62"},
{i=245,p=240,k="B",n="AddBtn",cx=23,cy=33,w=46,h=46,grad={rot=90,keys={{0,125,243,255,0},{0.45,47,212,245,0},{1,15,155,208,0}}},stroke={10,7,18,0,3,"O"},corner=12,shadows={{0,3,0,0,4,63,87,0,0}},clip=1},
{i=246,p=245,k="L",n="Shine",cx=23,cy=23,w=46,h=46,imgT=0.88,corner=12,img="R63"},
{i=247,p=245,k="L",n="Icon",img="R64",cx=23,cy=23,w=32,h=32},
{i=248,p=245,k="F",n="Outline",cx=23,cy=23,w=42,h=42,stroke={201,251,255,0.15,2,"O"},corner=10},
{i=249,p=239,k="F",n="Coins",cx=163,cy=113,w=326,h=66},
{i=250,p=249,k="F",n="Bar",cx=193,cy=33,w=266,h=54,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,3,"O"},corner=27,shadows={{0,4,0,0,0,0,0,0.5,0}},clip=1},
{i=251,p=250,k="F",n="Outline",cx=133,cy=27,w=262,h=50,stroke={255,210,58,0.3,2,"O"},corner=25},
{i=252,p=249,k="T",n="Counter",cx=224.7,cy=33,w=205.4,h=34.7,ts=34.7,ax="L",t="2,229,879",tstroke={10,7,18,0,3.3},tshadow={0,2,10,7,18,0}},
{i=253,p=249,k="L",n="Icon",cx=85,cy=33,w=66,h=66,img="R65"},
{i=254,p=249,k="B",n="AddBtn",cx=23,cy=33,w=46,h=46,grad={rot=90,keys={{0,255,232,119,0},{0.45,255,210,58,0},{1,240,165,22,0}}},stroke={10,7,18,0,3,"O"},corner=12,shadows={{0,3,0,0,106,66,0,0,0}},clip=1},
{i=255,p=254,k="L",n="Shine",cx=23,cy=23,w=46,h=46,imgT=0.88,corner=12,img="R66"},
{i=256,p=254,k="L",n="Icon",img="R67",cx=23,cy=23,w=32,h=32},
{i=257,p=254,k="F",n="Outline",cx=23,cy=23,w=42,h=42,stroke={255,246,196,0.15,2,"O"},corner=10}
}
local ASSETS = {R1="rbxassetid://87463115119005",R2="rbxassetid://86990227349422",R3="rbxassetid://87463115119005",R4="rbxassetid://87463115119005",R5="rbxassetid://87463115119005",R6="rbxassetid://87463115119005",R7="rbxassetid://85373859531326",R8="rbxassetid://74079943993671",R9="rbxassetid://92008053144829",R10="rbxassetid://112085067851033",R11="rbxassetid://90952815191117",R12="rbxassetid://93019946411126",R13="rbxassetid://90952815191117",R14="rbxassetid://76485554247643",R15="rbxassetid://94297137960352",R16="rbxassetid://90952815191117",R17="rbxassetid://90316706245641",R18="rbxassetid://136957181147772",R19="rbxassetid://90952815191117",R20="rbxassetid://136342966251275",R21="rbxassetid://136957181147772",R22="rbxassetid://90952815191117",R23="rbxassetid://90846048485675",R24="rbxassetid://136957181147772",R25="rbxassetid://90952815191117",R26="rbxassetid://80680276583399",R27="rbxassetid://136957181147772",R28="rbxassetid://90952815191117",R29="rbxassetid://96533502386765",R30="rbxassetid://136957181147772",R31="rbxassetid://90952815191117",R32="rbxassetid://111121291940687",R33="rbxassetid://136957181147772",R34="rbxassetid://90952815191117",R35="rbxassetid://80680276583399",R36="rbxassetid://136957181147772",R37="rbxassetid://90952815191117",R38="rbxassetid://96533502386765",R39="rbxassetid://136957181147772",R40="rbxassetid://70863642010059",R41="rbxassetid://78588154486838",R42="rbxassetid://126559613773778",R43="rbxassetid://116010998103775",R44="rbxassetid://74221260680173",R45="rbxassetid://88678950607454",R46="rbxassetid://116010998103775",R47="rbxassetid://107730159561059",R48="rbxassetid://95513614522006",R49="rbxassetid://116010998103775",R50="rbxassetid://134587506858917",R51="rbxassetid://116010998103775",R52="rbxassetid://110210522097903",R53="rbxassetid://132136463389742",R54="rbxassetid://116010998103775",R55="rbxassetid://98931293193249",R56="rbxassetid://76101708790503",R57="rbxassetid://101204098816191",R58="rbxassetid://104890545958364",R59="rbxassetid://138807493943162",R60="rbxassetid://139829144099943",R61="rbxassetid://74013269131172",R62="rbxassetid://126468346242813",R63="rbxassetid://85806124350458",R64="rbxassetid://120820810367169",R65="rbxassetid://70980319228237",R66="rbxassetid://85806124350458",R67="rbxassetid://120820810367169"}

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
