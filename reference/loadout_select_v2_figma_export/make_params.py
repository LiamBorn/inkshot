"""params.json for the LoadoutSelectNew import (Figma InkShot 1319:24 -> Drafts.EquipScreen_LoadoutSelectNewImport).

The join frame of the LoadoutSelect v2 plan (reference/loadout_select_v2/PLAN.md), with the user's five weapon cards
as the list. "Background (mock)" is skipped (the blurred world shows behind the screen); the "Content" wrapper is
skipped and its four children become the sections Header, Slots, Stroke and List. Each normal card keeps its Card
frame split (Body gradient, Bottom, Pattern, Lightning, Shine) so the template can recolour it per rarity.
"""
import json

ROOT = "1319:24"
CARDS = {  # Figma group -> Studio name (left to right as the user placed them)
    "1325:126": "Card1",  # Golden, grey (Common)
    "1325:110": "Card2",  # Golden, green (Uncommon)
    "1325:168": "Card3",  # Pump Shotgun, the Selected look (Rare)
    "1325:136": "Card4",  # Firework, pink (Epic)
    "1325:152": "Card5",  # Funny Guy, gold (Legendary)
}
CARD_FRAMES = ["1325:127", "1325:111", "1325:137", "1325:153"]  # each normal card's "Card" frame
SLOTS = {"1319:31": "Slot1", "1319:35": "Slot2", "1319:39": "Slot3", "1319:43": "Slot4"}
SECTIONS = {"1319:27": "Header", "1319:30": "Slots", "1319:47": "Stroke", "1319:48": "List"}

p = {
    "root": ROOT,
    "tint": True,
    "skip": ["1319:25", "1319:26"],             # Background (mock); the Content wrapper
    "move": {sid: ROOT for sid in SECTIONS},    # Content's children become top-level sections
    "rename": {**SECTIONS, **CARDS, **SLOTS, "1319:28": "Bar", "1319:29": "Label"},
    "buttons": list(SLOTS) + list(CARDS),
    "keep": CARD_FRAMES,
    "scoped": [{
        "roots": list(CARDS),
        "map": {
            "Card": "Body",
            "Diamond Pattern": "Pattern",
            "Lightning Band": "Lightning",
            "Top Shine": "Shine",
            "White Frame": "WhiteFrame",
        },
    }],
}
json.dump(p, open("params.json", "w"), indent=1)
print("params.json:", len(p["rename"]), "renames,", len(p["buttons"]), "buttons,", len(p["keep"]), "keep")
