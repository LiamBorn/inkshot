"""Rebuild plan_raw.lua (elements 1-255 of the planner's stored plan, Figma TEMP node 1691:170) from plan_part1.lua
(elements 1-40, copied from the sheet call) + the lines below (41-255, copied from the stored plan's slice), with the
repeated CLAIM blocks and daily rows generated. Verified with plan_hash.py against len 19567 / hash 2405762748.
"""
GRAD = 'grad={rot=0,keys={{0,174,255,187,0},{1,73,243,101,0}}}'


def claim(b, p, k, visible=False):
    v = "" if visible else "v=0,"
    return [
        '{i=%d,p=%d,k="B",n="ClaimBtn",%scx=1050.9,cy=38.4,w=128,h=46}' % (b, p, v),
        '{i=%d,p=%d,k="L",n="Art",img="R%d",cx=64,cy=23,w=160,h=78}' % (b + 1, b, k),
        '{i=%d,p=%d,k="T",n="Label",cx=62,cy=25,w=67.6,h=23.1,ts=23.1,t="CLAIM"}' % (b + 2, b),
        '{i=%d,p=%d,k="F",n="Claimed",v=0,cx=64,cy=23,w=128,h=46}' % (b + 3, b),
        '{i=%d,p=%d,k="L",n="Art",tint={27,27,27},img="R%d",cx=64,cy=23,w=130,h=48}' % (b + 4, b + 3, k + 1),
        '{i=%d,p=%d,k="T",n="Label",cx=73,cy=25,w=71.8,h=17.3,ts=17.3,color={143,143,143,0},t="CLAIMED"}' % (b + 5, b + 3),
        '{i=%d,p=%d,k="L",n="Check",tint={143,143,143},img="R%d",cx=28.7,cy=25.5,w=18,h=15}' % (b + 6, b + 3, k + 2),
        '{i=%d,p=%d,k="L",n="Splat",v=0,img="R%d",cx=3.3,cy=28.6,w=88,h=79}' % (b + 7, b, k + 3),
    ]


def daily(b, row, cy, k, tcx, tw, title, pcx, pw, fcx, fw, ccx, cw, count):
    L = [
        '{i=%d,p=101,k="F",n="DailyRow%d",cx=575.5,cy=%s,w=1145.3,h=76.8}' % (b, row, cy),
        '{i=%d,p=%d,k="L",n="Card",img="R%d",cx=572.7,cy=43.5,w=1159,h=91}' % (b + 1, b, k),
        '{i=%d,p=%d,k="T",n="Title",cx=%s,cy=27.5,w=%s,h=21.4,ts=21.4,ax="L",t="%s"}' % (b + 2, b, tcx, tw, title),
        '{i=%d,p=%d,k="F",n="Progress",cx=%s,cy=53.8,w=%s,h=19}' % (b + 3, b, pcx, pw),
        '{i=%d,p=%d,k="F",n="Bar",cx=287.5,cy=9.5,w=575,h=9.6,bg={21,21,21,0},corner=1.92}' % (b + 4, b + 3),
        '{i=%d,p=%d,k="F",n="Fill",cx=%s,cy=9.5,w=%s,h=9.6,%s,corner=1.92}' % (b + 5, b + 3, fcx, fw, GRAD),
        '{i=%d,p=%d,k="T",n="Count",cx=%s,cy=9.6,w=%s,h=18.3,ts=18.3,ax="L",t="%s"}' % (b + 6, b + 3, ccx, cw, count),
        '{i=%d,p=%d,k="F",n="Chips",cx=1041.8,cy=36.2,w=137.2,h=28.2}' % (b + 7, b),
        '{i=%d,p=%d,k="F",n="Coin",cx=107.1,cy=14.5,w=60.3,h=24.2}' % (b + 8, b + 7),
        '{i=%d,p=%d,k="T",n="Amount",cx=46.8,cy=12.3,w=39,h=23.1,ts=23.1,ax="L",t="250"}' % (b + 9, b + 8),
        '{i=%d,p=%d,k="L",n="Icon",cx=11.5,cy=11.5,w=23,h=23,fill="268adc1d:FILL",img="R%d"}' % (b + 10, b + 8, k + 1),
        '{i=%d,p=%d,k="F",n="Gem",cx=24.6,cy=14.1,w=49.2,h=28.2}' % (b + 11, b + 7),
        '{i=%d,p=%d,k="T",n="Amount",cx=42.3,cy=14.7,w=24.1,h=23.1,ts=23.1,ax="L",t="10"}' % (b + 12, b + 11),
        '{i=%d,p=%d,k="L",n="Icon",cx=14.1,cy=14.1,w=23,h=23,r=15,fill="bce7b4e2:SHEET",img="R%d"}' % (b + 13, b + 11, k + 2),
    ]
    return L + claim(b + 14, b, k + 3)


P2 = []
P2 += [
    '{i=41,p=39,k="T",n="Label",cx=77.7,cy=38.7,w=168.7,h=46.2,ts=46.2,t="SURE?"}',
    '{i=42,p=36,k="F",n="TimerPill",cx=261.8,cy=38.6,w=153.6,h=43.2}',
    '{i=43,p=42,k="F",n="Pill",cx=76.8,cy=21.6,w=153.6,h=43.2,bg={19,19,19,0},corner=21.6}',
    '{i=44,p=42,k="L",n="Clock",tint={255,255,255},img="R18",cx=26.4,cy=22.6,w=22,h=22}',
    '{i=45,p=42,k="T",n="Time",cx=82.5,cy=21.8,w=81.4,h=23.8,ts=23.8,t="19H 14M"}',
    '{i=46,p=7,k="F",n="SubTabs",cx=1235,cy=134,w=634,h=137.3}',
    '{i=47,p=46,k="B",n="ChallengesBtn",cx=450.7,cy=68.7,w=366.7,h=137.3}',
    '{i=48,p=47,k="L",n="TabSplat",img="R19",cx=69,cy=69,w=140,h=140}',
    '{i=49,p=47,k="L",n="ArtOn",img="R20",cx=213.7,cy=72.2,w=338,h=107}',
    '{i=50,p=47,k="L",n="Texture",img="R21",cx=213.7,cy=72.2,w=308,h=77}',
    '{i=51,p=47,k="T",n="Label",cx=213.7,cy=72.2,w=328.4,h=46.2,ts=46.2,t="CHALLENGES"}',
    '{i=52,p=46,k="B",n="RewardsBtn",cx=153,cy=74.7,w=306,h=70}',
    '{i=53,p=52,k="L",n="ArtOff",img="R22",cx=153,cy=39,w=320,h=84}',
    '{i=54,p=52,k="T",n="Label",cx=153,cy=35.5,w=201.2,h=46.2,ts=46.2,color={200,200,200,0},t="REWARDS"}',
    '{i=55,p=7,k="F",n="List",cx=1248.1,cy=617.4,w=1150.1,h=826.8}',
    '{i=56,p=55,k="F",n="Special",cx=575.1,cy=109.1,w=1150.1,h=218.1}',
    '{i=57,p=56,k="F",n="SpecialTag",cx=144.5,cy=20,w=289,h=40.1}',
    '{i=58,p=57,k="L",n="Art",img="R23",cx=144.5,cy=24.5,w=303,h=55}',
    '{i=59,p=57,k="T",n="Label",cx=143.7,cy=19.5,w=224.5,h=23.1,ts=23.1,color={255,194,74,0},t="SPECIAL CHALLENGES"}',
    # SpecialRow1
    '{i=60,p=56,k="F",n="SpecialRow1",cx=577.5,cy=89.5,w=1145.3,h=76.8}',
    '{i=61,p=60,k="L",n="Card",img="R24",cx=572.7,cy=43.5,w=1159,h=91}',
    '{i=62,p=60,k="T",n="Title",cx=180.8,cy=27.5,w=305,h=21.4,ts=21.4,ax="L",t="COMPLETE 3 DAILY CHALLENGES"}',
    '{i=63,p=60,k="F",n="Progress",cx=335.3,cy=53.8,w=612.9,h=19}',
    '{i=64,p=63,k="F",n="Bar",cx=287.5,cy=9.5,w=575,h=9.6,bg={21,21,21,0},corner=1.92}',
    '{i=65,p=63,k="F",n="Fill",cx=35.9,cy=9.6,w=71,h=10,%s,corner=1.92}' % GRAD,
    '{i=66,p=63,k="T",n="Count",cx=602.7,cy=9.6,w=31.6,h=18.3,ts=18.3,ax="L",t="0/3"}',
    '{i=67,p=60,k="F",n="Chips",cx=1071.3,cy=40,w=60.3,h=24.2}',
    '{i=68,p=67,k="F",n="Coin",cx=30.1,cy=12.1,w=60.3,h=24.2}',
    '{i=69,p=68,k="T",n="Amount",cx=46.8,cy=12.3,w=39,h=23.1,ts=23.1,ax="L",t="500"}',
    '{i=70,p=68,k="L",n="Icon",cx=11.5,cy=11.5,w=23,h=23,fill="268adc1d:FILL",img="R25"}',
]
P2 += claim(71, 60, 26)
P2 += [
    # SpecialRow2
    '{i=79,p=56,k="F",n="SpecialRow2",cx=577.5,cy=179.7,w=1145.3,h=76.8}',
    '{i=80,p=79,k="L",n="Card",img="R30",cx=572.7,cy=43.5,w=1159,h=91}',
    '{i=81,p=79,k="T",n="Title",cx=187.1,cy=27.5,w=317.8,h=21.4,ts=21.4,ax="L",t="COMPLETE ALL 3 WEEKLY QUESTS"}',
    '{i=82,p=79,k="F",n="Progress",cx=334,cy=53.8,w=610.4,h=19}',
    '{i=83,p=82,k="F",n="Bar",cx=287.5,cy=9.5,w=575,h=9.6,bg={21,21,21,0},corner=1.92}',
    '{i=84,p=82,k="F",n="Fill",cx=95.8,cy=9.5,w=191.7,h=9.6,%s,corner=1.92}' % GRAD,
    '{i=85,p=82,k="T",n="Count",cx=601.6,cy=9.6,w=28.4,h=18.3,ts=18.3,ax="L",t="1/3"}',
    '{i=86,p=79,k="F",n="Chips",cx=1036.3,cy=39.8,w=140.2,h=28.2}',
    '{i=87,p=86,k="F",n="Coin",cx=116.6,cy=14.5,w=47.3,h=24.2}',
    '{i=88,p=87,k="T",n="Amount",cx=39.9,cy=12.3,w=25.2,h=23.1,ts=23.1,ax="L",t="1K"}',
    '{i=89,p=87,k="L",n="Icon",cx=11.5,cy=11.5,w=23,h=23,fill="268adc1d:FILL",img="R31"}',
    '{i=90,p=86,k="F",n="Gem",cx=26.1,cy=14.1,w=52.2,h=28.2}',
    '{i=91,p=90,k="T",n="Amount",cx=43.9,cy=14.7,w=27.3,h=23.1,ts=23.1,ax="L",t="25"}',
    '{i=92,p=90,k="L",n="Icon",cx=14.1,cy=14.1,w=23,h=23,r=15,fill="bce7b4e2:SHEET",img="R32"}',
]
P2 += claim(93, 79, 33)
P2 += [
    '{i=101,p=55,k="F",n="Daily",cx=576.1,cy=539.9,w=1148.1,h=573.8}',
    '{i=102,p=101,k="F",n="DailyTag",cx=143.5,cy=19,w=287,h=38}',
    '{i=103,p=102,k="F",n="Tag",cx=143.5,cy=19,w=287,h=38}',
    '{i=104,p=103,k="L",n="Art",img="R37",cx=143.5,cy=19,w=319,h=70}',
    '{i=105,p=103,k="T",n="Label",cx=143.5,cy=19,w=308.2,h=23.1,ts=23.1,t="DAILY CHALLENGES"}',
    # DailyRow1 (the claimable one: ready stripe, chips left of CLAIM, CLAIM shown, the full bar's glow)
    '{i=106,p=101,k="F",n="DailyRow1",cx=575.5,cy=89,w=1145.3,h=76.8}',
    '{i=107,p=106,k="L",n="Card",img="R38",cx=572.7,cy=43.5,w=1159,h=91}',
    '{i=108,p=106,k="F",n="ReadyStripe",cx=3.4,cy=38.4,w=6.7,h=76.8,bg={73,243,101,0}}',
    '{i=109,p=106,k="T",n="Title",cx=111.9,cy=27.5,w=167.2,h=21.4,ts=21.4,ax="L",t="SPLAT 15 ENEMIES"}',
    '{i=110,p=106,k="F",n="Progress",cx=340.5,cy=53.8,w=623.4,h=19}',
    '{i=111,p=110,k="F",n="Bar",cx=287.5,cy=9.5,w=575,h=9.6,bg={21,21,21,0},corner=1.92}',
    '{i=112,p=110,k="F",n="Fill",cx=287.5,cy=9.5,w=575,h=9.6,%s,corner=1.92,shadows={{0,0,7.68,0,73,243,101,0.5,0}}}' % GRAD,
    '{i=113,p=110,k="T",n="Count",cx=608.5,cy=9.6,w=42.2,h=18.3,ts=18.3,ax="L",t="15/15"}',
    '{i=114,p=106,k="F",n="Chips",cx=865.8,cy=38.5,w=137.3,h=28.2}',
    '{i=115,p=114,k="F",n="Coin",cx=107.1,cy=14.5,w=60.3,h=24.2}',
    '{i=116,p=115,k="T",n="Amount",cx=46.8,cy=12.3,w=39,h=23.1,ts=23.1,ax="L",t="250"}',
    '{i=117,p=115,k="L",n="Icon",cx=11.5,cy=11.5,w=23,h=23,fill="268adc1d:FILL",img="R39"}',
    '{i=118,p=114,k="F",n="Gem",cx=24.6,cy=14.1,w=49.2,h=28.2}',
    '{i=119,p=118,k="T",n="Amount",cx=42.3,cy=14.7,w=24.1,h=23.1,ts=23.1,ax="L",t="10"}',
    '{i=120,p=118,k="L",n="Icon",cx=14.1,cy=14.1,w=23,h=23,r=15,fill="bce7b4e2:SHEET",img="R40"}',
]
P2 += claim(121, 106, 41, visible=True)
P2 += daily(129, 2, "178.2", 45, "118.5", "180", "INK 1,000P OF TURF", "356.1", "654.5", "38.8", "77.6", "625", "75", "135/1,000")
P2 += daily(151, 3, "267.5", 52, "139", "222.4", "GET 5 HEAD-HIT SPLATS", "334.8", "612", "230", "460", "602.3", "30.5", "4/5")
P2 += daily(173, 4, "356.8", 59, "123.6", "191.6", "DEAL 2,500 DAMAGE", "354.5", "651.4", "7.2", "14.4", "623.3", "71.8", "63/2,500")
P2 += daily(195, 5, "446.1", 66, "173.4", "290.2", "EARN 500 COINS FROM ROUNDS", "351.5", "645.4", "69", "138", "620.2", "65.5", "120/500")
P2 += daily(217, 6, "535.4", 73, "188.7", "322", "BOUNCE OFF A JUMP PAD 10 TIMES", "338.3", "619", "115", "230", "606", "37.9", "4/10")
P2 += [
    '{i=239,p=0,k="B",n="BackBtn",cx=151.7,cy=1016.7,w=265.3,h=83.5}',
    '{i=240,p=239,k="L",n="Art",tint={255,61,94},img="R80",cx=133,cy=42,w=268,h=86}',
    '{i=241,p=239,k="T",n="Label",cx=132.9,cy=42.2,w=128.8,h=46.2,ts=46.2,t="BACK"}',
    '{i=242,p=0,k="F",n="Gems",cx=1711,cy=53.5,w=224,h=61}',
    '{i=243,p=242,k="L",n="Holder",imgT=0.1,tint={14,14,14},img="R81",cx=127.7,cy=31.1,w=196,h=46}',
    '{i=244,p=242,k="B",n="PlusBtn",cx=200.4,cy=30.1,w=34.4,h=34.4}',
    '{i=245,p=244,k="L",n="Holder",img="R82",cx=17.5,cy=17.5,w=37,h=37}',
    '{i=246,p=244,k="L",n="Icon",tint={26,26,26},img="R83",cx=17.6,cy=17.7,w=18,h=18}',
    '{i=247,p=242,k="T",n="Amount",cx=115.7,cy=30.1,w=111.1,h=34.7,ts=34.7,t="999,999"}',
    '{i=248,p=242,k="L",n="Icon",cx=30.5,cy=30.5,w=49.8,h=49.8,r=15,fill="bce7b4e2:SHEET",img="R84"}',
    '{i=249,p=0,k="F",n="Coins",cx=1482,cy=54.8,w=218,h=49.6}',
    '{i=250,p=249,k="L",n="Holder",imgT=0.1,tint={14,14,14},img="R85",cx=122.1,cy=24.8,w=195,h=45}',
    '{i=251,p=249,k="B",n="PlusBtn",cx=196.7,cy=24.6,w=34.7,h=34.7}',
    '{i=252,p=251,k="L",n="Holder",img="R86",cx=17.5,cy=17.5,w=37,h=37}',
    '{i=253,p=251,k="L",n="Icon",tint={26,26,26},img="R87",cx=17.6,cy=17.7,w=18,h=18}',
    '{i=254,p=249,k="T",n="Amount",cx=110.3,cy=24.7,w=133.2,h=34.7,ts=34.7,t="999,999"}',
    '{i=255,p=249,k="L",n="Icon",cx=24.8,cy=24.8,w=49.6,h=49.6,fill="268adc1d:FILL",img="R88"}',
]
part1 = [l.strip().rstrip(",") for l in open("plan_part1.lua", encoding="utf-8") if l.strip()]
lines = part1 + P2
idx = [int(l.split(",", 1)[0][3:]) for l in lines]
assert idx == list(range(1, 256)), "element order broken"
open("plan_raw.lua", "w", encoding="utf-8").write(",\n".join(lines) + "\n")
print("plan_raw.lua:", len(lines), "elements")
