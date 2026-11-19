# Cyan drum grenade launcher (2026-11-10)

Built with the `blender-game-model` skill. The user first sent `ref/hero.png` and `ref/sheet.png` ("Now do this
one using the skill"), then, while a first version was being finished, said to pause and "recreate the entire
model" from screenshots of the design turning in a 3D viewer (Tripo), with a textured and a non-textured version.

## Result

| | |
|---|---|
| Triangles | 9,582 (8,242 body + 1,342 in 16 bolts). Budget 14,000 |
| Structure | One mesh object, exactly mirrored left to right, no rig, 5,009 vertices |
| Edges | 5,642 of 14,571 hard; every edge over 30° is hard; one flat chamfer per edge |
| Size | 2.85 studs long, 1.58 tall, 0.99 wide (3.5 studs per metre) |
| Texture | One material, one UV map, 552 pieces using 36% of the square, four 1024 maps packed in the .blend |
| Pivot | Palm of the pistol grip. Attachment points: Grip, Muzzle, SupportGrip (foregrip), SightLine (post) |
| Checks | 18 of 18 passed; the body has 0 open edges and 0 edges joining 3 or more faces |
| Source | 86 parts in `blender/grenade_launcher/build_grenade_launcher.py` |

Files: `blender/grenade_launcher/grenade_launcher.blend`, `export/` (GrenadeLauncher.fbx, four PNGs, manifest.json),
`download/GrenadeLauncher_no_texture.blend`, `download/GrenadeLauncher_textured.blend`, `download/preview/`.

Rebuild (about 45 s), then redo the downloads and pictures:

```bash
cd blender/grenade_launcher && /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup -P make_grenade_launcher.py
```

## Which pictures decide what

The hero picture and the 3D screenshots show the same design. The sheet's side views show a different one.

| | Hero + 3D screenshots (followed) | Sheet's side view (not followed) |
|---|---|---|
| Canisters | One group, three rows showing on each side | Two groups with a ring between, four rows showing |
| Length against the 146 px front ring | 502 px (476 before the remake) | 640 px |
| Foregrip | Ribbed, under the barrel | None |
| Behind the big ring | The receiver | A second group, a third ring, then the receiver |

Only three of the screenshots were on disk (`ref/tripo/shot_1218.png`, `shot_1219.png`, `shot_1220.png`, copied
from the Desktop); the five pasted into the chat could only be looked at. Numbers come from `shot_1218.png`, which
is turned about 12° from a true side view with a level camera: 2.15 of its pixels per model pixel up and down, 2.10
along the gun, and anything on the near side sits 0.45 × (its distance out from the middle) further back in the
picture. The first, two-group build is kept in `earlier_two_group_version/`.

## The remake (same day, "Remake the Model using the skill (See Images)")

The user sent the same hero picture and a second sheet (`ref/sheet2.png`). What the sheet holds:

| Slot | What it really shows | Used? |
|---|---|---|
| 1. FRONT TO BACK | Front view with six open chambers round the bore and no toothed crown | No: the hero has the crown |
| 2. BACK TO FRONT | Rear three-quarter view with a solid stock, a cheek pad and a round pistol grip | No: the hero has a skeleton stock and a flat raked grip |
| 3. TOP DOWN | A SIDE view stood on end (`ref/sheet2_side.png` is it turned level) | Yes, for details |
| 4. BOTTOM UP | A view from below with a barrel several times too long | No |

The side view shows the hero's design drawn about 1.7 times longer for its height: the grip leans 38° there and 29°
on the hero, which is exactly what a sideways stretch does. So the hero's proportions were kept and the model was
changed only where the hero AND the sheet's side view both differed from the first rebuild:

| Change | Was | Now |
|---|---|---|
| Stock length (rear ring to butt against muzzle to front ring: 1.6 in the hero, 1.5 in the sheet, 1.25 in the 3D screenshots) | butt ends at x = 558 | 584 (26 px longer; the gun is 2.85 studs, was 2.7, same scale) |
| Collar height | 112 px | 124 |
| Butt height, with a longer strip and a lower strut | 93 px | 111 |
| Pistol grip | 42 px thick, to 98 below the axis | 46 thick, to 106 below, cap 56 |
| Foregrip | core 30, ribs 35, cap 44 | core 34, ribs 40, cap 50 |
| Trigger opening | 28 px | 30 px, 4 px further forward, wider trigger |

`renders/review/hero_vs_model.png` puts the hero beside the model; `renders/review/sheet2_final.png` puts the
sheet's side view (squeezed to the hero's proportions) above the model's.

## Palette

The family's four colours (the same as the minigun): Dark 74, 76, 100 · Grey 202, 202, 212 · Cyan 156, 222, 226
fading to 56, 168, 198 underneath · Shadow 36, 37, 50.

## Differences from the screenshots

1. **Colours are the family's, not the viewer's.** The 3D viewer shows a brighter, more saturated cyan and a nearly
   black body; the model uses the pale cyan and blue-grey of the hero picture and the other guns. One line each in
   the build script to change.
2. **Crisp single chamfers and flat faces** where the screenshots have soft rounded edges (the standing pick).
3. **The muzzle has six teeth** (four corners, top middle, bottom middle). The screenshots' crown is more irregular.
4. **The tank lies level**; in the screenshots its back end sits a few pixels lower.
5. **The foregrip stands straight**; in the screenshots it leans about 6° forward at the bottom.
6. **The top rail is one plain bar** with the post and the pipe's socket on it; the screenshots' rail has a step.
7. **The trigger is a flat cyan blade**, not a crescent.
8. **The painted light line along edges is narrower on this gun** (`edge_px` 3.2, the kit's default is 5), because
   at 5 it covered two thirds of each thin muzzle tooth.
9. **The normal map is nearly flat**: the shape is all in the mesh.
10. **2.85 studs long is Claude's pick** (between the AK and the RPG). The game's size list has no grenade launcher.

## Kit changes made for this gun

- `game_mesh.make(tidy_rims=True)`: every piece of a slot's fine rim chamfer takes the body's colour. Without it
  the rounded ends of capsule windows carry small dark marks. Off by default, so the four earlier guns were not
  rebuilt and still have the marks.
- `style={"edge_px": 3.2}` was already possible; used here for the first time.

## Not done

- Not in Roblox Studio.
- The drum does not turn: the canisters are fused to the body.
- The four earlier guns were not re-baked with `tidy_rims`.
