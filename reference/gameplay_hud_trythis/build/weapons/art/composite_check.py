"""Composite the white layer silhouettes in each tier's colours the way Roblox draws them (UIGradient multiplies the
image colour and alpha) and stack them next to Figma's 2x render of the drawn tiers (Common / Uncommon square, Rare
held). Writes check_faces.png. Used to prove the silhouettes + native colours reproduce the drawn cards."""
import json, os
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
B = json.load(open(os.path.join(HERE, "boxes.json")))
S = 2
def hexc(h):
    h = h.lstrip("#"); return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], np.float32)
TIERS = {
    "Common": dict(light=[("#ffffff", 0), ("#d2d2d2", 0.6)], bottom=[("#dddddd", 0), ("#a6a6a6", 0.45), ("#505050", 1)], band="#737373", pat=[("#cacaca", 0), ("#b9b9b9", 0.6)], pa=0.32),
    "Uncommon": dict(light=[("#bdf6c2", 0), ("#a8eea6", 0.6)], bottom=[("#55eca0", 0), ("#2ee16d", 0.45), ("#02c914", 1)], band="#02c70e", pat=[("#5dc872", 0), ("#5dc872", 0.6)], pa=0.32),
    "Rare": dict(light=[("#34d4ff", 0), ("#1fb2f8", 0.6)], bottom=[("#2c9bf2", 0), ("#30aefa", 0.5), ("#2ecafc", 1)], band="#38d2ff", pat=[("#0a6fd8", 0), ("#0a6fd8", 0.6)], pa=0.5),
    "Epic": dict(light=[("#f1c4ff", 0), ("#d991ff", 0.6)], bottom=[("#c77dff", 0), ("#a64dff", 0.45), ("#7a1fe0", 1)], band="#b65cff", pat=[("#7b2fd6", 0), ("#7b2fd6", 0.6)], pa=0.4),
    "Legendary": dict(light=[("#ffd76a", 0), ("#ffa81f", 0.6)], bottom=[("#ff9a1a", 0), ("#f07800", 0.45), ("#c25400", 1)], band="#ffcf3a", pat=[("#b85f00", 0), ("#b85f00", 0.6)], pa=0.42),
}
def ramp(stops, n):
    """colour per row (n rows) for gradient stops [(hex, t)], clamped past the ends"""
    t = (np.arange(n) + 0.5) / n
    ts = [s[1] for s in stops]; cs = [hexc(s[0]) for s in stops]
    out = np.zeros((n, 3), np.float32)
    for c in range(3):
        out[:, c] = np.interp(t, ts, [v[c] for v in cs])
    return out
def alpha_ramp(stops, n):
    t = (np.arange(n) + 0.5) / n
    return np.interp(t, [s[0] for s in stops], [s[1] for s in stops]).astype(np.float32)
def over(dst, rgb, a, x, y):
    """composite rgb (h,w,3) with alpha a (h,w) onto dst (float RGBA premult-free) at (x, y)"""
    h, w = a.shape
    region = dst[y:y + h, x:x + w]
    A = a[..., None]
    region[..., :3] = rgb * A + region[..., :3] * (1 - A)
    region[..., 3:4] = A + region[..., 3:4] * (1 - A)
def layer(name, size_px, colour_rows=None, solid=None, alpha_rows=None):
    im = Image.open(os.path.join(HERE, "out", name + ".png")).convert("RGBA")
    box = B[name]
    W, H = round(box["w"] * S), round(box["h"] * S)
    im = im.resize((W, H), Image.BILINEAR)
    a = np.array(im)[..., 3].astype(np.float32) / 255
    if alpha_rows is not None:
        a = a * alpha_rows[:, None]
    if colour_rows is not None:
        rgb = np.repeat(colour_rows[:, None, :], W, axis=1)
    else:
        rgb = np.ones((H, W, 3), np.float32) * (hexc(solid) if solid else 255)
    return rgb, a, round(box["x"] * S), round(box["y"] * S)
def square(tier):
    T = TIERS[tier]
    face = np.zeros((200, 200, 4), np.float32)
    over(face, np.repeat(ramp(T["light"], 200)[:, None, :], 200, 1), np.ones((200, 200), np.float32), 0, 0)
    for args in (("sq_bottom", None, ramp(T["bottom"], round(B["sq_bottom"]["h"] * S))),):
        rgb, a, x, y = layer(args[0], None, colour_rows=args[2]); over(face, rgb, a, x, y)
    n = 200
    pc = ramp(T["pat"] + [("#ffffff", 0.66), ("#ffffff", 1)], n)
    pa = alpha_ramp([(0, T["pa"]), (0.6, T["pa"]), (0.66, 0.14), (1, 0.10)], n)
    rgb, a, x, y = layer("sq_pattern", None, colour_rows=pc, alpha_rows=pa); over(face, rgb, a, x, y)
    rgb, a, x, y = layer("sq_band", None, solid=T["band"]); over(face, rgb, a, x, y)
    sh = np.zeros((36,), np.float32); sh[:] = np.linspace(0.22, 0, 36)
    over(face, np.ones((36, 200, 3), np.float32) * 255, np.repeat(sh[:, None], 200, 1), 0, 0)
    return face
def held(tier, frame_img):
    T = TIERS[tier]
    face = np.zeros((250, 250, 4), np.float32)
    fr = np.array(frame_img).astype(np.float32)
    # R13 is 137 px design (274 at 2x) centred at (63, 65) of the frame: top-left (-5.5, -3.5) design
    fx, fy = round(-5.5 * S), round(-3.5 * S)
    big = np.zeros((300, 300, 4), np.float32)
    off = 25
    over(big, fr[..., :3], fr[..., 3] / 255, off + fx, off + fy)
    hb = B["held_panel"]
    n = round(hb["h"] * S)
    rgb, a, x, y = layer("held_panel", None, colour_rows=ramp(T["light"], n)); over(big, rgb, a, off + x, off + y)
    rgb, a, x, y = layer("held_bottom", None, colour_rows=ramp(T["bottom"], round(B["held_bottom"]["h"] * S))); over(big, rgb, a, off + x, off + y)
    pc = ramp(T["pat"] + [("#ffffff", 0.66), ("#ffffff", 1)], n)
    pa = alpha_ramp([(0, T["pa"]), (0.6, T["pa"]), (0.66, 0.14), (1, 0.10)], n)
    rgb, a, x, y = layer("held_pattern", None, colour_rows=pc, alpha_rows=pa); over(big, rgb, a, off + x, off + y)
    rgb, a, x, y = layer("held_band", None, solid=T["band"]); over(big, rgb, a, off + x, off + y)
    rgb, a, x, y = layer("held_shine", None); over(big, rgb, a, off + x, off + y)
    return big
def to_img(arr, bg=(74, 74, 74)):
    a = arr[..., 3:4]
    rgb = arr[..., :3] * a + np.array(bg, np.float32) * (1 - a)
    return Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8))

fig = Image.open(os.path.join(HERE, "../../../../gameplay_hud_weaponslots_figma_export/figma_group_2x.png")).convert("RGBA")
fbg = Image.new("RGBA", fig.size, (74, 74, 74, 255)); fbg.alpha_composite(fig); fig = fbg.convert("RGB")
frame_img = Image.open(os.path.join(HERE, "../../../../gameplay_hud_weaponslots_figma_export/final/R13.png")).convert("RGBA")
frame_img = frame_img.resize((274, 274), Image.LANCZOS)
row_fig = Image.new("RGB", (1500, 300), (74, 74, 74))
row_fig.paste(fig.crop((2 * (180 + 15) - 25, 2 * 33.65 - 25 + 0, 2 * (180 + 15) + 225, 2 * 33.65 + 225)).resize((250, 250)), (0, 0))
row_fig.paste(fig.crop((2 * (300 + 15) - 25, int(2 * 33.6) - 25, 2 * (300 + 15) + 225, int(2 * 33.6) + 225)), (300, 0))
row_fig.paste(fig.crop((2 * (420 + 15) - 25, 2 * 9 - 25, 2 * (420 + 15) + 275, 2 * 9 + 275)), (600, 0))
row_me = Image.new("RGB", (1500, 300), (74, 74, 74))
for i, t in enumerate(("Common", "Uncommon")):
    sq = square(t)
    tmp = np.zeros((250, 250, 4), np.float32); tmp[25:225, 25:225] = sq
    row_me.paste(to_img(tmp), (300 * i, 0))
row_me.paste(to_img(held("Rare", frame_img)), (600, 0))
row_new = Image.new("RGB", (1500, 300), (74, 74, 74))
for i, t in enumerate(("Common", "Uncommon", "Rare", "Epic", "Legendary")):
    sq = square(t); tmp = np.zeros((250, 250, 4), np.float32); tmp[25:225, 25:225] = sq
    row_new.paste(to_img(tmp), (300 * i, 0))
row_held = Image.new("RGB", (1500, 300), (74, 74, 74))
for i, t in enumerate(("Common", "Uncommon", "Rare", "Epic", "Legendary")):
    row_held.paste(to_img(held(t, frame_img)), (300 * i, 0))
out = Image.new("RGB", (1500, 1220), (20, 20, 20))
for k, r in enumerate((row_fig, row_me, row_new, row_held)):
    out.paste(r, (0, k * 305))
out.save(os.path.join(HERE, "check_faces.png"))
print("check_faces.png written")
