# Recoil interface (first-person polish session, 2026-11-11 / 12; checksums as of 05:16Z, final)

Pushed to the WIP place. Checksum = bytes / `(h*31 + byte) mod 2^32`. Record: `reference/fps_polish/CHANGES.md`
(in progress), sources `reference/fps_polish/code/`, before copies `ServerStorage.FpsPolish_Rollback`.

## New modules

| Module | Bytes / checksum | What |
|---|---|---|
| `ReplicatedStorage.Shared.Config.RecoilConfig` | 6001 / 3225513171 | per-gun numbers, switches |
| `ReplicatedStorage.Shared.Weapons.Recoil` | 6152 / 425915441 | pure helper both views read |
| `ReplicatedStorage.Shared.Config.ViewFeelConfig` | 7369 / 3048197035 | first-person feel numbers + part switches |
| `Controllers.CharacterVisualController.ViewFeel` | 19617 / 604165972 | first-person gun motion (pure) |
| `Controllers.CharacterVisualController.ViewMotion` | 1258 / 3132288944 | the VIEW MOTION factor, cached |
| `Controllers.WeaponController.ShotRecoil` | 2672 / 27293682 | handleShot's glue |

## Edited shared scripts (before -> after)

| Script | Before | After |
|---|---|---|
| `CameraController.CameraEffects` | 4016 / 4103778092 | 6747 / 967700885 |
| `CameraController.FirstPerson` | 15480 / 3274123304 | 20831 / 3102776287 |
| `CameraController` | 54515 / 3231574525 | 56915 / 655968798 |
| `CharacterVisualController.FpsViewModel` | 47052 / 4291344517 | 56173 / 3644962339 |
| `CharacterVisualController` | 88267 / 498639834 | 89865 / 3244831532 |
| `WeaponController` | 106259 / 2154648857 | 107306 / 1469378710 |

Others' hunks on top of two of these (not this build's): `CameraController` is 57672 / 2887009298 (third-person session) and `WeaponController` 108598 / 3706521830 (third-person session, then the weapon-inspect session's `setInspectCamera` hunk at 05:39Z) in the place as read at 05:41Z.

## The API

```lua
local Recoil = require(ReplicatedStorage.Shared.Weapons.Recoil)
Recoil.enabled(): boolean            -- RecoilConfig.Enabled, or the attribute Enabled on the RecoilConfig module
Recoil.strength(): number            -- RecoilConfig.Strength, or the attribute Strength
Recoil.get(weaponId): Profile?       -- nil for a gun without a profile (retired guns, grenades)
Recoil.shot(profile, ctx?): Kick     -- ctx = { Charge?, Zoomed?, Seed?, Motion? }; nil = a plain hip shot, no side kick
Recoil.motionScale(setting): number  -- "Reduced" -> RecoilConfig.Motion.Reduced (0.4), anything else -> 1
Recoil.Config                        -- the RecoilConfig table
```

`Kick` (radians, studs): `Pitch` (camera, up +), `Yaw` (camera, right +), `Omega` (camera spring rad/s), `Fov`
(vertical degrees), `Shake` (trauma), **`Strength` (0..1: how heavy the gun is)**, `Back` (studs toward the
shoulder), `Up`, `Rise` (muzzle up), `Side` (right +), `Roll` (clockwise seen from behind +), `GunOmega`, `GunZeta`.

Strength per gun: AK 0.30, Burst 0.32, Pistol 0.38, Shotgun 0.80, Sniper 0.55 + 0.35 x charge, RPG 1.0 (x the
global Strength x the VIEW MOTION factor, clamped 0..1).

## Who gets the kick

`WeaponController.handleShot` (local rounds only):

1. `local kick = require(script.ShotRecoil).kick(shot.WeaponId, shot.Charge, current:IsZoomed(), shot.Seed)`
   (nil when `Recoil.enabled()` is false or the gun has no profile).
2. `CharacterVisualController:PlayAction(id, "Fire", if kick ~= nil then { Recoil = kick } else nil)`
   -> the puppet's animator gets `data.Recoil` (the third-person body), and CVC calls
   `fpsView:OnShot(data.Recoil)` for the local player.
3. `ShotRecoil.camera(CameraController, kick)` -> `CameraController:AddRecoilKick(kick.Pitch, kick.Yaw,
   kick.Omega, kick.Fov)` (+ `AddShake(kick.Shake)`), then `WeaponController.LocalRecoil:Fire(kick)`.
4. Without a kick: `CameraController:AddRecoil(Definition.Recoil)` exactly as before.

Remote "Fire" actions carry no data: use `Recoil.shot(Recoil.get(weaponId), nil)`.

## The camera

- `CameraEffects.addKick(state, pitch, yaw?, omega?, fov?)`: pitch / yaw = the PEAK one kick reaches from rest.
  `stepRecoil` still returns the pitch kick (clamped by CameraConfig.Recoil Min / MaxKick); `state.Yaw` is the side
  kick (radians, + = right, clamped to RecoilConfig.Camera.MaxYaw); `state.Fov` the punch (vertical degrees).
- `CameraController` main: `rawset(followInput, "RecoilYaw", recoil.Yaw)` right under
  `followInput.RecoilKick = recoilKick` (and `rawset(followInput, "RecoilYaw", 0)` after the table). First person:
  `FirstPerson.compose(output.CFrame, eye, yaw - recoil.Yaw, pitch, recoilKick, first, feel)`. The punch is added to
  the vertical field of view after the kick / zoom terms, in every Follow view.
- The aim: the kick is in the rendered camera, so `GetAimRay` / `GetAimPoint` follow it in both views. It eases
  back by itself; nothing accumulates. `RecoilConfig.Camera.Climb` (default 0) leaves a share in the aim through
  `CameraController:AddLook`.

## The setting

`ViewMotion` ("Full" default / "Reduced") is NOT in SettingsConfig yet. Read it guarded:
`pcall(SettingsController.GetValue, SettingsController, "ViewMotion")`; `Recoil.motionScale(value)` gives the factor.
`Controllers.CharacterVisualController.ViewMotion.scale()` does exactly that with a 0.5 s cache.

## Lines of mine in the shared scripts you plan to touch

- `CameraController` main: the lines above, `FirstPerson.swimKick(...)` in front of the `fovKick = MathUtil.damp(`
  line, `FirstPerson.stepHeight(firstPerson, dt, profile)` in the stepEye call, `AddRecoilKick` after `AddRecoil`,
  four debug fields after `Eye =`. Nothing between the allowedView line and `followRig:Step`.
- `WeaponController`: handleShot only (plus the `LocalRecoil` signal and its header line).
- `CharacterVisualController` main: the `fpsView` options (`IsTriggerDown`), the early-return branch of
  onCameraRendered (`MarkQuickDraw`), the `fpsView:Step({ ... })` inputs, and PlayAction's local "Fire" line
  (`fpsView:OnShot(if data ~= nil then data.Recoil else nil)`).

## Specs that pin lines I changed (I am updating these two pins myself)

- `InputCamera/FpsViewModel.spec`: `"fpsView:OnShot()"` and `"cast, FirstPerson.eyeHeight(profile))"`.
- `InputCamera/FirstPerson.spec`: the head bob case (the bob is x ViewFeelConfig.HeadBob.Scale now).
