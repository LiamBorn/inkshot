"""Spot-check images: quad, cursor, lattice axes on selected frames -> clip_check/check_t*.jpg and a sheet."""
import sys, os, json, numpy as np
from PIL import Image, ImageDraw
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from common import *
fs, ts = frame_list()
Q = json.load(open(os.path.join(ROOT, 'tools', 'quads.json')))
FR = json.load(open(os.path.join(ROOT, 'tools', 'final_rows.json')))
C = json.load(open(os.path.join(ROOT, 'tools', 'cursor_path.json')))
L = {round(r['t'], 3): r for r in json.load(open(os.path.join(ROOT, 'tools', 'lattice_series.json')))}
S = {round(r['t'], 3): r for r in json.load(open(os.path.join(ROOT, 'tools', 'series.json')))['rows']}
pick = [0.05, 0.55, 1.0, 1.7, 2.2, 2.8, 3.25, 3.8]
tiles = []
for t in pick:
    i = int(np.argmin(abs(ts - t)))
    im = Image.open(fs[i]).convert('RGB'); d = ImageDraw.Draw(im)
    qs = [tuple(c) for c in Q[i]['corners']]
    d.line(qs + [qs[0]], fill=(150, 150, 150), width=1)   # silhouette bounding quad (dropped, noisy)
    q = [tuple(c) for c in FR[i]['quad']]
    d.line(q + [q[0]], fill=(255, 40, 40), width=3)         # tracked ground-axis rectangle (table)
    for c in q: d.ellipse((c[0]-6, c[1]-6, c[0]+6, c[1]+6), outline=(255, 255, 0), width=2)
    if C['x'][i] is not None:
        x, y = C['x'][i], C['y'][i]; d.ellipse((x-18, y-18, x+18, y+18), outline=(0, 255, 0), width=3)
    # lattice axes at the big block
    r = S[round(ts[i], 3)]; Lm = np.array([[r['L00'], r['L01']], [r['L10'], r['L11']]]); b = np.array([r['bx'], r['by']])
    c0 = Lm @ np.array([882.5, 364.0]) + b
    lr = L.get(round(ts[i], 3))
    if lr:
        for v, col in ((lr['v1'], (0, 200, 255)), (lr['v2'], (255, 0, 255))):
            v = np.array(v)/2*4  # full-res px -> 1470 px, x4 for visibility
            d.line((c0[0], c0[1], c0[0] + v[0], c0[1] - v[1]), fill=col, width=3)
        txt = f"t={ts[i]:.2f}  cursor x={'' if S[round(ts[i],3)]['cur_x'] is None else round(S[round(ts[i],3)]['cur_x'],2)}  bank={lr['bank']['bank']:+.1f}deg  pitch={lr['bank']['theta']:.1f}  k={r['L10']:+.3f}"
    else:
        txt = f"t={ts[i]:.2f}"
    d.rectangle((0, 0, 900, 30), fill=(0, 0, 0)); d.text((8, 8), txt, fill=(255, 255, 0))
    im.save(os.path.join(ROOT, 'clip_check', f'check_t{ts[i]:.2f}.jpg'), quality=85)
    tiles.append(im.resize((735, 413)))
sheet = Image.new('RGB', (735*2, 413*4))
for k, im in enumerate(tiles): sheet.paste(im, ((k % 2)*735, (k//2)*413))
sheet.save(os.path.join(ROOT, 'clip_check', 'check_sheet.jpg'), quality=85)
