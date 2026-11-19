# Figma "GunPreview" (591:646) → WIP `StarterGui.UI.Drafts.GunPreviewScreen` (2026-10-08)

The request is the same as `../monetization_export/README.md`.

## Built

`Drafts.GunPreviewScreen` (Enabled = false).
- The Figma "Background" (a mock screenshot) is skipped.
- **The first weapon slot:** it isn't inside the group in Figma. `Owned2Btn` (592:882, in "Group 416") is a
  page-level layer laid over GunPreview, and it was added as an extra so the screen matches the frame.

```
Screen
  StatsCard
    Frame                 the blue slime border with bubbles (one picture)
    Panel
      Halftone, Splatter, Shine
      Title "MP5"
      KillsChip > Counter "0 KILLS"
      Stat1-Stat6         Label + Counter (Stat1, 3, 5 have a Band)
      Chart
        Baseline
        Shot1-10          Bar > Gloss, plus the Counter number
        Caption "Spread Per Shot"
        Outline
      Outline
  Passive2Btn             Shine, Outline, Render
  BackBtn                 Art: the red slime picture; Label "BACK"
  GiftBtn
  PriceBtn > Content > Price "160"
  Owned2Btn               Shine, Render, Outline (lime glow), Check
```

- **Parts:** 78 Frames, 5 ImageButtons, 13 ImageLabels, 53 TextLabels.
- **Anchors:** 0 that aren't 0.5, 0.5.
- **Bars:** the chart's bars are native Frames, so their heights can be changed per weapon.

## Pipeline

As in the MonetizationPack import.
- `params.json`: extra = the Owned2Btn slot; Group 371 built as `BackBtn`, flattened to one Art picture with its
  label.
- 13 pictures → 12 uploads (the two slot Shines are the same art).
- `build.lua`: 30467 bytes, checksum 2644442727.

## Checks

| Check | Result |
|---|---|
| `probe.lua` at 11 sizes | All on screen, no new overlaps, 0.00 px section error at 1080p |
| `probe.lua` text | 27 labels, none squeezed |
| `inner.lua` | 148 boxes, worst 0.00 px |
| Visual | `studio_preview.jpg` vs `figma_reference.webp` |
