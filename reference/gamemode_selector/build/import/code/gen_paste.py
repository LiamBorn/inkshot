"""Fill build_selector.lua's __ASSETS__ / __BUILT__ from uploads.json -> build_selector.paste.lua (+ checksum).

uploads.json maps the picture file (final/<name>.png) to its rbxassetid; the 10-19 uploads and the game's own art are
listed here (reference/gamemodes_figma_export/uploads.json, InkSplat.Art.Splats).
"""
import json, os, sys, datetime

HERE = os.path.dirname(os.path.abspath(__file__))
IMPORT = os.path.dirname(HERE)
up = json.load(open(os.path.join(IMPORT, "uploads.json")))
NEW = {  # builder key -> picture uploaded by this import
    "SelCTF": "sel_ctf", "SelTDM": "sel_tdm", "SelFFA": "sel_ffa", "SelSquare": "sel_square", "Rays": "rays_full",
    "Splat": "splat_white", "Star": "star_white", "Glow": "glow_radial", "Shadow": "card_shadow", "Baseplate": "baseplate",
    "GlowRing": "glow_ring",
}
OLD = {  # reused: 10-19 Gamemodes import (reference/gamemodes_figma_export/uploads.json) and the game's InkSplat art
    "Clouds": "rbxassetid://80331364043648",      # R18
    "CloudsTDM": "rbxassetid://82500654448681",   # R25
    "LongGun": "rbxassetid://137136207269620",    # R19
    "Pistol": "rbxassetid://82916536559845",      # R20
    "Pistol2": "rbxassetid://132416914859675",    # R21 (final_v2)
    "Grain": "rbxassetid://131313175838890",      # R22
    "GrainTDM": "rbxassetid://119896586600626",   # R32
    "Halftone": "rbxassetid://80223874150265",    # R23
    "TdmYellow": "rbxassetid://82069570327093",   # R28
    "TdmPurple": "rbxassetid://137747712409184",  # R30
    "Ffa1": "rbxassetid://84976773517075",        # R40
    "Ffa2": "rbxassetid://102323029603763",       # R41
    "Ffa3": "rbxassetid://91802441304323",        # R42
    "Ffa4": "rbxassetid://125679347162173",       # R43
    "Sample": "rbxassetid://132848446092332",     # R46 = Figma `image 2` (3defc764)
    "Plus": "rbxassetid://80049929443490",        # R47
    "InkSplat1": "rbxassetid://100490368720940",  # Client.UI.InkSplat.Art.Splats[1]
    "InkSplat4": "rbxassetid://109015510302567",  # Client.UI.InkSplat.Art.Splats[4]
}
assets = dict(OLD)
missing = []
for k, f in NEW.items():
    v = up.get(f)
    if not v:
        missing.append(f)
    assets[k] = v or ""
if missing:
    sys.exit("missing uploads: " + ", ".join(missing))
lua = "{\n" + "".join(f'\t{k} = "{v}",\n' for k, v in sorted(assets.items())) + "}"
src = open(os.path.join(HERE, "build_selector.lua")).read()
built = "gs-import " + datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%MZ") + " (Figma 1761:1111, CONTRACT §4 + Figma geometry)"
out = src.replace("__ASSETS__", lua).replace("__BUILT__", built)
# drop full-line comments (shorter paste); keep everything else byte-exact
lines = [l for l in out.split("\n") if not l.lstrip().startswith("--")]
out = "\n".join(lines)
b = out.encode("utf-8")
h = 0
for c in b:
    h = (h * 31 + c) % 4294967296
open(os.path.join(HERE, "build_selector.paste.lua"), "w").write(out)
print(len(b), h)
