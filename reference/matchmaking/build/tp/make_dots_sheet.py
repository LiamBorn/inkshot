"""The teleport screen's three gooey ink dots as a 24-frame flipbook (reference/matchmaking/notes/mm-teleport.md §3.1).

A port of drawDots() in reference/matchmaking/preview/teleport/src/screens.js, frame by frame:
  * dot i (left -> right) follows a size wave: radius 21 -> 34 px and a 6 px hop, b = sin^2(pi u),
    u = ((g - 0.2 i) mod 1.2) / 0.6 (one swell 0.6 s, 0.2 s apart, a 1.2 s cycle); frame k is g = k * 0.05 s
  * the discs (squashed 1 + 0.06 b / 1 - 0.05 b) are blurred (Gaussian sigma 9 px, the canvas blur(9px)) and cut
    at two thresholds: the dark outline band (#0A0712, alpha 48..76 of 255) and the lime fill (118..150)
  * per dot a white gloss ellipse and a darker underside, as the engine draws them
Rendered at 4x and box-filtered down, 340 x 120 design px a cell (the dots' centre at the cell's (170, 60)), 3 columns x
8 rows on one 1024 x 1024 sheet: frame k at (k % 3 * 340, k // 3 * 120). Transparent pixels carry the outline colour
so the edges never fringe. The glow under the dots is not in the sheet (a SoftGlow picture in the template).

  python3 make_dots_sheet.py <out.png> [<frames_dir>]
"""
import math
import os
import sys

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

SS = 4  # supersampling
CELL_W, CELL_H = 340, 120
COLS, ROWS, FRAMES = 3, 8, 24
SHEET = 1024
LIME = np.array([178, 240, 44], dtype=np.float64)
DARK = np.array([10, 7, 18], dtype=np.float64)
GAP, R0, GROW, HOP = 66, 21, 13, 6
CYCLE, BUMP, OFF, FRAME_DT = 1.2, 0.6, 0.2, 0.05


def bump(g: float, i: int) -> float:
    u = (((g - i * OFF) % CYCLE) + CYCLE) % CYCLE / BUMP
    return 0.0 if u >= 1 else math.sin(math.pi * u) ** 2


def smoothstep(e0: float, e1: float, v: np.ndarray) -> np.ndarray:
    u = np.clip((v - e0) / (e1 - e0), 0, 1)
    return u * u * (3 - 2 * u)


def ellipse_mask(w: int, h: int, cx: float, cy: float, rx: float, ry: float, rot: float = 0.0) -> np.ndarray:
    """1 inside the ellipse (pixel centres), 0 outside, at the supersampled size."""
    ys, xs = np.mgrid[0:h, 0:w].astype(np.float64)
    xs += 0.5
    ys += 0.5
    dx, dy = xs - cx, ys - cy
    if rot:
        c, s = math.cos(-rot), math.sin(-rot)
        dx, dy = dx * c - dy * s, dx * s + dy * c
    return ((dx / rx) ** 2 + (dy / ry) ** 2 <= 1.0).astype(np.float64)


def frame(k: int) -> Image.Image:
    g = k * FRAME_DT
    w, h = CELL_W * SS, CELL_H * SS
    cx0, cy0 = CELL_W / 2, CELL_H / 2  # the dots' centre (design 960, 548) in the cell
    dots = []
    field = np.zeros((h, w))
    for i in range(3):
        b = bump(g, i)
        r = R0 + GROW * b
        x = cx0 + (i - 1) * GAP
        y = cy0 - HOP * b
        dots.append((x, y, r, b))
        field = np.maximum(field, ellipse_mask(w, h, x * SS, (y + 2) * SS, r * (1 + 0.06 * b) * SS, r * (1 - 0.05 * b) * SS))
    v = gaussian_filter(field, sigma=9 * SS) * 255.0
    fill = smoothstep(118, 150, v)
    line = smoothstep(48, 76, v)
    alpha = np.maximum(line, fill)
    alpha[v < 40] = 0
    rgb = DARK[None, None, :] * (1 - fill[..., None]) + LIME[None, None, :] * fill[..., None]
    # the gloss (white, 0.85 x 0.9) and a darker underside (rgba(20, 60, 0) at 0.25), drawn over the goo (source-over)
    for (x, y, r, b) in dots:
        if r < 3:
            continue
        under = ellipse_mask(w, h, (x + r * 0.1) * SS, (y + r * 0.5 + 2) * SS, r * 0.55 * SS, r * 0.2 * SS) * 0.25
        rgb = rgb * (1 - under[..., None]) + np.array([20, 60, 0])[None, None, :] * under[..., None]
        alpha = alpha + under * (1 - alpha)
        gloss = ellipse_mask(w, h, (x - r * 0.32) * SS, (y - r * 0.36 + 2) * SS, r * 0.26 * SS, r * 0.16 * SS, -0.55) * (0.85 * 0.9)
        rgb = rgb * (1 - gloss[..., None]) + 255.0 * gloss[..., None]
        alpha = alpha + gloss * (1 - alpha)
    # box filter down (premultiplied), then un-premultiply; empty pixels keep the outline colour (no fringes)
    pre = np.concatenate([rgb * alpha[..., None], alpha[..., None]], axis=2)
    pre = pre.reshape(CELL_H, SS, CELL_W, SS, 4).mean(axis=(1, 3))
    a = pre[..., 3]
    out = np.zeros((CELL_H, CELL_W, 4))
    safe = np.where(a > 1e-6, a, 1)
    out[..., :3] = np.where(a[..., None] > 1e-6, pre[..., :3] / safe[..., None], DARK[None, None, :])
    out[..., 3] = a * 255.0
    return Image.fromarray(np.clip(np.rint(out), 0, 255).astype(np.uint8), "RGBA")


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    sheet = Image.new("RGBA", (SHEET, SHEET), (10, 7, 18, 0))
    frames_dir = sys.argv[2] if len(sys.argv) > 2 else None
    if frames_dir:
        os.makedirs(frames_dir, exist_ok=True)
    for k in range(FRAMES):
        im = frame(k)
        sheet.paste(im, ((k % COLS) * CELL_W, (k // COLS) * CELL_H))
        if frames_dir:
            im.save(os.path.join(frames_dir, "dots_%02d.png" % k))
    sheet.save(sys.argv[1])
    print("wrote", sys.argv[1], sheet.size)


if __name__ == "__main__":
    main()
