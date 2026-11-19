"""Paint the 2026-10-12 lobby HUD out of reference/lobby_hud_live/live_lobby.jpg -> preview/art/bg_lobby_clean.jpg.

  python3 reference/lobby_hud_new/tools/clean_bg.py [src] [out] [debug.jpg]

- Masks: hand-placed shapes over the old HUD (gear, bundle chest, Players list, currency pills, SPAWN + F keycap,
  hotbar). The new HUD covers most of them again; what stays visible must look like floor and sky.
- Floor / sky: a harmonic (Laplace) fill. The yellow floor ring next to a hole is kept out of the fill's boundary, so
  no yellow bleeds into the floor.
- The ring: its lower arc is measured column by column (centre line f(x) from the bright core pixels below y 700) and
  interpolated across the holes. A masked pixel at offset o = y - f(x) copies the colour at the same offset from the
  nearest unmasked columns on both sides, blended by distance (no step at either edge of a hole).
"""
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

SRC = sys.argv[1] if len(sys.argv) > 1 else 'reference/lobby_hud_live/live_lobby.jpg'
OUT = sys.argv[2] if len(sys.argv) > 2 else 'reference/lobby_hud_new/preview/art/bg_lobby_clean.jpg'
DBG = sys.argv[3] if len(sys.argv) > 3 else None

im = Image.open(SRC).convert('RGB')
if im.size != (1920, 1080):
    im = im.resize((1920, 1080), Image.LANCZOS)
img = np.asarray(im).astype(np.float64)
H, W = img.shape[:2]
R, G, B = img[..., 0], img[..., 1], img[..., 2]

mask_im = Image.new('L', (W, H), 0)
d = ImageDraw.Draw(mask_im)
# top right: gear + K, the bundle chest + NEW!, Players list
d.rounded_rectangle((1372, 66, 1484, 202), 20, fill=255)
d.rounded_rectangle((1366, 212, 1490, 334), 20, fill=255)
d.rounded_rectangle((1502, 70, 1884, 168), 14, fill=255)
# bottom left currency pills (+ buttons, drop shadows)
d.rounded_rectangle((24, 915, 372, 987), 26, fill=255)
d.rounded_rectangle((24, 992, 372, 1068), 26, fill=255)
# SPAWN jelly, its bubbles and the F keycap
d.rounded_rectangle((770, 748, 1148, 924), 18, fill=255)
d.rounded_rectangle((1040, 740, 1112, 815), 16, fill=255)
# hotbar: plate + jelly buttons + the Shop badge
d.rounded_rectangle((500, 960, 1422, 1068), 16, fill=255)
d.rounded_rectangle((528, 928, 1398, 1068), 30, fill=255)
d.ellipse((978, 914, 1022, 958), fill=255)
mask = np.asarray(mask_im.filter(ImageFilter.MaxFilter(3))) > 127

dil = lambda m, k: np.asarray(Image.fromarray(m.astype(np.uint8) * 255).filter(ImageFilter.MaxFilter(k))) > 127


def harmonic(img, unknown, iters=900):
    """Laplace fill of the unknown pixels: red-black SOR (omega 1.9) on each hole's bounding box, coarse to fine."""
    out = img.copy()
    lab = Image.fromarray(unknown.astype(np.uint8) * 255).filter(ImageFilter.MaxFilter(9))
    boxes = []
    seen = np.zeros_like(unknown)
    ys, xs = np.nonzero(unknown)
    # split into vertical bands of rows/cols that touch (cheap: top-right block vs the rest)
    for sel in (ys < 500, ys >= 500):
        if sel.any():
            y0, y1 = max(ys[sel].min() - 4, 0), min(ys[sel].max() + 5, H)
            x0, x1 = max(xs[sel].min() - 4, 0), min(xs[sel].max() + 5, W)
            boxes.append((y0, y1, x0, x1))
    for (y0, y1, x0, x1) in boxes:
        sub = img[y0:y1, x0:x1].copy()
        um = unknown[y0:y1, x0:x1]
        h, w = um.shape
        # coarse start: a blurred average of the known pixels
        guess = sub.copy()
        for c in range(3):
            guess[..., c][um] = sub[..., c][~um].mean()
        for scale in (8, 4, 2, 1):
            hh, ww = max(h // scale, 2), max(w // scale, 2)
            o = np.asarray(Image.fromarray(np.uint8(np.clip(guess, 0, 255))).resize((ww, hh), Image.BILINEAR)).astype(np.float64)
            m = np.asarray(Image.fromarray(um.astype(np.uint8) * 255).resize((ww, hh), Image.BILINEAR)) > 1
            kn = np.asarray(Image.fromarray(np.uint8(np.clip(sub, 0, 255))).resize((ww, hh), Image.BILINEAR)).astype(np.float64)
            o[~m] = kn[~m]
            yy, xx = np.mgrid[0:hh, 0:ww]
            red = ((yy + xx) % 2 == 0) & m
            blk = ((yy + xx) % 2 == 1) & m
            n_it = iters if scale == 1 else 400
            for _ in range(n_it):
                for sel in (red, blk):
                    pd = np.pad(o, ((1, 1), (1, 1), (0, 0)), mode='edge')
                    avg = (pd[:-2, 1:-1] + pd[2:, 1:-1] + pd[1:-1, :-2] + pd[1:-1, 2:]) / 4
                    o[sel] = o[sel] + 1.9 * (avg[sel] - o[sel])
            up = np.asarray(Image.fromarray(np.uint8(np.clip(o, 0, 255))).resize((w, h), Image.BILINEAR)).astype(np.float64) if scale > 1 else o
            guess = np.where(um[..., None], up, sub)
        out[y0:y1, x0:x1][um] = guess[um]
    return out


# ---- the ring's lower arc: centre line per column ----
core = (R > 205) & (G > 205) & (B < 130) & ~dil(mask, 9)
core[:700] = False
fx = np.full(W, np.nan)
for x in range(W):
    yy = np.nonzero(core[:, x])[0]
    if 3 <= len(yy) and yy.max() - yy.min() <= 70:
        fx[x] = 0.5 * (yy.min() + yy.max())
xs = np.nonzero(np.isfinite(fx))[0]
# keep the arc that runs left-to-right along the bottom (drop the steep right side above y 760)
xs = xs[(xs < 790)]
f_known = fx[xs]
# light smoothing of the measured centre line, then interpolation across the holes
k = 9
sm = np.convolve(np.pad(f_known, k, mode='edge'), np.ones(2 * k + 1) / (2 * k + 1), mode='same')[k:-k]
cols = np.arange(W)
f = np.interp(cols, xs, sm, left=np.nan, right=np.nan)
print('ring centre line measured on', len(xs), 'columns; x', xs.min(), '..', xs.max())

BW = 46  # half height of the band (core + glow) in px
yy, xx = np.mgrid[0:H, 0:W]
fy = np.where(np.isfinite(f), f, -9999)[None, :].repeat(H, 0)
off = yy - fy
band = np.abs(off) < BW

# ---- floor fill ----
unknown = mask | (band & dil(mask, 41))
filled = harmonic(img, unknown)

# ---- ring rebuild inside the holes ----
ring = filled.copy()
offs = np.arange(-BW + 1, BW)
for o in offs:
    rows = np.round(f + o)
    ok = np.isfinite(rows) & (rows >= 0) & (rows < H)
    x_ok = cols[ok]
    r_ok = rows[ok].astype(int)
    known = ~mask[r_ok, x_ok]
    if not known.any():
        continue
    kx = x_ok[known]
    kc = img[r_ok[known], kx]
    hole = ~known
    hx = x_ok[hole]
    hr = r_ok[hole]
    if len(hx) == 0:
        continue
    pos = np.searchsorted(kx, hx)
    li = np.clip(pos - 1, 0, len(kx) - 1)
    ri = np.clip(pos, 0, len(kx) - 1)
    dl = np.abs(hx - kx[li]).astype(float); dr = np.abs(kx[ri] - hx).astype(float)
    left_ok = kx[li] < hx; right_ok = kx[ri] > hx
    dl = np.where(left_ok, np.maximum(dl, 1), np.inf); dr = np.where(right_ok, np.maximum(dr, 1), np.inf)
    wl = np.where(np.isfinite(dl), 1 / dl, 0); wr = np.where(np.isfinite(dr), 1 / dr, 0)
    tot = wl + wr
    good = tot > 0
    col = (kc[li] * wl[:, None] + kc[ri] * wr[:, None])[good] / tot[good][:, None]
    w = np.clip(1 - (abs(o) / BW) ** 2, 0, 1)
    ring[hr[good], hx[good]] = w * col + (1 - w) * filled[hr[good], hx[good]]

# ---- under SPAWN the lower arc is hidden: paint it as a stroke (core + glow) along the path the visible ends imply,
# from the arc's left end (x 780, y 893) to the corner (1095, 856) and up the steep right side to (1134, 735) ----
spawn_box = np.zeros((H, W), bool); spawn_box[738:927, 768:1150] = True
spawn_hole = mask & spawn_box
PATH = [(740, 902), (780, 893), (950, 873), (1095, 856), (1112, 818), (1124, 775), (1136, 728)]
def stroke(width, blur):
    c = Image.new('L', (W, H), 0)
    ImageDraw.Draw(c).line(PATH, fill=255, width=width, joint='curve')
    return np.asarray(c.filter(ImageFilter.GaussianBlur(blur))).astype(np.float64) / 255
core_a = stroke(30, 4.5)
glow_a = stroke(62, 13) * 0.55
a = np.clip(np.maximum(core_a, glow_a), 0, 1)[..., None]
core_col = np.array([252.0, 252.0, 58.0]); glow_col = np.array([222.0, 220.0, 46.0])
col = np.where(core_a[..., None] >= glow_a[..., None], core_col, glow_col)
# only clearly floor-coloured pixels (blue well above red) near the hole count as the fill's boundary: no ring glow,
# no grey legs, no dark outline left over from the old jelly
nonfloor = ~(B > R + 35)
spawn_floor = harmonic(img, mask | (dil(spawn_hole, 25) & (a[..., 0] > 0.04)) | (unknown & ~spawn_box)
                       | (dil(spawn_hole, 61) & nonfloor))
painted = spawn_floor * (1 - a) + col * a
ring[spawn_hole] = painted[spawn_hole]

out = img.copy()
out[mask] = ring[mask]
blur = np.asarray(Image.fromarray(np.uint8(np.clip(out, 0, 255))).filter(ImageFilter.GaussianBlur(1.0))).astype(np.float64)
out[mask] = blur[mask]
Image.fromarray(np.uint8(np.clip(out, 0, 255))).save(OUT, quality=93)
if DBG:
    dbg = Image.fromarray(np.uint8(np.clip(out, 0, 255)))
    dd = ImageDraw.Draw(dbg)
    pts = [(x, f[x]) for x in range(W) if np.isfinite(f[x])]
    dd.line(pts, fill=(255, 0, 0), width=2)
    dd.bitmap((0, 0), Image.fromarray((mask.astype(np.uint8) * 60)), fill=(0, 255, 255))
    dbg.save(DBG)
print('saved', OUT)
