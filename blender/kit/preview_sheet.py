#!/usr/bin/env python3
"""Lay the four render_preview.py pictures of one file out as a single labelled sheet (needs Pillow).

    preview_sheet.py <preview_dir> <tag> "<title>" [out.png]

Reads <preview_dir>/<tag>_side.png, _front.png, _top.png and _rear.png and writes <preview_dir>/<tag>_preview.png
(or out.png): side and front 3/4 on top, top and rear 3/4 underneath, on a dark grey card with the title above.
This is the picture to show the user in the chat.
"""
import os
import sys

from PIL import Image, ImageDraw, ImageFont

CARD, TILE, TEXT, LABEL = (38, 39, 43), (64, 66, 72), (235, 236, 240), (200, 202, 210)
VIEWS = (("side", "Side"), ("front", "Front 3/4"), ("top", "Top"), ("rear", "Rear 3/4"))


def font(size):
    for path in ("/System/Library/Fonts/Helvetica.ttc", "/System/Library/Fonts/SFNS.ttf", "/Library/Fonts/Arial.ttf",
                 "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", "C:/Windows/Fonts/arial.ttf"):
        try:
            return ImageFont.truetype(path, size)
        except OSError:
            continue
    return ImageFont.load_default()


def main():
    if len(sys.argv) < 4:
        print(__doc__)
        return 2
    folder, tag, title = sys.argv[1:4]
    out = sys.argv[4] if len(sys.argv) > 4 else os.path.join(folder, f"{tag}_preview.png")
    tiles = [Image.open(os.path.join(folder, f"{tag}_{v}.png")).convert("RGBA") for v, _ in VIEWS]
    w, h = tiles[0].size
    pad, top = 10, 70
    sheet = Image.new("RGB", (w * 2 + pad * 3, h * 2 + pad * 3 + top), CARD)
    d = ImageDraw.Draw(sheet)
    d.text((pad + 8, 18), title, font=font(36), fill=TEXT)
    for i, (im, (_v, label)) in enumerate(zip(tiles, VIEWS)):
        tile = Image.new("RGBA", (w, h), TILE + (255,))
        tile.alpha_composite(im)
        x, y = pad + (i % 2) * (w + pad), top + pad + (i // 2) * (h + pad)
        sheet.paste(tile.convert("RGB"), (x, y))
        d.text((x + 16, y + 12), label, font=font(24), fill=LABEL)
    sheet.save(out)
    print("wrote", out, sheet.size)
    return 0


if __name__ == "__main__":
    sys.exit(main())
