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
local META = {Screen="LoadoutScreen_Group357",Folder="Drafts",Center=true,TextFrames=true,Insets="DeviceSafeInsets",Figma="Splatoon UI › Gameplay HUD › Group 357 (377:1986)"}
local PLAN = {
{i=1,p=0,k="F",n="Loadouts",cx=379.5,cy=618.5,w=539,h=853},
{i=2,p=1,k="B",n="Loadout1Btn",cx=180,cy=88.2,w=360,h=176.4,grad={rot=90,keys={{0,42,34,70,0.05},{1,21,16,41,0.05}}},stroke={10,7,18,0,3.6,"O"},corner=21.6,shadows={{0,5.4,0,0,0,0,0,0.45,0}},clip=1},
{i=3,p=2,k="L",n="Halftone",cx=180,cy=88,w=360,h=176,imgT=0.93,corner=21.6,img="R1"},
{i=4,p=2,k="L",n="Splatter",cx=180,cy=88,w=360,h=176,imgT=0.96,corner=21.6,img="R2"},
{i=5,p=2,k="L",n="Shine",cx=180,cy=88,w=360,h=176,imgT=0.95,corner=21.6,img="R3"},
{i=6,p=2,k="T",n="Number",cx=20.7,cy=21.2,w=32.4,h=27,ts=27,t="1",tstroke={10,7,18,0,2.61},tshadow={0,1.8,10,7,18,0}},
{i=7,p=2,k="F",n="Primary",cx=111.6,cy=55.8,w=151.2,h=86.4,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,2.7,"O"},corner=14.4},
{i=8,p=7,k="L",n="Shine",cx=75.5,cy=43,w=151,h=86,imgT=0.95,corner=14.4,img="R4"},
{i=9,p=7,k="L",n="Render",cx=75.6,cy=43.2,w=75.6,h=75.6,img="R5"},
{i=10,p=7,k="F",n="Outline",cx=75.5,cy=43,w=147.4,h=82.4,stroke={255,255,255,0.86,1.8,"O"},corner=12.6},
{i=11,p=2,k="F",n="Secondary",cx=271.8,cy=55.8,w=151.2,h=86.4,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,2.7,"O"},corner=14.4},
{i=12,p=11,k="L",n="Shine",cx=75.5,cy=43,w=151,h=86,imgT=0.95,corner=14.4,img="R6"},
{i=13,p=11,k="L",n="Render",cx=75.6,cy=43.2,w=75.6,h=75.6,img="R7"},
{i=14,p=11,k="F",n="Outline",cx=75.5,cy=43,w=147.4,h=82.4,stroke={255,255,255,0.86,1.8,"O"},corner=12.6},
{i=15,p=2,k="F",n="Ability1",cx=63,cy=136.8,w=54,h=54,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,2.7,"O"},corner=12.6,clip=1},
{i=16,p=15,k="L",n="Icon",cx=27,cy=27,w=41.4,h=41.4,img="R8"},
{i=17,p=15,k="F",n="Outline",cx=27,cy=27,w=51.3,h=51.3,stroke={255,255,255,0.88,1.35,"O"},corner=11.25},
{i=18,p=2,k="F",n="Ability2",cx=126,cy=136.8,w=54,h=54,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,2.7,"O"},corner=12.6,clip=1},
{i=19,p=18,k="L",n="Icon",cx=27,cy=27,w=41.4,h=41.4,img="R9"},
{i=20,p=18,k="F",n="Outline",cx=27,cy=27,w=51.3,h=51.3,stroke={255,255,255,0.88,1.35,"O"},corner=11.25},
{i=21,p=2,k="F",n="Ability3",cx=189,cy=136.8,w=54,h=54,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,2.7,"O"},corner=12.6,clip=1},
{i=22,p=21,k="L",n="Icon",cx=27,cy=27,w=41.4,h=41.4,img="R10"},
{i=23,p=21,k="F",n="Outline",cx=27,cy=27,w=51.3,h=51.3,stroke={255,255,255,0.88,1.35,"O"},corner=11.25},
{i=24,p=2,k="F",n="Passive1",cx=252,cy=136.8,w=54,h=54,grad={rot=90,keys={{0,13,10,24,0},{1,27,22,49,0}}},stroke={10,7,18,0,2.7,"O"},corner=12.6,clip=1},
{i=25,p=24,k="L",n="Icon",imgT=0.45,img="R11",cx=27.4,cy=27.4,w=37,h=37},
{i=26,p=24,k="F",n="Outline",cx=27,cy=27,w=51.3,h=51.3,stroke={255,255,255,0.88,1.35,"O"},corner=11.25},
{i=27,p=2,k="F",n="Passive2",cx=315,cy=136.8,w=54,h=54,grad={rot=90,keys={{0,13,10,24,0},{1,27,22,49,0}}},stroke={10,7,18,0,2.7,"O"},corner=12.6,clip=1},
{i=28,p=27,k="L",n="Icon",imgT=0.45,img="R12",cx=27.4,cy=27.4,w=37,h=37},
{i=29,p=27,k="F",n="Outline",cx=27,cy=27,w=51.3,h=51.3,stroke={255,255,255,0.88,1.35,"O"},corner=11.25},
{i=30,p=2,k="F",n="Outline",cx=180,cy=88,w=356.4,h=172.4,stroke={255,255,255,0.88,1.8,"O"},corner=19.8},
{i=31,p=1,k="B",n="Edit1Btn",cx=454,cy=88,w=140,h=60,grad={rot=90,keys={{0,42,34,70,0.05},{1,21,16,41,0.05}}},stroke={10,7,18,0,3,"O"},corner=18,shadows={{0,4,0,0,19,15,38,0,0}},clip=1},
{i=32,p=31,k="L",n="Shine",cx=70,cy=30,w=140,h=60,imgT=0.86,corner=18,img="R13"},
{i=33,p=31,k="T",n="Title",cx=70.5,cy=30,w=72.9,h=34.7,ts=34.7,t="EDIT",tstroke={10,7,18,0,3.3},tshadow={0,2,10,7,18,0}},
{i=34,p=1,k="B",n="Loadout2Btn",cx=180,cy=278.2,w=360,h=176.4,grad={rot=90,keys={{0,33,78,141,0},{1,24,39,78,0}}},stroke={10,7,18,0,3.6,"O"},corner=21.6,shadows={{0,5.4,0,0,0,0,0,0.45,0},{0,0,21.6,0,31,147,255,0.45,0}},clip=1},
{i=35,p=34,k="L",n="Halftone",cx=180,cy=88,w=360,h=176,imgT=0.93,corner=21.6,img="R14"},
{i=36,p=34,k="L",n="Splatter",cx=180,cy=88,w=360,h=176,imgT=0.96,corner=21.6,img="R15"},
{i=37,p=34,k="L",n="Shine",cx=180,cy=88,w=360,h=176,imgT=0.95,corner=21.6,img="R16"},
{i=38,p=34,k="F",n="Primary",cx=111.6,cy=55.8,w=151.2,h=86.4,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,2.7,"O"},corner=14.4},
{i=39,p=38,k="L",n="Shine",cx=75.5,cy=43,w=151,h=86,imgT=0.95,corner=14.4,img="R17"},
{i=40,p=38,k="L",n="Render",cx=75.6,cy=43.2,w=75.6,h=75.6,img="R18"},
{i=41,p=38,k="F",n="Outline",cx=75.5,cy=43,w=147.4,h=82.4,stroke={255,255,255,0.86,1.8,"O"},corner=12.6},
{i=42,p=34,k="F",n="Secondary",cx=271.8,cy=55.8,w=151.2,h=86.4,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,2.7,"O"},corner=14.4},
{i=43,p=42,k="L",n="Shine",cx=75.5,cy=43,w=151,h=86,imgT=0.95,corner=14.4,img="R19"},
{i=44,p=42,k="L",n="Render",cx=75.6,cy=43.2,w=75.6,h=75.6,img="R20"},
{i=45,p=42,k="F",n="Outline",cx=75.5,cy=43,w=147.4,h=82.4,stroke={255,255,255,0.86,1.8,"O"},corner=12.6},
{i=46,p=34,k="F",n="Ability1",cx=63,cy=136.8,w=54,h=54,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,2.7,"O"},corner=12.6,clip=1},
{i=47,p=46,k="L",n="Icon",cx=27,cy=27,w=41.4,h=41.4,img="R21"},
{i=48,p=46,k="F",n="Outline",cx=27,cy=27,w=51.3,h=51.3,stroke={255,255,255,0.88,1.35,"O"},corner=11.25},
{i=49,p=34,k="F",n="Ability2",cx=126,cy=136.8,w=54,h=54,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,2.7,"O"},corner=12.6,clip=1},
{i=50,p=49,k="L",n="Icon",cx=27,cy=27,w=41.4,h=41.4,img="R22"},
{i=51,p=49,k="F",n="Outline",cx=27,cy=27,w=51.3,h=51.3,stroke={255,255,255,0.88,1.35,"O"},corner=11.25},
{i=52,p=34,k="F",n="Ability3",cx=189,cy=136.8,w=54,h=54,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,2.7,"O"},corner=12.6,clip=1},
{i=53,p=52,k="L",n="Icon",cx=27,cy=27,w=41.4,h=41.4,img="R23"},
{i=54,p=52,k="F",n="Outline",cx=27,cy=27,w=51.3,h=51.3,stroke={255,255,255,0.88,1.35,"O"},corner=11.25},
{i=55,p=34,k="F",n="Passive1",cx=252,cy=136.8,w=54,h=54,grad={rot=90,keys={{0,13,10,24,0},{1,27,22,49,0}}},stroke={10,7,18,0,2.7,"O"},corner=12.6,clip=1},
{i=56,p=55,k="L",n="Icon",imgT=0.45,img="R24",cx=27.4,cy=27.4,w=37,h=37},
{i=57,p=55,k="F",n="Outline",cx=27,cy=27,w=51.3,h=51.3,stroke={255,255,255,0.88,1.35,"O"},corner=11.25},
{i=58,p=34,k="F",n="Passive2",cx=315,cy=136.8,w=54,h=54,grad={rot=90,keys={{0,13,10,24,0},{1,27,22,49,0}}},stroke={10,7,18,0,2.7,"O"},corner=12.6,clip=1},
{i=59,p=58,k="L",n="Icon",imgT=0.45,img="R25",cx=27.4,cy=27.4,w=37,h=37},
{i=60,p=58,k="F",n="Outline",cx=27,cy=27,w=51.3,h=51.3,stroke={255,255,255,0.88,1.35,"O"},corner=11.25},
{i=61,p=34,k="F",n="Outline",cx=180,cy=88,w=354.6,h=170.6,stroke={189,234,255,0.1,2.7,"O"},corner=18.9},
{i=62,p=34,k="T",n="Number",cx=20.2,cy=21.2,w=32.4,h=27,ts=27,t="2",tstroke={10,7,18,0,2.61},tshadow={0,1.8,10,7,18,0}},
{i=63,p=1,k="B",n="Edit2Btn",cx=454,cy=278,w=140,h=60,grad={rot=90,keys={{0,86,200,255,0},{0.45,31,147,255,0},{1,20,80,212,0}}},stroke={10,7,18,0,3,"O"},corner=18,shadows={{0,4,0,0,10,40,112,0,0},{0,0,20,0,31,147,255,0.55,0}},clip=1},
{i=64,p=63,k="L",n="Shine",cx=70,cy=30,w=140,h=60,imgT=0.86,corner=18,img="R26"},
{i=65,p=63,k="F",n="Outline",cx=70,cy=30,w=136,h=56,stroke={189,234,255,0.15,2,"O"},corner=16},
{i=66,p=63,k="T",n="Title",cx=70.5,cy=30,w=72.9,h=34.7,ts=34.7,t="EDIT",tstroke={10,7,18,0,3.3},tshadow={0,2,10,7,18,0}},
{i=67,p=1,k="B",n="Loadout3Btn",cx=180,cy=468.2,w=360,h=176.4,grad={rot=90,keys={{0,42,34,70,0.05},{1,21,16,41,0.05}}},stroke={10,7,18,0,3.6,"O"},corner=21.6,shadows={{0,5.4,0,0,0,0,0,0.45,0}},clip=1},
{i=68,p=67,k="L",n="Splatter",cx=180,cy=88,w=360,h=176,imgT=0.96,corner=21.6,img="R27"},
{i=69,p=67,k="L",n="Halftone",cx=180,cy=88,w=360,h=176,imgT=0.93,corner=21.6,img="R28"},
{i=70,p=67,k="L",n="Shine",cx=180,cy=88,w=360,h=176,imgT=0.95,corner=21.6,img="R29"},
{i=71,p=67,k="F",n="Primary",cx=111.6,cy=55.8,w=151.2,h=86.4,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,2.7,"O"},corner=14.4},
{i=72,p=71,k="L",n="Shine",cx=75.5,cy=43,w=151,h=86,imgT=0.95,corner=14.4,img="R30"},
{i=73,p=71,k="L",n="Render",cx=75.6,cy=43.2,w=75.6,h=75.6,img="R31"},
{i=74,p=71,k="F",n="Outline",cx=75.5,cy=43,w=147.4,h=82.4,stroke={255,255,255,0.86,1.8,"O"},corner=12.6},
{i=75,p=67,k="F",n="Secondary",cx=271.8,cy=55.8,w=151.2,h=86.4,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,2.7,"O"},corner=14.4},
{i=76,p=75,k="L",n="Shine",cx=75.5,cy=43,w=151,h=86,imgT=0.95,corner=14.4,img="R32"},
{i=77,p=75,k="L",n="Render",cx=75.6,cy=43.2,w=75.6,h=75.6,img="R33"},
{i=78,p=75,k="F",n="Outline",cx=75.5,cy=43,w=147.4,h=82.4,stroke={255,255,255,0.86,1.8,"O"},corner=12.6},
{i=79,p=67,k="F",n="Ability1",cx=63,cy=136.8,w=54,h=54,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,2.7,"O"},corner=12.6,clip=1},
{i=80,p=79,k="L",n="Icon",cx=27,cy=27,w=41.4,h=41.4,img="R34"},
{i=81,p=79,k="F",n="Outline",cx=27,cy=27,w=51.3,h=51.3,stroke={255,255,255,0.88,1.35,"O"},corner=11.25},
{i=82,p=67,k="F",n="Ability2",cx=126,cy=136.8,w=54,h=54,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,2.7,"O"},corner=12.6,clip=1},
{i=83,p=82,k="L",n="Icon",cx=27,cy=27,w=41.4,h=41.4,img="R35"},
{i=84,p=82,k="F",n="Outline",cx=27,cy=27,w=51.3,h=51.3,stroke={255,255,255,0.88,1.35,"O"},corner=11.25},
{i=85,p=67,k="F",n="Ability3",cx=189,cy=136.8,w=54,h=54,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,2.7,"O"},corner=12.6,clip=1},
{i=86,p=85,k="L",n="Icon",cx=27,cy=27,w=41.4,h=41.4,img="R36"},
{i=87,p=85,k="F",n="Outline",cx=27,cy=27,w=51.3,h=51.3,stroke={255,255,255,0.88,1.35,"O"},corner=11.25},
{i=88,p=67,k="F",n="Passive1",cx=252,cy=136.8,w=54,h=54,grad={rot=90,keys={{0,13,10,24,0},{1,27,22,49,0}}},stroke={10,7,18,0,2.7,"O"},corner=12.6,clip=1},
{i=89,p=88,k="L",n="Icon",imgT=0.45,img="R37",cx=27.4,cy=27.4,w=37,h=37},
{i=90,p=88,k="F",n="Outline",cx=27,cy=27,w=51.3,h=51.3,stroke={255,255,255,0.88,1.35,"O"},corner=11.25},
{i=91,p=67,k="F",n="Passive2",cx=315,cy=136.8,w=54,h=54,grad={rot=90,keys={{0,13,10,24,0},{1,27,22,49,0}}},stroke={10,7,18,0,2.7,"O"},corner=12.6,clip=1},
{i=92,p=91,k="L",n="Icon",imgT=0.45,img="R38",cx=27.4,cy=27.4,w=37,h=37},
{i=93,p=91,k="F",n="Outline",cx=27,cy=27,w=51.3,h=51.3,stroke={255,255,255,0.88,1.35,"O"},corner=11.25},
{i=94,p=67,k="F",n="Outline",cx=180,cy=88,w=356.4,h=172.4,stroke={255,255,255,0.88,1.8,"O"},corner=19.8},
{i=95,p=67,k="T",n="Number",cx=20.2,cy=21.2,w=32.4,h=27,ts=27,t="3",tstroke={10,7,18,0,2.61},tshadow={0,1.8,10,7,18,0}},
{i=96,p=1,k="B",n="Edit3Btn",cx=454,cy=468,w=140,h=60,grad={rot=90,keys={{0,42,34,70,0.05},{1,21,16,41,0.05}}},stroke={10,7,18,0,3,"O"},corner=18,shadows={{0,4,0,0,19,15,38,0,0}},clip=1},
{i=97,p=96,k="L",n="Shine",cx=70,cy=30,w=140,h=60,imgT=0.86,corner=18,img="R39"},
{i=98,p=96,k="F",n="Outline",cx=70,cy=30,w=136,h=56,stroke={201,193,242,0.15,2,"O"},corner=16},
{i=99,p=96,k="T",n="Title",cx=70.5,cy=30,w=72.9,h=34.7,ts=34.7,t="EDIT",tstroke={10,7,18,0,3.3},tshadow={0,2,10,7,18,0}},
{i=100,p=1,k="B",n="Loadout4Btn",cx=180,cy=658.2,w=360,h=176.4,grad={rot=90,keys={{0,42,34,70,0.05},{1,21,16,41,0.05}}},stroke={10,7,18,0,3.6,"O"},corner=21.6,shadows={{0,5.4,0,0,0,0,0,0.45,0}},clip=1},
{i=101,p=100,k="L",n="Halftone",cx=180,cy=88,w=360,h=176,imgT=0.93,corner=21.6,img="R40"},
{i=102,p=100,k="L",n="Splatter",cx=180,cy=88,w=360,h=176,imgT=0.96,corner=21.6,img="R41"},
{i=103,p=100,k="L",n="Shine",cx=180,cy=88,w=360,h=176,imgT=0.95,corner=21.6,img="R42"},
{i=104,p=100,k="F",n="Primary",cx=111.6,cy=55.8,w=151.2,h=86.4,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,2.7,"O"},corner=14.4},
{i=105,p=104,k="L",n="Shine",cx=75.5,cy=43,w=151,h=86,imgT=0.95,corner=14.4,img="R43"},
{i=106,p=104,k="L",n="Render",cx=75.6,cy=43.2,w=75.6,h=75.6,img="R44"},
{i=107,p=104,k="F",n="Outline",cx=75.5,cy=43,w=147.4,h=82.4,stroke={255,255,255,0.86,1.8,"O"},corner=12.6},
{i=108,p=100,k="F",n="Secondary",cx=271.8,cy=55.8,w=151.2,h=86.4,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,2.7,"O"},corner=14.4},
{i=109,p=108,k="L",n="Shine",cx=75.5,cy=43,w=151,h=86,imgT=0.95,corner=14.4,img="R45"},
{i=110,p=108,k="L",n="Render",cx=75.6,cy=43.2,w=75.6,h=75.6,img="R46"},
{i=111,p=108,k="F",n="Outline",cx=75.5,cy=43,w=147.4,h=82.4,stroke={255,255,255,0.86,1.8,"O"},corner=12.6},
{i=112,p=100,k="F",n="Ability1",cx=63,cy=136.8,w=54,h=54,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,2.7,"O"},corner=12.6,clip=1},
{i=113,p=112,k="L",n="Icon",cx=27,cy=27,w=41.4,h=41.4,img="R47"},
{i=114,p=112,k="F",n="Outline",cx=27,cy=27,w=51.3,h=51.3,stroke={255,255,255,0.88,1.35,"O"},corner=11.25},
{i=115,p=100,k="F",n="Ability2",cx=126,cy=136.8,w=54,h=54,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,2.7,"O"},corner=12.6,clip=1},
{i=116,p=115,k="L",n="Icon",cx=27,cy=27,w=41.4,h=41.4,img="R48"},
{i=117,p=115,k="F",n="Outline",cx=27,cy=27,w=51.3,h=51.3,stroke={255,255,255,0.88,1.35,"O"},corner=11.25},
{i=118,p=100,k="F",n="Ability3",cx=189,cy=136.8,w=54,h=54,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,2.7,"O"},corner=12.6,clip=1},
{i=119,p=118,k="L",n="Icon",cx=27,cy=27,w=41.4,h=41.4,img="R49"},
{i=120,p=118,k="F",n="Outline",cx=27,cy=27,w=51.3,h=51.3,stroke={255,255,255,0.88,1.35,"O"},corner=11.25},
{i=121,p=100,k="F",n="Passive1",cx=252,cy=136.8,w=54,h=54,grad={rot=90,keys={{0,13,10,24,0},{1,27,22,49,0}}},stroke={10,7,18,0,2.7,"O"},corner=12.6,clip=1},
{i=122,p=121,k="L",n="Icon",imgT=0.45,img="R50",cx=27.4,cy=27.4,w=37,h=37},
{i=123,p=121,k="F",n="Outline",cx=27,cy=27,w=51.3,h=51.3,stroke={255,255,255,0.88,1.35,"O"},corner=11.25},
{i=124,p=100,k="F",n="Passive2",cx=315,cy=136.8,w=54,h=54,grad={rot=90,keys={{0,13,10,24,0},{1,27,22,49,0}}},stroke={10,7,18,0,2.7,"O"},corner=12.6,clip=1},
{i=125,p=124,k="L",n="Icon",imgT=0.45,img="R51",cx=27.4,cy=27.4,w=37,h=37},
{i=126,p=124,k="F",n="Outline",cx=27,cy=27,w=51.3,h=51.3,stroke={255,255,255,0.88,1.35,"O"},corner=11.25},
{i=127,p=100,k="F",n="Outline",cx=180,cy=88,w=356.4,h=172.4,stroke={255,255,255,0.88,1.8,"O"},corner=19.8},
{i=128,p=100,k="T",n="Number",cx=20.7,cy=21.2,w=32.4,h=27,ts=27,t="4",tstroke={10,7,18,0,2.61},tshadow={0,1.8,10,7,18,0}},
{i=129,p=1,k="B",n="Edit4Btn",cx=454,cy=658,w=140,h=60,grad={rot=90,keys={{0,42,34,70,0.05},{1,21,16,41,0.05}}},stroke={10,7,18,0,3,"O"},corner=18,shadows={{0,4,0,0,19,15,38,0,0}},clip=1},
{i=130,p=129,k="L",n="Shine",cx=70,cy=30,w=140,h=60,imgT=0.86,corner=18,img="R52"},
{i=131,p=129,k="F",n="Outline",cx=70,cy=30,w=136,h=56,stroke={201,193,242,0.15,2,"O"},corner=16},
{i=132,p=129,k="T",n="Title",cx=70.5,cy=30,w=72.9,h=34.7,ts=34.7,t="EDIT",tstroke={10,7,18,0,3.3},tshadow={0,2,10,7,18,0}},
{i=133,p=1,k="F",n="PageNav",cx=393.5,cy=821,w=291,h=64},
{i=134,p=133,k="B",n="PrevBtn",cx=32,cy=32,w=64,h=64,grad={rot=90,keys={{0,42,34,70,0.05},{1,21,16,41,0.05}}},stroke={10,7,18,0,3,"O"},corner=18,shadows={{0,4,0,0,0,0,0,0.45,0}},clip=1},
{i=135,p=134,k="L",n="Shine",cx=32,cy=32,w=64,h=64,imgT=0.95,corner=18,img="R53"},
{i=136,p=134,k="L",n="Icon",img="R54",cx=32,cy=32,w=46,h=46},
{i=137,p=134,k="F",n="Outline",cx=32,cy=32,w=60,h=60,stroke={255,255,255,0.86,2,"O"},corner=16},
{i=138,p=133,k="T",n="Counter",cx=145.5,cy=32,w=138.6,h=34.7,ts=34.7,t="PAGE 1/2",tstroke={10,7,18,0,3.3},tshadow={0,2,10,7,18,0}},
{i=139,p=133,k="B",n="NextBtn",cx=259,cy=32,w=64,h=64,grad={rot=90,keys={{0,42,34,70,0.05},{1,21,16,41,0.05}}},stroke={10,7,18,0,3,"O"},corner=18,shadows={{0,4,0,0,0,0,0,0.45,0}},clip=1},
{i=140,p=139,k="L",n="Shine",cx=32,cy=32,w=64,h=64,imgT=0.95,corner=18,img="R55"},
{i=141,p=139,k="L",n="Icon",img="R56",cx=32,cy=32,w=46,h=46},
{i=142,p=139,k="F",n="Outline",cx=32,cy=32,w=60,h=60,stroke={255,255,255,0.86,2,"O"},corner=16},
{i=143,p=0,k="L",n="Render",cx=1032.7,cy=499.7,w=600,h=600,r=6,img="R57"},
{i=144,p=0,k="B",n="BackBtn",cx=183,cy=1012.5,w=300,h=83},
{i=145,p=144,k="L",n="Art",img="R58",cx=148.8,cy=40.3,w=314,h=99},
{i=146,p=144,k="T",n="Title",cx=149.7,cy=40.8,w=124.8,h=52,ts=52,t="BACK",tstroke={10,7,18,0,3.3},tshadow={0,2,10,7,18,0}},
{i=147,p=0,k="F",n="Header",cx=300.4,cy=98.3,w=484.7,h=167.4},
{i=148,p=147,k="L",n="Splat",img="R59",cx=222,cy=83.9,w=452,h=175},
{i=149,p=147,k="T",n="Title",cx=247.5,cy=80.9,w=496.9,h=104,r=6.6,ts=104,t="LOADOUTS",tstroke={10,7,18,0,7},tshadow={0,4,10,7,18,0}},
{i=150,p=0,k="F",n="Currency",cx=1725,cy=100,w=330,h=148},
{i=151,p=150,k="F",n="Gems",cx=163,cy=35,w=326,h=66},
{i=152,p=151,k="F",n="Bar",cx=193,cy=33,w=266,h=54,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,3,"O"},corner=27,shadows={{0,4,0,0,0,0,0,0.5,0}},clip=1},
{i=153,p=152,k="F",n="Outline",cx=133,cy=27,w=262,h=50,stroke={47,212,245,0.3,2,"O"},corner=25},
{i=154,p=151,k="T",n="Counter",cx=224.7,cy=33,w=205.4,h=34.7,ts=34.7,ax="L",t="21,966",tstroke={10,7,18,0,3.3},tshadow={0,2,10,7,18,0}},
{i=155,p=151,k="L",n="Icon",cx=85,cy=33,w=66,h=66,img="R60"},
{i=156,p=151,k="B",n="AddBtn",cx=23,cy=33,w=46,h=46,grad={rot=90,keys={{0,125,243,255,0},{0.45,47,212,245,0},{1,15,155,208,0}}},stroke={10,7,18,0,3,"O"},corner=12,shadows={{0,3,0,0,4,63,87,0,0}},clip=1},
{i=157,p=156,k="L",n="Shine",cx=23,cy=23,w=46,h=46,imgT=0.88,corner=12,img="R61"},
{i=158,p=156,k="L",n="Icon",img="R62",cx=23,cy=23,w=32,h=32},
{i=159,p=156,k="F",n="Outline",cx=23,cy=23,w=42,h=42,stroke={201,251,255,0.15,2,"O"},corner=10},
{i=160,p=150,k="F",n="Coins",cx=163,cy=113,w=326,h=66},
{i=161,p=160,k="F",n="Bar",cx=193,cy=33,w=266,h=54,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,3,"O"},corner=27,shadows={{0,4,0,0,0,0,0,0.5,0}},clip=1},
{i=162,p=161,k="F",n="Outline",cx=133,cy=27,w=262,h=50,stroke={255,210,58,0.3,2,"O"},corner=25},
{i=163,p=160,k="T",n="Counter",cx=224.7,cy=33,w=205.4,h=34.7,ts=34.7,ax="L",t="2,228,879",tstroke={10,7,18,0,3.3},tshadow={0,2,10,7,18,0}},
{i=164,p=160,k="L",n="Icon",cx=85,cy=33,w=66,h=66,img="R63"},
{i=165,p=160,k="B",n="AddBtn",cx=23,cy=33,w=46,h=46,grad={rot=90,keys={{0,255,232,119,0},{0.45,255,210,58,0},{1,240,165,22,0}}},stroke={10,7,18,0,3,"O"},corner=12,shadows={{0,3,0,0,106,66,0,0,0}},clip=1},
{i=166,p=165,k="L",n="Shine",cx=23,cy=23,w=46,h=46,imgT=0.88,corner=12,img="R64"},
{i=167,p=165,k="L",n="Icon",img="R65",cx=23,cy=23,w=32,h=32},
{i=168,p=165,k="F",n="Outline",cx=23,cy=23,w=42,h=42,stroke={255,246,196,0.15,2,"O"},corner=10},
{i=169,p=0,k="F",n="EmoteWheel",cx=1688,cy=852.5,w=334,h=321},
{i=170,p=169,k="L",n="Body",img="R66",cx=167,cy=161,w=342,h=330},
{i=171,p=169,k="L",n="Rim",img="R67",cx=167,cy=160.5,w=336,h=323},
{i=172,p=169,k="L",n="Droplet4",img="R68",cx=283.0,cy=307.0,w=28.0,h=28.0},
{i=173,p=169,k="L",n="Swirls",img="R69",cx=165.5,cy=151.5,w=321,h=287},
{i=174,p=169,k="F",n="Dial",cx=164,cy=164,w=248,h=248,grad={rot=90,keys={{0,42,34,70,0.07},{1,21,16,41,0.07}}},stroke={10,7,18,0,4,"O"},corner=124},
{i=175,p=169,k="B",n="Emote1Btn",cx=164,cy=78,w=76,h=76,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,3,"O"},corner=38,clip=1},
{i=176,p=175,k="L",n="Icon",img="R70",cx=38,cy=38,w=50,h=50},
{i=177,p=175,k="F",n="Outline",cx=38,cy=38,w=72,h=72,stroke={31,147,255,0.3,2,"O"},corner=36},
{i=178,p=169,k="B",n="Emote2Btn",cx=238.5,cy=121,w=76,h=76,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,3,"O"},corner=38,clip=1},
{i=179,p=178,k="L",n="Icon",img="R71",cx=38,cy=38,w=50,h=50},
{i=180,p=178,k="F",n="Outline",cx=38,cy=38,w=72,h=72,stroke={31,147,255,0.3,2,"O"},corner=36},
{i=181,p=169,k="B",n="Emote3Btn",cx=238.5,cy=207,w=76,h=76,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,3,"O"},corner=38,clip=1},
{i=182,p=181,k="L",n="Icon",img="R72",cx=38,cy=38,w=50,h=50},
{i=183,p=181,k="F",n="Outline",cx=38,cy=38,w=72,h=72,stroke={31,147,255,0.3,2,"O"},corner=36},
{i=184,p=169,k="B",n="Emote4Btn",cx=164,cy=250,w=76,h=76,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,3,"O"},corner=38,clip=1},
{i=185,p=184,k="L",n="Icon",img="R73",cx=38,cy=38,w=50,h=50},
{i=186,p=184,k="F",n="Outline",cx=38,cy=38,w=72,h=72,stroke={31,147,255,0.3,2,"O"},corner=36},
{i=187,p=169,k="B",n="Emote5Btn",cx=89.5,cy=207,w=76,h=76,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,3,"O"},corner=38,clip=1},
{i=188,p=187,k="L",n="Icon",img="R74",cx=38,cy=38,w=50,h=50},
{i=189,p=187,k="F",n="Outline",cx=38,cy=38,w=72,h=72,stroke={31,147,255,0.3,2,"O"},corner=36},
{i=190,p=169,k="B",n="Emote6Btn",cx=89.5,cy=121,w=76,h=76,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,3,"O"},corner=38,clip=1},
{i=191,p=190,k="L",n="Icon",img="R75",cx=38,cy=38,w=50,h=50},
{i=192,p=190,k="F",n="Outline",cx=38,cy=38,w=72,h=72,stroke={31,147,255,0.3,2,"O"},corner=36},
{i=193,p=169,k="F",n="Hub",cx=164,cy=164,w=66,h=66,grad={rot=90,keys={{0,86,200,255,0},{0.45,31,147,255,0},{1,20,80,212,0}}},stroke={10,7,18,0,3,"O"},corner=33},
{i=194,p=193,k="F",n="Keycap",cx=33,cy=33,w=40,h=40,grad={rot=90,keys={{0,255,255,255,0},{1,222,218,240,0}}},stroke={10,7,18,0,3,"O"},corner=9,shadows={{0,3,0,0,93,86,126,0,0}}},
{i=195,p=194,k="T",n="Key",cx=20,cy=20,w=18.8,h=25.4,ts=25.4,color={28,23,51,0},t="B"}
}
local ASSETS = {R1="rbxassetid://96928208588037",R2="rbxassetid://96481429001299",R3="rbxassetid://94437256873514",R4="rbxassetid://74514317611617",R5="rbxassetid://110755372228828",R6="rbxassetid://74514317611617",R7="rbxassetid://121834145085121",R8="rbxassetid://127521852294495",R9="rbxassetid://83263267069352",R10="rbxassetid://129879392038501",R11="rbxassetid://76821394316334",R12="rbxassetid://76821394316334",R13="rbxassetid://81214487162656",R14="rbxassetid://96928208588037",R15="rbxassetid://96481429001299",R16="rbxassetid://94437256873514",R17="rbxassetid://74514317611617",R18="rbxassetid://110755372228828",R19="rbxassetid://74514317611617",R20="rbxassetid://121834145085121",R21="rbxassetid://127521852294495",R22="rbxassetid://83263267069352",R23="rbxassetid://129879392038501",R24="rbxassetid://76821394316334",R25="rbxassetid://76821394316334",R26="rbxassetid://81214487162656",R27="rbxassetid://96481429001299",R28="rbxassetid://96928208588037",R29="rbxassetid://94437256873514",R30="rbxassetid://74514317611617",R31="rbxassetid://110755372228828",R32="rbxassetid://74514317611617",R33="rbxassetid://121834145085121",R34="rbxassetid://127521852294495",R35="rbxassetid://83263267069352",R36="rbxassetid://129879392038501",R37="rbxassetid://76821394316334",R38="rbxassetid://76821394316334",R39="rbxassetid://81214487162656",R40="rbxassetid://96928208588037",R41="rbxassetid://96481429001299",R42="rbxassetid://94437256873514",R43="rbxassetid://74514317611617",R44="rbxassetid://110755372228828",R45="rbxassetid://74514317611617",R46="rbxassetid://121834145085121",R47="rbxassetid://127521852294495",R48="rbxassetid://83263267069352",R49="rbxassetid://129879392038501",R50="rbxassetid://76821394316334",R51="rbxassetid://76821394316334",R52="rbxassetid://81214487162656",R53="rbxassetid://91238067733084",R54="rbxassetid://128989205224007",R55="rbxassetid://91238067733084",R56="rbxassetid://91117718176738",R57="rbxassetid://70863642010059",R58="rbxassetid://76101708790503",R59="rbxassetid://93485648754922",R60="rbxassetid://126468346242813",R61="rbxassetid://85806124350458",R62="rbxassetid://120820810367169",R63="rbxassetid://70980319228237",R64="rbxassetid://85806124350458",R65="rbxassetid://120820810367169",R66="rbxassetid://133598989880871",R67="rbxassetid://92124826859221",R68="rbxassetid://92180266361393",R69="rbxassetid://75061644522364",R70="rbxassetid://104800278979319",R71="rbxassetid://104800278979319",R72="rbxassetid://104800278979319",R73="rbxassetid://104800278979319",R74="rbxassetid://104800278979319",R75="rbxassetid://104800278979319"}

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
