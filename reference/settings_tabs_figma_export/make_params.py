"""params.json for the NewInkShot Settings import (TEMP kit 2427:3 on page 2427:2, built by kit_build.js from the user's
five boards 2400:367 / 728 / 1131 / 1386 / 1602). Names are already the template's (build/CONTRACT.md §3)."""
import json
params = {
    "root": "2427:3",
    "tint": True,
    # tappable parts: the five tabs, the X, − / +, the toggle, the dropdown box, the trash, the swatch, LOBBY, RESET TAB
    "buttons": ["2427:6", "2427:10", "2427:14", "2427:18", "2427:22", "2427:26", "2427:38", "2427:43", "2427:54",
                "2427:62", "2427:72", "2427:85", "2427:100", "2427:104"],
    # holders that must stay split: the slider fill (Fill > Art, clipped by the binder), the crosshair preview holder
    "keep": ["2427:81", "2427:94"],
    # the trash icon (lid, can, x mark) is one picture inside its button
    "flatten": ["2427:72"],
}
json.dump(params, open("params.json", "w"), indent=1)
print(json.dumps(params))
