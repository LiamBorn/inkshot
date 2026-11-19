"""ASSETS.md (picture -> rbxassetid) and tree.txt (every built part: path, class, board box, picture, tint) from
plan_fixed.lua + pieces.json + uploads.json. Paths are the built ones: StarterGui.UI.Drafts.WeaponsScreen_Import.Final...
(Background sits on Final, everything else on Final.Board)."""
import json, sys
from collections import Counter
sys.path.insert(0, ".")
from planlib import Plan

P = Plan("plan_fixed.lua", root=(0, 0))
pieces = json.load(open("pieces.json"))
uploads = json.load(open("uploads.json"))
owner = pieces["owner"]
KIND = {"F": "Frame", "B": "ImageButton", "L": "ImageLabel", "T": "TextLabel"}


def path(e):
    names = []
    q = e
    while True:
        names.append(q["n"])
        if q["p"] == 0:
            break
        q = P.by[q["p"]]
    root = "Final" if e["n"] == "Background" and e["p"] == 0 else "Final.Board"
    if names[-1] == "Background" and len(names) == 1:
        return "Final.Background"
    return root + "." + ".".join(reversed(names))


# duplicate names under one parent would get a digit from the builder
dups = Counter((e["p"], e["n"]) for e in P.els)
assert all(v == 1 for v in dups.values()), [k for k, v in dups.items() if v > 1]

hexc = lambda t: "#%02X%02X%02X" % tuple(t[:3])
users = {}
for e in P.els:
    if "img" in e:
        users.setdefault(owner[e["img"]], []).append(e)

NOTES = {
    "R1": "Base Color #2FDD78 + Pattern, opaque; ScaleType Crop, fills the screen",
    "R2": "BACK shape, white (tint #FF3D5E)",
    "R3": "gem holder bar, white (tint #0E0E0E, ImageTransparency 0.1)",
    "R4": "gem \"+\" button (blue, own colours)",
    "R5": "gem icon (rotated 15 in Studio)",
    "R6": "coin holder bar, white (tint #0E0E0E, ImageTransparency 0.1)",
    "R7": "coin \"+\" button (yellow, own colours)",
    "R8": "coin icon (also the lock / BUY coins)",
    "R9": "rest card plate silhouette, white (tint = rarity plate colour)",
    "R10": "rest card face silhouette, white + black drop shadow (tint = rarity face colour)",
    "R11": "rest card Shade (#151515 gradient, own colours)",
    "R12": "Ink Burst Rifle render (Card2)",
    "R13": "dark Lvl tag (rest cards)",
    "R17": "Ink Shotgun render (Card3)",
    "R19": "lock Shade (card-sized #151515 gradient)",
    "R20": "lock icon, white (tint #000000)",
    "R25": "Ink Sniper render (Card4)",
    "R30": "selected plate silhouette (fill only), white (tint #4D4D4D)",
    "R31": "selected face silhouette, white + black drop shadow (tint #E9E9E9)",
    "R32": "selected Shade",
    "R33": "selected card's white halftone (Card Texture 1655:54)",
    "R34": "cyan name tag with its arrow (+ white stroke + shadow)",
    "R35": "Ink AK render (Card1)",
    "R36": "dark Lvl tag (selected size)",
    "R37": "Pattern Fade (Tabs): blurred green rect (hidden)",
    "R38": "tab shape, white (ONE picture for all four tabs: tint #FFFFFF open / #171513 closed)",
    "R39": "PRIMARY's dark halftone (Tab Texture 1655:59)",
    "R43": "centre gun render (Ink AK)",
    "R44": "TEST shape, white",
    "R45": "TEST's dark halftone (Test Texture 1655:64)",
    "R46": "SKINS / PASSIVES shape, white (tint #171513)",
    "R48": "BUY shape, white (tint #49F365)",
    "R50": "Total Kills panel, white (tint #171513)",
    "R51": "stat Panel Left (#151515 + shadow, own colours)",
    "R52": "stat Panel Right (#151515 + shadow, own colours)",
    "R53": "red stat ribbon (#EF4A6B, white stroke, shadow; own colours)",
    "E1": "Card1 Edge: the selected plate's white 3 px outline (tint #FFFFFF)",
    "S1": "white Map Voting splat (raw c0c1118a), every splat on the screen",
}
rows = []
for f in sorted(users, key=lambda k: (k[0] != "R", int(k[1:]))):
    es = users[f]
    px = pieces["pieces"][f]["px"]
    used = ", ".join(sorted({path(e).replace("Final.Board.", "") for e in es}))
    rows.append("| %s | `%s` | %d x %d | %s | %s |" % (f, uploads[f].replace("rbxassetid://", ""), px[0], px[1], NOTES.get(f, ""), used))
open("ASSETS.md", "w").write("""# FinalWeapons import: pictures -> asset ids

2026-11-04, wf-import. %d pictures in the plan -> **%d uploads** (duplicates merged: the four tab shapes are one picture,
the three rest-card plates / faces / shades / tags one each, the six ribbons one, every coin one, every splat one).
Every id was uploaded with `upload_image` from `final/<key>.png` (served on 127.0.0.1:8912). Pictures are 2x the board px
(capped at 1024). "white" = a white silhouette: set `ImageColor3` to colour it (the template already holds the Figma colour).

| Key | Asset id (`rbxassetid://…`) | Pixels | What | Used by (under Final.Board) |
|---|---|---|---|---|
%s

**For the range HUD (wf-range):** panels `135774244062691` (Panel Left) / `100954523936453` (Panel Right), ribbon
`73818547078542`, BACK shape `96796258744524` (white: tint #FF3D5E), name tag `130442682214352`, tab shape
`121446566697404` (white: tint #171513 / #FFFFFF), TEST shape `139412055926197` (white), side-button shape
`114267192442823` (white: tint #171513), BUY shape `117908711789984` (white: tint #49F365), kills panel
`72265759681345` (white: tint #171513), coin `93848657319439`, splat `97457283276672` (white).
""" % (len(owner), len(users), "\n".join(rows)))

# tree.txt
out = []
for e in P.els:
    depth, q = 0, e
    while q["p"]:
        q = P.by[q["p"]]
        depth += 1
    if e["n"] == "Background" and e["p"] == 0:
        depth = -1
    bits = ["%s %s" % (e["n"], KIND[e["k"]]), "[%.1f, %.1f, %.1f x %.1f]" % (e["X"], e["Y"], e["w"], e["h"])]
    if "img" in e:
        bits.append("img %s=%s" % (owner[e["img"]], uploads[owner[e["img"]]].replace("rbxassetid://", "")))
    if "tint" in e:
        bits.append("tint " + hexc(e["tint"]))
    if e.get("imgT"):
        bits.append("ImageTransparency %g" % e["imgT"])
    if e.get("r"):
        bits.append("Rotation %g" % e["r"])
    if e["k"] == "T":
        bits.append('"%s" %s %g px%s%s' % (e["t"], {"L": "left", "R": "right"}.get(e.get("ax"), "centred"), e["ts"],
                    " colour " + hexc(e["color"]) if "color" in e else " white", " outline %s %g" % (hexc(e["tstroke"]), e["tstroke"][4]) if "tstroke" in e else ""))
    if e.get("v") == 0:
        bits.append("Visible = false")
    out.append("  " * (depth + 2) + "  ".join(bits))
open("tree.txt", "w").write("Final  Frame (Size 1,0,1,0)\n  Background (below) / Board  (1920 x 1080, aspect-locked, centred)\n" + "\n".join(out) + "\n")
print("ASSETS.md:", len(users), "uploads;", "tree.txt:", len(P.els), "parts")
