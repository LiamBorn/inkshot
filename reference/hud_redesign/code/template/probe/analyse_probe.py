#!/usr/bin/env python3
"""Analyse probe_draft.json / probe_live.json (HUD redesign draft vs live) -> markdown tables on stdout.

Usage: python3 analyse_probe.py > tables.md   (made by ../probe.lua in Studio, Edit mode)
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = HERE  # probe_draft.json / probe_live.json sit next to this script (probe.lua posts them to the bridge)
draft = json.load(open(os.path.join(SRC, "probe_draft.json")))
live = json.load(open(os.path.join(SRC, "probe_live.json")))
SIZES = ["1920x1080", "1280x720", "844x390", "1024x768", "2560x1080"]
ROWS = ["LobbyKey", "SettingsKey", "InspectKey"]
HIDDEN_ROWS = ["EmoteKey", "SlideKey"]


def R(rects, path):
    e = rects.get(path)
    if e is None:
        return None
    return (e["x"], e["y"], e["x"] + e["w"], e["y"] + e["h"])


def fmt(r):
    if r is None:
        return "-"
    x0, y0, x1, y1 = r
    return "%.0f..%.0f x %.0f..%.0f" % (x0, x1, y0, y1)


def overlap(a, b, gap=0.0):
    return a[0] < b[2] + gap and b[0] < a[2] + gap and a[1] < b[3] + gap and b[1] < a[3] + gap


def offscreen(r, W, H, tol=0.5):
    return r[0] < -tol or r[1] < -tol or r[2] > W + tol or r[3] > H + tol


def text_rect(rects, path):
    """The drawn text of a TextLabel: TextBounds placed by its alignment (vertically centred)."""
    e = rects.get(path)
    if e is None or "tbx" not in e:
        return None
    x0, y0, x1, y1 = e["x"], e["y"], e["x"] + e["w"], e["y"] + e["h"]
    cy = (y0 + y1) / 2
    w, h = e["tbx"], e["tby"]
    if e["align"] == "Right":
        return (x1 - w, cy - h / 2, x1, cy + h / 2)
    if e["align"] == "Left":
        return (x0, cy - h / 2, x0 + w, cy + h / 2)
    cx = (x0 + x1) / 2
    return (cx - w / 2, cy - h / 2, cx + w / 2, cy + h / 2)


out = []
p = out.append

# ---------------------------------------------------------------- per-size rect tables
for size in SIZES:
    W, H = map(int, size.split("x"))
    d = draft["Sizes"][size]["Rects"]
    l = live["Sizes"][size]["Rects"]
    p("\n### %s\n" % size)
    p("| Part | Live | Redesign draft |")
    p("|---|---|---|")
    for row in ROWS:
        base = "Screen.Controls." + row
        p("| `%s` row | %s | %s |" % (row, fmt(R(l, base)), fmt(R(d, base))))
        p("| `%s.Pill` | - | %s |" % (row, fmt(R(d, base + ".Pill"))))
        p("| `%s.Label` (box) | %s | %s |" % (row, fmt(R(l, base + ".Label")), fmt(R(d, base + ".Label"))))
        p("| `%s.Label` text drawn | %s | %s |" % (row, fmt(text_rect(l, base + ".Label.Text")), fmt(text_rect(d, base + ".Label.Text"))))
        p("| `%s.Keycap` | %s | %s |" % (row, fmt(R(l, base + ".Keycap")), fmt(R(d, base + ".Keycap"))))
    for path, name in [
        ("Screen.Top.GoalLabel.Goal", "Top.GoalLabel.Goal"),
        ("Screen.ModeLabel.Mode", "ModeLabel.Mode"),
        ("Screen.Abilities", "Abilities"),
        ("Screen.Abilities.Ability1Btn.Plate", "Abilities.Ability1Btn.Plate"),
        ("Screen.Top.Roster.LimePlayer4.Well", "LimePlayer4.Well"),
        ("Screen.Top.Roster.LimePlayer4.YouRing", "LimePlayer4.YouRing"),
        ("Screen.Top.Roster.LimePlayer4.YouRingEdge", "LimePlayer4.YouRingEdge"),
        ("Overlays.TopScrim", "Overlays.TopScrim"),
        ("Overlays.BottomScrim", "Overlays.BottomScrim"),
        ("Overlays.LowHealthEdge", "Overlays.LowHealthEdge"),
        ("Overlays.LowHealthEdge.Left", "LowHealthEdge.Left"),
        ("Overlays.LowHealthEdge.Right", "LowHealthEdge.Right"),
        ("Overlays.LowHealthEdge.Top", "LowHealthEdge.Top"),
        ("Overlays.LowHealthEdge.Bottom", "LowHealthEdge.Bottom"),
    ]:
        p("| `%s` | %s | %s |" % (name, fmt(R(l, path)), fmt(R(d, path))))
    for path, name in [("Screen.Top.GoalLabel.Goal.Text", "Goal text drawn"), ("Screen.ModeLabel.Mode.Text", "Mode text drawn")]:
        p("| %s | %s | %s |" % (name, fmt(text_rect(l, path)), fmt(text_rect(d, path))))
    words = draft["Sizes"][size].get("LobbyWords") or []
    lab = R(d, "Screen.Controls.LobbyKey.Label")
    pill = R(d, "Screen.Controls.LobbyKey.Pill")
    if words and lab and pill:
        parts = []
        for w in words:
            left = lab[2] - w["tbx"]
            parts.append("%s %.0f..%.0f (%s)" % (w["text"], left, lab[2], "inside the pill" if left >= pill[0] else "PAST the pill's left edge"))
        p("| Lobby row words (SetLobby) | | %s |" % "; ".join(parts))

# ---------------------------------------------------------------- checks
NEW_OR_CHANGED = []
for row in ROWS:
    base = "Screen.Controls." + row
    NEW_OR_CHANGED += [(base + ".Pill", True), (base + ".Label", False), (base + ".Keycap", False)]
NEW_OR_CHANGED += [
    ("Screen.Top.GoalLabel.Goal", False),
    ("Screen.ModeLabel.Mode", False),
    ("Screen.Abilities", False),
    ("Screen.Top.Roster.LimePlayer4.YouRingEdge", True),
]
SECTIONS = [
    "Screen.KillFeed.Kill1",  # (rows: see feed4 / feed5 below)
    "Screen.ModeLabel",
    "Screen.Top.TopBar",
    "Screen.Top.Roster",
    "Screen.Top.GoalLabel",
    "Screen.Crosshair.Reticle",
    "Screen.Crosshair.InkTank",
    "Screen.Crosshair.AmmoSlot",
    "Screen.HealthBar",
    "Screen.Minimap",
    "Screen.KeyBar",
    "Screen.WeaponPanel",
    "Screen.WeaponPanel.Highlight.Plate",
    "Screen.Abilities",
    "Screen.Countdown",
    "Screen.Callout",
    "Screen.SpecialPrompt",
    "Screen.KillBanner",
    "Screen.IncomingShot",
    "Screen.ToastSlot",
]


def owner(path):
    # the section a part belongs to (never compared with itself / its own section)
    for s in ["Screen.Controls", "Screen.Top.GoalLabel", "Screen.ModeLabel", "Screen.Abilities", "Screen.Top.Roster"]:
        if path.startswith(s):
            return s
    return path


def feed_rect(rects, n):
    k1, k2 = R(rects, "Screen.KillFeed.Kill1"), R(rects, "Screen.KillFeed.Kill2")
    if k1 is None or k2 is None:
        return None
    step = k2[1] - k1[1]
    return (k1[0], k1[1], k1[2], k1[3] + (n - 1) * step)


p("\n### Checks\n")
problems = []
notes = []
for size in SIZES:
    W, H = map(int, size.split("x"))
    d = draft["Sizes"][size]["Rects"]
    l = live["Sizes"][size]["Rects"]
    # off-screen (every redesigned / new part)
    for path, _ in NEW_OR_CHANGED + [("Overlays.TopScrim", True), ("Overlays.BottomScrim", True), ("Overlays.LowHealthEdge", True)]:
        r = R(d, path)
        if r is not None and offscreen(r, W, H):
            problems.append("%s: %s off-screen %s" % (size, path, fmt(r)))
    for side in ["Left", "Right", "Top", "Bottom"]:
        r = R(d, "Overlays.LowHealthEdge." + side)
        if r is not None and offscreen(r, W, H):
            problems.append("%s: LowHealthEdge.%s off-screen %s" % (size, side, fmt(r)))
    # new overlaps vs the live screen
    sections = {s: (R(d, s), R(l, s)) for s in SECTIONS}
    sections["KillFeed (4 rows)"] = (feed_rect(d, 4), feed_rect(l, 4))
    sections["KillFeed (5 rows)"] = (feed_rect(d, 5), feed_rect(l, 5))
    feed = draft["Sizes"][size].get("Feed") or {}
    pf = feed.get("Screen.PointsFeed")
    if pf:
        maxRight = draft["Sizes"][size].get("FeedMaxRight") or 1
        reach = (pf["x"], pf["y"], pf["x"] + pf["w"] * maxRight, pf["y"] + pf["h"])
        sections["CombatTextScreen.PointsFeed (MaxRight reach)"] = (reach, reach)
    sx, sy = W / 1920.0, H / 1080.0
    fp = (1000 * sx, 600 * sy, 1600 * sx, 1080 * sy)
    sections["first-person gun zone (x 1000-1600, y 600-1080, scaled)"] = (fp, fp)
    for path, is_new in NEW_OR_CHANGED:
        rd = R(d, path)
        rl = None if is_new else R(l, path)
        if rd is None:
            continue
        for name, (sd, sl) in sections.items():
            if sd is None or owner(name) == owner(path) or name.startswith(owner(path)):
                continue
            if name == "Screen.Abilities" and path == "Screen.Abilities":
                continue
            now = overlap(rd, sd)
            before = rl is not None and sl is not None and overlap(rl, sl)
            if now and not before:
                problems.append("%s: NEW overlap %s %s x %s %s" % (size, path, fmt(rd), name, fmt(sd)))
            elif now and before:
                notes.append("%s: %s x %s overlapped before too" % (size, path, name))
    # the Overlays parts vs the first-person gun zone (scrims are light by design; LowHealthEdge shows at <= 30 % HP)
    for path in ["Overlays.TopScrim", "Overlays.BottomScrim", "Overlays.LowHealthEdge.Left", "Overlays.LowHealthEdge.Right", "Overlays.LowHealthEdge.Top", "Overlays.LowHealthEdge.Bottom"]:
        r = R(d, path)
        if r is not None and overlap(r, fp):
            notes.append("%s: %s %s covers part of the first-person gun zone %s" % (size, path, fmt(r), fmt(fp)))
    # unchanged parts stay put (draft == live)
    for path in l:
        if path.startswith("Screen.Controls") or path.startswith("Screen.Top.GoalLabel.Goal") or path.startswith("Screen.ModeLabel.Mode") or path.startswith("Screen.Abilities"):
            continue
        a, b = R(d, path), R(l, path)
        if a is None or b is None:
            continue
        if max(abs(a[i] - b[i]) for i in range(4)) > 0.01:
            problems.append("%s: unchanged part moved: %s live %s draft %s" % (size, path, fmt(b), fmt(a)))

p("**Problems (off-screen, new overlaps, unchanged parts that moved):**\n")
if problems:
    for x in problems:
        p("- " + x)
else:
    p("- none")
p("\n**Notes:**\n")
seen = set()
for x in notes:
    if x not in seen:
        p("- " + x)
        seen.add(x)

print("\n".join(out))
