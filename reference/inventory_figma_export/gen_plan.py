"""Rebuilds plan_raw.lua (the planner's 215 elements) from plan_part1.lua + the repeated structures it returned,
and checks it against the hash of the copy stored in Figma (frame 808:146 on the TEMP page)."""
lines = [l.rstrip(",\n") for l in open("plan_part1.lua") if l.strip()]
L = lines.append
L('{i=46,p=42,k="L",n="InnerLine",img="R17",cx=60,cy=30,w=122,h=62}')
L('{i=47,p=42,k="L",n="Shine",img="R18",cx=60,cy=30,w=122,h=62}')
L('{i=48,p=42,k="T",n="Caption",cx=59.5,cy=9.1,w=30.5,h=17.3,ts=17.3,color={97,97,97,0},t="Use"}')
L('{i=49,p=42,k="T",n="Label",cx=60,cy=33,w=74,h=34.7,ts=34.7,t="x10"}')
def close(i, p, cx, cy, r):
    L('{i=%d,p=%d,k="B",n="CloseBtn",cx=%s,cy=%s,w=120,h=60}' % (i, p, cx, cy))
    L('{i=%d,p=%d,k="F",n="OuterLine",cx=60,cy=30,w=120,h=60,stroke={0,0,0,0,2.5,"O"},corner=4}' % (i + 1, i))
    L('{i=%d,p=%d,k="L",n="Glow",img="R%d",cx=60,cy=30,w=142,h=82}' % (i + 2, i, r))
    L('{i=%d,p=%d,k="F",n="Main",cx=60,cy=30,w=120,h=60,grad={rot=90,keys={{0,255,124,131,0},{1,217,0,12,0}}},corner=4}' % (i + 3, i))
    L('{i=%d,p=%d,k="L",n="InnerLine",img="R%d",cx=60,cy=30,w=122,h=62}' % (i + 4, i, r + 1))
    L('{i=%d,p=%d,k="L",n="Shine",img="R%d",cx=60,cy=30,w=122,h=62}' % (i + 5, i, r + 2))
    L('{i=%d,p=%d,k="L",n="Icon",img="R%d",cx=60,cy=30,w=50,h=50}' % (i + 6, i, r + 3))
close(50, 0, 1378, 178, 19)
L('{i=57,p=0,k="F",n="SideBar",cx=112.5,cy=844,w=85,h=388}')
WELL = 'grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,3,"O"}'
for j, (cy, r) in enumerate(((42.5, 23), (143.5, 24), (244.5, 25))):
    i = 58 + 2 * j
    L('{i=%d,p=57,k="F",n="SideBtn%d",cx=42.5,cy=%s,w=85,h=85,%s,corner=74,clip=1}' % (i, j + 1, cy, WELL))
    L('{i=%d,p=%d,k="L",n="Icon",cx=43,cy=43,w=70,h=70,img="R%d"}' % (i + 1, i, r))
L('{i=64,p=57,k="B",n="ProfileBtn",cx=42.5,cy=345.5,w=85,h=85,%s,corner=76,clip=1}' % WELL)
L('{i=65,p=64,k="L",n="Icon",img="R26",cx=42.5,cy=59,w=77,h=86}')
L('{i=66,p=0,k="F",n="Grid",cx=958,cy=407.5,w=696,h=239}')
i, s, r = 67, 0, 27
for row, cy in (("Row1", 56), ("Row2", 183)):
    rowi = i
    L('{i=%d,p=66,k="F",n="%s",cx=348,cy=%s,w=696,h=112}' % (i, row, cy))
    i += 1
    for cx in ("55.5", "172.5", "289.5", "406.5", "523.5", "640.5"):
        s += 1
        L('{i=%d,p=%d,k="B",n="Slot%d",cx=%s,cy=56,w=111,h=112}' % (i, rowi, s, cx))
        L('{i=%d,p=%d,k="L",n="Card",img="R%d",cx=50,cy=62,w=102,h=102}' % (i + 1, i, r))
        L('{i=%d,p=%d,k="L",n="Icon",cx=50,cy=61.5,w=100,h=67,img="R%d"}' % (i + 2, i, r + 1))
        L('{i=%d,p=%d,k="T",n="ItemName",cx=54.5,cy=95.1,w=93,h=23.1,ts=23.1,ax="L",t="Koi Crate",tstroke={0,0,0,0,2}}' % (i + 3, i))
        L('{i=%d,p=%d,k="T",n="Count",cx=102.2,cy=12.1,w=28.4,h=23.1,ts=23.1,ax="L",t="x2",tstroke={0,0,0,0,2}}' % (i + 4, i))
        i += 5
        r += 2
assert i == 129, i
L('{i=129,p=0,k="F",n="OddsCard",cx=1563,cy=839,w=600,h=400}')
L('{i=130,p=129,k="F",n="Plate",cx=300,cy=200,w=600,h=400,bg={0,0,0,0.1},corner=20}')
L('{i=131,p=129,k="T",n="Title",cx=261.8,cy=30.3,w=473.6,h=57.8,ts=57.8,ax="L",t="Your Odds"}')
close(132, 129, 528, 41, 51)
L('{i=139,p=129,k="F",n="List",cx=306.5,cy=234.5,w=563,h=303}')
i, r = 140, 55
for n in range(1, 6):
    I = i
    L('{i=%d,p=139,k="F",n="Row%d",cx=269,cy=%s,w=538,h=55}' % (I, n, "%g" % (27.5 + 62 * (n - 1))))
    L('{i=%d,p=%d,k="F",n="Plate",cx=269,cy=27.5,w=538,h=55,grad={rot=180,keys={{0,74,74,74,0},{1,176,176,176,1}}},corner=5}' % (I + 1, I))
    L('{i=%d,p=%d,k="F",n="Thumb",cx=58,cy=27.5,w=80,h=43}' % (I + 2, I))
    L('{i=%d,p=%d,k="F",n="Back",cx=40,cy=21.5,w=80,h=43}' % (I + 3, I + 2))
    L('{i=%d,p=%d,k="F",n="OuterLine",cx=40,cy=21.5,w=80,h=43,stroke={0,0,0,0,2.5,"O"},corner=4}' % (I + 4, I + 3))
    L('{i=%d,p=%d,k="L",n="Glow",img="R%d",cx=40,cy=21.5,w=102,h=65}' % (I + 5, I + 3, r))
    L('{i=%d,p=%d,k="F",n="Main",cx=40,cy=21.5,w=80,h=43,grad={rot=90,keys={{0,124,251,255,0},{1,0,72,255,0}}},corner=4}' % (I + 6, I + 3))
    L('{i=%d,p=%d,k="L",n="InnerLine",img="R%d",cx=40,cy=21.5,w=82,h=45}' % (I + 7, I + 3, r + 1))
    L('{i=%d,p=%d,k="L",n="Shine",img="R%d",cx=40,cy=21.5,w=82,h=45}' % (I + 8, I + 3, r + 2))
    L('{i=%d,p=%d,k="L",n="Icon",cx=41.2,cy=21.4,w=54.9,h=36.6,img="R%d"}' % (I + 9, I + 2, r + 3))
    L('{i=%d,p=%d,k="F",n="Info",cx=324.5,cy=30.5,w=421,h=49}' % (I + 10, I))
    L('{i=%d,p=%d,k="L",n="Highlight",img="R%d",cx=33,cy=11.5,w=98,h=39}' % (I + 11, I + 10, r + 4))
    L('{i=%d,p=%d,k="T",n="WeaponName",cx=37,cy=12.1,w=74,h=23.1,ts=23.1,ax="L",grad={rot=0,keys={{0,110,255,243,0},{0.01,110,255,243,0},{0.5,0,149,255,0},{1,110,255,243,0}}},t="AK - 47",tstroke={0,0,0,0,2}}' % (I + 12, I + 10))
    L('{i=%d,p=%d,k="T",n="Description",cx=123.9,cy=37.1,w=247.8,h=23.1,ts=23.1,ax="L",color={159,159,159,0},t="Rare Skin for this weapon"}' % (I + 13, I + 10))
    L('{i=%d,p=%d,k="T",n="Chance",cx=379.8,cy=21,w=101.5,h=40.4,ts=40.4,ax="L",t="2.67%%"}' % (I + 14, I + 10))
    i += 15
    r += 5
L('{i=215,p=139,k="F",n="ScrollBar",cx=555.5,cy=59,w=15,h=106,bg={255,255,255,0},corner=10}')
s = ",\n".join(lines)
h = 0
for ch in s:
    h = (h * 31 + ord(ch)) % 2**32
print(len(lines), "elements,", len(s), "chars, hash", h, "| Figma: 17635 chars, hash 1925930524 ->", "MATCH" if (len(s), h) == (17635, 1925930524) else "MISMATCH")
open("plan_raw.lua", "w").write(",\n".join(lines) + "\n")
