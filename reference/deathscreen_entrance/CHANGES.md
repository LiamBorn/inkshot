# Death screen card: animated entrance (WIP place, 2026-10-08)

User request: "Now when a user gets killed tween/animate the spectating UI".

The spectating UI is the splatted screen (`StarterGui.UI.SplattedScreen`, Figma DeathScreen) shown while the camera
spectates the killer.
- **Already animated:** the gooey border (the 2026-10-07 goo tween), the countdown's bump each second, and the
  "Respawn Now" pop.
- **Before this change, the card** sprang in as one block at 0.15 s (scale 0.4 → 1, −8° → 0°), and the hint
  faded in at 1.2 s.

## Now: part by part, as the goo opens

The goo is fully closed for 0.08 s, then the hole opens until about 0.43 s.

| Part | Starts | Length | Move |
|---|---|---|---|
| The jelly splat (`Splat`, `SplatOutline`, the three glosses, moved as one group) | 0.18 s | 0.6 s | Lands from 0 with a jelly wobble (overshoots to ~1.18, dips, settles) while turning −14° → 0°, about the splat's centre |
| The killer's name (`KillerName`) | 0.30 s | 0.42 s | Slams down from 1.9×, squashing a little under 1, tilting 6° → 0° |
| "SPLATTED BY" (`SplattedBy`) | 0.40 s | 0.5 s | Drops in from above (bouncing) and swings −16° → 0° |
| The droplet (`Droplet`) | 0.42 s | 0.45 s | Flicks out of the splat's centre to its spot, growing 0.2 → 1 |
| The avatar well (`AvatarWell`) | 0.50 s | 0.55 s | Rolls in from the left (turning −150° → 0°, 0.55 → 1×) |
| The countdown (`Countdown`) | 0.60 s | 0.55 s | Rolls in from the right (turning +150° → 0°) |
| "Respawn" (`RespawnLabel`) | 0.78 s | 0.4 s | Rises into place under the countdown, dimmed until Respawn Now as before |
| The Super Jump hint (`SuperJumpHint`) | 1.00 s | 0.5 s | Slides up from below, growing 0.9 → 1 |

Each part fades in over the start of its move. The whole entrance is done at 1.5 s.

**Idle, once in** (ramped in over 0.6 s, so nothing jumps):
- the splat breathes ±2 %;
- the name sways ±1.2°;
- "SPLATTED BY" sways ±1.5°;
- the droplet bobs;
- the two wells bob in opposite phase, and "Respawn" bobs with the countdown.

**Unchanged:**
- **Every new splat replays the entrance.** The goo border, drips, countdown bump, Respawn Now pop, key cap and
  respawn wipe are unchanged.
- **Reduced motion:** the same stagger plays as fades only, with no movement.
- **Group 310** (parked in Drafts) is unchanged.

## Scripts

| Script | Before | After |
|---|---|---|
| `MatchHud.Screens.SplattedScreen` | 3055104110 | 382944011 |
| `Tests.Hud.SplattedScreen.spec` | 3228873012 | 447522052 |

- **`SplattedScreen`:**
  - **New, pure:** `cardMotion(role, t, reduced)` returns Scale, X, Y, Rotation, Alpha and Travel; `entranceEnd()`
    returns 1.5 s.
  - **New constants:** `ENTRANCE` (start and length per role), `IDLE_RAMP`.
  - **`build`:** collects the card's parts with their roles and authored places, and gives each an `EnterScale`
    UIScale (`RespawnLabel` keeps its own `PromptScale` for the ready pop). It also records the splat's centre and
    the card's aspect (3.06), so the splat group turns without stretching.
  - **New `stepEntrance`:** places, turns, scales and fades each part from its authored place.
  - **`Step`:** the old whole-card spring (`CardScale`, Rotation) now runs only for Group 310. The Deathscreen hint
    uses `cardMotion("Hint")`.
  - **`stepPrompt`:** "Respawn" fades with its own entrance, still dimmed while waiting.
  - **`Inspect().Entered`:** true once the entrance has finished.
- **`SplattedScreen.spec`** (25 tests, 2 new):
  - **Unit:** the order of the parts, the moves (jelly overshoot, slam, wells from the sides, tag from above, hint
    from below, droplet from the splat), home with only a small idle once in, and reduced motion.
  - **On the template:** card hidden at 0.1 s; at 0.55 s the avatar well is off to the left and turned, the splat
    mid-wobble and the hint not yet shown; at 1.52 s every part is home, opaque and scaled 1; a new splat replays the
    entrance.

Local: `code/received` (before), `code/new` (after), `code/*.patch`, and `code/patch_entrance.py` (the exact-text
edits; re-run it on a re-synced source).

## Verified

- **Tests:** `Hud/SplattedScreen` 25 passed, `Hud` **193 passed**, 0 failed, `DeathFlow` 21 passed.
- **Playtest, a real splat** (a temporary server Script: `DamageService:ApplyDamage` 999 from enemy bot c7). The
  client logged the card every ~0.13 s (Studio ran at ~7 fps); times are from the card appearing:
  - **Splat:** 1.00 → 1.07 → 0.97 → 1.01 → 1, turning −9° → 0°.
  - **Name:** scale 1.90 (transparent) → 1.19 → 0.91 → 0.98 → 1.
  - **"SPLATTED BY":** y −0.041 → 0.124 → 0.167 (past its spot) → 0.139 (home), −21° → −5° (its authored tilt).
  - **Droplet:** x 0.475 (the splat's centre) → 0.195 → 0.228 (home).
  - **Avatar well:** x −0.050 → 0.102 → 0.090 (home), −150° → 0°, 0.55 → 1.06 → 1.
  - **Countdown:** x 1.008 → 0.856 → 0.868 (home), 150° → 0°.
  - **Hint:** shown at 0.87 s, y 0.965 → 0.936 → 0.940 (home).
  - **Idle:** afterwards the splat breathed 0.98–1.02 and the tag swayed −4° to −6°.
- **Capture:** `playtest_mid_entrance.jpg`, the DevBridge "Death" preview frozen 0.62 s in.
  - The splat, name and tag are in.
  - The avatar well is rolling in from the left (−65°).
  - The countdown is still fading in at the right.
  - "Respawn" and the hint are not in yet.
- **Settled frame:** `playtest_settled.jpg`, the "Death" preview frozen 2.6 s in (a later playtest).
  - Every part is back in its authored place.
  - "Respawn Now" is green, with its SPACE key cap on the countdown.
  - The hint is at the bottom, and the drips have grown.
