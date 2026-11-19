"""Which of this import's prepared pictures (final/) are the same as pictures already uploaded by the 11-04 FinalInventory
import (../final_inventory_figma_export/final + uploads.json) or the 11-05 template art (../final_inventory/build/import/art).
Same size and mean |RGBA diff| < 0.5 / 255 (premultiplied over grey) = reuse that id. Writes reuse.json {key: id}."""
import json
import numpy as np
from PIL import Image
OLD = "../final_inventory_figma_export/"
TPL = "../final_inventory/build/import/art/"
old_up = json.load(open(OLD + "uploads.json"))
tpl_up = json.load(open(TPL + "uploads.json"))
PAIRS = {"R16": "R4", "R17": "R5", "R19": "R7", "R20": "R9", "R21": "R10", "R22": "R11", "R24": "R13", "R33": "R8", "R34": "R8",
         "R41": "R25", "R44": "R30", "R50": "R41", "R53": "R46", "R56": "R51", "R62": "R56", "R65": "R61", "R96": "R78",
         "R97": "R79", "R98": "R80", "R99": "R81", "R100": "R82", "R101": "R83", "R102": "R84", "R104": "R86"}
TINTED = {"R35": ("b159_white", (73, 243, 101)), "R36": ("b159_white", (46, 46, 46)), "R33": ("b159_white", (90, 178, 255))}

def arr(im, grey=(128, 128, 128)):
    bg = Image.new("RGBA", im.size, grey + (255,))
    return np.asarray(Image.alpha_composite(bg, im.convert("RGBA")).convert("RGB"), float)

reuse, rows = {}, []
for new, old in PAIRS.items():
    a = Image.open("final/%s.png" % new).convert("RGBA"); b = Image.open(OLD + "final/%s.png" % old).convert("RGBA")
    if a.size != b.size:
        rows.append((new, old, "size %s vs %s" % (a.size, b.size), None)); continue
    d = np.abs(arr(a) - arr(b)); da = np.abs(np.asarray(a, float)[..., 3] - np.asarray(b, float)[..., 3])
    ok = d.mean() < 0.5 and da.mean() < 0.5
    rows.append((new, old, "mean %.3f max %.0f alpha %.3f" % (d.mean(), d.max(), da.mean()), ok))
    if ok: reuse[new] = old_up[old]
for new, (pic, rgb) in TINTED.items():
    a = Image.open("final/%s.png" % new).convert("RGBA"); b = Image.open(TPL + pic + ".png").convert("RGBA")
    if a.size != b.size:
        rows.append((new, pic, "size %s vs %s" % (a.size, b.size), None)); continue
    bb = np.asarray(b, float).copy(); bb[..., :3] *= np.array(rgb) / 255.0
    b2 = Image.fromarray(np.clip(bb + 0.5, 0, 255).astype("uint8"), "RGBA")
    d = np.abs(arr(a) - arr(b2))
    rows.append((new, pic + " x " + str(rgb), "mean %.3f max %.0f" % (d.mean(), d.max()), d.mean() < 1.0))
for r in rows:
    print("%-5s <- %-28s %-40s %s" % (r[0], r[1], r[2], {True: "REUSE", False: "differs", None: "-"}[r[3]]))
json.dump(reuse, open("reuse.json", "w"), indent=1)
print(len(reuse), "reused")
