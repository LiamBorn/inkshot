"""Regenerates plan_raw.lua (the planner's stored plan for LoadoutSelect 1014:147, 285 elements) from its repeating
pattern: 7 head lines, 3 slots (Slot1 has the white Stroke), the List with 10 tiles in the planner's visit order, the
SPAWN button. Check: python3 <skill>/scripts/plan_hash.py plan_raw.lua 28397 2803832998 -> MATCH."""
TIERS = [("Legendary", {"v": 0}, "{0,255,234,0,0},{0.5,255,128,0,0},{1,255,234,0,0}"),
         ("Epic", {"v": 0}, "{0,255,0,238,0},{0.5,153,0,255,0},{1,255,0,238,0}"),
         ("Rare", {"v": 0}, "{0,110,255,243,0},{0.5,0,149,255,0},{1,110,255,243,0}"),
         ("Uncommon", {"v": 0}, "{0,112,255,145,0},{0.5,0,188,44,0},{1,112,255,145,0}"),
         ("Common", {}, "{0,255,255,255,0},{0.5,156,156,156,0},{1,224,224,224,0}")]
L = []
L.append('{i=1,p=0,k="F",n="Header",cx=960,cy=138.5,w=696,h=75}')
L.append('{i=2,p=1,k="F",n="Pill",cx=350,cy=37.5,w=690,h=75,bg={0,0,0,0.15},corner=40}')
L.append('{i=3,p=1,k="T",n="Label",cx=348,cy=37.5,w=741.8,h=75.1,ts=75.1,t="Map: Test Map"}')
L.append('{i=4,p=0,k="F",n="Heading",cx=961.5,cy=221.5,w=307,h=91}')
L.append('{i=5,p=4,k="T",n="Weapons",cx=153.5,cy=45.5,w=329.4,h=86.6,ts=86.6,t="Weapons",tshadow={0,2,10,7,18,0.25}}')
L.append('{i=6,p=4,k="T",n="Abilities",v=0,cx=154,cy=45.5,w=302.9,h=86.6,ts=86.6,t="Abilities",tshadow={0,2,10,7,18,0.25}}')
L.append('{i=7,p=0,k="F",n="Slots",cx=964.5,cy=368.5,w=427,h=135}')
img = [0]


def R():
    img[0] += 1
    return 'R%d' % img[0]


def cell(i, parent, name, cx, cy, key, big, stroke=False):
    s = 135 if big else 125
    out = ['{i=%d,p=%d,k="B",n="%s",cx=%s,cy=%s,w=%d,h=%d,r=-90}' % (i, parent, name, cx, cy, s, s)]
    me = i
    i += 1
    if big:
        out.append('{i=%d,p=%d,k="L",n="Base",img="%s",cx=67.5,cy=67.5,w=137,h=137}' % (i, me, R())); i += 1
        if stroke:
            out.append('{i=%d,p=%d,k="F",n="Stroke",cx=67.5,cy=67.5,w=135,h=135,stroke={255,255,255,0,6,"O"},corner=5}' % (i, me)); i += 1
        out.append('{i=%d,p=%d,k="L",n="Render",cx=68,cy=67.5,w=128.5,h=129.6,r=90,fill="6449d453:FILL",img="%s"}' % (i, me, R())); i += 1
        badge = i
        out.append('{i=%d,p=%d,k="F",n="Badge",cx=114.1,cy=118.4,w=13.5,h=29.5,r=90}' % (i, me)); i += 1
        out.append('{i=%d,p=%d,k="T",n="Key",cx=6.8,cy=14.7,w=18.3,h=23.1,ts=23.1,t="%s"}' % (i, badge, key)); i += 1
        names = i
        out.append('{i=%d,p=%d,k="F",n="Names",cx=21.6,cy=68.6,w=117.7,h=19.4,r=90}' % (i, me)); i += 1
        geo = {"Legendary": (57.8, 9.7), "Epic": (57.8, 7.6), "Rare": (58.9, 9.7), "Uncommon": (58.9, 9.7), "Common": (58.9, 9.7)}
        for tier, extra, keys in TIERS:
            gx, gy = geo[tier]
            t = i
            out.append('{i=%d,p=%d,k="F",n="%s",%scx=%s,cy=%s,w=117.7,h=19.4}' % (i, names, tier, "v=0," if extra else "", fmt(gx), fmt(gy))); i += 1
            out.append('{i=%d,p=%d,k="L",n="Bar",img="%s",cx=59,cy=13.7,w=150,h=40}' % (i, t, R())); i += 1
            out.append('{i=%d,p=%d,k="T",n="Text",cx=58.9,cy=9.1,w=128.8,h=17.3,ts=17.3,grad={rot=0,keys={%s}},t="Assassin\'s Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}}' % (i, t, keys)); i += 1
    else:
        out.append('{i=%d,p=%d,k="L",n="Base",img="%s",cx=62.5,cy=62.5,w=127,h=127}' % (i, me, R())); i += 1
        out.append('{i=%d,p=%d,k="L",n="Render",cx=63,cy=62.5,w=119,h=120,r=90,fill="6449d453:FILL",img="%s"}' % (i, me, R())); i += 1
        badge = i
        out.append('{i=%d,p=%d,k="F",n="Badge",cx=105.7,cy=109.7,w=12.5,h=27.3,r=90}' % (i, me)); i += 1
        out.append('{i=%d,p=%d,k="T",n="Key",cx=6.3,cy=13.6,w=17.3,h=23.1,ts=23.1,t="%s"}' % (i, badge, key)); i += 1
        names = i
        out.append('{i=%d,p=%d,k="F",n="Names",cx=20,cy=63.5,w=109,h=18,r=90}' % (i, me)); i += 1
        geo = {"Legendary": (53.5, 9), "Epic": (53.5, 7), "Rare": (54.5, 9), "Uncommon": (54.5, 9), "Common": (54.5, 9)}
        for tier, extra, keys in TIERS:
            gx, gy = geo[tier]
            t = i
            out.append('{i=%d,p=%d,k="F",n="%s",%scx=%s,cy=%s,w=109,h=18}' % (i, names, tier, "v=0," if extra else "", fmt(gx), fmt(gy))); i += 1
            out.append('{i=%d,p=%d,k="L",n="Bar",img="%s",cx=54.5,cy=12.5,w=141,h=39}' % (i, t, R())); i += 1
            out.append('{i=%d,p=%d,k="T",n="Text",cx=54.5,cy=9.1,w=119.5,h=17.3,ts=17.3,grad={rot=0,keys={%s}},t="Assassin\'s Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}}' % (i, t, keys)); i += 1
    return out, i


def fmt(v):
    return ("%g" % v)


i = 8
for name, cx, key, stroke in [("Slot3", "359.5", "3", False), ("Slot2", "213.5", "2", False), ("Slot1", "67.5", "1", True)]:
    out, i = cell(i, 7, name, cx, "67.5", key, True, stroke)
    L += out
L.append('{i=%d,p=0,k="F",n="List",cx=960.5,cy=612.5,w=693,h=271}' % i)
LIST = i
i += 1
for name, cx, cy, key in [("Tile3", "346.5", "62.5", "3"), ("Tile8", "346.5", "208.5", "3"), ("Tile4", "488.5", "62.5", "4"),
                          ("Tile9", "488.5", "208.5", "4"), ("Tile5", "630.5", "62.5", "5"), ("Tile10", "630.5", "208.5", "5"),
                          ("Tile2", "204.5", "62.5", "2"), ("Tile7", "204.5", "208.5", "2"), ("Tile1", "62.5", "62.5", "1"),
                          ("Tile6", "62.5", "208.5", "1")]:
    out, i = cell(i, LIST, name, cx, cy, key, False)
    L += out
L.append('{i=%d,p=0,k="B",n="SpawnBtn",cx=959.5,cy=842,w=275,h=100}' % i)
sp = i
i += 1
L.append('{i=%d,p=%d,k="F",n="Face",cx=137.5,cy=50,w=275,h=100,grad={rot=90,keys={{0,225,255,152,0},{0.5,175,255,0,0},{1,114,204,0,0}}},corner=19}' % (i, sp)); i += 1
L.append('{i=%d,p=%d,k="T",n="Label",cx=137.5,cy=49.2,w=208.9,h=46.2,ts=46.2,t="SPAWN",tstroke={10,7,18,0,3.6},tshadow={0,2,10,7,18,0}}' % (i, sp)); i += 1
open("plan_raw.lua", "w").write(",\n".join(L))
print(len(L), "elements; images", img[0])
