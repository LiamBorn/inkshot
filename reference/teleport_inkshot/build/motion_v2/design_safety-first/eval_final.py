"""Final static checks of the proposal (Anchor 0): live maps both teams x 5 aspects and the spec's stages x downs x
aspects: headroom factor, worst corner, over-stage chase (px at 1080 tall and NDC), look change, RightVector tip."""
import math, os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import geom as G
M = G.M
P = G.PROPOSAL
def check(name, st, down, a):
    f = M.fit(st, down, a)
    s = G.headroom(f, st, P)
    w = max(G.worst(f, st, P, s, G.RING + G.GRID, math.radians(P['Settle']) * s), G.worst(f, st, P, s, G.RING + G.GRID))
    cs = G.stage_cursors(f, st, 25) + G.footprint_cursors(f, st, 17)
    ch = max((G.chase_px(f, P, cx, cy, s) for cx, cy in cs), default=0)
    ch_ndc = ch / 540
    lc = max(G.look_change_deg(f, P, cx, cy, s) for cx, cy in G.RING)
    # stage centre stays near the middle
    _, t = G.rest(f)
    cen = 0
    for cx, cy in G.RING:
        r, _ = G.pose(f, P, cx, cy, s)
        x, y, _ = G.project(r, f['Fov'], f['Aspect'], t)
        cen = max(cen, abs(x), abs(y))
    return s, w, ch, ch_ndc, lc, cen
if __name__ == '__main__':
    print('PROPOSAL', P)
    rows = []
    for n, st in M.STAGES.items():
        for d in (st['Down'], tuple(-v for v in st['Down'])):
            for an, a in (('16:9', 16/9), ('19.5:9', 19.5/9), ('4:3', 4/3), ('21:9', 21/9), ('16:10', 1.6)):
                r = check(n, st, d, a); rows.append(r)
                print(f'live {n:15s} down {str(d):12s} {an:6s}: headroom {r[0]:.3f} worst |NDC| {r[1]:.3f} over-stage chase {r[2]:4.1f} px ({r[3]:.3f} NDC) look change {r[4]:4.1f} centre {r[5]:.3f}')
    print('LIVE SUMMARY: min headroom %.3f, worst |NDC| %.3f, max chase %.1f px, max look change %.1f, max centre %.3f' % (
        min(r[0] for r in rows), max(r[1] for r in rows), max(r[2] for r in rows), max(r[4] for r in rows), max(r[5] for r in rows)))
    rows = []
    for n, st in G.SPEC_STAGES.items():
        for d in G.SPEC_DOWNS:
            for a in G.SPEC_ASPECTS:
                r = check(n, st, d, a); rows.append((n, d, a) + r)
    for n in G.SPEC_STAGES:
        sub = [r for r in rows if r[0] == n]
        print(f'spec {n:14s}: headroom min {min(r[3] for r in sub):.3f} (by aspect: ' +
              ', '.join(f'{a:.2f}->{min(r[3] for r in sub if r[2] == a):.2f}' for a in G.SPEC_ASPECTS) +
              f'), worst |NDC| {max(r[4] for r in sub):.3f}, max chase {max(r[6] for r in sub):.3f} NDC, look change {max(r[7] for r in sub):.1f}, centre {max(r[8] for r in sub):.3f}')
