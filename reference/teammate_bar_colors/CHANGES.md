# Teammates' health bars in the player's health colours (WIP place, 2026-10-11)

## The request

> Change the color of the health bars right above teammate player.
> 1. Make sure the health bar will look the same as the players health bar on the bottom left, and it'll also have the
>    tween effect when the health goes down the color will change

Before this, a teammate's bar over their head (added 2026-10-10, see `../teammate_bars/CHANGES.md`) was painted in the
team's ink, whatever their health.

## What it does now

- A teammate's fill uses **the player's health colours** (`GameplayScreen.healthColor`, the same function the bottom-left
  bar uses): green 100 % → lime 80 % → yellow 60 % → orange 40 % → red-orange 20 % → red 0 %.
- **The same shading:** the fill wears the HUD `HealthBar.Fill` gradient (white → #ebebeb → #b4b4b4, top to bottom) over
  that colour, like the player's bar. The capsule, gloss, outline and shadow were already the same Figma bar.
- **The colour tweens with the drain:** the colour comes from the SHOWN (eased) fill, not the target, so a hit sweeps the
  colour along the ramp while the bar drains (one hit 90 % → 20 %: green → orange → red over about 0.15 s, the
  near-white ghost catching up after it).
- **The same low-health glow:** at 30 % and below the fill brightens 0–20 % toward white (`GameplayScreen.HealthPulse`).
- The hit line's glow is the bar's colour toward white, as on the player's bar.
- **Unchanged:** when teammates' bars show (only while hurt, hidden behind walls, at most 9), the drain, the ghost, the
  hit flash, and the names. Enemies' bars keep the salmon.
- One difference from the player's own bar: the player's bar takes its colour from the target health at once, while
  the drain is smooth. The teammates' bars follow the draining fill, so their colour sweeps instead of jumping.

## Scripts

| Script | Before | After |
|---|---|---|
| `MatchHud.Screens.EnemyBars` | 1547794875 | 1299929134 |
| `Tests.Hud.HudPolish.spec` | 1233814638 | 4183999129 |

- **`EnemyBars`:** requires `GameplayScreen` (for `healthColor` / `HealthPulse`; GameplayScreen doesn't require
  EnemyBars). `paint(bar, ink)` is replaced by `colorTeam(bar, now)`, called from `stepBars` for the "Team" pool each frame
  a bar is shown. New team bars get `HEALTH_SHADE` on their fill gradient. New constants `WHITE`, `HEALTH_SHADE`,
  `HEALTH_LOW` (0.3). The unused `Bar.FillGradient` field is gone. `Inspect().Team[i].Tint` is now the fill's current
  colour.
- **`HudPolish.spec`** (the 2026-10-10 teammate case, renamed): 75 % = the player's 75 % colour; 30 % = the 30 % colour
  within its low glow; not the team ink; the fill's gradient = the HUD HealthBar.Fill's gradient; the fill's colour =
  Tint; a hit 75 → 45 % shows an in-between colour 2 frames later, then the 45 % colour.

`code/`: `received/` (the sources before), `new/` and the pushed copies, `*.patch`, `push.lua`, `checksums.json`.

## Verified

- `Hud/` specs: **206 passed, 0 failed, 3 skipped** (Studio drawing, viewport 1919×1080, so the new checks ran).
- Editor preview: `preview_colors.jpg` (made by `preview_colors.lua`, removed afterwards). Row 1: the real EnemyBars on
  teammates at 90 / 70 / 50 / 35 / 15 %; row 2: the player's bar coloured at the same health; rows 3–4: one teammate's
  bar copied every 1/15 s after a 90 % → 20 % hit. Drain samples: 0.90 #85e565, 0.40 #ff962c, 0.26 #f76738,
  0.21 #f45135, 0.20 #f44f35, then the low glow.
- **Full suite: 4415 passed, 1 failed, 92 skipped.** The one failure is the TestingMap map validation, which was
  already failing before this change.
- **Not done:** a live look in a playtest.

## Roll back

Push `code/received/EnemyBars.lua` and `code/received/HudPolish.spec.lua` where the live checksums are still the "after"
ones above.
