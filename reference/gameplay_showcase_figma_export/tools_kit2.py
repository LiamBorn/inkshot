"""Finishes the Kit: boosts the faint texture overlays (alpha x4, shown at ImageTransparency 0.75) so the binder can flash them
brighter; builds the held Common shade (TexHdShade) from the square one (x1.096, turned 5.85 deg CCW, like the Figma's held
Texture) clipped by the held card's Main; compares the card shapes with the 2026-11-07 pictures. Run from the export folder."""
import numpy as np, json
from PIL import Image
OLD = "../weapons_frame_settings_figma_export"
BOOST = 4
def boost(name, out):
    a = np.array(Image.open(f"kit_cut/{name}.png").convert("RGBA")).astype(float)
    a[..., 3] = np.clip(a[..., 3] * BOOST, 0, 255)
    Image.fromarray(a.astype(np.uint8)).save(f"kit_cut/{out}.png")
    return a
boost("TexSq", "TexSqB"); boost("TexHd", "TexHdB")
sq = boost("TexSqShade", "TexSqShadeB")
# held shade: on a 348 x 348 canvas (116 px box at 3x), the card's centre at the canvas centre
im = Image.fromarray(sq.astype(np.uint8))
s = 1.096
w = round(318 * s)
big = im.resize((w, w), Image.LANCZOS)
canvas = Image.new("RGBA", (w + 200, w + 200), (0, 0, 0, 0))
canvas.paste(big, (100, 100))
rot = canvas.rotate(5.85, resample=Image.BICUBIC)   # PIL: CCW
c = rot.size[0] // 2
crop = rot.crop((c - 174, c - 174, c + 174, c + 174))
main = Image.open(f"{OLD}/kit_final/K3.png").convert("RGBA")
print("old held Main", main.size)
# fit the held Main (114 box at its own scale) into the 116 canvas
s3 = 3 * 114 / 114
mw = round(114 * 3)
m = main.resize((mw, mw), Image.LANCZOS)
mask = Image.new("L", (348, 348), 0)
mask.paste(m.getchannel("A"), (3, 3))
out = np.array(crop).astype(float)
out[..., 3] = out[..., 3] * (np.array(mask).astype(float) / 255)
Image.fromarray(out.astype(np.uint8)).save("kit_cut/TexHdShadeB.png")
def diff(a, b):
    A = Image.open(a).convert("RGBA"); B = Image.open(b).convert("RGBA")
    if A.size != B.size: B = B.resize(A.size, Image.LANCZOS)
    return round(float(np.abs(np.array(A).astype(float) - np.array(B).astype(float)).mean()), 2), A.size
