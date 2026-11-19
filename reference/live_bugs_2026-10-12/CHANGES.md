# Live-game bugs, 2026-10-12 (WIP place)

The user asked: "Please fix these bugs when WIP gets published to roblox:
1. Crosshair shifting right and left when in squid mode
2. Full death animation playing: dripping effects, respawning animation".

## Root causes

### 2. Death animation cut short in the published game: Roblox's Reduce Motion setting

- The user's **Roblox Player** has Reduce Motion on: `~/Library/Roblox/GlobalBasicSettings_13.xml` has
  `<bool name="ReducedMotion">true</bool>` (and PreferredTransparency 0.6).
- **Studio** has it off: `GlobalBasicSettings_13_Studio.xml` has `ReducedMotion` false.
  That is why the full animation plays in Studio playtests but not in the live game.
- `UiFx.IsReducedMotion()` reads `GuiService.ReducedMotionEnabled`, and with it on:
  - **SplattedScreen:** no ink hit, no dripping drips (they "hang as drawn"), no droplets, and the card only fades
    in.
  - **SplatWipe:** the respawn wipe is a 0.48 s backdrop fade, with no splats and no splat-shaped hole.
- The live Player logs (`~/Library/Logs/Roblox/*Player*_last.log`, `FLog::CreatorOutput`) show no script errors.
  So it was this setting, not a crash.

### 1. Crosshair flips left/right while swimming: the squid tilt took its side from the camera's turn

- `CrosshairRig` `Sim.step` picked the tilt side from sideways movement (A/D, |X| > 0.3).
- Failing that, it used the camera's turn rate (> 45 °/s, `CrosshairConfig.Motion.SideTurn`) while moving straight.
- Steering with the mouse while swimming forward crosses 45 °/s all the time, in both directions. The rig snaps
  across in 0.05 s, so the crosshair and its gauge flipped between +20° and −20° with every change of turn direction.
- The 2026-10-12 live check only pressed A/D, so this was never seen.

## Changes (checksums: `(h*31+byte) mod 2^32`)

| Script | Before | After | What |
|---|---|---|---|
| `ReplicatedStorage.Shared.Config.CrosshairConfig` | 434408974 | 2690684550 | `Motion.SideTurn` removed (comment) |
| `…UIController.MatchHud.Screens.CrosshairRig` | 2531455929 | 765112847 | the side comes from sideways movement only; YawRate ignored |
| `…UIController.MatchHud.Screens.SplattedScreen` | 1529988133 | 1200720383 | `reducedFor(view)`: Reduce Motion is ignored when the screen says `FullMotion` |
| `StarterPlayerScripts.Client.UI.SplatWipe` | 1587836388 | 1457521332 | `reducedFor(view)`: the same, read from `Screen.SplatWipe` |
| `ServerStorage.Tests.Hud.CrosshairRig.spec` | 508173500 | 448268238 | camera turns (±300 °/s flipping) keep the side; sideways movement still picks it |
| `ServerStorage.Tests.Hud.SplattedScreen.spec` | 774333775 | 718743976 | new: Reduce Motion forced on, then drops still fall; `FullMotion = false` means none fall |
| `ServerStorage.Tests.UIKit.SplatWipe.spec` | 3454423776 | 2987819963 | new: Reduce Motion forced on, then the splats still land and it covers at `coverTime()`; `FullMotion = false` gives a fade |

**Template attributes** (new):
- `StarterGui.UI.SplattedScreen`: `FullMotion = true`.
- `StarterGui.UI.InkSplatterScreen.Screen.SplatWipe`: `FullMotion = true`. This also covers the lobby SPAWN and
  match-end wipes, which use the same SplatWipe.

Before and after copies are in `before/` and `after/`. In `before/`, `*_spec.lua` are the specs.

**Not changed:**
- MatchHud still computes `YawRate` and GameplayScreen still passes it. The rig ignores it now.
- These hot shared files were left alone.

## Tests

- **Filtered runs:**
  - Hud/CrosshairRig 21/0/0
  - Hud/SplattedScreen 33/0/0 (+1)
  - UIKit/SplatWipe 6/0/0 (+1)
  - Hud/DeathFlow 25/0/0
  - Hud/RespawnGrace 6/0/0
  - UIKit/GooWipe 6/0/0
- **Full suite (Edit mode, Studio drawing):** TESTS FAILED: 4904 passed, 1 failed, 92 skipped (85 s).
  - The one failure is the TestingMap map validation (23 authoring errors), which was already failing.

## Rollback

- **Death screen / wipe:** set `FullMotion = false` on either template. Reduce Motion is then honoured again.
- **Crosshair:** restore `before/CrosshairRig.lua` and `before/CrosshairConfig.lua`, plus `before/CrosshairRig_spec.lua`.

## Still reduced in the live game for Reduce Motion players (not changed, the user's call)

UiFx.IsReducedMotion also tones down:
- the loading screen;
- HUD motion (HudMotion, call-outs, kill banner, combat text, ability bar, score splats);
- results and judging, map voting;
- the lobby (drips, shine, showroom);
- screen transitions (Pop / Slide become Fade);
- the crosshair's squid tilt (none at all).

A game-wide switch would be one line in `UiFx.IsReducedMotion`. Or turn Reduce Motion off in the Roblox
settings (in-game menu, Settings, Reduce Motion) to see the game as it is in Studio.

## Live checks owed

- After publishing:
  - die in a live match with Reduce Motion still on: drips drip, droplets fly, the respawn splat wipe plays;
  - swim with W while steering with the mouse: the crosshair stays tilted to one side;
  - A/D still snap it across.
- Note: with Reduce Motion on, the crosshair never tilts at all (by design, D9).
