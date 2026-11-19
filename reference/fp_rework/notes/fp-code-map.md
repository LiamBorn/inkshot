# fp-code-map — risks, recommendations and decision candidates (2026-10-20)

Source: `reference/fp_rework/code_map/MAP.md` (the factual map; section numbers below point into it). Read-only work:
Roblox Studio was not connected, so all facts come from local mirrors dated 10-13 … 10-19 (MAP §0). Nothing was built
or changed. Recommendations are marked ★. Decision candidates are numbered **CM-D1 … CM-D12** so the lead can merge
them into the plan's own D-numbers.

## 1. What the code says the plan can lean on (short)

- **First person already exists end to end.** It is one camera switch away from the live game:
  `CameraConfig.FirstPerson.StudioOnly = true` (CameraConfig:319) → `FirstPerson.allowedView` (:91) + the Settings row.
  The pieces are the pure `CameraController.FirstPerson` module (eye springs, blend, FOV +38° h, lean, bob), the
  `ViewGun` (the puppet's own gun in camera space), FP body hiding, a 3rd-person fallback in squid / swim / flight /
  emote / lobby, the FP inspect and FP melee (MAP §1.2, §2.3).
- **The frame order is already right for FP:**
  1. Input (100);
  2. Camera (201), which fires `Rendered`;
  3. the ViewGun placement, then puppets (201);
  4. WeaponController (202), which aims from this frame's camera;
  5. RenderStepped (HUD, muzzle flush);
  6. PreRender (FX).

  Muzzle FX are verified at 0.000 studs on the visible barrel. New FP motion only has to live inside
  `onCameraRendered` (MAP §1.1, §2.1).
- **Shooting is view-independent.** The shot origin is root-based: the chest (feet + 4.2) + 1 right + 2 forward. It
  converges on the camera-ray aim point, so FP needs **no server change** to stay valid (MAP §3.4, §3.5).
- **Every local shot passes through one function** (`WeaponController.handleShot` :1464), and every reload / switch /
  zoom / charge edge already has a signal or a hook. Per-gun FP animation events are cheap to add (MAP §3.8).
- **Characters are 100 % procedural** (no AnimationTracks). Per-gun FP poses are config tables plus spring layers in a
  pure module (`ViewGun.step`, 11 specs), not animation assets (MAP §2.1, §2.3).

## 2. The hard limits (what makes a RIVALS-speed rework expensive)

| # | Limit (MAP ref) | Consequence for the plan |
|---|---|---|
| L1 | **Anti-cheat is tuned to run = 24.** A 0.5 s average above 37.2 reports; a 2 s average above **31.2 is pulled back**. Teleport (≈ 18 studs / tick) and Flight (1.5 s > 3 studs up) are hard evidence toward a kick on live servers (§5.9) | Any faster sprint, slide-hop or air strafe ships **with** its validator change in the same push, or it feels like lag. A grapple or wall-run needs a `GrantLaunch`-style grant (Flight off) |
| L2 | **Players and bots share one movement core** (`MovementCore`, `PlayerConfig`, 173 Movement specs) (§5.4, §5.10) | Never raise `Run.TopSpeed` globally: it moves bots, the slide grants and the specs at once. Add player-only states or inputs instead |
| L3 | **No free gamepad button; Shift = squid; the touch cluster has 9 buttons.** InputBindings errors at load on a clash; the Coverage spec forbids keyboard-only InputConfig actions (§6.2, §6.7) | A sprint key and a view toggle can't simply be "added". Use automatic behaviour, LongPress shares, or the keyboard-only Hud-row pattern |
| L4 | **WeaponController and FXController are at Luau's 200-register limit** (§1.6, §3.4) | All new FP code goes into child modules (like `AimSettings`) |
| L5 | **FP zoom is weak** because FovKick is additive in vertical degrees: sniper ×1.81 in FP vs ×2.76 in TP (§1.6) | The scope needs its own FP zoom path; keep `GetZoomLookScale` matched to it |
| L6 | **Remote players never see FP** (by design). They see the 3rd-person puppet at 20 Hz aim with no smoothing, and the slide isn't replicated (§2.6) | Fast movement looks steppy and odd on other screens unless the new moves replicate and the aim is interpolated |
| L7 | **Owner picks** (§7): FP Studio-only (user 10-11, reconfirmed 10-15); showroom 3rd person over FP arms (10-08 S2); inspect = one motion for all guns (I5 A); live CrosshairRig + hit colours (D19); ink arc; no RELOADING / LOW INK text; no extra key caps; Reduce Motion ignored game-wide | The plan must state the 10-11 reversal with dates, keep `StudioOnly` as the rollback, and add only per-view variants behind switches |
| L8 | **IP** (§5.12, §7.8): nothing gated by the paint colour underfoot or by a form-change button; the live slide's enemy-ink block is already patent-close | Grapple, dash, sprint, mantle and launch pads on any surface are the safe set |

## 3. Recommendations ★

1. ★ **Open first person with the existing switch, not a new camera.**
   - Set `CameraConfig.FirstPerson.StudioOnly = false`. Update the 4 pinned specs in the same push (FirstPerson.spec
     :57-79 including its exact-source check of CameraController:537, SettingsVisibility, SettingsInkShot :153,
     LobbyCamera :129).
   - Fix the "(Studio testing only)" hint in SettingsLayout:119.
   - Keep `CameraView` default **"Third"** for existing profiles (owner rule). Ask about new players (CM-D1).
   - Reset the Studio test profile's saved CameraView before opening the gate (MAP §9 #11).
2. ★ **Put all FP feel in the pure modules that already run in the right order.**
   - Camera feel goes in `FirstPerson.stepEye` / `stepFeel` / `compose`: landing dip (reuse FollowRig's rule: 16 studs/s,
     0.045, max 1.8, ω 13 ζ 0.82), slide pitch / roll, sprint bob and a sprint FOV kick (`SetFovKick("Sprint")`).
   - Gun feel goes in `ViewGun.step`, as per-gun override tables `CameraConfig.FirstPerson.Gun.Weapons[id]` plus new
     inputs: WeaponId, Fire impulse, burst index, Charge, a predicted reload, Draw, Sliding / Sprinting.
   - Re-normalise the 24 studs/s constants (`BobSpeed`, `Run.From`, Inertia `Max`) so that 38–48 studs/s doesn't
     saturate everything.
3. ★ **Drive FP animation timings from the passive-tuned definition** (`weapon.Definition`,
   `Arsenal.GetSlot(state).Magazine.ReloadTime`, `slot.SwitchTime`). Passives change reload ×0.85, switch ×0.5,
   charge ×0.9, zoom ×0.6 and burst ×0.9. Use the predicted reload (`ReloadChanged`), not the server's `ReloadEndsAt`,
   which is about one round trip late.
4. ★ **Make the FP fire kick visual-only, on the view gun** (a per-gun kick spring, or pass the existing `kid.Recoil`).
   Leave the camera's `AddRecoil` values (shotgun 0.014, RPG 0.03, sniper 0.005) as they are, because camera recoil
   moves the real aim (balance).
5. ★ **Keep the shot origin root-based** (no server change; CM-D2 A).
   - Hide the FP parallax visually: extend the near-camera fade to the sniper beam, laser and charge orb and to the
     rocket body. Skip the muzzle globs and drips while `Near` (≤ 5 studs).
   - Add a per-gun FP muzzle "ink goo" at the view-gun tip (`FXController.onLocalShot` gated on
     `GetFirstPersonBlend() ≥ 0.6`, or a per-gun table beside `ShotVfxConfig.MuzzleShot.Tips`).
6. ★ **Give the scope its own FP zoom path** (a `Zoom.FirstPersonFovKick` or a multiplicative FOV ratio applied before
   the kick sum) so FP magnification matches TP (AK ×1.43, sniper ×2.76). Draw the InkSniper scope as a HUD overlay and
   hide the view gun while scoped (CVC `onCameraRendered` already gets `Zoomed`). Leave the ink arc where it is.
7. ★ **Make movement "feel fast" first with what fits today's validator.**
   - FP camera springs and speed lines on foot (`FXController.updateLocal`: the gate is swim-only today).
   - A slide tune inside the `GrantSlide` window.
   - A kid mantle (≤ 6 studs in ~0.3 s fits the rise limits).
   - Then add true speed as **player-only states with their own server cap branch** (e.g. a client-requestable
     `KidSprint` with a `CapFor` branch and a sustained-floor change). Dash and grapple are client-predicted with
     server grants (the slide / pad pattern), never server-scripted. Each one lands in one push with its validator
     change and specs.
8. ★ **Replicate what others should see.**
   - Server-written record attributes for slide, sprint and mantle (the `MeleeAt` pattern), with remote puppet
     actions.
   - Interpolate the 20 Hz remote aim in CVC (`SetAim` → smoothed `Kid.AimYaw` / `Kid.AimPitch`). It's cheap, and it
     fixes "steppy" at RIVALS speeds.
   - In FP set the body's `AimYaw` always (`MovementController.step` :815), so remote players face the aim while
     strafing.
9. ★ **Inputs without breaking the input specs.**
   - **View toggle:** keep the Settings row (all devices). Add a keyboard-only key through the KeyBinds `Hud`-row
     pattern (raw read like L / Tab / Alt), e.g. a free key such as H or T. This sidesteps the Coverage spec and the
     full pad (CM-D3).
   - **Sprint:** prefer automatic (sustained forward input / full stick push) over a key, because Shift = squid and the
     pad is full (CM-D4).
10. ★ **Phones.**
    - FP is offered on every device but stays default third person until tested on a phone (FP has never run on one).
    - In FP, skip the full pose solve of the hidden local body (`Puppet._step` :1378: place only the Head and
      UpperTorso). That saves about 20 BulkMoved parts and a solve per frame.
    - Keep FX within the Low / Medium / High tiers.
11. ★ **Comfort.** Reduce Motion stays ignored (user, 10-12). Scale the new FP bob / roll / sprint FOV kick / speed
    lines by the existing `CameraShake` setting (0–1), and note tester D30 ("Screen effects", off by default) as the
    later home.
12. ★ **Crosshair.** Keep the live per-class rig and its looks.
    - Add movement speed as a bloom input (`MatchHud.moveOption` → `Sim.step`) behind a switch.
    - Gate the squid tilt off in FP (squid is 3rd person anyway).
    - Add a new style only together with its `counts` entry (else the rig falls back to Classic for the whole match).
    - Optional: an instant hit tick from `LocalImpact` (CM-D9).
13. ★ **Process.**
    - New code goes into child modules (register limits).
    - Pull the live sources and checksums before editing the shared hot files (WeaponController, CVC,
      PuppetAnimator, CameraConfig, FXController, ShotVfx, CrosshairRig), because of the InkSync / Rojo overwrite risk.
    - Every new behaviour gets its own rollback attribute.
    - Verify in Studio first: `StudioOnly` is still true, and the Trythis HUD has `Redesign = true` and its
      `IgnoreGuiInset` value (MAP §9).

## 4. Decision candidates for the plan (★ = recommended)

| ID | Question | Options (★ recommended) | Code facts behind it |
|---|---|---|---|
| CM-D1 | How first person opens | **A ★** `StudioOnly = false`, the switch is offered everywhere, existing profiles stay "Third", new players default "Third" · B new players default "First" · C keep it Studio-only | One flag + 4 specs. Reverses the 10-11 pick (reconfirmed 10-15) on the user's 10-20 ask. `StudioOnly = true` stays the rollback (§1.5, §7.0) |
| CM-D2 | Where FP shots start | **A ★** keep the root-based gameplay muzzle (no server change) and fix the look with the near-fade, the barrel-riding muzzle FX and FP-only beam / laser starts · B start at the eye (zero parallax; fits the 8.32-stud tolerance; specs change; remote viewers see rounds leave the head) · C start at the visible barrel | Gameplay muzzle ≈ 0.75 up / 1 right / 1.65 ahead of the eye; visible AK tip ≈ 3.8 studs out bottom-right (§3.7) |
| CM-D3 | 1st/3rd switch input | **A ★** Settings row (all devices) + one keyboard key via a KeyBinds Hud row (no HUD cap) · B a full InputConfig action (needs a pad LongPress share + a touch HUD button + spec updates) · C Settings row only | No free pad button; V = Inspect; Coverage forbids keyboard-only InputConfig actions; Q / E / Z pinned unbound in InputProcessor.spec (§6.7, §6.8) |
| CM-D4 | Sprint | **A ★** automatic fast run (sustained forward input or full stick → a player-only `KidSprint` state with its own server cap) · B hold key (CapsLock / Q / MMB; pad none free) · C raise `Run.TopSpeed` globally (moves bots; not recommended) | Shift = squid; L3 = zoom (user 10-07); sustained > 31.2 is pulled back (§5.9, §5.13) |
| CM-D5 | Which RIVALS moves (code cost) | **A ★** phase 1: FP camera feel + speed lines + slide tune + mantle (all fit today's validator) → phase 2: sprint state + slide-hop carry → phase 3: grapple ability (the IP plan's "far" option D, needs a map tag + grants) · B everything at once | Grants exist: `GrantSlide`, `GrantLaunch`, `GrantGrace`; air steering can't gain speed; a jump ends the slide; melee has no lunge (§5.5–§5.9) |
| CM-D6 | FP zoom strength | **A ★** an FP zoom path matching TP magnification + an InkSniper full-screen scope · B keep today's (FP zoom ×1.15–×1.81) | Additive vertical kick; `GetZoomLookScale` already uses the FP FOV (§1.6) |
| CM-D7 | FP arms / hands | **A ★** a stylised glove / sleeve set (a new `ViewArms` module, IK from `AvatarRig.reachArm`), behind a switch · B avatar-part arms (odd sizes, clothing issues) · C no arms (today) | Both references show hands. The owner's 10-08 S2 pick was for the showroom only, so ask anyway. The hidden avatar arms can't reach the view gun (§2.3) |
| CM-D8 | Per-gun animation scope | **A ★** FP per-gun run / fire / reload / draw sets now; the TP reload / draw / per-gun holds (tester AN1 / AN2 / CHAR-11) as a follow-up · B FP + TP together | TP has no reload or draw pose; the inspect stays one motion for all guns (I5 A) (§2.5, §7.2) |
| CM-D9 | Hit markers in FP | **A ★** an instant predicted tick from `LocalImpact` (with a dedupe against `CombatFeedback`; head / kill colours stay server-confirmed) · B server only (150–250 ms late) | `LocalImpact` already carries `HitCombatantId` (§4.5) |
| CM-D10 | Others seeing new moves | **A ★** replicate slide / sprint / mantle via record attributes + smooth the remote aim · B local only (today's slide) | Slide not replicated; aim 20 Hz with no interpolation (§2.6) |
| CM-D11 | Bots and new movement | **A ★** bots keep today's movement (player-only states); add bot vertical lead later · B bots slide / sprint too | Bots share the core; they lead horizontally only (§5.10) |
| CM-D12 | Comfort scaling | **A ★** FP bob / roll / FOV kicks / speed lines × the `CameraShake` setting · B a new "Screen effects" toggle now (tester D30) · C nothing | Auto FOV kicks aren't scaled today (MOVE-8); Reduce Motion is ignored by the user's choice (§1.4, §7.7) |

## 5. Things the plan should NOT promise without a Studio check

- That `StudioOnly` is still true, and that the live Settings row text is unchanged (pushed SettingsLayout not on disk).
- FP numbers "as seen live". Strafe lean, walk bob, FP after a respawn and FP under the Super Jump map were never seen in
  a live playtest.
- Computed values quoted as measured: FP ADS magnifications, recoil peaks, muzzle-to-eye offsets, accel / brake / apex
  timings, jump-pad landing speed (≈ 98 by simulation vs the config comment's 69).
- `EnableMouseLockOption = false` (Shift-lock off) and the Trythis HUD's `Redesign` / `IgnoreGuiInset`.
