# Charge beam: no bubble, the beam leaves the barrel (2026-11-05)

The user sent a first-person screenshot of the Ink Sniper charging. It showed a big pink orb at the bottom right of the
screen and the laser running from that orb to the crosshair. Their request: *"Fix these things within the gameplay
1. Remove the ink/gooey bubble when someone charges up the sniper and any other weapon that has it 2. When someone
charges up the sniper make it so that the beam comes from the barrel of the gun."*

Built on the [shot VFX](../shot_vfx/CHANGES.md) system and on the [muzzle shot](../muzzle_vfx/CHANGES.md) barrel
hints, following the roblox-weapon-vfx skill. This is a client visuals change only: the shot still leaves the gameplay
origin, so damage, paint, wall checks and the anti-cheat are unchanged.

## What changed

1. **No bubble on any weapon.** The bubble was ShotVfx's charge orb (`ShotVfx:Orb`, built 2026-10-08 as the sniper's
   "orb" twist). Its only caller was `ProjectileRenderer.stepLasers`, once per laser sight per frame, so it covered
   every gun with a charge laser:
   - your Ink Sniper;
   - other players' and bots' Ink Snipers;
   - the lobby Test Range's charger (`TestFire`, key "ShowroomCharger").

   That call is now gated by the new switch `ShotVfxConfig.Orb.Enabled = false`. No other client script draws an orb:
   `ChargeBeam.spec` scans every client script for it. This reverses the 2026-10-08 orb, at the user's request.
   Rollback: `Enabled = true`, and the orb then sits at the sight's start, which is now the barrel tip.
2. **The charge laser leaves the barrel.**
   - `stepLasers` draws the sight from `ProjectileRenderer.beamStart(laserBarrel(key), origin)` to the same end point
     as before, where the shot will land.
   - `laserBarrel(key)` asks a resolver that `FXController:Start` sets with `ProjectileRenderer:SetLaserBarrels`. It
     is inline because FXController's top level is at Luau's 200-local limit.
   - The resolver turns a laser key into a shooter with `ProjectileRenderer.LaserShooter`: "LocalCharger" is you,
     "Charger:<id>" is another player or a bot, and anything else (the showroom's key) is nil, which keeps the old
     start.
   - The shooter's barrel comes from `CharacterVisualController:GetAttachment(id, "Muzzle")`: the held gun's
     Grip.Muzzle. In first person this is the gun held in the FPS arms.
   - `ShotVfx.barrelTip` then gives the gun's measured tip (`MuzzleShot.Tips`). The arsenal meshes sit yawed 16° in
     their models, and on the sniper Grip.Muzzle is 0.48 studs beside the real tip (measured live below).
3. **The fired shot ribbon leaves the barrel too.** `PlayBeam` now queues the ribbon. The renderer's muzzle flush
   draws it from `beamStart(barrelFor(from), from)`, using the same barrel hints that already put the muzzle shot on
   the barrel. If more than 64 ribbons are queued, the extra ones draw at once from the origin, as before.
4. **Safety.** Both start at the old origin whenever:
   - there is no barrel, or the barrel is gone;
   - the tip is more than `MuzzleShot.MaxGap` (6 studs) from the gameplay origin, for example a parked puppet.

   Switch: `ShotVfxConfig.MuzzleShot.BeamFromBarrel = true`. Set it to false to start from the gameplay muzzle again.

**Why the start is exact every frame.** Every BindToRenderStep callback runs before any RenderStepped connection.
Those callbacks are:
- CameraController (Camera+1) fires Rendered, and CVC places the first-person gun;
- CVC (Camera+1) steps the puppets;
- WeaponController (Camera+2) updates the aim.

ProjectileRenderer's `stepLasers` runs in a RenderStepped connection, so it always reads the gun's position for the
current frame (memory: particle-slots).

## Checksums (`(h*31+byte) mod 2^32`)

| Script | before | after |
|---|---|---|
| Client.Rendering.ProjectileRenderer | 3979306831 (54953 B) | 3171391351 (58526 B) |
| Shared.Config.ShotVfxConfig | 2987612854 (49367 B) | 4040209759 (49935 B) |
| Client.Controllers.FXController | 3094279205 (96106 B) | 4259015231 (97080 B) |
| ServerStorage.Tests.AudioFX["ChargeBeam.spec"] | — (new) | 3959928497 (6565 B), copy in `spec/` |

The edits were made with exact-string `multi_edit`. HTTP to the local bridge (127.0.0.1 / localhost) is refused by the
Studio Assistant's HTTP allowlist, so no whole-file pushes were possible.

`apply_charge_beam.lua` holds the 9 hunks:
- `REVERT = false` re-applies them, for example after an InkSync or Rojo overwrite;
- `REVERT = true` restores the "before" sources;
- `DRY_RUN = true` only reports.

The dry-run revert reproduced all three "before" checksums exactly.

## Tests (Edit mode)

| Filter | Result | Notes |
|---|---|---|
| ChargeBeam (new, 5 tests) | 5 / 0 | |
| AudioFX | 198 / 0 | 1 skipped |
| Weapons | 563 / 0 | 11 skipped |
| Lobby/TestRange | 22 / 0 | |
| SettingsSystems/ParticleCap | 7 / 0 | |
| InputCamera | 214 / 1 | The one failure is the known `KeyBindsRuntime › HudKeycaps`, failing since 2026-11-02 |

The ChargeBeam tests cover:
- the orb switch, plus the single gated call;
- the keys the Charger archetype really uses (FakeClient local laser plus `RenderRemoteShot` for ids 7, -3 and
  123456789);
- a sniper's measured tip as the gun turns;
- the fallbacks;
- the wiring.

The full suite was not run.

## Live playtest (2026-11-05 evening, ≈01:20 UTC 11-06): bot duel on Starter1v1, Ink Sniper via WeaponService:Equip

All distances are in studs.

| Check | Laser or shot start → barrel tip | Orbs | Capture |
|---|---|---|---|
| You, first person, charging | 0.000 over 8 frames (4.3 ahead of the camera, lower right) | 0 | `captures/fp_charge_laser_from_barrel.jpg` |
| You, third person, charging | 0.000 (Grip.Muzzle would have been 0.477 off) | 0 | `captures/3p_charge_laser_from_barrel.jpg` |
| You, fired shot ribbon (third person / first person) | 0.000 / 0.000 | — | |
| Bot given an Ink Sniper, unfrozen | its laser 0.000 over 40 frames; its 4 shot ribbons 0.000 | 0 | |

- While charging, the only visible renderer part was the laser (36 frames sampled). Nothing else draws a charge
  effect: FXController only plays the "ChargerCharge" sound loop.
- No console errors.
- Two `[Security]` "Medium" notes appeared, both scored Clean: InkSniper NotCharging and InkPistol SemiAuto. They came
  from the test script holding the trigger through the duel's round restarts, not from this visual change.
- The playtest was stopped with `start_stop_play`. The test profile's CameraView was left on First, as it was before
  the playtest.

## Not checked

- Phone and gamepad. The code path is the same, with no device-specific code.
- A skinned sniper whose model isn't named InkSniper falls back to its Grip.Muzzle, up to ~0.5 studs off. The muzzle
  shot has the same limit.
- The lobby Test Range was not played live. The bubble is gone there too, through the same switch. Its laser keeps
  its own start: TestFire's origin is `context.GetMuzzle()`, which already returns the Range gun's tip in both views
  (`Showroom.Character:GetMuzzle()` uses `Character.tipOffset` and GunYaw; in first person `Range.ViewGun:GetMuzzle()`
  uses the held gun's Muzzle). That is why its "ShowroomCharger" key needs no barrel lookup.
