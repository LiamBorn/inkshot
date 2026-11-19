"""Lay the rendered pictures out as one concept sheet, in the arrangement of the user's design sheet:
a big hero on the left, the flat views on the right, close-ups along the bottom.

    python3 compose_sheet.py [renders/sheet] [InkSniper_concept_sheet.png]

Every flat view is pasted at ONE scale and the left / top / bottom views share their left and right edges, so a
length can be read straight across from one view to another.
"""
import json
import os
import sys

from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
src = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "renders", "sheet")
out = sys.argv[2] if len(sys.argv) > 2 else os.path.join(HERE, "InkSniper_concept_sheet.png")
man = json.load(open(os.path.join(HERE, "export", "manifest.json")))

W, H = 3600, 2040
PAPER, INKBLK, CREAM, BLUE = (245, 243, 239), (38, 37, 42), (220, 201, 177), (8, 135, 235)
GLASS, INK, RULE, MUTED = (150, 212, 250), (60, 170, 245), (214, 210, 204), (120, 118, 122)
DIN = "/System/Library/Fonts/Supplemental/DIN Condensed Bold.ttf"
ALT = "/System/Library/Fonts/Supplemental/DIN Alternate Bold.ttf"


def font(size, path=DIN):
    return ImageFont.truetype(path, size)


sheet = Image.new("RGBA", (W, H), PAPER + (255,))
d = ImageDraw.Draw(sheet)


def load(name):
    return Image.open(os.path.join(src, f"{name}.png")).convert("RGBA")


def trim(im, pad=0):
    box = im.getchannel("A").point(lambda a: 255 if a > 8 else 0).getbbox()
    if not box:
        return im
    return im.crop((max(0, box[0] - pad), max(0, box[1] - pad), min(im.width, box[2] + pad), min(im.height, box[3] + pad)))


def fit(im, w, h):
    s = min(w / im.width, h / im.height)
    return im.resize((max(1, round(im.width * s)), max(1, round(im.height * s))), Image.LANCZOS)


def label(x, y, text, size=46, fill=INKBLK, anchor="la"):
    d.text((x, y), text, font=font(size), fill=fill, anchor=anchor)


def tag(x, y, num, text):
    """A numbered view label: a blue chip with the number, then the name."""
    f = font(46)
    d.rounded_rectangle((x, y, x + 54, y + 54), 10, fill=BLUE)
    d.text((x + 27, y + 30), str(num), font=f, fill=(255, 255, 255), anchor="mm")
    d.text((x + 72, y + 30), text, font=f, fill=INKBLK, anchor="lm")


# ------------------------------------------------------------------------------------------------ title
label(70, 50, "INK SNIPER", 150)
tw = d.textlength("INK SNIPER", font=font(150))
label(70 + tw + 40, 118, "ORIGINAL CONCEPT  ·  LOW-POLY  ·  FLAT COLOUR", 50, MUTED)
d.rectangle((70, 212, 70 + tw, 224), fill=BLUE)

# ------------------------------------------------------------------------------------------------ hero
HX0, HY0, HX1, HY1 = 60, 250, 1740, 1400
hero = fit(trim(load("hero")), HX1 - HX0 - 40, HY1 - HY0 - 60)
hx, hy = HX0 + (HX1 - HX0 - hero.width) // 2, HY0 + (HY1 - HY0 - hero.height) // 2 - 10
shadow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
ImageDraw.Draw(shadow).ellipse((hx + hero.width * 0.12, hy + hero.height * 0.86, hx + hero.width * 0.95,
                                hy + hero.height * 1.04), fill=(30, 30, 40, 70))
sheet.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(38)))
sheet.alpha_composite(hero, (hx, hy))

# ------------------------------------------------------------------------------------------------ flat views
S = 0.725                                  # one scale for every flat view
CX = 1800                                  # left edge of the column of long views
y = 250
order = [("left", 1, "LEFT SIDE"), ("right", 2, "RIGHT SIDE"), ("top", 3, "TOP DOWN"), ("bottom", 4, "BOTTOM UP")]
col_w = 0
for name, num, text in order:
    im = load(name)
    im = im.resize((round(im.width * S), round(im.height * S)), Image.LANCZOS)
    col_w = im.width
    tag(CX, y, num, text)
    box = im.getchannel("A").point(lambda a: 255 if a > 8 else 0).getbbox()
    top_pad = box[1] if box else 0
    sheet.alpha_composite(im, (CX, y + 64 - min(top_pad, 40)))
    y += 64 + (box[3] - min(top_pad, 40) if box else im.height) + 34
long_bottom = y

EX = CX + col_w + 70                       # the two end views
y = 250
for name, num, text in (("front", 5, "FRONT"), ("back", 6, "BACK")):
    im = load(name)
    im = im.resize((round(im.width * S), round(im.height * S)), Image.LANCZOS)
    tag(EX, y, num, text)
    box = im.getchannel("A").point(lambda a: 255 if a > 8 else 0).getbbox()
    top_pad = box[1] if box else 0
    sheet.alpha_composite(im, (EX, y + 64 - min(top_pad, 30)))
    y += 64 + (box[3] - min(top_pad, 30) if box else im.height) + 40
end_bottom = y

# a stud ruler under the long views: the gun is `studs` long from muzzle to butt
rp = man["reference_px"]
px_per_m = 1500.0 * S
left_im = load("left")
abox = left_im.getchannel("A").point(lambda a: 255 if a > 8 else 0).getbbox()
gun_px = (abox[2] - abox[0]) * S
x_first = CX + abox[0] * S
mesh_len_px = rp["bbox"]["x"][1] - rp["bbox"]["x"][0]
x_muzzle = x_first + (rp["x_muzzle"] - rp["bbox"]["x"][0]) / mesh_len_px * gun_px
x_butt = x_first + (rp["x_butt"] - rp["bbox"]["x"][0]) / mesh_len_px * gun_px
ry = long_bottom + 6
d.line((x_muzzle, ry, x_butt, ry), fill=INKBLK, width=4)
studs = 3.4
for i in range(0, 35):
    xx = x_muzzle + (x_butt - x_muzzle) * i / 34.0
    big = i % 10 == 0
    d.line((xx, ry - (16 if big else 8), xx, ry), fill=INKBLK, width=4 if big else 2)
    if big:
        d.text((xx, ry + 12), f"{i / 10:.0f}", font=font(34), fill=INKBLK, anchor="ma")
d.line((x_butt, ry - 16, x_butt, ry), fill=INKBLK, width=4)
d.text((x_butt, ry + 12), "3.4 studs", font=font(34), fill=INKBLK, anchor="ra")
d.text((x_muzzle + 150, ry + 12), "muzzle to butt, in studs", font=font(34), fill=MUTED, anchor="la")

# ------------------------------------------------------------------------------------------------ close-ups
tiles = [("d_muzzle", "MUZZLE CAP + INK DRIP"), ("d_scope", "SCOPE"), ("d_jug", "INK JUG + TRIGGER"),
         ("d_stock", "SKELETON STOCK")]
TW, TH, GAP = 396, 297, 32
ty = 1500
for i, (name, text) in enumerate(tiles):
    tx = 60 + i * (TW + GAP)
    d.rounded_rectangle((tx - 6, ty - 6, tx + TW + 6, ty + TH + 6), 14, fill=INKBLK)
    tile = Image.new("RGBA", (TW, TH), (58, 58, 66, 255))
    im = load(name).resize((TW, TH), Image.LANCZOS)
    tile.alpha_composite(im)
    sheet.paste(tile, (tx, ty))
    d.text((tx, ty + TH + 22), text, font=font(40), fill=INKBLK)

# ------------------------------------------------------------------------------------------------ palette and facts
px0, py0 = EX, max(end_bottom + 10, 1340)
label(px0, py0, "PALETTE", 46)
sw = [("CREAM", CREAM), ("BLACK", INKBLK), ("BLUE", BLUE), ("INK", INK), ("GLASS", GLASS)]
for i, (nm, col) in enumerate(sw):
    yy = py0 + 66 + i * 74
    d.rounded_rectangle((px0, yy, px0 + 110, yy + 58), 10, fill=col, outline=RULE, width=2)
    d.text((px0 + 128, yy + 2), nm, font=font(34), fill=INKBLK)
    d.text((px0 + 128, yy + 32), "%d, %d, %d" % col, font=font(28, ALT), fill=MUTED)

fx, fy = 1800, long_bottom + 92
sz = man["size_studs"]
facts = [f"{man['tris']:,} TRIANGLES  ·  ONE MESH  ·  LEFT AND RIGHT EXACTLY MIRRORED",
         f"{studs} STUDS LONG  ·  {sz['height']:.2f} TALL  ·  {sz['width']:.2f} WIDE  ·  ONE 1024 FLAT-COLOUR TEXTURE",
         "VIEWS 1 TO 6 ARE TRUE FLAT VIEWS OF THE SAME MODEL, ALL AT ONE SCALE"]
for i, t in enumerate(facts):
    d.text((fx, fy + i * 56), t, font=font(40), fill=INKBLK if i < 2 else MUTED)

sheet = sheet.convert("RGB")
sheet.save(out)
small = sheet.resize((W // 2, H // 2), Image.LANCZOS)
small.save(out.replace(".png", "_small.png"))
print("SHEET", out, sheet.size)
