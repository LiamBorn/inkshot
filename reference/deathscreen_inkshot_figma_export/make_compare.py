"""Stack the Figma render over the Studio preview capture -> compare.jpg (+ a card close-up).
usage: python3 make_compare.py <capture image> <export folder>
The draft's Board is a centred 16:9 box fitted inside the captured viewport (FitWithinMaxSize)."""
import os
import sys

from PIL import Image, ImageDraw

cap_path, folder = sys.argv[1], sys.argv[2]
cap = Image.open(cap_path).convert("RGB")
W, H = cap.size
cap.save(os.path.join(folder, "studio_preview.jpg"), quality=90)

bw, bh = (H * 16 / 9, H) if W / H > 16 / 9 else (W, W * 9 / 16)
bx, by = (W - bw) / 2, (H - bh) / 2
board = cap.crop((round(bx), round(by), round(bx + bw), round(by + bh))).resize((1920, 1080), Image.LANCZOS)

figma = Image.open(os.path.join(folder, "figma_group.png")).convert("RGBA")
fbg = Image.new("RGBA", figma.size, (30, 30, 30, 255))
fbg.alpha_composite(figma)
figma = fbg.convert("RGB").resize((1920, 1080), Image.LANCZOS)

gap = 12
out = Image.new("RGB", (1920, 1080 * 2 + gap), (255, 255, 255))
out.paste(figma, (0, 0))
out.paste(board, (0, 1080 + gap))
d = ImageDraw.Draw(out)
d.text((16, 12), "Figma 1025:583 (group render: mock background + border included)", fill=(255, 255, 0))
d.text((16, 1080 + gap + 12), "Studio Edit preview (Board area of the viewport, scaled to 1920x1080)", fill=(255, 255, 0))
out.save(os.path.join(folder, "compare.jpg"), quality=88)

# close-up of the card (design box 1035, 578, 821 x 411, with a margin)
box = (1000, 545, 1890, 1010)
a, b = figma.crop(box), board.crop(box)
card = Image.new("RGB", (a.size[0], a.size[1] * 2 + gap), (255, 255, 255))
card.paste(a, (0, 0))
card.paste(b, (0, a.size[1] + gap))
card.save(os.path.join(folder, "compare_card.jpg"), quality=90)
print("capture", cap.size, "board", (round(bx), round(by), round(bw), round(bh)), "-> compare.jpg", out.size, "compare_card.jpg", card.size)
