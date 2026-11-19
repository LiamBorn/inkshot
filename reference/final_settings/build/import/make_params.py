"""params.json for the FinalSettings · Build import (Figma 1549:38 -> StarterGui.UI.Drafts.SettingsScreen_Final).
Every part is already named as in build/CONTRACT.md section 3 inside the Figma Build frame, so the planner only needs:
- keep: PanelSplats stays a holder of three separate splat pictures (else it would become one picture);
- buttons: the four tabs, Back, Reset, Save, the picker options and the key cap are ImageButtons."""
import json

params = {
    "root": "1549:38",
    "tint": True,
    "keep": ["1549:49"],                       # PanelSplats
    "buttons": [
        "1550:42", "1550:52", "1550:62", "1550:72",   # TabGeneral, TabAudio, TabGraphics, TabControls
        "1549:85",                                    # Back
        "1549:77", "1549:80",                         # Footer.Reset, Footer.Save
        "1551:65", "1551:62",                         # PickerRow.Option, PickerRow.OptionSelected
        "1551:79",                                    # KeyRow.Keycap
    ],
}
json.dump(params, open("params.json", "w"), indent=1)
print(json.dumps(params))
