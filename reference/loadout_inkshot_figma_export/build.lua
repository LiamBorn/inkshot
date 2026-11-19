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
local META = {Screen="WeaponsScreen_Import",Folder="Drafts",Center=true,Board=true,TextFrames=true,Insets="DeviceSafeInsets",Figma="938:147 InkShotLoadout · Build (from InkShotLoadout 880:601 / InkShotLoadoutSelect 880:602 / InkShotLoadoutLocked 921:2118)"}
local PLAN = {
{i=1,p=0,k="L",n="Bg",img="R1",cx=960,cy=540,w=1922,h=1082},
{i=2,p=0,k="T",n="Title",cx=959.5,cy=77.4,w=1100,h=86.6,ts=86.6,t="Ink Burst Rifle",tstroke={0,0,0,0,5},tshadow={0,4,0,0,0,0}},
{i=3,p=0,k="F",n="KillsPill",cx=960,cy=191,w=330,h=76},
{i=4,p=3,k="L",n="Plate",img="R2",cx=165,cy=38,w=332,h=78},
{i=5,p=3,k="T",n="Label",cx=112.7,cy=38,w=153.5,h=34.7,ts=34.7,ax="L",t="Total Kills:",tstroke={0,0,0,0,3},tshadow={0,4,0,0,0,0}},
{i=6,p=3,k="T",n="Count",cx=263.95,cy=38,w=140,h=34.7,ts=34.7,ax="L",t="1,243",tstroke={0,0,0,0,3},tshadow={0,4,0,0,0,0}},
{i=7,p=0,k="F",n="Currency",cx=1733.5,cy=134.5,w=255,h=155},
{i=8,p=7,k="T",n="CoinCounter",cx=139.8,cy=33,w=139.7,h=34.7,ts=34.7,ax="L",t="2,229,879",tstroke={10,7,18,0,3.3},tshadow={0,2,10,7,18,0}},
{i=9,p=7,k="L",n="CoinIcon",cx=33,cy=33,w=66,h=66,fill="8739534e:FILL",img="R3"},
{i=10,p=7,k="B",n="CoinAddBtn",cx=232,cy=28,w=46,h=46,grad={rot=90,keys={{0,255,232,119,0},{0.45,255,210,58,0},{1,240,165,22,0}}},stroke={10,7,18,0,3,"O"},corner=12,clip=1},
{i=11,p=10,k="L",n="Shine",cx=23,cy=23,w=46,h=46,imgT=0.88,corner=12,fill="3fc62a1d:SHEET",img="R4"},
{i=12,p=10,k="L",n="Icon",img="R5",cx=23,cy=23,w=32,h=32},
{i=13,p=10,k="F",n="Outline",cx=23,cy=23,w=42,h=42,stroke={255,246,196,0.15,2,"O"},corner=10},
{i=14,p=7,k="T",n="GemCounter",cx=137.5,cy=113,w=135,h=34.7,ts=34.7,ax="L",t="0",tstroke={10,7,18,0,3.3},tshadow={0,2,10,7,18,0}},
{i=15,p=7,k="L",n="GemIcon",cx=33,cy=122,w=66,h=66,fill="37618cf8:FILL",img="R6"},
{i=16,p=7,k="B",n="GemAddBtn",cx=232,cy=112,w=46,h=46,grad={rot=90,keys={{0,125,243,255,0},{0.45,47,212,245,0},{1,15,155,208,0}}},stroke={10,7,18,0,3,"O"},corner=12,clip=1},
{i=17,p=16,k="L",n="Shine",cx=23,cy=23,w=46,h=46,imgT=0.88,corner=12,fill="3fc62a1d:SHEET",img="R7"},
{i=18,p=16,k="L",n="Icon",img="R8",cx=23,cy=23,w=32,h=32},
{i=19,p=16,k="F",n="Outline",cx=23,cy=23,w=42,h=42,stroke={201,251,255,0.15,2,"O"},corner=10},
{i=20,p=0,k="F",n="WeaponCard",cx=182.9,cy=542.2,w=298.6,h=625.9},
{i=21,p=20,k="F",n="Panel",cx=149.3,cy=313,w=298.6,h=625.9,grad={rot=90,keys={{0,35,35,35,0},{1,13,13,13,0}}},stroke={0,0,0,0.25,3,"I"},corner=10,clip=1},
{i=22,p=21,k="L",n="Halftone",cx=223.6,cy=75,w=150,h=150,imgT=0.95,fill="8510448f:FILL",img="R9"},
{i=23,p=21,k="L",n="Halftone",cx=78.4,cy=547.8,w=150,h=150,r=180,imgT=0.95,fill="8510448f:FILL",img="R10"},
{i=24,p=20,k="F",n="Row1",cx=149.8,cy=316.8,w=270.7,h=40.3,grad={rot=90,keys={{0,71,71,71,0},{0.5,55,55,55,0},{1,42,42,42,0}}},stroke={83,83,83,0,2,"I"},corner=3,clip=1},
{i=25,p=24,k="T",n="Label",cx=106.9,cy=20.2,w=177.8,h=17.3,ts=17.3,ax="L",color={240,240,240,0},t="DAMAGE PER SECOND",tstroke={0,0,0,0.5,1.5},tshadow={0,1.5,0,0,0,0.55}},
{i=26,p=24,k="T",n="Value",cx=194,cy=20.2,w=130,h=17.3,ts=17.3,ax="R",t="340",tstroke={0,0,0,0.5,1.5},tshadow={0,1.5,0,0,0,0.55}},
{i=27,p=20,k="F",n="Row2",cx=149.8,cy=370.6,w=270.7,h=40.3,grad={rot=90,keys={{0,71,71,71,0},{0.5,55,55,55,0},{1,42,42,42,0}}},stroke={83,83,83,0,2,"I"},corner=3,clip=1},
{i=28,p=27,k="T",n="Label",cx=99,cy=20.5,w=161.9,h=17.3,ts=17.3,ax="L",color={240,240,240,0},t="DAMAGE",tstroke={0,0,0,0.5,1.5},tshadow={0,1.5,0,0,0,0.55}},
{i=29,p=27,k="T",n="Value",cx=194,cy=20.5,w=130,h=17.3,ts=17.3,ax="R",t="34",tstroke={0,0,0,0.5,1.5},tshadow={0,1.5,0,0,0,0.55}},
{i=30,p=20,k="F",n="Row3",cx=149.8,cy=424.3,w=270.7,h=40.3,grad={rot=90,keys={{0,71,71,71,0},{0.5,55,55,55,0},{1,42,42,42,0}}},stroke={83,83,83,0,2,"I"},corner=3,clip=1},
{i=31,p=30,k="T",n="Label",cx=99,cy=20.7,w=161.9,h=17.3,ts=17.3,ax="L",color={240,240,240,0},t="HEADSHOT DAMAGE",tstroke={0,0,0,0.5,1.5},tshadow={0,1.5,0,0,0,0.55}},
{i=32,p=30,k="T",n="Value",cx=194,cy=20.7,w=130,h=17.3,ts=17.3,ax="R",t="60",tstroke={0,0,0,0.5,1.5},tshadow={0,1.5,0,0,0,0.55}},
{i=33,p=20,k="F",n="Row4",cx=149.8,cy=479,w=270.7,h=40.3,grad={rot=90,keys={{0,71,71,71,0},{0.5,55,55,55,0},{1,42,42,42,0}}},stroke={83,83,83,0,2,"I"},corner=3,clip=1},
{i=34,p=33,k="T",n="Label",cx=99,cy=20,w=161.9,h=17.3,ts=17.3,ax="L",color={240,240,240,0},t="FIRE RATE",tstroke={0,0,0,0.5,1.5},tshadow={0,1.5,0,0,0,0.55}},
{i=35,p=33,k="T",n="Value",cx=193.95,cy=20,w=130,h=17.3,ts=17.3,ax="R",t="600 RPM",tstroke={0,0,0,0.5,1.5},tshadow={0,1.5,0,0,0,0.55}},
{i=36,p=20,k="F",n="Row5",cx=149.8,cy=532.8,w=270.7,h=40.3,grad={rot=90,keys={{0,71,71,71,0},{0.5,55,55,55,0},{1,42,42,42,0}}},stroke={83,83,83,0,2,"I"},corner=3,clip=1},
{i=37,p=36,k="T",n="Label",cx=99,cy=20.2,w=161.9,h=17.3,ts=17.3,ax="L",color={240,240,240,0},t="RANGE",tstroke={0,0,0,0.5,1.5},tshadow={0,1.5,0,0,0,0.55}},
{i=38,p=36,k="T",n="Value",cx=194.05,cy=20.2,w=130,h=17.3,ts=17.3,ax="R",t="64 STUDS",tstroke={0,0,0,0.5,1.5},tshadow={0,1.5,0,0,0,0.55}},
{i=39,p=20,k="F",n="Row6",cx=149.8,cy=586.6,w=270.7,h=40.3,grad={rot=90,keys={{0,71,71,71,0},{0.5,55,55,55,0},{1,42,42,42,0}}},stroke={83,83,83,0,2,"I"},corner=3,clip=1},
{i=40,p=39,k="T",n="Label",cx=99,cy=20.5,w=161.9,h=17.3,ts=17.3,ax="L",color={240,240,240,0},t="FIRE MODE",tstroke={0,0,0,0.5,1.5},tshadow={0,1.5,0,0,0,0.55}},
{i=41,p=39,k="T",n="Value",cx=194.05,cy=20.5,w=130,h=17.3,ts=17.3,ax="R",t="AUTO",tstroke={0,0,0,0.5,1.5},tshadow={0,1.5,0,0,0,0.55}},
{i=42,p=20,k="F",n="Picture",cx=148.9,cy=149.8,w=271,h=270},
{i=43,p=42,k="L",n="Face",img="R11",cx=135.5,cy=135.5,w=273,h=273},
{i=44,p=42,k="T",n="ItemName",cx=136,cy=240.2,w=262,h=34.7,ts=34.7,t="Ink Burst Rifle",tstroke={0,0,0,0,3},tshadow={0,3,0,0,0,0}},
{i=45,p=42,k="L",n="Icon",cx=135.7,cy=135,w=130,h=122.7,fill="6449d453:FILL",img="R12"},
{i=46,p=20,k="L",n="FaceCommon",v=0,img="R13",cx=148.9,cy=150.3,w=273,h=273},
{i=47,p=20,k="L",n="FaceUncommon",v=0,img="R14",cx=148.9,cy=150.3,w=273,h=273},
{i=48,p=20,k="L",n="FaceRare",v=0,img="R15",cx=148.9,cy=150.3,w=273,h=273},
{i=49,p=20,k="L",n="FaceLegendary",v=0,img="R16",cx=148.9,cy=150.3,w=273,h=273},
{i=50,p=0,k="L",n="Render",cx=959.5,cy=540,w=451,h=426,fill="6449d453:FILL",img="R17"},
{i=51,p=0,k="L",n="BigLock",v=0,tint={0,0,0},img="R18",cx=959.5,cy=540,w=152,h=152},
{i=52,p=0,k="F",n="Home",cx=960,cy=897.5,w=1228,h=283},
{i=53,p=52,k="F",n="Abilities",cx=614,cy=60,w=384,h=120},
{i=54,p=53,k="B",n="Ability2",cx=192,cy=60,w=120,h=120},
{i=55,p=54,k="L",n="Face",img="R19",cx=60,cy=60,w=122,h=122},
{i=56,p=54,k="T",n="ItemName",cx=59.5,cy=100,w=110,h=23.1,ts=23.1,t="SOON",tstroke={0,0,0,0,1.5},tshadow={0,1,10,7,18,0}},
{i=57,p=53,k="B",n="Ability3",cx=324,cy=60,w=120,h=120},
{i=58,p=57,k="L",n="Face",img="R20",cx=60,cy=60,w=122,h=122},
{i=59,p=57,k="T",n="ItemName",cx=59.5,cy=100,w=110,h=23.1,ts=23.1,t="SOON",tstroke={0,0,0,0,1.5},tshadow={0,1,10,7,18,0}},
{i=60,p=53,k="B",n="Ability1",cx=60,cy=60,w=120,h=120},
{i=61,p=60,k="L",n="Face",img="R21",cx=60,cy=60,w=122,h=122},
{i=62,p=60,k="T",n="ItemName",cx=60,cy=100,w=110,h=23.1,ts=23.1,t="Tidal Slam",tstroke={0,0,0,0,1.5},tshadow={0,1,10,7,18,0}},
{i=63,p=52,k="F",n="Cards",cx=614,cy=208,w=1228,h=150},
{i=64,p=63,k="B",n="PrimaryCard",cx=196,cy=75,w=392,h=150},
{i=65,p=64,k="L",n="Face",img="R22",cx=196,cy=75.5,w=394,h=153},
{i=66,p=64,k="T",n="SlotLabel",cx=55.4,cy=32.8,w=92,h=23.1,ts=23.1,t="PRIMARY",tstroke={0,0,0,0,2},tshadow={0,2,17,0,0,0}},
{i=67,p=64,k="T",n="ItemName",cx=254,cy=119.2,w=260,h=34.7,ts=34.7,ax="R",t="Ink AK",tstroke={0,0,0,0,3},tshadow={0,3,0,0,0,0}},
{i=68,p=64,k="L",n="Icon",cx=196.3,cy=75,w=116.5,h=110,fill="6449d453:FILL",img="R23"},
{i=69,p=63,k="B",n="SecondaryCard",cx=614,cy=75,w=392,h=150},
{i=70,p=69,k="L",n="Face",img="R24",cx=196,cy=75.5,w=394,h=153},
{i=71,p=69,k="T",n="SlotLabel",cx=71.4,cy=32.8,w=125.9,h=23.1,ts=23.1,t="SECONDARY",tstroke={0,0,0,0,2},tshadow={0,2,17,0,0,0}},
{i=72,p=69,k="T",n="ItemName",cx=254,cy=119.2,w=260,h=34.7,ts=34.7,ax="R",t="Ink Pistol",tstroke={0,0,0,0,3},tshadow={0,3,0,0,0,0}},
{i=73,p=69,k="L",n="Icon",cx=196.3,cy=75,w=116.5,h=110,fill="6449d453:FILL",img="R25"},
{i=74,p=63,k="B",n="UtilityCard",cx=1032,cy=75,w=392,h=150},
{i=75,p=74,k="L",n="Face",img="R26",cx=196,cy=75.5,w=394,h=153},
{i=76,p=74,k="T",n="SlotLabel",cx=52.4,cy=32.8,w=81.4,h=23.1,ts=23.1,t="UTILITY",tstroke={0,0,0,0,2},tshadow={0,2,17,0,0,0}},
{i=77,p=74,k="T",n="ItemName",cx=254,cy=119.2,w=260,h=34.7,ts=34.7,ax="R",t="Ink Grenade",tstroke={0,0,0,0,3},tshadow={0,3,0,0,0,0}},
{i=78,p=74,k="L",n="Icon",cx=196.3,cy=75,w=116.5,h=110,fill="6449d453:FILL",img="R27"},
{i=79,p=0,k="F",n="Select",v=0,cx=961.1,cy=907.3,w=1111.9,h=270.6},
{i=80,p=79,k="F",n="SearchBar",cx=557.9,cy=80.5,w=1108,h=41,grad={rot=90,keys={{0,29,29,29,0.25},{1,6,6,6,0.25}}},corner=6,clip=1},
{i=81,p=80,k="L",n="SearchIcon",imgT=0.15,tint={230,230,230},img="R28",cx=30,cy=20.1,w=26,h=26},
{i=82,p=80,k="T",n="Placeholder",cx=342.25,cy=21.2,w=600,h=27,ts=27,color={189,189,189,0},ax="L",t="Search...",tshadow={0,1,0,0,0,0.5}},
{i=83,p=79,k="F",n="List",cx=555.4,cy=190.5,w=1109,h=161},
{i=84,p=83,k="F",n="Panel",cx=554.5,cy=80.5,w=1109,h=161,grad={rot=90,keys={{0,35,35,35,0},{1,13,13,13,0}}},stroke={0,0,0,0.25,3,"I"},corner=10,clip=1},
{i=85,p=84,k="L",n="Halftone",cx=1031.1,cy=80.5,w=150,h=155,imgT=0.95,fill="8510448f:FILL",img="R29"},
{i=86,p=84,k="L",n="Halftone",cx=80.5,cy=80.5,w=155,h=155,r=180,imgT=0.95,fill="8510448f:FILL",img="R30"},
{i=87,p=83,k="B",n="TileCommon",cx=597.5,cy=80.5,w=115,h=115},
{i=88,p=87,k="L",n="Face",img="R31",cx=57.5,cy=57.5,w=117,h=117},
{i=89,p=87,k="T",n="ItemName",cx=57.5,cy=96,w=108,h=23.1,ts=23.1,t="Pistol",tstroke={0,0,0,0,1.5},tshadow={0,1,10,7,18,0}},
{i=90,p=83,k="B",n="TileRare",cx=470.5,cy=79.5,w=115,h=115},
{i=91,p=90,k="L",n="Face",img="R32",cx=57.5,cy=57.5,w=117,h=117},
{i=92,p=90,k="T",n="ItemName",cx=57.5,cy=96,w=108,h=23.1,ts=23.1,t="Shotgun",tstroke={0,0,0,0,1.5},tshadow={0,1,10,7,18,0}},
{i=93,p=90,k="F",n="Locked",cx=57.5,cy=57.5,w=115,h=115,bg={0,0,0,0.5},corner=5},
{i=94,p=90,k="L",n="Lock",tint={0,0,0},img="R33",cx=58,cy=57,w=52,h=52},
{i=95,p=90,k="T",n="Price",cx=58,cy=73,w=104,h=23.1,ts=23.1,t="2,000",tstroke={0,0,0,0,1.5},tshadow={0,1,10,7,18,0}},
{i=96,p=83,k="B",n="TileEpic",cx=343.5,cy=80.5,w=115,h=115},
{i=97,p=96,k="L",n="Face",img="R34",cx=57.5,cy=57.5,w=117,h=117},
{i=98,p=96,k="T",n="ItemName",cx=57.5,cy=96,w=108,h=23.1,ts=23.1,t="Sniper",tstroke={0,0,0,0,1.5},tshadow={0,1,10,7,18,0}},
{i=99,p=83,k="B",n="TileLegendary",cx=216.5,cy=80.5,w=115,h=115},
{i=100,p=99,k="L",n="Face",img="R35",cx=57.5,cy=57.5,w=117,h=117},
{i=101,p=99,k="T",n="ItemName",cx=57.5,cy=96,w=108,h=23.1,ts=23.1,t="RPG",tstroke={0,0,0,0,1.5},tshadow={0,1,10,7,18,0}},
{i=102,p=83,k="B",n="TileSelected",cx=89.5,cy=80.5,w=115,h=115},
{i=103,p=102,k="L",n="Face",img="R36",cx=57.5,cy=57.5,w=125,h=125},
{i=104,p=102,k="T",n="ItemName",cx=57.5,cy=96,w=108,h=23.1,ts=23.1,t="Ink AK",tstroke={0,0,0,0,1.5},tshadow={0,1,10,7,18,0}},
{i=105,p=83,k="B",n="TileUncommon",cx=724.5,cy=80.5,w=115,h=115},
{i=106,p=105,k="L",n="Face",img="R37",cx=57.5,cy=57.5,w=117,h=117},
{i=107,p=105,k="T",n="ItemName",cx=57.5,cy=96,w=108,h=23.1,ts=23.1,t="Burst Rifle",tstroke={0,0,0,0,1.5},tshadow={0,1,10,7,18,0}},
{i=108,p=79,k="F",n="Buttons",cx=554.4,cy=25,w=587,h=50},
{i=109,p=108,k="B",n="SkinsBtn",cx=499.5,cy=25,w=175,h=50},
{i=110,p=109,k="L",n="Face",img="R38",cx=87.5,cy=25,w=177,h=52},
{i=111,p=109,k="T",n="Label",cx=87.5,cy=24.8,w=160,h=23.1,ts=23.1,t="SKINS",tstroke={0,0,0,0,1.5},tshadow={0,1,10,7,18,0}},
{i=112,p=108,k="B",n="PreviewBtn",cx=293.5,cy=25,w=175,h=50},
{i=113,p=112,k="L",n="Face",img="R39",cx=87.5,cy=25,w=177,h=52},
{i=114,p=112,k="T",n="Label",cx=87.5,cy=24.8,w=160,h=23.1,ts=23.1,t="PREVIEW",tstroke={0,0,0,0,1.5},tshadow={0,1,10,7,18,0}},
{i=115,p=108,k="B",n="EquipBtn",cx=87.5,cy=25,w=175,h=50},
{i=116,p=115,k="L",n="Face",img="R40",cx=87.5,cy=25,w=177,h=52},
{i=117,p=115,k="T",n="Label",cx=87.5,cy=24.8,w=160,h=23.1,ts=23.1,t="EQUIP",tstroke={0,0,0,0,1.5},tshadow={0,1,10,7,18,0}},
{i=118,p=108,k="B",n="GreyBtn",v=0,cx=87.5,cy=25,w=175,h=50},
{i=119,p=118,k="L",n="Face",img="R41",cx=87.5,cy=25,w=177,h=52},
{i=120,p=118,k="T",n="Label",cx=87.5,cy=24.8,w=160,h=23.1,ts=23.1,t="EQUIPPED",tstroke={0,0,0,0,1.5},tshadow={0,1,10,7,18,0}},
{i=121,p=108,k="B",n="BuyBtn",v=0,cx=87.5,cy=25,w=175,h=50},
{i=122,p=121,k="L",n="Face",img="R42",cx=87.5,cy=25,w=185,h=60},
{i=123,p=121,k="T",n="Label",cx=121,cy=25,w=84,h=23.1,ts=23.1,ax="L",t="3,000",tstroke={0,0,0,0,1.5},tshadow={0,1,10,7,18,0}},
{i=124,p=121,k="L",n="Coin",cx=59.5,cy=25,w=27,h=27,fill="8739534e:FILL",img="R43"},
{i=125,p=0,k="B",n="BackBtn",cx=144.5,cy=1000,w=215,h=80,grad={rot=90,keys={{0,245,59,48,0},{1,162,14,10,0}}},corner=4,clip=1},
{i=126,p=125,k="T",n="Label",cx=107.5,cy=40.2,w=98.3,h=40.4,ts=40.4,t="BACK",tstroke={78,5,3,0.1,2},tshadow={0,2,0,0,0,0.55}},
{i=127,p=0,k="F",n="Version",cx=960.2,cy=1060.5,w=299,h=22},
{i=128,p=127,k="T",n="Text",cx=149.5,cy=10.9,w=320.9,h=20.8,ts=20.8,color={255,255,255,0.68},t="v12544 (BETA) • United States • 34ms"}
}
local ASSETS = {R1="rbxassetid://97442443077146",R2="rbxassetid://83885031830243",R3="rbxassetid://125777967907277",R4="rbxassetid://127876310720513",R5="rbxassetid://119963420303313",R6="rbxassetid://88923087115781",R7="rbxassetid://127876310720513",R8="rbxassetid://119963420303313",R9="rbxassetid://130177322443421",R10="rbxassetid://130177322443421",R11="rbxassetid://114349898499959",R12="rbxassetid://129633952336689",R13="rbxassetid://88114805151719",R14="rbxassetid://134677794224057",R15="rbxassetid://81077751459550",R16="rbxassetid://137532040665114",R17="rbxassetid://105755691260352",R18="rbxassetid://92112453403000",R19="rbxassetid://79796714761744",R20="rbxassetid://79796714761744",R21="rbxassetid://79796714761744",R22="rbxassetid://129175346525019",R23="rbxassetid://129633952336689",R24="rbxassetid://114301384658067",R25="rbxassetid://129633952336689",R26="rbxassetid://91342538749965",R27="rbxassetid://129633952336689",R28="rbxassetid://94987726375916",R29="rbxassetid://110027827879117",R30="rbxassetid://130177322443421",R31="rbxassetid://137824955400546",R32="rbxassetid://78889942607994",R33="rbxassetid://137086703189091",R34="rbxassetid://115519432213400",R35="rbxassetid://125349634424589",R36="rbxassetid://89778318938483",R37="rbxassetid://136561542318879",R38="rbxassetid://122329301553486",R39="rbxassetid://70966220954467",R40="rbxassetid://103779265412819",R41="rbxassetid://93933703031026",R42="rbxassetid://114147529265989",R43="rbxassetid://125777967907277"}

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
