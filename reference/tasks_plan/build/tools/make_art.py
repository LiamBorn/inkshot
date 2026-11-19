"""TASKS build art (2026-11-18/19): the pictures the runtime template uploads.

  python3 tools/make_art.py      (from reference/tasks_plan/build)

Copies the frame's own 2x exports (preview/art/figma2x, read-only renders of the Figma layers) under their build names and
draws the white masks the template tints (ImageColor3 / UIGradient), all at 2x board px with 4x supersampling:
  card_mask      white silhouette of the card frame (the E5 shine band runs over it)
  refresh_mask / skip_mask   white faces (SURE? = the orange UIGradient on them)
  track_card / fill_card / track_detail / fill_detail   the slanted bars (preview polygons in the Figma boxes)
  cap            the fill's slanted right end (a right triangle, stretched per bar)
  claim_rim / claim_face     the card's CLAIM button (preview polygons)
  check          the COMPLETE / CLAIMED check (the preview's CHECK_SVG path, round caps)
"""
import os
import shutil
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
BUILD = os.path.dirname(HERE)
SRC = os.path.join(BUILD, "..", "preview", "art", "figma2x")
OUT = os.path.join(BUILD, "art", "final")
os.makedirs(OUT, exist_ok=True)
SS = 4  # supersampling
K = 2   # export scale (2x board px)

COPY = {
    "card_frame": "card_frame.png", "card_hover": "card_frame_hover.png", "card_selected": "card_frame_selected.png",
    "card_body": "card_body.png", "stopwatch_card": "stopwatch_card.png", "stopwatch_timer": "stopwatch_timer.png",
    "xp_book": "xp_book.png", "tasks_banner": "tasks_banner_shape.png", "tasks_stripes": "tasks_banner_stripes.png",
    "weekly_banner": "weekly_banner_shape.png", "weekly_stripes": "weekly_banner_stripes.png",
    "refresh_rim": "refresh_rim.png", "refresh_face": "refresh_face.png", "skip_rim": "skip_rim.png", "skip_face": "skip_face.png",
    "close_rim": "close_rim.png", "close_face": "close_face.png",
}
for name, f in COPY.items():
    shutil.copyfile(os.path.join(SRC, f), os.path.join(OUT, name + ".png"))


def white_of(src, name):
    im = Image.open(os.path.join(SRC, src)).convert("RGBA")
    a = im.getchannel("A")
    w = Image.new("RGBA", im.size, (255, 255, 255, 0))
    w.putalpha(a)
    w.save(os.path.join(OUT, name + ".png"))
    return im.size


def poly(name, w, h, pts, pad=1):
    """pts in board px inside a w x h box; drawn at K x with SS supersampling, `pad` px of empty margin each side"""
    W, H = int(round((w + 2 * pad) * K)), int(round((h + 2 * pad) * K))
    big = Image.new("L", (W * SS, H * SS), 0)
    d = ImageDraw.Draw(big)
    d.polygon([((x + pad) * K * SS, (y + pad) * K * SS) for x, y in pts], fill=255)
    a = big.resize((W, H), Image.LANCZOS)
    im = Image.new("RGBA", (W, H), (255, 255, 255, 0))
    im.putalpha(a)
    im.save(os.path.join(OUT, name + ".png"))
    return (W, H, pad)


sizes = {}
sizes["card_mask"] = white_of("card_frame.png", "card_mask")
sizes["refresh_mask"] = white_of("refresh_face.png", "refresh_mask")
sizes["skip_mask"] = white_of("skip_face.png", "skip_mask")
# bars (board px; boxes = the Figma Track / Fill nodes, shapes = the preview's polygons)
sizes["track_card"] = poly("track_card", 310.08, 18.26, [(3.84, 0), (310.08, 0), (307.2, 18.26), (0, 18.26)])
sizes["fill_card"] = poly("fill_card", 312.0, 20.18, [(3.84, 0), (312.0, 0), (308.16, 20.18), (0, 20.18)])
sizes["track_detail"] = poly("track_detail", 327.36, 17.3, [(3.84, 0), (327.36, 0), (324.48, 17.3), (0, 17.3)])
sizes["fill_detail"] = poly("fill_detail", 324.48, 17.3, [(2.88, 0), (324.48, 0), (321.6, 17.3), (0, 17.3)])
sizes["cap"] = poly("cap", 8, 40, [(0, 0), (8, 0), (0, 40)], pad=0)
# the card's CLAIM (rim = green #27C142 + 0,3 shadow; face = the green UIGradient)
sizes["claim_rim"] = poly("claim_rim", 197.76, 34.6, [(5.76, 0), (197.76, 0), (191.04, 34.6), (0, 34.6)])
sizes["claim_face"] = poly("claim_face", 187.2, 26.91, [(5.76, 0), (187.2, 0), (181.44, 26.91), (0, 26.91)])
# the check: CHECK_SVG's path (viewBox 40) at 0.816 board px per unit, stroke 7, round caps / joins
S = 0.816
W = int(round(40 * S * K))
big = Image.new("L", (W * SS, W * SS), 0)
d = ImageDraw.Draw(big)
pts = [(6, 21), (16, 31), (34, 9)]
P = [(x * S * K * SS, y * S * K * SS) for x, y in pts]
r = 3.5 * S * K * SS
d.line(P, fill=255, width=int(round(2 * r)), joint="curve")
for (x, y) in P:
    d.ellipse([x - r, y - r, x + r, y + r], fill=255)
a = big.resize((W, W), Image.LANCZOS)
im = Image.new("RGBA", (W, W), (255, 255, 255, 0))
im.putalpha(a)
im.save(os.path.join(OUT, "check.png"))
sizes["check"] = (W, W)

for f in sorted(os.listdir(OUT)):
    im = Image.open(os.path.join(OUT, f))
    print("%-22s %4d x %-4d %7d B" % (f, im.size[0], im.size[1], os.path.getsize(os.path.join(OUT, f))))
