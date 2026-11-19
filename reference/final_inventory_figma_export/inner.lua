-- FInalInventory (1606:1144) inner check (Studio Edit mode): lays a copy of the draft's Screen out at 1920x1080 and
-- compares every planned part (plan.lua, served next to this file) with its Figma box, plus the
-- Shadow / Text pair inside each text frame.
-- plan.lua is embedded (Studio's HttpService can't reach localhost on 2026-11-04)
local PLAN = {
{i=1,p=0,k="F",n="SplatsBehind",cx=975.6,cy=571.3,w=1591.1,h=858.8},
{i=2,p=1,k="L",n="TopRight",img="R1",cx=1519.95,cy=71.1,w=120,h=120,r=-12,tint={73,243,101}},
{i=3,p=1,k="L",n="BottomRight",img="R2",cx=639.95,cy=771.1,w=159,h=150,r=-10,tint={73,243,101}},
{i=4,p=1,k="L",n="BottomLeft",img="R3",cx=81.95,cy=754.1,w=130,h=130,r=18,tint={73,243,101}},
{i=5,p=0,k="F",n="Empty",v=0,cx=983,cy=515.3,w=387,h=182.5},
{i=6,p=5,k="T",n="Title",cx=193.5,cy=27.8,w=387,h=53.1,ts=53.1,t="No crates yet",tshadow={0,4,0,0,0,0.75}},
{i=7,p=5,k="T",n="Sub",cx=193.5,cy=82,w=414.2,h=27.7,ts=27.7,color={255,227,227,0},t="They'll be in the Shop when it opens"},
{i=8,p=5,k="B",n="ShopBtn",cx=193.5,cy=151.3,w=198.8,h=62.5},
{i=9,p=8,k="L",n="Art",img="R4",cx=99.5,cy=36.5,w=216,h=80},
{i=10,p=8,k="T",n="Label",cx=99.4,cy=31,w=150,h=35.8,ts=35.8,t="SHOP"},
{i=11,p=0,k="F",n="Popup",cx=1008,cy=515.1,w=704,h=376.2},
{i=12,p=11,k="L",n="Box",img="R5",cx=318,cy=226.3,w=661,h=334},
{i=13,p=11,k="B",n="CloseBtn",cx=636.5,cy=67.5,w=135,h=135},
{i=14,p=13,k="L",n="Art",img="R6",cx=67.5,cy=67.5,w=117.682,h=115.359,r=-10.41,tint={243,73,73}},
{i=15,p=13,k="T",n="X",cx=68.2,cy=67.3,w=29.8,h=40.4,ts=40.4,t="X"},
{i=16,p=11,k="L",n="Art",cx=326.9,cy=213.5,w=147.8,h=145,fill="55fd3ef6:FILL",img="R7"},
{i=17,p=11,k="T",n="Owned",cx=330.6,cy=259.2,w=120,h=40.4,ts=40.4,color={207,207,207,0},t="x7"},
{i=18,p=11,k="T",n="Title",cx=334.5,cy=107.2,w=500,h=46.2,ts=46.2,t="Koi Crate"},
{i=19,p=11,k="B",n="ContentsBtn",cx=135.5,cy=322.5,w=159,h=50},
{i=20,p=19,k="L",n="Art",img="R8",cx=79.5,cy=29,w=173,h=64},
{i=21,p=19,k="T",n="Label",cx=79,cy=25,w=139.7,h=28.9,ts=28.9,t="CONTENTS"},
{i=22,p=11,k="F",n="Desc",v=0,cx=135.5,cy=322.5,w=159,h=50},
{i=23,p=22,k="L",n="Bg",tint={46,46,46},img="R9",cx=79.5,cy=25,w=161,h=52},
{i=24,p=22,k="T",n="Label",cx=79.5,cy=25,w=115,h=34,ts=18.5,multi=1,color={207,207,207,0},t="Doubles coins\n30 min each use"},
{i=25,p=11,k="F",n="Open1Selected",v=0,cx=281.4,cy=325.3,w=148.8,h=125.7,r=-2},
{i=26,p=25,k="L",n="Art",img="R10",cx=109.5,cy=64,w=89,h=64},
{i=27,p=25,k="L",n="Texture",img="R11",cx=109.5,cy=60,w=77,h=52},
{i=28,p=25,k="T",n="Label",cx=109.5,cy=60,w=64,h=28.9,ts=28.9,t="x1"},
{i=29,p=25,k="L",n="Splat",img="R12",cx=62.84,cy=62.89,w=81.333,h=79.727,r=-30.5,tint={73,243,101}},
{i=30,p=11,k="B",n="Open1",cx=316.5,cy=322.5,w=75,h=50},
{i=31,p=30,k="L",n="Art",img="R13",cx=37.5,cy=29,w=89,h=64},
{i=32,p=30,k="T",n="Label",cx=37.5,cy=25,w=64,h=28.9,ts=28.9,t="x1"},
{i=33,p=11,k="F",n="Open2Selected",v=0,cx=416,cy=325.3,w=144,h=119.7},
{i=34,p=33,k="L",n="Art",img="R14",cx=106.5,cy=61,w=89,h=64},
{i=35,p=33,k="L",n="Texture",img="R15",cx=106.5,cy=57,w=77,h=52},
{i=36,p=33,k="T",n="Label",cx=106,cy=57,w=64,h=28.9,ts=28.9,t="x5"},
{i=37,p=33,k="L",n="Splat",img="R16",cx=59.84,cy=59.87,w=81.333,h=79.727,r=-30.5,tint={73,243,101}},
{i=38,p=11,k="F",n="Open3Selected",v=0,cx=480,cy=325.3,w=144,h=119.7},
{i=39,p=38,k="L",n="Art",img="R17",cx=106.5,cy=61,w=89,h=64},
{i=40,p=38,k="L",n="Texture",img="R18",cx=106.5,cy=57,w=77,h=52},
{i=41,p=38,k="T",n="Label",cx=106.5,cy=57,w=64,h=28.9,ts=28.9,t="x7"},
{i=42,p=38,k="L",n="Splat",img="R19",cx=59.84,cy=59.87,w=81.333,h=79.727,r=-30.5,tint={73,243,101}},
{i=43,p=11,k="B",n="Open2",cx=415.5,cy=322.5,w=75,h=50},
{i=44,p=43,k="L",n="Art",img="R20",cx=37.5,cy=29,w=89,h=64},
{i=45,p=43,k="T",n="Label",cx=37,cy=25,w=64,h=28.9,ts=28.9,t="x5"},
{i=46,p=11,k="B",n="Open3",cx=514.5,cy=322.5,w=75,h=50},
{i=47,p=46,k="L",n="Art",img="R21",cx=37.5,cy=29,w=89,h=64},
{i=48,p=46,k="T",n="Label",cx=37.5,cy=25,w=64,h=28.9,ts=28.9,t="x7"},
{i=49,p=11,k="F",n="ContentsSelected",v=0,cx=160.9,cy=333.1,w=210.7,h=84.7,r=-2},
{i=50,p=49,k="L",n="Art",img="R22",cx=129.4,cy=40.8,w=174,h=64},
{i=51,p=49,k="L",n="Texture",img="R23",cx=129.4,cy=36.8,w=162,h=52},
{i=52,p=49,k="L",n="Splat",img="R24",cx=43.18,cy=42.36,w=60.312,h=57.177,r=-28.99,tint={90,178,255}},
{i=53,p=49,k="T",n="Label",cx=129.3,cy=37.5,w=139.7,h=28.9,ts=28.9,t="CONTENTS"},
{i=54,p=0,k="F",n="Background",cx=960,cy=540,w=1920,h=1080},
{i=55,p=54,k="F",n="BaseColor",cx=960,cy=540,w=1920,h=1080,bg={255,92,92,0}},
{i=56,p=54,k="L",n="Pattern",img="R25",cx=960,cy=540,w=1920,h=1080},
{i=57,p=0,k="F",n="Grid",cx=960,cy=540,w=1492,h=762},
{i=58,p=57,k="F",n="Row1",cx=746,cy=190.5,w=1492,h=381},
{i=59,p=58,k="B",n="Card1",cx=158,cy=190.5,w=316,h=381},
{i=60,p=59,k="L",n="Plate",tint={120,68,190},img="R26",cx=181,cy=213.5,w=272,h=337},
{i=61,p=59,k="L",n="Face",img="R27",cx=181,cy=215.5,w=276,h=341},
{i=62,p=59,k="L",n="Shade",img="R28",cx=181,cy=213.5,w=264,h=329},
{i=63,p=59,k="F",n="Count",cx=50,cy=50,w=100,h=100},
{i=64,p=63,k="L",n="Art",img="R29",cx=50,cy=50,w=87.172,h=85.451,r=-10.41,tint={73,243,101}},
{i=65,p=63,k="T",n="Label",cx=50.5,cy=50,w=70,h=28.9,ts=28.9,t="x12"},
{i=66,p=59,k="T",n="ItemName",cx=181,cy=311.5,w=250,h=23.8,ts=23.8,t="Cosmic Vault Crate"},
{i=67,p=59,k="T",n="Subtitle",cx=181,cy=333.1,w=250,h=17.4,ts=17.4,color={207,207,207,0},t="Weapon Skin Crate"},
{i=68,p=59,k="L",n="Art",cx=180.9,cy=214.5,w=147.8,h=145,fill="304a46f9:FILL",img="R30"},
{i=69,p=58,k="B",n="Card2",cx=452,cy=190.5,w=316,h=381},
{i=70,p=69,k="L",n="Plate",tint={197,140,60},img="R31",cx=181,cy=213.5,w=272,h=337},
{i=71,p=69,k="L",n="Face",img="R32",cx=181,cy=215.5,w=276,h=341},
{i=72,p=69,k="L",n="Shade",img="R33",cx=181,cy=213.5,w=264,h=329},
{i=73,p=69,k="L",n="Texture",img="R34",cx=181,cy=213.5,w=264,h=329},
{i=74,p=69,k="F",n="Count",cx=50,cy=50,w=100,h=100},
{i=75,p=74,k="L",n="Art",img="R35",cx=50,cy=50,w=87.172,h=85.451,r=-10.41,tint={73,243,101}},
{i=76,p=74,k="T",n="Label",cx=50.5,cy=50,w=70,h=28.9,ts=28.9,t="x7"},
{i=77,p=69,k="T",n="ItemName",cx=181,cy=311.5,w=250,h=23.8,ts=23.8,t="Koi Crate"},
{i=78,p=69,k="T",n="Subtitle",cx=181,cy=333.1,w=250,h=17.4,ts=17.4,color={207,207,207,0},t="Weapon Skin Crate"},
{i=79,p=69,k="L",n="Art",cx=180.9,cy=214.5,w=147.8,h=145,fill="55fd3ef6:FILL",img="R36"},
{i=80,p=58,k="B",n="Card3",cx=746,cy=190.5,w=316,h=381},
{i=81,p=80,k="L",n="Plate",tint={68,190,90},img="R37",cx=181,cy=213.5,w=272,h=337},
{i=82,p=80,k="L",n="Face",img="R38",cx=181,cy=215.5,w=276,h=341},
{i=83,p=80,k="L",n="Shade",img="R39",cx=181,cy=213.5,w=264,h=329},
{i=84,p=80,k="T",n="ItemName",cx=181,cy=311.5,w=250,h=23.8,ts=23.8,t="Neon Arcade Crate"},
{i=85,p=80,k="T",n="Subtitle",cx=181,cy=333.1,w=250,h=17.4,ts=17.4,color={207,207,207,0},t="Weapon Skin Crate"},
{i=86,p=80,k="F",n="Count",cx=50,cy=50,w=100,h=100},
{i=87,p=86,k="L",n="Art",img="R40",cx=50,cy=50,w=87.172,h=85.451,r=-10.41,tint={73,243,101}},
{i=88,p=86,k="T",n="Label",cx=50.5,cy=50,w=70,h=28.9,ts=28.9,t="x3"},
{i=89,p=80,k="L",n="Art",cx=180.9,cy=214.5,w=147.8,h=145,fill="9bb6fe21:FILL",img="R41"},
{i=90,p=58,k="B",n="Card4",cx=1040,cy=190.5,w=316,h=381},
{i=91,p=90,k="L",n="Plate",tint={77,77,77},img="R42",cx=181,cy=213.5,w=272,h=337},
{i=92,p=90,k="L",n="Face",img="R43",cx=181,cy=215.5,w=276,h=341},
{i=93,p=90,k="L",n="Shade",img="R44",cx=181,cy=213.5,w=264,h=329},
{i=94,p=90,k="T",n="ItemName",cx=181,cy=311.5,w=250,h=23.8,ts=23.8,t="Street Paint Crate"},
{i=95,p=90,k="T",n="Subtitle",cx=181,cy=333.1,w=250,h=17.4,ts=17.4,color={207,207,207,0},t="Weapon Skin Crate"},
{i=96,p=90,k="F",n="Count",cx=50,cy=50,w=100,h=100},
{i=97,p=96,k="L",n="Art",img="R45",cx=50,cy=50,w=87.172,h=85.451,r=-10.41,tint={73,243,101}},
{i=98,p=96,k="T",n="Label",cx=50.5,cy=50,w=70,h=28.9,ts=28.9,t="x1"},
{i=99,p=90,k="L",n="Art",cx=180.9,cy=214.5,w=147.8,h=145,fill="f600a6b0:FILL",img="R46"},
{i=100,p=58,k="B",n="Card5",cx=1334,cy=190.5,w=316,h=381},
{i=101,p=100,k="L",n="Plate",tint={68,103,190},img="R47",cx=181,cy=213.5,w=272,h=337},
{i=102,p=100,k="L",n="Face",img="R48",cx=181,cy=215.5,w=276,h=341},
{i=103,p=100,k="L",n="Shade",img="R49",cx=181,cy=213.5,w=264,h=329},
{i=104,p=100,k="T",n="ItemName",cx=181,cy=311.5,w=250,h=23.8,ts=23.8,t="2× XP Boost"},
{i=105,p=100,k="T",n="Subtitle",cx=181,cy=333.1,w=250,h=17.4,ts=17.4,color={207,207,207,0},t="Doubles XP for 30 min"},
{i=106,p=100,k="F",n="Count",cx=50,cy=50,w=100,h=100},
{i=107,p=106,k="L",n="Art",img="R50",cx=50,cy=50,w=87.172,h=85.451,r=-10.41,tint={73,243,101}},
{i=108,p=106,k="T",n="Label",cx=50.5,cy=50,w=70,h=28.9,ts=28.9,t="x2"},
{i=109,p=100,k="L",n="Art",cx=180.9,cy=214.5,w=147.8,h=145,fill="3ca373c7:FILL",img="R51"},
{i=110,p=57,k="F",n="Row2",cx=305,cy=571.5,w=610,h=381},
{i=111,p=110,k="B",n="Card6",cx=158,cy=190.5,w=316,h=381},
{i=112,p=111,k="L",n="Plate",tint={68,103,190},img="R52",cx=181,cy=213.5,w=272,h=337},
{i=113,p=111,k="L",n="Face",img="R53",cx=181,cy=215.5,w=276,h=341},
{i=114,p=111,k="L",n="Shade",img="R54",cx=181,cy=213.5,w=264,h=329},
{i=115,p=111,k="F",n="Count",cx=50,cy=50,w=100,h=100},
{i=116,p=115,k="L",n="Art",img="R55",cx=50,cy=50,w=87.172,h=85.451,r=-10.41,tint={73,243,101}},
{i=117,p=115,k="T",n="Label",cx=50.5,cy=50,w=70,h=28.9,ts=28.9,t="x5"},
{i=118,p=111,k="T",n="ItemName",cx=181,cy=311.5,w=250,h=23.8,ts=23.8,t="2× Coin Boost"},
{i=119,p=111,k="T",n="Subtitle",cx=181,cy=333.1,w=250,h=17.4,ts=17.4,color={207,207,207,0},t="Doubles coins for 30 min"},
{i=120,p=111,k="L",n="Art",cx=180.9,cy=214.5,w=147.8,h=145,fill="88132c9e:FILL",img="R56"},
{i=121,p=110,k="B",n="Card7",cx=452,cy=190.5,w=316,h=381},
{i=122,p=121,k="L",n="Plate",tint={68,103,190},img="R57",cx=181,cy=213.5,w=272,h=337},
{i=123,p=121,k="L",n="Face",img="R58",cx=181,cy=215.5,w=276,h=341},
{i=124,p=121,k="L",n="Shade",img="R59",cx=181,cy=213.5,w=264,h=329},
{i=125,p=121,k="F",n="Count",cx=50,cy=50,w=100,h=100},
{i=126,p=125,k="L",n="Art",img="R60",cx=50,cy=50,w=87.172,h=85.451,r=-10.41,tint={73,243,101}},
{i=127,p=125,k="T",n="Label",cx=50.5,cy=50,w=70,h=28.9,ts=28.9,t="x1"},
{i=128,p=121,k="T",n="ItemName",cx=181,cy=311.5,w=250,h=23.8,ts=23.8,t="Quest Reroll"},
{i=129,p=121,k="T",n="Subtitle",cx=181,cy=333.1,w=250,h=17.4,ts=17.4,color={207,207,207,0},t="Swaps a weekly quest"},
{i=130,p=121,k="L",n="Art",cx=180.9,cy=214.5,w=147.8,h=145,fill="8648c807:FILL",img="R61"},
{i=131,p=110,k="B",n="Card8",v=0,cx=746,cy=190.5,w=316,h=381},
{i=132,p=131,k="L",n="Plate",tint={68,103,190},img="R62",cx=181,cy=213.5,w=272,h=337},
{i=133,p=131,k="L",n="Face",img="R63",cx=181,cy=215.5,w=276,h=341},
{i=134,p=131,k="L",n="Shade",img="R64",cx=181,cy=213.5,w=264,h=329},
{i=135,p=131,k="T",n="ItemName",cx=181,cy=311.5,w=250,h=23.8,ts=23.8,t="Koi Crate"},
{i=136,p=131,k="T",n="Subtitle",cx=181,cy=333.1,w=250,h=17.4,ts=17.4,color={207,207,207,0},t="Weapon Skin Crate"},
{i=137,p=131,k="F",n="Count",cx=50,cy=50,w=100,h=100},
{i=138,p=137,k="L",n="Art",img="R65",cx=50,cy=50,w=87.172,h=85.451,r=-10.41,tint={73,243,101}},
{i=139,p=137,k="T",n="Label",cx=50.5,cy=50,w=70,h=28.9,ts=28.9,t="x1"},
{i=140,p=131,k="L",n="Art",cx=180.9,cy=214.5,w=147.8,h=145,fill="55fd3ef6:FILL",img="R66"},
{i=141,p=110,k="B",n="Card9",v=0,cx=1040,cy=190.5,w=316,h=381},
{i=142,p=141,k="L",n="Plate",tint={120,68,190},img="R67",cx=181,cy=213.5,w=272,h=337},
{i=143,p=141,k="L",n="Face",img="R68",cx=181,cy=215.5,w=276,h=341},
{i=144,p=141,k="L",n="Shade",img="R69",cx=181,cy=213.5,w=264,h=329},
{i=145,p=141,k="T",n="ItemName",cx=181,cy=311.5,w=250,h=23.8,ts=23.8,t="Koi Crate"},
{i=146,p=141,k="T",n="Subtitle",cx=181,cy=333.1,w=250,h=17.4,ts=17.4,color={207,207,207,0},t="Weapon Skin Crate"},
{i=147,p=141,k="F",n="Count",cx=50,cy=50,w=100,h=100},
{i=148,p=147,k="L",n="Art",img="R70",cx=50,cy=50,w=87.172,h=85.451,r=-10.41,tint={73,243,101}},
{i=149,p=147,k="T",n="Label",cx=50.5,cy=50,w=70,h=28.9,ts=28.9,t="x1"},
{i=150,p=141,k="L",n="Art",cx=180.9,cy=214.5,w=147.8,h=145,fill="55fd3ef6:FILL",img="R71"},
{i=151,p=110,k="B",n="Card10",v=0,cx=1334,cy=190.5,w=316,h=381},
{i=152,p=151,k="L",n="Plate",tint={197,140,60},img="R72",cx=181,cy=213.5,w=272,h=337},
{i=153,p=151,k="L",n="Face",img="R73",cx=181,cy=215.5,w=276,h=341},
{i=154,p=151,k="L",n="Shade",img="R74",cx=181,cy=213.5,w=264,h=329},
{i=155,p=151,k="L",n="Texture",img="R75",cx=181,cy=213.5,w=264,h=329},
{i=156,p=151,k="T",n="ItemName",cx=181,cy=311.5,w=250,h=23.8,ts=23.8,t="Koi Crate"},
{i=157,p=151,k="T",n="Subtitle",cx=181,cy=333.1,w=250,h=17.4,ts=17.4,color={207,207,207,0},t="Weapon Skin Crate"},
{i=158,p=151,k="F",n="Count",cx=50,cy=50,w=100,h=100},
{i=159,p=158,k="L",n="Art",img="R76",cx=50,cy=50,w=87.172,h=85.451,r=-10.41,tint={73,243,101}},
{i=160,p=158,k="T",n="Label",cx=50.5,cy=50,w=70,h=28.9,ts=28.9,t="x1"},
{i=161,p=151,k="L",n="Art",cx=180.9,cy=214.5,w=147.8,h=145,fill="55fd3ef6:FILL",img="R77"},
{i=162,p=0,k="F",n="Left",cx=149.7,cy=1011.7,w=265.3,h=83.5},
{i=163,p=162,k="B",n="BackBtn",cx=132.7,cy=41.7,w=265.3,h=83.5},
{i=164,p=163,k="L",n="Art",tint={255,61,94},img="R78",cx=133,cy=42,w=268,h=86},
{i=165,p=163,k="T",n="Label",cx=132.9,cy=42.2,w=128.8,h=46.2,ts=46.2,t="BACK"},
{i=166,p=0,k="F",n="Right",cx=1639,cy=54.5,w=450,h=61},
{i=167,p=166,k="F",n="Coins",cx=109,cy=31.8,w=218,h=49.6},
{i=168,p=167,k="L",n="Holder",imgT=0.1,tint={14,14,14},img="R79",cx=122.1,cy=24.8,w=195,h=45},
{i=169,p=167,k="B",n="PlusBtn",cx=196.7,cy=24.6,w=34.7,h=34.7},
{i=170,p=169,k="L",n="Art",img="R80",cx=17.5,cy=17.5,w=37,h=37},
{i=171,p=169,k="L",n="Plus",tint={26,26,26},img="R81",cx=17.6,cy=17.7,w=18,h=18},
{i=172,p=167,k="T",n="Amount",cx=110.3,cy=24.7,w=133.2,h=34.7,ts=34.7,t="999,999"},
{i=173,p=167,k="L",n="Icon",cx=24.8,cy=24.8,w=49.6,h=49.6,fill="268adc1d:FILL",img="R82"},
{i=174,p=166,k="F",n="Gems",cx=338,cy=30.5,w=224,h=61},
{i=175,p=174,k="L",n="Holder",imgT=0.1,tint={14,14,14},img="R83",cx=127.7,cy=31.1,w=196,h=46},
{i=176,p=174,k="B",n="PlusBtn",cx=200.4,cy=30.1,w=34.4,h=34.4},
{i=177,p=176,k="L",n="Art",img="R84",cx=17.5,cy=17.5,w=37,h=37},
{i=178,p=176,k="L",n="Plus",tint={26,26,26},img="R85",cx=17.6,cy=17.7,w=18,h=18},
{i=179,p=174,k="T",n="Amount",cx=115.7,cy=30.1,w=111.1,h=34.7,ts=34.7,t="999,999"},
{i=180,p=174,k="L",n="Icon",cx=30.5,cy=30.5,w=49.8,h=49.8,r=15,fill="bce7b4e2:SHEET",img="R86"}
}
local src = game.StarterGui.UI.Drafts.InventoryScreen_FinalImport
local probeGui = Instance.new("ScreenGui")
probeGui.Name = "ProbeInventoryScreen_FinalImportInner"
probeGui.Archivable = false
probeGui.IgnoreGuiInset = true
probeGui.Parent = game.StarterGui
local out
local ok, err = pcall(function()
	local box = Instance.new("Frame")
	box.Size = UDim2.fromOffset(1920, 1080)
	box.Position = UDim2.fromOffset(6000, 0)
	box.BackgroundTransparency = 1
	box.Parent = probeGui
	local screen = src.Screen:Clone()
	screen.Parent = box
	task.wait()
	task.wait()
	local origin = box.AbsolutePosition
	local made = { [0] = { inst = screen:FindFirstChild("Board") or screen, x = 0, y = 0, names = {} } }
	local worst, bad, missing, checked = 0, {}, {}, 0
	local function check(inst, x, y, w, h, label)
		local p, z = inst.AbsolutePosition - origin, inst.AbsoluteSize
		local d = math.max(math.abs(p.X - x), math.abs(p.Y - y), math.abs(z.X - w), math.abs(z.Y - h))
		checked += 1
		worst = math.max(worst, d)
		if d > 0.5 then
			table.insert(bad, string.format("%s %.1f px", label, d))
		end
	end
	for _, e in PLAN do
		local parent = made[e.p]
		local n = (parent.names[e.n] or 0) + 1 -- the builder's uniqueName
		parent.names[e.n] = n
		local name = if n == 1 then e.n else e.n .. n
		local inst = parent.inst:FindFirstChild(name)
		if not inst and e.p == 0 then
			inst = screen:FindFirstChild(name) -- Background was moved from the Board to the Screen (post_build)
		end
		if not inst then
			table.insert(missing, e.i .. ":" .. name)
			made[e.i] = { inst = parent.inst, x = 0, y = 0, names = {} }
			continue
		end
		local x, y = parent.x + e.cx - e.w / 2, parent.y + e.cy - e.h / 2
		if e.k ~= "D" then
			check(inst, x, y, e.w, e.h, inst:GetFullName():gsub("^.-Screen%.", ""))
		end
		if e.k == "T" and e.tshadow then
			check(inst.Text, x, y, e.w, e.h, name .. ".Text")
			check(inst.Shadow, x + e.tshadow[1], y + e.tshadow[2], e.w, e.h, name .. ".Shadow")
		end
		made[e.i] = { inst = inst, x = x, y = y, names = {} }
	end
	-- every picture has its image
	local blank = {}
	for _, d in screen:GetDescendants() do
		if d:IsA("ImageLabel") and d.Image == "" then
			table.insert(blank, (d:GetFullName():gsub("^.-Screen%.", "")))
		end
	end
	out = string.format("plan %d parts, %d boxes checked, worst %.2f px, over 0.5 px: %s | not found: %s | ImageLabels without image: %s",
		#PLAN, checked, worst, #bad > 0 and table.concat(bad, "; ", 1, math.min(#bad, 8)) or "none",
		#missing > 0 and table.concat(missing, ", ") or "none", #blank > 0 and table.concat(blank, ", ") or "none")
end)
probeGui:Destroy()
return if ok then out else "inner check failed: " .. tostring(err)
