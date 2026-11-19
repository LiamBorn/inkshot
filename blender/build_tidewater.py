"""Tidewater Plaza (original INKWAVE stage, commit 53b9aa3) rebuilt in Blender and exported for Roblox.

  1. node tools/export_inkwave_assets.mjs   → source/  (the game's own props / decor / murals / collision, headless)
  2. Blender -b -P blender/build_tidewater.py -- [--render] [--no-export]

Builds the level (textured per levelMaterial.js), murals, all set dressing + decor from the original builders, pier
pilings and backdrop; saves tidewater.blend; exports export/Tidewater_{Level,Props,Backdrop}.fbx + manifest +
Tidewater_Setup.luau; re-imports the FBX files in a clean Blender to check them against Roblox's rules.
"""
import math
import os
import random
import subprocess
import sys

import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import tidewater_common as CM  # noqa: E402
import tidewater_level as LV  # noqa: E402
import tidewater_props as PR  # noqa: E402
import tidewater_export as EX  # noqa: E402
import tidewater_roblox as RB  # noqa: E402

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT_BLEND = os.path.join(HERE, "tidewater.blend")
EXPORT_DIR = os.path.join(HERE, "export")
W = CM.W


def build_preview_only(root):
    """Sea + clouds: Blender preview only (in Roblox the sea is Terrain water, the sky is Roblox's)."""
    col = CM.collection("Preview Only (not exported)", root)
    me = bpy.data.meshes.new("sea")
    s = 2000
    me.from_pydata([W(-s, LV.WATER_Y, -s), W(s, LV.WATER_Y, -s), W(s, LV.WATER_Y, s), W(-s, LV.WATER_Y, s)], [], [(0, 3, 2, 1)])
    m = bpy.data.materials.new("sea")
    m.use_nodes = True
    nt = m.node_tree
    b = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED')
    b.inputs["Base Color"].default_value = (*CM.hex_lin("#1f8fb8"), 1)
    b.inputs["Roughness"].default_value = 0.08
    wave = nt.nodes.new("ShaderNodeTexNoise")
    wave.inputs["Scale"].default_value = 0.35
    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.15
    tc = nt.nodes.new("ShaderNodeTexCoord")
    nt.links.new(tc.outputs["Object"], wave.inputs["Vector"])
    nt.links.new(wave.outputs["Fac"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], b.inputs["Normal"])
    me.materials.append(m)
    sea = bpy.data.objects.new("sea", me)
    col.objects.link(sea)
    if sea.data.polygons[0].normal.z < 0:
        sea.data.polygons[0].flip()
    cloud = CM.flat_material("cloud", (1, 1, 1), rough=1.0)
    rnd = random.Random(3)
    for i in range(22):
        a, d = rnd.uniform(0, math.tau), rnd.uniform(250, 700)
        base = (math.cos(a) * d, rnd.uniform(70, 150), math.sin(a) * d)
        for j in range(5):
            bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=8, radius=1.0, location=W(
                base[0] + rnd.uniform(-30, 30), base[1] + rnd.uniform(-6, 8), base[2] + rnd.uniform(-20, 20)))
            o = bpy.context.active_object
            o.name = "cloud"
            o.scale = (rnd.uniform(18, 34), rnd.uniform(10, 16), rnd.uniform(14, 24))
            o.data.materials.append(cloud)
            o.data.shade_smooth()
            for c in list(o.users_collection):
                c.objects.unlink(o)
            col.objects.link(o)
    return col


def setup_world_camera():
    sc = bpy.context.scene
    world = bpy.data.worlds.new("TidewaterSky")
    sc.world = world
    world.use_nodes = True
    nt = world.node_tree
    bg = nt.nodes["Background"]
    sky = nt.nodes.new("ShaderNodeTexSky")
    try:
        sky.sky_type = 'NISHITA'
        sky.sun_elevation = math.radians(48)
        sky.sun_rotation = math.radians(200)
        sky.altitude = 50
        sky.air_density = 1.4
        bg.inputs["Strength"].default_value = 0.16
    except Exception:
        pass
    nt.links.new(sky.outputs["Color"], bg.inputs["Color"])
    sun = bpy.data.lights.new("Sun", 'SUN')
    sun.energy = 3.2
    sun.angle = math.radians(2)
    so = bpy.data.objects.new("Sun", sun)
    so.rotation_euler = (math.radians(40), 0, math.radians(200))
    sc.collection.objects.link(so)

    def camera(name, lens, at, look):
        o = bpy.data.objects.new(name, bpy.data.cameras.new(name))
        o.data.lens = lens
        o.data.clip_end = 5000
        o.location = W(*at)
        o.rotation_euler = (W(*look) - o.location).to_track_quat('-Z', 'Y').to_euler()
        sc.collection.objects.link(o)
        return o

    cams = [camera("GameCam", 18, (6.5, 3.2, -16), (-4, 1.2, 20)),                 # the reference shot's view
            camera("OverviewCam", 24, (-38, 34, -52), (0, 0, -4)),
            camera("DetailCam", 22, (11.5, 3.0, -27.5), (19.5, 1.2, -38.5))]         # kiosk, vending, spawn deck
    sc.camera = cams[0]
    for eng in ('BLENDER_EEVEE_NEXT', 'BLENDER_EEVEE'):
        try:
            sc.render.engine = eng
            break
        except TypeError:
            continue
    sc.render.resolution_x, sc.render.resolution_y = 1600, 900
    sc.view_settings.view_transform = 'Standard'
    sc.view_settings.exposure = -0.35
    return cams


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    root = bpy.data.collections.new("Tidewater Plaza")
    bpy.context.scene.collection.children.link(root)
    level = LV.build_level(root)
    murals = CM.collection("Murals", root)
    n_murals = LV.build_murals(murals, os.path.join(CM.SOURCE_DIR, "murals.png"))
    pal, pal_mat, n_props = PR.build_props_and_decor(root)
    pier = PR.build_pier(root, pal, pal_mat)
    backdrop = PR.build_backdrop(root, pal, pal_mat)
    pal.finalize()
    build_preview_only(root)
    cams = setup_world_camera()
    print(f"built: {len(level.objects)} level objects, {n_murals} murals, {n_props} props, palette {len(pal.keys)} swatches")
    bpy.ops.wm.save_as_mainfile(filepath=OUT_BLEND)

    if "--no-export" not in ARGS:
        sets = {
            "Tidewater_Level": [level, murals],
            "Tidewater_Props": [bpy.data.collections["Props"], bpy.data.collections["Decor"], pier],
            "Tidewater_Backdrop": [backdrop],
        }
        report, manifest = EX.export_sets(sets, EXPORT_DIR)
        RB.write_setup_luau(manifest, os.path.join(EXPORT_DIR, "Tidewater_Setup.luau"))
        print("export:", report["files"])
        if report["uv_clamped"]:
            print("UVs clamped on:", report["uv_clamped"][:20])
        if report["errors"]:
            print("export errors:", report["errors"])
        rc = subprocess.call([bpy.app.binary_path, "-b", "--factory-startup", "-P", os.path.join(HERE, "validate_fbx.py"),
                              "--", EXPORT_DIR], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        print("import check:", "PASS" if rc == 0 else "FAIL", "→ export/IMPORT_CHECK.md")

    if "--render" in ARGS:
        sc = bpy.context.scene
        for cam, suffix in zip(cams, ("", "_overview", "_detail")):
            sc.camera = cam
            sc.render.filepath = os.path.join(HERE, f"tidewater_preview{suffix}.png")
            bpy.ops.render.render(write_still=True)
        sc.camera = cams[0]
        bpy.ops.wm.save_as_mainfile(filepath=OUT_BLEND)


main()
