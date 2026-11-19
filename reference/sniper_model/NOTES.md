# Cyan sniper rifle (2026-11-10)

Built with the `blender-game-model` skill from `ref/hero.png` ("Now build me this model use the skill").

## Result

| | |
|---|---|
| Triangles | 8,254 (7,456 body + 798 in 10 bolts and knobs). Budget 14,000 |
| Structure | One mesh object, exactly mirrored left to right, no rig, 4,214 vertices |
| Edges | 4,372 of 12,416 hard; every edge over 30° is hard; one flat chamfer per edge |
| Size | 3.40 studs long, 1.17 tall, 0.39 wide (3.5 studs per metre) |
| Texture | One material, one UV map, 422 pieces using 37% of the square, four 1024 maps packed in the .blend |
| Pivot | Palm of the pistol grip. Attachment points: Grip, Muzzle, SupportGrip (under the forend), SightLine (the scope's eyepiece) |
| Checks | 18 of 18 passed; the body has 0 open edges and 0 edges joining 3 or more faces |
| Source | 69 parts in `blender/sniper/build_sniper.py` (the numbers above are after the review's "fix all") |

Files: `blender/sniper/sniper.blend`, `export/` (Sniper.fbx, four PNGs, manifest.json),
`download/Sniper_no_texture.blend`, `download/Sniper_textured.blend`, `download/preview/`.

Rebuild (about 50 s), then redo the downloads and pictures:

```bash
cd blender/sniper && /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup -P make_sniper.py
```

## The pictures

**Superseded.** This section and "Differences from the hero picture" describe the first build, made from the hero
alone. See "Review" and "Fix all" at the end for what the model is now.

Two pictures came with the request. `ref/hero.png` is the sniper. `ref/sheet_sent_with_it.png` is, byte for byte,
the grenade launcher's second sheet, so it was not used. The sniper therefore has ONE picture: the left side,
almost square on (the bore runs level; the camera is about 10° round toward the back).

- Lengths and heights are the hero's pixels, muzzle brake at x = 60 to butt pad at 540, bore at y = 597.
- Nothing shows the gun's width, its right side, its top or its underside. Widths were chosen to suit the heights
  and the right side mirrors the left.

## Palette

The family's four colours (the hero's sampled values agree): Dark 74, 76, 100 · Grey 202, 202, 212 ·
Cyan 156, 222, 226 fading to 56, 168, 198 underneath · Shadow 36, 37, 50.

## Differences from the hero picture

1. **Everything not visible in it is a guess**: widths (the stock is 26 px wide, the butt pad 34, the forend 28),
   the right side, the top and the underside.
2. **The cyan pipe beside the bolt housing is on both sides**, because the model must mirror. The picture shows
   the left one.
3. **The picture's perspective is built in.** The stock end is nearer the camera than the muzzle, so it is drawn a
   little larger, and the model was measured as if the picture were flat. The stock may be slightly big and the
   muzzle slightly small.
4. **The scope lies level.** In the picture its front end sits about 5 px higher than its back.
5. **Simpler shapes**: the grey bracket behind the receiver is one kite-shaped plate (the picture's has two
   facets); the stock's thumbhole is square-cornered (the picture's is rounded); the chassis window has no small
   dark marks or grey frame line; the trigger guard is a plain thin strip.
6. **The bore is shallow** (the brake's slots pass right through it, 3 px behind the bore's floor).
7. **Crisp single chamfers and flat faces** where the picture has soft rounded edges (the standing pick).
8. **The painted light line along edges is narrower** (`edge_px` 3.5, the kit's default is 5) because the barrel,
   trigger guard and scope tube are thin.
9. **The normal map is nearly flat**: the shape is all in the mesh.

## Not done

- Not in Roblox Studio.
- No moving parts: bolt, trigger and magazine are fused to the body.

## Review (2026-11-10, "Review the entire model that you just made. The model looks a bit off")

The user sent the hero again with the sniper's own sheet (`ref/sheet.png`). Its "4. BOTTOM UP" slot is a true left
side view; `ref/sheet_side_in_model_px.png` is that view in the build script's pixels (model px = 60 + (sheet x -
88) x 0.7442 along the gun, 597 + (sheet y - 821) x 0.7442 down). Nothing in the project was changed by the review.

**Cause of most findings (tested).** The model was measured from the hero as if it were a flat side view. It is
not ("almost square on", above, was wrong): its camera sits above and behind, so heights drift lower toward the
butt. Along the gun the two pictures agree within 1%; in height the hero is 0 px off at the muzzle, about 10 at the
receiver, 16 at the bracket and 30 at the butt. Test: a scratch copy with the rear half re-measured from the side
view lines up with it (`renders/review/review_scratch_test.png`).

Marked picture: `renders/review/review_findings_marked.png` (marks file beside it).

### Should change
1. **Stock, cheek pad and butt sit about 30 px too low.** The butt pad should run from 19 px above the bore to 68
   below (it runs from 10 below to 103 below); the comb's top should be 8 above the bore (13 below); the cheek pad
   26 px higher.
2. **Pistol grip, grey strut, trigger guard and magazine hang 12 to 30 px too low.** The strut should be nearly
   level and 21 px thick (it slopes 19 degrees and is 18 thick).
3. **The dark body with the cyan window is too tall** (39 px, should be 27) and its window is 12 px too low.
4. **The receiver is about a quarter too thin**: cyan tube 33 px (should be about 44), grey ring 38 (52), bolt
   housing 28 (46). Because of that the scope floats on tall thin mounts instead of sitting on the housing.
5. **Scope**: 6 px too low, 12 px too long at the back, rings and turret 3 to 6 px too far back, the cyan front
   band too wide (26 px, should be 16), and the bell is a straight cone where the picture's stays fat and then
   tapers.
6. **Grey bracket behind the receiver**: 16 px too low and a plain flat kite. It should be a hexagonal plate with
   a pointed tongue running forward along the top of the body.
7. **Forend plate 8 px too low; barrel 20 px thick, should be 24.** The plate's top should lap the lower third of
   the barrel. Last turn's change that let the barrel "float free" came from the same misreading and made it worse.
8. **Muzzle brake**: a box with two slots. The pictures show a round brake with chamfered ends, one square port a
   side and a round bore.

### Smaller differences
9. The comb has a grey slanted cap on its front end, and the thumbhole's top rear corner is rounded.
10. Two stepped dark blocks behind the bolt housing (the model has one block and a step in the wrong place).
11. Front sight: from the front it is a hollow hoop on a cyan stem; the model's is solid on a dark block.
12. Scope glass: the front view shows a blue-grey lens inside a cyan ring; the model has a dark recess.
13. Two small dark dashes near the bottom of the cyan butt plate; small dark marks in the rear half of the body's
    window.
14. The butt pad looks wider from behind (about 40 px against 34).

### Your call
15. **Pistol grip style.** The hero (and the sheet's third view) show a plain dark grip with one bolt. The sheet's
    side view and rear view show a cyan strip and a grey end cap. Default on "fix all": the hero's plain grip with
    its bolt, at the side view's height and rake.

### Limits, not mistakes
- Parts on one side only (a dark knob and a big turret drum on the right, the angled handle in the front view)
  cannot be built on one side: the model mirrors exactly. The cyan pipe on both sides is now confirmed by the rear
  view.
- The sheet's views disagree with each other in places. The side view decides sizes; the hero decides the design.
- Crisp chamfers and flat faces (the standing pick).

### What is fine
Overall length; muzzle flange, cyan band and sleeve; the front sight's place; the scope bell's place and diameter;
positions along the gun; the colours; 18 of 18 checks; 0 open edges and 0 edges joining 3 or more faces.

No other model is affected: the other five were measured from true side views, or from perspective views with the
camera worked out first. The kit is not involved.

## Fix all (2026-11-10, the user's "Yes, fix all")

Everything was re-measured from the sheet's side view and the build script was rewritten. 8,206 triangles, 0 open
edges, 0 edges joining 3 or more faces, 18 of 18 checks. Pictures: `renders/review/review_after_fix_all.png`
(each fix marked), `renders/review/hero_vs_model.png`, `renders/review/fix_overlay.png` (the model see-through over
the side view).

| # | Finding | What was done |
|---|---|---|
| 1 | Stock, cheek pad, butt 30 px too low | Raised: butt pad from 20 px above the bore to 69 below, comb top 8 above, cheek pad domed, 26 px higher |
| 2 | Grip, strut, guard, magazine too low | All raised 12 to 30 px; strut nearly level and 21 px thick |
| 3 | Body too tall, window too low | Body 26 px tall with pointed ends; window 12 px higher |
| 4 | Receiver a quarter too thin | Cyan tube 46 px, grey ring 54, bolt housing 46, lying in a dark cradle rail |
| 5 | Scope low, long, straight cone | 6 px higher and level, 12 px shorter, rings and turret moved forward, front band 16 px, bell stays fat then tapers, low base on the housing |
| 6 | Bracket a flat kite, too low | Six-sided plate 16 px higher, with a pointed tongue running forward |
| 7 | Forend plate too low, barrel thin | Plate top 6 px below the bore, lapping the barrel; barrel 24 px |
| 8 | Boxy brake, two slots | Round brake with chamfered ends, round bore, one square port right through |
| 9 | Comb cap, thumbhole corner | Grey slanted cap on the comb's front; the corner is rounded |
| 10 | Blocks behind the housing | Two stepped blocks |
| 11 | Front sight | A hoop, hollow from the front, cyan lens at the back, on a dark mount with a cyan stem |
| 12 | Scope glass | Blue-grey lens inside a cyan ring at the front (a fifth colour, "Glass"); blue-grey lens in the eyepiece |
| 13 | Dashes and window marks | Two dark dashes sunk into the cyan butt plate; five small dark marks in the window's back half |
| 14 | Butt pad width | 40 px (was 34); cyan plate 34, stock 28 |
| 15 | Grip style (your call) | The hero's plain dark grip with one bolt, at the side view's height and rake, as said in the review |

Changed beyond the list:
- A dark cradle rail under the receiver (50 px wide) and the bracket's tongue (54 px wide) are my reading of the
  dark band and the grey wedge in the side view. No view shows how wide they are; they are the widest things on
  the gun.
- The bracket and the comb cap are 3 px proud of what they sit on. At 1 px proud the bracket's join came out
  saw-toothed in the texture (its chamfer dipped below the body's surface).
- The pivot moved with the grip (palm at 431, 657 in the script's pixels).

Still different from the pictures:
- The brake's face has no four small notches; its port has no recessed frame.
- The window's marks are five plain squares, not the picture's glyphs.
- One-sided parts (the right side's dark knob and turret drum, the front view's angled handle) are not built.
- The side view's grip has a cyan strip and a grey cap; the model has the hero's plain grip (finding 15).
- Where the grey strut enters the grip, the colour edge steps slightly in the texture (an oblique edge at 1024).
- Crisp single chamfers and flat faces, as on the other guns.

Not done: not in Roblox Studio; no moving parts.

## Gap closed (2026-11-10, "Please connect the spacing")

The user sent a screenshot of the model in Blender with the gap between the grey bracket and the stock in view.
The sheet's side view has that gap; the hero shows the grey running through. A grey web (`BracketWeb`, 30 px wide,
each end buried 4 px or more inside a plate) now joins the bracket to the comb's cap, so the stock is no longer
held to the receiver by its strut alone. 8,254 triangles, 0 bad edges, 18 of 18 checks. Picture:
`renders/review/join_connected.png`. A small V-shaped notch is left above the web and the thumbhole's front corner
below it.

