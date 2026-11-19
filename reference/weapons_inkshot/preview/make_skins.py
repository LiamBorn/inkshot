# Makes the skin pictures and the SKINS table of the preview from the game's own skin list.
#   source: the place copy's Shared/Config/CrateConfig.lua (48 crate skins: item, name, rarity, Ivory / Dark colour and
#           material) + ItemCatalog's 2 TEST BUNDLE skins (Koi; their real looks are models, so the colours here are a guess)
#   writes: art/skins/<SkinId>.webp (the gun render recoloured: its light half takes the Ivory colour, its dark half the
#           Dark colour, shaded by the render's own light, plus a simple material effect) and the SKINS block of src/data.js
# Run: python3 preview/make_skins.py   (then python3 preview/build.py)
import os, re
import numpy as np
from PIL import Image, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "../../final_gameplay_hud/build/cleanup/dump/stage3/src/ReplicatedStorage/Shared/Config/CrateConfig.lua")
OUT = os.path.join(HERE, "art/skins")
os.makedirs(OUT, exist_ok=True)

# crates in file order, each with its skin rows (CrateConfig DEFS)
text = open(SRC, encoding="utf-8").read()
crates = []
for m in re.finditer(r'Id = "(\w+)", DisplayName = "([^"]+)", ShortName = "([^"]+)"(.*?)\n\t\t\},\n\t\},', text, re.S):
    rows = re.findall(r'\{ "(\w+)", "([^"]+)", "(\w+)", look\("(#\w+)", "(#\w+)"(?:, "(\w+)")?(?:, "(\w+)")? *\) \}', m.group(4))
    crates.append({"id": m.group(1), "name": m.group(2), "short": m.group(3), "rows": rows})
assert [c["id"] for c in crates] == ["StreetPaint", "NeonArcade", "CosmicVault", "KoiCrate"], [c["id"] for c in crates]
assert all(len(c["rows"]) == 12 for c in crates), [len(c["rows"]) for c in crates]
CARD = {"StreetPaint": "STREET PAINT", "NeonArcade": "NEON ARCADE", "CosmicVault": "COSMIC VAULT", "KoiCrate": "KOI CRATE"}

skins = []  # (itemId, skinId, name, rarity, sortOrder, source card label, source button text, ivory, dark, matI, matD)
for item in ["InkAK", "InkPistol"]:  # ItemCatalog SKINS: the TEST BUNDLE's Koi skins (SortOrder 1)
    skins.append((item, item + "_Koi", "Koi", "Legendary", 1, "BUNDLE", "IN TEST BUNDLE", "#FFF4E6", "#E8322C", "Foil", "SmoothPlastic"))
for order, c in enumerate(crates, 1):
    for index, (item, name, rar, ivory, dark, mi, md) in enumerate(c["rows"], 1):
        sid = item + "_" + re.sub(r"[\s\-]", "", name)
        skins.append((item, sid, name, rar, 100 + (order - 1) * 20 + index, CARD[c["id"]], "IN " + c["name"].upper(), ivory, dark, mi or "SmoothPlastic", md or "SmoothPlastic"))

def hex3(h):
    return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)], float) / 255

def recolour(item, ivory, dark, mi, md):
    im = np.asarray(Image.open(os.path.join(HERE, "art/guns", item + ".png")).convert("RGBA")).astype(float) / 255
    rgb, a = im[..., :3], im[..., 3]
    L = rgb @ np.array([0.299, 0.587, 0.114])
    t = np.clip((L - 0.42) / 0.2, 0, 1); t = t * t * (3 - 2 * t)            # 0 = the Dark half, 1 = the Ivory half
    sd = np.clip(L / 0.27, 0.25, 1.45)                                     # the render's light on each half
    si = np.clip(L / 0.84, 0.55, 1.12)
    h, w = L.shape
    yy, xx = np.mgrid[0:h, 0:w].astype(float)
    def part(col, shade, mat):
        if mat == "Neon": shade = 0.92 + 0.12 * (shade - 1)                 # lit from inside: hardly any shading
        if mat == "Metal": shade = 0.55 + (shade - 0.75) * 1.6
        if mat == "Foil": shade = shade * (0.86 + 0.26 * np.sin((xx * 0.9 + yy * 0.55) / 18.0))
        if mat == "Glass": shade = 0.35 + 0.75 * shade
        if mat in ("Slate", "Wood", "Fabric", "DiamondPlate"):
            rng = np.random.default_rng(7)
            if mat == "Wood": tex = np.sin(yy / 2.2 + 3 * np.sin(xx / 37)) * 0.06
            elif mat == "Fabric": tex = (np.sin(xx * 1.6) * np.sin(yy * 1.6)) * 0.05
            elif mat == "DiamondPlate": tex = (np.abs(((xx + yy) % 14) - 7) < 1.2) * 0.12 - 0.04
            else: tex = np.asarray(Image.fromarray((rng.random((h // 6 + 1, w // 6 + 1)) * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC), float) / 255 * 0.14 - 0.07
            shade = shade + tex
        s = shade[..., None]
        out = np.where(s <= 1, col * s, col + (1 - col) * np.clip(s - 1, 0, 1))
        if mat == "Glass": out = out * 0.8 + 0.2
        return np.clip(out, 0, 1)
    out = part(hex3(dark), sd, md) * (1 - t[..., None]) + part(hex3(ivory), si, mi) * t[..., None]
    res = np.dstack([out, a])
    img = Image.fromarray((res * 255).astype(np.uint8), "RGBA")
    for mat, col, mask in ((md, dark, 1 - t), (mi, ivory, t)):              # neon parts glow onto what's around them
        if mat != "Neon": continue
        m = Image.fromarray((np.clip(mask * a, 0, 1) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(7))
        glow = Image.new("RGBA", img.size, tuple(int(v * 255) for v in hex3(col)) + (0,)); glow.putalpha(m.point(lambda v: int(v * 0.85)))
        img = Image.alpha_composite(glow, img)
    return img

for (item, sid, name, rar, so, card, btn, ivory, dark, mi, md) in skins:
    recolour(item, ivory, dark, mi, md).save(os.path.join(OUT, sid + ".webp"), "WEBP", quality=86, method=6)

# the SKINS block of src/data.js: Default first, then the catalog order (SortOrder); owned / NEW are examples
OWNED = {"InkAK_Chalk", "InkAK_RicePaper", "InkPistol_PrimerGrey", "InkPistol_Stencil", "InkShotgun_TrafficCone"}
NEW = {"InkAK_Chalk"}
lines = ["// <skins> generated by preview/make_skins.py from CrateConfig.lua + ItemCatalog SKINS (do not edit by hand)", "export const SKINS = {"]
for item in ["InkAK", "InkBurstRifle", "InkShotgun", "InkSniper", "InkPistol", "InkRPG"]:
    rows = sorted([s for s in skins if s[0] == item], key=lambda s: s[4])
    lines.append(f"  {item}: [")
    lines.append(f'    K("Default", "Default", "common", true, null, null, "guns/{item}.png", ""),')
    for (it, sid, name, rar, so, card, btn, ivory, dark, mi, md) in rows:
        mat = mi if mi == md else f"{mi} / {md}"
        lines.append(f'    K("{sid}", "{name}", "{rar.lower()}", {"true" if sid in OWNED else "false"}, "{card}", "{btn}", "skins/{sid}.webp", "{mat}"{", true" if sid in NEW else ""}),')
    lines.append("  ],")
lines += ["};", "// </skins>"]
data_path = os.path.join(HERE, "src/data.js")
src = open(data_path, encoding="utf-8").read()
block = "\n".join(lines)
if "// <skins>" in src:
    src = re.sub(r"// <skins>.*?// </skins>", lambda _: block, src, flags=re.S)
else:
    src = re.sub(r"export const SKINS = \{.*?\n\};", lambda _: block, src, flags=re.S)
open(data_path, "w", encoding="utf-8").write(src)
print(len(skins), "skins;", sum(os.path.getsize(os.path.join(OUT, f)) for f in os.listdir(OUT)) // 1024, "KB of pictures")
