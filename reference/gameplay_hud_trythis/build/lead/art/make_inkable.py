"""Team-ink versions of the Trythis card and Leading! pictures (2026-10-19), from the import's final/ pictures.

Each baked pink piece becomes
  <name>_tint.png   grey shading (value), painted with the team ink through ImageColor3
  <name>_gloss.png  white, alpha where the art is paler than the base ink (rim light / gloss), never tinted
so lerp(ink * value, white, gloss) rebuilds the Figma piece in any ink (the 10-16 roster method,
reference/gameplay_hud_new_figma_export/make_inkable.py). The card's RimEdge (black outline + a pink edge) gets no gloss
layer. The Leading! pieces also get mirrored copies (<name>_m_*.png) for the right-side badge (Roblox can't flip an
image). check: rebuild each piece in pink and print the mean error; rebuild the card in the Figma lime and compare with
the lime pictures (R43 / R44), which were drawn separately.
"""
import json
import os
import numpy as np
from PIL import Image

SRC = "/Users/liamsantos/Roblox Splatoon/reference/gameplay_hud_trythis_figma_export/final"
PIECES = {  # key -> (name, kind)
    "R2": ("CardRimEdge", "edge"),
    "R3": ("CardRim", "ink"),
    "R4": ("CardBody", "ink"),
    "R82": ("LeadSplat", "ink"),
    "R83": ("LeadRim", "ink"),
    "R87": ("LeadDrop", "ink"),
    "R84": ("LeadGlossL", "copy"),
    "R85": ("LeadGlossB", "copy"),
    "R86": ("LeadGlossT", "copy"),
}
MIRROR = {"LeadSplat", "LeadRim", "LeadDrop", "LeadGlossL", "LeadGlossB", "LeadGlossT"}


def load(key):
    return np.asarray(Image.open(os.path.join(SRC, key + ".png")).convert("RGBA")).astype(float)


def hsv(a):
    rgb = a[..., :3] / 255.0
    mx = rgb.max(-1)
    mn = rgb.min(-1)
    return mx, np.where(mx > 1e-6, (mx - mn) / np.maximum(mx, 1e-6), 0)


def base_of(a):
    v, s = hsv(a)
    m = a[..., 3] > 200
    sel = m & (s >= np.percentile(s[m], 90))
    b = a[sel][:, :3].mean(0)
    return b / b.max()


def split(a, base, edge):
    alpha = a[..., 3]
    p = a[..., :3] / 255.0
    if edge:
        return p.max(-1), np.zeros(alpha.shape)
    b = base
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


def save(arr, name):
    img = Image.fromarray(arr.clip(0, 255).astype(np.uint8))
    img.save("ink/%s.png" % name)
    if name.split("_")[0] in MIRROR:
        parts = name.split("_", 1)
        img.transpose(Image.FLIP_LEFT_RIGHT).save("ink/%s_m_%s.png" % (parts[0], parts[1]))


pink = base_of(load("R4"))
lead_pink = base_of(load("R82"))  # the badge's own pink (#f905d9 family), more saturated than the card's
lime = base_of(load("R44"))
out = {"base_pink": (pink * 255).round().tolist(), "base_lead_pink": (lead_pink * 255).round().tolist(), "base_lime": (lime * 255).round().tolist(), "pieces": {}}
fields = {}
for key, (name, kind) in PIECES.items():
    a = load(key)
    alpha = a[..., 3]
    rec = {"key": key, "kind": kind, "size": [a.shape[1], a.shape[0]]}
    if kind == "copy":
        save(a, name + "_copy")
        rec["copy"] = "ink/%s_copy.png" % name
    else:
        ref = lead_pink if name.startswith("Lead") else pink
        v, g = split(a, ref, kind == "edge")
        fields[name] = (v, g, alpha)
        save(np.dstack([v * 255] * 3 + [alpha]), name + "_tint")
        rec["tint"] = "ink/%s_tint.png" % name
        if kind != "edge":
            save(np.dstack([np.full_like(v, 255)] * 3 + [alpha * g]), name + "_gloss")
            rec["gloss"] = "ink/%s_gloss.png" % name
        m = alpha > 200
        err = np.abs(rebuild(v, g, ref)[m] - a[m][:, :3]).mean() if m.any() else 0
        rec["err_pink"] = round(float(err), 1)
    out["pieces"][name] = rec
    print(name, key, kind, rec.get("err_pink", "-"))
# the lime cards, drawn separately in Figma: how close is the pink-made shading painted lime?
for name, key in (("CardRim", "R43"), ("CardBody", "R44")):
    v, g, alpha = fields[name]
    a = load(key)
    if a.shape[:2] == v.shape:
        m = (alpha > 200) & (a[..., 3] > 200)
        err = np.abs(rebuild(v, g, lime)[m] - a[m][:, :3]).mean()
        out["pieces"][name]["err_lime_vs_" + key] = round(float(err), 1)
        print(name, "painted lime vs", key, round(float(err), 1))
json.dump(out, open("ink/pieces.json", "w"), indent=1)
print("base pink", out["base_pink"], "lime", out["base_lime"])
