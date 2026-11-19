# Teammates' health bars (WIP place, 2026-10-10)

## The request

> Make it so that a user can also see there teammates health as well

The user's answers:

| Question | Answer |
|---|---|
| Where | **Over their heads**: the same bar as the enemy one, in the team's ink |
| When | **Only when hurt**: shown while the teammate is below full health, hidden again once they heal up |
| Walls | **Hide behind walls**, like the enemy bars |

## What it does

- A teammate below full health (HP / MaxHP under `EnemyBars.TeamFullAt` 0.995) gets the enemy bar's capsule over
  their head with their name. The **fill is painted in the team's ink**: light top → the ink → a darker bottom, like
  the authored salmon's shading. The hit line's glow is the ink toward white.
- A hit drains, ghosts and flashes exactly like an enemy's. Healing back to full shrinks the bar away.
- **The same visibility rules as the enemies' bars:**
  - alive and present;
  - on screen and within `MaxDistance` (150 studs);
  - not swimming hidden in ink;
  - **a wall between the viewer and the teammate hides it** (the line-of-sight ray against `Workspace.ActiveMap`);
  - hidden with the HUD (map open, menus, death screen).
- Teammates are never "aimed at". At most `EnemyBars.TeamMax` (9) at once, the most hurt first.
- Enemy bars are unchanged. Teammates' bars are a separate pool, so they never take an enemy's bar slot.
- Look: the same template, `GameplayHUDScreen.Screen.EnemyHealthbar`, edited in Studio for both. The ink is applied
  at runtime.

## Scripts

| Script | Before → after | What |
|---|---|---|
| `MatchHud.Screens.EnemyBars` | 2632587241 → 1547794875 | the teammates' pool. Hurt teammates are collected in the same visibility loop; bars are "TeamBar" N in the same `EnemyHealthbars` folder; `paint(bar, ink)`; the assignment + animation code moved unchanged into `stepBars(bars, wanted, max, kind)` and serves both pools; `Hide` / `Destroy` cover both; `Inspect().Team` (each with its `Tint`) |
| `UIController.MatchHud` | 1061610092 → 1124667191 | header comment only (EnemyBars is stepped as before) |
| `Tests.Hud.HudPolish.spec` | 3013128086 → 1233814638 | new case: no bar at full health; hurt teammates 3 and 5 at 0.30 / 0.75 in the team's ink, named, never as enemy bars; 5 heals → only 3; a wall (a temporary `ActiveMap`, only when none is loaded) hides 3, removing it brings it back; Hide drops all |

`code/`: `received/`, `before/`, the pushed files, `patch_bars.py`, `patch_spec.py`, `push.lua`, `checksums.json`.

## Verified

- `Hud/` specs: 198 passed, 0 failed, 3 skipped. The new case reached its checks (Edit's viewport is 1919×1080); no
  temporary parts were left in the Workspace.
- A direct Studio run with lime vs magenta teams:
  - no team bars at full health;
  - after the hits, TeamBar1 / TeamBar2 for P3 (0.30) and P5 (0.75), tint = the lime ink;
  - the enemy P2's bar is unchanged (no tint).
- **Full suite: 4225 passed, 3 failed, 91 skipped.**
  - One failure is the TestingMap map validation, which also failed before this work.
  - Two are `UIKit/UiPreload` retry-timing cases (another session's preloading work). They failed because a
    playtest started 14 s before the run ended; run alone, UiPreload passes 6/6 and HudPolish passes 19/19.
- **Not done:**
  - A live look in a playtest.
  - A screenshot: `preview_bars.lua` builds the scene in front of the edit camera, but both captures came back as
    Studio's blank background (the 3D viewport wasn't the visible tab).

## Roll back

Push `code/before/*.lua` where the live checksum is still the "after" above. For a softer switch-off, set
`EnemyBars.TeamMax = 0`.
