# Gun zoom (aim down the sights), WIP place, 2026-10-07

User request: "Add a system to allow the user to zoom in on a gun for more of an accurate aim. When zooming in it
will make the shooting more accurate." Controls decision (asked): right mouse zooms; the quick grenade moves to
**G** (E no longer throws it; pad B and the touch BOMB button are unchanged).

## What the player gets

| Input | Zoom |
|---|---|
| Keyboard / mouse | hold **right mouse** |
| Gamepad | click the **left stick** (toggle) |
| Touch | the new **ZOOM** button above FIRE (toggle; it rings in the ink colour while zoomed) |

While zoomed, with any gun:
- the camera moves in over the shoulder and the FOV narrows (per gun; the Ink Sniper gets a ~2.8x scope);
- look input slows to match the narrower FOV, so the crosshair keeps its on-screen speed;
- shots get more accurate: the spread cone shrinks to the gun's `SpreadScale` over `InTime` (a quick tap
  never gives a precise shot); the shotgun's pellet pattern also tightens (`PelletScale`);
- the walk slows to the gun's `MoveSpeed`, the body faces the aim and the puppet holds its aim pose;
- the HUD reticle shrinks on its own (it scales with the reported spread).

Squid form, a splat, a weapon switch, the map, menus and locked match phases end a zoom; a toggled zoom
(pad / touch) is cleared then, so it never comes back by itself. Bots never zoom.

Numbers (WeaponConfig `Zoom` blocks; magnification at the default 82 degree FOV setting):

| Gun | FovKick | Boom | Spread x | Pellets x | InTime | Walk |
|---|---|---|---|---|---|---|
| Ink AK | -18 (x1.4) | -7 | 0.4 | | 0.2 s | 15 |
| Ink Pistol | -14 (x1.3) | -6 | 0.5 | | 0.15 s | 17 |
| Ink Burst Rifle | -26 (x1.7) | -8 | 0.35 | | 0.22 s | 14 |
| Ink Shotgun | -10 (x1.2) | -5 | 0.5 | 0.7 | 0.15 s | 17 |
| Ink RPG | -16 (x1.4) | -6 | 0.3 | | 0.25 s | 10 |
| Ink Sniper | -40 (x2.8) | -9 | 1 (no spread) | | 0.25 s | 11 |

## How it works

- **Shared rules** `ReplicatedStorage.Shared.Weapons.Zoom` (new): `Factor(params, since, time)` is the linear
  ramp, plus `SpreadScale`, `PelletScale`, `MoveSpeed`, `CameraEffects`, `Combine`.
- **Server-authoritative accuracy.** The server already re-rolls every shot's spread from shot times and a seed,
  so the zoom is tracked there too: the client sends `RequestWeaponAction` **BeginZoom / EndZoom** (any
  archetype; same remote, Seq stream and rate limit as BeginPrimary). `WeaponService` keeps `record.ZoomSince`
  (latency-bounded like a charge start), gives every shot `ValidatedShot.Zoom` = the ramp at its ClientTime, and
  the Shooter / Blaster behaviours multiply their cones by it. The client predicts the same cone, so tracers and
  predicted ink match the server. A pellet weapon's `ShotFired.Charge` carries its zoom so remote players draw the
  tighter pattern. Refusals: `NoZoom` (weapon without a Zoom block), `NotEquipped` (another weapon's id).
  Resets: slot switch, equip, `ResetCombatant`, every (re)spawn.
- **Input.** `InputConfig` action `Zoom` (Hold: MouseButton2, ButtonL3) with the new `ToggleOn = { Gamepad,
  Touch }`: InputProcessor latches presses from pad buttons / the virtual touch source (keyboard and mouse still
  hold; a hold press takes over a latch; disabling the action, `ReleaseAll` and `Unlatch` clear it).
  InputController gained `ZoomPressed` / `ZoomReleased` and `:Unlatch(action)`.
- **Client weapon.** `WeaponClient:SetZoom(wanted)` (every frame from WeaponController, before the frame's
  actions and shots), `CanZoom`, `IsZoomed`, `GetZoom(time?)`, `GetZoomSpreadScale(time?)`,
  `GetZoomPelletScale(time?)`, `GetZoomParams`. Changes are at least `Framework.Zoom.MinChangeInterval` (0.1 s)
  apart (rate limit), except a forced exit.
- **Camera.** `CameraController:SetLookScale(key, scale?)` and `:GetZoomLookScale(kick)` (CameraConfig.Zoom).
  The zoom's FOV kick / boom ride the weapon's camera effects (the deeper of the zoom and a charge wins).

## Files

Checksums `(h*31 + byte) mod 2^32`, before -> after: code/new/checksums.json (TouchConfig was pushed twice: its
final checksum is 3641811077; Coverage.spec 1565575227 -> 4221525439).

New: `ReplicatedStorage.Shared.Weapons.Zoom`, `ServerStorage.Tests.Weapons["Zoom.spec"]`,
`ServerStorage.Tests.InputCamera["ZoomInput.spec"]`, `ServerStorage.Tests.Weapons.Integration["ZoomLive.spec"]`.

Edited: WeaponConfig, InputConfig, TouchConfig, CameraConfig, Input.Glyphs, Types.Combat, WeaponData,
WeaponClient, Archetypes.Shooter, Archetypes.Blaster, Archetypes.Common.ShooterRules, WeaponService,
WeaponService.WeaponTypes, WeaponService.Archetypes.Shooter / Blaster, InputController (+ InputBindings,
InputProcessor), CameraController, WeaponController, MobileController (+ TouchView), UIController.Catalog
(key-hint fallbacks), SubSpecialController (comments), and the specs CrossPlatform/Glyphs, CrossPlatform/TouchParity,
InputCamera/InputProcessor (E -> G, RMB -> Zoom).

## Re-apply after an InkSync / Rojo overwrite

`code/base/` holds the sources before, `code/new/` after; `code/push.lua` pushes `code/new` (served by
`code/server.py` on http://127.0.0.1:8823) after checking every script is still at its "before" checksum.
New specs need placeholders first (multi_edit `ZoomSpecNew`, `ZoomInputSpecNew`, `ZoomLiveSpecNew`).

## Verified

- **Edit-mode tests:** `Zoom` filter 21 passed / 0 failed / 1 skipped (ZoomLive needs Play). CrossPlatform 80 / 0 / 0
  after two fixes: the ZOOM button's first place (-318, -296) overlapped the HUD's KillFeed zone on landscape
  phones, so it now sits at (-330, -272), level with RELOAD; and Coverage.spec's touch-button count went 6 -> 7.
- **Full suite:** 3306 passed, 0 failed, 89 skipped with Studio drawing (the peer's run just before the push:
  3284 / 0 / 88; +22 new tests, +1 skip = ZoomLive in Edit mode). A first run overlapped a peer's playtest: the
  usual lobby / UiFx tween-timing specs failed then (LobbyDrips, LobbySpawnShine, UiFx, UiFxOoze) and passed in
  the clean run.
- **Playtest (rotation round, Ink AK, real right mouse button):** zoomed = FOV 52.1 -> 37.8 degrees (the AK's -18 kick
  x 0.8), boom 18 -> 11, look scale 0.698 (FOV-matched), reticle spread 2.475 -> 0.99 degrees (x 0.4), walk 15 studs/s,
  aim pose on; releasing RMB went back to 52.2 degrees / look 1.0 / aim pose off. With RMB held, squid form (Shift)
  ended the zoom and kid form resumed it. No console errors; the server took the BeginZoom / EndZoom actions
  (no Weapon.Malformed). ZoomLive was not run in that playtest (a person was playing in it: WASD / Shift / Escape;
  RunTests aborts the rotation round).
- **Live server spec:** a second, short playtest ran `Weapons/Integration/ZoomLive` through the DevBridge: 6 passed,
  0 failed, nothing skipped (zoom clock and ramp, NotEquipped / NoZoom refusals, resets on switch / equip /
  ResetCombatant, a zoomed AK round flying the predicted x0.4 direction and a hip round the wide one, and the Studio
  player's backdated BeginZoom anchored to the measured latency).
- Gotcha seen: the Studio virtual mouse had LMB and RMB stuck down from an earlier session's
  `user_mouse_input mouseButtonDown`; the player fired and zoomed on deploy until `mouseButtonUp` was sent.

## Later edits by other sessions

- 2026-10-08, "UI element tweening" session: WeaponController 380075308 -> 3899333938. stepArsenal gained an idle
  magazine top-up (a part-used magazine reloads after 0.6 s without a shot, Fire released), skipped while the weapon
  is zoomed (`weapon:IsZoomed()`), so a scoped player is never forced into a reload. `code/push.lua` refuses to
  overwrite it (the checksum matches neither the before nor the after). After an InkSync re-apply, merge by hand.
