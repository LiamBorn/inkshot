# Trythis import (Figma 1059:1884) — 2026-10-19

> "Look at this plan and add this into Studio. Keep these things: 1. Weapon Selections 2. Ability Selections
> 3. Healthbar 4. Call-outs. Replace everything else within the Gameplay with the new redesign of the Gameplay to match
> how the design of the plan looks. Go ahead in importing this and go with the recommended picks." (Liam)

**Where:** `StarterGui.UI.Drafts.GameplayHUDTrythisScreen_Import` (WIP place, `Enabled = false`, not live).
The live HUD is built from it later (`Drafts.GameplayHUDScreen_Trythis`, see `../gameplay_hud_trythis/build/`).

**Node:** Splatoon UI `6bTQxv11dp3IMSu63qjgwm` › InkShot › group **Trythis** `1059:1884` (1920 × 1080, at 4620, 5580 on
2026-10-19). HUD-style screen: no `--board`, every section keeps its own aspect lock at its design spot.

## What was imported and what was left out

Imported (3 sections, 248 parts: Frame 160, ImageLabel 87, TextLabel 91):

- `Top` — the top bar
  - `TimerPill` (native: gradient, inner stroke, drop shadow), `ClockIcon` (picture), `Time` ("2:14").
  - `AllyScore` / `EnemyScore` pills, each with a `Score` text.
  - `Meter` (native) with `AllyFill` / `EnemyFill` (native two-tone gradients), and `Tick`.
  - `Ally` row: `Ally1`…`Ally10`; `Enemy` row: `Enemy1`…`Enemy10`. **Rank 1 sits nearest the centre on both
    sides.** Each card has:
    - `Splat` > `RimEdge`, `Rim`, `Body` (pictures) and `Well` (native circle, clips) > `Avatar` (placeholder icon);
    - `Track` / `Fill` (the HP bar);
    - `Rank` ("#1"…"#10") and `Kills` ("31").
- `Minimap` — `Outline` (native circle, drop shadow), `Pill` > `Label` "MAP", `Keycap` > `Key` "M".
- `Leading` — the Leading! jelly splat, rotated 13° as drawn:
  - `Splat`, `Rim`, `LeftGloss` / `BottomGloss` / `TopGloss` (white, tintable), `Drop`;
  - `Label` "Leading!".

Left out on purpose (`params.json` skip): the gameplay screenshot behind the HUD, the round map's picture, the ink
arc, the kill-feed / event rows and the Key Hints bar. In game these are drawn by code: the map by `MinimapView`, the
arc by `CrosshairRig`, the feed rows by `GameplayScreen`, the key hints by `GameplayHUDNew`. The weapon and ability rows,
the HP bar and the call-outs stay the live ones.

## Pictures (13 uploads for 87 picture parts)

| Picture | Used by | Asset id |
|---|---|---|
| R1 | Top.ClockIcon | 74751522015199 |
| R2 | every card's Splat.RimEdge (pink outline even on the lime cards, as in Figma) | 93504704625246 |
| R3 | Ally cards' Splat.Rim (pink) | 133080121962391 |
| R4 | Ally cards' Splat.Body (pink) | 129578896230724 |
| R43 | Enemy cards' Splat.Rim (lime) | 102690665259208 |
| R44 | Enemy cards' Splat.Body (lime) | 94970421452738 |
| R5 | every card's Well.Avatar (placeholder person icon, clipped to the round well) | 127006283025520 |
| R82 | Leading.Splat | 88796617316401 |
| R83 | Leading.Rim | 83781475993928 |
| R84 | Leading.LeftGloss (white, tint) | 83415243771435 |
| R85 | Leading.BottomGloss (white, tint) | 72467466117612 |
| R86 | Leading.TopGloss (white, tint) | 114644414832341 |
| R87 | Leading.Drop | 118843399095913 |

Recolouring: the top bar, pills, meter, fills, HP bars, map outline, pill and keycap are native (UIGradient /
UIStroke / BackgroundColor3). The card and Leading! pictures are baked pink / lime; the runtime template uses team-ink
versions (tint + gloss split) instead.

## Pipeline (figma-roblox-ui-import skill)

1. `make_params.py` → `params.json` (248 renames, 21 keeps: Leading + the 20 card splats; 8 skips).
2. Tree check, then the sheet run: TEMP page `1094:146`, sheet `1094:147` (1884 × 266), stored plan `1094:302`
   (22287 chars, hash 3140193779).
3. `gen_plan.py` regenerates the 248 plan lines (12 top-bar lines, 20 identical cards, 16 more) → `plan_raw.lua`;
   `plan_hash.py` → MATCH.
4. `download_assets` of the sheet at 2× → `sheet.png` (82 % transparent; no canvas baked in). The group's 3 raw
   images are not used (no image-fill parts), kept in `dl_raw/`.
5. `fix_plan.py` → `plan_fixed.lua`: Time 132 px, Score 88 px, Rank 27 px, Kills 36 px (all centred).
6. `prepare.py`: 87 pictures → 13 uploads; the 20 avatars are clipped to the round well.
7. Uploaded from `http://127.0.0.1:8871/final/` in 2 batches (`uploads.json`, `assets.json`).
8. `gen_build.py GameplayHUDTrythisScreen_Import "1059:1884 Trythis"` → `build.lua` 44992 bytes, checksum
   1836130254. Studio: `… built: Frame=160, ImageLabel=87, TextLabel=91 | anchors not 0.5,0.5: 0`.

## Checks

- `post_build.lua`: 91 UITextSizeConstraints removed.
- `probe.lua`: no design overlaps at 1080p. At all 11 sizes (iPhone SE … 4K): nothing off screen, no new overlaps,
  max section error vs Figma 0.00 px. 46 labels, none squeezed.
- `inner.lua`: 338 boxes, every top-bar and map part 0.00 px.
  - The Leading! glosses and drop read 8–20 px. That is the check not modelling the section's 13° rotation: it
    measures AbsolutePosition, which Roblox rotates with the parent. The capture shows them where Figma has them.
  - Nothing missing; every ImageLabel has an image.
- `preview.lua` + capture → `studio_preview.jpg`; `compare.jpg` (Figma above, Studio below; Studio's viewport is
  wider, so sections sit at their screen-relative spots). The green panel in the capture is another session's
  `StarterGui.MinimapProbe_tmp`, not this import.
- TEMP page deleted; the group's bounds were re-read afterwards (unchanged size; 10 children).

## Not done here

- Not live and not wired: see `../gameplay_hud_trythis/build/` (template `Drafts.GameplayHUDScreen_Trythis`, binder
  `GameplayHUDNew` Trythis mode, swap/rollback).
- The lime cards' RimEdge is pink in Figma too; the runtime cards use team-ink pictures, so it doesn't show in game.
