"""params.json for the LobbyHUDNew import (Figma 1049:606). Same part names as the 2026-10-12 LobyHUD import, so the
live lobby binder (LobbyController.Screens.LobbyScreen.Hud) recognises the tree.
- Background (mock baseplate) skipped. The two party slots (Group 470 / 471) are rotated 90 degrees in Figma; they are
  skipped here and rebuilt as native frames by the template builder (reference/lobby_hud_new/build/template_v2.lua).
- Bottom Menu is flattened: Bar + Halftone + Grain + Bar Edge become ONE picture (renamed Plate in fix_plan.py); its
  Categories frame is moved into it so the five buttons stay their own parts.
- Button 1 (Loadout) has its Title, badge (Check) and icon nested inside the jelly in Figma: moved up to the button,
  like buttons 2-5.
"""
import json

BTN = ["1050:1147", "1050:1183", "1050:1219", "1050:1255", "1050:1291"]
NAMES = ["LoadoutBtn", "InventoryBtn", "ShopBtn", "GamemodesBtn", "PassBtn"]
BLOB = ["1050:1148", "1050:1184", "1050:1220", "1050:1256", "1050:1292"]
BODY = [("1050:1165", "1050:1166"), ("1050:1201", "1050:1202"), ("1050:1237", "1050:1238"), ("1050:1273", "1050:1274"), ("1050:1309", "1050:1310")]
ICON = ["1050:1182", "1050:1218", "1050:1254", "1050:1290", "1050:1326"]
TITLE = ["1050:1177", "1050:1213", "1050:1249", "1050:1285", "1050:1321"]

rename = {
    "1050:908": "SpawnBtn", "1050:909": "Blob", "1050:934": "Body", "1050:935": "Rim", "1050:952": "Title",
    "1050:723": "Hotbar", "1050:1146": "Categories",
    "1091:2437": "Counter", "1091:2446": "Counter", "1091:2438": "Icon", "1091:2447": "Icon",
    "1049:621": "Version",
}
move = {"1050:952": "1050:908", "1050:1146": "1050:723", "1050:1178": "1050:1147"}
for i, b in enumerate(BTN):
    rename[b] = NAMES[i]
    rename[BLOB[i]] = "Blob"
    rename[BODY[i][0]] = "Body"
    rename[BODY[i][1]] = "Rim"
    rename[ICON[i]] = "Icon"
    rename[TITLE[i]] = "Title"
    move[TITLE[i]] = b
    move[ICON[i]] = b

params = {
    "root": "1049:606",
    "skip": ["1049:607", "1050:1328", "1050:1332", "1050:936", "1050:1167", "1050:1203", "1050:1239", "1050:1275", "1050:1311"],  # + the six empty Shade frames
    "tint": True,
    "cut": ["1050:1145"],
    "flatten": ["1050:723"],
    "keep": ["1050:909"] + BLOB,
    "rename": rename,
    "move": move,
    "scoped": [{"roots": BTN, "map": {"Check": "Badge", "Check/Glyph": "Dot", "Check/Counter": "Count"}}],
    "groups": [
        {"name": "Currency", "members": [], "boxAlso": ["1091:2437", "1091:2438", "1091:2439", "1091:2446", "1091:2447", "1091:2448"]},
        {"name": "Coins", "parent": "Currency", "members": ["1091:2437", "1091:2438", "1091:2439"]},
        {"name": "Gems", "parent": "Currency", "members": ["1091:2446", "1091:2447", "1091:2448"]},
    ],
}
json.dump(params, open("params.json", "w"), indent=1)
print("params.json written:", len(rename), "renames,", len(move), "moves")
