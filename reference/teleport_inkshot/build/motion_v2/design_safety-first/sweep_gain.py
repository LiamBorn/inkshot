"""Gain sweep at Anchor 0 (pure rotation about the rest look point): the smallest headroom factor over the live maps
(both teams) x 4 aspects, the worst over-stage chase (px at 1080 tall, settled) and the largest look-vector change."""
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import geom as G
M = G.M
ASP = [('16:9', 16/9), ('19.5:9', 19.5/9), ('4:3', 4/3), ('21:9', 21/9)]
CACHE = {}
def cursors(name, st, a):
    key = (name, a)
    if key not in CACHE:
        f = M.fit(st, st['Down'], a)
        CACHE[key] = (f, G.stage_cursors(f, st, 25))
    return CACHE[key]
def run(P):
    hs, ch, lc, worst = 1.0, 0.0, 0.0, 0.0
    for name, st in M.STAGES.items():   # team 2 is a mirror image (checked in eval_static)
        for an, a in ASP:
            f, cs = cursors(name, st, a)
            s = G.headroom(f, st, P)
            hs = min(hs, s)
            worst = max(worst, G.worst(f, st, P, s, G.RING + G.GRID, math.radians(P['Settle']) * s))
            ch = max(ch, max(G.chase_px(f, P, cx, cy, s) for cx, cy in cs))
            lc = max(lc, max(G.look_change_deg(f, P, cx, cy, s) for cx, cy in [(1, 1), (-1, 1), (1, -1), (-1, -1)]))
    return hs, worst, ch, lc
if __name__ == '__main__':
    for bank in (12, 15, 18, 21, 24):
        for pd, pu in ((8, 6), (10, 8), (12, 10), (14, 12)):
            for soft in (0.2,):
                P = dict(G.PROPOSAL, Bank=bank, PitchDown=pd, PitchUp=pu, Soft=soft, AnchorX=0.0, AnchorY=0.0)
                hs, worst, ch, lc = run(P)
                print(f'bank {bank:2d} pitch +{pd:2d}/-{pu:2d} soft {soft}: min headroom {hs:5.3f} worst |NDC| {worst:5.3f} '
                      f'over-stage chase {ch:4.0f} px  look change {lc:4.1f} deg', flush=True)
