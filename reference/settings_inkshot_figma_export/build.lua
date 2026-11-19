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
local META = {Screen="SettingsScreen_InkShot",Folder="Drafts",Center=true,Board=true,TextFrames=true,Insets="DeviceSafeInsets",Figma="939:146 InkShotSettings Build"}
local PLAN = {
{i=1,p=0,k="F",n="Tabs",cx=962.2,cy=189,w=1212.5,h=49.9},
{i=2,p=1,k="B",n="GeneralTabBtn",cx=140.2,cy=25,w=280.3,h=49.9,grad={rot=90,keys={{0,32,32,32,0},{1,5,5,5,0}}},stroke={0,0,0,0.15,1.5,"I"},corner=3,clip=1},
{i=3,p=2,k="F",n="Gloss",cx=140.2,cy=12.5,w=280.3,h=25,grad={rot=90,keys={{0,255,255,255,0.92},{1,255,255,255,1}}}},
{i=4,p=2,k="F",n="Icon",cx=90.9,cy=24.5,w=20.2,h=22.1},
{i=5,p=4,k="L",n="Art",img="R1",cx=10.5,cy=11.5,w=23,h=25},
{i=6,p=2,k="T",n="Label",cx=156.4,cy=24.3,w=150,h=22,ts=22,t="GENERAL",tstroke={0,0,0,0.5,1.5},tshadow={0,2,0,0,0,0.55}},
{i=7,p=1,k="B",n="CrosshairTabBtn",cx=453.1,cy=25,w=305.3,h=49.9,grad={rot=90,keys={{0,32,32,32,0},{1,5,5,5,0}}},stroke={0,0,0,0.15,1.5,"I"},corner=3,clip=1},
{i=8,p=7,k="F",n="Gloss",cx=152.6,cy=12.5,w=305.3,h=25,grad={rot=90,keys={{0,255,255,255,0.92},{1,255,255,255,1}}}},
{i=9,p=7,k="F",n="Icon",cx=90.4,cy=25,w=22.1,h=23},
{i=10,p=9,k="L",n="Art",img="R2",cx=11.3,cy=12.5,w=25,h=27},
{i=11,p=7,k="T",n="Label",cx=174.9,cy=24.3,w=150,h=22,ts=22,t="CROSSHAIR",tstroke={0,0,0,0.5,1.5},tshadow={0,2,0,0,0,0.55}},
{i=12,p=1,k="B",n="ControlsTabBtn",cx=773.8,cy=25,w=293.8,h=49.9,grad={rot=90,keys={{0,32,32,32,0},{1,5,5,5,0}}},stroke={0,0,0,0.15,1.5,"I"},corner=3,clip=1},
{i=13,p=12,k="F",n="Gloss",cx=146.9,cy=12.5,w=293.8,h=25,grad={rot=90,keys={{0,255,255,255,0.92},{1,255,255,255,1}}}},
{i=14,p=12,k="F",n="Icon",cx=90,cy=23.9,w=20.2,h=15.4},
{i=15,p=14,k="L",n="Art",img="R3",cx=10.5,cy=8.5,w=23,h=19},
{i=16,p=12,k="T",n="Label",cx=166.7,cy=24.3,w=150,h=22,ts=22,t="CONTROLS",tstroke={0,0,0,0.5,1.5},tshadow={0,2,0,0,0,0.55}},
{i=17,p=1,k="B",n="CreditsTabBtn",cx=1077.6,cy=25,w=269.8,h=49.9,grad={rot=90,keys={{0,32,32,32,0},{1,5,5,5,0}}},stroke={0,0,0,0.15,1.5,"I"},corner=3,clip=1},
{i=18,p=17,k="F",n="Gloss",cx=134.9,cy=12.5,w=269.8,h=25,grad={rot=90,keys={{0,255,255,255,0.92},{1,255,255,255,1}}}},
{i=19,p=17,k="F",n="Icon",cx=89.7,cy=23.4,w=19.2,h=23},
{i=20,p=19,k="L",n="Art",img="R4",cx=10,cy=12,w=22,h=26},
{i=21,p=17,k="T",n="Label",cx=153.5,cy=26.7,w=150,h=22,ts=22,t="CREDITS",tstroke={0,0,0,0.5,1.5},tshadow={0,2,0,0,0,0.55}},
{i=22,p=1,k="F",n="Underline",cx=140.2,cy=46,w=252.3,h=4,bg={255,255,255,0},corner=2},
{i=23,p=0,k="B",n="CloseBtn",cx=1622,cy=189,w=50,h=50,grad={rot=90,keys={{0,232,32,42,0},{0.55,181,16,26,0},{1,122,6,16,0}}},stroke={42,2,4,0.05,3,"I"},corner=4,clip=1},
{i=24,p=23,k="F",n="Gloss",cx=25,cy=13.1,w=50,h=26.3,grad={rot=90,keys={{0,255,255,255,0.78},{1,255,255,255,1}}}},
{i=25,p=23,k="T",n="Label",cx=25,cy=25,w=57,h=28.9,ts=28.9,t="X",tstroke={42,2,4,0.15,2.5},tshadow={0,2,0,0,0,0.55}},
{i=26,p=0,k="F",n="List",cx=748.7,cy=574.6,w=783.4,h=682.6,clip=1},
{i=27,p=26,k="F",n="HeaderRow",cx=382.1,cy=31.2,w=764.2,h=62.4,grad={rot=90,keys={{0,32,32,32,0},{1,6,6,6,0}}},stroke={0,0,0,0.15,2,"I"},corner=4,clip=1},
{i=28,p=27,k="F",n="Gloss",cx=382.1,cy=15.6,w=764.2,h=31.2,grad={rot=90,keys={{0,255,255,255,0.93},{1,255,255,255,1}}}},
{i=29,p=27,k="T",n="Label",cx=382.5,cy=32,w=700,h=22.2,ts=22.2,t="GAMEPLAY",tstroke={0,0,0,0.5,1.5},tshadow={0,2,0,0,0,0.55}},
{i=30,p=26,k="F",n="SliderRow",cx=382.1,cy=109.9,w=764.2,h=70.1,grad={rot=90,keys={{0,80,80,80,0.2},{1,53,53,53,0.2}}},corner=3,clip=1},
{i=31,p=30,k="F",n="Lip",cx=382.1,cy=66.7,w=764.2,h=6.7,grad={rot=90,keys={{0,200,200,200,0.38},{1,140,140,140,0.5}}}},
{i=32,p=30,k="F",n="Gloss",cx=382.1,cy=15.8,w=764.2,h=31.5,grad={rot=90,keys={{0,255,255,255,0.93},{1,255,255,255,1}}}},
{i=33,p=30,k="T",n="Label",cx=239.5,cy=31.5,w=440,h=24,ts=24,ax="L",t="Camera Sensitivity",tstroke={0,0,0,0.55,1.5},tshadow={0,2,0,0,0,0.55}},
{i=34,p=30,k="T",n="Max",cx=768.8,cy=30,w=70,h=15.5,ts=15.5,ax="L",t="2",tstroke={0,0,0,0.6,1},tshadow={0,1.5,0,0,0,0.55}},
{i=35,p=30,k="T",n="Min",cx=467.6,cy=29.6,w=70,h=15.5,ts=15.5,ax="R",t="0",tstroke={0,0,0,0.6,1},tshadow={0,1.5,0,0,0,0.55}},
{i=36,p=30,k="F",n="Slider",cx=618.2,cy=29.8,w=211.2,h=25.9},
{i=37,p=36,k="F",n="Track",cx=105.6,cy=13,w=211.2,h=7.7,grad={rot=90,keys={{0,0,0,0,0},{1,24,24,24,0}}},corner=4},
{i=38,p=36,k="F",n="Fill",cx=52.8,cy=13,w=105.6,h=7.7,grad={rot=90,keys={{0,255,255,255,0},{1,214,214,214,0}}},corner=4},
{i=39,p=36,k="F",n="Knob",cx=105.6,cy=13,w=42.2,h=25.9,grad={rot=90,keys={{0,255,255,255,0},{1,224,224,224,0}}},stroke={0,0,0,0.75,1,"I"},corner=6},
{i=40,p=39,k="T",n="Value",cx=21.1,cy=13.3,w=42.2,h=15.5,ts=15.5,color={30,30,30,0},t="1"},
{i=41,p=26,k="F",n="ToggleRow",cx=382.1,cy=180,w=764.2,h=70.1,grad={rot=90,keys={{0,80,80,80,0.2},{1,53,53,53,0.2}}},corner=3,clip=1},
{i=42,p=41,k="F",n="Lip",cx=382.1,cy=66.7,w=764.2,h=6.7,grad={rot=90,keys={{0,200,200,200,0.38},{1,140,140,140,0.5}}}},
{i=43,p=41,k="F",n="Gloss",cx=382.1,cy=15.8,w=764.2,h=31.5,grad={rot=90,keys={{0,255,255,255,0.93},{1,255,255,255,1}}}},
{i=44,p=41,k="T",n="Label",cx=280.05,cy=31.5,w=520,h=24,ts=24,ax="L",t="Third Person Camera",tstroke={0,0,0,0.55,1.5},tshadow={0,2,0,0,0,0.55}},
{i=45,p=41,k="B",n="OnBtn",cx=706.6,cy=30.6,w=80,h=40,grad={rot=90,keys={{0,182,245,198,0},{0.55,88,200,116,0},{1,42,146,72,0}}},stroke={0,72,21,0.1,2,"I"},corner=5,clip=1},
{i=46,p=45,k="F",n="Gloss",cx=40.3,cy=9.5,w=80.6,h=18.9,grad={rot=90,keys={{0,255,255,255,0.78},{1,255,255,255,1}}}},
{i=47,p=45,k="T",n="Label",cx=40.7,cy=20.5,w=25.2,h=16.1,ts=16.1,t="ON",tstroke={0,0,0,0.5,1.5},tshadow={0,1.5,0,0,0,0.55}},
{i=48,p=41,k="B",n="OffBtn",cx=617.6,cy=30.6,w=80,h=40,grad={rot=90,keys={{0,109,109,109,0},{0.55,71,71,71,0},{1,43,43,43,0}}},stroke={0,0,0,0.2,2,"I"},corner=5,clip=1},
{i=49,p=48,k="F",n="Gloss",cx=40.3,cy=9.5,w=80.6,h=18.9,grad={rot=90,keys={{0,255,255,255,0.78},{1,255,255,255,1}}}},
{i=50,p=48,k="T",n="Label",cx=40.7,cy=20.5,w=33.7,h=16.1,ts=16.1,t="OFF",tstroke={0,0,0,0.5,1.5},tshadow={0,1.5,0,0,0,0.55}},
{i=51,p=26,k="F",n="ChoiceRow",cx=382.1,cy=249.1,w=764.2,h=70.1,grad={rot=90,keys={{0,80,80,80,0.2},{1,53,53,53,0.2}}},corner=3,clip=1},
{i=52,p=51,k="F",n="Lip",cx=382.1,cy=66.7,w=764.2,h=6.7,grad={rot=90,keys={{0,200,200,200,0.38},{1,140,140,140,0.5}}}},
{i=53,p=51,k="F",n="Gloss",cx=382.1,cy=15.8,w=764.2,h=31.5,grad={rot=90,keys={{0,255,255,255,0.93},{1,255,255,255,1}}}},
{i=54,p=51,k="T",n="Label",cx=230.15,cy=31.5,w=420,h=24,ts=24,ax="L",t="Quality",tstroke={0,0,0,0.55,1.5},tshadow={0,2,0,0,0,0.55}},
{i=55,p=51,k="B",n="Opt1Btn",cx=508.6,cy=30.6,w=62,h=40,grad={rot=90,keys={{0,182,245,198,0},{0.55,88,200,116,0},{1,42,146,72,0}}},stroke={0,72,21,0.1,2,"I"},corner=5,clip=1},
{i=56,p=55,k="F",n="Gloss",cx=31,cy=9.5,w=62,h=18.9,grad={rot=90,keys={{0,255,255,255,0.78},{1,255,255,255,1}}}},
{i=57,p=55,k="T",n="Label",cx=31,cy=20.5,w=44.3,h=16.1,ts=16.1,t="AUTO",tstroke={0,0,0,0.5,1.5},tshadow={0,1.5,0,0,0,0.55}},
{i=58,p=51,k="B",n="Opt2Btn",cx=577.6,cy=30.6,w=62,h=40,grad={rot=90,keys={{0,109,109,109,0},{0.55,71,71,71,0},{1,43,43,43,0}}},stroke={0,0,0,0.2,2,"I"},corner=5,clip=1},
{i=59,p=58,k="F",n="Gloss",cx=31,cy=9.5,w=62,h=18.9,grad={rot=90,keys={{0,255,255,255,0.78},{1,255,255,255,1}}}},
{i=60,p=58,k="T",n="Label",cx=31,cy=20.5,w=37.9,h=16.1,ts=16.1,t="LOW",tstroke={0,0,0,0.5,1.5},tshadow={0,1.5,0,0,0,0.55}},
{i=61,p=51,k="B",n="Opt3Btn",cx=646.6,cy=30.6,w=62,h=40,grad={rot=90,keys={{0,109,109,109,0},{0.55,71,71,71,0},{1,43,43,43,0}}},stroke={0,0,0,0.2,2,"I"},corner=5,clip=1},
{i=62,p=61,k="F",n="Gloss",cx=31,cy=9.5,w=62,h=18.9,grad={rot=90,keys={{0,255,255,255,0.78},{1,255,255,255,1}}}},
{i=63,p=61,k="T",n="Label",cx=31,cy=20.5,w=34.7,h=16.1,ts=16.1,t="MED",tstroke={0,0,0,0.5,1.5},tshadow={0,1.5,0,0,0,0.55}},
{i=64,p=51,k="B",n="Opt4Btn",cx=715.6,cy=30.6,w=62,h=40,grad={rot=90,keys={{0,109,109,109,0},{0.55,71,71,71,0},{1,43,43,43,0}}},stroke={0,0,0,0.2,2,"I"},corner=5,clip=1},
{i=65,p=64,k="F",n="Gloss",cx=31,cy=9.5,w=62,h=18.9,grad={rot=90,keys={{0,255,255,255,0.78},{1,255,255,255,1}}}},
{i=66,p=64,k="T",n="Label",cx=31,cy=20.5,w=37.9,h=16.1,ts=16.1,t="HIGH",tstroke={0,0,0,0.5,1.5},tshadow={0,1.5,0,0,0,0.55}},
{i=67,p=26,k="F",n="BindRow",cx=382.1,cy=327.8,w=764.2,h=87.4,grad={rot=90,keys={{0,80,80,80,0.2},{1,53,53,53,0.2}}},corner=3,clip=1},
{i=68,p=67,k="F",n="Lip",cx=382.1,cy=84,w=764.2,h=6.7,grad={rot=90,keys={{0,200,200,200,0.38},{1,140,140,140,0.5}}}},
{i=69,p=67,k="F",n="Gloss",cx=382.1,cy=19.7,w=764.2,h=39.3,grad={rot=90,keys={{0,255,255,255,0.93},{1,255,255,255,1}}}},
{i=70,p=67,k="T",n="Label",cx=298.65,cy=40.2,w=560,h=24,ts=24,ax="L",t="Reload",tstroke={0,0,0,0.55,1.5},tshadow={0,2,0,0,0,0.55}},
{i=71,p=67,k="B",n="MainBtn",cx=636.5,cy=37.9,w=65.3,h=50.9,grad={rot=90,keys={{0,42,42,42,0},{1,13,13,13,0}}},stroke={0,0,0,0.3,1.5,"I"},corner=6,clip=1},
{i=72,p=71,k="F",n="Gloss",cx=32.6,cy=11.5,w=65.3,h=22.9,grad={rot=90,keys={{0,255,255,255,0.92},{1,255,255,255,1}}}},
{i=73,p=71,k="F",n="Keycap",cx=32.6,cy=25.4,w=26.9,h=26.9,grad={rot=90,keys={{0,255,255,255,0},{1,220,220,220,0}}},corner=3,shadows={{0,1.5,0,0,0,0,0,0.55,0},{0,-2,0,0,0,0,0,0.8,1}}},
{i=74,p=73,k="T",n="Key",cx=13.1,cy=13.5,w=14.6,h=18.9,ts=18.9,color={42,42,42,0},t="R"},
{i=75,p=71,k="F",n="MouseLeft",v=0,cx=32.6,cy=25.4,w=19.2,h=26.9,shadows={{0,1.5,0,0,0,0,0,0.6,0}}},
{i=76,p=75,k="L",n="Vector",tint={255,255,255},img="R5",cx=10,cy=13.5,w=20,h=27},
{i=77,p=75,k="L",n="Vector",tint={232,48,74},img="R6",cx=5.5,cy=6,w=11,h=12},
{i=78,p=75,k="L",n="Vector",tint={58,58,58},img="R7",cx=10,cy=6.5,w=20,h=13},
{i=79,p=75,k="L",n="Vector",tint={58,58,58},img="R8",cx=10.1,cy=6.8,w=6,h=8},
{i=80,p=71,k="F",n="MouseRight",v=0,cx=32.6,cy=25.4,w=19.2,h=26.9,shadows={{0,1.5,0,0,0,0,0,0.6,0}}},
{i=81,p=80,k="L",n="Vector",tint={255,255,255},img="R9",cx=10,cy=13.5,w=20,h=27},
{i=82,p=80,k="L",n="Vector",tint={232,48,74},img="R10",cx=14.1,cy=6,w=11,h=12},
{i=83,p=80,k="L",n="Vector",tint={58,58,58},img="R11",cx=10,cy=6.5,w=20,h=13},
{i=84,p=80,k="L",n="Vector",tint={58,58,58},img="R12",cx=10.1,cy=6.8,w=6,h=8},
{i=85,p=67,k="B",n="SpareBtn",cx=711.4,cy=37.9,w=65.3,h=50.9,grad={rot=90,keys={{0,42,42,42,0},{1,13,13,13,0}}},stroke={0,0,0,0.3,1.5,"I"},corner=6,clip=1},
{i=86,p=85,k="F",n="Gloss",cx=32.6,cy=11.5,w=65.3,h=22.9,grad={rot=90,keys={{0,255,255,255,0.92},{1,255,255,255,1}}}},
{i=87,p=26,k="F",n="CreditRow",cx=382.1,cy=407.5,w=764.2,h=70.1,grad={rot=90,keys={{0,80,80,80,0.2},{1,53,53,53,0.2}}},corner=3,clip=1},
{i=88,p=87,k="F",n="Lip",cx=382.1,cy=66.7,w=764.2,h=6.7,grad={rot=90,keys={{0,200,200,200,0.38},{1,140,140,140,0.5}}}},
{i=89,p=87,k="F",n="Gloss",cx=382.1,cy=15.8,w=764.2,h=31.5,grad={rot=90,keys={{0,255,255,255,0.93},{1,255,255,255,1}}}},
{i=90,p=87,k="T",n="PlayerName",cx=229.5,cy=31,w=420,h=23.3,ts=23.3,ax="L",t="@NightKillerYT",tstroke={0,0,0,0.55,1.4},tshadow={0,2,0,0,0,0.55}},
{i=91,p=87,k="T",n="Role",cx=575.2,cy=31,w=340,h=23.3,ts=23.3,ax="R",t="Co-Founder",tstroke={0,0,0,0.55,1.4},tshadow={0,2,0,0,0,0.55}},
{i=92,p=26,k="F",n="Scrollbar",cx=775.7,cy=141.1,w=7.7,h=278.4,grad={rot=0,keys={{0,94,94,94,0},{1,56,56,56,0}}},corner=4},
{i=93,p=0,k="F",n="InfoPanel",cx=1361.1,cy=576,w=426.2,h=685.4,clip=1},
{i=94,p=93,k="F",n="Backing",cx=213.1,cy=342.7,w=426.2,h=685.4,grad={rot=90,keys={{0,28,28,28,0.38},{1,14,14,14,0.28}}},stroke={0,0,0,0.4,2,"I"},corner=6,shadows={{0,2,0,0,255,255,255,0.92,1}}},
{i=95,p=93,k="F",n="Preview",cx=215,cy=146.4,w=395.5,h=269.8},
{i=96,p=95,k="L",n="Art",img="R13",cx=198,cy=135,w=398,h=272},
{i=97,p=93,k="F",n="InfoHeader",cx=215,cy=325.9,w=395.5,h=62.4,grad={rot=90,keys={{0,32,32,32,0},{1,6,6,6,0}}},stroke={0,0,0,0.15,2,"I"},corner=4,clip=1},
{i=98,p=97,k="F",n="Gloss",cx=197.8,cy=15.6,w=395.5,h=31.2,grad={rot=90,keys={{0,255,255,255,0.93},{1,255,255,255,1}}}},
{i=99,p=97,k="T",n="Label",cx=198.7,cy=32,w=380,h=22.2,ts=22.2,t="BAR LENGTH",tstroke={0,0,0,0.5,1.5},tshadow={0,2,0,0,0,0.55}},
{i=100,p=93,k="T",n="Description",cx=215,cy=521.8,w=372,h=300,ts=21.5,ax="L",multi=1,color={242,242,242,0},t="Adjusts the length of the crosshair's\nbars.",tshadow={0,1.5,0,0,0,0.5}},
{i=101,p=93,k="B",n="ResetBtn",cx=214.6,cy=631.7,w=166.1,h=53.8,grad={rot=90,keys={{0,232,32,42,0},{0.55,181,16,26,0},{1,122,6,16,0}}},stroke={42,2,4,0.05,3,"I"},corner=4,clip=1},
{i=102,p=101,k="F",n="Gloss",cx=83,cy=12.9,w=166.1,h=25.8,grad={rot=90,keys={{0,255,255,255,0.78},{1,255,255,255,1}}}},
{i=103,p=101,k="T",n="Label",cx=83,cy=27.7,w=65.5,h=22.2,ts=22.2,t="RESET",tstroke={42,2,4,0.15,2.5},tshadow={0,2,0,0,0,0.55}},
{i=104,p=0,k="B",n="ResetAllBtn",cx=739.1,cy=958.6,w=213.1,h=54.7,grad={rot=90,keys={{0,232,32,42,0},{0.55,181,16,26,0},{1,122,6,16,0}}},stroke={42,2,4,0.05,3,"I"},corner=4,clip=1},
{i=105,p=104,k="F",n="Gloss",cx=106.6,cy=13.1,w=213.1,h=26.3,grad={rot=90,keys={{0,255,255,255,0.78},{1,255,255,255,1}}}},
{i=106,p=104,k="T",n="Label",cx=106.6,cy=28.2,w=106.8,h=22.2,ts=22.2,t="RESET ALL",tstroke={42,2,4,0.15,2.5},tshadow={0,2,0,0,0,0.55}},
{i=107,p=0,k="T",n="Version",cx=960,cy=1060.6,w=640,h=21.3,ts=21.3,color={255,255,255,0.68},t="v12544 (BETA) • United States • 31ms"}
}
local ASSETS = {R1="rbxassetid://77839964627976",R2="rbxassetid://122695607634323",R3="rbxassetid://136461880107348",R4="rbxassetid://124599848984216",R5="rbxassetid://125744059652481",R6="rbxassetid://99383328660640",R7="rbxassetid://86517952721424",R8="rbxassetid://84180600406621",R9="rbxassetid://125744059652481",R10="rbxassetid://90165339672945",R11="rbxassetid://86517952721424",R12="rbxassetid://84180600406621",R13="rbxassetid://97808415143167"}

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
