# Bakes the coloured preview art from the white Figma masks (the colour comes from a blend layer in Figma).
# colour = lerp(dark, bright, curve(alpha)) + a soft centre glow; the same idea works in Roblox as a white
# ImageLabel (ImageColor3 = bright) over a Frame (BackgroundColor3 = dark).   Run: python3 preview/bake_art.py
import os, numpy as np
from PIL import Image, ImageDraw
HERE = os.path.dirname(os.path.abspath(__file__))
ART = os.path.join(HERE, "art")
def hexrgb(h): h = h.lstrip("#"); return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], float)
def bake(mask, out, dark, bright, lo=0.3, hi=1.0, gamma=1.8, glow=0.45, glow_r=0.42, radius=0, size=None, border=None, bw=0):
    M = Image.open(os.path.join(ART, mask)).convert("RGBA")
    if size: M = M.resize(size, Image.LANCZOS)
    a = np.asarray(M).astype(float)[..., 3] / 255
    f = np.clip((a - lo) / (hi - lo), 0, 1) ** gamma
    h, w = a.shape
    yy, xx = np.mgrid[0:h, 0:w]
    r = np.hypot((xx - w / 2) / (w / 2), (yy - h / 2) / (h / 2))
    g = np.clip(1 - r / glow_r, 0, 1) ** 1.5 * glow
    d, b = hexrgb(dark), hexrgb(bright)
    rgb = d + (b - d) * f[..., None]
    rgb = rgb + (255 - rgb) * g[..., None]
    img = Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8)).convert("RGBA")
    if border:
        full = Image.new("RGBA", (w + 2 * bw, h + 2 * bw), (0, 0, 0, 0))
        ImageDraw.Draw(full).rounded_rectangle([0, 0, w + 2 * bw - 1, h + 2 * bw - 1], radius=radius + bw, fill=tuple(int(x) for x in hexrgb(border)) + (255,))
        full.paste(img, (bw, bw), rounded(w, h, radius))
        img = full
    elif radius:
        out_img = Image.new("RGBA", (w, h), (0, 0, 0, 0)); out_img.paste(img, (0, 0), rounded(w, h, radius)); img = out_img
    img.save(os.path.join(ART, out))
def rounded(w, h, r):
    m = Image.new("L", (w, h), 0); ImageDraw.Draw(m).rounded_rectangle([0, 0, w - 1, h - 1], radius=r, fill=255); return m

RAR = {  # dark, bright, border (sampled from the Figma renders)
    "common": ("#2c2c2c", "#d6d6d6", "#2e2e2e"),
    "uncommon": ("#0c5a00", "#9cff6a", "#105700"),
    "rare": ("#00485a", "#3ff0ff", "#00313c"),
    "epic": ("#4a0c90", "#ff7cff", "#5a1ca8"),
    "legendary": ("#9a6600", "#fff36a", "#a27002"),
}
if __name__ == "__main__":
    for k, (d, b, br) in RAR.items():
        bake(f"tile_{k}.png", f"c_tile_{k}.png", d, b, radius=4, border=br, bw=3)
        bake("card_pic_epic.png", f"c_pic_{k}.png", d, b, radius=6, glow=0.5, glow_r=0.5)
    SLOT = {"primary": ("#006a86", "#2df0ff", "#0f4a5e"), "secondary": ("#c46a00", "#ffff3a", "#8a5200"), "utility": ("#7a10c0", "#ff6cff", "#5a1c8a")}
    for k, (d, b, br) in SLOT.items():
        bake(f"slot_{k}.png", f"c_slot_{k}.png", d, b, lo=0.42, gamma=2.0, glow=0.42, glow_r=0.5, radius=3, border=br, bw=4)
    bake("ability_tile.png", "c_ability.png", "#3a3a3a", "#cfcfcf", radius=3, border="#262626", bw=3)
    BTN = {"purple": ("#6a1ab4", "#d860ff", "#3c0a6e"), "blue": ("#00607a", "#2be4ff", "#00384a"), "gold": ("#a87000", "#fff04a", "#6a4600"),
           "green": ("#0f7a1a", "#7dff5a", "#0a4a10"), "grey": ("#3a3a3a", "#a8a8a8", "#262626"), "red": ("#9a0a12", "#ff5a50", "#5a0408")}
    for k, (d, b, br) in BTN.items():
        bake("btn_purple.png", f"c_btn_{k}.png", d, b, gamma=1.2, glow=0.25, glow_r=0.6, radius=3, border=br, bw=2)
    print("baked")
