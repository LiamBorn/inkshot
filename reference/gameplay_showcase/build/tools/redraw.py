"""Redraw PVDUMP lines of the GameplayShowcase off-screen preview (the real binders on a detached copy; printed into Studio's log) with the
uploaded PNGs and Studio's bundled fonts, because Studio draws nothing while the Mac is locked. usage (from the build folder):
python3 tools/redraw.py"""
import glob, json, os, re
import numpy as np
from PIL import Image, ImageDraw, ImageFont
EXPORT = "../../gameplay_showcase_figma_export/"
OLD = "../../weapons_frame_settings_figma_export/"
K_FONT = "/Applications/RobloxStudio.app/Contents/Resources/content/fonts/"
ids = {}
up = json.load(open(EXPORT + "uploads.json"))
for key, asset in up.items():
    p = EXPORT + ("final/%s.png" % key if os.path.exists(EXPORT + "final/%s.png" % key) else "kit_cut/%s.png" % key)
    ids[asset.split("//")[1]] = p
ids["112696701345644"] = EXPORT + "kit_cut/Panel1000.png"
for key, asset in json.load(open(OLD + "uploads.json")).items():
    ids.setdefault(asset.split("//")[1], OLD + "final/%s.png" % key)
for key, meta in json.load(open(OLD + "kit_final/kit.json")).items():
    if "asset" in meta:
        ids.setdefault(meta["asset"].split("//")[1], OLD + "kit_final/%s.png" % key)
log = sorted(glob.glob(os.path.expanduser("~/Library/Logs/Roblox/*Studio*_last.log")), key=os.path.getmtime)[-1]
chunks = {}
ends = {}
for line in open(log, errors="ignore"):
    m = re.search(r"PVDUMP (\S+) (\d+) (.*)$", line.rstrip("\n"))
    if m:
        chunks.setdefault(m.group(1), {})[int(m.group(2))] = m.group(3)
    m = re.search(r"PVDUMP_END (\S+) (\d+) (\d+)", line)
    if m:
        ends[m.group(1)] = int(m.group(2))
os.makedirs("captures", exist_ok=True)
for tag, parts in chunks.items():
    text = "".join(parts[i] for i in sorted(parts) if i <= ends[tag])
    dump = json.loads(text)
    W, H = dump["size"]
    S = 1920 / W if W < 1400 else 1
    K = 1 * S
    canvas = Image.new("RGBA", (int(W * K), int(H * K)), (90, 130, 190, 255))
    d0 = ImageDraw.Draw(canvas)
    d0.rectangle((0, int(H * K * 0.55), W * K, H * K), fill=(95, 105, 130, 255))
    # guides: the top 10's cards and the crosshair's box (design 1920 x 1080)
    k = min(W / 1920, H / 1080) * K
    x_off = (W * K - 1920 * k) / 2
    d0.rectangle((x_off + 360 * k, 146 * k, x_off + 1560 * k, 261 * k), outline=(255, 255, 255, 120), width=1)
    d0.ellipse((x_off + 880 * k, 460 * k, x_off + 1040 * k, 620 * k), outline=(255, 255, 255, 160), width=2)
    def paste(layer, x, y):
        global canvas
        full = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
        full.paste(layer, (int(round(x)), int(round(y))))
        canvas = Image.alpha_composite(canvas, full)
    def place(layer, e):
        cx, cy = (e["x"] + e["w"] / 2) * K, (e["y"] + e["h"] / 2) * K
        if e.get("r"):
            layer = layer.rotate(-e["r"], resample=Image.BICUBIC, expand=True)
        paste(layer, cx - layer.size[0] / 2, cy - layer.size[1] / 2)
    for e in dump["items"]:
        w, h = max(1, round(e["w"] * K)), max(1, round(e["h"] * K))
        if e.get("bg") is not None and e.get("bgT", 1) < 1:
            rad = e["cr"][0] * min(w, h) + e["cr"][1] * K if e.get("cr") else 0
            layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
            d = ImageDraw.Draw(layer)
            fill = tuple(e["bg"]) + (int(255 * (1 - e["bgT"])),)
            if e.get("st"):
                t = max(1, round(e["st"][0] * K))
                d.rounded_rectangle((0, 0, w - 1, h - 1), radius=rad, fill=tuple(e["st"][1]) + (int(255 * (1 - e["st"][2])),))
                d.rounded_rectangle((t, t, w - 1 - t, h - 1 - t), radius=max(0, rad - t), fill=fill)
            else:
                d.rounded_rectangle((0, 0, w - 1, h - 1), radius=rad, fill=fill)
            place(layer, e)
        if e.get("img"):
            f = ids.get(e["img"])
            if f is None:
                print("no local file for", e["n"], e["img"])
                continue
            pic = Image.open(f).convert("RGBA")
            if e.get("rect"):
                x0, y0, rw, rh = e["rect"]
                pic = pic.crop((int(x0), int(y0), int(x0 + rw), int(y0 + rh)))
            arr = np.asarray(pic.resize((w, h), Image.LANCZOS)).astype(float)
            arr[..., :3] *= np.array(e["tint"]) / 255
            arr[..., 3] *= 1 - e.get("imgT", 0)
            if e.get("gr") and e["n"] == "Sheen":
                pass
            place(Image.fromarray(arr.clip(0, 255).astype(np.uint8)), e)
        if e.get("t"):
            fontfile = K_FONT + ("Montserrat-Bold.ttf" if e.get("f") == "M" else "FredokaOne-Regular.ttf")
            size = max(4, e["ts"] * K * 0.88)
            font = ImageFont.truetype(fontfile, round(size))
            for _ in range(6):
                got = font.getlength(e["t"])
                if got <= 0 or not e.get("tw"):
                    break
                size *= e["tw"] * K / got
                font = ImageFont.truetype(fontfile, max(4, round(size)))
            stroke = round(e["st"][0] * K) if e.get("st") else 0
            pad = stroke + 6
            layer = Image.new("RGBA", (w + 2 * pad, h + 2 * pad), (0, 0, 0, 0))
            dr = ImageDraw.Draw(layer)
            ax = e.get("ax", "C")
            anchor, tx = {"L": ("lm", pad), "R": ("rm", w + pad), "C": ("mm", w / 2 + pad)}[ax]
            ta = int(255 * (1 - e.get("tT", 0)))
            if stroke:
                sa = int(255 * (1 - e["st"][2]))
                dr.text((tx, h / 2 + pad), e["t"], font=font, anchor=anchor, fill=tuple(e["st"][1]) + (sa,), stroke_width=stroke, stroke_fill=tuple(e["st"][1]) + (sa,))
            body = Image.new("RGBA", layer.size, (0, 0, 0, 0))
            bd = ImageDraw.Draw(body)
            if e.get("rich"):
                # draw the words left to right in their colours
                full = re.sub(r"<font[^>]*>", "\0", e["full"]).replace("</font>", "\1")
                total = font.getlength(e["t"])
                x = tx - total / 2
                cur, parts2, buf = None, [], ""
                i = 0
                colours = [c for c, _ in e["rich"]]
                idx = 0
                for ch in full:
                    if ch == "\0":
                        if buf: parts2.append((None, buf)); buf = ""
                        cur = colours[idx]; idx += 1
                    elif ch == "\1":
                        parts2.append((cur, buf)); buf = ""; cur = None
                    else:
                        buf += ch
                if buf: parts2.append((None, buf))
                for c, s in parts2:
                    fill = tuple(int(c[j:j + 2], 16) for j in (0, 2, 4)) if c else tuple(e["tc"])
                    bd.text((x, h / 2 + pad), s, font=font, anchor="lm", fill=fill + (ta,))
                    x += font.getlength(s)
            else:
                bd.text((tx, h / 2 + pad), e["t"], font=font, anchor=anchor, fill=tuple(e["tc"]) + (ta,))
            if e.get("gr"):
                arr = np.asarray(body).astype(float)
                xs = np.linspace(0, 1, layer.size[0])
                for i in range(3):
                    ch = np.interp(xs, [k2[0] for k2 in e["gr"]["c"]], [k2[1][i] for k2 in e["gr"]["c"]])
                    arr[..., i] *= ch[None, :] / 255
                body = Image.fromarray(arr.astype(np.uint8))
            layer = Image.alpha_composite(layer, body)
            e2 = dict(e, x=e["x"] - pad / K, y=e["y"] - pad / K, w=e["w"] + 2 * pad / K, h=e["h"] + 2 * pad / K)
            place(layer, e2)
    out = "check/%s.png" % tag
    canvas.convert("RGB").save(out)
    print("wrote", out, canvas.size, len(dump["items"]))
