# Health bar number: see-through, no outline, a little bigger (WIP place, 2026-10-10)

User request (with a playtest screenshot): "Change the color of the health bar numbers to make it a little
transparent, and remove the stroke. Also make it a little bigger".

The HP number is built by `GameplayScreen` as a copy of the crosshair's points text (`Crosshair.Points.Label`: a
`Text` label and a dark `Shadow` copy, each with a 3.8 px dark UIStroke). See also `../health_bar_colors/CHANGES.md`
(2026-10-09: the number made smaller and kept inside the bar, the new colours).

| | Before | After |
|---|---|---|
| Digits | white, opaque | white, **25 % see-through** (`GameplayScreen.HealthTextTransparency` 0.25) |
| Outline | 3.8 px dark UIStroke on the digits and the shadow | **off** (the strokes are disabled) |
| Drop shadow | a dark copy under the digits | **hidden** |
| Size (scale of the bar) | 0.11 × 0.72 | **0.13 × 0.86** (`GameplayScreen.HealthTextSize`), still inside the bar, right-aligned at 0.975 |

## Scripts

| Script | Before | After |
|---|---|---|
| `MatchHud.Screens.GameplayScreen` | 1699035829 (the UI motion session's build) | 451782890 |
| `Tests.Hud.HudScreens.spec` | 4114327106 | 4181058800 |

The health spec now checks:
- the number is a little bigger than 0.11 × 0.72, still inside the bar;
- its digits' transparency is the constant (between 0.1 and 0.5);
- every stroke is disabled, and the shadow is hidden.

Local: `code/received`, `code/new`, `code/*.patch`.

## Verified

- **Tests:** Hud **203 passed**, 0 failed, 3 skipped.
- **Editor preview:** `preview_health_number.jpg`. A real GameplayScreen on a non-Archivable HUD copy was stepped at
  200 / 120 / 60 HP, and the bars were shown at 1.6× on a mid-blue background, then removed. The digits were 24 px
  tall at 1080p, plain white at 25 % transparency, with no outline.
