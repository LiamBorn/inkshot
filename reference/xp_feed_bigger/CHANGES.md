# Kill feed (XP Feed) a bit bigger — 2026-11-06

The user asked: "Make the kill feed a bit bigger. (The kill feed in the bottom middle, where it shows the
"eliminated player", "assisted", "dominating", and etc)"

That feed is the **XP Feed** (`Final.XPFeed`, `Screen.XPFeed` in `StarterGui.UI.GameplayHUDScreen`). It shows the
"[+75 Coins] Kill / Headshot / Dominating / Assist" lines under the crosshair, above the ability row. The bottom-left
player kill feed was not touched.

## What changed

- **x1.25 everything:** the words go from 21.5 to about 27 px at 1080p, and the icons, ink blots, kill streak,
  droplets and the gap between lines (35.5 → 44.4 px) all grow by the same amount.
- **Grows upward:** the growth is anchored on the newest line's bottom edge (x 945.65, y 827.1 at 1080p). Its bottom
  edge doesn't move, so nothing new sits on the ability cards below; the stack grows upward and evenly to both sides.
  A full 4-line stack now reaches about y 651 at 1080p, well clear of the crosshair.
- **Phones:** same x1.25. The touch offset (TouchDY) stays the same in screen px, so the feed still rides up with
  the touch ability row.
- **Coins:** the flying coins still leave the right line's number (`CoinOriginDesign` goes through the drawn box).

How the code does it (XP11 in the module header): every part is posed in a design box 1.25× smaller around that
anchor point (`DrawBox`), and the feed's frame draws it 1.25× bigger. The text size follows automatically (`_k`
includes Grow). `Inspect()` keeps `Box` as the template's design box and adds `DrawBox` and `Grow`.

## Switch / rollback

- `StarterGui.UI.GameplayHUDScreen.Screen.XPFeed` attribute **`Grow` = 1.25** (with a `GrowNote`). Set it to `1` for
  the old size, or any other value (clamped 0.25–4) to tune it. `XPFeed.Defaults.Grow` = 1.25 is used when the
  attribute is missing.
- Full code rollback: `code/before_XPFeed.lua` (the exact pre-change source).

## Checksums ((h*31 + byte) mod 2^32)

| Script | Before | After |
|---|---|---|
| `...MatchHud.Screens.GameplayHUDNew.Final.XPFeed` | 3732961252 (50917 B) | 386893762 (52324 B) |
| `ServerStorage.Tests.Hud["FinalXPFeed.spec"]` | 3729876794 (54325 B) | 3033027436 (56988 B) |

## Specs

- `FinalXPFeed.spec`:
  - XP6's shrink check now divides by `DrawBox.H`.
  - New case "XP11", comparing Grow 1.25 with Grow 1:
    - the design box is unchanged, and the draw box is 1/1.25 of it;
    - Scale is ×1.25, and TextPx = round(21.5 × Scale);
    - the newest line is 1.25× as tall, with the same bottom edge, still centred on x 945.65;
    - its width ratio is between 1.15 and 1.35;
    - the line step is 35.5 × 1.25.
- Results:
  - `Hud/FinalXPFeed`: 21 passed, 0 failed.
  - `Hud/`: 609 passed, 0 failed, 3 skipped. That is the 608 from earlier plus the new case.

## Look check (Edit-mode preview, not a live match)

- A copy of the live HUD template was placed in StarterGui, with the real module bound on it. It showed Kill,
  Headshot, Dominating and Assist lines, once at Grow 1.25 and once at Grow 1.
- Captures:
  - `captures/edit_preview_after_x1.25.jpg`
  - `captures/edit_preview_before.jpg`
  - `captures/before_after.jpg`
- The newest line's bottom edge measured 490.12 px in both, on the 1464 × 640 viewport. Line height went from 20.48
  to 25.6 px.
- The preview folder was deleted afterwards.
- Not seen in a live match yet. Studio was shared with busy sessions, so no playtest was taken.
