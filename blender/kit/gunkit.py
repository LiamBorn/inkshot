"""Shared tools for building a detailed gun source model from a side-view reference (see reference/pistol_study/PLAN.md).

A model script makes one Kit, then adds parts in reference pixels: x runs along the gun (muzzle at the low end), y runs
down, and widths are pixels across the gun. The kit turns pixels into metres so the finished gun is `studs` long at
3.5 studs per metre, with the muzzle toward -Y, up +Z and the palm of the grip at the world origin.

Parts go into two groups:
  "Shell"   the main body. The pipeline fuses these into one surface and reduces it.
  "Detail"  small pieces (bolts, trigger). They stay separate and keep their own triangles.
Every part keeps its Bevel + Weighted Normal modifiers, so the source stays editable.
"""
import math

import bmesh
import bpy
from mathutils import Matrix, Vector

STUDS_PER_M = 3.5


def _lin(c):
    c /= 255.0
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


class Kit:
    def __init__(self, name, studs, x_muzzle, x_butt, grip_xy):
        self.name = name
        self.studs = studs
        self.K = studs / STUDS_PER_M / (x_butt - x_muzzle)  # metres per reference pixel
        # One unit = 1/500 of the gun's length, in reference pixels. Reference pictures come at any size, so sizes that
        # should look the same on every gun (chamfers, rims) are written as multiples of k.u: bevel_px=4.5 * k.u.
        self.u = (x_butt - x_muzzle) / 500.0
        self.GX, self.GY = grip_xy
        self.x_muzzle, self.x_butt = x_muzzle, x_butt
        self.scene = bpy.context.scene
        if not bpy.data.filepath:  # a fresh default file: drop the default cube, light and camera
            for n in ("Cube", "Light", "Camera"):
                ob = bpy.data.objects.get(n)
                if ob is not None and ob.users_scene and len(bpy.data.objects) <= 3:
                    bpy.data.objects.remove(ob, do_unlink=True)
        self.root = bpy.data.collections.get(f"{name}_Source") or bpy.data.collections.new(f"{name}_Source")
        if self.root.name not in self.scene.collection.children:
            self.scene.collection.children.link(self.root)
        for child in list(self.root.children):
            for ob in list(child.objects):
                self._drop(ob)
            bpy.data.collections.remove(child)
        for ob in list(self.root.objects):
            self._drop(ob)
        self.subs = {}
        self.mats = {}

    @staticmethod
    def _drop(ob):
        data = ob.data
        bpy.data.objects.remove(ob, do_unlink=True)
        if data is not None and data.users == 0 and isinstance(data, bpy.types.Mesh):
            bpy.data.meshes.remove(data)

    # -------------------------------------------------------------------------------------------- units
    def Y(self, x):
        return (x - self.GX) * self.K

    def Z(self, y):
        return (self.GY - y) * self.K

    def L(self, px):
        return px * self.K

    def sub(self, group):
        if group not in self.subs:
            c = bpy.data.collections.new(f"{self.name}_{group}")
            self.root.children.link(c)
            self.subs[group] = c
        return self.subs[group]

    # ---------------------------------------------------------------------------------------- materials
    def material(self, key, rgb, rough, metal=0.0, kind="flat", rgb_deep=None):
        """kind: 'flat' (one colour), 'glow' (rgb on up-facing surfaces fading to rgb_deep underneath), 'shadow'.
        The numbers are also stored on the material (gk_*) for the texture bake."""
        name = f"{self.name}_{key}"
        m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
        m.use_nodes = True
        b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        col = (*[_lin(v) for v in rgb], 1.0)
        b.inputs["Base Color"].default_value = col
        b.inputs["Roughness"].default_value = rough
        b.inputs["Metallic"].default_value = metal
        m.diffuse_color = col
        m.roughness = rough
        m["gk_rgb"] = [float(v) for v in rgb]
        m["gk_rgb_deep"] = [float(v) for v in (rgb_deep or rgb)]
        m["gk_rough"] = float(rough)
        m["gk_metal"] = float(metal)
        m["gk_kind"] = kind
        self.mats[key] = m
        return m

    # ------------------------------------------------------------------------------------------- meshes
    def finish(self, name, bm, mats, group, bevel_px=4.0, segments=1, mods=True, bevel_deg=30.0):
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        me = bpy.data.meshes.new(name)
        bm.to_mesh(me)
        bm.free()
        for m in mats:
            me.materials.append(m)
        ob = bpy.data.objects.new(name, me)
        self.sub(group).objects.link(ob)
        me.shade_smooth()
        me.set_sharp_from_angle(angle=math.radians(35))
        if mods:
            self.add_mods(ob, bevel_px, segments, bevel_deg)
        return ob

    def add_mods(self, ob, bevel_px=4.0, segments=1, bevel_deg=30.0, rim_px=None):
        """Edges: one flat chamfer on every edge sharper than bevel_deg (the pistol's crisp look). Round parts have
        32 sides, so their side edges (11 degrees) are left alone and shade smooth.
        Each edge carries its own size: full width on the part's outline, a fine rim_px chamfer round the mouth of a
        slot, hole or vent (they are too narrow for the full width), and none in the corners inside them."""
        if rim_px is None:
            rim_px = 1.2 * self.u
        if bevel_px:
            me = ob.data
            walls = {i for i, m in enumerate(me.materials) if m and m.get("gk_kind") == "shadow"}
            bm = bmesh.new()
            bm.from_mesh(me)
            lay = bm.edges.layers.float.get("bevel_weight_edge") or bm.edges.layers.float.new("bevel_weight_edge")
            lim = math.radians(bevel_deg)
            hard = {e.index for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0.0) > lim}
            for e in bm.edges:
                w = 0.0
                if e.index in hard:
                    in_wall = [f.material_index in walls for f in e.link_faces]
                    w = 0.0 if all(in_wall) else (min(1.0, rim_px / bevel_px) if any(in_wall) else 1.0)
                    # Never wider than the faces can take: a chamfer eats into the edges that leave its two ends,
                    # and a neighbouring chamfer may be eating the same edge from the other end.
                    # (An edge that simply continues this one round a rim is hardly eaten at all, hence the sine.)
                    d_e = (e.verts[1].co - e.verts[0].co).normalized()
                    room = bevel_px * self.K
                    for v in e.verts:
                        for f in e.link_faces:
                            for o in f.edges:
                                if o is e or v not in o.verts:
                                    continue
                                d_o = (o.verts[1].co - o.verts[0].co).normalized()
                                turn = max(0.05, d_e.cross(d_o).length)
                                room = min(room, o.calc_length() * (0.42 if o.index in hard else 0.8) / turn)
                    w = min(w, room / (bevel_px * self.K))
                e[lay] = max(0.0, w)
            bm.to_mesh(me)
            bm.free()
            bev = ob.modifiers.new("Bevel", 'BEVEL')
            bev.width = self.L(bevel_px)
            bev.segments = segments
            bev.limit_method = 'WEIGHT'
            bev.miter_outer = 'MITER_ARC' if segments > 1 else 'MITER_SHARP'
            bev.use_clamp_overlap = True
        wn = ob.modifiers.new("WeightedNormal", 'WEIGHTED_NORMAL')
        wn.keep_sharp = True
        return ob

    def _ring(self, bm, y, zc, h, w, sides, phase, xc=0.0):
        return [bm.verts.new((xc + math.cos(phase + 2 * math.pi * i / sides) * w / 2, y,
                              zc + math.sin(phase + 2 * math.pi * i / sides) * h / 2)) for i in range(sides)]

    @staticmethod
    def _bridge(bm, r0, r1):
        n = len(r0)
        for i in range(n):
            bm.faces.new((r0[i], r0[(i + 1) % n], r1[(i + 1) % n], r1[i]))

    def loft(self, name, sections, mat, group="Shell", sides=32, bevel_px=4.0, xc_px=0.0, phase_deg=None, **kw):
        """Closed tube along the gun. sections = [(x, y_centre, height[, width])] in px.
        The cross-section normally has a flat on top, bottom and both sides. phase_deg=0 turns it so a corner points
        out to each side instead: use that for a round part with a strip sunk along its side, so the strip sits
        astride one corner line and its edges are far from the next ones (see pitfalls: facet lines)."""
        bm = bmesh.new()
        phase = math.pi / sides if phase_deg is None else math.radians(phase_deg)
        rings = []
        for s in sections:
            x, yc, h = s[:3]
            w = s[3] if len(s) > 3 else h
            rings.append(self._ring(bm, self.Y(x), self.Z(yc), self.L(h), self.L(w), sides, phase, self.L(xc_px)))
        for r0, r1 in zip(rings, rings[1:]):
            self._bridge(bm, r0, r1)
        bm.faces.new(rings[0])
        bm.faces.new(rings[-1])
        return self.finish(name, bm, [mat], group, bevel_px=bevel_px, **kw)

    def bored_loft(self, name, sections, mat, bore_d, bore_depth, end="front", bore_mat=None, group="Shell",
                   sides=32, bevel_px=4.0, **kw):
        """A tube along the gun with a blind hole in one end: a muzzle with its bore, a launcher's exhaust bell.
        sections are as for loft. bore_d is the hole's diameter in px (or (height, width)), bore_depth how far it
        goes in, end is "front" (the low-x end) or "back". The hole is painted with bore_mat (the Shadow material
        unless given). The tube stays a closed solid, so it fuses like any other part."""
        bm = bmesh.new()
        phase = math.pi / sides
        rings = []
        for s in sections:
            x, yc, h = s[:3]
            w = s[3] if len(s) > 3 else h
            rings.append(self._ring(bm, self.Y(x), self.Z(yc), self.L(h), self.L(w), sides, phase))
        for r0, r1 in zip(rings, rings[1:]):
            self._bridge(bm, r0, r1)
        front = end == "front"
        outer, far = (rings[0], rings[-1]) if front else (rings[-1], rings[0])
        x_end, yc = (sections[0] if front else sections[-1])[:2]
        x_in = x_end + bore_depth if front else x_end - bore_depth
        bh, bw = bore_d if isinstance(bore_d, (tuple, list)) else (bore_d, bore_d)
        lip = self._ring(bm, self.Y(x_end), self.Z(yc), self.L(bh), self.L(bw), sides, phase)
        floor = self._ring(bm, self.Y(x_in), self.Z(yc), self.L(bh), self.L(bw), sides, phase)
        bm.faces.new(far)
        self._bridge(bm, lip, outer)
        hole = [bm.faces.new((lip[i], floor[i], floor[(i + 1) % sides], lip[(i + 1) % sides])) for i in range(sides)]
        hole.append(bm.faces.new(floor))
        for f in hole:
            f.material_index = 1
        return self.finish(name, bm, [mat, bore_mat or self.mats.get("Shadow", mat)], group, bevel_px=bevel_px, **kw)

    def box_loft(self, name, sections, mat, group="Shell", bevel_px=4.0, **kw):
        """A box-section tube along the gun: sections = [(x, y_centre, height, width)]. Height, width and centre may
        change from one section to the next (a stock that narrows and flares) and every side stays a flat face."""
        r2 = math.sqrt(2.0)
        return self.loft(name, [(s[0], s[1], s[2] * r2, (s[3] if len(s) > 3 else s[2]) * r2) for s in sections], mat,
                         group, sides=4, bevel_px=bevel_px, **kw)

    def cyl_x(self, name, x, y, d, x0_px, x1_px, mat, group="Shell", sides=16, bevel_px=3.0, **kw):
        """Cylinder across the gun at side-view pixel (x, y), from X = x0_px to x1_px."""
        bm = bmesh.new()
        rings = []
        for xx in (x0_px, x1_px):
            rings.append([bm.verts.new((self.L(xx), self.Y(x) + math.cos(2 * math.pi * i / sides) * self.L(d) / 2,
                                        self.Z(y) + math.sin(2 * math.pi * i / sides) * self.L(d) / 2))
                          for i in range(sides)])
        self._bridge(bm, rings[0], rings[1])
        bm.faces.new(rings[0])
        bm.faces.new(rings[1])
        return self.finish(name, bm, [mat], group, bevel_px=bevel_px, **kw)

    def cyl_z(self, name, x, y_top, y_bot, d, mat, group="Shell", sides=24, bevel_px=3.0, d_across=None, **kw):
        """Upright cylinder (axis up) centred on the gun at side-view x, from y_top down to y_bot."""
        bm = bmesh.new()
        rings = []
        for yy in (y_top, y_bot):
            rings.append([bm.verts.new((math.cos(2 * math.pi * i / sides) * self.L(d_across or d) / 2,
                                        self.Y(x) + math.sin(2 * math.pi * i / sides) * self.L(d) / 2, self.Z(yy)))
                          for i in range(sides)])
        self._bridge(bm, rings[0], rings[1])
        bm.faces.new(rings[0])
        bm.faces.new(rings[1])
        return self.finish(name, bm, [mat], group, bevel_px=bevel_px, **kw)

    def prism(self, name, poly, width_px, mat, group="Shell", xc_px=0.0, bevel_px=4.0, width_fn=None, **kw):
        """Side-view polygon (px) pushed across the gun. width_fn(x_px) -> width tapers it along its length."""
        bm = bmesh.new()
        a, b = [], []
        for x, y in poly:
            w = width_fn(x) if width_fn else width_px
            a.append(bm.verts.new((self.L(xc_px) + self.L(w) / 2, self.Y(x), self.Z(y))))
            b.append(bm.verts.new((self.L(xc_px) - self.L(w) / 2, self.Y(x), self.Z(y))))
        n = len(poly)
        bm.faces.new(a)
        bm.faces.new(list(reversed(b)))
        for i in range(n):
            bm.faces.new((a[i], b[i], b[(i + 1) % n], a[(i + 1) % n]))
        return self.finish(name, bm, [mat], group, bevel_px=bevel_px, **kw)

    def sweep(self, name, path_px, d_px, mat, group="Shell", sides=12, bevel_px=2.0, **kw):
        """Round pipe along a path in the gun's centre plane."""
        pts = [Vector((0.0, self.Y(x), self.Z(y))) for x, y in path_px]
        bm = bmesh.new()
        rings = []
        r = self.L(d_px) / 2
        e1 = Vector((1.0, 0.0, 0.0))
        for i, p in enumerate(pts):
            t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
            e2 = t.cross(e1).normalized()
            rings.append([bm.verts.new(p + r * (math.cos(2 * math.pi * k / sides) * e1 +
                                                math.sin(2 * math.pi * k / sides) * e2)) for k in range(sides)])
        for r0, r1 in zip(rings, rings[1:]):
            self._bridge(bm, r0, r1)
        bm.faces.new(rings[0])
        bm.faces.new(rings[-1])
        return self.finish(name, bm, [mat], group, bevel_px=bevel_px, **kw)

    # ------------------------------------------------------------------------------------------- shapes
    @staticmethod
    def capsule(x0, x1, yc, h, n=8):
        r = h / 2
        pts = [(x1 - r + r * math.cos(-math.pi / 2 + math.pi * i / n), yc + r * math.sin(-math.pi / 2 + math.pi * i / n))
               for i in range(n + 1)]
        pts += [(x0 + r + r * math.cos(math.pi / 2 + math.pi * i / n), yc + r * math.sin(math.pi / 2 + math.pi * i / n))
                for i in range(n + 1)]
        return pts

    @staticmethod
    def slab(p0, p1, thick, a0=0.0, a1=None):
        """Rectangle along the line p0 -> p1 (px), `thick` across it, from distance a0 to a1 along the line."""
        dx, dy = p1[0] - p0[0], p1[1] - p0[1]
        ln = math.hypot(dx, dy)
        ux, uy = dx / ln, dy / ln
        nx, ny = -uy, ux
        a1 = ln if a1 is None else a1
        h = thick / 2
        return [(p0[0] + ux * a0 + nx * h, p0[1] + uy * a0 + ny * h), (p0[0] + ux * a1 + nx * h, p0[1] + uy * a1 + ny * h),
                (p0[0] + ux * a1 - nx * h, p0[1] + uy * a1 - ny * h), (p0[0] + ux * a0 - nx * h, p0[1] + uy * a0 - ny * h)]

    @staticmethod
    def arc(cx, cy, r, a0_deg, a1_deg, n=8):
        return [(cx + r * math.cos(math.radians(a0_deg + (a1_deg - a0_deg) * i / n)),
                 cy + r * math.sin(math.radians(a0_deg + (a1_deg - a0_deg) * i / n))) for i in range(n + 1)]

    def front_prism(self, name, outline, x0_px, x1_px, mat, group="Shell", bevel_px=4.0, **kw):
        """A shape drawn as seen from the FRONT and pushed along the gun from x0 to x1: an arch over a yoke, a
        curved plate hugging a drum, a foot. outline = [(across, y)] in px, where across is the distance from the
        centre plane (+ is the gun's left) and y is the side view's y. Draw it mirror-symmetric, or make a twin with
        the across values negated, so the gun stays symmetric."""
        bm = bmesh.new()
        a = [bm.verts.new((self.L(ac), self.Y(x0_px), self.Z(y))) for ac, y in outline]
        b = [bm.verts.new((self.L(ac), self.Y(x1_px), self.Z(y))) for ac, y in outline]
        n = len(outline)
        bm.faces.new(a)
        bm.faces.new(list(reversed(b)))
        for i in range(n):
            bm.faces.new((a[i], b[i], b[(i + 1) % n], a[(i + 1) % n]))
        return self.finish(name, bm, [mat], group, bevel_px=bevel_px, **kw)

    def pipe(self, name, path, d_px, mat, group="Shell", sides=10, bevel_px=0.0, **kw):
        """A round pipe along a path that may leave the centre plane: a cable from a handle out to a side canister.
        Points are (x, y) or (x, y, across) in px. For a pipe that stays in the centre plane, sweep does the same.
        Build the twin with the across values negated."""
        pts = [Vector((self.L(p[2]) if len(p) > 2 else 0.0, self.Y(p[0]), self.Z(p[1]))) for p in path]
        bm = bmesh.new()
        rings = []
        r = self.L(d_px) / 2
        e1 = None
        for i, p in enumerate(pts):
            t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
            ref = e1 if e1 is not None else (Vector((1.0, 0.0, 0.0)) if abs(t.x) < 0.9 else Vector((0.0, 0.0, 1.0)))
            e1 = (ref - t * ref.dot(t)).normalized()  # carried from ring to ring, so the pipe does not twist
            e2 = t.cross(e1).normalized()
            rings.append([bm.verts.new(p + r * (math.cos(2 * math.pi * j / sides) * e1 +
                                                math.sin(2 * math.pi * j / sides) * e2)) for j in range(sides)])
        for r0, r1 in zip(rings, rings[1:]):
            self._bridge(bm, r0, r1)
        bm.faces.new(rings[0])
        bm.faces.new(rings[-1])
        return self.finish(name, bm, [mat], group, bevel_px=bevel_px, **kw)

    def turn(self, ob, degrees, y_axis_px):
        """Turn a part round the gun's long axis (the line along the gun at side-view height y_axis_px).
        Build the part in the top position, centred on the gun, then turn it: 45, 135, 225 and 315 put four copies
        at the corners of a mouth, each facing the centre. A box left square-on at a corner cuts into the bore."""
        pivot = Vector((0.0, 0.0, self.Z(y_axis_px)))
        ob.data.transform(Matrix.Translation(pivot) @ Matrix.Rotation(math.radians(degrees), 4, 'Y')
                          @ Matrix.Translation(-pivot))
        ob.data.update()
        return ob

    # --------------------------------------------------------------------------------------------- cuts
    def cut(self, ob, cutter, keep_cutter=False):
        """Cut `cutter` out of `ob` for real. `ob` must not have modifiers yet (make it with mods=False)."""
        mod = ob.modifiers.new("Cut", 'BOOLEAN')
        mod.operation = 'DIFFERENCE'
        mod.solver = 'EXACT'
        mod.object = cutter
        mod.material_mode = 'TRANSFER'
        with bpy.context.temp_override(object=ob, active_object=ob, selected_objects=[ob],
                                       selected_editable_objects=[ob]):
            bpy.ops.object.modifier_apply(modifier=mod.name)
        ob.data.set_sharp_from_angle(angle=math.radians(35))
        if not keep_cutter:
            self._drop(cutter)
        return ob

    def slot(self, name, targets, poly, floor_width_px, floor_mat, group="Shell", through_px=400):
        """A slot sunk into both sides of `targets` (parts made with mods=False): the side-view polygon is cut right
        through, and a floor piece `floor_width_px` wide closes it, so the slot is as deep as the part is wider than
        the floor. The floor carries the slot's colour."""
        wall_mat = self.mats.get("Shadow", floor_mat)  # the slot's walls read as a dark outline round the colour
        for t in targets:
            cutter = self.prism(f"{name}_cut", poly, through_px, wall_mat, "Cutters", mods=False)
            self.cut(t, cutter)
        # The floor is a little larger all round, so its own edges are buried in the part and never show.
        return self.prism(f"{name}_floor", self.grow(poly, 1.0 * self.u), floor_width_px, floor_mat, group, bevel_px=0)

    @staticmethod
    def grow(poly, g):
        """Push every edge of a (convex) side-view polygon outward by g px."""
        n = len(poly)
        area = sum(poly[i][0] * poly[(i + 1) % n][1] - poly[(i + 1) % n][0] * poly[i][1] for i in range(n))
        sgn = 1.0 if area > 0 else -1.0
        out = []
        for i in range(n):
            p0, p1, p2 = poly[i - 1], poly[i], poly[(i + 1) % n]

            def normal(a, b):
                dx, dy = b[0] - a[0], b[1] - a[1]
                ln = math.hypot(dx, dy) or 1.0
                return sgn * dy / ln, -sgn * dx / ln
            n1, n2 = normal(p0, p1), normal(p1, p2)
            den = 1.0 + n1[0] * n2[0] + n1[1] * n2[1]
            if den < 0.2:
                den = 0.2
            out.append((p1[0] + g * (n1[0] + n2[0]) / den, p1[1] + g * (n1[1] + n2[1]) / den))
        return out

    def empty(self, name, x, y, xw=0.0, size_px=None, kind='ARROWS'):
        size_px = size_px or 14 * self.u
        e = bpy.data.objects.get(name)
        if e is not None:
            bpy.data.objects.remove(e, do_unlink=True)
        e = bpy.data.objects.new(name, None)
        e.empty_display_type = kind
        e.empty_display_size = self.L(size_px)
        e.location = (self.L(xw), self.Y(x), self.Z(y))
        self.sub("Attach").objects.link(e)
        return e

    def report(self):
        dg = bpy.context.evaluated_depsgraph_get()
        dg.update()
        tris = {}
        n = 0
        mins, maxs = Vector((1e9,) * 3), Vector((-1e9,) * 3)
        for grp in ("Shell", "Detail"):
            for ob in list(self.sub(grp).objects):
                if ob.type != 'MESH':
                    continue
                n += 1
                me = ob.evaluated_get(dg).to_mesh()
                me.calc_loop_triangles()
                tris[grp] = tris.get(grp, 0) + len(me.loop_triangles)
                ob.evaluated_get(dg).to_mesh_clear()
                for c in ob.bound_box:
                    w = ob.matrix_world @ Vector(c)
                    mins = Vector(map(min, mins, w))
                    maxs = Vector(map(max, maxs, w))
        size = maxs - mins
        print(f"{self.name} source: {n} parts | triangles {tris} | size (m) {size.x:.3f} x {size.y:.3f} x {size.z:.3f}"
              f" | {size.y * STUDS_PER_M:.2f} studs long")
