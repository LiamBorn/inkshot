"""Cuts the Kit pictures (white / unrotated, for runtime tints) from dl/kit2.png and dl/kit3.png, makes the soft sparkle and the
held card's Common shade locally, and compares the card shapes with the 2026-11-07 kit. Run from the export folder."""
import numpy as np, sys, json, os
from PIL import Image
OLD = "../weapons_frame_settings_figma_export"
k2 = Image.open("dl/kit2.png").convert("RGBA"); k3 = Image.open("dl/kit3.png").convert("RGBA")
print("kit2", k2.size, "kit3", k3.size)
def cut(im, s, x, y, w, h): return im.crop((x * s, y * s, (x + w) * s, (y + h) * s))
out = "kit_cut"
rects2 = {"Panel": (1, 1, 521, 72), "SplatLeft": (532, 1, 288, 288), "SplatRight": (830, 1, 288, 288)}
rects3 = {"TexSq": (1, 1, 106, 106), "TexSqShade": (117, 1, 106, 106), "TexHd": (233, 1, 116, 116)}
sizes = {}
for k, r in rects2.items():
    c = cut(k2, 2, *r); c.save(f"{out}/{k}.png"); a = np.array(c)
    bb = c.getbbox(); sizes[k] = c.size; print(k, c.size, "alpha bbox", bb, "rgb mean where opaque", a[a[...,3] > 200][:, :3].mean(axis=0).round(1) if (a[...,3] > 200).any() else None)
for k, r in rects3.items():
    c = cut(k3, 3, *r); c.save(f"{out}/{k}.png"); a = np.array(c)
    print(k, c.size, "alpha bbox", c.getbbox(), "alpha max", a[...,3].max(), "rgb mean", a[a[...,3] > 8][:, :3].mean(axis=0).round(1))
# soft sparkle: a white gaussian dot
n = 64; y, x = np.mgrid[0:n, 0:n] - (n - 1) / 2; r2 = (x / (n * 0.21)) ** 2 + (y / (n * 0.26)) ** 2
alpha = np.exp(-r2 / 2); alpha = np.clip((alpha - 0.02) / 0.98, 0, 1)
rgba = np.zeros((n, n, 4), np.uint8); rgba[..., :3] = 255; rgba[..., 3] = (alpha * 255).astype(np.uint8)
Image.fromarray(rgba, "RGBA").save(f"{out}/Sparkle.png")
