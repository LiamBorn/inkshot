"""The template's own pictures (PassScreen_Missions), made from the Kit export (dl/kit.png, Figma clones on my TEMP page,
2x, effects removed, fills white) and the import's pictures. Output: kit/final/T*.png + kit/kit_art.json (each picture's
size, its design-px box relative to the part it belongs to, 9-slice centres).

- Glows (E2): the shape's alpha blurred like Figma's drop shadow (sigma = radius / 2; DS15 -> 7.5 design px), white.
  Tinted in Roblox (#49F365, BACK #FF3D5E); at rest ImageTransparency 0.61 (the preview's 0.39 alpha), hover 0.21.
- Arts without their glow: the green banners as white shapes (tint #49F365), so the glow can tween on its own.
- RingArc: the Progress ellipse made a full ring (innerRadius 0.795), its pink gradient #FF6A88 -> #E8264E (top to
  bottom) baked, for ArcLeft / ArcRight > Half. RingGlow: DS17.3 #F3496E @0.6 as a white blur.
- CardFace / CardShadow: 9-slice pictures of the card (1145.28 x 76.8, top-right corner clipped 16.32 x 14.4).
- Pattern: FinalChallanges' Pattern mask (6ba19f3d) as white + its alpha (ImageColor3 #000000 = Pattern Shade).
- FocusGlow: a soft rounded-rect glow ring (9-slice) for the gamepad FocusRing. Drop: a round droplet.
"""
import json, math, os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

os.makedirs("kit/final", exist_ok=True)
S = 2  # pictures are 2x design px
meta = {}


def save(name, im, **info):
    if max(im.size) > 1024:
        raise SystemExit("%s too big %s" % (name, im.size))
    im.save("kit/final/%s.png" % name)
    meta[name] = dict(px=list(im.size), **info)


def white_from_alpha(alpha):
    w = Image.new("RGBA", alpha.size, (255, 255, 255, 0))
    w.putalpha(alpha)
    return w


def glow(name, shape_alpha, sigma_design, of):
    """A white glow: shape alpha padded by 3 sigma, blurred. box = the art box grown by pad on every side."""
    sig = sigma_design * S
    pad = int(math.ceil(3 * sig)) + 2
    W, H = shape_alpha.size
    canvas = Image.new("L", (W + 2 * pad, H + 2 * pad), 0)
    canvas.paste(shape_alpha, (pad, pad))
    blurred = canvas.filter(ImageFilter.GaussianBlur(sig))
    save(name, white_from_alpha(blurred), of=of, pad=pad / S, sigma=sigma_design,
         note="box = %s's box grown by %.2f design px on every side" % (of, pad / S))


kit = {k: Image.open("kit/%s.png" % k) for k in ("K1", "K2", "K3", "K4", "K5", "K8", "K10")}

# arts (white shapes) + glows, DS15 -> sigma 7.5
for art, src, of in (("DailyArt", "K1", "DailyBtn 400x103"), ("SubArt", "K2", "sub tab ArtOn 306x75"),
                     ("ClaimArt", "K3", "ClaimBtn 128x46"), ("TagDailyArt", "K4", "DAILY CHALLENGES tag 287x38")):
    im = kit[src]
    save(art, white_from_alpha(im.getchannel("A")), of=of, note="white shape, tint #49F365")
    glow(art.replace("Art", "Glow"), im.getchannel("A"), 7.5, of)
glow("ClaimableGlow", kit["K5"].getchannel("A"), 7.5, "ClaimableTag 272x46")

# BACK: the import's white BACK art (final/R80.png = 265.3 x 83.5 + 1 px margin, 2x)
back = Image.open("final/R80.png")
glow("BackGlow", back.getchannel("A"), 7.5, "BackBtn.Art box (267.3 x 85.5 incl. its 1 px margin)")

# the ring: pink full ring (kept in colour) + its glow (DS17.3 -> sigma 8.65)
ring = kit["K8"]
save("RingArc", ring, of="Ring 280.32 x 280.32", note="full ring, gradient baked; ArcLeft / ArcRight > Half")
glow("RingGlow", ring.getchannel("A"), 8.65, "Ring 280.32 x 280.32")

# the card: 9-slice face (white, tint #282828) and shadow (black, DS5.8 (0, 4.8) @ 0.3 -> sigma 2.9)
card = kit["K10"].getchannel("A")            # 2291 x 154 (1145.28 x 76.8 at 2x)
W, H = card.size
L, R, T, B, MID = 24, 64, 40, 40, 16
face = Image.new("L", (L + MID + R, H), 0)
face.paste(card.crop((0, 0, L, H)), (0, 0))
face.paste(card.crop((1000, 0, 1000 + MID, H)), (L, 0))
face.paste(card.crop((W - R, 0, W, H)), (L + MID, 0))
save("CardFace", white_from_alpha(face), of="Card 1145.28 x 76.8", slice=[L, T, L + MID, H - B], sliceScale=0.5,
     note="ScaleType Slice; ImageColor3 #282828 (hover #343434)")
sig = 2.9 * S
pad = int(math.ceil(3 * sig)) + 2            # 20 px = 10 design px
big = Image.new("L", (W + 2 * pad, H + 2 * pad), 0)
big.paste(card, (pad, pad))
big = big.filter(ImageFilter.GaussianBlur(sig))
BW, BH = big.size
SL, SR, ST, SB = L + pad, R + pad, T + pad, B + pad
sh = Image.new("L", (SL + MID + SR, BH), 0)
sh.paste(big.crop((0, 0, SL, BH)), (0, 0))
sh.paste(big.crop((1000, 0, 1000 + MID, BH)), (SL, 0))
sh.paste(big.crop((BW - SR, 0, BW, BH)), (SL + MID, 0))
save("CardShadow", white_from_alpha(sh), of="Card 1145.28 x 76.8", pad=pad / S, offsetY=4.8,
     slice=[SL, ST, SL + MID, BH - SB], sliceScale=0.5,
     note="ScaleType Slice; ImageColor3 #000000, ImageTransparency 0.7; box = card box grown by pad, moved 4.8 down")

# the background pattern: white + the mask's alpha, 1024 x 576
pat = Image.open("raw/6ba19f3d.png").getchannel("A").resize((1024, 576), Image.LANCZOS)
save("Pattern", white_from_alpha(pat), of="Background 1920 x 1080", note="ImageColor3 #000000 (Pattern/Shade), ScaleType Crop")

# gamepad focus glow: a rounded-rect ring, 9-slice (96 x 96 px; ring inset 24 px, radius 12, stroke 6, blur 6)
fg = Image.new("L", (96 * 4, 96 * 4), 0)
d = ImageDraw.Draw(fg)
d.rounded_rectangle((24 * 4, 24 * 4, 72 * 4 - 1, 72 * 4 - 1), radius=12 * 4, outline=255, width=6 * 4)
fg = fg.resize((96, 96), Image.LANCZOS).filter(ImageFilter.GaussianBlur(6))
save("FocusGlow", white_from_alpha(fg), slice=[40, 40, 56, 56], sliceScale=0.5,
     note="ring edge 12 design px in from the picture's edge; tint #49F365")

# droplet: a round dot
dr = Image.new("L", (64 * 4, 64 * 4), 0)
ImageDraw.Draw(dr).ellipse((4, 4, 64 * 4 - 5, 64 * 4 - 5), fill=255)
save("Drop", white_from_alpha(dr.resize((64, 64), Image.LANCZOS)), note="white round droplet, tinted by the ink")

json.dump(meta, open("kit/kit_art.json", "w"), indent=1)
for k, v in meta.items():
    print(k, v["px"], {x: v[x] for x in ("pad", "slice") if x in v})
