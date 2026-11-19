# Figma InkShot "DeathScreenFinal" (1025:583) → WIP `StarterGui.UI.Drafts.DeathScreenFinalScreen_Import` (2026-10-21)

## The request

The user (Liam), 2026-10-21, point 1 of building the DeathScreenFinal plan: **"Import from figma into Roblox Studio"**
(and point 2: everything under the WIP place owned by the group NightKillerYT X LiamBorn).

The lead session relayed it as: import Splatoon UI › InkShot › `DeathScreenFinal` (1025:583) with the
`figma-roblox-ui-import` skill as `StarterGui.UI.Drafts.DeathScreenFinalScreen_Import` (Enabled = false).
- Leave out the mock `Background`.
- Sections: the slime `Border` with its drips as pictures, and the card. Both button groups (named "Spawn") become
  `SpawnBtn` / `LobbyBtn`.
- Reuse earlier uploads where the art is the same, and check every picture loads in the group-owned place.
- Then extra **E1**: a Figma "DeathScreenFinal · Build" copy with PLAN §4 C1-C7, leaving the original untouched.

Contract: `../deathscreen_final/build/CONTRACT.md`. Plan: `../deathscreen_final/PLAN.md` §2 / §4.

## The node

`DeathScreenFinal` is a GROUP on the InkShot page (863:146), 1920 × 1080 at (2281, 5581). It is the 2026-10-17
"DeathScreen" group, renamed and redrawn. No page-level overlays sit on it.

Layers (`figma_group.png` = Figma's render):
- `Background` (1025:584): mock screenshot, **left out**.
- `Group 383` › `Slime Border` (1025:586): the border, built from the live pictures (below).
- `Group 361` (1025:687): the card. Inside it, `Group 520` › `Group 499` (wrappers) hold the splat, 3 glosses and
  the droplet, plus `Ability` (the SPLATTED BY pill), `Render` (the gun placeholder) and two "Score" texts.
- Two `Spawn` groups: 1025:733 (SPAWN + [SPACE] + 5) and 1198:812 (LOBBY + [M]).

The card's wrappers were skipped and their parts moved up, in Figma's draw order (params `skip` + `move`), so every
part sits straight in `SplatCard`, as the binder looks them up.

## Built

`Drafts.DeathScreenFinalScreen_Import` (ScreenGui, **Enabled = false**, ScreenInsets **None** like the live death
screen, IgnoreGuiInset). Attributes: `DesignWidth` 1920, `DesignHeight` 1080, `Figma` "1025:583 DeathScreenFinal",
`FigmaNode`, `Note`.

The build has 59 planned parts: 11 Frames, 2 ImageButtons, 41 ImageLabels and 11 TextLabels (plus Screen and Board).
**Every GuiObject has AnchorPoint 0.5, 0.5** (checked after the build and after post-build: 0 exceptions). No live
screen or script was touched.

```
DeathScreenFinalScreen_Import            ScreenGui (Enabled=false, ScreenInsets None)
  Scaler                                 LocalScript (outline / shadow thickness per screen; text past 100 px)
  Screen
    Border                               Frame, full screen, ZIndex 0 (the live death screen's border)
      Drips                              Frame, behind the tiles: Drip01..Drip09 (tint, ImageColor3 = the design
                                         magenta 224,0,208) + Drip01Shine..Drip09Shine (white highlights)
      TileR0C0 .. TileR2C2 (8)           ImageLabels, 3 x 3 grid without the centre, each 1/3 x 1/3 of the screen
                                         + a 1 px bleed (no seams); tint picture painted 224,0,208, child `Shine` white
    Board                                Frame, centred 16:9 (UIAspectRatioConstraint 1.778 FitWithinMaxSize), ZIndex 5
      SplatCard                          Frame 582.4 x 356.2, centre (960.2, 834.1): x 669-1251, y 656-1012
        Splat                            ImageLabel  the magenta jelly splat (gradient, swirl + noise textures, 3 px outline)
        SplatOutline                     ImageLabel  its white 50 % inner rim
        LeftGloss / BottomGloss / TopGloss  ImageLabels, white pictures tinted by ImageColor3 (rotated -80.8 / 62 / 143.5)
        Droplet                          ImageLabel  the splat's droplet
        SplattedBy                       Frame, Rotation -5
          Pill                           Frame: dark UIGradient (#0B0816 -> #191430), capsule UICorner, 2.57 px #0A0712 UIStroke
            Outline                      Frame: 1.28 px white 10 % UIStroke (capsule)
            Label                        TextLabel "SPLATTED BY" (4 px black UIStroke), FredokaOne 40.4
        KillerGun                        ImageLabel 254.3 x 256.4, the Figma "Render" placeholder (the lime water gun)
        KillerName                       Frame, Rotation -6, 273.6 x 57.8: Shadow (#0A0712, +4 px) + Text "LIAMBORN" (5 px #0A0712 stroke)
        WeaponLine                       TextLabel, Rotation -6, 285.6 x 28.9 "Splatted by Ink Blaster" (#DADADA)
        SpawnBtn                         ImageButton 289 x 133 (the Figma group: face + the "5" above it)
          Face                           Frame 275 x 100: lime UIGradient (3 keys), UICorner 0.19
          Label                          Frame: Shadow (+2 px #0A0712) + Text "SPAWN" (3.6 px #0A0712 stroke), 236 x 46.2
          Key                            TextLabel "[SPACE]", 236 x 23.1, white, no stroke
          Seconds                        TextLabel "5", 68 x 63.5, 5 px black stroke, on the face's top-right corner
        LobbyBtn                         ImageButton 275 x 100 (= its face)
          Face                           Frame 275 x 100: grey UIGradient (3 keys), UICorner 0.19
          Label                          Frame: Shadow + Text "LOBBY", 236 x 46.2
          Key                            TextLabel "[M]", 236 x 23.1
```

### The buttons (exact, design px of the 1920 × 1080 frame, centres)

| Part | SPAWN (1025:733) | LOBBY (1198:812) |
|---|---|---|
| ImageButton | `SpawnBtn` (813.5, 945.7), 289 × 133 (face + "5") | `LobbyBtn` (1112.5, 962.2), 275 × 100 |
| `Face` | (806.5, 962.2), 275 × 100, UICorner 0.19 (19 px) | (1112.5, 962.2), 275 × 100, UICorner 0.19 |
| Face gradient (Rotation 90, transparency 0) | 0 #E1FF98, 0.5 #AFFF00, 1 #72CC00 | 0 #FFFFFF, 0.5 #969696, 1 #555555 |
| `Label` box | face + (0.1, −9.2), 236 × 46.2 | face + (0.1, −9.2), 236 × 46.2 |
| `Key` box | face + (1.0, +27.0), 236 × 23.1 | face + (0.5, +27.0), 236 × 23.1 |
| `Seconds` | (944, 912.7) = face + (137.5, −49.5), 68 × 63.5 | none |

**Drop shadow:** Figma has none on the faces or their groups (effects `[]`, hidden ones included; render bounds
exactly 275 × 100), so the import has no UIShadow. The only drop is the word's hard 0 / +2 px #0A0712 `Shadow`.
The plan's videos (`ds.js` `flatButton`) draw a 0 / +5 px #0A0712 45 % drop that the frame doesn't have; lead
decided "no drop" for the template.

**Text:** FredokaOne, TextScaled; TextSize = box height = 1.155 × Figma Fredoka Bold px (40 → 46.2, 20 → 23.1,
55 → 63.5).
- Word stroke: 3.6 px #0A0712.
- Key line: white, no stroke.
- Measured Figma ink centres: SPAWN 7.7 px above the face centre, [SPACE] 28 px below.

### Editing / recolouring
- **Texts:** set `Shadow.Text` and `Text.Text` together in `KillerName` and the two `Label` frames. The others are
  single labels. All are TextScaled, so a longer word shrinks to its box instead of overflowing.
- **Buttons:** recolour `Face.UIGradient.Color`. They are native, so they recolour cleanly; e.g. the dark-lime
  waiting face = each key × 0.42.
- **Border:** set every tint picture's `ImageColor3` (tiles + `DripNN`) to an ink colour. `Shine` / `DripNNShine`
  stay white (`NoTint`).
  - Each tile keeps the exact magenta art as attribute `PinkImage`.
  - The drips carry the live `Grow` / `Start` / `StretchFrom` / `StretchTo` / `DH` / `PixelSize` attributes.
- **Glosses:** white pictures; `ImageColor3` tints them.
- **Splat / droplet:** coloured pictures, as Figma draws them. The game's template keeps the live white-art
  Splat + Shine so the killer's ink paints them (lead's call).
- **Killer gun:** set `KillerGun.Image`.

## Pictures (6 new uploads; 35 reused)

| Key | Part | Size | Asset | |
|---|---|---|---|---|
| R1 | SplatCard.Splat | 846 × 490 | `rbxassetid://128433292113281` | new |
| R2 | SplatCard.SplatOutline | 834 × 478 | `rbxassetid://111120488355905` | new |
| R3 | SplatCard.LeftGloss (white) | 30 × 156 | `rbxassetid://94475352695258` | new |
| R4 | SplatCard.BottomGloss (white) | 78 × 64 | `rbxassetid://106836914056126` | new |
| R5 | SplatCard.TopGloss (white) | 68 × 38 | `rbxassetid://104947668176371` | new |
| R6 | SplatCard.Droplet | 54 × 52 | `rbxassetid://90567735433876` | new |
| R7 | SplatCard.KillerGun (raw `6449d453`) | 512 × 512 | `rbxassetid://133949615351011` | reused: byte-identical to the 2026-10-17 R7 |
| R8-R25 | Border.Drips.Drip01-09 + Shine | | live ids (`reuse.json`) | reused: live Border.Drips (2026-10-09) |
| R26-R41 | Border.TileR*C* + Shine | | live ids (`reuse.json`) | reused: live Border tiles (2026-10-06 tint split, top row with the drips cut) |

**Why R1-R6 are new.** The card's art is 0.884× the 2026-10-17 art, but not a plain rescale: the splat's 3 px
outline did not scale and the droplet was reshaped. Against the 10-17 pictures, resampled and content-aligned, the
splat differs by 1.16/255 on average (2.1 % of pixels > 16/255) and the droplet by 5.3/255 (18.8 %), so they are new
art.

**Why the border is reused.** `border_1_5x.png` (Figma at 1.5×) equals the 2026-10-06 border export: mean 0.09/255,
max 14/255 on a few anti-aliased edge pixels.
- The live border is that art split into white tint + white Shine pictures, painted 224,0,208. Against Figma, that
  composite is within 0.5-1.5/255 on average per tile (about 4/255 inside the slime, where the light swirls come out
  a little less bright).
- It was chosen over the exact coloured tiles because:
  - the drips stay separate pictures;
  - everything recolours to any ink;
  - it is the live structure.
- The exact coloured tiles are kept on each tile as `PinkImage`.

**Loading in this place.** All 41 ids return `AssetFetchStatus.Success` from `ContentProvider:PreloadAsync` in WIP
(placeId 116196356143708, group NightKillerYT X LiamBorn).
- Preload **ImageLabel instances**: PreloadAsync on bare `rbxassetid://` strings returned Failure for every image,
  even ids the live screen shows.
- `uploads.json` / `assets.json` / `pieces.json` / `reuse.json` hold the map.

## Scaling
- `--board`: the card sits on the centred 16:9 Board, so it keeps its place and shape on phones, tablets, consoles,
  PC and ultrawides.
- The `Border` is moved to `Screen` after the build (`post_border.lua`). It stretches to the whole screen, under
  notches too (ScreenInsets None), like the live death screen's.
- The `Scaler` keeps strokes proportional and lets one-line labels pass Roblox's 100 px text cap.
  `post_build.lua` removed the 11 FitLine labels' UITextSizeConstraints.
- Small on phones: the key lines are 23 px at 1080p, about 8 px on a 667 × 375 phone (proportional, as in every
  import).

## Plan fixes (`fix_plan.py`, plan_raw.lua → plan_fixed.lua)
- `SpawnBtn.Label` and `LobbyBtn.Label` 208.9 → 236 px (fit "SPAWNING..." / "LEAVING..."), centred.
- `SpawnBtn.Key` and `LobbyBtn.Key` 81.4 / 35.8 → 236 px, centred: other keys and LOBBY's "IN COMBAT" fit, short
  ones keep their size.
- `SpawnBtn.Seconds` 33.7 → 68 px (fits "10"), centred.
- `KillerName` (273.6) and `WeaponLine` (285.6) as planned: Figma's fixed 254.3 / 265.7 boxes in FredokaOne units.
  The game template uses the plan's 254 / 266 (lead).

## Pipeline (skill `figma-roblox-ui-import`)
1. **Look.** Tree dump of 1025:583 (124 layers, no overlays) and `figma_group.png` (get_screenshot 1920). The faces'
   effects were checked separately (none).
2. **Plan.** `params.json` → `planner_run.js` (sheet mode, `--from 1 --to 60 --store`; tree preview skipped because
   the layer dump already covered it).
   - TEMP page 1233:2, sheet 1233:3 (1268 × 259), stored plan 1233:14 (2229 chars, hash 4202642308).
   - `plan_raw.lua` checked with `plan_hash.py`: **MATCH**. `rects.txt` from the same call.
3. **Export.**
   - `sheet.png`: download_assets of the sheet at 2×, 2536 × 518.
   - `raw/`: the 4 source images named by SHA-1 (37fce527 swirl, 97556ed2 noise, a59a3468, 6449d453 gun).
   - `card_export_1x.png` and `border_1_5x.png` (the Slime Border frame at 1.5×; it came back over Figma's 30,30,30
     canvas grey, so the diff composites the old export over the same grey).
4. **Fix the plan.** `fix_plan.py` → `plan_fixed.lua` (5 lines changed).
5. **Prepare.** `prepare.py` → `final/R1-R7.png`, `plan.lua`, `pieces.json` (7 pictures, nothing merged, no blend
   layers).
6. **Upload.** Served from 127.0.0.1:8872; `upload_image` R1-R6 in one batch → `uploads.json`.
7. **Add the border.** `add_border.py` (with `live_border.json`, the live Border read on 2026-10-21) does three
   things:
   - appends the border to `plan.lua` (i = 24-59);
   - maps R7-R41 to the reused ids (`reuse.json`);
   - writes `post_border.lua`.
8. **Preload check.** 41/41 Success (ImageLabel preload).
9. **Build.** `gen_build.py DeathScreenFinalScreen_Import "1025:583 DeathScreenFinal" --board --insets None` →
   `build.lua`, **26,209 bytes, checksum 1435081512**. Run in Studio (Edit) via HttpService + loadstring after the
   length / checksum check: `built: Frame=11, ImageButton=2, ImageLabel=41, TextLabel=11 | anchors not 0.5,0.5: 0`,
   no MISSING ASSETS.
10. **Post-build.**
    - `post_build.lua` (659 B / 1152943868): 11 UITextSizeConstraints removed.
    - `post_border.lua` (10,469 B / 792117975): border on Screen (Z0), Board Z5, the 1 px tile bleed, 147 live
      attributes, anchors still 0.
11. **Checks.** `make_checks.py` → `probe.lua` / `inner.lua` / `preview.lua`. probe and inner were patched so they
    also find the screen-level `Border`, and inner measures the tiles without their deliberate 1 px bleed.
    - Checksums: probe 5152 B / 2985196649, inner 3333 B / 1011428991, preview 1601 B / 2816115542.
    - probe and inner ran inside `task.spawn` with the results on attributes: the MCP request timed out while Studio
      ran at 1-15 fps under about 15 sessions.
12. **Visual check.** `dump_layout.lua` (4259 B / 1088403185) dumped the laid-out draft to an attribute;
    `render_layout.py` redrew it with the real pictures.
13. **Figma clean-up.**
    - The TEMP page 1233:2 was deleted by id, after switching the view back to InkShot.
    - The group's bounds re-read afterwards: (2281, 5581, 1920 × 1080). Its 8 texts were unchanged.

## Checks

| Check | Result |
|---|---|
| Anchors (builder + post-build) | 0 GuiObjects off 0.5, 0.5 |
| `post_build.lua` | 11 UITextSizeConstraints removed |
| `probe.lua`, 11 sizes (iPhone SE 667 × 375 … 4K) | nothing off screen at any size, **no new overlaps**, **max section error vs Figma 0.00 px** (1080p), 8 labels, none squeezed |
| `inner.lua` (59 parts, 65 boxes) | worst **0.42 px**, see below |
| Pictures | 41/41 load (Success); every ImageLabel has an image; nothing missing |
| Visual | Studio redraw vs Figma: `compare.jpg` (whole frame), `compare_card.jpg` (card) |

The probe lists the design's own overlaps at 1080p: the bottom border tile's box under the card's parts. The card
sits over the border's bottom band in the design too.

The inner check's only boxes over 0.05 px are `KillerName.Shadow` and `SplattedBy.Pill.Label`, both inside rotated
frames (−6° / −5°). Roblox reports the rotated centre while the check expects an unrotated offset: 4 px × sin 6° =
0.42 and 4.1 px × sin 5° = 0.36. Both are drawn as Figma draws them, the same note as the 2026-10-17 import.

**The visual check, step by step.**
- `preview.lua` ran (preview 1249 × 721, factor 0.651, 41 images preloaded), but `screen_capture` failed three times
  ("Request timed out" / "Target is not reachable"; the third try came after the app restart at ~17:23, at lead's
  request). Studio was drawing at about 1-15 fps under the shared load. The preview copy was destroyed straight away
  each time. Skipped, as lead asked.
- Instead, `dump_layout.lua` laid the draft out at 1920 × 1080 off the viewport and dumped every visible part's box,
  rotation, picture, colour and text (`captures/layout_import.json`).
- `render_layout.py` redrew it over Figma's backdrop (`captures/render_import.png`): every part sits where Figma has
  it. The border's top band differs by 2.5/255 on average.
- The remaining differences are text glyphs: the redraw uses FredokaOne, Figma uses Fredoka Bold.
- **Owed:** one real Studio capture, when Studio is in front and drawing. Run `preview.lua` (it only clones the
  draft), then `screen_capture`, then `game.StarterGui.DeathScreenFinalScreen_ImportPreview:Destroy()` straight away.

## E1: the Figma Build copy ("DeathScreenFinal · Build", node 1239:2)

A duplicate of the group at **(2281, 8313)** on the InkShot page: the nearest free 1920 × 1080 spot. FinalGameplayHUD
is 409 px to the right of the original and Top3 is 372 px below it. The original group 1025:583 was not edited.

| # | Done in the copy |
|---|---|
| C1 | Names: `Border` (the live border), `SplatCard` with `Splat`, `SplatOutline`, `LeftGloss`, `BottomGloss`, `TopGloss`, `Droplet`, `SplattedBy` {`Pill` {`Outline`, `Label`}}, `KillerGun`, `KillerName`, `WeaponLine`, `SpawnButton` {`Face`, `Fill`, `Label`, `Key`, `Seconds`}, `LobbyButton` {`Face`, `Label`, `Key`, `Refusal`}. The wrappers Group 520 / 499 are ungrouped. `Background` is kept as the mock backdrop. |
| C2 | SPAWN waiting: face gradient × 0.42 (dark lime); new `Fill` (the lime face, 165 × 100 = 60 % from the left edge, r19, 1.5 px white 35 % inside stroke); "SPAWN" 75 %, "[SPACE]" 60 % |
| C3 | LOBBY locked: face gradient × 0.62, "LOBBY" 60 %, key line 45 % |
| C4 | LOBBY's key line "[L]" (re-centred) |
| C5 | `Refusal`: "IN COMBAT", Fredoka Bold 20, #FF5A5A, 2.5 px #0A0712 85 % outline, at the key line. **Hidden:** it shows for 2 s after a press during the lock; toggle it to see. |
| C6 | WeaponLine: 2 px #0A0712 outline at 55 % |
| C7 | `KillerGun`: an empty 254.3 × 256.4 frame (image fill removed) |

Checks:
- `figma_build_copy.png` is its render; `compare_build_copy_card.jpg` shows the original card (top) against the copy.
- Outside the changed parts nothing moved: 0 pixels differ by more than 24/255, the maximum is 17/255.
- One fix during the build: `clone()` of a layer inside a group parented the clone to the page. `Fill` / `Refusal`
  were moved into their buttons with `insertChild`, positions unchanged.

## Not done / notes
- **Not wired / not live.** The game's template is lead's `Drafts.SplattedScreen_Final`, built from today's live
  template with this import's button boxes. This draft is the faithful Figma import and the reference.
- **The real Studio capture** is owed (see above).
- `[M]` stays as drawn here. The plan's ★ D8 reads "[L]", as the Build copy shows.
- The local server on 127.0.0.1:8872 serves this folder for the Studio checks. Stop it when the build is done.

## Files
| File | What |
|---|---|
| `params.json`, `planner_run.js`, `planner_tree.js` | planner parameters and the filled planner |
| `plan_raw.lua` → `fix_plan.py` → `plan_fixed.lua` → `plan.lua` | the plan (plan.lua = card from prepare.py + the border from add_border.py) |
| `rects.txt`, `sheet.png`, `raw/`, `final/` | sprite sheet, source images, the 7 card pictures |
| `live_border.json`, `add_border.py`, `reuse.json` | the live border data and the reuse map |
| `uploads.json`, `assets.json`, `pieces.json` | key → asset id |
| `build.lua`, `post_build.lua`, `post_border.lua` | the build (26,209 B / 1435081512) and the post-build steps |
| `probe.lua`, `inner.lua`, `preview.lua` | the checks (probe / inner patched for the screen-level Border) |
| `dump_layout.lua`, `render_layout.py`, `captures/` | the layout dump + redraw (visual check without a capture) |
| `figma_group.png`, `card_export_1x.png`, `border_1_5x.png` | Figma renders |
| `compare.jpg`, `compare_card.jpg` | Figma (top) vs the Studio redraw (bottom) |
| `figma_build_copy.png`, `compare_build_copy_card.jpg` | E1 |
