# ORIGINAL particle textures for InkShot's ink VFX (round 8, audit shared #41), drawn from math only:
#   ink_drop.png      a teardrop silhouette (replaces "ShardDrop", rbxassetid://8271975883)
#   ink_glint.png     a 4x4 flipbook of a spinning disc (replaces "3d coin", rbxassetid://13332328212)
#   ink_swirl.png     a 4x4 flipbook of a swirling ink ring that breaks up (replaces "Meh32", rbxassetid://125371106485273)
# Nothing here reads the old images' pixels. The old art was MEASURED (tools/measure.py, drop_profile.py) only for the
# numbers a drop-in replacement must share so the game reads the same: where the shape sits in its frame, how big it
# is, the frame layout, how fast the swirl fades (alpha coverage per frame), and its average grey.
#   python3 -I make_textures.py <out dir>
import sys, os, json
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import pyenv  # noqa
import numpy as np
from PIL import Image

OUT = sys.argv[1] if len(sys.argv) > 1 else "."
os.makedirs(OUT, exist_ok=True)


def save_rgba(path, lum, alpha):
    """Grey + alpha as RGBA PNG. Colour under transparent pixels is bled out from the visible ones, so mip /
    bilinear filtering of straight alpha never pulls in a dark fringe."""
    lum = np.clip(lum, 0, 1)
    alpha = np.clip(alpha, 0, 1)
    filled = bleed(lum, alpha)
    rgb = np.repeat((filled * 255 + 0.5).astype(np.uint8)[..., None], 3, axis=2)
    a = (alpha * 255 + 0.5).astype(np.uint8)[..., None]
    Image.fromarray(np.concatenate([rgb, a], axis=2)).save(path, optimize=True)


def bleed(lum, alpha, steps=48):
    """Push the grey of visible pixels outward into the transparent ones, ring by ring (far ones: white)."""
    known = alpha > 1 / 255
    val = np.where(known, lum, 0.0)
    for _ in range(steps):
        if known.all():
            break
        s = blur3(val * known)
        w = blur3(known.astype(np.float64))
        newly = (~known) & (w > 0)
        val = np.where(newly, s / np.maximum(w, 1e-9), val)
        known = known | newly
    return np.where(known, val, 1.0)


def blur3(x):
    p = np.pad(x, 1, mode="edge")
    return (p[:-2, :-2] + p[:-2, 1:-1] + p[:-2, 2:] + p[1:-1, :-2] + p[1:-1, 1:-1] + p[1:-1, 2:] + p[2:, :-2] + p[2:, 1:-1] + p[2:, 2:]) / 9.0


def downsample(x, k):
    h, w = x.shape[:2]
    return x.reshape(h // k, k, w // k, k, *x.shape[2:]).mean(axis=(1, 3))


def smoothstep(e0, e1, x):
    t = np.clip((x - e0) / np.maximum(e1 - e0, 1e-9), 0, 1)
    return t * t * (3 - 2 * t)


# ---------------------------------------------------------------------------------------------------------------
# 1. Teardrop: a round head and a long concave tail (head up, tip down, as the game's emitters expect: they all
#    use VelocityParallel with Rotation -90 around this orientation).
#    Outline: the head is a superellipse cap, the tail a cubic Bezier leaving the head's widest point with a vertical
#    tangent and running into the tip. Proportions (the game's particle Size applies to the whole square): head
#    half-width 0.203 of the texture at 0.207 from the top, tip at the bottom edge, same as the image it replaces.
# ---------------------------------------------------------------------------------------------------------------
DROP = dict(size=512, ss=4, R=0.203, vc=0.207, top=0.004, tip=0.996, cap=2.0,
            # Bezier from (R, vc) to (0, tip): P1 straight below P0 (vertical tangent), P2 near the tip axis
            # (k1 / c2 / k2 from fit_drop.py: rms 0.0027 of the texture width against the old drop's proportions)
            k1=0.09, c2=0.055, k2=0.50)


def bezier_halfwidth(p, vs):
    """Half-width of the tail at heights vs (v grows downward), from the cubic Bezier in (half, v)."""
    P0 = np.array([p["R"], p["vc"]])
    P1 = np.array([p["R"], p["vc"] + p["k1"]])
    P2 = np.array([p["c2"], p["tip"] - p["k2"]])
    P3 = np.array([0.0, p["tip"]])
    t = np.linspace(0, 1, 4001)[:, None]
    pts = (1 - t) ** 3 * P0 + 3 * (1 - t) ** 2 * t * P1 + 3 * (1 - t) * t ** 2 * P2 + t ** 3 * P3
    order = np.argsort(pts[:, 1])
    return np.interp(vs, pts[order, 1], pts[order, 0], left=p["R"], right=0.0)


def drop_halfwidth(p, vs):
    head = vs < p["vc"]
    h = np.zeros_like(vs)
    d = np.clip((p["vc"] - vs[head]) / (p["vc"] - p["top"]), 0, 1)
    h[head] = p["R"] * np.power(np.clip(1 - d ** p["cap"], 0, 1), 1 / p["cap"])
    h[~head] = bezier_halfwidth(p, vs[~head])
    return h


def make_drop(p=DROP):
    n = p["size"] * p["ss"]
    c = (np.arange(n) + 0.5) / n
    u, v = np.meshgrid(c, c)
    half = drop_halfwidth(p, v[:, 0])[:, None]
    inside = (np.abs(u - 0.5) <= half) & (v >= p["top"]) & (v <= p["tip"])
    alpha = downsample(inside.astype(np.float64), p["ss"])
    lum = np.ones_like(alpha)  # flat white: the emitter's colour is the ink (drawn like the paint)
    return lum, alpha


# ---------------------------------------------------------------------------------------------------------------
# 2. Glint: a thin disc with a rim, spinning about an axis tipped 14 degrees from vertical, ray-cast in
#    orthographic view and lit by a point light up-left in front (so the face-on frame has a soft gradient and a
#    highlight). Frame k turns (k-1) x 22.5 degrees: 1 = face on, 5 = edge on, 9 = the back, 13 = edge on.
#    The game's two emitters play it at 0 fps, so only frame 1 shows today; the rest make it a true loop.
#    Frame 1's disc spans 0.636 of its cell, like the speck it replaces.
# ---------------------------------------------------------------------------------------------------------------
GLINT = dict(size=512, grid=4, ss=4, radius=0.3133, thick=0.034, tilt=14.0,
             light=np.array([-0.55, 0.62, 1.15]), ambient=0.475, diffuse=0.45, spec=0.35, shine=26.0,  # tune_glint.py
             front=1.0, back=0.88, rim=0.72)


def rot_axis(axis, ang):
    axis = axis / np.linalg.norm(axis)
    x, y, z = axis
    c, s = np.cos(ang), np.sin(ang)
    C = 1 - c
    return np.array([[c + x * x * C, x * y * C - z * s, x * z * C + y * s],
                     [y * x * C + z * s, c + y * y * C, y * z * C - x * s],
                     [z * x * C - y * s, z * y * C + x * s, c + z * z * C]])


def glint_frame(p, ang):
    n = int(p["size"] / p["grid"]) * p["ss"]
    c = (np.arange(n) + 0.5) / n - 0.5
    X, Y = np.meshgrid(c, -c)  # +Y up
    tilt = np.radians(p["tilt"])
    axis = np.array([np.sin(tilt), np.cos(tilt), 0.0])
    M = rot_axis(axis, ang)  # local -> world
    Minv = M.T
    # orthographic rays from +Z toward -Z
    O = np.stack([X, Y, np.full_like(X, 5.0)], -1)
    D = np.array([0.0, 0.0, -1.0])
    o = O @ Minv.T
    d = Minv @ D
    half = p["thick"] / 2
    with np.errstate(divide="ignore", invalid="ignore"):
        # slab |z| <= half
        if abs(d[2]) > 1e-9:
            t1 = (-half - o[..., 2]) / d[2]
            t2 = (half - o[..., 2]) / d[2]
            ts0, ts1 = np.minimum(t1, t2), np.maximum(t1, t2)
        else:
            inslab = np.abs(o[..., 2]) <= half
            ts0 = np.where(inslab, -np.inf, np.inf)
            ts1 = np.where(inslab, np.inf, -np.inf)
        # infinite cylinder x^2 + y^2 <= r^2
        a = d[0] ** 2 + d[1] ** 2
        b = 2 * (o[..., 0] * d[0] + o[..., 1] * d[1])
        cc = o[..., 0] ** 2 + o[..., 1] ** 2 - p["radius"] ** 2
        if a > 1e-12:
            disc = b * b - 4 * a * cc
            sq = np.sqrt(np.maximum(disc, 0))
            tc0 = np.where(disc >= 0, (-b - sq) / (2 * a), np.inf)
            tc1 = np.where(disc >= 0, (-b + sq) / (2 * a), -np.inf)
        else:
            inside = cc <= 0
            tc0 = np.where(inside, -np.inf, np.inf)
            tc1 = np.where(inside, np.inf, -np.inf)
    t0 = np.maximum(ts0, tc0)
    t1 = np.minimum(ts1, tc1)
    hit = t0 <= t1
    face = ts0 >= tc0  # entered through a face, not the rim
    P = o + np.where(hit, t0, 0.0)[..., None] * d  # local hit point (misses: anything finite)
    n_local = np.where(face[..., None], np.stack([np.zeros_like(X), np.zeros_like(X), np.sign(-d[2]) * np.ones_like(X)], -1),
                       np.stack([P[..., 0], P[..., 1], np.zeros_like(X)], -1) / p["radius"])
    n_world = n_local @ M.T
    n_world /= np.maximum(np.linalg.norm(n_world, axis=-1, keepdims=True), 1e-9)
    Pw = P @ M.T
    L = p["light"][None, None, :] - Pw
    L /= np.linalg.norm(L, axis=-1, keepdims=True)
    V = np.array([0.0, 0.0, 1.0])
    Hh = L + V
    Hh /= np.linalg.norm(Hh, axis=-1, keepdims=True)
    ndl = np.clip((n_world * L).sum(-1), 0, 1)
    ndh = np.clip((n_world * Hh).sum(-1), 0, 1)
    front = (n_local[..., 2] > 0.5)
    albedo = np.where(face, np.where(front, p["front"], p["back"]), p["rim"])
    lum = albedo * (p["ambient"] + p["diffuse"] * ndl) + p["spec"] * ndh ** p["shine"]
    lum = np.where(hit, lum, 0.0)
    alpha = hit.astype(np.float64)
    a = downsample(alpha, p["ss"])
    l = downsample(lum * alpha, p["ss"]) / np.maximum(a, 1e-6)
    return np.clip(l, 0, 1), a


def make_glint(p=GLINT):
    g = p["grid"]
    cell = p["size"] // g
    lum = np.zeros((p["size"], p["size"]))
    alpha = np.zeros_like(lum)
    for k in range(g * g):
        ang = np.radians(22.5 * k)
        l, a = glint_frame(p, ang)
        r, c = divmod(k, g)
        lum[r * cell:(r + 1) * cell, c * cell:(c + 1) * cell] = l
        alpha[r * cell:(r + 1) * cell, c * cell:(c + 1) * cell] = a
    return lum, alpha


# ---------------------------------------------------------------------------------------------------------------
# 3. Swirl: a thick ink ring of spiral bands (white crests, grey troughs) that turns a little, widens and is eaten
#    away into streaky fragments. The ring spans about 0.15-0.34 of its cell at first (the old ring's measured
#    radius: mean 0.249, spread 0.053); bands = NINE spiral arms twisted along the radius + polar streak noise; the
#    eat-away = polar noise sampled along the same spiral (fragments stretched with the swirl). Each frame's eat-away
#    threshold is SOLVED so its alpha coverage equals the old art's (its fade timing).
# ---------------------------------------------------------------------------------------------------------------
OLD_SWIRL_COVERAGE = [0.1732, 0.1237, 0.087, 0.0595, 0.0384, 0.0247, 0.0154, 0.0095, 0.0054, 0.0029, 0.0015,
                      0.0008, 0.0004, 0.0001, 0.0, 0.0]
SWIRL = dict(size=1024, grid=4, ss=2, seed=20261114, rc=0.234, grow=0.036, width=0.098, narrow=0.25,
             arms=9, arm_sigma=0.36, twist=9.0, spin=0.70, lum_lo=0.88, lum_hi=1.0, fill_lo=0.80, edge=0.72,
             soft=0.032)


class PolarNoise:
    """Value noise on a lattice that wraps around the circle (no seam at the angle wrap)."""

    def __init__(self, rng, ang_cells, rad_cells, octaves, gain=0.5):
        self.layers = []
        for o in range(octaves):
            na, nr = ang_cells * 2 ** o, rad_cells * 2 ** o
            self.layers.append((na, nr, rng.random((nr + 2, na)), gain ** o))

    def __call__(self, phi, r):
        """phi in radians, r in cell widths (0..~0.71)."""
        total = np.zeros_like(phi)
        norm = 0.0
        for na, nr, lat, amp in self.layers:
            x = (phi / (2 * np.pi)) % 1.0 * na
            y = np.clip(r / 0.75, 0, 0.999) * nr
            x0 = np.floor(x).astype(int)
            y0 = np.floor(y).astype(int)
            fx = x - x0
            fy = y - y0
            fx = fx * fx * (3 - 2 * fx)
            fy = fy * fy * (3 - 2 * fy)
            x1 = (x0 + 1) % na
            x0 = x0 % na
            v00 = lat[y0, x0]
            v10 = lat[y0, x1]
            v01 = lat[y0 + 1, x0]
            v11 = lat[y0 + 1, x1]
            total += amp * ((v00 * (1 - fx) + v10 * fx) * (1 - fy) + (v01 * (1 - fx) + v11 * fx) * fy)
            norm += amp
        return total / norm


def wrap_pi(x):
    return (x + np.pi) % (2 * np.pi) - np.pi


def make_swirl(p=SWIRL, target=OLD_SWIRL_COVERAGE):
    rng = np.random.default_rng(p["seed"])
    offsets = 2 * np.pi * (np.arange(p["arms"]) + rng.uniform(-0.3, 0.3, p["arms"])) / p["arms"]
    widths = p["arm_sigma"] * rng.uniform(0.75, 1.3, p["arms"])
    streak = PolarNoise(rng, ang_cells=11, rad_cells=30, octaves=3, gain=0.55)  # fine arcs along the ring
    holes = PolarNoise(rng, ang_cells=23, rad_cells=7, octaves=3, gain=0.6)  # what eats it away (even all round)
    g = p["grid"]
    frames = g * g
    cell = p["size"] // g
    n = cell * p["ss"]
    c = (np.arange(n) + 0.5) / n - 0.5
    X, Y = np.meshgrid(c, c)
    r = np.hypot(X, Y)
    phi = np.arctan2(Y, X)
    lum = np.zeros((p["size"], p["size"]))
    alpha = np.zeros_like(lum)
    report = []
    for k in range(frames):
        t = k / (frames - 1)
        rc = p["rc"] + p["grow"] * t ** 0.7  # the ring widens
        w = p["width"] * (1 - p["narrow"] * t)  # and thins
        x = np.abs(r - rc)
        band = 1 - smoothstep(p["edge"] * w, w, x)  # flat inside, soft edges
        psi = phi - p["spin"] * t + p["twist"] * (r - rc)  # spiral coordinate (turns with time)
        arms = np.zeros_like(r)
        for off, sig in zip(offsets, widths):
            arms = np.maximum(arms, np.exp(-(wrap_pi(psi - off) / sig) ** 2))
        st = streak(psi, r)
        crest = np.clip(0.65 * arms + 0.35 * st, 0, 1)
        body = band * (p["fill_lo"] + (1 - p["fill_lo"]) * crest)
        eat = 0.7 * holes(psi * 1.0 + 0.3, r) + 0.3 * st  # fragments follow the spiral

        def frame_alpha(thr):
            soft = p["soft"]
            return downsample(body * smoothstep(thr - soft, thr + soft, eat), p["ss"])

        goal = target[k]
        if goal <= 0:
            a = np.zeros((cell, cell))
        else:
            lo, hi = -0.3, 1.3
            for _ in range(40):
                mid = (lo + hi) / 2
                if frame_alpha(mid).mean() > goal:
                    lo = mid
                else:
                    hi = mid
            a = frame_alpha((lo + hi) / 2)
        l_hi = (p["lum_lo"] + (p["lum_hi"] - p["lum_lo"]) * crest) * (1 - 0.22 * t)  # last wisps greyer
        l = downsample(l_hi, p["ss"])
        rr, cc = divmod(k, g)
        lum[rr * cell:(rr + 1) * cell, cc * cell:(cc + 1) * cell] = l
        alpha[rr * cell:(rr + 1) * cell, cc * cell:(cc + 1) * cell] = a
        report.append(round(float(a.mean()), 4))
    return lum, alpha, report


if __name__ == "__main__":
    which = sys.argv[2].split(",") if len(sys.argv) > 2 else ["drop", "glint", "swirl"]
    info = {}
    if "drop" in which:
        l, a = make_drop()
        save_rgba(os.path.join(OUT, "ink_drop.png"), l, a)
        info["drop"] = {"coverage": round(float(a.mean()), 4)}
    if "glint" in which:
        l, a = make_glint()
        save_rgba(os.path.join(OUT, "ink_glint.png"), l, a)
        info["glint"] = {"frame1_coverage": round(float(a[:128, :128].mean()), 4)}
    if "swirl" in which:
        l, a, rep = make_swirl()
        save_rgba(os.path.join(OUT, "ink_swirl.png"), l, a)
        info["swirl"] = {"coverage": rep}
    print(json.dumps(info))
