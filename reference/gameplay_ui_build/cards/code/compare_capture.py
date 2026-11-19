"""Compare an Edit-mode capture of the preview (preview_cards.lua) with the board render and the video frames.

  python3 code/compare_capture.py <capture.jpg> <out_prefix>
Writes <out_prefix>_rest_vs_board.png (the rest copy at its board spot beside the board's own weapon panel, both at 2x,
plus their difference) and <out_prefix>_cells.png (every preview cell, labelled), and prints the mean difference.
The capture maps to the 1920 x 1080 design by its own size (1910 x 1080 for a 1132 x 640 viewport)."""
import sys
from PIL import Image, ImageChops, ImageDraw, ImageStat

BOARD = "/Users/liamsantos/Roblox Splatoon/reference/gameplay_ui_plan/figma/board_2214-2339_round3.png"
cap_path, out = sys.argv[1], sys.argv[2]
cap = Image.open(cap_path).convert("RGB")
board = Image.open(BOARD).convert("RGB")
sx, sy = cap.size[0] / 1920, cap.size[1] / 1080


def crop(img, box, k=(1, 1)):
    x0, y0, x1, y1 = box
    return img.crop((round(x0 * k[0]), round(y0 * k[1]), round(x1 * k[0]), round(y1 * k[1])))


PANEL = (1340, 846, 1890, 1046)  # the weapon panel with its glow, board px
a = crop(cap, PANEL, (sx, sy)).resize(((PANEL[2] - PANEL[0]) * 2, (PANEL[3] - PANEL[1]) * 2), Image.LANCZOS)
b = crop(board, PANEL).resize(a.size, Image.LANCZOS)
diff = ImageChops.difference(a, b)
stat = ImageStat.Stat(diff)
mean = sum(stat.mean) / 3
sheet = Image.new("RGB", (a.size[0], a.size[1] * 3 + 60), (20, 20, 20))
d = ImageDraw.Draw(sheet)
for i, (img, label) in enumerate(((a, "Roblox preview (Edit capture)"), (b, "Figma board 2214:2339 (round 3)"), (diff, f"difference (mean {mean:.1f} / 255)"))):
    y = i * (a.size[1] + 20)
    sheet.paste(img, (0, y + 20))
    d.text((6, y + 4), label, fill=(255, 230, 120))
sheet.save(out + "_rest_vs_board.png")
print("rest vs board mean difference", round(mean, 2))

# the cells (centres in board px, as preview_cards.lua places them)
CELLS = [
    ("M7 empty", 330, 130), ("M8 reload 50 %", 950, 130), ("M9 done +0.05 s", 1570, 130),
    ("M9 done +0.35 s", 330, 380), ("M10 switch +0.04 s", 950, 380), ("pistol held", 1570, 380),
    ("D8 empty rifle holstered", 330, 630), ("pad (d-pad badges)", 950, 630), ("W6 refused slot 3 +0.06 s", 1570, 630),
    ("grenade held", 330, 860),
]
W, H = 540, 200
cols = 2
rows = (len(CELLS) + cols - 1) // cols
grid = Image.new("RGB", (W * 2 * cols, (H * 2 + 20) * rows), (20, 20, 20))
g = ImageDraw.Draw(grid)
for n, (label, cx, cy) in enumerate(CELLS):
    box = (cx - 280, cy - 112, cx - 280 + W, cy - 112 + H)
    img = crop(cap, box, (sx, sy)).resize((W * 2, H * 2), Image.LANCZOS)
    x, y = (n % cols) * W * 2, (n // cols) * (H * 2 + 20)
    grid.paste(img, (x, y + 20))
    g.text((x + 6, y + 4), label, fill=(255, 230, 120))
grid.save(out + "_cells.png")
print("cells sheet", grid.size)
