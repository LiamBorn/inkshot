# Fills build.js.tmpl with the measured geometry -> work/build.js. python3 -I scripts/fill.py
import json, math
g = json.load(open('work/geom.json'))
S, GT, OFF = 0.96, 159, 33.6
bx = lambda x: x * S; by = lambda y: (y - GT) * S + OFF
G = {k: g[k] for k in ('art', 'quad', 'frame', 'card_dx', 'avatar_box', 'crown')}
fx = [p[0] for p in g['frame']]; fy = [p[1] for p in g['frame']]
G['frameBox'] = [min(fx), min(fy), max(fx) - min(fx), max(fy) - min(fy)]
# measured glyph ink boxes (frame px) -> board
def box(x0, y0, x1, y1): return [bx(x0), by(y0), (x1 - x0) * S, (y1 - y0) * S]
G['title'] = box(361, 308, 857, 364)
G['labels'] = [box(489, 634, 641, 706), box(917, 633, 1093, 707), box(1349, 633, 1532, 707)]
G['div'] = [bx(359), by(388.5), (1505 - 359) * S]
G['close'] = box(1542, 294, 1646, 390)
# halftone bands inside the art quad (board px): top band 80 tall, bottom band 96 tall
q = g['quad']; ab = g['art']['board_box']
G['htTop'] = [ab[0], ab[1], ab[2], 80.0]
G['htBot'] = [ab[0], ab[1] + ab[3] - 96.0, ab[2], 96.0]
# party (centred-band coords here; the build adds 33.6 for bottom anchoring)
G['plusPlate'] = box(59, 1010, 119, 1067)
G['plusC'] = [bx(88.5), by(1038.5)]; G['plusArm'] = 8.8; G['plusLen'] = 24.0
G['avFrame'] = box(34, 1082, 143, 1191)
# overlay grid: lattice centre (frame) -> board, origin near the Tasks clone's, scale = pitch/90
th = math.radians(10.99); p, pu, pv = 41.63, 0.88, 18.03; c, s = math.cos(th), math.sin(th)
cx, cy = pu * c - pv * s, pu * s + pv * c; T = (bx(cx), by(cy)); P = p * S
k = P / 90.0; L = 22.5 * k; C11, S11 = math.cos(math.radians(11)), math.sin(math.radians(11))
off = (C11 * L - S11 * L, S11 * L + C11 * L)
base = (T[0] - off[0], T[1] - off[1]); a1 = (P * C11, P * S11); a2 = (-P * S11, P * C11)
d = (-62.4 - base[0], -492.7 - base[1])
i = round((d[0] * C11 + d[1] * S11) / P); j = round((-d[0] * S11 + d[1] * C11) / P)
G['gridO'] = [base[0] + i * a1[0] + j * a2[0], base[1] + i * a1[1] + j * a2[1]]; G['gridScale'] = k
# white overlay alpha (frame): 0.30 - 0.000106 x - 0.00033 (1214 - y), max 0.32 -> board, normalised, / 0.32
Ax = -0.000106 / S; Ay = 0.00033 / S; A0 = 0.30 - 0.00033 * 1214 + 0.00033 * (GT - OFF / S)
r1 = [Ax * 1920 / 0.32, Ay * 1080 / 0.32, A0 / 0.32]
gx, gy = Ax / 0.32, Ay / 0.32; px_, py_ = gy, -gx
r2 = [px_ * 1920, py_ * 1080, 0.5 - (px_ * 960 + py_ * 540)]
G['gradT'] = [r1, r2]
print({k: G[k] for k in ('frameBox', 'title', 'labels', 'div', 'close', 'gridO', 'gridScale', 'gradT', 'htTop', 'htBot')})
js = open('scripts/build.js.tmpl').read().replace('__GEOM__', json.dumps(G))
open('work/build.js', 'w').write(js); print(len(js))
