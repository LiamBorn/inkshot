# Admin dashboard: WEAPON powers live checks (2026-10-14)

Session: weapons live checks (one of four parallel sessions). Place: WIP, Studio `83455a0d-…`.
Playtest: **19:01:22 → 19:09:43** under the lock; the lock was released right after the stop. Match: CaptureTheFlag on
TidewaterPlaza. The clock was paused and the bots frozen. I was combatant 4: deployed on **team 1** (paint 1) through
`respawn me`. Every test spot was outside both base zones (`BaseFields.ZoneTeamAt = 0`):
- me at (-0.84, 14.1, 12.4) on the flat mid-map platform;
- enemy bots 2 and 11 (team 2) 7.65 studs in front;
- teammate bots 1 and 3 beside me.

**Result: all six checks PASS on the server side.**
- **No bug found in the weapons area by the checks.** One later low-priority fix (review #12, `watchBlasts` connections)
  is described below.
- At the playtest, all nine weapons-area scripts were unchanged and matched `agents/weapons/after/`:
  - CharacterService 279581594
  - CombatantStore 3249206839
  - PaintService 3094702661
  - DamageModel 691842936
  - Adapter 4222664597
  - WeaponService 1276536998
  - WeaponController 2066606784
  - ArsenalPredictor 175763506
  - AdminTuning 2575508233
- **Specs re-run after the playtest:** AdminWeaponPowers 21/0, InfiniteInk 11/0, BigInk 7/0, OneShot 12/0.
- **Studio was NOT drawing:** `workspace.CurrentCamera.ViewportSize` was 1×1, with 0 RenderStepped frames in 0.5 s.
  - So real trigger pulls (WeaponController fires from `BindToRenderStep`) and every RenderStepped client check could not run.
  - They are listed under "Client checks NOT run" below.

## How the checks were driven

- **Shots:** real shots went through `WeaponService:SubmitFire` / `:SubmitAction`.
  - This is the pipeline the client's RequestWeaponFire and the bots' brains use: sequence, clock, arsenal check, rate
    check, muzzle validation, archetype Resolve, ProjectileService.
  - A player's combatant gets `player = playerOf(id)`, so the latency anchoring and SecurityService reports are the real
    player path.
  - The muzzle came from `WeaponService:GetMuzzlePosition`.
- **The harness:** a temporary, non-Archivable server Script, [harness_server.lua](harness_server.lua).
  - It was loaded with `HttpService:GetAsync` from a local `python3 -m http.server 8862`.
  - It exposed a `Bridge` BindableFunction.
- **What it logged:**
  - `DamageService.Damaged`;
  - `PaintService.Painted` (for the tested combatants only: a bot special filled the first, unfiltered log with 3000
    paints in seconds);
  - `WeaponService.ShotRejected` / `ShotResolved`;
  - every `SecurityService:ReportViolation`, by wrapping the table method;
  - every `WeaponService.AdminBlast` call, by wrapping the table method.
  - Both wrappers were restored and the script destroyed before the stop.
- **Powers:** set through `AdminService:Dispatch` (the commands the dashboard sends).
  - Infinite Ink on and Rapid Fire 3 went through the **dashboard DevBridge** (`Press Powers › Infinite Ink On`,
    `Value Powers › Rapid Fire 3`).
  - Result: `AdminInfInk = true`, `AdminFireRate = 3` on the client; the server logged `dashboard sent infink`
    / `dashboard sent firerate`.
- **Client evidence:** WeaponController DevBridge `State` (`Renderer.Fireballs` counts `ProjectileRenderer:PlayExplosion`
  calls), plus a client watcher on every combatant record's `AdminBlast` attribute.
- **Bots:** placed by `PivotTo` (the bots were frozen; MovementValidationService grace was granted). Fast Respawn was
  on for the target bots.

## Results

| # | Check | Result | Evidence |
|---|---|---|---|
| 1a | Infinite Ink, **AK** | **PASS** | 40 shots at 0.1 s with the power on: magazine `30→30` on every shot, `Reloading=false`, tank 100. At shot 41 `infink me off` ("Infinite Ink off: you"), then 28 more shots: magazine `30→29→…→2`, one round per shot. |
| 1b | Infinite Ink, **Shotgun** | **PASS** | 7 pumps with the power on (the magazine holds 6): `6→6` on every shot, no reload. Off at shot 8: `6→5`, `5→4`. 9/9 accepted, no reports. |
| 1c | Infinite Ink, **RPG** | **PASS** | 3 rockets with the power on (the magazine holds 1): `1→1` on every shot, `Reloading=false`. Off at shot 4: `1→0` and the normal auto-reload starts (`Reloading=true`). 4/4 accepted. |
| 2a | Rapid Fire 3×, **AK** | **PASS** | Set from the dashboard (`AdminFireRate=3`). 30 shots: **30 accepted, 0 refused**, gaps 0.033–0.05 s against the normal 0.1 s (frame-bound: about 24 shots/s; 0.033 s gaps were accepted). No reports. |
| 2b | Rapid Fire 3×, **RPG** | **PASS** | With Infinite Ink: 5 rockets 0.47 s apart (normal 1.4 s): **5/5 accepted**, no reports. |
| 2c | Drop to 1× mid-fire | **PASS** | AK at 3× spacing; `firerate me 1` at shot 13 ("Rapid Fire 1.00x: you"); 10 more shots at 0.033–0.054 s, then 12 at 0.1 s: **34/34 accepted, 0 refused, no reports**; `AdminFireRate` cleared to nil. |
| 2d | Control: the 1 s ease ends, the server enforces 1× again | **PASS** | Bot 11 (AK, Infinite Ink, FireRate 3 → 1 via `Powers.SetForCombatant`): 3× spacing was accepted for **1.04 s** after the drop. From then on every shot closer than 0.1 s was refused `FireRate` (k=25, 26, 28, 29, 31…), and the accepted ones were about 0.1 s apart. |
| 2e | No `Weapon.FireRate` / `Weapon.FireBurst` from the power | **PASS** | No FireBurst anywhere. The server log's only weapons line is `[Security] Medium Weapon.FireRate x1 … InkAK shot 8 too fast`, from check 1a **at 1×, before Rapid Fire was set**. That was my harness: one frame-jittered gap of about 0.084 s against a 0.1 s interval. I then fixed the schedule so a gap is never shorter than planned; it is not from the power. |
| 3a | Explosives, **AK** on a bot outside its base | **PASS** | 1 shot at bot 2 → **1** `AdminBlast` at the hit point (-0.64, 14.51, 18.06). Damage to bot 2: 34 `Direct,Body` + **76.31 `Splash`**; bot 11, 5 studs away: **53.8 `Splash`**; all credited `InkAK`. Burst splat **r 11** (275 cells). |
| 3b | One blast per **Shotgun** shot | **PASS** | 2 pumps (8 pellets each) → **exactly 2 blasts**. Splash per blast: bot 2 68.1 / 66.7, bot 11 49.95 / 52.3; bot 2 splatted on the second. |
| 3c | Blast at the **Sniper** beam's end | **PASS** | BeginPrimary, 0.7 s, then Charge 1 → **1 blast** at the beam's hit point (-1.2, 14.58, 17.95). Bot 2: 120 `Direct,FullCharge` (splat) + 75.96 `Splash`; bot 11: 56.8 `Splash`. |
| 3d | **RPG** unchanged | **PASS** | With Explosives on: **0** AdminBlast calls. Only the RPG's own blast: 150 `Direct` + 69.2 `Splash` (bot 2) and 52.7 `Splash` (bot 11). That is its normal rocket; there was no second blast. |
| 3e | Client plays the fireball (AdminBlast attribute) | **PASS (code path), visual not seen** | My record went `AdminBlast = "4\|-1.20\|14.58\|17.95"` after the 4 blasts. The client's watcher saw **4 of 4** changes, then bot 1's (`1=5\|…`): 5 of 5, none coalesced. `ProjectileRenderer` **Fireballs 0 → 5**, so `PlayExplosion` ran for each. Not drawn or heard (Studio not drawing). |
| 4a | Big Ink: twice the radius | **PASS** | Direct `PaintService:Paint` with `CombatantId = me`, each on a patch first reset to enemy ink (r 12): round r 3.4 → record **r 3.41, 38 cells** without the power, **r 6.81, 150 cells** with it (×3.95 ≈ 2²). Real AK impacts: r 2.94 / 3.03 / 3.91 without, **r 6.72 / 7.59 / 6.38** with (and 7.06 / 6.59 / 7.53 in a second run). |
| 4b | Big Ink: Stripe (roller band) | **PASS (width doubled)** | Stripe r 2.48, length 8: record half-width **2.47 → 4.97**, length unchanged; cells 32 → 48 at that spot. See note 2. |
| 4c | Base forcefields still clip enemy ink | **PASS** | At (40, 7.54, 160), 4 studs outside enemy zone 2's +X face (the zone is x ≤ 36, floor y 8.8), with the power a 3.4 splat (which would be 6.8 and reach 2.8 studs inside) became **record r 1.94, 0 cells**. The 4 points inside the zone (x 33.5–35.5, ZoneTeamAt = 2) stayed owner **0 → 0**. Without the power the same spot gives r 1.94 too (the clip, not the power, sets it). |
| 5a | One-Shot: one AK hit splats a bot outside its base | **PASS** | Bot 2 (200 max HP, 179.85 left, zone 0, not protected): 1 AK hit, request **34**, applied **175.8**, `Killed`. |
| 5b | Spawn-protected bot stays safe | **PASS** | Bot 11 given `SpawnProtected` (5 s): the AK hit was **Blocked** (applied 0, HP 143.21 unchanged); a direct `ApplyDamage` Weapon 34 was Blocked too. |
| 5c | Teammate stays safe | **PASS** | Teammate bot 1: the AK shot produced no damage event; a direct `ApplyDamage` me → bot 1 was **Blocked**, HP 200. |
| 5d | Control: only Weapon / Bomb hits | **PASS** | With One-Shot on, a `Special` 34 on bot 11 applied **34** (not killed); the next `Weapon` 34 applied **148.79**, `Killed`. |
| 6a | Bot with **Infinite Ink** (`infink b:1 on`) | **PASS** | Teammate bot 1 (AK) through the bot path (`player = nil`): 35 shots at 0.105 s: **35 accepted**, magazine **30 on every shot**, no reload, tank 100. |
| 6b | Bot with **Explosive + One-Shot + Big Ink** (`explosive/oneshot/bigink b:1 on`) | **PASS** | 1 shot at enemy bot 2 → **1 blast** owned by bot 1. Bot 2: 34 hit → **applied 174.78, Killed**; bot 11: splash 67.4 → **Killed** (One-Shot counts the blast's Weapon splash, by design). Burst splat **r 22** (11 × 2, Big Ink). Bot 1's record: `AdminBlast = "5\|-2.58\|14.59\|18.93"`; my client played it (Fireballs 5). |
| 6c | Bot control: all four off | **PASS** | `… b:1 off` (4 answers OK), then 1 shot: magazine 30 → **29**, impact r 3.09, **0 blasts**. |

The server log has no errors and no `[WeaponService]` / `AdminBlast failed` lines. Every `[Admin]` command answered OK,
except my two malformed `firerate me "1"` calls (a string arg: "Type a number"; the dashboard sends a number).

## Client checks NOT run (Studio not drawing: ViewportSize 1×1, 0 RenderStepped frames)

These need a playtest with the Studio window in front:
1. Real trigger pulls. WeaponController fires from `BindToRenderStep`. DevBridge `Trigger true` + a camera aim at
   Camera+1 is ready for that run.
2. Infinite Ink on the HUD:
   - the gauge stays full;
   - no "RELOADING" text and no reload sound;
   - the predicted magazine stays full (`ArsenalPredictor:KeepFull` runs in `stepArsenal`).
   - Off mid-fire: client spending resumes.
   - A grenade still throws.
3. Client cadence at 3× (`AdminTuning.applyFireRate` rebuild): about 3× shots/s from the trigger on AK / RPG / Slosher /
   Splatling / Dualies; the Burst Rifle is faster inside a burst only; the Sniper and Roller fire at the normal rate.
   Server acceptance at 3× is proven above.
4. Seeing and hearing the fireball and "RocketBoom" (`PlayExplosion` ran 5 of 5 times), including from a second
   client's view.
5. Big Ink width on screen (the AK splat, the roller band).

## Notes for the coordinator (no hunks needed)

1. **Big Ink also doubles the victim's death burst.**
   - Seen: the `System` burst painted when a combatant with Big Ink splats someone, r 6.81 → **13.59**.
   - It goes through `PaintService:Paint` with the killer's `CombatantId`.
   - It's consistent with "Twice the splat" and the PLAN ("every Paint with a CombatantId"); mentioned only in case it
     should be limited to shots.
2. **Stripe cells:** the turf grid's band half-width is `PaintConfig.StripeHalfWidth (0.62) × radius`, with corner
   `0.1 × radius` (TurfGrid.rasterStripe).
   - So the doubled record width doubles the claimed band: about 30 → 64 cells on an unbroken face.
   - The 48 measured at (10, 11.2, 6) is most likely that spot's surface layout. Even the r 12 reset there changed only
     168 cells.
3. **Harness gotcha:** a scripted fire schedule must never let a frame-jittered gap fall under the weapon's interval.
   My first run produced one `Weapon.FireRate` (Medium) against the Studio profile's security score at 1×.
   [harness_server.lua](harness_server.lua) now waits `max(planned time, previous shot + planned gap)`.
4. **Studio test profile:** this playtest wrote autosaves to the Studio test profile ("InkwaveProfiles_Studio",
   level 14); live profiles are untouched.

## Fix after the checks: review #12 (requested by the coordinator)

- **The problem:** `AdminTuning.watchBlasts` kept one connection per combatant record ever seen, in a list that only
  grew (bots respawn as new records).
- **The fix:** it now keeps one connection per record in a table keyed by the record.
  - The folder's `ChildRemoved` drops and disconnects a record's connection; a record that comes back is watched once.
  - The stop function clears both lists.
  - The API and the callbacks are unchanged.
- **Scripts:**
  - `WeaponController.AdminTuning` 2575508233 → **3860286867**.
  - `Tests.Weapons.AdminWeaponPowers.spec` 3594491292 → **3406191474**: one new test, which fails on the old code.
- **Specs:** AdminWeaponPowers **22/0**. The whole `Weapons/` folder: 293 passed, 1 failed, 10 skipped.
  - The one failure is `InspectGate > input > binds Inspect to V and D-pad down` (InspectGate.spec:384, `value.3: "Emote" ~= nil`).
  - It is not from this fix: today's GameplayNew InputConfig change gave Inspect's key a held Emote. That session has been told.
- **Copies:** [fix_watchblasts/](fix_watchblasts/) has the before and after copies and the hunks.
  `agents/weapons/CHANGES.md` and `agents/weapons/after/` are updated too.
- **Not covered by the playtest above:** this change came after it. The playtest's fireball evidence (5 of 5) was with
  the old code; the callback path is the same.

## Files

- [harness_server.lua](harness_server.lua): the server harness (Bridge commands: Status, Admin, Place, Ground, Stage, Fire
  { Segments, Hooks, Charge }, Paint, OwnerAt, Damage, Modifier, Unprotect, Edge, Powers, Watch, Log, Cleanup).
- [client_probe.lua](client_probe.lua): the client probe (drawing check, WeaponController DevBridge state, renderer
  counters, Admin* attributes).
- No script edits: no before / after copies needed.
