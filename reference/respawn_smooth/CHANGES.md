# Smoother respawn transition (WIP place, 2026-10-08)

User request: "Make the respawn transition tween smoother too".

The respawn transition is `Client.UI.GooWipe`, the player's own ink on the InkSplatterScreen (built 2026-10-07; see
`../deathscreen_goo/CHANGES.md`, "Respawn transition like the video").

## What jumped, and what it does now

| Moment | Before | Now |
|---|---|---|
| The cover | The ink flipped onto the whole screen in one frame. | **The ink closes in** from past the screen's corners onto the glow dot over `Close` 0.25 s, fast while still off screen and easing to a stop on the dot (`closeDiameter`, ease-out cubic). The wipe counts as covered (and the swap may happen) only once it has closed. |
| The dot | Swelled 0.03 → 0.06 of the width with an ease-out, starting at full speed. | Swells with a smoothstep, starting from rest where the close stopped. |
| The reveal | Jumped straight to a steady 0.55 widths in 0.42 s, then sped up (u⁴). | **Opens from rest and speeds up the whole way**: `0.55·u² + 0.45·u⁴` over `Reveal` **0.6 s**. About 0.3 of the width halfway, past the corners at the end. |
| The glow | Breathed while covered, then faded linearly from a fixed 0.9 at the release. | Keeps breathing through the reveal and fades with a smoothstep (to 20 %), so there's no step at the release. |

**Timing kept:**
- **Timer respawn:** `GooWipe.CoverLead` grew by the close (0.2 → 0.45 s), so the cover is still complete just
  before the timer's respawn.
- **RESPAWN NOW** still starts the cover at the press.
- **Hold** (the least time covered) now counts from the end of the close.

**Reduced motion:** the cover fades in over `Close` instead of closing, and fades out on release (as before).

**Phases:** the handle has a new phase, `"Closing"`, before `"Covered"`. Nothing outside the spec reads it, and
RespawnFlow waits on `IsCovered()`.

## Scripts

| Script | Before | After |
|---|---|---|
| `StarterPlayerScripts.Client.UI.GooWipe` | 1187486298 | 3007284266 |
| `Tests.UIKit.GooWipe.spec` | 892712891 | 4291017317 |

- **`GooWipe`:**
  - **New:** `Close`, `RevealEase`, `closeDiameter(t, from)`, and `_closeFrom` (the clear diameter at `Play`).
  - **Changed:** `coverDiameter` (smoothstep), `revealDiameter` (from rest), `Reveal` 0.6, `CoverLead = 0.2 + Close`,
    `Release` (`Hold` counts after the close), `GetPhase` (`"Closing"`).
  - **`StepAt`:** has the closing branch, the reduced-motion fade-in, and the breathing glow through the reveal.
- **`GooWipe.spec`** (6 tests, 1 new):
  - **New:** the close eases onto the dot with no jolt, and the swell starts from rest.
  - **Reveal:** it starts from rest and speeds up all the way.
  - **Template:** it closes first; it is covered, firing `Covered` once, only at `Close`.
  - **Hold:** counts after the close.

Local: `code/received` (before), `code/new` (after), `code/*.patch`, and `code/patch_smooth.py` (the exact-text
edits).

## Verified

- **Tests:** `UIKit/GooWipe` **6 passed**, `DeathFlow` 21, `UIKit/InkSplatter` 13 and `Hud/SplattedScreen` 25 passed,
  0 failed.
- **Edit-mode run** (a non-Archivable copy of the live InkSplatterScreen in StarterGui, stepped by hand at 60 fps,
  1918 × 1080). The hole's diameter in screen widths, every 0.05 s:

  | Phase | Diameters |
  |---|---|
  | Closing | 1.483 → 0.774 → 0.344 → 0.123 → 0.042 |
  | Covered | 0.030 → 0.032 → 0.036 → 0.042 (released at 0.45 s) |
  | Clearing | 0.047 → 0.064 → 0.094 → 0.138 → 0.199 → 0.280 → 0.387 → 0.522 → 0.693 → 0.905 → 1.166 → done |

  No step anywhere: the close decelerates onto the dot, and the reveal starts from rest and accelerates.
- **Mid-close frame:** `preview_mid_close.jpg`, the same copy stepped to 0.08 s. The blue ink closes in from the
  edges as a soft blob around the opening. The glow comes in only near the end of the close.
- **Playtest, a real respawn** (CaptureTheFlag on TestArena; the player was splatted by a temporary server Script
  calling `DamageService:ApplyDamage` from an enemy bot; RespawnAt = 5 s after the splat). A client logger read the
  wipe's hole every frame (Studio drew ~15 fps):

  | Time after the splat | Hole diameter (screen widths) |
  |---|---|
  | 4.52 → 4.72 s, the close (the timer's cover, 0.45 s lead) | 0.642 → 0.180 → 0.044 → 0.030 |
  | 4.78 → 6.62 s, the dot while the server respawned the player | 0.034 → 0.041 → 0.058 → 0.060 |
  | from 6.62 s (alive), the reveal | 0.060 → 0.200 → 0.419 → 0.710 → 1.060 → done |

  The reveal started from rest and sped up, and the close settled onto the dot without a step.
- **Seen in that playtest, not part of this change:** the death screen didn't show for those splats. The client
  logged "[MatchHud] SplattedScreen is not available; that part of the HUD is off" before "[UiScreens] bound 14
  designer screen(s)": a boot race in `MatchHud._bindScreens` / `UiScreens:WaitFor` on a slow boot. It showed in the
  earlier playtests today. A separate task was suggested to fix it (bind the screen late instead of switching it
  off).
