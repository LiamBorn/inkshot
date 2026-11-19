"""shop-controller's proposed LobbyController edits (Shop build D8, 2026-11-04): LobbyController:OpenShowroom (the Shop's
Inspect) + closeRoom's return to the Shop. Checked against the lead's code/LobbyController.lua: each old string once."""
import json, sys
base = sys.argv[1]
src = open(base, encoding="utf-8").read()
edits = [
    {
        "old_string": "\t-- (2026-10-15) a try-out room goes back to the Weapons screen as it was (no open wipe), never to a bundle card\n\tlocal tryOut = room:GetState().TryOut == true\n",
        "new_string": "\t-- (2026-10-15) a try-out room goes back to the Weapons screen as it was (no open wipe), never to a bundle card.\n\t-- (2026-11-04, Shop build D8) a room the Shop opened (LobbyController:OpenShowroom), a bundle room too, goes back to\n\t-- the Shop the same way: no bundle card (a module field, not a local: 194 / 200 top-level locals)\n\tlocal fromShop = (LobbyController :: any).RoomFromShop == true\n\tlocal tryOut = room:GetState().TryOut == true or fromShop\n",
    },
    {
        "old_string": "\t\t\tif backToCard and not tryOut and cardBundle ~= nil and cardAllowed() then\n\t\t\t\topenCard(cardBundle)\n\t\t\tend\n\t\t\ttask.defer(apply, true)\n",
        "new_string": "\t\t\tif backToCard and not tryOut and cardBundle ~= nil and cardAllowed() then\n\t\t\t\topenCard(cardBundle)\n\t\t\tend\n\t\t\tif fromShop then\n\t\t\t\t(LobbyController :: any).RoomFromShop = nil\n\t\t\tend\n\t\t\ttask.defer(apply, true)\n",
    },
    {
        "old_string": "\tapply(nil)\nend\n\nreturn LobbyController\n",
        "new_string": "\tapply(nil)\nend\n\n--[[\n\t(2026-11-04, Shop build D8; reference/shop/build/CONTRACT.md §4.6) the Shop's Inspect (ShopController:InspectItem): the\n\tshowroom over the shown screen, on a bundle (request.BundleId: the bundle room with its buy / gift buttons) or on one item\n\t(request.ItemId [+ SkinId, Name]: a try-out, as the Weapons screen's PREVIEW, Showroom.tryOutBundle). Leaving it comes\n\tback to the Shop as it was, never to the bundle card (closeRoom reads LobbyController.RoomFromShop). true = it opens.\n]]\nfunction LobbyController:OpenShowroom(request: { [string]: any }): boolean\n\tif type(request) ~= \"table\" or cardOpen or roomOpen then\n\t\treturn false\n\tend\n\tlocal target: any = nil\n\tif type(request.BundleId) == \"string\" then\n\t\ttarget = BundleCatalog.get(request.BundleId)\n\telseif type(request.ItemId) == \"string\" then\n\t\tlocal name = if type(request.Name) == \"string\" then request.Name else Common.itemName(request.ItemId, catalog)\n\t\ttarget = Showroom.tryOutBundle(request.ItemId, if type(request.SkinId) == \"string\" then request.SkinId else nil, name)\n\tend\n\tif target == nil then\n\t\treturn false\n\tend\n\t(LobbyController :: any).RoomFromShop = true\n\tlocal index = if type(request.Index) == \"number\" then request.Index else nil\n\tif not openRoom(target, index, if type(request.Mode) == \"string\" then request.Mode else nil) then\n\t\t(LobbyController :: any).RoomFromShop = nil\n\t\treturn false\n\tend\n\treturn true\nend\n\nreturn LobbyController\n",
    },
]
for e in edits:
    n = src.count(e["old_string"])
    assert n == 1, (n, e["old_string"][:80])
out = src
for e in edits:
    out = out.replace(e["old_string"], e["new_string"], 1)
json.dump(edits, open("lobbycontroller_showroom.json", "w", encoding="utf-8"), indent=1, ensure_ascii=False)
open("LobbyController.after_showroom.lua", "w", encoding="utf-8").write(out)
print("ok", len(src.encode()), "->", len(out.encode()))
