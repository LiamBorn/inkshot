# Score pop on the match HUD's top bar (WIP place, 2026-10-05)

User request: "Within the top bar on the Gameplay HUD add like a little popping effect when a team scores point.
(See video reference of how to do this effect)". The video was a screen recording of another game's red score
box going 21 → 22 → 23 → 24.

## The reference, measured

Frames were read with AVFoundation (`frames.swift` in the scratchpad; no ffmpeg on this Mac) at the recording's
55 fps. The score box's height was measured in every frame around two of the changes. Both changes look the same:

| ms after the change | 0 | 18 | 36 | 55 | 73 | 91 | 109 | 127 | 145 | 164 | 182 |
|---|---|---|---|---|---|---|---|---|---|---|---|
| scale | 1.02 | 1.03 | 1.05 | 1.07 | 1.08 | **1.10** | 1.08 | 1.07 | 1.05 | 1.03 | 1.00 |

- **Peak**: the whole box (plate and number together) grows to ≈ 1.10× about its centre, then shrinks straight
  back. Both halves are nearly linear and take ≈ 0.09 s each, ≈ 0.19 s in all.
- **No extras**: no overshoot, no colour flash.
- **Timing**: the number switches as the pop starts.

## What changed

| Script | Change |
|---|---|
| `UIController.MatchHud.Ui` | New `Ui.bump(gui, peak?, seconds?, name?)`: the gui's "HudPop" UIScale goes straight up to `peak` and back to 1, each half linear over `seconds / 2`. A bump that starts while one runs takes over from the current scale, so it always ends at 1. Reduced motion: no animation. |
| `UIController.MatchHud.Screens.GameplayScreen` | When a team's score goes up, its **whole score box** (`Top.TopBar.LimeScore` / `MagentaScore`: splat, droplets, number) bumps: `GameplayScreen.ScoreBump` = 1.1, `ScoreBumpTime` = 0.19 s. It replaces the old pop of the number alone (× 1.3 with a springy settle). The first scores of a match don't pop. |
| `ServerStorage.Tests.Hud["HudScreens.spec"]` | New test: the scoring team's box gets the pop (peak above 1.03 and at most 1.1, back to 1 after the pop). The other box and the number on its own don't. |

The score boxes are centre-anchored, so they grow about their middle like the reference. No template change.

## Re-apply after an InkSync / Rojo overwrite

`code/` holds the sources before and after the change (`*.before.lua` / `*.lua`) and unified diffs (`*.patch`).
Re-apply with `patch -o out.lua synced.lua code/<Name>.patch`.

## Verified

- **Tests**: Hud 143 passed, with the new test. **Full suite: 3217 passed, 0 failed, 88 skipped.**
  - In that full run Studio was drawing, so tweens ran. The new test saw the scoring box rise past 1.03 to at
    most 1.1 and come back to 1, while the other box and the number alone stayed still.
- **Expected curve** of the implementation (linear, 1.1 at 95 ms, back to 1 at 190 ms): at 18 ms steps it is
  1.02, 1.04, 1.06, 1.08, 1.10, then back down. That is within ≈ 0.01 of the reference above.
- **Not checked live**: Studio stopped drawing while it was in the background, and then neither tweens (Edit
  mode) nor the HUD's per-frame update (RenderStepped, in a playtest) ran. The live look at a real point is
  left for the next playtest.
- **The test copes with that**: it measures the curve only when a probe tween moves, and otherwise checks just
  which box got the pop.
- Studio checksums, using `(h*31+byte) mod 2^32`:
  - GameplayScreen: 2184317680 → **3912324827**
  - Ui: 2869790573 → **336578174**
  - HudScreens.spec: 3840346978 → **261909345**
