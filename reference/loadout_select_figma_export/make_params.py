"""Writes params.json for the skill's planner.js (Figma "LoadoutSelect" 1014:147 on InkShot, the user's design incl.
their SPAWN button 1015:579). Names follow reference/loadout_select/build/CONTRACT.md (the binder session restructures
this import into Drafts.EquipScreen_V3)."""
import json

SLOTS = ["1015:334", "1015:313", "1015:292"]                      # x 751 / 897 / 1043 (WeaponSlot1Selected, 2, 3)
TILES = ["1015:525", "1015:483", "1015:357", "1015:399", "1015:441",  # row 1, x 614 ... 1182
         "1015:546", "1015:504", "1015:378", "1015:420", "1015:462"]  # row 2
p = {"root": "1014:147", "tint": True, "from": 1, "to": 60}
p["skip"] = ["1014:148"]                                           # the mock baseplate background (the world shows behind)
rename = {
    "1014:149": "Header", "1014:150": "Pill", "1014:151": "Label",
    "1015:55": "Heading", "1015:2": "Weapons", "1015:56": "Abilities",
    "1015:291": "Slots", "1015:356": "List",
    "1015:579": "SpawnBtn", "1015:580": "Face", "1015:581": "Label",
}
for i, n in enumerate(SLOTS):
    rename[n] = "Slot%d" % (i + 1)
for i, n in enumerate(TILES):
    rename[n] = "Tile%d" % (i + 1)
p["rename"] = rename
p["buttons"] = SLOTS + TILES + ["1015:579"]
rar = {"Rarities": "Names"}
for st in ["Legendary", "Epic", "Rare", "Uncommon"]:
    rar[st + "/Uncommon"] = "Text"
    rar[st + "/Rectangle 13"] = "Bar"
rar["Common/Common"] = "Text"
rar["Common/Rectangle 13"] = "Bar"
cell = {"Rectangle 9755": "Base", "Rectangle 9756": "Stroke", "Render": "Render", "Slot": "Badge"}
for d in "12345":
    cell["Slot/" + d] = "Key"
cell.update(rar)
p["scoped"] = [{"roots": SLOTS + TILES, "map": cell}]
json.dump(p, open("params.json", "w"), indent=1)
print("params ok:", len(rename), "renames,", len(p["buttons"]), "buttons")
