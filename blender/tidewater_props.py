"""Set dressing, decor, pier and backdrop for Tidewater, rebuilt from INKWAVE's own builders.

tools/export_inkwave_assets.mjs runs props.js / decor.js / murals.js headless and writes source/*.json + PNGs. Here:
  * vertex colours (base colour x height-AO) become UVs into one shared palette texture: each colour is a swatch
    holding a brightness ramp, so the AO gradient survives as a UV gradient (Roblox has no vertex-colour shading
    under a SurfaceAppearance);
  * sign art (the 2048² prop atlas) is repacked into 1024² decal pages, only the regions this stage uses, tinted
    copies where a part tints its art; these keep their alpha (SurfaceAppearance.AlphaMode = Transparency);
  * team-coloured cloth / pads use neutral tint-mask textures (AlphaMode = TintMask + SurfaceAppearance.Color);
    Blender previews them pre-tinted and the exporter swaps in the neutral image.
Each placement is one object at the prop's ground point, turned by its rotY, with its mesh in local space.
"""
import json
import math
import os
import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

from tidewater_common import (SOURCE_DIR, W, collection, flat_material, hex_lin, image_material, lin_to_srgb,
                              mesh_object, save_png, srgb_to_lin)
import tidewater_level as LV

TEAM_PREVIEW = ["#9be21c", "#e21bbd"]        # lime (Alpha, -Z) / magenta (Bravo, +Z), as in the reference shot
BUCKET_PBR = {                                # props.js PropKit materials: roughness, metalness
    'paint': (0.6, 0.0), 'gloss': (0.36, 0.0), 'metal': (0.33, 0.7), 'wood': (0.74, 0.0), 'rubber': (0.86, 0.0),
    'foliage': (0.7, 0.0), 'glow': (0.5, 0.0), 'cloth': (0.82, 0.0), 'blink': (0.5, 0.0), 'fence': (0.4, 0.5),
}
SKIP_BUCKETS = {'blob'}                       # soft contact-shadow quads (transparent, depth-less): no Roblox equivalent


def _cm(p):
    return (p[0], -p[2], p[1])


# ---------------------------------------------------------------------------------------------------------------
# Palette: one swatch per (colour, roughness, metalness); swatch = horizontal brightness ramp F0..F1
# ---------------------------------------------------------------------------------------------------------------
class Palette:
    SIZE, CW, CH, F0, F1 = 1024, 64, 16, 0.3, 1.3

    def __init__(self):
        self.keys = {}

    def swatch(self, rgb, rough, metal):
        rgb = np.clip(np.asarray(rgb, np.float32), 0, None)
        k = float(rgb.max())
        boost = 1.0
        if k > 1:                                   # glow colours: keep the hue, carry the excess as brightness
            rgb, boost = rgb / k, min(k, self.F1)
        s = tuple(int(round(float(c) * 255)) for c in lin_to_srgb(rgb))
        key = (s, round(rough * 20) / 20, round(metal * 20) / 20)
        return self.keys.setdefault(key, len(self.keys)), boost

    def uv(self, idx, f):
        per_row = self.SIZE // self.CW
        cx, cy = (idx % per_row) * self.CW, (idx // per_row) * self.CH
        t = min(1.0, max(0.0, (f - self.F0) / (self.F1 - self.F0)))
        return ((cx + 4 + t * (self.CW - 8)) / self.SIZE, 1 - (cy + self.CH / 2) / self.SIZE)

    def arrays(self):
        n = self.SIZE
        per_row = n // self.CW
        if len(self.keys) > per_row * (n // self.CH):
            raise RuntimeError(f"palette overflow: {len(self.keys)} swatches")
        alb = np.zeros((n, n, 3), np.float32)
        rough = np.full((n, n), 0.6, np.float32)
        metal = np.zeros((n, n), np.float32)
        xs = np.arange(self.CW)
        f = self.F0 + np.clip((xs - 4 + 0.5) / (self.CW - 8), 0, 1) * (self.F1 - self.F0)
        for (s, r, m), i in self.keys.items():
            cx, cy = (i % per_row) * self.CW, (i // per_row) * self.CH
            base = srgb_to_lin(np.asarray(s, np.float32) / 255)
            ramp = lin_to_srgb(base[None, :] * f[:, None])
            alb[cy:cy + self.CH, cx:cx + self.CW] = ramp[None, :, :]
            rough[cy:cy + self.CH, cx:cx + self.CW] = r
            metal[cy:cy + self.CH, cx:cx + self.CW] = m
        return dict(albedo=alb, rough=rough, metal=metal)

    def material(self):
        """The palette material (placeholder images until finalize(), once every swatch is known)."""
        if getattr(self, "_mat", None) is None:
            z = np.zeros((4, 4), np.float32)
            self._mat = image_material("props_palette", np.zeros((4, 4, 3), np.float32), rough=z + 0.6, metal=z)
        return self._mat

    def finalize(self):
        maps = self.arrays()
        for node in self._mat.node_tree.nodes:
            if node.type != 'TEX_IMAGE':
                continue
            old = node.image
            name = old.name
            kind = name.rsplit("_", 1)[1]
            bpy.data.images.remove(old)
            node.image = save_png(name, maps[kind], kind != "albedo")


# ---------------------------------------------------------------------------------------------------------------
# Decal pages: the prop sign-art regions this stage uses, repacked into 1024² pages (4 px edge-clamped gutters)
# ---------------------------------------------------------------------------------------------------------------
class DecalPages:
    SIZE, GUT = 1024, 4

    def __init__(self, atlas):
        img = bpy.data.images.load(os.path.join(SOURCE_DIR, atlas["file"]), check_existing=True)
        w, h = img.size
        self.px = np.asarray(img.pixels[:], np.float32).reshape(h, w, 4)[::-1]      # row 0 = top, sRGB
        self.AW, self.AH = atlas["w"], atlas["h"]
        self.regions = {k: v for k, v in atlas["regions"].items() if k not in ("white", "clear")}
        self.used = {}                                                             # (region, tint) → slot

    def region_of(self, u, v):
        x, y = u * self.AW, (1 - v) * self.AH
        for name, (rx, ry, rw, rh) in self.regions.items():
            if rx <= x <= rx + rw and ry <= y <= ry + rh:
                return name
        return None

    def use(self, region, tint):
        key = (region, tint)
        self.used.setdefault(key, None)
        return key

    def pack(self):
        S, G = self.SIZE, self.GUT
        order = sorted(self.used, key=lambda k: -self.regions[k[0]][3])
        pages, x, y, shelf = 0, 0, 0, 0
        for key in order:
            _, _, rw, rh = self.regions[key[0]]
            bw, bh = rw + 2 * G, rh + 2 * G
            if x + bw > S:
                x, y, shelf = 0, y + shelf, 0
            if y + bh > S:
                pages, x, y, shelf = pages + 1, 0, 0, 0
            self.used[key] = (pages, x + G, y + G)
            x, shelf = x + bw, max(shelf, bh)
        self.n_pages = pages + 1
        imgs = [np.zeros((S, S, 4), np.float32) for _ in range(self.n_pages)]
        for (region, tint), (p, px, py) in self.used.items():
            rx, ry, rw, rh = self.regions[region]
            tile = self.px[ry:ry + rh, rx:rx + rw].copy()
            if tint is not None:
                t = np.asarray(tint, np.float32) / 255
                tile[..., :3] = lin_to_srgb(srgb_to_lin(tile[..., :3]) * t)
            tile = np.pad(tile, ((G, G), (G, G), (0, 0)), mode='edge')
            imgs[p][py - G:py + rh + G, px - G:px + rw + G] = tile
        self.mats = [image_material(f"props_decals{p}", im[..., :3], alpha=im[..., 3],
                                    rough=np.full((64, 64), 0.6, np.float32)) for p, im in enumerate(imgs)]

    def uv(self, key, u, v):
        p, px, py = self.used[key]
        rx, ry, rw, rh = self.regions[key[0]]
        x = min(max(u * self.AW - rx, 0), rw) + px
        y = min(max((1 - v) * self.AH - ry, 0), rh) + py
        return p, (x / self.SIZE, 1 - y / self.SIZE)


# ---------------------------------------------------------------------------------------------------------------
# Team materials (tint masks): RGB = art over white, A = 1 where the team colour shows
# ---------------------------------------------------------------------------------------------------------------
_team = {}


def team_material(kind, team, art_rgba=None):
    """kind: 'solid' | 'banner' | 'flag' | 'pad'. Preview material has the team colour baked in; the neutral tint
    mask is written alongside and swapped in by the exporter (material['export_albedo'])."""
    key = (kind, team)
    if key in _team:
        return _team[key]
    if art_rgba is None:
        art_rgba = np.zeros((16, 16, 4), np.float32)
    rgb, a = art_rgba[..., :3], art_rgba[..., 3]
    neutral = rgb * a[..., None] + (1 - a[..., None])              # art over white (sRGB)
    mask = 1 - a
    tc = np.asarray(lin_to_srgb(np.asarray(hex_lin(TEAM_PREVIEW[team]))), np.float32)
    preview = rgb * a[..., None] + tc * (1 - a[..., None])
    m = image_material(f"team{team}_{kind}", preview, alpha=np.ones_like(mask), rough=np.full((16, 16), 0.8, np.float32))
    neutral_img = save_png(f"team_{kind}_tintmask_albedo", neutral, False, mask)
    m["export_albedo"] = neutral_img.name
    m["team"] = team
    _team[key] = m
    return m


def _load_rgba(path):
    img = bpy.data.images.load(path, check_existing=True)
    w, h = img.size
    return np.asarray(img.pixels[:], np.float32).reshape(h, w, 4)[::-1].copy()


# ---------------------------------------------------------------------------------------------------------------
# Geometry accumulation
# ---------------------------------------------------------------------------------------------------------------
class MeshAcc:
    """Triangle soup with per-loop UVs, normals and a material key per face."""

    def __init__(self):
        self.verts, self.faces, self.uvs, self.nors, self.keys = [], [], [], [], []

    def tri(self, P, N, UV, key):
        p0, p1, p2 = (np.asarray(q, np.float64) for q in P)
        g = np.cross(p1 - p0, p2 - p0)
        if np.dot(g, g) < 1e-14:
            return                                                   # degenerate
        nav = np.sum(np.asarray(N, np.float64), axis=0)
        if np.dot(nav, nav) > 1e-12 and np.dot(g, nav) < 0:          # wind so the face looks along its normals
            P, N, UV = [P[0], P[2], P[1]], [N[0], N[2], N[1]], [UV[0], UV[2], UV[1]]
        b = len(self.verts)
        self.verts += [_cm(p) for p in P]
        self.faces.append((b, b + 1, b + 2))
        self.uvs += UV
        self.nors += [_cm(n) for n in N]
        self.keys.append(key)

    def build(self, name, col, resolve, location=(0, 0, 0), rot=0.0):
        """resolve(key) → (material, uv-transform or None)."""
        if not self.faces:
            return None
        mats, fm, uvs = [], [], []
        for fi, key in enumerate(self.keys):
            mat, fix = resolve(key)
            if mat not in mats:
                mats.append(mat)
            fm.append(mats.index(mat))
            for j in range(3):
                uv = self.uvs[fi * 3 + j]
                uvs.append(fix(uv) if fix else uv)
        o = mesh_object(name, self.verts, self.faces, uvs, mats, fm, self.nors, col, location, rot)
        return o


def _lum(c):
    return 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2]


def add_buffers(acc, buf, bucket, pal, decals, whiteUV, xf=None, color=None, double=False, team=None, team_kind='solid',
                pbr=None, force_white=False):
    """Append one bucket's buffers (props.json layout) to acc. xf: 4x4 local transform (instances); pbr overrides the
    bucket's (roughness, metalness); force_white treats every face as plain vertex colour (cloth on the 'clear' UV)."""
    rough, metal = pbr or BUCKET_PBR.get(bucket.split('~')[0], (0.6, 0.0))
    pos = np.asarray(buf["pos"], np.float64).reshape(-1, 3)
    nor = np.asarray(buf["nor"], np.float64).reshape(-1, 3)
    n = len(pos)
    col = np.asarray(buf["col"], np.float64).reshape(-1, 3) if buf.get("col") is not None else np.ones((n, 3))
    if color is not None:
        col = col * np.asarray(color)[None, :]
    ao = np.asarray(buf["ao"], np.float64) if buf.get("ao") is not None else np.ones(n)
    uv = np.asarray(buf["uv"], np.float64).reshape(-1, 2) if buf.get("uv") is not None else np.tile(whiteUV, (n, 1))
    idx = np.asarray(buf["idx"] if buf.get("idx") is not None else range(n), np.int64).reshape(-1, 3)
    if xf is not None:
        M = np.asarray(xf, np.float64).reshape(4, 4).T                          # three.js column-major
        pos = pos @ M[:3, :3].T + M[:3, 3]
        Nm = np.linalg.inv(M[:3, :3]).T
        nor = nor @ Nm.T
        nor /= np.maximum(np.linalg.norm(nor, axis=1, keepdims=True), 1e-9)
        if np.linalg.det(M[:3, :3]) < 0:
            idx = idx[:, ::-1]
    for t in idx:
        if len(set(map(tuple, pos[t].round(6)))) < 3:
            continue                                                             # degenerate
        U = uv[t]
        if (U < 0).any():
            continue                                                             # tiled layers (chain-link): skipped
        white = force_white or np.abs(U - whiteUV).max() < 2e-3 or team is not None
        if team is not None:
            key = ('team', team_kind, team)
            UVs = [tuple(u) for u in U]
        elif white:
            c = col[t]
            if np.abs(c - c[0]).max() < 0.004:
                base, f = c[0], ao[t]
            else:
                base = c.mean(axis=0)
                lb = max(_lum(base), 1e-6)
                f = ao[t] * np.array([_lum(ci) for ci in c]) / lb
            sw, boost = pal.swatch(base, rough, metal)
            key = ('pal',)
            UVs = [pal.uv(sw, float(fi) * boost) for fi in f]
        else:
            cu = U.mean(axis=0)
            region = decals.region_of(*cu)
            if region is None:
                continue
            tint = np.clip(col[t].mean(axis=0) * ao[t].mean(), 0, 1)
            tq = tuple(int(round(float(x) * 255)) for x in tint)
            tq = None if min(tq) >= 250 else tq
            key = ('decal', decals.use(region, tq))
            UVs = [('decal', key[1], tuple(u)) for u in U]
        acc.tri(pos[t].tolist(), nor[t].tolist(), UVs, key)
        if double:
            acc.tri(pos[t][::-1].tolist(), (-nor[t][::-1]).tolist(), UVs[::-1], key)


def make_resolver(pal_mat, decals, team_mats):
    def resolve(key):
        if key[0] == 'pal':
            return pal_mat, None
        if key[0] == 'team':
            return team_mats[(key[1], key[2])], None
        dkey = key[1]
        page = decals.used[dkey][0]
        return decals.mats[page], (lambda uv, dkey=dkey: decals.uv(dkey, *uv[2])[1] if isinstance(uv[0], str) else uv)
    return resolve


# ---------------------------------------------------------------------------------------------------------------
# Builders
# ---------------------------------------------------------------------------------------------------------------
def build_props_and_decor(root):
    with open(os.path.join(SOURCE_DIR, "props.json")) as fh:
        P = json.load(fh)
    with open(os.path.join(SOURCE_DIR, "decor.json")) as fh:
        D = json.load(fh)
    atlas = P["atlas"]
    whiteUV = np.asarray(atlas["whiteUV"])
    pal, decals = Palette(), DecalPages(atlas)
    TPL = P["templates"]

    # ---- 1. gather every placement's triangles (UVs for decals resolved after packing)
    accs = []
    for i, pl in enumerate(P["placements"]):
        acc = MeshAcc()
        s = pl["scale"]
        for bucket, buf in pl["parts"].items():
            if bucket.split('~')[0] in SKIP_BUCKETS:
                continue
            if s != 1:
                buf = dict(buf, pos=(np.asarray(buf["pos"]) * s).tolist())
            add_buffers(acc, buf, bucket, pal, decals, whiteUV, double=bucket.startswith('foliage'))
        accs.append((pl, acc))
    for c in P["cloth"]:
        acc = accs[c["placement"]][1]
        tpl = TPL["flags" if c["kind"] == "flag" else "banners"]
        team = c["team"]
        add_buffers(acc, tpl, 'cloth', pal, decals, whiteUV, xf=c["m"], color=None if team is not None else c["color"],
                    double=True, team=team, team_kind='solid' if c["kind"] == "flag" else 'banner',
                    force_white=c["kind"] == "flag")
    for sp in P["spin"]:
        tpl = TPL.get("spin:" + sp["kind"])
        if tpl:
            add_buffers(accs[sp["placement"]][1], tpl, 'paint' if sp["kind"] == 'fan' else 'metal', pal, decals, whiteUV, xf=sp["m"])
    for bl in P["blink"]:
        tpl = TPL.get("blink")
        if tpl:
            add_buffers(accs[bl["placement"]][1], dict(tpl, uv=None), 'blink', pal, decals, whiteUV, xf=bl["m"],
                        color=[min(1.0, x * 5) for x in bl["color"]])

    # ---- 2. decor (world space) split per anchor: lamps / palms / flags / pads
    decor_accs = {}
    anchors = {
        'lamps': [(x, z) for x, z in LV_DECOR['lamps']] + [(-x, -z) for x, z in LV_DECOR['lamps']],
        'palms': [(x, z) for x, z in LV_DECOR['palms']] + [(-x, -z) for x, z in LV_DECOR['palms']],
        'flags': [(x, z) for x, _, z in LV_DECOR['flags']] + [(-x, -z) for x, _, z in LV_DECOR['flags']],
        'spawnPad': [(p[0], p[2]) for p in LV.SPAWNS],
    }
    flag_art = _load_rgba(os.path.join(SOURCE_DIR, "flag_cloth.png"))
    pad_art = _load_rgba(os.path.join(SOURCE_DIR, "pad_emblem.png"))
    for m in D["meshes"]:
        group = m["name"].split(':')[0]
        pos = np.asarray(m["pos"]).reshape(-1, 3)
        nearest = lambda p: min(range(len(anchors[group])), key=lambda i: (p[0] - anchors[group][i][0]) ** 2 + (p[2] - anchors[group][i][1]) ** 2)
        idx = np.asarray(m["idx"] if m["idx"] is not None else range(len(pos))).reshape(-1, 3)
        # which anchor each triangle belongs to
        owner = [nearest(pos[t].mean(axis=0)) for t in idx]
        rough, metal = m["mat"]["rough"], m["mat"]["metal"]
        is_team = m["name"].startswith("flags:cloth") or m["name"] == "spawnPad:face"
        for a in sorted(set(owner)):
            sel = [k for k, o in enumerate(owner) if o == a]
            ax, az = anchors[group][a]
            gy = max(0.0, LV.top_at(ax, az))
            local = pos - np.array([ax, gy, az])
            buf = {"pos": local.ravel().tolist(), "nor": m["nor"], "col": m["col"],
                   "uv": m["uv"] if is_team else None, "idx": idx[sel].ravel().tolist()}
            if m["col"] is None:
                buf["col"] = None
            acc = decor_accs.setdefault((group, a), (MeshAcc(), (ax, gy, az)))[0]
            mc = m["mat"]["color"]
            emissive = m["mat"]["emissive"]
            color = [min(1.0, mc[i] + emissive[i] * 0.6) for i in range(3)]
            if is_team:
                team = 0 if az < 0 else 1
                kind = 'flag' if m["name"].startswith("flags") else 'pad'
                add_buffers(acc, buf, 'cloth', pal, decals, whiteUV, double=kind == 'flag', team=team, team_kind=kind)
            else:
                add_buffers(acc, buf, 'decor', pal, decals, whiteUV, color=color, double='fronds' in m["name"],
                            pbr=(rough, metal), force_white=True)

    # ---- 3. materials
    decals.pack()
    pal_mat = pal.material()                 # images written by pal.finalize() once pier + backdrop are in
    rx, ry, rw, rh = P["atlas"]["regions"]["emblem"]
    banner_art = decals.px[ry:ry + rh, rx:rx + rw].copy()
    team_mats = {}
    for team in (0, 1):
        team_mats[('solid', team)] = team_material('solid', team)
        team_mats[('banner', team)] = team_material('banner', team, banner_art)
        team_mats[('flag', team)] = team_material('flag', team, flag_art)
        team_mats[('pad', team)] = team_material('pad', team, pad_art)
    resolve = make_resolver(pal_mat, decals, team_mats)

    # banner UVs point into the atlas emblem region: remap them to the banner texture's own 0..1
    def banner_fix(uv):
        x, y = uv[0] * decals.AW - rx, (1 - uv[1]) * decals.AH - ry
        return (min(max(x / rw, 0), 1), 1 - min(max(y / rh, 0), 1))

    def resolve_all(key):
        mat, fix = resolve(key)
        if key[0] == 'team' and key[1] == 'banner':
            return mat, banner_fix
        return mat, fix

    # ---- 4. objects
    props_col = collection("Props", root)
    n_obj = 0
    for i, (pl, acc) in enumerate(accs):
        o = acc.build(f"P{i:03d}_{pl['type']}", props_col, resolve_all, W(*pl["pos"]), pl["rotY"])
        n_obj += o is not None
    decor_col = collection("Decor", root)
    for (group, a), (acc, (ax, gy, az)) in sorted(decor_accs.items()):
        acc.build(f"D_{group}_{a:02d}", decor_col, resolve_all, W(ax, gy, az), 0.0)
    return pal, pal_mat, n_obj


LV_DECOR = dict(
    lamps=[(-23.5, -42), (-23.5, -20), (-23.5, 22), (23.5, 2), (-12, -42), (12, -42)],
    palms=[(10.25, -16.75)],
    flags=[(-8.2, 2.2, -42.6), (8.2, 2.2, -42.6)],
)


# ---------------------------------------------------------------------------------------------------------------
# Pier pilings (environment.js _buildDock, the non-marina branch): piles every ~3.4 m along the deck's outer edges
# ---------------------------------------------------------------------------------------------------------------
PIER_RUNS = [  # (ax, az, bx, bz, outward nx, nz) along the deck outline
    (-25, -44, -25, 6, -1, 0), (-25, 14, -25, 44, -1, 0), (25, -44, 25, -14, 1, 0), (25, -6, 25, 44, 1, 0),
    (-25, -44, 25, -44, 0, -1), (-25, 44, 25, 44, 0, 1),
    (-25, 6, -21, 6, 0, 1), (-25, 14, -21, 14, 0, -1), (-21, 6, -21, 14, -1, 0),
    (21, -14, 25, -14, 0, 1), (21, -6, 25, -6, 0, -1), (21, -14, 21, -6, 1, 0),
]


def _cylinder(acc, x, z, r, y0, y1, uvs, seg=12, cap=True):
    for i in range(seg):
        a0, a1 = i / seg * math.tau, (i + 1) / seg * math.tau
        p = lambda a, y: (x + math.cos(a) * r, y, z + math.sin(a) * r)
        nrm = lambda a: (math.cos(a), 0, math.sin(a))
        acc.tri([p(a0, y0), p(a1, y1), p(a1, y0)], [nrm(a0), nrm(a1), nrm(a1)], [uvs] * 3, ('pal',))
        acc.tri([p(a0, y0), p(a0, y1), p(a1, y1)], [nrm(a0), nrm(a0), nrm(a1)], [uvs] * 3, ('pal',))
        if cap:
            acc.tri([(x, y1, z), p(a1, y1), p(a0, y1)], [(0, 1, 0)] * 3, [uvs] * 3, ('pal',))


def build_pier(root, pal, pal_mat):
    col = collection("Pier", root)
    timber = pal.uv(pal.swatch(hex_lin('#8a6a4a'), 0.85, 0)[0], 1.0)
    wet = pal.uv(pal.swatch(hex_lin('#4a3b2c'), 0.6, 0)[0], 1.0)
    algae = pal.uv(pal.swatch(hex_lin('#50663f'), 0.7, 0)[0], 1.0)
    cap = pal.uv(pal.swatch(hex_lin('#5d6a78'), 0.4, 0.6)[0], 1.0)
    n = 0
    for (ax, az, bx, bz, nx, nz) in PIER_RUNS:
        L = math.hypot(bx - ax, bz - az)
        dx, dz = (bx - ax) / L, (bz - az) / L
        cnt = max(2, round(L / 3.4) + 1)
        acc = MeshAcc()
        for i in range(cnt):
            s = 0.3 + (L - 0.6) * i / (cnt - 1)
            x, z = ax + dx * s + nx * 0.24, az + dz * s + nz * 0.24
            _cylinder(acc, x, z, 0.2, -1.25, -0.07, timber)
            _cylinder(acc, x, z, 0.205, -1.75, -1.25, algae, cap=False)
            _cylinder(acc, x, z, 0.2, -4.0, -1.75, wet, cap=False)
            _cylinder(acc, x, z, 0.215, -0.13, -0.05, cap, cap=True)
        acc.build(f"D_pilings_{n:02d}", col, lambda k: (pal_mat, None))
        n += 1
    return col


# ---------------------------------------------------------------------------------------------------------------
# Backdrop: the suspension bridge between the headlands + hills (environment.js, pulled in to 45 %)
# ---------------------------------------------------------------------------------------------------------------
def _box(acc, c, size, yaw, uv):
    hx, hy, hz = size[0] / 2, size[1] / 2, size[2] / 2
    cs, sn = math.cos(yaw), math.sin(yaw)
    P = lambda x, y, z: (c[0] + x * cs + z * sn, c[1] + y, c[2] - x * sn + z * cs)
    Nr = lambda x, y, z: (x * cs + z * sn, y, -x * sn + z * cs)
    faces = [((1, 0, 0), [(hx, -hy, -hz), (hx, hy, -hz), (hx, hy, hz), (hx, -hy, hz)]),
             ((-1, 0, 0), [(-hx, -hy, hz), (-hx, hy, hz), (-hx, hy, -hz), (-hx, -hy, -hz)]),
             ((0, 1, 0), [(-hx, hy, -hz), (-hx, hy, hz), (hx, hy, hz), (hx, hy, -hz)]),
             ((0, -1, 0), [(-hx, -hy, hz), (-hx, -hy, -hz), (hx, -hy, -hz), (hx, -hy, hz)]),
             ((0, 0, 1), [(hx, -hy, hz), (hx, hy, hz), (-hx, hy, hz), (-hx, -hy, hz)]),
             ((0, 0, -1), [(-hx, -hy, -hz), (-hx, hy, -hz), (hx, hy, -hz), (hx, -hy, -hz)])]
    for n, q in faces:
        pts = [P(*v) for v in q]
        nn = Nr(*n)
        acc.tri([pts[0], pts[2], pts[1]], [nn] * 3, [uv] * 3, ('pal',))
        acc.tri([pts[0], pts[3], pts[2]], [nn] * 3, [uv] * 3, ('pal',))


def _prism(acc, p0, p1, r, uv, sides=6):
    a, b = np.asarray(p0, np.float64), np.asarray(p1, np.float64)
    d = b - a
    d /= np.linalg.norm(d)
    t = np.cross(d, [0, 1, 0] if abs(d[1]) < 0.9 else [1, 0, 0])
    t /= np.linalg.norm(t)
    u = np.cross(d, t)
    ring = [(math.cos(i / sides * math.tau), math.sin(i / sides * math.tau)) for i in range(sides)]
    for i in range(sides):
        (c0, s0), (c1, s1) = ring[i], ring[(i + 1) % sides]
        n0, n1 = t * c0 + u * s0, t * c1 + u * s1
        q = [a + n0 * r, a + n1 * r, b + n1 * r, b + n0 * r]
        acc.tri([q[0], q[1], q[2]], [n0, n1, n1], [uv] * 3, ('pal',))
        acc.tri([q[0], q[2], q[3]], [n0, n1, n0], [uv] * 3, ('pal',))


def build_backdrop(root, pal, pal_mat):
    col = collection("Backdrop", root)
    k = 0.45
    polar = lambda deg, d: (math.cos(math.radians(deg)) * d * k, math.sin(math.radians(deg)) * d * k)
    (ax, az), (bx, bz) = polar(97, 960), polar(150, 890)
    L = math.hypot(bx - ax, bz - az)
    ux, uz = (bx - ax) / L, (bz - az) / L
    px, pz = -uz, ux
    yaw = math.atan2(ux, uz)
    deckY, towerH, wy = 32 * k + 6, 100 * k + 10, LV.WATER_Y
    red = pal.uv(pal.swatch(hex_lin('#e59c86'), 0.5, 0.2)[0], 1.0)
    road = pal.uv(pal.swatch(hex_lin('#d8d3ca'), 0.8, 0)[0], 1.0)
    base = pal.uv(pal.swatch(hex_lin('#cfc9bd'), 0.9, 0)[0], 1.0)
    at = lambda t, lat: (ax + ux * L * t + px * lat, az + uz * L * t + pz * lat)
    mx, mz = (ax + bx) / 2, (az + bz) / 2
    deck = MeshAcc()
    _box(deck, (mx, deckY, mz), (22, 3.2, L + 120), yaw, road)
    _box(deck, (mx, deckY - 2.1, mz), (22.5, 1.2, L + 120), yaw, red)
    deck.build("B_bridge_deck", col, lambda kk: (pal_mat, None))
    for ti, t in enumerate((0.22, 0.78)):
        tw = MeshAcc()
        for lat in (-10.5, 10.5):
            x, z = at(t, lat)
            _box(tw, (x, wy + (towerH + 6) / 2 - 4, z), (4.2, towerH + 6, 4.2), yaw, red)
        x, z = at(t, 0)
        for hh in (deckY + 12, deckY + 26, towerH - 6):
            _box(tw, (x, wy + hh, z), (25, 3, 3.4), yaw, red)
        _box(tw, (x, wy + 1, z), (30, 8, 10), yaw, base)
        tw.build(f"B_bridge_tower_{ti}", col, lambda kk: (pal_mat, None))
    cab = MeshAcc()
    for lat in (-10.5, 10.5):
        topY = wy + towerH - 2
        pts = []
        for i in range(25):
            s = i / 24
            x, z = at(0.22 + 0.56 * s, lat)
            pts.append((x, topY - (topY - deckY - 3) * (1 - (2 * s - 1) ** 2), z))
        for i in range(24):
            _prism(cab, pts[i], pts[i + 1], 0.6, red)
        for i in range(1, 24, 2):
            x, y, z = pts[i]
            _prism(cab, (x, deckY, z), (x, y, z), 0.25, red, sides=4)
    cab.build("B_bridge_cables", col, lambda kk: (pal_mat, None))
    grass = pal.swatch(hex_lin('#6fae63'), 0.95, 0)[0]
    shade = lambda q, base_y, hgt: pal.uv(grass, 0.78 + 0.34 * max(0.0, min(1.0, (q[1] - base_y) / hgt)))
    for hi, (deg, d, r, hgt) in enumerate(((80, 520, 240, 70), (120, 480, 220, 55), (160, 500, 240, 60), (40, 560, 200, 45),
                                          (-60, 600, 250, 60), (-120, 620, 240, 50), (200, 560, 220, 48))):
        x, z = math.cos(math.radians(deg)) * d, math.sin(math.radians(deg)) * d
        acc = MeshAcc()
        seg, rings = 32, 8
        for ri in range(rings):
            for si in range(seg):
                def pt(ri_, si_):
                    th = (ri_ / rings) * (math.pi / 2)
                    ph = si_ / seg * math.tau
                    rr = r * math.cos(th)
                    return (x + rr * math.cos(ph), wy - 5 + hgt * math.sin(th), z + rr * math.sin(ph))
                a, b, c2, d2 = pt(ri, si), pt(ri, si + 1), pt(ri + 1, si + 1), pt(ri + 1, si)
                nrm = lambda q: ((q[0] - x) / r ** 2, (q[1] - (wy - 5)) / hgt ** 2, (q[2] - z) / r ** 2)
                sh = lambda q: shade(q, wy - 5, hgt)
                acc.tri([a, c2, b], [nrm(a), nrm(c2), nrm(b)], [sh(a), sh(c2), sh(b)], ('pal',))
                acc.tri([a, d2, c2], [nrm(a), nrm(d2), nrm(c2)], [sh(a), sh(d2), sh(c2)], ('pal',))
        acc.build(f"B_hill_{hi}", col, lambda kk: (pal_mat, None))
    return col
