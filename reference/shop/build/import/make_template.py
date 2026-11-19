"""code/plan_import.lua (the raw import's plan) -> code/plan_template.lua: the runtime template
StarterGui.UI.Drafts.WeaponShopScreen_Final with the tree and names of reference/shop/build/CONTRACT.md §3.
Same builder, so the importer's checks (11 sizes, inner boxes) run on it too. Geometry is Figma's (board px from the
Base Color corner); every box below comes from the import plan or from the Kit geometry measured in Figma (2026-11-04):
  Featured card box = the Border vector (81, 97, 871.68 x 814.08); Featured.Art = K_ART (border + shadow + art, Kit);
  splats = K_SPLAT (white, tinted), Crop (Figma FILL), their own size + turn: corner splats as the import;
  BuyBtn = the flat price box; Face = the white-bodied face tinted #FFC25A; SelectedFace = the Kit's selected face
  (halftone baked in), same box, ImageTransparency 1; OwnedFace = the face tinted #1B1B1B, hidden; Splat = the yellow
  price splat at its Figma spot in the panel's frame (Featured -3.89, 36.51, 97.83 x 95.69, turn -41.39; cards -6.88,
  25.03, 70 x 73.02, turn -33.57), ImageTransparency 1, under Label;
  card Face frame = the face rect at +3.8, +4.1 (250.73 x 336.88) holding Art / Shade / Item;
  Discount.Shape = K_DISC (the sticker's panel turned 2 deg, art already turned), Label turned -2 (Roblox);
  cards without a tag get a hidden Tag (deals Card2: EPIC look, packs Card1: POPULAR look); Templates.Tags holds the
  four tag looks (EPIC, NEW, POPULAR, BEST VALUE) for the binder; Templates.Gem = the gem icon;
  Gain "+500" per counter (hidden): left edge at icon.x + 0.2 icon.w, top 6 px under the holder, Figma 27 px (preview);
  Toast: hidden, centred at the board's bottom (960, 1012), 1000 x 41.6; FlyLayer = the whole board;
  FocusRing = the Featured price box + 8 px (hidden), white 4 px ring + a green Glow band.
Background (+ Pattern) and Templates are built on the Board and moved to Screen by post_template.lua."""
import json, re
TOKEN = re.compile(r'(\w+)=("(?:[^"\\]|\\.)*"|\{[^{}]*\}|[-\d.]+)')
def parse(line):
    e = {}
    for k, v in TOKEN.findall(line):
        if v.startswith('"'): e[k] = json.loads(v)
        elif v.startswith("{"): e[k] = [float(x) if "." in x else int(x) for x in v[1:-1].split(",")]
        else: e[k] = float(v) if "." in v else int(v)
    return e
raw = [parse(l) for l in open("code/plan_import.lua", encoding="utf-8") if l.strip().startswith("{i=")]
R = {e["i"]: e for e in raw}
kids = {}
for e in raw: kids.setdefault(e["p"], []).append(e)
def child(pi, name, nth=1):
    hits = [e for e in kids.get(pi, []) if e["n"] == name]
    return hits[nth - 1]
# absolute top-left (unrotated chains) of raw elements
ABS = {0: (0.0, 0.0)}
for e in raw:
    px, py = ABS[e["p"]]
    ABS[e["i"]] = (px + e["cx"] - e["w"] / 2, py + e["cy"] - e["h"] / 2)

out = []
def num(v):
    s = ("%.2f" % v).rstrip("0").rstrip(".")
    return "0" if s in ("-0", "") else s
def val(v):
    if isinstance(v, str): return json.dumps(v, ensure_ascii=False)
    if isinstance(v, (list, tuple)): return "{" + ",".join(val(x) for x in v) + "}"
    return num(v) if isinstance(v, float) else str(v)
ORDER = ["v", "font", "tint", "imgT", "r", "img", "bg", "corner", "stroke", "shadows", "clip"]
def E(k, n, p, cx, cy, w, h, **f):
    i = len(out) + 1
    parts = ["i=%d" % i, "p=%d" % p, 'k="%s"' % k, 'n="%s"' % n]
    for key in ORDER:
        if key in f and f[key] is not None: parts.append("%s=%s" % (key, val(f.pop(key))))
    parts += ["cx=" + num(cx), "cy=" + num(cy), "w=" + num(w), "h=" + num(h)]
    for key in ("ts", "ax", "color", "tstroke", "multi", "t"):
        if key in f and f[key] is not None: parts.append("%s=%s" % (key, val(f.pop(key))))
    assert not f, f
    out.append("{" + ",".join(parts) + "}")
    return i
def copy(e, p, dx=0.0, dy=0.0, **over):
    """re-emit a raw element under new parent p, its centre moved by (dx, dy) (= old parent origin - new parent origin)."""
    f = {k: v for k, v in e.items() if k not in ("i", "p", "k", "n", "cx", "cy", "w", "h", "fill")}
    f.update(over)
    name = f.pop("name", e["n"])
    return E(e["k"], name, p, e["cx"] + dx, e["cy"] + dy, e["w"], e["h"], **f)
def copy_tree(e, p, dx=0.0, dy=0.0, **over):
    i = copy(e, p, dx, dy, **over)
    for c in kids.get(e["i"], []): copy_tree(c, i)
    return i
YEL, GREEN, OWNED = [255, 194, 90], [73, 243, 101], [27, 27, 27]

# ---------------------------------------------------------------- Background (moved to Screen after the build)
bg = E("F", "Background", 0, 960, 540, 1920, 1080, bg=[192, 92, 255, 0])
E("L", "Pattern", bg, 960, 540, 1920, 1080, img="R1")
# ---------------------------------------------------------------- SplatsBehind (as the import)
sb = R[3]; i_sb = copy(sb, 0)
for c in kids[3]: copy(c, i_sb)
# ---------------------------------------------------------------- Featured
F0 = (81.0, 97.0)                       # the card box (the Border vector)
FA = ABS[22]                            # the import's Featured origin
fdx, fdy = FA[0] - F0[0], FA[1] - F0[1]
f = E("F", "Featured", 0, F0[0] + 871.68 / 2, F0[1] + 814.08 / 2, 871.68, 814.08)
E("L", "Art", f, -18.28 + 909 / 2, -8.68 + 851 / 2, 909, 851, img="K_ART")
E("L", "SplatOnBorder", f, 925 - F0[0], 700 - F0[1], 120, 120, tint=GREEN, r=40.0, img="K_SPLAT")
copy_tree(R[26], f, fdx, fdy)                                   # FeaturedTag > Shape, Label
hx, hy = ABS[29][0] - F0[0], ABS[29][1] - F0[1]                 # the import's Heading origin
copy(child(29, "Title"), f, hx, hy)
copy(child(29, "Subtitle"), f, hx, hy)
rt = R[33]; rtx, rty = ABS[33][0] - F0[0], ABS[33][1] - F0[1]  # RarityTag = the inner Tag's box
i_rt = E("F", "RarityTag", f, rtx + rt["w"] / 2, rty + rt["h"] / 2, rt["w"], rt["h"])
for c in kids[33]: copy(c, i_rt)
copy(R[36], f, fdx, fdy)                                        # Includes
i_tm = copy(R[37], f, fdx, fdy)                                 # Timer > Pill (ImageLabel, native fill), Clock, Label
for c in kids[37]:
    if c["n"] == "Pill": E("L", "Pill", i_tm, c["cx"], c["cy"], c["w"], c["h"], bg=c["bg"], corner=c["corner"])
    else: copy(c, i_tm)
i_pr = copy(R[41], f, fdx, fdy)                                 # Price
def buy(src_btn, parent, face, sel, splat, pivot):
    """a price button: the flat box + Face / SelectedFace / OwnedFace / Splat / Label (Pose added after the build)."""
    b = copy(src_btn, parent)
    fe = child(src_btn["i"], "Face"); lab = child(src_btn["i"], "Label")
    E("L", "Face", b, fe["cx"], fe["cy"], fe["w"], fe["h"], tint=YEL, img=face)
    E("L", "SelectedFace", b, fe["cx"], fe["cy"], fe["w"], fe["h"], imgT=1, img=sel)
    E("L", "OwnedFace", b, fe["cx"], fe["cy"], fe["w"], fe["h"], v=0, tint=OWNED, img=face)
    E("L", "Splat", b, pivot[0], pivot[1], splat[0], splat[1], tint=YEL, imgT=1, r=splat[2], img="K_SPLAT")
    copy(lab, b)
    return b
buy(child(41, "BuyBtn"), i_pr, "K_FACEF", "K_SELF", (97.83, 95.69, -41.39), (-3.89, 36.51))
copy_tree(child(41, "OldPrice"), i_pr)                          # Rotation -8: Label + Strike
dsc = child(41, "Discount"); i_d = copy(dsc, i_pr)
dox, doy = ABS[dsc["i"]]
E("L", "Shape", i_d, 593.58 + 0.135 - dox, 802.02 + 0.19 - doy, 82, 35, tint=[243, 73, 110], img="K_DISC")
st = child(dsc["i"], "Sticker"); sl = child(st["i"], "Label")
ox, oy = sl["cx"] - st["w"] / 2, sl["cy"] - st["h"] / 2          # the label's offset from the sticker centre, turned -2
import math
th = math.radians(-2)
copy(sl, i_d, (st["cx"] + ox * math.cos(th) - oy * math.sin(th)) - sl["cx"], (st["cy"] + ox * math.sin(th) + oy * math.cos(th)) - sl["cy"], r=-2.0)
# ---------------------------------------------------------------- the two card rows
TAGS = {}                               # tag looks for Templates.Tags: text -> (sticker element)
def tag_of(card_i):
    for c in kids.get(card_i, []):
        if c["n"] == "Tag":
            st = c
            while kids.get(st["i"]) and kids[st["i"]][0]["n"] in ("Inner", "Sticker"): st = kids[st["i"]][0]
            return c, st
    return None, None
def card(src, parent, dx, dy, placeholder):
    c = copy(src, parent, dx, dy)
    copy(child(src["i"], "Plate"), c)
    fx, fy, fw, fh = 3.8, 4.1, 250.73, 336.88
    fc = E("F", "Face", c, fx + fw / 2, fy + fh / 2, fw, fh)
    for nm in ("Art", "Shade", "Item"):
        copy(child(src["i"], nm), fc, -fx, -fy)
    tag, st = tag_of(src["i"])
    if tag:
        t = E("F", "Tag", c, tag["cx"], tag["cy"], tag["w"], tag["h"])
        for k2 in kids[st["i"]]: copy(k2, t)
        TAGS[child(st["i"], "Label")["t"]] = st
    else:
        ph_card, look = placeholder
        t = E("F", "Tag", c, ph_card[0], ph_card[1], look["w"], look["h"], v=0)
        for k2 in kids[look["i"]]: copy(k2, t)
    copy(child(src["i"], "Name"), c); copy(child(src["i"], "Sub"), c)
    buy(child(src["i"], "BuyBtn"), c, "K_FACEC", "K_SELC", (70, 73.02, -33.57), (-6.88, 25.03))
    return c
def row(sec_i, cards_i, name, placeholders):
    sec = R[sec_i]; s = copy(sec, 0)
    hd = child(sec_i, "Header"); copy_tree(hd, s)
    for c in kids[sec_i]:
        if c["n"] == "Refresh": copy(c, s)
    cx0, cy0 = ABS[cards_i][0] - ABS[sec_i][0], ABS[cards_i][1] - ABS[sec_i][1]
    for n in (1, 2, 3):
        card(child(cards_i, "Card%d" % n), s, cx0, cy0, placeholders.get(n))
    return s
# placeholders: deals Card2 = Card1's EPIC tag spot + look; packs Card1 = POPULAR (packs Card2) spot + look
d1_tag, d1_st = tag_of(child(62, "Card1")["i"]); p2_tag, p2_st = tag_of(child(121, "Card2")["i"])
row(57, 62, "DailyDeals", {2: ((d1_tag["cx"], d1_tag["cy"]), d1_st)})
row(117, 121, "CurrencyPacks", {1: ((p2_tag["cx"], p2_tag["cy"]), p2_st)})
# ---------------------------------------------------------------- Left: BackBtn
bb = R[19]; bx, by = ABS[19]
left = E("F", "Left", 0, bx + bb["w"] / 2, by + bb["h"] / 2, bb["w"], bb["h"])
copy_tree(bb, left, -bx, -by + 0)                               # BackBtn fills Left
# ---------------------------------------------------------------- Right: Coins, Gems (+ Gain)
cn, gm = R[13], R[7]
(cx0, cy0), (gx0, gy0) = ABS[13], ABS[7]
x0, y0 = min(cx0, gx0), min(cy0, gy0)
x1, y1 = max(cx0 + cn["w"], gx0 + gm["w"]), max(cy0 + cn["h"], gy0 + gm["h"])
right = E("F", "Right", 0, (x0 + x1) / 2, (y0 + y1) / 2, x1 - x0, y1 - y0)
def counter(src, ox, oy, icon_box, holder_bottom):
    c = copy(src, right, ox - x0 - src["cx"] + src["w"] / 2, oy - y0 - src["cy"] + src["h"] / 2)
    for k2 in kids[src["i"]]:
        copy_tree(k2, c)
    gl = icon_box[0] + icon_box[2] * 0.2 - ox
    E("T", "Gain", c, gl + 70, holder_bottom + 6 + 31.19 / 2 - oy, 140, 31.19, v=0, ts=31.19, ax="L", t="+500")
    return c
counter(cn, cx0, cy0, (1414, 31, 49.5), 34.3 + 42.9)
counter(gm, gx0, gy0, (1640, 24, 61), 33.1 + 43.1)
# ---------------------------------------------------------------- Toast, FlyLayer, FocusRing
E("T", "Toast", 0, 960, 1012, 1000, 41.58, v=0, ts=41.58, tstroke=[27, 27, 27, 0, 3], t="")
E("F", "FlyLayer", 0, 960, 540, 1920, 1080)
fb = (ABS[R[41]["i"]][0] + 179.5 - 127.5, ABS[41][1] + 64.4 - 35)   # the Featured BuyBtn's top-left (board)
ring = E("F", "FocusRing", 0, fb[0] - 8 + 271 / 2, fb[1] - 8 + 86 / 2, 271, 86, v=0, corner=16, stroke=[255, 255, 255, 0, 4, "O"])
E("F", "Glow", ring, 271 / 2, 86 / 2, 279, 94, corner=20, stroke=[73, 243, 101, 0.55, 10, "O"])
# ---------------------------------------------------------------- Templates (moved to Screen after the build)
tp = E("F", "Templates", 0, 960, 540, 600, 300, v=0)
E("L", "Gem", tp, 60, 60, 49.8, 49.8, r=15.0, img="R7")
tg = E("F", "Tags", tp, 300, 150, 560, 60)
for n, (text, st) in enumerate(sorted(TAGS.items())):
    t = E("F", text, tg, 70 + n * 140, 30, st["w"], st["h"])
    for k2 in kids[st["i"]]: copy(k2, t)
open("code/plan_template.lua", "w", encoding="utf-8").write("{\n" + ",\n".join(out) + "\n}\n")
data = open("code/plan_template.lua", "rb").read(); h = 0
for b in data: h = (h * 31 + b) % 2**32
print("plan_template.lua:", len(out), "elements,", len(data), "bytes, checksum", h, "| tag looks:", sorted(TAGS))
