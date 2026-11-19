# No "+1p" by the crosshair after a splat (WIP place, 2026-10-10)

## The user's request

> Remove the "+1" next to the enemy after they get killed. Have it only show the "+ ...." on the side of the screen.

## What it was

When the viewer's match score grew, `MatchHud._onEvent` ("MatchScoreUpdated") called
`GameplayScreen:ShowPoints(gain)`. That pops `GameplayHUDScreen.Screen.Crosshair.Points` ("+Np") beside the
crosshair for 1.1 s. In Team Deathmatch a splat is +1 score, so every splat showed "+1p" right next to the
enemy the player was aiming at.

The "+..." on the side is the points feed: `CombatTextScreen.Screen.PointsFeed`, fed by
`CombatText:OnKill` / `OnAssist` ("+5p Eliminated <name>", "+3p Headshot", ...). It is unchanged.

## Change

| Script | Before | After | What |
|---|---|---|---|
| `StarterPlayerScripts.Client.Controllers.UIController.MatchHud` | 3491650940 | 901833895 | The `MatchScoreUpdated` branch no longer calls `ShowPoints`; it only has a comment. |

The checksum is `(h*31 + byte) mod 2^32` over the source.

Left alone:
- `GameplayScreen.ShowPoints` still exists, but nothing calls it now.
- The `Crosshair.Points` template stays, hidden at build. `InkWarning` copies its label's style.
- Team scores still reach the store through `Bindings`.

Local copies are in `code/`: `MatchHud.before.lua` and `MatchHud.after.lua`.

**Rollback:** put the old branch back. It is in `MatchHud.before.lua`, lines 1254-1261.

## Checks

- The edit was applied only after the script's checksum still matched the patched copy, then compiled. It went in as
  one UpdateSourceAsync. TryBeginRecording returned nil, so there is no undo step.
- Hud specs: 219 passed, 0 failed, 3 skipped.
- Not playtested live: another session was using Studio for playtests.
- The side feed is `CombatTextScreen.Screen.PointsFeed`, at scale (0.687, 0.541), right of centre.
