"""params.json for the Top3 import (Figma 1217:883, InkShot page): the match-end Top 3 plates.
Names follow reference/top3_show/build/CONTRACT.md "Import names" (the t3-screen binder reads them):
  Screen > First / Second / Third > Plate { Goo, Drop1..Drop5 }, Title { PlaceWord, PlayerName }, Splatters, Lifetime,
  Using { Label, Weapon };  Screen > Version.
- Background (the baseplate screenshot, a stand-in for the 3D world) is skipped.
- The three Figma place groups are cut and rebuilt as `groups` (First / Second / Third, with nested Title / Using),
  because Figma keeps the plate and the title texts in one group ("1st Place") and has no layer for the Using pair.
  Figma's left group is named "2nd Place" but reads "3rd" (= Third); every title group is "1st Place", every text
  "Reason": all renamed by id.
- Each plate (Group 516) is flattened: Outline + Body + Bar + Waves + Bar Line + Gloss become ONE picture ("Art",
  renamed Goo in fix_plan.py); its five droplet frames are moved into it (their own parent) so each stays its own
  ImageLabel (Drop1..Drop5) at its Figma spot.
"""
import json

PLACES = {
    # name: (place group, plate, droplets 1-5, PlayerName, PlaceWord, Splatters, Lifetime, Label, Weapon)
    "First": ("1217:1517", "1217:1455", ["1217:1456", "1217:1461", "1217:1465", "1217:1469", "1217:1473"],
              "1217:1510", "1217:1512", "1217:1513", "1217:1514", "1217:1515", "1217:1516"),
    "Second": ("1217:1518", "1217:1520", ["1217:1521", "1217:1526", "1217:1530", "1217:1534", "1217:1538"],
               "1217:1575", "1217:1576", "1217:1577", "1217:1578", "1217:1579", "1217:1580"),
    "Third": ("1217:1581", "1217:1583", ["1217:1584", "1217:1589", "1217:1593", "1217:1597", "1217:1601"],
              "1217:1638", "1217:1639", "1217:1640", "1217:1641", "1217:1642", "1217:1643"),
}

rename, move, cut, flatten, groups = {"1217:885": "Version"}, {}, [], [], []
for place, (group, plate, drops, player, word, splat, life, label, weapon) in PLACES.items():
    cut.append(group)
    flatten.append(plate)
    rename[plate] = "Plate"
    for k, d in enumerate(drops):
        rename[d] = "Drop%d" % (k + 1)
        move[d] = plate                      # moved into its own parent: stays its own part, out of the Goo picture
    rename.update({player: "PlayerName", word: "PlaceWord", splat: "Splatters", life: "Lifetime",
                   label: "Label", weapon: "Weapon"})
    groups += [
        {"name": place, "members": [plate, splat, life], "boxAlso": [word, player, label, weapon]},
        {"name": "Title", "parent": place, "members": [word, player]},
        {"name": "Using", "parent": place, "members": [label, weapon]},
    ]

params = {
    "root": "1217:883",
    "skip": ["1217:884"],
    "tint": True,
    "cut": cut,
    "flatten": flatten,
    "rename": rename,
    "move": move,
    "groups": groups,
}
json.dump(params, open("params.json", "w"), indent=1)
print("params.json written:", len(rename), "renames,", len(move), "moves,", len(groups), "groups")
