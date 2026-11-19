# Phone layout mock-ups for D14 (landscape phone, 2340 x 1080 design canvas, 130 px safe insets), cut from the preview's
# own renders (figs/mock/*.jpg from tools/record.mjs) and laid out bigger: a list view and the details sheet.
# Not a render of built UI: a layout sketch made of the real parts.
# Run: python3 preview/make_phone_mock.py
import os
from PIL import Image, ImageDraw, ImageFont, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
M = os.path.join(HERE, "figs/mock")
full = Image.open(os.path.join(M, "full_shotgun.jpg")).convert("RGB")
slime = Image.open(os.path.join(M, "slime_only.jpg")).convert("RGB")
dark = Image.open(os.path.join(M, "dark_shotgun.jpg")).convert("RGB")   # the same frame on the panels' dark (14, 10, 22)
PANEL = (14, 10, 22)
FONT = os.path.join(HERE, "fonts/FredokaOne-Regular.ttf")
W, H, INSET = 2340, 1080, 130

def cut(box, scale, src=None):
    im = (src or full).crop(box)
    return im.resize((round(im.width * scale), round(im.height * scale)), Image.LANCZOS)

def button(w, h, text, top, bottom):
    b = Image.new("RGB", (w, h))
    d = ImageDraw.Draw(b)
    for x in range(w):   # the frame's left-to-right gradient
        u = x / max(1, w - 1)
        d.line([(x, 0), (x, h)], fill=tuple(round(top[i] + (bottom[i] - top[i]) * u) for i in range(3)))
    f = ImageFont.truetype(FONT, round(h * 0.42))
    tw = d.textlength(text, font=f)
    d.text(((w - tw) / 2 + 2, h * 0.27 + 3), text, font=f, fill=(0, 0, 0))
    d.text(((w - tw) / 2, h * 0.27), text, font=f, fill=(255, 255, 255), stroke_width=3, stroke_fill=(17, 17, 17))
    return b

def base():
    canvas = slime.resize((W, H), Image.LANCZOS)   # the slime border, stretched to the phone (a 9-slice in the build)
    canvas.paste(cut((31, 74, 282, 162), 0.95), (INSET + 170, 96))           # the title, clear of Roblox's top-left buttons
    cur = cut((1185, 75, 1889, 135), 1.2); canvas.paste(cur, (W - INSET - cur.width, 70))
    canvas.paste(cut((38, 166, 750, 210), 1.45), (INSET + 20, 210))          # tabs ×1.45
    canvas.paste(cut((38, 225, 790, 269), 1.45), (INSET + 20, 290))          # filters + search ×1.45
    return canvas

def list_view():
    c = base()
    cols = [31, 210, 389, 568]
    for i, x in enumerate(cols):                                             # 3 columns of 300 px cards
        card = cut((x, 313, x + 175, 488), 300 / 175)
        r, k = divmod(i, 3)
        c.paste(card, (INSET + 20 + k * 316, 372 + r * 316))
    px = INSET + 20 + 1128 + 60                                              # the quick panel, right of the filter row
    d = ImageDraw.Draw(c); d.rounded_rectangle([px - 24, 230, W - INSET - 10, 1010], 18, fill=PANEL)
    c.paste(cut((815, 280, 1400, 410), 1.2, dark), (px, 252))
    gun = dark.crop((1254, 420, 1654, 801)).resize((500, 476), Image.LANCZOS)
    c.paste(gun, (W - INSET - 520, 360))
    c.paste(button(400, 100, "EQUIP", (63, 216, 74), (19, 165, 42)), (px, 880))
    c.paste(button(400, 100, "DETAILS", (54, 183, 255), (20, 119, 230)), (px + 430, 880))
    return c

def sheet_view():
    c = list_view()
    dim = Image.new("RGB", c.size, (10, 7, 18)); c = Image.blend(c, dim, 0.5)
    sh = Image.new("RGBA", (W - 2 * INSET, 860), PANEL + (255,))
    m = Image.new("L", sh.size, 0); ImageDraw.Draw(m).rounded_rectangle([0, 0, sh.width - 1, sh.height + 60], 44, fill=255)
    sh.putalpha(m)
    goo = Image.new("RGBA", sh.size, (0, 0, 0, 0)); g = ImageDraw.Draw(goo)   # a pink goo lip along the sheet's top
    g.rounded_rectangle([0, 0, sh.width - 1, 22], 11, fill=(231, 3, 220, 255))
    for x, w, h in [(140, 46, 40), (520, 60, 58), (980, 40, 32), (1410, 54, 50), (1820, 44, 38)]:
        g.ellipse([x - w / 2, 4, x + w / 2, 4 + h], fill=(231, 3, 220, 255))
    sh = Image.alpha_composite(sh, goo)
    ImageDraw.Draw(sh).rounded_rectangle([sh.width / 2 - 70, 36, sh.width / 2 + 70, 48], 6, fill=(255, 255, 255, 150))
    c.paste(sh, (INSET, H - 860), sh)
    x0, y0 = INSET + 60, H - 860 + 70
    c.paste(cut((815, 280, 1400, 410), 1.2, dark), (x0, y0))
    c.paste(cut((815, 420, 1215, 672), 1.55, dark), (x0, y0 + 180))
    c.paste(cut((1520, 290, 1892, 412), 1.55, dark), (x0 + 700, y0 + 10))
    gun = dark.crop((1254, 420, 1654, 801)).resize((540, 514), Image.LANCZOS); c.paste(gun, (W - INSET - 620, y0 + 120))
    c.paste(cut((817, 823, 1639, 872), 1.55, dark), (x0, y0 + 600))
    c.paste(cut((815, 888, 1890, 1012), 1.0, dark), (x0 + 1340 - 1075 + 600, y0 + 590)) if False else None
    xb = Image.open(os.path.join(M, "full_shotgun.jpg")).crop((1728, 77, 1889, 130)).resize((121, 40)); c.paste(xb, (W - INSET - 160, y0 - 30))
    return c

def phone(screen):
    s = screen.resize((W // 2, H // 2), Image.LANCZOS)
    bz = 26
    out = Image.new("RGB", (s.width + 2 * bz, s.height + 2 * bz), (255, 255, 255))
    d = ImageDraw.Draw(out)
    d.rounded_rectangle([0, 0, out.width - 1, out.height - 1], 70, fill=(18, 18, 22))
    m = Image.new("L", s.size, 0); ImageDraw.Draw(m).rounded_rectangle([0, 0, s.width - 1, s.height - 1], 50, fill=255)
    out.paste(s, (bz, bz), m)
    d.rounded_rectangle([bz + 14, out.height / 2 - 70, bz + 34, out.height / 2 + 70], 10, fill=(8, 8, 10))   # the camera notch
    return out

for name, im in [("phone_list.jpg", phone(list_view())), ("phone_sheet.jpg", phone(sheet_view()))]:
    bg = Image.new("RGB", (im.width + 40, im.height + 40), (18, 12, 22)); bg.paste(im, (20, 20))
    bg.save(os.path.join(HERE, "figs", name), quality=84)
    print(name, bg.size)
