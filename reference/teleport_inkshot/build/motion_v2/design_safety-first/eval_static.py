"""Static checks of the safety-first Look v2: headroom factor, worst corner, chase, look change, for the live maps
(both team sides), the spec's stages (4 downs) and every aspect; plus an anchor / gain sweep (the Pareto table).
Run: python3 -I eval_static.py [sweep]"""
import math, sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import geom as G  # noqa: E402
M = G.M

LIVE = [(n, dict(st), st['Down']) for n, st in M.STAGES.items()] + \
       [(n + '(team2)', dict(st), tuple(-v for v in st['Down'])) for n, st in M.STAGES.items()]
ASPECTS = [('16:9', 16 / 9), ('19.5:9', 19.5 / 9), ('4:3', 4 / 3), ('21:9', 21 / 9)]
CHASE_CURSORS = [(0.8, 0), (1, 0), (0, 0.8), (0, -0.8), (0.8, -0.8), (0.8, 0.8), (-0.9, 0.9)]


def row(name, st, down, an, a, P):
    f = M.fit(st, down, a)
    s = G.headroom(f, st, P)
    w = G.worst(f, st, P, s, G.RING + G.GRID, math.radians(P['Settle']) * s)
    w0 = G.worst(f, st, P, s, G.RING + G.GRID)
    ch = [G.chase_px(f, P, cx, cy, s) for cx, cy in CHASE_CURSORS]
    lc = max(G.look_change_deg(f, P, cx, cy, s) for cx, cy in [(1, 1), (-1, 1), (1, -1), (-1, -1), (0.8, 0), (0, 0.8)])
    return f, s, w, w0, ch, lc


def table(P, stages=LIVE, aspects=ASPECTS, quiet=False):
    worst_s, worst_w, worst_ch = 1.0, 0.0, 0.0
    lines = []
    for name, st, down in stages:
        for an, a in aspects:
            f, s, w, w0, ch, lc = row(name, st, down, an, a, P)
            worst_s, worst_w, worst_ch = min(worst_s, s), max(worst_w, w, w0), max(worst_ch, max(ch))
            lines.append(f'{name:22s} {an:7s} headroom {s:5.3f} worst |NDC| {max(w, w0):5.3f} | chase px ' +
                         ' '.join(f'{c:4.0f}' for c in ch) + f' | look change max {lc:4.1f} deg')
    if not quiet:
        print('\n'.join(lines))
    return worst_s, worst_w, worst_ch


if __name__ == '__main__':
    P = G.PROPOSAL
    print('PROPOSAL', P)
    print('chase cursors', CHASE_CURSORS, '(px at 1080 tall)')
    print('== live maps (both teams), aspects')
    print('summary (min headroom, worst |NDC|, max chase px):', table(P))
    print()
    print('== MapDiorama.spec stages x 4 downs x 6 aspects (incl. 9:16 and 1:1)')
    spec = [(n, st, d) for n, st in G.SPEC_STAGES.items() for d in G.SPEC_DOWNS]
    asp = [(f'{a:.3f}', a) for a in G.SPEC_ASPECTS]
    print('summary (min headroom, worst |NDC|, max chase px):', table(P, spec, asp, quiet=True))
    for n, st, d in spec[::4]:
        for an, a in asp:
            f, s, w, w0, ch, lc = row(n, st, d, an, a, P)
            print(f'  {n:14s} down {d} aspect {an}: headroom {s:5.3f} worst {max(w, w0):5.3f} chase max {max(ch):4.0f} look {lc:4.1f}')
    print()
    # what the look does at the edges (Tidewater 16:9): bank, wall lean, floor shear, vs the clip
    st = M.STAGES['TidewaterPlaza']; f = M.fit(st, st['Down'], 16 / 9)
    for cx in (0.35, 0.7, 1.0):
        b, _, _ = G.look_angles(P, cx, 0, 1)
        print(f'x {cx:4.2f}: bank {math.degrees(b):5.2f} deg, wall lean {G.wall_lean_deg(f, P, cx, 0, 1):5.1f} deg, '
              f'floor shear {G.floor_shear(f, P, cx, 0, 1):+.3f} (clip: bank 17.4x, shear 0.129x, lean 28.7 at 0.70)')
    for cy in (-1, -0.5, 0.5, 1):
        _, _, p = G.look_angles(P, 0, cy, 1)
        print(f'y {cy:+4.1f}: pitch {55 + math.degrees(p):5.2f} deg')

    if len(sys.argv) > 1 and sys.argv[1] == 'sweep':
        print()
        print('== sweep: (Bank, PitchDown/PitchUp, AnchorX, AnchorY) -> min headroom, worst |NDC| at the scaled gains, max chase px')
        for bank in (12, 15, 18):
            for pd, pu in ((8, 6), (10, 8), (12, 10)):
                for ax in (0.0, 0.4, 0.6, 0.8, 1.0):
                    for ay in (0.0, 0.3, 0.6):
                        Q = dict(P, Bank=bank, PitchDown=pd, PitchUp=pu, AnchorX=ax, AnchorY=ay)
                        s, w, c = table(Q, LIVE[:3], ASPECTS[:3], quiet=True)
                        print(f'bank {bank:2d} pitch +{pd}/-{pu} ax {ax:.1f} ay {ay:.1f}: headroom {s:5.3f} worst {w:5.3f} chase {c:4.0f}')
