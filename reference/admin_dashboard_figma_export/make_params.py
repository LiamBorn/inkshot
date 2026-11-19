# params for the Admin Dashboard v2 import (Figma "AdminPanel v2", 852:146). Names are set in Figma already.
import json
switches = ["852:192","852:208","852:215","852:240","852:247","852:254","852:261","852:276","852:283","852:324"]
dropdowns = ["852:268","852:290","852:298","852:342"]
btns = ["852:307","852:309","852:311","852:351","852:353","852:355"]
other = ["852:361", "852:371", "852:379", "852:385", "852:389"]   # Stepper, Confirm, Send, Item, ItemHover
p = {
    "root": "852:146",
    "tint": True,
    "skip": ["852:147", "852:318"],          # Background screenshot, the "ROW TEMPLATES" note
    "buttons": switches + dropdowns + btns + other,
}
json.dump(p, open("params.json", "w"), indent=1)
print("params.json:", len(p["buttons"]), "buttons")
