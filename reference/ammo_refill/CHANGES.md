# Ammo gauge: refill before hiding, Ready line, bubbles (WIP place, 2026-10-08)

User request, with a screen recording of the reference gauge:
1. The gauge should refill before it hides. Near the top, once the bar passes a certain point, the player can shoot
   again.
2. Add a little bubbling-up effect in the ink.

## Why it hid half-empty

The gauge shows the gun's magazine. A magazine only refills by reloading, which happened only on R or once the
magazine was empty. So after a burst, the gauge hid 2 s later still part-empty.

## What changed

### `WeaponController` 380075308 → **3899333938** (`code/WeaponController.patch`)

- **Idle top-up:** a part-used magazine reloads itself `IDLE_TOP_UP` (0.6 s) after the last shot, once Fire is
  released. It's an ordinary reload, requested like R (`startReload(time, true)`), so the server runs its normal
  rules.
- **Never while zoomed in:** suggested by the gun-zoom session, so a scoped player waiting for a target isn't forced
  into a reload mid-aim.

### `MatchHud.Screens.GameplayScreen` 302982043 → **3365959395** (`code/GameplayScreen.patch`)

- **Stays until full:** the gauge stays up while the gun isn't full (part-used or reloading). It hides `TankIdle`
  (2 s) after it's full again.
- **Reload rise:**
  - During a reload the bar rises from where the magazine was to the **Ready line**
    (`GameplayScreen.TankReadyLine` = 0.82). It reaches the line exactly when the reload completes, which is when
    the gun can fire again.
  - The rounds then land and the bar tops off to full.
  - The reload flag can clear a moment before the new count arrives. For 0.4 s the bar holds at the line, so it
    doesn't dip.
- **Bubbles:**
  - 6 small white bubbles in the ink, clipped to the fill. Each rises from the bottom with a slight sway, grows a
    little and fades near the surface.
  - One every 0.09 s while it refills, every 0.45 s otherwise.
  - They fade with the gauge, and there are none with reduced motion on.

### Template

New `Crosshair.InkTank.ReadyLine`: a thin white rounded line at 82 % of the tube's height, fading with the gauge.
If you move it, move `TankReadyLine` with it.

### `Tests.Hud.HudPolish.spec` 4081262102 → **2182669139**

The gauge test now checks:
- it stays up while part-used;
- a reload rises no higher than the Ready line;
- bubbles show while it refills;
- it tops off to full when the rounds land, then hides 2 s later;
- a reload brings it back.

## Verified

- **Tests:** Hud filter 169 passed, 0 failed. Weapon filter 226 passed, 0 failed.
- **Playtest** (real firing; server and client logged together):
  - A 0.9 s burst took the magazine 30 → 18.
  - 0.6 s after release the server started the top-up reload (1.55 s).
  - The bar rose 0.60 → 0.70 → 0.80 and reached the line (0.82) as the rounds landed (30; ink 100 → 88).
  - It topped off to 1.00, then hid 2.2 s after full.
  - Bubbles were rising throughout.
- **Capture:** `playtest_refill_start.jpg`, the gauge at the start of a refill with the Ready line near the top. At
  the gauge's real size (21 × 99 px) the bubbles are a few pixels each.

## Bigger bubbles, and a fix so they actually show (user request, same day)

- **The bug:** the bubbles never drew, not even the first version. Each had a width-only size with a square
  `UIAspectRatioConstraint`, which fits the bubble *within* its size, so a 0 height gave 0 × 0. The test only
  checked `Visible`, so it passed anyway.
- **`GameplayScreen`** 3365959395 → 1204246102 (bigger) → **889398438** (the fix) (`code/GameplayScreen.bubbles.patch`,
  sources in `code/v2`):
  - **Size:** each bubble is now sized in pixels from the fill's width, at 50–85 % of it (was 28–58 %).
  - **Opacity:** 70 % at their brightest (was 55 %).
  - **Growth:** they grow from 80 % to full as they rise.
  - The aspect constraint is gone.
- **Tests:** Hud filter 169 passed, 0 failed.
- **Playtest:** mid-refill, six bubbles of 10–17 px in the 20 px wide ink. See `bubbles_zoom.png`, an enlarged crop
  of the gauge.

## A bit smaller and softer (user request, same day)

- **`GameplayScreen`** 694860969 (another session's weapon-icon version) → **3719933093**. That session then added
  its two `ITEM_IDLE_*` constants on top, making **282623421**.
  - **Size:** bubbles are 38–62 % of the fill's width (was 50–85 %).
  - **Opacity:** 50 % at their brightest (was 70 %).
  - **Soft edges:** each has a vertical `UIGradient` (0.75 → 0.05 → 0.05 → 0.75 transparency), so the edges fade
    and the core stays white.
  - The edit was applied directly in Studio, guarded on 694860969.
- **Tests:** Hud filter 170 passed, 0 failed.
- **Playtest:** mid-refill, bubbles of 7–9 px in the 20 px wide ink. See `bubbles_soft_zoom.png`.

## Fewer bubbles (user request, same day)

- **`GameplayScreen`** 282623421 → **1737505002**: `BUBBLE_COUNT` 6 → 3 (at most 3 at once). One bubble every 0.22 s
  while it refills (was 0.09 s) and every 0.9 s otherwise (was 0.45 s). Applied directly in Studio, guarded on
  282623421.
- **Tests:** Hud filter 170 passed, 0 failed.

## Bubbles only while refilling (user request, same day)

- **`GameplayScreen`** 3930581071 (another session's top-bar wiggle version) → 521351830 → **2081165632**.
  Applied directly in Studio, checksum-guarded.
  - **When bubbles spawn:** only while the ink refills (`_tankRefilling`): a reload runs, or a slot without a
    magazine has its tank going back up. Never while shooting or idle.
  - `BUBBLE_GAP_IDLE` is removed.
  - **On a shot:** any bubble still rising from a refill disappears at once.
- **Tests:** Hud filter 171 passed, 0 failed.
- **Playtest** (real firing):
  - Firing: 0 of 63 frames had bubbles.
  - Reload: 75 of 76 frames had bubbles.
  - An earlier run had a few firing frames with leftover bubbles, from a refill when firing resumed at once. That's
    what the clear-on-shot handles.
