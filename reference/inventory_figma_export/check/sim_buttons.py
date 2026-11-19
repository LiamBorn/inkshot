"""Local check: Roblox-style composite of a red CloseBtn and a green Use1Btn (Glow, OuterLine, native Main gradient,
baked InnerLine + Shine, Icon) against Figma's own 2x renders of the same buttons. Writes check/cmp_buttons.png."""
import numpy as np
from PIL import Image, ImageDraw
S = 2
def grad_img(w, h, keys):
    t = (np.arange(h * S) + 0.5) / (h * S)
    cols = np.stack([np.interp(t, [k[0] for k in keys], [k[1 + c] for k in keys]) for c in range(3)], 1)
    a = np.repeat(cols[:, None, :], w * S, 1)
    im = Image.fromarray(np.dstack([a, np.full(a.shape[:2], 255)]).astype(np.uint8))
    m = Image.new("L", im.size, 0); ImageDraw.Draw(m).rounded_rectangle((0, 0, w * S - 1, h * S - 1), 4 * S, fill=255)
    im.putalpha(m); return im
def build(keys, glow, inner, shine, icon=None, w=120, h=60):
    M = 10; W, H = (w + 2 * M) * S, (h + 2 * M) * S
    c = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    def put(path, pw, ph):
        p = Image.open(path).convert("RGBA").resize((round(pw * S), round(ph * S)))
        c.alpha_composite(p, (round((M + w / 2 - pw / 2) * S), round((M + h / 2 - ph / 2) * S)))
    put(glow, w + 22, h + 22)
    ol = Image.new("RGBA", (W, H), (0, 0, 0, 0)); ImageDraw.Draw(ol).rounded_rectangle(((M - 2.5) * S, (M - 2.5) * S, (M + w + 2.5) * S, (M + h + 2.5) * S), 6.5 * S, fill=(0, 0, 0, 255))
    c.alpha_composite(ol)
    c.alpha_composite(grad_img(w, h, keys), (M * S, M * S))
    put(inner, w + 2, h + 2); put(shine, w + 2, h + 2)
    if icon: put(icon, 50, 50)
    return c
red = build([[0, 255, 124, 131], [1, 217, 0, 12]], "final/R3.png", "final/R4.png", "final/R5.png", "final/R6.png")
green = build([[0, 133, 255, 124], [1, 0, 137, 2]], "final/R10.png", "final/R11.png", "final/R12.png")
bg = lambda im: Image.alpha_composite(Image.new("RGBA", im.size, (20, 20, 20, 255)), im).convert("RGB")
rows = []
for sim, fig in ((red, "check/figma_close.png"), (green, "check/figma_use1.png")):
    f = bg(Image.open(fig).convert("RGBA")); s = bg(sim)
    A = np.asarray(f, float); B = np.asarray(s, float)
    m = np.zeros(A.shape[:2], bool); m[28:132, 28:252] = True; m[20:140, 80:200] = False   # interior, minus icon/text
    print(fig, "mean |diff| interior (0-255):", round(np.abs(A - B)[m].mean(), 2))
    row = Image.new("RGB", (f.size[0] * 2 + 10, f.size[1]), (255, 255, 255)); row.paste(f, (0, 0)); row.paste(s, (f.size[0] + 10, 0)); rows.append(row)
out = Image.new("RGB", (rows[0].size[0], sum(r.size[1] for r in rows) + 10), (255, 255, 255))
out.paste(rows[0], (0, 0)); out.paste(rows[1], (0, rows[0].size[1] + 10))
out.resize((out.size[0] * 2, out.size[1] * 2)).save("check/cmp_buttons.png")
