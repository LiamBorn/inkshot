--!nocheck
local META = {Screen="ShopScreen_PageImport",Folder="Drafts",Center=true,Board=true,TextFrames=true,Insets="DeviceSafeInsets",Figma="1598:738 FinalShop (Splatoon UI > InkShot), board 1920 x 2160",DW=1920,DH=2160}
local PLAN = {
{i=1,p=0,k="F",n="BaseColor",cx=960,cy=1080,w=1920,h=2160,bg={192,92,255,0}},
{i=580,p=0,k="L",n="Pattern",img="K_PAT",cx=960,cy=540,w=1920,h=1080},
{i=581,p=0,k="L",n="PatternLower",img="K_PAT",cx=960,cy=1620,w=1920,h=1080},
{i=2,p=0,k="F",n="SplatsBehind",cx=961.8,cy=1050.5,w=1915,h=2058.4},
{i=3,p=2,k="L",n="Splat1",tint={73,243,101},r=18,img="K_SPLAT",cx=1001.7,cy=119.7,w=190,h=190},
{i=4,p=2,k="L",n="Splat2",tint={73,243,101},img="K_SPLAT",cx=1861.7,cy=178.7,w=104,h=104},
{i=5,p=2,k="L",n="Splat3",tint={73,243,101},r=-10,img="K_SPLAT",cx=1823.7,cy=890.7,w=159,h=150},
{i=6,p=2,k="L",n="Splat4",tint={73,243,101},r=18,img="K_SPLAT",cx=119.7,cy=1199.7,w=190,h=190},
{i=7,p=2,k="L",n="Splat5",tint={73,243,101},img="K_SPLAT",cx=1861.7,cy=1258.7,w=104,h=104},
{i=8,p=2,k="L",n="Splat6",tint={73,243,101},r=-10,img="K_SPLAT",cx=1823.7,cy=1970.7,w=159,h=150},
{i=9,p=0,k="F",n="Gems",cx=1752,cy=54.5,w=224,h=61},
{i=10,p=9,k="L",n="Holder",imgT=0.1,tint={14,14,14},img="R4",cx=127.7,cy=31.1,w=196,h=46},
{i=11,p=9,k="B",n="PlusBtn",cx=200.4,cy=30.1,w=34.4,h=34.4},
{i=12,p=11,k="L",n="Art",img="R5",cx=17.5,cy=17.5,w=37,h=37},
{i=13,p=9,k="T",n="Count",cx=115.7,cy=30.1,w=111.1,h=34.7,ts=34.7,t="999,999"},
{i=14,p=9,k="L",n="Icon",cx=30.5,cy=30.5,w=49.8,h=49.8,r=15,fill="bce7b4e2:SHEET",img="R6"},
{i=15,p=0,k="F",n="Coins",cx=1523,cy=55.8,w=218,h=49.6},
{i=16,p=15,k="L",n="Holder",imgT=0.1,tint={14,14,14},img="R7",cx=122.1,cy=24.8,w=195,h=45},
{i=17,p=15,k="B",n="PlusBtn",cx=196.7,cy=24.6,w=34.7,h=34.7},
{i=18,p=17,k="L",n="Art",img="R8",cx=17.5,cy=17.5,w=37,h=37},
{i=19,p=15,k="T",n="Count",cx=110.3,cy=24.7,w=133.2,h=34.7,ts=34.7,t="999,999"},
{i=20,p=15,k="L",n="Icon",cx=24.8,cy=24.8,w=49.6,h=49.6,fill="268adc1d:FILL",img="R9"},
{i=21,p=0,k="F",n="ScrollBar",cx=1898,cy=581,w=10,h=938},
{i=22,p=21,k="F",n="Track",cx=5,cy=469,w=10,h=938,bg={20,8,40,0.82},corner=6},
{i=23,p=21,k="F",n="Thumb",cx=5,cy=234.5,w=10,h=469,bg={255,255,255,0.45},corner=6},
{i=24,p=0,k="B",n="BackBtn",cx=149.7,cy=1011.7,w=265.3,h=83.5},
{i=25,p=24,k="L",n="Face",tint={255,61,94},img="R10",cx=133,cy=42,w=268,h=86},
{i=26,p=24,k="T",n="Label",cx=132.9,cy=42.2,w=200,h=46.2,ts=46.2,t="BACK"},
{i=27,p=0,k="F",n="DailyDeals",cx=1437,cy=299.4,w=854,h=397.4},
{i=28,p=27,k="F",n="Header",cx=148.2,cy=20,w=289,h=40.1},
{i=29,p=28,k="L",n="Shape",img="R11",cx=144.5,cy=24.5,w=303,h=55},
{i=30,p=28,k="T",n="Label",cx=143.7,cy=19.5,w=260,h=23.1,ts=23.1,color={255,194,74,0},t="DAILY DEALS"},
{i=31,p=27,k="T",n="Refresh",cx=755.8,cy=22.6,w=189.5,h=23.1,ts=23.1,ax="L",color={226,204,255,0},t="REFRESH IN 5H 12M"},
{i=32,p=27,k="F",n="Cards",cx=427,cy=224.8,w=854,h=345.1},
{i=33,p=32,k="F",n="Card1",cx=133,cy=172.6,w=266,h=345.1},
{i=34,p=33,k="L",n="Plate",tint={120,68,190},img="R12",cx=137.1,cy=173,w=261,h=348},
{i=35,p=33,k="L",n="Main",img="R13",cx=136.9,cy=174.6,w=265,h=351},
{i=36,p=33,k="L",n="Shade",img="R14",cx=136.9,cy=172.6,w=253,h=339},
{i=37,p=33,k="L",n="Texture",img="R15",cx=136.9,cy=172.6,w=253,h=339},
{i=38,p=33,k="L",n="Texture",img="R16",cx=131,cy=167.5,w=264,h=329},
{i=39,p=33,k="L",n="Item",cx=136.8,cy=132.1,w=238,h=88.2,fill="91eba9f2:FILL",img="R17"},
{i=40,p=33,k="T",n="Name",cx=136.82,cy=224.7,w=230,h=23.8,ts=23.8,t="Golden Carp"},
{i=41,p=33,k="T",n="Sub",cx=136.86,cy=251.3,w=230,h=17.4,ts=17.4,color={207,207,207,0},t="Ink Sniper skin"},
{i=42,p=33,k="B",n="BuyBtn",cx=107.1,cy=291.8,w=163.2,h=51.5},
{i=43,p=42,k="L",n="Face",tint={255,194,90},img="K_FACEC2",cx=82,cy=30,w=178,h=66},
{i=44,p=42,k="T",n="Label",cx=81.6,cy=26.1,w=140,h=34.7,ts=34.7,color={0,0,0,0},t="R$ 349"},
{i=45,p=33,k="F",n="SelectedBuy",v=0,cx=80.1,cy=294.6,w=219.8,h=111.6,r=-2.1},
{i=46,p=45,k="L",n="Panel",tint={255,194,90},img="K_FACEC2",cx=136.9,cy=60.8,w=178,h=66},
{i=47,p=45,k="L",n="BuyTexture",img="R20",cx=136.9,cy=56.8,w=166,h=54},
{i=48,p=45,k="L",n="SplatBuy",tint={255,194,90},r=-33.57,img="K_SPLAT",cx=48.4,cy=55.9,w=70,h=73.02},
{i=49,p=45,k="T",n="Label",cx=135.8,cy=56.3,w=154.2,h=34.7,ts=34.7,color={0,0,0,0},t="R$ 349"},
{i=50,p=33,k="B",n="GiftBtn",cx=222.4,cy=291.8,w=51.5,h=51.5},
{i=51,p=50,k="L",n="Face",img="R22",cx=26,cy=30,w=66,h=66},
{i=52,p=50,k="L",n="Icon",img="R23",cx=26.3,cy=26.2,w=33,h=32},
{i=53,p=33,k="F",n="Tag",cx=79.2,cy=27.5,w=105,h=31},
{i=54,p=53,k="F",n="Sticker",cx=52.5,cy=15.5,w=105,h=31},
{i=55,p=54,k="L",n="Shape",img="R24",cx=52.5,cy=19.5,w=119,h=45},
{i=56,p=54,k="T",n="Label",cx=52.5,cy=15.5,w=115.3,h=23.1,ts=23.1,t="EPIC"},
{i=57,p=32,k="F",n="Card2",cx=427,cy=172.6,w=266,h=345.1},
{i=58,p=57,k="L",n="Plate",tint={68,103,190},img="R12",cx=137.1,cy=173,w=261,h=348},
{i=59,p=57,k="L",n="Main",img="R25",cx=136.9,cy=174.6,w=265,h=351},
{i=60,p=57,k="L",n="Shade",img="R26",cx=136.9,cy=172.6,w=253,h=339},
{i=61,p=57,k="L",n="Texture",img="R27",cx=136.9,cy=172.6,w=253,h=339},
{i=62,p=57,k="L",n="Texture",img="R16",cx=131,cy=167.5,w=264,h=329},
{i=63,p=57,k="L",n="Item",cx=136.8,cy=132.1,w=238,h=143.4,fill="e4c64f01:FILL",img="R28"},
{i=64,p=57,k="T",n="Name",cx=136.81,cy=224.7,w=230,h=23.8,ts=23.8,t="Lotus"},
{i=65,p=57,k="T",n="Sub",cx=136.77,cy=251.3,w=230,h=17.4,ts=17.4,color={207,207,207,0},t="Ink Shotgun skin"},
{i=66,p=57,k="B",n="BuyBtn",cx=107.1,cy=291.8,w=163.2,h=51.5},
{i=67,p=66,k="L",n="Face",tint={255,194,90},img="K_FACEC2",cx=82,cy=30,w=178,h=66},
{i=68,p=66,k="T",n="Label",cx=81.6,cy=26.1,w=140,h=34.7,ts=34.7,color={0,0,0,0},t="R$ 279"},
{i=69,p=57,k="F",n="SelectedBuy",v=0,cx=80.1,cy=294.6,w=219.8,h=111.6,r=-2.1},
{i=70,p=69,k="L",n="Panel",tint={255,194,90},img="K_FACEC2",cx=136.9,cy=60.8,w=178,h=66},
{i=71,p=69,k="L",n="BuyTexture",img="R30",cx=136.9,cy=56.8,w=166,h=54},
{i=72,p=69,k="L",n="SplatBuy",tint={255,194,90},r=-33.57,img="K_SPLAT",cx=48.4,cy=55.9,w=70,h=73.02},
{i=73,p=69,k="T",n="Label",cx=135.8,cy=56.3,w=154.2,h=34.7,ts=34.7,color={0,0,0,0},t="R$ 279"},
{i=74,p=57,k="B",n="GiftBtn",cx=222.4,cy=291.8,w=51.5,h=51.5},
{i=75,p=74,k="L",n="Face",img="R22",cx=26,cy=30,w=66,h=66},
{i=76,p=74,k="L",n="Icon",img="R23",cx=26.3,cy=26.2,w=33,h=32},
{i=77,p=32,k="F",n="Card3",cx=721,cy=172.6,w=266,h=345.1},
{i=78,p=77,k="L",n="Plate",tint={68,190,90},img="R12",cx=137.1,cy=173,w=261,h=348},
{i=79,p=77,k="L",n="Main",img="R31",cx=136.9,cy=174.6,w=265,h=351},
{i=80,p=77,k="L",n="Shade",img="R26",cx=136.9,cy=172.6,w=253,h=339},
{i=81,p=77,k="L",n="Texture",img="R32",cx=136.9,cy=172.6,w=253,h=339},
{i=82,p=77,k="L",n="Texture",img="R16",cx=131,cy=167.5,w=264,h=329},
{i=83,p=77,k="L",n="Item",cx=136.8,cy=132.1,w=167.1,h=150,fill="6bee522d:FILL",img="R33"},
{i=84,p=77,k="T",n="Name",cx=136.85,cy=224.7,w=230,h=23.8,ts=23.8,t="Stencil"},
{i=85,p=77,k="T",n="Sub",cx=136.81,cy=251.3,w=230,h=17.4,ts=17.4,color={207,207,207,0},t="Ink Pistol skin"},
{i=86,p=77,k="B",n="BuyBtn",cx=107.1,cy=291.8,w=163.2,h=51.5},
{i=87,p=86,k="L",n="Face",tint={255,194,90},img="K_FACEC2",cx=82,cy=30,w=178,h=66},
{i=88,p=86,k="T",n="Label",cx=81.6,cy=26.1,w=140,h=34.7,ts=34.7,color={0,0,0,0},t="R$ 199"},
{i=89,p=77,k="F",n="SelectedBuy",v=0,cx=80.1,cy=294.6,w=219.8,h=111.6,r=-2.1},
{i=90,p=89,k="L",n="Panel",tint={255,194,90},img="K_FACEC2",cx=136.9,cy=60.8,w=178,h=66},
{i=91,p=89,k="L",n="BuyTexture",img="R20",cx=136.9,cy=56.8,w=166,h=54},
{i=92,p=89,k="L",n="SplatBuy",tint={255,194,90},r=-33.57,img="K_SPLAT",cx=48.4,cy=55.9,w=70,h=73.02},
{i=93,p=89,k="T",n="Label",cx=135.8,cy=56.3,w=154.2,h=34.7,ts=34.7,color={0,0,0,0},t="R$ 199"},
{i=94,p=77,k="B",n="GiftBtn",cx=222.4,cy=291.8,w=51.5,h=51.5},
{i=95,p=94,k="L",n="Face",img="R22",cx=26,cy=30,w=66,h=66},
{i=96,p=94,k="L",n="Icon",img="R23",cx=26.3,cy=26.2,w=33,h=32},
{i=97,p=77,k="F",n="Tag",cx=73.2,cy=27.5,w=105,h=31},
{i=98,p=97,k="F",n="Inner",cx=52.5,cy=15.5,w=105,h=31},
{i=99,p=98,k="F",n="Sticker",cx=52.5,cy=15.5,w=105,h=31},
{i=100,p=99,k="L",n="Shape",img="R34",cx=52.5,cy=19.5,w=119,h=45},
{i=101,p=99,k="T",n="Label",cx=52.5,cy=15.5,w=115.3,h=23.1,ts=23.1,color={0,0,0,0},t="NEW"},
{i=102,p=0,k="F",n="CratesBoosts",cx=1433,cy=722.9,w=854,h=400.4},
{i=103,p=102,k="F",n="Header",cx=152.2,cy=20,w=289,h=40.1},
{i=104,p=103,k="L",n="Shape",img="R11",cx=144.5,cy=24.5,w=303,h=55},
{i=105,p=103,k="T",n="Label",cx=144.5,cy=19.5,w=260,h=23.1,ts=23.1,color={255,194,74,0},t="CRATES & BOOSTS"},
{i=106,p=102,k="F",n="Cards",cx=427,cy=205.8,w=854,h=389.1},
{i=107,p=106,k="F",n="Card1",cx=133,cy=216.6,w=266,h=345.1},
{i=108,p=107,k="L",n="Plate",tint={68,190,90},img="R12",cx=137.1,cy=173,w=261,h=348},
{i=109,p=107,k="L",n="Main",img="R31",cx=136.9,cy=174.6,w=265,h=351},
{i=110,p=107,k="L",n="Shade",img="R14",cx=136.9,cy=172.6,w=253,h=339},
{i=111,p=107,k="L",n="Texture",img="R32",cx=136.9,cy=172.6,w=253,h=339},
{i=112,p=107,k="L",n="Texture",img="R16",cx=131,cy=167.5,w=264,h=329},
{i=113,p=107,k="L",n="Item",cx=136.8,cy=132.1,w=150,h=147,fill="9bb6fe21:FILL",img="R35"},
{i=114,p=107,k="T",n="Name",cx=136.79,cy=224.5,w=230,h=23.8,ts=23.8,t="Neon Arcade Crate"},
{i=115,p=107,k="T",n="Sub",cx=136.83,cy=246.1,w=230,h=17.4,ts=17.4,color={207,207,207,0},t="Weapon Skin Crate"},
{i=116,p=107,k="B",n="BuyBtn",cx=107.1,cy=291.8,w=163.2,h=51.5},
{i=117,p=116,k="L",n="Face",tint={255,194,90},img="K_FACEC2",cx=82,cy=30,w=178,h=66},
{i=118,p=116,k="L",n="GemIcon",cx=53.1,cy=26.1,w=34,h=34,fill="bce7b4e2:SHEET",img="R36"},
{i=119,p=116,k="T",n="Label",cx=101.6,cy=26.1,w=127.3,h=34.7,ts=34.7,color={0,0,0,0},t="300"},
{i=120,p=107,k="F",n="SelectedBuy",v=0,cx=84.3,cy=294.4,w=228.1,h=111.6,r=-2.1},
{i=121,p=120,k="L",n="Panel",tint={255,194,90},img="K_FACEC2",cx=136.9,cy=60.8,w=178,h=66},
{i=122,p=120,k="L",n="BuyTexture",img="R20",cx=136.9,cy=56.8,w=166,h=54},
{i=123,p=120,k="L",n="SplatBuy",tint={255,194,90},r=-33.57,img="K_SPLAT",cx=48.4,cy=55.9,w=70,h=73.02},
{i=124,p=120,k="L",n="GemIcon",cx=107.3,cy=56.3,w=34,h=34,fill="bce7b4e2:SHEET",img="R36"},
{i=125,p=120,k="T",n="Label",cx=155.8,cy=56.3,w=154.2,h=34.7,ts=34.7,color={0,0,0,0},t="300"},
{i=126,p=107,k="B",n="GiftBtn",cx=222.4,cy=291.8,w=51.5,h=51.5},
{i=127,p=126,k="L",n="Face",img="R22",cx=26,cy=30,w=66,h=66},
{i=128,p=126,k="L",n="Icon",img="R23",cx=26.3,cy=26.2,w=33,h=32},
{i=129,p=106,k="F",n="Card2",cx=430.8,cy=216.6,w=258.4,h=345.1},
{i=130,p=129,k="L",n="Plate",tint={120,68,190},img="R12",cx=129.5,cy=173,w=261,h=348},
{i=131,p=129,k="L",n="Main",img="R37",cx=128.9,cy=174.5,w=265,h=351},
{i=132,p=129,k="L",n="Shade",img="R38",cx=128.9,cy=173,w=253,h=340},
{i=133,p=129,k="L",n="Texture",img="R39",cx=128.9,cy=172.5,w=253,h=339},
{i=134,p=129,k="L",n="Texture",img="R40",cx=128.9,cy=172.5,w=253,h=339},
{i=135,p=129,k="L",n="Item",cx=128.9,cy=132,w=150,h=147,fill="304a46f9:FILL",img="R41"},
{i=136,p=129,k="B",n="BuyBtn",cx=99.1,cy=291.8,w=163.2,h=51.5},
{i=137,p=136,k="L",n="Face",tint={255,194,90},img="K_FACEC2",cx=82,cy=30,w=178,h=66},
{i=138,p=136,k="L",n="GemIcon",cx=53.6,cy=26.1,w=34,h=34,fill="bce7b4e2:SHEET",img="R36"},
{i=139,p=136,k="T",n="Label",cx=101.6,cy=26.1,w=127.3,h=34.7,ts=34.7,color={0,0,0,0},t="600"},
{i=140,p=129,k="F",n="SelectedBuy",v=0,cx=76.3,cy=294.5,w=228.1,h=111.6,r=-2.1},
{i=141,p=140,k="L",n="Panel",tint={255,194,90},img="K_FACEC2",cx=136.9,cy=60.8,w=178,h=66},
{i=142,p=140,k="L",n="BuyTexture",img="R30",cx=136.9,cy=56.8,w=166,h=54},
{i=143,p=140,k="L",n="SplatBuy",tint={255,194,90},r=-33.57,img="K_SPLAT",cx=48.4,cy=55.9,w=70,h=73.02},
{i=144,p=140,k="L",n="GemIcon",cx=107.8,cy=56.3,w=34,h=34,fill="bce7b4e2:SHEET",img="R36"},
{i=145,p=140,k="T",n="Label",cx=155.8,cy=56.3,w=154.2,h=34.7,ts=34.7,color={0,0,0,0},t="600"},
{i=146,p=129,k="B",n="GiftBtn",cx=214.5,cy=291.8,w=51.5,h=51.5},
{i=147,p=146,k="L",n="Face",img="R22",cx=26,cy=30,w=66,h=66},
{i=148,p=146,k="L",n="Icon",img="R23",cx=26.3,cy=26.2,w=33,h=32},
{i=149,p=129,k="T",n="Name",cx=128.92,cy=224.5,w=230,h=23.8,ts=23.8,t="Cosmic Vault Crate"},
{i=150,p=129,k="T",n="Sub",cx=128.93,cy=246.1,w=230,h=17.4,ts=17.4,color={207,207,207,0},t="Weapon Skin Crate"},
{i=151,p=129,k="F",n="Tag",cx=66.9,cy=27,w=105,h=32},
{i=152,p=151,k="F",n="Inner",cx=52.5,cy=16,w=105,h=32},
{i=153,p=152,k="F",n="Sticker",cx=52.5,cy=16,w=105,h=32},
{i=154,p=153,k="L",n="Shape",img="R42",cx=52.5,cy=20,w=119,h=46},
{i=155,p=153,k="T",n="Label",cx=52.5,cy=16,w=115.3,h=23.1,ts=23.1,t="POPULAR"},
{i=156,p=106,k="F",n="Card3",cx=702.8,cy=194.6,w=302.4,h=389.1},
{i=157,p=156,k="L",n="Plate",tint={68,103,190},img="R12",cx=173.5,cy=217,w=261,h=348},
{i=158,p=156,k="L",n="Main",img="R25",cx=173.3,cy=218.6,w=265,h=351},
{i=159,p=156,k="L",n="Shade",img="R26",cx=173.3,cy=216.6,w=253,h=339},
{i=160,p=156,k="L",n="Texture",img="R27",cx=173.3,cy=216.6,w=253,h=339},
{i=161,p=156,k="L",n="Texture",img="R16",cx=167.4,cy=211.5,w=264,h=329},
{i=162,p=156,k="L",n="Item",cx=173.2,cy=176.1,w=150,h=147,fill="8648c807:FILL",img="R43"},
{i=163,p=156,k="B",n="BuyBtn",cx=143.4,cy=335.8,w=163.2,h=51.5},
{i=164,p=163,k="L",n="Face",tint={255,194,90},img="K_FACEC2",cx=82,cy=30,w=178,h=66},
{i=165,p=163,k="L",n="GemIcon",cx=54.1,cy=26.1,w=34,h=34,fill="bce7b4e2:SHEET",img="R36"},
{i=166,p=163,k="T",n="Label",cx=101.6,cy=26.1,w=127.3,h=34.7,ts=34.7,color={0,0,0,0},t="250"},
{i=167,p=156,k="F",n="SelectedBuy",v=0,cx=120.7,cy=338.4,w=228.1,h=111.6,r=-2.1},
{i=168,p=167,k="L",n="Panel",tint={255,194,90},img="K_FACEC2",cx=136.9,cy=60.8,w=178,h=66},
{i=169,p=167,k="L",n="BuyTexture",img="R20",cx=136.9,cy=56.8,w=166,h=54},
{i=170,p=167,k="L",n="SplatBuy",tint={255,194,90},r=-33.57,img="K_SPLAT",cx=48.4,cy=55.9,w=70,h=73.02},
{i=171,p=167,k="L",n="GemIcon",cx=108.3,cy=56.3,w=34,h=34,fill="bce7b4e2:SHEET",img="R36"},
{i=172,p=167,k="T",n="Label",cx=155.8,cy=56.3,w=154.2,h=34.7,ts=34.7,color={0,0,0,0},t="250"},
{i=173,p=156,k="B",n="GiftBtn",cx=258.8,cy=335.8,w=51.5,h=51.5},
{i=174,p=173,k="L",n="Face",img="R22",cx=26,cy=30,w=66,h=66},
{i=175,p=173,k="L",n="Icon",img="R23",cx=26.3,cy=26.2,w=33,h=32},
{i=176,p=156,k="T",n="Name",cx=173.19,cy=268.5,w=230,h=23.8,ts=23.8,t="Quest Reroll"},
{i=177,p=156,k="T",n="Sub",cx=173.19,cy=290.1,w=230,h=17.4,ts=17.4,color={207,207,207,0},t="Swaps a weekly quest"},
{i=178,p=156,k="F",n="Tag",cx=160.5,cy=70.5,w=121,h=31},
{i=179,p=178,k="F",n="Inner",cx=60.5,cy=15.5,w=121,h=31},
{i=180,p=179,k="F",n="Sticker",cx=60.5,cy=15.5,w=121,h=31},
{i=181,p=180,k="L",n="Shape",img="R44",cx=59.5,cy=19.5,w=133,h=45},
{i=182,p=180,k="T",n="Label",cx=60.5,cy=15.5,w=132.3,h=23.1,ts=23.1,color={0,0,0,0},t="BEST VALUE"},
{i=183,p=156,k="F",n="CountSplat",cx=47.9,cy=47.9,w=95.7,h=95.7},
{i=184,p=183,k="L",n="Art",tint={73,243,101},r=-10.41,img="K_SPLAT",cx=47.86,cy=47.85,w=83.42,h=81.78},
{i=185,p=183,k="T",n="Count",cx=46.9,cy=47.9,w=35.8,h=33.2,ts=33.2,t="x5"},
{i=186,p=0,k="F",n="GemPacks",cx=996,cy=1379.6,w=1736,h=397.1},
{i=187,p=186,k="F",n="Header",cx=148.5,cy=20,w=289,h=40.1},
{i=188,p=187,k="L",n="Shape",img="R11",cx=144.5,cy=24.5,w=303,h=55},
{i=189,p=187,k="T",n="Label",cx=144.5,cy=19.5,w=260,h=23.1,ts=23.1,color={255,194,74,0},t="GEM PACKS"},
{i=190,p=186,k="F",n="Cards",cx=868,cy=224.6,w=1736,h=345.1},
{i=191,p=190,k="F",n="Card1",cx=133,cy=172.6,w=266,h=345.1},
{i=192,p=191,k="L",n="Plate",tint={68,103,190},img="R12",cx=137.1,cy=173,w=261,h=348},
{i=193,p=191,k="L",n="Main",img="R25",cx=136.9,cy=174.6,w=265,h=351},
{i=194,p=191,k="L",n="Shade",img="R26",cx=136.9,cy=172.6,w=253,h=339},
{i=195,p=191,k="L",n="Texture",img="R27",cx=136.9,cy=172.6,w=253,h=339},
{i=196,p=191,k="L",n="Texture",img="R16",cx=131,cy=167.5,w=264,h=329},
{i=197,p=191,k="F",n="Item",cx=136.8,cy=132.1,w=120,h=120},
{i=198,p=197,k="L",n="Art",img="R46",cx=60,cy=63,w=134,h=134},
{i=199,p=191,k="T",n="Name",cx=136.8,cy=224.7,w=230,h=23.8,ts=23.8,t="500 Gems"},
{i=200,p=191,k="T",n="Sub",cx=136.86,cy=251.3,w=230,h=17.4,ts=17.4,color={207,207,207,0},t="Gem Pack"},
{i=201,p=191,k="B",n="BuyBtn",cx=107.1,cy=291.8,w=163.2,h=51.5},
{i=202,p=201,k="L",n="Face",tint={255,194,90},img="K_FACEC2",cx=82,cy=30,w=178,h=66},
{i=203,p=201,k="T",n="Label",cx=81.6,cy=26.1,w=140,h=34.7,ts=34.7,color={0,0,0,0},t="R$ 99"},
{i=204,p=191,k="F",n="SelectedBuy",v=0,cx=80.1,cy=294.6,w=219.8,h=111.6,r=-2.1},
{i=205,p=204,k="L",n="Panel",tint={255,194,90},img="K_FACEC2",cx=136.9,cy=60.8,w=178,h=66},
{i=206,p=204,k="L",n="BuyTexture",img="R30",cx=136.9,cy=56.8,w=166,h=54},
{i=207,p=204,k="L",n="SplatBuy",tint={255,194,90},r=-33.57,img="K_SPLAT",cx=48.4,cy=55.9,w=70,h=73.02},
{i=208,p=204,k="T",n="Label",cx=135.8,cy=56.3,w=154.2,h=34.7,ts=34.7,color={0,0,0,0},t="R$ 99"},
{i=209,p=191,k="B",n="GiftBtn",cx=222.4,cy=291.8,w=51.5,h=51.5},
{i=210,p=209,k="L",n="Face",img="R22",cx=26,cy=30,w=66,h=66},
{i=211,p=209,k="L",n="Icon",img="R23",cx=26.3,cy=26.2,w=33,h=32},
{i=212,p=190,k="F",n="Card2",cx=427,cy=172.6,w=266,h=345.1},
{i=213,p=212,k="L",n="Plate",tint={68,103,190},img="R12",cx=137.1,cy=173,w=261,h=348},
{i=214,p=212,k="L",n="Main",img="R25",cx=136.9,cy=174.6,w=265,h=351},
{i=215,p=212,k="L",n="Shade",img="R26",cx=136.9,cy=172.6,w=253,h=339},
{i=216,p=212,k="L",n="Texture",img="R27",cx=136.9,cy=172.6,w=253,h=339},
{i=217,p=212,k="L",n="Texture",img="R16",cx=131,cy=167.5,w=264,h=329},
{i=218,p=212,k="F",n="Item",cx=136.8,cy=134.8,w=204.9,h=168.9},
{i=219,p=218,k="L",n="Art",img="R47",cx=102.5,cy=87.5,w=219,h=183},
{i=220,p=212,k="T",n="Name",cx=136.78,cy=224.7,w=230,h=23.8,ts=23.8,t="1,200 Gems"},
{i=221,p=212,k="T",n="Sub",cx=136.81,cy=251.3,w=230,h=17.4,ts=17.4,color={207,207,207,0},t="+8% Bonus"},
{i=222,p=212,k="B",n="BuyBtn",cx=107.1,cy=291.8,w=163.2,h=51.5},
{i=223,p=222,k="L",n="Face",tint={255,194,90},img="K_FACEC2",cx=82,cy=30,w=178,h=66},
{i=224,p=222,k="T",n="Label",cx=81.6,cy=26.1,w=140,h=34.7,ts=34.7,color={0,0,0,0},t="R$ 219"},
{i=225,p=212,k="F",n="SelectedBuy",v=0,cx=80.1,cy=294.6,w=219.8,h=111.6,r=-2.1},
{i=226,p=225,k="L",n="Panel",tint={255,194,90},img="K_FACEC2",cx=136.9,cy=60.8,w=178,h=66},
{i=227,p=225,k="L",n="BuyTexture",img="R30",cx=136.9,cy=56.8,w=166,h=54},
{i=228,p=225,k="L",n="SplatBuy",tint={255,194,90},r=-33.57,img="K_SPLAT",cx=48.4,cy=55.9,w=70,h=73.02},
{i=229,p=225,k="T",n="Label",cx=135.8,cy=56.3,w=154.2,h=34.7,ts=34.7,color={0,0,0,0},t="R$ 219"},
{i=230,p=212,k="B",n="GiftBtn",cx=222.4,cy=291.8,w=51.5,h=51.5},
{i=231,p=230,k="L",n="Face",img="R22",cx=26,cy=30,w=66,h=66},
{i=232,p=230,k="L",n="Icon",img="R23",cx=26.3,cy=26.2,w=33,h=32},
{i=233,p=190,k="F",n="Card3",cx=721,cy=172.6,w=266,h=345.1},
{i=234,p=233,k="L",n="Plate",tint={68,103,190},img="R12",cx=137.1,cy=173,w=261,h=348},
{i=235,p=233,k="L",n="Main",img="R25",cx=136.9,cy=174.6,w=265,h=351},
{i=236,p=233,k="L",n="Shade",img="R26",cx=136.9,cy=172.6,w=253,h=339},
{i=237,p=233,k="L",n="Texture",img="R27",cx=136.9,cy=172.6,w=253,h=339},
{i=238,p=233,k="L",n="Texture",img="R16",cx=131,cy=167.5,w=264,h=329},
{i=239,p=233,k="F",n="Item",cx=134,cy=136.3,w=218.8,h=167.7},
{i=240,p=239,k="L",n="Art",img="R48",cx=109.5,cy=87,w=233,h=182},
{i=241,p=233,k="T",n="Name",cx=136.86,cy=224.7,w=230,h=23.8,ts=23.8,t="3,000 Gems"},
{i=242,p=233,k="T",n="Sub",cx=136.84,cy=251.3,w=230,h=17.4,ts=17.4,color={207,207,207,0},t="+24% Bonus"},
{i=243,p=233,k="B",n="BuyBtn",cx=107.1,cy=291.8,w=163.2,h=51.5},
{i=244,p=243,k="L",n="Face",tint={255,194,90},img="K_FACEC2",cx=82,cy=30,w=178,h=66},
{i=245,p=243,k="T",n="Label",cx=81.6,cy=26.1,w=140,h=34.7,ts=34.7,color={0,0,0,0},t="R$ 479"},
{i=246,p=233,k="F",n="SelectedBuy",v=0,cx=80.1,cy=294.6,w=219.8,h=111.6,r=-2.1},
{i=247,p=246,k="L",n="Panel",tint={255,194,90},img="K_FACEC2",cx=136.9,cy=60.8,w=178,h=66},
{i=248,p=246,k="L",n="BuyTexture",img="R30",cx=136.9,cy=56.8,w=166,h=54},
{i=249,p=246,k="L",n="SplatBuy",tint={255,194,90},r=-33.57,img="K_SPLAT",cx=48.4,cy=55.9,w=70,h=73.02},
{i=250,p=246,k="T",n="Label",cx=135.8,cy=56.3,w=154.2,h=34.7,ts=34.7,color={0,0,0,0},t="R$ 479"},
{i=251,p=233,k="B",n="GiftBtn",cx=222.4,cy=291.8,w=51.5,h=51.5},
{i=252,p=251,k="L",n="Face",img="R22",cx=26,cy=30,w=66,h=66},
{i=253,p=251,k="L",n="Icon",img="R23",cx=26.3,cy=26.2,w=33,h=32},
{i=254,p=233,k="F",n="Tag",cx=74.5,cy=27,w=105,h=32},
{i=255,p=254,k="F",n="Inner",cx=52.5,cy=16,w=105,h=32},
{i=256,p=255,k="F",n="Sticker",cx=52.5,cy=16,w=105,h=32},
{i=257,p=256,k="L",n="Shape",img="R42",cx=52.5,cy=20,w=119,h=46},
{i=258,p=256,k="T",n="Label",cx=52.5,cy=16,w=115.3,h=23.1,ts=23.1,t="POPULAR"},
{i=259,p=190,k="F",n="Card4",cx=1015,cy=172.6,w=266,h=345.1},
{i=260,p=259,k="L",n="Plate",tint={68,103,190},img="R12",cx=137.1,cy=173,w=261,h=348},
{i=261,p=259,k="L",n="Main",img="R25",cx=136.9,cy=174.6,w=265,h=351},
{i=262,p=259,k="L",n="Shade",img="R26",cx=136.9,cy=172.6,w=253,h=339},
{i=263,p=259,k="L",n="Texture",img="R27",cx=136.9,cy=172.6,w=253,h=339},
{i=264,p=259,k="L",n="Texture",img="R16",cx=131,cy=167.5,w=264,h=329},
{i=265,p=259,k="F",n="Item",cx=136.8,cy=137.2,w=236.8,h=166.7},
{i=266,p=265,k="L",n="Art",img="R49",cx=118.5,cy=86.5,w=251,h=181},
{i=267,p=259,k="T",n="Name",cx=136.82,cy=224.7,w=230,h=23.8,ts=23.8,t="6,500 Gems"},
{i=268,p=259,k="T",n="Sub",cx=136.84,cy=251.3,w=230,h=17.4,ts=17.4,color={207,207,207,0},t="+43% Bonus"},
{i=269,p=259,k="B",n="BuyBtn",cx=107.1,cy=291.8,w=163.2,h=51.5},
{i=270,p=269,k="L",n="Face",tint={255,194,90},img="K_FACEC2",cx=82,cy=30,w=178,h=66},
{i=271,p=269,k="T",n="Label",cx=81.6,cy=26.1,w=140,h=34.7,ts=34.7,color={0,0,0,0},t="R$ 899"},
{i=272,p=259,k="F",n="SelectedBuy",v=0,cx=80.1,cy=294.6,w=219.8,h=111.6,r=-2.1},
{i=273,p=272,k="L",n="Panel",tint={255,194,90},img="K_FACEC2",cx=136.9,cy=60.8,w=178,h=66},
{i=274,p=272,k="L",n="BuyTexture",img="R30",cx=136.9,cy=56.8,w=166,h=54},
{i=275,p=272,k="L",n="SplatBuy",tint={255,194,90},r=-33.57,img="K_SPLAT",cx=48.4,cy=55.9,w=70,h=73.02},
{i=276,p=272,k="T",n="Label",cx=135.8,cy=56.3,w=154.2,h=34.7,ts=34.7,color={0,0,0,0},t="R$ 899"},
{i=277,p=259,k="B",n="GiftBtn",cx=222.4,cy=291.8,w=51.5,h=51.5},
{i=278,p=277,k="L",n="Face",img="R22",cx=26,cy=30,w=66,h=66},
{i=279,p=277,k="L",n="Icon",img="R23",cx=26.3,cy=26.2,w=33,h=32},
{i=280,p=190,k="F",n="Card5",cx=1456,cy=172.6,w=560,h=345.1},
{i=281,p=280,k="L",n="Plate",tint={68,103,190},img="R50",cx=284.1,cy=173,w=555,h=348},
{i=282,p=280,k="L",n="Main",img="R51",cx=283.9,cy=174.6,w=559,h=351},
{i=283,p=280,k="L",n="Shade",img="R52",cx=283.9,cy=172.6,w=547,h=339},
{i=284,p=280,k="L",n="Texture",img="R53",cx=283.9,cy=172.6,w=547,h=339},
{i=285,p=280,k="L",n="Texture",img="R54",cx=278,cy=167.5,w=558,h=329},
{i=286,p=280,k="F",n="Item",cx=191.4,cy=166.7,w=321.7,h=211.4},
{i=287,p=286,k="L",n="Art",img="R55",cx=161,cy=109,w=336,h=226},
{i=288,p=280,k="T",n="Name",cx=431.46,cy=174.7,w=248,h=39.3,ts=39.3,t="15,000 Gems"},
{i=289,p=280,k="T",n="Sub",cx=431.49,cy=210.4,w=248,h=25.4,ts=25.4,color={255,194,90,0},t="+65% Bonus"},
{i=290,p=280,k="B",n="BuyBtn",cx=401.7,cy=291.8,w=163.2,h=51.5},
{i=291,p=290,k="L",n="Face",tint={255,194,90},img="K_FACEC2",cx=82,cy=30,w=178,h=66},
{i=292,p=290,k="T",n="Label",cx=81.6,cy=26.1,w=140,h=34.7,ts=34.7,color={0,0,0,0},t="R$ 1,799"},
{i=293,p=280,k="F",n="SelectedBuy",v=0,cx=374.8,cy=294.6,w=219.8,h=111.6,r=-2.1},
{i=294,p=293,k="L",n="Panel",tint={255,194,90},img="K_FACEC2",cx=136.9,cy=60.8,w=178,h=66},
{i=295,p=293,k="L",n="BuyTexture",img="R30",cx=136.9,cy=56.8,w=166,h=54},
{i=296,p=293,k="L",n="SplatBuy",tint={255,194,90},r=-33.57,img="K_SPLAT",cx=48.4,cy=55.9,w=70,h=73.02},
{i=297,p=293,k="T",n="Label",cx=135.8,cy=56.3,w=154.2,h=34.7,ts=34.7,color={0,0,0,0},t="R$ 1,799"},
{i=298,p=280,k="B",n="GiftBtn",cx=517,cy=291.8,w=51.5,h=51.5},
{i=299,p=298,k="L",n="Face",img="R22",cx=26,cy=30,w=66,h=66},
{i=300,p=298,k="L",n="Icon",img="R23",cx=26.3,cy=26.2,w=33,h=32},
{i=301,p=280,k="F",n="Tag",cx=82.5,cy=26.5,w=121,h=31},
{i=302,p=301,k="F",n="Inner",cx=60.5,cy=15.5,w=121,h=31},
{i=303,p=302,k="F",n="Sticker",cx=60.5,cy=15.5,w=121,h=31},
{i=304,p=303,k="L",n="Shape",img="R44",cx=59.5,cy=19.5,w=133,h=45},
{i=305,p=303,k="T",n="Label",cx=60.5,cy=15.5,w=132.3,h=23.1,ts=23.1,color={0,0,0,0},t="BEST VALUE"},
{i=306,p=0,k="F",n="CoinPacks",cx=996,cy=1803.1,w=1736,h=400.1},
{i=307,p=306,k="F",n="Header",cx=148.5,cy=20,w=289,h=40.1},
{i=308,p=307,k="L",n="Shape",img="R11",cx=144.5,cy=24.5,w=303,h=55},
{i=309,p=307,k="T",n="Label",cx=144.5,cy=19.5,w=260,h=23.1,ts=23.1,color={255,194,74,0},t="COIN PACKS"},
{i=310,p=306,k="F",n="Cards",cx=868,cy=227.6,w=1736,h=345.1},
{i=311,p=310,k="F",n="Card1",cx=133,cy=172.6,w=266,h=345.1},
{i=312,p=311,k="L",n="Plate",tint={197,140,60},img="R12",cx=137.1,cy=173,w=261,h=348},
{i=313,p=311,k="L",n="Main",img="R56",cx=136.9,cy=174.6,w=265,h=351},
{i=314,p=311,k="L",n="Shade",img="R26",cx=136.9,cy=172.6,w=253,h=339},
{i=315,p=311,k="L",n="Texture",img="R57",cx=136.9,cy=172.6,w=253,h=339},
{i=316,p=311,k="L",n="Texture",img="R16",cx=131,cy=167.5,w=264,h=329},
{i=317,p=311,k="F",n="Item",cx=136.8,cy=132.1,w=120,h=120},
{i=318,p=317,k="L",n="Art",img="R58",cx=60,cy=63,w=134,h=134},
{i=319,p=311,k="T",n="Name",cx=136.82,cy=224.7,w=230,h=23.8,ts=23.8,t="5,000 Coins"},
{i=320,p=311,k="T",n="Sub",cx=136.79,cy=251.3,w=230,h=17.4,ts=17.4,color={207,207,207,0},t="Coin Pack"},
{i=321,p=311,k="B",n="BuyBtn",cx=107.1,cy=291.8,w=163.2,h=51.5},
{i=322,p=321,k="L",n="Face",tint={255,194,90},img="K_FACEC2",cx=82,cy=30,w=178,h=66},
{i=323,p=321,k="T",n="Label",cx=81.6,cy=26.1,w=140,h=34.7,ts=34.7,color={0,0,0,0},t="R$ 99"},
{i=324,p=311,k="F",n="SelectedBuy",v=0,cx=80.1,cy=294.6,w=219.8,h=111.6,r=-2.1},
{i=325,p=324,k="L",n="Panel",tint={255,194,90},img="K_FACEC2",cx=136.9,cy=60.8,w=178,h=66},
{i=326,p=324,k="L",n="BuyTexture",img="R30",cx=136.9,cy=56.8,w=166,h=54},
{i=327,p=324,k="L",n="SplatBuy",tint={255,194,90},r=-33.57,img="K_SPLAT",cx=48.4,cy=55.9,w=70,h=73.02},
{i=328,p=324,k="T",n="Label",cx=135.8,cy=56.3,w=154.2,h=34.7,ts=34.7,color={0,0,0,0},t="R$ 99"},
{i=329,p=311,k="B",n="GiftBtn",cx=222.4,cy=291.8,w=51.5,h=51.5},
{i=330,p=329,k="L",n="Face",img="R22",cx=26,cy=30,w=66,h=66},
{i=331,p=329,k="L",n="Icon",img="R23",cx=26.3,cy=26.2,w=33,h=32},
{i=332,p=310,k="F",n="Card2",cx=427,cy=172.6,w=266,h=345.1},
{i=333,p=332,k="L",n="Plate",tint={197,140,60},img="R12",cx=137.1,cy=173,w=261,h=348},
{i=334,p=332,k="L",n="Main",img="R56",cx=136.9,cy=174.6,w=265,h=351},
{i=335,p=332,k="L",n="Shade",img="R26",cx=136.9,cy=172.6,w=253,h=339},
{i=336,p=332,k="L",n="Texture",img="R57",cx=136.9,cy=172.6,w=253,h=339},
{i=337,p=332,k="L",n="Texture",img="R16",cx=131,cy=167.5,w=264,h=329},
{i=338,p=332,k="F",n="Item",cx=136.8,cy=134.8,w=204.9,h=168.9},
{i=339,p=338,k="L",n="Art",img="R59",cx=102.5,cy=87.5,w=219,h=183},
{i=340,p=332,k="T",n="Name",cx=136.85,cy=224.7,w=230,h=23.8,ts=23.8,t="12,000 Coins"},
{i=341,p=332,k="T",n="Sub",cx=136.81,cy=251.3,w=230,h=17.4,ts=17.4,color={207,207,207,0},t="+8% Bonus"},
{i=342,p=332,k="B",n="BuyBtn",cx=107.1,cy=291.8,w=163.2,h=51.5},
{i=343,p=342,k="L",n="Face",tint={255,194,90},img="K_FACEC2",cx=82,cy=30,w=178,h=66},
{i=344,p=342,k="T",n="Label",cx=81.6,cy=26.1,w=140,h=34.7,ts=34.7,color={0,0,0,0},t="R$ 219"},
{i=345,p=332,k="F",n="SelectedBuy",v=0,cx=80.1,cy=294.6,w=219.8,h=111.6,r=-2.1},
{i=346,p=345,k="L",n="Panel",tint={255,194,90},img="K_FACEC2",cx=136.9,cy=60.8,w=178,h=66},
{i=347,p=345,k="L",n="BuyTexture",img="R30",cx=136.9,cy=56.8,w=166,h=54},
{i=348,p=345,k="L",n="SplatBuy",tint={255,194,90},r=-33.57,img="K_SPLAT",cx=48.4,cy=55.9,w=70,h=73.02},
{i=349,p=345,k="T",n="Label",cx=135.8,cy=56.3,w=154.2,h=34.7,ts=34.7,color={0,0,0,0},t="R$ 219"},
{i=350,p=332,k="B",n="GiftBtn",cx=222.4,cy=291.8,w=51.5,h=51.5},
{i=351,p=350,k="L",n="Face",img="R22",cx=26,cy=30,w=66,h=66},
{i=352,p=350,k="L",n="Icon",img="R23",cx=26.3,cy=26.2,w=33,h=32},
{i=353,p=310,k="F",n="Card3",cx=721,cy=172.6,w=266,h=345.1},
{i=354,p=353,k="L",n="Plate",tint={197,140,60},img="R12",cx=137.1,cy=173,w=261,h=348},
{i=355,p=353,k="L",n="Main",img="R56",cx=136.9,cy=174.6,w=265,h=351},
{i=356,p=353,k="L",n="Shade",img="R26",cx=136.9,cy=172.6,w=253,h=339},
{i=357,p=353,k="L",n="Texture",img="R57",cx=136.9,cy=172.6,w=253,h=339},
{i=358,p=353,k="L",n="Texture",img="R16",cx=131,cy=167.5,w=264,h=329},
{i=359,p=353,k="F",n="Item",cx=134,cy=136.3,w=218.8,h=167.7},
{i=360,p=359,k="L",n="Art",img="R60",cx=109.5,cy=87,w=233,h=182},
{i=361,p=353,k="T",n="Name",cx=136.83,cy=224.7,w=230,h=23.8,ts=23.8,t="30,000 Coins"},
{i=362,p=353,k="T",n="Sub",cx=136.84,cy=251.3,w=230,h=17.4,ts=17.4,color={207,207,207,0},t="+24% Bonus"},
{i=363,p=353,k="B",n="BuyBtn",cx=107.1,cy=291.8,w=163.2,h=51.5},
{i=364,p=363,k="L",n="Face",tint={255,194,90},img="K_FACEC2",cx=82,cy=30,w=178,h=66},
{i=365,p=363,k="T",n="Label",cx=81.6,cy=26.1,w=140,h=34.7,ts=34.7,color={0,0,0,0},t="R$ 479"},
{i=366,p=353,k="F",n="SelectedBuy",v=0,cx=80.1,cy=294.6,w=219.8,h=111.6,r=-2.1},
{i=367,p=366,k="L",n="Panel",tint={255,194,90},img="K_FACEC2",cx=136.9,cy=60.8,w=178,h=66},
{i=368,p=366,k="L",n="BuyTexture",img="R30",cx=136.9,cy=56.8,w=166,h=54},
{i=369,p=366,k="L",n="SplatBuy",tint={255,194,90},r=-33.57,img="K_SPLAT",cx=48.4,cy=55.9,w=70,h=73.02},
{i=370,p=366,k="T",n="Label",cx=135.8,cy=56.3,w=154.2,h=34.7,ts=34.7,color={0,0,0,0},t="R$ 479"},
{i=371,p=353,k="B",n="GiftBtn",cx=222.4,cy=291.8,w=51.5,h=51.5},
{i=372,p=371,k="L",n="Face",img="R22",cx=26,cy=30,w=66,h=66},
{i=373,p=371,k="L",n="Icon",img="R23",cx=26.3,cy=26.2,w=33,h=32},
{i=374,p=353,k="F",n="Tag",cx=74.5,cy=27,w=105,h=32},
{i=375,p=374,k="F",n="Inner",cx=52.5,cy=16,w=105,h=32},
{i=376,p=375,k="F",n="Sticker",cx=52.5,cy=16,w=105,h=32},
{i=377,p=376,k="L",n="Shape",img="R42",cx=52.5,cy=20,w=119,h=46},
{i=378,p=376,k="T",n="Label",cx=52.5,cy=16,w=115.3,h=23.1,ts=23.1,t="POPULAR"},
{i=379,p=310,k="F",n="Card4",cx=1015,cy=172.6,w=266,h=345.1},
{i=380,p=379,k="L",n="Plate",tint={197,140,60},img="R12",cx=137.1,cy=173,w=261,h=348},
{i=381,p=379,k="L",n="Main",img="R56",cx=136.9,cy=174.6,w=265,h=351},
{i=382,p=379,k="L",n="Shade",img="R26",cx=136.9,cy=172.6,w=253,h=339},
{i=383,p=379,k="L",n="Texture",img="R57",cx=136.9,cy=172.6,w=253,h=339},
{i=384,p=379,k="L",n="Texture",img="R16",cx=131,cy=167.5,w=264,h=329},
{i=385,p=379,k="F",n="Item",cx=136.8,cy=137.2,w=236.8,h=166.7},
{i=386,p=385,k="L",n="Art",img="R61",cx=118.5,cy=86.5,w=251,h=181},
{i=387,p=379,k="T",n="Name",cx=136.79,cy=224.7,w=230,h=23.8,ts=23.8,t="65,000 Coins"},
{i=388,p=379,k="T",n="Sub",cx=136.84,cy=251.3,w=230,h=17.4,ts=17.4,color={207,207,207,0},t="+43% Bonus"},
{i=389,p=379,k="B",n="BuyBtn",cx=107.1,cy=291.8,w=163.2,h=51.5},
{i=390,p=389,k="L",n="Face",tint={255,194,90},img="K_FACEC2",cx=82,cy=30,w=178,h=66},
{i=391,p=389,k="T",n="Label",cx=81.6,cy=26.1,w=140,h=34.7,ts=34.7,color={0,0,0,0},t="R$ 899"},
{i=392,p=379,k="F",n="SelectedBuy",v=0,cx=80.1,cy=294.6,w=219.8,h=111.6,r=-2.1},
{i=393,p=392,k="L",n="Panel",tint={255,194,90},img="K_FACEC2",cx=136.9,cy=60.8,w=178,h=66},
{i=394,p=392,k="L",n="BuyTexture",img="R30",cx=136.9,cy=56.8,w=166,h=54},
{i=395,p=392,k="L",n="SplatBuy",tint={255,194,90},r=-33.57,img="K_SPLAT",cx=48.4,cy=55.9,w=70,h=73.02},
{i=396,p=392,k="T",n="Label",cx=135.8,cy=56.3,w=154.2,h=34.7,ts=34.7,color={0,0,0,0},t="R$ 899"},
{i=397,p=379,k="B",n="GiftBtn",cx=222.4,cy=291.8,w=51.5,h=51.5},
{i=398,p=397,k="L",n="Face",img="R22",cx=26,cy=30,w=66,h=66},
{i=399,p=397,k="L",n="Icon",img="R23",cx=26.3,cy=26.2,w=33,h=32},
{i=400,p=310,k="F",n="Card5",cx=1456,cy=172.6,w=560,h=345.1},
{i=401,p=400,k="L",n="Plate",tint={197,140,60},img="R50",cx=284.1,cy=173,w=555,h=348},
{i=402,p=400,k="L",n="Main",img="R62",cx=283.9,cy=174.6,w=559,h=351},
{i=403,p=400,k="L",n="Shade",img="R52",cx=283.9,cy=172.6,w=547,h=339},
{i=404,p=400,k="L",n="Texture",img="R63",cx=283.9,cy=172.6,w=547,h=339},
{i=405,p=400,k="L",n="Texture",img="R54",cx=278,cy=167.5,w=558,h=329},
{i=406,p=400,k="F",n="Item",cx=191.4,cy=166.7,w=321.7,h=211.4},
{i=407,p=406,k="L",n="Art",img="R64",cx=161,cy=109,w=336,h=226},
{i=408,p=400,k="T",n="Name",cx=431.42,cy=174.7,w=248,h=39.3,ts=39.3,t="150,000 Coins"},
{i=409,p=400,k="T",n="Sub",cx=431.49,cy=210.4,w=248,h=25.4,ts=25.4,color={255,194,90,0},t="+65% Bonus"},
{i=410,p=400,k="B",n="BuyBtn",cx=401.7,cy=291.8,w=163.2,h=51.5},
{i=411,p=410,k="L",n="Face",tint={255,194,90},img="K_FACEC2",cx=82,cy=30,w=178,h=66},
{i=412,p=410,k="T",n="Label",cx=81.6,cy=26.1,w=140,h=34.7,ts=34.7,color={0,0,0,0},t="R$ 1,799"},
{i=413,p=400,k="F",n="SelectedBuy",v=0,cx=374.8,cy=294.6,w=219.8,h=111.6,r=-2.1},
{i=414,p=413,k="L",n="Panel",tint={255,194,90},img="K_FACEC2",cx=136.9,cy=60.8,w=178,h=66},
{i=415,p=413,k="L",n="BuyTexture",img="R30",cx=136.9,cy=56.8,w=166,h=54},
{i=416,p=413,k="L",n="SplatBuy",tint={255,194,90},r=-33.57,img="K_SPLAT",cx=48.4,cy=55.9,w=70,h=73.02},
{i=417,p=413,k="T",n="Label",cx=135.8,cy=56.3,w=154.2,h=34.7,ts=34.7,color={0,0,0,0},t="R$ 1,799"},
{i=418,p=400,k="B",n="GiftBtn",cx=517,cy=291.8,w=51.5,h=51.5},
{i=419,p=418,k="L",n="Face",img="R22",cx=26,cy=30,w=66,h=66},
{i=420,p=418,k="L",n="Icon",img="R23",cx=26.3,cy=26.2,w=33,h=32},
{i=421,p=400,k="F",n="Tag",cx=82.5,cy=26.5,w=121,h=31},
{i=422,p=421,k="F",n="Inner",cx=60.5,cy=15.5,w=121,h=31},
{i=423,p=422,k="F",n="Sticker",cx=60.5,cy=15.5,w=121,h=31},
{i=424,p=423,k="L",n="Shape",img="R44",cx=59.5,cy=19.5,w=133,h=45},
{i=425,p=423,k="T",n="Label",cx=60.5,cy=15.5,w=132.3,h=23.1,ts=23.1,color={0,0,0,0},t="BEST VALUE"},
{i=426,p=0,k="F",n="Featured",cx=545.3,cy=504,w=928.5,h=814.1},
{i=427,p=426,k="L",n="Border",img="R65",cx=436.2,cy=416.8,w=909,h=851},
{i=428,p=426,k="L",n="Art",img="R66",cx=435.8,cy=407.3,w=866,h=809},
{i=429,p=426,k="L",n="SplatOnBorder",tint={73,243,101},r=40,img="K_SPLAT",cx=843.95,cy=603.05,w=120,h=120},
{i=430,p=426,k="F",n="FeaturedTag",cx=119.7,cy=60.8,w=176,h=40.1},
{i=431,p=430,k="L",n="Shape",img="R68",cx=88.5,cy=24.5,w=191,h=55},
{i=432,p=430,k="T",n="Label",cx=88,cy=20,w=190.6,h=23.1,ts=23.1,t="FEATURED"},
{i=433,p=426,k="F",n="Heading",cx=128.5,cy=165.8,w=184.4,h=122.1},
{i=434,p=433,k="T",n="Title",cx=210,cy=43.1,w=420,h=82.4,ts=82.4,ax="L",t="KOI"},
{i=435,p=433,k="T",n="Subtitle",cx=190.4,cy=103.4,w=380,h=34.9,ts=34.9,ax="L",color={242,178,74,0},t="SKIN BUNDLE"},
{i=436,p=426,k="F",n="RarityTag",cx=122.7,cy=259.8,w=176,h=40.1},
{i=437,p=436,k="F",n="Tag",cx=88,cy=20,w=176,h=40.1},
{i=438,p=437,k="L",n="Shape",img="R69",cx=88.5,cy=24.5,w=191,h=55},
{i=439,p=437,k="T",n="Label",cx=88,cy=20,w=190.6,h=23.1,ts=23.1,t="LEGENDARY"},
{i=440,p=426,k="T",n="Includes",cx=227.15,cy=304.6,w=380,h=19.8,ts=19.8,ax="L",color={180,180,180,0},t="INCLUDES INK AK • INK PISTOL SKINS"},
{i=441,p=426,k="F",n="Timer",cx=145.9,cy=742.6,w=215,h=45.1},
{i=442,p=441,k="F",n="Pill",cx=107.5,cy=22.6,w=215,h=45.1,bg={38,38,38,0},corner=22.56},
{i=443,p=441,k="L",n="Clock",tint={245,184,58},img="R70",cx=28.1,cy=22.4,w=25,h=25},
{i=444,p=441,k="T",n="Label",cx=128.8,cy=22.4,w=160,h=22.2,ts=22.2,ax="L",t="ENDS IN 2D 14H"},
{i=445,p=426,k="F",n="Price",cx=603.5,cy=728.3,w=417,h=98.8},
{i=446,p=445,k="B",n="BuyBtn",cx=179.5,cy=63.8,w=255,h=70},
{i=447,p=446,k="L",n="Face",tint={255,194,90},img="K_FACEF",cx=127.5,cy=39,w=269,h=84},
{i=448,p=446,k="T",n="Label",cx=127.5,cy=35.5,w=220,h=46.2,ts=46.2,color={0,0,0,0},t="R$ 799"},
{i=449,p=445,k="F",n="SelectedBuy",v=0,cx=138.5,cy=66.7,w=342,h=165,r=-2},
{i=450,p=449,k="L",n="Panel",tint={255,194,90},img="K_FACEF",cx=212.1,cy=85,w=269,h=84},
{i=451,p=449,k="L",n="BuyTexture",img="R72",cx=212.1,cy=81.5,w=257,h=73},
{i=452,p=449,k="L",n="SplatBuy",tint={255,194,90},r=-41.39,img="K_SPLAT",cx=81.2,cy=82.8,w=97.83,h=95.69},
{i=453,p=449,k="T",n="Label",cx=212.1,cy=81.4,w=168.3,h=46.2,ts=46.2,color={0,0,0,0},t="R$ 799"},
{i=454,p=445,k="B",n="GiftBtn",cx=382,cy=63.8,w=70,h=70},
{i=455,p=454,k="L",n="Face",img="R74",cx=35.3,cy=40.8,w=89,h=89},
{i=456,p=454,k="L",n="Icon",img="R75",cx=35.1,cy=35.2,w=43,h=42},
{i=457,p=445,k="F",n="OldPrice",cx=315.3,cy=16.1,w=58.9,h=39.3,r=-8},
{i=458,p=457,k="T",n="Label",cx=33,cy=19.6,w=59.1,h=25.1,font="Montserrat:Black",ts=25.1,ax="L",color={138,138,138,0},t="1,149"},
{i=459,p=457,k="F",n="Strike",cx=29.4,cy=19.8,w=53.2,h=2.9,bg={138,138,138,0}},
{i=460,p=445,k="F",n="Discount",cx=39.9,cy=26.1,w=79.7,h=32.6},
{i=461,p=460,k="F",n="Sticker",cx=39.9,cy=16.3,w=80.8,h=35.4,r=-2},
{i=462,p=461,k="L",n="Shape",tint={243,73,110},img="R76",cx=40.5,cy=17.8,w=81,h=32},
{i=463,p=461,k="T",n="Label",cx=40.4,cy=17.9,w=54.7,h=23.1,ts=23.1,t="-30%"},
{i=464,p=426,k="L",n="KoiAK",cx=609,cy=248,w=480,h=241.6,r=-8,fill="22c84a98:FILL",img="R77"},
{i=465,p=426,k="L",n="KoiPistol",cx=559,cy=528,w=300,h=268.5,r=4,fill="4f45baac:FILL",img="R78"},
{i=466,p=0,k="F",n="GemConfirm",v=0,cx=960,cy=540,w=1920,h=1080},
{i=467,p=466,k="F",n="Dim",cx=960,cy=540,w=1920,h=1080,bg={10,4,24,0.55}},
{i=468,p=466,k="L",n="Panel",img="R79",cx=960,cy=544,w=656,h=576},
{i=469,p=466,k="T",n="Title",cx=959.99,cy=302.2,w=400,h=34.7,ts=34.7,color={255,194,74,0},t="BUY WITH GEMS"},
{i=470,p=466,k="F",n="Tile",cx=749,cy=421,w=150,h=150},
{i=471,p=470,k="F",n="Plate",cx=75,cy=75,w=150,h=150,bg={188,1,245,0},corner=16},
{i=472,p=470,k="L",n="Item",cx=75,cy=75,w=130,h=130,fill="304a46f9:FIT",img="R80"},
{i=473,p=466,k="T",n="Name",cx=1046,cy=379.4,w=400,h=37,ts=37,ax="L",t="Cosmic Vault Crate"},
{i=474,p=466,k="T",n="Sub",cx=1046.05,cy=417.3,w=400,h=25.4,ts=25.4,ax="L",color={207,207,207,0},t="Epic · Weapon Skin Crate"},
{i=475,p=466,k="F",n="Price",cx=896.5,cy=464,w=101,h=40},
{i=476,p=475,k="L",n="GemIcon",cx=20,cy=20,w=40,h=40,fill="bce7b4e2:SHEET",img="R81"},
{i=477,p=475,k="T",n="Label",cx=78.1,cy=19.4,w=60.2,h=37,ts=37,ax="L",color={255,194,90,0},t="600"},
{i=478,p=466,k="F",n="Odds",cx=921.3,cy=608.5,w=494.6,h=185},
{i=479,p=478,k="F",n="Row1",cx=247.3,cy=51.5,w=494.6,h=27},
{i=480,p=479,k="F",n="Dot",cx=9,cy=14,w=18,h=18,bg={233,233,233,0},corner=-1},
{i=481,p=479,k="T",n="Rarity",cx=77.6,cy=13.3,w=95.2,h=25.4,ts=25.4,ax="L",t="Common"},
{i=482,p=479,k="T",n="Percent",cx=322.7,cy=13.3,w=47.5,h=25.4,ts=25.4,ax="L",t="35%"},
{i=483,p=479,k="F",n="Bar",cx=427.3,cy=14,w=134.6,h=10,bg={233,233,233,0},corner=5},
{i=484,p=478,k="F",n="Row2",cx=237.7,cy=81.5,w=475.4,h=27},
{i=485,p=484,k="F",n="Dot",cx=9,cy=14,w=18,h=18,bg={1,245,17,0},corner=-1},
{i=486,p=484,k="T",n="Rarity",cx=90.8,cy=13.3,w=121.7,h=25.4,ts=25.4,ax="L",t="Uncommon"},
{i=487,p=484,k="T",n="Percent",cx=321.8,cy=13.3,w=49.6,h=25.4,ts=25.4,ax="L",t="30%"},
{i=488,p=484,k="F",n="Bar",cx=417.7,cy=14,w=115.4,h=10,bg={1,245,17,0},corner=5},
{i=489,p=478,k="F",n="Row3",cx=214.6,cy=111.5,w=429.2,h=27},
{i=490,p=489,k="F",n="Dot",cx=9,cy=14,w=18,h=18,bg={1,146,245,0},corner=-1},
{i=491,p=489,k="T",n="Rarity",cx=56.4,cy=13.3,w=52.8,h=25.4,ts=25.4,ax="L",t="Rare"},
{i=492,p=489,k="T",n="Percent",cx=324.1,cy=13.3,w=44.3,h=25.4,ts=25.4,ax="L",t="18%"},
{i=493,p=489,k="F",n="Bar",cx=394.6,cy=14,w=69.2,h=10,bg={1,146,245,0},corner=5},
{i=494,p=478,k="F",n="Row4",cx=201.2,cy=141.5,w=402.3,h=27},
{i=495,p=494,k="F",n="Dot",cx=9,cy=14,w=18,h=18,bg={188,1,245,0},corner=-1},
{i=496,p=494,k="T",n="Rarity",cx=54.3,cy=13.3,w=48.5,h=25.4,ts=25.4,ax="L",t="Epic"},
{i=497,p=494,k="T",n="Percent",cx=326,cy=13.3,w=40,h=25.4,ts=25.4,ax="L",t="11%"},
{i=498,p=494,k="F",n="Bar",cx=381.2,cy=14,w=42.3,h=10,bg={188,1,245,0},corner=5},
{i=499,p=478,k="F",n="Row5",cx=191.5,cy=171.5,w=383.1,h=27},
{i=500,p=499,k="F",n="Dot",cx=9,cy=14,w=18,h=18,bg={245,143,1,0},corner=-1},
{i=501,p=499,k="T",n="Rarity",cx=89.2,cy=13.3,w=118.5,h=25.4,ts=25.4,ax="L",t="Legendary"},
{i=502,p=499,k="T",n="Percent",cx=328.4,cy=13.3,w=34.7,h=25.4,ts=25.4,ax="L",t="6%"},
{i=503,p=499,k="F",n="Bar",cx=371.5,cy=14,w=23.1,h=10,bg={245,143,1,0},corner=5},
{i=504,p=478,k="T",n="Title",cx=32.2,cy=13.3,w=64.4,h=25.4,ts=25.4,ax="L",color={255,194,74,0},t="ODDS"},
{i=505,p=466,k="B",n="CancelBtn",cx=799,cy=758,w=250,h=60},
{i=506,p=505,k="L",n="Face",img="R82",cx=125,cy=34,w=266,h=76},
{i=507,p=505,k="T",n="Label",cx=125,cy=29.9,w=200,h=32.3,ts=32.3,t="CANCEL"},
{i=508,p=466,k="B",n="BuyBtn",cx=1121,cy=758,w=250,h=60},
{i=509,p=508,k="L",n="Face",img="R83",cx=125,cy=34,w=266,h=76},
{i=510,p=508,k="L",n="GemIcon",cx=73,cy=30,w=36,h=36,fill="bce7b4e2:SHEET",img="R84"},
{i=511,p=508,k="T",n="Label",cx=157,cy=30.2,w=120,h=34.7,ts=34.7,ax="L",color={0,0,0,0},t="600"},
{i=512,p=0,k="F",n="GiftPicker",v=0,cx=960,cy=540,w=1920,h=1080},
{i=513,p=512,k="F",n="Dim",cx=960,cy=540,w=1920,h=1080,bg={10,4,24,0.55}},
{i=514,p=512,k="L",n="Panel",img="R85",cx=960,cy=544,w=636,h=676},
{i=515,p=512,k="T",n="Title",cx=960.05,cy=252.2,w=400,h=34.7,ts=34.7,color={255,194,74,0},t="SEND A GIFT"},
{i=516,p=512,k="T",n="Sub",cx=960.02,cy=289.3,w=400,h=25.4,ts=25.4,color={207,207,207,0},t="Lotus · R$ 279"},
{i=517,p=512,k="F",n="Search",cx=960,cy=344,w=560,h=52},
{i=518,p=517,k="F",n="Box",cx=280,cy=26,w=560,h=52,bg={14,14,14,0},corner=12},
{i=519,p=517,k="F",n="Icon",cx=29.7,cy=27.2,w=21.4,h=24.5},
{i=520,p=519,k="F",n="Lens",cx=8.5,cy=8.5,w=17,h=17,stroke={138,138,138,0,2.6,"I"},corner=-1},
{i=521,p=519,k="F",n="Stick",cx=17.1,cy=20.2,w=9,h=3,r=45,bg={138,138,138,0},corner=1.5},
{i=522,p=517,k="T",n="Placeholder",cx=254,cy=26.2,w=400,h=24.3,ts=24.3,ax="L",color={138,138,138,0},t="Search any username"},
{i=523,p=512,k="F",n="Row1",cx=960,cy=423,w=560,h=74},
{i=524,p=523,k="F",n="Bg",cx=280,cy=37,w=560,h=74,bg={255,194,90,0.84},stroke={255,194,90,0.3,2,"I"},corner=12},
{i=525,p=523,k="F",n="Avatar",cx=39,cy=37,w=54,h=54},
{i=526,p=525,k="F",n="Circle",cx=27,cy=27,w=54,h=54,bg={255,92,168,0},corner=-1},
{i=527,p=525,k="T",n="Initial",cx=29.5,cy=26.9,w=21,h=32.3,ts=32.3,ax="L",t="S"},
{i=528,p=523,k="T",n="Name",cx=232.05,cy=24.7,w=300,h=30,ts=30,ax="L",t="SplatQueen"},
{i=529,p=523,k="T",n="Handle",cx=247,cy=52.3,w=330,h=19.6,ts=19.6,ax="L",color={154,154,154,0},t="@splatqueen  ·  in this server"},
{i=530,p=523,k="B",n="GiftBtn",cx=486,cy=37,w=116,h=46},
{i=531,p=530,k="L",n="Face",tint={255,194,90},img="R86",cx=58,cy=23,w=118,h=48},
{i=532,p=530,k="T",n="Label",cx=58,cy=23,w=100,h=27.7,ts=27.7,color={0,0,0,0},t="GIFT"},
{i=533,p=512,k="F",n="Row2",cx=960,cy=509,w=560,h=74},
{i=534,p=533,k="F",n="Bg",cx=280,cy=37,w=560,h=74,bg={255,255,255,0.94},corner=12},
{i=535,p=533,k="F",n="Avatar",cx=39,cy=37,w=54,h=54},
{i=536,p=535,k="F",n="Circle",cx=27,cy=27,w=54,h=54,bg={58,168,255,0},corner=-1},
{i=537,p=535,k="T",n="Initial",cx=29.2,cy=26.9,w=11.4,h=32.3,ts=32.3,ax="L",t="I"},
{i=538,p=533,k="T",n="Name",cx=231.95,cy=24.7,w=300,h=30,ts=30,ax="L",t="InkMaster"},
{i=539,p=533,k="T",n="Handle",cx=247,cy=52.3,w=330,h=19.6,ts=19.6,ax="L",color={154,154,154,0},t="@ink_master  ·  in this server"},
{i=540,p=533,k="B",n="GiftBtn",cx=486,cy=37,w=116,h=46},
{i=541,p=540,k="L",n="Face",tint={255,194,90},img="R86",cx=58,cy=23,w=118,h=48},
{i=542,p=540,k="T",n="Label",cx=58,cy=23,w=100,h=27.7,ts=27.7,color={0,0,0,0},t="GIFT"},
{i=543,p=512,k="F",n="Row3",cx=960,cy=595,w=560,h=74},
{i=544,p=543,k="F",n="Bg",cx=280,cy=37,w=560,h=74,bg={255,255,255,0.94},corner=12},
{i=545,p=543,k="F",n="Avatar",cx=39,cy=37,w=54,h=54},
{i=546,p=545,k="F",n="Circle",cx=27,cy=27,w=54,h=54,bg={73,243,101,0},corner=-1},
{i=547,p=545,k="T",n="Initial",cx=29.7,cy=26.9,w=28.4,h=32.3,ts=32.3,ax="L",t="M"},
{i=548,p=543,k="T",n="Name",cx=232,cy=24.7,w=300,h=30,ts=30,ax="L",t="Mochi"},
{i=549,p=543,k="T",n="Handle",cx=247.05,cy=52.3,w=330,h=19.6,ts=19.6,ax="L",color={154,154,154,0},t="@mochi_42  ·  in this server"},
{i=550,p=543,k="B",n="GiftBtn",cx=486,cy=37,w=116,h=46},
{i=551,p=550,k="L",n="Face",tint={255,194,90},img="R86",cx=58,cy=23,w=118,h=48},
{i=552,p=550,k="T",n="Label",cx=58,cy=23,w=100,h=27.7,ts=27.7,color={0,0,0,0},t="GIFT"},
{i=553,p=512,k="F",n="Row4",cx=960,cy=681,w=560,h=74,op=0.5},
{i=554,p=553,k="F",n="Bg",cx=280,cy=37,w=560,h=74,bg={255,255,255,0.94},corner=12},
{i=555,p=553,k="F",n="Avatar",cx=39,cy=37,w=54,h=54},
{i=556,p=555,k="F",n="Circle",cx=27,cy=27,w=54,h=54,bg={255,194,90,0},corner=-1},
{i=557,p=555,k="T",n="Initial",cx=29.5,cy=26.9,w=22,h=32.3,ts=32.3,ax="L",t="R"},
{i=558,p=553,k="T",n="Name",cx=232.05,cy=24.7,w=300,h=30,ts=30,ax="L",t="RexTheRoller"},
{i=559,p=553,k="T",n="Handle",cx=246.95,cy=52.3,w=330,h=19.6,ts=19.6,ax="L",color={154,154,154,0},t="@rexroller  ·  in this server"},
{i=560,p=553,k="T",n="Owned",cx=506.4,cy=36.8,w=88.8,h=25.4,ts=25.4,ax="L",color={154,154,154,0},t="OWNED"},
{i=561,p=512,k="B",n="CancelBtn",cx=960,cy=808,w=250,h=60},
{i=562,p=561,k="L",n="Face",img="R82",cx=125,cy=34,w=266,h=76},
{i=563,p=561,k="T",n="Label",cx=125,cy=29.9,w=200,h=32.3,ts=32.3,t="CANCEL"},
{i=564,p=0,k="F",n="ToastCrate",v=0,cx=960,cy=923,w=760,h=86},
{i=565,p=564,k="L",n="Panel",img="R87",cx=380.5,cy=47,w=777,h=102},
{i=566,p=564,k="L",n="Icon",cx=48,cy=43,w=68,h=68,fill="304a46f9:FIT",img="R88"},
{i=567,p=564,k="B",n="OpenBtn",cx=670,cy=43,w=140,h=52},
{i=568,p=567,k="L",n="Face",tint={255,194,90},img="R89",cx=70,cy=26,w=142,h=54},
{i=569,p=567,k="T",n="Label",cx=70,cy=26.2,w=120,h=30,ts=30,color={0,0,0,0},t="OPEN"},
{i=570,p=564,k="T",n="Line1",cx=336,cy=22.3,w=480,h=31.2,ts=31.2,ax="L",t="+1 Cosmic Vault Crate"},
{i=571,p=564,k="T",n="Line2",cx=335.95,cy=55.5,w=480,h=22,ts=22,ax="L",color={207,207,207,0},t="added to your Inventory"},
{i=572,p=0,k="F",n="ToastGift",v=0,cx=960,cy=923,w=760,h=86},
{i=573,p=572,k="L",n="Panel",img="R87",cx=380.5,cy=47,w=777,h=102},
{i=574,p=572,k="L",n="Icon",img="R90",cx=48.1,cy=48.4,w=86,h=86},
{i=575,p=572,k="T",n="Line1",cx=336,cy=22.3,w=480,h=31.2,ts=31.2,ax="L",t="Gift sent to SplatQueen!"},
{i=576,p=572,k="T",n="Line2",cx=336,cy=55.5,w=480,h=22,ts=22,ax="L",color={207,207,207,0},t="if they're offline, it waits in their gift inbox"},
{i=577,p=0,k="F",n="NotEnough",v=0,cx=1406.7,cy=807,w=300,h=50},
{i=578,p=577,k="F",n="Shape",cx=150,cy=25,w=300,h=50,bg={21,21,21,0},corner=12,shadows={{0,4,7,0,0,0,0,0.55,0}}},
{i=579,p=577,k="T",n="Label",cx=150,cy=25,w=280,h=27.7,ts=27.7,t="Need 300 more gems"}
}
local ASSETS = {K_FACEC2="rbxassetid://95329302008173",K_FACEF="rbxassetid://117600527831101",K_PAT="rbxassetid://78746194294985",K_SPLAT="rbxassetid://97457283276672",R10="rbxassetid://125839059327353",R11="rbxassetid://118308422909717",R12="rbxassetid://126293918030671",R13="rbxassetid://102737867769706",R14="rbxassetid://84108498773740",R15="rbxassetid://117982631455713",R16="rbxassetid://80327770608422",R17="rbxassetid://130873340213183",R20="rbxassetid://128273839978034",R22="rbxassetid://108858788792541",R23="rbxassetid://71154334370402",R24="rbxassetid://91023804818279",R25="rbxassetid://101997899380878",R26="rbxassetid://84108498773740",R27="rbxassetid://86037961341681",R28="rbxassetid://132941475030954",R30="rbxassetid://128273839978034",R31="rbxassetid://134104110312975",R32="rbxassetid://78605382356091",R33="rbxassetid://74660364714171",R34="rbxassetid://110045079065238",R35="rbxassetid://79018485690502",R36="rbxassetid://117370120261388",R37="rbxassetid://102737867769706",R38="rbxassetid://131129117825558",R39="rbxassetid://117982631455713",R4="rbxassetid://138792083254063",R40="rbxassetid://83817893162394",R41="rbxassetid://115322042204599",R42="rbxassetid://139118891088321",R43="rbxassetid://123975603345765",R44="rbxassetid://79736123031045",R46="rbxassetid://85712836713932",R47="rbxassetid://82055944257541",R48="rbxassetid://120500633016658",R49="rbxassetid://121441538207359",R5="rbxassetid://117373718108740",R50="rbxassetid://115150312713656",R51="rbxassetid://103357360566947",R52="rbxassetid://92760634631172",R53="rbxassetid://125342563845221",R54="rbxassetid://91755221727809",R55="rbxassetid://79117113486220",R56="rbxassetid://87759273059582",R57="rbxassetid://116744041570775",R58="rbxassetid://109718881380457",R59="rbxassetid://111767136511381",R6="rbxassetid://136366662359174",R60="rbxassetid://78887608863398",R61="rbxassetid://85624223826013",R62="rbxassetid://86804750920159",R63="rbxassetid://77908250675602",R64="rbxassetid://103178251745623",R65="rbxassetid://114753223430204",R66="rbxassetid://92565659280952",R68="rbxassetid://70690908074171",R69="rbxassetid://81165907497610",R7="rbxassetid://84243658160584",R70="rbxassetid://95532265097832",R72="rbxassetid://72694186017701",R74="rbxassetid://90610499689542",R75="rbxassetid://73930698752321",R76="rbxassetid://83519199078420",R77="rbxassetid://92511583084759",R78="rbxassetid://134648869925855",R79="rbxassetid://75409086414825",R8="rbxassetid://83477828329131",R80="rbxassetid://100897509682604",R81="rbxassetid://94935050605791",R82="rbxassetid://108736973715451",R83="rbxassetid://125848498866260",R84="rbxassetid://120007759422042",R85="rbxassetid://101313230184535",R86="rbxassetid://92885320445182",R87="rbxassetid://95892798178330",R88="rbxassetid://100897509682604",R89="rbxassetid://72285993361109",R9="rbxassetid://93848657319439",R90="rbxassetid://138446829205830"}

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
