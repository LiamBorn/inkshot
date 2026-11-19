"""Runtime art for the LobbyHUDNewPolished template (2026-11-02, lhp-import). Plain python3 (PIL + numpy).

The lit tab splat (Figma [Holder] / [Shadow] / [Glow], one blue image) must take every tab's ink at runtime (★ D2,
ImageColor3). A multiply tint can only darken, and the drawn splat is a blue base with lighter, whiter highlights,
so it is split in two layers that rebuild the drawn blue exactly when the Holder is tinted with the Loadout ink:
  Holder = grey g (white where the splat is the pure base colour), the splat's alpha    -> ImageColor3 = the ink
  Gloss  = white, alpha s x the splat's alpha (the highlights)                          -> never tinted
  drawn colour c = (1 - s) * g * T + s * 255   (per pixel least squares, T = the base ink fitted to the whole splat)
Each tab's ink is then fitted to the preview's tinted splats (reference/lobby_hud_polished/preview/art/parts/
hl_holder_<tab>.png, the look the videos show), so Holder x ink + Gloss reproduces them.
  Glow   = white, the blurred glow's alpha (R2 framing)                                 -> ImageColor3 = the ink
  Shadow = the Holder picture again (ImageColor3 = the ink, 70 % transparent, as Figma's 30 % copy)
SPAWN's ShineMask = white, the alpha of the uploaded Body picture (R21 framing), as the 10-19 masks were made.
Outputs art/*.png (+ art/inks.json, art/check_tints.png)."""
import json
import os

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
EXPORT = os.path.join(HERE, "..", "..", "..", "lobby_hud_polished_figma_export")
PARTS = os.path.join(HERE, "..", "..", "preview", "art", "parts")
OUT = os.path.join(HERE, "art")
os.makedirs(OUT, exist_ok=True)


def rgba(path):
    return np.asarray(Image.open(path).convert("RGBA")).astype(np.float64)


def decompose(img, T):
    """per pixel (u, s) with c = u*T + 255*s, 0 <= s <= 1, 0 <= u <= 1 - s (u = g * (1 - s))"""
    c = img[..., :3]
    A = np.stack([np.broadcast_to(T, c.shape), np.full(c.shape, 255.0)], axis=-1)  # (..., 3, 2)
    AtA = np.einsum("...ki,...kj->...ij", A, A)
    Atc = np.einsum("...ki,...k->...i", A, c)
    sol = np.linalg.solve(AtA + np.eye(2) * 1e-9, Atc[..., None])[..., 0]
    u, s = sol[..., 0], sol[..., 1]
    s = np.clip(s, 0, 1)
    u = np.clip((c - 255 * s[..., None]) @ T / (T @ T), 0, None)  # refit u with the clamped s
    u = np.minimum(u, 1 - s)
    return u, s


def rebuild(u, s, T):
    return u[..., None] * T + 255 * s[..., None]


# --- fit the base ink T on the preview's blue splat (85 x 89, the Figma render) -------------------------------------
blue = rgba(os.path.join(PARTS, "hl_holder.png"))
mask = blue[..., 3] > 200
best = None
for r in range(20, 121, 4):
    for g in range(120, 221, 4):
        for b in range(220, 256, 5):
            T = np.array([r, g, b], float)
            u, s = decompose(blue, T)
            err = np.abs(rebuild(u, s, T) - blue[..., :3])[mask].mean()
            if best is None or err < best[0]:
                best = (err, T)
err, T_BLUE = best
u_b, s_b = decompose(blue, T_BLUE)
print("base ink (Loadout) %s, mean error %.2f / 255" % (T_BLUE.astype(int).tolist(), err))

# --- each tab's ink from the preview's tinted splats ------------------------------------------------------------------
inks = {"Loadout": T_BLUE.round().astype(int).tolist()}
errors = {"Loadout": round(float(err), 2)}
for tab, file in (("Inventory", "hl_holder_inventory.png"), ("Shop", "hl_holder_shop.png"),
                  ("Gamemodes", "hl_holder_gamemodes.png"), ("Pass", "hl_holder_pass.png")):
    tint = rgba(os.path.join(PARTS, file))
    m = mask & (tint[..., 3] > 200)
    rest = tint[..., :3] - 255 * s_b[..., None]
    T = np.array([(u_b[m] * rest[m][:, k]).sum() / (u_b[m] ** 2).sum() for k in range(3)])
    T = np.clip(T, 0, 255)
    e = np.abs(rebuild(u_b, s_b, T) - tint[..., :3])[m].mean()
    inks[tab] = T.round().astype(int).tolist()
    errors[tab] = round(float(e), 2)
    print("%-9s ink %s, mean error %.2f / 255" % (tab, inks[tab], e))

# --- the full-size art (R3 = the uploaded Holder / Shadow picture, FIT-padded to the 85 x 89 node) ---------------------
src = rgba(os.path.join(EXPORT, "final", "R3.png"))
a = src[..., 3]
u, s = decompose(src, T_BLUE)
g = np.where(1 - s > 1e-6, u / np.maximum(1 - s, 1e-6), 1.0)
g = np.clip(g, 0, 1)
holder = np.zeros_like(src)
holder[..., :3] = (255 * g)[..., None]
holder[..., 3] = a
gloss = np.zeros_like(src)
gloss[..., :3] = 255
gloss[..., 3] = a * s
# transparent pixels keep a white RGB (a clear black bleeds a dark seam when Roblox scales the picture)
holder[..., :3] = np.where(a[..., None] > 0, holder[..., :3], 255)
Image.fromarray(holder.round().astype(np.uint8), "RGBA").save(os.path.join(OUT, "light_holder.png"))
Image.fromarray(gloss.round().astype(np.uint8), "RGBA").save(os.path.join(OUT, "light_gloss.png"))

glow = rgba(os.path.join(EXPORT, "final", "R2.png"))
white = np.zeros_like(glow)
white[..., :3] = 255
white[..., 3] = glow[..., 3]
Image.fromarray(white.round().astype(np.uint8), "RGBA").save(os.path.join(OUT, "light_glow.png"))

body = rgba(os.path.join(EXPORT, "final", "R21.png"))
m2 = np.zeros_like(body)
m2[..., :3] = 255
m2[..., 3] = body[..., 3]
Image.fromarray(m2.round().astype(np.uint8), "RGBA").save(os.path.join(OUT, "spawn_shine_mask.png"))

# --- check: rebuild every tab at full size over the bar colour, beside the preview's tints ----------------------------
def over(fg, bg):
    al = fg[..., 3:4] / 255
    return fg[..., :3] * al + bg * (1 - al)


bar = np.array([22, 26, 42], float)
rows = []
for tab, file in (("Loadout", "hl_holder.png"), ("Inventory", "hl_holder_inventory.png"), ("Shop", "hl_holder_shop.png"),
                  ("Gamemodes", "hl_holder_gamemodes.png"), ("Pass", "hl_holder_pass.png")):
    T = np.array(inks[tab], float)
    base = np.zeros_like(holder)
    base[..., :3] = holder[..., :3] / 255 * T
    base[..., 3] = holder[..., 3]
    comp = over(base, np.broadcast_to(bar, base.shape[:2] + (3,)).copy())
    comp = over(gloss, comp)
    mine = Image.fromarray(comp.round().astype(np.uint8), "RGB").resize((170, 178), Image.LANCZOS)
    ref = rgba(os.path.join(PARTS, file))
    refc = Image.fromarray(over(ref, np.broadcast_to(bar, ref.shape[:2] + (3,)).copy()).round().astype(np.uint8), "RGB").resize((170, 178), Image.LANCZOS)
    row = Image.new("RGB", (350, 178), (40, 40, 48))
    row.paste(refc, (0, 0))
    row.paste(mine, (180, 0))
    rows.append(row)
sheet = Image.new("RGB", (350 * 5 + 40, 178), (40, 40, 48))
for k, row in enumerate(rows):
    sheet.paste(row, (k * 358, 0))
sheet.save(os.path.join(OUT, "check_tints.png"))
json.dump({"inks": inks, "mean_error_255": errors, "note": "ImageColor3 for Light.Holder / Shadow / Glow per tab; Gloss is never tinted"},
          open(os.path.join(OUT, "inks.json"), "w"), indent=1)
print("wrote", sorted(os.listdir(OUT)))
