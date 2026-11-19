"""params.json for the InkShot Gamemodes import (Figma group 962:26 "InkShot Gamemodes", page InkShot; 2026-10-19,
LobbyHUDNew build D1, reference/lobby_hud_new/build/CONTRACT.md section 2).
- Root = the 1920x1080 frame 962:27 "Gamemodes" (same box as the group); the group's other child, "Party Slots"
  962:539, is rebuilt with `groups` (its four slots are GROUPs rotated 90 degrees in Figma: rebuilt upright).
- Left out: the background picture "Game View (Preview Only)" 962:28 and the Roblox top-bar mock 962:515.
  "Dim" (black 18 %) stays: it is the screen's dim backdrop.
- Cards get the names the runtime template and the lead's specs pin (Duel1v1Card ... FreeForAllCard) and are
  ImageButtons. The four competitive cards sit inside one or two wrapper groups each: the wrappers are skipped and
  the cards moved up into the section. Sections: Competitive (962:39 "Competitive Modes"), Arcade (962:342
  "Classic Modes"), CompetitiveHeader / ArcadeHeader (both headers read "COMPETITIVE" in the design: kept as is).
- Layers with a drop shadow on an empty frame (rank emblem, lock icon, header icon, the Gun Game guns) are
  flattened into one picture each, so the shadow follows the art instead of a UIShadow box.
- BACK and the version line are moved out of their one-child wrapper frames (BackBtn, Version at the top level)."""
import json

R = {}          # rename
M = {}          # move
skip = ["962:28", "962:515", "963:914", "963:649", "963:892", "963:904", "962:489", "962:513"]

# sections
R["962:30"], R["962:571"] = "CompetitiveHeader", "ArcadeHeader"
R["962:39"], R["962:342"] = "Competitive", "Arcade"
for left, right in (("962:555", "962:553"), ("962:576", "962:575")):
    R[left], R[right] = "LineLeft", "LineRight"
R["962:578"] = "Icon"

# cards: name, Figma id; wrapped ones move up into Competitive
cards = {"963:915": "Duel1v1Card", "963:651": "Duo2v2Card", "963:893": "Trio3v3Card", "963:905": "Squad4v4Card",
         "962:309": "RankedCard", "962:343": "GunGameCard", "962:365": "TeamDeathmatchCard", "962:422": "FreeForAllCard"}
R.update(cards)
for card in ("963:915", "963:651", "963:893", "963:905"):
    M[card] = "962:39"

# BACK and the version line: up out of their wrappers
R["962:490"] = "BackBtn"
M["962:490"] = "962:27"
R["962:514"] = "Version"
M["962:514"] = "962:27"

# party row (outside the root frame): plates are rebuilt natively in fix_plan.py (gradient stroke), so skipped here
plates = ["962:541", "962:544", "962:547", "962:550"]
skip += plates
R["962:542"] = "Avatar"
for plus in ("962:545", "962:548", "962:551"):
    R[plus] = "Plus"
groups = [
    {"name": "Party", "members": [], "boxAlso": plates},
    {"name": "Me", "parent": "Party", "members": ["962:542"], "boxAlso": ["962:541"]},
    {"name": "Invite1", "parent": "Party", "members": ["962:545"], "boxAlso": ["962:544"]},
    {"name": "Invite2", "parent": "Party", "members": ["962:548"], "boxAlso": ["962:547"]},
    {"name": "Invite3", "parent": "Party", "members": ["962:551"], "boxAlso": ["962:550"]},
]

params = {
    "root": "962:27",
    "tint": True,
    "skip": skip,
    "rename": R,
    "move": M,
    "buttons": list(cards),
    "flatten": ["962:319", "962:327", "962:34", "962:346", "962:351", "962:354"],
    "scoped": [{"roots": list(cards), "map": {"image 4": "Picture", "image 5": "Picture", "image 6": "Picture",
                                             "image 7": "Picture"}}],
    "groups": groups,
}
json.dump(params, open("params.json", "w"), indent=1)
print("params.json:", len(R), "renames,", len(M), "moves,", len(skip), "skips,", len(groups), "groups")
