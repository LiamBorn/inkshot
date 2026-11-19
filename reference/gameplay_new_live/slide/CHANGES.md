# Slide (GameplayNew D8): LIVE in WIP, 2026-10-14

Part of the GameplayNew HUD build (plan: `reference/gameplay_new/PLAN.md`, decision D8 ★A). The coordinator owns the HUD
(the C cap, its cooldown, the button). This session built the mechanic, the server grant, the look and the spec.
Everything was installed in the coordinator's Edit-mode window (playtest lock held by "gameplay-new").
**No playtest was run.** The live checks owed are listed at the end.

## The rules (as built)

| Rule | Value | Where |
|---|---|---|
| Who can slide | kid form, on the ground, moving (move input ≥ 0.2), controls free, no dodge roll, no squid input, not admin-flying, no server-owned state | `Slide.WhyNotStart` |
| Enemy ink | no slide on enemy ink, and running onto it ends one (`AllowOnEnemyInk = false`) | config |
| Burst | 0.45 s; starts at ×1.6 the run top speed (24 → **38.4 studs/s**), linear back to ×1 (`DecayPower = 1`) | `Slide.SpeedScale` |
| Extra distance over running | ~3.2 studs (spec: between 2 and 5 at 30 / 60 / 144 fps) | spec |
| Direction | along the move input; it steers at the run turn rate; it keeps going if the stick is released; pulling back against it ends it | `MovementController` stepSlide |
| Firing | allowed; the slide runs on the run speed (`MoveSpeed = nil`), and the brake takes the weapon speed back afterwards | |
| Ends early | squid input, a jump, leaving the ground (off a ledge), enemy ink, a dodge roll, locked controls, server-owned states (death, super jump, specials), admin fly, pulling back, or the character going away | `Slide.WhyEnd` |
| Cooldown | 1.6 s from one start to the next (`GetSlideCooldown`) | |
| Camera | dips 1 stud: in over 0.08 s, out over 0.25 s after the slide, smoothed further by the camera's own pivot springs | `CameraController:SetSubjectFeetOffset` |
| Admin speed | multiplies the slide too | |
| Bots | never slide | |

**How it moves the character.** `TrySlide` applies one flat impulse to `StartVelocity` (it stays grounded). Then, for
0.45 s, every MovementController step sets:
- `DriverInput.SpeedScale = Slide.SpeedScale(t)` (× the admin scale),
- `MoveSpeed = nil`,
- `Move` = the slide direction.

The existing GroundModel brakes the speed down along the decaying target. The shared MovementCore was not edited: the
dodge-roll path decays to 0 and forces kid form, so it doesn't fit "decay back to normal, squid ends it".

## Public API (MovementController)

```lua
MovementController:TrySlide(): boolean              -- true = a slide started
MovementController:GetSlideCooldown(): (number, number) -- remaining, total (1.6)
MovementController:IsSliding(): boolean
MovementController.SlideChanged: Signal<(sliding: boolean)> -- true at the start, false at the end
```

**Input.** It connects `InputController.SlidePressed` at Start. The input session has added it, and the coordinator's
MatchHud fires it from the SLIDE button. The fallback `KeyCode.C` listener (`SlideConfig.FallbackKey`) is only bound
when that signal doesn't exist, so today it is **not** bound.

**DevBridge (Studio).**
- `MovementController.DevBridge:Invoke("Slide")` calls `TrySlide`.
- `Invoke("State").Slide` returns `{ Enabled, Active, Elapsed, Scale, ReadyIn, Count, LastEnd, LastRefusal, Dip, Input }`.

## Server / anti-cheat

- **The remote.** `RequestSlide` is a c2s remote:
  - payload `ClientReady` (an empty table), validated by `Slide.validateRequest`, which is closed: no extra fields;
  - owner `MovementValidationService`;
  - rate limit burst 4, 2 per second;
  - no result words in the name.
- **The grant.** `MovementValidationService` (`onSlideRequest`) grants when the server state is a kid one (KidGround, or
  KidAir because the replicated state trails a landing) and the last grant is at least `Server.Cooldown` (1.3 s) old.
  Refusals are silent.
- **What the grant does.** `MovementValidator.GrantSlide(id, 38.4, 1.25 s, now)` raises `AllowedSpeed` to at least
  38.4 until the grant ends. The short speed window (limit 38.4×1.3+6 = 55.9) and `GetSpeedEnvelope` (SpecialService)
  allow the burst.
- **What it leaves out.** The 2 s sustained-speed cap and the envelope carried into the air ignore the grant
  (`allowedWithoutSlide`), so grants chained every server cooldown can't lift the long-run limit. The spec shows a
  steady ×1.6 cheat with chained grants is still pulled back.
- **Timing.** `Reset` (respawn, server teleport) ends a grant. The grant (1.25 s) is shorter than the server cooldown
  (1.3 s), so grants never overlap.
- **Without the grant.** A real slide (~30.5 studs/s averaged over 0.5 s) is already under the normal 37.2 limit. The
  grant covers lag bunching, for example a burst held at ×1.6 for 0.6 s, which the spec shows is reported without the
  grant and not with it.
- **New public method:** `MovementValidationService:IsSliding(id)`.

## Look

- **FXController,** on `SlideChanged(true)`:
  - a speed-line burst (`SpeedLines:Burst(0.6)`; the squid whoosh is 0.4);
  - an ink kick at the feet in the player's ink (the `JumpSplash` recipe at scale 0.8);
  - a trace entry "Slide".
- **Inline handler.** FXController's top level was already at Luau's 200-local limit, so the handler is an inline
  function in `Start` that requires SlideConfig inside it.
- **Pose: PuppetAnimator action `"Slide" { Active }`.** FXController sends it for the local player's puppet. It makes a
  low skid:
  - the gait, lean and footsteps see the speed fade out (the legs stop striding);
  - `Kid.Crouch` = 1 × the landing crouch's pelvis drop (0.62 studs);
  - the body leans back 0.12 rad;
  - it blends at rate 18/s;
  - it ends in the air or when the kid can no longer fire.
- **Third person only for now.** Other players don't see the pose yet (no replication; see follow-ups).

## Files

**New** (whole files in `new/` and `after/`):

| Path | Checksum |
|---|---|
| `ReplicatedStorage.Shared.Config.SlideConfig` (attribute `Enabled = true`) | 243899230 |
| `ReplicatedStorage.Shared.Movement.Slide` (pure rules; client and server) | 2335681089 |
| `ServerStorage.Tests.Movement["Slide.spec"]` (15 tests) | 644457553 |

**Edited** (exact-string hunks: `edits/*.py`; unified diffs: `diffs/`; full copies: `before/`, `after/`):

| Script | Before → after | Hunks |
|---|---|---|
| `StarterPlayer…Controllers.MovementController` | 1857017211 → 1874578293 | 14 |
| `…MovementController.TestHooks` (optional `commands` arg for "Slide") | 2738859364 → 3163794147 | 3 |
| `…Controllers.FXController` | 2814836228 → 1379175978 | 2 kept (header line + inline handler) |
| `ReplicatedStorage.Shared.Characters.PuppetAnimator` | 3427079818 (after the melee session's edit) → 991824471 | 11 |
| `ReplicatedStorage.Shared.Networking.Remotes` (+ `RequestSlide`) | → 2677116753 | 1 |
| `ServerScriptService.Server.Services.MovementValidationService` | 3090966116 → 582165002 | 7 |
| `…MovementValidationService.MovementValidator` | 3190367297 → 742459240 | 8 |
| `ServerStorage.Tests.QA.Integration["RemoteFuzz.spec"]` (+ `TEMPLATES.RequestSlide = READY_SHAPE`) | 2243693074 → 25913599 | 1 |

**Notes on the edits:**
- **Remotes and RemoteFuzz:** the before/after copies also hold the emote and melee sessions' lines. Mine are only the
  `RequestSlide` lines.
- **RemoteFuzz:** it has a dot in its name, so `multi_edit` can't address it. The single hunk was applied with
  `ScriptEditorService:UpdateSourceAsync`, guarded by the checksum read just before.
- **FXController:** briefly failed to compile ("Out of local registers") between two of my edits, in Edit mode only and
  with no playtest running. It was fixed at once by inlining the handler.

**Tools:**
- `tools/pull.lua`: posts sources plus checksums to `tools/recv.py` (127.0.0.1:8872);
- `tools/cks.py`: computes the same checksum locally;
- `tools/rollback.lua`.

## Specs run (Edit mode, filtered)

| Filter | Result |
|---|---|
| `Movement` (incl. new `Movement/Slide` 15/0/0, MovementValidator, JumpPads, LagStalls) | **173 / 0 / 1** |
| `Damage/NoClientDamage` | 3 / 0 / 0 |
| `Security` | 83 / 0 / 3 |
| `Core/Contracts` | 10 / 0 / 0 |
| `Foundation/Net` | 34 / 0 / 0 |
| `Admin/MovementExempt` | 10 / 0 / 0 |
| `Squid` | 74 / 0 / 3 |
| `Characters` (PuppetAnimator) | 204 / 0 / 1 |
| `AudioFX` (FXController, SpeedLines) | 174 / 0 / 1 |
| `UIKit/Contracts` | 9 / 0 / 0 |
| `SuperJump` | 102 / 0 / 2 |
| `QA/Integration/RemoteFuzz` | skipped (needs a playtest) |

A static check after all three sessions' edits found that every client→server remote has a fuzz template.

## Rollback

- **Live switch:** `tools/rollback.lua` sets the attribute `Enabled = false` on
  `ReplicatedStorage.Shared.Config.SlideConfig`. No slide starts (refusal "Disabled") and the server grants none. Set it
  back to `true` to re-enable.
- **Code:** the hunks are additive. To remove them, re-apply `before/` for the slide-only files (MovementController,
  TestHooks, MovementValidator, MovementValidationService). Then delete the `RequestSlide` lines in Remotes and
  RemoteFuzz, the slide hunks in FXController and PuppetAnimator, and the three new modules. Shared files now also hold
  sibling edits, so don't restore their whole `before/` copies.
- **Rojo / InkSync:** a sync may overwrite these Studio-only edits. Re-apply from `after/` (checksums above) or
  `edits/`.

## Live checks owed (the coordinator runs playtests)

1. **A slide works.** In a match: press C or the SLIDE button (or `MovementController.DevBridge:Invoke("Slide")` while
   moving with `Invoke("Override", { Move = … })`).
   - `State.Slide.Count` goes up and `LastEnd` = "Done".
   - Speed peaks at about 38 and returns to about 24.
   - Speed lines burst, the ink kick shows at the feet, and the camera dips and comes back.
2. **Refusals.** Standing still gives "Still"; in squid form, "Form"; in the air, "Air"; within 1.6 s, "Cooldown".
3. **Early ends.** Squid mid-slide gives `LastEnd` "Squid"; a jump gives "Jump"; running off a ledge gives "Air";
   being splatted gives "Passive" or "NoCharacter".
4. **Firing while sliding** fires normally.
5. **Server.** No `Movement.Speed` / `Teleport` flags across about 10 slides. `MovementValidationService:IsSliding(id)`
   is true for about 1.25 s after each one.
6. **RemoteFuzz in a playtest:** `DevBridge:Invoke("RunTests", { Filter = "QA/Integration/RemoteFuzz" })`.
7. **Pose:** the third-person look of the low skid (crouch 1, lean −0.12). Tune in `SlideConfig.Pose` if it reads wrong.
8. **Camera override:** `SetSubjectFeetOffset` is back to nil after each slide. Nobody else calls it.

## Follow-ups (not done)

- **Pose for other players.** The server could publish a record attribute (like the melee session's `MeleeAt`), and
  CharacterVisualController would play `"Slide"` for remote puppets.
- **Ignored players.** `SecurityConfig.Actions.Ignore.Allowed` doesn't list `RequestSlide`. An "ignored" (suspicious)
  player's slides then go ungranted; they still fit the normal envelope.
- **Slide sound.** None yet.
