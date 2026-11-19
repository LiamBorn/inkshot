# Figma InkShot "DeathScreen" (1025:583) → WIP `StarterGui.UI.Drafts.SplattedScreen_InkShotImport` (2026-10-17)

## The request

> Import a Figma group into Roblox Studio as an editable draft ScreenGui, following the user's import skill exactly.
> … group `DeathScreen` (1025:583) at (2281, 5581), 1920×1080 … Only the killer card is imported … Build it as
> `StarterGui.UI.Drafts.SplattedScreen_InkShotImport` with `--board` …

(relayed by the DeathScreen InkShot planning session, see `../deathscreen_inkshot/PLAN.md`; the user's screenshot is
`figma_user_screenshot.webp`).

"DeathScreen" is a GROUP on the **InkShot** page (863:146), 1920×1080 at (2281, 5581). An older group with the same
name (1006:189, at −194, 4557) is a copy of today's card: not imported. No page-level overlays sit on the group.
Left out (params `skip`): the mock `Background` screenshot (1025:584), the slime border `Group 383` (1025:585; the
game keeps its live border) and the wrapper `Group 494` (1025:718), whose `Well` (1025:702) is rebuilt inside the
card (params `move`) as `AvatarWell`.

## Built

`Drafts.SplattedScreen_InkShotImport` (ScreenGui, Enabled = false, DeviceSafeInsets, IgnoreGuiInset, attribute
`Figma = "1025:583 DeathScreen"`). 28 planned parts: 11 Frames, 1 ImageButton, 9 ImageLabels, 7 TextLabels (plus
Screen and Board). **Every GuiObject is anchored 0.5, 0.5** (builder: 0 exceptions). No live screen was touched.

```
SplattedScreen_InkShotImport            ScreenGui
  Scaler                                LocalScript (outlines / shadows / text past 100 px per screen size)
  Screen                                Frame
    Board                               Frame, centred 16:9 (UIAspectRatioConstraint 1.778, FitWithinMaxSize)
      SplatCard                         Frame 821 x 411, bottom right of the board (Figma 1035, 578)
        Splat                           ImageLabel  the magenta jelly splat (texture + black outline)
        SplatOutline                    ImageLabel  its light inner rim
        LeftGloss / BottomGloss / TopGloss   ImageLabels, white pictures tinted by ImageColor3 (rotated -80.8 / 62 / 143.5)
        Droplet                         ImageLabel  the small magenta drop left of the splat
        SplattedBy                      Frame, Rotation -5
          Pill                          Frame: dark UIGradient, UICorner 26, 2.57 px UIStroke
            Outline                     Frame: faint white 1.28 px UIStroke (UICorner)
            Label                       TextLabel "SPLATTED BY" (black 4 px stroke)
        KillerGun                       ImageLabel  the killer's gun render (Figma's 512 px source image)
        KillerName                      Frame, Rotation -6, 300 px wide: Shadow + Text TextLabels "LIAMBORN"
        WeaponLine                      TextLabel, Rotation -6, 300 px wide "Splatted by Ink Blaster" (grey 218)
        KillerHealth                    Frame 150 x 12
          Track                         Frame: black, UICorner, 1.5 px black UIStroke
          Fill                          ImageLabel  the lime bar (gradient + light rim), 98 px of 150 in the design
        SpawnButton                     ImageButton 289 x 133 (the Figma group: face + the countdown above it)
          Face                          Frame: lime UIGradient (3 keys), UICorner 19
          Label                         Frame: Shadow + Text TextLabels "SPAWN", 236 px wide (fits "SPAWNING...")
          Seconds                       TextLabel "5", 68 px wide (fits "10"), top right corner of the face
        AvatarWell                      Frame 150 x 150: round (UICorner), dark UIGradient, 3 px UIStroke, ClipsDescendants
          Avatar                        Frame 56 x 56, empty (Figma placeholder)
          Glyph                         ImageLabel  the person icon, pre-clipped to the circle
```

### Editing / recolouring
- **Texts:** `KillerName` and `SpawnButton.Label` are Frames: set `Shadow.Text` and `Text.Text`. The others are
  single labels (`SplattedBy.Pill.Label`, `WeaponLine`, `SpawnButton.Seconds`). All are TextScaled: a longer name
  shrinks to fit its box instead of overflowing.
- **SPAWN button:** recolour `Face.UIGradient.Color` (e.g. grey while waiting). It is native, so it recolours cleanly.
- **Glosses:** white pictures; `ImageColor3` tints them.
- **Splat:** a coloured picture (magenta texture). Team-ink tinting would need the white Tint + Shine split the live
  template uses.
- **Killer gun:** set `KillerGun.Image`.
- **Health:** `KillerHealth.Fill` is a picture (its rim is an OVERLAY-blend stroke, which Roblox can't draw natively).
  Shrinking its width by health squashes the picture (rounded ends included): a binder can set
  `ScaleType = Slice` with a SliceCenter, or swap in a native Frame + UIGradient + UICorner.
- **Avatar:** put a headshot in `AvatarWell` (it clips round): `Glyph.Image`, or an image on `Avatar`.

## Pictures (9 uploads; nothing merged)

| Key | Part | Size | Asset |
|---|---|---|---|
| R1 | SplatCard.Splat | 954×550 | `rbxassetid://107603084145741` |
| R2 | SplatCard.SplatOutline | 942×540 | `rbxassetid://109788806922210` |
| R3 | SplatCard.LeftGloss (white, tint 255,255,255) | 34×176 | `rbxassetid://72296300842582` |
| R4 | SplatCard.BottomGloss (white, tint 250,255,255) | 88×72 | `rbxassetid://140093167883786` |
| R5 | SplatCard.TopGloss (white, tint 250,255,255) | 76×44 | `rbxassetid://93874082144597` |
| R6 | SplatCard.Droplet | 58×60 | `rbxassetid://97235386803808` |
| R7 | SplatCard.KillerGun (raw `6449d453`, FILL) | 512×512 | `rbxassetid://133949615351011` |
| R8 | KillerHealth.Fill | 202×28 | `rbxassetid://86919508576508` |
| R9 | AvatarWell.Glyph (clipped round) | 204×204 | `rbxassetid://127439168977956` |

`assets.json` / `uploads.json` / `pieces.json` hold the same map.

**Same art as the older import:** R1–R6 have the same sizes as `../deathscreen_export/layers/R1–R6.png` (today's
card, Group 486:474) and match them pixel for pixel apart from render noise: the splat R1 differs by 0.33/255 on
average (max 4/255), the others by ≤ 5/255 (premultiplied). So the splat looks identical to the live one.

## Plan fixes (`fix_plan.py`, plan_raw.lua → plan_fixed.lua)
- `KillerName` 264.8 → 300 px and `WeaponLine` 276.4 → 300 px, both centred on their own centre, Rotation −6 kept.
- `SpawnButton.Label` 208.9 → 236 px, centred. `SpawnButton.Seconds` 33.7 → 68 px, centred on its centre (its right
  edge now passes the SpawnButton box by ~20 px; nothing clips it).
- `KillerHealth.Fill`: the planner tagged it `blend="OVERLAY"` because its 1.5 px white 40 % INSIDE stroke paint is an
  OVERLAY blend. That rim blends over the node's own opaque fill, so Figma's export already draws it (lighter rim in
  `sheet.png`); baking it again over the black Track would have turned the bar black, so the tag was dropped.
- `params.json` was used as written (no changes). `SpawnButton` was already an ImageButton (name ends in "Button").

## Scaling
- Everything is in Scale inside the aspect-locked 16:9 **Board** (`--board`), so the card keeps its place and shape on
  phones, tablets, consoles, PC and ultrawides; DeviceSafeInsets keep it out of notches.
- The `Scaler` keeps UIStroke thickness proportional to the screen and lets one-line labels (`FitLine`) pass
  Roblox's 100 px text cap (BigText UIScale). `post_build.lua` removed the 7 FitLine labels' UITextSizeConstraints.
- Small on phones: WeaponLine is a 29 px line at 1080p, about 10 px on a 667×375 phone (proportional, as in every
  import).

## Pipeline (skill `figma-roblox-ui-import`)
1. Tree dump + `figma_group.png` (get_screenshot 1920) + `figma_group_export.png` (download_assets, 1×).
2. `planner_tree.js` (tree preview, 24 parts) → `planner_run.js` (sheet mode, `--from 1 --to 60 --store`): TEMP page
   1036:146, sheet 1036:147 (1640×292), stored plan 1036:162 (2247 chars, hash 688570387); `plan_raw.lua` checked
   with `plan_hash.py`: MATCH. `rects.txt` from the same call.
3. `sheet.png` (download_assets of the sheet at 2×, 3280×584); `raw/` = the group's 6 source images named by SHA-1.
4. `fix_plan.py` → `plan_fixed.lua` (5 lines changed).
5. `prepare.py` → `final/R1–R9.png` (Glyph clipped to the round well; KillerGun from `raw/6449d453.png`), `plan.lua`,
   `pieces.json`.
6. Served from 127.0.0.1:8853; `upload_image` in 2 batches (5 + 4) → `uploads.json`.
7. `gen_build.py SplattedScreen_InkShotImport "1025:583 DeathScreen" --board` → `build.lua` **22,254 bytes, checksum
   3875008730**, run in Studio (Edit) through HttpService + loadstring after the length / checksum check:
   `built: Frame=11, ImageButton=1, ImageLabel=9, TextLabel=7 | anchors not 0.5,0.5: 0`, no MISSING ASSETS.
8. `make_checks.py` → `post_build.lua`, `probe.lua`, `inner.lua`, `preview.lua`.
9. Figma: view switched back to InkShot, TEMP page 1036:146 deleted; the group's bounds re-read afterwards
   (2281, 5581, 1920×1080, card 1035, 578, 821×411) and its 5 texts: unchanged.

## Checks

| Check | Result |
|---|---|
| `post_build.lua` | 7 UITextSizeConstraints removed |
| `probe.lua`, 11 sizes (iPhone SE 667×375 … 4K) | SplatCard on screen at every size, no overlaps (none in the design either), max section error vs Figma at 1080p **0.00 px**; 5 labels, none squeezed |
| `inner.lua` (24 parts, 28 boxes) | worst **0.42 px** (`KillerName.Shadow`: its 4 px drop-shadow offset turns with the −6° name frame, as in Figma; Roblox reports the rotated centre while the check expects an unrotated offset); every other box ≤ 0.05 px; nothing missing; every ImageLabel has an image |
| Visual (`preview.lua` + screen_capture) | **not taken**: Studio's viewport was not drawing (0 RenderStepped frames over ~8 min, images never loaded, two `screen_capture` calls timed out); see below |

### Visual check still owed
The preview copy was created once and destroyed again (nothing left in StarterGui). With Studio in front and drawing:
run `preview.lua` (no server needed: it only clones the draft; its PreloadAsync waits for the 9 new images), then
`screen_capture`, then `game.StarterGui.SplattedScreen_InkShotImportPreview:Destroy()` straight away, and
`python3 make_compare.py <capture.png> .` (in this folder) → `studio_preview.jpg`,
`compare.jpg` (Figma above, the Board area below), `compare_card.jpg` (card close-up).

## Not done / notes
- **Not wired / not live.** The live death screen (`StarterGui.UI.SplattedScreen`, binder `SplattedScreen`) is
  untouched; making this live follows `../deathscreen_inkshot/PLAN.md` §11 (dispatcher, V2 binder for the InkShot
  layout) with the `roblox-ui-go-live` skill.
- `Avatar` is an empty placeholder frame from Figma (56×56, upper left inside the well): no job yet.
- `SplattedBy` is 309×102 (the un-rotated box of the tilted pill); harmless, it has no visuals of its own.
