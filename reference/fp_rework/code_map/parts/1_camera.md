# Part 1 — Camera (CameraController + children, CameraConfig, settings, zoom, forced 3rd person, speed lines, look input)

Read-only map, 2026-10-20. Studio not connected: every fact is from local mirrors. Paths below are under `reference/`.

## 1.0 Copies used

| Script (place path) | Copy used | Date | Why / check |
|---|---|---|---|
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.CameraController` | `lobby_camera/code/new/…CameraController.lua` (45763 B) | 10-18 12:40 (pushed, CHANGES checksum 1114629606) | newest; `lobby_camera/before` = `admin_dashboard/build/agents/movement/after` (md5 8aad7280, 10-14); the 10-18 diff only adds PassTag exclusion, `AddLook`, `scriptedLook` |
| `…CameraController.FirstPerson` | `lobby_camera/before/` (10306 B) | 10-18 | = 10-13 mirror (same size); no later copy |
| `…CameraController.FollowRig` / `ModeRigs` / `CameraEffects` / `CameraMath` / `CollisionProbe` / `Subject` | `lobby_camera/before/` | 10-18 | unchanged since 10-07 (same sizes in every mirror) |
| `…CameraController.AimSolver` | `admin_dashboard/build/agents/movement/after/Client.CameraController.AimSolver.lua` (15548 B) | 10-14 | NOT the 10-13 mirror (14702 B): the live CameraController calls `AimSolver.deviceStrength(device, enabled, adminAim)` (3 args) = the 10-14 version |
| `…CameraController.AimTargets` | `weapons_redesign/code/mirror/` (4289 B) | 10-13 | newest |
| `…CameraController.AdminSpectate` | `admin_dashboard/build/live/movement/after/` (18895 B) | 10-14 20:45 | newest |
| `ReplicatedStorage.Shared.Config.CameraConfig` | `lobby_camera/code/new/` (20589 B) | 10-18 (pushed, 740440295) | diff vs before: `Collision.PassTag`, `ThirdPersonBoomKeys` += "Lobby" |
| `ReplicatedStorage.Shared.Config.SettingsConfig` | `lobby_camera/code/mirror/` (4321 B) | 10-18 | includes the 13 InkShot fields (10-15) |
| `…Controllers.SettingsController` / `DataService.SettingsSchema` | `settings_inkshot/build/code/mirror/` | 10-15 | |
| `…UIController.Menus.Model.SettingsLayout` | `settings_inkshot/build/code/mirror/` (12597 B) | 10-15 16:09 = **pre-push**; the 10-15 push added rows for the 13 new fields (coordinator/CHANGES.md:41); no post-push copy on disk |
| `…Menus.Model.InkShotLayout` | `teleport_inkshot/build/camera-input/after/InkShotLayout.lua` (13495 B) | 10-16 | only the Map hint differs from `settings_inkshot/build/code/new` |
| `…Menus.Screens.SettingsInkShot` (live binder, `Design = "InkShot"`) | `settings_inkshot/build/code/new/SettingsInkShot.lua` | 10-15 | |
| `…Menus.Screens.SettingsClassic` / `SettingsDesigner` | `settings_inkshot/build/code/mirror/` | 10-15 | rollbacks |
| `ReplicatedStorage.Shared.Weapons.Zoom`, `…WeaponController` (+ `.AimSettings`) | `settings_inkshot/build/zoom/after/` | 10-15 | |
| `ReplicatedStorage.Shared.Config.WeaponConfig`, `Shared.Weapons.ShotMath`, `InspectConfig`, `FXConfig`, `PlayerConfig` | `weapons_redesign/code/mirror/` | 10-13 | |
| `…Controllers.InputController` / `.InputProcessor` | `lobby_camera/code/new/` | 10-18 (pushed) | |
| `ReplicatedStorage.Shared.Config.InputConfig` | `lobby_camera/code/mirror/` | 10-18 | |
| `…Controllers.CharacterVisualController` | `lobby_camera/code/new/` | 10-18 (pushed) | |
| `…CharacterVisualController.ViewGun` | `lobby_camera/code/mirror/` | 10-18 | |
| `…Controllers.MovementController` | `lobby_camera/code/mirror/` (md5 e8d05044 = `gameplay_new_live/slide/after`) | 10-18 | |
| `…Controllers.FXController` | `gameplay_new_live/slide/after/FXController.lua` | 10-14 | newest (slide burst) |
| `…FXController.SpeedLines` | `weapons_redesign/code/mirror/` (13262 B) | 10-13 | |
| `…Controllers.MapController` | `gameplay_hud_trythis/build/minimap/code/MapController.lua` | 10-19 | |
| `…Controllers.LobbyController.LobbyWalk` | `lobby_camera/code/new/` | 10-18 | |
| `…Controllers.EmoteController` | `gameplay_hud_new/build/input/pull/Client.EmoteController.lua` | 10-16 | |
| `ReplicatedStorage.Shared.Config.SlideConfig` | `gameplay_new_live/slide/after/SlideConfig.lua` | 10-14 | |

Line numbers below are in the copy named for that file.

---

## 1.1 `CameraController` (src: lobby_camera/code/new/…CameraController.lua, 10-18)

Scriptable third-person rig (INKWAVE cameraRig.js port). Forces `camera.CameraType = Scriptable` every frame (`:636-638`). Owns yaw/pitch (radians; +yaw turns left, +pitch up). Dependencies: InputController, SettingsController.

### Modes (`type Mode`, `:116`; `SetMode` `:852`)
| Mode | Who sets it | Blend into it (`CameraConfig.Blend`, easeInOutCubic) |
|---|---|---|
| `Follow` (default; first person lives INSIDE it as a blend) | DeathCam give-back (`SetMode("Follow", instant)`), LobbyWalk, LobbyView, Showroom (restores previous), Menus `setLobbyCamera(false)` | from Spectate 0.7 s, from Scripted 0.6 s, from Overview 0.45 s; `instant=true` = cut + `fovKick, zoom = 0` |
| `Spectate` (death cam) | `UIController.MatchHud.DeathCam` (`:176`; only takes the camera from Follow) | 0.55 s |
| `Overview` (end-of-match crane / old lobby) | `MatchEndShow` Judge (`:1259`), `UIController.Menus.setLobbyCamera` (`Menus:1077-1090`, when presentation.LobbyCamera) | 1.2 s |
| `Scripted` (someone else writes the camera) | LobbyWalk (walker gone / showroom), LobbyView pedestal, Showroom `Suspend`, MatchEndShow MVP/Lineup | — (CameraController only tracks `camera.CFrame` / `FieldOfView`, `:646-653`) |

There is **no per-frame mode chooser**: `mode` changes only through `SetMode`; `onRenderStep` (`:624`) dispatches: Scripted → track & return (no `Rendered`); Follow → `stepFollow` (`:510`); Spectate → `stepSpectate` (`:551`); else `stepOverview` (`:596`). First vs third person is decided every Follow frame inside `stepFollow` (see 1.2).

### `onRenderStep(frameDt)` order (`:624-709`)
1. `dt = clamp(frameDt, 0, Follow.MaxFrameDt 0.1)`; `frameIndex += 1`.
2. look scale = product of all `SetLookScale` keys, damped (`Zoom.LookSmoothing` 8/s) (`:631-635`).
3. `refreshExclusions` (characters, bots folder, subject model, `CameraPass`-tagged instances; every 0.25 s) (`:261-295`).
4. `resolveSubject` (explicit `SetSubject` root else `LocalPlayer.Character.HumanoidRootPart`; new subject → `onNewSubject` resets yaw to the root's facing, pitch to `Pitch.Initial` −5.73° (first) / `Pitch.Respawn` −6.88°, `followRig:Reset()`, `FirstPerson.reset` — **not** the FP Blend) (`:343-373`).
5. `lookDelta = InputController:ConsumeLookDelta() + scriptedLook` (`:641`).
6. `CameraEffects.stepRecoil`, `stepShake`.
7. Mode step → `(cframe, focusPoint)`.
8. FOV (`:669-674`): `h = SettingsController:GetValue("FieldOfView")`; in Follow `h = FirstPerson.fov(h, firstPerson.Blend)`; `v = CameraMath.horizontalToVerticalFov(h, 16/9) + (fovKick − zoom) * 0.8`.
9. Mode blend (`:675-695`): `From:Lerp(cframe, easeInOutCubic(t/Duration))`, FOV lerped, lens kept `SafetyMargin 0.5` in front of geometry seen from `focusPoint`.
10. Shake: `applyShake(cframe, shake.Time, trauma² × CameraShake setting)` (`:696-697`) — applies in FP too.
11. `fov = clamp(fov, 1, 120)`; write `camera.CFrame`, `camera.Focus = CFrame.new(focusPoint)` (in FP the focus is the 3rd-person pivot, not the eye), `FieldOfView` only if changed > 0.01 (`:700-704`).
12. `updateCrosshair()` (`:607`, Follow only: camera ray `AIM.RayLength 280` → `AimSolver.findCrosshairTarget` → `crosshairTarget`).
13. `CameraController.Rendered:Fire(cframe, dt)` (`:708`).

### `stepFollow` (`:510-547`)
`feet = Subject.feetPosition(root, feetOffsetOverride)`; velocity = `AssemblyLinearVelocity` (anchored → frame difference); `lastGrounded = probeGrounded` (spherecast r = min(0.9, h×0.8), tolerance 0.75; `:376`); `applyLook` (`:456`: aim assist friction/tracking/magnetism, `stepFlight`, wrap yaw, clamp pitch −60.16°..+65.89°); `followRig:Step` (always runs, keeps springs warm); FOV kicks: `fovKick = damp(fovKick, output.AutoKick + widen, 5)`, `zoom = damp(zoom, narrow, 8)` where widen/narrow = sum of positive / −negative `SetFovKick` keys (`:318-328`, `:530-532`). Then first person (`:537-546`):
```lua
local view = FirstPerson.allowedView(SettingsController:GetValue("CameraView"), IS_STUDIO)   -- :537 (spec pins this exact string)
local wanted = FirstPerson.wanted(view, profile, flight.Active, boomModifiers)            -- :538
local first = FirstPerson.stepBlend(firstPerson, dt, wanted)                              -- :539
if first <= 0 then FirstPerson.reset(firstPerson); return output.CFrame, output.Pivot end
local eye = FirstPerson.stepEye(firstPerson, dt, root.Position, feet, velocity, yaw, cast) -- :544
local feel = FirstPerson.stepFeel(firstPerson, dt, velocity, yaw, lastGrounded)           -- :545
return FirstPerson.compose(output.CFrame, eye, yaw, pitch, recoilKick, first, feel), output.Pivot
```

### Public API (line)
`GetCamera` 788 · `GetYawPitch` 792 · `GetAimRay` 796 (from `renderedCFrame`, origin moved by `AimSolver.aimStart`) · `GetAimPoint(maxDist, ignore?)` 801 (magnetism onto a hostile capsule → RaycastResult nil) · `SetSubject` 833 · `SetSubjectFeetOffset` 840 (slide dip) · `GetMode` 847 · `SetMode(mode, instant?)` 852 · `SetSpectateTarget` 898 · `SetFormProfile("Kid"|"Squid"|"Submerged")` 910 · `SetBoomModifier(key, studs?)` 917 · `SetFovKick(key, kick?)` 927 · `SetLookScale(key, scale?)` 938 · `GetZoomLookScale(kick)` 950 (uses FP-widened base in Follow) · `AddRecoil` 962 · `AddShake(amount, pos?)` 967 · `SetFlightMode(active, landing?, duration?)` 976 · `SetAimAssistRange` 998 · `SetAimAssistDevice` 1007 (Studio only) · `SetAimTargetProvider` 1014 · `GetCrosshairTarget` 1023 · `GetLookScale(key)` 1028 · `AddLook(yaw, pitch?)` 1034 (10-18) · `GetFirstPersonBlend()` 1044 (= Blend in Follow, **0 in every other mode**) · `GetFirstPersonStride()` 1050 (`Phase, Bob`) · `GetDebugState` 1054 (has `FirstPerson`, `Eye`, `FieldOfView`, `FovKick`, `Zoom`, `LookScale`, `AimAssist`, `Spectate`). `Rendered: Signal<(CFrame, dt)>` (`:155`). DevBridge (Studio only, `:733`): `Keys.Instances.DevBridge` BindableFunction under the module, `:Invoke(unit, method, ...)` for Camera/Input/SettingsController.

### Render-step order (who runs when) — measured order: BindToRenderStep by priority → all RenderStepped → all PreRender → draw (memory particle-slots, 10-08)
`Enum.RenderPriority`: First 0, Input 100, Camera 200, Character 300, Last 2000.

| Priority | Binding | File:line (copy) | Camera-relevant work |
|---|---|---|---|
| 0 / 2001 | Diagnostics brackets | DiagnosticsController:104/107 (10-13) | timing |
| 100 | `InkwaveInput` | InputController:554 (10-18) | MouseBehavior/MouseIcon, `GetMouseDelta` → processor, pad stick integration |
| 101 | MobileController | MobileController:1082 (10-18 mirror) | touch drags → `AddVirtualLook` |
| 199 | `InkwaveLobbyWalk` (Camera−1) | LobbyWalk Tuning `:87` (10-18) | walker anchors / camera subject before the camera |
| **201** | **`InkwaveCamera`** | CameraController:774 | writes camera; fires `Rendered` → `CharacterVisualController.onCameraRendered` (CVC:969, connected CVC:1626) → `ViewGun.step` + one `BulkMoveTo` of the FP gun |
| 201 | `CharacterVisualController` | CVC:1671 (10-18) | puppets; reads `camera.CFrame` for the local aim (`:1050-1053`) and `GetFirstPersonBlend()` → `Puppet.FirstPersonHidden` (`:1059-1066`) |
| 202 | `InkwaveWeapon` | WeaponController:2094 (10-15) | `GetAimRay` / `GetAimPoint` (this frame's camera) → shots; `applyPresentation` (FOV kick, boom, look scale) |
| 202 | MapController | MapController:1732 (10-19) | Super Jump map crane **overwrites** the camera, blending from CameraController's pose (`stepCamera` :949, writes :1031-1032) |
| 202 | LobbyView / Showroom / MatchEndShow | LobbyView:434/520, Showroom:879 (10-18), MatchEndShow:627 (10-13) | Scripted owners |
| 203 | SubSpecialController | :619 (10-13) | reads aim only (`updateAim`); does not write the camera |
| 210 | `InkwaveAdminSpectate` (Camera+10) | AdminSpectate:448 (10-14) | writes the camera last; no mode change |
| RenderStepped | MatchHud (crosshair rig, reticle), Menus, ProjectileRenderer, TitleController, LobbyScreen.Hud | MatchHud:580, Menus:1619, ProjectileRenderer:1361 (10-13) | HUD reads the crosshair target set at 201 |
| PreRender | FXController → `Particles:Step` | FXController:2494 (10-14) | end-of-frame FX slots |
| Heartbeat | FXController `onHeartbeat` (`updateLocal` → speed lines `SetMotion`, then `SpeedLines:Step`) | FXController:1866/1882 | speed lines (one frame after the camera) |
| PreSimulation | MovementController (CharacterDriver) | MovementController:810 (10-13) | the body moves after the frame is drawn (standard Roblox order, inferred) |

Plugs in here:
- **FP camera feel hook** → `CameraController.stepFollow` (`:537-546`): pass extra state (sliding, sprint, landing speed) into `FirstPerson.stepFeel/stepEye`; risk **low** (pure module, specs drive it).
- **FP gun / per-gun FP animations** → listen to `CameraController.Rendered` (already the ViewGun's frame); risk **low**; keep one `BulkMoveTo` per frame.
- **Anything that must see the final FP pose (FP crosshair offsets, scope overlay)** → read `GetFirstPersonBlend()` + `GetLookScale("Zoom")` on RenderStepped (after 201/202); risk **low**.
- CameraController and CVC share priority 201 (order between them not guaranteed by Roblox docs) — any new FP logic that must run after the camera should hang off `Rendered`, not a new 201 binding; risk **medium** if ignored.

---

## 1.2 `CameraController.FirstPerson` (src: lobby_camera/before/…FirstPerson.lua, 10-18) — pure module

| Function | Line | What / numbers |
|---|---|---|
| `View` | 69 | `{ Third, First }` |
| `new()` | 71 | State `{Blend, Ready, X,VX,Y,VY,Z,VZ, Eye, Roll, LastYaw, Phase, Bob}` |
| `allowedView(view, studio)` | 91 | **the StudioOnly gate**: `if FIRST.StudioOnly == true and studio ~= true then return "Third"` |
| `wanted(view, profile, flight, boomModifiers)` | 99 | true only if view == First **and** profile == "Kid" **and** not flight **and** no key of `ThirdPersonBoomKeys` ({"Emote","Lobby"}) is set |
| `stepBlend(state, dt, wanted)` | 112 | `Blend = damp(Blend, 0/1, BlendRate 9, dt)`, snap within 0.002. Times: 95 % in 0.33 s, snap at 0.69 s; HideAt 0.6 reached 0.10 s after entering, left 0.057 s after leaving (computed) |
| `reset(state)` | 123 | Ready=false, Roll=0, LastYaw=nil, Bob=0 (Blend kept) |
| `fov(h, blend)` | 131 | `wide = min(h + 38, max(125, h))`; `h + (wide−h)·blend` (**linear** in blend; the pose is eased) → setting 65→103°, 82→120° (88.5° v), ≥87→125° (94.4° v) |
| `stepFeel(state, dt, velocity, yaw, grounded)` | 144 | lean: `strafe = −clamp(lateral/24, ±1)·3°`, `turn = clamp(yawRate/5 rad/s, ±1)·5°`, clamp ±8°, damp 7/s. Bob: strength damp → `clamp(speed/24,0,1)` (0 in air) at 7/s; `Phase += speed·dt·0.125·π` (1 dip per 8 studs = 3/s at 24 studs/s); offset = `(s·0.04, −s²·0.08, 0)·Bob`, roll += `s·0.5°·Bob` |
| `stepEye(state, dt, anchor, feet, velocity, yaw, cast)` | 175 | base = `feet + 3.45·Y + forward(yaw)·0.35`; snap if not Ready / > 12 studs / dt≤0; else critically damped springs ω 40 (XZ) / 26 (Y), lead = `1·2/ω − dt/2` × velocity; then a cast anchor→eye keeps the eye 0.6 short of geometry. **No landing dip, no pitch kick** in FP |
| `compose(third, eye, yaw, pitch, recoilKick, blend, feel?)` | 209 | `view = fromOrientation(pitch + recoilKick, yaw, 0)`; first = `CFrame.new(eye + view·feel.Offset) * view * Angles(0,0,feel.Roll)`; `third:Lerp(first, easeInOutCubic(blend))` |
| `hidesBody(blend)` | 225 | `blend >= HideAt 0.6` |

Consumers: CameraController (`:537-546`, `:671`, `:954`), CharacterVisualController (`FirstPerson.hidesBody(CameraController:GetFirstPersonBlend())` CVC:1059; ViewGun gets `GetFirstPersonStride()` CVC:990).

What applies in FP today (from the code paths): recoil (pitch spring), trauma shake (rotation + 0.1-stud translation), all FOV kicks (zoom, inspect −3, FxPunch, take-off 1.2, swim, flight), the slide's feet-offset dip (eye = feet + 3.45, so it drops 1 stud), the pitch limits −60.16°/+65.89°, aim assist. What does NOT apply in FP: boom modifiers (zoom Boom, inspect −9), shoulder slide, FollowRig landing dip / strafe look-ahead / pivot springs.

Plugs in here:
- **Landing dip in FP** → `FirstPerson.stepEye` (`:175`) or a new `FirstPerson.stepDip`: reuse FollowRig's rule (`FollowRig:255-270`: impulse when landing faster than 16 studs/s, 0.045 per stud/s, max 1.8; `Spring.stepDamped` ω 13 ζ 0.82; clamp −1.2..0.48) — needs `wasGrounded`/`airVelocityY` in State + `reset`; risk **low**.
- **Bob / lean tuning for fast movement** → `stepFeel` (`:144`): BobSpeed 24 is the normaliser for both lean and bob (a 38.4 studs/s slide is clamped to the 24 look); add separate sprint/slide gains; risk **low**.
- **Slide drop / tilt** → today only `SetSubjectFeetOffset` (MovementController:673-680, SlideConfig CameraDip 1 / DipIn 0.08 / DipOut 0.25); add roll/pitch via `feel` (extend `Feel` with `Pitch`) and apply in `compose` (`:209`); risk **low**.
- **Sprint FOV kick** → `CameraController:SetFovKick("Sprint", +deg)` from MovementController (positive kicks smooth at 5/s, vertical = kick × 0.8) — or extend `FollowRig.autoFovKick` (`FollowRig:273`, currently swim/flight/take-off only); risk **low**. Note: `AutoKick` is not scaled by CameraShake (tester DIGEST MOVE item).
- **Wider pitch range for FP** → `applyLook` clamp `:507` uses `PITCH.Min/Max` for both views; a per-view clamp would go there; risk **medium** (aim assist / FollowRig tests assume one range).

---

## 1.3 `CameraConfig` (src: lobby_camera/code/new/…CameraConfig.lua, 10-18). Units studs / degrees / s; Omega rad/s; Smoothing/Rate = damp lambda 1/s

### `CameraConfig.FirstPerson` — every value (`:305-396`)
| Key | Value | Note |
|---|---|---|
| EyeHeight | 3.45 | above feet (kid head centre measured 3.33) |
| EyeForward | 0.35 | along flat aim |
| Clearance | 0.6 | eye short of geometry body→eye |
| Omega / VerticalOmega | 40 / 26 | eye springs |
| FeedForward | 1 | |
| SnapDistance | 12 | |
| BlendRate / SnapBlend | 9 / 0.002 | |
| HideAt | 0.6 | local puppet hidden |
| **StudioOnly** | **true** (`:319`) | |
| ThirdPersonBoomKeys | `{ "Emote", "Lobby" }` (`:327`) | history: {"Inspect"} 10-10 → {} 10-10 (FP inspect) → {"Emote"} 10-14 → +"Lobby" 10-18 |
| FovExtra / FovMaxHorizontal | 38 / 125 | |
| LeanStrafe / LeanTurn / LeanTurnRate / LeanMax / LeanRate | 3° / 5° / 5 rad/s / 8° / 7 | |
| BobSpeed / BobFrequency / BobHeight / BobSide / BobRoll / BobRate | 24 / 0.125 steps/stud / 0.08 / 0.04 / 0.5° / 7 | |
| Gun.Offset / ZoomOffset | (1.05, −1.15, −1.75) / (0, −1.25, −2.9) | camera space (X right, Y up, −Z fwd) |
| Gun.HipAngles | (2, 6, 7)° | 0 while aiming |
| Gun.ZoomRate / SwayRate / SwayMax | 14 / 16 / 6° | |
| Gun.BobSpeed / BobAmount / BobAngles / BobLag / BobZoom / BobRate | 24 / (0.075, 0.05) / (1.5, 1.5, 2.5)° / 30° / 0.15 / 8 | |
| Gun.Run | From 0.55, RateIn 5, RateOut 12, Offset (0.05, −0.06, 0.03), Angles (−5, 4, 5)° | |
| Gun.Inertia | Omega 11, Zeta 0.5, Scale (0.0035, 0.0028, 0.0025), Max (0.1, 0.13, 0.08), StrafeRoll 4°, RisePitch 0.1°/(stud/s), MaxPitch 5°, LandFrom 20, Land 0.025, LandMax 1.2, LandPitch 0.35, Zoom 0.35 | |
| Gun.LookShift | 0.45 studs/rad | |
| Gun.Breath | Hz 0.22, Amount (0.008, 0.006), Roll 0.4° | |
| Gun.ReloadDrop / ReloadTilt / ReloadRoll / ReloadRate | 0.5 / 30° / 12° / 9 | |
| Gun.WallGap / PullMax / PullRate | 0.25 / 1.4 / 20 | |

### Third person (`:17-61`)
- **Boom**: Kid 18, Squid 16.4, Submerged 16.4, WantSmoothing 6, ChargeShorten 2.4, SwimExtra 1.4 (24→48 studs/s), FlightExtra 4.8, Min 1.8, InOmega 22 + InOmegaDeep 26 (DeepRange 4), OutOmega 3.6, MaxPastHard 0.
- **Pivot**: KidHeight 7.4, SquidHeight 5.2, SubmergedHeight 4.6, HeightOmega 11, LensLift 0.6.
- **Shoulder**: MaxOffset 2.2 (right), StartBoom 11.2 → FullBoom 4 (smoothstep), WallClearance 1, Smoothing 8.
- **Pitch**: Min −60.160568, Max 65.890146, Initial −5.729578, Respawn −6.875494.
- **Follow**: HorizontalOmega 30 (Flight 20), FeedForward 0.72, StrafeLookAhead 0.045 s / max 1.28 / ω 3.2, SnapDistance 24, VerticalVelocity smoothing 30 / clamp 120, Grounded ω 13 lead 0.5, Flight ω 16 lead 0.85, Falling ω 15 lead 0.8, Hop ω 7.5 lead 0.25, FallBelowTakeoff 1, **landing dip** DipMinSpeed 16, DipImpulsePerSpeed 0.045, DipMaxImpulse 1.8, DipOmega 13, DipZeta 0.82, DipMin −1.2, DipMax 0.48; GroundProbeRadius 0.9, Tolerance 0.75, MaxFrameDt 0.1.
- **Collision**: ProbeRadius 2.48, Padding 1.2, rings 6@0.5 w0.75 + 8@1.0 w0.4 phase 22.35°, FloorNormalY 0.6, SafetyMargin 0.5, ExclusionRefreshInterval 0.25, PassTag "CameraPass", lens-floor probe 0.8/1.2/2.4, clearance 0.96, rise ω 34 / fall ω 7.
- **Fov**: ReferenceAspect 16/9 (Hor+), KickToVertical 0.8, KickSmoothing 5, ZoomSmoothing 8, SwimKick (speed−24)·0.275 max 7, FlightKick 6, TakeoffKick 1.2 (rising > 8 studs/s), ChargeZoom 6/charge, full 14 at ≥0.99, SpectateKick −6 (rate 3; zoom rate 6), OverviewKick −12 (rate 2), Min/MaxVertical 1/120.
- **Zoom**: LookMatch 1, LookSmoothing 8.
- **Recoil**: ImpulseGain 3151.27°/s per unit, MaxVelocity 171.89°/s, Omega 22, kick −0.57°..+2.01°.
- **Shake**: FullRadius 16, FalloffRange 88, InputScale 0.75, FeedRate 14, DecayRate 2.1, NoiseRate 13, Pitch 0.80°, Yaw 0.57°, Roll 0.46°, Translation 0.1, MinIntensity 0.0005, Phase 37.5.
- **Blend**: ToSpectate 0.55, SpectateToFollow 0.7, ScriptedToFollow 0.6, ToOverview 1.2, OtherToFollow 0.45.
- **Spectate** (death cam): Hold 0.7 s (look rate 7), Swing 0.65 s + 0.004/stud ≤ 1.2, LostSwing 0.9, LookHeight 2, FollowBoom 18, FollowPivotHeight 2.6, FollowPitch −15°, FollowYawRate 3.2, PlanarRate 20, HeightRate 9, FollowSnapDistance 40, OrbitRadius 20, Height 10, OrbitRate 9°/s, PositionRate 3, WatchLookRate 4.5, OcclusionPullIn 0.12, MinPlanarOffset 0.4.
- **Overview**: Offset (0, 248, −72), LookOffset (0, 0, 12), Omega 1.9.
- **Flight** (Super Jump): YawRate 3.5 (≥ 4 studs away), PitchRate 4, Pitch −17.19° → −42.97° over progress 0.35→0.85, LandSettleTime 0.45, LandPitchThreshold −11.46°, LandPitch −9.17° (rate 7).
- **Aim**: RayLength 280, StartHeight 5.2, OnTargetReach 136, OnTargetMargin 0.8, MagnetFeetMargin 0.8, MagnetHeadMargin 0.48.
- **AimAssist**: GamepadStrength 1, TouchStrength 0.8; Aimed rules Gamepad {Zoom, Fire, Steer} / Touch {Zoom, Fire}; SteerMinSpeed 3°/s, SteerGrace 0.25; MagnetRate 3, MagnetMaxSpeed 10°/s, MagnetPitchScale 0.5, MagnetDeadZone 0.4, MagnetRampTime 0.2, MagnetAgainst 0, MagnetReferenceDistance 30; DefaultWeaponRange 48, MaxRange 128 = min(128, range·1.15 + 8), CameraRangeExtra 16, MinDistance 2, KidAimHeight 3.8, SquidAimHeight 1.2, Cone atan2(4, d) in 2.5°..10°, ScorePerStud 0.0025, ClosenessScale 1.3, FrictionMin 0.58, TrackingShare 0.42, TrackingPitchScale 0.7.
- Squid camera = `Boom.Squid/Submerged` 16.4 + `Pivot.SquidHeight` 5.2 / `SubmergedHeight` 4.6 + swim extras.
- Lobby walk camera = the match Follow camera on the walker (Kid profile, boom key "Lobby" = 0 studs) — see 1.8.

Plugs in here: all new FP tunables (landing dip, sprint kick, slide tilt, per-view pitch, FP zoom mode) → new keys under `CameraConfig.FirstPerson`; risk **low**; `Immutable.deepFreeze` (no runtime edits; tune via push).

---

## 1.4 Children of CameraController (all pure; world queries via an injected `Cast`)

### `FollowRig` (lobby_camera/before, 10-18)
`profileHeight` 100, `profileBoom` 109, `new` 118, `Reset` 161, `Snap` 165, `stepPivot` 186 (horizontal springs + feed-forward + strafe look-ahead; teleport snap > 24; vertical spring picks Grounded/Flight/Falling/Hop; **landing dip** 255-270), `autoFovKick` 273 (Submerged swim kick / Flight 6 / take-off 1.2), `wantedBoom` 288, `clearLine` 301, `floorLift` 315, `Step` 328 (boom probe fast-in/slow-out, lens = pivot − forward·boom + 0.6 up, floor lift, shoulder slide, final pivot→lens test, `CFrame.new(lens) * fromOrientation(pitch + recoil, yaw, 0)`).
Rest frame (Kid): pivot feet + 7.4, lens 18 back + 0.6 up, pitch −5.73° (live check 10-18: Boom 18, FOV 52.1).
Zoomed shoulder (computed): AK boom 18−7 = 11 → shoulder ≈ 0.01 studs; Sniper / Inspect boom 9 → smoothstep 0.22 → ≈ 0.49 studs right.

### `ModeRigs` (10-18)
`newSpectate` 96, `spectateKind` 120 (Hold < 0.7 s, then Follow with a killer / Orbit), `enter` 127, `stepHold` 157, `stepFollow` 164, `stepOrbit` 193, `stepSpectate` 222, `newOverview` 257, `stepOverview` 262. Always third-person poses.

### `CameraEffects` (10-18)
`newRecoil` 35, `addRecoil` 39 (velocity += amount·55 rad/s, cap 3 rad/s), `stepRecoil` 44 (critically damped ω 22, clamp −0.01..+0.035 rad), `newShake` 49, `shakeFalloff` 54 (full ≤ 16, zero at 104), `addShake` 59 (Pending += amount·0.75, ≤ 1 − trauma), `stepShake` 70 (feed 14/s, decay 2.1/s), `shakeIntensity` 81 (trauma² × setting), `applyShake` 86 (two-sine noise on pitch/yaw/roll + right/up translation). Callers: `AddRecoil(Definition.Recoil)` WeaponController:1490-1492 (AK/Pistol/Burst 0, Roller 0.007, Sniper 0.005 + charge, Shotgun 0.014, RPG 0.03 — WeaponConfig 10-13); `AddShake`: MapController landing 0.35 (:610), SubSpecialController blasts (:447/:489), FXController (`shake()`; heavy hit (dmg−30)/220 ≤ 0.4, Splatted 0.25, RPG 0.75). FOV punches: FXController `punch()` (:402-418) → `SetFovKick("FxPunch", amount × CameraShake)` for 0.09 s: KillPunch +1.4, HitPunch −0.6, GoPunch +1.0 (FXConfig.Shake :693-696).

### `CameraMath` (10-18)
`easeInOutCubic` 23, `horizontalToVerticalFov(h, aspect)` 35 (82 → 52.11), `noise` 41, `forward` 45, `right` 51, `yawPitchFromDirection` 56.

### `CollisionProbe` (10-18)
15-ray layout 38, `probe` 70 (Hard / Soft / Floor), `resolveBoom` 105.

### `Subject` (10-18)
`feetOffset` 18 (Humanoid R15: half + HipHeight; R6: half + 2; custom controller: half root height), `feetPosition(root, override?)` 31.

### `AimSolver` (admin_dashboard/build/agents/movement/after, 10-14)
`aimStart` 81: ray starts at `cam + fwd·max(0, (feet + 5.2 − cam)·fwd)`. In FP (eye ≈ feet + 3.45, 0.35 ahead of the root) this is 0 looking level/down and grows to ~1.75 studs only when looking up past ~11° (computed) — the FP aim ray effectively starts at the eye. `segmentCapsuleDistance` 95, `findCrosshairTarget` 139, `magnetize` 165, `assistRange` 173, `pickAssistTarget` 182 (AimYaw/AimPitch measured from the aim origin, so it works the same in FP), `newMemory` 252, `updateMemory` 258, `deviceStrength` 292 (pad 1 / touch 0.8 / KBM 0 unless admin), `isAimed` 314, `magnetism` 332, `friction` 365, `tracking` 373.

### `AimTargets` (weapons_redesign mirror, 10-13)
`collect` 86: hostile live combatants (players + bots folder) from `ReplicatedStorage.Combatants.<Id>`; Squid height from PlayerConfig.Hurtbox; Hidden = submerged; Protected = `SpawnProtected`.

### `AdminSpectate` (admin_dashboard/build/live/movement/after, 10-14)
Tuning `:33-59`: RenderName "InkwaveAdminSpectate", Priority Camera+10, LookScaleKey "AdminSpectate" (mutes own look via `SetLookScale(…, 0)`), Distance 14 (6..40, wheel 2), Pitch −18° (−75..45), mouse 0.0055 rad/px, touch 0.0075, stick 3.2 rad/s, FocusHeight 1.6. No mode change: CameraController keeps running in Follow underneath.

**How shots are aimed (FP and TP alike):** `WeaponController.getAimSolution` (`:443-460`, 10-15): `chest = feet + 4.2` (squid 1.6), `forward = CameraController:GetAimRay().Direction`, `aimPoint = CameraController:GetAimPoint(280)`, `muzzle = chest + right·1.0 + aim·2.0` (WeaponConfig.Framework :78-87; fallback chest + aim·1.2 when blocked), `Direction = ShotMath.Converge(origin, aimPoint, forward)` (camera direction if the aim point is < 8 studs). So the shot is aimed from the camera ray; it **leaves the gameplay muzzle** (in FP ≈ 0.75 above / 1 right / 1.65 ahead of the eye, computed), while the trail is drawn from the ViewGun's visible `Grip.Muzzle` (settings_live/CHANGES.md; trail near-fade NearSpawn 9 / NearStart 7).

Plugs in here:
- Per-gun FP crosshair / spread visuals read `CameraController:GetCrosshairTarget()` via `WeaponClient` reticle state (`TargetHostile`, WeaponClient:354) — no camera change needed; risk **low**.

---

## 1.5 The StudioOnly gate, CameraView row, settings (FOV / sensitivity)

### Where the gate is checked
1. **Camera**: `FirstPerson.allowedView(view, studio)` (FirstPerson:91-96), called once in `CameraController.stepFollow:537` with `IS_STUDIO = RunService:IsStudio()` (`:188`). Live game: always "Third" whatever the saved `CameraView` (value untouched).
2. **Settings rows**: `SettingsLayout` row `{ Key = "CameraView", Label "Camera view", Hint "Behind your character, or through its eyes (Studio testing only)", ValueLabels {Third="3RD PERSON", First="1ST PERSON"}, StudioOnly = CameraConfig.FirstPerson.StudioOnly == true }` (SettingsLayout:116-123, 10-15 pre-push mirror); `SettingsLayout.isRowShown(row, device, studio)` (`:328-339`) hides StudioOnly rows outside Studio (`studio` = `App.Studio` = `RunService:IsStudio()`, UIController:114).
   - **InkShot screen (live)**: `SettingsInkShot.isShown` (`:322-345`) → `SettingsLayout.findRow(key)` + `isRowShown`. Row = `InkShotLayout` GENERAL › GAMEPLAY `setting("CameraView", "Third Person Camera", …, { OnValue = "Third", OffValue = "First" })` (InkShotLayout:101-103, 10-16), a toggle (ON = third person). Info text: "OFF: first person … Squid form, swimming and Super Jumps always use third person." GENERAL lists 21 rows in Studio (coordinator CHANGES), 20 live.
   - **SettingsDesigner** (Figma 577:146, parked rollback) `:194-196`; **SettingsClassic** (code-built fallback) `:315-317`, `:493-495`. Both use `isRowShown`. Camera group = CameraView, FieldOfView (Format Degrees), InvertY.
3. No keybind, no other code path flips to first person (aim_assist_settings/CHANGES.md:108-110).

### Specs that pin the gate (break when StudioOnly → false)
- `Tests.InputCamera.FirstPerson.spec` :57-64 (`expect(FIRST.StudioOnly).toBe(true)`, allowedView cases) and :67-79 (CameraController source must contain `FirstPerson.allowedView(SettingsController:GetValue("CameraView"), IS_STUDIO)`).
- `Tests.Menus.SettingsVisibility.spec` :136-139 (mirror) / :143-150 (after2 received): StudioOnly true, row hidden outside Studio.
- `Tests.Menus.SettingsInkShot.spec` :153-155 "hides Third Person Camera outside Studio".
- `Tests.Lobby.LobbyCamera.spec` :129 (lobby_hud_new pull 10-19): "Lobby" must be in ThirdPersonBoomKeys.

### SettingsConfig (lobby_camera/code/mirror, 10-18) — camera fields
| Field | Kind | Default | Range |
|---|---|---|---|
| CameraView | enum | "Third" | {"Third","First"} |
| FieldOfView | number | 82 | 65–100 (**horizontal°, Hor+**) |
| MouseSensitivity / GamepadSensitivity / TouchSensitivity | number | 1 | 0.2–3 |
| AimSensitivity (10-15) | number | 1 | 0.2–3 |
| AimFovScale (10-15) | number | 1 | 0–1 |
| ToggleAim (10-15) | boolean | false | |
| InvertY | boolean | false | |
| AimAssist | boolean | true | pad/touch only |
| CameraShake | number | 1 | 0–1 (scales shake, FxPunch, speed lines) |
| ToggleSquid | boolean | false | |
Saved: `SettingsController:Set` → validate/clamp → `Changed` → debounced (1 s) full `RequestSaveSettings` (rate 1/s burst 3) → `DataService.SettingsSchema` (derived from `SettingsConfig.Fields`; out-of-range numbers clamped, unknown enum rejects the request) → profile `Settings` (Version 1, reconciled per field) (SettingsController header, SettingsSchema header, 10-15).

### FOV mapping
- 3rd person: vertical = `2·atan(tan(h/2)/(16/9))` + kicks: 65→39.4°, 82→52.1°, 100→67.7° (computed; 82→52.11 matches live).
- 1st person: `FirstPerson.fov`: h + 38 capped at 125 (unless the setting is wider) → 65→103° (70.5° v), 82→120° (**88.5° v**, live check 88.5), 87..100→125° (94.4° v). Eased linearly with the blend.

Plugs in here:
- **Make FP a real option** → `CameraConfig.FirstPerson.StudioOnly = false` (`:319`): opens the camera gate and the row on all 3 screens at once; update the 4 specs above and the Classic/Designer hint "(Studio testing only)" (SettingsLayout:119). Risk **medium**: Studio test profiles with "First" saved go FP live; FP has never been checked in a published game (ViewGun, puppet hiding, near-trail fade).
- **View toggle key** → new InputConfig action (e.g. `CameraView`, Press, Gameplay) → `InputBindings` → `InputController` signal → handler calls `SettingsController:Set("CameraView", flip)` (persists via the 1 s debounce) or a non-saved CameraController override checked in `stepFollow:537`; add to `InkShotLayout.FALLBACK_BINDS` + KeyBinds rows; keys freed 10-16: 4 / Q (Special moved to X; InputController header) — E/Q are menu tab keys only in Menu; KeyBinds RESERVED (Escape, K, F9-F12, /, \, ], WASD, arrows). Key-pinning specs: CrossPlatform/Coverage, Glyphs, TouchParity, Hud/HudText, InputCamera/InputProcessor, Weapons/InspectGate, Lobby/PreviewInput. Risk **medium** (binding specs + touch/pad parity).

---

## 1.6 ADS zoom (Shared.Weapons.Zoom + WeaponController + AimSettings; src: settings_inkshot/build/zoom/after, 10-15)

- `Zoom` (`Shared.Weapons.Zoom`): `Params` 42, `Factor` 50 (ramp over InTime from the BeginZoom ClientTime; server-authoritative accuracy), `SpreadScale` 64, `PelletScale` 71, `MoveSpeed` 79, `ScaleKick(kick, scale)` 90, `CameraEffects(params, fovScale)` 100 (→ kick × AimFovScale, Boom unscaled), `Combine` 109 (deeper of zoom vs charge).
- `WeaponController.applyPresentation` (`:765-805`): `AimSettings.Current()` every frame (require inside the function: the chunk is at Luau's 200-register limit, 1 spare); `SetFovKick("Weapon", fov)`, `SetBoomModifier("Weapon", boom)`; while zoomed `look = AimSettings.LookScale(GetZoomLookScale(ScaleKick(FovKick, aimFovScale)), AimSensitivity)` → `SetLookScale("Zoom", look)`. Rollback attr `AimSettingsEnabled` on `WeaponController.AimSettings`.
- Look matching: `GetZoomLookScale(kick)` = `lerp(1, tan(zoomed/2)/tan(base/2), LookMatch 1)` on vertical FOVs, base = FP-widened FOV in Follow (`:950-960`).
- Input: hold RMB (or ToggleAim latch), pad L3 toggle, touch ZOOM toggle (InputConfig `Zoom` :307; WeaponConfig.Framework.Zoom MinChangeInterval 0.1, FacingTime 0.15).
- Per-gun `Zoom` blocks (WeaponConfig 10-13) and the resulting FOV (computed at FOV 82; TP base 52.1° v, FP base 88.5° v):

| Gun | FovKick | Boom | SpreadScale | InTime | MoveSpeed | TP v-FOV / mag / look | FP v-FOV / mag / look |
|---|---|---|---|---|---|---|---|
| InkAK | −18 | −7 | 0.4 | 0.2 | 15 | 37.7° / ×1.43 / 0.698 (live 37.8, 0.698) | 74.1° / ×1.29 / 0.775 |
| InkPistol | −14 | −6 | 0.5 | 0.15 | 17 | 40.9 / ×1.31 / 0.763 | 77.3 / ×1.22 / 0.821 |
| InkSniper | −40 (+ charge −6/charge, −14 full) | −9 | 1 | 0.25 | 11 | 20.1 / ×2.76 / 0.363 | 56.5 / ×1.81 / 0.552 |
| InkShotgun | −10 (PelletScale 0.7) | −5 | 0.5 | 0.15 | 17 | 44.1 / ×1.21 / 0.829 | 80.5 / ×1.15 / 0.869 |
| InkBurstRifle | −26 | −8 | 0.35 | 0.22 | 14 | 31.3 / ×1.74 / 0.573 | 67.7 / ×1.45 / 0.689 |
| InkRPG | −16 | −6 | 0.3 | 0.25 | 10 | 39.3 / ×1.37 / 0.731 | 75.7 / ×1.25 / 0.798 |
| SwellRoller / Slosher / Splatling | Retired (Roller has no Zoom block; Splatling has charge FovKickFull −14) | | | | | | |

  The kick is **additive in vertical degrees**, so the same gun zooms much less in FP (sniper ×1.81 vs ×2.76). Boom does nothing in FP. FP ADS moves the ViewGun to `ZoomOffset` (0, −1.25, −2.9), `HipAngles` → 0, bob kept 15 %. There is **no scope overlay** anywhere today.
- Gun inspect (V): `InspectConfig.Camera` Key "Inspect", BoomModifier −9, FovKick −3, EaseIn 0.45 / EaseOut 0.4 (WeaponController :933-955); not a third-person key any more → the inspect plays in FP on the ViewGun.

Plugs in here:
- **Per-gun ADS / scope overlay** → new optional fields in each `WeaponConfig` `Zoom` block (e.g. `Scope = "Sniper"`, `FirstPersonFov`), read in `WeaponController.applyPresentation` (`:765`) next to `zoomParams`; draw the overlay on RenderStepped when `GetFirstPersonBlend() >= HideAt` and `GetLookScale("Zoom") ~= nil`. Risk **medium**: WeaponController's register limit (put code in a child module like AimSettings), `Tests/Weapons/Zoom.spec` requires a Zoom block on every non-retired gun.
- **FP-specific zoom strength** → a multiplicative FOV path in CameraController (e.g. `SetFovScale(key, ratio)` applied before the vertical kick sum at `:673`) or per-view kicks chosen in `applyPresentation`; keep `GetZoomLookScale` matched to whatever is applied. Risk **medium** (look matching, AimFovScale semantics, sniper charge Combine).

---

## 1.7 What forces third person (and where)

| Situation | Mechanism | Check location |
|---|---|---|
| Squid form (dry) | `SetFormProfile("Squid")` | MovementController:565-577 (from predicted state) → `FirstPerson.wanted` profile ≠ "Kid" |
| Swimming / wall swimming | `SetFormProfile("Submerged")` | same |
| Super Jump flight | `SetFlightMode(true, landing, remaining)` at launch, `false` at landing (+ `AddShake(0.35)`) | MapController:645 / :607-610 → `wanted(…, flight.Active)` |
| Emote | `SetBoomModifier("Emote", 1.5)` while playing (key in ThirdPersonBoomKeys) | EmoteController:268; wheel open = `SetLookScale("EmoteWheel", 0)` (:433), no view change |
| Lobby plate walker | `SetBoomModifier("Lobby", 0)` + Kid + `SetMode("Follow", true)` | LobbyWalk:330-334, cleared :970-972 |
| Death cam | `SetMode("Spectate")` → `GetFirstPersonBlend()` returns 0 (Blend value itself kept) | DeathCam:176 / give-back :270; CameraController:1044 |
| Match end (MVP / lineup / judge) | `SetMode("Scripted")` / `"Overview"` | MatchEndShow:1237 / :1259 |
| Old menu lobby | `SetMode("Overview")` | Menus:1077-1090 |
| Showroom (bundle / inspect room), pedestal lobby | `SetMode("Scripted")` | Showroom:328 (restores :344), LobbyView:428 / :563 |
| **Not forced (stay FP if FP is on)** | gun inspect (plays on ViewGun), slide (feet-offset dip only, SlideConfig CameraDip 1), melee (ViewGun via `Kid.InspectView`), jump pads (40-stud launch; no flight mode), Tidal Slam rise (no camera call found), Super Jump **map** (Camera+2 overwrite on top of the FP pose, Follow stays), admin spectate (Camera+10 overwrite, Follow stays) | (inferred from absent calls) |

After a forced-third spell ends, FP comes back by the blend (≈ 0.33 s to 95 %). After a respawn the Blend is not reset, so FP returns at once under the respawn cut (inferred from `onNewSubject` / `FirstPerson.reset`).

Plugs in here:
- **Keep 3rd person in squid / flight / lobby** → already done by `FirstPerson.wanted` (FirstPerson:99-109); new forced cases (jump-pad launch, Tidal Slam, map open) = add a key to `ThirdPersonBoomKeys` and `SetBoomModifier(key, 0)` from the owner, or extend `wanted`'s signature. Risk **low**.
- Map / AdminSpectate overwrite the camera without leaving Follow, so `GetFirstPersonBlend()` stays 1: the local kid stays hidden on the map's crane view and the ViewGun is still placed at the FP eye. A rework should set a key (or Scripted) while those own the camera. Risk **medium**.

---

## 1.8 Lobby walk camera (src: lobby_camera/code/new/…LobbyWalk.lua + CHANGES.md, 10-18)
Match Follow camera on the walker: Boom 18, pivot 7.4, FOV setting (52.1° v), pitch −5.73° (live 10-18). Free mouse (Menu context, `MouseBehavior.Default`); turning = drag on open 3D area → `InputController:AddMouseLook(px)` (180 px = 21.7° at sensitivity 1), touch `AddVirtualLook`, pad right stick; only while `SetMenuLook("LobbyWalk", true)`. No wheel zoom. Walkers unarmed. Rollbacks: `CameraStyle = "Orbit"`, `LobbyGun = true` on LobbyWalk. Old orbit: 15 studs (8-26 wheel), focus 3.6, pitch −14°, FOV 60° v, drag 0.35°/px.

---

## 1.9 Speed lines (`FXController.SpeedLines`; src: weapons_redesign mirror 10-13 + FXController 10-14 + speedlines/CHANGES.md 10-01)
- Screen-space ScreenGui `InkFxSpeedLines` (DisplayOrder 2, below kill flash 3 / HUD 4,6), pooled ImageLabels (`rbxassetid://84185074145202`), 96 lanes (Low 48), ~half lit, MaxLines 160, dashes fly outward, radial mask 0.42→1.0 screen heights (gather at sides/corners), tint = local ink lerped 0.7 to white.
- Trigger: `FXController.updateLocal` → `SetMotion(alive and info.Submerged, speed, color)` — **only while the local squid swims in ink** (floor: horizontal speed; wall swim: full speed). Envelope `clamp((speed − 26)/(47.2 − 26), 0, 1) × 0.55`, rise 5/s, fall 3/s, drawn alpha × Gain 1.5, × CameraShake setting. Bursts: squid form change `Burst()` 0.4 (0.45 s, half strength standing, full at ≥ 24 studs/s); slide start `Burst(SlideConfig.Fx.SpeedLineBurst 0.6)` (FXController:2403-2417). Stepped on Heartbeat (FXController:1882).
- Kid run top speed is 24 studs/s (PlayerConfig:99) < MinSpeed 26 and the gate is `Submerged`, so running never shows lines today.
- API: `SetMotion` 265, `Burst` 284, `SetScale` 295, `SetTier` 299, `Force` 309, `Step` 322, `Reset` 381, `GetState` 390; pure helpers `target` 148, `mask` 156, `layout` 173. Spec `Tests.AudioFX.SpeedLines` (10 tests). DevBridge FX "SpeedLines".

Plugs in here:
- **RIVALS-style speed lines on fast kid movement** → `FXController.updateLocal` (~:1667-1675): widen the `active` condition (kid on ground / air above a speed, slide) and pass a per-form speed; add kid thresholds to `FXConfig.Screen.SpeedLines` (e.g. a `Kid = { MinSpeed, FullSpeed, Peak }` block; today 26/47.2 are swim numbers). Optional FP-only scaling via `CameraController:GetFirstPersonBlend()`. Risk **low** (pure module, own spec; CameraShake already scales it).

---

## 1.10 Look input, mouse lock, sensitivity (src: lobby_camera/code/new InputController / InputProcessor, InputConfig mirror, 10-18)
- `InputController.onRenderStep` (`:490-511`, priority Input 100): Gameplay context and no cursor reason → `MouseBehavior.LockCenter`, icon hidden; else `Default` (skipped while `GuiService.MenuIsOpen`). `GetMouseDelta()` only while locked and the window focused.
- Cursor-free reasons (`SetCursorFree` :621): "HudAlt" = hold `KeyBinds` "FreeCursor" (Left Alt), keyboard/mouse only, needs `InputConfig.GameplayNew`, suppresses Fire (`refreshAltCursor` :285-295); splatted screen; UiScreens menus. `SetCursorIconHidden` (map ring). `SetMenuLook(reason)` :643 (lobby).
- Mouse: `InputConfig.Mouse.DegreesPerPixel 0.120321` × MouseSensitivity (InputProcessor.AddMouseDelta :743-756); deltas already include Roblox's own sensitivity.
- Touch: `Touch.DegreesPerPixel 0.3` × TouchSensitivity (`AddVirtualLook` :775-787; MobileController at Input+1).
- Gamepad (`Update` :789-822): dead zone 0.11 / outer 0.96, curve knee 0.75 → 0.62, exponent 1.6, low-pass 60/s, YawRate 206.26°/s, PitchRate 137.51°/s × GamepadSensitivity, edge boost +55 % yaw after 0.16 s past 0.93 (ramp 0.3 s, cap 0.5, decay ×3).
- InvertY via `lookSign` (:422); look counts only when `lookEnabled` (:427: Look enabled in context, or menu look in Menu). Map context: no look.
- `ConsumeLookDelta` (:824 / InputController:564) → CameraController × aim-assist friction × smoothed look scale (product of keys: "Zoom", "EmoteWheel" 0, "AdminSpectate" 0).
- Same sensitivity in FP and TP: at 88.5° v vs 52.1° v the same mouse turn moves the scene fewer pixels on screen in FP (inferred). No FP-specific sensitivity exists.

Plugs in here:
- **FP sensitivity scale** → `CameraController:SetLookScale("FirstPerson", s)` (same mechanism as zoom) driven from the blend in `stepFollow`; risk **low** (but interacts with `GetZoomLookScale` products).

---

### Unverified
- The pushed 10-15 `SettingsLayout` (rows for the 13 new fields, Format "Number") is not on disk; the 10-15 16:09 mirror is pre-push. The CameraView row text/flag (`:116-123`) is assumed unchanged by that push.
- `AimTargets`, `WeaponConfig`, `FXConfig`, `SpeedLines`, `InspectConfig`, `ShotMath`, `PlayerConfig` are 10-13/10-14 copies; later HUD sessions (10-16..10-20) could have touched them (the trythis gun-card work is HUD-only per memory).
- `FXController` newest copy is 10-14 (slide); later FX edits (if any) not mirrored.
- Order between CameraController and CharacterVisualController, both bound at Camera+1 (201), is not guaranteed; CVC's own `onRenderStep` may read last frame's `camera.CFrame` (the ViewGun is safe: it runs inside `Rendered`).
- Whether `UIController.Menus.setLobbyCamera` ("Overview") still fires with LobbyHUDNew (10-19) is not checked.
- Jump pads and the Tidal Slam rise staying in FP is inferred from the absence of `SetFlightMode` / boom-key calls (MovementController / SubSpecialController 10-13/10-18 copies).
- FP after respawn returning instantly (Blend not reset) is inferred from code, not seen live.
- FP strafe lean was never seen live (first_person_camera/CHANGES.md); FP walk bob unseen live (memory walk-anim-polish).
- Gameplay muzzle-to-eye offsets in FP (≈0.75 up, 1 right, 1.65 fwd) are computed from config, not measured.

### Risks (for an FP + fast-movement rework)
1. **Specs pin Studio-only FP** (FirstPerson.spec :57-79 incl. an exact source-string check of `CameraController:537`, SettingsVisibility, SettingsInkShot, LobbyCamera :129) — editing `stepFollow:537` or the flag breaks them; update in the same push.
2. **Zoom is additive in vertical degrees**: FP ADS is weak (AK ×1.29, sniper ×1.81). A scope needs a multiplicative path; keep `GetZoomLookScale` and AimFovScale matched.
3. **Camera overwriters stay in Follow** (MapController Camera+2, AdminSpectate Camera+10): FP body hiding and the ViewGun persist under their views.
4. **BobSpeed 24 normalises bob and strafe lean**: faster movement (slide 38.4, admin speed, jump pads) saturates; FP has no landing dip; FollowRig's dip/hop springs do not reach the FP eye.
5. **Pitch clamp −60°/+66° is shared**: FP cannot look straight down/up; changing it touches aim assist + FollowRig.
6. **WeaponController and FXController are at Luau's 200-local limit** (zoom CHANGES, slide CHANGES): new FP/ADS/speed-line code must go in child modules or inside existing functions.
7. **Auto FOV kicks (swim 7, flight 6, take-off 1.2 on every jump) are not scaled by CameraShake**; adding sprint/slide kicks increases motion-sickness exposure (tester DIGEST MOVE item); Roblox Reduce Motion is ignored game-wide by design.
8. **Shake translation (0.1 studs) and recoil act on the FP eye directly**, and shake changes the aim ray (aim follows the rendered camera); stronger FP kicks change real aim.
9. **Persisted CameraView**: Studio test profiles left on "First" (settings_live, first_person_camera) will be FP the moment the gate opens; a toggle key writing `SettingsController:Set` hits the 1 s save debounce / 1/s rate limit.
10. **Shots leave the gameplay muzzle (chest-height, 1 stud right)**, not the eye: in FP a wall/edge just right of the eye can block shots the crosshair says are clear (fallback origin chest + 1.2 fwd) (inferred).
