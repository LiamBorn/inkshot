"""Mock-up of the announcement stack's rows with Announce's own row maths (fitLine + layoutRow), to pick the roomier
row: the main row "Double Splat" and the second row "LIAM TOOK 1ST!" (x0.72, 85 %), at 1080p design px.
  python3 mock_rows.py  ->  captures/mock_rows.jpg (today vs candidates)"""
import math, os
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
CAP = os.path.join(HERE, "..", "captures")
FONT = "/Applications/RobloxStudio.app/Contents/Resources/content/fonts/FredokaOne-Regular.ttf"
OLD = Image.open("/Users/liamsantos/Roblox Splatoon/reference/gameplay_polishing_export/layers/Slash.png").convert("RGBA").resize((1022, 344), Image.LANCZOS)
CLEAN = Image.open(os.path.join(HERE, "..", "art", "SlashClean.png")).convert("RGBA")
SLASH, CUT, SPX = (1182, 398), (285, 735), (1022, 344)
TEXT_EDGE, BAND_RISE = (150, 1030), 85
TITLE_X, TITLE_Y, TURN = 0.509654522, 0.603046298 / 1.0101523, -4.47
SIZE, OUTLINE, DROP = 30.5 * 1.155, 2.5, 2.6
SS = 3  # supersampling


def row_image(text, colors, row_h, pad, art, scale=1.0):
    unit = row_h / SLASH[1]
    row_w = SLASH[0] * unit
    ends = row_w - (TEXT_EDGE[1] - TEXT_EDGE[0]) * unit
    left_w, right_w = CUT[0] / SPX[0] * row_w, (SPX[0] - CUT[1]) / SPX[0] * row_w
    font = ImageFont.truetype(FONT, int(round(SIZE * SS)))
    width = font.getlength(text) / SS
    stretch = max(1, (width + ends + 2 * pad) / row_w)
    w = row_w * stretch
    W, H = int(round(w * SS * scale)), int(round(row_h * SS * scale))
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    k = SS * scale
    xs = [0, left_w, w - right_w, w]
    crops = [(0, CUT[0]), (CUT[0], CUT[1]), (CUT[1], SPX[0])]
    for i in range(3):
        x0, x1 = int(round(xs[i] * k)), int(round(xs[i + 1] * k))
        piece = art.crop((crops[i][0], 0, crops[i][1], SPX[1])).resize((max(1, x1 - x0), H), Image.LANCZOS)
        img.alpha_composite(piece, (x0, 0))
    rise, run = BAND_RISE * unit, (TEXT_EDGE[1] - TEXT_EDGE[0]) * unit
    turn = TURN * math.atan(rise / (run + w - row_w)) / math.atan(rise / run)
    cx = (0.5 + (TITLE_X - 0.5) * row_w / w) * w * k
    cy = TITLE_Y * row_h * k
    fs = int(round(SIZE * k))
    f = ImageFont.truetype(FONT, fs)
    tw = int(f.getlength(text)) + fs
    th = int(fs * 1.6)
    words = Image.new("RGBA", (tw, th), (0, 0, 0, 0))
    d = ImageDraw.Draw(words)
    sw = max(1, int(round(OUTLINE * k)))
    x = fs // 2
    y = int(th / 2)
    # the dark drop, then the words, coloured word by word
    for dy, ink in ((DROP * k, (10, 7, 18, 255)), (0, None)):
        cx0 = x
        for part, col in colors:
            fill = (10, 7, 18, 255) if ink else col
            d.text((cx0, y + dy), part, font=f, fill=fill, anchor="lm", stroke_width=sw, stroke_fill=(10, 7, 18, 255))
            cx0 += f.getlength(part)
    words = words.rotate(-turn, resample=Image.BICUBIC, expand=True)
    img.alpha_composite(words, (int(cx - words.width / 2), int(cy - words.height / 2)))
    return img, w, stretch


def stack(row_h, pad, art, label):
    bg = Image.new("RGBA", (1000 * SS, 330 * SS), (206, 214, 226, 255))
    d = ImageDraw.Draw(bg)
    main, w1, s1 = row_image("Double Splat", [("Double Splat", (255, 255, 255, 255))], row_h, pad, art)
    second, w2, s2 = row_image("LIAM TOOK 1ST!", [("LIAM", (238, 64, 160, 255)), (" TOOK ", (255, 255, 255, 255)), ("1ST", (255, 172, 60, 255)), ("!", (255, 255, 255, 255))], row_h, pad, art, 0.72)
    top = 18 * SS
    mx = bg.width // 2
    bg.alpha_composite(main, (mx - main.width // 2, top))
    mid2 = top + row_h * SS / 2 + 0.84 * row_h * SS
    a = second.getchannel("A").point(lambda v: int(v * 0.85))
    second.putalpha(a)
    bg.alpha_composite(second, (mx - second.width // 2, int(mid2 - second.height / 2)))
    out = bg.resize((1000, 330), Image.LANCZOS)
    dd = ImageDraw.Draw(out)
    lf = ImageFont.truetype("/System/Library/Fonts/Supplemental/Arial Bold.ttf", 17)
    dd.text((12, 300), label + "   (rows %.0f / %.0f px wide)" % (w1, w2 * 0.72), fill=(30, 30, 40), font=lf)
    return out


tiles = [
    stack(100, 10, OLD, "Today: row 100 px, 10 px clear of the ends, art with dots"),
    stack(125, 28, CLEAN, "A: row 125 px, 28 px clear, clean art"),
    stack(130, 34, CLEAN, "B: row 130 px, 34 px clear, clean art"),
    stack(140, 40, CLEAN, "C: row 140 px, 40 px clear, clean art"),
]
sheet = Image.new("RGB", (2010, 2 * 330 + 10), (24, 20, 30))
for i, t in enumerate(tiles):
    sheet.paste(t.convert("RGB"), ((i % 2) * 1010, (i // 2) * 340))
sheet.save(os.path.join(CAP, "mock_rows.jpg"), quality=90)
print("ok")
