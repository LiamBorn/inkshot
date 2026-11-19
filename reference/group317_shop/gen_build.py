#!/usr/bin/env python3
"""Generate build.lua: Figma "Group 317" (the weapon shop, node 256:146) -> WIP StarterGui.UI.WeaponShopScreen.

Inputs
  ../figma_screens/g317_p1.json, g317_p2.json   layer records from ../figma_screens/extract.js
  assets.json                                    uploaded images (new ones + reused Group 332 / 326 ones)
Output
  build.lua   a self-contained Studio (Edit mode) script that builds the ScreenGui (run it with
              execute_luau, or paste it in the command bar). It refuses to run if the screen exists.

Conversion (one Roblox object per Figma layer, all in scale units of the parent):
  frames -> Frame (fill / vertical UIGradient / UIStroke / UICorner / UIShadow), "...Btn" -> ImageButton
  art (vectors, masked groups, image fills) -> ImageLabel of the exported picture at its render bounds
  Shine -> ImageLabel of the shared Shine texture;  Backdrop -> a dim, empty ImageLabel
  text -> a container with "Shadow" + "Text" TextLabels (TextScaled, one line high)
  StateHovered / StatePressed -> hidden "Hover" / "Pressed" layers, shown by the Scaler script
  top-level parts -> sections pinned to their nearest screen edge, aspect-locked
"""
import json
import re

RECORDS = json.load(open("../figma_screens/g317_p1.json"))["n"] + json.load(open("../figma_screens/g317_p2.json"))["n"]
assert len(RECORDS) == 250
ASSETS = {k: v for k, v in json.load(open("assets.json")).items() if not k.startswith("_")}

# Figma art signature (extract.js `g`) -> image name in assets.json
SIG = {
    "1ne4p74": "NW_Drip1", "10mkdz8": "NW_Drip2", "15k9weu": "NW_Drip3", "66vr9u": "NW_Trim", "gtbprq": "NW_Splatter",
    "1i6rwbv": "Halftone", "ch7bhi": "IconA", "fv7t1t": "IconB",
    "limn68": "WC_Drip1", "1wtosgs": "WC_Drip2", "3tf2an": "WC_Drip3", "1qyc7fm": "WC_Trim", "1f8t92e": "WC_Splatter",
    "w9d8ab": "Equip_Drip", "15l3sh8": "Pistols_Drip", "19vihu1": "Automatics_Drip", "1txt214": "Shotguns_Drip",
    "12uz8oo": "Shotguns_Splatter", "1jbivz1": "Misc_Drip",
    # the bottom buttons: same component (and bounds) as Group 332 -> group332_export/assets.json
    "d4mb3p": "FavoriteSplat", "j8ea7l": "FavoriteIcon", "78jb71": "FavoriteHover", "om4vuw": "FavoritePressed",
    "u176gn": "ContractsSplat", "18hvmbl": "ContractsIcon", "1j8qcyu": "ContractsHover", "1c3t0sh": "ContractsPressed",
    "h9xwkr": "CharmsSplat", "1ubiyrv": "CharmsIcon", "ms1l0i": "CharmsHover", "mexm9p": "CharmsPressed",
    "j8tzwz": "SkinsSplat", "174wcc6": "SkinsIcon", "qg5mv8": "SkinsHover", "1ow53dr": "SkinsPressed",
    "rtnkzp": "KillFxSplat", "1cfdbjh": "KillFxIcon", "70mc8r": "KillFxHover", "1gnx186": "KillFxPressed",
    # the close button: same component as Groups 326 / 332 -> group326_export/assets.json
    "w4zjcc": "CloseDrip", "1mjv7ly": "CloseFace", "1op04ci": "CloseIcon", "qfu0vx": "CloseHover", "1cl4y3c": "ClosePressed",
}

FREDOKA_LINE = 1.155        # FredokaOne line (= TextSize) per Figma Fredoka Bold px: same cap height
FREDOKA_NUDGE = 1.15 / 65   # FredokaOne capitals sit this much higher per px: move the line down
MONTSERRAT_LINE = 1.219     # Montserrat Heavy Italic TextSize = Figma's auto line height for Black Italic

nodes = []
for i, (parent, kind, name, x, y, w, h, p) in enumerate(RECORDS):
    nodes.append({"i": i, "parent": parent, "kind": kind, "name": name, "x": x, "y": y, "w": w, "h": h, "p": p, "kids": []})
for n in nodes:
    if n["parent"] >= 0:
        nodes[n["parent"]]["kids"].append(n)
root = nodes[0]
top = {n["name"]: n for n in root["kids"]}


def box(n):
    return [n["x"], n["y"], n["w"], n["h"]]


def child(n, name):
    found = [k for k in n["kids"] if k["name"] == name]
    assert len(found) == 1, (n["name"], name, len(found))
    return found[0]


# ---- renames (Figma names that would be ambiguous or meaningless in Roblox) -----------------------
close = top["CloseBtn"]
child(close, "Drip1")["name"] = "Drip"     # match LoadoutScreen / LoadoutEditScreen's CloseBtn layers
child(close, "Frame")["name"] = "Face"

panel = child(top["NetWorthPanel"], "Panel")
for group in [k for k in panel["kids"] if k["name"].startswith("Group ")]:
    header = child(group, "Header")
    group["name"] = re.sub(r"\W", "", header["p"]["s"]) + "Header"     # Owned / ForSale / Premium
    middle = group["x"] + group["w"] / 2
    for k in group["kids"]:
        if k["name"] in ("Divider", "DividerLit"):
            k["name"] += "Left" if k["x"] + k["w"] / 2 < middle else "Right"

# Figma has two "Slot2"s: number the nine slots by position (row by row) and tag each row's group
slots = [k for k in panel["kids"] if re.fullmatch(r"Slot\d+", k["name"])]
assert len(slots) == 9
rows = sorted({round(s["y"] / 20) for s in slots})
assert len(rows) == 3
for index, s in enumerate(sorted(slots, key=lambda s: (round(s["y"] / 20), s["x"]))):
    s["name"] = "Slot%d" % (index + 1)
    s["group"] = ["Owned", "ForSale", "Premium"][rows.index(round(s["y"] / 20))]
    if not any(k["name"] == "Icon" for k in s["kids"]):
        # an empty picture holder where the owned slots have their weapon art (above the halftone)
        icon = {"kind": "X", "name": "Icon", "x": s["x"] + 7.7, "y": s["y"] + 7.7, "w": 56.5, "h": 56.5, "p": {}, "kids": []}
        s["kids"].insert(1, icon)


# ---- conversion -----------------------------------------------------------------------------------
def style(el, p):
    if "fill" in p:
        el["bg"] = p["fill"]
    if "gr" in p:
        g = p["gr"]
        assert g["t"] == [[0, 1, 0], [-1, 0, 1]] and g["o"] == 1, g  # every gradient here runs top -> bottom
        el["gr"] = [[s[4], s[0], s[1], s[2], s[3]] for s in g["s"]]
    if "st" in p:
        el["st"] = p["st"]
    if "r" in p:
        el["cr"] = p["r"]
    if "sh" in p:
        assert all(s[0] == "D" for s in p["sh"])
        el["sh"] = [s[1:] for s in p["sh"]]


def text(n, ox, oy):
    p = n["p"]
    z = p["z"]
    fredoka = p["f"].startswith("Fredoka")
    assert fredoka or p["f"] == "Montserrat Black Italic", p["f"]
    assert "lh" not in p and "ls" not in p and p["av"] == "C"
    line = z * (FREDOKA_LINE if fredoka else MONTSERRAT_LINE)
    cy = n["y"] + n["h"] / 2 + (z * FREDOKA_NUDGE if fredoka else 0)
    x, w = n["x"], n["w"]
    if p["ar"] == "W":
        # auto-width text: widen the box so the line height sets the size (and longer words still fit)
        wide = w * 1.6 + 10
        x = {"L": x, "C": x + w / 2 - wide / 2, "R": x + w - wide}[p["ah"]]
        w = wide
    el = {"n": n["name"], "c": "T", "r": [x - ox, cy - line / 2 - oy, w, line], "tx": p["s"], "f": "F" if fredoka else "M",
          "ax": p["ah"], "tc": p["c"], "fz": z}
    if p.get("o", 1) < 1:
        el["op"] = p["o"]
    if "st" in p:
        el["ts"] = p["st"][:5]
    if "sh" in p:
        assert len(p["sh"]) == 1 and p["sh"][0][6] == 0  # one hard drop shadow
        el["tsh"] = p["sh"][0][:6]
    return el


def raster_rect(n):
    return n["p"].get("rb") or box(n)


def convert(n, parent, z):
    """Element for node n inside `parent` (a node; positions become relative to its box)."""
    ox, oy = parent["x"], parent["y"]
    kind, p, name = n["kind"], n["p"], n["name"]

    def rel(r):
        return [r[0] - ox, r[1] - oy, r[2], r[3]]

    if kind == "T":
        el = text(n, ox, oy)
    elif kind == "R":
        rect = raster_rect(n)
        el = {"n": name, "c": "I", "r": rel(rect), "img": SIG[p["g"]]}
        if "o" in p:
            el["it"] = round(1 - p["o"], 3)
        pp = parent["p"]
        if "r" in pp and all(abs(a - b) < 0.6 for a, b in zip(rect, box(parent))):
            el["cr"] = pp["r"]  # art that fills a rounded frame is clipped to its corners
    elif kind == "X":
        el = {"n": name, "c": "I", "r": rel(box(n)), "img": None}
    elif kind == "S":
        el = {"n": name, "c": "I", "r": rel(box(n)), "img": "Shine", "it": round(1 - p.get("o", 1), 3)}
        if "r" in p:
            el["cr"] = p["r"]
    elif kind == "B":
        el = {"n": name, "c": "D", "r": rel(box(n))}
    else:
        assert kind == "F", kind
        if name in ("StateHovered", "StatePressed"):
            name = "Hover" if name == "StateHovered" else "Pressed"
        paint = any(key in p for key in ("fill", "gr", "st", "sh"))
        kids = n["kids"]
        if not paint and len(kids) == 1 and kids[0]["kind"] == "R" and not name.endswith("Btn"):
            # a bare wrapper around one picture (button state art, the close icon): one ImageLabel
            rect = box(n) if p.get("h") else raster_rect(kids[0])
            el = {"n": name, "c": "I", "r": rel(rect), "img": SIG[kids[0]["p"]["g"]]}
        else:
            el = {"n": name, "c": "B" if name.endswith("Btn") else "F", "r": rel(box(n))}
            style(el, p)
            el["k"] = [convert(k, n, i + 1) for i, k in enumerate(kids)]
    if name == "Icon" and el["c"] == "I":
        el["fit"] = True
    if p.get("h"):
        el["hid"] = True
    if n.get("group"):
        el["at"] = {"Group": n["group"]}
    el["z"] = z
    return el


def section(name, members, anchor, z, rect=None):
    """A top-level part: one node, or a frame holding several, pinned to a screen edge."""
    if len(members) == 1 and members[0]["name"] == name:
        el = convert(members[0], root, z)
    else:
        xs = [m["x"] for m in members]
        ys = [m["y"] for m in members]
        x2 = [m["x"] + m["w"] for m in members]
        y2 = [m["y"] + m["h"] for m in members]
        holder = {"name": name, "x": min(xs), "y": min(ys), "w": max(x2) - min(xs), "h": max(y2) - min(ys), "p": {}}
        el = {"n": name, "c": "F", "r": box(holder), "z": z, "k": [convert(m, holder, i + 1) for i, m in enumerate(members)]}
    if rect:
        dx, dy = rect[0] - el["r"][0], rect[1] - el["r"][1]
        el["r"] = rect
        for k in el.get("k", []):
            k["r"][0] -= dx
            k["r"][1] -= dy
    el["a"] = anchor
    return el


SCREEN = [
    dict(convert(top["Backdrop"], root, 0)),
    section("NetWorthPanel", [top["NetWorthPanel"]], [0, 0.5], 1),
    section("WeaponCard", [top["WeaponCard"]], [1, 0.5], 2),
    section("Buttons", [top[n] for n in ("FavoriteBtn", "ContractsBtn", "CharmsBtn", "SkinsBtn", "KillFxBtn")], [0.5, 1], 3),
    section("CloseBtn", [top["CloseBtn"]], [1, 0], 4, rect=[1734, 47, 106.143, 109.567]),
    section("Tabs", [top[n] for n in ("PistolsBtn", "AutomaticsBtn", "ShotgunsBtn", "MiscBtn")], [0, 0], 5),
]


def check(el, path):
    names = [k["n"] for k in el.get("k", [])]
    dupes = {n for n in names if names.count(n) > 1}
    assert not dupes, (path, dupes)
    for k in el.get("k", []):
        check(k, path + "." + k["n"])
    if el.get("img"):
        assert el["img"] in ASSETS, el["img"]


count = 0


def walk(el):
    """Objects build() makes for el: one each, plus the Shadow / Text labels of a shadowed text."""
    global count
    count += 3 if el.get("tsh") else 1
    for k in el.get("k", []):
        walk(k)


for el in SCREEN:
    check(el, el["n"])
    walk(el)


# ---- Luau ----------------------------------------------------------------------------------------
def lua(v):
    if v is None:
        return "nil"
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, (int, float)):
        s = ("%.3f" % v).rstrip("0").rstrip(".")
        return "0" if s in ("-0", "") else s
    if isinstance(v, str):
        return '"' + v.replace("\\", "\\\\").replace('"', '\\"') + '"'
    if isinstance(v, list):
        return "{" + ", ".join(lua(x) for x in v) + "}"
    if isinstance(v, dict):
        order = ["n", "c", "r", "z", "a", "hid", "img", "it", "fit", "bg", "gr", "st", "cr", "sh",
                 "tx", "f", "fz", "ax", "tc", "op", "ts", "tsh", "at", "k"]
        keys = sorted(v, key=lambda k: order.index(k) if k in order else 99)
        return "{" + ", ".join("%s = %s" % (k, lua(v[k])) for k in keys) + "}"
    raise TypeError(v)


def lua_tree(el, indent):
    pad = "\t" * indent
    kids = el.get("k")
    if not kids:
        return pad + lua(el)
    head = lua({k: v for k, v in el.items() if k != "k"})[:-1]
    inner = ",\n".join(lua_tree(k, indent + 1) for k in kids)
    return "%s%s, k = {\n%s,\n%s}}" % (pad, head, inner, pad)


used = sorted({name for name in SIG.values()} & set(ASSETS) | {"Shine"})
images = "{\n" + "".join('\t%s = "%s",\n' % (k, ASSETS[k]) for k in used) + "}"
spec = "{\n" + ",\n".join(lua_tree(el, 1) for el in SCREEN) + ",\n}"

template = open("build_template.lua").read()
out = template.replace("--[[IMAGES]]", images).replace("--[[SCREEN]]", spec).replace("--[[COUNT]]", str(count))
open("build.lua", "w").write(out)
print("elements:", count, "| build.lua bytes:", len(out))
