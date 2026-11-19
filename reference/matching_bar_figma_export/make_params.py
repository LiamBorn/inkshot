"""params.json for the Matching Bar import (Figma 1528:1946 inside LobbyHUDNewPolished 1256:83), 2026-11-02.

lhp-matchbar (LobbyHUDNewPolished build; contract reference/lobby_hud_polished/build/CONTRACT.md §3.3 / §5.4).
Root = the whole LobbyHUDNewPolished group so every part keeps its 1920 x 1080 design spot; every other layer of the
frame is skipped (lhp-import imports them). The "Matching Bar" group is cut and rebuilt as ONE section "Bar" holding
its four parts. Left out (D26: Fall Guys-style placeholder art, another studio's IP; never uploaded): the whole
"Card Art" group 1528:1952 (its "Card Art (Image)" 1528:1954 and the "Card Shape" mask 1528:1953, which draws nothing
without the picture: the shape is exported on its own, grey, by the extras step) and "Character (Art)" 1528:1956.
The Status Panel and the Cancel Button are flattened into one picture each (panel + grunge; rim + ring + face +
halftone), with the hourglass and the X kept as their own parts."""
import json

FRAME = "1256:83"
OTHERS = ["1256:84", "1256:393", "1256:273", "1510:1357", "1510:1363", "1456:195", "1456:202", "1456:210"]
D26_ART = ["1528:1952", "1528:1956"]  # the card art group (picture + mask) and the character
BAR_PARTS = ["1528:1947", "1528:1951", "1528:1957", "1528:1965"]

params = {
    "root": FRAME,
    "skip": OTHERS + D26_ART,
    "cut": ["1528:1946"],
    "groups": [{"name": "Bar", "members": BAR_PARTS}],
    "flatten": ["1528:1957", "1528:1965"],
    "move": {"1528:1962": "1528:1957", "1528:1970": "1528:1965"},
    "rename": {
        "1528:1947": "Pill",
        "1528:1951": "Card",
        "1528:1955": "Mode",
        "1528:1957": "Panel",
        "1528:1962": "Hourglass",
        "1528:1963": "Status",
        "1528:1964": "Clock",
        "1528:1965": "CancelBtn",
        "1528:1970": "X",
    },
    "tint": True,
}
json.dump(params, open("params.json", "w"), indent=1)
print(json.dumps(params))
