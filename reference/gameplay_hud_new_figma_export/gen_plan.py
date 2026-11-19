"""Regenerates the repeated roster lines (plan elements 61-221) of the stored Figma plan; the rest is copied as read.
plan_hash.py checks the whole file against the stored length + hash."""
ST = '{0,2,10,7,18,0}'
def block(i0, name, parent, cx, cy, b, rcx, rw, rt, enemy):
    L = []
    a = L.append
    a('{i=%d,p=%d,k="F",n="%s",cx=%s,cy=%s,w=108,h=147}' % (i0, parent, name, cx, cy))
    a('{i=%d,p=%d,k="F",n="HP",cx=53.5,cy=104.5,w=81,h=7}' % (i0 + 1, i0))
    a('{i=%d,p=%d,k="F",n="Track",cx=40.5,cy=3.5,w=81,h=7,bg={0,0,0,0},stroke={0,0,0,0,1.5,"O"},corner=11}' % (i0 + 2, i0 + 1))
    a('{i=%d,p=%d,k="L",n="Fill",blend="OVERLAY",img="R%d",cx=26.5,cy=3.5,w=55,h=9}' % (i0 + 3, i0 + 1, b))
    if enemy:
        a('{i=%d,p=%d,k="F",n="Splat",cx=55,cy=54.1,w=96,h=79.1}' % (i0 + 4, i0))
        rx, bx, wx = "51.1", "49.9", "46.5"
    else:
        a('{i=%d,p=%d,k="F",n="Splat",cx=52.5,cy=54.1,w=99,h=79.1}' % (i0 + 4, i0))
        rx, bx, wx = "55.1", "53.9", "50.5"
    s = i0 + 4
    a('{i=%d,p=%d,k="L",n="RimEdge",img="R%d",cx=%s,cy=40,w=88,h=86}' % (i0 + 5, s, b + 1, rx))
    a('{i=%d,p=%d,k="L",n="Rim",img="R%d",cx=%s,cy=40,w=84,h=82}' % (i0 + 6, s, b + 2, rx))
    a('{i=%d,p=%d,k="L",n="Body",img="R%d",cx=%s,cy=39.4,w=74,h=74}' % (i0 + 7, s, b + 3, bx))
    a('{i=%d,p=%d,k="F",n="Well",cx=%s,cy=38.9,w=35,h=35,grad={rot=90,keys={{0,11,8,22,0},{1,25,20,48,0}}},stroke={10,7,18,0,3,"O"},corner=31,clip=1}' % (i0 + 8, s, wx))
    a('{i=%d,p=%d,k="L",n="Avatar",img="R%d",cx=18,cy=28,w=58,h=58}' % (i0 + 9, i0 + 8, b + 4))
    drops = ([("Drop2", 17, 72.9), ("Drop4", 91, 34.9), ("Drop3", 69, 73.9), ("Drop1", 5, 45.9)] if enemy else
             [("Drop1", 5, 49.9), ("Drop2", 21, 72.9), ("Drop3", 73, 71.9), ("Drop4", 94, 31.9)])
    for j, (dn, dx, dy) in enumerate(drops):
        a('{i=%d,p=%d,k="L",n="%s",img="R%d",cx=%g,cy=%g,w=14,h=15}' % (i0 + 10 + j, s, dn, b + 5 + j, dx, dy))
    a('{i=%d,p=%d,k="T",n="Rank",cx=%s,cy=18.5,w=%s,h=27.7,ts=27.7,t="%s",tstroke={10,7,18,0,2.7},tshadow=%s}' % (i0 + 14, i0, rcx, rw, rt, ST))
    a('{i=%d,p=%d,k="T",n="Kills",cx=53.5,cy=127.5,w=36.9,h=37,ts=37,t="31",tstroke={10,7,18,0,3.6},tshadow=%s}' % (i0 + 15, i0, ST))
    return L

out = []
for i0, n, cx, b, rcx, rw, rt in [(61, "Ally4", 270, 34, "33", "35.8", "#4"), (77, "Ally1", 594, 43, "33", "31.6", "#1"),
                                  (93, "Ally2", 486, 52, "33.5", "36.9", "#2"), (109, "Ally6", 54, 61, "33", "46.4", "#10")]:
    out += block(i0, n, 28, cx, "76.5", b, rcx, rw, rt, False)
out.append('{i=125,p=21,k="F",n="Enemy",cx=1180,cy=76.5,w=648,h=147}')
for i0, n, cx, b, rcx, rw, rt in [(126, "Enemy1", 54, 70, "33", "31.6", "#1"), (142, "Enemy2", 162, 79, "33.5", "36.9", "#2"),
                                  (158, "Enemy3", 270, 88, "33.5", "36.9", "#3"), (174, "Enemy4", 378, 97, "33", "35.8", "#4"),
                                  (190, "Enemy5", 486, 106, "33", "46.4", "#10"), (206, "Enemy6", 594, 115, "33", "46.4", "#10")]:
    out += block(i0, n, 125, cx, "73.5", b, rcx, rw, rt, True)
assert out[-1].startswith('{i=221,'), out[-1]
open("plan_roster.lua", "w").write(",\n".join(out))
print(len(out), "roster lines")
