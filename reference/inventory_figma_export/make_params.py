"""Writes params.json for ../figma_import/planner.js (Figma "Inventory" 797:159 on Gameplay HUD)."""
import json

ROWS_GRID = {"797:614": [("797:547", "797:520"), ("797:584", "797:585"), ("797:590", "797:591"),
                         ("797:596", "797:597"), ("797:602", "797:603"), ("797:608", "797:609")],
             "797:615": [("797:616", "797:617"), ("797:622", "797:623"), ("797:628", "797:629"),
                         ("797:634", "797:635"), ("797:640", "797:641"), ("797:646", "797:647")]}
CLOSE = {"803:796": "803:809", "803:825": "803:837", "803:912": "803:924"}  # Base -> its X icon (inside the Mask group)
ACTIONS = {"803:843": "ContentsBtn", "803:865": "Use1Btn", "803:879": "Use5Btn", "803:893": "Use10Btn"}
ODDS_ROWS = ["803:946", "803:981", "803:1002", "803:1023", "803:1044"]
GIFTS = ["803:929", "803:983", "803:1004", "803:1025", "803:1046"]
GIFT_BASES = ["803:930", "803:984", "803:1005", "803:1026", "803:1047"]
WELLS = [("798:658", "798:659", "SideBtn1"), ("798:655", "798:656", "SideBtn2"),
         ("797:472", "797:473", "SideBtn3"), ("797:466", "797:467", "ProfileBtn")]

p = {"root": "797:159", "tint": True, "from": 1, "to": 45}
p["skip"] = ["797:160"]                       # mock baseplate screenshot
p["cut"] = ["803:907"] + [g for g, _, _ in WELLS]  # Group 493 (rebuilt as OddsCard) + the wells' wrapper groups
rename = {"797:479": "Heading", "797:477": "Plate", "797:482": "Icon", "797:484": "Title", "797:486": "Description",
          "803:816": "CrateCard", "803:908": "Plate", "803:909": "Title", "803:949": "ScrollBar",
          "797:614": "Row1", "797:615": "Row2"}
move, buttons = {}, []
n = 0
for row, slots in ROWS_GRID.items():
    for wrapper, pfp in slots:
        n += 1
        p["skip"].append(wrapper)             # the one-child "Group 48x" wrapper
        move[pfp] = row                       # its Pfp becomes the slot, straight under the row
        rename[pfp] = "Slot%d" % n
        buttons.append(pfp)
for base, icon in CLOSE.items():
    rename[base] = "CloseBtn"
    move[icon] = base                         # lift the X out of the masked shine so it stays its own part
for base, name in ACTIONS.items():
    rename[base] = name
    move[base] = "803:816"                    # page-level overlays -> inside CrateCard
for i, r in enumerate(ODDS_ROWS):
    rename[r] = "Row%d" % (i + 1)
for g, well, name in WELLS:
    rename[well] = name
p["rename"] = rename
p["move"] = move
p["buttons"] = buttons
p["keep"] = GIFTS + GIFT_BASES
p["groups"] = [
    {"name": "SideBar", "members": [w for _, w, _ in WELLS]},
    {"name": "Grid", "members": list(ROWS_GRID)},
    {"name": "OddsCard", "members": ["803:908", "803:909", "803:912"]},
    {"name": "List", "parent": "OddsCard", "members": ODDS_ROWS + ["803:949"]},
]
BASES = list(CLOSE) + list(ACTIONS) + GIFT_BASES
p["scoped"] = [
    {"roots": [pf for slots in ROWS_GRID.values() for _, pf in slots],
     "map": {"Rectangle 4": "Card", "image 24": "Icon", "Koi Crate": "ItemName", "x2": "Count"}},
    {"roots": ["803:816"], "map": {"Rectangle 9764": "Plate", "Koi Crate": "Title", "image 24": "Icon", "x2": "Count"}},
    {"roots": list(ACTIONS), "map": {"Contents": "Caption", "Use": "Caption", "View": "Label", "x1": "Label", "x5": "Label", "x10": "Label"}},
    {"roots": ODDS_ROWS, "map": {"Rectangle 9765": "Plate", "Gift": "Thumb", "Gift/Base": "Back", "image 24": "Icon",
                                 "Group 495": "Info", "Rectangle 13": "Highlight", "AK - 47": "WeaponName",
                                 "Rare Skin for this weapon": "Description", "2.67%": "Chance"}},
    {"roots": BASES, "map": {"Blur": "Glow", "Base/Mask group": "Shine"}},
    {"roots": [w for _, w, _ in WELLS], "map": {"image 23": "Icon", "Avatar": "Icon"}},
]
json.dump(p, open("params.json", "w"), indent=1)
src = open("../figma_import/planner.js", encoding="utf-8").read()
assert src.count("__PARAMS__") == 1
open("planner_run.js", "w", encoding="utf-8").write(src.replace("__PARAMS__", json.dumps(p)))
print("params ok;", len(open("planner_run.js").read()), "chars")
