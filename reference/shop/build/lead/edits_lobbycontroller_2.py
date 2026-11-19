"""Lead edit 2 to LobbyController (Shop build, 2026-11-04, asked by shop-systems): StoreResult for gem packs / daily deals
(Kind "Pack" | "Deal") belongs to ShopController and must not reach the bundle card / showroom buttons."""
import json
src = open("code/LobbyController.lua", encoding="utf-8").read()
old = "\telseif kind == \"StoreResult\" then\n\t\tlocal bundleId = if type(info.BundleId) == \"string\" then info.BundleId else nil\n\t\tif info.Action == \"Gift\" then\n"
new = ("\telseif kind == \"StoreResult\" then\n"
"\t\t-- (2026-11-04, Shop build) gem packs and daily deals are the Final Shop's (ShopController reads their StoreResult\n"
"\t\t-- itself): they never touch the bundle card or the showroom's buttons\n"
"\t\tif info.Kind == \"Pack\" or info.Kind == \"Deal\" then\n"
"\t\t\treturn\n"
"\t\tend\n"
"\t\tlocal bundleId = if type(info.BundleId) == \"string\" then info.BundleId else nil\n"
"\t\tif info.Action == \"Gift\" then\n")
assert src.count(old) == 1
out = src.replace(old, new)
open("code/LobbyController.lua", "w", encoding="utf-8").write(out)
json.dump([{"old_string": old, "new_string": new}], open("edits_lobbycontroller_2.json", "w", encoding="utf-8"), ensure_ascii=False)
h = 0
for b in out.encode("utf-8"): h = (h * 31 + b) % 4294967296
print(len(out.encode("utf-8")), h)
