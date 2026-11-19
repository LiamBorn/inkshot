# Cyan SMG: built the pistol's way (2026-11-09)

References: `ref/sheet.png` (four views), `ref/hero.png`, and `ref/pistol_texture.png`. The last one is the pistol's
colour texture; its UV layout fits `pistoldone.blend` exactly, so it shows the paint style to copy.

## Result
| | |
|---|---|
| Game mesh | `blender/smg/smg.blend`, object `SMG`: one mesh, **8,069 triangles** (7,371 body + 698 in 9 detail pieces), 4,108 vertices |
| Symmetry | Exact: every vertex has a partner on the other side |
| Rig | None, like the pistol. The trigger and 8 bolts are separate pieces inside the mesh |
| Edges | Every edge has a flat chamfer. 4,349 of 12,176 edges are hard (over 30°); round surfaces shade smooth |
| Material | One material `SMG`, one UV map `UVMap`, four 1024 × 1024 maps packed into the .blend |
| Export | `blender/smg/export/`: `SMG.fbx`, `SMG_ColorMap.png`, `SMG_MetalnessMap.png`, `SMG_RoughnessMap.png`, `SMG_NormalMap.png`, `manifest.json` |
| Size | 2.6 studs long, 1.48 tall, 0.39 wide (the game's AK is 2.7, the pistol 1.9). Pivot on the palm, barrel along −Z in the FBX |
| Attachments (studs from the palm) | Muzzle (0, 0.419, −1.728), SupportGrip (0, 0.223, −1.107), SightLine (0, 0.771, −1.413) |

Pictures in `renders/`: `textured_views.png`, `clean_matcap.png`, `wire_side.png`, `closeup.png`,
`texture_and_uv.png`, `compare.png` (reference sheet next to the model).

## Rebuild
```bash
cd blender/smg
/Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup -P make_smg.py
```
This takes about a minute and rewrites `smg.blend` and `export/`. Shape and colours are in `build_smg.py`; the
palette is the four `k.material(...)` lines. The shared tools are `blender/kit/gunkit.py` (source parts) and
`blender/kit/game_mesh.py` (fuse, reduce, unwrap, bake, export).

## How it is textured (the pistol texture's style)
- Flat colours sampled from the SMG pictures: dark slate (70, 76, 96), light grey (200, 202, 212), cyan (150, 222,
  238) fading to deeper blue (40, 150, 215) on downward-facing surfaces.
- A lighter line along every outside edge, soft darkening in corners, and slot walls in near-black so each cyan strip
  has a dark outline. All of it is baked into `ColorMap`.
- Colour is extended past each texture piece, as in the pistol's texture.
- `MetalnessMap` is plain black (nothing is metal) and `RoughnessMap` holds three flat values (0.6 dark, 0.5 grey,
  0.35 cyan). `NormalMap` is close to flat, because every chamfer is real geometry.

## The clean-edge pass (asked for after the first build)
The first build had rounded 3-step edges and used a "collapse" reduction, which left surfaces slightly wobbly and
slot rims ragged. Changes:
1. **Chamfers.** One flat chamfer per edge, sized per edge: full width on outlines, a fine 1.2 px chamfer round the
   mouth of each slot, hole and vent, none in the corners inside them, and never wider than the face can take.
   Over-wide chamfers were also what broke the fuse (304 bad edges; now 5).
2. **Hard edges.** Edges over 30° are marked hard directly. Stale shading data from the source parts is dropped.
3. **Lossless reduction.** Faces lying in one plane are merged and re-triangulated; nothing moves, so flat faces stay
   flat. The triangle count now comes from the source, not from a target ratio.
4. **Exact mirroring.** One half is processed and mirrored, body and details alike.
5. **Texture pieces square to the pixel grid.** Pieces are projected by the side they face and only turned in
   90° steps. Pieces at odd angles had made colour boundaries stair-stepped.

## Differences to know about
- The reference sheet shows the feed pipe swinging to one side and a knob on one side of the rear sight. The model
  keeps both sides identical, so the pipe runs down the middle and there is no knob.
- 8,069 triangles is under the 9,000–11,000 SMG budget in PLAN.md D2.
- The texture is laid out as 350 pieces using 39% of the square. The pistol has 26 pieces using 48%.
- The magazine leans 22.6°, so its pieces sit diagonally in the texture and its edges still show slight stepping at
  1024. Baking at 2048 would smooth that.
- 5 edges in the body still join three or more faces (rear sight and magazine strip). They are not visible.
- Not yet in Roblox Studio. The 2.6 stud length is my choice and is one number in `build_smg.py`.

## Re-bake, 2026-11-10
Rebuilt with the kit fixes found in the launcher review: a tight bake cage (no more black or neighbour-coloured
texels beside inside corners), bolts cut off at the body's surface, zero-size triangles removed. The handguard's
upper strip moved 1 px (236.5 → 237.5) off a facet line. Now **8,426 triangles** (7,427 body + details), exact
symmetry, 18 of 18 checks. 6 tiny edges in the handguard still join more than two faces (down from 12; invisible).
The figures in the table above are from the first build on 2026-11-09.
