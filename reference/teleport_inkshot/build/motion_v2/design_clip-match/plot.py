"""clip-match plots (PIL only): clip_trace.png, step.png, curve.png.  python3 plot.py"""
import json, math, os, sys
from PIL import Image, ImageDraw, ImageFont
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import camv2 as C  # noqa: E402
import dyn as D  # noqa: E402

W, H, PAD = 1200, 620, 70
BG, AX, GRID = (255, 255, 255), (40, 40, 40), (225, 225, 225)
COL = dict(clip=(30, 30, 30), ideal=(150, 150, 150), live=(214, 96, 77), v2=(42, 120, 200), yaw=(214, 96, 77))
try:
    FONT = ImageFont.truetype('/System/Library/Fonts/Supplemental/Arial.ttf', 18)
    SMALL = ImageFont.truetype('/System/Library/Fonts/Supplemental/Arial.ttf', 15)
except OSError:
    FONT = SMALL = ImageFont.load_default()


class Plot:
    def __init__(self, xr, yr, title, xl, yl):
        self.img = Image.new('RGB', (W, H), BG); self.d = ImageDraw.Draw(self.img)
        self.xr, self.yr = xr, yr
        d = self.d
        d.text((PAD, 18), title, fill=AX, font=FONT)
        d.text((W // 2 - 60, H - 32), xl, fill=AX, font=SMALL)
        d.text((8, PAD - 30), yl, fill=AX, font=SMALL)
        for i in range(11):
            x = xr[0] + (xr[1] - xr[0]) * i / 10
            px = self.px(x, yr[0])[0]
            d.line([(px, PAD), (px, H - PAD)], fill=GRID)
            d.text((px - 14, H - PAD + 6), f'{x:.2g}', fill=AX, font=SMALL)
        for i in range(9):
            y = yr[0] + (yr[1] - yr[0]) * i / 8
            py = self.px(xr[0], y)[1]
            d.line([(PAD, py), (W - PAD, py)], fill=GRID)
            d.text((10, py - 8), f'{y:.3g}', fill=AX, font=SMALL)
        d.rectangle([PAD, PAD, W - PAD, H - PAD], outline=AX)
        self.legend_y = PAD + 8

    def px(self, x, y):
        return (PAD + (x - self.xr[0]) / (self.xr[1] - self.xr[0]) * (W - 2 * PAD),
                H - PAD - (y - self.yr[0]) / (self.yr[1] - self.yr[0]) * (H - 2 * PAD))

    def line(self, xs, ys, col, width=3, label=None):
        pts = [self.px(x, y) for x, y in zip(xs, ys)]
        self.d.line(pts, fill=col, width=width, joint='curve')
        if label:
            self.key(col, label)

    def dots(self, xs, ys, col, r=4, label=None):
        for x, y in zip(xs, ys):
            px, py = self.px(x, y)
            self.d.ellipse([px - r, py - r, px + r, py + r], fill=col)
        if label:
            self.key(col, label)

    def key(self, col, label):
        x0 = W - PAD - 470
        self.d.rectangle([x0, self.legend_y + 6, x0 + 26, self.legend_y + 10], fill=col)
        self.d.text((x0 + 34, self.legend_y), label, fill=AX, font=SMALL)
        self.legend_y += 22

    def save(self, name):
        self.img.save(os.path.join(HERE, name))


if __name__ == '__main__':
    dj = json.load(open(os.path.join(HERE, 'dyn.json')))
    clip = dj['clip']
    p = Plot((0, 4), (-16, 16), 'Bank (left/right tilt) on the clip\'s own cursor trace, 60 fps', 'time (s)', 'bank (deg)')
    ts = [i / 240 for i in range(int(0.05 * 240), int(3.8 * 240))]
    p.line(ts, [17.4 * C.curve(D.cur_clip(t)[0], 0.7) for t in ts], COL['ideal'], 2, 'zero-lag target 17.4 s(x) (what the clip does)')
    live = dj['cands']['LIVE k42 c12 (w6.5 z0.93)']
    p.line(live['t'], live['bank'], COL['live'], 3, f'today\'s spring k42 c12 (RMS {live["rms_ideal"]:.1f} deg, 0.27 s behind)')
    v2 = dj['cands']['w20 z1 tau.03 (k400 c40)']
    p.line(v2['t'], v2['bank'], COL['v2'], 3, f'proposed tau 0.03 + k400 c40 (RMS {v2["rms_ideal"]:.1f} deg, 0.13 s behind)')
    p.dots(clip['t'], clip['bank'], COL['clip'], 4, 'measured clip bank (dot lattice)')
    p.save('clip_trace.png')

    p = Plot((0, 1.0), (0, 1.1), 'Step 0 -> 0.8 (a mouse flick): part of the look done', 'time (s)', 'part')
    for name, col, lab in (('LIVE k42 c12 (w6.5 z0.93)', COL['live'], 'today k42 c12: 90 % at 0.55 s, 99 % at 0.87 s'),
                           ('w20 z1 tau.03 (k400 c40)', COL['v2'], 'proposed: 90 % at 0.23 s, 99 % at 0.40 s, no overshoot')):
        k, c, tau = next((cc[1], cc[2], cc[3]) for cc in D.CANDS if cc[0] == name)
        t, pp, _ = D.run_scalar(lambda tt: 1.0, k, c, tau, 60, 1.0)
        p.line([0] + list(t), [0] + list(pp), col, 3, lab)
    p.line([0, 1], [1, 1], COL['ideal'], 1)
    p.save('step.png')

    p = Plot((-1, 1), (-20, 20), 'Response curve: left/right tilt vs cursor x', 'cursor x (-1 left edge .. 1 right edge)', 'deg')
    xs = [i / 200 - 1 for i in range(401)]
    p.line(xs, [-11 * x for x in xs], COL['yaw'], 2, 'today: yaw about the vertical, -11 x (another axis)')
    p.line(xs, [17.4 * x for x in xs], COL['ideal'], 1, 'clip linear fit 17.4 x (measured to |x| 0.70)')
    p.line(xs, [17.4 * C.curve(x, 0.7) for x in xs], COL['v2'], 3, 'proposed bank 17.4 s(x): knee 0.70, 14.8 at the edge')
    p.dots(clip['x'], clip['bank'], COL['clip'], 3, 'clip frames (cursor x, lattice bank)')
    p.save('curve.png')
    print('wrote clip_trace.png step.png curve.png')
