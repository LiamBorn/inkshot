"""Overlap check for dump_layout.lua JSONs: key parts that must never overlap (top bar parts, the two panels, the
detail sections, the action row's line and buttons).  python3 overlap.py captures/layout_*.json"""
import json, sys
GROUPS = [
    ["Canvas.Shell.Top.Back", "Canvas.Shell.Top.Title", "Canvas.Shell.Top.Tabs", "Canvas.Shell.Top.Currency"],
    ["Canvas.Shell.Content.List", "Canvas.Shell.Content.Details"],
    ["Canvas.Shell.Content.Details.Name", "Canvas.Shell.Content.Details.Chip"],
    ["Canvas.Shell.Content.Details.Stage", "Canvas.Shell.Content.Details.ViewTabs", "Canvas.Shell.Content.Details.Views",
     "Canvas.Shell.Content.Details.Action"],
    ["Canvas.Shell.Content.Details.Action.State", "Canvas.Shell.Content.Details.Action.Preview",
     "Canvas.Shell.Content.Details.Action.Gem", "Canvas.Shell.Content.Details.Action.Buy"],
]
for path in sys.argv[1:]:
    doc = json.load(open(path))
    by = {e["path"]: e for e in doc["Items"]}
    bad = []
    for g in GROUPS:
        boxes = [by[p] for p in g if p in by and by[p]["w"] > 0]
        for i in range(len(boxes)):
            for j in range(i + 1, len(boxes)):
                a, b = boxes[i], boxes[j]
                ox = min(a["x"] + a["w"], b["x"] + b["w"]) - max(a["x"], b["x"])
                oy = min(a["y"] + a["h"], b["y"] + b["h"]) - max(a["y"], b["y"])
                if ox > 0.5 and oy > 0.5:
                    bad.append("%s x %s (%.0f x %.0f)" % (a["path"].split(".")[-1], b["path"].split(".")[-1], ox, oy))
    print("%s %dx%d %s: %d overlaps %s" % (path.split("layout_")[1].split("_")[0], doc["W"], doc["H"], doc["Mode"], len(bad), "; ".join(bad)))
