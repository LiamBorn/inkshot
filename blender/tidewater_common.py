"""Shared helpers for the Tidewater Blender build: coordinates, PNG output and Roblox-importable materials.

INKWAVE is Y-up in metres; Blender is Z-up. A point (x, y, z) maps to Blender (x, -z, y), a pure rotation.
Every material is a Principled BSDF whose inputs are fed straight from Image Texture nodes (Base Color, Roughness,
Metallic, Normal via a Normal Map node): the layout Roblox's 3D Importer reads into a SurfaceAppearance.
"""
import os
import bpy
import numpy as np
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
TEX_DIR = os.path.join(HERE, "textures")
SOURCE_DIR = os.path.join(HERE, "source")
STUDS_PER_M = 3.5                      # PLAN.md: Units.STUDS_PER_M


def W(x, y, z):
    """INKWAVE (Y-up) -> Blender (Z-up)."""
    return Vector((x, -z, y))


def hex_lin(h):
    h = h.lstrip('#')
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4 for v in c)


def lin_to_srgb(a):
    a = np.clip(a, 0, 1)
    return np.where(a <= 0.0031308, a * 12.92, 1.055 * np.power(a, 1 / 2.4) - 0.055)


def srgb_to_lin(a):
    a = np.asarray(a, np.float32)
    return np.where(a <= 0.04045, a / 12.92, ((a + 0.055) / 1.055) ** 2.4)


def collection(name, parent=None):
    col = bpy.data.collections.new(name)
    (parent or bpy.context.scene.collection).children.link(col)
    return col


def save_png(name, arr, non_color, alpha=None):
    """arr: HxW or HxWx3 floats 0..1 (already in the image's colour space), row 0 = TOP of the image."""
    arr = np.asarray(arr, np.float32)
    h, w = arr.shape[:2]
    rgba = np.ones((h, w, 4), np.float32)
    rgba[..., :3] = arr if arr.ndim == 3 else arr[..., None]
    if alpha is not None:
        rgba[..., 3] = alpha
    img = bpy.data.images.new(name, w, h, alpha=alpha is not None)
    img.pixels.foreach_set(np.ascontiguousarray(rgba[::-1]).ravel())      # Blender rows run bottom-up
    os.makedirs(TEX_DIR, exist_ok=True)
    img.filepath_raw = os.path.join(TEX_DIR, name + ".png")
    img.file_format = 'PNG'
    img.save()
    img.colorspace_settings.name = 'Non-Color' if non_color else 'sRGB'
    if alpha is not None:
        img.alpha_mode = 'STRAIGHT'
    return img


_mats = {}


def image_material(name, albedo, normal=None, rough=None, metal=None, alpha=None, rough_value=0.6, metal_value=0.0,
                   display_color=(0.8, 0.8, 0.8, 1.0)):
    """Principled material fed by image textures (albedo HxWx3 sRGB, normal HxWx3, rough/metal HxW), cached by name.
    alpha (HxW) is written into the albedo PNG and linked to BSDF Alpha (Roblox: SurfaceAppearance.AlphaMode)."""
    if name in _mats:
        return _mats[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED')
    uv = nt.nodes.new("ShaderNodeTexCoord")

    def tex(kind, arr, non_color, a=None):
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = save_png(f"{name}_{kind}", arr, non_color, a)
        t.interpolation = 'Linear'
        nt.links.new(uv.outputs["UV"], t.inputs["Vector"])
        return t

    ta = tex("albedo", albedo, False, alpha)
    nt.links.new(ta.outputs["Color"], bsdf.inputs["Base Color"])
    if alpha is not None:
        nt.links.new(ta.outputs["Alpha"], bsdf.inputs["Alpha"])
        if hasattr(m, "surface_render_method"):
            m.surface_render_method = 'DITHERED'
    if rough is not None:
        nt.links.new(tex("rough", rough, True).outputs["Color"], bsdf.inputs["Roughness"])
    else:
        bsdf.inputs["Roughness"].default_value = rough_value
    if metal is not None:
        nt.links.new(tex("metal", metal, True).outputs["Color"], bsdf.inputs["Metallic"])
    else:
        bsdf.inputs["Metallic"].default_value = metal_value
    if normal is not None:
        nm = nt.nodes.new("ShaderNodeNormalMap")
        nt.links.new(tex("normal", normal, True).outputs["Color"], nm.inputs["Color"])
        nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    m.diffuse_color = display_color
    _mats[name] = m
    return m


def flat_material(name, color_lin, rough=0.6, metal=0.0, emit=0.0):
    """Preview-only material (sea, sky props) — never exported."""
    if name in _mats:
        return _mats[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
    b.inputs["Base Color"].default_value = (*color_lin, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if emit:
        b.inputs["Emission Color"].default_value = (*color_lin, 1)
        b.inputs["Emission Strength"].default_value = emit
    m.diffuse_color = (*color_lin, 1)
    _mats[name] = m
    return m


def mesh_object(name, verts, faces, uvs=None, mats=None, face_mats=None, loop_normals=None, col=None, location=(0, 0, 0),
                rotation_z=0.0):
    """Build a mesh object. verts: Blender-space tuples; faces: index tuples; uvs: per-loop list aligned with faces;
    mats: material list; face_mats: material index per face; loop_normals: per-loop normals (custom split)."""
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in verts], [], [tuple(f) for f in faces])
    if uvs is not None:
        uvl = me.uv_layers.new(name="UVMap")
        uvl.data.foreach_set("uv", np.asarray(uvs, np.float32).ravel())
    for m in mats or []:
        me.materials.append(m)
    if face_mats is not None:
        me.polygons.foreach_set("material_index", np.asarray(face_mats, np.int32))
    me.validate(clean_customdata=False)
    if loop_normals is not None and len(loop_normals) == len(me.loops):
        me.normals_split_custom_set(loop_normals)
    me.update()
    o = bpy.data.objects.new(name, me)
    o.location = location
    o.rotation_euler = (0, 0, rotation_z)
    if col is not None:
        col.objects.link(o)
    return o
