"""Splits the Figma SVG exports of the Weapons frame (1404:444) into one SVG per animated layer, each keeping the
full frame's viewBox (so every layer sits at its design spot when stretched to the stage) and only the <defs> it uses.
  figma/slime_border_1404_1317.svg -> art/slime_backing.svg, slime_body.svg, drip_1..11.svg, droplets.svg, shade.svg,
                                       swirls.svg, shine.svg (the coin / gem counters removed: they are live HTML)
  figma/karts_menu_1404_644.svg     -> art/title.svg, close.svg, card_<rarity>.svg, card_rare.svg, card_frame.svg,
                                       lock.svg, rarity_tag.svg (tight viewBoxes; the export's origin is frame 26.55,77.35)
Run: python3 preview/split_svg.py"""
import os, re, copy
import xml.etree.ElementTree as ET
HERE = os.path.dirname(os.path.abspath(__file__))
FIG = os.path.join(HERE, "..", "figma")
ART = os.path.join(HERE, "art")
NS = "http://www.w3.org/2000/svg"
XL = "http://www.w3.org/1999/xlink"
ET.register_namespace("", NS)
ET.register_namespace("xlink", XL)
q = lambda t: "{%s}%s" % (NS, t)

def load(fn):
    root = ET.parse(os.path.join(FIG, fn)).getroot()
    defs = root.find(q("defs"))
    byid = {d.attrib["id"]: d for d in defs.iter() if "id" in d.attrib}
    return root, defs, byid

def refs(el):
    txt = ET.tostring(el, encoding="unicode")
    return set(re.findall(r'url\(#([^)]+)\)', txt)) | set(re.findall(r'href="#([^"]+)"', txt))

def closure(el, byid):
    need, todo = set(), list(refs(el))
    while todo:
        r = todo.pop()
        if r in need or r not in byid:
            continue
        need.add(r)
        todo.extend(refs(byid[r]))
    return need

def find(root, gid):
    for e in root.iter():
        if e.attrib.get("id") == gid:
            return e
    raise KeyError(gid)

def write(name, parts, root, byid, viewbox=None, drop=()):
    svg = ET.Element(q("svg"), {"viewBox": viewbox or root.attrib["viewBox"], "fill": "none", "preserveAspectRatio": "none"})
    need = set()
    for p in parts:
        p = copy.deepcopy(p)
        for d in drop:
            for parent in p.iter():
                for c in list(parent):
                    if c.attrib.get("id") == d:
                        parent.remove(c)
        need |= closure(p, byid)
        svg.append(p)
    defs = ET.SubElement(svg, q("defs"))
    for r in sorted(need):
        defs.append(copy.deepcopy(byid[r]))
    data = ET.tostring(svg, encoding="unicode")
    open(os.path.join(ART, name), "w").write(data)
    return len(data)

if __name__ == "__main__":
    os.makedirs(ART, exist_ok=True)
    out = {}
    root, defs, byid = load("slime_border_1404_1317.svg")
    border = find(root, "Slime Border")
    kids = {c.attrib.get("id", "?"): c for c in border}
    print("slime border children:", list(kids))
    for c in border:
        cid = c.attrib.get("id", "")
        if cid == "Drips":
            for i, d in enumerate([x for x in c if x.attrib.get("id", "").startswith("Drip")], 1):
                out[f"drip_{i}.svg"] = write(f"drip_{i}.svg", [d], root, byid)
        elif cid == "Shine":
            out["shine.svg"] = write("shine.svg", [c], root, byid, drop=("Gems [Holder]", "Coins [Holder]"))
            for h in ("Gems [Holder]", "Coins [Holder]"):
                holder = find(c, h)
                out[h.split()[0].lower() + "_holder.svg"] = write(h.split()[0].lower() + "_holder.svg", [holder], root, byid)
        else:
            name = {"Slime": "slime_body", "Droplets": "droplets", "Shade": "shade", "Swirls": "swirls"}.get(cid, "slime_" + re.sub(r"\W+", "_", cid.lower() or "part"))
            out[name + ".svg"] = write(name + ".svg", [c], root, byid)
    root, defs, byid = load("karts_menu_1404_644.svg")
    OX, OY = 26.5459, 77.347  # the export's origin in frame px (its bounds include the drop shadows)
    def vbox(x, y, w, h):  # a tight viewBox from a FRAME-px box
        return f"{x - OX:.4f} {y - OY:.4f} {w} {h}"
    out["title.svg"] = write("title.svg", [find(root, "Title")], root, byid, vbox(31, 74, 251, 88))
    out["close.svg"] = write("close.svg", [find(root, "Close Button")], root, byid, vbox(1728, 77, 161, 53))
    cards = {"Golden Card_2": ("card_common", 31, 313), "Golden Card": ("card_uncommon", 31, 498),
             "Firework Card": ("card_epic", 389, 313), "Funny Guy Card": ("card_legendary", 568, 313)}
    for gid, (name, x, y) in cards.items():
        g = find(root, gid)
        card = next(c for c in g if c.attrib.get("id", "").startswith("Card"))
        out[name + ".svg"] = write(name + ".svg", [card], root, byid, vbox(x, y, 175, 175))
    sel = find(root, "Pump Shotgun Card (Selected)")
    for c in sel:
        cid = c.attrib.get("id", "")
        if cid.startswith("Panel"):
            out["card_rare.svg"] = write("card_rare.svg", [c], root, byid, vbox(216, 318, 163, 165))
        elif cid.startswith("White Frame"):
            out["card_frame.svg"] = write("card_frame.svg", [c], root, byid, vbox(210, 313, 175, 175))
    fw = find(root, "Firework Card")
    lock = next(e for e in fw.iter() if e.attrib.get("id", "").startswith("at-icons:lock"))
    out["lock.svg"] = write("lock.svg", [lock], root, byid, vbox(440, 374, 75, 75))
    tag = find(root, "Type Tag")
    rar = next(e for e in tag if e.attrib.get("id", "").startswith("Rarity") and e.tag == q("path"))
    out["rarity_tag.svg"] = write("rarity_tag.svg", [rar], root, byid, vbox(957, 362, 125, 43))
    for k, v in sorted(out.items()):
        print(f"{k:28s} {v:>9,d} bytes")
