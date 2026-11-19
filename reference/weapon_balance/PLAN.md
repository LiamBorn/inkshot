# InkShot weapons & abilities rebalance — plan (2026-11-03), BUILT 2026-11-04

Built in the WIP place on 2026-11-04 with every ★ value (RPG direct 140, corrected from 130 during the build so a
direct hit still splats). Record: `build/CHANGES.md`.

Plan + live editor page (private): https://claude.ai/artifact/2QuYUXDvoKBDHCpo9HVFWR
Nothing in the WIP place was changed. The user's request: "Look through the entire Game and create a plan to rebalance
all the Weapons & Abilities. Allow me to be able to edit the balancing between all the Weapons & Abilities."

## Where the numbers came from
- `source/*.lua` = the live configs. 29 files were checksum-identical to live Studio on 2026-11-03: every config +
  WeaponService, DamageService, SpecialService, BombService, ProjectileService, HitZones, Spread, Magazine, ShooterRules,
  WeaponTuning…). Full mirror: `reference/final_gameplay_hud/build/cleanup/dump/view2330/src` (10-29, still identical).
- `audit/extract.py` → `audit/current.json` (reads the Lua tables; no hand copying).
- `model/balance.cjs` = the duel model (hit zones, falloff, capsule hurtbox, spread + bloom-before-shot, bursts,
  magazines + auto reload, straight-then-drop flight, charger, rocket splash, grenade/slam/tempest curves), seeded
  Monte Carlo. `model/sheet.cjs` = the 184 editable knobs (path, unit, range, plan value, why, "your earlier pick",
  "needs code"), `apply()` (derived: StraightTime = Range/Speed etc.), `toLua()` (BalanceConfig.lua), `pathsLua()`.
- `node model/run.cjs both` → `plan/metrics_*.json` + tables; `WOBBLE=0.75` = a player's own aim error.
- `node model/export.cjs plan|today [paths]` → `plan/BalanceConfig_plan.lua`, `_today.lua`, `_Paths.lua`.
- Page: `site/src/{page.html,style.css,app.js}` → `python3 site/build.py` → `site/index.html` (inlines the model, sheet
  and data). Publish with the same file path to keep the URL. Capabilities: db (root read view / write admin), user, downloads.
- The page saves the user's numbers to db `sheets/yours` ({values: {knobId: number|null}, from, updatedAt}) and
  decision picks to `sheets/decisions` ({picks: {D1: "A", …}}). "Apply my balance sheet" = read those with ArtifactData.

## Findings (today)
F1 Burst Rifle beats the AK (body 0.51 vs 0.50 s, range 77 vs 64, one headshot burst 210 in 0.14 s; wins 30+ hip, 60+ zoomed).
F2 Shotgun wins nowhere (2 pumps 0.60 s even at 5 studs; pump 128 + melee 70 = 198; slower while firing than the AK).
F3 RPG has no cooldown (a rocket every 2.2 s = 27/min vs grenade 6/min; any direct hit splats ~229; blast 90).
F4 Tidal Slam = free splat every ~11 s (360 within 12.8 studs, 185→110 to 20.8, armour ×0.25, 0.3 s invulnerable; 5.5/min).
F5 Ink Tempest rains 60% of the time (6.2 s every ~10.4 s; walking out = 39 HP; 2.9 s to splat under it).
F6 Sniper one-shot headshot in 0.55 s. F7 Pistol 7 clicks (0.90 s). F8 AK/Burst bots always carry the Slam (range 18).
F9 Numbers in 7 configs + Arsenal.TopUpDelay (0.5, hard-coded); one shared special cooldown; SpecialPoints dead in matches.
F10 Stale text: PassiveConfig Text/Detail hard-code numbers, LoadoutModel FALLBACK_STATS hand-set bars, ~25 specs pin values.

## Plan values (★, 21 numbers + 4 new settings)
| Item | Setting | Today | Plan | Why |
|---|---|---|---|---|
| InkBurstRifle | Damage per hit (body) | 40 | **36** | A whole burst of headshots (3 x 70 = 210) splats in 0.14 s today, and its body kill (0.51 s) ties the AK while it out-ranges it. At 36: no one-burst kill (3 heads = 189), body 0.58 s, so the AK wins up close and the rifle wins past ~60 studs. |
| InkShotgun | Damage per pellet (body) | 16 | **21** | Two pumps of 128 (0.60 s) lose to the AK (0.50 s) even at 5 studs, so the shotgun wins nowhere. 21 x 8 = 168 a pump: still two pumps, now with a faster pump. |
| InkShotgun | Headshot multiplier (this gun) | 1.5 | **1.2** | With 21 a pellet, the old 1.5 (32 a head pellet) would splat with any 5 head pellets of 8, even zoomed at 15 studs. 1.2 (25) needs all 8 on the head: a one-pump kill only for a point-blank headshot. |
| InkShotgun | Time between shots | 0.6 | **0.45** | Two pumps in 0.45 s beat the AK (0.50 s) inside ~20 studs, the shotgun's job. |
| InkShotgun | Move speed while firing | 17.6 | **20** | The close-range gun was slower than the AK while firing (17.6 vs 18.4). 20 lets it chase. |
| InkPistol | Damage per hit (body) | 32 | **35** | Seven clicks (0.90 s) is slow even for a sidearm. 35 splats in six (0.75 s), so switching to it beats reloading the AK (1.8 s). |
| InkSniper | Charge time to full | 0.55 | **0.65** | 0.55 s from scoping to a one-shot headshot leaves almost no time to react to the laser. 0.65 keeps it snappy. |
| InkRPG | Direct-hit damage | 150 | **140** | A direct rocket bursts ~2.7 studs from the blast's victim point, so it adds ~65 of the 80 blast: 140 + ~65 still splats (130 would not; corrected during the build). |
| InkRPG | Blast damage at the centre | 90 | **80** | Two near-misses (2 x 90) plus any hit were splats every 4.4 s. |
| InkRPG | Cooldown after each rocket (like the grenade's) (new setting) | 0 | **8** | Today the RPG has no cooldown: a rocket every 2.2 s (27 a minute) in the slot where the grenade waits 10 s. 8 s makes it a choice against the grenade, not a better grenade. |
| TidalSlam | Cooldown after a Slam (overrides the shared one) (new setting) | 10 | **20** | A guaranteed splat inside 12.8 studs every ~11 s, with 75% damage taken off while airborne, beats every gun up close. Reverses your 10 s pick for the Slam only; set it back to 10 any time. |
| TidalSlam | Splats everyone inside | 12.8 | **8** | 12.8 studs is a third of the shotgun's whole range. 8 still splats anyone you land on. |
| TidalSlam | Damage inside the kill radius | 360 | **220** | 360 was 1.8 x the health bar; 220 still splats (200 HP) with a little room for armour rules later. |
| TidalSlam | Shockwave radius | 20.8 | **16** |  |
| TidalSlam | Damage at the shockwave edge | 110 | **60** | 110 at the very edge plus one AK burst was a splat from 20 studs away. |
| TidalSlam | Ring damage curve | 0.3 | **0.5** |  |
| TidalSlam | Damage taken while leaping | 0.25 | **0.5** | x0.25 made the leap nearly untouchable; x0.5 lets a focused enemy shoot it down. |
| TidalSlam | Untouchable after landing | 0.3 | **0.15** |  |
| TidalSlam | Bots slam when an enemy is within | 18 | **9** | Bots should only slam when the target is inside the new kill radius. |
| InkTempest | Cooldown after a Tempest (overrides the shared one) (new setting) | 10 | **16** | A 6.5 s cloud every ~10 s keeps one over the fight 60% of the time per player. 16 s: about 38%. |
| InkTempest | Damage per second under the cloud | 68 | **76** | With fewer clouds, each one should matter: a splat in 2.6 s standing under it. |

Passive: RPG Hot Loader points at the new cooldown (×0.85) instead of the reload (needs code).

## Before → after (zoomed, chest aim, 0.75° aim error, static target)
| Gun | Damage body/head | Hits body/head | Splat body/head (s) | Keeps pace to (studs) |
|---|---|---|---|---|
| Shotgun | 16/24 → 21/25 | 2/2 → 2/1 | 0.60/0.60 → 0.45/0.00 | 20 → 25 |
| AK | 34/60 → 34/60 | 6/4 → 6/4 | 0.50/0.30 → 0.50/0.30 | 70 → 70 |
| Burst Rifle | 40/70 → 36/63 | 5/3 → 6/4 | 0.51/0.14 → 0.58/0.44 | 80 → 80 |
| Sniper | 120/210 → 120/210 | 2/1 → 2/1 | 1.45/0.55 → 1.65/0.65 | 120 → 120 |
| Pistol | 32/56 → 35/61 | 7/4 → 6/4 | 0.90/0.45 → 0.75/0.45 | 80 → 80 |
| RPG | 150 direct → 140 direct | 1/1 → 1/1 | one hit both | 80 → 80 |

Winner by distance (zoomed, chest aim, 0.75° aim error):
- Today: 5:AK 10:AK 15:AK 20:AK 25:AK 30:AK 40:AK 50:AK 60:Burst Rifle 70:Burst Rifle 80:Burst Rifle 100:Burst Rifle 120:Sniper 140:-
- Plan:  5:Shotgun 10:Shotgun 15:Shotgun 20:Shotgun 25:Shotgun 30:AK 40:AK 50:AK 60:Burst Rifle 70:Burst Rifle 80:Burst Rifle 100:Burst Rifle 120:Sniper 140:-

Abilities after: Slam 2.9 uses/min, kill zone 201 studs² (was 515); Tempest 38% uptime (was 60%), 76 DPS;
RPG 7.5 rockets/min (was 27), direct ~205 still splats; grenade/melee/slide unchanged; pump 168 + any 1 hit splats.

## Owner picks (checked against memory)
Kept: 200 HP; straight shots across Range + range order (10-12), longer range (10-04); grenade unlimited, 50 ink, speed 72
(10-10), 10 s grenade cooldown (10-16 D10); gun refills when you stop shooting (10-12); zoom on every gun (10-07);
specials unlock by waiting 5 s after spawn (10-07); passives on, 2 per weapon (10-13); melee 70 + slide (10-14).
Changed (stated on the page + D6): the 10 s special cooldown after a use (10-16 D9) → per-special Slam 20 s / Tempest 16 s.

## Decisions (★ = A in every row; the user's picks save to the page)
D1 Burst 36 dmg · D2 Shotgun fast two-pump · D3 Sniper charge 0.65 · D4 Pistol 35 · D5 RPG 8 s cooldown (code) ·
D6 per-special cooldowns 20/16 (reverses D9 10 s) · D7 Slam kill radius 8/220/armour ×0.5 · D8 Tempest 76 DPS ·
D9 edit via page + one BalanceConfig module (C = admin-dashboard live Balance page) · D10 passive texts generated ·
D11 Hot Loader → cooldown · D12 keep prices.

## Build steps (when the user says build / apply)
B1 BalanceConfig (today's numbers) + generated BalanceConfig.Paths; one `Balance.apply` in WeaponConfig, SubWeaponConfig,
   SpecialConfig, PlayerConfig, MeleeConfig, SlideConfig, PassiveConfig, ItemCatalog before deepFreeze; derived rules;
   spec Balance/BalanceConfig (paths exist, range order, sky shots < Sniper RangeMax). Full suite must equal today.
   Rollback: module attribute Enabled = false.
B2 New settings: per-special Cooldown in SpecialService.lockSeconds("Use"); RPG cooldown via GrenadeLockedUntil in
   WeaponService (HUD G slot countdown already reads it); Arsenal.TopUpDelay from Balance; Hot Loader mod path.
B3 Generated passive Text/Detail; LoadoutModel bars from numbers; WeaponConfig comments.
B4 Put in the numbers (plan or `sheets/yours`); update pinned specs (Combat/Arsenal, Weapons/ShooterVariants,
   Archetypes/Blaster, Bombs/ThrowAndBlast + GrenadeCooldown, Weapons/Melee, Specials/SpecialTimelines + SpecialLive,
   Damage/HitZoneFeedback, Lobby/WeaponsModel, QA/Probe/ThreeHitSplat, Weapons/WeaponRange…); full suite.
B5 Playtests (Duels per primary, ability countdowns, pump+melee, passive texts, one 10v10 TDM). Studio is shared:
   message the other sessions (e.g. "Mobile gameplay controls" owns InputController/InputConfig) before playtests.

Not in scope: Gun Game's retired weapons, bot difficulty, Ability 2 (Z, SOON), movement, economy.
