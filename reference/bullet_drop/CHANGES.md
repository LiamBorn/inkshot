# Straight shots (2026-10-12)

The user's request: "In the gameplay remove the bullet/ink drop, make it so that the bullet/ink drop shoots straight.
(But add a little bit of a bullet drop, see video reference of how it could look)". The reference is
`reference.mov`, a RIVALS shooting-range clip: rounds go straight to the crosshair, even at targets in the sky.
Overview frames are in `sheet_all.jpg`, the firing frames in `sheet_5s.jpg`, and the muzzle crops in `zoom_muzzle.jpg`.

## What changed (WIP place, Studio only — not in any repo)

This is a config-only change. `ReplicatedStorage.Shared.Config.WeaponConfig` changed `Projectile` blocks. The server
simulation (ProjectileService), the client prediction and renderer (ProjectileRenderer), the bots (BotWeapon) and the
lobby TestFire all read these blocks through the shared `Ballistics` integrator.

Rule: a round flies **dead straight** (no gravity, no drag) across its gun's whole `Range`
(StraightTime = Range / Speed). Past Range, a light gravity bends it down a little (100 studs/s², drag 0.5).

| Gun | StraightTime | Gravity | Drag | Lifetime | Level shot lands (from the feet) | Sky shot ends |
|---|---|---|---|---|---|---|
| Ink AK | 0.18 → **0.4** (64 studs) | 112 → **100** | 0.8 → **0.5** | 1.2 → **0.8** | 68 → **109** | ~124 |
| Ink Pistol | 0.18 → **0.38** (58.5) | 112 → **100** | 0.8 → **0.5** | 1.0 → **0.75** | 66 → **100** | ~112 |
| Ink Burst Rifle | 0.2 → **0.42** (77.3) | 112 → **100** | 0.8 → **0.5** | 1.2 → **0.74** | 84 → **128** | ~135 |
| Ink Shotgun | 0.12 → **0.22** (36.3) | 112 → **100** | 2.2 | 0.36 → **0.31** | 52 (fades mid-air, as before) | 52 |
| Gyre Splatling (retired, Gun Game) | 0.16 → **0.375** (60) | 112 → **100** | 0.8 → **0.5** | 1.2 → **0.8** | 66 → 104 | ~123 |

These stay the same:
- Speeds.
- `Range`, which sets the bots' fight and trigger distances, aim assist and the ballistic-solve window.
- Damage.
- Paint sizes.
- The RPG (already straight, 100 studs).
- The sniper (hitscan, 138).
- Grenades, roller flicks and slosher lobs (thrown ink, arcs on purpose).

Side effects:
- A level shot now flies further before it lands, so it drips trail paint for longer: a level AK shot makes about 21
  drips instead of about 14.
- The ballistic solve now changes nothing inside Range, because the round has no drop there.
- Every sky shot ends before 138 studs, so the sniper keeps the longest reach.

`trajectory_old_vs_new.png` shows the side view.

## Specs (ServerStorage.Tests.Weapons)

- `WeaponRange.spec` was rewritten around the new rules:
  - straight across Range;
  - under 1.5 studs of drop 16 studs past it;
  - level shots still land on the floor, at a gentle angle under 12.5°, past the old reach;
  - sky shots end before the sniper's beam;
  - the guns keep their order: shotgun < pistol < AK < burst rifle < sniper. The straight rifles now out-reach the
    slow RPG, so that ordering was dropped.
  - The Chat 42 solve, falloff and bot checks were kept.
- `WeaponConfig.spec` pins the new AK numbers (0.4 / 100 / 0.5 / 0.8, and StraightTime × Speed = Range).
- `ShooterClient.spec`: a crosshair point 40 studs out now leaves dead level. The old assertion was "aimed slightly
  upward".

Results:
- Targeted runs: WeaponRange 7/0, WeaponConfig 5/0, ProjectileSim 9/0, Ballistics 7/0, ShooterClient 9/0.
- Full suite: 5000 passed, 2 failed, 92 skipped.
  - One failure was the ShooterClient assertion above, fixed and re-run: 9/0.
  - The other is the pre-existing `Maps/TidewaterPlaza` "TestingMap validates" failure (map geometry). It is not
    related to this change.

## Live check

Playtest RangeProbe (`DevBridge RunTests "Weapons/Playtest/RangeProbe"`) passed with real ProjectileService shots on
the server:

| Gun | Result |
|---|---|
| AK | lands at 109.2 |
| Pistol | lands at 100 |
| Burst Rifle | lands at 128.3 |
| Shotgun | pellets expire at 52.3 |
| RPG | 100.4 |
| Sniper | beam 138 |

Each matched its integrator shape.

The visual in-match check didn't happen: the playtest was stopped from Studio, not by me, right after the deploy.

## Rollback

- `backup/` has the exact pre-change sources: WeaponConfig, WeaponRange.spec, WeaponConfig.spec and
  ShooterClient.spec. ProjectileSim.spec is there too, unchanged.
- `build/` has the new ones, with these checksums ((h*31+byte) mod 2^32):

| File | Checksum |
|---|---|
| WeaponConfig | 2979893950 |
| WeaponRange.spec | 1981123487 |
| WeaponConfig.spec | 1094952719 |
| ShooterClient.spec | 919031641 |

- To go back, push the backup sources. Or edit the 5 `Projectile` blocks back to the "was" values in their comments.
- Rojo/InkSync may overwrite Studio-only edits. If a sync reverts these, re-push `build/`.

## Possible follow-ups (not done)

- Faster rounds, closer to RIVALS' instant tracers. Speed was left alone.
- Damage falloff on the AK, Pistol and Burst Rifle, if their longer reach turns out too strong. The `Falloff` block
  exists (the shotgun uses it).
- Cap the trail drips at the old distance, if the extra paint per shot turns out too heavy.
