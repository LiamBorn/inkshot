# Figma "MonetizationPack" (586:556) → WIP `StarterGui.UI.Drafts.MonetizationPackScreen` (2026-10-08)

## The request

> Within Splatoon UI from Figma and under the Page "Gameplay HUD" please import the frame all of "MonetizationPack", and
> "GunPreview". Import it to WIP owned by Night X Liam … scaled correctly for Mobile, Console, and PC … all the frames
> are editable … Make sure to set everything anchor point to 0.5,0.5

The sibling import is `../gunpreview_export/README.md`.

## Built

`Drafts.MonetizationPackScreen` (Enabled = false). The Figma "Background" (a mock screenshot) is skipped.

```
Screen
  Bundle
    ChestSingle
      Splatter, Shine, Sparkle ×2, Outline
      Render              the chest picture
      GiftBtn
      PriceBtn > Content > Price "160"
      Title "TEST BUNDLE"
      NewTag "NEW!"       gradient, -15.8°
      ValueLabel "4x Value"
    InspectLabel
    InspectIcon
    Timer                 red
```

- **Parts:** 12 Frames, 2 ImageButtons, 9 ImageLabels, 11 TextLabels.
- **Anchors:** 0 that aren't 0.5, 0.5.

## Pipeline

The figma_import kit, as in `../gameplay_polishing2_export`:

1. **Plan:** `planner_run.js` (use_figma, `params.json`) → `plan_raw.lua` / `rects.txt`.
2. **Sheet:** the 2× download_assets export → `sheet.png`.
3. **Pieces:** `prepare.py` cuts it into `final/`. Pieces over 1024 px (the Splatter and Shine fills) are scaled to
   fit Roblox's limit. It also writes `plan.lua`.
4. **Upload:** upload_image from localhost → `uploads.json`.
5. **Build:** `gen_build.py MonetizationPackScreen "<figma>"` → `build.lua` (22315 bytes, checksum 4154409416), run
   in Studio Edit mode.

The temporary Figma page was removed.

## Checks

| Check | Result |
|---|---|
| `probe.lua` at 11 sizes (iPhone SE … 4K) | All on screen, no new overlaps, 0.00 px section error at 1080p |
| `probe.lua` text | 6 labels, none squeezed |
| `inner.lua` (34 boxes) | Worst 0.82 px (NewTag's shadow: rotated text) |
| Visual | `studio_preview.jpg` vs `figma_reference.webp` |

## Editable

- Everything is a plain Frame / ImageLabel / ImageButton / TextLabel, in scale units, anchored 0.5, 0.5.
- Swap `Render.Image` for another chest, or edit the texts.
