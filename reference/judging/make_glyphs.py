"""
Makes BigText glyph images for characters the Group 314 export lacks (the judge's "??.?%").

BigText glyphs: Fredoka Bold at 150 px with an 8 px outline. Each glyph has two white 2x images,
"Fill" (the letter) and "Line" (letter + outline). Metrics (design px at 150 px): advance, ox/oy
(image top-left from the pen / the 182 px line top), w/h (image size). The script first checks that
it reproduces the metrics of the exported digits, then writes glyphs/Fill_<name>.png,
glyphs/Line_<name>.png and prints their BigText table entries.
"""

import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage

HERE = os.path.dirname(os.path.abspath(__file__))
FONT = os.path.join(HERE, "font", "Fredoka.ttf")
OUT = os.path.join(HERE, "glyphs")
SIZE = 150
OUTLINE = 8
SS = 4  # supersampling for the outline (images are 2x)

EXISTING = {  # from BigText.lua (Group 314 export)
    "0": (85, -7, 31, 99, 128),
    "1": (57, -8, 33, 70, 124),
    "2": (85, -7, 31, 100, 126),
    "3": (85, -7, 31, 99, 128),
    "4": (83, -9, 32, 97, 125),
    "5": (74, -9, 33, 90, 126),
    "6": (79, -7, 33, 93, 126),
    "7": (79, -9, 33, 96, 124),
    "8": (82, -7, 31, 96, 128),
    "9": (79, -7, 31, 93, 126),
    ".": (33, -7, 109, 47, 48),
    "%": (117, -5, 26, 127, 135),
}


def font(px):
    f = ImageFont.truetype(FONT, px)
    f.set_variation_by_axes([700, 100])  # Weight Bold, Width 100
    return f


F150 = font(SIZE)


F_SS = font(SIZE * SS)


def ink_box(ch):
    """Ink bbox at 150 px relative to (pen x, baseline): x0, y0 (negative = up), x1, y1, measured
    on a supersampled rendering (the font's own boxes are looser than the ink)."""
    pad = SIZE * SS
    W, H = pad * 3, pad * 3
    canvas = Image.new("L", (W, H), 0)
    ImageDraw.Draw(canvas).text((pad, 2 * pad), ch, font=F_SS, fill=255, anchor="ls")
    a = np.asarray(canvas) > 127
    ys, xs = np.nonzero(a)
    return ((xs.min() - pad) / SS, (ys.min() - 2 * pad) / SS, (xs.max() + 1 - pad) / SS, (ys.max() + 1 - 2 * pad) / SS)


# baseline position inside the 182 px line, fitted on the exported digits
baselines = []
for ch, (adv, ox, oy, w, h) in EXISTING.items():
    x0, y0, x1, y1 = ink_box(ch)
    baselines.append(oy + 9 - y0)
BASELINE = float(np.median(baselines))


def metrics(ch):
    x0, y0, x1, y1 = ink_box(ch)
    adv = F150.getlength(ch)
    ox = x0 - 9
    oy = BASELINE + y0 - 9
    w = (x1 - x0) + 2 * OUTLINE + 2
    h = (y1 - y0) + 2 * OUTLINE + 2
    return round(adv), round(ox), round(oy), round(w), round(h)


worst = 0
for ch, expected in EXISTING.items():
    got = metrics(ch)
    diff = max(abs(a - b) for a, b in zip(got, expected))
    worst = max(worst, diff)
    print("%r expected %s got %s" % (ch, expected, got))
print("baseline in line: %.1f px, worst metric difference %d px" % (BASELINE, worst))
if worst > 2:
    sys.exit("metrics do not match the exported glyphs")


def render(ch, name):
    adv, ox, oy, w, h = metrics(ch)
    scale = 2 * SS
    big = font(SIZE * scale)
    W, H = w * scale, h * scale
    canvas = Image.new("L", (W, H), 0)
    draw = ImageDraw.Draw(canvas)
    # pen at x = -ox (image left is pen + ox), baseline at y = BASELINE - oy
    draw.text((-ox * scale, (BASELINE - oy) * scale), ch, font=big, fill=255, anchor="ls")
    fill = np.asarray(canvas).astype(np.float64) / 255
    inside = fill > 0.5
    dist = ndimage.distance_transform_edt(~inside)
    line = np.clip(OUTLINE * scale + 0.5 - dist, 0, 1)
    line = np.maximum(line, fill)

    def down(a):
        img = Image.fromarray((a * 255).astype(np.uint8), "L")
        return img.resize((w * 2, h * 2), Image.BOX)

    os.makedirs(OUT, exist_ok=True)
    for layer, data in (("Fill", fill), ("Line", line)):
        alpha = down(data)
        rgba = Image.merge("RGBA", (Image.new("L", alpha.size, 255),) * 3 + (alpha,))
        rgba.save(os.path.join(OUT, "%s_%s.png" % (layer, name)))
    return adv, ox, oy, w, h


# sanity: rebuild "8" and compare with the export
ref = np.asarray(Image.open(os.path.join(HERE, "..", "group314_export", "glyphs", "Fill_8.png")).convert("RGBA"))[..., 3] / 255
render("8", "Check8")
mine = np.asarray(Image.open(os.path.join(OUT, "Fill_Check8.png")).convert("RGBA"))[..., 3] / 255
hh, ww = min(ref.shape[0], mine.shape[0]), min(ref.shape[1], mine.shape[1])
a, b = ref[:hh, :ww] > 0.5, mine[:hh, :ww] > 0.5
print("rebuilt '8' vs export: IoU %.3f" % ((a & b).sum() / (a | b).sum()))
for f in ("Fill_Check8.png", "Line_Check8.png"):
    os.remove(os.path.join(OUT, f))

entry = render("?", "Question")
print('["?"] = {adv = %d, ox = %d, oy = %d, w = %d, h = %d}' % entry)
