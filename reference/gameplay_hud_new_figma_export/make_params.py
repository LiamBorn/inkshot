"""Writes params.json for the skill's planner.js (Figma "GameplayHUDNew" 965:1066 on InkShot).
Names follow reference/gameplay_hud_new/PLAN.md C1-C16 (the template contract the GameplayHUDNew binder reads)."""
import json

ALLY = ["965:1945", "965:1976", "965:1883", "965:1914", "965:1852", "969:2929"]   # x 734 ... 194: Ally1 = next to the clock
ENEMY = ["965:2008", "965:2039", "965:2070", "965:2101", "965:2132", "969:2991"]  # x 1050 ... 1590: Enemy1 = next to the clock
SPLATS = ["965:1949", "965:1980", "965:1887", "965:1918", "965:1856", "969:2933",
          "965:2012", "965:2043", "965:2074", "965:2105", "965:2136", "969:2995"]
SLOTS = ["968:2784", "968:2782", "968:2778"]            # WeaponSlot1 / 2 / 3
ABIL = ["968:2817", "968:2843", "968:2862"]             # X / G / Z
KEYS = {"968:2671": "BoardLabel", "968:2672": "BoardKey", "968:2674": "MeleeLabel", "968:2675": "MeleeKey",
        "968:2677": "EmoteLabel", "968:2678": "EmoteKey", "968:2680": "MenuLabel", "968:2681": "MenuKey"}

p = {"root": "965:1066", "tint": True, "from": 1, "to": 60}
p["skip"] = ["965:1067", "996:3612"]                    # the mock baseplate background; the Figma Reticle (the live CrosshairRig stays)
p["extra"] = ["965:2168"]                               # the Leading! badge, laid over the group on the page
p["cut"] = ["968:2670"]                                 # Key Hints: regrouped as KeyBar > BoardBtn / MeleeBtn / EmoteBtn / MenuBtn
rename = {
    "965:1838": "Top", "965:1839": "Score", "968:2737": "Bar", "965:1840": "Pill", "966:2177": "Clock",
    "966:2178": "Icon", "966:2179": "Time", "965:1851": "Ally", "965:2007": "Enemy",
    "991:3523": "AllyPoints", "991:3527": "EnemyPoints",
    "965:2168": "Leading", "965:2167": "Bg", "965:2169": "Label",
    "968:2883": "Rest", "970:3101": "Team",
    "968:2578": "CoinFeed", "968:2579": "Line1", "968:2583": "Line2", "968:2580": "Icon", "968:2582": "Text",
    "968:2584": "Icon", "968:2588": "Text",
    "968:2617": "GunSlots", "968:2794": "WeaponName",
    "968:2683": "Version", "968:2684": "Label",
    "969:2913": "Player", "969:2914": "Track", "969:2915": "Trail", "969:2916": "Fill",
    "969:2917": "Cur", "969:2918": "Slash", "969:2919": "Max",
    "970:3073": "MapCard", "970:3074": "Card", "970:3083": "Pill", "970:3086": "Key",
    "970:3057": "Countdown", "970:3058": "Count", "970:3059": "Ring",
    "970:3060": "IncomingShot", "970:3061": "Indicator",
}
for i, n in enumerate(ALLY):
    rename[n] = "Ally%d" % (i + 1)
for i, n in enumerate(ENEMY):
    rename[n] = "Enemy%d" % (i + 1)
for i, n in enumerate(SLOTS):
    rename[n] = "Slot%d" % (i + 1)
for n, k in zip(ABIL, "XGZ"):
    rename[n] = "Ability" + k
rename.update(KEYS)
# two layers called "Rim" in every splat: the outline under it (edge) and the textured rim
for e in ["965:1950", "965:1981", "965:1888", "965:1919", "965:1857", "969:2934",
          "965:2013", "965:2044", "965:2075", "965:2106", "965:2137", "969:2996", "991:3498", "991:3528"]:
    rename[e] = "RimEdge"
rename["991:3525"] = "Label"                             # Points cards: "Points" caption (the number stays Score)
rename["991:3532"] = "Label"
p["rename"] = rename
p["groups"] = [
    {"name": "Callout", "members": ["970:3101", "968:2883"]},
    {"name": "Abilities", "members": ABIL},
    {"name": "KeyBar", "members": [], "boxAlso": list(KEYS)},   # members live in the four ...Btn groups below
    {"name": "BoardBtn", "parent": "KeyBar", "members": ["968:2671", "968:2672"]},
    {"name": "MeleeBtn", "parent": "KeyBar", "members": ["968:2674", "968:2675"]},
    {"name": "EmoteBtn", "parent": "KeyBar", "members": ["968:2677", "968:2678"]},
    {"name": "MenuBtn", "parent": "KeyBar", "members": ["968:2680", "968:2681"]},
]
p["buttons"] = SLOTS + ABIL
HP = ["965:1853", "965:1884", "965:1915", "965:1946", "965:1977", "969:2930",
      "965:2009", "965:2040", "965:2071", "965:2102", "965:2133", "969:2992"]   # roster HP bars: native Track + Fill (fix_plan)
p["keep"] = SPLATS + HP + ["970:3073"]
p["flatten"] = ["968:2580", "968:2584"]                 # coin-feed Kill / Headshot icons: one picture each (with shadow)
rar = {"Rectangle 13": "Bar"}
for st in ["Legendary", "Epic", "Rare", "Uncommon"]:
    rar[st + "/Uncommon"] = "Text"
    rar[st + "/Rectangle 13"] = "Bar"
rar["Common/Common"] = "Text"
rar["Common/Rectangle 13"] = "Bar"
p["scoped"] = [
    {"roots": ALLY + ENEMY, "map": {"HP bar": "HP", "HP bar/Rectangle 4": "Track", "HP bar/Rectangle 5": "Fill",
                                    "Pink Jelly Splat": "Splat", "Rank": "Rank", "Score": "Kills",
                                    "Droplet 7": "Drop1", "Droplet 9": "Drop1", "Droplet 4": "Drop2",
                                    "Droplet 8": "Drop3", "Droplet 10": "Drop3", "Droplet 5": "Drop4", "Droplet 11": "Drop4"}},
    {"roots": ["991:3523", "991:3527"], "map": {"Rim": "Rim", "Body": "Body", "Droplet 7": "Drop1", "Droplet 4": "Drop2",
                                                "Droplet 8": "Drop3", "Droplet 5": "Drop4"}},
    {"roots": SLOTS, "map": {"Rectangle 9755": "Base", "Render": "Render", "Slot": "Badge",
                             "Slot/1": "Key", "Slot/2": "Key", "Slot/3": "Key"}},
    {"roots": ["968:2794"], "map": rar},
    {"roots": ABIL, "map": dict({"Ability1": "Slot", "Ability1/Rectangle 9757": "Base", "Rarities": "Names",
                                 "Cooldown": "Cooldown", "Cooldown/Rectangle 9758": "Fill",
                                 "X": "Key", "G": "Key", "Z": "Key", "Cooldown/7": "Count", "Cooldown/10": "Count",
                                 "Cooldown/4": "Count"}, **rar)},
    {"roots": list(KEYS), "map": {"Letter": "Key"}},
]
json.dump(p, open("params.json", "w"), indent=1)
print("params ok:", len(rename), "renames,", len(p["keep"]), "keeps,", len(p["groups"]), "groups")
