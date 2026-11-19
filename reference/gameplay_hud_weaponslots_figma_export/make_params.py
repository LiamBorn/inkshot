"""Writes params.json for the skill's planner.js (Figma "WeaponSlots" 1098:2766 in Trythis, InkShot; 2026-10-19).
The whole group as drawn: three gun cards (Slot1 grey, Slot2 green, Slot3 = the held blue card with the white frame),
their key badges and the five weapon-name tier states. Names follow the live GunSlots contract
(reference/gameplay_hud_trythis/build/weapons/CHANGES.md): Slot1-3, WeaponName.<Tier>.Bar / Text."""
import json

p = {"root": "1098:2766", "tint": True, "from": 1, "to": 60}
rename = {
    "1098:2692": "Slot1", "1098:2676": "Slot2", "1098:2702": "Slot3",
    "1098:2722": "WeaponName",
    "1098:2703": "Frame",
}
cards = {
    # card: (face, bottom, pattern, band, shine, render, title, badge outer, badge inner, glass, gloss, label)
    "1098:2692": ("1098:2693", "1098:2694", "1098:2695", "1098:2698", "1098:2699", "1098:2700", "1098:2701", "1098:2760", "1098:2761", "1098:2762", "1098:2763", "1098:2764"),
    "1098:2676": ("1098:2677", "1098:2678", "1098:2679", "1098:2682", "1098:2683", "1098:2684", "1098:2691", "1098:2748", "1098:2749", "1098:2750", "1098:2751", "1098:2752"),
}
for card, ids in cards.items():
    face, bottom, pattern, band, shine, render, title, badge, inner, glass, gloss, label = ids
    rename.update({face: "Face", bottom: "Bottom", pattern: "Pattern", band: "Band", shine: "Shine", render: "Render",
                   title: "Title", badge: "Badge", glass: "Glass", gloss: "Gloss", label: "Key"})
# the held card: Frame, Panel (one picture: its mask clips every layer), Render, Title, Badge
rename.update({"1098:2704": "Panel", "1098:2713": "Render", "1098:2720": "Title", "1098:2741": "Badge",
               "1098:2744": "Glass", "1098:2745": "Gloss", "1098:2746": "Key"})
for state, bar, text in (("1098:2723", "1098:2724", "1098:2725"), ("1098:2726", "1098:2727", "1098:2728"),
                         ("1098:2729", "1098:2730", "1098:2731"), ("1098:2732", "1098:2733", "1098:2734"),
                         ("1098:2735", "1098:2736", "1098:2737")):
    rename.update({bar: "Bar", text: "Text"})
p["rename"] = rename
# the badge's inner wrapper group adds nothing: its children move up into the Badge
p["skip"] = []
p["move"] = {}
for inner, outer, kids in (("1098:2761", "1098:2760", ("1098:2762", "1098:2763", "1098:2764")),
                           ("1098:2749", "1098:2748", ("1098:2750", "1098:2751", "1098:2752")),
                           ("1098:2743", "1098:2741", ("1098:2744", "1098:2745", "1098:2746"))):
    for k in kids:
        p["move"][k] = outer
    p["skip"].append(inner)
p["keep"] = ["1098:2693", "1098:2677", "1098:2760", "1098:2748", "1098:2741"]
p["buttons"] = ["1098:2692", "1098:2676", "1098:2702"]
json.dump(p, open("params.json", "w"), indent=1)
print("params.json:", len(rename), "renames,", len(p["keep"]), "keeps,", len(p["skip"]), "skips,", len(p["move"]), "moves")
