"""uploads.json (owner key -> asset id) for gen_build.py: the reused ids (uploads_base.json, see reuse_check.py and
fix_plan.py) + this import's new uploads (uploads_new.json, file name -> id). Card bodies / the Selected look use the
plan's 2x exports; every splat key the shared voter splat; the wells the full-opacity white well."""
import json, sys
base = json.load(open("uploads_base.json"))
new = json.load(open("uploads_new.json"))
art = json.load(open("art_keys.json"))
owner = json.load(open("pieces.json"))["owner"]
up = dict(base)
up["R1"] = new["well_white.png"]
for key, rar in art["card"].items():
    o = owner[key]
    up[o] = new["sel_Legendary.png"] if rar == "SelLegendary" else new["card_%s.png" % rar]
for k in ("R37", "R40", "R74", "R77", "R80", "R83", "R86", "R89", "R92", "R95"):
    if k + ".png" in new:
        up[k] = new[k + ".png"]
for key in art["splat"]:
    assert up.get(owner[key]) == "rbxassetid://130896131250780", (key, owner[key], up.get(owner[key]))
owners = sorted(set(owner.values()), key=lambda k: int(k[1:]))
missing = [o for o in owners if o not in up]
json.dump({k: up[k] for k in sorted(up, key=lambda k: int(k[1:]))}, open("uploads.json", "w"), indent=1)
print("uploads.json:", len(up), "owners mapped; missing:", missing)
sys.exit(1 if missing else 0)
