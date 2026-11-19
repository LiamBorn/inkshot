# Converts the Tidewater FBX exports (blender/export) to GLB for the three.js preview engine, in studs (Y up).
#   tools/lock.sh blender /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup --python preview/engine/tools/fbx2glb.py -- <export dir> <out dir>
import bpy, sys, os, json, mathutils
argv = sys.argv[sys.argv.index("--") + 1:]
src, out = argv[0], argv[1]
os.makedirs(out, exist_ok=True)
report = {}
for name in ["Tidewater_Level", "Tidewater_Backdrop", "Tidewater_Props"]:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=os.path.join(src, name + ".fbx"))
    objs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    lo = mathutils.Vector((1e9, 1e9, 1e9)); hi = -lo
    tris = 0
    for o in objs:
        for c in o.bound_box:
            w = o.matrix_world @ mathutils.Vector(c)
            lo = mathutils.Vector(map(min, lo, w)); hi = mathutils.Vector(map(max, hi, w))
        tris += sum(len(p.vertices) - 2 for p in o.data.polygons)
    report[name] = {"meshes": len(objs), "tris": tris, "lo": list(lo), "hi": list(hi)}
    print("BOUNDS", name, len(objs), tris, list(lo), list(hi), flush=True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(out, name + ".glb"), export_format="GLB", export_yup=True,
                              export_apply=True, export_image_format="JPEG", export_jpeg_quality=85)
json.dump(report, open(os.path.join(out, "bounds.json"), "w"), indent=1)
print("DONE", flush=True)
