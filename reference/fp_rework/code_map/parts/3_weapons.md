# 3. Weapons — code map for the FP rework (fp-code-map session, written 2026-10-20)

Read-only map of today's weapon code: config numbers per gun, the client fire path, server validation, shot visuals,
and where a first-person / fast-movement / per-gun-animation feature would hook in. All facts are from local mirrors
(Studio was not connected). "(inferred)" = my reading or arithmetic, not stated in code or docs.

## 0. Copies used (newest that reflects live)

| Script (place path) | Copy used (under `reference/`) | Date | Notes |
|---|---|---|---|
| `ReplicatedStorage.Shared.Config.WeaponConfig` | `admin_dashboard/build/agents/weapons/pull/WeaponConfig.lua` | 10-14 | md5 = `weapons_redesign/code/mirror` 10-13 (b5ea3283…). The straight-shots values (10-12) are in it. No later copy. |
| `…Config.SubWeaponConfig` | `gameplay_hud_new/build/server/after/SubWeaponConfig.lua` | 10-16 | Adds `GrenadeCooldown = 10` (pushed; `gameplay_hud_new/build/server/CHANGES.md`). |
| `…Config.MeleeConfig` | `gameplay_new_live/melee/new/MeleeConfig.lua` | 10-14 | Same size as `melee/pull/new_MeleeConfig.lua` (19:10). |
| `…Config.PassiveConfig` | `weapons_redesign/code/new/PassiveConfig.lua` | 10-13 20:28 | The live passives push (`weapons_redesign/effects/CHANGES.md`). |
| `…Config.PlayerConfig` / `NetworkConfig` / `ShotVfxConfig` / `CharacterVisualConfig` | `weapons_redesign/code/mirror/` | 10-13 | PlayerConfig = `teleport_inkshot/build/camera-input/before` 10-16 (same size). |
| `…Config.CameraConfig` | `lobby_camera/code/new/` | 10-18 | Pushed (lobby_camera CHANGES "code/new = pushed"). |
| `…Config.SecurityConfig` | `settings_inkshot/build/rebind/after/SecurityConfig.lua` | 10-15 | Only `Validation.Weapons` read. |
| `ReplicatedStorage.Shared.Weapons.Arsenal` | `admin_dashboard/build/agents/weapons/pull/Arsenal.lua` | 10-14 | md5 3f7662cd (has passives + TopUp). NOTE: `loadout_select/build/pull/Arsenal.lua` (10-17) is the *InventoryService* Arsenal (loadout validation/ownership), not this module. |
| `…Weapons.WeaponTuning` | `admin_dashboard/build/agents/weapons/pull/WeaponTuning.lua` | 10-14 | = `weapons_redesign/code/new` (6571 B). |
| `…Weapons.WeaponClient`, `…Weapons.Zoom` | `settings_inkshot/build/zoom/after/` | 10-15 | AimFovScale changes. |
| `…Weapons.ShotMath / Spread / Ballistics / ShooterRules / ChargerRules / AutoFire / Archetypes.{Shooter,Charger,Blaster}` | `weapons_redesign/code/mirror/` | 10-13 | ShooterRules / AutoFire also in admin pull 10-14 (same size). |
| `StarterPlayer…Controllers.WeaponController` | `settings_inkshot/build/zoom/after/…WeaponController.lua` | 10-15 16:24 | Newest; no later edit recorded in any CHANGES.md. Base = `gameplay_new_live/melee/live_after` 10-14 (melee). |
| `…WeaponController.AimSettings` | `settings_inkshot/build/zoom/after/` | 10-15 | |
| `…WeaponController.ArsenalPredictor` | `admin_dashboard/build/agents/weapons/after/ArsenalPredictor.lua` | 10-14 | Admin InfInk added. |
| `…WeaponController.InkPredictor` | `admin_dashboard/build/agents/weapons/pull/InkPredictor.lua` | 10-14 | Unchanged since 10-08. |
| `…WeaponController.TriggerGate / AutoReload / InspectGate` | `gameplay_new/code_map/src/` | 10-14 | Same sizes as mirror 10-13. |
| `…CameraController` (+`.CameraEffects`, `.FirstPerson`) | `lobby_camera/code/new` (CameraController), `lobby_camera/code/mirror` (children) | 10-18 | |
| `…CameraController.AimSolver` | `admin_dashboard/build/agents/movement/after/Client.CameraController.AimSolver.lua` | 10-14 | |
| `…CharacterVisualController` (+`.ViewGun`) | `lobby_camera/code/mirror/` | 10-18 | |
| `ReplicatedStorage.Shared.Characters.PuppetAnimator` | `lobby_camera/code/new/` | 10-18 | |
| `ServerScriptService.Server.Services.WeaponService` | `gameplay_new_live/melee/live_after/WeaponService.lua` | 10-14 19:16 | Newest (104489 B; md5 3a242282). No later copy in equip_frame_v2 / loadout_select / gameplay_hud_new. |
| `…WeaponService.FireValidator` | `admin_dashboard/build/agents/weapons/pull/FireValidator.lua` | 10-14 | = `live_fix_shots/after` 10-12. |
| `…WeaponService.Archetypes.{Shooter,Charger}` | `weapons_redesign/code/mirror/` | 10-13 | |
| `…Services.ProjectileService` (+`.Simulator`, `.HitHistory`) | `admin_dashboard/build/agents/weapons/pull/` (`proj/` for children) | 10-14 | md5 = mirror 10-13. |
| `…Services.BombService` | `gameplay_hud_new/build/server/after/BombService.lua` | 10-16 | Grenade cooldown. |
| `StarterPlayer…Client.Rendering.ProjectileRenderer` (+`.ShotVfx`) | `weapons_redesign/code/mirror/` | 10-13 | Includes the 10-11 near-fade and muzzle-shot pushes (checksums in trail_near_fade / muzzle_vfx CHANGES). |
| `StarterPlayer…Controllers.FXController` | `gameplay_new_live/slide/after/FXController.lua` | 10-14 | md5 of its base = mirror 10-13. |
| `ReplicatedStorage.Shared.Networking.Remotes` | `gameplay_hud_new/build/input/pull/` | 10-16 | Rate limits. |

Docs read: `bullet_drop`, `aim_zoom`, `arsenal`, `live_fix_shots`, `muzzle_vfx`, `muzzle_barrel_check/NOTES.md`,
`trail_near_fade`, `weapons_redesign/effects`, `fire_after_death`, `no_idle_reload`, `ammo_refill` (head),
`gameplay_new_live/{melee,slide}`, `settings_inkshot/build/zoom`, `gameplay_hud_new/build/server`, `tester_build/audit/DIGEST.md`
(WEAPONS section), memory `muzzle-shot`, `crosshair-redesign-plan`, `grenade-limit`, `gun-zoom-ads`.

---

## 1. Shared framework numbers (`WeaponConfig.Framework`, src: admin_dashboard/build/agents/weapons/pull/WeaponConfig.lua, 10-14, L71-189)

| Group | Values |
|---|---|
| Simulation | `SimulationStep` 1/60 s (server + client + bots, same integrator), `MaxStepsPerFrame` 12, `KillPlaneY` -13.6, `ActorBroadphase` 12 |
| Aim | `AimPointDistance` 280 (crosshair ray), `MinConvergeDistance` 8 (closer/behind aim points fire along the camera ray), `ChestHeightKid` **4.2**, `ChestHeightSquid` 1.6 |
| Gameplay muzzle | from the chest in the aim frame: `MuzzleRight` **1.0**, `MuzzleUp` 0, `MuzzleForward` **2.0**; `MuzzleFallbackForward` 1.2 (chest + aim×1.2 when chest→muzzle is blocked). "Visual muzzles … are cosmetic only." |
| BallisticSolve | MinDistance 6, MaxPitch 1.2 rad, Tolerance 1, MaxCorrection 0.35 rad, Iterations 8 (does nothing inside Range since straight shots) |
| Spread | `SpreadVerticalScale` 0.55 (cone is an ellipse) |
| Feel (client) | `MaxShotsPerFrame` 3, `FiringLinger` **0.35 s** (firing move speed lingers), `FireFacingTime` 0.5 s, `EmptyClickInterval` 0.45, `LowInkThreshold` 18 |
| Paint | `ImpactNormalOffset` 0.56, `TrailProbeDistance` 16 |
| Remote shots | `RemoteShotMaxCatchUp` 0.1 s, `RemoteShotMaxDistance` 600 studs |
| Validation | IntervalTolerance 0.015, BurstShots 3, BurstSeconds 1, MaxFutureSkew 0.25, InterpolationDelay 0.05, **MuzzleSlack 2**, MuzzleHistoryWindow 0.15, OriginLeadSlack 0.1, OriginLeadMax 0.35, OriginLeadMaxDistance 36, OriginLeadVelocitySpan 0.1, HistoryDuration 1.0 |
| Aim relay | SendInterval 0.05 (20 Hz), MinDelta 0.01 rad, KeepAlive 0.5, StaleAfter 1.0, MaxEntriesPerSnapshot 120 |
| HitZones | HeadMin 4.6, LimbMax 2.4 (above feet), Head ×1.75 / Body ×1 / Limb ×0.8, LineReach 4 |
| Slots | **SwitchTime 0.3 s**, Defaults Primary InkAK / Secondary InkPistol / Utility InkGrenade, DefaultSkin "Default", ReturnAfterThrow true |
| Magazine | AutoReloadDelay 0.2 s, TimingSlack 0.03 |
| SemiAuto | PressSlack 0.25 |
| Zoom | MinChangeInterval 0.1 s, FacingTime 0.15 s |

Other numbers the guns use: `PlayerConfig.Ink` Max **100**, RefillSubmerged 42/s, RefillKid 9/s after RefillKidDelay 0.9 s,
RefillSquidExposed 4.5/s; `Movement.Run.TopSpeed` **24**, `Movement.FireBuffer` 0.16, `EmergeDelay` 0.07;
`Health.Max` 200 (src: weapons_redesign/code/mirror/…PlayerConfig.lua, 10-13). `NetworkConfig`: MaxClientTimeSkew 1.0,
**MaxLagCompensation 0.3**, **MaxMuzzleOffset 6.32**, MaxSequenceJump 1000 (src: mirror …NetworkConfig.lua, 10-13).
`SecurityConfig.Validation.Weapons`: TimingSlack 0.2, RewindSlack 0.1, MuzzleLead 0.25 (src: settings_inkshot/build/rebind/after/SecurityConfig.lua L337-353, 10-15).

ADS FOV arithmetic used below (inferred, from `CameraController:GetZoomLookScale` L950 and `FirstPerson.fov`): vertical FOV =
2·atan(tan(h/2)/(16/9)) + kick×0.8. Default FieldOfView setting 82° h → **52.1° v** in third person (aim_zoom measured 52.1);
first person adds `FovExtra` 38 → 120° h → **88.5° v** (muzzle_barrel_check measured 88.5). Magnification = tan(base/2)/tan(zoomed/2);
zoomed look scale = 1/magnification (LookMatch 1) × AimSensitivity.

---

## 2. One table per gun

### 2.1 Ink AK (`InkAK`) — src WeaponConfig L198-243
| Field | Value |
|---|---|
| Class / slot / reticle | Archetype `Shooter`, Slot **Primary**, Reticle "Shooter", Sound = archetype default (ShootShooter), Special TidalSlam 190 pts |
| Fire mode | full auto (cooldown accumulator, Shooter archetype) |
| Fire interval / RPM | 0.1 s → **600 RPM** |
| Burst / pellets | none / 1 round |
| Spread | Ground 5.5°, Air 11° (full bloom); FirstShotScale 0.45 → fresh shot **2.48°**; BloomPerShot 0.3 (full at the 5th shot, inferred); BloomRecoveryTime 0.28 s (recovers after a gap > 1 interval) |
| Ink / magazine | InkCost 0.95 (unused: magazine pays); Magazine Size **30**, ReloadTime **1.6 s**, InkPerRound 1 → full reload 30 ink |
| Recharge (TopUp) | 0.5 s after the last shot, +1 round every 1.6/30 = 0.053 s (≈19 rounds/s), 1 ink each (server only) |
| Damage | 34 body / 60 head / 27 limb, no falloff; 6 body (0.5 s) or 4 heads |
| Range | `Range` 64 (solve window, bots, aim assist) |
| Projectile | Speed **160** studs/s, StraightTime 0.4 (=64 studs straight), then Gravity 100 + Drag 0.5/s, Lifetime 0.8 (sky shot ends ~124), Radius 0.6, BallisticSolve true; level shot lands **109** studs from the feet (bullet_drop) |
| Paint | ImpactRadius 3.4 (jitter 0.85-1.15, stretch 0.7), TrailRadius 1.76, TrailEvery 4.2, TrailFirst 10 (~21 drips per level shot) |
| ADS zoom | FovKick **-18**, Boom -7, SpreadScale 0.4 (2.48→0.99° fresh, 5.5→2.2 full), InTime 0.2, MoveSpeed 15. TP 52.1→37.7° v (×1.43, look 0.698 measured); FP 88.5→74.1° (×1.29, inferred) |
| Move speed | MoveSpeedFiring **18.4** (run 24); zoomed 15 |
| Equip | SwitchTime 0.3 s |
| Camera recoil | `Recoil = 0` (no AddRecoil) |
| Muzzle tip (grip space) | (-0.367, 0.437, -2.048); Grip.Muzzle 0.375 off; model 2.7 studs long |
| Passives | QuickMag (Reload ×0.85 → 1.36 s), SteadyGrip (BloomPerShot ×0.75), DeepMag (Size +6 → 36) |

### 2.2 Ink Burst Rifle (`InkBurstRifle`) — src WeaponConfig L512-561
| Field | Value |
|---|---|
| Class / slot / reticle | `Shooter` + `Burst`, **Primary**, Reticle "Shooter", Sound "BurstRifle", Special TidalSlam 185 |
| Fire mode | 3-round burst; a started burst finishes after release; a cut burst (no ammo/unusable) waits a full FireInterval |
| Interval | ShotInterval **0.07** inside a burst, FireInterval **0.3** after its last round → cycle 0.44 s / 3 rounds (≈409 rounds/min effective, 857 RPM inside a burst; inferred) |
| Spread | Ground 3.2, Air 8, FirstShotScale 0.5, BloomPerShot 0.2, Recovery 0.28 |
| Magazine | Size **24** (8 bursts), ReloadTime 1.8, InkPerRound 1.25 → 30 ink; TopUp every 0.075 s |
| Damage | 40 body / 70 head / 32 limb; 5 body hits (0.51 s); a 3-head burst splats in 0.14 s (DIGEST WEAPONS-5) |
| Range / projectile | Range 77; Speed **184**, StraightTime 0.42, Gravity 100, Drag 0.5, Lifetime 0.74 (sky ~135), Radius 0.6, BallisticSolve; level lands **128** |
| Paint | Impact 3.2, Trail 1.6, Every 4.6, First 10 |
| ADS zoom | FovKick **-26**, Boom -8, SpreadScale 0.35 (1.6→0.56°), InTime 0.22, MoveSpeed 14. TP 31.3° (×1.75); FP 67.7° (×1.45, inferred) |
| Move | MoveSpeedFiring 18; zoomed 14 |
| Recoil | 0 |
| Tip | (-0.31, 0.397, -1.8); Grip.Muzzle 0.314 off; 2.5 studs |
| Passives | SnapBurst (FireInterval ×0.9 → 0.27), TightGroup (Spread ×0.75), QuickScope (Zoom.InTime ×0.6 → 0.13) |
| Note | Each burst round is its own `RequestWeaponFire` + `LocalShot` + muzzle hint; burst index is NOT in ShotSpec (Shooter state `BurstCount`, client L94-149) |

### 2.3 Ink Shotgun (`InkShotgun`) — src WeaponConfig L451-504
| Field | Value |
|---|---|
| Class / slot / reticle | `Shooter` + `Pellets`, **Primary**, Reticle "Blaster", Sound "Shotgun", Special InkTempest 180 |
| Fire mode | pump: 1 request → 8 pellets (first along the shot, 7 seeded from Seed+40503 inside the cone) |
| Interval | FireInterval **0.6** → 100 pumps/min |
| Pellets / spread | Count **8**, Cone **7°**, VerticalScale 0.7; aim error Ground 1° / Air 3°, no bloom |
| Magazine | Size **6**, ReloadTime 2.2, InkPerRound 5 → 30 ink; TopUp every 0.367 s |
| Damage | 16 body / 24 head (Zones Head ×1.5) / 13 limb per pellet; Falloff Start 13 → End 36 to MinScale 0.4 (by distance flown); max 128 body per pump → 2 pumps (0.6 s) |
| Range / projectile | Range 36; Speed **165**, StraightTime 0.22 (36.3 straight), Gravity 100, Drag 2.2, Lifetime 0.31 (fades ~52 studs mid-air), Radius 0.5, BallisticSolve false |
| Paint | Impact 2.6 (stretch 0.6), Trail 1.3, Every 7, First 8 |
| ADS zoom | FovKick -10, Boom -5, SpreadScale 0.5, **PelletScale 0.7** (7→4.9°), InTime 0.15, MoveSpeed 17. TP 44.1° (×1.21); FP 80.5° (×1.15, inferred). Remote copies get the zoom via `ShotFired.Charge` |
| Move | MoveSpeedFiring 17.6; zoomed 17 |
| Recoil | **0.014** (camera kick ≈0.74° peak, inferred §5.6) |
| Tip | (-0.335, 0.51, -1.892); 0.336 off; 2.5 studs |
| Passives | Choke (Cone ×0.85 → 6°), SlugReach (Falloff.Start +4 → 17), FastPump (Reload ×0.85 → 1.87) |

### 2.4 Ink Sniper (`InkSniper`) — src WeaponConfig L386-443; rules ChargerRules
| Field | Value |
|---|---|
| Class / slot / reticle | Archetype `Charger`, **Primary**, Reticle "Charger", Special InkTempest 180 |
| Fire mode | hold to charge, **hitscan on release** (one RequestWeaponFire with `Charge`) |
| Charge | ChargeTime **0.55 s**; S-curve: c = 1.25·t below TapPortion 0.2 (c 0.25 at 0.11 s), then linear to 1; MinCharge 0.12; FullChargeThreshold 0.999; a full charge holds forever; "ChargerFull" cue at c≥1 |
| Interval | FireInterval (bolt) **0.35** → 0.35 + 0.55 = 0.9 s per full shot (≈67/min) |
| Spread | none (beam); HitRadius 2.08 from the capsule axis |
| Magazine | Size **5**, ReloadTime 2.4, InkPerRound 6 → 30 ink; TopUp every 0.48 s. InkCost 18 × max(0.12, c) only without a magazine |
| Damage | full 120 body / **210 head** (one-shot) / 96 limb; partial lerp(30, 75, c) body (never a one-shot) |
| Range | lerp(RangeMin 56, RangeMax **138**, c) |
| Paint | line splats every 4.8 (r 2.2×(0.8+0.4c), stretch 1.2, probe 14), end splat 4.8×(0.6+0.4c) |
| Charge camera | FovKickPerCharge -6·c, FovKickFull -14, BoomPerCharge -2.4·c |
| ADS zoom | FovKick **-40**, Boom -9, SpreadScale 1, InTime 0.25, MoveSpeed 11; zoom + charge = the deeper (`Zoom.Combine` = min). TP 20.1° (×2.76, "~2.8x scope"); FP 56.5° (**only ×1.81**, inferred) |
| Move | charging lerp(16.8, **7.2**, min(1, 3c)); after a shot MoveSpeedFiring 7.2 while `IsFiringRecently`; zoomed 11 |
| Recoil | Recoil 0.005 (≈0.26° peak). `RecoilPerCharge` 0.013 exists but is applied only in the lobby Showroom TestFire, NOT in a match (WeaponController.handleShot reads only `Definition.Recoil`) |
| Laser / telegraph | LaserWidth 0.08→0.2, BeamWidth 0.35; TelegraphInterval 0.5, TelegraphTtl 1.2 (remote laser via ShotFired "ChargeBegin/Hold/End") |
| Tip | (-0.476, 0.463, -2.61); 0.477 off; 3.4 studs |
| Passives | HairTrigger (ChargeTime ×0.9 → 0.5), FastScope (Zoom.InTime ×0.6 → 0.15), BoltOil (Reload ×0.85 → 2.04) |
| Server | charge clock from BeginPrimary (`ChargeTolerance` 0.05); claimed charge capped (Weapon.Charge); `ProjectileService:Hitscan` from the validated origin, lag-compensated (server Charger L122-160) |

### 2.5 Ink RPG (`InkRPG`) — src WeaponConfig L570-630
| Field | Value |
|---|---|
| Class / slot / reticle | `Blaster` + `Blaster.Rocket`, Slot **Utility**, Reticle "Blaster", Sound "Rocket", Special InkTempest 200 |
| Fire mode | AutoFire at FireInterval 1.4 but **1-round magazine**: real cycle ≈ AutoReloadDelay 0.2 + ReloadTime 2.0 = 2.2 s (inferred) |
| Spread | Ground 0.6°, Air 2.5°, no bloom |
| Magazine | Size **1**, ReloadTime **2.0**, InkPerRound 25 (TopUp never runs: it needs Ammo ≥ 1) |
| Damage | direct **150** (rockets ignore zones) + splash (DirectSplash) lerp(90, 25, d/10) in SplashRadius 10 with LOS, centre +2.8 → any direct hit splats |
| Range / projectile | Range 98; Speed **82**, straight forever (Gravity 0, Drag 0), Lifetime 1.2 (bursts mid-air ~98-100), Radius 1.2, no solve |
| Paint | Impact 8; BurstPaintRadius 11; ExplosionFxRadius 12 (fireball; FXController ROCKET_SHAKE 0.75) |
| ADS zoom | FovKick -16, Boom -6, SpreadScale 0.3, InTime 0.25, MoveSpeed 10. TP 39.3° (×1.37); FP 75.7° (×1.25, inferred) |
| Move | MoveSpeedFiring **12**; zoomed 10 |
| Recoil | **0.03** (≈1.58° peak, inferred) |
| Tip | (-0.361, 0.582, -2.302); 0.382 off; 3.3 studs |
| Passives | BigBang (SplashRadius ×1.12), HotLoader (Reload ×0.85 → 1.7), LongFlight (Lifetime ×1.2, Range ×1.2 → 118) |
| Visuals | renderer kind "Rocket" (pooled body + fins + flame/smoke + ink trail), `PlayExplosion` + "RocketBoom" |

### 2.6 Ink Pistol (`InkPistol`) — src WeaponConfig L253-299
| Field | Value |
|---|---|
| Class / slot / reticle | `Shooter` + `SemiAuto`, Slot **Secondary**, Reticle "Shooter", Sound "Pistol", Special InkTempest 170 |
| Fire mode | one shot per press; a press during the cooldown waits in FireBuffer 0.16; client sends BeginPrimary/EndPrimary; server arms one shot per press (window FireBuffer + PressSlack 0.25 = 0.41 s, Weapon.SemiAuto) |
| Interval | FireInterval **0.15** → max 400 RPM |
| Spread | Ground 2, Air 6, FirstShotScale 0.5, BloomPerShot 0.35, Recovery 0.3 |
| Magazine | Size **12**, ReloadTime 1.1, InkPerRound 1.5 → 18 ink; TopUp every 0.092 s |
| Damage | 32 body / 56 head / 26 limb; 7 body or 4 heads |
| Range / projectile | Range 59; Speed **154**, StraightTime 0.38, Gravity 100, Drag 0.5, Lifetime 0.75 (sky ~112), Radius 0.6, BallisticSolve; level lands **100** |
| Paint | Impact 3.4, Trail 1.6, Every 5, First 10 |
| ADS zoom | FovKick -14, Boom -6, SpreadScale 0.5, InTime 0.15, MoveSpeed 17. TP 40.9° (×1.31); FP 77.3° (×1.22, inferred) |
| Move | MoveSpeedFiring **21.6** (fastest); zoomed 17 |
| Equip | SwitchTime 0.3; **Quick Draw** passive ×0.5 → 0.15 s (the only per-weapon `SwitchTime`) |
| Recoil | 0 |
| Tip | (-0.256, 0.56, -1.569); 0.262 off; 1.9 studs |
| Passives | QuickDraw (SwitchTime ×0.5), ExtendedClip (Size +4 → 16), SteadyAim (Spread ×0.7) |

### 2.7 Ink Grenade (`InkGrenade`, sub weapon) — src gameplay_hud_new/build/server/after/SubWeaponConfig.lua L20-135 (10-16)
| Field | Value |
|---|---|
| Class / slot | Kind "Bomb", Slot **Utility** (the throwable slot equips no WeaponClient; SubSpecialController throws it, BombService validates). Hold G to aim (arc preview), release throws (DIGEST ABIL). ReturnAfterThrow → back to the previous slot |
| Cost / limits | InkCost **50** (half the tank, paid on release, needs ≥ 50); **GrenadeCooldown 10 s** after every accepted throw in a live match (players + bots; record attr `GrenadeLockedUntil`; early throw → "Cooldown"); Validation.MinThrowInterval 0.25; MaxActivePerOwner 4 |
| Throw | SpawnHeight **5.4** above the feet; Speed **72**; PitchOffset 0.28 rad; Min/MaxPitch -0.3 / 1.1 rad; UpBoost 6; InheritVelocity 0.4 (clamped MaxInheritSpeed 60); level first contact ~48.5 studs, longest ~65 |
| Flight | Gravity 96; Bounce Restitution 1.35, FloorDamping 0.45, WallDamping 0.6, FloorNormalY 0.6; Fuse **0.95 s** from the first floor contact |
| Blast | Radius 12 (to feet + 2.8), FullDamageRadius 2, Damage 140 → 40 (k²), LosHeight 1.2 |
| Paint | Radius 10.8 + 5 satellites (2.8-4.8) |
| Camera | Shake 0.6, RumbleRange 56 |
| Visual | Model "InkGrenade", Diameter 1.6, ArcBeadEvery 2 steps, ArcMaxBeads 50, ArcBeadSize 0.35, Telegraph beeps 0.3→0.1 s (cosmetic; BombBeep never played, DIGEST WEAPONS-11), Swell ×1.35, DangerRing |
| Server origin check | MaxOriginOffset 6 studs vs history (+0.15 s window) + the same origin lead (0.1 s slack, max 0.35 s, 36 studs) |
| Zoom / recoil / anim | no Zoom block; no recoil; puppet "ThrowWindup" / "Throw" / "ThrowCancel" actions |
| Passives | LongThrow (Throw.Speed ×1.12 → 81), ShortFuse (Fuse ×0.75 → 0.71), BigSplash (Blast.Radius ×1.1 → 13.2) |
| Bots | MinRange 24, MaxRange 80, MinInk 58 |

### 2.8 Quick Melee (`Melee`) — src gameplay_new_live/melee/new/MeleeConfig.lua L42-84 (10-14)
| Field | Value |
|---|---|
| Input / slot | F / pad R3 / touch MELEE (InputController.MeleePressed) → `WeaponController.tryMelee` (L1159); not a slot, works with any gun in kid form |
| Damage / reach | **70** (3 hits from 200), Range **2.6** studs chest → hurtbox surface, HalfAngle **60°**, MaxTargets 1, walls block |
| Timing | WindUp **0.25 s** (press → hit), Cooldown **0.9 s** (start → start), no ink; Motion Strike 0.07 / Hold 0.08 / Recover 0.28 (MeleeMotion Duration 0.68 s), HoldsTrigger **0.4 s** (no shot) |
| Server slack | RangeSlack 0.75 studs, AngleSlack 15°, CooldownSlack 0.05 s; victims rewound by the shots' view delay; attacker chest carried along velocity (origin lead) |
| Wire | `RequestMelee { Seq, ClientTime, Direction }` (rate burst 3, 2/s); record attr `MeleeAt` (others play the swing) |
| Aim | chest = ShotMath.GetChest(feet), direction = `CameraController:GetAimRay().Direction` (L1099-1105) |
| VFX / SFX | SplatSize 1.1, Globs 5, GlobScale 0.55, MissGlobs 3, WallReach 0.6; RollerFlick / InkHitBody / InkHitWall, Volume 0.8 |
| FP | the view gun moves through `Kid.InspectView` (melee CHANGES); camera unchanged |
| Rollback | MeleeConfig attribute `Enabled = false` |

---

## 3. `ReplicatedStorage.Shared.Weapons.Arsenal` + `WeaponTuning` (runtime effect)

**Arsenal** (src: admin_dashboard/build/agents/weapons/pull/Arsenal.lua, 10-14). Pure; WeaponService runs it authoritatively,
WeaponController predicts with it (ArsenalPredictor).
- `slotState` L92: each slot's Magazine / FireInterval / SwitchTime come from `WeaponTuning.resolve(itemId, passives)`.
- `Switch` L174: ready at max(time + slot.SwitchTime (0.3), lastShot + FireInterval); cancels a reload; each slot keeps its Ammo.
- `IsReady` L197 ("Switching" / "Reloading"), `CheckFire` L207 (+ "NoAmmo"), `Fire` L221 (consumes 1 round; returns
  AutoReloadAt = shot + 0.2 when emptied).
- `StartReload` L253 / `CompleteReload` L283: ends at start + ReloadTime, adds min(missing, ink / InkPerRound).
- `TopUp` L314 (`TopUpDelay` **0.5 s**, L90): the gun in hand, fired since it came into hand, gets +1 round every
  ReloadTime/Size from 0.5 s after its last shot, paid InkPerRound; no reload state; a shot stops it; skipped while reloading,
  switching, empty (auto reload owns that) or full. Server only (WeaponService.stepReloads L1933-1972, paid with
  `CharacterService:AddInk(id, -cost)` so the tank's kid-refill delay is not reset). **ArsenalPredictor has no TopUp**:
  the client adopts the server's Ammo only once "settled" (RTT + SETTLE_MARGIN 0.35 s without an own action)
  (src: admin after/ArsenalPredictor.lua L42, L156, L194; DIGEST WEAPONS-9). The WeaponController header (L43-48) still says
  a part-used magazine never refills — stale.
- `Refill` L133: every (re)spawn: full magazines, slot 1 active.

**WeaponTuning** (src: admin pull WeaponTuning.lua, 10-14) + PassiveConfig (weapons_redesign/code/new, 10-13).
- `resolve` L117: deep-copies the WeaponConfig / SubWeaponConfig entry and applies each passive's Mods (`Op "*"|"+"`, dotted
  Path; `SwitchTime` defaults to 0.3); memoised + frozen. `Enabled()` = module attribute `Enabled` else
  `PassiveConfig.EffectsEnabled` (true).
- Unlocks at 10 / 50 / 150 kills with that weapon; `Slots` = 2 equipped per weapon; bots never get passives.
- Server: `passivesFor` (WeaponService L953) at every equip → record `Passives` + combatant attribute `Passives_<Slot>`
  (comma list); `activate` (L921) runs the gun from the derived definition, so FireInterval / spread / pellets / charge / zoom /
  falloff / range / splash validation follow it. Changes apply on the next spawn.
- Client: `syncArsenal` (WeaponController L1393) reads `Passives_<Slot>` → `ArsenalPredictor:SyncSlots`; `equip` (L850) builds
  the weapon from `WeaponTuning.resolve` (and `AdminTuning.applyFireRate`) and rebuilds when the key changes.
- Paths changed by passives that matter to FP/anim: `Zoom.InTime` (QuickScope / FastScope ×0.6), `Charger.ChargeTime`
  (×0.9), `Magazine.ReloadTime` (×0.85 on 5 guns), `SwitchTime` (pistol ×0.5), `FireInterval` (burst ×0.9). **Any FP animation
  timing must read the derived definition (`weapon.Definition` / `Arsenal.GetSlot(state).Magazine` / `slot.SwitchTime`), not
  raw WeaponConfig.**

---

## 4. Client fire path

### 4.1 `StarterPlayer…Client.Controllers.WeaponController` (src: settings_inkshot/build/zoom/after, 10-15; 2252 lines)
Bound with `RunService:BindToRenderStep("InkwaveWeapon", Camera + 2, update)` (L2094) — after the camera (and after the view
gun is placed on `CameraController.Rendered`).

`update(dt)` L1554, per frame in this order: `syncArsenal` (L1393) → `stepArsenal` (L1413: predicted reload completion,
pending auto reload, `AutoReload.ShouldStart`) → `equip(activeWeaponId())` (L850) → `TriggerGate.Step` → `stepInspect` →
`stepMelee` (L1191) → `syncZoom` (L1514: `weapon:SetZoom(IsDown("Zoom"))`, unlatch when it can't) → `syncTrigger` (L1496:
Fire down AND Gameplay context AND TriggerGate open AND `now >= melee.HoldUntil` → `BeginPrimary/EndPrimary`) →
`sendActions` (presses + zoom changes go out BEFORE the frame's shots) → `weapon:Predict(dt)` → `handleShot` per shot →
`sendActions` again → dodge requests → `MovementController:SetWeaponMoveSpeed(weapon:GetMoveSpeed())` (L1584) +
`SetWeaponBusy` + zoomed `SetFireFacing(0.15)` → `applyPresentation` (L765) → `sendAim` (L1527, AimUpdate ≤ 20 Hz).

Input edges (Init L1988-2087): `FirePressed` → `TriggerGate.Press` → `BeginPrimary` (+ cancel inspect); `FireReleased` →
`EndPrimary`; `SlotPressed` → `selectSlot` (L1358); `SlotCyclePressed` → `cycleSlot`; `ReloadPressed` → `startReload`
(L1337); `InspectPressed`, `ZoomPressed`, `MeleePressed` → `tryMelee`; `SubWeaponPressed` / `SpecialPressed` / `MapPressed` /
`FormChanged` / `CharacterRemoving` cancel inspect; `CharacterAdded` → ink reset, `arsenal:Respawn()`.

**Aim solution** `getAimSolution` L443-461 (the shot origin):
```
chest   = ShotMath.GetChest(ShotMath.GetFeet(root.Position))          -- feet + 4.2 (kid; never squid here)
forward = CameraController:GetAimRay().Direction.Unit                 -- rendered camera incl. recoil + shake
aimPoint= CameraController:GetAimPoint(280)                           -- world hit / magnetized onto a hostile
muzzle  = ShotMath.GetMuzzle(chest, forward)                          -- chest + flatRight*1 + up*0 + aim*2
origin  = muzzle, or ShotMath.GetFallbackOrigin(chest, forward) (= chest + aim*1.2) when chest->muzzle is blocked
Direction = ShotMath.Converge(origin, aimPoint, forward)              -- origin -> aimPoint; camera forward if < 8 studs or behind
```
This is the "chest 4.2 + right 1 + forward 2" of the 2026-10-11 notes (trail_near_fade, muzzle_vfx CHANGES; WeaponConfig L79-88;
ShotMath L62-95). The origin is **root-based only — never the camera, the eye or the view gun** (WeaponController header L24
"never visual rig parts"). `WeaponClient:GetAimSolution` (L655) then applies `Ballistics.CorrectDirection` for BallisticSolve guns
(no change inside Range since straight shots).

**Aim ray** (CameraController L796-831, lobby_camera/code/new 10-18; AimSolver L81-88 / L165): ray from the rendered camera
CFrame; its start is slid along the view to be level with feet + `StartHeight` **5.2** (`along = max(0, (feet+5.2 − cam)·fwd)`),
so geometry between the camera and the body never blocks it. `GetAimPoint` raycasts 280 studs; if a hostile capsule is under the
crosshair first, the point moves onto its axis at the crosshair height (clamped feet+0.8 … head−0.48).

`handleShot(current, shot)` L1464-1494 — **the one place every local shot passes** (one call per round of a burst, one per pump,
one per sniper release):
1. `send("RequestWeaponFire", current:BuildServerRequest(shot))` — payload `{ Seq, WeaponId, Origin, Direction (pre-spread),
   ClientTime (server clock, Workspace:GetServerTimeNow), Charge?, Variant? }` (WeaponClient L310).
2. `arsenal:NoteShot(ClientTime)` → pending auto reload when emptied.
3. `current:RenderShot(shot)` → archetype renders (Shooter: one `renderer:Spawn("Shot", shot.Origin, pellet*Speed, {Predicted
   = true, HitTargets, OnImpact})` per pellet after `GetFinalDirection` = seeded spread; Charger: `PlayBeam(shot.Origin, end)`;
   Blaster: Rounds.RenderPredicted "Rocket").
4. Charger: `predictChargerPaint`.
5. `WeaponController.LocalShot:Fire(shot)` (FXController: sound + muzzle hint).
6. `CharacterVisualController:PlayAction(id, "Fire")` (+ "Flick" for rollers).
7. `MovementController:SetFireFacing(0.5)`.
8. `if Definition.Recoil > 0 then CameraController:AddRecoil(Recoil)`.

Other events already exposed: `WeaponChanged(id?)`, `SlotChanged(slot, item?)`, `AmmoChanged(ammo, size)`,
`ReloadChanged(reloading, endsAt?)` (all from `announce` L1304-1335, which also calls `CharacterVisualController:SetHeldWeapon`),
`EmptyClicked`, `LocalImpact(impact)`, `InspectChanged(active)`, `MeleeChanged(true)`. Sounds: "ReloadStart" (startReload L1352),
"ReloadEnd" (stepArsenal L1434), "WeaponSwitch" (selectSlot L1375); reload pitch clamp(1.5/ReloadTime, 0.8, 1.25) (L1295).
`applyPresentation` L765-836: per-frame camera effects (`GetCameraEffects(aimFovScale)` → `SetFovKick("Weapon")`,
`SetBoomModifier("Weapon")`), zoom look scale (`GetZoomLookScale(ScaleKick(FovKick, aimFovScale))` × AimSensitivity →
`SetLookScale("Zoom")`), `IsAimHeld` edge → puppet "AimStart" / "AimEnd" (+ Roller "Roll", Splatling "Spin"), weapon sound loop
(Charger "ChargerCharge" pitch 1+0.3c, vol 0.55).

DevBridge (Studio): State, SetLatency, ResetStats, Trigger, Move, Jump, Slot, Cycle, Reload, Arsenal, Zoom, Inspect, Melee,
PredictInk, ShotProbe, Ping.

**Register limit:** the main chunk is at Luau's 200-register limit — one spare top-level local left; AimSettings is required
inside `applyPresentation` for that reason (L774; settings_inkshot/build/zoom/CHANGES.md L60-63).

### 4.2 `ReplicatedStorage.Shared.Weapons.WeaponClient` (src settings_inkshot/build/zoom/after, 10-15)
Framework per equipped weapon. `BeginPrimary` L245 (queues action, `_pressTime`), `EndPrimary` L257, `CanFire` L277,
`Predict` L301 (archetype `Step`), `BuildServerRequest` L310, `GetReticleState` L346 `{Kind, Spread, Charge, CanFire, LowInk,
TargetHostile, Zoom}`, `GetMoveSpeed` L374 (archetype hook, else `MoveSpeedFiring` while `now < _firingUntil`; zoomed →
`Zoom.MoveSpeed` = min(zoom, firing)), `IsAimHeld` L427 (zoomed or archetype hold), `GetCameraEffects` L441, `CanZoom` L468,
`SetZoom` L486 (BeginZoom/EndZoom actions ≥ 0.1 s apart), `IsTriggerActive` L551 (held or a press within FireBuffer 0.16),
`CanUseWeapon` L597 (combatant, controls, CharacterState.CanFire, `IsWeaponReady` (switch/reload), `MovementController:CanFire`),
`MarkFiring` L620 (`_firingUntil = now + 0.35`; Shooter calls it every frame the trigger is active), `TrySpendInk` L626
(magazine → `SpendRound`), `GetAimSolution` L655, `FireShot` L679 (Seq, `ShotMath.ShotSeed(id, seq)`, cone remembered),
`GetFinalDirection` L711 (`Spread.Deviate` with the seed: the server's spread exactly).

Archetypes (mirror 10-13): **Shooter** `step` L94-149 (accumulator; shotTime = max(now+cooldown, last+spacing); bloom, zoom
spread scale, `ShooterRules.BurstCount / SpacingAfter`, semi-auto breaks after one), `renderShot` L156. **Charger** `step`
L93-149 (charging, `ChargeAt`, `setLaser` L56 with provider = `Context.GetAimSolution()` origin/direction; release → `FireShot(...,
charge)`), hooks `GetMoveSpeed`, `GetCameraEffects`, `IsBusy`, `GetLoop`, `IsAimHeld`, `RenderShot` → `PlayBeam`. **Blaster**
`step` via `AutoFire.Step` (no GetMoveSpeed hook → MoveSpeedFiring via MarkFiring in AutoFire L65).

### 4.3 Small children of WeaponController
| Module | Copy | Rule |
|---|---|---|
| `TriggerGate` | gameplay_new/code_map/src (10-14) | shut while not alive; opens when Fire is released while alive or on a physical press while alive (fire_after_death fix 10-08) |
| `AutoReload` | same | `ShouldStart` only for an EMPTY magazine, not reloading, not due, ≥ `RetryInterval` 0.5 s since last try |
| `InspectGate` | same | blockers Dead/Locked/Map/Menu/Movement/NoGun/Fire/Charge/Zoom/Switch/Reload/Grenade; Fire/Zoom snap it; RestartSpacing 0.5 |
| `InkPredictor` | admin pull (10-14) | serverInk − spends newer than (RTT + 0.05); history 2 s |
| `ArsenalPredictor` | admin after (10-14) | SETTLE_MARGIN 0.35 s; `SpendRound`, `NoteShot`, `Reconcile`, `KeepFull` (admin InfInk); no TopUp |
| `AimSettings` | settings_inkshot zoom after (10-15) | AimSensitivity 0.2-3 (×zoom look), AimFovScale 0-1 (×zoom FovKick, camera only), ToggleAim; attribute `AimSettingsEnabled=false` = rollback |

### 4.4 Remote shots (others' shots on my screen)
`onShotFired` L1648 (also `ShotsFired` batches via ShotCodec): ignores my own; `module.RenderRemoteShot(renderer, definition,
shot, color, age ≤ 0.1)` from `shot.Origin` (= the server-validated gameplay origin) along the server's final Direction (Shooter
re-derives pellets from Seed); puppet actions from `GetRemoteActions` (Charger: AimStart/AimEnd/Fire) else "Fire".
`onAimSnapshots` L1690 → `CharacterVisualController:SetAim` (upper-body aim of others).

---

## 5. Server

### 5.1 `ServerScriptService.Server.Services.WeaponService` (src gameplay_new_live/melee/live_after, 10-14; 2340 lines)
Constants (L250-260): `MAX_MUZZLE_DISTANCE = MaxMuzzleOffset 6.32 + MuzzleSlack 2 = **8.32 studs**`, `MUZZLE_RISE = MuzzleForward
+ max(MuzzleUp, 0) = 2`, `TIMING_SLACK = 0.03`. Schema `validateFire` L273: Origin vector3, Direction **unitVector**, ClientTime
≥ 0, Charge 0..1.

Latency helpers: `oneWayLatency` L419 = `Player:GetNetworkPing()/2` (never a client claim); `timingAllowance` L434 =
clamp(oneWay + 0.2, 0, 1.0); `rewindAllowance` L439 = clamp(oneWay + 0.1, 0, 0.3); `originLead` L445 = clamp(oneWay + 0.1, 0,
0.35) (bots 0); `anchored` L454 = ClientTime moved up to `now − allowance`.

`submitFire` L1479-1651 pipeline: schema (Weapon.Malformed) → combatant → Seq (Duplicate / SequenceJump; contiguous = predictable
seed) → equipped weapon id (NotEquipped) → `CheckClock` (|skew| ≤ 1.0, future ≤ 0.25) → ends inspect → ControlsLocked →
CharacterState.CanFire + root (CannotFire) → `anchored` → `Arsenal.CheckFire(timed.ClientTime, 0.03)` (Switching / Reloading /
NoAmmo, Low reports) → archetype `Validate` (semi-auto press, charge clock) → interval (behaviour hook: burst spacing) /
admin fire rate → `FireValidator.CheckRate` (FireRate Medium / FireBurst Low) → `clientTime = Anchor(ClientTime, rewindAllowance)`
→ **`validateOrigin`** → ink (magazine: `MarkInkUse`; else TryConsumeInk) → `CommitShot` → `Arsenal.Fire` + auto reload +
`publishArsenal` → seed → `ValidatedShot {Origin, Direction, ClientTime, SpawnTime = clientTime, ViewDelay, Seed, Grounded,
Zoom = Zoom.Factor(record.ZoomSince, ClientTime)}` → `behaviour.Resolve` → AimRelay:SetAim(direction) → `sendShotFired`
`{ShooterId, WeaponId, Origin, Direction = final, Seed, ServerTime = clientTime, Charge, Variant (validated only)}`
(relevance ≤ 600 studs, batched) → `ShotResolved`.

`validateOrigin` L1364-1412:
1. distance = min over the HitHistory chest (feet + 4.2) in [rewind − 0.15, now] and the current root chest.
2. If > 8.32: carry the newest chest along the server-observed velocity (0.1 s span) for `originLead` s, capped 36 studs
   (`FireValidator.LeadPoint`), accepted if within 8.32 and the carry line is not blocked.
3. Refuse if still > 8.32 (Weapon.Muzzle, Medium).
4. W1 height cap: `origin.Y ≤ top + 2 + 2 + |vy|×0.25` (top = highest chest in the window / carried chest).
5. LOS from the nearest history chest (or carried chest) to the origin; blocked → `GetFallbackOrigin(from, direction)`.

**What the server trusts:** Direction (only unit-length checked; spread is re-rolled from the seed, not checked against the relayed
aim — inferred from code: `direction = fire.Direction.Unit`, no AimRelay comparison); Origin (within the checks above);
ClientTime (bounded by measured latency); Charge (capped by the server's charge clock). Never trusted: spread, damage, hits,
ammo, ink.

Other: `GetMuzzlePosition` L1339 (server muzzle = same ShotMath; bots), `submitAction` L1679 (BeginZoom latency-anchored,
EndZoom, Begin/EndPrimary, inspect), `submitSwitch` L1820, `submitReload` L1877, `stepReloads` L1933 (reload completion,
**TopUp**), `onCharacterSpawned` L1296 (Refill), melee `SubmitMelee` L2068 → `WeaponService.Melee`.
Remote rate limits (Remotes, gameplay_hud_new pull 10-16; `c2s(payload, owner, burst, perSecond)`): RequestWeaponFire burst 30 /
40 per s; RequestWeaponAction 20 / 20; AimUpdate 10 / 25 (unreliable); RequestSwitchSlot 12 / 10; RequestReload 4 / 4;
RequestMelee 3 / 2; RequestThrowBomb 4 / 3.

### 5.2 `WeaponService.FireValidator` (src admin pull, 10-14)
`CheckSequence` L82, `CheckClock` L95, `refilledBudget` L111 (capacity = interval×(1+3) + min(arrival gap, 1 s)), `CheckRate` L129
(spacing: ClientTime ≥ last + interval − 0.015 → else "FireRate"; budget < interval − 0.015 → "FireBurst"), `Allowance` L145,
`Anchor` L151, `LeadPoint` L160, `CommitShot` L178, `ViewDelay` L192 = clamp(now − ClientTime + 0.05, 0, 0.3).

### 5.3 `ProjectileService` + `Simulator` + `HitHistory` (src admin pull + proj/, 10-14)
- `recordHistory` L228: every server frame, each combatant's feet, hurtbox height (kid 5.8 / squid 2.2), alive (HistoryDuration
  1.0 s).
- `Spawn` L596: SpawnTime clamped to [now − 0.3, now], ViewDelay [0, 0.3]; caught up at once (`CATCH_UP_STEPS` =
  ceil(0.3/STEP)+2 = 20); every step samples victims at (step time − ViewDelay); world tested before characters.
- `Hitscan` L666 (sniper), `GetChestDistance` L736 / `FindChest` L748 (kid chest 4.2 above history feet),
  `GetObservedVelocity` L765, `IsLineBlocked` L774. Damage via DamageService; hit zone on the lag-compensated hurtbox; Falloff.
- Paint session change cancels in-flight rounds.

### 5.4 Not enforced by the server
`MoveSpeedFiring`, charging speed and zoom MoveSpeed are client-only (`MovementController:SetWeaponMoveSpeed` →
`driverInput.MoveSpeed`, mirror MovementController L691/L857). `MovementValidationService` has no weapon references
(grep, mirror 10-13); it only checks state speed envelopes (SpeedTolerance 1.3 + 6 studs/s, Sustain 2 s ×1.3).

---

## 6. Visuals

### 6.1 `StarterPlayer…Client.Rendering.ProjectileRenderer` (src mirror, 10-13; 1417 lines)
- RenderStepped loop (`Start` L1359): `stepVisuals` → bursts → `stepLasers` (L562) → flares → tier refresh → **muzzle flush**
  (L1378-1389: each queued shot gets the nearest barrel hint within `HintRadius` 1.5 → `ShotVfx:MuzzleShot`, else the old
  `Muzzle` splash + `MuzzleMisses`) → `ShotVfx:Step` → one `BulkMoveTo`.
- `Spawn` L1083: kinds "Shot" / "Rocket" / "Blast"; `NearCamera` = not a rocket AND `Predicted` AND origin < `Trail.NearSpawn` 9
  studs from the camera; queues the muzzle splash (`queueMuzzle` L364; rockets scale `Muzzle.Rocket` 0.62); remote rounds
  fast-forwarded by Age (≤ 0.1 s), no muzzle if Age > 0.3.
- `stepVisuals` L1017 / near reveal L1053-1066: a NearCamera round draws nothing until `NearStart` **7** studs from the camera, its
  head fades in over `NearFade` **3** studs, then the trail starts (`StartTrail`). Measured 10-11 FP: nearest trail start 6.4
  studs (before ~2.4).
- `PlayBeam` L511 (sniper): ribbon from `from` (= shot.Origin) to the first wall + impact; queues a Big muzzle (Muzzle.Beam 0.62).
  **Not near-faded.**
- `SetLaser` L527 / `stepLasers` L562: laser part from the provider origin (= gameplay muzzle) + `ShotVfx:Orb` at that origin
  (size = width × 4.6, 0.37-0.92 studs; clamp 0.3-1.1).
- `HintMuzzle(origin, barrel)` L1267 (max 64/frame), `PlayMuzzle` L1255 (External: Super Jump launch), `PlayInkSplat` L1302,
  `PlayInkGlobs` L1315, `PlayInkGoo` L1325 (GooBursts presets, `cameraSafe`), `PlayExplosion` L836 (+`Exploded` signal).
- `MAX_ROUNDS` 160, `ROUND_STRETCH` 2.4, `HEAD_SCALE` 0.62, `MUZZLE_MAX_AGE` 0.3.

### 6.2 `ProjectileRenderer.ShotVfx` (src mirror, 10-13; 2445 lines)
- `nearReveal` L782: shown when distance ≥ 7; head transparency = clamp(1 − (d − 7)/3, 0, 1).
- `barrelTip` L1309: if the barrel's model name is in `MuzzleShot.Tips` → (Grip part, measured tip, yawed barrel axis GunYaw 16°)
  else the attachment position.
- `MuzzleShot(barrel, origin, direction, color, rounds, big)` L1326-1404: refuses if tip > `MaxGap` **6** studs from the shot's
  origin; culled past the tier MaxDistance (120 / 170 / 220); scale 1 (+0.06/extra pellet, max 1.4; Big 1.5); **`Near`: barrel ≤ 5
  studs from the camera → ×0.7** (L1349-1351, "first person"); flash + spikes + ring along the barrel axis; streak from the tip to
  the shot's path `Reach` 3.5 studs past the tip (Width 0.4 → ×0.45, Life 0.08 s); globs (1, Big 2, +1 / 3 pellets) within
  DripDistance; drip chance Medium 20 % / High 30 %, ≤ 1 / 0.35 s per barrel. Per-frame budget = tier MaxImpactsPerFrame
  (6/10/14) shared with `Muzzle`; over it only the flash.
- Rigs: `newRig` L1162 / `takeRig` L1220 / `stepRigs` L1408: one pooled `InkMuzzleRig` per barrel, emitters LockedToPart,
  moved every Step to the barrel (local offset kept), pooled after `Hold` 0.25 s, `MaxRigs` 24.
- `Muzzle` L1125 (old splash at the origin), `Orb` L1441, `GooBurst` L1899, `Step` L2047.

### 6.3 `Shared.Config.ShotVfxConfig` (src mirror, 10-13)
`Trail` L692 (WidthPerRadius 1.086, Min 0.32 / Max 1.4, Lifetime 0.13, unlit paint colour, **NearSpawn 9 / NearStart 7 /
NearFade 3**); `Head.Scale` 0.62; `Drip.Every` 7; `Beam` L755 (Duration 0.24, WidthScale 2.2); `Muzzle` L771 (Scale 0.4, Globs 2,
Group 0.6, Beam/Rocket 0.62); **`MuzzleShot` L792** (Scale 1, PerExtraRound 0.06, MaxScale 1.4, Big 1.5, Near {5, 0.7},
FlashAhead 0.25, MaxGap 6, GunYaw 16°, `Tips` L806-813 per gun, HintRadius 1.5, Streak, Globs, Dribble, Hold 0.25, MaxRigs 24);
emitters `MuzzleFlash` L370 (splat flipbook 0.3→1.1 studs, 0.12-0.14 s, FacingCamera), `MuzzleSpikes` L392 (4, 26-38 studs/s,
16° cone, drag 18), `MuzzleRing` L414; `Orb` L836; `Quality` L1109 (Low / Medium / High: CountScale 0.5/0.75/1, MaxDistance
120/170/220, MuzzleShot {Spikes, Ring false/true/true, Streak, Dribble 0/0.2/0.3}). There is **no per-gun muzzle look** today:
only size (Scale / Big / pellets) and tip position differ by gun.

### 6.4 `StarterPlayer…Controllers.FXController` (src gameplay_new_live/slide/after, 10-14; 2519 lines)
- `hintBarrel(id, origin)` L1388: `CharacterVisualController:GetAttachment(id, "Muzzle")` (the held gun's Grip.Muzzle; **in first
  person the same attachment, moved onto the view gun**), rejected if > MaxGap 6 from origin, → `ProjectileRenderer:HintMuzzle`.
- `onLocalShot` L1530 (LocalShot): shot cues (`FeedbackMap.soundOf`), then for non-Roller/Slosher: `hintBarrel(localId, origin)`
  and recipe "MuzzleSplash" (FXConfig mist, High only) at the barrel position.
- `onShotFired` L1408 (remote): charge telegraphs, `hintBarrel`, positional cues.
- `onEmptyClicked` L1557 ("DryFire" at the muzzle attachment). `shake` L390 (`CameraController:AddShake`), `punch` L402 (FOV
  "FxPunch" kick × CameraShake setting), RPG fireball shake 0.75 (L158, L2429).
- **No per-gun recoil or camera kick here**; the only per-shot camera kick is `WeaponController.handleShot → AddRecoil`.

### 6.5 Camera recoil (`CameraController.CameraEffects`, lobby_camera mirror 10-18; `CameraConfig.Recoil`)
`addRecoil`: kick velocity += amount × **3151.27 °/s** (55 rad/s per unit), capped **171.9 °/s**; critically damped spring
Omega **22**; kick clamped **−0.57° … +2.01°** pitch-up. The aim ray comes from the rendered camera, so recoil really moves the aim.
Peak kick ≈ v0 / (22·e) (inferred): Shotgun 0.74°, RPG 1.58°, Sniper 0.26°, AK / Pistol / Burst 0. Puppet "Fire" (PuppetAnimator
L632-636, lobby_camera/code/new 10-18): AimHold 0.5 s + RecoilImpulse **7** (Omega 22, Zeta 0.45; CharacterVisualConfig mirror
L219-223) — the same for every gun, and **ViewGun does not read it** (ViewGun Input has no recoil field; only `Aiming =
kid.AimBlend`).

### 6.6 First-person view gun (context; owned by the camera/char map)
`CharacterVisualController.onCameraRendered` L966-1018 (lobby_camera mirror 10-18) places the local puppet's own gun parts at
`ViewGun.step` (Grip at camera × Offset (1.05, −1.15, −1.75), ZoomOffset (0, −1.25, −2.9) when
`CameraController:GetLookScale("Zoom") ~= nil`, HipAngles (2, 6, 7)°, ReloadDrop 0.5 / Tilt 30° / Roll 12° while the record's
**`ReloadEndsAt`** (server attribute, not the prediction) is in the future). FP is Studio-only (`CameraConfig.FirstPerson.StudioOnly
= true`): live players are always third person.

---

## 7. What differs in first person today (facts + inferred geometry)

| Topic | Today |
|---|---|
| Shot origin | unchanged: root-based chest (feet + 4.2) + 1 right + 2 forward. FP eye = feet + 3.45 (+0.35 forward). For a level aim the muzzle sits **0.75 up, 1.0 right, 1.65 ahead of the eye ≈ 2.07 studs** (inferred; notes say "~2 / ~2.4 studs"). |
| Visible barrel | the view gun's AK tip ≈ 3.8-3.9 studs from the camera, bottom right (muzzle_barrel_check 3.82; muzzle_vfx 3.9). Inferred camera-space tip ≈ (0.68, −0.71, −3.8) vs gameplay muzzle (1.0, +0.75, −1.65): the round line starts ~1.5 studs above and ~2 studs behind the visible tip. |
| Crosshair alignment | rounds converge on the aim point (Converge), so hits land on the crosshair point beyond 8 studs; under 8 studs (or a point behind) they fly parallel to the view from the muzzle → land ~1 right / ~0.75 up of the crosshair (inferred). LOS from the muzzle (not the eye) can be blocked by a ledge/corner the eye sees past; then the fallback origin (chest + aim×1.2) is used client-side only if chest→muzzle is blocked. |
| Trails | own rounds within 9 studs of the camera hidden until 7 studs, fade-in over 3 (all guns except rockets). |
| Muzzle shot | rides the view-gun tip (0.000 studs measured 10-11), ×0.7 when ≤ 5 studs from the camera; streak bends from the tip up to the round's line. Globs/drips fall right in front of the view gun (memory muzzle-shot: "could be skipped when Near"). |
| Sniper | laser + charge orb + beam ribbon start at the gameplay muzzle (≈2 studs from the eye, upper right), with no near-fade (inferred from ProjectileRenderer L511-525, L562-590). Scope magnification only ×1.81 in FP vs ×2.76 TP (same −40 kick on a wider base FOV). No scope overlay exists (DIGEST: "Sniper scope overlay — missing"). |
| RPG | rocket body spawns at the gameplay muzzle with no near-fade (rocket excluded from NearCamera). |
| ADS | ViewGun eases to ZoomOffset (centred under the crosshair); no per-gun sight offset; magnification smaller in FP for every gun (§2). |
| Recoil | camera AddRecoil only (shotgun / RPG / sniper); no view-gun kick per shot; AK/Pistol/Burst have no kick at all. |
| Reload pose | ViewGun drop/tilt from the server's ReloadEndsAt (one round trip late, inferred); TopUp has no pose. |
| Remote view | others see my shots from my validated (gameplay) origin with the muzzle shot on my third-person gun. |

---

## 8. Plugs in here

- **Plugs in here (per-gun FP fire event):** `WeaponController.handleShot` L1464 → after `LocalShot:Fire`, pass per-gun data to
  the puppet: `CharacterVisualController:PlayAction(id, "Fire", { WeaponId = shot.WeaponId, Charge = shot.Charge, Pellets? })` and
  have PuppetAnimator / ViewGun pick a per-gun fire clip. Risk **low** (one call site for every local shot). Keep it out of the
  main chunk (register limit): put the per-gun table in a child module or config.
- **Plugs in here (burst rounds):** burst index is only in Shooter client state (`ShooterState.BurstCount`, Shooter L94-149).
  Derive it in a WeaponController child from shot ClientTimes with `ShooterRules.BurstCount(def, prev, lastTime, shotTime)` (the
  same rule the server uses) rather than adding a ShotSpec field. Risk **low**. Do NOT put it in `Variant` (sent to the server in
  `BuildServerRequest`; the server echoes only validated variants).
- **Plugs in here (charge start / hold / full / release):** `applyPresentation` L800-815 already detects the `IsAimHeld` edge
  (Charger = charging) → "AimStart"/"AimEnd"; full charge = Charger `weapon:PlayCue("ChargerFull")` (Context.PlayCue L735);
  live charge = `weapon:GetReticleState().Charge`; release = `handleShot` with `shot.Charge`. Risk **low**. Note zoom also sets
  IsAimHeld (zoom ≠ charge: check `weapon:IsBusy()` for charging).
- **Plugs in here (reload start / end):** `startReload` L1337 (manual + auto, plays "ReloadStart") and `stepArsenal` L1424-1435
  (completion, "ReloadEnd"); or subscribe to `WeaponController.ReloadChanged(reloading, endsAt)` (fires for server-started reloads
  too, via announce L1323). Duration = `Arsenal.GetSlot(state).Magazine.ReloadTime` (passive-tuned). Feed ViewGun from the
  predicted reload instead of the record `ReloadEndsAt` (CVC L978 / L993). Risk **low**. TopUp rounds have no event except
  AmmoChanged (+1 steps) — and the client doesn't predict them (§3).
- **Plugs in here (equip / draw):** `SlotChanged` (announce L1311) / `selectSlot` L1358; draw length = `slot.SwitchTime`
  (0.3; pistol Quick Draw 0.15) and readiness = `state.ReadyAt` (Arsenal.Switch). Risk **low**.
- **Plugs in here (empty click / inspect / melee / zoom edges):** `EmptyClicked`, `InspectChanged`, `MeleeChanged`, zoom edge in
  `applyPresentation` (L790-799). Risk **low**.
- **Plugs in here (FP muzzle ink-goo at the view-gun muzzle):** option A — `FXController.onLocalShot` L1530-1555: `barrel` there is
  the view gun's Muzzle in FP; gate on `CameraController:GetFirstPersonBlend() >= CameraConfig.FirstPerson.HideAt (0.6)` and play a
  per-gun goo (`ProjectileRenderer:PlayInkGoo` / `PlayInkGlobs`, or a new `ShotVfx` set) at `ShotVfx.barrelTip(barrel)`. Option B —
  `ShotVfx.MuzzleShot` L1326 already branches on `Near` (L1349) and knows the gun (`barrel.Parent.Parent.Name`, as `barrelTip`
  does): add a per-gun look table to `ShotVfxConfig.MuzzleShot` (next to `Tips`) and an FP variant. Risk **low-medium**: rigs are
  pooled (MaxRigs 24) and share the per-frame budget with bots' shots; the rig rides the barrel because ShotVfx steps in
  RenderStepped after the view gun is placed on Rendered/BindToRenderStep (frame order per muzzle_vfx CHANGES). A new gun model
  needs its tip measured into `Tips` (GunYaw 16°).
- **Plugs in here (sniper scope overlay in FP):** state = `WeaponController:GetWeapon():IsZoomed()` + `GetZoom()` (0..1 ramp over
  InTime) + `GetReticleState().Kind == "Charger"` and `.Charge`; camera FOV from `applyPresentation` (L775-799, AimFovScale). The
  overlay belongs in the HUD (crosshair rig "Sniper" style already has `Zoomed = 70`, CrosshairConfig 10-19); hide the view gun
  while scoped in `CharacterVisualController.onCameraRendered` (L966, it already gets `Zoomed`). An FP-only deeper kick needs a new
  field (e.g. `Zoom.FirstPersonFovKick`) read in `WeaponClient.GetCameraEffects` L441 / `Zoom.CameraEffects` — camera-only, the
  server's zoom accuracy (`Zoom.Factor/SpreadScale`) is unaffected. Also move the laser/orb/beam start to the barrel in FP
  (Charger `setLaser` provider L56; `PlayBeam` from) for visuals only. Risk **medium** (look scale and FOV interplay, laser parallax).
- **Plugs in here (per-gun recoil / camera kick):** `WeaponController.handleShot` L1490-1493 (`Definition.Recoil` →
  `CameraController:AddRecoil`) and `CameraConfig.Recoil` (MaxKick 2.0° clamp, Omega 22). Camera recoil changes the real aim
  (GetAimRay uses the rendered CFrame) → **medium** risk (accuracy/balance; Zoom and AimSolver friction interact). A purely visual
  per-gun view-gun kick: add an input to `ViewGun.step` (e.g. `Kick`) fed from a per-gun impulse (or PuppetAnimator `kid.Recoil`,
  L957, after making "Fire" accept a per-gun impulse) — **low** risk. Charger `RecoilPerCharge` is defined but unused in matches.
- **Plugs in here (server validation of shot origin with an FP camera):** keep `getAimSolution` L443 root-based (camera never
  feeds the origin) → server needs no change. If FP rounds should start at the eye or the visible barrel: the server accepts any
  origin within 8.32 studs of the chest history, ≤ top + 4 + |vy|×0.25 high, with chest→origin LOS (`validateOrigin` L1364); an eye
  origin (0.75 below the chest) or an AK view-gun tip (inferred ~3-4 studs from the chest) both fit. Then also: `ShotMath.Converge`
  from the eye = the camera ray (zero parallax); remote players would see rounds leave my head (ShotFired.Origin = validated origin);
  bots / `GetMuzzlePosition` / Charger telegraph (server Charger L75) still use `ShotMath.GetMuzzle`. Risk **low** if unchanged,
  **medium** if changed (specs pin muzzle geometry: Weapons/OriginLead, FireValidator, ShooterClient, WeaponRange; trail
  near-fade & MaxGap 6 hint matching assume the gameplay muzzle).
- **Plugs in here (moving-while-firing rules for fast movement):** `WeaponClient.GetMoveSpeed` L374 (MoveSpeedFiring while
  `_firingUntil`, FiringLinger 0.35; `Zoom.MoveSpeed` = min; Charger hook `ChargerRules.MoveSpeed`) → `WeaponController.update`
  L1584 → `MovementController:SetWeaponMoveSpeed` (driverInput.MoveSpeed). A slide already ignores it (`MoveSpeed = nil` during
  the 0.45 s slide; firing allowed). Spread uses `CharacterState.Grounded` on both sides (KidAir → Air cone: AK 11° vs 5.5°;
  pistol 6 vs 2; burst 8 vs 3.2; shotgun 3 vs 1; RPG 2.5 vs 0.6), so a bhop/air-heavy movement widens cones server-side too. Change
  per-gun speeds in WeaponConfig (client-only: no server enforcement) — risk **low** for code, **medium** for balance; changing the
  Air/Ground rule needs both `Spread.ConeDegrees` callers (client Shooter L135 + L153 getSpread, server Shooter Resolve L111) — **medium**.

---

### Unverified
- WeaponController / WeaponClient / Zoom are from 10-15; WeaponService from 10-14; ProjectileRenderer / ShotVfx / ShotVfxConfig /
  archetypes from 10-13. No later edit is recorded in any CHANGES.md I found, but Studio-only edits by other sessions (or an
  InkSync/Rojo overwrite) after those dates cannot be ruled out.
- The ADS FOV / magnification numbers for first person and the recoil peak kicks are my arithmetic, not measured. The FP numbers
  assume the default FieldOfView 82 and AimFovScale 1.
- Whether `CameraController` applies the zoom's Boom in first person (boom modifiers vs the FP eye) — not read here (camera map).
- Geometry of the view-gun tip vs the gameplay muzzle in camera space is inferred (ignores HipAngles and sway).
- Server ignoring Direction vs the relayed aim: inferred from `submitFire` (no comparison found); not checked in archetype
  Validate hooks other than Shooter/Charger.
- `GetNetworkPing()` returning a round trip (all allowances halve it) is unverified (DIGEST WEAPONS-12).
- The 27 % bot muzzle-shot fallback is undiagnosed; the burst rifle's per-round muzzle shot was never fired live.
- `RecoilPerCharge` unused in matches: inferred from `handleShot` (L1490) and a grep (only Showroom / config / fixtures use it).
- Grenade client throw path (SubSpecialController arc from feet + 5.4) not read in this part.

### Risks (for an FP + fast-movement rework)
- **Register limit** in WeaponController's main chunk (1 spare top-level local): new hooks must live in child modules or inside
  functions (cached requires), or the script stops compiling.
- **Origin vs view parallax**: the gameplay muzzle is above and right of the FP eye while the visible barrel is below and right;
  close-range (< 8 studs) shots and corner/ledge shots don't land where the FP crosshair says. Moving the origin fixes FP but
  touches server validation, remote visuals and many specs.
- **Near-camera visuals** not covered by the near-fade: sniper beam, laser, charge orb, rocket body, muzzle globs/drips.
- **FP zoom is weaker** for every gun (sniper ×1.81 vs ×2.76) because one FovKick serves both views; a scope needs its own FP kick
  and look-scale match (`GetZoomLookScale` uses the FP FOV already).
- **Recoil changes aim**: stronger FP camera kicks alter accuracy and the 2.0° clamp; keep FP gun kick visual-only unless balance
  is re-done.
- **Fast movement**: origin lead (36 studs, 0.35 s) and the 8.32-stud tolerance were tuned for jump pads/falls; a much faster
  ground speed (> ~40 studs/s sustained with ping) may raise Weapon.Muzzle refusals at the "launch onset" (live_fix_shots
  "unverified" sliver). Air time widens cones (Air spread) on both sides.
- **Passive-tuned timings**: animation lengths must come from the derived definition (reload ×0.85, switch ×0.5, charge ×0.9,
  zoom ×0.6, burst gap ×0.9), not WeaponConfig.
- **Prediction gaps**: the client does not predict TopUp; ViewGun reload pose uses the server's ReloadEndsAt; reload/top-up
  animations driven from these will lag or mismatch under ping.
- **FP is Studio-only today** (`StudioOnly = true`): any FP feature also needs the live switch; shot logic is view-independent, so
  the third-person game is not at risk from FP-only visuals.
- **Shared hot files**: WeaponController, ProjectileRenderer, ShotVfx, FXController, CharacterVisualController are edited by many
  sessions; always re-pull and apply exact-string hunks (InkSync/Rojo overwrite risk).
