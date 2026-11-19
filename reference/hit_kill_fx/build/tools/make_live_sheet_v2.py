"""Zoomed contact sheet of the 2026-10-29 live check of the second pass (captures/ink2_*, ink3_*): the number beside the
enemy's shoulder, the running total 20 -> 40 -> 60, the splat and its linger where the splat landed."""
from PIL import Image, ImageDraw, ImageFont
import os

HERE = os.path.dirname(os.path.abspath(__file__))
CAP = os.path.join(HERE, "..", "captures")
NEAR = (1060, 432, 1460, 749)  # the enemy 34 studs ahead, 20 right (1920x839 captures)
TILES = [  # file, crop box, caption
    ("ink2_01_before_fix_58px_low.jpg", (1000, 480, 1400, 797), "Before: 20 drew 58 px low (top-bar inset)"),
    ("ink3_01_hit20_shoulder.jpg", NEAR, "1  Hit 1: 20 beside the shoulder"),
    ("ink3_02_hit40_running_total.jpg", NEAR, "2  1.5 s later: 40 (it used to reset)"),
    ("ink3_03_hit60_running_total.jpg", NEAR, "3  1.5 s later: 60"),
    ("ink3_05_splat_pinned.jpg", NEAR, "4  Splat, 30 headshot: 50 + 5 shards"),
    ("ink3_06_linger_pinned.jpg", NEAR, "5  Shrinks to 60 % in the same spot"),
]
SCALE, CAPH, PAD = 1.25, 44, 10
tw, th = int(480 * SCALE), int(380 * SCALE)
font = None
for f in ("/System/Library/Fonts/Supplemental/Arial Bold.ttf", "/Library/Fonts/Arial Bold.ttf", "/System/Library/Fonts/Helvetica.ttc"):
    if os.path.exists(f):
        font = ImageFont.truetype(f, 21)
        break
font = font or ImageFont.load_default()
W, H = 3 * tw + 4 * PAD, 2 * (th + CAPH) + 3 * PAD
sheet = Image.new("RGB", (W, H), (24, 20, 30))
d = ImageDraw.Draw(sheet)
for n, (name, box, text) in enumerate(TILES):
    im = Image.open(os.path.join(CAP, name)).convert("RGB").crop(box).resize((tw, th), Image.LANCZOS)
    x = PAD + (n % 3) * (tw + PAD)
    y = PAD + (n // 3) * (th + CAPH + PAD)
    d.rectangle((x, y, x + tw - 1, y + CAPH - 1), fill=(46, 36, 56))
    d.text((x + 12, y + 11), text, fill=(255, 236, 120), font=font)
    sheet.paste(im, (x, y + CAPH))
out = os.path.join(CAP, "ink_live2_sheet.jpg")
sheet.save(out, quality=92)
print(out, sheet.size)
