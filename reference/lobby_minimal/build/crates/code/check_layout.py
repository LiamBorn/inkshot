"""Device check + redraw for the crate frame dumps (lm-crates, 2026-10-29).

  python3 -I check_layout.py <captures dir> <state> [--render W H out.png]

Checks every <state>_<w>x<h>.json (dump_layout.lua): nothing off the root (the 2x2 Scrim and the root itself aside),
cards / buttons / the summary line / the title vs currency not overlapping, touch targets >= 44 design px in phone
mode, text >= 13 design px. --render redraws one size with PIL (boxes, fills, strokes, texts) for a visual check.
"""
import glob
import json
import os
import sys

TOL = 1.0


def load(dirname, state):
    docs = []
    for path in sorted(glob.glob(os.path.join(dirname, state + "_*x*.json"))):
        docs.append(json.load(open(path)))
    return docs


def inside(item, root):
    return (item["X"] >= -TOL and item["Y"] >= -TOL and item["X"] + item["W"] <= root["W"] + TOL
            and item["Y"] + item["H"] <= root["H"] + TOL)


def overlap(a, b):
    return not (a["X"] + a["W"] <= b["X"] + TOL or b["X"] + b["W"] <= a["X"] + TOL
                or a["Y"] + a["H"] <= b["Y"] + TOL or b["Y"] + b["H"] <= a["Y"] + TOL)


def by(items, test):
    return [i for i in items if test(i["Path"])]


def check(doc):
    problems = []
    items, root, scale = doc["Items"], doc["Root"], doc["Scale"] or 1
    for i in items:
        p = i["Path"]
        if p in ("Minimal", "Minimal.Scrim") or i["W"] <= 0 or i["H"] <= 0:
            continue
        if p.endswith(".Tap") or ".Ring" in p:
            continue  # the full-content tap catcher; focus rings sit 5 px outside their button by design
        if not inside(i, root):
            problems.append("off-root: %s (%.0f,%.0f %.0fx%.0f)" % (p, i["X"], i["Y"], i["W"], i["H"]))
    cards = by(items, lambda p: p.count(".") == 4 and ".Cards.Card_" in p)
    for a in range(len(cards)):
        for b in range(a + 1, len(cards)):
            if overlap(cards[a], cards[b]):
                problems.append("cards overlap: %s / %s" % (cards[a]["Path"], cards[b]["Path"]))
    buttons = by(items, lambda p: p.endswith("Row.Again") or p.endswith("Row.Done"))
    if len(buttons) == 2 and overlap(buttons[0], buttons[1]):
        problems.append("Again / Done overlap")
    line = by(items, lambda p: p.endswith("Content.Line"))
    for l in line:
        if l.get("TextT", 0) < 0.99:
            for c in cards + buttons:
                if overlap(l, c):
                    problems.append("summary line overlaps %s" % c["Path"])
    title = by(items, lambda p: p.endswith("Top.Title"))
    cur = by(items, lambda p: p.endswith("Top.Currency.Coins") or p.endswith("Top.Currency.Gems"))
    for t in title:
        for c in cur:
            if overlap(t, c):
                problems.append("title overlaps %s" % c["Path"])
    if doc["Mode"] == "Phone":
        for i in items:
            if i["Class"] == "TextButton" and not i["Path"].endswith(".Tap") and i.get("TextT", 0) <= 1:
                if i["H"] / scale < 44 - TOL:
                    problems.append("touch target %s %.0f design px" % (i["Path"], i["H"] / scale))
    for i in items:
        if "TextSize" in i and i.get("Text") and i.get("TextT", 0) < 0.99 and i["TextSize"] < 13:
            problems.append("text %s %d px" % (i["Path"], i["TextSize"]))
    return problems


def render(doc, out):
    from PIL import Image, ImageDraw, ImageFont
    root = doc["Root"]
    W, H = int(root["W"]), int(root["H"])
    img = Image.new("RGB", (W, H), (60, 64, 80))
    draw = ImageDraw.Draw(img, "RGBA")
    fonts = {}

    def font(size, bold):
        key = (size, bold)
        if key not in fonts:
            base = "/Users/liamsantos/Roblox Splatoon/reference/lobby_minimal/kit/fonts/BuilderSans-%s.otf" % ("Bold" if bold else "Medium")
            fonts[key] = ImageFont.truetype(base, max(6, int(size)))
        return fonts[key]

    scale = doc["Scale"] or 1
    for i in sorted(doc["Items"], key=lambda i: (i["Path"].count("."), i["Z"])):
        x0, y0, x1, y1 = i["X"], i["Y"], i["X"] + i["W"], i["Y"] + i["H"]
        if i["W"] <= 0 or i["H"] <= 0:
            continue
        r = int(i.get("Radius", 0) * scale)
        if i["BgT"] < 0.99:
            c = tuple(int(i["Bg"][k:k + 2], 16) for k in (0, 2, 4))
            a = int(255 * (1 - i["BgT"]))
            draw.rounded_rectangle([x0, y0, x1, y1], radius=min(r, int(min(i["W"], i["H"]) / 2)), fill=c + (a,))
        if "Stroke" in i and i["StrokeT"] < 0.99:
            c = tuple(int(i["Stroke"][k:k + 2], 16) for k in (0, 2, 4))
            draw.rounded_rectangle([x0, y0, x1, y1], radius=min(r, int(min(i["W"], i["H"]) / 2)),
                                   outline=c + (int(255 * (1 - i["StrokeT"])),), width=max(1, int(scale)))
        if i.get("Image") and i.get("ImageT", 1) < 0.99:
            draw.rectangle([x0, y0, x1, y1], outline=(255, 255, 255, 60))
        if i.get("Text") and i.get("TextT", 1) < 0.99:
            c = tuple(int(i["TextColor"][k:k + 2], 16) for k in (0, 2, 4))
            f = font(i["TextSize"] * scale, i.get("Bold"))
            tw = draw.textlength(i["Text"], font=f)
            tx = x0 if i.get("AlignX") == "Left" else (x1 - tw if i.get("AlignX") == "Right" else (x0 + x1 - tw) / 2)
            ty = (y0 + y1) / 2 - i["TextSize"] * scale * 0.6
            draw.text((tx, ty), i["Text"], font=f, fill=c + (int(255 * (1 - i["TextT"])),))
        if i["Class"] == "ViewportFrame":
            draw.rectangle([x0, y0, x1, y1], outline=(197, 242, 58, 90))
    img.save(out)


def main():
    dirname, state = sys.argv[1], sys.argv[2]
    docs = load(dirname, state)
    if "--render" in sys.argv:
        k = sys.argv.index("--render")
        w, h, out = int(sys.argv[k + 1]), int(sys.argv[k + 2]), sys.argv[k + 3]
        for d in docs:
            if d["W"] == w and d["H"] == h:
                render(d, out)
                print("rendered", out)
        return
    total = 0
    for d in docs:
        problems = check(d)
        total += len(problems)
        print("%-5s %4dx%-4d %-7s scale %.3f  %3d items  %s" % (d["State"], d["W"], d["H"], d["Mode"], d["Scale"], len(d["Items"]),
                                                               "OK" if not problems else "%d problem(s)" % len(problems)))
        for p in problems[:12]:
            print("      ", p)
    print("TOTAL problems:", total)


if __name__ == "__main__":
    main()
