"""Ellipse ink rings for the Matching Bar's effects (lhp-matchbar, 2026-11-02).

The preview (preview/hud.js renderFx) draws each ring as an SVG ellipse rx = r * s, ry = 0.42 * rx (banner section),
stroke = width * (0.4 + 0.6 * alpha). Roblox has no ellipse, so each ring is a white picture (tinted at runtime) whose
centre line is the ellipse; the stroke is baked at the brightest moment (alpha 0.9 -> 0.94 * width). The binder sizes
the ImageLabel to Ext * rx (Ext = picture size / the baked rx), so the centre line lands on rx, ry = 0.42 rx.
Writes art/ring_<kind>.png and prints the Ext table for MatchingBar.Rings.
"""
import os
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "art")
RY = 0.42
SS = 4  # supersampling
KINDS = {  # kind: (r design px, stroke width design px) from hud.js
    "land": (320, 10),
    "found": (330, 16),
    "cancel": (96, 10),
}
for kind, (r, width) in KINDS.items():
    c = width / r * 0.94  # stroke / rx at the ring's brightest moment
    rx = int(506 / (1 + c / 2))  # keeps the picture <= 1020 px wide
    w = c * rx
    W = int(round(2 * (rx + w / 2 + 4)))
    H = int(round(2 * (RY * rx + w / 2 + 4)))
    big = Image.new("L", (W * SS, H * SS), 0)
    d = ImageDraw.Draw(big)
    cx, cy = W * SS / 2, H * SS / 2
    ox, oy = (rx + w / 2) * SS, (RY * rx + w / 2) * SS
    ix, iy = (rx - w / 2) * SS, (RY * rx - w / 2) * SS
    d.ellipse([cx - ox, cy - oy, cx + ox, cy + oy], fill=255)
    d.ellipse([cx - ix, cy - iy, cx + ix, cy + iy], fill=0)
    alpha = big.resize((W, H), Image.LANCZOS)
    img = Image.new("RGBA", (W, H), (255, 255, 255, 0))
    img.putalpha(alpha)
    path = os.path.join(OUT, "ring_%s.png" % kind)
    img.save(path)
    print("%-6s %4d x %3d  rx %d  stroke %.1f px  Ext = { %.5f, %.5f }  -> %s" % (kind, W, H, rx, w, W / rx, H / rx, os.path.relpath(path, HERE + "/..")))
