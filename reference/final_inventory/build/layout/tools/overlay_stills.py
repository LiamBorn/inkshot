"""Draws InventoryLayout's boxes (a JSON dump from Studio) over the preview's stills, to check the numbers by eye.

Usage: python3 overlay_stills.py <geo.json> <stills dir> <out dir>
The JSON maps a still's name to { "geo": <InventoryLayout.geometry(...)>, "row": <popupRow(...)>?, "pop": bool }.
Canvas px -> still px per still (the preview's stage / device frames, preview/finalinventory.js FI.device):
  rest_pc       board at 100 %                         rest_tv     board x0.92, centred (title-safe)
  rest_ultra    2520 x 1080 in the ultrawide frame     rest_tablet  1067 x 800 in the tablet frame
  rest_phone    1097 x 507 shown x1.75
"""
import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw

MAPS = {
    # name: (offset x, offset y, scale x, scale y, board offset x inside the device in canvas px)
    "rest_pc": (0.0, 0.0, 1.0, 1.0, 0.0),
    "rest_tv": ((1920 - 1920 * 0.92) / 2, (1080 - 1080 * 0.92) / 2, 0.92, 0.92, 0.0),
    "rest_ultra": ((1920 - 1840) / 2, (1080 - 789) / 2 + 10, 1840 / 2520, 789 / 1080, 300.0),
    "rest_tablet": ((1920 - 1160) / 2, (1080 - 870) / 2 + 10, 1160 / 1067, 870 / 800, 0.0),
    "rest_tablet_pop": ((1920 - 1160) / 2, (1080 - 870) / 2 + 10, 1160 / 1067, 870 / 800, 0.0),
    "rest_phone": (0.0, 0.0, 1920 / 1097, 887 / 507, 0.0),
    "rest_phone_pop": (0.0, 0.0, 1920 / 1097, 887 / 507, 0.0),
}


def main() -> None:
    data = json.loads(Path(sys.argv[1]).read_text())
    stills, out = Path(sys.argv[2]), Path(sys.argv[3])
    out.mkdir(parents=True, exist_ok=True)
    for name, entry in data.items():
        ox, oy, sx, sy, bx = MAPS[name]
        im = Image.open(stills / f"{name}.jpg").convert("RGB")
        dr = ImageDraw.Draw(im)
        geo = entry["geo"]
        pins = geo.get("Pins", {"Left": 0, "Right": 0})

        def rect(b, color, width=3, dx=0.0):
            x0 = ox + (bx + b["X"] + dx) * sx
            y0 = oy + b["Y"] * sy
            dr.rectangle([x0, y0, x0 + b["W"] * sx, y0 + b["H"] * sy], outline=color, width=width)

        for c in geo["Cards"]:
            rect(c, (0, 255, 255))
        for s in geo["Splats"]:
            cx, cy = ox + (bx + s["CX"]) * sx, oy + s["CY"] * sy
            r = 6
            dr.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(255, 0, 255))
            rect(s, (255, 0, 255), 2)
        g = geo["Grid"]
        rect(g, (60, 60, 255), 2)
        rect(geo["Back"], (255, 255, 0), 3, pins["Left"])
        rect(geo["TopBar"], (255, 255, 255), 2, pins["Left"])
        for key in ("Coins", "Gems"):
            cur = geo[key]
            for part, col in (("Hold", (255, 160, 0)), ("Plus", (255, 255, 0)), ("Icon", (0, 255, 0))):
                rect(cur[part], col, 2, pins["Right"])
        if entry.get("pop"):
            P = geo["Popup"]
            rect(P, (255, 255, 0), 3)
            row = entry["row"]
            for key in ("Contents", "Desc"):
                if row.get(key):
                    b = row[key]
                    rect({"X": P["X"] + b["X"], "Y": P["Y"] + b["Y"], "W": b["W"], "H": b["H"]}, (90, 178, 255), 3)
            for b in row["Open"]:
                rect({"X": P["X"] + b["X"], "Y": P["Y"] + b["Y"], "W": b["W"], "H": b["H"]}, (73, 243, 101), 3)
        im.save(out / f"{name}_overlay.jpg", quality=88)
        print("wrote", out / f"{name}_overlay.jpg")


if __name__ == "__main__":
    main()
