# 2. View gun + character animation (fp-code-map part 2, 2026-10-20)

Read-only map from the local mirrors (Studio not connected). Every path below is under `reference/`.
"same" = byte-identical (md5) to the 10-13 full mirror `weapons_redesign/code/mirror/`.

## 2.0 Copies used

| Script (place path) | Copy used | Date | md5 (8) | Note |
|---|---|---|---|---|
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController` (CVC) | `lobby_camera/code/new/` (pushed) | 10-18 | 9aa0c045 | 1971 lines; +Unarmed over the 10-14 melee copy |
| `…CharacterVisualController.ViewGun` | `lobby_camera/code/mirror/` | 10-18 | 2f9df59a | same as 10-13 and as `walk_anim/code/new` (10-11): untouched since the 10-11 polish |
| `…CharacterVisualController.Puppet` | `lobby_camera/code/mirror/` | 10-18 | 15094bae | same as 10-13 (1444 lines) |
| `…CVC.AvatarKid` / `AvatarSource` / `AvatarPrewarm` / `Binder` / `PuppetPool` / `SpawnPop` / `TeamOutline` / `InkColors` | `lobby_camera/code/mirror/` | 10-18 | — | all same as 10-13 |
| `ReplicatedStorage.Shared.Characters.PuppetAnimator` | `lobby_camera/code/new/` | 10-18 | a0010a29 | 1332 lines; only +1 line (`kid.Unarmed = nil`) over `lobby_camera/before` = `gameplay_new_live/slide/after` (10-14) |
| `ReplicatedStorage.Shared.Characters.KidPoser` | `lobby_camera/code/new/` | 10-18 | 58d49174 | 527 lines; +Unarmed |
| `ReplicatedStorage.Shared.Characters.AvatarRig` | `weapons_redesign/code/mirror/` | 10-13 | 815784a7 | = `walk_anim/code/new` 10-11; no later copy |
| `ReplicatedStorage.Shared.Characters.InspectMotion` / `Config.InspectConfig` | `weapons_redesign/code/mirror/` | 10-13 | a1a76284 | no later copy |
| `ReplicatedStorage.Shared.Config.CharacterVisualConfig` | `weapons_redesign/code/mirror/` | 10-13 | d1e0aa80 | = walk_anim/code/new 10-11; no later copy |
| `ReplicatedStorage.Shared.Characters.Gait` / `GearRig` / `KidRig` / `RigSolver` / `SquidPoser` | `weapons_redesign/code/mirror/` | 10-13 | — | |
| `ReplicatedStorage.Shared.Config.CameraConfig` (`FirstPerson.Gun`) | `lobby_camera/code/new/` | 10-18 | 6d41d14d | |
| `…Controllers.CameraController` / `.FirstPerson` | `lobby_camera/code/new/` / `lobby_camera/code/mirror/` | 10-18 | — | only the hooks the gun uses (camera itself = part 1) |
| `ReplicatedStorage.Shared.Characters.MeleeMotion` / `Config.MeleeConfig` | `gameplay_new_live/melee/new/` (= `pull/new_*`) | 10-14 | 86d01f3b | |
| `ReplicatedStorage.Shared.Config.SlideConfig`, `FXController` slide hunk | `gameplay_new_live/slide/after/` | 10-14 | — | |
| `ReplicatedStorage.Shared.Characters.EmotePoser`, `Config.EmoteConfig` | `gameplay_new_live/emote/after/` | 10-14 | — | EmoteController newest = `gameplay_hud_new/build/input/pull/Client.EmoteController.lua` 10-16 (not diffed) |
| `…Controllers.WeaponController` (pose/aim calls only) | `settings_inkshot/build/zoom/after/` | 10-15 | — | |
| `ServerScriptService.Server.Services.CharacterService.AimRelay`, `Shared.Weapons.AimCodec`, `WeaponConfig.Framework.Aim` | `weapons_redesign/code/mirror/` | 10-13 | — | WeaponConfig recoil lines identical in `admin_dashboard/build/agents/weapons/pull/` 10-14 |
| `…LobbyController.Showroom.Motion` (Draw/Reload keys) | `lobby_camera/code/mirror/` | 10-18 | — | same as 10-13 |
| `Shared.Config.ShotVfxConfig.MuzzleShot` | `weapons_redesign/code/mirror/` | 10-13 | — | |

Docs read: `walk_anim/CHANGES.md`, `gun_inspect/{CHANGES,A_NOTES}.md` (+PLAN/B/C/D skimmed via CHANGES), `first_person_camera/CHANGES.md`,
`settings_live/CHANGES.md`, `lobby_camera/CHANGES.md`, `muzzle_barrel_check/NOTES.md`, `muzzle_vfx/CHANGES.md`,
`gameplay_new_live/{slide,emote,melee}/CHANGES.md`, `tester_build/audit/DIGEST.md` (CHAR-1..13), `arsenal/CHANGES.md`,
memory notes walk-anim-polish, gun-inspect-plan, settings-live, muzzle-shot, ivory-arsenal-weapons, lobby-camera.

## 2.1 Big picture (facts)

- **No AnimationTracks anywhere.** Characters are 100 % procedural code keyframes / springs. The gameplay character is an
  invisible collider; what everyone sees is a client-side **puppet** per combatant. The avatar clone has every body part
  **Anchored**, its **Motor6Ds disabled**, and `Animator` instances destroyed (AvatarKid `prepareClone` l.134, STRIPPED
  list incl. "Animator"). Each frame: PuppetAnimator (pure state) → KidPoser (bone channels P/Y/R/TX/TY/TZ on the KidRig
  skeleton) → AvatarRig.solve (retarget onto the R15 joints: `part1 = part0 * C0 * T * C1^-1`, no Motor6D.Transform
  writes) → AvatarRig.reachArm IK → **one `Workspace:BulkMoveTo` for every puppet part** (CVC `onRenderStep` l.1154).
  (src: CVC header l.1-26; AvatarKid l.1-10, 134-170; AvatarRig l.1-28; DIGEST "the place has 0 Animation instances")
- Avatars: the player's own R15 (AvatarService template, height-normalised to 5.3 studs, `AvatarConfig.BodyHeight`), Default
  template while loading, local Mannequin as last resort (CVC `applyTemplate` l.423).
- **Render order (per frame):** CameraController `BindToRenderStep` **Camera+1 (201)** → at its end fires
  `CameraController.Rendered(cframe, dt)` (l.708) → CVC `onCameraRendered` places the **FP view gun** (one BulkMoveTo).
  CVC's own puppet step is also bound at **Camera+1** (`"InkwaveCharacterVisuals"`, l.1671). WeaponController at **Camera+2**
  (l.2094) fires shots and reads `Muzzle`; ProjectileRenderer's muzzle flush runs on RenderStepped (after all binds).
  Avatar cache maintenance on Heartbeat (l.1656). (src: lobby_camera/code/new CameraController l.708/774, CVC l.1626/1656/1671;
  muzzle_vfx/CHANGES.md "Frame order")

## 2.2 `…Controllers.CharacterVisualController` (CVC) — lobby_camera/code/new 10-18

| Function (line) | What it does |
|---|---|
| `displayedState` (392) | local puppet shows MovementController's **predicted** state when both record + predicted are ClientRequestable & alive; server states (death, special, super jump, roll) come from the record |
| `weaponOf` (486) / `applyHeld` (516) | held model = record `Weapon<ActiveSlot>` + `Skin<Slot>` (legacy `WeaponId`), or the local override from `SetHeldWeapon` (WeaponController predicted slot) → `Puppet:SetWeaponModel` |
| `applyInspect` (540) | remote inspect: `elapsed = clamp(3.0 − (InspectEndsAt − ServerTimeNow), 0, 3)` → `PlayAction("Inspect",{Elapsed})` else `"InspectEnd"`; skipped for the local puppet |
| `applyMelee` (561) | remote melee: `elapsed = now − MeleeAt`; plays if `< MeleeMotion.Duration` (0.68 s) |
| `onAttribute` (576) | record attribute fan-out: State, PaintOwnerId/TeamId, Ink/MaxInk, SpecialReady, SpawnProtected, InspectEndsAt, MeleeAt, HELD_ATTRIBUTES (WeaponId, ActiveSlot, Weapon*/Skin*), HP drop → `"Flinch" {Amount}` |
| `onBind` (613) / `onUnbind` (662) | pool Acquire, template, held gun, backpack, inspect catch-up, spawn pop (SpawnPop) |
| `refreshGunPose` (859) / `applyGunPose` (899) | rotates a puppet's gun entries in the frame's bulk list about the gun box centre (`pivotAt` 0..1 toward the grip) — the showroom's draw/inspect/reload path, reused by the live inspect |
| `applyInspectGun` (946) | live puppets: `Kid.InspectGun` × `InspectMotion.withLift` applied with `PivotAt = 1` (turn in the hand) |
| **`onCameraRendered` (969)** | the FP gun (§2.3) |
| `onRenderStep` (1021) | per puppet: StateId, FlightProgress, aim (local = camera LookVector yaw/pitch l.1052-1054; remote = `aims[id]` if `< 1 s` old, `AIM_FRESH_SECONDS`), **`puppet.FirstPersonHidden = FirstPerson.hidesBody(CameraController:GetFirstPersonBlend())` for the local puppet only** (l.1059/1066), `puppet:Step`, inspect gun turn, events → signals; display puppets; outline tracker 10 Hz; one BulkMoveTo |
| `SetAim` (1729) | `aims[id] = {Yaw, Pitch, Time=os.clock()}` (fed by WeaponController.onAimSnapshots) |
| `SetHeldWeapon` (1763) | local predicted slot model (WeaponController l.1333) |
| `CreateDisplayPuppet` (1832) | `DisplayOptions.Unarmed` (10-18): `SetWeaponModel(nil)`, placeholder hidden, `Kid.Unarmed = true` |
| DevCommand (1289, Studio) | Stats, List, Describe, PlayAction, Inspect, SetAim, Profile, Freeze/FreezeOn/Unfreeze, LiveHidden… |

Stats on `Workspace.CharacterVisuals` attributes: Active, Pooled, Built, Parts (bulk count), UpdateMs (avg per frame, 1 s).

## 2.3 `…CharacterVisualController.ViewGun` — the FP gun (lobby_camera/code/mirror 10-18 = 10-11 polish)

**How it is built:** it is **the local puppet's OWN held gun model** (the clone `Puppet:SetWeaponModel` made from
`ReplicatedStorage.WeaponModels.<id>`, skin applied), **moved into camera space** — not a second clone. In FP
`Puppet._eyeHidden` stops `placeKid` from writing the gun parts (Puppet l.1185); CVC `onCameraRendered` computes the Grip
CFrame with pure `ViewGun.step` and writes every gun part with `Puppet:PlaceViewGun(grip)` (Puppet l.859: `grip * offset[i]`)
in **one `BulkMoveTo(…, FireCFrameChanged)`** (CVC l.1017). So skins, slot swaps, the grenade come for free and
`Grip.Muzzle` (= `GetAttachment("Muzzle")`) is on the visible gun. **No arms or hands in FP** (the whole kid avatar is
hidden; only gun parts are placed). Runs inside **CameraController.Rendered (Camera+1)**, before WeaponController (Camera+2).

Skip / reset conditions (CVC l.974): no local entry, no held model (`GetGunLength` nil), `SetLiveHidden`, Freeze,
`not puppet.FirstPersonHidden`, `puppet.Culled` → `ViewGun.reset` (Rotation nil, all springs/blends 0).

Inputs CVC passes (l.991-1009): Camera = rendered cframe; Speed/Velocity = **gameplay root `AssemblyLinearVelocity`**;
Grounded = `Kid.Grounded > 0.5` (animator, damped 20/s); **Zoomed = `CameraController:GetLookScale("Zoom") ~= nil`**
(WeaponController sets it while zoomed, l.798); **Reloading = record `ReloadEndsAt > ServerTimeNow`** (server attribute);
Length = `GetGunLength` (= `max(0.3, −Muzzle.Z)`, else 1.5; AK 2.08); Clearance = one `Workspace:Raycast` from the camera
along LookVector of `ViewGun.reach(len) = max(1.75, 2.9) + len + 0.25` (AK ≈ 5.2 studs) excluding character + puppet;
Inspect = `Kid.InspectView` (inspect AND melee); Stride = `CameraController:GetFirstPersonStride()` phase;
Aiming = `Kid.AimBlend`; Center = `Puppet:GetGunCenter()` (visible-part box centre in Grip frame).

`ViewGun.step` (l.142) layers and numbers (`CameraConfig.FirstPerson.Gun`, lobby_camera/code/new CameraConfig l.344-395):

| Layer (ViewGun lines) | Numbers |
|---|---|
| Base placement (231, 250) | `grip = CFrame.new(cam.Pos + camRot * offset) * lagged * hip * reloadTilt * motion`; **Offset (1.05, −1.15, −1.75)** studs camera space; **ZoomOffset (0, −1.25, −2.9)** |
| Hip angles (245) | **HipAngles (2, 6, 7)°** = muzzle up, yaw toward crosshair, cant in; × (1 − zoom) |
| ADS / zoom (161-164) | `Zoom` damp **ZoomRate 14**/s, smoothstepped; hipK = 1 − zoom |
| Look sway / lag (147-159, 220-222) | rotation lerps to the view at **SwayRate 16**/s (`1−e^(−16dt)`), never > **SwayMax 6°** behind; **LookShift 0.45** studs/rad slide toward the lag side (hip only) |
| Stride bob (166-190) | on the camera head-bob clock (FirstPerson **BobFrequency 0.125 steps/stud** → 3 steps/s at 24), trailing **BobLag 30°**; U path: side `sin ψ`, low `cos²ψ − 0.5`; **BobAmount (0.075 side, 0.05 depth)** studs, **BobAngles (1.5 dip, 1.5 yaw, 2.5 roll)°**; full at **BobSpeed 24** studs/s; fades **BobRate 8**/s; **BobZoom 0.15** kept in ADS |
| Run carry (192-197) | from **Run.From 0.55** × 24 = 13.2 studs/s (smoothstep to 24), grounded only; × (1 − Aiming) × (not Zoomed); in **RateIn 5**/s, out **RateOut 12**/s; **Offset (0.05, −0.06, 0.03)**, **Angles (−5, 4, 5)°** |
| Inertia spring (199-218) | under-damped `Spring.stepDamped` **ω 11 rad/s, ζ 0.5** on position + tilt; target = −localVel × **Scale (0.0035, 0.0028, 0.0025)** clamped **Max (0.1, 0.13, 0.08)** studs (saturates at 28.6 / 46 / 32 studs/s); strafe roll **4°**; rise pitch **0.1°/(stud/s)** max **5°**; landing kick if fall > **LandFrom 20** studs/s: SwayV.Y −= min((fall−20)×**0.025**, **1.2**), TiltV.X −= kick×**0.35**; **Zoom 0.35** kept in ADS |
| Breathing (224-229) | standing still (×(1−Bob)×(1−0.8 zoom)): figure-eight **0.22 Hz**, **Amount (0.008, 0.006)** studs, **Roll 0.4°** |
| Reload pose (162, 242-243) | **ReloadDrop 0.5** studs, **ReloadTilt 30°** muzzle up, **ReloadRoll 12°**, **ReloadRate 9**/s — one static pose, driven by the SERVER `ReloadEndsAt` |
| Wall pull (232-236, 242) | need = −offset.Z + len + **WallGap 0.25**; pull = clamp(need − clearance, 0, **PullMax 1.4**), **PullRate 20**/s, along +Z |
| Inspect (V) / melee (251-257) | applied LAST: `grip *= CFrame(inspect.Pos + center) * inspect.Rot * CFrame(−center)` (turn about the gun's middle) — InspectMotion.ViewKeys / MeleeMotion View (§2.8) |
| Fire recoil / kick | **none in ViewGun.** Only the camera's `AddRecoil` (WeaponController l.1490-1493, when `Definition.Recoil > 0`): AK 0, Pistol 0, BurstRifle 0, **Shotgun 0.014, RPG 0.03, Sniper 0.005 + 0.013×charge** (INKWAVE units). The gun follows the kicked camera (rotation lags at 16/s). |
| Equip / swap motion | **none**: `SetHeldWeapon` → `SetWeaponModel` destroys the old clone and clones the new one the same frame (pop) |
| Sprint pose | **none** (no sprint mechanic); the Run carry above is the "at speed" pose |
| Slide | **nothing FP-specific** in ViewGun; it sees root speed up to 38.4 → speed01 = 1 → full run carry/bob unless firing (inferred from the code path; the camera dips 1 stud via SlideConfig.CameraDip) |
| Charge (sniper) | nothing besides ADS zoom and `Aiming` (AimStart holds `Kid.AimBlend`) |

FP body hiding (`Puppet._step` l.1297-1321, `setKidVisible` l.1026, AvatarKid `SetVisible` l.368): `eyeHidden =
FirstPersonHidden and kidShown and not culled` → kidMode "Hidden" → `avatar:SetVisible(false)` writes
**`LocalTransparencyModifier = 1`** on every avatar BasePart + Decal (faces) (`_hideables`), code tank/placeholder hidden,
**backpack hidden** (`setPackShown(false)`), then `setGunShown(true)` keeps the gun parts at LTM 0. The hidden kid is
**still fully posed and bulk-moved every frame** (KidPoser.solve + placeKid l.1378-1380, incl. reachArm and backpack parts)
so HeadTop/Chest attachments and the Muzzle hint keep following. HideAt = blend ≥ **0.6** (FirstPerson.hidesBody l.225;
blend damped **BlendRate 9**/s ≈ 0.35 s). FP is refused in Squid/Submerged profile, flights and while boom keys
**"Emote"** or **"Lobby"** are set (`ThirdPersonBoomKeys`, CameraConfig l.327); **`FirstPerson.StudioOnly = true`**: outside
Studio the view is always third person (CameraConfig l.319). Eye = feet + **3.45**, +0.35 forward; FOV setting + **38°**
horizontal (82 → 120 ≈ 88.5° vertical).

**Plugs in here:**
- FP per-gun pose sets → `ViewGun.step` + `CameraConfig.FirstPerson.Gun`: add `Gun.Weapons[weaponId] = {Offset, ZoomOffset,
  HipAngles, Run, Bob*, Inertia scale, Reload keys…}` merged over the defaults, and an `Input.WeaponId` (CVC l.991 passes
  `puppet.WeaponModelId`). **low** (pure module, spec `Characters/ViewGun` 11 tests; one file).
- FP fire kick → `ViewGun` State: a new kick spring (back/up/pitch/roll per gun) fed by an `Input.Fire` impulse count, or
  zero-plumbing: pass `Recoil = kid.Recoil` (PuppetAnimator recoil spring, already kicked by every local "Fire" from
  WeaponController l.1484; ω 22, ζ 0.45, impulse 7). Must stay inside `onCameraRendered` (before Camera+2) so the muzzle
  rig stays on the tip. **low**.
- FP reload keyframes → replace the static drop with `Showroom.Motion` Reload keys (`LobbyController.Showroom.Motion`,
  stretched to `Magazine.ReloadTime`) driven by WeaponController's predicted `ReloadChanged(true, endTime)` instead of the
  server `ReloadEndsAt` (one RTT late, inferred). **low-medium** (new CVC input API).
- FP sprint / slide / jump / land poses → `ViewGun.step` new layers keyed on `Input.Sprinting` / `Input.Sliding`
  (MovementController `IsSliding()` / `SlideChanged`, a future sprint flag); jump/land already = Inertia (add per-gun
  scale, a jump-start impulse from `MovementController.Jumped`). **low**.
- FP draw / swap → CVC `SetHeldWeapon` (l.1763): when `entry.Puppet.IsLocal` and FP, start a ViewGun "Draw" timer
  (Showroom.Motion Draw: 0.6 s, from (−60°, 10°, −25°) low right with 0.3 studs drop). A holster-out phase needs the OLD
  clone kept alive (SetWeaponModel destroys it at once). **medium**.
- FP charge pose → new `Input.Charge` 0..1 from WeaponController (current charger weapon) via a new CVC setter. **low**.
- FP arms/hands → new pure module (e.g. `CharacterVisualController.ViewArms`) called in `onCameraRendered` after
  `ViewGun.step`: a dedicated arm model (clone of the local avatar's Right/Left UpperArm, LowerArm, Hand + shirt, or a
  stylised glove set), shoulders anchored in camera space, two-bone IK with the existing `AvatarRig.reachArm` maths to the
  grip (`avatar.GripOffset:Inverse()`) and the support point (`Puppet._gunSupport` / `Kid.Support.Points` / computed),
  parts appended to `viewParts` before the same BulkMoveTo. **medium**: re-using the hidden puppet's own arms is NOT
  viable as is (they are posed at the body's third-person shoulders; the view gun sits ~2 studs ahead of the eye, beyond
  `reachArm`'s OUT_OF_REACH 1.3 arm lengths with 1.77-stud arms → it lets go); Clothing (Shirt) only renders on parts in a
  Humanoid model (inferred); layered clothing; near-plane clipping at FOV 88. Cost ≈ +6 BulkMoved parts + 2 IK solves/frame.
- Hidden local body in FP → `Puppet._step` l.1378: when `eyeHidden`, place only Head + UpperTorso (like the squid branch
  l.1381-1394) instead of the full pose. Saves ~16 avatar + 4 backpack part moves and a KidPoser/AvatarRig solve per frame.
  **low-medium** (HeadTop/Chest/Muzzle consumers; a future FP arms module may want the solved torso).

## 2.4 `…CharacterVisualController.Puppet` (lobby_camera/code/mirror 10-18 = 10-13) — `--!native`

| Function (line) | Fact |
|---|---|
| `supportPoint` (592) | free hand point in Grip frame: Grip `Support` attachment (none of the 7 models has one, DIGEST) → `Kid.Support.Points[id]` (only InkPistol (−0.05, −0.15, −0.3)) → computed `(tip.X − 0.05, tip.Y × 0.1, tip.Z × 0.32)`; none if muzzle < 0.6 ahead (grenade) |
| `SetWeaponModel` (640) | `template:Clone()` + `SkinLook.apply` + all BaseParts Anchored/no collide/query/touch, LTM 1, offsets relative to Grip, `_gunMuzzle = Grip.Muzzle`, `_gunCenter` box centre, `_gunSupport`; old clone `:Destroy()`ed. **No weld**: parts are placed each pose at `grip = world[RightHand] * avatar.GripOffset` (`GripOffset = CFrame(0, −handSize.Y × GearRig.GripDrop 0.3, 0) * Angles(−90°,0,0)`, AvatarKid l.225) |
| `PlaceViewGun` (859), `GetGunLength` (871), `GetGunCenter` (881) | FP gun helpers |
| `placeKid` (1105) | `avatar:Solve(kidPose, KidBase·feet − presence sink)`; **two-handed hold**: carry (`KidPoser.carryWeight`) → right hand reached to `UpperTorso * CarryAnchor * GripOffset⁻¹` (pole RightPole (0.6, −0.8, 0.1)); support (`supportWeight`) → left hand reached to `grip:PointToWorldSpace(support)` (pole (−0.6, −0.8, 0.1)); skipped when `GunOffsetHeld`; gun parts appended unless `_eyeHidden`; backpack behind UpperTorso |
| `_step` (1228) | animator step; LOD: Near **45** (every frame), Mid **110** (every **2** frames; Crowded > 8 puppets → every **3**, distances × **0.6**), Far **220** (every **4**), Cull **800**; off-screen (view cone + 0.15 rad) every **8** frames; QualityScale Low 0.6 / Medium 1 / High 1.5; staggered by `combatantId % 4` |

## 2.5 Third-person animation — `PuppetAnimator` (10-18) + `KidPoser` (10-18)

Procedural: PuppetAnimator integrates damps/springs into `KidPoser.Params`; KidPoser writes bone channels; nothing uses
Motor6D.C0/C1/Transform at runtime (AvatarRig solves CFrames; parts are anchored). Remote locomotion is **derived locally
from the replicated root**: `trackRoot` (PA l.792) feet delta/dt → Velocity (lerp **VelocityLambda 14**), vy (**30**),
fast vy (**90**), yaw from root LookVector, yaw rate (12), teleport > **14** studs; step-pop smoothing `smoothY`
(threshold 0.24, clamp 2.8, ω 24). `Follow.MaxDt 0.1`.

PuppetAnimator key functions: `onStateChanged` 557, `PlayAction` 632, `TriggerJump` 769, `land` 781, `updateAirGround` 836,
`updateKidSprings` 875, `updateKidParams` 895, `Step` 1148. KidPoser: `legsAndBody` 156, `unarmedArms` 264, `weaponArms` 272,
`throwLayer` 350, `specialLayer` 364, `rollLayer` 390, `flinchLayer` 406, `emoteLayer` 421, `headLook` 464, `solve` 476,
`carryWeight` 514, `supportWeight` 518. (Config: CharacterVisualConfig 10-13.)

| Pose / state | Driver | Numbers |
|---|---|---|
| Idle | KidPoser layer 1 | breath **0.45 Hz**: pelvis −0.02 ± 0.012, chest ±0.025 rad, shoulders roll ∓0.12, elbow L 0.25, slight knee bend −0.1 |
| Walk / run | `Gait` (phase advances with DISTANCE) | RunSpeed **24** (PlayerConfig Run.TopSpeed); cycle **3.4 → 7.6 studs** (≈ 3.2 cycles/s = 6.3 footfalls/s at 24); thigh 0.3→0.95, knee 0.55→1.55 (+0.12 stance), arm 0.25→0.8, bob 0.03→0.14 studs, pelvis twist 0.12 (chest −1.4×); run weight full at speed01 **0.35** (MoveWeightSpeed); lean **0.14** rad at run + **0.0016**/(stud/s²) (clamp −0.08..0.15), max **0.3**, bank **0.0065**·yawRate·speed max **0.22**, LeanLambda **10**; footsteps ≥ 2 studs/s at phase 0.25 / 0.75. Above 24 studs/s speed01 clamps, cycle length stays 7.6, cadence keeps rising linearly (formula) |
| Carry (on the move) | weaponArms + Puppet IK | shoulder **0.5**, elbow **1.0**, CarryBob **0.06** rad per step (lag 0.06 cycle); CarrySupport **1**: left arm toward (0.62, yaw −0.62, roll 0.1, elbow 1.05) then IK; **CarryAnchor** Side 0, Height −0.15×torso, Front 0.45 studs, Yaw **48°**, Pitch 5° (gun across the chest) |
| Aim / fire | `PlayAction("Fire")` | AimTimer **AimHold 0.5 s**, AimBlend damp **16**/s; aim shoulder = π/2 + pitch − 0.35 − bodyPitch, elbow 0.35; chest twist 55 % of yaw (±0.6), shoulder yaw ±0.9; pitch clamp −1.2..1.3; **recoil** impulse **7** on a spring ω **22** ζ **0.45** → elbow +0.28·r, shoulder −0.12·r, chest +0.05·r (same for every gun); `"AimStart"/"AimEnd"` hold it (charge, zoom) |
| Jump / air | air detect (vy > **6** within 0.25 s) or local `MovementController.Jumped` → TriggerJump | stretch impulse **2.2** (squash spring ω 15 ζ 0.32), tank kick −0.9; air tuck/fall by AirRise (vy / **30**) |
| Land | settles when vyFast > −4 or 0.25 s | squash impulse **−2.4**, crouch **0.85** × CrouchDrop **0.62** studs (crouch spring ω 11), tank −1.8; full above **12** studs/s (LandFxSpeed) |
| Enemy ink | state KidEnemyInk | sink 0.08, 17 rad/s wobble |
| Throw (grenade G) | ThrowWindup/Throw/ThrowCancel | 0.42 s (release 0.14, follow 0.22), windup timeout 2.5 s |
| Dodge roll | Dodge action / DodgeRoll state | 360° tumble in **0.3 s** about RollPivot 0.42×height |
| Special (Tidal Slam) | SpecialLeap/Slam, SpecialLocked | arms up 2.75; dive; holds 1.2 / 0.9 s |
| Flinch | HP drop (`Amount` only, no `From`) | 1/35 per damage (0.15..1.5) × impulse 5, ω 16 ζ 0.4 |
| Squid (all modes) | code-built SquidRig + SquidPoser | hop length 2.88, height 0.56, undulation 2.2–5 Hz, swim depth 0.82, wall inset 0.62, PoseLambda 26; kid↔squid gesture ≈ 0.1–0.42 s (Gesture block) |
| Slide | `PlayAction("Slide",{Active})` — **local player only** (FXController l.2409) | stride fades out, Crouch **1** (×0.62), Lean **−0.12** rad, Rate **18**/s; ends in air / !CanFire (SlideConfig.Pose) |
| Melee (F) | `"Melee" {Elapsed}`; remote via `MeleeAt` | MeleeMotion 0.68 s (§2.8); arm held by Weight, aim twist, gun turn via `Kid.InspectGun` |
| Inspect (V) | `"Inspect" {Elapsed}` / `"InspectEnd" {Snap}`; remote via `InspectEndsAt` | §2.8 |
| Emotes | `SetEmote` ← Player attrs `Emote`/`EmoteAt` (every client, Heartbeat) | Wave 2.4, Cheer 2.2, Dance 4.8, Point 1.8, Laugh 2.6, Salute 2.2 s; fade in 0.2 / out 0.25; EmotePoser layer (left hand gestures, gun stays in right) ; local emote forces 3rd person (boom key "Emote" +1.5) |
| Victory / Defeat | results | hop 1.8 Hz 0.45 studs / sway 0.2 Hz |
| Unarmed lobby walk | `Kid.Unarmed` (display puppets) | right elbow gets the left's bend: 0.25 idle, lerp(0.25, 1.1, speed01) moving, 0.5 air; carry/support weights 0 |
| Head look | layer 10 | yaw ±0.8, pitch ×0.45 (−0.35..0.4); weight 0.55 → 1 aiming |
| Spawn / death | | pop 0.16 s overshoot 1.6, 6 Hz protection flash; death swell 0.1 s ×1.18 then "Died" burst |
| **Reload** | — | **no third-person reload pose** (DIGEST CHAR-1) |
| **Weapon swap / draw** | — | **none on live puppets** (model pops; CHAR-10). Showroom.Motion has Draw 0.6 s / Reload keys for the display character only |
| **Sprint / vault** | — | do not exist |

`AvatarRig` (10-13): `describe` 173, `solve` 318 (`out[part1] = parent * C0 * T * C1⁻¹`), `armChain` 349, `reachArm` 420
(two-bone, weight-blended goal + bend plane, lets go between 1 and **1.3** arm lengths).

**Plugs in here:**
- Per-gun TP holds → `KidPoser.weaponArms` (l.272) + a per-archetype hold table in `CharacterVisualConfig.Kid`
  (RPG shoulder, sniper cheek, pistol two-hand) and `Grip.Support` attachments on the WeaponModels. **medium** (avatar
  proportions vary; reachArm saves it).
- TP reload → new PuppetAnimator action `"Reload"` (driven like `applyInspect` by record `ReloadEndsAt` for every
  combatant, by WeaponController for the local one), gun turn through the existing `Kid.InspectGun` channel and
  `applyInspectGun`, keys from Showroom.Motion Reload. **low-medium**.
- TP draw/swap → CVC `onAttribute` HELD_ATTRIBUTES branch (l.598) + `SetHeldWeapon` → `"Draw"` action on the same gun
  channel. **low-medium**.
- Sprint pose → `PuppetAnimator.updateKidParams` (l.895) / `KidPoser` gait: today speed > 24 only raises cadence; add a
  sprint lean/arm layer keyed on a replicated flag or on speed01 > 1 (raise `Gait.RunSpeed` usage). **medium**.
- Vault → new timed action like `_meleeT` (PA l.973) + KidPoser layer (legs tuck, hand plant). **medium**.

## 2.6 Replication — how others see you

| Channel | What | Rate / size | Source |
|---|---|---|---|
| Gameplay root CFrame | player characters are normal Roblox characters (`LoadCharacterWithHumanoidDescription`), client-owned physics (inferred); bots `SetNetworkOwner(nil)` | Roblox physics replication (not set in code) | CharacterService l.370-392 |
| Body pose | **each client poses every remote puppet locally** from that root (velocity, yaw, air/land detection, gait) + record `State` | per frame, LOD | PuppetAnimator.trackRoot |
| Upper-body aim | C→S `AimUpdate {Yaw, Pitch}` (unreliable) from `CameraController:GetAimRay()`; S→C `AimSnapshots` packed 6 B/entry (u16 id, i16 yaw, i16 pitch), sent to each player without its own entry | send ≤ **20 Hz** (SendInterval 0.05), MinDelta **0.01 rad**, KeepAlive **0.5 s**, StaleAfter **1.0 s**, ≤120 entries; client uses it < 1 s old, **no interpolation** (set straight into `Kid.AimYaw/AimPitch`) | WeaponController.sendAim l.1527, onAimSnapshots l.1690; AimRelay l.83-157; AimCodec |
| Fire pose | `ShotFired` remote → `PlayAction(shooter, "Fire")` (Charger Begin → `"AimStart"`, Roller → `"Fire","Flick"`) | per shot | WeaponController.onShotFired l.1648-1687 |
| Held gun / skin | record `ActiveSlot`, `Weapon<Slot>`, `Skin<Slot>`, `WeaponId` | on change | CVC HELD_ATTRIBUTES |
| Inspect | record `InspectEndsAt` (server time; start + 3.0) | on change | CVC applyInspect |
| Melee | record `MeleeAt` | on change | CVC applyMelee |
| Emote | **Player** attrs `Emote` / `EmoteAt` | on change | EmoteController |
| Flinch | record `HP` drop | on change | CVC onAttribute |
| Super Jump | `SuperJumpEvent` Launch/Land | per event | CVC onSuperJumpEvent |
| Dodge | `DodgeRoll` state (+ local predicted action) | | |
| **Slide** | **not replicated** — remote players see a 38.4-studs/s run cycle | — | slide CHANGES "Third person only"; CHAR-2 |
| Reload | `ReloadEndsAt` exists but **no TP pose reads it** | | CHAR-1 |

**You in FP, seen by others:** nothing differs. `FirstPersonHidden`, ViewGun placement and its bob/inertia are local only
(CVC sets FirstPersonHidden only for `puppet.IsLocal`). Others see your normal TP puppet, aiming along your FP aim ray
(20 Hz). (fact from code; not checked with 2 clients)

**Plugs in here (replicating new moves):** copy the `MeleeAt` pattern — server writes a record attribute on a granted
request (`SlideAt` in `MovementValidationService.onSlideRequest`; `SprintOn` boolean or a CharacterState-contract
Modifier; `VaultAt` + target), CVC `onAttribute` (l.576) + `onBind` (l.613) call `PlayAction` for remote puppets
(`puppet.IsLocal` keeps the predicted local path). **medium** (CharacterState header forbids parallel state booleans —
use a Modifier/attribute; one-way latency; attribute traffic × combatants). Cost: one attribute message per event per
combatant to every client; pose cost unchanged (pure maths).

## 2.7 Gun models (`ReplicatedStorage.WeaponModels`)

- 7 Models: InkAK, InkBurstRifle, InkShotgun, InkSniper, InkRPG, InkPistol, InkGrenade (DIGEST). PrimaryPart **`Grip`**
  (invisible, at the palm), **−Z = barrel**, +Y = top, **`Grip.Muzzle`** attachment, MeshParts **`Ivory` + `Dark`** = the
  two halves of ONE gun (one atlas, both always rendered); `Scale` attribute = factor applied to the library mesh. Lengths
  AK 2.7, Burst 2.5, Shotgun 2.5, Sniper 3.4, RPG 3.3 studs, grenade 1.7 tall. No `Grip.Support` attachment on any.
  Skins: `Shared/Weapons/SkinLook.apply` (decor parts ride the grip). (src: arsenal/CHANGES.md; CharacterVisualConfig l.362-369;
  LobbyController.WeaponModels header)
- **Guns sit yawed 16° inside their models** (barrel toward the grip's −X): `Grip.Muzzle` is 0.26–0.48 studs beside the real
  tip. Measured tips (Grip space, `ShotVfxConfig.MuzzleShot.Tips`, GunYaw `math.rad(16)`): AK (−0.367, 0.437, −2.048),
  Burst (−0.31, 0.397, −1.8), Shotgun (−0.335, 0.51, −1.892), Sniper (−0.476, 0.463, −2.61), RPG (−0.361, 0.582, −2.302),
  Pistol (−0.256, 0.56, −1.569). `InspectMotion.GunYaw = rad(16)` too.
- Muzzle FX in FP: `FXController.hintBarrel` → `CVC:GetAttachment(id,"Muzzle")` (= the view gun's Grip.Muzzle in FP) →
  `ShotVfx.MuzzleShot` rig on `Grip × Tips[model name]`; verified **0.000 studs** from the tip in FP and TP (muzzle_barrel_check);
  barrels within **5 studs** of the camera draw ×**0.7**; MaxGap 6. Open: globs/drips fall right in front of the FP gun.
  The gameplay shot origin is NOT the barrel: chest **4.2** + right **1.0** + forward **2.0** (WeaponConfig.Framework);
  trails from within **9** studs of the camera start drawing **7** studs out (ShotVfxConfig.Trail NearSpawn/NearStart).

**Plugs in here:** FP muzzle goo → `ShotVfx.MuzzleShot` (skip globs/drips when Near, add an FP "spit" on the view gun);
any new gun model needs its tip measured into `MuzzleShot.Tips` + Tips-aware ADS sight alignment. **low**.

## 2.8 Inspect, melee, slide, emote in detail

- **InspectConfig** (10-13): Duration **3.0 s**; Beats FirstSide 0.40, Flip 1.38, SecondSide 1.68, Return 2.55, Settle 2.92;
  RestartSpacing 0.5; CancelBlend **0.12**; camera push-in Boom −9 / FOV −3 (EaseIn 0.45 / EaseOut 0.4; boom does nothing in FP,
  the −3° FOV still applies); server MinSpacing 0.5.
- **InspectMotion** (10-13): monotone cubic (Fritsch–Carlson) per channel; TP `Keys` (l.128-144) = Weight, AimPitch/Yaw
  (e.g. FirstSide 1.15/0.25), gun pitch/yaw/roll (roll 0→100→114→300→318→355→360°), lift 0.1; `PivotAt = 1` (turn about the
  grip); sniper/RPG lift ×1.6. FP `ViewKeys` (l.163-177): Move (−0.72, 0.34, −0.12) yaw 44 pitch 18 roll −48 → … → SecondSide
  (−1.15, 0.4, −0.16) −44/24/48 → back; middle ≈ 2.6 studs from the eye, stock ≥ 1.5. Measured peak 934°/s, no dead stops.
  PuppetAnimator: start/seek glide `max(CancelBlend, FirstSide)` = 0.4 s, seek tolerance 0.25, late-start 0.05; snapped by
  Fire/Flick/AimStart/Melee, faded by ThrowWindup/Dodge/Special/!CanFire, death snaps (PA l.482-555, 618-697).
- **MeleeMotion** (10-14, `gameplay_new_live/melee/new`): WindUp **0.25**, Strike **0.07** (ease-out cubic), Hold **0.08**,
  Recover **0.28** → **0.68 s**; cooldown 0.9; trigger held up 0.4 s. TP gun keys (32, −18, −22)° lift (0.15, 0.25, 0.4) →
  (−38, 26, 34)° lift (−0.2, 0.15, −0.9); **FP View** Move (0.3, −0.05, 0.45) view (−18, 16, 24)° → Move (−0.5, 0.12, −1.05)
  (38, −24, −48)°. Multiplied into `Kid.InspectGun` / `Kid.InspectView`, so FP = ViewGun Inspect input. Remote via `MeleeAt`.
- **Slide** (10-14): burst ×1.6 (38.4 studs/s) decaying over 0.45 s, cooldown 1.6 s, camera dip 1 stud (in 0.08 / out 0.25);
  pose local only (above). No FP gun reaction.
- **Emote**: plays in TP for the local player (boom key), EmotePoser on every puppet.
- **Squid**: the camera leaves FP (profile ≠ Kid) → blend < 0.6 → puppet shown again; squid form is always seen in TP.

## Unverified
- Anything changed in Studio after the copy dates: CVC / PuppetAnimator / KidPoser / CameraConfig after **10-18**;
  ViewGun / Puppet / AvatarKid confirmed unchanged only up to **10-18**; AvatarRig / InspectMotion / InspectConfig /
  CharacterVisualConfig / Gait / ShotVfxConfig have no copy after **10-13**; Melee/Slide/Emote modules after 10-14
  (EmoteController 10-16 not diffed). The 10-19/20 HUD sessions left no copies of these files.
- Order of the two **Camera+1** binds (CameraController vs CVC) within a frame is not set in code (both priority 201).
- Player-character root replication rate / interpolation (Roblox default; not in the code).
- FP reload pose starting one round trip late (reads server `ReloadEndsAt`) — inferred, not measured.
- FP during a slide reads as the run carry (root speed > 24) — inferred from the code path, not seen.
- The 16° gun yaw in ADS: ViewGun centres the Grip's −Z under the crosshair, so the visible barrel is ~9–10° off the view
  axis (atan of the Tips X/Z) — inferred, not checked on screen.
- Whether LTM-1 hidden avatar parts still cast shadows in FP.
- FP walk bob never seen in a live playtest (walk_anim memory); FP is Studio-only so testers never see it.
- Remote melee / emote / inspect never checked on a second client (DIGEST CHAR-7).
- Shirt texture on a cloned FP arm outside a Humanoid model (inferred Roblox behaviour).

## Risks (for an FP + fast-movement rework)
- **StudioOnly = true**: FP is not in the live game at all; turning it on exposes every untested FP path.
- ViewGun is tuned for 24 studs/s: speed01, bob strength and run carry clamp at 24; the bob *rate* keeps rising
  (0.125 steps/stud → 4.8 steps/s at 38.4); inertia saturates at 28.6 (strafe) / 32 (forward) studs/s; landing kick only
  above 20 studs/s falls. RIVALS speeds need retuning or speed-normalised layers.
- TP cadence: Gait cycle capped at 7.6 studs, so above 24 studs/s the legs just step faster (≈ 5 cycles/s at 38.4) — reads
  frantic; FP head bob (3 steps/s at 24) is already half the TP footfall rate (6.3/s).
- Remote aim steps at 20 Hz with no smoothing; fast flicks / strafes will look steppy on other screens.
- New moves are invisible to others until replicated (slide today = speed-hack look, CHAR-2).
- Weapon swap destroys + clones the model each press (no pooling): GC/instance churn on fast swaps, and no old model to
  animate a holster.
- Hidden local puppet is still fully solved and bulk-moved in FP (~20 parts/frame wasted) — fine today, matters on phones.
- Frame order is load-bearing: anything that moves the FP gun after Camera+2 breaks the verified 0.000-stud muzzle rig and
  trail start; new FP motion must live inside `onCameraRendered`.
- Avatar-dependent IK (2-stud torso, 1.77-stud arms, 5.3-stud height): FP arms built from avatar parts inherit odd sizes
  and accessories; a stylised arm set is safer.
- ADS alignment per gun is unsolved (yawed meshes, Grip.Muzzle off the tip); per-gun ZoomOffset/rotations will need measuring.
- Shared files (CVC, PuppetAnimator, KidPoser, CameraConfig, WeaponController) carry many sessions' hunks: pull live
  sources + checksums before editing (InkSync/Rojo overwrite risk).
