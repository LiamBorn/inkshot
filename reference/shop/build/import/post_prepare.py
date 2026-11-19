"""After prepare.py: extra pictures for the import + the runtime template, and the raw import's plan.lua edits.
Extras (final/K_*.png):
  K_SPLAT  the Map Voting voter splat (Figma image c0c1118a, an ALPHA mask) as a white 512 px picture: every splat
           (corner splats + the border splat tinted #49F365, the price splats tinted #FFC25A), upright + Rotation;
  K_FACEF  the Featured price face (R18) with a WHITE body (G = B = R; its black drop shadow kept): tint #FFC25A = the
           original exactly, #1B1B1B = OWNED;  K_FACEC  the same for the card price face (R28);
  K_SELF / K_SELC  the SelectedBuy face (panel + the bold halftone baked in), from the Kit (rotation reset to 0), same
           box as K_FACEF / K_FACEC;
  K_ART    the Featured card's white border + its shadow + the Chronos art as one picture (Kit, capped at 1024);
  K_DISC   the -30 % sticker's panel turned 2 deg (art already turned), white (tint #F3496E).
plan.lua (raw import) edits: the 6 sheet splat pictures -> K_SPLAT boxes (the Splat Shape's own size, centre, turn;
ScaleType Crop is set after the build for the non-square ones); the price faces / SelectedBuy panels -> K_FACEF/C + tint."""
import json, re, sys
import numpy as np
from PIL import Image
sys.path.insert(0, "/Users/liamsantos/.claude/skills/figma-roblox-ui-import/scripts")
from plan_tools import head, get, sub

kit = Image.open("kit.png").convert("RGBA")
def crop(r):   # Kit rect at 1x -> 2x pixels
    x, y, w, h = r
    return kit.crop((2 * x, 2 * y, 2 * (x + w), 2 * (y + h)))
def cap(im, m=1024):
    if max(im.size) <= m: return im
    k = m / max(im.size)
    return im.resize((round(im.size[0] * k), round(im.size[1] * k)), Image.LANCZOS)
def white_body(im):
    a = np.asarray(im.convert("RGBA")).copy()
    a[..., 1] = a[..., 0]; a[..., 2] = a[..., 0]
    return Image.fromarray(a, "RGBA")
def whiten_all(im):
    a = np.asarray(im.convert("RGBA")).copy(); a[..., :3] = 255
    return Image.fromarray(a, "RGBA")

splat = Image.open("raw/c0c1118a.png").convert("RGBA")
alpha = splat.getchannel("A").resize((512, 512), Image.LANCZOS)
ks = Image.new("RGBA", (512, 512), (255, 255, 255, 0)); ks.putalpha(alpha)
out = {"K_SPLAT": ks,
       "K_FACEF": white_body(Image.open("final/R18.png")), "K_FACEC": white_body(Image.open("final/R28.png")),
       "K_SELF": crop([917, 0, 269, 84]), "K_SELC": crop([1194, 0, 206, 66]),
       "K_ART": cap(crop([0, 0, 909, 851])), "K_DISC": whiten_all(crop([1408, 0, 82, 35]))}
for k, im in out.items():
    im.save("final/%s.png" % k)
    print(k, im.size)
# checks: the selected faces share the flat faces' outline (alpha) and the tinted white faces match the originals
def adiff(a, b):
    a = np.asarray(a.convert("RGBA")).astype(float); b = np.asarray(b.convert("RGBA")).astype(float)
    return round(float(np.abs(a[..., 3] - b[..., 3]).mean()), 2), round(float(np.abs(a[..., 3] - b[..., 3]).max()), 1)
print("alpha SelF vs R18", adiff(out["K_SELF"], Image.open("final/R18.png")), "SelC vs R28", adiff(out["K_SELC"], Image.open("final/R28.png")))
for k, src in (("K_FACEF", "R18"), ("K_FACEC", "R28")):
    w = np.asarray(out[k]).astype(float); o = np.asarray(Image.open("final/%s.png" % src).convert("RGBA")).astype(float)
    t = w[..., :3] * np.array([255, 194, 90]) / 255
    m = o[..., 3] > 0
    print(k, "tinted vs original: mean |diff| %.2f max %.1f" % (np.abs(t[m] - o[..., :3][m]).mean(), np.abs(t[m] - o[..., :3][m]).max()))

# ---------------------------------------------------------------- raw import plan edits
lines = [l.strip().rstrip(",") for l in open("plan.lua", encoding="utf-8") if l.strip() and l.strip() not in ("{", "}")]
idx = {head(l)[0]: k for k, l in enumerate(lines)}
GREEN, YELLOW = "{73,243,101}", "{255,194,90}"
def setimg(i, key, tint=None):
    l = lines[idx[i]]
    l = re.sub(r',img="[^"]*"', ',img="%s"' % key, l)
    l = re.sub(r",tint=\{[^}]*\}", "", l)
    if tint: l = l.replace(',img="', ",tint=%s,img=\"" % tint, 1)
    lines[idx[i]] = l
def setbox(i, cx, cy, w, h, r):
    l = lines[idx[i]]
    for k, v in (("cx", cx), ("cy", cy), ("w", w), ("h", h)):
        l = sub(l, k, "%g" % round(v, 2))
    l = re.sub(r",r=[-\d.]+", "", l)
    if abs(r) > 0.01: l = l.replace(",img=", ",r=%g,img=" % round(r, 2), 1) if ",img=" in l else l[:-1] + ",r=%g}" % round(r, 2)
    lines[idx[i]] = l
# corner splats in SplatsBehind (top-left at 886.3, 21.3) and the border splat in Featured (top-left 81.05, 96.95)
for i, (x, y, w, h, r) in {4: (1006, 141, 190, 190, 18), 5: (1866, 200, 104, 104, 0), 6: (1828, 912, 159, 150, -10)}.items():
    setimg(i, "K_SPLAT", GREEN); setbox(i, x - 886.3, y - 21.3, w, h, r)
setimg(25, "K_SPLAT", GREEN); setbox(25, 925 - 81.05, 700 - 96.95, 120, 120, 40)
# price splats in each SelectedBuy (local frame; the panel's top-left = picture centre - picture/2 + Kit anchor offset)
setimg(48, "K_SPLAT", YELLOW); setbox(48, (212.1 - 134.5 + 7) - 3.89, (85 - 42 + 3) + 36.51, 97.83, 95.69, -41.39)
for i in (76, 95, 110, 135, 148, 168):
    setimg(i, "K_SPLAT", YELLOW); setbox(i, (150.9 - 103 + 6.78) - 6.88, (60.8 - 33 + 3) + 25.03, 70, 73.02, -33.57)
# faces and SelectedBuy panels -> the white-bodied faces + yellow
for i in (43, 46): setimg(i, "K_FACEF", YELLOW)
for i in (71, 90, 105, 130, 143, 163, 74, 93, 108, 133, 146, 166): setimg(i, "K_FACEC", YELLOW)
open("plan.lua", "w", encoding="utf-8").write("{\n" + ",\n".join(lines) + "\n}\n")
used = sorted({m for l in lines for m in re.findall(r'img="([^"]+)"', l)}, key=lambda k: (k[0] == "K", int(k[1:]) if k[1:].isdigit() else k))
print("raw import pictures:", len(used), used)
json.dump({"used_by_import": used}, open("import_keys.json", "w"))
