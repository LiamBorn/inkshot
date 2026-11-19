## 8. Hooks table — feature → file → function → risk

Line numbers are in the copies named in §0 and in each section. Risk: **low** = pure module / one call site with specs;
**medium** = touches shared state, specs pin it, or needs measuring; **high** = server validation, input space or many files.
"P" = place path prefix `StarterPlayer.StarterPlayerScripts.Client` (client) / `ServerScriptService.Server` (server) /
`ReplicatedStorage.Shared` (shared).

### 8a. Camera and the 1st / 3rd person switch
| Feature | File (place) | Function / line | Risk | Why |
|---|---|---|---|---|
| FP as a real player option | Shared `Config.CameraConfig` | `FirstPerson.StudioOnly` :319 (→ `FirstPerson.allowedView` :91; `SettingsLayout` row `StudioOnly`) | **medium** | one flag opens camera + Settings row on all 3 screens; 4 specs pin it (FirstPerson.spec :57-79 incl. exact source string at CameraController:537, SettingsVisibility, SettingsInkShot :153, LobbyCamera :129); test profiles saved on "First" go FP at once; reverses the user's 10-11 pick → state it, keep the flag as rollback |
| View toggle (key / pad / touch) | Shared `Config.InputConfig` + Client `Controllers.InputController` | new action in `ACTIONS` + 4 `CONTEXTS` (:372-446), Signal + `onAction` :207; handler → `SettingsController:Set("CameraView")` or a session override read beside `allowedView` (CameraController:537) | **medium-high** | InputBindings `error`s at load on any clash (:142) → no input at all; Coverage spec forbids keyboard-only actions; **no free pad button** (needs a LongPress / TapLatch share); V = Inspect; Set() hits the 1 s save debounce (rate 1/s) |
| View toggle, keyboard-only variant | Shared `Input.KeyBinds` | `ROW_SPECS` :265 `Hud` row + raw `UserInputService` read (Lobby / Tab / Alt pattern) | **low** | avoids Coverage; pad / touch get the Settings row only |
| FP landing dip / slide tilt / sprint bob | Client `Controllers.CameraController.FirstPerson` + `CameraConfig.FirstPerson` | `stepEye` :175, `stepFeel` :144, `compose` :209 (extend `Feel` with pitch / dip); pass slide / sprint / landing state from `stepFollow` :537-546 | **low** | pure module with specs; reuse FollowRig's dip (16 studs/s, 0.045 per stud/s, max 1.8, ω 13 ζ 0.82); `BobSpeed 24` normalises bob + lean today |
| Hard-landing / jump / slide events for the camera | Client `Controllers.MovementController` | `handleEvents` :752 (add `HardLanded(weight)` — StepEvents already has it); `Landed(landSpeed)`, `Jumped`, `SlideChanged` exist | **low** | signals only |
| Sprint FOV kick | Client `Controllers.CameraController` | `SetFovKick("Sprint", deg)` :927 (or `FollowRig.autoFovKick` :273) | **low** | kicks are not scaled by Camera Shake (tester MOVE-8) |
| FP sensitivity | `CameraController` | `SetLookScale("FirstPerson", s)` :938 driven by the blend | **low** | multiplies with the zoom look scale |
| Per-view pitch range | `CameraController` | `applyLook` clamp :507 (`CameraConfig.Pitch`) | **medium** | aim assist + FollowRig assume one range |
| Keep 3rd person in more states | `CameraController.FirstPerson` | `wanted` :99 / `ThirdPersonBoomKeys` :327 + `SetBoomModifier(key, 0)` from the owner | **low** | map / admin spectate overwrite the camera but keep FP hidden-body + view gun (**medium** if left) |
| Speed lines when running fast | Client `Controllers.FXController` (+ `.SpeedLines`, `FXConfig.Screen.SpeedLines`) | `updateLocal` ~:1667 (`SetMotion` gate is `Submerged` only; thresholds 26 / 47.2 are swim numbers) | **low** | FXController is at the 200-local limit → child module |
| Scope / FP zoom strength | Client `Controllers.WeaponController` + `CameraController` | `applyPresentation` :765 (+ new `Zoom.FirstPersonFovKick` or a multiplicative FOV path before the kick sum at CameraController :673); keep `GetZoomLookScale` :950 matched | **medium** | WeaponController main chunk has 1 spare register; Zoom.spec needs a Zoom block on every gun |

### 8b. View gun, arms and per-gun animation
| Feature | File (place) | Function / line | Risk | Why |
|---|---|---|---|---|
| Per-gun FP pose sets (idle / walk / sprint / slide / jump / land / ADS) | Client `CharacterVisualController.ViewGun` + `CameraConfig.FirstPerson.Gun` | `ViewGun.step` :142; add `Gun.Weapons[id]` overrides + `Input.WeaponId` (CVC `onCameraRendered` :969 passes `puppet.WeaponModelId`) | **low** | pure, 11 specs; must stay inside `onCameraRendered` (before Camera+2) or the 0.000-stud muzzle alignment breaks |
| FP fire kick (visual) | `ViewGun` | new kick spring input; zero-plumbing: pass `kid.Recoil` (PuppetAnimator spring, impulse 7 ω 22 ζ 0.45, already kicked by every local "Fire") | **low** | visual only, aim unchanged |
| Per-gun fire / burst / charge events | Client `Controllers.WeaponController` | `handleShot` :1464 (every local round passes here) → `PlayAction(id, "Fire", {WeaponId, Charge})`; burst index from `ShooterRules.BurstCount`; charge edges in `applyPresentation` :800-815 | **low** | keep tables out of the main chunk (register limit) |
| Reload keyframes | `ViewGun` + `WeaponController` | feed `ReloadChanged(reloading, endsAt)` (announce :1323) instead of the record `ReloadEndsAt` (CVC :981/:994); length = `Arsenal.GetSlot(state).Magazine.ReloadTime` | **low-medium** | server attribute is ~1 RTT late; TopUp is not predicted on the client |
| Draw / swap motion | Client `Controllers.CharacterVisualController` + `.Puppet` | `SetHeldWeapon` :1763, `Puppet:SetWeaponModel` :640 (destroys the old clone at once); length = `slot.SwitchTime` (0.3; pistol Quick Draw 0.15) | **medium** | a holster-out needs the old clone kept alive; reuse Showroom.Motion Draw (0.6 s) keys |
| FP arms / hands | new `CharacterVisualController.ViewArms` (suggested) | called in `onCameraRendered` after `ViewGun.step`; two-bone IK from `AvatarRig.reachArm` :420 to the grip and support point; parts in the same BulkMoveTo | **medium** | hidden avatar arms can't reach the view gun (≈ 2 studs ahead, beyond 1.3 arm lengths); clothing on a non-Humanoid clone; near-plane clipping at 88° v; owner's 10-08 S2 preferred no FP arms → ask |
| FP muzzle ink goo | Client `Controllers.FXController` or `Rendering.ProjectileRenderer.ShotVfx` (+ `ShotVfxConfig.MuzzleShot`) | `onLocalShot` :1530 gated on `GetFirstPersonBlend() >= 0.6`; or `MuzzleShot` :1326 `Near` branch :1349 + a per-gun look table beside `Tips` | **low-medium** | rigs pooled (MaxRigs 24), shared per-frame budget; globs / drips land in front of the FP gun today |
| Sniper scope overlay | HUD layer or `FXController.ScreenFx`; hide ViewGun in `onCameraRendered` :966 | state from `GetWeapon():IsZoomed()`, `GetZoom()`, `GetReticleState().Kind == "Charger"`, `.Charge` | **medium** | fades owned by UiScreens; laser / orb / beam start at the gameplay muzzle (no near-fade) |
| Cheaper hidden local body in FP | `CharacterVisualController.Puppet` | `_step` :1378 (place only Head + UpperTorso while `eyeHidden`) | **low-medium** | saves ~20 BulkMoved parts + a pose solve per frame (phones) |
| 3rd-person per-gun holds / reload / draw | Shared `Characters.KidPoser` / `PuppetAnimator` | `weaponArms` :272; new `"Reload"` / `"Draw"` actions via record `ReloadEndsAt` / held-gun attributes (CVC `onAttribute` :576) | **medium** | avatar proportions; `Grip.Support` attachments missing on all 7 models |
| Replicate new moves (slide, sprint, vault) to others | server grant handler + Client CVC | copy the `MeleeAt` pattern: server writes a record attribute (e.g. `SlideAt`), CVC `onAttribute` :576 / `onBind` :613 → `PlayAction` on remote puppets | **medium** | CharacterState contract forbids parallel booleans (use a Modifier / attribute); one message per event × combatants |

### 8c. Weapons and shooting in FP
| Feature | File (place) | Function / line | Risk | Why |
|---|---|---|---|---|
| Keep shots valid with an FP camera | Client `WeaponController` | `getAimSolution` :443 stays root-based → **no server change** | **low** | close-range (< 8 studs) / corner shots don't match the FP crosshair (parallax) |
| Shots from the eye or the visible barrel | `WeaponController.getAimSolution` + server `Services.WeaponService.validateOrigin` :1364 | origin within 8.32 studs of chest history, height cap, LOS | **medium** | both fit the tolerance; remote viewers see rounds leave your head; specs pin muzzle geometry (OriginLead, FireValidator, ShooterClient, WeaponRange); trail near-fade + MaxGap 6 assume the gameplay muzzle |
| Per-gun camera recoil | `WeaponController.handleShot` :1490 + `CameraConfig.Recoil` | `AddRecoil(Definition.Recoil)` | **medium** | changes real aim (balance, 2.0° clamp); keep FP kick visual-only unless rebalanced; Charger `RecoilPerCharge` unused in matches |
| Moving-while-firing for fast movement | Shared `Weapons.WeaponClient` | `GetMoveSpeed` :374 → `WeaponController.update` :1584 → `MovementController:SetWeaponMoveSpeed` :1027 | **low** code / **medium** balance | client-only (server never checks firing speed); air cones 2–4× ground on both sides |

### 8d. Crosshair
| Feature | File (place) | Function / line | Risk | Why |
|---|---|---|---|---|
| Per-gun FP crosshair style (e.g. RIVALS "( · )" ticks) | Client `UIController.MatchHud.Screens.CrosshairRig` + Shared `Config.CrosshairConfig` | `CrosshairConfig.Styles` 34-49 + `drawStyle` :1383 + `counts` table in `CrosshairRig.new` :1128-1136 + `STYLE_ORDER` :80 | **medium** | a style without a `counts` entry errors → `rigCall` drops to the Classic reticle for the whole match; specs pin "six crosshairs" |
| Per-view mapping | `CrosshairRig` | `styleFor` :271 + a new `StepInput.View` / `FirstPerson` | **low** | pure `Sim` |
| Spread while moving | `CrosshairRig` + `MatchHud` + `GameplayScreen` | `Sim.step` :321-323 ← `MatchHud.moveOption` :1347-1406 (add `Speed`, `FirstPerson = GetFirstPersonBlend()`) ← `GameplayScreen._stepCrosshair` :3143 | **low** | today walking adds 0 bloom; may stack to Max 62 px often with fast movement |
| Instant FP hit marker | `MatchHud._hookFeedback` :1418 → `GameplayScreen:OnHit` :5174 | connect `WeaponController.LocalImpact` (has `HitCombatantId`) with a dedupe vs `CombatFeedback` | **medium** | false ticks on blocked / spawn-protected targets |
| Hide / gate in FP-only or 3P-only states | `GameplayScreen._stepCrosshair` → `rig:SetVisible` :1951 (unused today) | gate the squid tilt with `FirstPerson` | **low** | `SetMapOpen` hides the whole box by `Visible` — don't fight it |
| Keep the arc clear | `CrosshairConfig.Arc` | do not edit (user's Figma Ink Arc 1059:1993) | — | any shape between x 15–39 px right of centre crosses the live arc |

### 8e. Movement and server validation
| Feature | Client hook | Server hook | Risk | Why |
|---|---|---|---|---|
| Sprint | Shared `Movement.KidMovement.TopSpeed` :36 + KidAir target :72 via a new `StepInput` / `DriverInput` field (`CharacterDriver` :60, :288-294; `MovementTypes` :64); not `SpeedScale` (admin + slide own it) | `MovementValidator.CapFor` :201 + sustained floor in `Observe` :1020 (or a new client-requestable `CharacterState` e.g. KidSprint + `CapFor` branch) | **high** | > 31.2 sustained is pulled back in ~1–2 s; raising `Run.TopSpeed` moves bots, slide grants and specs at once; no key (Shift = squid) |
| Faster slide / slide-hop | `SlideConfig`; `Slide.WhyEnd` :143 (a jump ends it); decaying air-target floor read by KidAir :65-76; `MovementController.stepSlide` :689 / `TrySlide` :1114 | extend `GrantSlide` :630 with an air-carry / sustain allowance (today `allowedWithoutSlide` :719 keeps it out) | **high** | chained slides > 31.2 / 2 s are pulled back |
| Air strafe | Shared `Movement.GroundModel.StepAir` :153 / KidAir handler | `CapFor("Air")` or a grant | **medium-high** | today no air speed gain is possible |
| Mantle / vault | `MovementCore.substep` :491-520 (ledge probe like `WallSwim.LedgePop` :121) or contacts in `CharacterDriver._applyContacts` :191 + `ApplyImpulse` :581; new `Mantled` StepEvent | rise limit 68.4 / 0.5 s; up budget ~18 studs/tick; else `GrantLaunch(id, rise, 0, s)` | **medium** | a 6-stud mantle in 0.3 s fits today's limits |
| Dash | `MovementController:StartDodgeRoll` :1093 → `MovementCore.StartRoll` :559, or a flat `ApplyImpulse` | new `RequestDash` → `GrantSlide`-style grant (or the server-owned DodgeRoll state, cap 64) + `SecurityConfig` rate limit | **medium** | |
| Grapple | new motor mode (per-step pull via `ApplyImpulse`, or a `StepFly`-like driver mode); target from the FP camera ray to tagged `GrapplePoint` parts (JumpPads-style module) | new `RequestGrapple` → `GrantLaunch` :607 (rise cap, speed add, Flight off) + server re-raycast | **high** | Flight check (1.5 s > 3 studs up) and teleport up-budget; maps need a new tag + MapValidator rule + nav edge |
| Melee lunge | `WeaponController.tryMelee` → `MovementController:ApplyImpulse` | `WeaponService.Melee` already carries the chest ≤ 36 studs; > 37.2 needs a grant | **medium** | tester plan D14 ★ (~5 studs + lunge, tester servers only) |
| FP body facing | `MovementController.step` :815 (`AimYaw` only while fire-facing) or an "FP" profile in `Facing.selectKidTarget` :71 | none | **low** | remote players see the body face the aim while strafing |

### 8f. Input, settings and HUD hints
| Feature | File (place) | Function / line | Risk | Why |
|---|---|---|---|---|
| Sprint / dash input | `InputConfig.ACTIONS` + `InputProcessor.isToggle` :155 (only "Squid" can toggle today) + `ProcessorSettings` :77 | | **high** | Shift = squid (core verb, user default); pad L3 = zoom; touch cluster full (9 buttons) — auto-sprint on full stick push avoids a button |
| Rebind rows | `KeyBinds.ROW_SPECS` :265 + `InkShotLayout.FALLBACK_BINDS` :57-76 | | **low** | 18 of 24 rows used; diffs only stored → no schema bump (inferred) |
| Touch button | `TouchConfig.BUTTONS` / `BUTTON_ORDER` :47-130 or `HudButtonActions` :253 + TouchLayout / TouchView / MobileController | | **medium-high** | TouchLayout.spec checks overlaps on 21 screens |
| Settings rows (FP options) | Shared `Config.SettingsConfig` + `SettingsInkShot` / `InkShotLayout` | new fields (e.g. FP FOV extra, bob strength, crosshair FP style) | **medium** | DataService SettingsSchema derives from it; CrosshairSettings spec pins its 8 fields |
| HUD key hints | `MatchHud.KeyHints` FALLBACK / ALIAS :33-53, `HudKeycaps.Caps` :71-93, Trythis `KEY_TEXT` :86 | | **low-medium** | owner rule: no extra caps / hints unless the user draws them (HUDNew D14, Trythis D19) |

---

## 9. Unverified (merged; details in each section's list)

1. **Studio was not connected.** Nothing here is confirmed against the live place. Copies: camera / CVC / PuppetAnimator /
   KidPoser / InputController / MovementController 10-18; CrosshairRig / HUD 10-19; WeaponController / Zoom / Settings 10-15;
   MovementCore / Validator / Slide / Melee / WeaponService 10-14; WeaponConfig / ShotVfx / ProjectileRenderer / AvatarRig /
   InspectMotion / bots / SuperJump / maps 10-13. Studio-only edits or an InkSync / Rojo overwrite after those dates can't be
   ruled out.
2. `CameraConfig.FirstPerson.StudioOnly` still `true` after 10-18 (last seen 10-18 in two copies).
3. The pushed 10-15 `SettingsLayout` is not on disk (the 10-15 copy is pre-push); the CameraView row is assumed unchanged.
4. Order of the two Camera+1 bindings (CameraController vs CharacterVisualController) is not set in code; the view gun is safe
   (it runs inside `Rendered`), CVC's own step may read last frame's camera.
5. `StarterPlayer.EnableMouseLockOption = false` (Shift-lock off) is only claimed in a header comment.
6. The Trythis HUD ScreenGui has `Redesign = true` (else hit ticks / kicks never reach the crosshair) and its `IgnoreGuiInset`
   (could put the crosshair a few px off the aim-ray centre) — neither is in any copy.
7. Computed, not measured: FP ADS magnifications, recoil peaks, FP muzzle-to-eye offsets (0.75 / 1 / 1.65), movement accel /
   brake / apex timings, slide extra distance, jump-pad landing speed (≈ 98 studs/s by simulation vs the config's 69 comment).
8. FP behaviour never seen live: strafe lean, walk bob, FP after respawn (blend not reset), FP under the Super Jump map and admin
   spectate, the 16° gun yaw in ADS (barrel ~9–10° off the view axis, inferred), FP squid / tilt.
9. Whether `SlideConfig@Enabled` / `MeleeConfig@Enabled` are still on; the slide / melee / remote inspect were never checked on a
   second client.
10. Owner picks recorded only in claude.ai docs (IP D1–D9 dropdowns) may differ from the local `PLAN.md` files (open as of 10-18).
11. Studio test profile's saved `CameraView` value (left "First" on 10-10, later restored) — matters the moment the gate opens.

---

## 10. Risks for a fast-movement + first-person rework

**Anti-cheat (server movement validation)**
- The validator is tuned to run = 24: a 0.5 s window above **37.2** reports, a 2 s average above **31.2** on dry ground is **pulled
  back** (rubber-band + flag drop + 2 s distrust). Any sprint / slide-hop / air-strafe gain must ship with matching `CapFor`,
  sustained-floor or grant changes in the same push, or testers read it as lag.
- Teleport (> ≈ 18 studs per 30 Hz tick) and Flight (1.5 s > 3 studs up without a 1-stud drop) are **hard evidence** toward a
  kick on live servers; grapple hangs, wall-runs and long air time trip Flight unless granted. Bots already raise false Flight
  reports.
- New moves should stay **client-predicted with server grants** (the slide / jump-pad pattern), not server-scripted (Super Jump
  takes network ownership and makes the driver passive — not smooth in FP).
- Shot origin tolerance (8.32 studs + ≤ 36-stud velocity carry, ≤ 0.35 s) was sized for pads and falls; sustained ground speeds
  > ~40 studs/s with ping may raise `Weapon.Muzzle` refusals.
- Firing move speeds are client-only; a faster base speed without per-gun firing speeds changes balance silently.

**Replication (what others see)**
- FP is local only: others always see your third-person puppet aiming along your camera ray at 20 Hz with **no smoothing** — fast
  flicks and RIVALS-speed strafes look steppy.
- Remote poses are derived from the replicated root velocity: above 24 studs/s the gait cycle stays 7.6 studs so legs just step
  faster (~5 cycles/s at 38.4) — reads frantic.
- New moves are invisible to others until replicated (the slide today looks like a speed hack, tester CHAR-2); each needs a
  server-written attribute + a remote pose.

**Bots**
- Bots share `MovementCore` / `PlayerConfig`: a global speed change moves them too and breaks pinned Movement specs (173 tests).
- Bot aim leads **horizontally only** with 0.06–0.3 s tracking lag and 7 / 10 / 14 rad/s turn caps: much faster or vertical
  players make bots weak; Chill can't track a 40 studs/s strafe at 5 studs. Bots never slide, sprint, use pads or grapple.

**Maps**
- Two maps in rotation: Tidewater (~200 × 352 studs, flat, sea kill below −5.8) and TestingMap (pads, 15-stud flag platforms,
  23 known geometry errors). Geometry rules: ramps ≤ 24°, faces 47–60° unwalkable, step-up 1.4 (nav says ≤ 2 — mismatch), jump-up
  ≤ 5, headroom > 5.6; corridor widths unspecified.
- Fast movement shrinks a 352-stud map (≈ 9 s end to end at 38.4); grapple points / mantle ledges need a new tag, a
  MapValidator rule file and NavBuilder edges.

**Phone / performance**
- FP has **never run on a phone** (Studio-only). The touch right cluster already has 9 buttons; new actions need a share or
  auto-behaviour (e.g. sprint on full stick push).
- Cost today per frame: every puppet posed procedurally (LOD: full ≤ 45 studs, every 2nd frame ≤ 110, every 3rd when > 8 puppets,
  every 4th ≤ 220, cull 800); the hidden local body in FP is still fully solved + ~20 parts BulkMoved; weapon swap destroys and
  re-clones the model (no pool). FP arms add ~6 parts + 2 IK solves.
- FX quality tiers: Low / Medium / High (`FXConfig.Quality`: CountScale 0.35 / 0.65 / 1, EffectsPerFrame 4 / 8 / 14); "Auto"
  = Roblox graphics level ≤ 3 Low, ≤ 7 Medium (`FXConfig.AutoQuality`, 10-13). Muzzle rigs pooled (MaxRigs 24, per-frame impact
  budget 6 / 10 / 14 shared with bots). Roblox draws ≤ 31 Highlights (TeamOutline budget). Matches run up to 20 players
  (10 v 10 bots on TestingMap).
- Slow devices keep full speed (movement stepped in ≤ 1/24 s pieces, frames capped 0.2 s); faster speeds mean ~1 stud of travel
  per sub-step (probe tunnelling margin shrinks).
- WeaponController and FXController are at Luau's **200-local register limit**; new code must go in child modules.

**Camera / feel**
- Specs pin Studio-only FP (incl. an exact source-string check of CameraController:537): change flag + specs together.
- FP zoom is weak (additive vertical kicks); a scope needs its own FP path and matched look scale.
- `BobSpeed 24` normalises bob, lean, run carry and inertia: slide 38.4 / pads / sprint saturate them; FP has no landing dip.
- Shake (0.1-stud translation) and recoil act on the FP eye and the real aim ray; stronger FP kicks change accuracy.
- Auto FOV kicks (swim 7, flight 6, take-off 1.2) are not scaled by Camera Shake; Reduce Motion is ignored game-wide by the
  user's choice → FP bob / roll / speed lines play for everyone unless a new comfort setting is added (tester D30 ★ "Screen
  effects", off by default).

**Input / owner picks / IP**
- Shift = squid (and the IP plan's Ink Surge wants Shift); every pad button is taken; InputBindings errors at load on a clash.
- Opening FP reverses the user's 10-11 pick (reconfirmed 10-15) — state it with dates; keep `StudioOnly` as the rollback; keep
  the live crosshair rig, hit colours, ink arc, no RELOADING / LOW INK text, no extra key caps.
- No movement that depends on paint colour under the player or on a form-change button; grapple, dash, sprint, mantle and
  launch pads on any surface are the IP plan's safe set. The live slide's "no slide on enemy ink" rule is already patent-close.
- Shared hot files (WeaponController, CVC, PuppetAnimator, CameraConfig, FXController, ShotVfx, CrosshairRig) carry many
  sessions' hunks: pull live sources + checksums before any edit.
