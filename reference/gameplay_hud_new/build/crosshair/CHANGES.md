# GameplayHUDNew build: crosshair session (2026-10-16)

The live per-weapon `CrosshairRig` now has the look from the user's RIVALS reference video (D23), recharge bubbles (D24)
and whole-rig hit colours (D22). The plan is in `../../PLAN.md` §6 M18, §7 "Crosshair" and D19 / D22 / D23 / D24. The
motion reference is `../../preview/src/xhair.js`, plus `renderCross` / `drawBubbles` / `HIT_LOOK` in `../../preview/src/hud.js`.
Squid tilt (±20° toward movement, with the gauge) and the six per-weapon shapes are unchanged.

## Scripts (checksum = `(h*31+byte) mod 2^32` over the whole Source)

| Script | Before | After |
|---|---|---|
| `ReplicatedStorage.Shared.Config.CrosshairConfig` | 6859 / 2690684550 | **10938 / 787893842** |
| `…UIController.MatchHud.Screens.CrosshairRig` | 44326 / 3424276879 | **57443 / 2596711576** |
| `ServerStorage.Tests.Hud.CrosshairRig.spec` | 29943 / 1812914437 | **50214 / 333515698** |

Exact copies are in `before/` and `after/`. All three were pushed with `ScriptEditorService:UpdateSourceAsync`. Before
the push I checked that each live checksum still matched my pulled copy; after the push I re-read them, and they match
`after/`.

## What changed

**D23, the reference video's look (`Switches.SoftEdge`)**
- The navy outline is replaced by a faint soft edge:
  - The back layer is `Look.Outline` = rgb(10, 14, 24), 0.7 px wider on each side (was 1.4).
  - At the default stroke setting it draws at `Look.Soft.Transparency` 0.74, i.e. about 26 % dark.
  - The gauge's edges are fainter still: bar 0.86, drop 0.84.
- The parts stay pure white. The sizes are unchanged.
- The sniper's "( )" brackets are 3.8 wide (was 2.8). Frame offsets are whole pixels, so they draw 3 px (was 2).
- The player's Stroke Transparency setting (SettingsConfig `CrosshairOutlineT`, default 0.2) still works:
  - `CrosshairRig.edgeTransparency` maps it piecewise-linearly.
  - 0 stays solid, its 0.2 default draws the soft 0.74, and 1 is invisible.
  - `Look.OutlineTransparency` stays 0.2 (the setting's default).
- With SoftEdge off, everything comes from `Look.Navy` (rgb(14, 22, 32), 1.4 px, 0.2, sniper 2.8). That is the
  2026-10-12 look exactly.

**D22, hit colours (`Switches.HitTint`)**
- `Hit(now, kind)` now also tints the whole crosshair, not just the ticks: every part, the dot, and the sniper's charge
  ring all take the colour.

  | Kind | Colour | Hold | Back over |
  |---|---|---|---|
  | `"hit"` | white | 0.1 s | 0.15 s |
  | `"head"` | #ffd23f | 0.25 s | 0.2 s |
  | `"kill"` | #ff3b3b | 0.45 s | 0.25 s |

- A new hit takes over only if:
  - the current colour's hold is over, or
  - the new one's priority is the same or higher (hit 1 < head 2 < kill 3).
- So a stronger colour is never cut short by a weaker hit.
- The ticks keep their white / gold / red and still mark every hit. The gauge keeps its ink.
- "head" is already a headshot or 60+ damage today: `MatchHud.heavyHit(zone, damage)` is `Zone == "Head" or damage >= 60`,
  sent through `GameplayScreen:OnHit(now, heavy)` and then `rig:Hit(now, "head")`. So **no GameplayScreen change was
  needed** and session hudnew-feedborder was not messaged. Blocked hits never call it (MatchHud skips `Blocked`).

**D24, recharge bubbles (`Switches.Bubbles`)**
- A pool of 18 bubbles is made with the rig, so a screen fade records them.
- **When they spawn.** While the gauge's share rises, the rig spawns about 15 bubbles a second. "Rises" means:
  - at least 0.02 per second;
  - it still counts for 0.2 s after the last rise.
  The gauge's share is the gun topping up after it stops firing, a reload, or the tank refilling while swimming. The rig
  detects this from `SetGauge`, so GameplayScreen needed no change.
- **What they look like.**
  - Colour: the gauge's colour, which is the team ink (D24 ★).
  - Size: 1.6–3.4 px radius, growing from ×0.6 to ×1.2.
  - Where: three quarters rise 10–22 px off the bar's filled part, and a quarter rise 9–14 px out of the drop.
  - Motion: they drift up to ±3.5 px and wobble 1.1 px.
  - Life: 0.5–0.8 s, then a 0.12 s white ring pop.
  They turn with the rig's squid tilt.
- **When there are none:**
  - when the share is full (≥ 0.995);
  - when the gauge is under 0.3 shown;
  - for 0.35 s after a gun switch (the share eases to the new gun's);
  - with reduced motion;
  - while a UiScreens fade owns the screen (`still`).
- A shot clears them at once, like the old tank's bubbles (10-08). `Reset` clears them too.
- `Inspect()` now also returns `Color`, `Tint {Kind, Amount}`, `SoftEdge`, `Bubbles`, `BubblesMade` and `Refilling`.

## Rollback

There are two ways to turn a piece off, each independent:
- Set `CrosshairConfig.Switches.SoftEdge / Bubbles / HitTint` to `false`.
- Live, with no code edit: set an attribute of the same name to `false` on the `CrosshairRig` module (`tools/rollback.lua`)
  or on the template's `Screen.Crosshair`.

For a full code revert, push `before/*.lua` back.

The older rollback still stands: `CrosshairStyle = "Classic"` on the template's Crosshair brings back the old reticle
and tank.

## Specs (filtered, Edit mode, FreshRequire)

| Filter | Result |
|---|---|
| `Hud/CrosshairRig` (11 new tests: look, Stroke mapping, SoftEdge switch, tint and priority, HitTint switch, bubbles: rate and colour, rise and pop, turn, none-cases, pool and Reset) | **32 passed, 0 failed** (first run against the local files through a pre-seeded loader, `tools/seeded_run.lua`; again after the push) |
| `lays the new parts out clear of the HUD` (HudPolish: the gauge rect uses `Look.OutlineWidth`) | 1 passed |
| `Hud/CrosshairSettings` (live, **not my file**) | 17 passed, **2 failed**: both pin the old 0.2 navy back layer (`back.BackgroundTransparency ≈ 0.2`, and Stroke Transparency 0.5 → 0.5). The soft edge draws 0.74 and 0.8375 now, which is intended. |
| `Hud/CrosshairSettings` with `proposed/CrosshairSettings.spec.lua` seeded | **19 passed, 0 failed** |

**CrosshairSettings.spec needs one small patch.** It has no owner in CONTRACT.md, so I didn't push it.
- The patch (5 lines, ready in `proposed/`) adds a local `edge(v)` built from `CrosshairRig.edgeTransparency` and the
  SoftEdge switch, and uses it in the two failing tests.
- Push it with `tools/push_settings_spec.lua`. It refuses to push if the live spec changed from 29024 / 558299207. Result:
  29437 / 2360355356.

## Visual check (Edit mode)

Six rigs were drawn into a temporary ScreenGui under CoreGui (removed afterwards; the place was not touched). I checked:
- the soft edge on a near-white floor;
- head (yellow) and kill (red) tints over the whole crosshair, with the ticks;
- the 3.8 brackets;
- the bubbles at 4× zoom (ink bodies, white rim and highlight, the pop ring, rising off the bar and out of the drop);
- the squid tilt with bubbles.

No playtest was run, per the contract.

## For the lead

- The rig only hears hits, shots and splats through `MatchHud.hudFeedback`. That only runs while the bound
  `GameplayHUDScreen` has `Redesign = true` (`redesignOn`). The new GameplayHUDNew template must keep that attribute, or
  the tint and ticks stay off.
- Apply (or OK me to apply) the CrosshairSettings.spec patch above before the full suite.
