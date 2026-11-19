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
local META = {Screen="PartyInviteScreen_Import",Folder="Drafts",Center=true,Board=true,TextFrames=true,Insets="DeviceSafeInsets",Figma="2292:3354 LobbyHUDNewPolished1 (party invite)"}
local PLAN = {
{i=1,p=0,k="F",n="ServerStatus",cx=1625.4,cy=48,w=430.7,h=26},
{i=2,p=1,k="T",n="Region",cx=64.5,cy=11.9,w=129.1,h=19.9,font="Montserrat:ExtraBold",ts=19.9,ax="L",color={201,203,207,0.45},t="United States"},
{i=3,p=1,k="L",n="Pin",imgT=0.45,img="R1",cx=135.4,cy=14.5,w=17,h=23},
{i=4,p=1,k="T",n="Ping",cx=199.8,cy=12.8,w=67.6,h=25.7,font="Montserrat:ExtraBold",ts=25.7,ax="L",color={201,203,207,0.45},t="62ms"},
{i=5,p=1,k="T",n="FPS",cx=274.6,cy=12.8,w=86.7,h=25.7,font="Montserrat:ExtraBold",ts=25.7,ax="L",color={31,178,74,0.25},t="60 FPS"},
{i=6,p=1,k="T",n="Version",cx=374,cy=14.4,w=136.5,h=22.9,font="Montserrat:ExtraBold",ts=22.9,ax="L",color={201,203,207,0.45},t="Version 1345"},
{i=7,p=0,k="F",n="YourParty",cx=500.3,cy=540.6,w=336.5,h=630.4},
{i=8,p=7,k="F",n="Header",cx=168.1,cy=23.5,w=301.4,h=47.1},
{i=9,p=8,k="T",n="Title",cx=160.8,cy=22,w=262.6,h=43.9,font="LuckiestGuy",ts=43.9,ax="L",t="YOUR PARTY",tshadow={2,4,0,0,0,0.5}},
{i=10,p=8,k="L",n="Divider",tint={0,5,27},img="R2",cx=151,cy=47.5,w=304,h=10},
{i=11,p=7,k="B",n="Member1",cx=168.7,cy=131.1,w=335.6,h=127.5},
{i=12,p=11,k="L",n="Plate",img="R3",cx=169,cy=69,w=350,h=142},
{i=13,p=11,k="L",n="Avatar",cx=49.2,cy=65.7,w=78.7,h=86.4,fill="1df0522d:FILL",img="R4"},
{i=14,p=11,k="T",n="PlayerName",cx=198.65,cy=43.8,w=200,h=33.4,font="LuckiestGuy",ts=33.4,ax="L",t="night"},
{i=15,p=11,k="L",n="DevicePC",tint={255,255,255},img="R5",cx=210,cy=34,w=28,h=25},
{i=16,p=11,k="T",n="Username",cx=208.55,cy=65.9,w=220,h=19,font="Montserrat:ExtraBold",ts=19,ax="L",color={124,130,145,0},t="@nightycode"},
{i=17,p=11,k="F",n="OtherDevices",v=0,cx=210.2,cy=34,w=29,h=25},
{i=18,p=11,k="L",n="Crown",v=0,img="R7",cx=16.7,cy=26.6,w=40,h=29,r=18},
{i=19,p=7,k="F",n="EmptySlots",cx=167.9,cy=424.7,w=335.7,h=411.5},
{i=20,p=19,k="L",n="Slot2",tint={1,4,26},img="R8",cx=167,cy=60.5,w=336,h=123},
{i=21,p=19,k="L",n="Slot3",tint={1,4,26},img="R9",cx=168.5,cy=201.9,w=338,h=130},
{i=22,p=19,k="L",n="Slot4",tint={1,4,26},img="R10",cx=165.6,cy=347.6,w=333,h=130},
{i=23,p=19,k="F",n="SlotHover",v=0,cx=166.8,cy=203.9,w=24.7,h=335.3},
{i=24,p=23,k="T",n="Plus2",cx=15,cy=24,w=27.3,h=48,font="LuckiestGuy",ts=48,ax="L",color={255,255,255,0.45},t="+"},
{i=25,p=23,k="T",n="Plus3",cx=16.3,cy=165.7,w=27.3,h=48,font="LuckiestGuy",ts=48,ax="L",color={255,255,255,0.45},t="+"},
{i=26,p=23,k="T",n="Plus4",cx=13.7,cy=311.3,w=27.3,h=48,font="LuckiestGuy",ts=48,ax="L",color={255,255,255,0.45},t="+"},
{i=27,p=7,k="F",n="MemberOptions",v=0,cx=442,cy=217.1,w=193,h=212.1},
{i=28,p=27,k="B",n="MakeLeaderBtn",cx=95,cy=144.1,w=190,h=40},
{i=29,p=28,k="L",n="Plate",tint={255,255,255},img="R11",cx=95,cy=20,w=192,h=42},
{i=30,p=28,k="T",n="Label",cx=95,cy=20.5,w=180,h=23,font="LuckiestGuy",ts=23,color={8,11,74,0},t="MAKE LEADER"},
{i=31,p=27,k="B",n="RemoveBtn",cx=95,cy=192.1,w=190,h=40},
{i=32,p=31,k="L",n="Plate",tint={255,61,94},img="R12",cx=95,cy=20,w=192,h=42},
{i=33,p=31,k="T",n="Label",cx=95,cy=20.5,w=180,h=23,font="LuckiestGuy",ts=23,t="REMOVE"},
{i=34,p=27,k="B",n="LeaveBtn",cx=98,cy=20,w=190,h=40},
{i=35,p=34,k="L",n="Plate",tint={255,61,94},img="R13",cx=95,cy=20,w=192,h=42},
{i=36,p=34,k="T",n="Label",cx=95,cy=20.5,w=180,h=23,font="LuckiestGuy",ts=23,t="LEAVE PARTY"},
{i=37,p=0,k="F",n="TopRow",cx=1124.9,cy=218.3,w=851.1,h=86.7},
{i=38,p=37,k="F",n="SearchBox",cx=191.3,cy=62.9,w=382.6,h=45.2},
{i=39,p=38,k="L",n="Plate",tint={10,5,20},img="R14",cx=191.5,cy=23,w=385,h=48},
{i=40,p=38,k="T",n="Placeholder",cx=73,cy=28.8,w=113.2,h=30.4,font="LuckiestGuy",ts=30.4,ax="L",t="SEARCH",tshadow={2,2,27,11,22,0.2}},
{i=41,p=38,k="F",n="SearchFocus",v=0,cx=191.3,cy=22.6,w=391.4,h=53.2},
{i=42,p=41,k="L",n="FocusOutline",tint={255,255,255},img="R15",cx=195.9,cy=27,w=397,h=59},
{i=43,p=41,k="F",n="Caret",cx=22.3,cy=27,w=3,h=28,bg={255,255,255,0}},
{i=44,p=41,k="B",n="ClearBtn",cx=360,cy=26.6,w=28,h=28},
{i=45,p=44,k="L",n="Vector",tint={255,255,255},img="R16",cx=14,cy=14,w=30,h=30},
{i=46,p=44,k="L",n="Vector",img="R17",cx=14.3,cy=14.3,w=16,h=16},
{i=47,p=37,k="F",n="Tabs",cx=597.6,cy=62.2,w=288,h=44.6},
{i=48,p=47,k="B",n="AllTab",cx=49,cy=22.3,w=98,h=44.6},
{i=49,p=48,k="L",n="Plate",img="R18",cx=47,cy=26,w=106,h=54},
{i=50,p=48,k="T",n="Label",cx=53.2,cy=27.2,w=51.7,h=29.1,font="LuckiestGuy",ts=29.1,ax="L",color={8,11,74,0},t="ALL"},
{i=51,p=47,k="B",n="FriendsTab",cx=194.4,cy=22.3,w=187.2,h=44.6},
{i=52,p=51,k="L",n="Plate",tint={10,5,20},img="R19",cx=94,cy=22.5,w=190,h=47},
{i=53,p=51,k="T",n="Label",cx=99.5,cy=26.9,w=119.5,h=29.4,font="LuckiestGuy",ts=29.4,ax="L",t="FRIENDS",tshadow={2,2,27,11,22,0.2}},
{i=54,p=37,k="B",n="CloseBtn",cx=803.6,cy=43.3,w=95.1,h=86.7},
{i=55,p=54,k="L",n="Rim",tint={242,27,82},img="R20",cx=48,cy=43.5,w=98,h=89},
{i=56,p=54,k="L",n="Face",tint={194,17,67},img="R21",cx=48,cy=44,w=83,h=75},
{i=57,p=54,k="T",n="X",cx=50.4,cy=50.7,w=37.9,h=54,r=1.4,font="LuckiestGuy",ts=54,ax="L",t="X",tshadow={0,1.57,90,6,32,0.6}},
{i=58,p=37,k="F",n="PadGlyphs",v=0,cx=559.3,cy=50,w=437.4,h=92.1},
{i=59,p=58,k="F",n="LB",cx=137.3,cy=14,w=40.6,h=28},
{i=60,p=59,k="F",n="Plate",cx=20.3,cy=14,w=40.6,h=28,bg={242,242,242,0},corner=7},
{i=61,p=59,k="T",n="Glyph",cx=22.9,cy=14,w=25.2,h=17.1,font="Montserrat:ExtraBold",ts=17.1,ax="L",color={20,20,24,0},t="LB"},
{i=62,p=58,k="F",n="RB",cx=380.1,cy=14,w=40.6,h=28},
{i=63,p=62,k="F",n="Plate",cx=20.3,cy=14,w=40.6,h=28,bg={242,242,242,0},corner=7},
{i=64,p=62,k="T",n="Glyph",cx=23,cy=14,w=27.3,h=17.1,font="Montserrat:ExtraBold",ts=17.1,ax="L",color={20,20,24,0},t="RB"},
{i=65,p=58,k="F",n="Y",cx=16,cy=59.4,w=32,h=32},
{i=66,p=65,k="F",n="Plate",cx=16,cy=16,w=32,h=32,bg={232,184,24,0},corner=16},
{i=67,p=65,k="T",n="Glyph",cx=18.4,cy=15.7,w=16.7,h=19.5,font="Montserrat:ExtraBold",ts=19.5,ax="L",t="Y"},
{i=68,p=58,k="F",n="B",cx=421.4,cy=76.1,w=32,h=32},
{i=69,p=68,k="F",n="Plate",cx=16,cy=16,w=32,h=32,bg={224,72,72,0},corner=16},
{i=70,p=68,k="T",n="Glyph",cx=18.4,cy=15.7,w=17.8,h=19.5,font="Montserrat:ExtraBold",ts=19.5,ax="L",t="B"},
{i=71,p=0,k="F",n="PlayerList",cx=1127.4,cy=616.9,w=857.2,h=652.2},
{i=72,p=71,k="F",n="Card1",cx=137.7,cy=76.3,w=275.4,h=152.5},
{i=73,p=72,k="L",n="HoverOutline",v=0,tint={255,255,255},img="R22",cx=138,cy=76.2,w=289,h=166},
{i=74,p=72,k="L",n="Plate",img="R23",cx=139,cy=81.5,w=290,h=167},
{i=75,p=72,k="L",n="Avatar",cx=38.4,cy=56,w=73,h=82.6,fill="a9dfd1b3:FILL",img="R24"},
{i=76,p=72,k="T",n="PlayerName",cx=169.75,cy=39.4,w=185,h=26.4,font="LuckiestGuy",ts=26.4,ax="L",t="Dar"},
{i=77,p=72,k="T",n="Username",cx=169.25,cy=56.4,w=180,h=14.7,font="Montserrat:ExtraBold",ts=14.7,ax="L",color={124,130,145,0},t="@darmayo0"},
{i=78,p=72,k="B",n="InviteBtn",cx=200.6,cy=116,w=121.6,h=43.5},
{i=79,p=78,k="L",n="Rim",tint={62,199,253},img="R25",cx=61,cy=22,w=124,h=46},
{i=80,p=78,k="L",n="Face",tint={43,157,215},img="R26",cx=60.1,cy=21.8,w=110,h=35},
{i=81,p=78,k="T",n="Label",cx=60.8,cy=26.4,w=110,h=25.4,font="LuckiestGuy",ts=25.4,t="INVITE",tstroke={11,58,102,0,2.2}},
{i=82,p=72,k="F",n="InviteStates",v=0,cx=200.6,cy=116,w=121.6,h=43.5},
{i=83,p=82,k="F",n="Sent",cx=60.8,cy=21.8,w=121.6,h=43.5},
{i=84,p=83,k="L",n="Rim",tint={169,255,182},img="R27",cx=61,cy=22,w=124,h=46},
{i=85,p=83,k="L",n="Face",tint={55,201,85},img="R28",cx=60.1,cy=21.8,w=110,h=35},
{i=86,p=83,k="T",n="Label",cx=60.8,cy=26.4,w=110,h=25.4,font="LuckiestGuy",ts=25.4,t="SENT",tstroke={13,74,29,0,2.2}},
{i=87,p=83,k="F",n="Timer",cx=60.1,cy=35.4,w=96,h=3,bg={255,255,255,0.25},corner=1.5},
{i=88,p=82,k="F",n="Joined",cx=60.8,cy=21.8,w=121.6,h=43.5},
{i=89,p=88,k="L",n="Rim",tint={169,255,182},img="R29",cx=61,cy=22,w=124,h=46},
{i=90,p=88,k="L",n="Face",tint={55,201,85},img="R30",cx=60.1,cy=21.8,w=110,h=35},
{i=91,p=88,k="T",n="Label",cx=60.8,cy=26.4,w=110,h=21.5,font="LuckiestGuy",ts=21.5,t="JOINED!",tstroke={13,74,29,0,2.2}},
{i=92,p=82,k="F",n="Declined",cx=60.8,cy=21.8,w=121.6,h=43.5},
{i=93,p=92,k="L",n="Rim",tint={255,154,171},img="R31",cx=61,cy=22,w=124,h=46},
{i=94,p=92,k="L",n="Face",tint={255,61,94},img="R32",cx=60.1,cy=21.8,w=110,h=35},
{i=95,p=92,k="T",n="Label",cx=60.8,cy=26.4,w=110,h=20.2,font="LuckiestGuy",ts=20.2,t="DECLINED",tstroke={107,10,30,0,2.2}},
{i=96,p=82,k="F",n="NoAnswer",cx=60.8,cy=21.8,w=121.6,h=43.5},
{i=97,p=96,k="L",n="Rim",tint={195,199,207},img="R33",cx=61,cy=22,w=124,h=46},
{i=98,p=96,k="L",n="Face",tint={124,130,145},img="R34",cx=60.1,cy=21.8,w=110,h=35},
{i=99,p=96,k="T",n="Label",cx=60.8,cy=26.4,w=110,h=17.6,font="LuckiestGuy",ts=17.6,t="NO ANSWER",tstroke={44,47,56,0,2.2}},
{i=100,p=72,k="F",n="WhereLines",v=0,cx=168.7,cy=73.3,w=181,h=13},
{i=101,p=100,k="T",n="InMatch",cx=39.6,cy=6.7,w=79.3,h=13.4,font="Montserrat:ExtraBold",ts=13.4,ax="L",color={255,176,46,0},t="IN A MATCH"},
{i=102,p=100,k="T",n="OnRoblox",cx=97.9,cy=6.7,w=195.9,h=13.4,font="Montserrat:ExtraBold",ts=13.4,ax="L",color={154,160,173,0},t="ON ROBLOX · not in this server"},
{i=103,p=72,k="F",n="PadA",v=0,cx=146.8,cy=116.2,w=26,h=26},
{i=104,p=103,k="F",n="Circle",cx=13,cy=13,w=26,h=26,bg={86,194,106,0},corner=-1},
{i=105,p=103,k="T",n="Glyph",cx=15.4,cy=13,w=16.7,h=17.1,font="Montserrat:ExtraBold",ts=17.1,ax="L",t="A"},
{i=106,p=71,k="F",n="Card2",cx=428.6,cy=76.3,w=275.4,h=152.5},
{i=107,p=106,k="L",n="Plate",img="R35",cx=139,cy=81.5,w=290,h=167},
{i=108,p=106,k="L",n="Avatar",cx=38.4,cy=56,w=73,h=82.6,fill="78724ae7:FILL",img="R36"},
{i=109,p=106,k="T",n="PlayerName",cx=169.7,cy=39.4,w=185,h=26.4,font="LuckiestGuy",ts=26.4,ax="L",t="Amr"},
{i=110,p=106,k="T",n="Username",cx=168.25,cy=56.1,w=180,h=14.7,font="Montserrat:ExtraBold",ts=14.7,ax="L",color={124,130,145,0},t="@amR_RBxx"},
{i=111,p=106,k="B",n="InviteBtn",cx=200.6,cy=116,w=121.6,h=43.5},
{i=112,p=111,k="L",n="Rim",tint={62,199,253},img="R37",cx=61,cy=22,w=124,h=46},
{i=113,p=111,k="L",n="Face",tint={43,157,215},img="R38",cx=60.1,cy=21.8,w=110,h=35},
{i=114,p=111,k="T",n="Label",cx=60.8,cy=26.4,w=110,h=25.4,font="LuckiestGuy",ts=25.4,t="INVITE",tstroke={11,58,102,0,2.2}},
{i=115,p=71,k="F",n="Card3",cx=719.5,cy=76.3,w=275.4,h=152.5},
{i=116,p=115,k="L",n="Plate",img="R39",cx=139,cy=81.5,w=290,h=167},
{i=117,p=115,k="L",n="Avatar",cx=38.4,cy=56,w=73,h=82.6,fill="6293179a:FILL",img="R40"},
{i=118,p=115,k="T",n="PlayerName",cx=169.65,cy=39.6,w=185,h=26.4,font="LuckiestGuy",ts=26.4,ax="L",t="M4lakuu"},
{i=119,p=115,k="T",n="Username",cx=168.35,cy=56.4,w=180,h=14.7,font="Montserrat:ExtraBold",ts=14.7,ax="L",color={124,130,145,0},t="@M4lakuu"},
{i=120,p=115,k="B",n="InviteBtn",cx=200.6,cy=116,w=121.6,h=43.5},
{i=121,p=120,k="L",n="Rim",tint={62,199,253},img="R41",cx=61,cy=22,w=124,h=46},
{i=122,p=120,k="L",n="Face",tint={43,157,215},img="R42",cx=60.1,cy=21.8,w=110,h=35},
{i=123,p=120,k="T",n="Label",cx=60.8,cy=26.4,w=110,h=25.4,font="LuckiestGuy",ts=25.4,t="INVITE",tstroke={11,58,102,0,2.2}},
{i=124,p=71,k="F",n="Card4",cx=137.7,cy=242.8,w=275.4,h=152.5},
{i=125,p=124,k="L",n="Plate",img="R43",cx=139,cy=81.5,w=290,h=167},
{i=126,p=124,k="L",n="Avatar",cx=38.4,cy=56.5,w=73,h=82.6,fill="e008637c:FILL",img="R44"},
{i=127,p=124,k="T",n="PlayerName",cx=169.65,cy=38.9,w=185,h=26.4,font="LuckiestGuy",ts=26.4,ax="L",t="Potato"},
{i=128,p=124,k="T",n="Username",cx=168.3,cy=56.7,w=180,h=14.7,font="Montserrat:ExtraBold",ts=14.7,ax="L",color={124,130,145,0},t="@OccasionallyPotato"},
{i=129,p=124,k="B",n="InviteBtn",cx=200.6,cy=116,w=121.6,h=43.5},
{i=130,p=129,k="L",n="Rim",tint={62,199,253},img="R45",cx=61,cy=22,w=124,h=46},
{i=131,p=129,k="L",n="Face",tint={43,157,215},img="R46",cx=60.1,cy=21.8,w=110,h=35},
{i=132,p=129,k="T",n="Label",cx=60.8,cy=26.4,w=110,h=25.4,font="LuckiestGuy",ts=25.4,t="INVITE",tstroke={11,58,102,0,2.2}},
{i=133,p=71,k="F",n="Card5",cx=428.6,cy=242.8,w=275.4,h=152.5},
{i=134,p=133,k="L",n="Plate",img="R47",cx=139,cy=81.5,w=290,h=167},
{i=135,p=133,k="L",n="Avatar",cx=38.4,cy=56.5,w=73,h=82.6,fill="1dc7688e:FILL",img="R48"},
{i=136,p=133,k="T",n="PlayerName",cx=169.3,cy=39.9,w=185,h=26.4,font="LuckiestGuy",ts=26.4,ax="L",t="WoaBroHello"},
{i=137,p=133,k="T",n="Username",cx=168.3,cy=55.9,w=180,h=14.7,font="Montserrat:ExtraBold",ts=14.7,ax="L",color={124,130,145,0},t="@WoaBroHello"},
{i=138,p=133,k="B",n="InviteBtn",cx=200.6,cy=116,w=121.6,h=43.5},
{i=139,p=138,k="L",n="Rim",tint={62,199,253},img="R49",cx=61,cy=22,w=124,h=46},
{i=140,p=138,k="L",n="Face",tint={43,157,215},img="R50",cx=60.1,cy=21.8,w=110,h=35},
{i=141,p=138,k="T",n="Label",cx=60.8,cy=26.4,w=110,h=25.4,font="LuckiestGuy",ts=25.4,t="INVITE",tstroke={11,58,102,0,2.2}},
{i=142,p=71,k="F",n="Card6",cx=719.5,cy=242.8,w=275.4,h=152.5},
{i=143,p=142,k="L",n="Plate",img="R51",cx=139,cy=81.5,w=290,h=167},
{i=144,p=142,k="L",n="Avatar",cx=38.4,cy=56.5,w=73,h=82.6,fill="43b1cfd5:FILL",img="R52"},
{i=145,p=142,k="T",n="PlayerName",cx=169.8,cy=39.6,w=185,h=26.4,font="LuckiestGuy",ts=26.4,ax="L",t="Hazu"},
{i=146,p=142,k="T",n="Username",cx=168.3,cy=55.6,w=180,h=14.7,font="Montserrat:ExtraBold",ts=14.7,ax="L",color={124,130,145,0},t="@HazuDev"},
{i=147,p=142,k="B",n="InviteBtn",cx=200.6,cy=116,w=121.6,h=43.5},
{i=148,p=147,k="L",n="Rim",tint={62,199,253},img="R53",cx=61,cy=22,w=124,h=46},
{i=149,p=147,k="L",n="Face",tint={43,157,215},img="R54",cx=60.1,cy=21.8,w=110,h=35},
{i=150,p=147,k="T",n="Label",cx=60.8,cy=26.4,w=110,h=25.4,font="LuckiestGuy",ts=25.4,t="INVITE",tstroke={11,58,102,0,2.2}},
{i=151,p=71,k="F",n="Card7",cx=137.7,cy=409.4,w=275.4,h=152.5},
{i=152,p=151,k="L",n="Plate",img="R55",cx=139,cy=81.5,w=290,h=167},
{i=153,p=151,k="L",n="Avatar",cx=38.4,cy=56,w=73,h=82.6,fill="45cacf25:FILL",img="R56"},
{i=154,p=151,k="T",n="PlayerName",cx=169.8,cy=39.4,w=185,h=26.4,font="LuckiestGuy",ts=26.4,ax="L",t="Rodin"},
{i=155,p=151,k="T",n="Username",cx=167.35,cy=56.2,w=180,h=14.7,font="Montserrat:ExtraBold",ts=14.7,ax="L",color={124,130,145,0},t="@rodinzx"},
{i=156,p=151,k="B",n="InviteBtn",cx=200.6,cy=116,w=121.6,h=43.5},
{i=157,p=156,k="L",n="Rim",tint={62,199,253},img="R57",cx=61,cy=22,w=124,h=46},
{i=158,p=156,k="L",n="Face",tint={43,157,215},img="R58",cx=60.1,cy=21.8,w=110,h=35},
{i=159,p=156,k="T",n="Label",cx=60.8,cy=26.4,w=110,h=25.4,font="LuckiestGuy",ts=25.4,t="INVITE",tstroke={11,58,102,0,2.2}},
{i=160,p=71,k="F",n="Card8",cx=428.6,cy=409.4,w=275.4,h=152.5},
{i=161,p=160,k="L",n="Plate",img="R59",cx=139,cy=81.5,w=290,h=167},
{i=162,p=160,k="L",n="Avatar",cx=38.4,cy=56,w=73,h=82.6,fill="5641f836:FILL",img="R60"},
{i=163,p=160,k="T",n="PlayerName",cx=169.2,cy=40,w=185,h=26.4,font="LuckiestGuy",ts=26.4,ax="L",t="Toff"},
{i=164,p=160,k="T",n="Username",cx=167.4,cy=55.5,w=180,h=14.7,font="Montserrat:ExtraBold",ts=14.7,ax="L",color={124,130,145,0},t="@toff"},
{i=165,p=160,k="B",n="InviteBtn",cx=200.6,cy=116,w=121.6,h=43.5},
{i=166,p=165,k="L",n="Rim",tint={62,199,253},img="R61",cx=61,cy=22,w=124,h=46},
{i=167,p=165,k="L",n="Face",tint={43,157,215},img="R62",cx=60.1,cy=21.8,w=110,h=35},
{i=168,p=165,k="T",n="Label",cx=60.8,cy=26.4,w=110,h=25.4,font="LuckiestGuy",ts=25.4,t="INVITE",tstroke={11,58,102,0,2.2}},
{i=169,p=71,k="F",n="Card9",cx=719.5,cy=409.4,w=275.4,h=152.5},
{i=170,p=169,k="L",n="Plate",img="R63",cx=139,cy=81.5,w=290,h=167},
{i=171,p=169,k="L",n="Avatar",cx=38.4,cy=56,w=73,h=82.6,fill="d9b1be79:FILL",img="R64"},
{i=172,p=169,k="T",n="PlayerName",cx=169.7,cy=39.6,w=185,h=26.4,font="LuckiestGuy",ts=26.4,ax="L",t="Maciek_84"},
{i=173,p=169,k="T",n="Username",cx=168.25,cy=53.3,w=180,h=14.7,font="Montserrat:ExtraBold",ts=14.7,ax="L",color={124,130,145,0},t="@Maciek_848484"},
{i=174,p=169,k="B",n="InviteBtn",cx=200.6,cy=116,w=121.6,h=43.5},
{i=175,p=174,k="L",n="Rim",tint={62,199,253},img="R65",cx=61,cy=22,w=124,h=46},
{i=176,p=174,k="L",n="Face",tint={43,157,215},img="R66",cx=60.1,cy=21.8,w=110,h=35},
{i=177,p=174,k="T",n="Label",cx=60.8,cy=26.4,w=110,h=25.4,font="LuckiestGuy",ts=25.4,t="INVITE",tstroke={11,58,102,0,2.2}},
{i=178,p=71,k="F",n="Card10",cx=137.7,cy=576,w=275.4,h=152.5},
{i=179,p=178,k="L",n="Plate",img="R67",cx=139,cy=81.5,w=290,h=167},
{i=180,p=178,k="L",n="Avatar",cx=38.4,cy=55.6,w=73,h=82.6,fill="691511c2:FILL",img="R68"},
{i=181,p=178,k="T",n="PlayerName",cx=169.65,cy=38.9,w=185,h=26.4,font="LuckiestGuy",ts=26.4,ax="L",t="Buildermen"},
{i=182,p=178,k="T",n="Username",cx=167.45,cy=55.9,w=180,h=14.7,font="Montserrat:ExtraBold",ts=14.7,ax="L",color={124,130,145,0},t="@Falco202239"},
{i=183,p=178,k="B",n="InviteBtn",cx=200.6,cy=116,w=121.6,h=43.5},
{i=184,p=183,k="L",n="Rim",tint={62,199,253},img="R69",cx=61,cy=22,w=124,h=46},
{i=185,p=183,k="L",n="Face",tint={43,157,215},img="R70",cx=60.1,cy=21.8,w=110,h=35},
{i=186,p=183,k="T",n="Label",cx=60.8,cy=26.4,w=110,h=25.4,font="LuckiestGuy",ts=25.4,t="INVITE",tstroke={11,58,102,0,2.2}},
{i=187,p=71,k="F",n="Card11",cx=428.6,cy=576,w=275.4,h=152.5},
{i=188,p=187,k="L",n="Plate",img="R71",cx=139,cy=81.5,w=290,h=167},
{i=189,p=187,k="L",n="Avatar",cx=38.4,cy=55.6,w=73,h=82.6,fill="323d7462:FILL",img="R72"},
{i=190,p=187,k="T",n="PlayerName",cx=169.65,cy=38.9,w=185,h=26.4,font="LuckiestGuy",ts=26.4,ax="L",t="Petcch"},
{i=191,p=187,k="T",n="Username",cx=168.35,cy=55.6,w=180,h=14.7,font="Montserrat:ExtraBold",ts=14.7,ax="L",color={124,130,145,0},t="@georga123zxc"},
{i=192,p=187,k="B",n="InviteBtn",cx=200.6,cy=116,w=121.6,h=43.5},
{i=193,p=192,k="L",n="Rim",tint={62,199,253},img="R73",cx=61,cy=22,w=124,h=46},
{i=194,p=192,k="L",n="Face",tint={43,157,215},img="R74",cx=60.1,cy=21.8,w=110,h=35},
{i=195,p=192,k="T",n="Label",cx=60.8,cy=26.4,w=110,h=25.4,font="LuckiestGuy",ts=25.4,t="INVITE",tstroke={11,58,102,0,2.2}},
{i=196,p=71,k="F",n="Card12",cx=719.5,cy=576,w=275.4,h=152.5},
{i=197,p=196,k="L",n="Plate",img="R75",cx=139,cy=81.5,w=290,h=167},
{i=198,p=196,k="L",n="Avatar",cx=38.4,cy=55.6,w=73,h=82.6,fill="d80afbfe:FILL",img="R76"},
{i=199,p=196,k="T",n="PlayerName",cx=169.75,cy=38.9,w=185,h=26.4,font="LuckiestGuy",ts=26.4,ax="L",t="Encryptal"},
{i=200,p=196,k="T",n="Username",cx=168.3,cy=55.9,w=180,h=14.7,font="Montserrat:ExtraBold",ts=14.7,ax="L",color={124,130,145,0},t="@Encryptal"},
{i=201,p=196,k="B",n="InviteBtn",cx=200.6,cy=116,w=121.6,h=43.5},
{i=202,p=201,k="L",n="Rim",tint={62,199,253},img="R77",cx=61,cy=22,w=124,h=46},
{i=203,p=201,k="L",n="Face",tint={43,157,215},img="R78",cx=60.1,cy=21.8,w=110,h=35},
{i=204,p=201,k="T",n="Label",cx=60.8,cy=26.4,w=110,h=25.4,font="LuckiestGuy",ts=25.4,t="INVITE",tstroke={11,58,102,0,2.2}},
{i=205,p=0,k="T",n="EmptyList",v=0,cx=1148.7,cy=585.7,w=700,h=30,font="LuckiestGuy",ts=30,color={255,255,255,0.3},t="NONE OF YOUR FRIENDS ARE ONLINE"},
{i=206,p=17,k="L",n="DeviceConsole",img="R79",cx=14.5,cy=13.7,w=29,h=19},
{i=207,p=17,k="L",n="DevicePhone",img="R80",cx=14.5,cy=12.5,w=16,h=24}
}
local ASSETS = {R1="rbxassetid://116317270625202",R2="rbxassetid://72633571011221",R3="rbxassetid://106280752001416",R4="rbxassetid://128327895554695",R5="rbxassetid://90817276109139",R7="rbxassetid://109502349899571",R8="rbxassetid://94053381285091",R9="rbxassetid://137942240104517",R10="rbxassetid://86091847676060",R11="rbxassetid://140053528854235",R12="rbxassetid://140053528854235",R13="rbxassetid://140053528854235",R14="rbxassetid://136597290602501",R15="rbxassetid://82841507766562",R16="rbxassetid://72085849639913",R17="rbxassetid://128154381577431",R18="rbxassetid://114170752343596",R19="rbxassetid://128266811252223",R20="rbxassetid://124369809977952",R21="rbxassetid://108657745913656",R22="rbxassetid://128046502741207",R23="rbxassetid://111689184858575",R24="rbxassetid://117094839111853",R25="rbxassetid://83998039154850",R26="rbxassetid://73178510449084",R27="rbxassetid://83998039154850",R28="rbxassetid://73178510449084",R29="rbxassetid://83998039154850",R30="rbxassetid://73178510449084",R31="rbxassetid://83998039154850",R32="rbxassetid://73178510449084",R33="rbxassetid://83998039154850",R34="rbxassetid://73178510449084",R35="rbxassetid://111689184858575",R36="rbxassetid://106958351856520",R37="rbxassetid://83998039154850",R38="rbxassetid://73178510449084",R39="rbxassetid://111689184858575",R40="rbxassetid://115575330074291",R41="rbxassetid://83998039154850",R42="rbxassetid://73178510449084",R43="rbxassetid://111689184858575",R44="rbxassetid://139810045471561",R45="rbxassetid://83998039154850",R46="rbxassetid://73178510449084",R47="rbxassetid://111689184858575",R48="rbxassetid://111791491857206",R49="rbxassetid://83998039154850",R50="rbxassetid://73178510449084",R51="rbxassetid://111689184858575",R52="rbxassetid://115758123764519",R53="rbxassetid://83998039154850",R54="rbxassetid://73178510449084",R55="rbxassetid://111689184858575",R56="rbxassetid://108529562515537",R57="rbxassetid://83998039154850",R58="rbxassetid://73178510449084",R59="rbxassetid://111689184858575",R60="rbxassetid://85098039805710",R61="rbxassetid://83998039154850",R62="rbxassetid://73178510449084",R63="rbxassetid://111689184858575",R64="rbxassetid://77086256803967",R65="rbxassetid://83998039154850",R66="rbxassetid://73178510449084",R67="rbxassetid://111689184858575",R68="rbxassetid://104867135533268",R69="rbxassetid://83998039154850",R70="rbxassetid://73178510449084",R71="rbxassetid://111689184858575",R72="rbxassetid://96935996752899",R73="rbxassetid://83998039154850",R74="rbxassetid://73178510449084",R75="rbxassetid://111689184858575",R76="rbxassetid://95613018818729",R77="rbxassetid://83998039154850",R78="rbxassetid://73178510449084",R79="rbxassetid://76935926980228",R80="rbxassetid://139078515978718"}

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
