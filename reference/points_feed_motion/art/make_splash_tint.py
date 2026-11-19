#!/usr/bin/env python3
"""Make a tintable version of the points-feed slime splash (R1.png).

Reads the orange splash and writes, next to this script:
  splash_white.png  greyscale body + dark-grey outline; tint with ImageColor3 = ink
  splash_shine.png  white highlights only (RGB white, alpha = highlight strength); draw UNTINTED on top
  preview.png       check sheet: original vs white*ink + shine on three turf backgrounds

Model of the source art
  Every body pixel is a saturated orange/yellow (B channel ~8) blended toward white by
  the highlights:   orig = body * (1 - s) + 255 * s,   s = (B - 8) / 247.
  So s is exactly the alpha of a white layer drawn over the body. We split:
    shine alpha  = s (small dead zone removes noise)
    body colour  = (orig - 255 s) / (1 - s)      (un-mixed; unstable when s is large)
  The body's lightness (Rec.601 luma of the un-mixed colour) goes through a value curve:
    dark red outline -> ~0.30, inner contour lines -> ~0.66, deep orange core -> ~0.89-0.92,
    lit yellow body -> 1.0.  (A darker core, 0.80-0.86, was tried: it turned orange ink
    brown and lime olive.)
  Where s is large (real highlights) the un-mixed colour is noise, so the body value there
  is filled in from the surrounding body (nearest body pixel, then a short smoothing blur).

Fully transparent pixels get the nearest visible grey in splash_white.png and white in
splash_shine.png, so Roblox's bilinear scaling never bleeds a black seam.

Rerun:  python3 make_splash_tint.py
"""
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage

SRC = "/Users/liamsantos/Roblox Splatoon/reference/gameplay_polishing2_export/final/R1.png"
OUT = os.path.dirname(os.path.abspath(__file__))

# ---- tunables -------------------------------------------------------------------------
BODY_B = 8.0          # blue channel of an un-highlighted body pixel
SHINE_DEAD = 0.03     # whiteness below this is noise, not highlight
SHINE_GAIN = 1.0      # multiplier on highlight alpha
HL_FILL_LO = 0.22     # s above which the un-mixed body is blended toward the filled-in body ...
HL_FILL_HI = 0.50     # ... fully replaced by it from here
FILL_SIGMA = 2.0      # smoothing of the filled-in body under highlights (px)

# luma of the un-mixed body colour  ->  grey value of splash_white.png
VALUE_CURVE = [
    (0.0, 0.10),
    (69.0, 0.30),     # dark red outline (184,24,0)
    (105.0, 0.66),    # inner contour lines (232,56,8)
    (125.0, 0.89),    # deepest core (248,88,8)
    (140.0, 0.92),    # deep core (248,112,8)
    (156.0, 0.96),    # mid body (248,136,8)
    (172.0, 1.00),    # lit yellow body (248,168,8)
    (255.0, 1.00),
]

INKS = [
    ("orange", (255, 138, 20)),
    ("blue", (47, 111, 255)),
    ("lime", (180, 240, 0)),
    ("magenta", (224, 43, 213)),
]
BACKGROUNDS = [
    ("mid grey #7c8596", (0x7C, 0x85, 0x96)),
    ("orange turf #e8902a", (0xE8, 0x90, 0x2A)),
    ("blue turf #2f5fd0", (0x2F, 0x5F, 0xD0)),
]
PREVIEW_SCALE = 0.5

LUMA = np.array([0.299, 0.587, 0.114])


def smoothstep(lo, hi, x):
    t = np.clip((x - lo) / (hi - lo), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def build_layers(src):
    """src: HxWx4 uint8 RGBA -> (white RGBA uint8, shine RGBA uint8, info dict)."""
    rgb = src[..., :3].astype(np.float64)
    alpha = src[..., 3].astype(np.float64)
    visible = alpha > 0
    solid = alpha >= 250

    # 1. highlight strength = how far the pixel is blended toward white
    s = np.clip((rgb[..., 2] - BODY_B) / (255.0 - BODY_B), 0.0, 1.0)
    s = np.where(visible, s, 0.0)

    # 2. un-mix the highlight to recover the body colour, then its grey value
    den = np.maximum(1.0 - s, 0.05)[..., None]
    body = np.clip((rgb - 255.0 * s[..., None]) / den, 0.0, 255.0)
    xs, ys = zip(*VALUE_CURVE)
    v_unmix = np.interp(body @ LUMA, xs, ys)

    # 3. under real highlights, take the body value from the surrounding body instead
    good = solid & (s < HL_FILL_LO) & (v_unmix >= 0.6)        # clean body pixels (not outline)
    _, (iy, ix) = ndimage.distance_transform_edt(~good, return_indices=True)
    v_near = v_unmix[iy, ix]
    region = (good | (solid & (s >= HL_FILL_LO))).astype(np.float64)
    num = ndimage.gaussian_filter(v_near * region, FILL_SIGMA)
    dnm = ndimage.gaussian_filter(region, FILL_SIGMA)
    v_fill = np.where(dnm > 1e-3, num / np.maximum(dnm, 1e-3), v_near)
    w = smoothstep(HL_FILL_LO, HL_FILL_HI, s)
    v = v_unmix * (1.0 - w) + v_fill * w

    # 4. transparent pixels: nearest visible grey (no black seams)
    _, (vy, vx) = ndimage.distance_transform_edt(~visible, return_indices=True)
    v = np.where(visible, v, v[vy, vx])

    grey = np.clip(np.round(v * 255.0), 0, 255).astype(np.uint8)
    white = np.dstack([grey, grey, grey, src[..., 3]])

    # 5. shine layer: RGB white everywhere, alpha = highlight strength
    sh = np.clip((s - SHINE_DEAD) / (1.0 - SHINE_DEAD), 0.0, 1.0) * SHINE_GAIN
    sh_a = np.clip(np.round(np.clip(sh, 0, 1) * alpha), 0, 255).astype(np.uint8)
    full = np.full(grey.shape, 255, np.uint8)
    shine = np.dstack([full, full, full, sh_a])

    info = {"s": s, "v": v, "solid": solid, "visible": visible}
    return white, shine, info


def composite(white, shine, ink):
    """Roblox-style: tinted = white.rgb * ink (alpha = white.a); shine alpha-blended over it.
    Returns straight-alpha float RGBA (0..1)."""
    w = white.astype(np.float64) / 255.0
    sh = shine.astype(np.float64) / 255.0
    ink = np.array(ink, np.float64) / 255.0
    base_rgb = w[..., :3] * ink
    base_a = w[..., 3]
    sa = sh[..., 3]
    out_a = sa + base_a * (1 - sa)
    prem = sh[..., :3] * sa[..., None] + base_rgb * (base_a * (1 - sa))[..., None]
    out_rgb = np.where(out_a[..., None] > 0, prem / np.maximum(out_a, 1e-6)[..., None], 0)
    return np.dstack([out_rgb, out_a])


def over_bg(rgba_f, bg):
    bg = np.array(bg, np.float64) / 255.0
    a = rgba_f[..., 3:4]
    return np.clip(rgba_f[..., :3] * a + bg * (1 - a), 0, 1)


def load_font(size):
    for path in ("/System/Library/Fonts/Supplemental/Arial Bold.ttf",
                 "/System/Library/Fonts/Helvetica.ttc"):
        try:
            return ImageFont.truetype(path, size)
        except OSError:
            pass
    return ImageFont.load_default(size=size)


def make_preview(src, white, shine, path):
    h, w = src.shape[:2]
    cw, ch = int(round(w * PREVIEW_SCALE)), int(round(h * PREVIEW_SCALE))
    pad, head, side = 14, 34, 150
    cols = [("ORIGINAL R1", None)] + [(f"{n} {c}", c) for n, c in INKS]
    sheet = Image.new("RGB", (side + len(cols) * (cw + pad) + pad,
                              head + len(BACKGROUNDS) * (ch + pad) + pad), (24, 26, 32))
    d = ImageDraw.Draw(sheet)
    f, fs = load_font(16), load_font(13)
    src_f = src.astype(np.float64) / 255.0
    layers = {c: composite(white, shine, c) for _, c in cols if c is not None}
    for ci, (label, _) in enumerate(cols):
        d.text((side + pad + ci * (cw + pad), 10), label, fill=(235, 235, 235), font=f)
    for ri, (bname, bg) in enumerate(BACKGROUNDS):
        y = head + ri * (ch + pad)
        d.text((10, y + ch // 2 - 8), bname, fill=(235, 235, 235), font=fs)
        for ci, (_, ink) in enumerate(cols):
            rgba = src_f if ink is None else layers[ink]
            cell = (over_bg(rgba, bg) * 255 + 0.5).astype(np.uint8)
            cell = Image.fromarray(cell).resize((cw, ch), Image.LANCZOS)
            sheet.paste(cell, (side + pad + ci * (cw + pad), y))
    sheet.save(path)


def measure(src, white, shine, info):
    """Tint with the original's average body colour; mean |RGB diff| vs the original."""
    rgb = src[..., :3].astype(np.float64)
    body_mask = info["solid"] & (info["s"] < 0.1) & (rgb[..., 0] >= 240)
    avg = rgb[body_mask].mean(0)
    comp = composite(white, shine, tuple(avg))
    a = src[..., 3].astype(np.float64) / 255.0
    vis = a > 0
    diff = np.abs(comp[..., :3] * 255.0 - rgb)          # straight-alpha colour difference
    mean_vis = diff[vis].mean()
    mean_w = (diff.mean(-1) * a).sum() / a.sum()          # alpha-weighted
    per_ch = diff[vis].mean(0)
    solid = info["solid"]
    mean_solid = diff[solid].mean()
    return {"avg_body": avg, "mean_vis": mean_vis, "mean_alpha_weighted": mean_w,
            "per_channel": per_ch, "mean_solid": mean_solid,
            "alpha_equal": bool(np.array_equal(white[..., 3], src[..., 3]))}


def main():
    src = np.asarray(Image.open(SRC).convert("RGBA"))
    white, shine, info = build_layers(src)
    Image.fromarray(white).save(os.path.join(OUT, "splash_white.png"))
    Image.fromarray(shine).save(os.path.join(OUT, "splash_shine.png"))
    make_preview(src, white, shine, os.path.join(OUT, "preview.png"))
    m = measure(src, white, shine, info)

    v, s, solid = info["v"], info["s"], info["solid"]
    hl = solid & (s >= 0.5)
    print(f"size {src.shape[1]}x{src.shape[0]}")
    print("avg body colour  (%.1f, %.1f, %.1f)" % tuple(m["avg_body"]))
    print("mean |RGB diff| over visible px: %.2f  (alpha-weighted %.2f, opaque px %.2f)"
          % (m["mean_vis"], m["mean_alpha_weighted"], m["mean_solid"]))
    print("per channel R/G/B: %.2f / %.2f / %.2f" % tuple(m["per_channel"]))
    print("white alpha == source alpha:", m["alpha_equal"])
    print("grey under highlights (s>=0.5): min %.3f mean %.3f" % (v[hl].min(), v[hl].mean()))
    print("grey of opaque body pct 5/25/50/75/95:",
          np.percentile(v[solid & (v > 0.5)], [5, 25, 50, 75, 95]).round(3))
    a0 = src[..., 3] == 0
    print("alpha-0 px: white min grey %d, shine RGB all white %s"
          % (white[a0][:, :3].min(), bool((shine[a0][:, :3] == 255).all())))


if __name__ == "__main__":
    main()
