# Jump pads (2026-10-09)

User request: "Now make these jump pads work, when a user goes on them then the user will be launched up."

The pads are `ServerStorage.Maps.TestingMap.Interactables.JumpBoost` (6 Parts, 15 x 3 x 6, flush with the floor).
Their `Attachment` (12.7 studs above the centre) / `Attachment1` (1.5 above, i.e. just over the top face) + `Beam`
are only a vertical visual column, so they don't mark a landing spot. The map was **not changed**.

Geometry checked by raycasts on the live map:
- ground floor pads (top y 119.44): the deck next to each one is 30 studs higher (top 149.4, underside 143.4), its
  edge 9 studs from the pad centre along the pad's LookVector;
- raised pads (top 146.36): deck top 167.3 (+21) 9 studs along the LookVector, a ledge at 182 (+36) 16 studs to the side.
- Nothing is overhead within 100 studs of any pad top.

## Design

**Client-predicted launch, server sanctioned by geometry. No new remote.**

1. `MovementController` (client): at the start of every simulation step, if the motor is grounded and its ground probe's
   part is a jump pad (`JumpPads.IsPad`), it applies `MovementCore.ApplyImpulse` so the take-off speed replaces the
   vertical velocity. The core consumes the impulse in that same step: it leaves the ground at once with no coyote
   jump, and the run momentum is kept, so the player steers in the air as usual. It also sets `SuppressHardLanding`
   and fires `Jumped(false)`, so the jump sound and animation play. It doesn't launch while controls are locked
   (match phases, menus), while passive (server-scripted states, dead) or while admin-flying. `Cooldown` 0.3 s between
   launches. Landing back on the pad launches again (bounce); steer off to stop.
2. `MovementValidationService` (server): before each player sample is judged, the feet motion since that player's
   previous sample is tested against the active map's pads. Passing over a pad top (footprint + 4 studs, from 1.5 below
   to 3 above the top), or entering the pad's launch column from outside, calls `MovementValidator.GrantLaunch`. The
   column is footprint + 4, up to LaunchHeight + 10; the column entry covers a replication gap that skipped the take-off.
3. `MovementValidator.GrantLaunch(id, rise, speed, seconds, now)`: until the arc is back at the pad's height (+0.75 s):
   - the rise limit and the vertical teleport budget use the take-off speed (89.4 studs/s for 40 studs; the normal
     limit is 48);
   - the pad's horizontal push (0 by default) is added to the speed envelope;
   - Flight (hover) isn't judged. A 40-stud arc stays airborne for 1.74 s, above HoverTime 1.5.

   Every other check (speed, teleport, ink states, state requests) still runs. A respawn or server teleport (`Reset`)
   ends the grant. Hovering inside the column is not a new entry, so it can't be used to dodge the flight check.

Bots are server-simulated: they aren't launched and aren't judged. No bot code was touched.

Launch math lives in `JumpPads.RiseSpeedFor(height)`, which inverts MovementCore's gravity (Gravity 100, x0.82 inside
the 6.4 apex band). `JumpPads.FlightTime(rise)` covers falling (x1.2, apex band, terminal velocity). The spec checks
both against a MovementCore simulation at 30, 60 and 144 fps.

## Files

New:
- `ReplicatedStorage.Shared.Config.JumpPadConfig`: tunables (`new/JumpPadConfig.lua`)
- `ReplicatedStorage.Shared.Movement.JumpPads`: shared module (`new/JumpPads.lua`)
- `ServerStorage.Tests.Movement["JumpPads.spec"]`: 10 tests (`new/JumpPads.spec.lua`)

Edited (originals in `original/`, results in `new/`, unified diffs in `edits/*.diff`, exact anchor edits in
`edits/*_edits.py`, re-apply with `python3 edits/apply.py edits/X_edits.py original/X.lua new/X.lua`):
- `StarterPlayer.StarterPlayerScripts.Client.Controllers.MovementController`
  - header note, `require JumpPads`, `pad` state table, `tryPadLaunch`, the call before `current:Step`;
  - DevBridge "State" now carries `PadLaunches`.
  - Checksum (h*31+byte mod 2^32) 2245066880 -> 4093785931.
- `ServerScriptService.Server.Services.MovementValidationService`
  - header note, `require JumpPads`, `padFeet`, `notePads` before each player's `Observe`;
  - `padFeet` is cleared on spawn, removing and leave;
  - new `IsLaunching(id)`.
  - Checksum 77863490 -> 1453936231.
- `ServerScriptService.Server.Services.MovementValidationService.MovementValidator`
  - header note, Track fields `LaunchUntil`, `LaunchRise` and `LaunchSpeed`;
  - `GrantLaunch`, `IsLaunching` and `riseCap`;
  - `AllowedSpeed` adds the push; the teleport up budget and the rise check use `riseCap`;
  - Flight is skipped while launching, and `Reset` clears the grant.
  - Checksum 68654279 -> 2511828466.

## Tunables (`JumpPadConfig`)

| Key | Value | Meaning |
|---|---|---|
| `LaunchHeight` | 40 | studs the feet rise above the pad top (take-off 89.4 studs/s, airtime back to pad height 1.74 s) |
| `ForwardSpeed` | 0 | studs/s push along the pad's flat LookVector (all six TestingMap pads face the deck they serve) |
| `MinLaunchHeight` / `MaxLaunchHeight` | 1 / 200 | clamp for attribute values |
| `MaxForwardSpeed` | 120 | clamp |
| `Cooldown` | 0.3 s | between launches of the local character |
| `SuppressHardLanding` | true | the landing after a launch never hard-lands |
| `Validation.Margin` | 4 studs | added around the footprint on the server (replication lag) |
| `Validation.TouchDepth` / `TouchHeight` | 1.5 / 3 | the touch slab around the pad top |
| `Validation.ColumnExtra` | 10 | the launch column reaches LaunchHeight + this |
| `Validation.WindowSlack` | 0.75 s | added to the flight time for the grant |
| `Validation.RescanInterval` | 2 s | the server re-reads Workspace.ActiveMap's pads |

**Per-pad overrides:** number attributes `LaunchHeight` / `ForwardSpeed` on a pad part, or on its `JumpBoost` folder
(applies to every pad in it). For example, give the two ground-floor pads `ForwardSpeed = 12` to carry players onto
the 149 deck automatically.

**Map convention:** every BasePart child of `<map>.Interactables.JumpBoost`, or any BasePart tagged `JumpPad`.

## Verification

- Specs (Edit mode):
  - `Movement` 126 passed / 0 failed / 1 skipped, including the new `Movement/JumpPads` (10);
  - `Security` 71/0/3, `Squid` 71/0/2, `SuperJump` 94/0/2, `Admin` 391/0/1, `Characters` 138/0/1, `Contracts` 19/0/0;
  - `Maps` 81/1/1. The failure is pre-existing and unrelated: the TestingMap template has its own geometry errors
    (10 Geometry.SharedSidePlane, 12 Geometry.ZFighting and 1 Paint.UnsupportedShape cylinder).
- Live (my playtest on TestingMap, but the user was the one playing it; a server probe logged
  `MovementValidationService.Flagged` / `IsLaunching`). The client's DevBridge State counted `PadLaunches = 5`:

  | Launch | Pad | Take-off feet y | Server-seen apex | Landing |
  |---|---|---|---|---|
  | 1 | raised | 146.4 | **186.4** | 167.3 deck |
  | 2 | raised | (walked into the column) | 186.4 | still falling at feet y 142.6 when the grant ended |
  | 3 | raised | first seen 7 studs up (column-entry path) | 186.3 | 167.3 deck |
  | 4 | raised | | 186.3 | still falling at feet y 138.7 when the grant ended |
  | 5 | ground floor, pad 1 | 119.4 | **160.1** | **149.4 deck** |

  - Raised pads peaked at +40.0 (exact); the ground pad at +40.7 as seen by the server.
  - Grant windows lasted 2.7–3.4 s.
  - **Zero movement flags**, and the position was **trusted** every time.
  - The first scripted attempt failed because a server teleport put the character on floor its client hadn't streamed
    in yet; it fell into the KillVolume. That was the test harness, not the pads: stream first
    (`RequestStreamAroundAsync`), as AdminService's teleport does.
- In the first playtest's console there was one `Medium Weapon.Muzzle "origin 8.5 studs from the chest"` and one
  `Info Character.Transition Dead -> SquidSwimming`. They came while the user was playing right after my test
  teleport / death, and I didn't tie either to a pad launch.

## Not done / notes

- Bots don't use pads: no nav links, and BotService / Bots weren't touched. A bot walking over a pad is not launched.
- No new VFX/SFX beyond the normal jump sound and animation (`Jumped(false)`). The pad's existing Beam is the visual.
- The MapValidator still warns "Structure.UnknownChild Interactables" and "collidable part outside Geometry/Spawns"
  for the pads (pre-existing; the map wasn't restructured).
- Rojo/InkSync may overwrite these Studio-only edits: re-apply from `new/` (checksums above) or `edits/`.
