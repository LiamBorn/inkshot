"""Tidewater Plaza level geometry (INKWAVE maps.js @ 53b9aa3), textured per levelMaterial.js.

Each block is its own object: origin at the block centre, rotated with the block (ramps), mesh in block-local space.
Faces are cut on the texture tile grid so every UV sits in 0..1 (Roblox requires it) while the pattern keeps its real
scale, and cut again where the game draws edge detail (stone coping, spawn chevrons, planter bed, ramp safety edges).
Exposed box edges carry the game's quarter-round bevel; edges flush with other geometry stay sharp.
"""
import math
import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

import tidewater_textures as TX
from tidewater_common import W, collection, image_material, mesh_object

# ---------------------------------------------------------------------------------------------------------------
# Layout (verbatim from maps.js @ 53b9aa3)
# ---------------------------------------------------------------------------------------------------------------
C = dict(deck='#d8d2c4', deckEdge='#c9c1b0', tile='#d9dfe0', cream='#ece4d4', sand='#e6d3b3', slate='#a9b4bc',
         stone='#c7c2b8', trim='#8e98a0', teal='#8fb3b1', rust='#cf9c88', mustard='#dcc48e', lav='#b3abd0',
         spawn='#eae6de', wood='#c9a27c', planter='#b9ad9a', white='#f3f1ec')


def B(x0, x1, y0, y1, z0, z1, color, pattern, tag, mural=()):
    return dict(kind="box", min=(x0, y0, z0), max=(x1, y1, z1), color=color, pattern=pattern, tag=tag, mural=list(mural))


def R(low, high, width, color, pattern, tag, thickness=0.6, thin=False):
    return dict(kind="ramp", low=low, high=high, width=width, color=color, pattern=pattern, tag=tag,
                thickness=thickness, thin=thin, mural=[])


SINGLE = [
    B(-21, 21, -1.2, 0, -44, 44, C['deck'], 'deck', 'main-deck'),
    B(-5, 5, 0, 2.8, -5, 5, C['tile'], 'tiles', 'tower'),
    B(-1.6, 1.6, 2.8, 3.8, -0.45, 0.45, C['cream'], 'plain', 'tower-cap'),
]
HALF = [
    B(-25, -21, -1.2, 0, -44, 6, C['deckEdge'], 'wood', 'side-strip'),
    B(-25, -21, -1.2, 0, 14, 44, C['deckEdge'], 'wood', 'side-strip'),
    B(-25, -24.4, 0, 1.05, -43.4, 6, C['slate'], 'metal', 'sea-rail'),
    B(-25, -24.4, 0, 1.05, 14, 43.4, C['slate'], 'metal', 'sea-rail'),
    B(-25, 25, 0, 3.6, -44, -43.4, C['cream'], 'concrete', 'back-wall', mural=[((0, 0, 1), 0)]),
    B(-9, 9, 0, 2.2, -43.4, -35, C['spawn'], 'spawn', 'spawn-deck'),
    R((-16, 0, -39.2), (-9, 2.2, -39.2), 4.2, C['stone'], 'hazard', 'spawn-ramp'),
    R((16, 0, -39.2), (9, 2.2, -39.2), 4.2, C['stone'], 'hazard', 'spawn-ramp'),
    B(-9, -6.2, 2.2, 3.0, -35.6, -35, C['cream'], 'plain', 'parapet'),
    B(6.2, 9, 2.2, 3.0, -35.6, -35, C['cream'], 'plain', 'parapet'),
    B(-22.2, -19.8, 0, 2.5, -33, -27, C['teal'], 'container', 'container', mural=[((1, 0, 0), 3), ((-1, 0, 0), 3)]),
    B(-22.2, -16.2, 2.5, 5.0, -30.6, -28.2, C['rust'], 'container', 'container', mural=[((0, 0, 1), 3), ((0, 0, -1), 3)]),
    B(17.5, 22, 0, 3.2, -40, -35, C['sand'], 'concrete', 'kiosk', mural=[((-1, 0, 0), 2), ((0, 0, 1), 2)]),
    B(14, 21, 0, 1.3, -30, -22, C['stone'], 'tiles', 'base-platform'),
    R((17.5, 0, -16.5), (17.5, 1.3, -22), 3.6, C['stone'], 'hazard', 'platform-ramp'),
    B(-7.2, -5.8, 0, 1.4, -27.8, -26.4, C['wood'], 'wood', 'crate'),
    B(4.4, 5.8, 0, 1.4, -25.2, -23.8, C['wood'], 'wood', 'crate'),
    B(5.8, 7.2, 0, 1.4, -25.2, -23.8, C['wood'], 'wood', 'crate'),
    B(5.1, 6.5, 1.4, 2.8, -25.2, -23.8, C['wood'], 'wood', 'crate'),
    B(-10.2, -9.2, 0, 3.0, -23, -13, C['cream'], 'concrete', 'divider', mural=[((1, 0, 0), 1), ((-1, 0, 0), 1)]),
    B(8, 12.5, 0, 0.9, -18.5, -15, C['planter'], 'planter', 'planter'),
    B(-17, -12.5, 0, 0.85, -20.2, -19.4, C['stone'], 'plain', 'bench-wall'),
    B(-21, -14, 0, 1.6, -8, 8, C['lav'], 'tiles', 'lane-platform'),
    R((-17.5, 0, -13.5), (-17.5, 1.6, -8), 4.0, C['stone'], 'hazard', 'lane-ramp'),
    B(-18.4, -17, 1.6, 2.8, 1, 2.4, C['wood'], 'wood', 'crate'),
    R((2.2, 0, -12), (2.2, 2.8, -5), 3.6, C['stone'], 'hazard', 'mid-ramp'),
    B(-10.4, -9, 0, 1.4, 3, 4.4, C['wood'], 'wood', 'crate'),
    B(-10.4, -9, 1.4, 2.8, 3, 4.4, C['wood'], 'wood', 'crate'),
    B(-10.4, -9, 0, 1.4, 4.4, 5.8, C['wood'], 'wood', 'crate'),
    B(9.5, 13, 0, 2.4, -2.2, -1.2, C['cream'], 'concrete', 'mid-wall'),
]
SPAWNS = [(0, 2.2, -39.2), (0, 2.2, 39.2)]
WATER_Y = -1.6


def mirror(b):
    b = dict(b)
    if b["kind"] == "box":
        (x0, y0, z0), (x1, y1, z1) = b["min"], b["max"]
        b["min"], b["max"] = (-x1, y0, -z1), (-x0, y1, -z0)
    else:
        b["low"] = (-b["low"][0], b["low"][1], -b["low"][2])
        b["high"] = (-b["high"][0], b["high"][1], -b["high"][2])
    b["mural"] = [((-n[0], n[1], -n[2]), i) for n, i in b["mural"]]
    b["side"] = "bravo"
    return b


BLOCKS = [dict(b, side="mid") for b in SINGLE] + [dict(b, side="alpha") for b in HALF] + [mirror(b) for b in HALF]


# ---------------------------------------------------------------------------------------------------------------
# Oriented boxes (level.js maths)
# ---------------------------------------------------------------------------------------------------------------
def obb(b):
    """(centre, [3 unit axes], half-extents) in INKWAVE space."""
    if b["kind"] == "box":
        mn, mx = Vector(b["min"]), Vector(b["max"])
        return (mn + mx) / 2, [Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))], (mx - mn) / 2
    low, high = Vector(b["low"]), Vector(b["high"])
    d = high - low
    L, s = d.length, d.normalized()
    side = Vector((0, 1, 0)).cross(Vector((s.x, 0, s.z)).normalized()).normalized()
    n = s.cross(side).normalized()
    if n.y < 0:
        n = -n
    if side.cross(n).dot(s) < 0:
        side = -side
    a = low - s * 0.6
    thick = b["thickness"] if b["thin"] else max(b["thickness"], (high.y - low.y) * n.y + 0.35)
    return (a + high) / 2 - n * thick / 2, [side, n, s], Vector((b["width"] / 2, thick / 2, (L + 0.6) / 2))


for _b in BLOCKS:
    _b["obb"] = obb(_b)


def inside_any(p, skip=None, pad=0.0):
    for b in BLOCKS:
        if b is skip:
            continue
        c, A, h = b["obb"]
        d = p - c
        if all(abs(d.dot(A[i])) <= h[i] + pad for i in range(3)):
            return True
    return False


def top_at(x, z):
    """groundHeight(): highest top of an axis-aligned block covering (x, z)."""
    best = -math.inf
    for b in BLOCKS:
        if b["kind"] != "box" or b["tag"] in ("sea-rail", "back-wall"):
            continue
        (x0, y0, z0), (x1, y1, z1) = b["min"], b["max"]
        if x0 <= x <= x1 and z0 <= z <= z1:
            best = max(best, y1)
    return best


# ---------------------------------------------------------------------------------------------------------------
# Materials
# ---------------------------------------------------------------------------------------------------------------
def level_mat(layer, color=None, foot=False):
    key, maps, scale, metal = TX.texture_set(layer, color, foot)
    flip = lambda a: None if a is None else a[::-1]            # TX rows run bottom-up (v), PNG rows top-down
    col = TX.hex_lin(color) if color else (0.8, 0.8, 0.8)
    m = image_material(key, flip(maps["albedo"]), flip(maps["normal"]), flip(maps["rough"]), flip(maps.get("metal")),
                       display_color=(*[float(c) for c in col], 1))
    return m, scale


# ---------------------------------------------------------------------------------------------------------------
# Block mesh
# ---------------------------------------------------------------------------------------------------------------
def _face_layer(b, k, up, a, h, minTop, cw, foot_ok):
    """Texture layer for a face (local axis k, positive side?, centroid a) → (layer, tint, container, foot-able)."""
    pat, color = b["pattern"], b["color"]
    base = TX.PATTERN_LAYER[pat]
    if k == 1 and up:
        ef = min(h[0] - abs(a[0]), h[2] - abs(a[2]))
        if pat in TX.COPING and (minTop < 1.15 or ef < cw):
            return 'coping', None, False, False
        if pat == 'spawn' and 0.05 < ef < 0.35:
            return 'chevron', None, False, False
        if pat == 'planter' and ef > 0.26:
            return 'grass', None, False, False
        if pat == 'hazard' and h[0] - abs(a[0]) < 0.18:
            return 'hazardedge', None, False, False
        return base, color, False, False
    if k == 1:
        return TX.ON_WALL.get(pat, base), color, False, False
    if pat in TX.COPING and h[1] - a[1] < 0.1:
        return 'coping', None, False, False
    if pat in TX.ON_WALL:
        return TX.ON_WALL[pat], color, False, False
    if pat == 'container':
        return 'container', color, True, foot_ok
    return base, color, False, foot_ok


def _uv_axes(k):
    return (0, 2) if k == 1 else ((2, 1) if k == 0 else (0, 1))


def build_block(b, idx):
    c, A, h = b["obb"]
    pat = b["pattern"]
    minTop = 2 * min(h[0], h[2])
    cw = 0.26 if minTop >= 3 else 0.2
    foot_ok = b["kind"] == "box" and b["min"][1] > -0.05          # walls standing on the deck / another block
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=2.0)
    for v in bm.verts:
        v.co = Vector((v.co.x * h[0], v.co.y * h[1], v.co.z * h[2]))
    bm.normal_update()

    def top_faces():
        return [f for f in bm.faces if f.normal.y > 0.9]

    def inset_top(t):
        ef = lambda f: min(h[0] - abs(f.calc_center_median().x), h[2] - abs(f.calc_center_median().z))
        inner = max(top_faces(), key=ef)
        bmesh.ops.inset_individual(bm, faces=[inner], thickness=t, depth=0, use_even_offset=True)
        bm.normal_update()

    def cut(axis, off):
        no = Vector((0, 0, 0))
        no[axis] = 1
        co = Vector((0, 0, 0))
        co[axis] = off
        bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=co, plane_no=no)
        bm.normal_update()

    # 1. detail cuts
    if pat in TX.COPING:
        if minTop >= 1.15:
            inset_top(cw)
        if 2 * h[1] > 0.3:
            cut(1, h[1] - 0.1)
    elif pat == 'spawn':
        inset_top(0.05)
        inset_top(0.30)
    elif pat == 'planter':
        inset_top(0.26)
    elif pat == 'hazard':
        cut(0, h[0] - 0.18)
        cut(0, -(h[0] - 0.18))

    # 2. tile-grid cuts: every face must sit inside one texture repeat of its own layer
    scales = {0: set(), 1: set(), 2: set()}
    for f in bm.faces:
        n = f.normal
        k = max(range(3), key=lambda i: abs(n[i]))
        layer, tint, container, _ = _face_layer(b, k, n[k] > 0, f.calc_center_median(), h, minTop, cw, foot_ok)
        S = TX.SCALE[layer]
        iu, iv = _uv_axes(k)
        scales[iu].add(S)
        if not container:
            scales[iv].add(S)
    for axis in range(3):
        cuts = set()
        for S in scales[axis]:
            n = 1
            while -h[axis] + n * S < h[axis] - 1e-3:
                cuts.add(round(-h[axis] + n * S, 4))
                n += 1
        for off in sorted(cuts):
            cut(axis, off)

    # 3. materials + UVs (0..1 within each face's tile cell)
    slots, uvl = [], bm.loops.layers.uv.new("UVMap")
    for f in bm.faces:
        n = f.normal
        k = max(range(3), key=lambda i: abs(n[i]))
        cen = f.calc_center_median()
        layer, tint, container, footable = _face_layer(b, k, n[k] > 0, cen, h, minTop, cw, foot_ok)
        S = TX.SCALE[layer]
        iu, iv = _uv_axes(k)
        cell_u = math.floor((cen[iu] + h[iu]) / S)
        cell_v = math.floor((cen[iv] + h[iv]) / S)
        foot = footable and k != 1 and cell_v == 0
        mat, _ = level_mat(layer, tint, foot)
        if mat not in slots:
            slots.append(mat)
        f.material_index = slots.index(mat)
        for lp in f.loops:
            p = lp.vert.co
            u = (p[iu] + h[iu] - cell_u * S) / S
            v = (p[iv] + h[iv]) / (2 * h[iv]) if container else (p[iv] + h[iv] - cell_v * S) / S
            lp[uvl].uv = (min(1.0, max(0.0, u)), min(1.0, max(0.0, v)))

    # 4. bevel weights: box edges that are exposed (not flush with another block)
    bw = bm.edges.layers.float.get("bevel_weight_edge") or bm.edges.layers.float.new("bevel_weight_edge")
    Aw = [Vector(a) for a in A]
    to_world = lambda p: c + Aw[0] * p.x + Aw[1] * p.y + Aw[2] * p.z
    for e in bm.edges:
        p0, p1 = e.verts[0].co, e.verts[1].co
        on = [i for i in range(3) if abs(abs(p0[i]) - h[i]) < 1e-4 and abs(abs(p1[i]) - h[i]) < 1e-4 and p0[i] * p1[i] > 0]
        if len(on) != 2:
            continue
        mid = (p0 + p1) / 2
        n1, n2 = Vector((0, 0, 0)), Vector((0, 0, 0))
        n1[on[0]] = math.copysign(1, mid[on[0]])
        n2[on[1]] = math.copysign(1, mid[on[1]])
        e_ = 0.04
        flush = inside_any(to_world(mid + n1 * e_ - n2 * e_), skip=b) or inside_any(to_world(mid + n2 * e_ - n1 * e_), skip=b)
        e[bw] = 0.0 if flush else 1.0

    # 5. object: block-local mesh (Blender axes), rotated + placed like the block
    Cm = Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0)))
    for v in bm.verts:
        v.co = Cm @ v.co
    bm.normal_update()
    name = f"L{idx:03d}_{b['tag']}_{b['side']}"
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for m in slots:
        me.materials.append(m)
    o = bpy.data.objects.new(name, me)
    Am = Matrix([[A[j][i] for j in range(3)] for i in range(3)])       # columns = block axes
    o.matrix_world = Matrix.Translation(W(*c)) @ (Cm @ Am @ Cm.transposed()).to_4x4()
    minHalf = min(h)
    bev = o.modifiers.new("Bevel", 'BEVEL')
    bev.width = min(max(0.04, min(0.13, 0.14 * minHalf)), 0.45 * minHalf)
    bev.segments = 3
    bev.limit_method = 'WEIGHT'
    bev.harden_normals = True
    bev.miter_outer = 'MITER_ARC'
    o["inkwave_tag"] = b["tag"]
    o["inkwave_side"] = b["side"]
    o["bevel_width"] = bev.width
    return o


# ---------------------------------------------------------------------------------------------------------------
# Murals (murals.js rows 0-3: 2048 x 256 strips, full face height, repeating every 8 face heights)
# ---------------------------------------------------------------------------------------------------------------
def mural_pages(murals_png):
    """Cut the 4 strips into halves and stack them: page 0 = murals 0 + 1, page 1 = murals 2 + 3 (1024² each)."""
    img = bpy.data.images.load(murals_png, check_existing=True)
    w, hgt = img.size
    px = np.asarray(img.pixels[:], np.float32).reshape(hgt, w, 4)[::-1]          # row 0 = top
    mats = []
    for page in range(2):
        rows = []
        for mid in (page * 2, page * 2 + 1):
            strip = px[mid * 256:(mid + 1) * 256]
            rows += [strip[:, :1024], strip[:, 1024:]]
        arr = np.concatenate(rows, axis=0)
        mats.append(image_material(f"mural_page{page}", arr[..., :3], alpha=arr[..., 3] * 0.96,
                                   rough=np.full((64, 64), 0.7, np.float32)))
    return mats


def build_murals(col, murals_png):
    mats = mural_pages(murals_png)
    count = 0
    for idx, b in enumerate(BLOCKS):
        if not b["mural"]:
            continue
        c, _, h = b["obb"]
        bev = min(max(0.04, min(0.13, 0.14 * min(h))), 0.45 * min(h))
        for n, mid in b["mural"]:
            n = Vector(n)
            k = max(range(3), key=lambda i: abs(n[i]))
            up = Vector((0, 1, 0))
            u = up.cross(n)
            su = 2 * h[0] if abs(u.x) > 0.5 else 2 * h[2]
            sv = 2 * h[1]
            origin = c + n * (h[k] + 0.02) - u * su / 2 - up * sv / 2
            period = 4 * sv                                       # half a strip (strip = 8 face heights)
            verts, faces, uvs = [], [], []
            x0 = bev
            j = int(x0 // period)
            while x0 < su - bev - 1e-6:
                x1 = min((j + 1) * period, su - bev)
                half = j % 2
                row = (mid % 2) * 2 + half
                U0, U1 = (x0 - j * period) / period, (x1 - j * period) / period
                vt = lambda V: 1 - (row * 256 + (1 - V) * 256) / 1024
                base = len(verts)
                for (x, y) in ((x0, 0.0), (x1, 0.0), (x1, sv), (x0, sv)):
                    verts.append(W(*(origin + u * x + up * y)))
                faces.append((base, base + 1, base + 2, base + 3))
                uvs += [(U0, vt(0)), (U1, vt(0)), (U1, vt(1)), (U0, vt(1))]
                x0, j = x1, j + 1
            o = mesh_object(f"M{idx:03d}_{b['tag']}_{b['side']}_mural{mid}", verts, faces, uvs, [mats[mid // 2]],
                            col=col)
            count += 1
    return count


# ---------------------------------------------------------------------------------------------------------------
# Court markings (pattern 1 deck): 0.18 m white ring of radius 9.5 + the halfway line beyond it
# ---------------------------------------------------------------------------------------------------------------
def build_court_markings(col):
    mat, _ = level_mat('paint')
    verts, faces, uvs = [], [], []
    y, r0, r1, seg = 0.012, 9.41, 9.59, 96
    for i in range(seg):
        t0, t1 = i / seg * math.tau, (i + 1) / seg * math.tau
        base = len(verts)
        for r, t in ((r0, t0), (r0, t1), (r1, t1), (r1, t0)):
            verts.append(W(r * math.cos(t), y, r * math.sin(t)))
        faces.append((base, base + 3, base + 2, base + 1))
        uvs += [(0, 0), (0, 1), (1, 1), (1, 0)]
    for sgn in (1, -1):
        x = 9.59
        while x < 21 - 1e-6:
            x1 = min(x + 1.0, 21.0)
            base = len(verts)
            q = [(x * sgn, -0.07), (x1 * sgn, -0.07), (x1 * sgn, 0.07), (x * sgn, 0.07)]
            for (qx, qz) in q:
                verts.append(W(qx, y, qz))
            faces.append((base, base + 1, base + 2, base + 3) if sgn > 0 else (base, base + 3, base + 2, base + 1))
            uvs += [(0, 0), (x1 - x, 0), (x1 - x, 0.14), (0, 0.14)] if sgn > 0 else [(0, 0), (0, 0.14), (x1 - x, 0.14), (x1 - x, 0)]
            x = x1
    o = mesh_object("L900_court-markings_mid", verts, faces, uvs, [mat], col=col)
    # every face must look up (+Z in Blender)
    for p in o.data.polygons:
        if p.normal.z < 0:
            p.flip()
    return o


def build_level(root):
    geo = collection("Level", root)
    for idx, b in enumerate(BLOCKS):
        geo.objects.link(build_block(b, idx))
    build_court_markings(geo)
    return geo
