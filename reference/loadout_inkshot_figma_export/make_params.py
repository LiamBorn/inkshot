"""(ids re-read after the rotated groups became frames, 2026-10-15)
Writes params.json for the skill's planner.js (Figma "InkShotLoadout · Build" frame 938:147 "Loadout" on the
InkShot page; a copy of InkShotLoadoutSelect + the Home cards/abilities with the PLAN.md C-fixes drawn in)."""
import json

TILES = ["941:159", "941:160", "941:161", "941:162", "941:163", "941:164"]          # TileCommon/Rare/Epic/Legendary/Selected/Uncommon
CARDS = ["941:156", "941:157", "941:158"]                                           # Primary/Secondary/UtilityCard
ABILITIES = ["941:155", "941:153", "941:154"]                                       # Ability1/2/3
BTNS = ["941:167", "941:168", "941:169", "941:166", "941:165"]                      # Equip/Grey/Buy/Preview/SkinsBtn
FACES = ["941:146", "941:147", "941:148", "941:149", "941:150"]                     # Picture + FaceCommon/Uncommon/Rare/Legendary
ROWS = ["938:309", "938:312", "938:315", "938:318", "938:321", "938:324"]

p = {"root": "938:147", "tint": True, "from": 1, "to": 60}
p["skip"] = []
p["rename"] = {"938:148": "Bg"}
p["buttons"] = TILES + CARDS + ABILITIES
p["scoped"] = [
    {"roots": TILES + CARDS + ABILITIES + BTNS + FACES, "map": {"Rectangle 9755": "Face", "Main Mask": "Art"}},
]
json.dump(p, open("params.json", "w"), indent=1)
print("params ok")
