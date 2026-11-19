# Admin dashboard live checks: match tools + command powers (admin-match-live, 2026-10-14)

WIP place, shared Studio, playtest lock held for each run.
- **Powers:** switched on and off through the dashboard DevBridge (`Press` / `Pick` on the real rows) unless noted.
- **Measurements:** temporary non-Archivable server Scripts reading the live services, plus client samplers: record
  attributes, the EquipController / PaintController DevBridges, the HUD clock label, and the Callout payloads of every
  RemoteEvent.
- **Studio was drawing** in all three playtests: viewport 1919×1080, RenderStepped about 6 frames/s.

| # | Check | Result |
|---|---|---|
| 1 | Instant Respawn | **Server PASS. Equip frame FAIL** (it never opens with the power: a design conflict, see §1) |
| 2 | Infinite Special | **PASS** |
| 3 | Pause Timer in a rotation round | **PASS** |
| 4 | Freeze Bots (this round + next round) | **PASS** |
| 5 | Paint Map (fillink) | **PASS** |
| 6 | Rotation off / on | **PASS** |
| 7 | No rewards after a power; normal row pays | **PASS** (quest progress not measured separately, see §7) |
| 8 | God: respawn, Super Jump, off, sea | **PASS** |
| 9 | `weapon <id> changed` / `unweapon` | **FAIL, then fixed in PowerEffects and PASS live** (§9) |
| 10 | Power armed in the lobby is active at deploy | **PASS** |

Playtests:
- **Playtest 1** (20:06–20:14 EDT): rotation round TeamDeathmatch / TestArena, 19 bots, deployed as combatant 13.
- **Playtest 2** (20:20–20:31): Capture the Flag / TestArena, then TeamDeathmatch / TidewaterPlaza, then a third
  round. Combatant 7.
- **Playtest 3** (20:48–20:53, after the PowerEffects fix): TeamDeathmatch, combatant 10.
- **Code at the time:**
  - Playtest 1: the helpers' recorded "after" sums (MatchMachine 3515620532, PowerEffects 4123994437) with the
    coordinator's Powers 1589911653.
  - Playtests 2–3: the code review's pushes (PowerEffects 1766566060, weapon 268111374, unweapon 1874739745,
    AdminService 1332876533) and my MatchMachine 1363804990.
  - Playtest 3 also has my PowerEffects 2068642877.

## 1. Instant Respawn

Server: **PASS**.

**Player (dashboard toggle on, then `DamageService:Kill`):**
- RespawnService `GetReadyTime − splat` = **0.0001 s**: RESPAWN NOW is allowed at once.
- `GetRespawnTime − splat` = **1.500 s**.
- **Alive again** at +3.53 s on the first splat (spawn flight), then +1.70 s and +1.55 s on the next two. Their spawn
  started at +1.59 s and +1.52 s.
- **RESPAWN NOW** 0.1 s after a splat: `MatchService:RespawnNow` → true; alive again at +1.03 s.

**Bots** (`fastrespawn b:3 on` from the server answered "Instant Respawn on: miles"):
- Bot 3 (powered): ready +0.0004 s, auto +1.500 s, **back at +1.52 s**.
- Bot 4 (no power): ready +5.0 s, back at +6.31 s.
- Switched off again afterwards.

**Equip frame: FAIL.**
- With Instant Respawn the Equip frame **never opens**. EquipController DevBridge `State().View.Open` stayed false on
  3 splats while SplattedScreen showed for about 1.7 s.
- **Control** (power off): the frame opened 0.65 s after the death screen, stayed open 7.9 s, and closed at the
  respawn.
- **Cause** (EquipController, owned by the Equip session; not edited): its open rule refuses when
  `serverNow >= RespawnAt − CoverLead(1.4) − 0.5`, after an `OpenDelay` of 0.55 s. A death needs at least about
  2.45 s to the automatic respawn for the frame to show. Instant Respawn's 1.5 s (PLAN D7 A) is "too late" from
  the splat on.
- **Decision for the coordinator / user (not changed here):**
  - (A) Keep D7 A: with Instant Respawn the Equip frame is skipped (the admin respawns at once anyway). Update the
    expectation.
  - (B) Players' automatic respawn under the power = 3 s (still ready at once, so RESPAWN NOW skips the wait); bots stay
    at 1.5 s. One-line hunk in my area, `RespawnService.Adapter`:
    `Adapter.FAST_RESPAWN_AUTO = 1.5` → keep it for bots and add a player value of 3.
  - (C) The Equip session lets the frame open on a short death: an EquipController change, not mine.

## 2. Infinite Special

**PASS.** Special InkTempest, server `SpecialService:SubmitUse` with the real request shape.

| Run | Use 1 | After use 1 | Use 2 |
|---|---|---|---|
| **Power on** | accepted | active 0.27 s; then charge 1, ready, no lock | **accepted 0.33 s after use 1** |
| **Power off** (control) | accepted | active 0.36 s; then charge 0, lock 4.97 s | **refused "Locked"** |

## 3. Pause Timer

**PASS.** Rotation round TeamDeathmatch.
- **Setup:** server `SetTimeRemaining(66)`, then the dashboard's Pause Timer On at 64 s and Off 23 s later. The client
  logged the shown clock (`ceil(MatchEndsAt − serverNow)`), PhaseEndsAt, MatchClockPaused, the HUD clock label, and
  every Callout payload.
- **Paused:** at +1.89 s, MatchClockPaused = true, shown **64** and HUD **1:04**. Both held to +25.6 s (**23.7 s**).
  PhaseEndsAt − now drifted 53.90 → 53.55, within the < 0.75 s design.
- **Resume:** shown 64 → 63 (+26.4) → 62 → 61 → 60, so the clock went on from the same number. HUD 1:03, 1:02, 1:01,
  1:00, 0:58…
- **Call-outs:** none during the pause. The only one, "1 minute left!" (OneMinuteLeft), arrived at +29.54 s, when the
  resumed clock reached 60.
- **New, the safety cap from code review #1:** a pause older than `MaxClockPause` (600 s) resumes by itself. See
  Fixes.

## 4. Freeze Bots

**PASS.**
- **This round:** 19 bots. Baseline: 4 s, all 19 moved (max 108 studs), 100 ShotResolved. After the dashboard's
  Freeze Bots On (RS BotsFrozen = true):
  - first 6 s: 0 shots; 3 bots moved. Those were bots respawning after my Tempest test; one teleported 145 studs to
    its spawn.
  - resample, 5 s: **0 of 19 moved, 0 shots**.
- **Next round:** frozen during CTF / TDM, then Rotation off → lobby → Rotation on. The new match 6d16a3d5 had
  BotsFrozen = true and `BotService:IsFrozen()` = true; over 6 s of Playing, **0 of 20 bots moved (max 0.00 studs) and
  0 shots**.

## 5. Paint Map (fillink)

**PASS.** The dashboard's Paint Map, pick "Tangerine" (team 1).

| | Team 1 | Team 2 | Neutral | Session |
|---|---|---|---|---|
| Server, before | 64547 | 66586 | 103426 | 5 |
| Server, after | **234559 of 234559 (100 %)** | 0 | 0 | 6 |

- **Client replica** (PaintController DevBridge PaintState): session 5 → 6, Ready.
- **GridHash 1689287208** on both client and server, so the snapshot arrived.
- The round was TeamDeathmatch, so no turf % appears on the HUD here. Coverage (what Turf War's judging and HUD read)
  is 100 % team 1 on both sides.

## 6. Rotation off / on

**PASS.**
- **Off:** the dashboard's Rotation Off during a TDM round: RS RotationOff = true, log "rounds off: no new round after
  this one (admin)".
- **After that round's Results and vote:** MatchPhase Lobby, RotationService phase "Loading", player Deployed = false.
- **SPAWN refused:** `RotationService:Deploy(player)` (what SPAWN sends) → **false, "Loading"** at +3.2 s and again at
  +20 s in the lobby. No round started.
- **On:** the dashboard's Rotation On → MatchPhase **Loading at 0.0 s → Intro 0.8 s → Playing 4.9 s**.

## 7. Rewards

**PASS.**
- **Admin who used powers** (God / Infinite Ink / Big Ink / Weapon in the CTF round 63510020; it ended by capture
  limit):
  - log `[ProgressionService] match 63510020…: no rewards for LiamBorn (admin powers used this round)`;
  - `GetLastGrant()` = { AdminSkipped = { "LiamBorn" }, Reports = {} }.
- **Normal row (the same player, every power off before the next round):**
  - Powers.ForPlayer = {}, UsedThisRound = false.
  - Round TDM f2c7ae5c ended (a draw after overtime): log `LiamBorn: Draw +312 XP, +52 currency`.
  - `GetLastGrant()` = { MatchId f2c7ae5c, AdminSkipped = nil, Reports = [{ CombatantId 7, Xp 312, Currency 52,
    Outcome Draw }] }.
  - Profile TotalXp 43374 → **43686**, Currency 131875 → **131927**.
- **Notes:**
  - The dashboard's End Round and the `time` command both mark a cut-short round NoRewards (Source "Test"), so
    nobody is paid. To get a paying end I called `MatchService:SetTimeRemaining(8)` without NoRewards.
  - Quest progress wasn't measured in a separate live test (the CTF round had no quest event of mine). The gate is
    QuestService `adminRound` (specs only).

## 8. God

**PASS.**

| Step | Evidence |
|---|---|
| Armed in the lobby, deployed | Invulnerable on |
| Enemy hit 40 | Blocked, 200 → 200 |
| Forced kill | still splats |
| Respawn (RespawnNow) | Invulnerable on **inside the Respawned signal** and 0.3 s later |
| Super Jump to teammate 3 (106 studs) | landed at (−9, 2.9, 25); Invulnerable on; enemy hit 40 **Blocked**, 200 → 200 |
| God off ("God mode off for you") | Invulnerable off; enemy hit 30 at the **same spot**: Applied 30, 200 → 170. So the block after the jump was God, not a base field |
| Sea, with God on | the client stepped the root toward (x, −15, −300): **splatted after 1.28 s** at y −25.7 |

## 9. `weapon <id> changed` / `unweapon`

The dashboard's Equip Weapon → "Ink Sniper" (sends `weapon me InkSniper changed`) answered "Gave you the Ink Sniper
until changed". A server logger recorded every `WeaponService.ArsenalChanged` (with `GetLoadout().WeaponId`),
`RespawnService.Respawned`, AdminWeapon and Deployed, in order.

### Before the fix: FAIL (PowerEffects 1766566060, playtest 2)

**After a splat.** On death the Equip frame opened (2.56 s); its DevBridge picked Slot 1 → tile 3 (Ink Burst Rifle)
and Lock sent RequestEquipLoadout. Then `MatchService:RespawnNow`:

```
31.90 Respawned primary=InkSniper            <- PowerEffects re-equip skipped: the old Sniper is still held
31.90 ArsenalChanged primary=InkBurstRifle   <- WeaponService's spawn equip (the Equip frame's pending slots)
```

AdminWeapon stayed InkSniper while the player held the Burst Rifle.

**After a lobby deploy** (`MatchService:LeaveMatch` → `RotationService:Deploy`): the same pair at 63.47. The player
ended with the Burst Rifle; AdminWeapon was still InkSniper.

**Cause** (commands area, PowerEffects):
- Respawned fires first, inside the spawn, while the old gun is still on, so `equipWeapon(skipIfHeld)` skipped.
- WeaponService's own spawn equip (its CharacterSpawned handler: `InventoryService:GetSpawnLoadout`, the Equip
  frame's slots for this match or the selected loadout) runs after it and replaces the gun.
- The Equip frame (D3 A) sends its slots at every lock, so a "changed" gun was lost at every spawn of the match.

### After the fix: PASS (PowerEffects 2068642877, playtest 3)

```
33.91 Respawned primary=InkSniper            (splat + Equip frame Slot 1 / tile 3 Burst Rifle / Lock + RESPAWN NOW)
33.91 ArsenalChanged primary=InkBurstRifle   (the spawn equip)
33.91 ArsenalChanged primary=InkSniper       (the deferred SettleWeapon re-check)
59.87 Deployed=true                          (LeaveMatch, then RotationService:Deploy)
59.91 Respawned primary=InkSniper
59.91 ArsenalChanged primary=InkBurstRifle
59.91 ArsenalChanged primary=InkSniper
```

- **After the deploy:** primary InkSniper, AdminWeapon InkSniper, alive. The spawn loadout was InkBurstRifle.
- **`unweapon`** (the dashboard's "My Loadout"), in Playing:
  - before: primary InkSniper, `GetSlots().Primary` InkSniper, `GetSpawnLoadout().Primary` InkBurstRifle;
  - answer "Back to their own loadout: you";
  - `73.49 ArsenalChanged primary=InkBurstRifle`, AdminWeapon nil;
  - after: slots InkBurstRifle / InkPistol / InkGrenade (= the spawn loadout).
- **Earlier unweapon "failure" explained:** in playtest 2 the same press came while the CTF round sat in **Results**.
  It answered "Back to their own loadout" but nothing was re-equipped. Not reproduced in Playing, and not chased:
  in Results the gun can't be used anyway, and the next spawn brings the loadout.
- **Order with the Equip frame:** the admin's "changed" gun wins over the Equip frame's slots at every spawn (by
  design: "re-equipped on every spawn until unweapon"). After `unweapon` the Equip frame's slots come back.

## 10. A power armed in the lobby

**PASS.**
- In the lobby, the dashboard's Invincibility / Infinite Ink / Big Ink. God's toast: "God mode on for you (the sea and
  kill volumes still splat) · starts when you deploy".
- After the Deploy, on combatant 7: `Powers.Has` God / InfInk / BigInk all true, Invulnerable on, alive,
  UsedThisRound true.
- **Caveat:** the lobby walker (also combatant 7) already carried Invulnerable, so the modifier shows the power is on
  but not when it came on.
- **Cosmetic:** the last toast on screen read "Infinite Ink on: you", without the " · starts when you deploy" that the
  God toast had. Not looked into.

## Fixes (pushed in Edit mode with multi_edit hunks; checksum = (h*31+byte) mod 2^32)

| Script | Before → after | What |
|---|---|---|
| `ServerScriptService.Server.Services.MatchService.MatchMachine` (match) | 3515620532 → **1363804990** | Code review #1, the safety cap assigned to me: a pause older than `MaxClockPause` (config key; default `CLOCK_MAX_PAUSE = 600` s) resumes by itself from `_stepLive` through the new `_autoResume` (same maths as ResumeClock; the step already holds the busy count). Logs a warning "clock paused for N s, resumed by itself (MaxClockPause)". |
| `ReplicatedStorage.Shared.Config.MatchConfig` (asked by the coordinator) | 2201741319 → **2642368631** | `MaxClockPause: number?` in the type and `MaxClockPause = 600` in the value (MatchMachine reads it, falling back to its own 600). Specs after: Match 633 / 0 / 15, Core 241 / 0 / 0, Modes 122 / 0 / 6, Rotation 115 / 0 / 4. |
| `ServerStorage.Tests.Match.AdminMatchTools.spec` (match) | 4197462874 → **920542128** | +2 tests: the cap resumes from the same time left and warns once; below the cap nothing changes. 15 / 0 / 0. |
| `ServerScriptService.Server.Services.AdminService.PowerEffects` (commands) | 1766566060 → **2068642877** | §9: Respawned still equips at once. A deferred `instance:SettleWeapon(combatant, weapon)` (new `Options.Defer`, default `task.defer`) checks the gun again after the spawn's handlers: same `ownLoadoutsAllowed` gate, skipped when the gun is held or the power changed, nothing when gone or splatted. The one-life clear (with the `Deployed == false` guard) moved into it, after the check. |
| `ServerStorage.Tests.Admin.PowerEffects.spec` (commands) | 1363202846 → **2155498685** | `setup` passes a Defer that runs at once unless `world.Queue` is set (the old tests unchanged). +2 tests: Respawned with the old gun held, then the spawn equip, then the re-check equips it; a one-life gun outlasts the spawn equip and ends after the re-check. 25 / 0 / 0. |

- **Before / after copies:** `before/`, `after/` here (byte for byte, checksums above). `pull/` = the live sources I
  pulled before editing.
- **Hunks:** `apply_maxpause.py`, `apply_maxpause_spec.py`, `apply_weapon_fix.py` (+ `weapon_fix_hunks.json`).
  Re-applying the exact strings to the before copies reproduces the after copies.
- The code review session ("Admin dashboard code review") was told before and after the PowerEffects edit (it had
  just pushed 1766566060 and stopped editing).

**Specs after the last push** (Edit, FreshRequire, filtered):
- Match 633 / 0 / 15;
- Admin 610 / 0 / 1;
- Respawn 117 / 0 / 0;
- Rotation 115 / 0 / 4;
- and earlier, Admin/PowerEffects 25 / 0, PowerCommands 38 / 0, PlayerCommands 20 / 0, Match/AdminMatchTools 15 / 0.

**Rollback:**
- MatchMachine: re-apply `before/MatchService.MatchMachine.lua` (or remove the 4 hunks). Without them a pause only ends
  by ResumeClock, a phase end, or (code review's PowerEffects) the last admin leaving.
- PowerEffects: re-apply `before/PowerEffects.lua`.

## For the coordinator (outside my files / decisions)

1. **Instant Respawn vs the Equip frame (check 1).** Decide A / B / C in §1. B is a one-line change in my area
   (RespawnService.Adapter), not made because D7 A fixed 1.5 s.
2. **One-life gun survives the next spawn** (the code review's note): `weapon me X` without "changed".
   - Observed by the code review after `respawn me` (SpawnNow in place) and after a Lobby L re-deploy.
   - Cause not confirmed. WeaponService:Equip does update `record.Slots`, so the spawn path's
     `WeaponSlots.Equal(wanted, record.Slots)` test should see a difference. A SpawnNow in place may not fire
     CharacterSpawned at all.
   - Not touched by my fix, which only re-checks while a Weapon power is set.
   - Owner: WeaponService (weapons helper / Equip session).
3. **Cosmetic:** the lobby `infink on` toast read "Infinite Ink on: you", without " · starts when you deploy" (God's had
   it). Commands area, PowerCommand.lobbySuffix: not investigated.
4. **Quest gating (D6 A)** was not measured live; specs only.
5. **Not run:**
   - a second client for the paused clock (Studio solo);
   - the client HUD's own 60 s / 30 s call-out widget, beyond the HUD clock label staying at 1:04 (the time left never
     crossed 60 while paused);
   - Freeze Bots → unfreeze resuming movement, measured by the coordinator's earlier playtest ("bots moving again"), not
     here.
6. **Shared-Studio note:** the playtest at 19:38 EDT (the user's, per gameplay-new) and the code-review / movement /
   gameplay-new runs used the same lock. My runs: 20:06–20:14, 20:20–20:31, 20:48–20:53. Studio was drawing in all of
   them.
