"""Write a complete build file (no HTTP: staged into Studio, CONTRACT 2.1): code/builder_dd.lua + META + a plan + the
ASSETS table for every picture key the plan uses. R keys resolve through pieces.json's owner (render-noise merges) to
uploads.json or to the reused 11-05 ids (assets_plan.json "reused"); K_ keys to uploads.json / reused.
usage: python3 gen_parts.py <plan.lua> <ScreenName> "<figma>" <out.lua> [DH]"""
import json, re, sys
plan_in, screen, figma, out = sys.argv[1:5]
DH = int(sys.argv[5]) if len(sys.argv) > 5 else 1080
uploads = json.load(open("uploads.json"))
owner = json.load(open("pieces.json"))["owner"]
reused = json.load(open("assets_plan.json"))["reused"]
plan = open(plan_in, encoding="utf-8").read().strip()
keys = sorted(set(re.findall(r'img="([^"]+)"', plan)))
assets, missing = {}, []
for k in keys:
    o = owner.get(k, k)
    a = reused.get(k) or reused.get(o) or uploads.get(k) or uploads.get(o)
    if a: assets[k] = a
    else: missing.append(k)
assert not missing, missing
META = '{Screen="%s",Folder="Drafts",Center=true,Board=true,TextFrames=true,Insets="DeviceSafeInsets",Figma="%s",DW=1920,DH=%d}' % (screen, figma, DH)
lua_assets = "{" + ",".join('%s="%s"' % (k, assets[k]) for k in keys) + "}"
src = open("code/builder_dd.lua", encoding="utf-8").read()
for ph, v in (("__META__", META), ("__PLAN__", plan), ("__ASSETS__", lua_assets)):
    assert src.count(ph) == 1, ph
    src = src.replace(ph, v)
data = src.encode("utf-8")
open(out, "wb").write(data)
h = 0
for b in data: h = (h * 31 + b) % 2**32
json.dump(assets, open(out.replace(".lua", "_assets.json"), "w"), indent=1)
print(out, len(data), "bytes, checksum", h, "|", len(keys), "keys ->", len(set(assets.values())), "assets")
