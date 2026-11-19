# verify_fbx.py: re-imports every models/export/*.fbx into an empty scene and prints parts, triangles and size
# (to confirm the exports open, keep 1 unit = 1 stud and stay under 5k triangles). Run under the blender lock:
#   tools/lock.sh blender /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup -P models/scripts/verify_fbx.py
import bpy, glob, os, json
from mathutils import Vector
here = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
for p in sorted(glob.glob(os.path.join(here, "export", "*.fbx"))):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=p)
    objs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    dg = bpy.context.evaluated_depsgraph_get(); n = 0; lo = Vector((1e9,) * 3); hi = Vector((-1e9,) * 3)
    for o in objs:
        e = o.evaluated_get(dg); me = e.to_mesh(); me.calc_loop_triangles(); n += len(me.loop_triangles)
        for v in me.vertices:
            q = e.matrix_world @ v.co; lo = Vector(map(min, lo, q)); hi = Vector(map(max, hi, q))
        e.to_mesh_clear()
    sz = hi - lo; mats = max(len(o.material_slots) for o in objs)
    print("FBXCHECK", json.dumps({"file": os.path.basename(p), "parts": len(objs), "tris": n, "size": [round(sz.x, 1), round(sz.y, 1), round(sz.z, 1)], "max_mats_per_part": mats}))
