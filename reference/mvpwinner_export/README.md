# Figma "MVPWinner" (613:631) → WIP `StarterGui.UI.Drafts.MVPWinnerScreen` (2026-10-09)

## The request

> Within Splatoon UI from Figma and under the Page "Gameplay HUD" please import the frame all of "MVPWinner", and
> "Top5Players". Import it to WIP owned by Night X Liam … scaled correctly for Mobile, Console, and PC … all the frames
> are editable … Make sure to set everything anchor point to 0.5,0.5

The sibling import is `../top5players_export/README.md`. These are the match-end frames of `../match_end/PLAN.md`
(that plan is not built; this only imports the art).

## Built

`Drafts.MVPWinnerScreen` (Enabled = false). The Figma background (Group 312, a mock screenshot) is skipped.

```
Screen
  MVP                    the tilted group (-3°, as in Figma)
    Splash
      Art                the orange jelly splash (one picture: outline, droplets, body, shade, swirls, shine)
    Title  "MVP: NightCode"   FredokaOne, dark outline + drop shadow
    Score  "Score: 26"
```

- **Parts:** 4 Frames, 1 ImageLabel, 4 TextLabels (Title / Score are Frame > Shadow + Text).
- **Anchors:** 0 that aren't 0.5, 0.5.
- **Asset:** `rbxassetid://140602613537390` (the splash; 2244 px at 2× scaled to Roblox's 1024 px limit).

## Pipeline

The figma_import kit, as in `../gameplay_polishing20_export`:
1. `planner_run.js` (`params.json`: the splash flattened into one picture) → `plan_raw.lua`, `rects.txt`.
2. The 2× sheet → `sheet.png`.
3. `prepare.py` → `final/R1.png`, `plan.lua`, `pieces.json`.
4. upload_image from localhost → `uploads.json`.
5. `gen_build.py MVPWinnerScreen "<figma>"` → `build.lua` (19900 bytes, checksum 3451669274), run in Studio Edit.

The temporary Figma page was removed.

## Checks

| Check | Result |
|---|---|
| `probe.lua` at 11 sizes (iPhone SE … 4K) | all on screen, no overlaps, 0.00 px section error at 1080p; 2 labels, none squeezed |
| `inner.lua` (9 boxes) | worst 6.1 px: only the texts, because their group is tilted −3° (Roblox reports the unrotated layout; the error is exactly distance-from-centre × sin 3°). On screen they sit as in Figma (`studio_preview.jpg`) |
| Visual | `compare.jpg` (Figma above, Studio below) |

## Editable

- **Parts:** plain Frames, an ImageLabel and TextLabels in scale units, anchored 0.5, 0.5. The MVP group keeps its −3°
  tilt (Rotation on MVP).
- **Splash picture:** swap `Splash.Art.Image`.
- **Texts:** edit `Title` / `Score` (set both Shadow and Text).
