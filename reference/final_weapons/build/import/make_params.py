"""params.json for the FinalWeapons import (Figma group 1639:2455, board = Base Color 1639:2456).
The planner reads the user's layers only (read-only in tree mode); structural changes the planner can't express
(tab / button shapes as the ImageButton's own picture, Lock frames, Card1's Edge, the splats, Background) are made in
fix_plan.py. Splats are skipped here: fix_plan.py adds them as one shared white splat picture (the raw c0c1118a)."""
import json

CARDS = {"1646:2908": "Card1", "1646:2922": "Card2", "1646:2947": "Card3", "1646:3002": "Card4"}
TABS = {"1646:3254": "PrimaryTab", "1646:3263": "SecondaryTab", "1646:3271": "UtilityTab", "1646:3276": "AbilityTab"}
STATS = {  # group, ribbon (Plate), label text, value text
    "Stat1": ("1646:3321", "1646:3322", "1646:3323", "1651:3559"),
    "Stat2": ("1650:3422", "1650:3423", "1651:3538", "1651:3561"),
    "Stat3": ("1651:3535", "1651:3536", "1651:3540", "1651:3563"),
    "Stat4": ("1651:3549", "1651:3550", "1651:3551", "1651:3553"),
    "Stat5": ("1651:3543", "1651:3544", "1651:3545", "1651:3555"),
    "Stat6": ("1651:3546", "1651:3547", "1651:3548", "1651:3557"),
}
rename = {
    "1639:2457": "Background",       # Pattern (Base Color is skipped and composited under it locally)
    "1639:2463": "Fade",             # Pattern Fade (Tabs): moved into Grid
    "1639:2460": "BackBtn",
    "1639:2547": "Gems", "1639:2548": "Holder", "1639:2549": "PlusBtn", "1639:2552": "Amount", "1639:2553": "Icon",
    "1639:2554": "Coins", "1639:2555": "Holder", "1639:2556": "PlusBtn", "1639:2559": "Amount", "1639:2560": "Icon",
    "1639:2562": "Grid",
    "1646:3235": "Title",
    "1646:3236": "Tabs",
    "1646:3280": "PanelLeft", "1646:3281": "PanelRight",
    "1646:3303": "Stage",
    "1651:3565": "TestBtn", "1655:64": "Texture", "1651:3567": "Label",
    "1666:57": "Side", "1666:48": "SkinsBtn", "1666:51": "PassivesBtn", "1666:55": "BuyBtn", "1666:56": "Message",
    "1651:3576": "ItemName",
    "1651:3578": "Kills", "1651:3579": "Panel", "1651:3580": "Caption", "1651:3582": "Count",
    "1655:59": "Texture",            # PRIMARY's Tab Texture
    # Lock parts (Card3, Card4)
    "1646:3065": "Shade", "1646:3210": "Icon", "1646:3214": "Price", "1666:38": "Coin",
    "1666:39": "Shade", "1666:40": "Icon", "1666:44": "Price", "1666:45": "Coin",
}
rename.update(CARDS)
rename.update(TABS)
for name, (g, plate, label, value) in STATS.items():
    rename.update({g: name, plate: "Ribbon", label: "Label", value: "Value"})

params = {
    "root": "1639:2455",
    "tint": True,
    "skip": [
        "1639:2456",                                                      # Base Color (composited under Background)
        "1646:3305",                                                      # Roblox Topbar (Core UI)
        "1646:2991", "1646:2980", "1646:3013", "1646:3024", "1646:3035",  # the five hidden cards
        "1664:3622",                                                      # Card2's hidden "Name" copy
        "1655:47", "1655:51", "1646:3258", "1651:3568",                   # splats: rebuilt from the raw splat in fix_plan
    ],
    "rename": rename,
    "scoped": [{"roots": list(CARDS), "map": {
        "Rectangle 10894": "Plate", "Rectangle 10895": "Face", "Shade": "Shade", "Render": "Render",
        "Card Texture": "Texture", "Okay Button": "NameTag", "Okay Button/Label": "Label",
        "Tag POPULAR": "Tag", "Featured/Panel": "TagPanel", "Featured/Label": "Label"}},
        {"roots": list(TABS) + ["1639:2460", "1666:48", "1666:51", "1666:55"], "map": {"Panel": "Panel", "Label": "Label"}}],
    "move": {"1639:2463": "1639:2562"},
    "cut": ["1646:3320", "1651:3542"],                                    # the two Tile Aerial wrappers
    "groups": [{"name": "Stats", "members": ["1646:3280", "1646:3281"] + [v[0] for v in STATS.values()]}],
    "buttons": list(CARDS) + list(TABS),
    "flatten": ["1639:2549", "1639:2556"],                                # the two "+" buttons: one picture each
}
json.dump(params, open("params.json", "w"), indent=1)
print("params.json:", len(rename), "renames,", len(params["skip"]), "skips")
