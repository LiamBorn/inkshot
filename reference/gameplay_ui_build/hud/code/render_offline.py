"""Offline look at piece A's parts (2026-11-18): the screen was locked, so Studio could not draw a capture. This composes
the parts from the boxes, image rects, colours and transparencies GameplayHUDNew produced on the bound preview copy in
Studio (StarterGui.HudAPreview, a 1249 x 640 viewport; dumped by execute_luau), with the uploaded pictures
(import/final) and Luckiest Guy (kit/fonts), then puts each part next to the same part of the board render.
usage: python3 -I render_offline.py <out.png>"""
import sys
from PIL import Image, ImageDraw, ImageFont

OUT = sys.argv[1]
ART = "/Users/liamsantos/Roblox Splatoon/reference/gameplay_ui_build/import/final/"
PLAN = "/Users/liamsantos/Roblox Splatoon/reference/gameplay_ui_plan/"
LG = PLAN + "kit/fonts/LuckiestGuy-Regular.ttf"
K = 640 / 1080  # the preview viewport's design scale (min(1249 / 1920, 640 / 1080))
S = 3  # supersampling of the offline canvas

board = Image.open(PLAN + "figma/board_2214-2339_round3.png").convert("RGBA")
W, H = 1249, 640
canvas = Image.new("RGBA", (W * S, H * S), (0, 0, 0, 0))


def hexrgb(h):
    return tuple(int(h[i : i + 2], 16) for i in (0, 2, 4))


def picture(name, box, rect, color="ffffff", transparency=0.0):
    x, y, w, h = box
    src = Image.open(ART + name + ".png").convert("RGBA")
    if rect is not None and rect[2] > 0:
        ox, oy, rw, rh = rect
        src = src.crop((round(ox), round(oy), round(ox + rw), round(oy + rh)))
    src = src.resize((max(1, round(w * S)), max(1, round(h * S))), Image.LANCZOS)
    r, g, b = hexrgb(color)
    px = src.load()
    tinted = Image.new("RGBA", src.size)
    tp = tinted.load()
    for j in range(src.size[1]):
        for i in range(src.size[0]):
            pr, pg, pb, pa = px[i, j]
            tp[i, j] = (pr * r // 255, pg * g // 255, pb * b // 255, round(pa * (1 - transparency)))
    canvas.alpha_composite(tinted, (round(x * S), round(y * S)))


def rect(box, color, transparency, radius=0):
    x, y, w, h = box
    layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    d.rounded_rectangle([x * S, y * S, (x + w) * S, (y + h) * S], radius=radius * S, fill=hexrgb(color) + (round(255 * (1 - transparency)),))
    canvas.alpha_composite(layer)


def text(box, words, size_px, align="center", stroke=0, stroke_color="050505", color="ffffff", alpha=1.0):
    x, y, w, h = box
    font = ImageFont.truetype(LG, round(size_px * S))
    layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    l, t, r, b = d.textbbox((0, 0), words, font=font, stroke_width=round(stroke * S))
    tw = r - l
    cx = {"center": x * S + (w * S - tw) / 2, "right": (x + w) * S - tw, "left": x * S}[align] - l
    # the line box is one em (TextScaled: the box height), the glyphs on the font's own ascent / descent centred in it
    # (CSS line-height 1, as the board's preview draws it)
    ascent, descent = font.getmetrics()
    top = y * S + (h * S - (ascent + descent)) / 2
    d.text((cx, top), words, font=font, fill=hexrgb(color) + (round(255 * alpha),), stroke_width=round(stroke * S), stroke_fill=hexrgb(stroke_color) + (round(255 * alpha),))
    canvas.alpha_composite(layer)


# --- the Slant bar at 180 HP: green to 0.9, the newest hit's white chunk 0.9-0.92, the older hit's red behind
picture("HealthOutline", (26.4, 569.6, 207.1, 48.9), None, "050505")
picture("HealthFill", (29.8, 573.3, 200.2, 41.8), None, "f83f54")
picture("HealthFill", (210.0, 573.3, 4.0, 41.8), (882.0, 0, 19.6, 205), "fff2f2")
picture("HealthFill", (29.8, 573.3, 180.2, 41.8), (0, 0, 882.0, 205), "21f997")
picture("HealthDots", (28.6, 572.1, 181.4, 44.4), (0, 0, 612.3, 150), "ffffff")
text((154.7, 554.1, 77.0, 25.2), "180", 25.2, "right", stroke=4.5 * K)
# --- the Quick Melee pill, 0.45 s into the cooldown (the shade half drained, top-down)
picture("QuickPanel", (1122.7, 487.1, 91.3, 32.6), None)
text((1136.8, 500.04, 14.2, 9.2), "F", 9.2)  # the Key box after the letter was centred on its cap
text((1158.3, 499.6, 49.8, 7.1), "QUICK MELEE", 7.1, "left")
rect((1134.9, 493.6 + 19.3 * 0.5, 18.1, 19.3 * 0.5), "000000", 0.45, radius=1.5)
# --- the ability badges (X cooling: dimmed; Z SOON: dimmed)
for (bx, by, bw, letter, bg, a) in [(513.3, 607.1, 16.0, "X", 0.60, 0.45), (606.9, 609.9, 17.1, "G", 0.10, 1.0), (700.9, 609.9, 17.1, "Z", 0.60, 0.45)]:
    rect((bx, by, bw, bw), "2b3348", bg)
    top, inner = bw * (28.8 / 2 - 0.35 * 22) / 28.8, bw * 22 / 28.8  # BadgePad: the capitals in the badge's middle
    text((bx, by + top, bw, inner), letter, inner, alpha=a)

img = canvas.resize((W, H), Image.LANCZOS)
bg = Image.new("RGBA", (W, H), (74, 92, 128, 255))
bg.alpha_composite(img)
img = bg


def pair(name, studio_box, board_box):
    sx, sy, sw, sh = studio_box
    bx, by, bw, bh = board_box
    a = img.crop((round(sx), round(sy), round(sx + sw), round(sy + sh))).resize((round(bw * 2), round(bh * 2)), Image.LANCZOS)
    b = board.crop((round(bx), round(by), round(bx + bw), round(by + bh))).resize((round(bw * 2), round(bh * 2)), Image.LANCZOS)
    tile = Image.new("RGBA", (a.width, a.height * 2 + 20), (20, 20, 24, 255))
    tile.alpha_composite(a, (0, 20))
    tile.alpha_composite(b, (0, 20 + a.height))
    ImageDraw.Draw(tile).text((4, 4), name + " (top: binder output, bottom: board)", fill=(255, 255, 255, 255))
    return tile


# the same box around each part: the Studio box is the board box x K, moved with the section's spot on this wider screen
pill_ref = Image.open(PLAN + "preview/art/quick_utility.png").convert("RGBA")
board.alpha_composite(pill_ref, (1720, 823))  # the board's pill sits outside the group: the preview's own art at its spot
tiles = [
    pair("health bar", (26.4 - 8 * K, 554.1 - 8 * K, (349.4 + 16) * K, (108.8 + 16) * K), (25 - 8, 935 - 8, 349.4 + 16, 108.8 + 16)),
    pair("ability badges", (474, 515, 290, 125), (770, 895, 290 / K, 125 / K)),
    pair("F pill (ref: the plan's pill art)", (1123.3 - 6 * K, 487.7 - 6 * K, (152 + 12) * K, (52 + 12) * K), (1720 - 6, 823 - 6, 152 + 12, 52 + 12)),
]
W2 = sum(t.width for t in tiles) + 10
H2 = max(t.height for t in tiles)
sheet = Image.new("RGBA", (W2, H2), (10, 10, 12, 255))
x = 0
for t in tiles:
    sheet.alpha_composite(t, (x, 0))
    x += t.width + 10
sheet.convert("RGB").save(OUT)
img.convert("RGB").save(OUT.replace(".png", "_full.png"))
print(OUT, sheet.size)
