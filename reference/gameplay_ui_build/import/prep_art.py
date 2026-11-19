"""Prepare the FinalV5 build's pictures (2026-11-18).
Generated: the health bar's outline + fill trapezoids (white silhouettes from the Figma vector paths, tinted in Roblox),
the round-end edge glow and the hit flash (white radial alpha, tinted), the crosshair ammo ring (white quarter ring).
Exported from Figma (x2 = 2x render, x1 = 1x): dots, slot frame, loaded / empty cards, bracket, F pill, speed lines, streaks."""
import json, math
from PIL import Image, ImageDraw, ImageFilter
import numpy as np
out = {}
def save(name, im, note, box=None):
    im.save(f"final/{name}.png"); out[name] = {"px": list(im.size), "note": note, "box": box}

def poly_white(pts, w, h, k, ss=4):
    W, H = int(round(w * k)), int(round(h * k))
    big = Image.new("L", (W * ss, H * ss), 0)
    ImageDraw.Draw(big).polygon([(x * k * ss, y * k * ss) for x, y in pts], fill=255)
    a = big.resize((W, H), Image.LANCZOS)
    im = Image.new("RGBA", (W, H), (255, 255, 255, 0)); im.putalpha(a); return im
K = 2.9
save("HealthOutline", poly_white([(0, 0), (349.44, 25.92), (349.44, 68.16), (0, 82.56)], 349.44, 82.56, K),
     "white trapezoid (tint #050505)", [25, 961.2, 349.44, 82.56])
save("HealthFill", poly_white([(0, 0), (337.92, 24.96), (337.92, 56.16), (0, 70.56)], 337.92, 70.56, K),
     "white trapezoid (tint green #21F997 / red #F83F54 / white #FFF2F2); crop with ImageRect", [30.8, 967.5, 337.92, 70.56])

def radial(W, H, fn):
    u = (np.arange(W) + 0.5) / W; v = (np.arange(H) + 0.5) / H
    U, V = np.meshgrid(u, v)
    a = np.clip(fn(U, V), 0, 1)
    im = np.zeros((H, W, 4), np.uint8); im[..., :3] = 255; im[..., 3] = (a * 255).round().astype(np.uint8)
    return Image.fromarray(im, "RGBA")
def glow(U, V):   # Figma Edge Glow: radial, stop 0.552 -> 0, 1.0 -> 0.6 at the corners (k = sqrt(1/2))
    r = np.sqrt((2 * (U - .5)) ** 2 + (2 * (V - .5)) ** 2) / math.sqrt(2)
    return np.interp(r, [0, 0.552, 1.0, 2.0], [0, 0, 0.6, 0.6])
save("RoundGlow", radial(1024, 576, glow), "white radial alpha 0 -> 0.6 (tint #1ED769), full screen", [0, 0, 1920, 1080])
def hit(U, V):    # plan E1: ellipse 72% x 70%, 0.52 -> 0, 0.78 -> 0.45, 1.0 -> 0.82
    r = np.sqrt(((U - .5) / 0.72) ** 2 + ((V - .5) / 0.70) ** 2)
    return np.interp(r, [0, 0.52, 0.78, 1.0, 3.0], [0, 0, 0.45, 0.82, 0.82])
save("HitFlash", radial(1024, 576, hit), "white radial alpha (tint #FF283C), full screen", [0, 0, 1920, 1080])

# the ammo ring: quarter ring centred on the box's top-left (= crosshair centre + (3, 1)), r 56.4..64.8, 90 degrees
k = 4; R0, R1 = 56.4, 64.8; S = int(math.ceil(R1 * k)); ss = 4
big = Image.new("L", (S * ss, S * ss), 0); d = ImageDraw.Draw(big)
d.pieslice([-R1 * k * ss, -R1 * k * ss, R1 * k * ss, R1 * k * ss], 0, 90, fill=255)
d.pieslice([-R0 * k * ss, -R0 * k * ss, R0 * k * ss, R0 * k * ss], 0, 90, fill=0)
ring = Image.new("RGBA", (S, S), (255, 255, 255, 0)); ring.putalpha(big.resize((S, S), Image.LANCZOS))
save("AmmoRing", ring, "white quarter ring r 56.4-64.8 (centre = the box's top-left); board box (963, 541, 64.8, 64.8)", [963, 541, 64.8, 64.8])

# Figma exports
for name, src, box, note in [
    ("HealthDots", "x2/health_dots.png", [28.8, 965.5, 342, 75], "green halftone over the fill (crop with ImageRect like the fill)"),
    ("SlotFrame", "x2/slot_frame.png", [1488, 855.4, 183, 180], "selected card's white frame + glow"),
    ("SlotCardLoaded", "x2/slot_card_loaded.png", [1519.9, 887.8, 120, 97], "selected card face (loaded)"),
    ("SlotCardEmpty", "x2/slot_card_empty.png", [1517, 884.4, 125, 100], "dark card (empty / reloading)"),
    ("Bracket", "x2/bracket.png", [1477, 885.2, 48, 132], "selection bracket + glow"),
    ("QuickPanel", "x2/quick_panel.png", [1719, 822, 154, 55], "the F pill: slanted panel + keycap (texts are live labels)"),
]:
    im = Image.open(src).convert("RGBA"); save(name, im, note, box)
for name, src, note in [("RoundSpeedLines", "x1/round_speedlines.png", "Kek speed lines (show at 10 %)"),
                        ("RoundStreaks", "x1/round_streaks.png", "10 light streaks (blur + glow)")]:
    im = Image.open(src).convert("RGBA").resize((1024, 576), Image.LANCZOS); save(name, im, note, [0, 0, 1920, 1080])
json.dump(out, open("art_local.json", "w"), indent=1)
for k2, v in out.items(): print(k2, v["px"], v["box"])
