"""params.json for the Matchmaking Banner import (Figma 1160:242 inside LobbyHUDNew 1049:606), 2026-10-20.

Root = the whole LobbyHUDNew group so every part keeps its 1920 x 1080 design position; every other LobbyHUDNew layer
is skipped (that HUD was imported on 10-19). Group 501 / the "Matchmaking Banner" frame are cut and rebuilt as ONE
section "Banner" holding the banner's layers directly (no empty double nesting). The red Back square becomes the
ImageButton "CancelBtn" (the ✖ cancels the search)."""
import json

HUD = "1049:606"
OTHERS = ["1049:607", "1049:621", "1050:723", "1050:908", "1050:1328", "1050:1332",
          "1091:2437", "1091:2438", "1091:2439", "1091:2446", "1091:2447", "1091:2448"]
BANNER_LAYERS = ["1160:243", "1160:244", "1160:248", "1160:249", "1160:250", "1160:251", "1160:257"]

params = {
    "root": HUD,
    "skip": OTHERS,
    "cut": ["1160:241"],
    "groups": [{"name": "Banner", "members": BANNER_LAYERS}],
    "rename": {
        "1160:243": "OffsetShadow",
        "1160:244": "Panel",
        "1160:245": "Halftone",
        "1160:246": "Grain",
        "1160:247": "TopEdge",
        "1160:248": "ModeIcon",
        "1160:249": "Mode",
        "1160:250": "Status",
        "1160:251": "Timer",
        "1160:257": "CancelBtn",
        "1160:258": "Label",
    },
    "tint": True,
}
json.dump(params, open("params.json", "w"), indent=1)
print(json.dumps(params))
