"""Renders the PartyUI rough shapes (Figma SVG path data, read 2026-11-08) as WHITE pictures on clear, 2x (4x for small
icons), anti-aliased by 4x supersampling. Tinted in Roblox with ImageColor3. Run: python3 build/tools/render_shapes.py"""
import os, re, sys
from PIL import Image, ImageDraw
HERE = os.path.dirname(os.path.abspath(__file__)); OUT = os.path.join(os.path.dirname(HERE), "art")
sys.path.insert(0, HERE)
JS = open(os.path.join(os.path.dirname(os.path.dirname(HERE)), "preview", "partyui.js")).read()
def path_of(key):
    m = re.search(key + r': \{ vb: \[([\d.]+), ([\d.]+)\](?:, box: \[([^\]]+)\])?, d: "([^"]+)"', JS)
    vb = (float(m.group(1)), float(m.group(2))); box = [float(v) for v in m.group(3).split(",")] if m.group(3) else None
    return vb, box, m.group(4)
def polys(d):
    out, cur = [], []
    for cmd, args in re.findall(r"([MLHVZ])([^MLHVZ]*)", d):
        nums = [float(v) for v in re.findall(r"-?[\d.]+(?:e-?\d+)?", args)]
        if cmd == "M":
            if cur: out.append(cur)
            cur = [(nums[0], nums[1])]
        elif cmd == "L":
            for i in range(0, len(nums), 2): cur.append((nums[i], nums[i + 1]))
        elif cmd == "H": cur.append((nums[0], cur[-1][1]))
        elif cmd == "V": cur.append((cur[-1][0], nums[0]))
        elif cmd == "Z":
            if cur: out.append(cur); cur = []
    if cur: out.append(cur)
    return out
def render(name, pts_list, w, h, scale, ox=0, oy=0):
    SS = 4; W, H = round(w * scale), round(h * scale)
    im = Image.new("L", (W * SS, H * SS), 0); dr = ImageDraw.Draw(im)
    for pts in pts_list: dr.polygon([((x - ox) * scale * SS, (y - oy) * scale * SS) for x, y in pts], fill=255)
    a = im.resize((W, H), Image.LANCZOS)
    rgba = Image.new("RGBA", (W, H), (255, 255, 255, 0)); rgba.putalpha(a)
    rgba.save(os.path.join(OUT, name + ".png")); return (W, H)
made = {}
for key, name in [("header", "party_header"), ("count", "party_count"), ("label", "party_label"), ("tab", "party_tab"), ("search", "party_search"), ("back", "party_back")]:
    vb, box, d = path_of(key); made[name] = render(name, polys(d), vb[0], vb[1], 2)
vb, box, d = path_of("lbRow"); made["lb_row_white"] = render("lb_row_white", polys(d), box[2], box[3], 2, box[0], box[1])
vb, box, d = path_of("lbHead"); made["lb_head_white"] = render("lb_head_white", polys(d), box[2], box[3], 2, box[0], box[1])
vb, box, d = path_of("lbYou"); made["lb_you_white"] = render("lb_you_white", polys(d), box[2], box[3], 2, box[0], box[1])
made["party_tag"] = render("party_tag", [[(0, 0), (184.17, 0), (197.23, 26.12), (0, 26.12)]], 197.23, 26.12, 2)
cr = [(0, 3.266), (4.899, 7.3485), (9.798, 0), (14.697, 7.3485), (19.596, 3.266), (17.963, 13.064), (1.633, 13.064)]
made["party_crown"] = render("party_crown", [cr], 19.6, 13.07, 4)
# people icon (2 heads + shoulders) and the search glass, drawn with ellipses at 4x
def icon(name, w, h, draw):
    SS = 4; im = Image.new("L", (w * SS, h * SS), 0); dr = ImageDraw.Draw(im); draw(dr, SS)
    a = im.resize((w, h), Image.LANCZOS); rgba = Image.new("RGBA", (w, h), (255, 255, 255, 0)); rgba.putalpha(a); rgba.save(os.path.join(OUT, name + ".png")); made[name] = (w, h)
def people(dr, S):
    k = 4 * S
    dr.ellipse([4 * k, 1 * k, 12 * k, 9 * k], fill=255); dr.pieslice([0.5 * k, 9.5 * k, 15.5 * k, 24.5 * k], 180, 360, fill=255)
    dr.ellipse([12.8 * k, 2.8 * k, 19.2 * k, 9.2 * k], fill=170); dr.pieslice([14.5 * k, 10.4 * k, 21.5 * k, 22.6 * k], 180, 360, fill=170)
icon("party_people", 88, 72, people)
def glass(dr, S):
    k = 4 * S
    dr.ellipse([1.5 * k, 1.5 * k, 15.2 * k, 15.2 * k], outline=255, width=int(2.94 * k))
    dr.line([12.6 * k, 12.6 * k, 18 * k, 18 * k], fill=255, width=int(3.33 * k))
icon("party_search_icon", 80, 80, glass)
for k, v in made.items(): print(k, v)
