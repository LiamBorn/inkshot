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
local META = {Screen="EquipScreen_Import",Folder="Drafts",Center=true,Board=true,TextFrames=true,Insets="DeviceSafeInsets",Figma="840:146 EquipScreen v2 · Import"}
local PLAN = {
{i=1,p=0,k="F",n="Header",cx=958,cy=215.5,w=696,h=75},
{i=2,p=1,k="F",n="Base",cx=348,cy=37.5,w=696,h=75,bg={0,0,0,0.15},corner=40},
{i=3,p=1,k="T",n="Label",cx=348,cy=37.5,w=660,h=75.1,ts=75.1,t="Map: Tidewater"},
{i=4,p=0,k="B",n="Slot1",cx=747,cy=344,w=128,h=128},
{i=5,p=4,k="L",n="Base",img="R1",cx=64.3,cy=64,w=126,h=130},
{i=6,p=4,k="L",n="Render",cx=64,cy=53,w=120,h=86,fill="0beff882:FIT",img="R2"},
{i=7,p=4,k="T",n="ItemName",cx=64,cy=112,w=120,h=20.8,ts=20.8,t="Burst Rifle",tstroke={0,0,0,0,3}},
{i=8,p=4,k="F",n="Badge",cx=16,cy=17,w=24,h=24},
{i=9,p=8,k="L",n="Bg",img="R3",cx=12,cy=12,w=30,h=30},
{i=10,p=8,k="T",n="Number",cx=14.2,cy=12.1,w=12.5,h=17.3,ts=17.3,ax="L",t="1"},
{i=11,p=0,k="B",n="Slot2",cx=889,cy=344,w=128,h=128},
{i=12,p=11,k="L",n="Base",img="R4",cx=64.3,cy=64,w=126,h=130},
{i=13,p=11,k="L",n="Render",cx=64,cy=53,w=120,h=86,fill="1af98644:FIT",img="R5"},
{i=14,p=11,k="T",n="ItemName",cx=64,cy=112,w=120,h=20.8,ts=20.8,t="Pistol",tstroke={0,0,0,0,3}},
{i=15,p=11,k="F",n="Badge",cx=16,cy=17,w=24,h=24},
{i=16,p=15,k="L",n="Bg",img="R6",cx=12,cy=12,w=30,h=30},
{i=17,p=15,k="T",n="Number",cx=14.2,cy=12.1,w=12.5,h=17.3,ts=17.3,ax="L",t="2"},
{i=18,p=0,k="B",n="Slot3",cx=1031,cy=344,w=128,h=128},
{i=19,p=18,k="L",n="Base",img="R7",cx=64.3,cy=64,w=126,h=130},
{i=20,p=18,k="L",n="Render",cx=64,cy=53,w=120,h=86,fill="31ce99b4:FIT",img="R8"},
{i=21,p=18,k="T",n="ItemName",cx=64,cy=112,w=120,h=20.8,ts=20.8,t="Grenade",tstroke={0,0,0,0,3}},
{i=22,p=18,k="F",n="Badge",cx=16,cy=17,w=24,h=24},
{i=23,p=22,k="L",n="Bg",img="R9",cx=12,cy=12,w=30,h=30},
{i=24,p=22,k="T",n="Number",cx=14.2,cy=12.1,w=12.5,h=17.3,ts=17.3,ax="L",t="3"},
{i=25,p=0,k="B",n="Slot4",cx=1173,cy=344,w=128,h=128},
{i=26,p=25,k="L",n="Base",img="R10",cx=64.3,cy=64,w=126,h=130},
{i=27,p=25,k="L",n="Render",cx=64,cy=53,w=120,h=86,fill="87909ad7:FIT",img="R11"},
{i=28,p=25,k="T",n="ItemName",cx=64,cy=112,w=120,h=20.8,ts=20.8,t="Tempest",tstroke={0,0,0,0,3}},
{i=29,p=25,k="F",n="Badge",cx=16,cy=17,w=24,h=24},
{i=30,p=29,k="L",n="Bg",img="R12",cx=12,cy=12,w=30,h=30},
{i=31,p=29,k="T",n="Number",cx=14.2,cy=12.1,w=12.5,h=17.3,ts=17.3,ax="L",t="4"},
{i=32,p=0,k="B",n="SaveBtn",cx=781,cy=629,w=330.3,h=71.8},
{i=33,p=32,k="F",n="Face",cx=165.1,cy=35.9,w=330.3,h=71.8},
{i=34,p=33,k="F",n="OuterLine",cx=165.1,cy=35.9,w=330.3,h=71.8,stroke={0,0,0,0,3.68,"O"},corner=6.44},
{i=35,p=33,k="L",n="Glow",img="R13",cx=165.3,cy=36.3,w=351,h=93},
{i=36,p=33,k="F",n="Main",cx=165.1,cy=35.9,w=330.3,h=71.8,grad={rot=90,keys={{0,133,255,124,0},{1,0,137,2,0}}},corner=6.44},
{i=37,p=33,k="L",n="InnerLine",blend="OVERLAY",img="R14",cx=165.5,cy=36,w=333,h=74},
{i=38,p=33,k="L",n="Shine",blend="OVERLAY",img="R15",cx=165.5,cy=36,w=333,h=74},
{i=39,p=32,k="T",n="Label",cx=165.3,cy=35.1,w=216,h=37.2,ts=37.2,t="Save Loadout",tstroke={0,0,0,0,2.76}},
{i=40,p=32,k="F",n="Target",cx=26.7,cy=35.9,w=27.6,h=27.6},
{i=41,p=40,k="F",n="Bg",cx=13.8,cy=13.8,w=27.6,h=27.6,bg={0,0,0,0},corner=2.76},
{i=42,p=40,k="T",n="Number",cx=13.8,cy=13.8,w=33.3,h=21.3,ts=21.3,t="2"},
{i=43,p=0,k="L",n="Outline",tint={255,255,255},img="R16",cx=747.3,cy=344,w=146,h=150},
{i=44,p=0,k="F",n="Tab",cx=747,cy=421,w=128,h=24},
{i=45,p=44,k="F",n="Bg",cx=64,cy=12,w=128,h=24,bg={0,0,0,0},stroke={255,255,255,0,2,"I"},corner=8},
{i=46,p=44,k="T",n="Label",cx=64,cy=12,w=118,h=17.3,ts=17.3,t="PRIMARY"},
{i=47,p=0,k="F",n="QuickLoadouts",cx=368,cy=509,w=374,h=572},
{i=48,p=47,k="B",n="Loadout1",cx=187,cy=64,w=374,h=128},
{i=49,p=48,k="L",n="Base",img="R17",cx=187,cy=64,w=376,h=130},
{i=50,p=48,k="F",n="Item1",cx=83,cy=71,w=80,h=94},
{i=51,p=50,k="L",n="Render",cx=40,cy=35,w=80,h=70,fill="5a6d6bd1:FIT",img="R18"},
{i=52,p=50,k="T",n="ItemName",cx=40,cy=84,w=78,h=16.2,ts=16.2,t="AK",tstroke={0,0,0,0,2.5}},
{i=53,p=48,k="F",n="Item2",cx=163,cy=71,w=80,h=94},
{i=54,p=53,k="L",n="Render",cx=40,cy=35,w=80,h=70,fill="1af98644:FIT",img="R19"},
{i=55,p=53,k="T",n="ItemName",cx=40,cy=84,w=78,h=16.2,ts=16.2,t="Pistol",tstroke={0,0,0,0,2.5}},
{i=56,p=48,k="F",n="Item3",cx=243,cy=71,w=80,h=94},
{i=57,p=56,k="L",n="Render",cx=40,cy=35,w=80,h=70,fill="31ce99b4:FIT",img="R20"},
{i=58,p=56,k="T",n="ItemName",cx=40,cy=84,w=78,h=16.2,ts=16.2,t="Grenade",tstroke={0,0,0,0,2.5}},
{i=59,p=48,k="F",n="Item4",cx=323,cy=71,w=80,h=94},
{i=60,p=59,k="L",n="Render",cx=40,cy=35,w=80,h=70,fill="e5436269:FIT",img="R21"},
{i=61,p=59,k="T",n="ItemName",cx=40,cy=84,w=78,h=16.2,ts=16.2,t="Tidal Slam",tstroke={0,0,0,0,2.5}},
{i=62,p=48,k="F",n="Badge",cx=28,cy=28,w=30,h=30},
{i=63,p=62,k="L",n="Bg",img="R22",cx=15,cy=15,w=36,h=36},
{i=64,p=62,k="T",n="Number",cx=17.2,cy=15,w=12.5,h=23.1,ts=23.1,ax="L",t="1"},
{i=65,p=48,k="F",n="Edited",v=0,cx=322,cy=23,w=76,h=22},
{i=66,p=65,k="F",n="Bg",cx=38,cy=11,w=76,h=22,bg={0,0,0,0},stroke={255,216,74,0,2,"I"},corner=6},
{i=67,p=65,k="T",n="Label",cx=38,cy=11,w=70,h=15,ts=15,color={255,216,74,0},t="EDITED"},
{i=68,p=48,k="T",n="Saved",v=0,cx=193.6,cy=52,w=400.4,h=60.1,r=-7,ts=60.1,color={126,255,96,0},t="SAVED!",tstroke={0,0,0,0,4}},
{i=69,p=47,k="B",n="Loadout2",cx=187,cy=212,w=374,h=128},
{i=70,p=69,k="L",n="Base",img="R23",cx=187,cy=64,w=376,h=130},
{i=71,p=69,k="F",n="Item1",cx=83,cy=71,w=80,h=94},
{i=72,p=71,k="L",n="Render",cx=40,cy=35,w=80,h=70,fill="0beff882:FIT",img="R24"},
{i=73,p=71,k="T",n="ItemName",cx=40,cy=84,w=78,h=16.2,ts=16.2,t="Burst Rifle",tstroke={0,0,0,0,2.5}},
{i=74,p=69,k="F",n="Item2",cx=163,cy=71,w=80,h=94},
{i=75,p=74,k="L",n="Render",cx=40,cy=35,w=80,h=70,fill="1af98644:FIT",img="R25"},
{i=76,p=74,k="T",n="ItemName",cx=40,cy=84,w=78,h=16.2,ts=16.2,t="Pistol",tstroke={0,0,0,0,2.5}},
{i=77,p=69,k="F",n="Item3",cx=243,cy=71,w=80,h=94},
{i=78,p=77,k="L",n="Render",cx=40,cy=35,w=80,h=70,fill="31ce99b4:FIT",img="R26"},
{i=79,p=77,k="T",n="ItemName",cx=40,cy=84,w=78,h=16.2,ts=16.2,t="Grenade",tstroke={0,0,0,0,2.5}},
{i=80,p=69,k="F",n="Item4",cx=323,cy=71,w=80,h=94},
{i=81,p=80,k="L",n="Render",cx=40,cy=35,w=80,h=70,fill="87909ad7:FIT",img="R27"},
{i=82,p=80,k="T",n="ItemName",cx=40,cy=84,w=78,h=16.2,ts=16.2,t="Tempest",tstroke={0,0,0,0,2.5}},
{i=83,p=69,k="F",n="Badge",cx=28,cy=28,w=30,h=30},
{i=84,p=83,k="L",n="Bg",img="R28",cx=15,cy=15,w=36,h=36},
{i=85,p=83,k="T",n="Number",cx=19.4,cy=15,w=16.7,h=23.1,ts=23.1,ax="L",t="2"},
{i=86,p=69,k="F",n="Edited",v=0,cx=322,cy=23,w=76,h=22},
{i=87,p=86,k="F",n="Bg",cx=38,cy=11,w=76,h=22,bg={0,0,0,0},stroke={255,216,74,0,2,"I"},corner=6},
{i=88,p=86,k="T",n="Label",cx=38,cy=11,w=70,h=15,ts=15,color={255,216,74,0},t="EDITED"},
{i=89,p=69,k="T",n="Saved",v=0,cx=193.6,cy=52,w=400.4,h=60.1,r=-7,ts=60.1,color={126,255,96,0},t="SAVED!",tstroke={0,0,0,0,4}},
{i=90,p=47,k="B",n="Loadout3",cx=187,cy=360,w=374,h=128},
{i=91,p=90,k="L",n="Base",img="R29",cx=187,cy=64,w=376,h=130},
{i=92,p=90,k="F",n="Item1",cx=83,cy=71,w=80,h=94},
{i=93,p=92,k="L",n="Render",cx=40,cy=35,w=80,h=70,fill="9b139852:FIT",img="R30"},
{i=94,p=92,k="T",n="ItemName",cx=40,cy=84,w=78,h=16.2,ts=16.2,t="Shotgun",tstroke={0,0,0,0,2.5}},
{i=95,p=90,k="F",n="Item2",cx=163,cy=71,w=80,h=94},
{i=96,p=95,k="L",n="Render",cx=40,cy=35,w=80,h=70,fill="1af98644:FIT",img="R31"},
{i=97,p=95,k="T",n="ItemName",cx=40,cy=84,w=78,h=16.2,ts=16.2,t="Pistol",tstroke={0,0,0,0,2.5}},
{i=98,p=90,k="F",n="Item3",cx=243,cy=71,w=80,h=94},
{i=99,p=98,k="L",n="Render",cx=40,cy=35,w=80,h=70,fill="e9e6b5f7:FIT",img="R32"},
{i=100,p=98,k="T",n="ItemName",cx=40,cy=84,w=78,h=16.2,ts=16.2,t="RPG",tstroke={0,0,0,0,2.5}},
{i=101,p=90,k="F",n="Item4",cx=323,cy=71,w=80,h=94},
{i=102,p=101,k="L",n="Render",cx=40,cy=35,w=80,h=70,fill="87909ad7:FIT",img="R33"},
{i=103,p=101,k="T",n="ItemName",cx=40,cy=84,w=78,h=16.2,ts=16.2,t="Tempest",tstroke={0,0,0,0,2.5}},
{i=104,p=90,k="F",n="Badge",cx=28,cy=28,w=30,h=30},
{i=105,p=104,k="L",n="Bg",img="R34",cx=15,cy=15,w=36,h=36},
{i=106,p=104,k="T",n="Number",cx=19.4,cy=15,w=16.7,h=23.1,ts=23.1,ax="L",t="3"},
{i=107,p=90,k="F",n="Edited",v=0,cx=322,cy=23,w=76,h=22},
{i=108,p=107,k="F",n="Bg",cx=38,cy=11,w=76,h=22,bg={0,0,0,0},stroke={255,216,74,0,2,"I"},corner=6},
{i=109,p=107,k="T",n="Label",cx=38,cy=11,w=70,h=15,ts=15,color={255,216,74,0},t="EDITED"},
{i=110,p=90,k="T",n="Saved",v=0,cx=193.6,cy=52,w=400.4,h=60.1,r=-7,ts=60.1,color={126,255,96,0},t="SAVED!",tstroke={0,0,0,0,4}},
{i=111,p=47,k="B",n="Loadout4",cx=187,cy=508,w=374,h=128},
{i=112,p=111,k="L",n="Base",img="R35",cx=187,cy=64,w=376,h=130},
{i=113,p=111,k="F",n="Item1",cx=83,cy=71,w=80,h=94},
{i=114,p=113,k="L",n="Render",cx=40,cy=35,w=80,h=70,fill="5a6d6bd1:FIT",img="R36"},
{i=115,p=113,k="T",n="ItemName",cx=40,cy=84,w=78,h=16.2,ts=16.2,t="AK",tstroke={0,0,0,0,2.5}},
{i=116,p=111,k="F",n="Item2",cx=163,cy=71,w=80,h=94},
{i=117,p=116,k="L",n="Render",cx=40,cy=35,w=80,h=70,fill="1af98644:FIT",img="R37"},
{i=118,p=116,k="T",n="ItemName",cx=40,cy=84,w=78,h=16.2,ts=16.2,t="Pistol",tstroke={0,0,0,0,2.5}},
{i=119,p=111,k="F",n="Item3",cx=243,cy=71,w=80,h=94},
{i=120,p=119,k="L",n="Render",cx=40,cy=35,w=80,h=70,fill="e9e6b5f7:FIT",img="R38"},
{i=121,p=119,k="T",n="ItemName",cx=40,cy=84,w=78,h=16.2,ts=16.2,t="RPG",tstroke={0,0,0,0,2.5}},
{i=122,p=111,k="F",n="Item4",cx=323,cy=71,w=80,h=94},
{i=123,p=122,k="L",n="Render",cx=40,cy=35,w=80,h=70,fill="e5436269:FIT",img="R39"},
{i=124,p=122,k="T",n="ItemName",cx=40,cy=84,w=78,h=16.2,ts=16.2,t="Tidal Slam",tstroke={0,0,0,0,2.5}},
{i=125,p=111,k="F",n="Badge",cx=28,cy=28,w=30,h=30},
{i=126,p=125,k="L",n="Bg",img="R40",cx=15,cy=15,w=36,h=36},
{i=127,p=125,k="T",n="Number",cx=19.4,cy=15,w=16.7,h=23.1,ts=23.1,ax="L",t="4"},
{i=128,p=111,k="F",n="Edited",v=0,cx=322,cy=23,w=76,h=22},
{i=129,p=128,k="F",n="Bg",cx=38,cy=11,w=76,h=22,bg={0,0,0,0},stroke={255,216,74,0,2,"I"},corner=6},
{i=130,p=128,k="T",n="Label",cx=38,cy=11,w=70,h=15,ts=15,color={255,216,74,0},t="EDITED"},
{i=131,p=111,k="T",n="Saved",v=0,cx=193.6,cy=52,w=400.4,h=60.1,r=-7,ts=60.1,color={126,255,96,0},t="SAVED!",tstroke={0,0,0,0,4}},
{i=132,p=47,k="L",n="CardRing",tint={255,255,255},img="R41",cx=187,cy=212,w=396,h=150},
{i=133,p=0,k="F",n="Choices",cx=960,cy=499,w=696,h=128},
{i=134,p=133,k="B",n="Tile2",cx=206,cy=64,w=128,h=128},
{i=135,p=134,k="L",n="Face",blend="OVERLAY",img="R42",cx=64,cy=64,w=130,h=130},
{i=136,p=134,k="F",n="Shade",cx=64,cy=101,w=126,h=52,grad={rot=90,keys={{0,0,0,0,1},{1,0,0,0,0.38}}},corner=9},
{i=137,p=134,k="F",n="Dim",v=0,cx=64,cy=64,w=126,h=126,bg={0,0,0,0.5},corner=18},
{i=138,p=134,k="L",n="Render",cx=64,cy=52,w=116,h=84,fill="5a6d6bd1:FIT",img="R43"},
{i=139,p=134,k="T",n="ItemName",cx=64,cy=113,w=120,h=22,ts=22,t="AK",tstroke={0,0,0,0,3}},
{i=140,p=134,k="L",n="Lock",v=0,cx=64,cy=48.5,w=40,h=49,fill="7d2ae67f:FIT",img="R44"},
{i=141,p=134,k="F",n="Price",v=0,cx=69.5,cy=112,w=85,h=26},
{i=142,p=141,k="L",n="Coin",cx=11,cy=13,w=22,h=22,fill="d0c33682:FIT",img="R45"},
{i=143,p=141,k="T",n="Amount",cx=58.8,cy=13,w=67.6,h=22,ts=22,ax="L",t="3,000",tstroke={0,0,0,0,3}},
{i=144,p=134,k="F",n="Ring",v=0,cx=64,cy=64,w=138,h=138,stroke={255,255,255,0,5,"I"},corner=24},
{i=145,p=134,k="L",n="Check",v=0,img="R46",cx=109,cy=19,w=34,h=34},
{i=146,p=133,k="B",n="Tile3",cx=348,cy=64,w=128,h=128},
{i=147,p=146,k="L",n="Face",blend="OVERLAY",img="R47",cx=64,cy=64,w=130,h=130},
{i=148,p=146,k="F",n="Shade",cx=64,cy=101,w=126,h=52,grad={rot=90,keys={{0,0,0,0,1},{1,0,0,0,0.38}}},corner=9},
{i=149,p=146,k="F",n="Dim",v=0,cx=64,cy=64,w=126,h=126,bg={0,0,0,0.5},corner=18},
{i=150,p=146,k="L",n="Render",cx=64,cy=52,w=116,h=84,fill="0beff882:FIT",img="R48"},
{i=151,p=146,k="T",n="ItemName",cx=64,cy=113,w=120,h=22,ts=22,t="Burst Rifle",tstroke={0,0,0,0,3}},
{i=152,p=146,k="L",n="Lock",v=0,cx=64,cy=48.5,w=40,h=49,fill="7d2ae67f:FIT",img="R49"},
{i=153,p=146,k="F",n="Price",v=0,cx=69.5,cy=112,w=85,h=26},
{i=154,p=153,k="L",n="Coin",cx=11,cy=13,w=22,h=22,fill="d0c33682:FIT",img="R50"},
{i=155,p=153,k="T",n="Amount",cx=58.8,cy=13,w=67.6,h=22,ts=22,ax="L",t="3,000",tstroke={0,0,0,0,3}},
{i=156,p=146,k="F",n="Ring",v=0,cx=64,cy=64,w=138,h=138,stroke={255,255,255,0,5,"I"},corner=24},
{i=157,p=146,k="L",n="Check",v=0,img="R51",cx=109,cy=19,w=34,h=34},
{i=158,p=133,k="B",n="Tile4",cx=490,cy=64,w=128,h=128},
{i=159,p=158,k="L",n="Face",blend="OVERLAY",img="R52",cx=64,cy=64,w=130,h=130},
{i=160,p=158,k="F",n="Shade",cx=64,cy=101,w=126,h=52,grad={rot=90,keys={{0,0,0,0,1},{1,0,0,0,0.38}}},corner=9},
{i=161,p=158,k="F",n="Dim",v=0,cx=64,cy=64,w=126,h=126,bg={0,0,0,0.5},corner=18},
{i=162,p=158,k="L",n="Render",cx=64,cy=52,w=116,h=84,fill="9b139852:FIT",img="R53"},
{i=163,p=158,k="T",n="ItemName",cx=64,cy=113,w=120,h=22,ts=22,t="Shotgun",tstroke={0,0,0,0,3}},
{i=164,p=158,k="L",n="Lock",v=0,cx=64,cy=48.5,w=40,h=49,fill="7d2ae67f:FIT",img="R54"},
{i=165,p=158,k="F",n="Price",v=0,cx=69.5,cy=112,w=85,h=26},
{i=166,p=165,k="L",n="Coin",cx=11,cy=13,w=22,h=22,fill="d0c33682:FIT",img="R55"},
{i=167,p=165,k="T",n="Amount",cx=58.8,cy=13,w=67.6,h=22,ts=22,ax="L",t="3,000",tstroke={0,0,0,0,3}},
{i=168,p=158,k="F",n="Ring",v=0,cx=64,cy=64,w=138,h=138,stroke={255,255,255,0,5,"I"},corner=24},
{i=169,p=158,k="L",n="Check",v=0,img="R56",cx=109,cy=19,w=34,h=34},
{i=170,p=133,k="B",n="Tile5",cx=632,cy=64,w=128,h=128},
{i=171,p=170,k="L",n="Face",blend="OVERLAY",img="R57",cx=64,cy=64,w=130,h=130},
{i=172,p=170,k="F",n="Shade",cx=64,cy=101,w=126,h=52,grad={rot=90,keys={{0,0,0,0,1},{1,0,0,0,0.38}}},corner=9},
{i=173,p=170,k="F",n="Dim",cx=64,cy=64,w=126,h=126,bg={0,0,0,0.5},corner=18},
{i=174,p=170,k="L",n="Render",cx=64,cy=52,w=116,h=84,imgT=0.55,fill="653f27d0:FIT",img="R58"},
{i=175,p=170,k="T",n="ItemName",v=0,cx=64,cy=113,w=120,h=22,ts=22,t="Sniper",tstroke={0,0,0,0,3}},
{i=176,p=170,k="L",n="Lock",cx=64,cy=48.5,w=40,h=49,fill="7d2ae67f:FIT",img="R59"},
{i=177,p=170,k="F",n="Price",cx=69.5,cy=112,w=85,h=26},
{i=178,p=177,k="L",n="Coin",cx=11,cy=13,w=22,h=22,fill="d0c33682:FIT",img="R60"},
{i=179,p=177,k="T",n="Amount",cx=58.8,cy=13,w=67.6,h=22,ts=22,ax="L",t="3,000",tstroke={0,0,0,0,3}},
{i=180,p=170,k="F",n="Ring",v=0,cx=64,cy=64,w=138,h=138,stroke={255,255,255,0,5,"I"},corner=24},
{i=181,p=170,k="L",n="Check",v=0,img="R61",cx=109,cy=19,w=34,h=34},
{i=182,p=133,k="B",n="Tile1",cx=64,cy=64,w=128,h=128},
{i=183,p=182,k="L",n="Face",blend="OVERLAY",img="R62",cx=64,cy=64,w=130,h=130},
{i=184,p=182,k="F",n="Shade",cx=64,cy=101,w=126,h=52,grad={rot=90,keys={{0,0,0,0,1},{1,0,0,0,0.38}}},corner=9},
{i=185,p=182,k="F",n="Dim",v=0,cx=64,cy=64,w=126,h=126,bg={0,0,0,0.5},corner=18},
{i=186,p=182,k="L",n="Render",cx=64,cy=49,w=116,h=62,fill="ea56ccc4:FIT",img="R63"},
{i=187,p=182,k="T",n="ItemName",cx=64,cy=113,w=120,h=22,ts=22,t="Random",tstroke={0,0,0,0,3}},
{i=188,p=182,k="L",n="Lock",v=0,cx=64,cy=48.5,w=40,h=49,fill="7d2ae67f:FIT",img="R64"},
{i=189,p=182,k="F",n="Price",v=0,cx=69.5,cy=112,w=85,h=26},
{i=190,p=189,k="L",n="Coin",cx=11,cy=13,w=22,h=22,fill="d0c33682:FIT",img="R65"},
{i=191,p=189,k="T",n="Amount",cx=58.8,cy=13,w=67.6,h=22,ts=22,ax="L",t="3,000",tstroke={0,0,0,0,3}},
{i=192,p=182,k="F",n="Ring",v=0,cx=64,cy=64,w=138,h=138,stroke={255,255,255,0,5,"I"},corner=24},
{i=193,p=182,k="L",n="Check",v=0,img="R66",cx=109,cy=19,w=34,h=34},
{i=194,p=0,k="F",n="Looks",v=0,cx=1706,cy=570,w=412,h=270},
{i=195,p=194,k="L",n="TierCommon",blend="OVERLAY",img="R67",cx=64,cy=64,w=130,h=130},
{i=196,p=194,k="L",n="TierUncommon",blend="OVERLAY",img="R68",cx=206,cy=64,w=130,h=130},
{i=197,p=194,k="L",n="TierRare",blend="OVERLAY",img="R69",cx=348,cy=64,w=130,h=130},
{i=198,p=194,k="L",n="TierEpic",blend="OVERLAY",img="R70",cx=64,cy=206,w=130,h=130},
{i=199,p=194,k="L",n="TierLegendary",blend="OVERLAY",img="R71",cx=206,cy=206,w=130,h=130},
{i=200,p=0,k="B",n="SpawnBtn",cx=1139,cy=629,w=330.3,h=71.8},
{i=201,p=200,k="F",n="Face",cx=165.1,cy=35.9,w=330.3,h=71.8},
{i=202,p=201,k="F",n="OuterLine",cx=165.1,cy=35.9,w=330.3,h=71.8,stroke={0,0,0,0,3.68,"O"},corner=6.44},
{i=203,p=201,k="L",n="Glow",img="R72",cx=165.3,cy=36.3,w=351,h=93},
{i=204,p=201,k="F",n="Main",cx=165.1,cy=35.9,w=330.3,h=71.8,grad={rot=90,keys={{0,255,216,124,0},{1,142,112,0,0}}},corner=6.44},
{i=205,p=201,k="L",n="InnerLine",blend="OVERLAY",img="R73",cx=165.5,cy=36,w=333,h=74},
{i=206,p=201,k="L",n="Shine",blend="OVERLAY",img="R74",cx=165.5,cy=36,w=333,h=74},
{i=207,p=200,k="T",n="Label",cx=165.8,cy=35.1,w=104.7,h=37.2,ts=37.2,t="Spawn",tstroke={0,0,0,0,2.76}},
{i=208,p=200,k="F",n="Keycap",cx=289.3,cy=35.9,w=34,h=34},
{i=209,p=208,k="F",n="Bg",cx=17,cy=17,w=34,h=34,grad={rot=90,keys={{0,255,255,255,0},{1,217,222,229,0}}},stroke={0,0,0,0,3,"O"},corner=8},
{i=210,p=208,k="T",n="Label",cx=17,cy=17,w=40,h=23.1,ts=23.1,color={15,18,28,0},t="F"},
{i=211,p=0,k="B",n="BackBtn",cx=290,cy=1000,w=220,h=64},
{i=212,p=211,k="F",n="Bg",cx=110,cy=32,w=220,h=64,bg={0,0,0,0.15},corner=32},
{i=213,p=211,k="F",n="KeyBg",cx=72,cy=32,w=100,h=28,bg={242,245,250,0},stroke={0,0,0,0,2,"O"},corner=7},
{i=214,p=211,k="T",n="Key",cx=72,cy=32,w=92,h=17.3,ts=17.3,color={15,18,28,0},t="Backspace"},
{i=215,p=211,k="T",n="Label",cx=172.4,cy=32,w=88.8,h=32.3,ts=32.3,ax="L",t="Back"},
{i=216,p=0,k="F",n="SkipTag",v=0,cx=889,cy=421,w=160,h=26},
{i=217,p=216,k="F",n="Bg",cx=80,cy=13,w=160,h=26,bg={0,0,0,0},stroke={255,255,255,0,2,"I"},corner=7},
{i=218,p=216,k="T",n="Label",cx=80,cy=13,w=150,h=17.3,ts=17.3,t="ONLY ONE OWNED"}
}
local ASSETS = {R1="rbxassetid://100027245206100",R2="rbxassetid://119553826119421",R3="rbxassetid://83764071146641",R4="rbxassetid://100027245206100",R5="rbxassetid://107728888193876",R6="rbxassetid://83764071146641",R7="rbxassetid://100027245206100",R8="rbxassetid://73651405275193",R9="rbxassetid://83764071146641",R10="rbxassetid://100027245206100",R11="rbxassetid://97393736037954",R12="rbxassetid://83764071146641",R13="rbxassetid://80677422074928",R14="rbxassetid://100139913505793",R15="rbxassetid://73497309866041",R16="rbxassetid://140231671440629",R17="rbxassetid://140389162947850",R18="rbxassetid://111065336247886",R19="rbxassetid://107787265805588",R20="rbxassetid://111038891178405",R21="rbxassetid://124187274230405",R22="rbxassetid://90036919044464",R23="rbxassetid://140389162947850",R24="rbxassetid://124722380147483",R25="rbxassetid://107787265805588",R26="rbxassetid://111038891178405",R27="rbxassetid://117359846651815",R28="rbxassetid://90036919044464",R29="rbxassetid://140389162947850",R30="rbxassetid://130211859010797",R31="rbxassetid://107787265805588",R32="rbxassetid://78019984292297",R33="rbxassetid://117359846651815",R34="rbxassetid://90036919044464",R35="rbxassetid://140389162947850",R36="rbxassetid://111065336247886",R37="rbxassetid://107787265805588",R38="rbxassetid://78019984292297",R39="rbxassetid://124187274230405",R40="rbxassetid://90036919044464",R41="rbxassetid://137136400026589",R42="rbxassetid://139564264648622",R43="rbxassetid://126234034390757",R44="rbxassetid://125345203976546",R45="rbxassetid://98454709120077",R46="rbxassetid://138729706067807",R47="rbxassetid://72879986889564",R48="rbxassetid://73895145184787",R49="rbxassetid://125345203976546",R50="rbxassetid://98454709120077",R51="rbxassetid://138729706067807",R52="rbxassetid://134711121427255",R53="rbxassetid://79095675558899",R54="rbxassetid://125345203976546",R55="rbxassetid://98454709120077",R56="rbxassetid://138729706067807",R57="rbxassetid://110620376315348",R58="rbxassetid://93123389535738",R59="rbxassetid://125345203976546",R60="rbxassetid://98454709120077",R61="rbxassetid://138729706067807",R62="rbxassetid://139564264648622",R63="rbxassetid://134007797322667",R64="rbxassetid://125345203976546",R65="rbxassetid://98454709120077",R66="rbxassetid://138729706067807",R67="rbxassetid://87706819010450",R68="rbxassetid://79256649585173",R69="rbxassetid://97726513480790",R70="rbxassetid://121006818489807",R71="rbxassetid://108038275279588",R72="rbxassetid://94709190656672",R73="rbxassetid://139910199749896",R74="rbxassetid://89441938182679"}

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
