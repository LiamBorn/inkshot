# Cut-outs from the match_end Studio captures (reference/match_end/captures): the backgrounds are plain vertical
# gradients, so each pixel's alpha comes from its distance to that row's background colour (column x=30).
import numpy as np
from PIL import Image
import os
HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "..", "..", "..", "match_end", "captures")
def cut(name, box, out, lo=10, hi=60):
    im = np.asarray(Image.open(os.path.join(SRC, name)).convert("RGB")).astype(float)
    bg = im[:, 30:31, :]                                   # the row colours
    x0, y0, x1, y1 = box
    c = im[y0:y1, x0:x1]; b = np.repeat(bg[y0:y1], x1 - x0, axis=1)
    d = np.sqrt(((c - b) ** 2).sum(axis=2))
    a = np.clip((d - lo) / (hi - lo), 0, 1)
    au = np.maximum(a, 1e-3)[..., None]
    fg = np.clip((c - b * (1 - au)) / au, 0, 255)          # un-mix the background out of the edge pixels
    rgba = np.dstack([fg, a * 255]).astype(np.uint8)
    Image.fromarray(rgba).save(os.path.join(HERE, "art", out))
    ys, xs = np.nonzero(a > 0.5); print(out, "content", xs.min() + x0, ys.min() + y0, xs.max() + x0, ys.max() + y0)
cut("1_mvp_banner.jpg", (660, 120, 1720, 520), "mvp_banner.png")
# line-up: the five columns (title, name, place, stat card), the LOBBY button
for k, (x0, x1) in enumerate([(262, 548), (545, 822), (826, 1098), (1102, 1378), (1380, 1660)]):
    cut("3_top5.jpg", (x0, 600, x1, 968 if k == 4 else 1075), f"lineup_{k}.png")
cut("3_top5.jpg", (1560, 955, 1900, 1060), "lobby.png")
cut("3_top5.jpg", (700, 50, 1220, 190), "xp_text.png")
