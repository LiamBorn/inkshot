# Old vs new art, side by side, tinted with two team inks the way the game draws them (flat ink x texture grey,
# alpha from the texture) on the dark map-like grey: per texture, its key frames.
#   python3 -I compare_sheet.py <out.png>
import sys, os
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import pyenv  # noqa
import numpy as np
from PIL import Image, ImageDraw

P = "/Users/liamsantos/Roblox Splatoon/reference/shot_vfx/pack"
A = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "art")
ROWS = [
    ("swirl ring (frames 1, 2, 4, 6, 9)", os.path.join(P, "meh32_125371106485273.png"), os.path.join(A, "ink_swirl.png"), 4, [1, 2, 4, 6, 9]),
    ("specks (frame 1 = what the game shows; 3, 5)", os.path.join(P, "specs_13332328212.png"), os.path.join(A, "ink_glint.png"), 4, [1, 3, 5]),
    ("teardrop", os.path.join(P, "drop_8271975883.png"), os.path.join(A, "ink_drop.png"), 1, [1]),
]
INKS = [(255, 138, 20), (47, 91, 255)]  # tangerine / cobalt (TeamConfig's default palette)
CELL = 150
BG = (40, 44, 52)


def frame(path, grid, k):
    im = Image.open(path).convert("RGBA")
    W, H = im.size
    r, c = divmod(k - 1, grid)
    fw, fh = W / grid, H / grid
    f = im.crop((round(c * fw), round(r * fh), round((c + 1) * fw), round((r + 1) * fh))).resize((CELL, CELL), Image.LANCZOS)
    return np.asarray(f).astype(np.float64) / 255.0


def tint(f, ink):
    g = f[..., :3].mean(-1, keepdims=True)
    a = f[..., 3:4]
    col = np.array(ink)[None, None, :] / 255.0 * g
    bg = np.array(BG)[None, None, :] / 255.0
    return ((col * a + bg * (1 - a)) * 255 + 0.5).astype(np.uint8)


cols = max(len(r[4]) for r in ROWS)
W = 20 + 2 * (cols * CELL + 30) + 10
H = 40 + sum(2 * CELL + 50 for _ in ROWS)
sheet = Image.new("RGB", (W, H), (24, 26, 30))
d = ImageDraw.Draw(sheet)
d.text((20, 10), "OLD (other creators' images)  vs  NEW (the game's own)  -  tinted like the game, inks tangerine / cobalt", fill=(230, 230, 230))
y = 40
for title, old, new, grid, frames in ROWS:
    d.text((20, y), title, fill=(200, 200, 200))
    y += 18
    for ii, ink in enumerate(INKS):
        x = 20
        for label, path in (("old", old), ("new", new)):
            for k in frames:
                sheet.paste(Image.fromarray(tint(frame(path, grid, k), ink)), (x, y + ii * CELL))
                x += CELL
            d.text((x - CELL * len(frames) + 4, y + ii * CELL + 4), label, fill=(255, 255, 255))
            x += 30
    y += 2 * CELL + 32
sheet.save(sys.argv[1])
print(sys.argv[1], sheet.size)
