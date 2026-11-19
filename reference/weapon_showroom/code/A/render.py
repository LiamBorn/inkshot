# Tiny software rasterizer for the Ivory arsenal palette meshes (stream A skin previews).
# Usage: python3 -I render.py <mesh.json> <out.png> <variant-json>
#   variant-json keys (all optional):
#     "Ivory"/"Dark": [r,g,b] flat colour (null = authored palette), "IvoryShine"/"DarkShine": 0..1 highlight,
#     "View": "side" (camera +X, barrel right) | "left" | "top" | "front",
#     "Frame": "grip" (default) | "gun" (the gun's own frame: grip space turned -16 deg about Y),
#     "Decor": [[r,g,b, x1,y1,z1, x2,y2,z2, x3,y3,z3], ...] triangles in GRIP space,
#     "Grid": step in studs (draws a grid in the projected plane), "W"/"H": image size.
import json, math, struct, sys, zlib

PALETTE_AK = {0: (87, 83, 94), 1: (255, 255, 255), 2: (255, 255, 255), 3: (255, 255, 255),
              4: (242, 234, 223), 5: (211, 202, 194), 6: (69, 65, 77), 7: (33, 30, 41)}
PALETTE_PISTOL = {0: (255, 255, 255), 1: (255, 255, 255), 2: (255, 255, 255), 3: (255, 255, 255),
                  4: (242, 234, 223), 5: (69, 65, 77), 6: (87, 83, 94), 7: (33, 30, 41)}
YAW = math.radians(16)


def png(path, w, h, rows):
    raw = b"".join(b"\x00" + bytes(r) for r in rows)

    def chunk(t, d):
        c = struct.pack(">I", len(d)) + t + d
        return c + struct.pack(">I", zlib.crc32(t + d) & 0xFFFFFFFF)

    out = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0))
    out += chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b"")
    open(path, "wb").write(out)


def norm(v):
    m = math.sqrt(v[0] * v[0] + v[1] * v[1] + v[2] * v[2]) or 1.0
    return (v[0] / m, v[1] / m, v[2] / m)


def to_gun(p):
    x, y, z = p
    c, s = math.cos(-YAW), math.sin(-YAW)
    return (x * c + z * s, y, -x * s + z * c)


def project(p, view):
    x, y, z = p
    if view == "top":
        return (-z, -x, y)
    if view == "front":
        return (x, y, -z)
    if view == "left":
        return (z, y, -x)
    return (-z, y, x)


def render(mesh, variant):
    W, H = variant.get("W", 900), variant.get("H", 440)
    bg = (150, 156, 162)
    view = variant.get("View", "side")
    frame = variant.get("Frame", "grip")
    palette = PALETTE_AK if mesh["Gun"] == "InkAK" else PALETTE_PISTOL
    tris = []  # (colour or None, swatch, half, [a, b, c])
    for half in ("Ivory", "Dark"):
        override = variant.get(half)
        for t in mesh["Halves"][half]:
            col = tuple(override) if override else palette[t[0]]
            tris.append((col, variant.get(half + "Shine", 0.0), [t[1:4], t[4:7], t[7:10]]))
    for d in variant.get("Decor", []):
        tris.append((tuple(d[0:3]), d[12] if len(d) > 12 else 0.3, [d[3:6], d[6:9], d[9:12]]))
    if frame == "gun":
        tris = [(c, s, [to_gun(p) for p in pts]) for c, s, pts in tris]
    proj = [project(p, view) for _, _, pts in tris for p in pts]
    xs = [p[0] for p in proj]
    ys = [p[1] for p in proj]
    minx, maxx, miny, maxy = min(xs), max(xs), min(ys), max(ys)
    scale = min((W * 0.9) / (maxx - minx), (H * 0.85) / (maxy - miny))
    cx, cy = (minx + maxx) / 2, (miny + maxy) / 2
    zbuf = [[-1e9] * W for _ in range(H)]
    img = [[list(bg) for _ in range(W)] for _ in range(H)]
    grid = variant.get("Grid")
    if grid:
        def sx(u):
            return (u - cx) * scale + W / 2

        def sy(v):
            return H / 2 - (v - cy) * scale
        u = math.floor(minx / grid) * grid
        while u <= maxx + grid:
            px = int(sx(u))
            if 0 <= px < W:
                major = abs(round(u / grid) % 5) == 0
                for py in range(H):
                    img[py][px] = [120, 126, 132] if not major else [90, 96, 102]
            u += grid
        v = math.floor(miny / grid) * grid
        while v <= maxy + grid:
            py = int(sy(v))
            if 0 <= py < H:
                major = abs(round(v / grid) % 5) == 0
                for px in range(W):
                    img[py][px] = [120, 126, 132] if not major else [90, 96, 102]
            v += grid
    for col, shine, pts3 in tris:
        a, b, c = pts3
        u = (b[0] - a[0], b[1] - a[1], b[2] - a[2])
        v = (c[0] - a[0], c[1] - a[1], c[2] - a[2])
        n = norm((u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0]))
        n = project(n, view)
        if n[2] < 0:
            n = (-n[0], -n[1], -n[2])
        diffuse = max(0.0, n[2] * 0.75 + n[1] * 0.55 + n[0] * 0.2)
        k = 0.45 + 0.55 * min(1.0, diffuse)
        spec = shine * (min(1.0, diffuse) ** 12) * 255
        shade = [min(255, int(ch * k + spec)) for ch in col]
        pts = []
        for p in (a, b, c):
            q = project(p, view)
            pts.append(((q[0] - cx) * scale + W / 2, H / 2 - (q[1] - cy) * scale, q[2]))
        x0 = max(0, int(min(p[0] for p in pts)))
        x1 = min(W - 1, int(max(p[0] for p in pts)) + 1)
        y0 = max(0, int(min(p[1] for p in pts)))
        y1 = min(H - 1, int(max(p[1] for p in pts)) + 1)
        (ax, ay, az), (bx, by, bz), (qx, qy, qz) = pts
        den = (by - qy) * (ax - qx) + (qx - bx) * (ay - qy)
        if abs(den) < 1e-12:
            continue
        for py in range(y0, y1 + 1):
            for px in range(x0, x1 + 1):
                fx, fy = px + 0.5, py + 0.5
                w1 = ((by - qy) * (fx - qx) + (qx - bx) * (fy - qy)) / den
                w2 = ((qy - ay) * (fx - qx) + (ax - qx) * (fy - qy)) / den
                w3 = 1 - w1 - w2
                if w1 < 0 or w2 < 0 or w3 < 0:
                    continue
                z = w1 * az + w2 * bz + w3 * qz
                if z > zbuf[py][px]:
                    zbuf[py][px] = z
                    img[py][px] = shade
    rows = []
    for r in img:
        flat = []
        for p in r:
            flat.extend(p)
        rows.append(flat)
    return W, H, rows, (scale, cx, cy)


if __name__ == "__main__":
    mesh = json.load(open(sys.argv[1]))
    variant = json.loads(sys.argv[3]) if len(sys.argv) > 3 else {}
    if len(sys.argv) > 4:
        variant.update(json.load(open(sys.argv[4])))
    w, h, rows, mapping = render(mesh, variant)
    png(sys.argv[2], w, h, rows)
    print("wrote", sys.argv[2], "scale=%.2f px/stud centre=(%.3f, %.3f)" % mapping)
