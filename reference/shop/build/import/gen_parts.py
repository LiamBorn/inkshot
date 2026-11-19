"""Write the pieces the Studio run joins with the staged builder (no HTTP): code/plan_import.lua (the PLAN table),
assets_import.lua (the ASSETS table for every key the plan uses) and assets.json. Like gen_build.py, but keys may be
K_* extras. usage: python3 gen_parts.py <plan.lua> <out plan> <out assets.lua>"""
import json, re, sys
plan_in, plan_out, assets_out = sys.argv[1:4]
uploads = json.load(open("uploads.json"))
owner = json.load(open("pieces.json"))["owner"]
src = open(plan_in, encoding="utf-8").read().strip()
keys = sorted(set(re.findall(r'img="([^"]+)"', src)))
missing = [k for k in keys if owner.get(k) not in uploads]
assert not missing, missing
assets = {k: uploads[owner[k]] for k in keys}
open(plan_out, "w", encoding="utf-8").write(src + "\n")
lua = "{" + ",".join('%s="%s"' % (k, assets[k]) for k in keys) + "}"
open(assets_out, "w").write(lua)
data = (src + "\n").encode("utf-8"); h = 0
for b in data: h = (h * 31 + b) % 2**32
print(plan_out, len(data), "bytes, checksum", h, "|", len(keys), "picture keys ->", len(set(assets.values())), "assets")
