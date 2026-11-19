# Cyan minigun (2026-11-10)

Built with the `blender-game-model` skill from `ref/sheet.png` (four views) and `ref/hero.png`.

## Result

| | |
|---|---|
| Triangles | 13,454 (12,754 body + 800 in 10 detail pieces: bolts). Budget 14,000 |
| Structure | One mesh object, exactly mirrored left to right, no rig, 6,823 vertices |
| Edges | 7,555 of 20,313 hard; every edge over 30° is hard; one flat chamfer per edge |
| Size | 3.61 studs long, 1.43 tall, 1.10 wide (3.5 studs per metre) |
| Texture | One material, one UV map, 640 pieces using 43% of the square, four **2048** maps (colour, metalness, roughness, normal) packed in the .blend. A matching 1024 set is in `export/roblox_1024/` |
| Pivot | Palm of the rear handle. Attachment points: Grip, Muzzle, SupportGrip (carry handle), SightLine |
| Checks | 18 of 18 passed; the body has 0 open edges and 0 edges joining 3 or more faces |
| Source | 103 parts in `blender/minigun/build_minigun.py` |

Files: `blender/minigun/minigun.blend`, `export/` (Minigun.fbx, four PNGs, manifest.json),
`download/Minigun_no_texture.blend`, `download/Minigun_textured.blend`, `download/preview/`.

Rebuild (about 3 minutes at 2048), then redo the downloads and pictures:

```bash
cd blender/minigun && /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup -P make_minigun.py
```

## Palette (sampled from the sheet and the hero picture)

| Name | RGB | Kind |
|---|---|---|
| Dark | 74, 76, 100 | flat, roughness 0.6 |
| Grey | 202, 202, 212 | flat, roughness 0.5 |
| Cyan | 156, 222, 226, fading to 56, 168, 198 underneath | glow, roughness 0.35 |
| Shadow | 36, 37, 50 | slot walls and the bore |

## How the pictures were read

Every view on the sheet is in perspective and there is no true side / top / front sheet of this gun.

- Lengths and heights are pixels of the largest view, "4. BOTTOM UP". Despite the label it shows the left side from
  about 10° ABOVE: the strip along the middle of the side canister and the yoke's two bolts both sit 12 to 13 px
  lower in the picture than they can be on the gun. That shift (distance out from the middle × sin 10°) was taken
  off every measurement on the near side.
- Widths come from "3. TOP DOWN" (× 1.21), the barrel layout from "1. FRONT TO BACK" (× 0.756).
- The carry handle is 96 px tall in the front view and 127 px in both side views. The side views were used (the
  handle is far behind the front disc, so the front view draws it small).

## What the self-review changed before delivery

The first build passed all 18 checks. Comparing it with the pictures part by part, enlarged, found:

| Finding | What was done |
|---|---|
| Mid band had six square windows, none facing the side | Four capsule windows a quarter turn apart: one each side, one on top, one underneath |
| Yoke was a plain grey disc | Dark ring in front, grey drum, a flat strap down each side with two bolts and a cyan strip, running into the handle's leg and the foot. From the front the frame now has flat sides sloping in to the foot |
| Carry handle 13 px too short, 14 px too narrow, all dark | Top 125 px above the axis, legs 64 px out, grey cap over the top bar with the cyan light on it |
| Second disc had four small lugs | One bolted strap down each side; bolts 30 px above and below the middle |
| Pipe socket 25 px too far forward; one tall block on top | Socket at x 484–510 where the pipe drops; a low block with a cyan light either side of it |
| A block under the tank's front band | A curved dark arm from the band down to the receiver |
| Grey tab above the receiver's strip had a dark band across it | The tab ended on a drum facet facing exactly 45°; it now runs 34° to 54° |
| Tank's window edges were saw-toothed | New kit option `align_islands=True`: 14 texture pieces of tilted parts are turned square to the pixel grid |

The fixes broke the fuse twice (capsule windows on the tank's bands; the saddle under the rear band) and
`find_bad_edges.py` caught both. The causes are in the skill's `references/pitfalls.md`.

## Differences from the pictures

1. **Two canisters, one each side.** The top view shows two, the front view one, and "2. BACK TO FRONT" a different
   upright cylinder on the right. The model must mirror exactly, so it has a matching pair.
2. **Two low blocks with lights beside the pipe socket.** The sheet shows one, on one side.
3. **The yoke's foot is solid.** The sheet's is an open frame with a thin cyan line inside.
4. **The tank's arm is shorter and steeper** (it lands at 45°; a long shallow landing leaves slivers). The tank's
   band windows have cut corners instead of rounded ends, and the bands have no small dark ears.
5. **The receiver's cyan strip sits 9 px lower and its grey tab higher** than in the sheet, so there is a gap
   between them that the sheet does not have. Both positions are set by the drum's facet lines.
6. **One bolt on the block under the handle.** The sheet shows two round studs; the second is where the cable ends.
7. **Canisters end in a flat cap**; the sheet's taper to a cone.
8. **The carry handle's lights are raised plates**, and its top has no dark inset round the light.
9. **Crisp single chamfers and flat faces** where the pictures have soft rounded edges (the standing pick).
10. **The texture is 2048, not the usual 1024** (the user's pick, 2026-11-10, see below).
11. **Small dark marks on the rim of each capsule window's rounded ends**, visible only very close up. The rim's
    fine chamfer takes the dark wall colour on some of the arc's pieces and the body colour on others. It is in
    the kit, so the other three guns very likely have it too (not checked); fixing it means re-baking all four.
12. **The normal map is nearly flat**: the shape is all in the mesh.
13. **3.6 studs long is Claude's pick.** The game's size list has no minigun (sniper 3.4, RPG 3.3).

## The 2048 bake (2026-11-10)

The first delivery used 1024 maps: about 0.75 texture pixels per reference pixel, because this gun has far more
surface than the others. The user chose "Bake at 2048". Same mesh, same 18 of 18 checks; about 1.8 texture
pixels per reference pixel, and the pieces fill 43% of the square instead of 31% (the gap between pieces is a
fixed 5 texture pixels, so it costs half as much). `renders/review/tank_1024_vs_2048.png` shows the difference.

- **The piece layout depends on the texture size.** Maps baked at 1024 do not fit the 2048 mesh's UVs. The 1024
  set in `export/roblox_1024/` is the 2048 set shrunk, so it does fit `export/Minigun.fbx`.
- **Whether Roblox keeps 2048 is not settled.** Roblox's own texture page says in one place that it supports up to
  4096 × 4096 and in another "up to 1024×1024 pixel spaces for texture maps", and does not say what happens to a
  larger upload. Check the size Studio reports after importing; if it is 1024, use the `roblox_1024` set (same
  result, but shrunk with a better filter).

## Not done

- Not in Roblox Studio.
- No moving parts: the barrel cluster is fused to the body. To spin it in game it would have to be exported as its
  own mesh.
