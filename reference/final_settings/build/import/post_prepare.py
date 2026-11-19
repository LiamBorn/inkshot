"""Run after prepare.py (FinalSettings · Build import). Edits final/*.png and pieces.json in place.

1. Merge render-noise twins across the four tabs (same shape from different Figma pages; premultiplied mean diff
   < 0.5 of 255): every tab's Glow uses R20, Inactive uses R21, Arrow uses R23 (prepare.py only merges loosely
   within one parent name, and TabGeneral / TabAudio / ... differ).
2. Make recolourable pictures white so their plan tint (ImageColor3) gives the Figma colour back:
   - one-colour pictures exported in colour (blurred glows, the voter splat, which Figma uses as an alpha mask):
     RGB = 255, alpha kept;
   - one grey + a black drop shadow (Tab*.Inactive #1A1A1A, Reset.Art #262626): RGB scaled by 255 / grey, so the
     grey becomes white and the shadow stays black; tinting back with the grey is exact.
   Every edit checks the picture really is that colour first."""
import json
import numpy as np
from PIL import Image

pieces = json.load(open("pieces.json"))
owner = pieces["owner"]

TWINS = {"R24": "R20", "R28": "R20", "R32": "R20", "R25": "R21", "R29": "R21", "R33": "R21", "R27": "R23", "R31": "R23", "R35": "R23"}
for k, to in TWINS.items():
    assert owner[k] == k, (k, owner[k])
    a = np.asarray(Image.open("final/%s.png" % k).convert("RGBA"), dtype=np.float64) / 255
    b = np.asarray(Image.open("final/%s.png" % to).convert("RGBA"), dtype=np.float64) / 255
    assert a.shape == b.shape, (k, to)
    pa = np.dstack([a[..., :3] * a[..., 3:], a[..., 3:]])
    pb = np.dstack([b[..., :3] * b[..., 3:], b[..., 3:]])
    d = np.abs(pa - pb).mean() * 255
    assert d < 0.5, (k, to, d)
    owner[k] = to
    pieces["pieces"][k]["file"] = to + ".png"
    print("merged %s -> %s (premultiplied mean diff %.3f)" % (k, to, d))
import os
for k in TWINS:
    os.remove("final/%s.png" % k)


def load(key):
    return np.asarray(Image.open("final/%s.png" % key).convert("RGBA"), dtype=np.float64)


def save(key, arr):
    Image.fromarray(np.clip(np.round(arr), 0, 255).astype(np.uint8)).save("final/%s.png" % key)


def whiten_flat(key, rgb, tol=6):
    """One colour (rgb) everywhere it shows -> white. Low-alpha pixels of a blur carry 8-bit rounding noise, so the
    check weights each pixel's colour error by its alpha (what it adds to the screen)."""
    a = load(key)
    dev = (np.abs(a[..., :3] - np.array(rgb)).max(axis=2) * a[..., 3] / 255).max()
    assert dev <= tol, (key, "not one colour", dev)
    a[..., :3] = 255
    save(key, a)
    print("whitened %s (was %s, max alpha-weighted deviation %.1f)" % (key, rgb, dev))


def whiten_grey(key, grey, tol=3):
    """One grey + black shadow -> white + black: RGB * 255 / grey."""
    a = load(key)
    w = a[..., 3:] / 255                                   # alpha weight (low-alpha pixels carry rounding noise)
    rgb = a[..., :3]
    assert (np.abs(rgb - rgb.mean(axis=2, keepdims=True)) * w).max() <= tol, (key, "not grey")
    assert ((rgb.max(axis=2, keepdims=True) - grey).clip(0) * w).max() <= tol, (key, "lighter than", grey)
    a[..., :3] = np.minimum(255, a[..., :3] * 255.0 / grey)
    save(key, a)
    print("whitened %s (grey %d + black shadow; brightest was %d)" % (key, grey, rgb.max()))


GREEN = (73, 243, 101)
for key in ("R8", "R10", "R16", "R20"):     # ToggleRow / OptionSelected / Save / Tab glows
    whiten_flat(key, GREEN)
a = load("R3")                              # the voter splat: Figma uses its alpha only
print("R3 splat: mean RGB over alpha>25 =", a[..., :3][a[..., 3] > 25].mean(axis=0).round(1))
a[..., :3] = 255
save("R3", a)
print("whitened R3 (the voter splat, alpha kept)")
whiten_grey("R21", 26)                      # Tab*.Inactive #1A1A1A
whiten_grey("R14", 38)                      # Reset.Art #262626

json.dump(pieces, open("pieces.json", "w"), indent=1)
files = sorted({v for v in owner.values()}, key=lambda k: int(k[1:]))
print(len(owner), "pictures ->", len(files), "uploads:", " ".join(files))
