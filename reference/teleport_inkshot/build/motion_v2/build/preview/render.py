"""Edit-mode visual check of the motion v2 look (Studio was not drawing, so screen_capture timed out).

Reads poses.json (exported from Studio: the LIVE MapCamera's settled look poses for V2 and for a LookTuning="V1" copy,
Tidewater 16:9, both Downs, plus every BasePart of ServerStorage.Maps.TidewaterPlaza as a box) and draws each pose
with a flat-shaded painter's-algorithm renderer: the map's part boxes, the stage box (white wireframe), the cursor
ring and the rest look point (cross; it shows the slide). Writes 3x3 contact sheets laid out by cursor position.

  python3 -I render.py <poses.json> <out dir>
"""
import json
import math
import os
import sys

from PIL import Image, ImageDraw, ImageFont

W, H = 960, 540


def components(cf):
    x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = cf
    pos = (x, y, z)
    right = (r00, r10, r20)
    up = (r01, r11, r21)
    back = (r02, r12, r22)
    return pos, right, up, back


def dot(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def sub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


class Lens:
    def __init__(self, cf, fov, aspect):
        self.pos, self.right, self.up, self.back = components(cf)
        self.t = math.tan(math.radians(fov) / 2)
        self.aspect = aspect

    def ndc(self, p):
        d = sub(p, self.pos)
        lx, ly, lz = dot(d, self.right), dot(d, self.up), dot(d, self.back)
        depth = -lz
        if depth <= 1:
            return None
        return lx / depth / (self.t * self.aspect), ly / depth / self.t, depth

    def px(self, p):
        n = self.ndc(p)
        if n is None:
            return None
        x, y, depth = n
        return (x + 1) / 2 * W, (1 - y) / 2 * H, depth


def box_faces(part):
    pos, right, up, back = components(part["CF"])
    sx, sy, sz = (s / 2 for s in part["Size"])

    def corner(a, b, c):
        return tuple(pos[i] + right[i] * a * sx + up[i] * b * sy + back[i] * c * sz for i in range(3))

    faces = []
    for axis, sign in ((0, 1), (0, -1), (1, 1), (1, -1), (2, 1), (2, -1)):
        quad = []
        for u, v in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            k = [0, 0, 0]
            k[axis] = sign
            others = [i for i in range(3) if i != axis]
            k[others[0]], k[others[1]] = u, v
            quad.append(corner(*k))
        basis = (right, up, back)[axis]
        normal = tuple(basis[i] * sign for i in range(3))
        faces.append((quad, normal))
    return faces


LIGHT = (0.35, 0.85, 0.4)


def render(pose, data):
    lens = Lens(pose["CF"], data["Fov"], data["Aspect"])
    img = Image.new("RGB", (W, H), (30, 130, 165))  # the sea
    draw = ImageDraw.Draw(img)
    polys = []
    for part in data["Parts"]:
        if max(part["Size"]) > 600:
            continue  # the sea plane: drawn as the background
        r, g, b = part["Color"]
        for quad, normal in box_faces(part):
            centre = tuple(sum(q[i] for q in quad) / 4 for i in range(3))
            if dot(normal, sub(centre, lens.pos)) >= 0:
                continue  # facing away
            pts = [lens.px(q) for q in quad]
            if any(p is None for p in pts):
                continue
            depth = sum(p[2] for p in pts) / 4
            m = math.sqrt(sum(c * c for c in LIGHT))
            shade = 0.45 + 0.55 * max(0.0, dot(normal, LIGHT) / m)
            colour = tuple(int(min(255, c * 255 * shade)) for c in (r, g, b))
            polys.append((depth, [(p[0], p[1]) for p in pts], colour))
    polys.sort(key=lambda item: -item[0])
    for _, pts, colour in polys:
        draw.polygon(pts, fill=colour, outline=tuple(max(0, c - 30) for c in colour))
    s = data["Stage"]
    corners = {}
    for x in (s["MinX"], s["MaxX"]):
        for y in (s["FloorY"], s["RoofY"]):
            for z in (s["MinZ"], s["MaxZ"]):
                corners[(x, y, z)] = lens.px((x, y, z))
    for a, pa in corners.items():
        for b, pb in corners.items():
            if pa and pb and sum(1 for i in range(3) if a[i] != b[i]) == 1 and a < b:
                draw.line([(pa[0], pa[1]), (pb[0], pb[1])], fill=(255, 255, 255), width=1)
    # the band edges of the screen guard (0.98 NDC)
    g = 0.98
    draw.rectangle([(1 - g) / 2 * W, (1 - g) / 2 * H, (1 + g) / 2 * W, (1 + g) / 2 * H], outline=(255, 80, 80))
    # rest look point (the fitted centre) and the cursor
    rest = lens.px(tuple(data["RestLook"]))
    if rest:
        draw.line([(rest[0] - 8, rest[1]), (rest[0] + 8, rest[1])], fill=(255, 230, 0), width=2)
        draw.line([(rest[0], rest[1] - 8), (rest[0], rest[1] + 8)], fill=(255, 230, 0), width=2)
    cx, cy = (pose["X"] + 1) / 2 * W, (pose["Y"] + 1) / 2 * H
    cx, cy = min(max(cx, 10), W - 10), min(max(cy, 10), H - 10)
    draw.ellipse([cx - 9, cy - 9, cx + 9, cy + 9], outline=(255, 255, 255), width=3)
    label = "%s  cursor (%g, %g)  bank %.1f  yaw %.1f  pitch %+.1f" % (
        pose["Tuning"], pose["X"], pose["Y"], pose["Bank"], pose["Yaw"], pose["Pitch"])
    draw.rectangle([0, H - 22, W, H], fill=(0, 0, 0))
    draw.text((8, H - 18), label, fill=(255, 255, 255))
    return img


def main():
    src, out = sys.argv[1], sys.argv[2]
    os.makedirs(out, exist_ok=True)
    data = json.load(open(src))
    for down in (1, -1):
        for tuning in ("V2", "V1"):
            poses = [p for p in data["Poses"] if p["Tuning"] == tuning and p["Down"] == down]
            rest = next(p for p in poses if p["X"] == 0 and p["Y"] == 0)
            data["RestLook"] = rest["Look"]
            sheet = Image.new("RGB", (W * 3 + 8, H * 3 + 8), (0, 0, 0))
            for p in poses:
                if p["X"] in (-1, 0, 1) and p["Y"] in (-1, 0, 1) and float(p["X"]).is_integer() and float(p["Y"]).is_integer():
                    img = render(p, data)
                    col, row = int(p["X"]) + 1, int(p["Y"]) + 1
                    sheet.paste(img, (col * (W + 4), row * (H + 4)))
            name = "sheet_%s_down%s.jpg" % (tuning, "+Z" if down == 1 else "-Z")
            sheet.save(os.path.join(out, name), quality=88)
            print("wrote", name)
            if down == 1:
                for p in poses:
                    if (p["X"], p["Y"]) in ((1, 0), (0.35, 0), (0.7, 0), (0.5, 0.5), (0, 1), (-1, -1)):
                        img = render(p, data)
                        fname = "%s_cursor_%g_%g.jpg" % (tuning, p["X"], p["Y"])
                        img.save(os.path.join(out, fname), quality=90)


if __name__ == "__main__":
    main()
