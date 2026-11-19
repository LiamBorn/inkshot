"""Writes plan_raw.lua for the Trythis import (Figma 1059:1884) without retyping 248 lines.

The planner's stored plan (TEMP page holder 1094:302, 22287 chars, hash 3140193779) is 12 top-bar lines, two rows of
10 identical splat cards (11 lines each), the Enemy row line between them, and 15 lines for Tick / Minimap / Leading.
Only the card x, the rank text width, the fill colour and the picture keys change from card to card.
Run, then: python3 <skill>/scripts/plan_hash.py plan_raw.lua 22287 3140193779   (must print MATCH)
"""
HEAD = r'''{i=1,p=0,k="F",n="Top",cx=959.8,cy=152.7,w=1174.6,h=216.3}
{i=2,p=1,k="F",n="TimerPill",cx=593.8,cy=38.3,w=206.5,h=68,grad={rot=90,keys={{0,11,8,22,0.08},{1,25,20,48,0.08}}},stroke={10,7,18,0,3.16,"I"},corner=34,shadows={{0,3.79,0,0,10,7,18,0.65,0}}}
{i=3,p=1,k="L",n="ClockIcon",img="R1",cx=526,cy=39.3,w=34,h=38}
{i=4,p=1,k="T",n="Time",cx=611.7,cy=37.1,w=116.4,h=70.9,ts=70.9,t="2:14",tstroke={10,7,18,0,6.2},tshadow={0,4.93,10,7,18,0.15}}
{i=5,p=1,k="F",n="AllyScore",cx=52.2,cy=107.5,w=104.4,h=41.3,grad={rot=90,keys={{0,11,8,22,0.08},{1,25,20,48,0.08}}},stroke={10,7,18,0,3.16,"I"},corner=20.64,shadows={{0,3.79,0,0,10,7,18,0.65,0}}}
{i=6,p=5,k="T",n="Score",cx=52.6,cy=20.7,w=50.6,h=45.2,ts=45.2,t="43",tstroke={10,7,18,0,3.92},tshadow={0,3.16,10,7,18,0.15}}
{i=7,p=1,k="F",n="EnemyScore",cx=1122.4,cy=107.5,w=104.4,h=41.3,grad={rot=90,keys={{0,11,8,22,0.08},{1,25,20,48,0.08}}},stroke={10,7,18,0,3.16,"I"},corner=20.64,shadows={{0,3.79,0,0,10,7,18,0.65,0}}}
{i=8,p=7,k="T",n="Score",cx=53,cy=20.7,w=46.4,h=45.2,ts=45.2,t="75",tstroke={10,7,18,0,3.92},tshadow={0,3.16,10,7,18,0.15}}
{i=9,p=1,k="F",n="Meter",cx=587.7,cy=106.4,w=941.2,h=34.2,grad={rot=90,keys={{0,11,8,22,0.08},{1,25,20,48,0.08}}},stroke={10,7,18,0,3.16,"I"},corner=17,shadows={{0,3.79,0,0,10,7,18,0.65,0}}}
{i=10,p=9,k="F",n="AllyFill",cx=228.3,cy=17.1,w=446.6,h=24,grad={rot=90,keys={{0,255,141,242,0},{0.45,255,141,242,0},{0.46,253,58,228,0},{1,253,58,228,0}}},corner=12.14}
{i=11,p=9,k="F",n="EnemyFill",cx=715.4,cy=17.1,w=441.5,h=24,grad={rot=90,keys={{0,200,255,90,0},{0.45,200,255,90,0},{0.46,162,240,12,0},{1,162,240,12,0}}},corner=12.14}
{i=12,p=1,k="F",n="Ally",cx=344.6,cy=177.1,w=479.7,h=78.4}'''.split('\n')
ENEMY_ROW = '{i=123,p=1,k="F",n="Enemy",cx=829.2,cy=177.1,w=479.7,h=78.4}'
TAIL = r'''{i=234,p=1,k="F",n="Tick",cx=588.2,cy=106.3,w=5.1,h=29.1,bg={255,255,255,0},corner=2.53}
{i=235,p=0,k="F",n="Minimap",cx=223.8,cy=891.4,w=232.3,h=248.7}
{i=236,p=235,k="F",n="Outline",cx=116.2,cy=132.6,w=232.3,h=232.3,bg={10,7,18,0},corner=-1,shadows={{0,4,0,0,10,7,18,0.65,0}}}
{i=237,p=235,k="F",n="Pill",cx=124.7,cy=18.2,w=92.2,h=30.7,grad={rot=90,keys={{0,11,8,22,0.08},{1,25,20,48,0.08}}},stroke={10,7,18,0,2.5,"I"},corner=15.36,shadows={{0,3,0,0,10,7,18,0.65,0}}}
{i=238,p=237,k="T",n="Label",cx=57.9,cy=15,w=63.4,h=31,ts=31,t="MAP",tstroke={10,7,18,0,2.7},tshadow={0,2.1,10,7,18,0.15}}
{i=239,p=235,k="F",n="Keycap",cx=78.6,cy=18.2,w=34.6,h=36.5,grad={rot=90,keys={{0,255,255,255,0},{1,222,218,240,0}}},stroke={10,7,18,0,2.5,"I"},corner=8,shadows={{0,3,0,0,93,86,126,0,0}}}
{i=240,p=239,k="T",n="Key",cx=17.8,cy=17.7,w=25.2,h=28,ts=28,color={28,23,51,0},t="M"}
{i=241,p=0,k="F",n="Leading",cx=254.9,cy=164.9,w=272.8,h=239.1,r=-13}
{i=242,p=241,k="L",n="Splat",img="R82",cx=136.4,cy=119.6,w=216,h=156}
{i=243,p=241,k="L",n="Rim",img="R83",cx=136.4,cy=119.6,w=210,h=150}
{i=244,p=241,k="L",n="LeftGloss",tint={255,255,255},img="R84",cx=165.6,cy=159.1,w=10,h=45,r=-80.8}
{i=245,p=241,k="L",n="BottomGloss",tint={250,255,255},img="R85",cx=182.3,cy=85.2,w=23,h=19,r=62}
{i=246,p=241,k="L",n="TopGloss",tint={250,255,255},img="R86",cx=64,cy=155.7,w=21,h=12,r=137.2}
{i=247,p=241,k="L",n="Drop",img="R87",cx=44.9,cy=153.2,w=17,h=17}
{i=248,p=241,k="T",n="Label",cx=136.6,cy=119.4,w=146,h=40.4,ts=40.4,t="Leading!",tstroke={10,7,18,0,3.92},tshadow={0,3.16,10,7,18,0.15}}'''.split('\n')

RANK_W = {10: '26.3', 3: '22', 2: '22', 1: '18.8'}          # the rest are 21
SIDES = [
    ('Ally', 12, '253,58,228', ['28.7', '75.4', '123.4', '170.2', '217', '263.8', '310.6', '357.4', '404.3', '451.1']),
    ('Enemy', 123, '162,240,12', ['451.1', '404.4', '356.3', '309.5', '262.7', '215.9', '169.1', '122.3', '75.5', '28.7']),
]


def card(b, parent, name, cx, rank, fill, r0):
    s, w = b + 1, b + 5
    return [
        '{i=%d,p=%d,k="F",n="%s",cx=%s,cy=39.2,w=57.4,h=78.4}' % (b, parent, name, cx),
        '{i=%d,p=%d,k="F",n="Splat",cx=30.6,cy=28.8,w=43.1,h=42}' % (s, b),
        '{i=%d,p=%d,k="L",n="RimEdge",img="R%d",cx=21.9,cy=21.4,w=48,h=47}' % (b + 2, s, r0),
        '{i=%d,p=%d,k="L",n="Rim",img="R%d",cx=22,cy=21,w=46,h=44}' % (b + 3, s, r0 + 1),
        '{i=%d,p=%d,k="L",n="Body",img="R%d",cx=21,cy=20.8,w=40,h=40}' % (b + 4, s, r0 + 2),
        '{i=%d,p=%d,k="F",n="Well",cx=19.4,cy=20.7,w=18.6,h=18.6,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},'
        'stroke={10,7,18,0,1.59,"O"},corner=16.47,clip=1}' % (w, s),
        '{i=%d,p=%d,k="L",n="Avatar",img="R%d",cx=9.7,cy=15,w=32,h=32}' % (b + 6, w, r0 + 3),
        '{i=%d,p=%d,k="F",n="Track",cx=30,cy=56.7,w=34,h=6.1,bg={11,8,22,0},corner=3.16}' % (b + 7, b),
        '{i=%d,p=%d,k="F",n="Fill",cx=30,cy=56.7,w=34,h=6.1,bg={%s,0},corner=3.16}' % (b + 8, b, fill),
        '{i=%d,p=%d,k="T",n="Rank",cx=17.6,cy=9.6,w=%s,h=14.7,ts=14.7,t="#%d",tstroke={10,7,18,0,1.43},'
        'tshadow={0,1.06,10,7,18,0}}' % (b + 9, b, RANK_W.get(rank, '21'), rank),
        '{i=%d,p=%d,k="T",n="Kills",cx=28.7,cy=67.9,w=22,h=19.6,ts=19.6,t="31",tstroke={10,7,18,0,1.91},'
        'tshadow={0,1.06,10,7,18,0}}' % (b + 10, b),
    ]


lines = list(HEAD)
r0 = 2
for side, parent, fill, xs in SIDES:
    if side == 'Enemy':
        lines.append(ENEMY_ROW)
    for k, cx in enumerate(xs):
        rank = 10 - k
        lines += card(len(lines) + 1, parent, '%s%d' % (side, rank), cx, rank, fill, r0)
        r0 += 4
lines += TAIL
assert len(lines) == 248 and all(l.startswith('{i=%d,' % (n + 1)) for n, l in enumerate(lines))
open('plan_raw.lua', 'w').write(',\n'.join(lines))
print('plan_raw.lua: %d elements, %d chars' % (len(lines), len(',\n'.join(lines))))
