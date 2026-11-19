"""Zoomed contact sheet of the 2026-10-28 live hit-marker / kill-streak captures (captures/ink_live_0*.jpg)."""
from PIL import Image, ImageDraw, ImageFont
import os

HERE = os.path.dirname(os.path.abspath(__file__))
CAP = os.path.join(HERE, "..", "captures")
TILES = [  # file, crop box in the 1920x945 capture, caption
    ("ink_live_01_body_hit.jpg", (720, 300, 1200, 680), "1  Body hit 45: red number counts up (44 > 45), 3 shards"),
    ("ink_live_02_count_up.jpg", (1320, 340, 1800, 720), "2  Second hit: the same number counts up (89 > 90)"),
    ("ink_live_03_head_hit.jpg", (735, 300, 1215, 680), "3  Headshot: 4 ink shards (28 > 30)"),
    ("ink_live_04_splat.jpg", (840, 360, 1320, 740), "4  The splat: 5 long shards + punch (205 > 210)"),
    ("ink_live_05_kill_streak.jpg", (700, 420, 1180, 800), "5  XP Feed kill line: goo streak, white core"),
    ("ink_live_06_linger.jpg", (700, 360, 1180, 740), "6  After: number at 60 %, lingers; streak dries"),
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
out = os.path.join(CAP, "ink_live_sheet.jpg")
sheet.save(out, quality=92)
print(out, sheet.size)
