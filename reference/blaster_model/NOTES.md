# Cyan blaster: Blender model from the reference sheet (2026-11-06)

`gun_ref.png` is the user's sheet (side / top / front). The model is in `blender/blaster/`, and the whole model is
rebuilt by a script, so the geometry is never hand-edited.

| File | What it does |
|---|---|
| `blender/blaster/build_blaster.py` | Builds the 48 parts in scene **Blaster** (collection `Blaster`), with materials, bevels and attachment empties |
| `blender/blaster/render_views.py` | Orthographic SIDE / TOP / FRONT cameras that map pixel for pixel onto `gun_ref.png`, plus a 3/4 HERO shot |
| `blender/blaster/compare_views.py` | Writes `renders/sheet.png` (model laid out like the reference), `compare.png` (reference over model) and `overlay.png` (model outline drawn on the reference) |
| `blender/blaster/export_blaster.py` | Saves `blaster.blend` and writes `export/Blaster.fbx` and `export/manifest.json` |
| `blender/blaster/send_to_blender.py` | Runs any of these inside the open Blender, through the MCP for Blender add-on on port 9876 |

Rebuild everything (with Blender open):
```bash
cd blender/blaster
python3 send_to_blender.py build_blaster.py
python3 send_to_blender.py render_views.py
python3 compare_views.py
python3 send_to_blender.py export_blaster.py
```

## Matching the reference
- **Colours** are the median of the mid-lit faces in the reference, in sRGB: dark slate `#444258`, light grey
  `#c8c6d2`, cyan glow `#00d6f0`, recess/bore `#1e1d24`.
- **Surface look:** the reference has no texture maps. It is clean painted plastic, so each material is a flat colour
  with the reference's roughness (dark 0.55, grey 0.42, glow 0.45 with a slight emission). In Roblox that becomes
  SmoothPlastic MeshParts in those colours. Neon is an option for the glow parts.
- **Curved edges:** every hard edge gets an angle-limited Bevel (3 segments, 2.5–11 px). A Weighted Normal modifier
  keeps the flat faces flat. Round parts have 16 sides, and the barrel, muzzle and pump are rounded octagons, as in the
  reference.
- **Muzzle:** an octagonal brake 100 px across, with an octagonal bore 54 px across and 62 px deep (dark inside). It
  has a wedge vent on each side, cut into the bore, with the tall end toward the tip.
- **Details that were added** beyond the four requested: the barrel rail, the front sight (cyan dot) on its post, the
  feed pipe and its elbow, the tank (front cap, glow body, ring, grey band, rear cap) on its mount, the rear-sight dial
  with glow dots on both ends, the receiver deck, both side plates and four bolts, the glow strips in dark recesses on
  both sides, the 5-segment pump with front and rear collars, the magazine tube, the trigger and guard, the grip, the
  tapered stock, the cyan butt band and the butt plate.

The three reference views do not agree with each other exactly; it is a concept sheet. **SIDE** sets every length and
height. **TOP** sets the widths: the pump is wide (160), the stock narrows and then flares, and the side plates stick
out. **FRONT** is drawn about 1.1x larger and was only used for the cross-section shapes.

## Game setup
- **Size:** 3.0 studs long, matching the game's guns (AK 2.7, sniper 3.4). The scale is 3.5 studs/m, the same as the
  Tidewater pipeline.
- **FBX:** `export/Blaster.fbx` holds 4 meshes, one colour each. Triangles: Dark 9,158, Grey 4,148, Glow 2,844,
  Shadow 1,922 (all under Roblox's 20k). The barrel points along −Z and the pivot is the palm. Import it with File ▸
  Import 3D, using the default settings (Scale Unit = Studs). A headless re-import confirmed it: 3.0 units long, one
  material per mesh, custom normals kept.
- **Attachments**, in studs from the palm, Roblox axes (listed in `export/manifest.json`):
  - `Muzzle` at (0, 0.284, −2.354)
  - `SupportGrip` at (0, −0.028, −1.413)
  - `SightLine` at (0, 0.546, −2.027)

  The game's WeaponModels need a `Grip` part at the palm with `Grip.Muzzle`. If the mesh sits yawed inside the model,
  its barrel tip also has to be added to `ShotVfxConfig.MuzzleShot.Tips` (see `reference/muzzle_vfx`).
- **Not done yet:** importing it into Studio and setting it up as a WeaponModel.

## Gotchas found while building
- No mesh may share a name with an attachment empty. A mesh called "Muzzle" took the empty's rotation and swung out of
  view. The muzzle mesh is called `MuzzleBrake` and the grip mesh is called `PistolGrip`.
- Always wrap `collection.all_objects` in `list(...)` before adding or removing data while you loop over it. Without
  that, Blender 4.5 crashes (`Collection_all_objects_next`).
