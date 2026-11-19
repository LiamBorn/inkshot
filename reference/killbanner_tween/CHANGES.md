# Kill banner: a smooth pop-in tween (WIP place, 2026-10-08)

User request: "Add a smooth cool tween for the 'Double Kill' frame whenever it pops up".

## `MatchHud.Screens.HudCallouts` 3645641534 → **2046209615** (`code/HudCallouts.patch`)

Everything runs on the frame clock: UIScale, Position, Rotation and Size, never transparency (the screen transitions
own that).

- **In** (0.36 s):
  - It springs up from 4 % of the screen below its place.
  - It grows from a 15 % pop to a 117 % overshoot and settles (`easeOutBack`, 2.6).
  - It rocks into its tilt (a damped −12° swing).
  - The `Slash` art squashes and stretches like jelly (±20 %, damped).
- **Title slam:** 0.07 s in, the title slams down from 175 % to its size (`Title.SlamScale`, 0.24 s).
- **While it's up:** a gentle float, ±0.4 % of the height and ±1.2°.
- **Out** (0.24 s, was 0.2): it shrinks away while lifting 3 % up and tilting 8°.
- **Chain take-over** (Double → Triple Splat): instead of restarting the entrance, the banner punches (+22 %) with a
  jelly wobble and the new title slams in again (`Showing.PunchAt`).
- **Reduced motion:** a plain show and hide.

## Verified

- **Tests:** Hud filter 189 passed, 0 failed. The pop starts at 15 %, not 0, so the banner shows on the frame it
  starts, which the banner tests expect.
- **Playtest** (logged per frame, Studio at ~15 fps):
  - scale 0.81 → 1.17 → 1.10 → 1.00;
  - y 0.363 → 0.341;
  - slash 1.12×0.89 → 0.96×1.05 → 1.00;
  - the Triple Splat punch at about 1 s;
  - the float, then the lift-away (y 0.320, +4.3°).
- **Capture:** `playtest_pop.jpg`, frozen 0.2 s into the pop: scale 1.10, title slam 1.14, tilted 3°.
