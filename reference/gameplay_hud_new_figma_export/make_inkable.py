"""Team-ink versions of the roster / Points splat pictures (2026-10-16, go-live): each baked green or pink piece becomes
  <K>_tint.png   grey shading (value), painted with the team ink through ImageColor3
  <K>_gloss.png  white, alpha where the art is paler than the base ink (its rim light / gloss), never tinted
so lerp(ink * value, white, gloss) rebuilds the Figma piece in any ink. s_ref = the base ink's saturation (95th pct of the
side's Body picture). RimEdge pieces (outline + edge) get no gloss layer. check: rebuild each piece in its own Figma ink
and print the mean error."""
import json
import numpy as np
from PIL import Image

SIDES = {
    "lime": {"ref": "R3", "keys": {"R1": "PointsRimEdge", "R2": "PointsRim", "R3": "PointsBody", "R4": "PointsDropS",
                                   "R6": "PointsDropL", "R17": "CardRimEdge", "R18": "CardRim", "R19": "CardBody", "R21": "CardDrop"}},
    "pink": {"ref": "R10", "keys": {"R9": "PointsRim", "R10": "PointsBody", "R11": "PointsDropS", "R13": "PointsDropL",
                                    "R72": "CardRim", "R73": "CardBody", "R75": "CardDrop"}},
}

def hsv(a):
    rgb = a[..., :3] / 255.0
    mx = rgb.max(-1)
    mn = rgb.min(-1)
    s = np.where(mx > 1e-6, (mx - mn) / np.maximum(mx, 1e-6), 0)
    return mx, s

out = {}
for side, cfg in SIDES.items():
    ref = np.asarray(Image.open("final/%s.png" % cfg["ref"]).convert("RGBA")).astype(float)
    v, s = hsv(ref)
    m = ref[..., 3] > 200
    s_ref = float(np.percentile(s[m], 95))
    # the base ink = the most saturated colours' mean, at full value
    sel = m & (s >= np.percentile(s[m], 90))
    base = ref[sel][:, :3].mean(0)
    base = base / base.max()
    for key, name in cfg["keys"].items():
        a = np.asarray(Image.open("final/%s.png" % key).convert("RGBA")).astype(float)
        alpha = a[..., 3]
        edge = name.endswith("RimEdge")
        p = a[..., :3] / 255.0
        if edge:
            v = p.max(-1)
            gloss = np.zeros_like(v)
        else:
            # per pixel least squares for p_c = base_c * k + g (k = value * (1 - gloss)), then clamp
            b = base
            sbb, sb, n = float((b * b).sum()), float(b.sum()), 3.0
            spb = (p * b[None, None, :]).sum(-1)
            sp = p.sum(-1)
            det = sbb * n - sb * sb
            k = (spb * n - sb * sp) / det
            g = (sbb * sp - sb * spb) / det
            g = np.clip(g, 0, 1)
            k = np.clip((spb - sb * g) / sbb, 0, 1 - g)
            v = np.where(g < 0.999, k / np.maximum(1 - g, 1e-3), 1.0).clip(0, 1)
            gloss = g
        tint = np.dstack([v * 255] * 3 + [alpha]).clip(0, 255).astype(np.uint8)
        Image.fromarray(tint).save("ink/%s_tint.png" % key)
        rec = {"tint": "ink/%s_tint.png" % key, "name": name, "side": side}
        if not edge:
            gl = np.dstack([np.full_like(v, 255)] * 3 + [alpha * gloss]).clip(0, 255).astype(np.uint8)
            Image.fromarray(gl).save("ink/%s_gloss.png" % key)
            rec["gloss"] = "ink/%s_gloss.png" % key
        # rebuild in the side's own ink and compare (opaque pixels)
        col = (base[None, None, :] * v[..., None]) * 255
        col = col * (1 - gloss[..., None]) + 255 * gloss[..., None]
        mm = alpha > 200
        err = np.abs(col[mm] - a[mm][:, :3]).mean() if mm.any() else 0
        rec["err"] = round(float(err), 1)
        out[key] = rec
        print(side, key, name, "s_ref %.2f" % s_ref, "mean err %.1f/255" % err, "gloss px", int((gloss * (alpha > 0)).sum()))
    print(side, "base ink", (base * 255).round())
json.dump(out, open("ink/pieces.json", "w"), indent=1)
