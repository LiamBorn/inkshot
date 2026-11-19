"""Baked, tileable surface textures for Tidewater, ported from INKWAVE's GPU texture library (texlib.js @ 53b9aa3)
and the per-pattern rules in levelMaterial.js.

Each texture covers one repeat of `scale` metres and is written as three PNGs (albedo sRGB, OpenGL normal, roughness)
into blender/textures/. Tinted layers are multiplied by the block colour here (base = colour x albedo x 1.25, as in
the game), so every (layer, colour) pair gets its own file and Roblox needs no tinting at runtime.
"""
import os
import numpy as np

N = 1024
TAU = np.pi * 2


# ---------------------------------------------------------------------------------------------------------------
# noise + helpers (all periodic over one texture repeat)
# ---------------------------------------------------------------------------------------------------------------
def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def vnoise(cu, cv=None, seed=0, n=N):
    """Periodic value noise with cu x cv lattice cells over the tile, range 0..1."""
    cv = cu if cv is None else cv
    g = np.random.default_rng(seed).random((cv, cu)).astype(np.float32)

    def axis(c):
        t = (np.arange(n) + 0.5) / n * c
        i0 = np.floor(t).astype(int)
        f = t - i0
        f = f * f * (3 - 2 * f)
        return i0 % c, (i0 + 1) % c, f.astype(np.float32)

    u0, u1, fu = axis(cu)
    v0, v1, fv = axis(cv)
    r0 = g[v0][:, u0] * (1 - fu) + g[v0][:, u1] * fu
    r1 = g[v1][:, u0] * (1 - fu) + g[v1][:, u1] * fu
    return r0 * (1 - fv)[:, None] + r1 * fv[:, None]


def fbm(cu, cv=None, octaves=4, seed=0, gain=0.5):
    cv = cu if cv is None else cv
    out, amp, tot = 0, 1.0, 0
    for o in range(octaves):
        out = out + amp * vnoise(cu * 2 ** o, cv * 2 ** o, seed + 17 * o)
        tot += amp
        amp *= gain
    return out / tot            # 0..1, mean 0.5


def coords(scale):
    t = ((np.arange(N) + 0.5) / N * scale).astype(np.float32)
    return t[None, :].repeat(N, 0), t[:, None].repeat(N, 1)    # U (columns), V (rows, +v = up)


def cellhash(iu, iv, nu, nv, seed):
    tab = np.random.default_rng(seed).random((nv, nu)).astype(np.float32)
    return tab[iv % nv, iu % nu]


def edge_dist(p, period):
    q = np.mod(p, period)
    return np.minimum(q, period - q)


def hex_lin(h):
    h = h.lstrip('#')
    c = np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)], np.float32)
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def lin(rgb):
    c = np.array(rgb, np.float32)
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def gray3(g):
    return np.repeat(g[..., None], 3, axis=2)


def mix(a, b, t):
    t = t[..., None] if np.ndim(t) == 2 and np.ndim(a) == 3 else t
    return a * (1 - t) + b * t


# ---------------------------------------------------------------------------------------------------------------
# layers: each returns (albedo linear rgb | gray, height metres, roughness, metalness) — gray albedo means "tint me"
# ---------------------------------------------------------------------------------------------------------------
def L_concrete():
    U, V = coords(4.0)
    pu, pv = np.floor(U / 2).astype(int), np.floor(V / 2).astype(int)
    d = np.minimum(edge_dist(U, 2.0), edge_dist(V, 2.0))
    seam = 1 - ss(0.002, 0.004, d)
    soft = 1 - ss(0.0, 0.045, d)
    mott, cloud, fine = fbm(6, seed=1) * 2 - 1, fbm(3, seed=2) * 2 - 1, vnoise(160, seed=3) * 2 - 1
    tone = 1 + 0.07 * (cellhash(pu, pv, 2, 2, 5) - 0.5)
    col = 0.805 * tone * (1 + 0.09 * mott + 0.05 * cloud + 0.025 * fine)
    rh = np.hypot(np.mod(U, 2) - 1, np.mod(V, 2) - 1)
    hole = 1 - ss(0.009, 0.012, rh)
    ring = (1 - ss(0.018, 0.022, rh)) * (1 - hole)
    pore = (vnoise(300, seed=4) > 0.93).astype(np.float32) * (vnoise(300, seed=6) > 0.6)
    col = col * (1 - 0.07 * pore) * (1 - 0.10 * hole) * (1 - 0.12 * seam) * (1 - 0.035 * soft) * (1 + 0.02 * ring)
    h = 0.00035 * mott + 0.0001 * fine - 0.0015 * pore - 0.0032 * hole - 0.0008 * seam
    rough = 0.78 + 0.07 * mott - 0.04 * cloud
    return col, h, rough, 0.0, 4.0


def L_pavers():
    U, V = coords(4.0)
    cu, cv = np.floor(U / 2).astype(int), np.floor(V / 2).astype(int)
    e = np.minimum(edge_dist(U, 2.0), edge_dist(V, 2.0))
    inJ = 1 - ss(0.0060, 0.0090, e)
    arris = np.clip(1 - (e - 0.0075) / 0.016, 0, 1) * (1 - inJ)
    grime = (1 - ss(0.0, 0.06, e - 0.0075)) * (1 - inJ)
    hid = cellhash(cu, cv, 2, 2, 3)
    mott, cloud = fbm(6, seed=17) * 2 - 1, fbm(3, octaves=3, seed=29) * 2 - 1
    grain = (vnoise(240, seed=31) - 0.5) * (vnoise(240, seed=33) > 0.55)
    col = 0.84 * (1 + 0.2 * (hid - 0.5)) * (1 + 0.07 * mott + 0.05 * cloud + 0.1 * grain)
    col = col * (1 - 0.06 * arris) * (1 - 0.09 * grime * (0.7 + 0.3 * cloud))
    col = mix(col, 0.42 * (1 + 0.1 * mott), inJ)
    # floors: soft grime patches + sun-bleached areas (levelMaterial "modelled detail"), tileable here
    m1 = fbm(1, octaves=3, seed=41)
    col = col * (1 - 0.075 * ss(0.52, 0.86, m1))
    h = -0.008 * inJ - 0.003 * arris + 0.00015 * mott
    rough = np.where(inJ > 0.5, 0.95, 0.7 + 0.12 * cellhash(cu, cv, 2, 2, 11) + 0.06 * mott)
    return col, h, rough, 0.0, 4.0


def L_tiles():
    U, V = coords(2.0)
    cu, cv = np.floor(U / 0.5).astype(int), np.floor(V / 0.5).astype(int)
    e = np.minimum(edge_dist(U, 0.5), edge_dist(V, 0.5))
    inG = 1 - ss(0.0035, 0.0055, e)
    hid = cellhash(cu, cv, 4, 4, 3)
    wave, mott = vnoise(12, seed=41) * 2 - 1, fbm(8, octaves=3, seed=13) * 2 - 1
    edgeTone = 1 - ss(0.0, 0.035, e - 0.0045)
    col = 0.84 * (1 + 0.07 * (hid - 0.5) + 0.015 * mott) * (1 - 0.05 * edgeTone)
    grout = 0.6 * (1 + 0.06 * (vnoise(96, seed=7) * 2 - 1))
    col = mix(col, grout, inG)
    h = -0.003 * inG - 0.0012 * (1 - ss(0.0045, 0.02, e)) + 0.00022 * wave
    rough = mix(0.18 + 0.08 * cellhash(cu, cv, 4, 4, 5) + 0.03 * mott, 0.9, inG)
    return col, h, rough, 0.0, 2.0


def L_rubber_ramp():
    """hazard pattern → texlib 'rubber' + levelMaterial's anti-slip grooves across the slope every 0.32 m (v)."""
    U, V = coords(1.92)
    gran = vnoise(240, seed=21)
    fleck = (vnoise(240, seed=23) > 0.9).astype(np.float32)
    blot = fbm(4, seed=25) * 2 - 1
    col = 0.8 * (0.9 + 0.2 * gran) * (1 + 0.06 * blot)
    col = col + 0.25 * fleck * 0.8
    dd = np.abs(np.mod(V + 0.16, 0.32) - 0.16)
    g = 1 - ss(0.006, 0.012, dd)
    col = col * (1 - 0.2 * g)
    h = 0.0005 * gran - 0.004 * g
    rough = np.clip(0.9 + 0.05 * g - 0.05 * blot, 0, 1)
    return col, h, rough, 0.0, 1.92


def L_boardwalk():
    U, V = coords(2.0)
    PW = 0.25
    row = np.floor(V / PW).astype(int)
    rw = row % 8
    kk = np.array([0, 2, 1, 3, 2, 0, 3, 1])
    jx = 0.25 + 0.5 * kk[rw]
    xp = np.mod(U - jx, 2.0)
    ly = V - row * PW
    eSide, eEnd = np.minimum(ly, PW - ly), np.minimum(xp, 2.0 - xp)
    gap = np.maximum(1 - ss(0.003, 0.005, eSide), 1 - ss(0.001, 0.002, eEnd))
    tab = np.random.default_rng(3).random((3, 8)).astype(np.float32)
    rh, rh2, rh3 = tab[0][rw], tab[1][rw], tab[2][rw]
    streak = vnoise(3, 68, seed=5) * 2 - 1
    warp = vnoise(1, 16, seed=7) * 2 - 1
    ring = 0.5 + 0.5 * np.cos((ly * 64 + warp * 3.5 + rh2 * 9) * np.pi)
    lines = ss(0.72, 1.0, ring)
    wa, wb, wc = lin((0.79, 0.64, 0.47)), lin((0.74, 0.57, 0.42)), lin((0.82, 0.69, 0.51))
    pick = np.where((rh3 > 0.5)[..., None], wb, wc)
    base = (wa * (1 - (np.abs(rh3 - 0.5) * 1.4)[..., None]) + pick * (np.abs(rh3 - 0.5) * 1.4)[..., None]) * (0.94 + 0.12 * rh)[..., None]
    col = base * (1 + 0.07 * streak)[..., None] * (1 - 0.07 * lines)[..., None]
    col *= (1 - 0.1 * (1 - ss(0.0, 0.035, eEnd - 0.0015)))[..., None]
    col *= (1 - 0.05 * (1 - ss(0.0, 0.02, eSide - 0.004)))[..., None]
    nx = np.where(eEnd < 0.1, np.abs(eEnd - 0.03), edge_dist(U - 0.25, 0.5))
    ny = np.minimum(np.abs(ly - 0.045), np.abs(ly - (PW - 0.045)))
    nd = np.hypot(nx, ny)
    nail = 1 - ss(0.0035, 0.005, nd)
    col = mix(col, lin((0.46, 0.45, 0.44)), nail)
    col = mix(col, lin((0.20, 0.15, 0.11)), gap)
    h = -0.015 * gap + 0.0007 * (1 - ((ly - PW / 2) / (PW / 2)) ** 2) * (1 - gap) + 0.00011 * streak - 0.0003 * nail
    rough = mix(mix(0.64 + 0.05 * streak + 0.05 * lines, 0.42, nail), 0.92, gap)
    return col, h, rough, 0.0, 2.0


def L_metalpanel():
    U, V = coords(2.0)
    lpx = np.mod(U, 1.0) - 0.5
    lpy = np.mod(V, 2.0) - 1.0
    e = np.minimum(0.5 - np.abs(lpx), 1.0 - np.abs(lpy))
    inS = 1 - ss(0.0025, 0.0045, e)
    rib = np.exp(-((np.abs(lpy) - 0.333) / 0.022) ** 2) * ss(0.03, 0.09, e)
    ry = -0.9 + 0.2 * np.clip(np.floor((lpy + 1) / 0.2), 0, 9)
    d1 = np.hypot(np.abs(lpx) - 0.465, lpy - ry)
    rx = -0.4 + 0.2 * np.clip(np.floor((lpx + 0.5) / 0.2), 0, 4)
    d2 = np.hypot(lpx - rx, np.abs(lpy) - 0.965)
    rd = np.minimum(d1, d2)
    rv = 1 - ss(0.0055, 0.0075, rd)
    dome = np.sqrt(np.maximum(1 - (rd / 0.0065) ** 2, 0))
    streak, mott, wn = fbm(20, 2, seed=3) * 2 - 1, fbm(4, seed=5) * 2 - 1, fbm(40, seed=7)
    edgeP = 1 - ss(0.004, 0.03, e)
    wear = ss(0.7, 0.78, wn + 0.3 * edgeP * (1 - inS)) * (1 - inS)
    col = 0.81 * (1 + 0.035 * streak + 0.025 * mott) * (1 - 0.08 * edgeP)
    col = mix(col, 0.93, wear * 0.7)
    col = mix(col, 0.36, inS)
    h = -0.006 * inS + 0.0022 * rib + rv * 0.0025 * dome
    rough = mix(mix(0.36 + 0.04 * streak, 0.42, wear), 0.7, inS)
    return col, h, rough, 0.3, 2.0


def L_corrugated(container_wall=False, color=None):
    """Container ribs every 0.3 m along u. container_wall=True: v spans the face height 0..1 (2.5 m), adding
    levelMaterial's rust streaks from the top rail and dirt toward the bottom (own colours mixed in)."""
    U, V = coords(2.4)
    x = np.mod(U + 0.15, 0.3) - 0.15
    a = np.abs(x)
    t = np.clip((a - 0.042) / 0.066, 0, 1)
    prof = t * 0.35 + (t * t * (3 - 2 * t)) * 0.65
    streak, mott, wn = fbm(16, 2, seed=9) * 2 - 1, fbm(5, seed=11) * 2 - 1, fbm(8, 40, seed=13)
    crestEdge = np.exp(-((a - 0.045) / 0.007) ** 2)
    wear = crestEdge * ss(0.52, 0.62, wn)
    col = 0.81 * (1 + 0.03 * streak + 0.025 * mott) * (1 - 0.07 * ss(0.1, 0.15, a))
    col = mix(col, 0.95, wear * 0.55)
    h = -0.03 * prof
    rough = mix(0.5 + 0.05 * streak, 0.45, wear)
    if not container_wall:
        return col, h, rough, 0.25, 2.4
    fy = V / 2.4                                         # 0 bottom … 1 top of the face
    rgb = hex_lin(color)[None, None, :] * gray3(col) * 1.25
    st = vnoise(13, 4, seed=15)
    fromTop = ss(0.25, 1.0, fy)
    rust = ss(0.6, 0.92, st) * (0.35 + 0.65 * fromTop)
    edgeTop = 1 - ss(0.0, 0.05, 1 - fy)
    rust = np.maximum(rust, edgeTop * ss(0.45, 0.8, vnoise(7, 3, seed=17)) * 0.8)
    rustc = lin((0.42, 0.2, 0.1))[None, None, :] * (0.8 + 0.4 * vnoise(26, 26, seed=19))[..., None]
    rgb = mix(rgb, rustc, rust * 0.42)
    rgb = rgb * (0.84 + 0.16 * ss(0.0, 0.28, fy))[..., None]
    rough = mix(rough, 0.85, rust)
    return rgb, h, rough, 0.25, 2.4


# ---- own-colour extras (levelMaterial per-pattern overlays) ----
def L_coping():
    U, V = coords(1.0)
    k = 0.95 + 0.07 * vnoise(9, seed=51) + 0.03 * vnoise(41, seed=53)
    col = np.array([0.9, 0.885, 0.845], np.float32)          # shader value, already linear
    rgb = col[None, None, :] * k[..., None]
    return rgb, 0.0002 * vnoise(41, seed=55), np.full((N, N), 0.72, np.float32), 0.0, 1.0


def L_chevron():
    U, V = coords(0.625)
    q = np.mod((U + V) * 1.6, 1.0)
    band = ss(0.49, 0.51, q) * (1 - ss(0.99, 1.0, q))
    yel, blk = np.array([0.95, 0.76, 0.1], np.float32), np.array([0.12, 0.12, 0.12], np.float32)
    rgb = mix(np.broadcast_to(yel, (N, N, 3)).copy(), np.broadcast_to(blk, (N, N, 3)), band)
    rgb *= (0.95 + 0.08 * vnoise(20, seed=61))[..., None]
    return rgb, np.zeros((N, N), np.float32), np.full((N, N), 0.55, np.float32), 0.0, 0.625


def L_grass():
    U, V = coords(1.0)
    g = 0.8 + 0.35 * fbm(6, seed=71)
    blades = vnoise(120, seed=73)
    rgb = np.array([0.32, 0.55, 0.22], np.float32)[None, None, :] * (g * (0.85 + 0.3 * blades))[..., None]
    return rgb, 0.004 * blades, np.full((N, N), 0.95, np.float32), 0.0, 1.0


def L_paint():
    U, V = coords(1.0)
    wear = 0.9 + 0.1 * ss(0.2, 0.5, vnoise(3, seed=81))
    rgb = np.array([0.97, 0.96, 0.92], np.float32)[None, None, :] * wear[..., None]
    return rgb, np.zeros((N, N), np.float32), np.full((N, N), 0.6, np.float32), 0.0, 1.0


def L_hazardedge():
    U, V = coords(1.0)
    rgb = np.array([0.93, 0.72, 0.12], np.float32)[None, None, :] * (0.93 + 0.1 * fbm(8, seed=91))[..., None]
    return rgb, np.zeros((N, N), np.float32), np.full((N, N), 0.6, np.float32), 0.0, 1.0


LAYERS = dict(concrete=L_concrete, pavers=L_pavers, tiles=L_tiles, rubber=L_rubber_ramp, boardwalk=L_boardwalk,
              metalpanel=L_metalpanel, corrugated=L_corrugated, coping=L_coping, chevron=L_chevron, grass=L_grass,
              paint=L_paint, hazardedge=L_hazardedge)
SCALE = dict(concrete=4.0, pavers=4.0, tiles=2.0, rubber=1.92, boardwalk=2.0, metalpanel=2.0, corrugated=2.4,
             container=2.4, coping=1.0, chevron=0.625, grass=1.0, paint=1.0, hazardedge=1.0)
OWN_COLOUR = {"boardwalk", "coping", "chevron", "grass", "paint", "hazardedge"}

# INKWAVE PATTERN id (maps.js) → texlib layer (levelMaterial.js `map`), with the vertical-face remap for ramps
PATTERN_LAYER = dict(plain='concrete', deck='pavers', tiles='tiles', concrete='concrete', hazard='rubber',
                     container='corrugated', wood='boardwalk', metal='metalpanel', spawn='tiles', planter='concrete')
ON_WALL = dict(hazard='concrete')
COPING = {'plain', 'tiles', 'concrete'}           # stone coping on exposed tops (levelMaterial pid 0/2/3)


def to_srgb(c):
    c = np.clip(c, 0, 1)
    return np.where(c <= 0.0031308, c * 12.92, 1.055 * np.power(c, 1 / 2.4) - 0.055)


def normal_from_height(h, scale, strength=1.0):
    px = scale / N
    dx = (np.roll(h, -1, axis=1) - np.roll(h, 1, axis=1)) / (2 * px)
    dy = (np.roll(h, -1, axis=0) - np.roll(h, 1, axis=0)) / (2 * px)
    n = np.stack([-dx * strength, -dy * strength, np.ones_like(h)], axis=2)
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    return n * 0.5 + 0.5


_cache = {}


def texture_set(layer, color=None, foot=False):
    """(key, maps, scale, metal) for one texlib layer, tinted by `color`. maps = albedo (sRGB), normal (OpenGL),
    rough, and metal when the layer is metallic. foot=True bakes levelMaterial's contact darkening at the foot of
    walls that stand on something (x0.55 at the floor → x1 by 0.85 m) into the tile; it is used on a wall's bottom row
    of UV cells only, whose v = 0 is the face's bottom edge."""
    key = layer if (layer in OWN_COLOUR or color is None) else f"{layer}_{color.lstrip('#')}"
    key += "_foot" if foot else ""
    if key in _cache:
        return _cache[key]
    if layer == 'container':
        alb, h, rough, metal, scale = L_corrugated(True, color)
    else:
        alb, h, rough, metal, scale = LAYERS[layer]()
    if alb.ndim == 2:                          # tinted detail layer
        alb = hex_lin(color)[None, None, :] * gray3(alb) * 1.25
    if foot:
        U, V = coords(scale)
        alb = alb * (0.55 + 0.45 * ss(0.0, 0.85, V))[..., None]
    maps = dict(albedo=to_srgb(alb), normal=normal_from_height(h.astype(np.float32), scale, 1.4),
                rough=np.clip(rough, 0.02, 1.0))
    if metal > 0:
        maps["metal"] = np.full((N, N), metal, np.float32)
    _cache[key] = (key, maps, scale, metal)
    return _cache[key]
