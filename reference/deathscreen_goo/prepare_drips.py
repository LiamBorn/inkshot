"""Death screen goo (2026-10-07): cut the baked drips out of the live border's top tiles so they can grow.

Input: ../deathscreen_export/tint/BorderTint_r0c{0,1,2}.png and BorderShine_r0c{0,1,2}.png. The top row of the
1.5x border art (3 tiles of 960 x 540 = 2880 x 540). The tint layer is white art (painted with the killer's
ink at runtime); the shine layer stays white.

Output (this folder):
  tiles/BorderTint_r0c*.png, tiles/BorderShine_r0c*.png   the top tiles with the drips taken out (below the band)
  drips/DripNN_tint.png, drips/DripNN_shine.png           each drip: the neck, stem and drop, a few opaque rows of
                                                          band above (OVERLAP, tint only) so no seam shows
  drips.json                                              per drip: crop rect (art px), PixelSize, StretchFrom /
                                                          StretchTo (stem rows), the design rect, Grow, Start
  preview_rest.png                                        tiles + drips at rest (must equal the original)
  preview_grown.png                                       the drips stretched by their Grow
"""
import json
import os
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "..", "deathscreen_export", "tint")
TW, TH = 960, 540  # one tile (art px)
ART_W, ART_H = 2880, 1620  # the whole border (1.5x of 1920 x 1080)
SCALE = 1.5  # art px per design px
OPEN_W = 150  # band profile opening window (art px): narrower bumps are drips
MIN_DEPTH = 18  # art px below the band for a bump to count as a drip
OVERLAP = 8  # opaque band rows the drip repeats above the band line (tint only)
MARGIN = 6  # art px around a drip's pixels in its crop
X_MIN, X_MAX = 140, ART_W - 140  # the side borders run down past here


def load(kind):
    row = Image.new("RGBA", (ART_W, TH), (0, 0, 0, 0))
    for c in range(3):
        row.paste(Image.open(os.path.join(SRC, f"Border{kind}_r0c{c}.png")).convert("RGBA"), (c * TW, 0))
    return row


tint, shine = load("Tint"), load("Shine")
ta = tint.getchannel("A").load()
W, H = tint.size

# 1. The band's lower edge per column (first clear row from the top), then the band without drips: a morphological
#    opening of that profile (min then max over OPEN_W) takes out bumps narrower than the window.
bottom = []
for x in range(W):
    y = 0
    while y < 20 and ta[x, y] <= 127:
        y += 1  # the tile's top rows are soft (the 1 px tile overlap)
    while y < H and ta[x, y] > 127:
        y += 1
    bottom.append(y)
half = OPEN_W // 2
eroded = [min(bottom[max(0, x - half):x + half + 1]) for x in range(W)]
band = [max(eroded[max(0, x - half):x + half + 1]) for x in range(W)]

# 2. Drip pixels: solid pixels (alpha > 127; the soft edge would join them all) below the band line, between the side borders; connected components.
#    Only the deep part of each drip (MIN_DEPTH under the band line) seeds it: the band's own shallow waves sit
#    just under the line too and would join every drip into one.
mask = [[False] * W for _ in range(H)]
for x in range(X_MIN, X_MAX):
    for y in range(band[x] + MIN_DEPTH, H):
        if ta[x, y] > 127:
            mask[y][x] = True
seen = [[False] * W for _ in range(H)]
components = []
for x0 in range(X_MIN, X_MAX):
    for y0 in range(H):
        if not mask[y0][x0] or seen[y0][x0]:
            continue
        stack, pixels = [(x0, y0)], []
        seen[y0][x0] = True
        while stack:
            x, y = stack.pop()
            pixels.append((x, y))
            for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                if X_MIN <= nx < X_MAX and 0 <= ny < H and mask[ny][nx] and not seen[ny][nx]:
                    seen[ny][nx] = True
                    stack.append((nx, ny))
        xs = [p[0] for p in pixels]
        ys = [p[1] for p in pixels]
        if len(pixels) > 40:
            components.append({"x0": min(xs), "x1": max(xs), "y1": max(ys), "pixels": pixels})
components.sort(key=lambda c: c["x0"])
MIN_REST = 25  # design px: shallower bumps are waves of the band, not drips (stretched they'd be wedges)

# 3. Crops (no two may overlap: neighbours split at the middle of their gap).
#    A drip's columns reach out from its deep part over its neck (while the art still hangs under the band line),
#    at most NECK art px each side.
NECK = 45
for i, comp in enumerate(components):
    x0, x1 = comp["x0"], comp["x1"]
    while x0 - 1 >= X_MIN and comp["x0"] - x0 < NECK and bottom[x0 - 1] - band[x0 - 1] > 2:
        x0 -= 1
    while x1 + 1 < X_MAX and x1 - comp["x1"] < NECK and bottom[x1 + 1] - band[x1 + 1] > 2:
        x1 += 1
    comp["x0"], comp["x1"] = x0, x1
    comp["cx0"] = max(X_MIN, x0 - MARGIN)
    comp["cx1"] = min(X_MAX - 1, x1 + MARGIN)
    comp["rest"] = (comp["y1"] - max(band[x] for x in range(x0, x1 + 1))) / SCALE
components = [c for c in components if c["rest"] >= MIN_REST]
for a, b in zip(components, components[1:]):
    if a["cx1"] >= b["cx0"]:
        mid = (a["x1"] + b["x0"]) // 2
        a["cx1"], b["cx0"] = mid, mid + 1

out_tiles = os.path.join(HERE, "tiles")
out_drips = os.path.join(HERE, "drips")
os.makedirs(out_tiles, exist_ok=True)
os.makedirs(out_drips, exist_ok=True)
new_tint, new_shine = tint.copy(), shine.copy()
nt, ns = new_tint.load(), new_shine.load()
src_t, src_s = tint.load(), shine.load()
meta = []
for index, comp in enumerate(components, 1):
    cx0, cx1 = comp["cx0"], comp["cx1"]
    top = min(band[x] for x in range(cx0, cx1 + 1)) - OVERLAP
    cy0, cy1 = max(0, top), min(H - 1, comp["y1"] + MARGIN)
    w, h = cx1 - cx0 + 1, cy1 - cy0 + 1
    dt = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ds = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    pt, ps = dt.load(), ds.load()
    for x in range(cx0, cx1 + 1):
        line = band[x]
        for y in range(cy0, cy1 + 1):
            # Cleared pixels keep their colour at alpha 0: scaled pictures blend edge pixels with their clear
            # neighbours, and clear black there shows as a dark line (alpha bleeding).
            t_px, s_px = src_t[x, y], src_s[x, y]
            if y > line:
                # the drip itself: moves to the drip image, leaves the tile
                pt[x - cx0, y - cy0] = t_px
                ps[x - cx0, y - cy0] = s_px
                nt[x, y] = (t_px[0], t_px[1], t_px[2], 0)
                ns[x, y] = (s_px[0], s_px[1], s_px[2], 0)
            elif y > line - OVERLAP and t_px[3] == 255:
                # opaque band rows repeated above the drip's top (hidden behind the tile): no seam
                pt[x - cx0, y - cy0] = t_px
                ps[x - cx0, y - cy0] = (s_px[0], s_px[1], s_px[2], 0)
            else:
                pt[x - cx0, y - cy0] = (t_px[0], t_px[1], t_px[2], 0)
                ps[x - cx0, y - cy0] = (s_px[0], s_px[1], s_px[2], 0)
    # 4. The stem: the narrowest rows between the neck and the drop (they stretch; the rest keeps its shape).
    widths = []
    for r in range(h):
        y = cy0 + r
        widths.append(sum(1 for x in range(cx0, cx1 + 1) if y > band[x] and src_t[x, y][3] > 127))
    neck = max(band[x] for x in range(comp["x0"], comp["x1"] + 1)) - cy0 + 2
    last = comp["y1"] - cy0
    span = max(1, last - neck)
    # the narrowest row in the drip's upper 60 % (under the neck's flare): a few rows there stretch, so the stem
    # keeps that width and the whole drop hangs at its end
    search = [r for r in range(neck + 2, neck + max(4, int(span * 0.6))) if 0 < r < h and widths[r] > 0]
    if not search:
        search = [r for r in range(neck, last) if widths[r] > 0] or [neck]
    narrow = min(widths[r] for r in search)
    rmin = max(r for r in search if widths[r] <= narrow + 1)
    a, b = max(1, rmin - 2), min(last - 1, rmin + 2)
    name = f"Drip{index:02d}"
    dt.save(os.path.join(out_drips, name + "_tint.png"))
    ds.save(os.path.join(out_drips, name + "_shine.png"))
    rest = (comp["y1"] - max(band[x] for x in range(comp["x0"], comp["x1"] + 1))) / SCALE  # visible length, design px
    meta.append({
        "Name": name,
        "Crop": [cx0, cy0, w, h],
        "PixelSize": [w, h],
        "StretchFrom": a,
        "StretchTo": b + 1,
        "Design": [cx0 / SCALE, cy0 / SCALE, w / SCALE, h / SCALE],
        "Rest": round(rest, 1),
        "Narrow": narrow,
    })

for c in range(3):
    new_tint.crop((c * TW, 0, (c + 1) * TW, TH)).save(os.path.join(out_tiles, f"BorderTint_r0c{c}.png"))
    new_shine.crop((c * TW, 0, (c + 1) * TW, TH)).save(os.path.join(out_tiles, f"BorderShine_r0c{c}.png"))

# 5. How far each drip grows by the respawn (design px; the reference: the long ones reach ~45 % of the screen),
#    and when it starts (just after the hole has opened). Deterministic per drip.
def unit(i, salt):
    import math
    v = math.sin(i * 12.9898 + salt * 78.233) * 43758.5453
    return v - math.floor(v)


for i, d in enumerate(meta, 1):
    base = 150 + 1.7 * d["Rest"]
    d["Grow"] = round(min(430, max(120, base * (0.8 + 0.45 * unit(i, 3)))))
    d["Start"] = round(0.55 + 0.3 * unit(i, 4), 2)

json.dump(meta, open(os.path.join(HERE, "drips.json"), "w"), indent=1)


# 6. Previews: the original top band, the rebuilt one at rest (must match), and one grown.
def magenta(t_img, s_img):
    r, g, b, a = t_img.split()
    body = Image.merge("RGBA", (r.point(lambda v: v * 224 // 255), g.point(lambda v: 0), b.point(lambda v: v * 208 // 255), a))
    out = Image.new("RGBA", t_img.size, (40, 60, 90, 255))
    out.alpha_composite(body)
    out.alpha_composite(s_img)
    return out


def stretched(img, d, extra):
    w, h = img.size
    a, b = d["StretchFrom"], d["StretchTo"]
    stem = img.crop((0, a, w, b)).resize((w, (b - a) + extra), Image.BILINEAR)
    out = Image.new("RGBA", (w, h + extra), (0, 0, 0, 0))
    out.paste(img.crop((0, 0, w, a)), (0, 0))
    out.paste(stem, (0, a))
    out.paste(img.crop((0, b, w, h)), (0, b + extra))
    return out


original = magenta(tint, shine)
for grow in (0, 1):
    canvas_t = Image.new("RGBA", (W, H + 700), (0, 0, 0, 0))
    canvas_s = Image.new("RGBA", (W, H + 700), (0, 0, 0, 0))
    canvas_t.paste(new_tint, (0, 0))
    canvas_s.paste(new_shine, (0, 0))
    for d in meta:
        cx0, cy0, w, h = d["Crop"]
        t_img = Image.open(os.path.join(out_drips, d["Name"] + "_tint.png"))
        s_img = Image.open(os.path.join(out_drips, d["Name"] + "_shine.png"))
        extra = int(d["Grow"] * SCALE) if grow else 0
        canvas_t.alpha_composite(stretched(t_img, d, extra), (cx0, cy0))
        canvas_s.alpha_composite(stretched(s_img, d, extra), (cx0, cy0))
    view = magenta(canvas_t, canvas_s)
    if grow == 0:
        rest = view.crop((0, 0, W, H))
        diff = 0
        po, pr = original.load(), rest.load()
        for x in range(0, W, 2):
            for y in range(0, H, 2):
                a1, a2 = po[x, y], pr[x, y]
                diff = max(diff, max(abs(a1[k] - a2[k]) for k in range(3)))
        print("rest vs original: max channel diff", diff)
        rest.resize((W // 2, H // 2)).save(os.path.join(HERE, "preview_rest.png"))
    else:
        view.resize((W // 2, (H + 700) // 2)).save(os.path.join(HERE, "preview_grown.png"))

for d in meta:
    print(d["Name"], "crop", d["Crop"], "stem", d["StretchFrom"], d["StretchTo"], "rest", d["Rest"], "grow", d["Grow"], "start", d["Start"])
