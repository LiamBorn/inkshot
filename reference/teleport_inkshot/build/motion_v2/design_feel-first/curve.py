"""Response curve: tilt angle against the cursor's distance from the stage's middle in stage half-extents (u = 1 at
the stage's edge on screen). Proposed bank 14 sat(u/1.5) and pitch 10 sat(u/1.5); the clip (17.4 deg per screen
half-width with its stage 0.55 of the half-width wide, measured to its cursor limit u = 1.27); the live yaw over
Tidewater 16:9 (11 deg per screen half-width, stage 0.32 wide) and live pitch (5 deg, stage 0.73 tall). curve.png"""
import os, sys
from PIL import Image, ImageDraw
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import tilt as T
Wd, Hd, x0, x1, y0, y1 = 900, 520, 70, 870, 30, 470
img = Image.new('RGB', (Wd, Hd), (252, 252, 250)); d = ImageDraw.Draw(img)
P = lambda u, deg: (x0 + (x1 - x0) * u / 2.0, y1 - (y1 - y0) * deg / 16.0)
for g in range(0, 17, 2):
    d.line([P(0, g), P(2, g)], fill=(232, 232, 232)); d.text((x0 - 30, P(0, g)[1] - 6), f'{g} deg', fill=(90, 90, 90))
for u in (0, 0.5, 1.0, 1.5, 2.0):
    d.line([P(u, 0), P(u, 16)], fill=(232, 232, 232)); d.text((P(u, 0)[0] - 10, y1 + 6), f'u={u}', fill=(90, 90, 90))
d.line([P(1, 0), P(1, 16)], fill=(180, 180, 180), width=2); d.text((P(1, 15.5)[0] + 4, P(1, 15.5)[1]), 'stage edge', fill=(120, 120, 120))
lines = [((30, 110, 200), 'proposed bank 14 sat(u/1.5)', lambda u: 14 * T.sat(u / 1.5), 2.0),
         ((90, 170, 230), 'proposed pitch 10 sat(u/1.5)', lambda u: 10 * T.sat(u / 1.5), 2.0),
         ((0, 0, 0), 'clip bank (pitch 67): 9.6 deg/u to its cursor limit', lambda u: 17.4 * 0.55 * u, 1.27),
         ((200, 60, 60), 'live yaw, Tidewater 16:9: 3.5 deg/u', lambda u: 11 * 0.32 * u, 1 / 0.32 if 1 / 0.32 < 2 else 2.0),
         ((230, 140, 140), 'live pitch: 3.65 deg/u', lambda u: 5 * 0.73 * u, 1 / 0.73)]
ly = 40
for col, name, fn, umax in lines:
    pts = [P(i / 200 * umax, fn(i / 200 * umax)) for i in range(201)]
    d.line(pts, fill=col, width=3); d.text((x0 + 10, ly), name, fill=col); ly += 16
img.save(os.path.join(HERE, 'curve.png'))
