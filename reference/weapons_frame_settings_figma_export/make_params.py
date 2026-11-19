"""params.json for the Figma "Weapons Frame & Settings" import (1785:38, InkShot page), 2026-11-07.
The group itself holds only a mock screenshot (FinalGameplayHUD > Background, skipped with its empty Key Hints frame)
and the weapon name (Rarities: five tier states). The cards and the key hints are page-level overlays laid over it:
Selected 1791:655 (the held card, key 3), NonSelected 1785:569 (key 2) and 1785:611 (key 1), Key Hints 1785:452.
Sections: GunSlots (a new group: the three cards + the name, as the live GunSlots holds them) and KeyBar (extra).
Every part gets the live template's names, so the template step can map them 1:1."""
import json
P = {
    "root": "1785:38",
    "tint": True,
    "skip": ["1785:39", "1785:576", "1785:621"],
    "extra": ["1785:452"],
    "groups": [{"name": "GunSlots", "members": ["1791:706", "1785:611", "1785:569", "1791:655"]}],
    "buttons": ["1785:611", "1785:569", "1791:655"],
    "rename": {
        "1791:706": "WeaponName",
        "1785:611": "Slot1", "1785:569": "Slot2", "1791:655": "Slot3",
        "1785:452": "KeyBar", "1785:453": "SettingsBtn", "1785:457": "LobbyBtn",
    },
}
for i in ["1791:708", "1791:711", "1791:714", "1791:717", "1791:720"]:
    P["rename"][i] = "Bar"
for i in ["1791:709", "1791:712", "1791:715", "1791:718", "1791:721"]:
    P["rename"][i] = "Text"
cards = {  # slot: (Back group, Main group, Shade, Card Texture, Key group, Badge vector, Number)
    "Slot1": ("1791:670", "1791:691", "1785:614", "1785:615", "1785:618", "1785:619", "1785:620"),
    "Slot2": ("1791:671", "1791:682", "1785:572", "1785:607", "1785:573", "1785:574", "1785:575"),
    "Slot3": ("1791:672", "1791:674", "1791:658", "1791:662", "1791:659", "1791:660", "1791:661"),
}
for back, main, shade, tex, key, plate, num in cards.values():
    P["rename"].update({back: "Back", main: "Main", shade: "Shade", tex: "Texture", key: "Badge", plate: "Plate", num: "Key"})
json.dump(P, open("params.json", "w"), indent=1)
print(len(P["rename"]), "renames")
