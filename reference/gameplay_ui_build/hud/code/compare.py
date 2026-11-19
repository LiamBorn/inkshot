"""Side-by-side crops: an Edit capture of the FinalV5 preview vs the board render (board_2214-2339_round3.png).
usage: python3 -I compare.py <capture.jpg> <out.png>
The capture is scaled to 1920 wide (the HUD is laid out by the screen's scale; the viewport is ~16:9), then each region is
cut from both and stacked: capture on top, board below (the board's pill sits outside the group, so the board's pill crop
is the preview's quick_utility art for reference)."""
import sys
from PIL import Image, ImageDraw

cap_path, out_path = sys.argv[1], sys.argv[2]
ROOT = "/Users/liamsantos/Roblox Splatoon/reference/gameplay_ui_plan"
board = Image.open(ROOT + "/figma/board_2214-2339_round3.png").convert("RGB")
cap = Image.open(cap_path).convert("RGB")
k = 1920 / cap.width
cap = cap.resize((1920, round(cap.height * k)), Image.LANCZOS)
dy = (cap.height - 1080) / 2  # a capture taller / shorter than 16:9: the HUD's sections are laid out on the screen's scale

REGIONS = [
    ("health bar", (10, 900, 430, 1060)),
    ("abilities + badges", (760, 880, 1160, 1070)),
    ("quick pill", (1700, 800, 1890, 890)),
    ("status row", (1400, 30, 1880, 90)),
]
tiles = []
for name, (x0, y0, x1, y1) in REGIONS:
    sy0, sy1 = (y0 / 1080) * cap.height, (y1 / 1080) * cap.height
    a = cap.crop((x0, round(sy0), x1, round(sy1))).resize((x1 - x0, y1 - y0))
    b = board.crop((x0, y0, x1, y1))
    if name == "quick pill":
        pill = Image.open(ROOT + "/preview/art/quick_utility.png").convert("RGBA")
        bg = board.crop((x0, y0, x1, y1)).convert("RGBA")
        bg.alpha_composite(pill, (1720 - x0, 823 - y0))
        b = bg.convert("RGB")
    w, h = x1 - x0, y1 - y0
    tile = Image.new("RGB", (w, 2 * h + 18), (20, 20, 24))
    tile.paste(a, (0, 18))
    tile.paste(b, (0, 18 + h))
    ImageDraw.Draw(tile).text((4, 3), name + "  (top: Studio, bottom: board)", fill=(255, 255, 255))
    tiles.append(tile)
W = sum(t.width for t in tiles) + 10 * (len(tiles) - 1)
H = max(t.height for t in tiles)
sheet = Image.new("RGB", (W, H), (10, 10, 12))
x = 0
for t in tiles:
    sheet.paste(t, (x, 0))
    x += t.width + 10
scale = min(1.0, 1900 / W)
if scale < 1:
    sheet = sheet.resize((round(W * scale), round(H * scale)), Image.LANCZOS)
sheet.save(out_path)
print(out_path, sheet.size, "capture", Image.open(cap_path).size)
