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
local META = {Screen="EquipScreen_LoadoutSelectImport",Folder="Drafts",Center=true,Board=true,TextFrames=true,Insets="DeviceSafeInsets",Figma="1014:147 LoadoutSelect"}
local PLAN = {
{i=1,p=0,k="F",n="Header",cx=960,cy=138.5,w=696,h=75},
{i=2,p=1,k="F",n="Pill",cx=350,cy=37.5,w=690,h=75,bg={0,0,0,0.15},corner=40},
{i=3,p=1,k="T",n="Label",cx=350,cy=37.5,w=650,h=75.1,ts=75.1,t="Map: Test Map"},
{i=4,p=0,k="F",n="Heading",cx=961.5,cy=221.5,w=307,h=91},
{i=5,p=4,k="T",n="Weapons",cx=153.5,cy=45.5,w=329.4,h=86.6,ts=86.6,t="Weapons",tshadow={0,2,10,7,18,0.25}},
{i=6,p=4,k="T",n="Abilities",v=0,cx=154,cy=45.5,w=302.9,h=86.6,ts=86.6,t="Abilities",tshadow={0,2,10,7,18,0.25}},
{i=7,p=0,k="F",n="Slots",cx=964.5,cy=368.5,w=427,h=135},
{i=8,p=7,k="B",n="Slot3",cx=359.5,cy=67.5,w=135,h=135},
{i=9,p=8,k="L",n="Base",r=-90,img="R1",cx=67.5,cy=67.5,w=137,h=137},
{i=10,p=8,k="L",n="Render",cx=67.5,cy=67,w=128.5,h=129.6,fill="6449d453:FILL",img="R2"},
{i=11,p=8,k="F",n="Badge",cx=118.4,cy=20.9,w=13.5,h=29.5},
{i=12,p=11,k="T",n="Key",cx=6.8,cy=14.7,w=18.3,h=23.1,ts=23.1,t="3"},
{i=13,p=8,k="F",n="Names",cx=68.6,cy=113.4,w=117.7,h=19.4},
{i=14,p=13,k="F",n="Legendary",v=0,cx=57.8,cy=9.7,w=117.7,h=19.4},
{i=15,p=14,k="L",n="Bar",img="R3",cx=59,cy=13.7,w=150,h=40},
{i=16,p=14,k="T",n="Text",cx=58.9,cy=9.1,w=128.8,h=17.3,ts=17.3,grad={rot=0,keys={{0,255,234,0,0},{0.5,255,128,0,0},{1,255,234,0,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=17,p=13,k="F",n="Epic",v=0,cx=57.8,cy=7.6,w=117.7,h=19.4},
{i=18,p=17,k="L",n="Bar",img="R4",cx=59,cy=13.7,w=150,h=40},
{i=19,p=17,k="T",n="Text",cx=58.9,cy=9.1,w=128.8,h=17.3,ts=17.3,grad={rot=0,keys={{0,255,0,238,0},{0.5,153,0,255,0},{1,255,0,238,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=20,p=13,k="F",n="Rare",v=0,cx=58.9,cy=9.7,w=117.7,h=19.4},
{i=21,p=20,k="L",n="Bar",img="R5",cx=59,cy=13.7,w=150,h=40},
{i=22,p=20,k="T",n="Text",cx=58.9,cy=9.1,w=128.8,h=17.3,ts=17.3,grad={rot=0,keys={{0,110,255,243,0},{0.5,0,149,255,0},{1,110,255,243,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=23,p=13,k="F",n="Uncommon",v=0,cx=58.9,cy=9.7,w=117.7,h=19.4},
{i=24,p=23,k="L",n="Bar",img="R6",cx=59,cy=13.7,w=150,h=40},
{i=25,p=23,k="T",n="Text",cx=58.9,cy=9.1,w=128.8,h=17.3,ts=17.3,grad={rot=0,keys={{0,112,255,145,0},{0.5,0,188,44,0},{1,112,255,145,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=26,p=13,k="F",n="Common",cx=58.9,cy=9.7,w=117.7,h=19.4},
{i=27,p=26,k="L",n="Bar",img="R7",cx=59,cy=13.7,w=150,h=40},
{i=28,p=26,k="T",n="Text",cx=58.9,cy=9.1,w=128.8,h=17.3,ts=17.3,grad={rot=0,keys={{0,255,255,255,0},{0.5,156,156,156,0},{1,224,224,224,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=29,p=7,k="B",n="Slot2",cx=213.5,cy=67.5,w=135,h=135},
{i=30,p=29,k="L",n="Base",r=-90,img="R8",cx=67.5,cy=67.5,w=137,h=137},
{i=31,p=29,k="L",n="Render",cx=67.5,cy=67,w=128.5,h=129.6,fill="6449d453:FILL",img="R9"},
{i=32,p=29,k="F",n="Badge",cx=118.4,cy=20.9,w=13.5,h=29.5},
{i=33,p=32,k="T",n="Key",cx=6.8,cy=14.7,w=18.3,h=23.1,ts=23.1,t="2"},
{i=34,p=29,k="F",n="Names",cx=68.6,cy=113.4,w=117.7,h=19.4},
{i=35,p=34,k="F",n="Legendary",v=0,cx=57.8,cy=9.7,w=117.7,h=19.4},
{i=36,p=35,k="L",n="Bar",img="R10",cx=59,cy=13.7,w=150,h=40},
{i=37,p=35,k="T",n="Text",cx=58.9,cy=9.1,w=128.8,h=17.3,ts=17.3,grad={rot=0,keys={{0,255,234,0,0},{0.5,255,128,0,0},{1,255,234,0,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=38,p=34,k="F",n="Epic",v=0,cx=57.8,cy=7.6,w=117.7,h=19.4},
{i=39,p=38,k="L",n="Bar",img="R11",cx=59,cy=13.7,w=150,h=40},
{i=40,p=38,k="T",n="Text",cx=58.9,cy=9.1,w=128.8,h=17.3,ts=17.3,grad={rot=0,keys={{0,255,0,238,0},{0.5,153,0,255,0},{1,255,0,238,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=41,p=34,k="F",n="Rare",v=0,cx=58.9,cy=9.7,w=117.7,h=19.4},
{i=42,p=41,k="L",n="Bar",img="R12",cx=59,cy=13.7,w=150,h=40},
{i=43,p=41,k="T",n="Text",cx=58.9,cy=9.1,w=128.8,h=17.3,ts=17.3,grad={rot=0,keys={{0,110,255,243,0},{0.5,0,149,255,0},{1,110,255,243,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=44,p=34,k="F",n="Uncommon",v=0,cx=58.9,cy=9.7,w=117.7,h=19.4},
{i=45,p=44,k="L",n="Bar",img="R13",cx=59,cy=13.7,w=150,h=40},
{i=46,p=44,k="T",n="Text",cx=58.9,cy=9.1,w=128.8,h=17.3,ts=17.3,grad={rot=0,keys={{0,112,255,145,0},{0.5,0,188,44,0},{1,112,255,145,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=47,p=34,k="F",n="Common",cx=58.9,cy=9.7,w=117.7,h=19.4},
{i=48,p=47,k="L",n="Bar",img="R14",cx=59,cy=13.7,w=150,h=40},
{i=49,p=47,k="T",n="Text",cx=58.9,cy=9.1,w=128.8,h=17.3,ts=17.3,grad={rot=0,keys={{0,255,255,255,0},{0.5,156,156,156,0},{1,224,224,224,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=50,p=7,k="B",n="Slot1",cx=67.5,cy=67.5,w=135,h=135},
{i=51,p=50,k="L",n="Base",r=-90,img="R15",cx=67.5,cy=67.5,w=137,h=137},
{i=52,p=50,k="F",n="Stroke",cx=67.5,cy=67.5,w=135,h=135,stroke={255,255,255,0,6,"O"},corner=5},
{i=53,p=50,k="L",n="Render",cx=67.5,cy=67,w=128.5,h=129.6,fill="6449d453:FILL",img="R16"},
{i=54,p=50,k="F",n="Badge",cx=118.4,cy=20.9,w=13.5,h=29.5},
{i=55,p=54,k="T",n="Key",cx=6.8,cy=14.7,w=18.3,h=23.1,ts=23.1,t="1"},
{i=56,p=50,k="F",n="Names",cx=68.6,cy=113.4,w=117.7,h=19.4},
{i=57,p=56,k="F",n="Legendary",v=0,cx=57.8,cy=9.7,w=117.7,h=19.4},
{i=58,p=57,k="L",n="Bar",img="R17",cx=59,cy=13.7,w=150,h=40},
{i=59,p=57,k="T",n="Text",cx=58.9,cy=9.1,w=128.8,h=17.3,ts=17.3,grad={rot=0,keys={{0,255,234,0,0},{0.5,255,128,0,0},{1,255,234,0,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=60,p=56,k="F",n="Epic",v=0,cx=57.8,cy=7.6,w=117.7,h=19.4},
{i=61,p=60,k="L",n="Bar",img="R18",cx=59,cy=13.7,w=150,h=40},
{i=62,p=60,k="T",n="Text",cx=58.9,cy=9.1,w=128.8,h=17.3,ts=17.3,grad={rot=0,keys={{0,255,0,238,0},{0.5,153,0,255,0},{1,255,0,238,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=63,p=56,k="F",n="Rare",v=0,cx=58.9,cy=9.7,w=117.7,h=19.4},
{i=64,p=63,k="L",n="Bar",img="R19",cx=59,cy=13.7,w=150,h=40},
{i=65,p=63,k="T",n="Text",cx=58.9,cy=9.1,w=128.8,h=17.3,ts=17.3,grad={rot=0,keys={{0,110,255,243,0},{0.5,0,149,255,0},{1,110,255,243,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=66,p=56,k="F",n="Uncommon",v=0,cx=58.9,cy=9.7,w=117.7,h=19.4},
{i=67,p=66,k="L",n="Bar",img="R20",cx=59,cy=13.7,w=150,h=40},
{i=68,p=66,k="T",n="Text",cx=58.9,cy=9.1,w=128.8,h=17.3,ts=17.3,grad={rot=0,keys={{0,112,255,145,0},{0.5,0,188,44,0},{1,112,255,145,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=69,p=56,k="F",n="Common",cx=58.9,cy=9.7,w=117.7,h=19.4},
{i=70,p=69,k="L",n="Bar",img="R21",cx=59,cy=13.7,w=150,h=40},
{i=71,p=69,k="T",n="Text",cx=58.9,cy=9.1,w=128.8,h=17.3,ts=17.3,grad={rot=0,keys={{0,255,255,255,0},{0.5,156,156,156,0},{1,224,224,224,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=72,p=0,k="F",n="List",cx=960.5,cy=612.5,w=693,h=271},
{i=73,p=72,k="B",n="Tile3",cx=346.5,cy=62.5,w=125,h=125},
{i=74,p=73,k="L",n="Base",r=-90,img="R22",cx=62.5,cy=62.5,w=127,h=127},
{i=75,p=73,k="L",n="Render",cx=62.5,cy=62,w=119,h=120,fill="6449d453:FILL",img="R23"},
{i=76,p=73,k="F",n="Badge",cx=109.7,cy=19.3,w=12.5,h=27.3},
{i=77,p=76,k="T",n="Key",cx=6.3,cy=13.6,w=17.3,h=23.1,ts=23.1,t="3"},
{i=78,p=73,k="F",n="Names",cx=63.5,cy=105,w=109,h=18},
{i=79,p=78,k="F",n="Legendary",v=0,cx=53.5,cy=9,w=109,h=18},
{i=80,p=79,k="L",n="Bar",img="R24",cx=54.5,cy=12.5,w=141,h=39},
{i=81,p=79,k="T",n="Text",cx=54.5,cy=9.1,w=119.5,h=17.3,ts=17.3,grad={rot=0,keys={{0,255,234,0,0},{0.5,255,128,0,0},{1,255,234,0,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=82,p=78,k="F",n="Epic",v=0,cx=53.5,cy=7,w=109,h=18},
{i=83,p=82,k="L",n="Bar",img="R25",cx=54.5,cy=12.5,w=141,h=39},
{i=84,p=82,k="T",n="Text",cx=54.5,cy=9.1,w=119.5,h=17.3,ts=17.3,grad={rot=0,keys={{0,255,0,238,0},{0.5,153,0,255,0},{1,255,0,238,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=85,p=78,k="F",n="Rare",v=0,cx=54.5,cy=9,w=109,h=18},
{i=86,p=85,k="L",n="Bar",img="R26",cx=54.5,cy=12.5,w=141,h=39},
{i=87,p=85,k="T",n="Text",cx=54.5,cy=9.1,w=119.5,h=17.3,ts=17.3,grad={rot=0,keys={{0,110,255,243,0},{0.5,0,149,255,0},{1,110,255,243,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=88,p=78,k="F",n="Uncommon",v=0,cx=54.5,cy=9,w=109,h=18},
{i=89,p=88,k="L",n="Bar",img="R27",cx=54.5,cy=12.5,w=141,h=39},
{i=90,p=88,k="T",n="Text",cx=54.5,cy=9.1,w=119.5,h=17.3,ts=17.3,grad={rot=0,keys={{0,112,255,145,0},{0.5,0,188,44,0},{1,112,255,145,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=91,p=78,k="F",n="Common",cx=54.5,cy=9,w=109,h=18},
{i=92,p=91,k="L",n="Bar",img="R28",cx=54.5,cy=12.5,w=141,h=39},
{i=93,p=91,k="T",n="Text",cx=54.5,cy=9.1,w=119.5,h=17.3,ts=17.3,grad={rot=0,keys={{0,255,255,255,0},{0.5,156,156,156,0},{1,224,224,224,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=94,p=72,k="B",n="Tile8",cx=346.5,cy=208.5,w=125,h=125},
{i=95,p=94,k="L",n="Base",r=-90,img="R29",cx=62.5,cy=62.5,w=127,h=127},
{i=96,p=94,k="L",n="Render",cx=62.5,cy=62,w=119,h=120,fill="6449d453:FILL",img="R30"},
{i=97,p=94,k="F",n="Badge",cx=109.7,cy=19.3,w=12.5,h=27.3},
{i=98,p=97,k="T",n="Key",cx=6.3,cy=13.6,w=17.3,h=23.1,ts=23.1,t="3"},
{i=99,p=94,k="F",n="Names",cx=63.5,cy=105,w=109,h=18},
{i=100,p=99,k="F",n="Legendary",v=0,cx=53.5,cy=9,w=109,h=18},
{i=101,p=100,k="L",n="Bar",img="R31",cx=54.5,cy=12.5,w=141,h=39},
{i=102,p=100,k="T",n="Text",cx=54.5,cy=9.1,w=119.5,h=17.3,ts=17.3,grad={rot=0,keys={{0,255,234,0,0},{0.5,255,128,0,0},{1,255,234,0,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=103,p=99,k="F",n="Epic",v=0,cx=53.5,cy=7,w=109,h=18},
{i=104,p=103,k="L",n="Bar",img="R32",cx=54.5,cy=12.5,w=141,h=39},
{i=105,p=103,k="T",n="Text",cx=54.5,cy=9.1,w=119.5,h=17.3,ts=17.3,grad={rot=0,keys={{0,255,0,238,0},{0.5,153,0,255,0},{1,255,0,238,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=106,p=99,k="F",n="Rare",v=0,cx=54.5,cy=9,w=109,h=18},
{i=107,p=106,k="L",n="Bar",img="R33",cx=54.5,cy=12.5,w=141,h=39},
{i=108,p=106,k="T",n="Text",cx=54.5,cy=9.1,w=119.5,h=17.3,ts=17.3,grad={rot=0,keys={{0,110,255,243,0},{0.5,0,149,255,0},{1,110,255,243,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=109,p=99,k="F",n="Uncommon",v=0,cx=54.5,cy=9,w=109,h=18},
{i=110,p=109,k="L",n="Bar",img="R34",cx=54.5,cy=12.5,w=141,h=39},
{i=111,p=109,k="T",n="Text",cx=54.5,cy=9.1,w=119.5,h=17.3,ts=17.3,grad={rot=0,keys={{0,112,255,145,0},{0.5,0,188,44,0},{1,112,255,145,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=112,p=99,k="F",n="Common",cx=54.5,cy=9,w=109,h=18},
{i=113,p=112,k="L",n="Bar",img="R35",cx=54.5,cy=12.5,w=141,h=39},
{i=114,p=112,k="T",n="Text",cx=54.5,cy=9.1,w=119.5,h=17.3,ts=17.3,grad={rot=0,keys={{0,255,255,255,0},{0.5,156,156,156,0},{1,224,224,224,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=115,p=72,k="B",n="Tile4",cx=488.5,cy=62.5,w=125,h=125},
{i=116,p=115,k="L",n="Base",r=-90,img="R36",cx=62.5,cy=62.5,w=127,h=127},
{i=117,p=115,k="L",n="Render",cx=62.5,cy=62,w=119,h=120,fill="6449d453:FILL",img="R37"},
{i=118,p=115,k="F",n="Badge",cx=109.7,cy=19.3,w=12.5,h=27.3},
{i=119,p=118,k="T",n="Key",cx=6.3,cy=13.6,w=17.3,h=23.1,ts=23.1,t="4"},
{i=120,p=115,k="F",n="Names",cx=63.5,cy=105,w=109,h=18},
{i=121,p=120,k="F",n="Legendary",v=0,cx=53.5,cy=9,w=109,h=18},
{i=122,p=121,k="L",n="Bar",img="R38",cx=54.5,cy=12.5,w=141,h=39},
{i=123,p=121,k="T",n="Text",cx=54.5,cy=9.1,w=119.5,h=17.3,ts=17.3,grad={rot=0,keys={{0,255,234,0,0},{0.5,255,128,0,0},{1,255,234,0,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=124,p=120,k="F",n="Epic",v=0,cx=53.5,cy=7,w=109,h=18},
{i=125,p=124,k="L",n="Bar",img="R39",cx=54.5,cy=12.5,w=141,h=39},
{i=126,p=124,k="T",n="Text",cx=54.5,cy=9.1,w=119.5,h=17.3,ts=17.3,grad={rot=0,keys={{0,255,0,238,0},{0.5,153,0,255,0},{1,255,0,238,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=127,p=120,k="F",n="Rare",v=0,cx=54.5,cy=9,w=109,h=18},
{i=128,p=127,k="L",n="Bar",img="R40",cx=54.5,cy=12.5,w=141,h=39},
{i=129,p=127,k="T",n="Text",cx=54.5,cy=9.1,w=119.5,h=17.3,ts=17.3,grad={rot=0,keys={{0,110,255,243,0},{0.5,0,149,255,0},{1,110,255,243,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=130,p=120,k="F",n="Uncommon",v=0,cx=54.5,cy=9,w=109,h=18},
{i=131,p=130,k="L",n="Bar",img="R41",cx=54.5,cy=12.5,w=141,h=39},
{i=132,p=130,k="T",n="Text",cx=54.5,cy=9.1,w=119.5,h=17.3,ts=17.3,grad={rot=0,keys={{0,112,255,145,0},{0.5,0,188,44,0},{1,112,255,145,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=133,p=120,k="F",n="Common",cx=54.5,cy=9,w=109,h=18},
{i=134,p=133,k="L",n="Bar",img="R42",cx=54.5,cy=12.5,w=141,h=39},
{i=135,p=133,k="T",n="Text",cx=54.5,cy=9.1,w=119.5,h=17.3,ts=17.3,grad={rot=0,keys={{0,255,255,255,0},{0.5,156,156,156,0},{1,224,224,224,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=136,p=72,k="B",n="Tile9",cx=488.5,cy=208.5,w=125,h=125},
{i=137,p=136,k="L",n="Base",r=-90,img="R43",cx=62.5,cy=62.5,w=127,h=127},
{i=138,p=136,k="L",n="Render",cx=62.5,cy=62,w=119,h=120,fill="6449d453:FILL",img="R44"},
{i=139,p=136,k="F",n="Badge",cx=109.7,cy=19.3,w=12.5,h=27.3},
{i=140,p=139,k="T",n="Key",cx=6.3,cy=13.6,w=17.3,h=23.1,ts=23.1,t="4"},
{i=141,p=136,k="F",n="Names",cx=63.5,cy=105,w=109,h=18},
{i=142,p=141,k="F",n="Legendary",v=0,cx=53.5,cy=9,w=109,h=18},
{i=143,p=142,k="L",n="Bar",img="R45",cx=54.5,cy=12.5,w=141,h=39},
{i=144,p=142,k="T",n="Text",cx=54.5,cy=9.1,w=119.5,h=17.3,ts=17.3,grad={rot=0,keys={{0,255,234,0,0},{0.5,255,128,0,0},{1,255,234,0,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=145,p=141,k="F",n="Epic",v=0,cx=53.5,cy=7,w=109,h=18},
{i=146,p=145,k="L",n="Bar",img="R46",cx=54.5,cy=12.5,w=141,h=39},
{i=147,p=145,k="T",n="Text",cx=54.5,cy=9.1,w=119.5,h=17.3,ts=17.3,grad={rot=0,keys={{0,255,0,238,0},{0.5,153,0,255,0},{1,255,0,238,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=148,p=141,k="F",n="Rare",v=0,cx=54.5,cy=9,w=109,h=18},
{i=149,p=148,k="L",n="Bar",img="R47",cx=54.5,cy=12.5,w=141,h=39},
{i=150,p=148,k="T",n="Text",cx=54.5,cy=9.1,w=119.5,h=17.3,ts=17.3,grad={rot=0,keys={{0,110,255,243,0},{0.5,0,149,255,0},{1,110,255,243,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=151,p=141,k="F",n="Uncommon",v=0,cx=54.5,cy=9,w=109,h=18},
{i=152,p=151,k="L",n="Bar",img="R48",cx=54.5,cy=12.5,w=141,h=39},
{i=153,p=151,k="T",n="Text",cx=54.5,cy=9.1,w=119.5,h=17.3,ts=17.3,grad={rot=0,keys={{0,112,255,145,0},{0.5,0,188,44,0},{1,112,255,145,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=154,p=141,k="F",n="Common",cx=54.5,cy=9,w=109,h=18},
{i=155,p=154,k="L",n="Bar",img="R49",cx=54.5,cy=12.5,w=141,h=39},
{i=156,p=154,k="T",n="Text",cx=54.5,cy=9.1,w=119.5,h=17.3,ts=17.3,grad={rot=0,keys={{0,255,255,255,0},{0.5,156,156,156,0},{1,224,224,224,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=157,p=72,k="B",n="Tile5",cx=630.5,cy=62.5,w=125,h=125},
{i=158,p=157,k="L",n="Base",r=-90,img="R50",cx=62.5,cy=62.5,w=127,h=127},
{i=159,p=157,k="L",n="Render",cx=62.5,cy=62,w=119,h=120,fill="6449d453:FILL",img="R51"},
{i=160,p=157,k="F",n="Badge",cx=109.7,cy=19.3,w=12.5,h=27.3},
{i=161,p=160,k="T",n="Key",cx=6.3,cy=13.6,w=17.3,h=23.1,ts=23.1,t="5"},
{i=162,p=157,k="F",n="Names",cx=63.5,cy=105,w=109,h=18},
{i=163,p=162,k="F",n="Legendary",v=0,cx=53.5,cy=9,w=109,h=18},
{i=164,p=163,k="L",n="Bar",img="R52",cx=54.5,cy=12.5,w=141,h=39},
{i=165,p=163,k="T",n="Text",cx=54.5,cy=9.1,w=119.5,h=17.3,ts=17.3,grad={rot=0,keys={{0,255,234,0,0},{0.5,255,128,0,0},{1,255,234,0,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=166,p=162,k="F",n="Epic",v=0,cx=53.5,cy=7,w=109,h=18},
{i=167,p=166,k="L",n="Bar",img="R53",cx=54.5,cy=12.5,w=141,h=39},
{i=168,p=166,k="T",n="Text",cx=54.5,cy=9.1,w=119.5,h=17.3,ts=17.3,grad={rot=0,keys={{0,255,0,238,0},{0.5,153,0,255,0},{1,255,0,238,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=169,p=162,k="F",n="Rare",v=0,cx=54.5,cy=9,w=109,h=18},
{i=170,p=169,k="L",n="Bar",img="R54",cx=54.5,cy=12.5,w=141,h=39},
{i=171,p=169,k="T",n="Text",cx=54.5,cy=9.1,w=119.5,h=17.3,ts=17.3,grad={rot=0,keys={{0,110,255,243,0},{0.5,0,149,255,0},{1,110,255,243,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=172,p=162,k="F",n="Uncommon",v=0,cx=54.5,cy=9,w=109,h=18},
{i=173,p=172,k="L",n="Bar",img="R55",cx=54.5,cy=12.5,w=141,h=39},
{i=174,p=172,k="T",n="Text",cx=54.5,cy=9.1,w=119.5,h=17.3,ts=17.3,grad={rot=0,keys={{0,112,255,145,0},{0.5,0,188,44,0},{1,112,255,145,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=175,p=162,k="F",n="Common",cx=54.5,cy=9,w=109,h=18},
{i=176,p=175,k="L",n="Bar",img="R56",cx=54.5,cy=12.5,w=141,h=39},
{i=177,p=175,k="T",n="Text",cx=54.5,cy=9.1,w=119.5,h=17.3,ts=17.3,grad={rot=0,keys={{0,255,255,255,0},{0.5,156,156,156,0},{1,224,224,224,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=178,p=72,k="B",n="Tile10",cx=630.5,cy=208.5,w=125,h=125},
{i=179,p=178,k="L",n="Base",r=-90,img="R57",cx=62.5,cy=62.5,w=127,h=127},
{i=180,p=178,k="L",n="Render",cx=62.5,cy=62,w=119,h=120,fill="6449d453:FILL",img="R58"},
{i=181,p=178,k="F",n="Badge",cx=109.7,cy=19.3,w=12.5,h=27.3},
{i=182,p=181,k="T",n="Key",cx=6.3,cy=13.6,w=17.3,h=23.1,ts=23.1,t="5"},
{i=183,p=178,k="F",n="Names",cx=63.5,cy=105,w=109,h=18},
{i=184,p=183,k="F",n="Legendary",v=0,cx=53.5,cy=9,w=109,h=18},
{i=185,p=184,k="L",n="Bar",img="R59",cx=54.5,cy=12.5,w=141,h=39},
{i=186,p=184,k="T",n="Text",cx=54.5,cy=9.1,w=119.5,h=17.3,ts=17.3,grad={rot=0,keys={{0,255,234,0,0},{0.5,255,128,0,0},{1,255,234,0,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=187,p=183,k="F",n="Epic",v=0,cx=53.5,cy=7,w=109,h=18},
{i=188,p=187,k="L",n="Bar",img="R60",cx=54.5,cy=12.5,w=141,h=39},
{i=189,p=187,k="T",n="Text",cx=54.5,cy=9.1,w=119.5,h=17.3,ts=17.3,grad={rot=0,keys={{0,255,0,238,0},{0.5,153,0,255,0},{1,255,0,238,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=190,p=183,k="F",n="Rare",v=0,cx=54.5,cy=9,w=109,h=18},
{i=191,p=190,k="L",n="Bar",img="R61",cx=54.5,cy=12.5,w=141,h=39},
{i=192,p=190,k="T",n="Text",cx=54.5,cy=9.1,w=119.5,h=17.3,ts=17.3,grad={rot=0,keys={{0,110,255,243,0},{0.5,0,149,255,0},{1,110,255,243,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=193,p=183,k="F",n="Uncommon",v=0,cx=54.5,cy=9,w=109,h=18},
{i=194,p=193,k="L",n="Bar",img="R62",cx=54.5,cy=12.5,w=141,h=39},
{i=195,p=193,k="T",n="Text",cx=54.5,cy=9.1,w=119.5,h=17.3,ts=17.3,grad={rot=0,keys={{0,112,255,145,0},{0.5,0,188,44,0},{1,112,255,145,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=196,p=183,k="F",n="Common",cx=54.5,cy=9,w=109,h=18},
{i=197,p=196,k="L",n="Bar",img="R63",cx=54.5,cy=12.5,w=141,h=39},
{i=198,p=196,k="T",n="Text",cx=54.5,cy=9.1,w=119.5,h=17.3,ts=17.3,grad={rot=0,keys={{0,255,255,255,0},{0.5,156,156,156,0},{1,224,224,224,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=199,p=72,k="B",n="Tile2",cx=204.5,cy=62.5,w=125,h=125},
{i=200,p=199,k="L",n="Base",r=-90,img="R64",cx=62.5,cy=62.5,w=127,h=127},
{i=201,p=199,k="L",n="Render",cx=62.5,cy=62,w=119,h=120,fill="6449d453:FILL",img="R65"},
{i=202,p=199,k="F",n="Badge",cx=109.7,cy=19.3,w=12.5,h=27.3},
{i=203,p=202,k="T",n="Key",cx=6.3,cy=13.6,w=17.3,h=23.1,ts=23.1,t="2"},
{i=204,p=199,k="F",n="Names",cx=63.5,cy=105,w=109,h=18},
{i=205,p=204,k="F",n="Legendary",v=0,cx=53.5,cy=9,w=109,h=18},
{i=206,p=205,k="L",n="Bar",img="R66",cx=54.5,cy=12.5,w=141,h=39},
{i=207,p=205,k="T",n="Text",cx=54.5,cy=9.1,w=119.5,h=17.3,ts=17.3,grad={rot=0,keys={{0,255,234,0,0},{0.5,255,128,0,0},{1,255,234,0,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=208,p=204,k="F",n="Epic",v=0,cx=53.5,cy=7,w=109,h=18},
{i=209,p=208,k="L",n="Bar",img="R67",cx=54.5,cy=12.5,w=141,h=39},
{i=210,p=208,k="T",n="Text",cx=54.5,cy=9.1,w=119.5,h=17.3,ts=17.3,grad={rot=0,keys={{0,255,0,238,0},{0.5,153,0,255,0},{1,255,0,238,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=211,p=204,k="F",n="Rare",v=0,cx=54.5,cy=9,w=109,h=18},
{i=212,p=211,k="L",n="Bar",img="R68",cx=54.5,cy=12.5,w=141,h=39},
{i=213,p=211,k="T",n="Text",cx=54.5,cy=9.1,w=119.5,h=17.3,ts=17.3,grad={rot=0,keys={{0,110,255,243,0},{0.5,0,149,255,0},{1,110,255,243,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=214,p=204,k="F",n="Uncommon",v=0,cx=54.5,cy=9,w=109,h=18},
{i=215,p=214,k="L",n="Bar",img="R69",cx=54.5,cy=12.5,w=141,h=39},
{i=216,p=214,k="T",n="Text",cx=54.5,cy=9.1,w=119.5,h=17.3,ts=17.3,grad={rot=0,keys={{0,112,255,145,0},{0.5,0,188,44,0},{1,112,255,145,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=217,p=204,k="F",n="Common",cx=54.5,cy=9,w=109,h=18},
{i=218,p=217,k="L",n="Bar",img="R70",cx=54.5,cy=12.5,w=141,h=39},
{i=219,p=217,k="T",n="Text",cx=54.5,cy=9.1,w=119.5,h=17.3,ts=17.3,grad={rot=0,keys={{0,255,255,255,0},{0.5,156,156,156,0},{1,224,224,224,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=220,p=72,k="B",n="Tile7",cx=204.5,cy=208.5,w=125,h=125},
{i=221,p=220,k="L",n="Base",r=-90,img="R71",cx=62.5,cy=62.5,w=127,h=127},
{i=222,p=220,k="L",n="Render",cx=62.5,cy=62,w=119,h=120,fill="6449d453:FILL",img="R72"},
{i=223,p=220,k="F",n="Badge",cx=109.7,cy=19.3,w=12.5,h=27.3},
{i=224,p=223,k="T",n="Key",cx=6.3,cy=13.6,w=17.3,h=23.1,ts=23.1,t="2"},
{i=225,p=220,k="F",n="Names",cx=63.5,cy=105,w=109,h=18},
{i=226,p=225,k="F",n="Legendary",v=0,cx=53.5,cy=9,w=109,h=18},
{i=227,p=226,k="L",n="Bar",img="R73",cx=54.5,cy=12.5,w=141,h=39},
{i=228,p=226,k="T",n="Text",cx=54.5,cy=9.1,w=119.5,h=17.3,ts=17.3,grad={rot=0,keys={{0,255,234,0,0},{0.5,255,128,0,0},{1,255,234,0,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=229,p=225,k="F",n="Epic",v=0,cx=53.5,cy=7,w=109,h=18},
{i=230,p=229,k="L",n="Bar",img="R74",cx=54.5,cy=12.5,w=141,h=39},
{i=231,p=229,k="T",n="Text",cx=54.5,cy=9.1,w=119.5,h=17.3,ts=17.3,grad={rot=0,keys={{0,255,0,238,0},{0.5,153,0,255,0},{1,255,0,238,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=232,p=225,k="F",n="Rare",v=0,cx=54.5,cy=9,w=109,h=18},
{i=233,p=232,k="L",n="Bar",img="R75",cx=54.5,cy=12.5,w=141,h=39},
{i=234,p=232,k="T",n="Text",cx=54.5,cy=9.1,w=119.5,h=17.3,ts=17.3,grad={rot=0,keys={{0,110,255,243,0},{0.5,0,149,255,0},{1,110,255,243,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=235,p=225,k="F",n="Uncommon",v=0,cx=54.5,cy=9,w=109,h=18},
{i=236,p=235,k="L",n="Bar",img="R76",cx=54.5,cy=12.5,w=141,h=39},
{i=237,p=235,k="T",n="Text",cx=54.5,cy=9.1,w=119.5,h=17.3,ts=17.3,grad={rot=0,keys={{0,112,255,145,0},{0.5,0,188,44,0},{1,112,255,145,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=238,p=225,k="F",n="Common",cx=54.5,cy=9,w=109,h=18},
{i=239,p=238,k="L",n="Bar",img="R77",cx=54.5,cy=12.5,w=141,h=39},
{i=240,p=238,k="T",n="Text",cx=54.5,cy=9.1,w=119.5,h=17.3,ts=17.3,grad={rot=0,keys={{0,255,255,255,0},{0.5,156,156,156,0},{1,224,224,224,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=241,p=72,k="B",n="Tile1",cx=62.5,cy=62.5,w=125,h=125},
{i=242,p=241,k="L",n="Base",r=-90,img="R78",cx=62.5,cy=62.5,w=127,h=127},
{i=243,p=241,k="L",n="Render",cx=62.5,cy=62,w=119,h=120,fill="6449d453:FILL",img="R79"},
{i=244,p=241,k="F",n="Badge",cx=109.7,cy=19.3,w=12.5,h=27.3},
{i=245,p=244,k="T",n="Key",cx=6.3,cy=13.6,w=17.3,h=23.1,ts=23.1,t="1"},
{i=246,p=241,k="F",n="Names",cx=63.5,cy=105,w=109,h=18},
{i=247,p=246,k="F",n="Legendary",v=0,cx=53.5,cy=9,w=109,h=18},
{i=248,p=247,k="L",n="Bar",img="R80",cx=54.5,cy=12.5,w=141,h=39},
{i=249,p=247,k="T",n="Text",cx=54.5,cy=9.1,w=119.5,h=17.3,ts=17.3,grad={rot=0,keys={{0,255,234,0,0},{0.5,255,128,0,0},{1,255,234,0,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=250,p=246,k="F",n="Epic",v=0,cx=53.5,cy=7,w=109,h=18},
{i=251,p=250,k="L",n="Bar",img="R81",cx=54.5,cy=12.5,w=141,h=39},
{i=252,p=250,k="T",n="Text",cx=54.5,cy=9.1,w=119.5,h=17.3,ts=17.3,grad={rot=0,keys={{0,255,0,238,0},{0.5,153,0,255,0},{1,255,0,238,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=253,p=246,k="F",n="Rare",v=0,cx=54.5,cy=9,w=109,h=18},
{i=254,p=253,k="L",n="Bar",img="R82",cx=54.5,cy=12.5,w=141,h=39},
{i=255,p=253,k="T",n="Text",cx=54.5,cy=9.1,w=119.5,h=17.3,ts=17.3,grad={rot=0,keys={{0,110,255,243,0},{0.5,0,149,255,0},{1,110,255,243,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=256,p=246,k="F",n="Uncommon",v=0,cx=54.5,cy=9,w=109,h=18},
{i=257,p=256,k="L",n="Bar",img="R83",cx=54.5,cy=12.5,w=141,h=39},
{i=258,p=256,k="T",n="Text",cx=54.5,cy=9.1,w=119.5,h=17.3,ts=17.3,grad={rot=0,keys={{0,112,255,145,0},{0.5,0,188,44,0},{1,112,255,145,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=259,p=246,k="F",n="Common",cx=54.5,cy=9,w=109,h=18},
{i=260,p=259,k="L",n="Bar",img="R84",cx=54.5,cy=12.5,w=141,h=39},
{i=261,p=259,k="T",n="Text",cx=54.5,cy=9.1,w=119.5,h=17.3,ts=17.3,grad={rot=0,keys={{0,255,255,255,0},{0.5,156,156,156,0},{1,224,224,224,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=262,p=72,k="B",n="Tile6",cx=62.5,cy=208.5,w=125,h=125},
{i=263,p=262,k="L",n="Base",r=-90,img="R85",cx=62.5,cy=62.5,w=127,h=127},
{i=264,p=262,k="L",n="Render",cx=62.5,cy=62,w=119,h=120,fill="6449d453:FILL",img="R86"},
{i=265,p=262,k="F",n="Badge",cx=109.7,cy=19.3,w=12.5,h=27.3},
{i=266,p=265,k="T",n="Key",cx=6.3,cy=13.6,w=17.3,h=23.1,ts=23.1,t="1"},
{i=267,p=262,k="F",n="Names",cx=63.5,cy=105,w=109,h=18},
{i=268,p=267,k="F",n="Legendary",v=0,cx=53.5,cy=9,w=109,h=18},
{i=269,p=268,k="L",n="Bar",img="R87",cx=54.5,cy=12.5,w=141,h=39},
{i=270,p=268,k="T",n="Text",cx=54.5,cy=9.1,w=119.5,h=17.3,ts=17.3,grad={rot=0,keys={{0,255,234,0,0},{0.5,255,128,0,0},{1,255,234,0,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=271,p=267,k="F",n="Epic",v=0,cx=53.5,cy=7,w=109,h=18},
{i=272,p=271,k="L",n="Bar",img="R88",cx=54.5,cy=12.5,w=141,h=39},
{i=273,p=271,k="T",n="Text",cx=54.5,cy=9.1,w=119.5,h=17.3,ts=17.3,grad={rot=0,keys={{0,255,0,238,0},{0.5,153,0,255,0},{1,255,0,238,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=274,p=267,k="F",n="Rare",v=0,cx=54.5,cy=9,w=109,h=18},
{i=275,p=274,k="L",n="Bar",img="R89",cx=54.5,cy=12.5,w=141,h=39},
{i=276,p=274,k="T",n="Text",cx=54.5,cy=9.1,w=119.5,h=17.3,ts=17.3,grad={rot=0,keys={{0,110,255,243,0},{0.5,0,149,255,0},{1,110,255,243,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=277,p=267,k="F",n="Uncommon",v=0,cx=54.5,cy=9,w=109,h=18},
{i=278,p=277,k="L",n="Bar",img="R90",cx=54.5,cy=12.5,w=141,h=39},
{i=279,p=277,k="T",n="Text",cx=54.5,cy=9.1,w=119.5,h=17.3,ts=17.3,grad={rot=0,keys={{0,112,255,145,0},{0.5,0,188,44,0},{1,112,255,145,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=280,p=267,k="F",n="Common",cx=54.5,cy=9,w=109,h=18},
{i=281,p=280,k="L",n="Bar",img="R91",cx=54.5,cy=12.5,w=141,h=39},
{i=282,p=280,k="T",n="Text",cx=54.5,cy=9.1,w=119.5,h=17.3,ts=17.3,grad={rot=0,keys={{0,255,255,255,0},{0.5,156,156,156,0},{1,224,224,224,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=283,p=0,k="B",n="SpawnBtn",cx=959.5,cy=842,w=275,h=100},
{i=284,p=283,k="F",n="Face",cx=137.5,cy=50,w=275,h=100,grad={rot=90,keys={{0,225,255,152,0},{0.5,175,255,0,0},{1,114,204,0,0}}},corner=19},
{i=285,p=283,k="T",n="Label",cx=137.5,cy=49.2,w=208.9,h=46.2,ts=46.2,t="SPAWN",tstroke={10,7,18,0,3.6},tshadow={0,2,10,7,18,0}}
}
local ASSETS = {R1="rbxassetid://101556616076991",R2="rbxassetid://102821673198330",R3="rbxassetid://92782960107244",R4="rbxassetid://92064458512999",R5="rbxassetid://104042968317783",R6="rbxassetid://109807198184598",R7="rbxassetid://79440068225802",R8="rbxassetid://101556616076991",R9="rbxassetid://102821673198330",R10="rbxassetid://92782960107244",R11="rbxassetid://92064458512999",R12="rbxassetid://104042968317783",R13="rbxassetid://109807198184598",R14="rbxassetid://79440068225802",R15="rbxassetid://101556616076991",R16="rbxassetid://102821673198330",R17="rbxassetid://92782960107244",R18="rbxassetid://92064458512999",R19="rbxassetid://104042968317783",R20="rbxassetid://109807198184598",R21="rbxassetid://79440068225802",R22="rbxassetid://106290654035907",R23="rbxassetid://102821673198330",R24="rbxassetid://78695564092221",R25="rbxassetid://106625467063551",R26="rbxassetid://96394362221560",R27="rbxassetid://90321981478905",R28="rbxassetid://72229715077699",R29="rbxassetid://106290654035907",R30="rbxassetid://102821673198330",R31="rbxassetid://78695564092221",R32="rbxassetid://106625467063551",R33="rbxassetid://96394362221560",R34="rbxassetid://90321981478905",R35="rbxassetid://72229715077699",R36="rbxassetid://106290654035907",R37="rbxassetid://102821673198330",R38="rbxassetid://78695564092221",R39="rbxassetid://106625467063551",R40="rbxassetid://96394362221560",R41="rbxassetid://90321981478905",R42="rbxassetid://72229715077699",R43="rbxassetid://106290654035907",R44="rbxassetid://102821673198330",R45="rbxassetid://78695564092221",R46="rbxassetid://106625467063551",R47="rbxassetid://96394362221560",R48="rbxassetid://90321981478905",R49="rbxassetid://72229715077699",R50="rbxassetid://106290654035907",R51="rbxassetid://102821673198330",R52="rbxassetid://78695564092221",R53="rbxassetid://106625467063551",R54="rbxassetid://96394362221560",R55="rbxassetid://120341472020408",R56="rbxassetid://72229715077699",R57="rbxassetid://106290654035907",R58="rbxassetid://102821673198330",R59="rbxassetid://78695564092221",R60="rbxassetid://106625467063551",R61="rbxassetid://96394362221560",R62="rbxassetid://120341472020408",R63="rbxassetid://72229715077699",R64="rbxassetid://106290654035907",R65="rbxassetid://102821673198330",R66="rbxassetid://78695564092221",R67="rbxassetid://106625467063551",R68="rbxassetid://96394362221560",R69="rbxassetid://90321981478905",R70="rbxassetid://72229715077699",R71="rbxassetid://106290654035907",R72="rbxassetid://102821673198330",R73="rbxassetid://78695564092221",R74="rbxassetid://106625467063551",R75="rbxassetid://96394362221560",R76="rbxassetid://90321981478905",R77="rbxassetid://72229715077699",R78="rbxassetid://106290654035907",R79="rbxassetid://102821673198330",R80="rbxassetid://78695564092221",R81="rbxassetid://106625467063551",R82="rbxassetid://96394362221560",R83="rbxassetid://90321981478905",R84="rbxassetid://72229715077699",R85="rbxassetid://106290654035907",R86="rbxassetid://102821673198330",R87="rbxassetid://78695564092221",R88="rbxassetid://106625467063551",R89="rbxassetid://96394362221560",R90="rbxassetid://90321981478905",R91="rbxassetid://72229715077699"}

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
