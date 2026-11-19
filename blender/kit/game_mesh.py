"""Turn a gunkit source model into the game mesh, the way the reference pistol is built
(reference/pistol_study/PLAN.md, steps 3 to 8):

  fuse the Shell parts into one surface  ->  reduce to the triangle budget with left/right symmetry
  ->  smooth shading with hard edges over 30 degrees  ->  one UV map  ->  bake ColorMap / RoughnessMap /
  MetalnessMap / NormalMap from the detailed surface  ->  FBX in studs + manifest  ->  save the .blend

Run headless through a model's make_<model>.py. Nothing here is specific to one gun.
"""
import json
import math
import os
import time

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

STUDS_PER_M = 3.5


def _lin(c):
    c /= 255.0
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def _apply(ob, mod):
    with bpy.context.temp_override(object=ob, active_object=ob, selected_objects=[ob],
                                   selected_editable_objects=[ob]):
        bpy.ops.object.modifier_apply(modifier=mod.name)


def _tris(me):
    me.calc_loop_triangles()
    return len(me.loop_triangles)


def _eval_copies(src_coll, work, dg, rim_width=0.0, counter=None):
    """rim_width > 0 (metres): a slot's fine rim chamfer takes its material from whichever neighbour Blender's bevel
    happens to pick, so round the ends of a capsule slot some pieces of the rim come out in the dark wall colour and
    the rest in the body's. Those dark pieces are given the body's material here. A rim piece is a wall-coloured
    face that meets a real body face (wider than rim_width) at 20 to 70 degrees; a wall meets the body at 90."""
    out = []
    for ob in list(src_coll.objects):
        if ob.type != 'MESH':
            continue
        me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg), preserve_all_data_layers=True, depsgraph=dg)
        me.transform(ob.matrix_world)
        _plain_normals(me)
        bm = bmesh.new()  # tidy each part so the fuse gets clean closed solids
        bm.from_mesh(me)
        bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-7)
        bmesh.ops.dissolve_degenerate(bm, edges=bm.edges[:], dist=1e-7)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        walls = {i for i, m in enumerate(me.materials) if m and m.get("gk_kind") == "shadow"}
        if rim_width > 0.0 and walls and len(walls) < len(me.materials):
            def width(f):
                longest = max(e.calc_length() for e in f.edges)
                return f.calc_area() / longest if longest > 0.0 else 0.0
            swaps = {}
            for f in bm.faces:
                if f.material_index not in walls:
                    continue
                for e in f.edges:
                    for o in e.link_faces:
                        if o is f or o.material_index in walls or width(o) <= rim_width:
                            continue
                        if math.radians(20) < f.normal.angle(o.normal, 0.0) < math.radians(70):
                            swaps[f] = o.material_index
            for f, mi in swaps.items():
                f.material_index = mi
            if counter is not None:
                counter[0] += len(swaps)
        leaks = sum(1 for e in bm.edges if not e.is_manifold)
        if leaks and "Bolt" not in ob.name:
            print(f"   note: source part {ob.name} is not a closed solid ({leaks} edges)")
        bm.to_mesh(me)
        bm.free()
        o = bpy.data.objects.new(ob.name + "_hi", me)
        work.objects.link(o)
        out.append(o)
    return out


def _plain_normals(me):
    """Drop stored custom normals: after fusing they no longer belong to the faces they sit on."""
    for nm in ("custom_normal", "sharp_face"):
        if nm in me.attributes:
            me.attributes.remove(me.attributes[nm])


def _hard_edges(me, degrees):
    """Smooth shading everywhere, with a hard edge wherever two faces meet at more than `degrees`."""
    _plain_normals(me)
    bm = bmesh.new()
    bm.from_mesh(me)
    lim = math.radians(degrees)
    for f in bm.faces:
        f.smooth = True
    for e in bm.edges:
        e.smooth = len(e.link_faces) == 2 and e.calc_face_angle(0.0) <= lim
    bm.to_mesh(me)
    bm.free()
    me.update()


def _join(objs, name, coll, keep_materials=True):
    """Join meshes (already in world space) into one new object. Materials are merged by name."""
    bm = bmesh.new()
    mats = []
    for o in objs:
        remap = {}
        for i, m in enumerate(o.data.materials):
            if m not in mats:
                mats.append(m)
            remap[i] = mats.index(m)
        start = len(bm.faces)
        bm.from_mesh(o.data)
        bm.faces.ensure_lookup_table()
        for f in bm.faces[start:]:
            f.material_index = remap.get(f.material_index, 0)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    if keep_materials:
        for m in mats:
            me.materials.append(m)
    ob = bpy.data.objects.new(name, me)
    coll.objects.link(ob)
    return ob


def _symmetry(me, tol=5):
    pts = {tuple(round(c, tol) for c in v.co) for v in me.vertices}
    hit = sum(1 for p in pts if (round(-p[0], tol) + 0.0, p[1], p[2]) in pts)
    return hit / max(1, len(pts))


def _mirror_exact(ob):
    """Make the mesh exactly symmetric: keep the +X half and mirror it."""
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
    bmesh.ops.bisect_plane(bm, geom=geom, plane_co=(0, 0, 0), plane_no=(-1, 0, 0), clear_outer=True, dist=1e-6)
    for v in bm.verts:
        if abs(v.co.x) < 1e-6:
            v.co.x = 0.0
    geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
    bmesh.ops.mirror(bm, geom=geom, axis='X', merge_dist=1e-6)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bm.to_mesh(ob.data)
    bm.free()
    ob.data.update()


def _inside(bvh, p):
    """True when p is inside the closed surface (ray parity, 3 directions, majority)."""
    votes = 0
    for d in (Vector((0.371, 0.613, 0.697)), Vector((-0.577, 0.211, -0.789)), Vector((0.123, -0.905, 0.407))):
        d.normalize()
        o = p.copy()
        n = 0
        for _ in range(64):
            hit, _nrm, _idx, _dist = bvh.ray_cast(o, d)
            if hit is None:
                break
            n += 1
            o = hit + d * 1e-6
        votes += n % 2
    return votes >= 2


# ------------------------------------------------------------------------------------------------- bake materials
def _bake_material(src, px, style):
    """A copy of a source material whose output can be switched between the passes.
    The colour pass paints the pistol texture's look: the flat colour, slightly lighter on up-facing surfaces, darker
    in corners (ambient occlusion), with a lighter line along outside edges. Cyan parts fade from light on top to
    deep underneath."""
    m = bpy.data.materials.new(src.name + "_bake")
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    N, Lk = nt.nodes, nt.links
    out = N.new("ShaderNodeOutputMaterial")
    kind = src["gk_kind"]
    rgb = [_lin(v) for v in src["gk_rgb"]]
    deep = [_lin(v) for v in src["gk_rgb_deep"]]

    geo = N.new("ShaderNodeNewGeometry")
    sep = N.new("ShaderNodeSeparateXYZ")
    Lk.new(geo.outputs["Normal"], sep.inputs[0])

    def maprange(src_socket, f0, f1, t0, t1, smooth=True):
        n = N.new("ShaderNodeMapRange")
        n.interpolation_type = 'SMOOTHSTEP' if smooth else 'LINEAR'
        n.clamp = True
        for key, val in (("From Min", f0), ("From Max", f1), ("To Min", t0), ("To Max", t1)):
            n.inputs[key].default_value = val
        Lk.new(src_socket, n.inputs["Value"])
        return n.outputs["Result"]

    def mix(a, b, fac, blend='MIX'):
        n = N.new("ShaderNodeMixRGB")
        n.blend_type = blend
        for key, val in (("Color1", a), ("Color2", b), ("Fac", fac)):
            if isinstance(val, (int, float)):
                n.inputs[key].default_value = val if key == "Fac" else (val, val, val, 1)
            elif isinstance(val, (list, tuple)):
                n.inputs[key].default_value = (*val[:3], 1)
            else:
                Lk.new(val, n.inputs[key])
        return n.outputs["Color"]

    if kind == "glow":
        base = mix(deep, rgb, maprange(sep.outputs["Z"], style["glow_from"], style["glow_to"], 0.0, 1.0))
    else:
        base = mix(rgb, maprange(sep.outputs["Z"], -1.0, 1.0, 1.0 - style["top_light"], 1.0 + style["top_light"],
                                 smooth=False), 1.0, 'MULTIPLY')
    if kind == "shadow":
        colour = base
    else:
        ao = N.new("ShaderNodeAmbientOcclusion")
        ao.samples = 8
        ao.only_local = True
        ao.inputs["Distance"].default_value = px * style["ao_px"]
        shade = maprange(ao.outputs["AO"], 0.2, 1.0, style["ao_min"], 1.0, smooth=False)
        colour = mix(base, shade, 1.0, 'MULTIPLY')
        edge_ao = N.new("ShaderNodeAmbientOcclusion")  # rays into the solid: they hit quickly near an outside edge
        edge_ao.samples = 8
        edge_ao.only_local = True
        edge_ao.inside = True
        edge_ao.inputs["Distance"].default_value = px * style["edge_px"]
        edge = maprange(edge_ao.outputs["AO"], style["edge_hi"], style["edge_lo"], 0.0, 1.0)
        light = mix(base, 1.0, style["edge_white"])
        colour = mix(colour, light, mix(0.0, edge, style["edge_strength"]))
    e_col = N.new("ShaderNodeEmission")
    Lk.new(colour, e_col.inputs["Color"])
    e_rough = N.new("ShaderNodeEmission")
    e_rough.inputs["Color"].default_value = (src["gk_rough"],) * 3 + (1,)
    e_metal = N.new("ShaderNodeEmission")
    e_metal.inputs["Color"].default_value = (src["gk_metal"],) * 3 + (1,)
    bsdf = N.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = (*rgb, 1)
    bsdf.inputs["Roughness"].default_value = src["gk_rough"]
    m["gk_pass"] = {"COLOR": e_col.name, "ROUGH": e_rough.name, "METAL": e_metal.name, "NORMAL": bsdf.name}
    m["gk_out"] = out.name
    return m


def _set_pass(mats, name):
    for m in mats:
        nt = m.node_tree
        out = nt.nodes[m["gk_out"]]
        node = nt.nodes[m["gk_pass"][name]]
        for l in list(out.inputs["Surface"].links):
            nt.links.remove(l)
        nt.links.new(node.outputs[0], out.inputs["Surface"])


DEFAULT_STYLE = {
    "top_light": 0.07,      # flat colours: up-facing 7% lighter, down-facing 7% darker
    "glow_from": -0.75, "glow_to": 0.85,  # cyan: deep where the surface faces down, light where it faces up
    "ao_px": 16, "ao_min": 0.62,          # corner shading: reach in reference px, darkest multiplier
    "edge_px": 5.0, "edge_hi": 0.92, "edge_lo": 0.55,  # outside-edge line
    "edge_white": 0.55, "edge_strength": 0.8,
    # Bake rays start this far outside the game mesh and may travel this far in. The game mesh IS the detailed
    # surface (only coplanar faces were merged), so both stay tiny. A generous cage (2.5 was the first default) makes
    # texels beside an inside corner start inside the neighbouring part: they come out black or in its colour.
    "cage_px": 0.35, "ray_px": 1.5,
}


def make(kit, tri_budget, out_dir, tex=1024, style=None, samples=48, blend_path=None, reduce="planar",
         align_islands=False, tidy_rims=False):
    """align_islands=True turns each texture piece whose edges mostly run at one odd angle (a tank tilted 19 degrees,
    a raked magazine, a leaning grip) so those edges follow the pixel rows and columns. Without it only parts that
    are square to the gun get straight colour boundaries. Off by default so earlier models rebuild unchanged.
    tidy_rims=True gives every piece of a slot's fine rim chamfer the body's colour (see _eval_copies). Without it
    the rounded ends of capsule slots carry small dark marks. Also off by default, for the same reason."""
    t0 = time.time()
    name = kit.name
    # Distances below (corner shading reach, edge-line width, bake cage) are in 500ths of the gun's length, so they
    # mean the same on every gun whatever the size of its reference picture.
    px = kit.K * getattr(kit, "u", 1.0)
    style = {**DEFAULT_STYLE, **(style or {})}
    scene = bpy.context.scene
    os.makedirs(out_dir, exist_ok=True)
    for stale in [o for o in bpy.data.objects if o.name in (name, f"{name}_High")]:
        bpy.data.objects.remove(stale, do_unlink=True)
    work = bpy.data.collections.new(f"{name}_Work")
    scene.collection.children.link(work)
    game = bpy.data.collections.get(f"{name}_Game") or bpy.data.collections.new(f"{name}_Game")
    if game.name not in scene.collection.children:
        scene.collection.children.link(game)
    dg = bpy.context.evaluated_depsgraph_get()
    dg.update()
    rims = [0]
    shell_parts = _eval_copies(kit.sub("Shell"), work, dg, 2.4 * px if tidy_rims else 0.0, rims)
    detail_parts = _eval_copies(kit.sub("Detail"), work, dg)
    if tidy_rims:
        print(f"[{name}] slot-rim pieces given the body's colour: {rims[0]}")
    info = {"source_parts": len(shell_parts) + len(detail_parts),
            "source_tris": sum(_tris(o.data) for o in shell_parts + detail_parts)}

    # ---- 3. fuse the shell
    base = max(shell_parts, key=lambda o: len(o.data.polygons))
    ops = bpy.data.collections.new(f"{name}_UnionOps")
    work.children.link(ops)
    for o in shell_parts:
        if o is not base:
            work.objects.unlink(o)
            ops.objects.link(o)
    mod = base.modifiers.new("Union", 'BOOLEAN')
    mod.operation = 'UNION'
    mod.operand_type = 'COLLECTION'
    mod.collection = ops
    mod.solver = 'EXACT'
    mod.material_mode = 'TRANSFER'
    _apply(base, mod)
    for o in list(ops.objects):
        me = o.data
        bpy.data.objects.remove(o, do_unlink=True)
        bpy.data.meshes.remove(me)
    bpy.data.collections.remove(ops)
    fused = base
    fused.name = f"{name}_Fused"
    bm = bmesh.new()
    bm.from_mesh(fused.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-7)
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges[:], dist=1e-7)
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    info["fused_non_manifold_edges"] = sum(1 for e in bm.edges if not e.is_manifold)
    info["fused_open_edges"] = sum(1 for e in bm.edges if len(e.link_faces) == 1)
    info["fused_edges_with_3plus_faces"] = sum(1 for e in bm.edges if len(e.link_faces) > 2)
    bm.to_mesh(fused.data)
    bm.free()
    info["fused_tris"] = _tris(fused.data)
    info["fused_materials"] = [m.name for m in fused.data.materials]
    print(f"[{name}] fused shell: {info['fused_tris']} tris, materials {info['fused_materials']}, "
          f"non-manifold edges {info['fused_non_manifold_edges']}  ({time.time() - t0:.0f}s)")

    # The detailed surface the textures are baked from: the fused shell plus the detail pieces, as one object.
    high = _join([fused] + detail_parts, f"{name}_High", work)
    _hard_edges(high.data, 30)

    # ---- details: drop the faces buried inside the shell (the pistol's detail pieces have open backs)
    detail_tris_before = sum(_tris(o.data) for o in detail_parts)
    dg.update()
    bvh_bm = bmesh.new()
    bvh_bm.from_mesh(fused.data)
    bvh = BVHTree.FromBMesh(bvh_bm)
    trimmed = 0
    for o in detail_parts:
        # Cut the piece off where it enters the body, so no half-buried faces are left. A face that straddles the
        # surface bakes black on its buried part and shows as dark ticks round the base of a bolt.
        keep = o.data.copy()
        mod = o.modifiers.new("Trim", 'BOOLEAN')
        mod.operation = 'DIFFERENCE'
        mod.solver = 'EXACT'
        mod.object = fused
        try:
            _apply(o, mod)
            ok = len(o.data.polygons) > 0
        except RuntimeError:
            ok = False
        if ok:
            bpy.data.meshes.remove(keep)
            trimmed += 1
        else:  # the cut failed or left nothing: fall back to the piece as built
            for m in list(o.modifiers):
                o.modifiers.remove(m)
            spoiled = o.data
            o.data = keep
            bpy.data.meshes.remove(spoiled)
        bm = bmesh.new()
        bm.from_mesh(o.data)
        bmesh.ops.triangulate(bm, faces=bm.faces[:])
        if ok:  # the cut's own cap lies on the body's surface, facing into it: remove it to leave an open back
            caps = [f for f in bm.faces if bvh.find_nearest(f.calc_center_median())[3] < px * 0.02]
            bmesh.ops.delete(bm, geom=caps, context='FACES')
        def probe(f):  # test on the +X side, so mirrored faces always get the same answer
            p = f.calc_center_median() + f.normal * (px * 0.15)
            p.x = abs(p.x)
            return p
        dead = [f for f in bm.faces if _inside(bvh, probe(f))]
        bmesh.ops.delete(bm, geom=dead, context='FACES')
        bm.to_mesh(o.data)
        bm.free()
    bvh_bm.free()
    info["detail_tris_hidden_removed"] = detail_tris_before - sum(_tris(o.data) for o in detail_parts)
    info["detail_pieces_trimmed_at_surface"] = trimmed
    # Mirror the details the same way as the shell, so every vertex has an exact partner on the other side.
    if detail_parts:
        details = _join(detail_parts, f"{name}_Details", work, keep_materials=False)
        bm = bmesh.new()
        bm.from_mesh(details.data)
        bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, 0),
                               plane_no=(-1, 0, 0), clear_outer=True, dist=1e-7)
        for v in bm.verts:
            if abs(v.co.x) < 1e-6:
                v.co.x = 0.0
        bmesh.ops.mirror(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], axis='X', merge_dist=1e-6)
        bmesh.ops.triangulate(bm, faces=bm.faces[:])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        bm.to_mesh(details.data)
        bm.free()
        detail_parts = [details]
    detail_tris = sum(_tris(o.data) for o in detail_parts)
    info["detail_tris"] = detail_tris

    # ---- 4. reduce the shell. Only the +X half is processed and then mirrored, so the two sides match exactly
    # (the pistol is perfectly mirrored).
    #   "planar"   (default) merges faces that lie in the same plane and re-triangulates. Nothing moves, so flat
    #              faces stay flat and every chamfer stays crisp. The triangle count is set by the source.
    #   "collapse" squeezes to the budget by merging edges. It hits any number but softens and wobbles the surface.
    target = tri_budget - detail_tris
    half_me = fused.data.copy()
    bm = bmesh.new()
    bm.from_mesh(half_me)
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, 0),
                           plane_no=(-1, 0, 0), clear_outer=True, dist=1e-7)
    if reduce == "planar":
        bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(0.8), use_dissolve_boundaries=False,
                                 verts=bm.verts[:], edges=bm.edges[:], delimit=set())
        bmesh.ops.triangulate(bm, faces=bm.faces[:], quad_method='BEAUTY', ngon_method='BEAUTY')
    bm.to_mesh(half_me)
    bm.free()
    shell = bpy.data.objects.new(f"{name}_ShellLow", half_me)
    work.objects.link(shell)
    if reduce == "collapse":
        half_tris = _tris(half_me)
        protect_slots = {i for i, m in enumerate(half_me.materials) if m and m.get("gk_kind") == "shadow"}
        protect = sorted({v for p in half_me.polygons if p.material_index in protect_slots for v in p.vertices})
        ratio = min(1.0, (target / 2) / half_tris)
        for attempt in range(6):
            trial = bpy.data.objects.new(f"{name}_Trial", half_me.copy())
            work.objects.link(trial)
            vg = trial.vertex_groups.new(name="protect")
            vg.add(protect, 1.0, 'REPLACE')
            dec = trial.modifiers.new("Reduce", 'DECIMATE')
            dec.decimate_type = 'COLLAPSE'
            dec.ratio = ratio
            dec.use_collapse_triangulate = True
            dec.vertex_group = "protect"
            dec.invert_vertex_group = True
            dec.vertex_group_factor = 10.0
            _apply(trial, dec)
            got = _tris(trial.data)
            done = abs(got - target / 2) <= 0.01 * target / 2 or ratio >= 1.0 or attempt == 5
            if done:
                shell.data = trial.data
            bpy.data.objects.remove(trial, do_unlink=True)
            if done:
                break
            ratio = min(1.0, ratio * (target / 2) / got)
        info["reduce_ratio"] = round(ratio, 4)
    bm = bmesh.new()
    bm.from_mesh(shell.data)
    for v in bm.verts:
        if abs(v.co.x) < px * 0.5 and (v.is_boundary or abs(v.co.x) < 1e-6):
            v.co.x = 0.0
    bmesh.ops.mirror(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], axis='X', merge_dist=1e-6)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.to_mesh(shell.data)
    bm.free()
    shell.data.update()
    info["reduce"] = reduce
    info["shell_tris"] = _tris(shell.data)

    # ---- join, 5. shade
    low = _join([shell] + detail_parts, name, game, keep_materials=False)
    bm = bmesh.new()
    bm.from_mesh(low.data)
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bmesh.ops.recalc_face_normals(bm, faces=[f for f in bm.faces])
    for f in bm.faces:
        f.material_index = 0  # the game mesh has one material
    bm.to_mesh(low.data)
    bm.free()
    # Drop anything a strict importer would reject (zero-size or doubled triangles left where slot rims and floors
    # meet), so the FBX holds exactly the triangles the .blend shows.
    before = _tris(low.data)
    low.data.validate(verbose=False)
    bm = bmesh.new()
    bm.from_mesh(low.data)
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges[:], dist=1e-7)
    seen_faces, doubles = set(), []
    for f in bm.faces:
        key = frozenset(v.index for v in f.verts)
        if len(key) < 3 or key in seen_faces:
            doubles.append(f)
        seen_faces.add(key)
    if doubles:
        bmesh.ops.delete(bm, geom=doubles, context='FACES')
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 3])
    bm.to_mesh(low.data)
    bm.free()
    low.data.update()
    info["degenerate_tris_removed"] = before - _tris(low.data)
    _hard_edges(low.data, 30)
    info["tris"] = _tris(low.data)
    bm = bmesh.new()
    bm.from_mesh(shell.data)
    info["shell_open_edges"] = sum(1 for e in bm.edges if len(e.link_faces) == 1)
    info["shell_edges_with_3plus_faces"] = sum(1 for e in bm.edges if len(e.link_faces) > 2)
    # Where that junk is, in reference pixels, 10 px to a cell. These edges belong to zero-size or doubled triangles
    # that are removed before the unwrap, so the finished mesh can be clean while this list is long; the list still
    # shows which parts nearly coincide.
    cells = {}
    for e in bm.edges:
        if len(e.link_faces) != 2:
            m = (e.verts[0].co + e.verts[1].co) / 2
            key = (int(round((m.y / kit.K + kit.GX) / 10.0)) * 10, int(round((kit.GY - m.z / kit.K) / 10.0)) * 10,
                   int(round(abs(m.x) / kit.K / 10.0)) * 10)
            cells[key] = cells.get(key, 0) + 1
    info["shell_junk_spots"] = [{"x": k_[0], "y": k_[1], "across": k_[2], "edges": n}
                                for k_, n in sorted(cells.items(), key=lambda kv: -kv[1])[:12]]
    bm.free()
    info["hard_edges"] = sum(1 for e in low.data.edges if e.use_edge_sharp)
    info["edges"] = len(low.data.edges)
    info["verts"] = len(low.data.vertices)
    info["symmetry"] = round(_symmetry(low.data), 4)
    print(f"[{name}] game mesh: {info['tris']} tris ({info['shell_tris']} shell + {detail_tris} details), "
          f"symmetry {info['symmetry']}  ({time.time() - t0:.0f}s)")

    # ---- 6. unwrap: one UV map, no overlaps, even detail.
    # Faces are grouped by the side of the gun they face (left, right, top, bottom, front, back). Connected faces of
    # one group become one island, so each side of the gun is a few large pieces, like the pistol's layout.
    bm = bmesh.new()
    bm.from_mesh(low.data)
    uvl = bm.loops.layers.uv.verify()

    AXES = [Vector(a) for a in ((-1, 0, 0), (1, 0, 0), (0, -1, 0), (0, 1, 0), (0, 0, -1), (0, 0, 1))]
    BIAS = (1.06, 1.0, 1.03)  # a 45 degree chamfer always goes with the side face, then the top or bottom

    def facing(f):
        n = f.normal
        a = max(range(3), key=lambda i: abs(n[i]) * BIAS[i])
        return a * 2 + (1 if n[a] >= 0 else 0)
    gid = {f.index: facing(f) for f in bm.faces}
    bm.faces.ensure_lookup_table()
    total_area = sum(f.calc_area() for f in bm.faces)
    for _pass in range(8):  # fold tiny stray pieces into the neighbour they share the longest border with
        seen, comps = set(), []
        for f in bm.faces:
            if f.index in seen:
                continue
            comp, stack = [], [f]
            seen.add(f.index)
            while stack:
                cur = stack.pop()
                comp.append(cur)
                for e in cur.edges:
                    for o in e.link_faces:
                        if o.index not in seen and len(e.link_faces) == 2 and gid[o.index] == gid[cur.index]:
                            seen.add(o.index)
                            stack.append(o)
            comps.append(comp)
        changed = 0
        for comp in sorted(comps, key=lambda c: sum(f.calc_area() for f in c)):
            if sum(f.calc_area() for f in comp) > total_area * 0.0012:
                break
            inside_ids = {f.index for f in comp}
            border = {}
            for f in comp:
                for e in f.edges:
                    for o in e.link_faces:
                        if o.index not in inside_ids and len(e.link_faces) == 2:
                            border[gid[o.index]] = border.get(gid[o.index], 0.0) + e.calc_length()
            for g, _len in sorted(border.items(), key=lambda kv: -kv[1]):
                if g != gid[comp[0].index] and all(f.normal.dot(AXES[g]) > 0.42 for f in comp):
                    for f in comp:
                        gid[f.index] = g
                    changed += 1
                    break
        if not changed:
            break
    # Pieces of a part that sits at an angle (a tilted tank, a raked magazine) come out of the flat projection at that
    # angle, and every colour boundary on them is then stair-stepped. With align_islands each piece is turned so the
    # direction most of its real edges share runs along the pixel grid. Round caps and curved pipes have no such
    # direction and are left alone; so is anything already within a degree of square.
    turn = {}
    aligned = 0
    if align_islands:
        seen = set()
        for f0 in bm.faces:
            if f0.index in seen:
                continue
            comp, stack = [], [f0]
            seen.add(f0.index)
            while stack:
                cur = stack.pop()
                comp.append(cur)
                for e in cur.edges:
                    for o in e.link_faces:
                        if o.index not in seen and len(e.link_faces) == 2 and gid[o.index] == gid[cur.index]:
                            seen.add(o.index)
                            stack.append(o)
            ax = gid[f0.index] // 2
            ids = {f.index for f in comp}
            w_bin, a_bin, total = [0.0] * 180, [0.0] * 180, 0.0  # half-degree bins over 0 to 90 degrees
            cu = cv = n_pts = 0.0
            for f in comp:
                for e in f.edges:
                    fs = e.link_faces
                    inner = len(fs) == 2 and fs[0].index in ids and fs[1].index in ids
                    if inner and fs[0].normal.angle(fs[1].normal, 0.0) < math.radians(2.0):
                        continue  # a diagonal across a flat face: an accident of triangulation, not a real edge
                    p0, p1 = e.verts[0].co, e.verts[1].co
                    (u0, v0), (u1, v1) = [((c.y, c.z), (c.x, c.z), (c.x, c.y))[ax] for c in (p0, p1)]
                    ln = math.hypot(u1 - u0, v1 - v0)
                    if ln < 1e-9:
                        continue
                    ang = math.degrees(math.atan2(v1 - v0, u1 - u0)) % 90.0
                    w = ln * (0.5 if inner else 1.0)  # an inner edge is met once from each of its two faces
                    i = int(ang * 2.0) % 180
                    w_bin[i] += w
                    a_bin[i] += w * ang
                    total += w
                    cu, cv, n_pts = cu + u0 + u1, cv + v0 + v1, n_pts + 2
            if total <= 0.0:
                continue
            span = range(-3, 4)  # a window 3.5 degrees wide
            best = max(range(180), key=lambda i: sum(w_bin[(i + j) % 180] for j in span))
            in_win = sum(w_bin[(best + j) % 180] for j in span)
            if in_win < 0.45 * total:
                continue  # no shared direction
            mean = sum(a_bin[(best + j) % 180] + (-90.0 if best + j < 0 else 90.0 if best + j >= 180 else 0.0)
                       * w_bin[(best + j) % 180] for j in span) / in_win
            theta = (mean + 45.0) % 90.0 - 45.0
            if abs(theta) < 1.0:
                continue
            co, si = math.cos(math.radians(-theta)), math.sin(math.radians(-theta))
            for f in comp:
                turn[f.index] = (co, si, cu / n_pts, cv / n_pts)
            aligned += 1
        print(f"[{name}] texture pieces turned square to the pixel grid: {aligned}")
    for f in bm.faces:
        g = gid[f.index]
        for l in f.loops:
            c = l.vert.co
            u, v = ((c.y, c.z), (c.x, c.z), (c.x, c.y))[g // 2]
            if f.index in turn:
                co, si, mu, mv = turn[f.index]
                u, v = mu + co * (u - mu) - si * (v - mv), mv + si * (u - mu) + co * (v - mv)
            l[uvl].uv = (u + 10.0 * g, v)
    for e in bm.edges:
        fs = e.link_faces
        e.seam = len(fs) != 2 or gid[fs[0].index] != gid[fs[1].index]
    bm.to_mesh(low.data)
    bm.free()
    for o in bpy.context.view_layer.objects:
        o.select_set(False)
    low.select_set(True)
    bpy.context.view_layer.objects.active = low
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    # The islands keep their flat projection (no relaxing) and are only ever turned in 90 degree steps, so the
    # gun's straight edges run along the texture's pixel rows and columns. Edges at odd angles to the pixel grid
    # are what make colour boundaries look stair-stepped.
    bpy.ops.uv.select_all(action='SELECT')
    bpy.ops.uv.average_islands_scale()
    bpy.ops.uv.pack_islands(rotate=True, rotate_method='CARDINAL', margin=5.0 / tex, margin_method='FRACTION')
    bpy.ops.object.mode_set(mode='OBJECT')
    for e in low.data.edges:
        e.use_seam = False
    low.data.uv_layers[0].name = "UVMap"

    # ---- 7. bake
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Specular IOR Level"].default_value = 0.5
    low.data.materials.append(mat)
    maps = {"ColorMap": ("COLOR", False, "Base Color"), "MetalnessMap": ("METAL", True, "Metallic"),
            "RoughnessMap": ("ROUGH", True, "Roughness"), "NormalMap": ("NORMAL", True, "Normal")}
    nodes = {}
    for i, (suffix, (_p, is_data, label)) in enumerate(maps.items()):
        img = bpy.data.images.new(f"{name}_{suffix}", tex, tex, alpha=False, is_data=is_data)
        n = nt.nodes.new("ShaderNodeTexImage")
        n.image = img
        n.label = label
        n.location = (-520, 320 - i * 290)
        nodes[suffix] = n
    bake_mats = []
    for i, m in enumerate(list(high.data.materials)):
        bm_ = _bake_material(m, px, style)
        high.data.materials[i] = bm_
        bake_mats.append(bm_)
    scene.render.engine = 'CYCLES'
    scene.cycles.device = 'CPU'
    scene.cycles.samples = samples
    scene.cycles.use_denoising = False
    for o in bpy.context.view_layer.objects:
        o.select_set(False)
    kit.root.hide_render = True
    high.select_set(True)
    low.select_set(True)
    bpy.context.view_layer.objects.active = low
    for suffix, (pass_name, _d, _l) in maps.items():
        _set_pass(bake_mats, pass_name)
        nt.nodes.active = nodes[suffix]
        for n in nt.nodes:
            n.select = n == nodes[suffix]
        scene.cycles.samples = samples if pass_name == "COLOR" else 4
        kw = dict(use_selected_to_active=True, cage_extrusion=px * style["cage_px"],
                  max_ray_distance=px * style["ray_px"], margin=16, margin_type='EXTEND', use_clear=True)
        if pass_name == "NORMAL":
            bpy.ops.object.bake(type='NORMAL', normal_space='TANGENT', **kw)
        else:
            bpy.ops.object.bake(type='EMIT', **kw)
        img = nodes[suffix].image
        img.filepath_raw = os.path.join(out_dir, f"{name}_{suffix}.png")
        img.file_format = 'PNG'
        img.save()
        print(f"[{name}] baked {suffix}  ({time.time() - t0:.0f}s)")

    # Wire the material the way the pistol's is (Node Wrangler's Principled Texture Setup layout).
    tc = nt.nodes.new("ShaderNodeTexCoord")
    mp = nt.nodes.new("ShaderNodeMapping")
    tc.location, mp.location = (-1100, 0), (-900, 0)
    nt.links.new(tc.outputs["UV"], mp.inputs["Vector"])
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nm.location = (-220, -560)
    for suffix, n in nodes.items():
        nt.links.new(mp.outputs["Vector"], n.inputs["Vector"])
    nt.links.new(nodes["ColorMap"].outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(nodes["MetalnessMap"].outputs["Color"], bsdf.inputs["Metallic"])
    nt.links.new(nodes["RoughnessMap"].outputs["Color"], bsdf.inputs["Roughness"])
    nt.links.new(nodes["NormalMap"].outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    for label, members in (("Mapping", [tc, mp]), ("Textures", list(nodes.values()))):
        fr = nt.nodes.new("NodeFrame")
        fr.label = label
        for n in members:
            n.parent = fr
    for n in nodes.values():
        n.image.pack()

    # ---- tidy: only the game mesh, the source (hidden) and the attachment points stay
    for o in list(work.all_objects):
        me = o.data
        bpy.data.objects.remove(o, do_unlink=True)
        if me is not None and me.users == 0:
            bpy.data.meshes.remove(me)
    bpy.data.collections.remove(work)
    for m in bake_mats:
        bpy.data.materials.remove(m)
    kit.root.hide_render = True
    for child in kit.root.children:
        if not child.name.endswith("_Attach"):
            child.hide_viewport = True
            child.hide_render = True

    # ---- 8. game set-up: the mesh is already in world space with the palm at the origin
    exp = bpy.data.objects.new(f"{name}_export", low.data.copy())
    scene.collection.objects.link(exp)
    exp.data.transform(Matrix.Rotation(math.pi, 4, 'Z') @ Matrix.Scale(STUDS_PER_M, 4))
    exp.name = name
    low.name = f"{name}_tmp"
    exp.name = name
    fbx = os.path.join(out_dir, f"{name}.fbx")
    with bpy.context.temp_override(selected_objects=[exp], active_object=exp):
        bpy.ops.export_scene.fbx(
            filepath=fbx, use_selection=True, object_types={'MESH'},
            apply_scale_options='FBX_SCALE_UNITS', global_scale=1.0, apply_unit_scale=True,
            axis_forward='-Z', axis_up='Y', bake_space_transform=True,
            use_mesh_modifiers=True, mesh_smooth_type='OFF', use_triangles=True, use_custom_props=False,
            add_leaf_bones=False, path_mode='COPY', embed_textures=False)
    me = exp.data
    bpy.data.objects.remove(exp, do_unlink=True)
    bpy.data.meshes.remove(me)
    low.name = name
    low.data.name = name

    def roblox(obname):
        p = bpy.data.objects[obname].matrix_world.translation
        return [round(-p.x * STUDS_PER_M, 4), round(p.z * STUDS_PER_M, 4), round(p.y * STUDS_PER_M, 4)]
    ws = [v.co for v in low.data.vertices]
    size = [max(w[i] for w in ws) - min(w[i] for w in ws) for i in range(3)]
    info.update({
        "studs_per_m": STUDS_PER_M, "pivot": "palm on the grip", "barrel_axis_in_fbx": "-Z",
        "size_studs": {"width": round(size[0] * STUDS_PER_M, 3), "length": round(size[1] * STUDS_PER_M, 3),
                       "height": round(size[2] * STUDS_PER_M, 3)},
        "textures": {s: f"{name}_{s}.png" for s in maps}, "texture_size": tex,
        # How the reference picture's pixels map onto the model, for the review tools (render_closeup.py,
        # review_sheet.py): world Y = (x - grip_x) * metres_per_px, world Z = (grip_y - y) * metres_per_px.
        "reference_px": {
            "metres_per_px": kit.K, "grip_xy": [kit.GX, kit.GY],
            "x_muzzle": getattr(kit, "x_muzzle", None), "x_butt": getattr(kit, "x_butt", None),
            "bbox": {"x": [round(min(w[1] for w in ws) / kit.K + kit.GX, 2), round(max(w[1] for w in ws) / kit.K + kit.GX, 2)],
                     "y": [round(kit.GY - max(w[2] for w in ws) / kit.K, 2), round(kit.GY - min(w[2] for w in ws) / kit.K, 2)],
                     "width": round(size[0] / kit.K, 2)}},
        "attachments_studs": {o.name: roblox(o.name) for o in kit.sub("Attach").objects if o.name != "Grip"},
        "seconds": round(time.time() - t0)})
    with open(os.path.join(out_dir, "manifest.json"), "w") as fh:
        json.dump(info, fh, indent=2)
    if blend_path:
        bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    print(f"[{name}] done in {time.time() - t0:.0f}s:", json.dumps({k_: info[k_] for k_ in
          ("tris", "shell_tris", "detail_tris", "verts", "symmetry", "size_studs")}))
    return info
