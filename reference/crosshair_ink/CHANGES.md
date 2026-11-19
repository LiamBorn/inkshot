# Smaller crosshair + a working ink gauge (WIP place, 2026-10-07)

User request (with a Splatoon screen recording):
1. Reduce the size of the crosshair.
2. The gauge that shows how much ink is left in the gun is broken; make it work like the video, and hide it about
   2 s after the player stops shooting.

## What was wrong

The Ivory arsenal guns fire from a **magazine**. The ink tank only pays when a reload completes
(`Shared/.../Magazine`). The gauge drew `Ink / MaxInk`, so it never moved while shooting. The ammo count is hidden
(`AmmoCount = false`, an earlier request), so nothing showed the magazine at all.

## What changed

- **`MatchHud.Screens.GameplayScreen`** 3063259160 → **2962953079** (`code/GameplayScreen.patch`):
  - **What the gauge shows:**
    - A slot with a magazine: rounds left (`Ammo / MagSize`), filling back up with the reload's progress.
    - A slot without one: the ink tank, as before.
    - It pulses red when the magazine is low (`AmmoModel.isLow`).
  - **When it shows:**
    - Hidden until the gun is used.
    - Pops in (UIScale 0.6 → 1, 0.12 s) on a shot, meaning rounds or ink went down, and stays up during a reload.
    - Shrinks away (0.25 s) **2 s** (`GameplayScreen.TankIdle`) after the last shot or reload.
    - It uses UIScale and Visible only, because the screen transitions own the transparencies.
  - `Inspect().InkTankShown`.
- **Template** (`GameplayHUDScreen.Screen.Crosshair`, one undo step):
  - `Reticle`: 0.5 → **0.36** of the 200 px crosshair box (100 → 72 px). The bloom still grows it from the
    weapon's spread.
  - `InkTank`: 26 × 124 → **21 × 99**, moved in proportion (centre x 0.75, y 0.42 of the box). Its outline is ×0.8.
  - The old values are in the `PrevSize` and `PrevRect` attributes.
- **Specs:**
  - `Tests.Hud.HudPolish.spec` 58110760 → **2790599397**. New test: hidden when idle, shown and draining with
    shots (15/30 → 0.5), still up 1.5 s after, gone after 2 s, back on reload.
  - `Tests.Hud.HudScreens.spec` 14595814 → **995320658**. The fill expectation is now the test player's magazine
    (9/12) instead of the ink (0.62).

## Verified

- **Hud filter:** 167 passed, 0 failed.
- **Playtest** (real firing):
  - The gauge was hidden at 30/30.
  - It popped up on the first round and drained one round at a time (30 → 12, fill 1.00 → 0.40).
  - It held 2 s after the last shot, then was gone within 0.3 s.
  - `playtest_gauge_firing.jpg`: the gauge at 6 of 30 rounds. Play-mode captures render the 3D scene black.

## Fade (user request, same day): "Make the ink gauge fade in and out smoothly"

- **`GameplayScreen`** 2962953079 → **3025646717** (`code/GameplayScreen.fade.patch`, sources in `code/v2`):
  - The gauge no longer pops in with a scale. It **fades**: every transparency in it eases toward its designed value
    (smoothstep). Fade in 0.18 s on a shot, fade out 0.45 s once it has been idle 2 s.
  - The transparencies are written again whenever they differ from the fade's, so a HUD screen transition that
    restores its recorded transparencies can't leave the gauge half-faded.
- **`HudPolish.spec`** 2790599397 → **1519139185**: checks it's fully opaque while firing and part-transparent while
  fading out.
- **Tests:** Hud filter 166 passed, 1 failed (`DeathFlow`, a respawn-timing flake on a slow run; it passes alone,
  21/0).
- **Playtest** (real firing, about 15 fps):
  - Fade-in: 0.74 → 0.20 → 0 transparency over about 0.15 s.
  - Fade-out, 2 s after the last shot: 0.06 → 0.20 → 0.40 → 0.64 → 0.83 → 0.96 → hidden, over about 0.4 s.

## Enemy-ink border (user request, same day, with a reference video)

> "Use the gooey ink border ... [from] spectate mode ... only for when a user is on the enemy ink this border will pop
> up as like an extra notification that you're taking damage."

- **Template:** new part `GameplayHUDScreen.Screen.EnemyInkBorder`.
  - It's a copy of the death screen's goo rim (`SplattedScreen.Screen.Border`): its 8 tint tiles and their white
    `Shine` (NoTint) layers.
  - `Border.Drips` is left out: the video's rim has no drips.
  - Size 1.03 × 1.05, a little past the screen edges, so the rim is thin like the video's.
  - ZIndex 0: behind every HUD part, in front of the 3D view. Hidden in the template.
- **`GameplayScreen`** 3025646717 → **3729975916** (`code/GameplayScreen.enemyborder.patch`, sources in `code/v3`):
  - **When it shows:** while the local combatant's replicated state is `KidEnemyInk` or `SquidEnemyInk`, the same
    states that drive the enemy-ink sizzle and the slowdown.
  - **Fading in:** over 0.22 s, with a slight squeeze in from outside the screen.
  - **Fading out:** over 0.5 s once the player leaves the ink.
  - **While it's up:** it breathes gently (no motion with reduced motion on).
  - It's hidden while the stage map is open and while splatted (the HUD hides).
  - **Colour:** the enemy team's ink (the other team; the design's magenta without teams). The Shine layers stay
    white.
  - New `GameplayScreen.onEnemyInk(entry)`, and `Inspect().EnemyInkBorder`.
- **`HudPolish.spec`** 1519139185 → **2634308950**. New test:
  - hidden on the viewer's own ground;
  - oozes in on enemy ink (kid or squid), in the enemy's ink, with 8 tinted tiles and 8 white shines, fully opaque;
  - fades out after leaving.
- **Tests:** Hud filter 168 passed, 0 failed.
- **Playtest:** `playtest_enemy_ink_border.jpg`.
  - The replicated state was set to KidEnemyInk on the client to stand in for stepping into enemy ink.
  - The rim shows in the enemy's blue (the player was orange), behind the HUD. Play-mode captures render the 3D
    scene black.
  - Not tested by walking into real enemy ink. The trigger is the movement state the sizzle sound already uses.
