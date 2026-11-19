"""measure_pokeout.py (2026-10-19, WeaponSlots preview): how far each card's gun reaches above its card's top edge in a
Studio capture of preview_cards.lua.

  python3 measure_pokeout.py --capture <capture.jpg> --gs <x>,<y>,<w> --viewport <vw>,<vh> --held <1|2|3>
                             [--names AK,Sniper,RPG] [--out annotated.jpg]

--gs is GunSlots' AbsolutePosition X, Y and AbsoluteSize X in viewport px (preview `inspect`: gunSlots.px).
Square cards' top edge is y 34 of GunSlots (100 px cards on the 134 line); the held card's is the tilted frame edge from
(left, 9 + 12.77) to (left + 125, 9) (Figma frame path M0 12.7688 L125 0). Each column of the card (minus the badge's
16 px at the right) is scanned from 24 px above the edge down to it; the first pixel that differs from the background
(the median of a strip left of the cards) by more than 90 (sum of RGB differences) is the gun. Prints the highest point
above the edge per card (0 = nothing above).
"""
import argparse

from PIL import Image, ImageDraw

W = 553
LAYOUT = {  # the cards' left / width per held slot (GunSlots design px; right edge 545, gaps 20)
    1: [(180, 125), (325, 100), (445, 100)],
    2: [(180, 100), (300, 125), (445, 100)],
    3: [(180, 100), (300, 100), (420, 125)],
}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--capture", required=True)
    ap.add_argument("--gs", required=True)
    ap.add_argument("--viewport", required=True)
    ap.add_argument("--held", type=int, required=True)
    ap.add_argument("--names", default="Slot1,Slot2,Slot3")
    ap.add_argument("--out")
    a = ap.parse_args()
    im = Image.open(a.capture).convert("RGB")
    gx, gy, gw = (float(v) for v in a.gs.split(","))
    vw, vh = (float(v) for v in a.viewport.split(","))
    rx, ry = im.width / vw, im.height / vh
    k = gw / W

    def cap(x, y):
        return (gx + x * k) * rx, (gy + y * k) * ry

    def px(x, y):
        X, Y = cap(x, y)
        return im.getpixel((min(max(int(X), 0), im.width - 1), min(max(int(Y), 0), im.height - 1)))

    strip = sorted(px(x, y) for x in range(60, 160, 5) for y in range(0, 30, 5))
    bg = strip[len(strip) // 2]

    def diff(p):
        return sum(abs(c - b) for c, b in zip(p, bg))

    names = a.names.split(",")
    draw = ImageDraw.Draw(im) if a.out else None
    print(f"background {bg}, {k * rx:.4f} capture px per design px, held = Slot{a.held}")
    for i, (left, w) in enumerate(LAYOUT[a.held], start=1):
        held = i == a.held

        def edge(xd):
            return 9 + 12.77 * (1 - (xd - left) / 125) if held else 34.0

        best = None
        for xi in range(int(left) * 2 + 4, int(left + w - 16) * 2):
            xd = xi / 2
            e = edge(xd)
            y = e - 24
            while y < e - 1:
                if diff(px(xd, y)) > 90:
                    out = e - y
                    if best is None or out > best[0]:
                        best = (out, xd, y)
                    break
                y += 0.5
        kind = "held" if held else "square"
        if best is None:
            # inside the face: per row, the pixels far from that row's median colour (the face) are the gun; the
            # highest one gives how far below the edge the gun starts (a light gun part on a light face can be missed)
            inside = None
            lo = min(edge(left), edge(left + w))
            hi = max(edge(left), edge(left + w))
            margin = 6 if held else 1.5  # the held frame's white border is ~4 px
            y = lo + margin
            while y < hi + 60 and inside is None:
                cols = [xi / 2 for xi in range(int(left) * 2 + 12, int(left + w - 16) * 2) if y >= edge(xi / 2) + margin]
                if len(cols) >= 20:
                    row = [(x, px(x, y)) for x in cols]
                    ref = sorted(p for _, p in row)[len(row) // 2]
                    hits = [x for x, p in row if sum(abs(c - r) for c, r in zip(p, ref)) > 140]
                    if len(hits) >= 2:
                        x = min(hits, key=lambda h: y - edge(h))
                        inside = (y - edge(x), x, y)
                y += 0.5
            if inside is None:
                print(f"  Slot{i} {names[i - 1]} ({kind}): 0 px above its top edge (its top not found inside either)")
            else:
                print(f"  Slot{i} {names[i - 1]} ({kind}): 0 px above its top edge; its highest point is {inside[0]:.1f} px below it (at x {inside[1]:.1f}, y {inside[2]:.1f})")
        else:
            print(f"  Slot{i} {names[i - 1]} ({kind}): {best[0]:.1f} px above its top edge (at x {best[1]:.1f}, y {best[2]:.1f})")
        if draw is not None:
            a0, a1 = cap(left, edge(left)), cap(left + w, edge(left + w))
            draw.line([a0, a1], fill=(0, 255, 255), width=1)
            if best is not None:
                X, Y = cap(best[1], best[2])
                draw.ellipse([X - 4, Y - 4, X + 4, Y + 4], outline=(255, 0, 255), width=2)
    if a.out:
        X0, Y0 = cap(150, -40)
        X1, Y1 = cap(560, 150)
        im.crop((int(X0), int(Y0), int(X1), int(Y1))).resize((int((X1 - X0) * 2), int((Y1 - Y0) * 2)), Image.LANCZOS).save(a.out, quality=90)
        print("wrote", a.out)


if __name__ == "__main__":
    main()
