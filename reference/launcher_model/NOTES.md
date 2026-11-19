# Cyan rocket launcher: built with the blender-game-model skill (2026-11-10)

References: `ref/sheet.png` (views) and `ref/hero.png`.

## Result
| | |
|---|---|
| Game mesh | `blender/launcher/launcher.blend`, object `Launcher`: one mesh, **10,316 triangles** (8,982 body + 1,334 in detail pieces), 5,345 vertices. Budget 14,000 |
| Symmetry | Exact |
| Fuse | 0 open edges and 0 edges joining three or more faces in the body |
| Edges | One flat chamfer per edge. about 35% of edges are hard |
| Texture | One material `Launcher`, one UV map, four 1024 × 1024 maps packed in. no overlaps |
| Export | `blender/launcher/export/`: `Launcher.fbx`, `Launcher_ColorMap.png`, `_MetalnessMap.png`, `_RoughnessMap.png`, `_NormalMap.png`, `manifest.json` |
| Downloads | `blender/launcher/download/`: `Launcher_no_texture.blend`, `Launcher_textured.blend`, `preview/` |
| Size | 3.29 studs long (the game's InkRPG is 3.3), 1.77 tall, 0.78 wide. Pivot on the palm of the rear grip, tube along −Z in the FBX |
| Attachments (studs from the palm) | Muzzle (0, 0.444, −2.134), SupportGrip (0, −0.093, −0.928), SightLine (0, 1.153, −0.331), Backblast (0, 0.444, 1.193) |
| Checks | `verify_model.py`: 18 passed, 0 warnings, 0 failed |

## Rebuild
```bash
cd blender/launcher
/Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup -P make_launcher.py
```

## Palette (sampled from the pictures)
Dark (80, 81, 104), mid panel (112, 116, 142), grey (200, 200, 208), cyan (150, 222, 226) fading to
(52, 165, 192) underneath, shadow (36, 37, 48).

## How the pictures were used
- Numbers are pixels of the sheet's "1. LEFT SIDE" view. Every view is in slight perspective and there is no
  earlier true sheet of this design, so proportions may be a few percent off.
- The sheet's "2. RIGHT SIDE" picture shows the shotgun, not this launcher. The right side mirrors the left.
- The top view is drawn narrower than the side view (the tube is 78 px tall from the side, about 56 wide from above).
  Round parts take their diameter from the side view, so the model is rounder and wider than the top view shows.
- Four claws sit at the corners of the mouth, which is the only arrangement that shows two claws from the side and
  two from above. **Corrected 2026-11-10:** the first build made them square-on boxes that overlapped the opening;
  the user saw it from the front ("the muzzle is clipping with the barrel"). They are now turned 45° onto the mouth's
  corner faces and start 1 px outside the bore, and the collar and bore are regular octagons (118 and 68 flat to
  flat). `renders/claws_turned_front_view.png` shows the result.
- The foregrip leans 6° as drawn. The pictures' soft rounded edges became crisp single chamfers.
- Two tiny bolts on the trigger guard were left out.

## Review and fixes, 2026-11-10
The user asked for a second look, then said "fix all". Pictures: `renders/review/review_marked.png` (reference
against the model before the fixes, numbered), `renders/review/before_after.png` (one close-up, before and after) and
`renders/review/after_marked.png` (the same sheet after the fixes).

| # | Finding | What was done |
|---|---|---|
| 1 | Texture bled black or a neighbour's colour into inside corners | Kit fix: bake cage 2.5 → 0.35 (ray 7 → 1.5). All three guns re-baked |
| 2 | Both sight lenses cyan; the reference has one cyan, one dark | Rear lens is now dark |
| 3 | Claws tapered to a 5 px tip | Chunky and blunt: 18 px thick, 20 wide, still turned 45° onto the corners |
| 4 | Smooth foregrip | Four ribs over a core, with the cyan strip sunk across them (rounded ends) |
| 5 | One ring behind the housing | Two bands: a wide one (d 78) and a smaller one (d 70) behind it |
| 6 | Shallow mouth (34 px, flat floor showing) | A grey liner tube now pokes out between the claws, as in the pictures, and the bore is 86 px deep |
| 7 | Rear sight: I reported "the hero shows an open ring" | **That was a misreading.** Enlarged, both pictures show a solid sight with a cyan face. The lens stays, moved to the front face so the cyan shows from the side as drawn |
| – | Dark ticks at the base of the ring bolts | Kit fix: detail pieces are now cut off at the body's surface |

Not changed: fine stair-stepping on small circles is the limit of a 1024 texture (the user's pick).
Two build problems met on the way, both now in the skill's pitfalls: a strip's rounded end straddling a rib's edge,
and a facet line of a 24-sided rib running through a corner of the strip's end (ribs are 32-sided now).

## What this build added to the skill
- `k.bored_loft`: a tube with a blind hole in one end, used for the mouth and the exhaust bell.
- `find_bad_edges.py`: names the source parts at each spot of junk a fuse leaves. The first build had 128 bad
  edges; it pointed at the tank's rear band, the rear tube and the rear sight lens, and the fixes took one pass.
- Three pitfalls: a chamfer whose inner edge lands exactly on a neighbouring part's surface, a strip at the very
  edge of its flat, and a lens too thin to seal its hoop.
- A fifth material kind is fine: the housing panel uses a lighter "Mid" colour.

## Not done
- Not imported into Roblox Studio.
