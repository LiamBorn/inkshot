"""params.json for the Update List import (Figma InkShot GROUP 1701:101 "UpdateList" -> Drafts.UpdateListScreen_Import).

User, 2026-11-11: "Build the Update List into Studio, scaled for Mobile, Console, and PC" (after "Build the recommended
picks within Claude"; plan reference/update_list/PLAN.md, all 23 picks applied in Figma the same day).
- "Background" 1701:102 is skipped: its picture is a stand-in for the live lobby; the screen's black 80 % scrim is a native
  full-screen Frame added after the build (PLAN D19).
- "What's New Popup" 1701:263 is a wrapper: Title and News Cards are promoted to sections (move + skip).
- The hidden "Opened Card (state)" 2034:38 is skipped: the binder grows a clone of the clicked card (PLAN M7 / D8).
- Each card's "Mechanic's Shack" group is skipped and its Panel (and the tag, on cards 2-4) moved up to the card, so every
  card has the same parts: Art, Panel, UpdateName, Description, Tag.
- Pager 1993:72 and the new Close Button 2033:38 keep their 35 % (group opacity).
"""
import json

ROOT = "1701:101"
CARDS = {"1993:42": "Card1", "1993:48": "Card2", "1993:56": "Card3", "1993:64": "Card4"}
ART = ["1993:43", "1993:54", "1993:62", "1993:70"]
SHACK = ["1993:44", "1993:50", "1993:58", "1993:66"]
PANEL = ["1993:45", "1993:51", "1993:59", "1993:67"]
HEAD = ["1993:46", "1993:52", "1993:60", "1993:68"]
BODY = ["1993:47", "1993:53", "1993:61", "1993:69"]
TAG = ["1993:83", "1993:86", "1993:88", "1993:90"]
cards = list(CARDS)

rename = {"1701:296": "Title", "1701:264": "Cards", "2033:38": "CloseBtn", "1993:72": "Pager",
          "1993:73": "Count", "1993:74": "Pill", "1993:75": "CountText",
          "1993:76": "NextBtn", "1993:79": "PrevBtn", **CARDS}
for i in range(4):
    rename[ART[i]] = "Art"; rename[PANEL[i]] = "Panel"; rename[HEAD[i]] = "UpdateName"
    rename[BODY[i]] = "Description"; rename[TAG[i]] = "Tag"
move = {"1701:296": ROOT, "1701:264": ROOT}
for i in range(4):
    move[PANEL[i]] = cards[i]
for i in range(1, 4):
    move[TAG[i]] = cards[i]

p = {
    "root": ROOT,
    "tint": True,
    "skip": ["1701:102", "1701:263", "2034:38"] + SHACK,
    "rename": rename,
    "move": move,
    "buttons": cards,
    "scoped": [{"roots": ["2033:38", "1993:76", "1993:79"], "map": {"Box": "Box", "Label": "Glyph"}}],
}
json.dump(p, open("params.json", "w"), indent=1)
print(json.dumps(p, separators=(",", ":")))
