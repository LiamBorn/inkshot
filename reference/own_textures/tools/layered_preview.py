# How a surface hit stacks the splat: two copies (SplatFlat + SplatFace), each at a random rotation, tinted by the ink
# at the emitters' Brightness (4 x the paint tint ~ grey x 1.8 here), over a mid-grey wall. Frames 3, 4, 6.
import sys, os
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import pyenv  # noqa
import numpy as np
from PIL import Image, ImageDraw
files = sys.argv[2:]
out = sys.argv[1]
INK = np.array([24, 212, 140]) / 255.0
CELL = 256
def frame(path, k):
    im = Image.open(path).convert("RGBA")
    W = im.size[0] // 4
    r, c = divmod(k - 1, 4)
    return im.crop((c * W, r * W, (c + 1) * W, (r + 1) * W)).resize((CELL, CELL), Image.LANCZOS)
rng = np.random.default_rng(7)
angles = [(rng.uniform(0, 360), rng.uniform(0, 360)) for _ in range(3)]
sheet = Image.new("RGB", (CELL * 3 * 1 + 40, (CELL + 24) * len(files) + 10), (30, 30, 34))
d = ImageDraw.Draw(sheet)
for fi, f in enumerate(files):
    y = 10 + fi * (CELL + 24)
    d.text((10, y), os.path.basename(f), fill=(230, 230, 230))
    for ci, k in enumerate((3, 4, 6)):
        bg = np.full((CELL, CELL, 3), 0.62)
        for ang in angles[ci]:
            fr = np.asarray(frame(f, k).rotate(ang, resample=Image.BICUBIC)).astype(np.float64) / 255.0
            g = fr[..., :3].mean(-1, keepdims=True)
            a = fr[..., 3:4]
            col = np.clip(INK * g * 1.8, 0, 1)
            bg = col * a + bg * (1 - a)
        sheet.paste(Image.fromarray((bg * 255).astype(np.uint8)), (10 + ci * (CELL + 10), y + 16))
sheet.save(out)
print(out, sheet.size)
