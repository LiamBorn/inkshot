"""The kill banner's slash (gameplay_polishing_export/layers/Slash.png, 1182 x 398) without its four baked droplets
(the user, 2026-10-29: "remove the little dots around the announcement/notification bar"), at 1022 x 344: the size
Roblox stored the old picture at, so the rows' ImageRects (CUT_PX 285 / 735, SLASH_PX 1022 x 344) stay the same.

Every pixel that isn't joined to the band (flood fill on alpha > 0 from the band's middle) is cleared; three of the four
droplets are such islands; the fourth touches the band's outline and is cleared by its circle, right of the outline. Writes art/SlashClean.png (+ the 1182 px copy) and prints what it cleared."""
import os
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = "/Users/liamsantos/Roblox Splatoon/reference/gameplay_polishing_export/layers/Slash.png"
OUT = os.path.join(HERE, "..", "art")
os.makedirs(OUT, exist_ok=True)

im = Image.open(SRC).convert("RGBA")
w, h = im.size
alpha = im.getchannel("A")
mask = alpha.point(lambda a: 255 if a > 0 else 0)
ImageDraw.floodfill(mask, (590, 230), 128)  # the band's middle
islands = mask.point(lambda v: 255 if v == 255 else 0)
box = islands.getbbox()
print("source", im.size, "islands bbox", box)
# report each island
px = islands.load()
seen = set()
found = []
for y in range(h):
    for x in range(w):
        if px[x, y] == 255 and (x, y) not in seen:
            stack, pts = [(x, y)], []
            seen.add((x, y))
            while stack:
                cx, cy = stack.pop()
                pts.append((cx, cy))
                for nx, ny in ((cx + 1, cy), (cx - 1, cy), (cx, cy + 1), (cx, cy - 1)):
                    if 0 <= nx < w and 0 <= ny < h and px[nx, ny] == 255 and (nx, ny) not in seen:
                        seen.add((nx, ny))
                        stack.append((nx, ny))
            xs, ys = [p[0] for p in pts], [p[1] for p in pts]
            found.append((len(pts), min(xs), min(ys), max(xs), max(ys)))
for f in found:
    print("island px=%d box=(%d,%d)-(%d,%d)" % f)
clean = im.copy()
a = clean.getchannel("A")
a.paste(0, mask=islands)
# the fourth droplet (centre (1136, 131), r ~22) touches the band's outline at rows 145-152: clear what lies inside
# its circle and right of the band's outer edge (x 1110.5 above row 141, then the outline's diagonal, 1.25 px a row)
ap = a.load()
cleared = 0
for y in range(100, 153):
    edge = 1110.5 if y < 141 else 1114.5 + (y - 144) * 1.25
    for x in range(1100, 1170):
        if ((x - 1136) ** 2 + (y - 131) ** 2) ** 0.5 <= 24.5 and x > edge and ap[x, y] > 0:
            ap[x, y] = 0
            cleared += 1
print("touching droplet: cleared", cleared, "px")
clean.putalpha(a)
clean.save(os.path.join(OUT, "SlashClean_1182.png"))
small = clean.convert("RGBa").resize((1022, 344), Image.LANCZOS).convert("RGBA")
small.save(os.path.join(OUT, "SlashClean.png"))
print("wrote", small.size)
# a look on dark, old vs new
sheet = Image.new("RGBA", (w, h * 2 + 20), (40, 44, 60, 255))
sheet.alpha_composite(im, (0, 0))
sheet.alpha_composite(clean, (0, h + 20))
sheet.convert("RGB").save(os.path.join(HERE, "..", "captures", "slash_old_vs_clean.jpg"), quality=88)
