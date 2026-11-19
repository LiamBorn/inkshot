# Crosshair redesign: HUD integration (stream C), 2026-10-12

Wires `MatchHud.Screens.CrosshairRig` into the live gameplay HUD in the WIP place. All edits were exact-string
`multi_edit`s in Studio, made after checking that each script's checksum still matched the pulled copy.

Checksums use `h = (h*31 + byte) mod 2^32` over the whole `.Source`.

| Script | Before | After | After-copy |
|---|---|---|---|
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.GameplayScreen` | 1148586155 | 1851347928 | `after_GameplayScreen.lua` |
| `...Controllers.UIController.MatchHud` | 137596384 | 2783965394 | `after_MatchHud.lua` |
| `...Controllers.UIController` | 3107967487 | 3128215087 | `after_UIController.lua` |

The before-copies are in `../pull/` (`GameplayScreen.lua`, `MatchHud.lua`, `UIController.lua`). To see every hunk, run
`diff ../pull/X.lua after_X.lua`. CrosshairRig itself (the coordinator's file, 1669709399 when this was done) and
CrosshairConfig were not touched.

## GameplayScreen (23 edits)

1. **Header:** a paragraph about the rig, the Classic rollback and the fallback.
2. **Require:** `local CrosshairRig = require(script.Parent.CrosshairRig)`, next to HudMotion.
3. **`Options.Move`:** `(() -> { Squid, Swim, Lateral, YawRate }?)?`. It is MatchHud's move state. When it is nil,
   the rig gets no tilt.
4. **Fields:** `_rig: any` (CrosshairRig.Rig; nil on a Classic crosshair), set to `_rig = nil` in the constructor.
5. **Build** (right after the ink-tank looks block):
   - When `Screen.Crosshair` exists and its `CrosshairStyle` attribute is not `"Classic"`, it runs
     `pcall(CrosshairRig.new, crosshair)`.
   - On success it hides `Crosshair.Reticle`.
   - On failure it warns and keeps the classic crosshair.
   - The vertical InkTank is hidden already (`tank.Visible = false` at build).
6. **New local helpers before `_stepTank`:**
   - `rigCall(self, method, ...)`: a pcall'd call into the rig. On an error it warns, drops the rig, destroys its
     frame and shows the reticle again, so the classic crosshair and tank take over from the next frame. **Why:**
     MatchHud stops a screen's Step after 5 errors, so a rig bug would otherwise freeze the whole gameplay HUD.
   - `finite(value)`: returns a number only when the value is a finite number.
7. **`_stepTank`:** right after `self._tankShow = show`, on a rig screen:
   - `rigCall(self, "SetGaugeAlpha", show)`;
   - the vertical tank is forced hidden (written only when it is visible);
   - return. That means no bubbles and no tank transparency writes. The fade logic (TankIdle, refilling) is unchanged.
8. **`_stepCrosshair`:**
   - **Reticle state:** it is now read once per frame, before the reticle block. The read happens when there is a
     reticle **or** a rig, and the old reticle code uses the same `state`.
   - **Rig step:** after the reticle block, one `rigCall(self, "Step", frame.Now, frame.Dt, input)` per frame:
     - `WeaponId = slotWeapon(entry, ActiveSlot or 1)`.
     - Spread, Charge, Zoom and Hostile are read raw from ReticleState. The rig subtracts `minSpread` itself.
     - Squid, Swim, Lateral and YawRate come from `options.Move`, pcall'd.
     - Reloading, Ammo, and `Reduced = UiFx.IsReducedMotion()`.
   - **Squid gate:** squid is forced off with the map open, during an inspect (`_inspecting`), when splatted
     (`entry.Alive == false`), and during Super Jump (`entry.State` is SuperJumpCharge or SuperJumpTravel). This
     follows PLAN.md item 1, "Not during Super Jump flight, while splatted, with the map open, or during a gun
     inspect". Lateral and YawRate still flow, so the side is tracked in kid form too.
   - **Gauge:** after `low` is known, `rigCall(self, "SetGauge", self._inkShown, low)`. The old vertical fill writes
     are kept: HudScreens.spec reads that fill.
9. **`stepAimCrosshair`:** after pose, kick, flash and red are computed,
   `rigCall(self, "SetPose", pose.Scale, pose.Shown, if reduced then 1 else kick, red)`.
10. **Shot, hit and splat hooks:** they forward to the rig whether or not `aim.On`:
    - `OnShot` sends `Shot(now)`;
    - `OnHit` sends `Hit(now, heavy and "head" or "hit")`;
    - `OnSplat` sends `Hit(now, "kill")`.
11. **`Step`:** after `_stepAim`, it calls `rigCall(self, "Render", frame.Now, fading(self._gui))`. This is the same
    `fading` and `_gui` that `_stepAim` uses.
12. **`Reset`:** `rigCall(self, "Reset")`.
13. **`Destroy`:** destroys the rig, pcall'd, after `_aimDestroy`.
14. **Inspection:**
    - New field `Crosshair: { [string]: any }?`, which is `CrosshairRig:Inspect()` (nil on a Classic crosshair).
    - `InkTankShown` is the rig's `Gauge.Shown` on a rig screen, and today's vertical-tank expression otherwise.

**Reticle and tank visibility audit:**
- Nothing in GameplayScreen sets the reticle's `Visible` to true, except `rigCall`'s fallback.
- `tank.Visible = true` is only written by `_stepTank`, which now returns early on a rig screen.
- `SetMapOpen` toggles the whole `Crosshair` box (rig included), plus a root `InkTank` that the live template does not
  have.
- `stepAimCrosshair` only hides the tank.
- `_buildAim`'s `HudFlash` lives under the hidden reticle, so it never shows.

## MatchHud (4 edits)

1. **Header:** a paragraph on `options.Move`.
2. **`Options.Movement: any?`:** the MovementController (GetForm, IsFlying, GetVelocity).
3. **`gameplayOptions.Move = MatchHud.moveOption(self)`.**
4. **New module functions after `grenadeThrown`:**
   - **`MatchHud.turnRate(from, to, dt)`** (pure): `-deg(wrap(to - from)) / dt`. The wrap is to [-pi, pi). Turning
     right is positive, because CameraController's yaw is positive when turning left.
   - **`MatchHud.moveOption(self)`:** returns nil when there is no Movement, Input or Camera. Otherwise it returns a
     closure that gives nil unless `_sourceKind == "Live"`, else `{ Squid, Swim, Lateral, YawRate }`:
     - Squid: `GetForm() == "Squid"` and not `IsFlying()`.
     - Swim: while squid, `clamp(horizontal speed / 30, 0.4, 1)`, else 0.
     - Lateral: `clamp(GetMoveVector().X, -1, 1)`.
     - YawRate: os.clock deltas. A dt under 1e-4 keeps the last value; a gap over 0.5 s, or the first read, restarts
       from 0. It approaches the measured rate at 12/s.
     - Every call is pcall'd and type-checked. The closure state is local to the option.

## UIController (2 edits)

- Added `local MovementController = require(script.Parent.MovementController)`. WeaponController, FXController and
  others already require it, so there is no new require cycle.
- `MatchHud.new({ ..., Movement = MovementController, ... })`.
- `Dependencies` is unchanged.

## Verification (Edit mode)

- **Compile and load:** all three scripts compile (loadstring). FreshRequire loads GameplayScreen, MatchHud and
  UIController.
- **`turnRate`:** a 10° right turn in 0.1 s gives +100°/s. A left turn across ±pi gives −57.3°/s.
- **`moveOption` with fake controllers:**
  - Kid gives rest.
  - Squid at 10 studs/s gives Swim 0.4; at 24 studs/s, 0.8.
  - Admin flying gives Squid false.
  - Preview sources give nil.
  - No controllers gives no option.
  - Throwing controllers give rest.
- **GameplayScreen smoke on a template copy:** HudPolish's world, with a fake Move.
  - The rig is built and the reticle hidden.
  - Idle: the gauge is hidden. After draining 30 to 15 rounds: the tank stays hidden, InkTankShown is true, and the
    rig gauge is Fraction 0.5, Alpha 1, Shown, Style "Rifle".
  - Squid moving right: Tilt 20, Side 1. Moving left: Tilt −20, Side −1.
  - Map open: Squid false, tilt eased to about 0.
  - OnShot, OnHit and OnSplat run without errors. So do Reset and Destroy (the rig frame is removed).
  - Classic attribute: no rig, the reticle shows, `Inspect().Crosshair` is nil.
  - A rig method that throws: the rig is dropped, its frame destroyed and the reticle shown, and the vertical tank
    works again on the next shots.
- **Specs:**
  - `Hud`: 313 passed, 1 failed, 3 skipped. The failure is expected: `Hud/HudPolish` "shows the gun's magazine in the
    gauge while firing ..." at HudPolish.spec:575, `expect(tank.Visible).toBe(true)`. The vertical InkTank stays
    hidden on a rig screen by design. That test also expects `tank.Visible` at 585, 610 and 619, refill bubbles
    under `tank.Fill`, and the tank's faded-in BackgroundTransparency. The spec stream must move those to
    `Inspect().InkTankShown` / `Inspect().Crosshair.Gauge` (Shown, Alpha, Fraction). The `tank.Fill` size checks
    still hold.
  - `UIKit`: first run 116 passed, 1 failed (UiPreload `settle` timing, 25.7 s run with Studio throttled). The rerun
    was 117 passed, 0 failed, 1 skipped. That spec doesn't touch these scripts.

## Notes and live checks still owed (playtest)

- `MatchHud.hudFeedback` still forwards OnShot, OnHit and OnSplat only on a `Redesign = true` screen. The live HUD
  has it. A non-Redesign screen with a rig would get no shot kicks or hit ticks, and no SetPose (`_stepAim` returns
  early).
- `Screens/InkWarning` still lays out LOW INK beside the old vertical tank (x 1.02, y 0.62 of the 200 px box). It
  doesn't overlap the new gauge (bar at about y 0.97, icon at about x 0.74–0.89), but it now sits away from it.
- Live checks:
  - Squid dive and tilt side from real input: Shift plus A or D, then a direction change.
  - YawRate sign while turning the mouse straight-ahead.
  - The gauge on fire, reload and idle fade.
  - Hit and splat ticks.
  - The map open/close snap.
  - The respawn re-land pose.
  - Each class via `WeaponController.DevBridge` Slot or Equip.
  - The touch layout.
