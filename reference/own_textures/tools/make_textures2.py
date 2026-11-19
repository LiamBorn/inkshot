# ORIGINAL splat flipbook + glow spark for InkShot's ink VFX (round 8 follow-up, the lead 2026-11-14), drawn from math:
#   ink_splat.png  4x4 glossy toon ink splash (replaces the re-upload 92734552606620 of purpl3_dev's 109217745540546)
#   ink_spark.png  a white glow dot with a soft halo, off centre (replaces the re-upload 118023948914656 of rider286's 7922645282)
# No pixel of the old images is used. The old files were MEASURED (measure.py, greys.py, the glow profile) only for the
# numbers a drop-in must share: frame layout and holds, where the shape sits and how big it is per frame, the alpha
# coverage per frame (the fade), the toon grey levels and their shares (the emitters multiply the paint tint by the
# grey at Brightness 4, so the greys set the colour), and the glow dot's place, size and halo falloff.
#   python3 -I make_textures2.py <out dir> [splat,spark]
import sys, os, json
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import pyenv  # noqa
import numpy as np
from make_textures import save_rgba, downsample, smoothstep

OUT = sys.argv[1] if len(sys.argv) > 1 else "."

# old splat, per frame (measure.py): alpha coverage; frames 1 = 2 and 8 = 9 are held frames
OLD_SPLAT_COVERAGE = [0.0262, 0.0262, 0.1377, 0.1665, 0.1508, 0.106, 0.0734, 0.041, 0.041, 0.0283, 0.0158, 0.0095,
                      0.0041, 0.002, 0.0005, 0.0]
# toon greys of the old splat's visible pixels (greys.py): dark band, body, a thin light ring, highlight
DARK, BODY, LIGHT, HIGH = 0.251, 0.545, 0.83, 1.0

SPLAT = dict(size=1024, grid=4, ss=2, seed=2026111409, centre=(0.476, 0.497),
             light=(-0.6, -0.68, 0.42), dark=0.31, spec_hi=0.965, spec_light=0.94, fillet=32.0, grow=0.13,
             flat=0.8, blend=0.33, look="goo", wobble=0.018, rim=0.012, dark_bias=0.14, dark_t=0.535,
             hl_depth=0.05, hl_face=0.38, hl_break=0.505)


BLEND = 1.0


class Splat:
    """A cluster of glossy ink bubbles: a core, six lobes and a few droplets as discs joined with soft fillets,
    minus two holes; each disc is shaded as a sphere (so each lobe has its own highlight and dark crescent)."""

    def __init__(self, rng):
        self.balls = [(0.0, 0.0, 0.092)]
        base = rng.uniform(0, 2 * np.pi)
        for i in range(4):
            th = base + i * np.pi / 2 + rng.uniform(-0.2, 0.2)
            d = rng.uniform(0.125, 0.15)
            self.balls.append((d * np.cos(th), d * np.sin(th), rng.uniform(0.078, 0.1)))
        for i in range(2):
            th = base + np.pi / 4 + i * np.pi + rng.uniform(-0.4, 0.4)
            d = rng.uniform(0.205, 0.235)
            self.balls.append((d * np.cos(th), d * np.sin(th), rng.uniform(0.02, 0.028)))
        self.holes = []
        for i in range(2):
            th = base + np.pi / 4 + i * np.pi * rng.uniform(0.85, 1.15)
            d = rng.uniform(0.04, 0.075)
            self.holes.append((d * np.cos(th), d * np.sin(th), rng.uniform(0.058, 0.07)))

    def shape(self, X, Y, s, holes, fillet):
        """-> (signed distance, height, owner index, normalised distance inside the owner)"""
        ds, hs = [], []
        for bx, by, r in self.balls:
            d = np.hypot(X - bx * s, Y - by * s)
            ds.append(d - r * s)
            hs.append(r * s * np.sqrt(np.clip(1 - (d / (r * s)) ** 2, 0, 1)))
        D = np.stack(ds)
        Hs = np.stack(hs)
        m = D.min(0)
        sdf = m - np.log(np.exp(-fillet * (D - m)).sum(0)) / fillet  # smooth min: fillets where discs meet
        hmax = Hs.max(0)
        kb = fillet * 2 * BLEND  # smooth max of the domes (a low kb melts them into one flowing body)
        height = hmax + np.log(np.exp(kb * (Hs - hmax)).sum(0)) / kb
        owner = D.argmin(0)
        radii = np.array([r * s for _, _, r in self.balls])
        dist_in = (np.take_along_axis(D, owner[None], 0)[0] + radii[owner]) / radii[owner]
        cut = np.ones_like(X)
        if holes > 0:
            for hx, hy, r in self.holes:
                dh = np.hypot(X - hx * s, Y - hy * s) - r * s * holes
                sdf = np.maximum(sdf, -dh)
                cut = cut * smoothstep(0.0, 0.022 * s, dh)  # the surface dips to the hole's edge
        height = np.maximum(height, 0.012 * s) * cut
        return sdf, height, owner, dist_in


def toon(height, px, p, inside):
    """Toon grey from the height field: dark facing away from the light, a thin light ring, white highlights."""
    gy, gx = np.gradient(height * p.get("flat", 1.0), px)
    n = np.stack([-gx, -gy, np.ones_like(height)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    L = np.array(p["light"], dtype=np.float64)
    L /= np.linalg.norm(L)
    H = L + np.array([0.0, 0.0, 1.0])
    H /= np.linalg.norm(H)
    d = (n * L).sum(-1)
    sp = (n * H).sum(-1)
    g = np.full(height.shape, BODY)
    g = np.where(d < p["dark"], DARK, g)
    g = np.where(sp > p["spec_light"], LIGHT, g)
    g = np.where(sp > p["spec_hi"], HIGH, g)
    return np.where(inside, g, BODY)


class GooField:
    """Smooth random fields (sums of round Gaussian blobs, no grid directions) for the goo look: an outline wobble,
    the swirling inner shadows (domain-warped) and the highlight breaks."""

    def __init__(self, rng, U, V):
        def blobs(count, lo, hi, x, y):
            f = np.zeros_like(U)
            for _ in range(count):
                bx, by = rng.uniform(0.1, 0.9, 2)
                sg = rng.uniform(lo, hi)
                f += rng.uniform(-1, 1) * np.exp(-((x - bx) ** 2 + (y - by) ** 2) / (2 * sg * sg))
            return (f - f.min()) / max(f.max() - f.min(), 1e-9)
        self.wobble = blobs(40, 0.02, 0.04, U, V)
        w1 = blobs(30, 0.04, 0.08, U, V)
        w2 = blobs(30, 0.04, 0.08, U, V)
        self.swirl = 0.8 * blobs(160, 0.012, 0.026, U + 0.06 * (w1 - 0.5), V + 0.06 * (w2 - 0.5)) + 0.2 * blobs(40, 0.04, 0.08, U, V)
        self.breaks = blobs(60, 0.012, 0.025, U, V)


def goo_shade(sdf, X, Y, px, p, field, scale):
    """Toon goo: body grey; dark swirls inside (lower right weighted) that keep a body-coloured rim; white highlight
    streaks just inside the up-left facing edges (a thin light ring round them)."""
    din = -sdf
    gy, gx = np.gradient(sdf, px)
    norm = np.sqrt(gx * gx + gy * gy) + 1e-9
    nx, ny = gx / norm, gy / norm  # outward normal (image y down)
    R = 0.3 * scale
    bias = (0.55 * X + 0.75 * Y) / R  # + toward the lower right
    rim = p["rim"] * scale
    dark = (field.swirl + p["dark_bias"] * bias > p["dark_t"]) & (din > rim)
    up_left = -(nx * 0.6 + ny * 0.8)  # 1 where the edge faces up-left
    band = (din > 0.008 * scale) & (din < p["hl_depth"] * scale)
    hi = band & (up_left > p["hl_face"]) & (field.breaks > p["hl_break"]) & ~dark
    grow_px = max(1, int(round(0.004 * scale / px)))
    near = hi.copy()
    for _ in range(grow_px):  # a thin light ring round each highlight
        q = np.pad(near, 1)
        near = near | q[:-2, 1:-1] | q[2:, 1:-1] | q[1:-1, :-2] | q[1:-1, 2:]
    near = near & ~hi & (din > 0)
    g = np.full(sdf.shape, BODY)
    g = np.where(dark, DARK, g)
    g = np.where(near, LIGHT, g)
    g = np.where(hi, HIGH, g)
    return g


def star_mask(X, Y, size, angle):
    """The pop at the start: three round-tipped arms with a small hub (a little ink burst)."""
    r = np.hypot(X, Y) / size
    th = np.arctan2(Y, X) + angle
    arms = 0.38 + 0.62 * np.abs(np.cos(1.5 * th)) ** 5
    return r < arms


def make_splat(p=SPLAT, target=OLD_SPLAT_COVERAGE):
    global BLEND
    BLEND = p.get("blend", 1.0)
    rng = np.random.default_rng(p["seed"])
    blob = Splat(rng)
    star_angle = rng.uniform(0, 2 * np.pi)
    g = p["grid"]
    cell = p["size"] // g
    n = cell * p["ss"]
    px = 1.0 / n
    c = (np.arange(n) + 0.5) / n
    U, V = np.meshgrid(c, c)
    X, Y = U - p["centre"][0], V - p["centre"][1]
    noise_rng = np.random.default_rng(p["seed"] + 1)

    def value_noise(cells):
        grid = noise_rng.random((cells + 1, cells + 1))
        gx, gy = U * cells, V * cells
        x0 = np.floor(gx).astype(int).clip(0, cells - 1)
        y0 = np.floor(gy).astype(int).clip(0, cells - 1)
        fx, fy = gx - x0, gy - y0
        fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
        return (grid[y0, x0] * (1 - fx) + grid[y0, x0 + 1] * fx) * (1 - fy) + (grid[y0 + 1, x0] * (1 - fx) + grid[y0 + 1, x0 + 1] * fx) * fy

    # break-up noise: round random blobs (no grid directions), a few sizes
    blobs = np.zeros_like(U)
    for count, lo_s, hi_s in ((26, 0.045, 0.07), (60, 0.02, 0.035)):
        for _ in range(count):
            bx, by = noise_rng.uniform(0.15, 0.85, 2)
            sg = noise_rng.uniform(lo_s, hi_s)
            blobs += noise_rng.uniform(-1, 1) * np.exp(-((U - bx) ** 2 + (V - by) ** 2) / (2 * sg * sg))
    noise = (blobs - blobs.min()) / (blobs.max() - blobs.min())
    lum = np.zeros((p["size"], p["size"]))
    alpha = np.zeros_like(lum)
    report = []

    def solve(fn, goal, lo, hi, rising):
        for _ in range(36):
            mid = (lo + hi) / 2
            cov = downsample(fn(mid)[0], p["ss"]).mean()
            if (cov < goal) == rising:
                lo = mid
            else:
                hi = mid
        return fn((lo + hi) / 2)

    goo = p.get("look") == "goo"
    field = GooField(np.random.default_rng(p["seed"] + 7), U, V) if goo else None

    def wob(sdf, s):
        return sdf + p["wobble"] * s * (field.wobble - 0.5) if goo else sdf

    def grown(s, holes):
        sdf, h, owner, din = blob.shape(X, Y, s, holes, p["fillet"])
        sdf = wob(sdf, s)
        return (sdf < 0).astype(np.float64), h, owner, din, sdf

    s4 = None
    for k in range(g * g):
        goal = target[k]
        if k <= 1:  # the pop, held two frames
            def fn(size):
                m = star_mask(X, Y, size, star_angle).astype(np.float64)
                return m, None
            a_hi, _ = solve(fn, goal, 0.02, 0.3, True)
            h = _blur(a_hi, 10) * 0.06
            g_hi = toon(h, px, p, a_hi > 0)
        elif k <= 3:  # the splat swells (frames 3 and 4)
            holes = 0.0 if k == 2 else 0.75

            def fn(s, holes=holes):
                return grown(s, holes)
            a_hi, h, _, _, sdf_k = solve(fn, goal, 0.3, 1.8, True)
            if k == 3:
                lo4, hi4 = 0.3, 1.8
                for _ in range(36):
                    mid = (lo4 + hi4) / 2
                    if downsample(grown(mid, 0.75)[0], p["ss"]).mean() < goal:
                        lo4 = mid
                    else:
                        hi4 = mid
                s4 = (lo4 + hi4) / 2
            g_hi = goo_shade(sdf_k, X, Y, px, p, field, 1.0) if goo else toon(h, px, p, a_hi > 0)
        else:  # each bubble opens from its middle, leaving rims that break up and drift out (frames 5..16)
            t = (k - 4) / 11.0
            grow = 1 + p["grow"] * t ** 0.8
            sdf, h, owner, din = blob.shape(X / grow, Y / grow, s4 * 1.06, 1.0, p["fillet"])
            sdf = wob(sdf, s4 * 1.06)
            inside = sdf < 0
            g_hi = goo_shade(sdf, X / grow, Y / grow, px * grow, p, field, 1.0) if goo else toon(h, px * grow, p, inside)
            score = 0.85 * din + 0.9 * (noise - 0.5)  # the middles go first (din), in round chunks (noise)
            if goal <= 0:
                a_hi = np.zeros_like(X)
            else:
                def fn(thr):
                    m = (inside & (score > thr)).astype(np.float64)
                    return m, None
                a_hi, _ = solve(fn, goal, -1.0, 3.0, False)
        a = downsample(a_hi, p["ss"])
        l = downsample(g_hi * a_hi, p["ss"]) / np.maximum(a, 1e-6)
        r_, c_ = divmod(k, g)
        lum[r_ * cell:(r_ + 1) * cell, c_ * cell:(c_ + 1) * cell] = np.where(a > 0, l, BODY)
        alpha[r_ * cell:(r_ + 1) * cell, c_ * cell:(c_ + 1) * cell] = a
        report.append(round(float(a.mean()), 4))
    return lum, alpha, report


def _blur(x, rad):
    out = x.copy()
    for _ in range(rad):
        p = np.pad(out, 1, mode="edge")
        out = (p[:-2, 1:-1] + p[2:, 1:-1] + p[1:-1, :-2] + p[1:-1, 2:] + 4 * p[1:-1, 1:-1]) / 8
    return out


# ---------------------------------------------------------------------------------------------------------------
# Glow spark: a white dot (radius 0.1076 of the width) at (0.5, 0.224) with a soft halo A * exp(-(d / s) ^ q) outside
# it, d = distance past the dot's edge; A, s, q fitted to the old file's MEASURED halo (alpha 0.394 / 0.141 / 0.0196 /
# 0.0024 at 0.0124 / 0.0424 / 0.0924 / 0.1424 past the edge). The particle spins, so the off-centre dot circles.
# ---------------------------------------------------------------------------------------------------------------
SPARK = dict(size=512, ss=4, centre=(0.5, 0.224), radius=0.1076)
HALO_POINTS = [(0.0124, 0.394), (0.0424, 0.141), (0.0924, 0.0196), (0.1424, 0.0024)]


def fit_halo():
    best = None
    for A in np.linspace(0.4, 0.9, 51):
        for s in np.linspace(0.01, 0.06, 51):
            for q in np.linspace(0.8, 1.6, 17):
                err = sum((np.log(A * np.exp(-(d / s) ** q) + 1e-4) - np.log(v + 1e-4)) ** 2 for d, v in HALO_POINTS)
                if best is None or err < best[0]:
                    best = (err, A, s, q)
    return best[1:]


def make_spark(p=SPARK):
    A, s, q = fit_halo()
    n = p["size"] * p["ss"]
    c = (np.arange(n) + 0.5) / n
    U, V = np.meshgrid(c, c)
    d = np.hypot(U - p["centre"][0], V - p["centre"][1]) - p["radius"]
    a = np.where(d <= 0, 1.0, A * np.exp(-(np.maximum(d, 0) / s) ** q))
    a = downsample(a, p["ss"])
    return np.ones_like(a), a, (round(A, 3), round(s, 4), round(q, 2))


if __name__ == "__main__":
    which = sys.argv[2].split(",") if len(sys.argv) > 2 else ["splat", "spark"]
    info = {}
    if "splat" in which:
        l, a, rep = make_splat()
        save_rgba(os.path.join(OUT, "ink_splat.png"), l, a)
        info["splat"] = {"coverage": rep}
    if "spark" in which:
        l, a, halo = make_spark()
        save_rgba(os.path.join(OUT, "ink_spark.png"), l, a)
        info["spark"] = {"coverage": round(float(a.mean()), 4), "halo A s q": halo}
    print(json.dumps(info))
