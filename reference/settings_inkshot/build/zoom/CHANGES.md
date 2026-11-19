# settings-zoom: Aiming Sensitivity, Aiming FOV Scale, Toggle Aim (2026-10-15)

Part of the InkShot Settings build (plan `../../PLAN.md`, contract `../CONTRACT.md`, rules `../LIVE_RULES.md`).
Place: WIP (`studio_id 535378d6-3053-426a-8fdb-d7402318a699`), Edit mode only. No playtests were run.

The three new settings (`AimSensitivity`, `AimFovScale`, `ToggleAim`, added to SettingsConfig by the coordinator) now work
in the game. They apply live when the Settings panel changes them. At the defaults the zoom is exactly what it was.

## What each setting does now

| Setting | Effect | Where |
|---|---|---|
| **AimSensitivity** (0.2–3, 1) | Look speed while zoomed = the FOV-matched zoom look scale × this. The device sensitivity (Mouse/Gamepad/Touch) still applies under it. Hip-fire look is unchanged. | `WeaponController.applyPresentation` → `CameraController:SetLookScale("Zoom", …)` |
| **AimFovScale** (0–1, 1) | Each gun's zoom FOV kick × this (0 = no narrowing, 1 = the gun's own kick). The matched look speed uses the **scaled** kick, so the crosshair speed stays matched. | `WeaponClient.GetCameraEffects(zoomFovScale)` → `Zoom.CameraEffects(params, fovScale)` → `SetFovKick("Weapon", …)` |
| **ToggleAim** (false) | true: a right click latches Zoom and the next click releases it, the same latch the pad stick-click and the touch ZOOM button use. Also applies to any key Zoom is bound to (for the rebind session). | `InputProcessor.isLatchSource` with `settings.ToggleAim`; `InputController` passes it and re-applies on `SettingsController.Changed` |

Kept as they were, on purpose:
- **Camera only.** The server's zoom accuracy (`Zoom.Factor`, `SpreadScale`, `PelletScale`, `MoveSpeed`) never reads the
  FOV scale, so shots are just as accurate at any AimFovScale.
- **The zoom's boom is not scaled.** At AimFovScale 0 the camera still moves in over the shoulder (e.g. AK −7 studs). Only
  the FOV narrowing goes.
- **The sniper's charge zoom is separate.** The Ink Sniper (Charger) narrows by its charge (`FovKickFull −14` at full
  charge) through the archetype hook. That isn't scaled: at AimFovScale 0 the −40 scope is gone but a full charge
  still narrows to −14. Same `Zoom.Combine` (the deeper wins) as before.
- **Unlatching.** A clicked-on zoom ends exactly like a pad/touch toggled zoom:
  - `WeaponController.syncZoom` unlatches when the gun can't zoom: squid form, a splat (dead = can't fire), a respawn, or
    a gun without a zoom / the throwable slot.
  - A menu, the held map or a locked phase disables Zoom, which clears the latch.
  - `ReleaseAll` (focus lost) clears it too.
  - Turning ToggleAim on or off ends a toggled zoom.
  - A right button held since before ToggleAim was turned on still ends as a hold, so nothing sticks.

## Rollback switch

Attribute **`AimSettingsEnabled`** on the new module
`StarterPlayer.StarterPlayerScripts.Client.Controllers.WeaponController.AimSettings` (set to `true`). Setting it to
`false` ignores all three settings and restores today's zoom: full kick, matched look speed, mouse holds.
- WeaponController reads the switch every frame.
- InputController re-applies Toggle Aim as soon as the attribute changes (`AimSettings.SwitchChanged`).
- Script: `rollback.lua`. In a playtest, set the attribute on the client copy:
  `Players.LocalPlayer.PlayerScripts.Client.Controllers.WeaponController.AimSettings`.

A code revert means reversing the hunks in `zoom_hunks.diff` with `multi_edit` (one per script). Don't paste the
`before/` sources back: other sessions edit the same files.

## Files changed (checksums `(h*31+byte) mod 2^32`)

| Script | Before | After | Change |
|---|---|---|---|
| `ReplicatedStorage.Shared.Weapons.Zoom` | 273367718 | 1454725908 | + `Zoom.ScaleKick(kick, scale?)` (nil / ≥1 / NaN = kick, ≤0 = 0); `Zoom.CameraEffects(params, fovScale?)` scales the kick only; header lines |
| `ReplicatedStorage.Shared.Weapons.WeaponClient` | 3528615629 | 2627457334 | `GetCameraEffects(self, zoomFovScale?)`: passes it to `Zoom.CameraEffects` (the zoom part only, before `Zoom.Combine` with the archetype's) |
| `…Client.Controllers.WeaponController` | 2752169915 | 1059133028 | `applyPresentation`: `require(script.AimSettings)` + `AimSettings.Current()` every frame; `GetCameraEffects(aimFovScale)`; look = `AimSettings.LookScale(GetZoomLookScale(ScaleKick(kick, aimFovScale)), aimSensitivity)` |
| `…WeaponController.AimSettings` (**new**) | – | 828417118 | pure helpers + the switch: `Attribute`, `IsEnabled(holder?)`, `SwitchChanged(cb)`, `Read(getValue, enabled)`, `Current()`, `ScaleKick`, `LookScale` |
| `…Client.Controllers.InputController` | 3644668238 | 2740202684 | requires `WeaponController.AimSettings`; `INPUT_SETTING_KEYS.ToggleAim`; `applySettings` passes `ToggleAim` (via `AimSettings.Read`, honours the switch); `maid:Add(AimSettings.SwitchChanged(applySettings))`; header |
| `…InputController.InputProcessor` | 2759624128 | 2530906830 | `ProcessorSettings.ToggleAim: boolean?` (nil = off, so old callers / specs are unchanged); `AIM_ACTION = "Zoom"`; `isKeyboardMouseSource`; `isLatchSource(self, …)` latches Zoom's mouse / key sources when ToggleAim; `setSource` keeps a pre-existing hold a hold; `new` default `ToggleAim = false`; `SetSettings` clears Zoom's latch + mouse/key latch sources when ToggleAim changes; header |
| `ServerStorage.Tests.InputCamera.AimSettings.spec` (**new**) | – | 1450326198 | 17 tests (below) |

Copies: `before/`, `after/` (exact bytes, checksums above), `new/` (sources pushed), `zoom_hunks.diff` (all hunks).

**WeaponController register limit.** Its main chunk is at Luau's 200-register limit (measured: one more top-level
`local` compiles, two don't). I added **no** top-level local: the AimSettings require sits inside `applyPresentation`
(a cached require, once per frame). The one spare register is still free. Anyone adding a top-level local there gets
the last one.

## Specs (filtered, Edit mode; baseline taken before the change)

| Filter | Before | After |
|---|---|---|
| InputCamera/AimSettings (new) | – | 17 passed, 0 failed |
| InputCamera/ZoomInput | 8 / 0 | 8 / 0 |
| Weapons/Zoom | 13 / 0 | 13 / 0 |
| Weapons/Integration/ZoomLive | 0 / 0 / 1 skipped | 0 / 0 / 1 skipped (Play-only spec, same as baseline) |
| InputCamera/InputProcessor | 23 / 0 | 23 / 0 |
| InputCamera/Settings | 9 / 0 | 9 / 0 |
| InputCamera/ (whole folder) | – | 154 / 0 |
| CrossPlatform/ | – | 91 / 0 |
| Weapons/Archetypes | – | 54 / 0 / 2 skipped |
| Weapons/InspectGate | – | 22 / 0 |
| Core/Loader | – | 18 / 0 |

AimSettings.spec covers:
- **settings:** the contract ranges / defaults; the switch attribute exists.
- **maths:**
  - defaults = today for every gun's Zoom block (kick, boom, look);
  - the kick is scaled, 0 → 0, the boom is never scaled, out-of-range / NaN scales are handled;
  - look × sensitivity;
  - clamped reads, bad values fall back to the defaults;
  - the switch off → today's values; `IsEnabled` on a holder.
- **client weapon:**
  - AK `GetCameraEffects(nil/1/0.5/0)`, with zoom accuracy (`GetZoomSpreadScale`) unchanged;
  - Ink Sniper at scale 0: the scope kick is gone, the full-charge kick (−14) stays.
- **Toggle Aim:**
  - off / nil = hold (today);
  - on: a click latches and the next releases; a duplicate begin counts once;
  - pad / touch / mouse share one latch;
  - Unlatch, Menu, the map, a locked phase and ReleaseAll end a clicked zoom;
  - switching it mid-zoom ends the zoom, and a pre-existing hold ends as a hold;
  - Fire / Squid still hold.
- **wiring:** source checks that WeaponController / InputController still contain the hunks (catches an InkSync
  overwrite).

## API exposed

Nothing for the coordinator's binder: the panel only has to `SettingsController:Set` the three keys. The zoom reads them
every frame and InputController listens to `Changed`. `AimSettings.Read(getValue, enabled)` and `AimSettings.Current()`
are there if the panel ever wants to show the effective values.

## Live checks owed (playtest, coordinator)

Probes that work in a playtest (Client datamodel):
```lua
local C = game.Players.LocalPlayer.PlayerScripts.Client.Controllers
local cam = C.CameraController.DevBridge
cam:Invoke("SettingsController", "Set", "AimFovScale", 0.5)        -- or AimSensitivity / ToggleAim
cam:Invoke("CameraController", "GetLookScale", "Zoom")              -- nil when not zoomed
cam:Invoke("CameraController", "GetDebugState").Zoom                -- smoothed sum of the negative kicks (AK zoomed: ~18)
cam:Invoke("InputController", "IsDown", "Zoom")
C.WeaponController.DevBridge:Invoke("Zoom", true)                   -- forces the zoom (nil = real input again)
```
1. **Defaults:** RMB zoom on the AK. `GetDebugState().Zoom` settles near 18 and `GetLookScale("Zoom")` equals
   `GetZoomLookScale(-18)`, exactly as before.
2. **AimFovScale** 0.5 → `Zoom` settles near 9; at 0 near 0. At 0 there is no FOV narrowing, but the camera still moves in
   (boom) and accuracy is unchanged. A change made while zoomed applies the next frame. Look scale =
   `GetZoomLookScale(scaled kick)`.
3. **AimSensitivity** 2 → `GetLookScale("Zoom")` doubles while zoomed; hip-fire look is unchanged.
4. **ToggleAim** on, real right clicks (`user_mouse_input` right down/up):
   - the zoom stays after release, and the next click ends it;
   - squid form, a splat / respawn, switching to the grenade slot, opening the Settings panel and holding M each end it;
   - turning ToggleAim off while zoomed ends it;
   - pad L3 / touch are unchanged.
5. **Sniper** at AimFovScale 0: no scope narrowing; a full charge still narrows to −14.
6. **Rollback:** `AimSettingsEnabled = false` on the client copy mid-zoom → today's zoom at once, and RMB holds again.
7. **Both views** (CameraView First / Third): GetZoomLookScale already handles the first-person FOV; just confirm it
   feels matched.

## Notes for the other sessions
- **settings-rebind:** Toggle Aim applies to any `Key.` / `Mouse.` source of the `Zoom` action, so a rebound Aim key
  latches too. If Zoom's ids or source-id prefixes change, `InputProcessor.isKeyboardMouseSource` / `AIM_ACTION` are
  the two places to follow.
- InputController now requires `Controllers.WeaponController.AimSettings`, a pure child module. It never requires
  WeaponController itself, so there is no init cycle.
