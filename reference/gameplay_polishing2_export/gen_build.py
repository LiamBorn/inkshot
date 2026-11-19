"""Writes build.lua: ../figma_import/builder.lua with this screen's META, plan.lua and the asset ids
(uploads.json: one id per uploaded piece; pieces.json: which piece each picture uses)."""
import json

META = ('{Screen="GameplayPolishingScreen2",Folder="Drafts",Center=true,TextFrames=true,'
        'Insets="DeviceSafeInsets",Figma="Splatoon UI › Gameplay HUD › Gameplay Polishing (538:2173)"}')
uploads = json.load(open("uploads.json"))
owner = json.load(open("pieces.json"))["owner"]
assets = {k: uploads[v] for k, v in owner.items()}
json.dump(assets, open("assets.json", "w"), indent=1)
lua_assets = "{" + ",".join(f'{k}="{assets[k]}"' for k in sorted(assets, key=lambda k: int(k[1:]))) + "}"
src = open("../figma_import/builder.lua", encoding="utf-8").read()
for placeholder, value in (("__META__", META), ("__PLAN__", open("plan.lua", encoding="utf-8").read().strip()), ("__ASSETS__", lua_assets)):
    assert src.count(placeholder) == 1, placeholder
    src = src.replace(placeholder, value)
data = src.encode("utf-8")
open("build.lua", "wb").write(data)
h = 0
for b in data:
    h = (h * 31 + b) % 2**32
print("build.lua", len(data), "bytes, checksum", h)
