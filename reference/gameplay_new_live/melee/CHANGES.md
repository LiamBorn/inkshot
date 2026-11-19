# Quick Melee (GameplayNew D7) — changes

LIVE in WIP since 2026-10-14 (about 23:20 UTC), behind `ReplicatedStorage.Shared.Config.MeleeConfig`'s `Enabled`
attribute (true). Built by the melee session of the GameplayNew parallel build (coordinator: GameplayNew HUD plan).
The plan is `reference/gameplay_new/PLAN.md`: D7 ★ A for the numbers, and D6 ★ A for F = Quick Melee. The input
session moves the Special to Q / 4 / pad Y.

## What it does

- **Input:** F / pad R3 / touch MELEE. The input session's `InputController.MeleePressed` drives
  `WeaponController:TryMelee()`.
- **Swing:** a gun-butt swing.
  - Wind-up 0.25 s, then a hit check.
  - The cone reaches 2.6 studs from the chest to the target's hurtbox surface, with a 60° half angle.
  - It hits the nearest hostile target only, and a wall in between blocks it.
  - 70 damage, 3 hits from 200 HP.
  - 0.9 s cooldown, no ink.
- **When:** kid form only. Not while squid, splatted, in a locked phase, in a menu, holding the Map, aiming the
  grenade or charging. Teammates are never candidates.
- **Damage:** the existing pipeline, `ProjectileService:ApplyDamage` → `DamageService:ApplyDamage` (`context.ApplyDamage`,
  the archetypes' path).
  - The request is SourceKind `"Weapon"`, WeaponId `"Melee"`, Tags `{ "Melee" }`, SourcePosition = the attacker's
    chest.
  - So these work as for any gun: CombatFeedback (the hit marker and its sound), DamageTaken, splats, assists, the kill
    feed, points, KillRewards, quests (weapon-specific quests don't count it), bots, and Gun Game.
  - `Rewards` drops "Melee" from WeaponKills, since it isn't an ItemCatalog id. The MVP showcase skips it
    (`WeaponSlots.KindOf` is nil).
- **Look:**
  - Both views play the local puppet's `"Melee"` (Shared/Characters/MeleeMotion): drawn back and up, snapped
    forward-down stock-first, a beat, then back into the hold.
  - In third person the gun turns in the hand through `Kid.InspectGun`, the arm is held up, the chest twists and the
    free hand lets go. In first person the ViewGun moves through `Kid.InspectView`.
  - Other players see it through the record attribute `MeleeAt` (CharacterVisualController).
- **Smack:** in team ink, at the strike.
  - On the predicted enemy: `ProjectileRenderer:PlayInkSplat` body splat + 5 globs, the `InkHitBody` sound and the
    enemy outline flash.
  - On a wall within reach: a wall splat and `InkHitWall`.
  - Otherwise: a small spray.
  - The swing sound is `RollerFlick`.
- **Shooting:** the trigger stays up for 0.4 s from the press.
- **Kill feed / splatted card:** "Quick Melee", with a new `UI/Icons` pictogram `"Melee"` (no 3D model).

## Files

New (whole scripts written by this session):

| Script | Checksum | Lines | What |
|---|---|---|---|
| `ReplicatedStorage.Shared.Config.MeleeConfig` (attribute `Enabled` = true) | 863297801 | 91 | numbers, sounds, VFX, the switch |
| `ReplicatedStorage.Shared.Weapons.MeleeMath` | 1778172992 | 235 | pure: cone (`test` / `pick`), client `gate`, server `judge`, server `timing`, `cooldownLeft` |
| `ReplicatedStorage.Shared.Characters.MeleeMotion` | 440731897 | 167 | pure: the swing pose (`sample`, `Duration` 0.68 s, `StrikeAt` 0.25 s) |
| `ServerScriptService.Server.Services.WeaponService.Melee` | 2023153279 | 313 | the server swing, dependency-injected: Submit / Step / Remove / stats |
| `ServerStorage.Tests.Weapons["Melee.spec"]` | 3713438248 | 578 | 21 tests |

Edited with exact-string hunks (`hunks/*.py`; `before/` = the pull, `live_after/` = the live source right after the
push). Checksum = (h*31+byte) mod 2^32 of the UTF-8 source.

| Script | Before | After (live) | Hunks | Note |
|---|---|---|---|---|
| `StarterPlayerScripts.Client.Controllers.WeaponController` | 2066606784 | 2752169915 | 12 | |
| `ServerScriptService.Server.Services.WeaponService` | 1276536998 | 3195592237 | 9 | |
| `ReplicatedStorage.Shared.Characters.PuppetAnimator` | 4090310635 | 991824471 | 7 | the slide session's "Slide" hunks landed next to mine (mine alone: 3427079818) |
| `StarterPlayerScripts.Client.Controllers.CharacterVisualController` | 2232059875 | 1061960314 | 3 | |
| `…UIController.Catalog` | 3651979518 | 3103635111 | 1 | |
| `…UIController.UI.Icons` | 2069873598 | 3949565403 | 1 | |
| `ReplicatedStorage.Shared.Networking.Remotes` | 3314370831 | 2677116753 | 1 | includes the slide session's RequestSlide |
| `ReplicatedStorage.Shared.Types.Net` | 2180977728 | 3193323015 | 1 | includes the emote session's EmoteRequest |
| `ServerStorage.Tests.QA.Integration["RemoteFuzz.spec"]` | 4058066956 | 25913599 | 1 | applied through ScriptEditorService (multi_edit can't address a dotted name); includes the emote template |

### WeaponController (client)

- Requires MeleeConfig and MeleeMath. `MESSAGE_MELEE = "RequestMelee"`.
- New signal `MeleeChanged`, and a `melee` state table.
- A melee section before the wave H section:
  - `meleeSnapshot`, `meleeAim`, `meleeCue`;
  - `strikeMelee` (prediction + smack);
  - `tryMelee`, which sends RequestMelee, snaps an inspect back to the hold, plays the puppet's "Melee", faces the aim,
    plays the swing sound and fires MeleeChanged;
  - `stepMelee`: the strike after the wind-up, cancelled by a splat, squid form or a lock;
  - `meleeState`.
- `syncTrigger` keeps the trigger up until `melee.HoldUntil`. `update` calls `stepMelee()` after `stepInspect`.
- DevBridge `"Melee"`: the state; `"Melee", "Swing"` presses Melee.
- Init connects `InputController.MeleePressed` → `tryMelee()` when that signal exists. There's no fallback key: F stays
  the Special's until InputConfig moves it.
- Public API: `:TryMelee()` and `:GetMeleeCooldown()`. The header documents them.
- The Special was never hard-coded to F here: it listens to `InputController.SpecialPressed`, so the input session's
  key move needs nothing in WeaponController.

### WeaponService (server)

- Requires MeleeConfig and `script.Melee`. `MESSAGE_MELEE`.
- `validateMelee`: Schema `{ Seq int ≥ 1, ClientTime ≥ 0, Direction unit }`. A malformed payload is a Net.Schema
  violation, reported by Net.
- A melee unit, `Melee.new({...})`, wired to the existing helpers:
  - CharacterService state / root / combatants;
  - the ProjectileService hit history, observed velocity and line test;
  - `TeamService:CanDamage`, `context.ApplyDamage`, the AimRelay aim, `controlsLockedNow`;
  - `FireValidator.CheckSequence` on the record's Entry, stream `"Melee"`;
  - `timingAllowance`, `rewindAllowance`, `originLead`, `report`;
  - Publish = record `MeleeAt` + `endInspect`.
- API: `:SubmitMelee(id, request)`, `:GetMeleeStats()`, `:_StepMelee(time?)` (specs).
- Init: `SetValidator(MESSAGE_MELEE)` and `Net.Server.On(MESSAGE_MELEE)` → `melee:Submit`.
- CombatantRemoving → `melee:Remove`. Heartbeat → `melee:Step(now())`.
- Header paragraph.

### WeaponService/Melee (server rules)

`Submit` checks, in order:
1. shape (Malformed, reported Weapon.Malformed);
2. combatant;
3. **clock before Seq** (ClockSkew, Weapon.ClockSkew), so a request refused for its clock never commits a Seq;
4. Seq (Duplicate / SequenceJump, Weapon.Sequence);
5. `MeleeMath.judge`: Disabled / ControlsLocked / CannotSwing (no root, not Kid, not CanFire) / Cooldown.
   - Cooldown is reported as **Weapon.FireRate** (Low). That's a LagArtefacts category, never promoted.

The start is `MeleeMath.timing`:
- start = max(ClientTime, arrival − timingAllowance), at most the arrival;
- strikeAt = max(start + 0.25, arrival);
- viewDelay = clamp(strikeAt − (rewind-bounded start + 0.25) + InterpolationDelay, 0, MaxLagCompensation).

That is the shots' W2 / W7 rule and FireValidator.ViewDelay. Bots have no latency.

`Step` lands the strikes that are due:
- The attacker must still be an alive kid able to fire, with the controls unlocked. Otherwise it's "Interrupted".
- Apexes: the newest chest, plus that chest carried along the observed velocity for the origin lead. The carry is capped
  at OriginLeadMaxDistance and never goes through a wall.
- Directions: the request's aim and the AimRelay aim.
- Targets: hostile combatants, alive in the hit history at `time − viewDelay`.
- `MeleeMath.pick` with Range + 0.75 and HalfAngle + 15 (server slack). A wall drops a target. MaxTargets 1.
- Each hit goes through `ApplyDamage` (pcall).

### PuppetAnimator

- Requires MeleeMotion. Action `"Melee"` and a `_meleeT` field (Reset = −1).
- `PlayAction("Melee", { Elapsed })` starts it and ends an inspect (snap).
- `updateKidParams` composes the swing after the inspect:
  - AimBlend at least its weight, plus its aim twist;
  - `Kid.InspectGun *= swing.Gun`, `Kid.InspectView *= swing.View`;
  - InspectWeight at least its weight, so the free hand lets go.
- It ends at Duration or when the form isn't Kid. Header line.

### CharacterVisualController

- `applyMelee(entry)`: a remote (non-local) puppet plays "Melee" from `now − MeleeAt` while that's under Duration.
- `onAttribute` routes `MeleeConfig.Attribute` ("MeleeAt") to it.

### Catalog / Icons

- `WEAPONS.Melee = { Name = "Quick Melee", Archetype = "Shooter", Icon = "Melee" }`.
- Icons `Melee`: a gun swung stock-first into an ink burst (7 primitives).

### Remotes / Net / RemoteFuzz

- `RequestMelee = c2s("MeleeRequest", "WeaponService", 3, 2, …)`. Owner WeaponService, not Damage / Respawn / Spawn,
  and no result word in the name or payload, as Damage/NoClientDamage requires.
- Net type `MeleeRequest = { Seq, ClientTime, Direction }`.
- RemoteFuzz template `RequestMelee`: Seq UNCOMMITTED_SEQ, ClientTime 0, Direction (0, 0, −1).

## Public API (for the HUD, input and coordinator)

- `WeaponController:TryMelee(): boolean`: true = a swing started.
- `WeaponController:GetMeleeCooldown(): (remaining, total)`: (0, 0.9) when ready.
- `WeaponController.MeleeChanged: Signal<(true)>`: fires on every swing start.
- `WeaponController.DevBridge:Invoke("Melee")` returns the state (Swings / Strikes / Hits / LastHitId / Cooldown /
  LastRefusal / HasMeleePressed); `Invoke("Melee", "Swing")` presses it.
- `WeaponService:SubmitMelee(id, request)` and `:GetMeleeStats()` (Accepted / Strikes / Hits / Kills /
  Rejected[reason]).
- Record attribute `MeleeAt` (server time of the latest accepted swing start).

## Specs (Edit mode, filtered, 2026-10-14)

- `Weapons/Melee`: 21 passed, 0 failed, 0 skipped. Covers MeleeConfig numbers and the Enabled switch (on a clone),
  the cone, the rules, the timing, the motion, the server unit on fakes, the network rules (with Source: the RemoteFuzz
  template and the WeaponService wiring) and the kill-feed name and icon.
- `Damage/NoClientDamage` 3/0/0 · `Core/Contracts` 10/0/0 · `UIKit/Contracts` 9/0/0 · `Foundation/Net` 34/0/0 ·
  `Security/SuspicionModel` 33/0/0 · `UI/WeaponIcons` 2/0/0 · `QA/Integration/RemoteFuzz` 0/0/1 (skipped: it needs a
  running playtest).
- `Characters/`: 204 passed, 0 failed, 1 skipped (PuppetAnimator, Puppet, ViewGun, InspectMotion, TwoHandedHold…).
- `Weapons/`: 314 passed, 1 failed, 10 skipped. The skips are playtest-only integration specs.
  - The failure is not from the melee: Weapons/InspectGate "binds Inspect to V and D-pad down as a Press action, enabled
    in Gameplay only" now sees `"Emote"` in that binding list (`InspectGate.spec:384`).
  - That comes from the input session's InputConfig push (d-pad down held = Emote). The input session has since updated
    `InspectGate.spec:384` (d-pad down expects `{ SuperJump0, Inspect, Emote }`); `Weapons/InspectGate` now passes 22/0
    (their run).

## Live checks owed (playtests are the coordinator's)

1. **Bot hit:**
   - In a DEV Turf War, stand next to an enemy bot, then press F or call `WeaponController.DevBridge:Invoke("Melee", "Swing")`.
   - Expect: the swing in third person and in first person (Settings → 1st person); the team-ink smack on the bot;
     the hit marker and its sound; the bot at 130 HP; three hits splat it.
   - Then check the kill-feed pill and the splatted card's "Quick Melee" pictogram, and
     `WeaponService:GetMeleeStats()` (Hits / Kills) through a temp server Script.
2. **2-player (Team Test):**
   - Melee an enemy player: hit marker for the attacker, DamageTaken arrows for the victim.
   - Melee a teammate: nothing.
   - The other client sees the attacker's swing (MeleeAt → CharacterVisualController).
   - Check the hit under real latency.
3. **Refusals:** squid form, the held Map, the grenade aim, a charger charging, the intro / results lock, while
   splatted, and pressing again within 0.9 s. `Invoke("Melee").LastRefusal` names each one.
4. **Shooting:** no shot for 0.4 s after the press. Firing resumes while Fire is still held.
5. **F / Special:** once the input session pushes MeleePressed, F swings and the Special is on Q / 4.
   `Invoke("Melee").HasMeleePressed` should be true after a restart.
6. **QA/Integration/RemoteFuzz** in a playtest (the RequestMelee template is refused).
7. **Look:** the swing's angles were chosen by numbers, not by eye; tune `MeleeMotion.Keys` after a look. The Icons
   pictogram also wasn't previewed.

## Rollback

- **Soft:** `rollback.lua` sets MeleeConfig `Enabled` = false. TryMelee returns false ("Disabled") and the server
  refuses every request.
- **Hard:** reverse the hunks in `hunks/*.py` (new → old, after a fresh read) and delete the five new scripts. `before/`
  holds the exact pre-melee sources; restore whole files only if nobody has edited them since (the slide / emote
  sessions did edit PuppetAnimator, Remotes, Net and RemoteFuzz).
