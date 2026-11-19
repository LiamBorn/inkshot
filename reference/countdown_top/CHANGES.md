# Final countdown under the leaderboard (WIP, 2026-10-07)

User request: the match's final countdown (`GameplayHUDScreen.Screen.Countdown`, driven by `MatchHud.Screens.HudCallouts`) sits at the top of the screen, right under the player scores, in front of any frame that pops up.

## What changed

- **Template:** `StarterGui.UI.GameplayHUDScreen.Screen.Countdown`
  - Position (0.5, 0.6898) → (0.5, 0.3513): centred, with its Ring starting 6 design px under Top.Roster (roster bottom y 280.7; ring 185.5 px tall; centre y 379.4).
  - ZIndex 3 → 10, above every other Screen child. The highest before was Callout at 5. The kill banner, call-outs and notification pill all pop up under it.
- **Spec:** `Tests.Hud.HudPolish.spec`, 613989110 → 58110760.
  - The countdown ring no longer has to clear the banner and call-out.
  - The "below the crosshair" check is replaced by three checks: centred under the roster, a gap of 0–10 px, and a ZIndex above every sibling.
- **Unchanged:** the code. HudCallouts only scales and shows the frame, and still counts the last 10 s (`HudCallouts.CountdownFrom = 10`).

## Checks

- Tests: Hud 163/1 (a DeathFlow timing flake that passes 3/3 alone), CrossPlatform 79/0.
- An Edit-mode preview screenshot shows the countdown over the kill banner, under the roster.

## Undo

Set the Countdown back to Position (0.5, 0.689814806) with ZIndex 3, and restore the spec's old lines (checksum 613989110).
