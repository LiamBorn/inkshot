#!/usr/bin/env python3
"""Cut sheet.png (the Figma art sheet, exported at 2x) into one PNG per layer in layers/.
Pictures over 1024 px (Roblox's image limit) are scaled down. Writes layers/rects.json."""
import json
from PIL import Image

SCALE = 2
RECTS = json.load(open("sheet_rects.json"))
sheet = Image.open("sheet.png").convert("RGBA")
out = {}
for key, (x, y, w, h) in RECTS.items():
    box = (round(x * SCALE), round(y * SCALE), round((x + w) * SCALE), round((y + h) * SCALE))
    piece = sheet.crop(box)
    if max(piece.size) > 1024:
        k = 1024 / max(piece.size)
        piece = piece.resize((max(1, round(piece.width * k)), max(1, round(piece.height * k))), Image.LANCZOS)
    piece.save(f"layers/{key}.png")
    out[key] = piece.size
print(json.dumps(out))
