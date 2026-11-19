"""After prepare.py (shop2-import 2026-11-11): the raw import's plan.lua edits, the extra K_ pictures, and the key ->
asset table (reused 11-05 ids + what still has to be uploaded).

Plan edits (plan.lua -> plan_import.lua):
- Pattern / PatternLower added after BaseColor: K_PAT = 11-05's R1 (78746194294985; Figma render matches, 0.03 / 255),
  1920 x 1080 each (the two halves are identical in Figma);
- every splat -> K_SPLAT (the white 512 px splat, 11-05) tinted, at its Figma mask rect (own size + turn): the six
  corner splats, the border splat, the x5 count splat (green #49F365), the price splats in every SelectedBuy (yellow
  #FFC25A; cards turn -33.57 inside the -2.15 group = Figma's 35.72, Featured -41.39 inside -2 = 43.39);
- price faces: Featured BuyBtn.Face + SelectedBuy.Panel -> K_FACEF (11-05 white-bodied face, matches 0.08 / 255) tinted
  #FFC25A; the cards' faces + selected panels (163.2 wide, new) -> K_FACEC2 = white_body(R18) tinted #FFC25A
  (R19 = R18's shape, 0.13 / 255).
Extras (final/): K_FACEC2, K_SELC2 (the Kit's card selected face, halftone baked), and the template's Kit pictures
(capped at 1024): K_Plate_* / K_Face_* / K_PlateWide_* / K_FaceWide_* (5 rarities), K_FeatBase, K_FeatPanel,
K_FeatPanelMask, K_TagLegendary.
Reuse: 19 pictures equal 11-05 uploads (reuse_candidates.json, all < 0.2 / 255) + K_PAT, K_SPLAT, K_FACEF, K_SELF."""
import json, re, sys
import numpy as np
from PIL import Image
sys.path.insert(0, "/Users/liamsantos/.claude/skills/figma-roblox-ui-import/scripts")
from plan_tools import head, get, sub

OLD_IDS = json.load(open("/Users/liamsantos/Roblox Splatoon/reference/shop/build/import/uploads.json"))
reuse = json.load(open("reuse_candidates.json"))                    # new key -> old key
ASSET = {k: OLD_IDS[v] for k, v in reuse.items()}
ASSET.update({"K_PAT": OLD_IDS["R1"], "K_SPLAT": OLD_IDS["K_SPLAT"], "K_FACEF": OLD_IDS["K_FACEF"], "K_SELF": OLD_IDS["K_SELF"]})

def cap(im, m=1024):
    if max(im.size) <= m:
        return im
    k = m / max(im.size)
    return im.resize((round(im.size[0] * k), round(im.size[1] * k)), Image.LANCZOS)
def white_body(im):
    a = np.asarray(im.convert("RGBA")).copy()
    a[..., 1] = a[..., 0]; a[..., 2] = a[..., 0]
    return Image.fromarray(a, "RGBA")

extras = {"K_FACEC2": white_body(Image.open("final/R18.png")), "K_SELC2": Image.open("kit/K_SelCard.png")}
for r in ("Common", "Uncommon", "Rare", "Epic", "Legendary"):
    for p in ("Plate", "Face", "PlateWide", "FaceWide"):
        extras["K_%s_%s" % (p, r)] = cap(Image.open("kit/K_%s_%s.png" % (p, r)))
for k in ("K_FeatBase", "K_FeatPanel", "K_FeatPanelMask", "K_TagLegendary"):
    extras[k] = cap(Image.open("kit/%s.png" % k))
for k, im in extras.items():
    im.save("final/%s.png" % k)

# ---------------------------------------------------------------- raw import plan edits
lines = [l.strip().rstrip(",") for l in open("plan.lua", encoding="utf-8") if l.strip() and l.strip() not in ("{", "}")]
idx = {head(l)[0]: k for k, l in enumerate(lines)}
GREEN, YELLOW = "{73,243,101}", "{255,194,90}"
def setimg(i, key, tint=None):
    l = lines[idx[i]]
    l = re.sub(r',img="[^"]*"', ',img="%s"' % key, l)
    l = re.sub(r",tint=\{[^}]*\}", "", l)
    if tint:
        l = l.replace(',img="', ",tint=%s,img=\"" % tint, 1)
    lines[idx[i]] = l
def setbox(i, cx, cy, w, h, r):
    l = lines[idx[i]]
    for k, v in (("cx", cx), ("cy", cy), ("w", w), ("h", h)):
        l = sub(l, k, "%g" % round(v, 2))
    l = re.sub(r",r=[-\d.]+", "", l)
    if abs(r) > 0.01:
        l = l.replace(",img=", ",r=%g,img=" % round(r, 2), 1)
    lines[idx[i]] = l
def find(name, img):
    return [head(l)[0] for l in lines if head(l)[3] == name and ('img="%s"' % img) in l]

# corner splats (SplatsBehind's box starts at 4.3, 21.3), Roblox rotation = -Figma
SB = (4.3, 21.3)
for i, (x, y, w, h, fr) in {3: (1006, 141, 190, 190, -18), 4: (1866, 200, 104, 104, 0), 5: (1828, 912, 159, 150, 10),
                            6: (124, 1221, 190, 190, -18), 7: (1866, 1280, 104, 104, 0), 8: (1828, 1992, 159, 150, 10)}.items():
    setimg(i, "K_SPLAT", GREEN); setbox(i, x - SB[0], y - SB[1], w, h, -fr)
setimg(429, "K_SPLAT", GREEN); setbox(429, 925 - 81.05, 700 - 96.95, 120, 120, 40)          # border splat (Featured box 81.05, 96.95)
setimg(184, "K_SPLAT", GREEN); setbox(184, 1605.46 - 1557.6, 581.85 - 534, 83.42, 81.78, -10.41)   # x5 (CountSplat box 1557.6, 534)
cards_splat = find("SplatBuy", "R21")
for i in cards_splat:
    l = lines[idx[i]]
    setimg(i, "K_SPLAT", YELLOW); setbox(i, get(l, "cx"), get(l, "cy"), 70, 73.02, -33.57)
l = lines[idx[452]]
setimg(452, "K_SPLAT", YELLOW); setbox(452, get(l, "cx"), get(l, "cy"), 97.83, 95.69, -41.39)
# price faces
for i in (447, 450):
    setimg(i, "K_FACEF", YELLOW)
faces = find("Face", "R18") + find("Panel", "R19") + find("Panel", "R29")     # R29 = R19 (render-noise merge)
for i in faces:
    setimg(i, "K_FACEC2", YELLOW)
# patterns after BaseColor
pat = ['{i=580,p=0,k="L",n="Pattern",img="K_PAT",cx=960,cy=540,w=1920,h=1080}',
       '{i=581,p=0,k="L",n="PatternLower",img="K_PAT",cx=960,cy=1620,w=1920,h=1080}']
lines = lines[:idx[1] + 1] + pat + lines[idx[1] + 1:]
src = "{\n" + ",\n".join(lines) + "\n}\n"
open("code/plan_import.lua", "w", encoding="utf-8").write(src)
data = src.encode("utf-8"); h = 0
for b in data:
    h = (h * 31 + b) % 2**32
used = sorted(set(re.findall(r'img="([^"]+)"', src)))
need = [k for k in used if k not in ASSET]
json.dump({"reused": ASSET, "raw_import_keys": used, "raw_import_to_upload": need}, open("assets_plan.json", "w"), indent=1)
print("code/plan_import.lua", len(data), "bytes, checksum", h, "| splats", len(cards_splat) + 9, "| faces", len(faces) + 2)
print("raw import uses", len(used), "keys; reused", len([k for k in used if k in ASSET]), "; to upload", len(need), need)
