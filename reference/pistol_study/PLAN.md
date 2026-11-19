# Pistol study and build plan (2026-11-09)

Source: `~/Downloads/pistoldone.blend`, copied to `reference/pistol_study/source/` and studied there (the original
is untouched). Everything below was read from the file in Blender. Where something is my reading of the evidence
and not a recorded fact, it says so.

Pictures: `renders/views_solid_close.png` (shape), `renders/wire_side.png` and `renders/wire_3q.png` (triangles),
`renders/uv_layout.png` (texture layout). Raw numbers: `inspect.json`, `analysis.json`.

## 1. What the file contains

| | |
|---|---|
| Saved with | Blender 5.2. This Mac has Blender 4.5.3, which opens it with a "newer file" warning; the mesh reads fine |
| Objects | 1 mesh object, `pistoldone`. No cameras, lights, empties, curves or other objects |
| Size | 1.53 wide × 6.66 long × 4.25 tall (Blender metres). Muzzle points to −Y, up is +Z |
| Triangles | **7,040** (3,751 vertices). Every face is already a triangle and there are no modifiers, so this is the final count |
| Rig | **None.** No armature, bones, vertex groups, weights, shape keys, animation, constraints or parenting |
| Material | 1 material, 1 UV map, 4 texture maps (colour, metalness, roughness, normal) |
| Textures | **Missing.** The file points to `pistol/DefaultMaterial_*.png` next to the .blend; that folder is not on this Mac and the images are not packed into the file |

## 2. How it is built

### One mesh, 22 pieces
All 22 pieces live in the one mesh object:
- **Main shell, 5,620 triangles (80%).** Muzzle collar, barrel, receiver, trigger guard, grip, both tank clamps, the
  tank, the feed pipe and the rear dome are fused into a single continuous surface.
- **21 small detail pieces, 1,420 triangles (20%)**, 22 to 224 triangles each. These are the muzzle block, the
  trigger (2 pieces), the grip-foot button, the front sight block, the latches on top of both tank clamps, 4 round
  bolts and 4 side plates on the clamps, 2 pivot bolts by the trigger and 4 small plates at the rear.
- The detail pieces **have no back faces**. They sit on or poke into the shell with their hidden side left open,
  which saves triangles. The shell is also left open where a piece covers it.

### Where the 7,040 triangles go (approximate, by area)
| Area | Triangles | Share |
|---|---|---|
| Tank clamps (2), with latches and bolts | 1,388 | 20% |
| Receiver / body | 1,298 | 18% |
| Rear collar and rear dome | 782 | 11% |
| Tank end domes and rings | 764 | 11% |
| Front collar | 554 | 8% |
| Barrel and front block | 512 | 7% |
| Grip | 506 | 7% |
| Trigger guard and trigger | 386 | 5% |
| Tank cylinder (straight part) | 308 | 4% |
| Feed pipe elbow | 292 | 4% |
| Muzzle block | 250 | 4% |

Curved and chamfered areas get the triangles; long flat or straight stretches get very few.

### Triangle pattern
- The triangles are irregular: small and even on domes, the pipe elbow and chamfers, and long thin fans on flat
  faces and along the tank. Vertices join 5, 6 or 7 edges, not the 4 to 6 pattern of a hand-built quad model.
- About half of all vertices sit on exact cross-section rings along the barrel. Large round parts have about
  32 sides (the tank); small ones have 16 (bolts, the rear tip).
- **My reading:** this is a detailed model that was automatically reduced (decimated) to a game budget. The
  detailed source is not in the file. Only the reduced game mesh is.
- It is **perfectly mirrored left to right**: every vertex has an exact partner on the other side.

### Shading
- Every face is smooth-shaded. 3,032 of the 10,790 edges (28%) are marked sharp. The split is by angle: edges
  sharper than about 30° are hard, everything gentler is smooth.
- Custom normals are stored. They differ only slightly from what Blender computes itself (under 1° on half the
  corners), so they came along with the import rather than being hand-tuned.
- Chamfers and bevels are real geometry. There are no modifiers doing it.

### UVs and textures
- One UV map, everything inside the 0–1 square, **no overlaps**, 26 islands.
- The main shell is unwrapped as one very large island with a few slits, plus 4 small ones. Each detail piece has its
  own small island. This is an automatic unwrap: the islands are not straightened, and only 316 of the 3,032 hard
  edges are also UV seams.
- Texture detail is even across the whole model (within about ±20%), and 48% of the texture square is used.
- The left and right halves **do not share texture space**. Each side has its own, so the two sides can be painted
  differently, at the cost of half the detail.
- Material: Principled BSDF with four image textures. Colour goes to Base Color, Metalness to Metallic, Roughness to
  Roughness, and Normal through a Normal Map node. The node layout (frames named "Mapping" and "Textures") is what
  Blender's Node Wrangler "Principled Texture Setup" creates.
- The map names (`ColorMap`, `MetalnessMap`, `RoughnessMap`, `NormalMap`) are exactly Roblox's SurfaceAppearance slot
  names. **My reading:** it was textured in a painting tool and exported for Roblox. `DefaultMaterial` is the name
  such tools give a mesh that has no material.

### Placement
- The object still carries a 90° X rotation and a 2.339 scale that were never applied. That is what an imported FBX,
  OBJ or glTF looks like, so the mesh was brought into this file, not modelled in it.
- The origin is inside the receiver at (0, −0.21, 0.50), not at the grip.

### Shape language (what makes it look the way it does)
- Fat cylinders with dome ends: the tank on top and the rear cap.
- Thick clamps around every cylinder, each with a raised latch on top, side plates and round bolts.
- Shallow rectangular slots sunk into flat faces (receiver sides, collars, grip, muzzle).
- A feed pipe with a round elbow connecting the tank to the body.
- A chunky square muzzle block with chamfered corners and a slot in each face.
- Wide chamfers on every edge, an angular trigger guard, a raked grip with a flared foot. Nothing is thin.
- Proportions: height is 64% of length, width 23%. The tank is about 59% of the length and 17% of the length across.

## 3. What this model does not have
These are the things you may be missing, since you asked.
1. **Textures.** Without the four PNGs I cannot see its colours, any painted detail, what the normal map adds, or
   the texture size.
2. **An editable source.** Only the reduced triangle mesh is here, so changing its shape cleanly is hard.
3. **A rig or moving parts.** The trigger is a separate piece inside the mesh, but nothing is set up to move.
4. **Game set-up.** Transforms are not applied, the pivot is not at the grip, and there are no muzzle or hand
   attachment points.
5. **A game size.** At 1 Blender unit per stud it would be 6.7 studs long. Your InkPistol is 1.9 studs.
6. **Lower-detail versions (LODs)** and a collision shape. Roblox can generate both on import.
7. One unused leftover material called `Material`.

## 4. Recipe for new models built the same way
Each new model gets its own folder in `blender/<model>/` with a build script, as the blaster has, so it can be
rebuilt and changed.

1. **Design.** Work from a side / top / front sheet or a description. Use the shape language above.
2. **Detailed source.** Build from simple solids with real chamfers: 32-sided large cylinders, 16-sided small ones,
   domes, clamps, sunk slots, bolts. Model one half and mirror it. This source stays in the .blend and is never
   exported.
3. **Fuse.** Join the main body into one continuous shell. Keep small details as separate pieces with open backs.
4. **Reduce.** Decimate with left/right symmetry to the triangle budget, so curves keep their triangles and flats
   lose them. Triangulate. Target the same split as the pistol: about 80% shell, 20% details.
5. **Shade.** Smooth everything, mark edges over 30° sharp, store the normals.
6. **Unwrap.** One UV map inside 0–1, no overlaps, even texture detail, each side with its own space.
7. **Textures.** Bake from the detailed source onto the game mesh: `<Model>_ColorMap.png`, `_MetalnessMap.png`,
   `_RoughnessMap.png`, `_NormalMap.png`. Pack them into the .blend so they cannot go missing.
8. **Game set-up** (the pistol lacks this): apply transforms, put the pivot at the grip, point the muzzle to −Y,
   size it in studs, add Muzzle / Grip / SupportGrip points, export FBX plus the four PNGs and a manifest.
9. **Check.** Triangle count against the budget, exact symmetry, zero UV overlap, one material, and renders from
   side / top / front compared against the design.

### Recipe as built (after the first model, the SMG, 2026-11-09)
The tools are `blender/kit/gunkit.py` and `blender/kit/game_mesh.py`; a model is one `build_<model>.py` plus
`make_<model>.py`. What the first build changed in the steps above:
- **Step 2.** Every edge gets one flat chamfer, sized per edge (fine on slot and hole rims, never wider than the face
  can take). The user asked for crisp chamfered edges like the pistol, not rounded ones.
- **Step 4.** Reduction is lossless: faces in one plane are merged and re-triangulated, one half is processed and
  mirrored. The first attempt used "collapse" to hit a target count; it made surfaces wobbly and edges ragged, so it
  is now only an option. The triangle count is set by the source (cylinder sides, number of parts).
- **Step 6.** Texture pieces are made by the side of the gun they face, and are only turned in 90° steps so straight
  edges follow the pixel grid.
- **Step 7.** The colour map is painted in the pistol texture's style: flat colour, a lighter line on outside edges,
  soft corner shading, dark slot walls.

Details and the SMG's numbers: `reference/smg_model/NOTES.md`.

## 5. Decisions (★ = my pick)
**All seven ★ picks were accepted by the user on 2026-11-09.** They are the rules for every new model until changed.
- **D1. How the game mesh gets its triangles.** ★ The pistol's way: detailed source, then automatic reduction. The
  wireframe will look irregular like the pistol's. The alternative is tidy hand-style topology at the same count.
- **D2. Triangle budget.** ★ About 7,000 for a pistol-sized weapon. My proposal for larger ones is 9,000–11,000 for
  an SMG or rifle and up to 14,000 for a sniper or launcher. All are under Roblox's 20,000 per mesh.
- **D3. Textures.** ★ Four maps like the pistol, at 1024 × 1024. The alternative is flat colours like the blaster.
- **D4. Moving parts.** ★ One static mesh like the pistol, with the trigger and similar parts kept as separate
  pieces so they can be split off and animated later. The alternative is to rig them now.
- **D5. Blender version.** ★ Keep building in 4.5.3. Files saved here open in your 5.2. The alternative is to
  install 5.2 on this Mac.
- **D6. Game set-up.** ★ Add step 8 to every new model, even though the pistol does not have it.
- **D7. The cyan blaster.** It was built differently: 48 separate parts, 18,072 triangles, 4 flat colours.
  ★ Rebuild it this way once the recipe is proven on a new model.

## 6. What I need from you
- The pistol's `pistol` texture folder (or the .blend re-saved with File ▸ External Data ▸ Pack Resources), so the
  colour and material look can be matched.
- Which model to build first, with a reference picture or a description.
