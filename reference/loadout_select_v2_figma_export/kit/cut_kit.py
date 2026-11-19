"""Cut the Figma Kit export (TEMP page frame, 2x, transparent) into the runtime card-kit pictures.

KitBottom is the import's R1 (the normal card's bottom band) with its colour made white: the band's gradient is
opaque, so the alpha is the shape, and the template's UIGradient puts the rarity colours back.
"""
from PIL import Image
import numpy as np, os
os.chdir(os.path.dirname(os.path.abspath(__file__)))
RECTS = """NormPattern 0 0 127 119
SelFill 137 0 119 120
SelBottom 266 0 119 120
SelPattern 395 0 119 120
SelLightning 524 0 119 120
SelShine 653 0 119 120
Padlock 782 0 28 34
Coin 820 0 22 22"""
sheet = Image.open("kit_sheet.png").convert("RGBA")
print("kit sheet", sheet.size)
os.makedirs("final", exist_ok=True)
for line in RECTS.splitlines():
    name, x, y, w, h = line.split()
    x, y, w, h = (int(v) * 2 for v in (x, y, w, h))
    im = sheet.crop((x, y, x + w, y + h))
    a = np.array(im)
    print(name, im.size, "alpha max", a[..., 3].max(), "rgb min where alpha>200:", a[a[..., 3] > 200][:, :3].min(axis=0) if (a[..., 3] > 200).any() else None)
    im.save("final/Kit" + name + ".png")
r1 = np.array(Image.open("../final/R1.png").convert("RGBA"))
r1[..., :3] = 255
Image.fromarray(r1).save("final/KitBottom.png")
print("KitBottom", r1.shape)
