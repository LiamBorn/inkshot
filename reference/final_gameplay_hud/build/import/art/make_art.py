"""Template art for the FinalGameplayHUD build (2026-10-21), cut from the TEMP-page exports in this folder.

Sources (Figma file 6bTQxv11dp3IMSu63qjgwm, TEMP page "TEMP import sheet (delete me)", clones only; the design itself is
untouched): art2x.png (frame Art2x, 2x), art2xB.png (Art2xB, 2x), art25.png (Art25, 2.5x), art4x.png (Art4x, 4x).
art_pieces.json holds each clone's rect / vertex box / render box in its frame (design px). Exports from the TEMP page
are transparent (its background is 0 % opaque), so no canvas grey (30,30,30) is baked in; check() asserts it.

Every picture is cut like the import planner's pictures: the render bounds plus 1 design px on each side, so a picture
replaces the import part of the same layer at the same box.

Outputs in final/ (uploaded) and a summary in out.json (read by make_assets.py):
  9-slice, white (ImageColor3 tints them; SliceCenter from the pixels: the fixed columns hold the slanted, rounded ends
  and the 2 px middle row is the only vertical stretch, so set SliceScale = AbsoluteSize.Y / PNG height):
    <Name>Panel  white opaque fill + the 1 px black edge baked in (black stays black under any tint)
    <Name>Fill   the same shape, white, no edge (glows, shines, gold rows, masks)
    <Name>Gloss  the top gloss at full strength (Figma draws it at 10 %: ImageTransparency 0.9)
    KillStripGlow  KillStripFill blurred like the preview's drop-shadow(0 0 6px) (sigma 3 design px), with its margin
  InkTint (the Trythis method, gameplay_hud_trythis/build/lead/art/make_inkable.py): <Name>_tint = grey shading painted
  with the team ink through ImageColor3, <Name>_gloss = white highlights drawn on top, never tinted.
  GooPlate (the coin line's orange plate without droplets, coin or text; 9-slice: the splashy ends fixed) + GooDrop1-5.
  KillArrow (the white double chevron, 4x).
"""
import json
import os
import numpy as np
from PIL import Image, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
os.chdir(HERE)
os.makedirs("final", exist_ok=True)
os.makedirs("check", exist_ok=True)
P = json.load(open("art_pieces.json"))
IMG = {k: np.asarray(Image.open(v["file"]).convert("RGBA")).astype(float) for k, v in P.items()}
OUT = {}


def find(frame, name):
    return next(p for p in P[frame]["pieces"] if p["name"] == name)


def cut(frame, name):
    """The planner's convention: render bounds - 1 px .. + ceil + 2 px (design), at the frame's scale."""
    p, s = find(frame, name), P[frame]["scale"]
    rx, ry, rw, rh = p["render"]
    x0, y0 = rx - 1, ry - 1
    w, h = int(np.ceil(rw)) + 2, int(np.ceil(rh)) + 2
    X0, Y0 = int(round(x0 * s)), int(round(y0 * s))
    X1, Y1 = X0 + int(round(w * s)), Y0 + int(round(h * s))
    a = IMG[frame][Y0:Y1, X0:X1].copy()
    bx, by = p["box"][0], p["box"][1]
    # where the picture sits relative to the Figma layer's own box (its vertex bounds), design px
    place = {"offset": [round(x0 - bx, 2), round(y0 - by, 2)], "size": [w, h], "layer_box": [round(p["box"][2], 2), round(p["box"][3], 2)]}
    return a, s, place, p["id"]


def check(a, name):
    """No canvas colour baked in: transparent pixels are fully clear, edges are not (30,30,30)-tinted."""
    clear = a[..., 3] == 0
    assert clear.any(), name + ": no transparent pixels"
    solid_grey = (a[..., 3] == 255) & (np.abs(a[..., :3] - 30).max(-1) < 2)
    return int(solid_grey.sum())


def save(arr, name, s, place, layer, kind, extra=None):
    img = Image.fromarray(arr.clip(0, 255).round().astype(np.uint8))
    img.save("final/%s.png" % name)
    rec = {"file": "final/%s.png" % name, "png": list(img.size), "px_per_design": s, "layer": layer, "kind": kind}
    rec.update(place)
    if extra:
        rec.update(extra)
    OUT[name] = rec
    return rec


def slice_center(alpha, fixed=None, tol=2.5):
    """Columns whose alpha profile equals the middle column's hold no slant or corner: they may stretch. The middle row
    is 2 px at the vertical centre. fixed = (left, right) image px overrides the columns (the goo plate)."""
    H, W = alpha.shape
    if fixed:
        xl, xr = fixed
    else:
        xc = W // 2
        ref = alpha[:, xc]
        same = np.abs(alpha - ref[:, None]).max(0) <= tol
        xl = xc
        while xl > 0 and same[xl - 1]:
            xl -= 1
        xr = xc
        while xr < W - 1 and same[xr + 1]:
            xr += 1
        xl, xr = xl + 2, xr - 2
    yc = H // 2
    return [int(xl), int(yc - 1), int(xr), int(yc + 1)]


def whiteness(a):
    """max deviation of the colour from white where alpha > 0 (premultiplied edges excluded)."""
    m = a[..., 3] > 8
    return float(np.abs(a[..., :3][m] - 255).max()) if m.any() else 0.0


# ---------------------------------------------------------------- 9-slice panels, fills, glosses
PANELS = [  # (name, Figma layer of the panel, Figma opacity of the fill, gloss source frame / piece)
    ("Timer", "1189:326 Timer/Panel", 0.94, ("art2x", "TimerGloss")),
    ("Tag", "1189:340 Tag Counter/Panel", 0.94, ("art2x", "TagGloss")),
    ("Currency", "1193:775 Currency/Panel", 0.94, ("art2x", "CurrencyGloss")),
    ("KillStrip", "1189:485 Kill 3/Strip (30.72 px tall)", 0.88, ("art2xB", "KillStripGloss")),
    ("Map", "1193:793 M MAP plate/Panel", 0.94, ("art2x", "MapGloss")),
]
report = []
for name, layer, op, (gf, gp) in PANELS:
    for part, piece, frame in ((name + "Panel", name + "Panel", "art2xB"), (name + "Fill", name + "Fill", "art2xB"), (name + "Gloss", gp, gf)):
        a, s, place, lid = cut(frame, piece)
        grey = check(a, part)
        out = a.copy()
        if part.endswith("Panel"):
            # white fill + black edge: keep the pixels as exported (RGB black at the edge, white inside)
            pass
        else:
            out[..., :3] = 255.0  # pure white (edge pixels of a white shape export as white anyway)
        sc = slice_center(out[..., 3], tol=4.5 if part.endswith("Gloss") else 2.5)  # Figma dithers gradients by ~2 levels
        look = {"ImageColor3": "#08080B", "ImageTransparency": round(1 - op, 2)} if not part.endswith("Gloss") else {"ImageColor3": "#FFFFFF", "ImageTransparency": 0.9}
        rec = save(out, part if part != "KillStripPanel" else "KillStrip", s, place, lid + (" (" + layer + ")" if part.endswith("Panel") else ""), "9slice",
                   {"slice_center": sc, "figma_look": look})
        report.append("%-16s %4dx%-4d slice %s grey %d white-dev %.0f" % (part, rec["png"][0], rec["png"][1], sc, grey, whiteness(out) if not part.endswith("Panel") else -1))

# glow for the gold / red kill rows: the fill blurred like CSS drop-shadow(0 0 6px) = Gaussian sigma 3 design px
a, s, place, lid = cut("art2xB", "KillStripFill")
pad = int(round(9 * s))
alpha = np.pad(a[..., 3], pad)
blur = np.asarray(Image.fromarray(alpha.astype(np.uint8)).filter(ImageFilter.GaussianBlur(3 * s))).astype(float)
glow = np.dstack([np.full_like(blur, 255.0)] * 3 + [blur])
gplace = {"offset": [round(place["offset"][0] - 9, 2), round(place["offset"][1] - 9, 2)], "size": [place["size"][0] + 18, place["size"][1] + 18], "layer_box": place["layer_box"]}
rec = save(glow, "KillStripGlow", s, gplace, lid + " (KillStripFill blurred, sigma 3 design px, 9 px margin)", "9slice",
           {"slice_center": slice_center(blur), "figma_look": {"ImageColor3": "#FFC83C", "ImageTransparency": 0.3, "note": "preview: drop-shadow(0 0 6px rgba(255,200,60,0.7)) under the gold row"}})
report.append("%-16s %4dx%-4d slice %s" % ("KillStripGlow", rec["png"][0], rec["png"][1], rec["slice_center"]))

# ---------------------------------------------------------------- InkTint (grey shading + white gloss)
def hsv(a):
    rgb = a[..., :3] / 255.0
    mx, mn = rgb.max(-1), rgb.min(-1)
    return mx, np.where(mx > 1e-6, (mx - mn) / np.maximum(mx, 1e-6), 0)


def base_of(a):
    v, sat = hsv(a)
    m = a[..., 3] > 200
    sel = m & (sat >= np.percentile(sat[m], 90))
    b = a[sel][:, :3].mean(0)
    return b / b.max()


def split(a, b):
    p = a[..., :3] / 255.0
    sbb, sb, n = float((b * b).sum()), float(b.sum()), 3.0
    spb = (p * b[None, None, :]).sum(-1)
    sp = p.sum(-1)
    det = sbb * n - sb * sb
    g = np.clip((sbb * sp - sb * spb) / det, 0, 1)
    k = np.clip((spb - sb * g) / sbb, 0, 1 - g)
    v = np.where(g < 0.999, k / np.maximum(1 - g, 1e-3), 1.0).clip(0, 1)
    return v, g


def rebuild(v, g, ink):
    col = (ink[None, None, :] * v[..., None]) * 255
    return col * (1 - g[..., None]) + 255 * g[..., None]


def err(v, g, alpha, ink, target):
    m = (alpha > 200) & (target[..., 3] > 200)
    return round(float(np.abs(rebuild(v, g, ink)[m] - target[..., :3][m]).mean()), 1)


INK = [  # (output name, frame, piece, cross-check piece (another ink, same shape and size) or None)
    ("PointsSplatL", "art2x", "PointsSplatL", None),
    ("PointsSplatR", "art2x", "PointsSplatR", None),
    ("PointsDrop", "art2x", "PointsDropL", "PointsDropR"),
    ("CardSplat", "art2x", "CardSplat", "CardSplatPink"),
]
bases = {}
for name, frame, piece, other in INK:
    a, s, place, lid = cut(frame, piece)
    check(a, name)
    b = base_of(a)
    v, g = split(a, b)
    alpha = a[..., 3]
    save(np.dstack([v * 255] * 3 + [alpha]), name + "_tint", s, place, lid, "inktint",
         {"base_ink": [int(round(x)) for x in b * 255], "pair": name + "_gloss"})
    save(np.dstack([np.full_like(v, 255)] * 3 + [alpha * g]), name + "_gloss", s, place, lid, "inktint_gloss", {"pair": name + "_tint"})
    e_self = err(v, g, alpha, b, a)
    line = "%-14s base %s self-rebuild %.1f/255" % (name, [int(round(x)) for x in b * 255], e_self)
    if other:
        o, *_ = cut(frame, other)
        ob = base_of(o)
        line += " | painted %s vs Figma's %s: %.1f/255" % ([int(round(x)) for x in ob * 255], other, err(v, g, alpha, ob, o))
        OUT[name + "_tint"]["cross_check"] = {"other": other, "other_base": [int(round(x)) for x in ob * 255], "err": err(v, g, alpha, ob, o)}
        # proof picture: Figma's other-ink piece | this tint painted with that ink
        reb = np.dstack([rebuild(v, g, ob), alpha])
        both = np.concatenate([o, reb], 1)
        bg = np.zeros_like(both); bg[..., :3] = (40, 110, 60); bg[..., 3] = 255
        k = both[..., 3:4] / 255.0
        Image.fromarray((both[..., :3] * k + bg[..., :3] * (1 - k)).astype(np.uint8)).save("check/%s_vs_%s.png" % (name, other))
    report.append(line)
    bases[name] = b

# the two 120 px cards (lime 5th / pink 4th) as a second proof for the card split
a, s, place, lid = cut("art2x", "CardSplatLime120")
o, *_ = cut("art2x", "CardSplatPink120")
b, ob = base_of(a), base_of(o)
v, g = split(a, b)
report.append("CardSplat 120px lime->pink check: %.1f/255" % err(v, g, a[..., 3], ob, o))

# ---------------------------------------------------------------- goo plate + droplets, arrow
a, s, place, lid = cut("art25", "GooPlate")
check(a, "GooPlate")
H, W = a.shape[:2]
# the splashy ends: columns where the plate reaches above / below its bar (bar = the plate's straight middle band)
alpha = a[..., 3] > 128
top = np.array([np.argmax(alpha[:, x]) if alpha[:, x].any() else H for x in range(W)])
bot = np.array([H - 1 - np.argmax(alpha[::-1, x]) if alpha[:, x].any() else -1 for x in range(W)])
OUT["_goo_profile"] = {"top": top.tolist(), "bottom": bot.tolist()}
GOO_COLS = (250, 650)  # the bar region (100-260 design px): no splash reaches past the bar here, so it may stretch
save(a, "GooPlate", s, place, lid + " (Group 516 of the coin line: Outline, Body, Bar, Waves, Bar Line, Gloss)", "9slice",
     {"slice_center": slice_center(a[..., 3], fixed=GOO_COLS), "figma_look": {"ImageColor3": "#FFFFFF", "note": "baked orange; do not tint"}})
for i in range(1, 6):
    d, s2, pl2, lid2 = cut("art25", "GooDrop%d" % i)
    check(d, "GooDrop%d" % i)
    save(d, "GooDrop%d" % i, s2, pl2, lid2, "picture", {})
d, s4, pl4, lid4 = cut("art4x", "KillArrow")
d[..., :3] = 255.0
save(d, "KillArrow", s4, pl4, lid4 + " (the double chevron, white)", "picture", {"figma_look": {"ImageColor3": "#38D9FF", "note": "tint per row: team ink, #1D1230 on a gold row, white on a red row (preview)"}})

json.dump(OUT, open("out.json", "w"), indent=1)
print("\n".join(report))
print(len([k for k in OUT if not k.startswith("_")]), "pictures in final/")
