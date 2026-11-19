"""Wireframe poses (Tidewater, 1920x1080 scaled to 480x270 per cell): the live Look-to (11/5/0.17/0.04) vs the
feel-first Tilt at the same settled cursors. Grey = the rest pose, colour = the posed stage box + floor grid, the
cross = the cursor, the dot = the floor point that was under the cursor at rest (it should stay on the cross).
Writes poses.png."""
import math, os, sys
from PIL import Image, ImageDraw
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import tilt as T
M = T.M
CW, CH = 480, 270
st = M.STAGES['TidewaterPlaza']; f = M.fit(st, st['Down'], 16 / 9); fr = T.frame(f, st)
sig = T.safety_sigma(f, st, fr)

def px(x, y):  # NDC y up -> cell px
    return (x + 1) / 2 * CW, (1 - y) / 2 * CH

def draw_stage(d, ox, oy, proj, col, width=1):
    xs = (st['MinX'], st['MaxX']); zs = (st['MinZ'], st['MaxZ']); ys = (st['FloorY'], st['RoofY'])
    def P(p):
        x, y, _ = proj(p); a, b = px(x, y); return a + ox, b + oy
    for y in ys:
        for x in xs:
            d.line([P((x, y, zs[0])), P((x, y, zs[1]))], fill=col, width=width)
        for z in zs:
            d.line([P((xs[0], y, z)), P((xs[1], y, z))], fill=col, width=width)
    for x in xs:
        for z in zs:
            d.line([P((x, ys[0], z)), P((x, ys[1], z))], fill=col, width=width)
    for i in range(1, 8):  # floor grid
        z = zs[0] + (zs[1] - zs[0]) * i / 8
        d.line([P((xs[0], ys[0], z)), P((xs[1], ys[0], z))], fill=col)
    for i in range(1, 4):
        x = xs[0] + (xs[1] - xs[0]) * i / 4
        d.line([P((x, ys[0], zs[0])), P((x, ys[0], zs[1]))], fill=col)

cursors = [('right edge', (fr['MidX'] + fr['HalfX'], 0.0)), ('left edge', (fr['MidX'] - fr['HalfX'], 0.0)),
           ('bottom (own base)', (0.0, fr['MidY'] + fr['HalfY'] * 0.9)), ('top (far end)', (0.0, fr['MidY'] - fr['HalfY'] * 0.9)),
           ('top-right', (fr['MidX'] + fr['HalfX'], fr['MidY'] - fr['HalfY'] * 0.9))]
img = Image.new('RGB', (CW * len(cursors) + 20, CH * 2 + 70), (250, 250, 248))
d = ImageDraw.Draw(img)
rc0, _ = T.rest_cam(f)
rest = lambda p: T.project(rc0, f['Fov'], f['Aspect'], p)
for ci, (label, (cx, cy)) in enumerate(cursors):
    for ri, kind in enumerate(('live Look-to 11/5/0.17/0.04', 'feel-first Tilt 14/10, anchored')):
        ox, oy = 10 + ci * CW, 30 + ri * (CH + 20)
        d.rectangle([ox, oy, ox + CW - 2, oy + CH - 2], outline=(180, 180, 180), fill=(255, 255, 255))
        draw_stage(d, ox, oy, rest, (205, 205, 205))
        if ri == 0:
            cam, _ = M.look_pose(f, M.look_goal(f, cx, cy))
            proj = lambda p, cam=cam: M.project(cam, f['Fov'], f['Aspect'], p); col = (200, 60, 60)
        else:
            rc, _ = T.tilt_pose(f, fr, cx, cy, sig)
            proj = lambda p, rc=rc: T.project(rc, f['Fov'], f['Aspect'], p); col = (30, 110, 200)
        draw_stage(d, ox, oy, proj, col, 2)
        a, b = px(cx, -cy); a += ox; b += oy
        d.line([a - 9, b, a + 9, b], fill=(0, 0, 0), width=2); d.line([a, b - 9, a, b + 9], fill=(0, 0, 0), width=2)
        g = M.ground_under(f, cx, cy); x, y, _ = proj(g); ga, gb = px(x, y)
        d.ellipse([ga + ox - 5, gb + oy - 5, ga + ox + 5, gb + oy + 5], fill=col)
        dist = math.hypot((ga + ox - a) * 4, (gb + oy - b) * 4)
        d.text((ox + 6, oy + CH - 18), f'{kind}: spot {dist:.0f}px off (1080p)', fill=(40, 40, 40))
    d.text((10 + ci * CW, 10), f'cursor: {label}', fill=(20, 20, 20))
img.save(os.path.join(HERE, 'poses.png'))
print('sigma', sig)
