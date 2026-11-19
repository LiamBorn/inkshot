# Kill feed pills slide in smoother (WIP place, 2026-10-08)

User request: "Make the kill feed pills slide in smoother".

## Before

`GameplayScreen._layoutFeed` moved the pills with TweenService:
- **In:** 0.25 s, Quint-out from one feed width to the right. Quint-out covers about 30 % of the distance in the very
  first frame, so a pill snapped in.
- **Down a slot:** each new kill restarted the older pills' tweens from zero speed, which showed as a hitch.
- **Out:** 0.25 s, Quad-in to the right.

## Now: critically damped springs, stepped every frame (`_stepFeed`, from `Step`)

| Pill | Motion |
|---|---|
| New | Starts **from rest** 1.1 feed widths to the right (past the screen's edge) and glides in: about 10 px in the first frame, most of the way in 0.2 s, settled in about 0.45 s. It never goes past its place (no bounce). |
| Older ones | Glide down a slot on the same spring. A kill arriving mid-move keeps their speed: the spring carries its velocity, with no restart. |
| Leaving | Eases out to the right, then speeds off; it's hidden once past the screen's edge (about 0.17 s). |

- **Pure spring:** `GameplayScreen.feedSpring(x, v, target, rate, dt)`, exact for any frame time, so a hitch doesn't
  change the path.
- **Constants:** `FEED_SPRING` 14 /s, `FEED_ENTER_FROM` 1.1, `FEED_EXIT_TO` 1.6, `FEED_EXIT_HIDE` 1.1.
- **Row reuse:** a new kill takes a hidden row first, so a pill still sliding out keeps sliding.
- **Reduced motion:** pills appear and move at once, as before.
- **Removed:** `FEED_SLIDE` and the `TweenService` local (no longer used).

## Scripts

| Script | Before | After |
|---|---|---|
| `MatchHud.Screens.GameplayScreen` | 1853056544 | 458180562 |
| `Tests.Hud.HudScreens.spec` | 3338504036 | 3332976992 |

- **Feed-pill test:** it now steps the screen's frames instead of probing TweenService. Both pills reach their slots
  and are slid in, checked every run (not only while Studio draws).
- **New test:**
  - the spring starts from rest, never overshoots, settles in about 0.5 s, and gives the same result for one big
    step as for many small ones;
  - on the template, a new pill starts past the edge and glides in monotonically;
  - a second kill makes the first pill glide down over several frames.

Local: `code/received`, `code/new`, `code/*.patch`, `code/patch_slide.py`.

## Verified

- **Tests:** Hud **198 passed**, 0 failed, 3 skipped.
- **Not watched in a playtest yet:** other sessions were testing. The spec drives the real screen on the template
  frame by frame.
