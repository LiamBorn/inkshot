import json, math

# One flag in local coords, cloth flying RIGHT, pole on the left. Frame 130 x 214.
W, H = 130, 214
OUT = "#0A0A0E"

def fmt(v):
    s = ("%.2f" % v).rstrip("0").rstrip(".")
    return "0" if s in ("-0", "") else s

def P(*pts):
    return " ".join(fmt(c) for p in pts for c in p)

def mirror(pt):
    return (W - pt[0], pt[1])

# top edge: two cubic segments; bottom edge = top shifted by CLOTH_H
X0, X1, X2 = 19, 86, 124
TOP = [((19, 24), (40, 13), (62, 37), (86, 26)), ((86, 26), (98, 20.5), (110, 20), (124, 26))]
CLOTH_H = 66

def shift(seg, dy):
    return tuple((x, y + dy) for (x, y) in seg)

def edge_path(top, dy_top, dy_bot):
    a = [shift(s, dy_top) for s in top]
    b = [shift(s, dy_bot) for s in top]
    d = "M %s " % P(a[0][0])
    for s in a:
        d += "C %s " % P(s[1], s[2], s[3])
    d += "L %s " % P(b[-1][3])
    for s in reversed(b):
        d += "C %s " % P(s[2], s[1], s[0])
    d += "Z"
    return d

def mirror_path(d):
    toks = d.split()
    out = []
    i = 0
    nums = []
    res = []
    for t in toks:
        if t in "MCLZ":
            res.append(t)
        else:
            res.append(float(t))
    # numbers come in x y pairs after each command
    out = []
    j = 0
    while j < len(res):
        t = res[j]
        if isinstance(t, str):
            out.append(t)
            j += 1
        else:
            x, y = res[j], res[j + 1]
            out.append(fmt(W - x)); out.append(fmt(y))
            j += 2
    return " ".join(out)

def drop(cx, cy, s=1.0):
    # teardrop, point up; height ~29*s
    pts = [(0, -14), (6, -6), (10, 0), (10, 5), (10, 11), (5.5, 15), (0, 15), (-5.5, 15), (-10, 11), (-10, 5), (-10, 0), (-6, -6), (0, -14)]
    q = [(cx + x * s, cy + y * s) for (x, y) in pts]
    d = "M %s " % P(q[0])
    for k in range(1, len(q), 3):
        d += "C %s " % P(q[k], q[k + 1], q[k + 2])
    return d + "Z"

def flag_svg(team, light, base, deep, mirrored):
    cloth = edge_path(TOP, 0, CLOTH_H)
    shade = edge_path(TOP, CLOTH_H - 17, CLOTH_H)
    shine = edge_path(TOP, 0, 7)
    emblem = drop(72, 47, 0.85)
    pole = "M 9 21 C 9 18.24 11.24 16 14 16 C 16.76 16 19 18.24 19 21 L 19 214 L 9 214 Z"
    if mirrored:
        cloth, shade, shine, emblem, pole = (mirror_path(x) for x in (cloth, shade, shine, emblem, pole))
    fx = W - 14 if mirrored else 14
    # gradients (objectBoundingBox); pole: light on the left (mirrored: still light on the left = lit from top-left)
    gx = ('x1="0" y1="0" x2="1" y2="0"')
    cloth_stops = [(0, light), (0.2, base), (0.42, deep), (0.68, light), (1, base)]
    if mirrored:
        cloth_stops = [(1 - p, c) for (p, c) in reversed(cloth_stops)]
    stops = "".join('<stop offset="%s" stop-color="%s"/>' % (fmt(p), c) for p, c in cloth_stops)
    svg = f'''<svg width="{W}" height="{H}" viewBox="0 0 {W} {H}" fill="none" xmlns="http://www.w3.org/2000/svg">
<defs>
<linearGradient id="pole" {gx}><stop offset="0" stop-color="#FFFFFF"/><stop offset="0.45" stop-color="#D9DDE6"/><stop offset="1" stop-color="#8A91A1"/></linearGradient>
<linearGradient id="finial" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#FFE878"/><stop offset="0.5" stop-color="#F2B23A"/><stop offset="1" stop-color="#C47818"/></linearGradient>
<linearGradient id="cloth" {gx}>{stops}</linearGradient>
<linearGradient id="shade" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{deep}" stop-opacity="0"/><stop offset="1" stop-color="{deep}" stop-opacity="0.85"/></linearGradient>
</defs>
<path d="{pole}" fill="url(#pole)" stroke="{OUT}" stroke-width="2.4" stroke-linejoin="round"/>
<path d="{cloth}" fill="url(#cloth)"/>
<path d="{shade}" fill="url(#shade)"/>
<path d="{shine}" fill="#FFFFFF" fill-opacity="0.4"/>
<path d="{emblem}" fill="#FFFFFF" fill-opacity="0.92" stroke="{OUT}" stroke-width="2" stroke-linejoin="round"/>
<path d="{cloth}" stroke="{OUT}" stroke-width="2.6" stroke-linejoin="round"/>
<circle cx="{fx}" cy="11" r="8.5" fill="url(#finial)" stroke="{OUT}" stroke-width="2.4"/>
</svg>'''
    return svg

LIME = ("#D8FF7A", "#A2F00C", "#5E9E00")
MAGENTA = ("#FF9CF4", "#FD3AE4", "#B5109C")
out = {
    "magenta": flag_svg("Magenta", *MAGENTA, mirrored=False),
    "lime": flag_svg("Lime", *LIME, mirrored=True),
}
for k, v in out.items():
    open(f"flag_{k}.svg", "w").write(v)
json.dump(out, open("flags.json", "w"))
print(len(out["magenta"]), len(out["lime"]))
print(out["lime"][:1200])
