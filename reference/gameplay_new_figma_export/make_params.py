"""Writes params.json for the skill's planner.js (Figma "GameplayNew" 753:492 on Gameplay HUD).
Names follow reference/gameplay_new/PLAN.md C1 (the template contract the GameplayNew binders read)."""
import json

ALLY = ["753:2804", "753:2773", "753:2742", "753:2711", "753:2643"]    # x 748, 640, 532, 424, 316: Ally1 = next to the pill
ENEMY = ["753:2835", "753:3008", "753:3040", "753:3072", "753:3104"]   # x 1053 ... 1485: Enemy1 = next to the pill
SPLATS = ["753:2808", "753:2777", "753:2746", "753:2715", "753:2644", "753:2839", "753:3012", "753:3044", "753:3076", "753:3108"]
SLOTS = ["753:3194", "753:3199", "753:3205", "753:3211"]
KEYBAR = {"753:2626": "BoardBtn", "753:2631": "ReloadBtn", "753:2636": "MeleeBtn"}
ROWS = {"755:5093": "EmoteBtn", "755:5097": "SettingsBtn", "755:5101": "SlideBtn", "755:5105": "InspectBtn"}

p = {"root": "753:492", "tint": True, "from": 1, "to": 60}
p["skip"] = ["753:493"]   # the mock baseplate background (+ its grey frame stroke)
rename = {
    "753:2406": "Top", "753:2407": "Score", "753:2408": "Pill", "753:2409": "AllyScore", "753:2410": "Dash",
    "753:2411": "EnemyScore", "753:2412": "Label", "753:2413": "Clock", "753:2414": "Icon", "753:2415": "Time",
    "753:2416": "Tag", "753:2417": "Bg", "753:2418": "Label", "753:2419": "Ally", "753:2465": "Enemy",
    "753:2511": "GameInfo", "753:2512": "Size", "753:2513": "Mode",
    "753:2516": "Player", "753:2517": "Health", "753:2518": "Plate", "753:3217": "HealthBar", "753:3218": "Trail",
    "755:5124": "Fill", "753:2522": "HP", "753:2523": "Pill", "753:2524": "Max", "753:2525": "Slash", "753:2526": "Cur",
    "753:2527": "PlayerName", "753:2529": "Critical", "753:2530": "Pfp", "753:2531": "Plate",
    "753:2570": "GunSlots", "753:3190": "WeaponName", "753:2624": "KeyBar", "753:2625": "Plate", "755:5092": "Controls",
}
for i, n in enumerate(ALLY):
    rename[n] = "Ally%d" % (i + 1)
for i, n in enumerate(ENEMY):
    rename[n] = "Enemy%d" % (i + 1)
for i, n in enumerate(SLOTS):
    rename[n] = "Slot%d" % (i + 1)
rename.update(KEYBAR)
rename.update(ROWS)
p["rename"] = rename
p["buttons"] = SLOTS
p["keep"] = SPLATS
p["scoped"] = [
    {"roots": ALLY + ENEMY, "map": {"HP bar": "HP", "HP bar/Rectangle 4": "Track", "HP bar/Rectangle 5": "Fill",
                                    "Pink Jelly Splat": "Splat", "Rank": "Rank", "Score": "Kills",
                                    "Droplet 7": "Drop1", "Droplet 9": "Drop1", "Droplet 4": "Drop2",
                                    "Droplet 8": "Drop3", "Droplet 10": "Drop3", "Droplet 5": "Drop4", "Droplet 11": "Drop4"}},
    {"roots": SLOTS, "map": {"Rectangle 9754": "Shape", "Render": "Render", "Slot": "Badge", "Slot/Rectangle 3": "Bg",
                             "Slot/1": "Key", "Slot/2": "Key", "Slot/3": "Key", "Slot/4": "Key"}},
    {"roots": list(KEYBAR), "map": {"Button": "Keycap", "Button/Rectangle 6": "Cap", "TAB": "Key", "R": "Key", "F": "Key",
                                    "Score-Board": "Label", "Reload": "Label", "Quick Melee": "Label"}},
    {"roots": list(ROWS), "map": {"Label": "Label", "Keycap": "Keycap", "Key": "Key"}},
]
json.dump(p, open("params.json", "w"), indent=1)
print("params ok:", len(rename), "renames,", len(p["keep"]), "keeps")
