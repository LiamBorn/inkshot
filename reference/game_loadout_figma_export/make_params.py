"""params.json for the GameLoadout import (Figma InkShot GROUP 1848:98 "GameLoadout" -> Drafts.EquipScreen_GameLoadoutImport).

User, 2026-11-08: "Now replace the current LoadoutSelect Plan with the new one ... Import "Gameloadout" Frame from figma
into Studio". "Background" (the mock world + rounded frame) is skipped: the blurred world shows behind the screen. The two
"Weapon Option" cards are kept apart in a List section with every rarity variant as its own part (the user's own
RaritiesBackground / RaritiesMain layers); the "Favorite" group is the RANDOM button. An empty leftover "Card Texture"
(1850:55, no fills) is skipped.
"""
import json

ROOT = "1848:98"
SLOTS = {"1848:320": "Slot1", "1848:325": "Slot2", "1848:329": "Slot3", "1848:333": "Slot4"}
CARDS = {"1850:38": "Card1", "1850:60": "Card2"}
KEEP = ["1850:39", "1850:45", "1850:61", "1850:67"]  # RaritiesBackground / RaritiesMain of both cards

p = {
    "root": ROOT,
    "tint": True,
    "skip": ["1848:99", "1850:55"],
    "rename": {
        "1848:312": "Title", "1848:313": "MapName", "1848:314": "Subtitle",
        "1848:315": "Slots", "1848:316": "Glow", "1848:317": "SlotLabel", "1848:318": "SlotType", "1848:319": "Status",
        **SLOTS, **CARDS,
        "1852:38": "Border", "1852:39": "Panel",
        "1848:326": "Base", "1848:330": "Base", "1848:334": "Base",
        "1848:323": "Icon", "1848:327": "Icon", "1848:331": "Icon", "1848:335": "Icon",
        "1848:347": "Random", "1848:348": "Panel", "1848:349": "Label",
        "1848:350": "SplatLeft", "1848:359": "SplatRight",
    },
    "buttons": list(SLOTS) + list(CARDS),
    "keep": KEEP,
    "groups": [{"name": "List", "members": list(CARDS)}],
    "scoped": [{"roots": list(CARDS), "map": {"Card Texture": "Texture"}}],
}
json.dump(p, open("params.json", "w"), indent=1)
print(json.dumps(p, separators=(",", ":")))
