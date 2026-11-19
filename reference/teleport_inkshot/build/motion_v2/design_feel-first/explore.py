"""Variant sweep for the Tilt look: per-axis anchoring fraction, separable vs radial saturation, Bank/Pitch maxima.
Prints sigma (safety scale), the settled chase (floor spot under the cursor) and the stage-centre drift, 16:9."""
import math, sys, os
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import tilt as T
M = T.M

def make(cfg):
    def angles(fr, cx, cy, sigma=1.0, C=cfg):
        vx = (cx - fr['MidX']) / fr['HalfX'] / C['Reach']; vy = (cy - fr['MidY']) / fr['HalfY'] / C['Reach']
        if C.get('Radial'):
            r = math.hypot(vx, vy)
            s = T.sat(r) / r if r > 1e-9 else 1.5
            return sigma * C['Bank'] * vx * s, sigma * C['Pitch'] * vy * s
        return sigma * C['Bank'] * T.sat(vx), sigma * C['Pitch'] * T.sat(vy)
    def anchor(fr, cx, cy, C=cfg):
        ax = min(max(cx, fr['MidX'] - C['Inset'] * fr['HalfX']), fr['MidX'] + C['Inset'] * fr['HalfX'])
        ay = min(max(cy, fr['MidY'] - C['Inset'] * fr['HalfY']), fr['MidY'] + C['Inset'] * fr['HalfY'])
        return fr['MidX'] + (ax - fr['MidX']) * C['AX'], fr['MidY'] + (ay - fr['MidY']) * C['AY']
    return angles, anchor

def study(cfg, W=1920, H=1080):
    T.angles, T.anchor = make(cfg)
    rows = []
    for name, st in M.STAGES.items():
        f = M.fit(st, st['Down'], W / H); fr = T.frame(f, st)
        sig = T.safety_sigma(f, st, fr, cfg)
        rc0, look0 = T.rest_cam(f)
        ch = dr = 0.0; chv = 0.0
        for i in range(-4, 5):
            for j in range(-4, 5):
                cx = fr['MidX'] + fr['HalfX'] * i / 4; cy = fr['MidY'] + fr['HalfY'] * j / 4
                rc, _ = T.tilt_pose(f, fr, cx, cy, sig, cfg)
                g = M.ground_under(f, cx, cy); x, y, _ = T.project(rc, f['Fov'], f['Aspect'], g)
                ch = max(ch, math.hypot((x - cx) * W / 2, (-y - cy) * H / 2))
                xc, yc, _ = T.project(rc, f['Fov'], f['Aspect'], look0)
                dr = max(dr, math.hypot(xc * W / 2, yc * H / 2))
        b, p = T.angles(fr, fr['MidX'] + fr['HalfX'], fr['MidY'], sig, cfg)
        _, p2 = T.angles(fr, fr['MidX'], fr['MidY'] + fr['HalfY'], sig, cfg)
        rows.append((name, sig, ch, dr, math.degrees(b), math.degrees(p2)))
    return rows

base = dict(T.TILT)
variants = []
for radial in (False, True):
    for ax, ay in ((1, 1), (1, 0.5), (1, 0), (0.5, 0.5), (0, 0)):
        variants.append((f"radial={int(radial)} AX={ax} AY={ay}", dict(base, Radial=radial, AX=ax, AY=ay)))
for bank, pitch in ((14, 8), (12, 8), (14, 6)):
    variants.append((f"radial=1 AX=1 AY=0.5 B{bank} P{pitch}", dict(base, Radial=True, AX=1, AY=0.5, Bank=math.radians(bank), Pitch=math.radians(pitch))))
    variants.append((f"radial=1 AX=1 AY=0 B{bank} P{pitch}", dict(base, Radial=True, AX=1, AY=0, Bank=math.radians(bank), Pitch=math.radians(pitch))))
for label, cfg in variants:
    rows = study(cfg)
    print(f"{label:34s} " + " | ".join(f"{n[:9]} s{s:.2f} chase {c:4.0f} drift {d:4.0f} bankEdge {b:4.1f} pitchEdge {p:4.1f}" for n, s, c, d, b, p in rows))
