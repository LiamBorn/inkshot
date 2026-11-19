# Health bar: smaller HP number, better colours as it drops (WIP place, 2026-10-09)

User request (with a playtest screenshot): "Make the text smaller in the health bar, and when the health bar goes
down please make the colors look a bit better. Right now when it gets to the orange part it looks a bit off".

## What was off

- **Colours:** `GameplayScreen.healthColor` blended three far-apart colours in RGB: green (96, 226, 118) at full,
  yellow-orange (255, 206, 64) at 50 %, and a pinkish red (238, 42, 70) at 25 %. Between the last two, the blend went
  a salmon orange (≈ 246, 124, 67 at 35 %).
- **Low-health pulse:** below 30 % the fill pulsed 25–50 % toward white, which turned that salmon into pink.
- **HP number:** a copy of the crosshair's points text, sized 0.16 × 1.15 of the bar (88 × 33 px). It was taller than
  the 29 px bar, so it spilled over it.

## Now

| Health left | Colour |
|---|---|
| 100 % | green (96, 226, 118) |
| 80 % | lime (170, 232, 84) |
| 60 % | yellow (250, 214, 64) |
| 40 % | orange (255, 150, 44) |
| 20 % | red-orange (244, 78, 52) |
| 0 % | red (226, 40, 66) |

- **Blending:** the stops sit 20 % apart and each blend is between neighbours, so the hue moves steadily green → red
  and every tone stays saturated (no muddy or salmon blends).
- **Low-health pulse:** below 30 % the fill only brightens 0–20 % (`HEALTH_PULSE` 0.1), so it glows instead of turning
  pink.
- **HP number:** its box is `GameplayScreen.HealthTextSize` = 0.11 × 0.72 of the bar (≈ 61 × 21 px), right-aligned at
  0.975, inside the bar.
- **Unchanged:** the damage ghost, the hit flash (its glow uses the same colours), and the smooth drain.

## Scripts

| Script | Before | After |
|---|---|---|
| `MatchHud.Screens.GameplayScreen` | 458180562 | 2199409439 |
| `Tests.Hud.HudScreens.spec` | 3332976992 | 3150325286 |

- **`GameplayScreen`:**
  - **Replaced:** `HP_HIGH` / `HP_MID` / `HP_LOW` by `HEALTH_STOPS`.
  - **`healthColor`:** blends the two stops around the fraction.
  - **New:** `HEALTH_PULSE`, plus `GameplayScreen.HealthTextSize` / `HealthPulse`.
- **New spec test:**
  - green full / red empty;
  - every colour saturated (> 0.5) and bright, with the hue steadily rising from red to green;
  - 40 % is a clean orange (hue 20–40°);
  - the low glow keeps the colour (saturation > 0.5);
  - on the template, the HP number's box is inside the bar.
- **Old spec:** the existing `HudText` "green → yellow → red" test still holds.

Local: `code/received`, `code/new`, `code/*.patch`. `ramp_preview.png` is the old vs new ramp drawn with PIL.

## Verified

- **Tests:** Hud **199 passed**, 0 failed.
- **Editor preview:** `preview_health_bars.jpg`. A real GameplayScreen on a non-Archivable copy of the HUD was stepped
  at 200 / 160 / 120 / 90 / 70 / 50 / 30 / 12 HP, and each bar was copied into one preview (removed afterwards). The
  fills were 60e276, aae854, fad640, fea631, fc842e, f76032, f0493c and e9414b, with the smaller numbers inside the
  bar.
