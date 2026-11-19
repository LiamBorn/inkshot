"""params.json for the MapVoting import (Figma 1259:419, InkShot page), 2026-10-22.
Names follow reference/map_voting/build/CONTRACT.md "Runtime tree" (the lead's template_v2.lua regroups them):
  Board > Title { Label, StarL, StarR, LineL, LineR }, Panel, Cards { Card1..Card3 { Picture, Grain, Shade, Halftone,
  Gloss, MapName, ModeTag, VoterSplat (card 1 only: the template) } }, Bar { Track, Fill }, Replay, Version.
- Background (the baseplate screenshot, a stand-in for the 3D world) is skipped.
- The user's mode art in each card (rays, clouds, splats, flags, players) is hidden in Figma since 2026-10-22 (the user:
  "Replace the images with the actual pics of the map"), so the planner leaves it out; each card's new `Picture` rect
  holds a map picture.
- Group 523 > Classic Modes is cut: the panel plate, the bar group and REPLAY! move up to the root; the three cards
  become the `Cards` section (a `groups` entry).
- The bar keeps its Track; its Fill (gradient stroke) is skipped and rebuilt natively by template_v2.lua.
- Voter splats: card 1's Group 335 stays as the template (VoterSplat { Splat, Photo }); the other eight are skipped.
"""
import json

CARDS = {"Card1": "1259:550", "Card2": "1259:586", "Card3": "1259:643"}
OTHER_SPLATS = ["1259:873", "1259:876", "1259:880", "1259:883", "1259:886", "1259:890", "1259:893", "1259:896"]
# the user's mode art, hidden in Figma (the planner still visits hidden children, so they are skipped by id)
HIDDEN_ART = ["1259:551", "1259:552", "1259:553", "1259:558", "1259:563",
              "1259:587", "1259:588", "1259:589", "1259:594", "1259:599", "1259:608", "1259:617", "1259:626",
              "1259:644", "1259:645", "1259:646", "1259:651", "1259:656", "1259:661", "1259:666", "1259:675", "1259:684", "1259:693"]
# the bar's fill has a gradient stroke (not native): template_v2.lua builds it as a native Frame (UIGradient + UIStroke)
FILL = "1259:719"
ROOT = "1259:419"
params = {
    "root": ROOT,
    "skip": ["1259:420"] + OTHER_SPLATS + HIDDEN_ART + [FILL],
    "tint": True,
    "cut": ["1259:712", "1259:549"],
    "move": {"1259:715": ROOT, "1259:718": ROOT, "1264:8": ROOT},
    "groups": [{"name": "Cards", "members": list(CARDS.values())}],
    "rename": {
        "1259:713": "Title", "1259:547": "Label", "1259:900": "StarL", "1259:711": "StarR", "1259:546": "LineL", "1259:545": "LineR",
        "1259:715": "Panel", "1259:718": "Bar", "1259:717": "Track", "1259:719": "Fill", "1264:8": "Replay", "1259:421": "Version",
        "1259:870": "VoterSplat", "1259:871": "Splat", "1259:872": "Photo",
        **{v: k for k, v in CARDS.items()},
    },
    "scoped": [{"roots": list(CARDS.values()), "map": {"Picture": "Picture", "Grain": "Grain", "Bottom Shade": "Shade", "Halftone": "Halftone",
                                                      "Gloss": "Gloss", "Title": "MapName", "Mode Tag": "ModeTag"}}],
    "keep": ["1259:870", "1259:718"],
}
json.dump(params, open("params.json", "w"), indent=1)
print("params.json written:", len(params["rename"]), "renames")
