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
local META = {Screen="WeaponsScreen_Loadout",Folder="Drafts",Center=true,Board=true,TextFrames=true,Insets="DeviceSafeInsets",Figma="2214:919 Teleporting (WEAPONS)"}
local PLAN = {
{i=1,p=0,k="B",n="PreviewBtn",cx=962,cy=772,w=224,h=58},
{i=2,p=1,k="F",n="Pill",cx=112,cy=29,w=224,h=58,bg={255,255,255,0},corner=29,shadows={{0,4,0,0,0,0,0,0.65,0}}},
{i=3,p=1,k="L",n="Play",tint={5,5,12},img="R1",cx=47.5,cy=29,w=19,h=22},
{i=4,p=1,k="T",n="Label",cx=133.6,cy=31,w=131.2,h=30,font="LuckiestGuy",ts=30,ax="L",color={5,5,12,0},t="PREVIEW"},
{i=5,p=0,k="B",n="CloseBtn",cx=1837.4,cy=121.1,w=86.9,h=80.2},
{i=6,p=5,k="L",n="Rim",tint={246,28,81},img="R2",cx=43.5,cy=40.5,w=89,h=83},
{i=7,p=5,k="L",n="Plate",tint={192,19,64},img="R3",cx=43.6,cy=40.3,w=75,h=68},
{i=8,p=5,k="T",n="Glyph",cx=45.6,cy=47.3,w=33.7,h=47.3,font="LuckiestGuy",ts=47.3,ax="L",t="X"},
{i=9,p=0,k="F",n="Tabs",cx=230.3,cy=172.4,w=262.5,h=57.2},
{i=10,p=9,k="B",n="Tab1",cx=27.8,cy=28.6,w=55.7,h=57.2},
{i=11,p=10,k="F",n="Tab",cx=27.8,cy=25.9,w=55.7,h=51.8,bg={255,255,255,0},corner=5},
{i=12,p=10,k="T",n="Number",cx=30,cy=34.4,w=24.1,h=46.4,font="LuckiestGuy",ts=46.4,color={43,51,82,0},t="1",tshadow={2.4,2.4,140,152,184,0}},
{i=13,p=9,k="B",n="Tab2",cx=96.8,cy=28.4,w=55.7,h=56.7},
{i=14,p=13,k="F",n="Tab",cx=27.8,cy=27.4,w=55.7,h=54.7,bg={16,12,24,0},corner=5},
{i=15,p=13,k="T",n="Number",cx=31.8,cy=34.4,w=29.4,h=45.4,font="LuckiestGuy",ts=45.4,t="2",tshadow={2.4,2.4,90,90,106,0}},
{i=16,p=9,k="B",n="Tab3",cx=165.7,cy=27.9,w=55.7,h=55.9},
{i=17,p=16,k="F",n="Tab",cx=27.8,cy=27.4,w=55.7,h=54.7,bg={16,12,24,0},corner=5},
{i=18,p=16,k="T",n="Number",cx=30.2,cy=34.5,w=28.4,h=43.4,font="LuckiestGuy",ts=43.4,t="3",tshadow={2.4,2.4,90,90,106,0}},
{i=19,p=9,k="B",n="Tab4",cx=234.6,cy=28.2,w=55.7,h=56.3},
{i=20,p=19,k="F",n="Tab",cx=27.8,cy=27.4,w=55.7,h=54.7,bg={16,12,24,0},corner=5},
{i=21,p=19,k="T",n="Number",cx=31.4,cy=34,w=30.5,h=45.2,font="LuckiestGuy",ts=45.2,t="4",tshadow={2.4,2.4,90,90,106,0}},
{i=22,p=0,k="F",n="Slots",cx=226.5,cy=264.2,w=365,h=118},
{i=23,p=22,k="B",n="Slot1",cx=62,cy=59,w=124,h=118},
{i=24,p=23,k="L",n="Selected",img="R4",cx=62.3,cy=59.4,w=133,h=127},
{i=25,p=23,k="L",n="Tile",img="R5",cx=62.2,cy=59.6,w=120,h=115},
{i=26,p=23,k="F",n="Clip",cx=62,cy=50.3,w=130,h=111},
{i=27,p=26,k="L",n="Picture",cx=65,cy=55.5,w=130,h=111,fill="ef071c62:FIT",img="R6"},
{i=28,p=23,k="L",n="Strip",tint={255,255,255},img="R7",cx=62.2,cy=59.6,w=120,h=115},
{i=29,p=22,k="B",n="Slot2",cx=185.5,cy=62,w=111,h=112},
{i=30,p=29,k="F",n="Tile",cx=55.5,cy=56,w=111,h=112,grad={rot=90,keys={{0,252,252,252,0},{1,200,200,203,0}}}},
{i=31,p=29,k="F",n="Clip",cx=55.5,cy=49.8,w=111,h=100},
{i=32,p=31,k="L",n="Picture",cx=55.5,cy=50,w=111,h=100,fill="cd13c7fc:FIT",img="R8"},
{i=33,p=29,k="L",n="Strip",tint={255,255,255},img="R9",cx=55.5,cy=106.1,w=113,h=15},
{i=34,p=22,k="B",n="Slot3",cx=308.5,cy=62,w=113,h=112},
{i=35,p=34,k="F",n="Tile",cx=56.5,cy=56,w=113,h=112,grad={rot=90,keys={{0,252,252,252,0},{1,200,200,203,0}}}},
{i=36,p=34,k="F",n="Clip",cx=56.5,cy=49.8,w=113,h=100},
{i=37,p=36,k="L",n="Picture",cx=56.5,cy=50,w=113,h=100,fill="39b3edd3:FIT",img="R10"},
{i=38,p=34,k="L",n="Strip",tint={255,255,255},img="R11",cx=56.5,cy=106.1,w=115,h=15},
{i=39,p=0,k="F",n="List",cx=254.4,cy=638.6,w=420.8,h=607.2},
{i=40,p=39,k="F",n="Panel",cx=182.5,cy=303.7,w=365,h=607,bg={6,6,26,0.53}},
{i=41,p=39,k="L",n="Texture",img="R12",cx=182.5,cy=298,w=367,h=598},
{i=42,p=39,k="F",n="Divider",cx=182.5,cy=82,w=365,h=4},
{i=43,p=42,k="F",n="Dash1",cx=9.8,cy=2,w=19.6,h=4,bg={138,140,166,0.45}},
{i=44,p=42,k="F",n="Dash2",cx=52.7,cy=2,w=39.7,h=4,bg={138,140,166,0.45}},
{i=45,p=42,k="F",n="Dash3",cx=105.7,cy=2,w=39.7,h=4,bg={138,140,166,0.45}},
{i=46,p=42,k="F",n="Dash4",cx=158.7,cy=2,w=39.7,h=4,bg={138,140,166,0.45}},
{i=47,p=42,k="F",n="Dash5",cx=211.6,cy=2,w=39.7,h=4,bg={138,140,166,0.45}},
{i=48,p=42,k="F",n="Dash6",cx=264.6,cy=2,w=39.7,h=4,bg={138,140,166,0.45}},
{i=49,p=42,k="F",n="Dash7",cx=317.6,cy=2,w=39.7,h=4,bg={138,140,166,0.45}},
{i=50,p=42,k="F",n="Dash8",cx=357.9,cy=2,w=14.3,h=4,bg={138,140,166,0.45}},
{i=51,p=39,k="F",n="Header",cx=184.7,cy=41.5,w=320,h=44},
{i=52,p=51,k="T",n="Label",cx=160,cy=22,w=320,h=44,font="LuckiestGuy",ts=44,t="PRIMARY",tshadow={0,2,0,0,0,0.75}},
{i=53,p=39,k="F",n="Rows",cx=224.5,cy=293.6,w=392.6,h=402.7},
{i=54,p=53,k="B",n="Row1",cx=218.9,cy=61.4,w=347.5,h=122.9},
{i=55,p=54,k="L",n="Outline",img="R13",cx=170.9,cy=64.1,w=344,h=117},
{i=56,p=54,k="L",n="Card",img="R14",cx=170.1,cy=63.8,w=300,h=74},
{i=57,p=54,k="L",n="Picture",cx=59,cy=61.4,w=118.1,h=122.9,fill="ef071c62:FIT",img="R15"},
{i=58,p=54,k="T",n="Label",cx=181.3,cy=68.2,w=248,h=33.9,font="LuckiestGuy",ts=33.9,t="ASSAULT RIFLE",tstroke={141,142,153,0,3.2},tshadow={0,2,0,0,0,0.82}},
{i=59,p=54,k="L",n="Check",img="R16",cx=322.2,cy=31.7,w=76,h=72},
{i=60,p=53,k="B",n="Row2",cx=166,cy=165.6,w=332.1,h=74.9},
{i=61,p=60,k="F",n="Card",cx=157.7,cy=37.4,w=315.4,h=74.9},
{i=62,p=61,k="L",n="Fill",img="R17",cx=158,cy=37.5,w=318,h=77,grad={rot=90,keys={{0,47,143,80,0},{1,37,129,63,0}}}},
{i=63,p=61,k="L",n="Band",imgT=0.25,tint={0,0,0},img="R18",cx=269.7,cy=37.5,w=94,h=77},
{i=64,p=60,k="T",n="Label",cx=161,cy=42.4,w=236,h=33.8,font="LuckiestGuy",ts=33.8,color={168,169,179,0},t="BURST RIFLE",tstroke={76,77,90,0,3},tshadow={0,2,0,0,0,0.75}},
{i=65,p=60,k="L",n="Lock",img="R19",cx=304.6,cy=38.4,w=64,h=68},
{i=66,p=53,k="B",n="Row3",cx=166,cy=265.4,w=332.1,h=74.9},
{i=67,p=66,k="F",n="Card",cx=157.7,cy=37.4,w=315.4,h=74.9},
{i=68,p=67,k="L",n="Fill",img="R17",cx=158,cy=37.5,w=318,h=77,grad={rot=90,keys={{0,31,122,146,0},{1,26,107,134,0}}}},
{i=69,p=67,k="L",n="Band",imgT=0.25,tint={0,0,0},img="R21",cx=269.7,cy=37.5,w=94,h=77},
{i=70,p=66,k="T",n="Label",cx=160.6,cy=41.7,w=236,h=33.8,font="LuckiestGuy",ts=33.8,color={168,169,179,0},t="SHOTGUN",tstroke={76,77,90,0,3},tshadow={0,2,0,0,0,0.75}},
{i=71,p=66,k="L",n="Lock",img="R22",cx=304.6,cy=38.4,w=64,h=68},
{i=72,p=53,k="B",n="Row4",cx=166,cy=365.3,w=332.1,h=74.9},
{i=73,p=72,k="F",n="Card",cx=157.7,cy=37.4,w=315.4,h=74.9},
{i=74,p=73,k="L",n="Fill",img="R17",cx=158,cy=37.5,w=318,h=77,grad={rot=90,keys={{0,138,29,144,0},{1,119,26,134,0}}}},
{i=75,p=73,k="L",n="Band",imgT=0.25,tint={0,0,0},img="R24",cx=269.7,cy=37.5,w=94,h=77},
{i=76,p=72,k="L",n="Lock",img="R25",cx=304.6,cy=38.4,w=64,h=68},
{i=77,p=72,k="T",n="Label",cx=159.5,cy=42.5,w=236,h=33.8,font="LuckiestGuy",ts=33.8,color={168,169,179,0},t="SNIPER",tstroke={76,77,90,0,3},tshadow={0,2,0,0,0,0.75}},
{i=78,p=0,k="F",n="Info",cx=1679.9,cy=577.6,w=402.2,h=727.7},
{i=79,p=78,k="F",n="Back",cx=219.4,cy=430.1,w=365.8,h=595.2},
{i=80,p=79,k="F",n="Panel",cx=182.9,cy=297.6,w=365.8,h=595.2,bg={6,6,26,0.53}},
{i=81,p=79,k="L",n="Texture",img="R26",cx=183,cy=298,w=368,h=598},
{i=82,p=78,k="F",n="TitleCard",cx=201.1,cy=74.4,w=402.2,h=148.8},
{i=83,p=82,k="L",n="Card",img="R27",cx=201.5,cy=78.5,w=421,h=167},
{i=84,p=82,k="T",n="WeaponName",cx=215,cy=54.5,w=330,h=50.5,font="LuckiestGuy",ts=50.5,t="INK AK",tstroke={138,138,144,0,3.4},tshadow={0,3,0,0,0,0.8}},
{i=85,p=82,k="T",n="Description",cx=192.3,cy=108.6,w=340,h=47,font="LuckiestGuy",ts=17,ax="L",multi=1,color={126,126,130,0},t="Full-auto, no recoil: six body hits\nsplat. Outrange shotguns; stay out\nof sniper lanes."},
{i=86,p=82,k="B",n="FavoriteBtn",tint={138,138,144},img="R28",cx=379.3,cy=29.2,w=37,h=36},
{i=87,p=78,k="F",n="Mastery",cx=220.7,cy=255.6,w=343.4,h=201.1},
{i=88,p=87,k="L",n="Track",tint={14,23,69},img="R29",cx=172.2,cy=80.5,w=163,h=163},
{i=89,p=87,k="L",n="Arc",tint={37,188,250},img="R30",cx=172.2,cy=80.5,w=163,h=163},
{i=90,p=87,k="L",n="Tip",tint={255,255,255},img="R31",cx=140.1,cy=16.9,w=16,h=22},
{i=91,p=87,k="T",n="Tier",cx=176.1,cy=99.1,w=120,h=87.3,font="LuckiestGuy",ts=87.3,t="2"},
{i=92,p=87,k="T",n="KillsNow",cx=60,cy=183.7,w=120,h=34.4,font="LuckiestGuy",ts=34.4,ax="L",color={215,216,228,0},t="140"},
{i=93,p=87,k="T",n="KillsGoal",cx=283.36,cy=183.5,w=120,h=34.4,font="LuckiestGuy",ts=34.4,color={215,216,228,0},ax="R",t="150"},
{i=94,p=87,k="F",n="Divider",cx=170.6,cy=199.2,w=330.7,h=3.8},
{i=95,p=94,k="F",n="Dash1",cx=8.9,cy=1.9,w=17.8,h=3.8,bg={138,140,166,0.45}},
{i=96,p=94,k="F",n="Dash2",cx=47.8,cy=1.9,w=36,h=3.8,bg={138,140,166,0.45}},
{i=97,p=94,k="F",n="Dash3",cx=95.8,cy=1.9,w=36,h=3.8,bg={138,140,166,0.45}},
{i=98,p=94,k="F",n="Dash4",cx=143.8,cy=1.9,w=36,h=3.8,bg={138,140,166,0.45}},
{i=99,p=94,k="F",n="Dash5",cx=191.8,cy=1.9,w=36,h=3.8,bg={138,140,166,0.45}},
{i=100,p=94,k="F",n="Dash6",cx=239.8,cy=1.9,w=36,h=3.8,bg={138,140,166,0.45}},
{i=101,p=94,k="F",n="Dash7",cx=287.8,cy=1.9,w=36,h=3.8,bg={138,140,166,0.45}},
{i=102,p=94,k="F",n="Dash8",cx=324.2,cy=1.9,w=13,h=3.8,bg={138,140,166,0.45}},
{i=103,p=78,k="F",n="Stats",cx=220.9,cy=499.1,w=329.6,h=250},
{i=104,p=103,k="F",n="Stat1",cx=164.4,cy=21.2,w=328.7,h=42.4},
{i=105,p=104,k="T",n="Label",cx=110,cy=13.5,w=220,h=27,font="LuckiestGuy",ts=27,ax="L",color={163,165,174,0},t="DAMAGE"},
{i=106,p=104,k="T",n="Value",cx=248.66,cy=22,w=160,h=41.1,font="LuckiestGuy",ts=41.1,ax="R",t="34",tshadow={0,2,0,0,0,0.75}},
{i=107,p=103,k="F",n="Stat2",cx=164.8,cy=72.6,w=327.6,h=41},
{i=108,p=107,k="T",n="Label",cx=110,cy=14.4,w=220,h=27,font="LuckiestGuy",ts=27,ax="L",color={163,165,174,0},t="Ammo"},
{i=109,p=107,k="T",n="Value",cx=247.57,cy=20.6,w=160,h=41.1,font="LuckiestGuy",ts=41.1,ax="R",t="30",tshadow={0,2,0,0,0,0.75}},
{i=110,p=103,k="F",n="Stat3",cx=164.8,cy=124.3,w=329.5,h=41},
{i=111,p=110,k="T",n="Label",cx=110,cy=15.5,w=220,h=27,font="LuckiestGuy",ts=27,ax="L",color={163,165,174,0},t="Range"},
{i=112,p=110,k="T",n="Value",cx=249.48,cy=20.6,w=160,h=41.1,font="LuckiestGuy",ts=41.1,ax="R",t="64",tshadow={0,2,0,0,0,0.75}},
{i=113,p=103,k="F",n="Stat4",cx=164.8,cy=177.2,w=329.6,h=41},
{i=114,p=113,k="T",n="Label",cx=110,cy=14.2,w=220,h=27,font="LuckiestGuy",ts=27,ax="L",color={163,165,174,0},t="Fire Rate"},
{i=115,p=113,k="T",n="Value",cx=249.64,cy=20.6,w=160,h=41.1,font="LuckiestGuy",ts=41.1,ax="R",t="600",tshadow={0,2,0,0,0,0.75}},
{i=116,p=103,k="F",n="Stat5",cx=164.4,cy=229.5,w=328.8,h=41},
{i=117,p=116,k="T",n="Label",cx=109.95,cy=15.2,w=220,h=27,font="LuckiestGuy",ts=27,ax="L",color={163,165,174,0},t="Reload Time"},
{i=118,p=116,k="T",n="Value",cx=248.79,cy=20.6,w=160,h=41.1,font="LuckiestGuy",ts=41.1,ax="R",t="1.6s",tshadow={0,2,0,0,0,0.75}},
{i=119,p=78,k="B",n="ActionBtn",cx=220.3,cy=659.5,w=264,h=69.1},
{i=120,p=119,k="L",n="Border",img="R32",cx=132,cy=38,w=274,h=80},
{i=121,p=119,k="L",n="Face",img="R33",cx=131.8,cy=35.3,w=254,h=61},
{i=122,p=119,k="T",n="Label",cx=132.9,cy=33.7,w=224.5,h=51,ts=51,t="EQUIPPED",tstroke={90,91,102,0,3.4}},
{i=123,p=0,k="F",n="Status",cx=1685.5,cy=52,w=409,h=22},
{i=124,p=123,k="T",n="Region",cx=52.9,cy=9.2,w=105.8,h=16.3,font="LuckiestGuy",ts=16.3,ax="L",color={201,203,207,0.45},t="Los Angeles"},
{i=125,p=123,k="L",n="Pin",imgT=0.45,img="R34",cx=121.5,cy=9.5,w=17,h=23},
{i=126,p=123,k="T",n="Ping",cx=184.6,cy=11.6,w=61.2,h=21.1,font="LuckiestGuy",ts=21.1,ax="L",color={201,203,207,0.45},t="62ms"},
{i=127,p=123,k="T",n="FPS",cx=255.2,cy=11.6,w=71.8,h=21.1,font="LuckiestGuy",ts=21.1,ax="L",color={31,178,74,0.25},t="60 FPS"},
{i=128,p=123,k="T",n="Version",cx=359.3,cy=9.4,w=120.6,h=18.8,font="LuckiestGuy",ts=18.8,ax="L",color={201,203,207,0.45},t="Version 0.41"},
{i=129,p=0,k="F",n="Heading",cx=962.6,cy=131.9,w=593.3,h=79.9},
{i=130,p=129,k="T",n="Title",cx=307.8,cy=34.5,w=331.5,h=69,font="LuckiestGuy",ts=69,ax="L",t="WEAPONS",tshadow={3,4,42,12,26,0.15}},
{i=131,p=129,k="L",n="Underline",tint={255,255,255},img="R35",cx=297,cy=69.7,w=596,h=24},
{i=132,p=0,k="F",n="Bar",cx=963,cy=1020.8,w=390,h=97},
{i=133,p=132,k="L",n="Plate",img="R36",cx=195.1,cy=48.5,w=388,h=99},
{i=134,p=132,k="B",n="SkinsBtn",cx=89.7,cy=28.6,w=83.3,h=109.8},
{i=135,p=134,k="L",n="Icon",img="R37",cx=41.9,cy=36.7,w=93,h=72},
{i=136,p=134,k="F",n="Hole",cx=32.7,cy=2.7,w=5.4,h=5.4,bg={5,8,51,0},corner=-1},
{i=137,p=134,k="T",n="Label",cx=45.8,cy=95.8,w=83.5,h=28,font="LuckiestGuy",ts=28,t="SKINS",tstroke={5,5,12,0,3.4}},
{i=138,p=132,k="B",n="CharmsBtn",cx=194.5,cy=28.7,w=107,h=110},
{i=139,p=138,k="L",n="Icon",img="R38",cx=50.9,cy=36.7,w=93,h=72},
{i=140,p=138,k="F",n="Hole",cx=41.7,cy=2.7,w=5.4,h=5.4,bg={5,8,51,0},corner=-1},
{i=141,p=138,k="T",n="Label",cx=58.7,cy=96,w=117.4,h=28,font="LuckiestGuy",ts=28,t="Charms",tstroke={5,5,12,0,3.4}},
{i=142,p=132,k="B",n="WrapsBtn",cx=303,cy=28.7,w=102,h=110},
{i=143,p=142,k="L",n="Icon",img="R39",cx=41.9,cy=36.7,w=93,h=72},
{i=144,p=142,k="F",n="Hole",cx=32.7,cy=2.7,w=5.4,h=5.4,bg={5,8,51,0},corner=-1},
{i=145,p=142,k="T",n="Label",cx=60.8,cy=96,w=101.5,h=28,font="LuckiestGuy",ts=28,t="WRAPS",tstroke={5,5,12,0,3.4}}
}
local ASSETS = {R1="rbxassetid://135358394462748",R2="rbxassetid://72628703704830",R3="rbxassetid://83011487809027",R4="rbxassetid://106732413597639",R5="rbxassetid://102874898689666",R6="rbxassetid://116934434199958",R7="rbxassetid://134583686352327",R8="rbxassetid://117039304765483",R9="rbxassetid://136301220442268",R10="rbxassetid://95827475029342",R11="rbxassetid://109874053297976",R12="rbxassetid://105256237335457",R13="rbxassetid://87282341707669",R14="rbxassetid://73011759483728",R15="rbxassetid://132346767248592",R16="rbxassetid://91673437793727",R17="rbxassetid://111430836955762",R18="rbxassetid://91434274474267",R19="rbxassetid://140679438253456",R21="rbxassetid://91434274474267",R22="rbxassetid://140679438253456",R24="rbxassetid://91434274474267",R25="rbxassetid://140679438253456",R26="rbxassetid://119198054285597",R27="rbxassetid://105080805662133",R28="rbxassetid://134574457068660",R29="rbxassetid://82867674174534",R30="rbxassetid://140049518028998",R31="rbxassetid://132621275703305",R32="rbxassetid://94235382661259",R33="rbxassetid://74803685239209",R34="rbxassetid://103540318743368",R35="rbxassetid://83882449700328",R36="rbxassetid://87732768666255",R37="rbxassetid://130051767192393",R38="rbxassetid://130051767192393",R39="rbxassetid://130051767192393"}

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
	elseif key == "LuckiestGuy" then
		font = Font.fromEnum(Enum.Font.LuckiestGuy) -- same file as Figma's Luckiest Guy (TextSize = Figma size)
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
