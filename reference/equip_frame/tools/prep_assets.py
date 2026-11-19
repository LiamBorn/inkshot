# Builds the equip-frame preview's backdrops from earlier exports (all inputs are this project's own files).
# - bg_arena*.jpg: clean third-person arena shots (hud_redesign/preview/assets_src)
# - border_white.png / border_shine.png: the live death screen border (deathscreen_export/tint tiles, 3x3 at 960x540,
#   empty centre) merged into one 1920x1080 white tint layer + one untinted shine layer
# - splat_white.png / splat_shine.png / droplet_white.png: the SPLATTED BY card's jelly splat and droplet
import os, json, shutil
from PIL import Image

REF = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(REF, "equip_frame", "preview", "art")
os.makedirs(OUT, exist_ok=True)

for i in (1, 2):
    src = os.path.join(REF, "hud_redesign", "preview", "assets_src", f"bg_third_person_{i}.jpg")
    Image.open(src).convert("RGB").save(os.path.join(OUT, f"bg_arena{i}.jpg"), quality=86)

tint = os.path.join(REF, "deathscreen_export", "tint")
man = json.load(open(os.path.join(tint, "manifest.json")))
for layer in ("tint", "shine"):
    full = Image.new("RGBA", (2880, 1620), (255, 255, 255, 0))
    for r in range(3):
        for c in range(3):
            key = f"r{r}c{c}"
            if key not in man:
                continue
            tile = Image.open(os.path.join(tint, man[key][layer])).convert("RGBA")
            full.alpha_composite(tile, (c * 960, r * 540))
    full = full.resize((1920, 1080), Image.LANCZOS)
    full.save(os.path.join(OUT, "border_white.png" if layer == "tint" else "border_shine.png"), optimize=True)

for name in ("Splat", "Droplet"):
    for layer in ("tint", "shine"):
        im = Image.open(os.path.join(tint, man[name][layer])).convert("RGBA")
        im.save(os.path.join(OUT, f"{name.lower()}_{'white' if layer == 'tint' else 'shine'}.png"), optimize=True)
print("ok", sorted(os.listdir(OUT)))
