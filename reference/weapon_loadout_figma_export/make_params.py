"""Params for the WEAPONS (Weapon Loadout) import (NewInkShot GROUP "Teleporting" 2214:919, 2026-11-17).

The user: "Import this plan into Studio make sure to directly import the Figma Frame from "InkShotNew" page into WIP
 1. Make sure to remove the current Weapon Loadout frame and replace it with the new one" (plan: reference/weapon_loadout_plan,
 every ★ chosen, ink removed 11-17).
Sections (board import): Heading (Title + Underline), CloseBtn, Status, Tabs (Tab1..4), Slots (Slot1..3), List (Panel, Texture,
Header, Divider, Rows Row1..4), Info (Panel, Texture, TitleCard, Mastery, Stats, ActionBtn), Bar (Plate, SkinsBtn, CharmsBtn,
WrapsBtn), PreviewBtn. (The Coins pill of the ★ picks was removed from the frame by the user after 11-17's ink round: not imported.)
Left out: the user's Background picture and the "World (preview only · D19)" group (the lobby, scrim and 3-D gun are drawn by the
game), the Group 550 wrapper (its children become sections), the hidden rarity variants of Slot1's outline, the hidden spare row,
the empty mask-only texture groups, the masks of the slot pictures (pictures stay swappable), the rows' rotated gun art (the
template adds per-gun art clipped to the card shape) and Row4's name-clip mask. The hidden SOON bubbles are skipped by the planner
(hidden), so the runtime template adds them.
"""
import json

ROOT = "2214:919"
skip = [
    "2214:920",                                   # Background (the user's preview picture)
    "2241:25",                                    # World (preview only · D19)
    "2214:921",                                   # Group 550 wrapper (children moved up)
    "2214:938", "2214:939", "2214:940", "2214:941",  # Slot1 outline: hidden rarity variants
    "2214:1016",                                  # Row · Spare (hidden)
    "2214:982", "2228:3079", "2228:3119",         # mask-only "Card Texture" / "Face Texture" groups
    "2214:945", "2214:953", "2214:959",           # the slot pictures' masks
    "2214:992", "2214:1000", "2214:1008",         # row card masks
    "2214:995", "2214:1003", "2214:1011",         # rows' rotated gun art (per-gun clipped art comes from the template)
    "2214:1012", "2214:1013",                     # Row4's Name Clip group + its mask (the name is moved to the row)
]
move = {
    # Group 550's children become sections
    "2227:3050": ROOT, "2214:935": ROOT, "2214:962": ROOT, "2228:3071": ROOT, "2214:1074": ROOT,
    # Row4's name out of its clip
    "2214:1014": "2214:1006",
}
rename = {
    "2227:3050": "Tabs", "2227:3051": "Tab1", "2227:3054": "Tab2", "2227:3057": "Tab3", "2227:3060": "Tab4",
    "2214:935": "Slots", "2214:936": "Slot1", "2214:950": "Slot2", "2214:956": "Slot3",
    "2214:937": "Selected", "2214:942": "Outline", "2214:943": "Tile", "2214:944": "Clip", "2214:946": "Picture",
    "2214:947": "Strip",
    "2214:951": "Tile", "2214:952": "Clip", "2214:954": "Picture", "2214:955": "Strip",
    "2214:957": "Tile", "2214:958": "Clip", "2214:960": "Picture", "2214:961": "Strip",
    "2214:962": "List", "2214:963": "Panel", "2214:964": "Texture", "2214:967": "Divider", "2214:976": "Header", "2214:977": "Label",
    "2214:978": "Rows", "2214:979": "Row1", "2214:990": "Row2", "2214:998": "Row3", "2214:1006": "Row4",
    "2214:980": "Outline", "2214:981": "Card", "2214:984": "Picture", "2214:985": "Label", "2214:986": "Check",
    "2214:991": "Card", "2214:993": "Fill", "2214:994": "Band", "2214:996": "Label", "2214:997": "Lock",
    "2214:999": "Card", "2214:1001": "Fill", "2214:1002": "Band", "2214:1004": "Label", "2214:1005": "Lock",
    "2214:1007": "Card", "2214:1009": "Fill", "2214:1010": "Band", "2214:1014": "Label", "2214:1015": "Lock",
    "2228:3071": "Info", "2228:3072": "Back", "2228:3073": "Panel", "2228:3074": "Texture",
    "2228:3077": "TitleCard", "2228:3078": "Card", "2228:3082": "WeaponName", "2228:3083": "Description", "2241:36": "FavoriteBtn",
    "2228:3084": "Mastery", "2228:3085": "Track", "2228:3086": "Arc", "2228:3087": "Tip", "2228:3088": "Tier",
    "2228:3089": "KillsNow", "2228:3090": "KillsGoal", "2228:3091": "Divider",
    "2228:3100": "Stats", "2228:3101": "Stat1", "2228:3104": "Stat2", "2228:3107": "Stat3", "2228:3110": "Stat4", "2228:3113": "Stat5",
    "2228:3116": "ActionBtn", "2228:3117": "Border", "2228:3118": "Face", "2228:3121": "Label",
    "2214:1074": "Status", "2214:1076": "Pin",
    "2214:1084": "Plate",
    "2214:1085": "Icon", "2234:3123": "Icon", "2234:3126": "Icon",
    "2214:1086": "Hole", "2234:3124": "Hole", "2234:3127": "Hole",
    "2214:1087": "Label", "2234:3125": "Label", "2234:3128": "Label",
    "2241:30": "PreviewBtn", "2241:34": "Coins",
    "2226:3045": "CloseBtn", "2226:3048": "Glyph",
    "2214:1091": "Title", "2214:1092": "Underline",
}
cut = ["2214:1083"]          # the Skins Button group is rebuilt as Bar + three buttons
groups = [
    {"name": "Heading", "members": ["2214:1091", "2214:1092"]},
    {"name": "Bar", "members": ["2214:1084"]},
    {"name": "SkinsBtn", "parent": "Bar", "members": ["2214:1085", "2214:1086", "2214:1087"]},
    {"name": "CharmsBtn", "parent": "Bar", "members": ["2234:3123", "2234:3124", "2234:3125"]},
    {"name": "WrapsBtn", "parent": "Bar", "members": ["2234:3126", "2234:3127", "2234:3128"]},
]
params = {
    "root": ROOT, "tint": True, "skip": skip, "move": move, "rename": rename, "cut": cut, "groups": groups,
    # split into parts the runtime needs separately (the row card's tinted fill + band; the slot clips' pictures)
    "keep": ["2214:991", "2214:999", "2214:1007", "2214:944", "2214:952", "2214:958", "2228:3084", "2228:3072"],
    "buttons": ["2227:3051", "2227:3054", "2227:3057", "2227:3060", "2214:936", "2214:950", "2214:956",
                "2214:979", "2214:990", "2214:998", "2214:1006"],
}
json.dump(params, open("params.json", "w"), indent=1, ensure_ascii=False)
print("params.json:", len(skip), "skips,", len(move), "moves,", len(rename), "renames,", len(groups), "groups")
