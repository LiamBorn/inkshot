"""params.json for the Figma "GameplayShowcase" import (1785:38, InkShot page), 2026-11-09.
The user: "Look "GameplayShowcase" and reimport & implement 1. Weapon Cards 2. Key Hints 3. Announcement/Notification
4. Server Status". Sections: GunSlots (Weapon Cards 1905:136 with the name Rarities 1791:706 moved in), KeyBar (page-level
Key Hints 1785:452), Announce (1874:392), ServerStatus (1903:156). Everything else in the frame is skipped: the mock
screenshot and the parts of the HUD that were not asked for. Corner Accent and the Sparkles leave the masked Card
Texture group so they stay their own parts (the binder tints and animates them)."""
import json
P = {
    "root": "1785:38",
    "tint": True,
    "skip": ["1785:39", "1894:778", "1894:794", "1894:810", "1903:40", "1903:54", "1903:76", "1903:99", "1903:129",
             "1903:136", "1903:144", "1903:166", "1903:189", "1903:212",
             "1905:72", "1905:103", "1905:131"],
    "extra": ["1785:452"],
    "buttons": ["1905:38", "1905:75", "1905:106"],
    "move": {"1791:706": "1905:136"},
    "keep": ["1905:62", "1905:93", "1905:124"],
    "rename": {
        "1905:136": "GunSlots", "1791:706": "WeaponName",
        "1905:38": "Slot1", "1905:75": "Slot2", "1905:106": "Slot3",
        "1785:452": "KeyBar", "1785:453": "SettingsBtn", "1785:457": "LobbyBtn",
        "1874:392": "Announce", "1874:393": "Panel", "1874:394": "SplatLeft", "1874:398": "SplatRight", "1874:402": "Label",
        "1903:156": "ServerStatus", "1903:157": "Region", "1903:158": "Pin", "1903:162": "Ping", "1903:163": "FPS", "1903:164": "Version",
    },
}
for i in ["1791:708", "1791:711", "1791:714", "1791:717", "1791:720"]:
    P["rename"][i] = "Bar"
for i in ["1791:709", "1791:712", "1791:715", "1791:718", "1791:721"]:
    P["rename"][i] = "Text"
cards = {
    # slot: (card, Back, Main, Shade, Texture, Accent, sparkles, Key group, Plate, Number)
    "Slot1": ("1905:38", "1905:39", "1905:45", "1905:51", "1905:52", "1905:62", ["1905:65", "1905:66", "1905:67", "1905:68"], "1905:69", "1905:70", "1905:71"),
    "Slot2": ("1905:75", "1905:76", "1905:82", "1905:88", "1905:89", "1905:93", ["1905:96", "1905:97", "1905:98", "1905:99"], "1905:100", "1905:101", "1905:102"),
    "Slot3": ("1905:106", "1905:107", "1905:113", "1905:119", "1905:120", "1905:124", ["1905:127", "1905:128", "1905:129", "1905:130"], "1905:133", "1905:134", "1905:135"),
}
for card, back, main, shade, tex, accent, sparks, key, plate, num in cards.values():
    P["rename"].update({back: "Back", main: "Main", shade: "Shade", tex: "Texture", accent: "CornerAccent", key: "Badge", plate: "Plate", num: "Key"})
    P["move"][accent] = card
    for n, s in enumerate(sparks, 1):
        P["rename"][s] = "Sparkle%d" % n
        P["move"][s] = card
json.dump(P, open("params.json", "w"), indent=1)
print(len(P["rename"]), "renames")
