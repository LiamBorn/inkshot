# Cyan pump shotgun: built with the blender-game-model skill (2026-11-09)

References: `ref/sheet.png` (four views) and `ref/hero.png`. This was the first trial of the skill
`~/.claude/skills/blender-game-model`, and it is the same gun as the earlier "cyan blaster"
(`blender/blaster/`, 48 parts, 18,072 triangles, flat colours), now built the pistol's way.

## Result
| | |
|---|---|
| Game mesh | `blender/shotgun/shotgun.blend`, object `Shotgun`: one mesh, **8,256 triangles** (7,940 body + 316 in 5 detail pieces), 4,161 vertices. Budget 10,000 |
| Symmetry | Exact |
| Fuse | 0 open edges and 0 edges joining three or more faces in the body |
| Edges | One flat chamfer per edge. 4,312 of 12,422 edges are hard (35%) |
| Texture | One material `Shotgun`, one UV map, four 1024 × 1024 maps packed in. 282 pieces, 37% of the square, no overlaps |
| Export | `blender/shotgun/export/`: `Shotgun.fbx`, `Shotgun_ColorMap.png`, `_MetalnessMap.png`, `_RoughnessMap.png`, `_NormalMap.png`, `manifest.json` |
| Downloads | `blender/shotgun/download/`: `Shotgun_no_texture.blend`, `Shotgun_textured.blend`, `preview/` |
| Size | 2.5 studs long (the game's InkShotgun), 0.85 tall, 0.35 wide. Pivot on the palm, barrel along −Z in the FBX |
| Checks | `verify_model.py`: 18 passed, 0 warnings, 0 failed |

## Rebuild
```bash
cd blender/shotgun
/Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup -P make_shotgun.py
```

## Palette (sampled from the new pictures)
Dark (80, 82, 104), grey (200, 200, 210), cyan (160, 224, 233) fading to (40, 148, 190) underneath,
shadow (38, 39, 52).

## How the pictures were used
- Every view in the new sheet is drawn in perspective, so none could be measured directly. The same gun had been
  given earlier as a true side / top / front sheet (`reference/blaster_model/gun_ref.png`), so the build script's
  numbers are pixels of that sheet. The new pictures decided the colours and were checked for design changes
  (none found on the left side).
- The new sheet's right side shows an ejection port and a lever that the left side does not have. The model keeps
  both sides identical, so they are left out.
- The pictures show soft rounded edges. The model has crisp single chamfers, as the user asked for on the SMG.

## What the trial changed in the skill
- Chamfer rims, slot floors and the texture's shading distances were fixed pixel sizes tuned on the SMG's 500 px
  reference. This gun's reference is 1,193 px long, so they would have come out less than half as large. They are
  now multiples of `k.u`, 1/500 of the gun's length.
- New kit part `k.box_loft` for a box-section tube that tapers (the stock) with every side still a flat face.
- A row of separate ridges with a strip across them looked busy in the gaps; a solid core under the ridges fixes it.

## Not done
- Not imported into Roblox Studio.
- `blender/blaster/` (the first, older-style build of this gun) is still there and unchanged.

## Re-bake, 2026-11-10
Rebuilt with the kit fixes found in the launcher review: a tight bake cage (no more black or neighbour-coloured
texels beside inside corners) and bolts cut off at the body's surface. Shape unchanged. Now **8,406 triangles**
(7,940 body + 466 in details), 0 bad edges, exact symmetry, 18 of 18 checks.
