#!/usr/bin/env python3
"""compare_v2b.jpg: Studio-layout renders (left) next to the Figma v2 frames (right). helper C, 2026-10-14."""
import os
from PIL import Image, ImageDraw, ImageFont
HERE = os.path.dirname(os.path.abspath(__file__))
FIG = os.path.join(HERE, "..", "..", "figma", "v2")
FONT = os.path.join(HERE, "..", "..", "preview", "fonts", "FredokaOne-Regular.ttf")
rows = [
    ("studio_v2b_Respawn.png", "Studio layout render: Respawn (after the fixes; preview data: card 1 selected, AK equipped, Shotgun + Sniper locked)",
     "equip_v2_respawn.png", "Figma 835:146 respawn (card 2 selected, Burst Rifle equipped, Shotgun owned)"),
    ("studio_v2b_Join.png", "Studio layout render: Join after picking Burst Rifle (ring + ABILITY on slot 4, card 1 EDITED, Save breathing)",
     "equip_v2_join.png", "Figma 836:149 join"),
]
LABEL = 56
W, H = 1920, 1080
out = Image.new("RGB", (W * 2 + 20, (H + LABEL) * len(rows) + 20 * (len(rows) - 1)), (12, 14, 20))
d = ImageDraw.Draw(out)
f = ImageFont.truetype(FONT, 30)
for r, (a, la, b, lb) in enumerate(rows):
    y = r * (H + LABEL + 20)
    for c, (img, lab) in enumerate(((os.path.join(HERE, a), la), (os.path.join(FIG, b), lb))):
        x = c * (W + 20)
        im = Image.open(img).convert("RGB").resize((W, H))
        out.paste(im, (x, y + LABEL))
        d.text((x + 16, y + 12), lab, font=f, fill=(255, 255, 255))
out.save(os.path.join(HERE, "compare_v2b.jpg"), quality=88)
print("compare_v2b.jpg", out.size)
