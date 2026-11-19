--!nocheck
local META = {Screen="WeaponShopScreen_Page",Folder="Drafts",Center=true,Board=true,TextFrames=true,Insets="DeviceSafeInsets",Figma="1598:738 FinalShop (Splatoon UI > InkShot), runtime template (CONTRACT 3)",DW=1920,DH=2160}
local PLAN = {
{i=1,p=0,k="F",n="Background",bg={192,92,255,0},cx=960,cy=540,w=1920,h=1080},
{i=2,p=1,k="L",n="Pattern",img="K_PAT",cx=960,cy=540,w=1920,h=1080},
{i=3,p=0,k="F",n="Content",cx=960,cy=1080,w=1920,h=2160},
{i=4,p=3,k="F",n="SplatsBehind",cx=960,cy=1080,w=1920,h=2160},
{i=5,p=4,k="L",n="Splat1",tint={73,243,101},r=18,img="K_SPLAT",cx=1006,cy=141,w=190,h=190},
{i=6,p=4,k="L",n="Splat2",tint={73,243,101},r=0,img="K_SPLAT",cx=1866,cy=200,w=104,h=104},
{i=7,p=4,k="L",n="Splat3",tint={73,243,101},r=-10,img="K_SPLAT",cx=1828,cy=912,w=159,h=150},
{i=8,p=4,k="L",n="Splat4",tint={73,243,101},r=18,img="K_SPLAT",cx=124,cy=1221,w=190,h=190},
{i=9,p=4,k="L",n="Splat5",tint={73,243,101},r=0,img="K_SPLAT",cx=1866,cy=1280,w=104,h=104},
{i=10,p=4,k="L",n="Splat6",tint={73,243,101},r=-10,img="K_SPLAT",cx=1828,cy=1992,w=159,h=150},
{i=11,p=3,k="F",n="Featured",cx=516.84,cy=504.04,w=871.68,h=814.08},
{i=12,p=11,k="L",n="Base",img="K_FeatBase",cx=435.75,cy=416.5,w=908.5,h=851},
{i=13,p=11,k="L",n="Panel",img="K_FeatPanel",cx=435.25,cy=407,w=865.5,h=809},
{i=14,p=11,k="L",n="PanelShine",v=0,imgT=0.1,img="K_FeatPanelMask",cx=435.25,cy=407,w=865.5,h=809},
{i=15,p=11,k="L",n="SplatOnBorder",tint={73,243,101},r=40,img="K_SPLAT",cx=844,cy=603,w=120,h=120},
{i=16,p=11,k="L",n="KoiAK",r=-8,img="R77",cx=609.05,cy=247.95,w=480,h=241.6},
{i=17,p=11,k="L",n="KoiPistol",r=4,img="R78",cx=559.05,cy=527.95,w=300,h=268.5},
{i=18,p=11,k="F",n="FeaturedTag",cx=119.75,cy=60.75,w=176,h=40.1},
{i=19,p=18,k="L",n="Shape",img="R68",cx=88.5,cy=24.5,w=191,h=55},
{i=20,p=18,k="T",n="Label",cx=88,cy=20,w=190.6,h=23.1,ts=23.1,t="FEATURED"},
{i=21,p=11,k="T",n="Title",cx=246.35,cy=147.8,w=420,h=82.4,ts=82.4,ax="L",t="KOI"},
{i=22,p=11,k="T",n="Subtitle",cx=226.75,cy=208.1,w=380,h=34.9,ts=34.9,ax="L",color={242,178,74,0},t="SKIN BUNDLE"},
{i=23,p=11,k="F",n="RarityTag",cx=122.75,cy=259.7,w=176,h=40.1},
{i=24,p=23,k="L",n="Shape",img="R69",cx=88.5,cy=24.5,w=191,h=55},
{i=25,p=23,k="T",n="Label",cx=88,cy=20,w=190.6,h=23.1,ts=23.1,t="LEGENDARY"},
{i=26,p=11,k="T",n="Includes",cx=227.2,cy=304.55,w=380,h=19.8,ts=19.8,ax="L",color={180,180,180,0},t="INCLUDES INK AK • INK PISTOL SKINS"},
{i=27,p=11,k="F",n="Timer",cx=145.95,cy=742.55,w=215,h=45.1},
{i=28,p=27,k="F",n="Pill",bg={38,38,38,0},corner=22.56,cx=107.5,cy=22.6,w=215,h=45.1},
{i=29,p=27,k="L",n="Clock",tint={245,184,58},img="R70",cx=28.1,cy=22.4,w=25,h=25},
{i=30,p=27,k="T",n="Label",cx=128.8,cy=22.4,w=160,h=22.2,ts=22.2,ax="L",t="ENDS IN 2D 14H"},
{i=31,p=11,k="F",n="Price",cx=603.55,cy=728.25,w=417,h=98.8},
{i=32,p=31,k="B",n="BuyBtn",cx=179.5,cy=63.8,w=255,h=70},
{i=33,p=32,k="L",n="Face",tint={255,194,90},img="K_FACEF",cx=127.5,cy=39,w=269,h=84},
{i=34,p=32,k="L",n="SelectedFace",imgT=1,img="K_SELF",cx=127.5,cy=39,w=269,h=84},
{i=35,p=32,k="L",n="OwnedFace",v=0,tint={27,27,27},img="K_FACEF",cx=127.5,cy=39,w=269,h=84},
{i=36,p=32,k="L",n="Splat",tint={255,194,90},imgT=1,r=-41.39,img="K_SPLAT",cx=-3.4,cy=36.8,w=97.83,h=95.69},
{i=37,p=32,k="L",n="GemIcon",v=0,img="R81",cx=50,cy=35,w=40,h=40},
{i=38,p=32,k="T",n="Label",cx=127.5,cy=35.5,w=220,h=46.2,ts=46.2,color={0,0,0,0},t="R$ 799"},
{i=39,p=31,k="F",n="OldPrice",r=-8,cx=315.3,cy=16.1,w=58.9,h=39.3},
{i=40,p=39,k="T",n="Label",font="Montserrat:Black",cx=33,cy=19.6,w=59.1,h=25.1,ts=25.1,ax="L",color={138,138,138,0},t="1,149"},
{i=41,p=39,k="F",n="Strike",bg={138,138,138,0},cx=29.4,cy=19.8,w=53.2,h=2.9},
{i=42,p=31,k="F",n="Discount",cx=39.9,cy=26.1,w=79.7,h=32.6},
{i=43,p=42,k="L",n="Shape",tint={243,73,110},r=-2,img="R76",cx=40,cy=16.4,w=81,h=32},
{i=44,p=42,k="T",n="Label",r=-2,cx=39.91,cy=16.5,w=54.7,h=23.1,ts=23.1,t="-30%"},
{i=45,p=11,k="B",n="GiftBtn",v=0,cx=777.05,cy=742.65,w=70,h=70},
{i=46,p=45,k="L",n="Face",img="R74",cx=35.3,cy=40.8,w=89,h=89},
{i=47,p=45,k="L",n="Icon",img="R75",cx=35.1,cy=35.2,w=43,h=42},
{i=48,p=3,k="F",n="DailyDeals",cx=1437,cy=299.4,w=854,h=397.4},
{i=49,p=48,k="F",n="Header",cx=148.2,cy=20,w=289,h=40.1},
{i=50,p=49,k="L",n="Shape",img="R11",cx=144.5,cy=24.5,w=303,h=55},
{i=51,p=49,k="T",n="Label",cx=143.7,cy=19.5,w=260,h=23.1,ts=23.1,color={255,194,74,0},t="DAILY DEALS"},
{i=52,p=48,k="T",n="Refresh",cx=755.8,cy=22.6,w=189.5,h=23.1,ts=23.1,ax="L",color={226,204,255,0},t="REFRESH IN 5H 12M"},
{i=53,p=48,k="F",n="Cards",cx=430.8,cy=224.86,w=846.4,h=345.12},
{i=54,p=53,k="F",n="Slot1",cx=129.2,cy=172.56,w=258.4,h=345.12},
{i=55,p=53,k="F",n="Slot2",cx=423.2,cy=172.56,w=258.4,h=345.12},
{i=56,p=53,k="F",n="Slot3",cx=717.2,cy=172.56,w=258.4,h=345.12},
{i=57,p=3,k="F",n="CratesBoosts",cx=1433,cy=722.9,w=854,h=400.4},
{i=58,p=57,k="F",n="Header",cx=152.2,cy=20,w=289,h=40.1},
{i=59,p=58,k="L",n="Shape",img="R11",cx=144.5,cy=24.5,w=303,h=55},
{i=60,p=58,k="T",n="Label",cx=144.5,cy=19.5,w=260,h=23.1,ts=23.1,color={255,194,74,0},t="CRATES & BOOSTS"},
{i=61,p=57,k="F",n="Cards",cx=430.8,cy=227.86,w=846.4,h=345.12},
{i=62,p=61,k="F",n="Slot1",cx=129.2,cy=172.56,w=258.4,h=345.12},
{i=63,p=61,k="F",n="Slot2",cx=423.2,cy=172.56,w=258.4,h=345.12},
{i=64,p=61,k="F",n="Slot3",cx=717.2,cy=172.56,w=258.4,h=345.12},
{i=65,p=3,k="F",n="GemPacks",cx=996,cy=1379.6,w=1736,h=397.1},
{i=66,p=65,k="F",n="Header",cx=148.5,cy=20,w=289,h=40.1},
{i=67,p=66,k="L",n="Shape",img="R11",cx=144.5,cy=24.5,w=303,h=55},
{i=68,p=66,k="T",n="Label",cx=144.5,cy=19.5,w=260,h=23.1,ts=23.1,color={255,194,74,0},t="GEM PACKS"},
{i=69,p=65,k="F",n="Cards",cx=871.8,cy=224.51,w=1728.4,h=345.12},
{i=70,p=69,k="F",n="Slot1",cx=129.2,cy=172.56,w=258.4,h=345.12},
{i=71,p=69,k="F",n="Slot2",cx=423.2,cy=172.56,w=258.4,h=345.12},
{i=72,p=69,k="F",n="Slot3",cx=717.2,cy=172.56,w=258.4,h=345.12},
{i=73,p=69,k="F",n="Slot4",cx=1011.2,cy=172.56,w=258.4,h=345.12},
{i=74,p=69,k="F",n="Slot5",cx=1452.2,cy=172.56,w=552.4,h=345.12},
{i=75,p=3,k="F",n="CoinPacks",cx=996,cy=1803.1,w=1736,h=400.1},
{i=76,p=75,k="F",n="Header",cx=148.5,cy=20,w=289,h=40.1},
{i=77,p=76,k="L",n="Shape",img="R11",cx=144.5,cy=24.5,w=303,h=55},
{i=78,p=76,k="T",n="Label",cx=144.5,cy=19.5,w=260,h=23.1,ts=23.1,color={255,194,74,0},t="COIN PACKS"},
{i=79,p=75,k="F",n="Cards",cx=871.8,cy=227.51,w=1728.4,h=345.12},
{i=80,p=79,k="F",n="Slot1",cx=129.2,cy=172.56,w=258.4,h=345.12},
{i=81,p=79,k="F",n="Slot2",cx=423.2,cy=172.56,w=258.4,h=345.12},
{i=82,p=79,k="F",n="Slot3",cx=717.2,cy=172.56,w=258.4,h=345.12},
{i=83,p=79,k="F",n="Slot4",cx=1011.2,cy=172.56,w=258.4,h=345.12},
{i=84,p=79,k="F",n="Slot5",cx=1452.2,cy=172.56,w=552.4,h=345.12},
{i=85,p=0,k="F",n="Left",cx=149.7,cy=1011.7,w=265.3,h=83.5},
{i=86,p=85,k="B",n="BackBtn",cx=132.65,cy=41.75,w=265.3,h=83.5},
{i=87,p=86,k="L",n="Face",tint={255,61,94},img="R10",cx=133,cy=42,w=268,h=86},
{i=88,p=86,k="T",n="Label",cx=132.9,cy=42.2,w=200,h=46.2,ts=46.2,t="BACK"},
{i=89,p=0,k="F",n="Right",cx=1639,cy=54.5,w=450,h=61},
{i=90,p=89,k="F",n="Coins",cx=109,cy=31.8,w=218,h=49.6},
{i=91,p=90,k="L",n="Holder",tint={14,14,14},imgT=0.1,img="R7",cx=122.1,cy=24.8,w=195,h=45},
{i=92,p=90,k="B",n="PlusBtn",cx=196.7,cy=24.6,w=34.7,h=34.7},
{i=93,p=92,k="L",n="Art",img="R8",cx=17.5,cy=17.5,w=37,h=37},
{i=94,p=90,k="T",n="Count",cx=110.3,cy=24.7,w=133.2,h=34.7,ts=34.7,t="999,999"},
{i=95,p=90,k="L",n="Icon",img="R9",cx=24.8,cy=24.8,w=49.6,h=49.6},
{i=96,p=90,k="T",n="Gain",v=0,cx=79.9,cy=67.79,w=140,h=31.19,ts=31.19,ax="L",t="+500"},
{i=97,p=89,k="F",n="Gems",cx=338,cy=30.5,w=224,h=61},
{i=98,p=97,k="L",n="Holder",tint={14,14,14},imgT=0.1,img="R4",cx=127.7,cy=31.1,w=196,h=46},
{i=99,p=97,k="B",n="PlusBtn",cx=200.4,cy=30.1,w=34.4,h=34.4},
{i=100,p=99,k="L",n="Art",img="R5",cx=17.5,cy=17.5,w=37,h=37},
{i=101,p=97,k="T",n="Count",cx=115.7,cy=30.1,w=111.1,h=34.7,ts=34.7,t="999,999"},
{i=102,p=97,k="L",n="Icon",r=15,img="R6",cx=30.5,cy=30.5,w=49.8,h=49.8},
{i=103,p=97,k="T",n="Gain",v=0,cx=82.2,cy=73.8,w=140,h=31.19,ts=31.19,ax="L",t="+500"},
{i=104,p=0,k="F",n="ScrollBar",cx=1898,cy=581,w=10,h=938},
{i=105,p=104,k="F",n="Track",bg={20,8,40,0.82},corner=6,cx=5,cy=469,w=10,h=938},
{i=106,p=104,k="F",n="Thumb",bg={255,255,255,0.45},corner=6,cx=5,cy=234.5,w=10,h=469},
{i=107,p=0,k="F",n="FlyLayer",cx=960,cy=540,w=1920,h=1080},
{i=108,p=0,k="F",n="Pop",v=0,cx=960,cy=540,w=1920,h=1080},
{i=109,p=108,k="F",n="Dim",bg={10,4,24,1},cx=960,cy=540,w=1920,h=1080},
{i=110,p=108,k="F",n="GemConfirm",cx=960,cy=540,w=640,h=560},
{i=111,p=110,k="L",n="Panel",img="R79",cx=320,cy=284,w=656,h=576},
{i=112,p=110,k="T",n="Title",cx=319.99,cy=42.2,w=400,h=34.7,ts=34.7,color={255,194,74,0},t="BUY WITH GEMS"},
{i=113,p=110,k="F",n="Tile",cx=109,cy=161,w=150,h=150},
{i=114,p=113,k="F",n="Plate",bg={188,1,245,0},corner=16,cx=75,cy=75,w=150,h=150},
{i=115,p=113,k="F",n="Face",corner=16,cx=75,cy=75,w=150,h=150},
{i=116,p=113,k="L",n="Item",img="R80",cx=75,cy=75,w=130,h=130},
{i=117,p=110,k="T",n="Name",cx=406,cy=119.4,w=400,h=37,ts=37,ax="L",t="Cosmic Vault Crate"},
{i=118,p=110,k="T",n="Sub",cx=406.05,cy=157.3,w=400,h=25.4,ts=25.4,ax="L",color={207,207,207,0},t="Epic · Weapon Skin Crate"},
{i=119,p=110,k="F",n="Price",cx=256.5,cy=204,w=101,h=40},
{i=120,p=119,k="L",n="GemIcon",img="R81",cx=20,cy=20,w=40,h=40},
{i=121,p=119,k="T",n="Label",cx=78.1,cy=19.4,w=60.2,h=37,ts=37,ax="L",color={255,194,90,0},t="600"},
{i=122,p=110,k="F",n="Odds",cx=281.3,cy=348.5,w=494.6,h=185},
{i=123,p=122,k="T",n="Title",cx=32.2,cy=13.3,w=64.4,h=25.4,ts=25.4,ax="L",color={255,194,74,0},t="ODDS"},
{i=124,p=122,k="F",n="List",cx=247.3,cy=111.5,w=494.6,h=147},
{i=125,p=110,k="B",n="CancelBtn",cx=159,cy=498,w=250,h=60},
{i=126,p=125,k="L",n="Face",img="R82",cx=125,cy=34,w=266,h=76},
{i=127,p=125,k="T",n="Label",cx=125,cy=29.9,w=200,h=32.3,ts=32.3,t="CANCEL"},
{i=128,p=110,k="B",n="BuyBtn",cx=481,cy=498,w=250,h=60},
{i=129,p=128,k="L",n="Face",img="R83",cx=125,cy=34,w=266,h=76},
{i=130,p=128,k="L",n="GemIcon",img="R84",cx=73,cy=30,w=36,h=36},
{i=131,p=128,k="T",n="Label",cx=157,cy=30.2,w=120,h=34.7,ts=34.7,ax="L",color={0,0,0,0},t="600"},
{i=132,p=108,k="F",n="GiftPicker",cx=960,cy=540,w=620,h=660},
{i=133,p=132,k="L",n="Panel",img="R85",cx=310,cy=334,w=636,h=676},
{i=134,p=132,k="T",n="Title",cx=310.05,cy=42.2,w=400,h=34.7,ts=34.7,color={255,194,74,0},t="SEND A GIFT"},
{i=135,p=132,k="T",n="Sub",cx=310.02,cy=79.3,w=400,h=25.4,ts=25.4,color={207,207,207,0},t="Lotus · R$ 279"},
{i=136,p=132,k="F",n="Search",cx=310,cy=134,w=560,h=52},
{i=137,p=136,k="F",n="Box",bg={14,14,14,0},corner=12,cx=280,cy=26,w=560,h=52},
{i=138,p=136,k="F",n="Icon",cx=29.7,cy=27.2,w=21.4,h=24.5},
{i=139,p=138,k="F",n="Lens",corner=-1,stroke={138,138,138,0,2.6,"I"},cx=8.5,cy=8.5,w=17,h=17},
{i=140,p=138,k="F",n="Stick",r=45,bg={138,138,138,0},corner=1.5,cx=17.1,cy=20.2,w=9,h=3},
{i=141,p=132,k="F",n="List",cx=310,cy=342,w=560,h=332},
{i=142,p=132,k="T",n="Status",v=0,cx=310,cy=342,w=520,h=25.4,ts=25.4,color={154,154,154,0},t="No players found"},
{i=143,p=132,k="B",n="CancelBtn",cx=310,cy=598,w=250,h=60},
{i=144,p=143,k="L",n="Face",img="R82",cx=125,cy=34,w=266,h=76},
{i=145,p=143,k="T",n="Label",cx=125,cy=29.9,w=200,h=32.3,ts=32.3,t="CANCEL"},
{i=146,p=108,k="F",n="Toast",cx=960,cy=923,w=760,h=86},
{i=147,p=146,k="L",n="Panel",img="R87",cx=380.5,cy=47,w=777,h=102},
{i=148,p=146,k="L",n="Icon",img="R88",cx=48,cy=43,w=68,h=68},
{i=149,p=146,k="T",n="Line1",cx=336,cy=22.3,w=480,h=31.2,ts=31.2,ax="L",t="+1 Cosmic Vault Crate"},
{i=150,p=146,k="T",n="Line2",cx=335.95,cy=55.5,w=480,h=22,ts=22,ax="L",color={207,207,207,0},t="added to your Inventory"},
{i=151,p=146,k="B",n="ActionBtn",cx=670,cy=43,w=140,h=52},
{i=152,p=151,k="L",n="Face",tint={255,194,90},img="R89",cx=70,cy=26,w=142,h=54},
{i=153,p=151,k="T",n="Label",cx=70,cy=26.2,w=120,h=30,ts=30,color={0,0,0,0},t="OPEN"},
{i=154,p=108,k="F",n="Bubble",cx=1406.7,cy=807,w=300,h=50},
{i=155,p=154,k="F",n="Shape",bg={21,21,21,0},corner=12,shadows={{0,4,7,0,0,0,0,0.55,0}},cx=150,cy=25,w=300,h=50},
{i=156,p=154,k="T",n="Label",cx=150,cy=25,w=280,h=27.7,ts=27.7,t="Need 300 more gems"},
{i=157,p=0,k="F",n="FocusRing",v=0,corner=16,stroke={255,255,255,0,4,"O"},cx=655.55,cy=839.65,w=271,h=86},
{i=158,p=157,k="F",n="Glow",corner=20,stroke={73,243,101,0.55,10,"O"},cx=135.5,cy=43,w=279,h=94},
{i=159,p=157,k="F",n="GlyphA",bg={63,179,79,0},corner=-1,shadows={{0,3,0,0,0,0,0,0.55,0}},cx=301,cy=43,w=40,h=40},
{i=160,p=159,k="T",n="Label",cx=20,cy=20,w=30,h=24,ts=24,t="A"},
{i=161,p=157,k="F",n="GlyphX",bg={58,123,213,0},corner=-1,shadows={{0,3,0,0,0,0,0,0.55,0}},cx=349,cy=43,w=40,h=40},
{i=162,p=161,k="T",n="Label",cx=20,cy=20,w=30,h=24,ts=24,t="X"},
{i=163,p=157,k="F",n="GlyphY",bg={226,177,0,0},corner=-1,shadows={{0,3,0,0,0,0,0,0.55,0}},cx=397,cy=43,w=40,h=40},
{i=164,p=163,k="T",n="Label",cx=20,cy=20,w=30,h=24,ts=24,t="Y"},
{i=165,p=0,k="F",n="Templates",v=0,cx=960,cy=540,w=1920,h=1080},
{i=166,p=165,k="F",n="Card",cx=309.2,cy=232.56,w=258.4,h=345.12},
{i=167,p=166,k="L",n="Plate",img="K_Plate_Epic",cx=129.25,cy=172.75,w=260.5,h=347.5},
{i=168,p=166,k="F",n="Face",cx=129.16,cy=172.54,w=250.73,h=336.88},
{i=169,p=168,k="L",n="Art",img="K_Face_Epic",cx=122.55,cy=170.4,w=270.5,h=351},
{i=170,p=168,k="L",n="Item",img="R17",cx=125.4,cy=128,w=238,h=88.2},
{i=171,p=166,k="F",n="Tag",cx=71.6,cy=27.5,w=105,h=31},
{i=172,p=171,k="L",n="Shape",img="R24",cx=52.5,cy=19.5,w=119,h=45},
{i=173,p=171,k="T",n="Label",cx=52.5,cy=15.5,w=115.3,h=23.1,ts=23.1,t="EPIC"},
{i=174,p=166,k="T",n="Name",cx=129.22,cy=224.7,w=230,h=23.8,ts=23.8,t="Golden Carp"},
{i=175,p=166,k="T",n="Sub",cx=129.26,cy=251.3,w=230,h=17.4,ts=17.4,color={207,207,207,0},t="Ink Sniper skin"},
{i=176,p=166,k="B",n="BuyBtn",cx=99.5,cy=291.8,w=163.2,h=51.5},
{i=177,p=176,k="L",n="Face",tint={255,194,90},img="K_FACEC2",cx=82,cy=30,w=178,h=66},
{i=178,p=176,k="L",n="SelectedFace",imgT=1,img="K_SELC2",cx=82,cy=30,w=178,h=66},
{i=179,p=176,k="L",n="OwnedFace",v=0,tint={27,27,27},img="K_FACEC2",cx=82,cy=30,w=178,h=66},
{i=180,p=176,k="L",n="Splat",tint={255,194,90},imgT=1,r=-33.57,img="K_SPLAT",cx=-6.5,cy=25.1,w=70,h=73.02},
{i=181,p=176,k="L",n="GemIcon",v=0,img="R36",cx=53.1,cy=26.1,w=34,h=34},
{i=182,p=176,k="T",n="Label",cx=81.6,cy=26.1,w=140,h=34.7,ts=34.7,color={0,0,0,0},t="R$ 349"},
{i=183,p=166,k="B",n="GiftBtn",v=0,cx=214.8,cy=291.8,w=51.5,h=51.5},
{i=184,p=183,k="L",n="Face",img="R22",cx=26,cy=30,w=66,h=66},
{i=185,p=183,k="L",n="Icon",img="R23",cx=26.3,cy=26.2,w=33,h=32},
{i=186,p=166,k="F",n="CountSplat",v=0,cx=3.9,cy=3.9,w=95.7,h=95.7},
{i=187,p=186,k="L",n="Shape",tint={73,243,101},r=-10.41,img="K_SPLAT",cx=47.86,cy=47.85,w=83.42,h=81.78},
{i=188,p=186,k="T",n="Label",cx=46.9,cy=47.9,w=35.8,h=33.2,ts=33.2,t="x5"},
{i=189,p=165,k="F",n="CardWide",cx=1036.2,cy=232.56,w=552.4,h=345.12},
{i=190,p=189,k="L",n="Plate",img="K_PlateWide_Rare",cx=276.2,cy=172.75,w=555,h=347.5},
{i=191,p=189,k="F",n="Face",cx=276.17,cy=172.54,w=544.73,h=336.88},
{i=192,p=191,k="L",n="Art",img="K_FaceWide_Rare",cx=269.75,cy=170.4,w=564.5,h=351},
{i=193,p=191,k="L",n="Item",img="R55",cx=180.15,cy=166.05,w=336,h=226},
{i=194,p=189,k="F",n="Tag",cx=74.9,cy=26.65,w=121,h=31},
{i=195,p=194,k="L",n="Shape",img="R44",cx=59.5,cy=19.5,w=133,h=45},
{i=196,p=194,k="T",n="Label",cx=60.5,cy=15.5,w=132.3,h=23.1,ts=23.1,color={0,0,0,0},t="BEST VALUE"},
{i=197,p=189,k="T",n="Name",cx=423.86,cy=174.85,w=248,h=39.3,ts=39.3,t="15,000 Gems"},
{i=198,p=189,k="T",n="Sub",cx=423.89,cy=210.55,w=248,h=25.4,ts=25.4,color={255,194,90,0},t="+65% Bonus"},
{i=199,p=189,k="B",n="BuyBtn",cx=394.1,cy=291.95,w=163.2,h=51.5},
{i=200,p=199,k="L",n="Face",tint={255,194,90},img="K_FACEC2",cx=82,cy=30,w=178,h=66},
{i=201,p=199,k="L",n="SelectedFace",imgT=1,img="K_SELC2",cx=82,cy=30,w=178,h=66},
{i=202,p=199,k="L",n="OwnedFace",v=0,tint={27,27,27},img="K_FACEC2",cx=82,cy=30,w=178,h=66},
{i=203,p=199,k="L",n="Splat",tint={255,194,90},imgT=1,r=-33.57,img="K_SPLAT",cx=-6.5,cy=25.1,w=70,h=73.02},
{i=204,p=199,k="L",n="GemIcon",v=0,img="R36",cx=53.1,cy=26.1,w=34,h=34},
{i=205,p=199,k="T",n="Label",cx=81.6,cy=26.1,w=140,h=34.7,ts=34.7,color={0,0,0,0},t="R$ 1,799"},
{i=206,p=189,k="B",n="GiftBtn",v=0,cx=509.4,cy=291.95,w=51.5,h=51.5},
{i=207,p=206,k="L",n="Face",img="R22",cx=26,cy=30,w=66,h=66},
{i=208,p=206,k="L",n="Icon",img="R23",cx=26.3,cy=26.2,w=33,h=32},
{i=209,p=189,k="F",n="CountSplat",v=0,cx=3.9,cy=3.9,w=95.7,h=95.7},
{i=210,p=209,k="L",n="Shape",tint={73,243,101},r=-10.41,img="K_SPLAT",cx=47.86,cy=47.85,w=83.42,h=81.78},
{i=211,p=209,k="T",n="Label",cx=46.9,cy=47.9,w=35.8,h=33.2,ts=33.2,t="x5"},
{i=212,p=165,k="F",n="Rarities",cx=960,cy=700,w=1600,h=360},
{i=213,p=212,k="F",n="Common",cx=160,cy=180,w=300,h=352},
{i=214,p=213,k="L",n="Plate",img="K_Plate_Common",cx=150,cy=176,w=260.5,h=347.5},
{i=215,p=213,k="L",n="Face",img="K_Face_Common",cx=150,cy=176,w=270.5,h=351},
{i=216,p=213,k="L",n="PlateWide",img="K_PlateWide_Common",cx=150,cy=176,w=300,h=187.84},
{i=217,p=213,k="L",n="FaceWide",img="K_FaceWide_Common",cx=150,cy=176,w=300,h=186.54},
{i=218,p=212,k="F",n="Uncommon",cx=480,cy=180,w=300,h=352},
{i=219,p=218,k="L",n="Plate",img="K_Plate_Uncommon",cx=150,cy=176,w=260.5,h=347.5},
{i=220,p=218,k="L",n="Face",img="K_Face_Uncommon",cx=150,cy=176,w=270.5,h=351},
{i=221,p=218,k="L",n="PlateWide",img="K_PlateWide_Uncommon",cx=150,cy=176,w=300,h=187.84},
{i=222,p=218,k="L",n="FaceWide",img="K_FaceWide_Uncommon",cx=150,cy=176,w=300,h=186.54},
{i=223,p=212,k="F",n="Rare",cx=800,cy=180,w=300,h=352},
{i=224,p=223,k="L",n="Plate",img="K_Plate_Rare",cx=150,cy=176,w=260.5,h=347.5},
{i=225,p=223,k="L",n="Face",img="K_Face_Rare",cx=150,cy=176,w=270.5,h=351},
{i=226,p=223,k="L",n="PlateWide",img="K_PlateWide_Rare",cx=150,cy=176,w=300,h=187.84},
{i=227,p=223,k="L",n="FaceWide",img="K_FaceWide_Rare",cx=150,cy=176,w=300,h=186.54},
{i=228,p=212,k="F",n="Epic",cx=1120,cy=180,w=300,h=352},
{i=229,p=228,k="L",n="Plate",img="K_Plate_Epic",cx=150,cy=176,w=260.5,h=347.5},
{i=230,p=228,k="L",n="Face",img="K_Face_Epic",cx=150,cy=176,w=270.5,h=351},
{i=231,p=228,k="L",n="PlateWide",img="K_PlateWide_Epic",cx=150,cy=176,w=300,h=187.84},
{i=232,p=228,k="L",n="FaceWide",img="K_FaceWide_Epic",cx=150,cy=176,w=300,h=186.54},
{i=233,p=212,k="F",n="Legendary",cx=1440,cy=180,w=300,h=352},
{i=234,p=233,k="L",n="Plate",img="K_Plate_Legendary",cx=150,cy=176,w=260.5,h=347.5},
{i=235,p=233,k="L",n="Face",img="K_Face_Legendary",cx=150,cy=176,w=270.5,h=351},
{i=236,p=233,k="L",n="PlateWide",img="K_PlateWide_Legendary",cx=150,cy=176,w=300,h=187.84},
{i=237,p=233,k="L",n="FaceWide",img="K_FaceWide_Legendary",cx=150,cy=176,w=300,h=186.54},
{i=238,p=233,k="L",n="Shine",img="K_ShineLegendary",cx=150,cy=176,w=270.5,h=351},
{i=239,p=233,k="L",n="ShineWide",img="K_ShineWideLegendary",cx=150,cy=176,w=300,h=186.54},
{i=240,p=165,k="F",n="Tags",cx=960,cy=940,w=900,h=60},
{i=241,p=240,k="F",n="EPIC",cx=80,cy=30,w=105,h=31},
{i=242,p=241,k="L",n="Shape",img="R24",cx=52.5,cy=19.5,w=119,h=45},
{i=243,p=241,k="T",n="Label",cx=52.5,cy=15.5,w=115.3,h=23.1,ts=23.1,t="EPIC"},
{i=244,p=240,k="F",n="LEGENDARY",cx=250,cy=30,w=121,h=31},
{i=245,p=244,k="L",n="Shape",img="K_TagLegendary",cx=59.5,cy=19.5,w=133,h=45},
{i=246,p=244,k="T",n="Label",cx=60.5,cy=15.5,w=132.3,h=23.1,ts=23.1,t="LEGENDARY"},
{i=247,p=240,k="F",n="NEW",cx=420,cy=30,w=105,h=31},
{i=248,p=247,k="L",n="Shape",img="R34",cx=52.5,cy=19.5,w=119,h=45},
{i=249,p=247,k="T",n="Label",cx=52.5,cy=15.5,w=115.3,h=23.1,ts=23.1,color={0,0,0,0},t="NEW"},
{i=250,p=240,k="F",n="POPULAR",cx=580,cy=30,w=105,h=32},
{i=251,p=250,k="L",n="Shape",img="R42",cx=52.5,cy=20,w=119,h=46},
{i=252,p=250,k="T",n="Label",cx=52.5,cy=16,w=115.3,h=23.1,ts=23.1,t="POPULAR"},
{i=253,p=240,k="F",n="BEST VALUE",cx=750,cy=30,w=121,h=31},
{i=254,p=253,k="L",n="Shape",img="R44",cx=59.5,cy=19.5,w=133,h=45},
{i=255,p=253,k="T",n="Label",cx=60.5,cy=15.5,w=132.3,h=23.1,ts=23.1,color={0,0,0,0},t="BEST VALUE"},
{i=256,p=165,k="F",n="Piles",cx=1100,cy=700,w=250.73,h=336.88},
{i=257,p=256,k="L",n="Gem1",img="R46",cx=125.4,cy=131.15,w=134,h=134},
{i=258,p=256,k="L",n="Gem2",img="R47",cx=125.45,cy=133.9,w=219,h=183},
{i=259,p=256,k="L",n="Gem3",img="R48",cx=122.7,cy=135.5,w=233,h=182},
{i=260,p=256,k="L",n="Gem4",img="R49",cx=125.5,cy=136.4,w=251,h=181},
{i=261,p=256,k="L",n="Gem5",img="R55",cx=82.92,cy=166.05,w=154.66,h=226},
{i=262,p=256,k="L",n="Coin1",img="R58",cx=125.4,cy=131.15,w=134,h=134},
{i=263,p=256,k="L",n="Coin2",img="R59",cx=125.45,cy=133.9,w=219,h=183},
{i=264,p=256,k="L",n="Coin3",img="R60",cx=122.7,cy=135.5,w=233,h=182},
{i=265,p=256,k="L",n="Coin4",img="R61",cx=125.5,cy=136.4,w=251,h=181},
{i=266,p=256,k="L",n="Coin5",img="R64",cx=82.92,cy=166.05,w=154.66,h=226},
{i=267,p=165,k="F",n="Items",cx=1400,cy=700,w=250.73,h=336.88},
{i=268,p=267,k="L",n="NeonArcade",img="R35",cx=125.4,cy=128,w=150,h=147},
{i=269,p=267,k="L",n="CosmicVault",img="R41",cx=125.1,cy=127.9,w=150,h=147},
{i=270,p=267,k="L",n="QuestReroll",img="R43",cx=125.4,cy=128,w=150,h=147},
{i=271,p=165,k="L",n="Gem",r=15,img="R6",cx=1300,cy=380,w=49.8,h=49.8},
{i=272,p=165,k="L",n="Coin",img="R9",cx=1400,cy=380,w=49.6,h=49.6},
{i=273,p=165,k="F",n="OddsRow",cx=1500,cy=460,w=494.6,h=27},
{i=274,p=273,k="F",n="Dot",bg={233,233,233,0},corner=-1,cx=9,cy=14,w=18,h=18},
{i=275,p=273,k="T",n="Rarity",cx=77.6,cy=13.3,w=95.2,h=25.4,ts=25.4,ax="L",t="Common"},
{i=276,p=273,k="T",n="Percent",cx=322.7,cy=13.3,w=47.5,h=25.4,ts=25.4,ax="L",t="35%"},
{i=277,p=273,k="F",n="Bar",corner=5,cx=427.3,cy=14,w=134.6,h=10},
{i=278,p=277,k="F",n="Fill",bg={233,233,233,0},corner=5,cx=67.3,cy=5,w=134.6,h=10},
{i=279,p=165,k="B",n="PlayerRow",bg={255,255,255,0.94},corner=12,cx=1500,cy=560,w=560,h=74},
{i=280,p=279,k="L",n="Headshot",bg={58,168,255,0},corner=-1,cx=39,cy=37,w=54,h=54},
{i=281,p=279,k="T",n="Name",cx=231.95,cy=24.7,w=300,h=30,ts=30,ax="L",t="InkMaster"},
{i=282,p=279,k="T",n="Handle",cx=247,cy=52.3,w=330,h=19.6,ts=19.6,ax="L",color={154,154,154,0},t="@ink_master  ·  in this server"},
{i=283,p=279,k="T",n="Owned",v=0,cx=506.4,cy=36.8,w=88.8,h=25.4,ts=25.4,ax="L",color={154,154,154,0},t="OWNED"},
{i=284,p=279,k="F",n="GiftPill",cx=486,cy=37,w=116,h=46},
{i=285,p=284,k="L",n="Face",tint={255,194,90},img="R86",cx=58,cy=23,w=118,h=48},
{i=286,p=284,k="T",n="Label",cx=58,cy=23,w=100,h=27.7,ts=27.7,color={0,0,0,0},t="GIFT"}
}
local ASSETS = {K_FACEC2="rbxassetid://95329302008173",K_FACEF="rbxassetid://117600527831101",K_FaceWide_Common="rbxassetid://109653774066715",K_FaceWide_Epic="rbxassetid://102869129255566",K_FaceWide_Legendary="rbxassetid://119575287827801",K_FaceWide_Rare="rbxassetid://83755131715385",K_FaceWide_Uncommon="rbxassetid://99406546859008",K_Face_Common="rbxassetid://136917313585089",K_Face_Epic="rbxassetid://126667257947978",K_Face_Legendary="rbxassetid://130488451118832",K_Face_Rare="rbxassetid://124149035172178",K_Face_Uncommon="rbxassetid://79767664517122",K_FeatBase="rbxassetid://122730558957813",K_FeatPanel="rbxassetid://130155436528270",K_FeatPanelMask="rbxassetid://122498698127502",K_PAT="rbxassetid://78746194294985",K_PlateWide_Common="rbxassetid://138856106755476",K_PlateWide_Epic="rbxassetid://134526134207543",K_PlateWide_Legendary="rbxassetid://129206126707408",K_PlateWide_Rare="rbxassetid://112874206892807",K_PlateWide_Uncommon="rbxassetid://102871870834860",K_Plate_Common="rbxassetid://140688739996964",K_Plate_Epic="rbxassetid://130727598083070",K_Plate_Legendary="rbxassetid://113719303890367",K_Plate_Rare="rbxassetid://90559314353964",K_Plate_Uncommon="rbxassetid://136918945568342",K_SELC2="rbxassetid://100578470023198",K_SELF="rbxassetid://82097408062218",K_SPLAT="rbxassetid://97457283276672",K_ShineLegendary="rbxassetid://105045300793228",K_ShineWideLegendary="rbxassetid://87482918086256",K_TagLegendary="rbxassetid://111574584744603",R10="rbxassetid://125839059327353",R11="rbxassetid://118308422909717",R17="rbxassetid://130873340213183",R22="rbxassetid://108858788792541",R23="rbxassetid://71154334370402",R24="rbxassetid://91023804818279",R34="rbxassetid://110045079065238",R35="rbxassetid://79018485690502",R36="rbxassetid://117370120261388",R4="rbxassetid://138792083254063",R41="rbxassetid://115322042204599",R42="rbxassetid://139118891088321",R43="rbxassetid://123975603345765",R44="rbxassetid://79736123031045",R46="rbxassetid://85712836713932",R47="rbxassetid://82055944257541",R48="rbxassetid://120500633016658",R49="rbxassetid://121441538207359",R5="rbxassetid://117373718108740",R55="rbxassetid://79117113486220",R58="rbxassetid://109718881380457",R59="rbxassetid://111767136511381",R6="rbxassetid://136366662359174",R60="rbxassetid://78887608863398",R61="rbxassetid://85624223826013",R64="rbxassetid://103178251745623",R68="rbxassetid://70690908074171",R69="rbxassetid://81165907497610",R7="rbxassetid://84243658160584",R70="rbxassetid://95532265097832",R74="rbxassetid://90610499689542",R75="rbxassetid://73930698752321",R76="rbxassetid://83519199078420",R77="rbxassetid://92511583084759",R78="rbxassetid://134648869925855",R79="rbxassetid://75409086414825",R8="rbxassetid://83477828329131",R80="rbxassetid://100897509682604",R81="rbxassetid://94935050605791",R82="rbxassetid://108736973715451",R83="rbxassetid://125848498866260",R84="rbxassetid://120007759422042",R85="rbxassetid://101313230184535",R86="rbxassetid://92885320445182",R87="rbxassetid://95892798178330",R88="rbxassetid://100897509682604",R89="rbxassetid://72285993361109",R9="rbxassetid://93848657319439"}

local CHS = game:GetService("ChangeHistoryService")
local DW, DH = META.DW or 1920, META.DH or 1080 -- shop2-import: the page board is 1920 x 2160
local WHITE = { 255, 255, 255, 0 }

local SCALER = [==[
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
