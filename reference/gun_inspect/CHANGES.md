# Gun inspect: changes

The build started 2026-10-10. The user said "start on the plan and open up multiple worktrees/chats", so it uses
every recommended option of PLAN.md §11 (I1–I7). The work runs in four parallel streams (see
[WORKPLAN.md](WORKPLAN.md)); each stream's own notes are in `A_NOTES.md` … `D_NOTES.md`.

## Lead: shared contracts (in Studio, 2026-10-10)

| Script | Change | Checksum before → after |
|---|---|---|
| `ReplicatedStorage.Shared.Config.InspectConfig` | **new**: Duration, Beats, RestartSpacing, CancelBlend, Camera, Server.MinSpacing, Sounds | new → 3318559873 |
| `ReplicatedStorage.Shared.Types.Keys` | `CombatantAttributes.InspectEndsAt` (after `ReloadEndsAt`) | 3233117273 → 3798967418 |
| `ReplicatedStorage.Shared.Types.Combat` | `WeaponActionKind` gains `"BeginInspect"` and `"EndInspect"` | 1724170513 → 4126151015 |

- Sources: `code/lead/before/` and `code/lead/after/`.
- `Core/Contracts` passed after the change: 10 passed, 0 failed (it checks that every Keys value equals its name).
- `ChangeHistoryService:TryBeginRecording` returned nil, so this change has no undo step.

**Rollback:**
1. Push the `code/lead/before/` sources back with `UpdateSourceAsync`. Check the *after* checksums first.
2. Delete `InspectConfig`.

Do this only after the streams' changes are rolled back, because they depend on these three scripts.

## Status (2026-10-10, 22:40)

- **Built in Studio:** all four streams. A, B and C stopped on an API spend limit:
  - A had staged its work but not pushed it, so the lead reviewed, pushed and tested it (see the A section);
  - B and C had finished; only their final replies were lost.
- **Full suite:** **4347 passed, 1 failed, 92 skipped** (82 s).
  - The one failure is `Maps/TidewaterPlaza > TestingMap validates without errors`: 23 validation errors in the
    `ServerStorage.Maps.TestingMap` content.
  - No stream touched maps, so it's unrelated to the inspect. It's for whoever is editing TestingMap.
- **The look:** `A_preview/sheet_match_camera.jpg`, captured from the real match camera, is waiting for the user's
  approval.
- **Not yet done (needs the user's OK for a playtest in their Studio):**
  - V in a DEV TURF WAR vs bots, and every cancel;
  - the HUD row live and the touch button;
  - `Weapons/Integration/InspectLive`;
  - a 2-player local server, to see another player's inspect.
- **Cleanup done:**
  - A's leftover `ServerStorage.A_InspectPreview_Template` and the preview stage are removed;
  - scratch attributes are cleared;
  - the Studio camera is back to FOV 70, CameraType Fixed. A timed-out capture had left it Scriptable. Its position
    is still the one that capture left (near y 509); fly back where you were.

## Later edits by other sessions (build on these)

The "Gun animation polish" session (2026-10-11, user request; notes in `reference/walk_anim/CHANGES.md`) changed:

| Script | New checksum | Change |
|---|---|---|
| `Shared.Characters.InspectMotion` | **3182986088** | Only the first-person `ViewKeys`: now a left side → turned round → right side wrist motion, with no full spin. `ViewGun` turns View about the gun's box centre |
| `Shared.Characters.PuppetAnimator` | **4090310635** | New `Kid.InspectWeight` (the inspect's Weight, cleared on snaps) |
| `Shared.Characters.KidPoser` | **3442813478** | `InspectWeight` param and carry / support weights; the carry no longer rides the arm swing |

It also rewrote the first-person tests in `Characters/InspectMotion`. The third-person inspect keys and InspectConfig
are untouched.

**Next change:** re-read these scripts live first. The before-copies under `code/lead/fp/before/` and the
`code/new/lead_fp_*` sources are older than these.

The "Gameplay HUD redesign plan" session (2026-10-11, user-approved redesign) is editing the HUD:
- scripts: `MatchHud.Screens.GameplayScreen`, `MatchHud`, `HudCallouts`, `AbilityBar`;
- new modules: `HudMotion`, `HudKeycaps`;
- a draft template, `StarterGui.UI.Drafts.GameplayHUDScreen_Redesign`.

In the redesign the Inspect row gets a dark pill and a smaller cap; `SetInspecting`'s cap bump stays. **Ping that
session before touching those scripts.**

**The redesign is LIVE in WIP** (2026-10-11; that session reports its playtest passed):
- `StarterGui.UI.GameplayHUDScreen` has `Redesign=true`; the old screen is `Drafts.GameplayHUDScreen_PreRedesign`.
- **Inspect row:** a dark pill with a 36 px cap. The `SetInspecting` bump works, and the cap also sinks a little while
  V is held (`MatchHud.HudKeycaps` moves its Position and shadow, never a UIScale). Every HudScreens Inspect check
  passes.
- **New checksums** (re-pull before any edit):

  | Script | Checksum |
  |---|---|
  | GameplayScreen | **736989354** |
  | MatchHud | **3499228147** |
  | HudScreens.spec | **1274958630** | It was told what the inspect relies on there: `SetInspecting` /
`_hookInspect`, the row's visibility rule and its slot, the `Inspect()` hint, and the HudScreens.spec checks.

## First person (lead, 2026-10-11 ~00:00; the user: "make it so that the inspect can be done in 1st person as well")

Another session (settings live build, `reference/settings_live/CHANGES.md`) had added the CameraView first-person
setting and the first-person view gun (`CharacterVisualController.ViewGun`). It listed the inspect's boom modifier in
`CameraConfig.FirstPerson.ThirdPersonBoomKeys`, so V dropped the player back into third person.

**What changed:**
- The inspect now stays in first person.
- A first-person key set in InspectMotion (`Pose.View`, the `ViewKeys`) moves and turns the view gun in front of the
  eye, like the reference video:
  - up toward the centre-left, barrel at about 10 o'clock, one side toward the eye;
  - a drift, then the 0.30 s flip over to the other side;
  - a slow turn, then the swing back to the bottom right.
- It uses the same beats, the same monotone cubic curves (one full roll, never stopping), and the same fades, cancels
  and restarts, because PuppetAnimator carries it in `Kid.InspectView`.
- The edits were coordinated with the settings session: it held its five files until these were live, and was told
  "done" with the checksums.

| Script | Change | Checksum before → after |
|---|---|---|
| `Shared.Characters.InspectMotion` | `ViewKeys`, `Pose.View`; rest and blend include it | 744141597 → **2622111580** |
| `Shared.Characters.PuppetAnimator` | `Kid.InspectView` (snaps and fades with the inspect) | 739321539 → **247114657** |
| `Shared.Characters.KidPoser` | `Params.InspectView` (default identity) | 2278229204 → **3271986838** |
| `Shared.Config.CameraConfig` | `FirstPerson.ThirdPersonBoomKeys = {}` (was `{ "Inspect" }`) | 2016675313 → **3011039747** |
| `CharacterVisualController.ViewGun` | `Input.Inspect: CFrame?`, applied last (`grip *= inspect`) | 520094090 → **1908654956** |
| `CharacterVisualController` | `onCameraRendered` passes `Inspect = Kid.InspectView` | 668291856 → **116121108** |
| `Tests.Characters["InspectMotion.spec"]` | +5 first-person tests | 2239641747 → **4005819789** |
| `Tests.Characters["PuppetAnimator.spec"]` | View plays with the inspect and snaps with Fire | 3055201545 → **2323573978** |
| `Tests.Characters["ViewGun.spec"]` | +1: the inspect offset is applied last, in the Grip frame | 3205600854 → **147676486** |
| `Tests.InputCamera["FirstPerson.spec"]` | the inspect no longer forces the third person | 457511015 → **1018072432** |

**Specs:**

| Filter | Result |
|---|---|
| InspectMotion | 22/0 |
| Characters/Puppet | 58/0 |
| Characters/ViewGun | 7/0 |
| InputCamera | 110/0 |
| ShowroomRoom | 39/0 |
| Weapons/InspectGate | 22/0 |
| Core/Contracts | 10/0 |

CharacterVisualController requires cleanly.

**Files:**
- Before copies: `code/lead/fp/before/`. Sources: `code/new/lead_fp_*`.
- First-person captures (Edit-mode stage: eye height 3.45, FOV 52°, the live ViewGun placement × `Pose.View`):
  `A_preview/first_person/`.

**Not changed:** the third-person motion, the HUD, the server. The camera push-in modifiers still apply in first
person: the boom does nothing there, and the FOV narrows by 3°.

**Retune (2026-10-11).** The settings session then retuned first person:
- a wider view, about 120° horizontal;
- a closer gun (`Gun.Offset` (1.05, −1.15, −1.75));
- its own lean and bob.

Its edits kept `Input.Inspect` and the empty `ThirdPersonBoomKeys`. On that view the second side sat too low, so the
first-person SecondSide / Return keys went higher and less forward: Move (−0.95, 0.75, 0.15) / (−1.0, 0.85, 0.15),
roll −215 / −226.
- InspectMotion 2622111580 → **2283732112**.
- Specs: InspectMotion 22/0, Characters/Puppet 58/0, Characters/ViewGun 7/0, InputCamera 113/0.
- Final strip on the live ViewGun at FOV 88° vertical: `A_preview/first_person/first_person_sheet.jpg`.
- The preview stage was removed and the camera restored (FOV 70, Fixed).

**Rollback:** push `code/lead/fp/before/*` back after checking the after checksums. The settings session may have
edited CameraConfig, ViewGun and CVC on top since, so re-read them first and remove only these lines.

## Smoother motion (lead, 2026-10-10, ~23:00; the user: "make the animation look smoother")

**Measured before** (InspectMotion sampled at 240 Hz):
- The gun stopped dead on every key: 0.30, ~1.45, 1.65, 2.54 and 2.90 s. Every segment was eased with smoothstep, so
  the speed was zero at each key.
- The 0.15 s flip peaked at about 2170°/s. Its speed jumped by up to 840°/s from one 60 fps frame to the next, so it
  read as a pop.
- Cancel and restart fades were linear, and the camera push-in switched on and off in one step.

**Changes:**

| Script | Change | Checksum before → after |
|---|---|---|
| `Shared.Config.InspectConfig` | Beats: lift 0.40 s (was 0.30), flip 1.38 → 1.68 (0.30 s, was 0.15), Settle 2.92. Camera `EaseIn` 0.45 / `EaseOut` 0.4 | 3318559873 → **3322501475** |
| `Shared.Characters.InspectMotion` | Each channel follows a monotone cubic through its keys (Fritsch–Carlson tangents: C1, never overshooting a key) instead of a smoothstep per segment. The roll only moves forward (0 → 100 → 114 → 300 → 318 → 355 → 360). A's poses are otherwise kept | 3565945116 → **744141597** |
| `Shared.Characters.PuppetAnimator` | Cancel fades and restart glides are eased with smoothstep, not linear | 3449266405 → **739321539** |
| `…Controllers.WeaponController` | The camera push-in eases in over 0.45 s from the start and out over 0.4 s from Beats.Return, through smoothstep. A restart keeps the current amount; a cut-short inspect lets go at once (the camera springs soften it) | 3708367149 → **2836425432** |
| `Tests.Characters["InspectMotion.spec"]` | The flip must take 0.2–0.3 s. New "smoothness" checks: no dead stop from 0.02 s to 2.98 s; peak below 1300°/s; speed change per 60 fps frame below 200°/s; eases in and out | 1893800072 → **2239641747** |

**Measured after:**
- No stops: the slowest point is 6°/s, during the hold.
- The peak is 934°/s, and the biggest speed change per frame is 186°/s.
- The flip still turns 191°.

**Visibility** (A's tool, the match camera, the user's avatar, rebuilt temporarily and removed afterwards):
- The gun is 68–89 % visible at 0.3, 1.0, 1.5, 2.0 and 2.7 s for the AK, the sniper and the pistol.
- Nothing clips, and the hand gap is ≤ 0.16 stud.
- The right side faces the camera before the flip (+0.99) and the left side after it (−0.93).
- The flip, frame by frame: `A_preview/smooth/flip_sheet.jpg`.

**Specs:**

| Filter | Result |
|---|---|
| InspectMotion | 17/0 |
| Characters/Puppet | 58/0 |
| Weapons/InspectGate | 22/0 |
| Weapons/InspectServer | 24/0 |
| Weapons/Zoom | 13/0 |
| Weapons/TriggerGate | 4/0 |
| InputCamera | 100/0 |
| ShowroomRoom | 39/0 |
| Hud/HudScreens | 27/0 |
| Core/Contracts | 10/0 |

WeaponController requires cleanly.

**Rollback:** push `code/lead/smooth/before/*` back, checking the after checksums above. Studio was left clean: no
stray instances, camera FOV 70 / Fixed.

## Streams

### A: the motion and the characters (pushed by the lead 2026-10-10; details in [A_NOTES.md](A_NOTES.md))

| Script | Checksum before → after |
|---|---|
| `ReplicatedStorage.Shared.Characters.InspectMotion` (new) | → **3565945116** |
| `ReplicatedStorage.Shared.Characters.KidPoser` | 232467622 → **2278229204** |
| `ReplicatedStorage.Shared.Characters.PuppetAnimator` | 3037975920 → **3449266405** |
| `…Controllers.CharacterVisualController` | 1914349572 → **4197992615** |
| `Tests.Characters["InspectMotion.spec"]` (new) | → **1893800072** |
| `Tests.Characters["PuppetAnimator.spec"]` | 2391569370 → **3055201545** |

**Specs:** InspectMotion 14/0, Characters/Puppet 58/0, WeaponModels 2/0, ShowroomRoom 39/0.
- The lead fixed two over-strict checks: float32 angle noise in `turnBetween`, and the restart dip threshold, 0.75 →
  0.6.

### B: input, rules, camera, the client request (done 2026-10-10; details in [B_NOTES.md](B_NOTES.md))

| Script | Checksum before → after |
|---|---|
| `ReplicatedStorage.Shared.Config.InputConfig` | 492530767 → **3601041432** |
| `ReplicatedStorage.Shared.Input.Glyphs` | 1690326591 → **3920274681** |
| `…Controllers.InputController` | 496393505 → **924010753** |
| `ReplicatedStorage.Shared.Weapons.WeaponClient` | 136201235 → **3528615629** |
| `…Controllers.WeaponController` | 1803918850 → 3388879550 (B) → **3708367149** (lead fix below) |
| `WeaponController.InspectGate` (new, pure) | new → **1922600000** |
| `ServerStorage.Tests.InputCamera["InputProcessor.spec"]` | 2896344006 → **869414252** |
| `ServerStorage.Tests.Weapons["InspectGate.spec"]` (new) | new → **4213519488** |

**What B built:**
- **Input.** The "Inspect" Press action: V and D-pad down, on in Gameplay only. `InputController.InspectPressed`, and
  the touch glyph "INSPECT".
- **Rules.** InspectGate holds the PLAN §6 rules. A press during an inspect restarts it (at most every 0.5 s on the
  ClientTime clock), the rules are re-checked every frame, and the inspect ends at 3 s. The idle magazine top-up waits.
- **Cancels.**
  - Fire and Zoom snap.
  - These blend: a reload that starts, a slot change, the grenade, a special press while ready, squid form, the map.
  - Death, controls locked and respawn snap.
- **Camera and feel.** Push-in −9 / −3 under "Inspect", released at the Return beat. Faces the aim (`INSPECT_FACES_AIM`).
  Two local clicks at Flip (WeaponSwitch) and Settle (ReloadEnd), ×0.35.
- **Requests.** BeginInspect / EndInspect through `WeaponClient:QueueInspectAction`. EndInspect is sent on every
  cut-short end.
- **Signals.** `InspectChanged` (true on every start and restart, false once at the end) and `IsInspecting()`.
- **DevBridge "Inspect".** "Start", "Cancel" (true = snap), "State", and `{ HoldAt = t }` (`{}` releases).

**Specs:** InspectGate 22/0, TriggerGate 4/0, Zoom 13/0, InputCamera 100/0, Glyphs 11/0, Coverage 8/0 (with C's
button).

**Lead fix (2026-10-10).** WeaponController line 855: the inspect's `Reloading` fact now also counts a pending
automatic reload (`pendingAutoReload ~= nil`). This was D's request (c): the server's `Arsenal.Reload` exists from the
shot that empties the magazine, so a V press in the `AutoReloadDelay` gap would otherwise start locally but be refused
by the server with a Low report.
- 3388879550 → 3708367149; copies in `code/lead/before|after/`.
- Re-ran InspectGate 22/0, TriggerGate 4/0, Zoom 13/0, InputCamera 100/0, and WeaponController requires cleanly.

**To confirm in the playtest:** death, match end and respawn snap (PLAN §6), and the aim-facing while running sideways.

### C: the HUD row and the touch button (done 2026-10-10; details in [C_NOTES.md](C_NOTES.md))

The agent stopped on an API spend limit right after writing its notes. The work and the notes were complete.

| Where | Before → after |
|---|---|
| `StarterGui.UI.GameplayHUDScreen.Screen.Controls.InspectKey` (template) | Position Y 0.898 → **0.633** (the Slide slot); `PrevPosition` attribute keeps the old value |
| `ReplicatedStorage.Shared.Config.TouchConfig` | 3641811077 → **89040512** (`Inspect` button config + `HudButtonActions = { "Inspect" }`; still 7 round buttons) |
| `MobileController.TouchLayout` | 2787617108 → **865918960** |
| `MobileController.TouchView` | 1989088891 → **1907807568** |
| `MobileController` | 2159597512 → **2547949361** |
| `UIController.MatchHud.Screens.GameplayScreen` | 139855448 → **2346855510** |
| `UIController.MatchHud` | 1124667191 → **3491650940** |
| `Tests.Hud.HudScreens.spec` | 2986846167 → **2651415353** |
| `Tests.Hud.HudText.spec` | 106809907 → **1590314041** |
| `Tests.CrossPlatform.TouchLayout.spec` | 2857269343 → **233089544** |
| `Tests.CrossPlatform.Coverage.spec` | 4221525439 → **3677611943** |
| `StageMapScreen`, `MapHint.spec` | pushed, then restored to their originals (2981670634, 2914720890) |

**Specs:** `Hud/` 201/0/3, `CrossPlatform/TouchLayout` 21/0, `Coverage` 8/0, `TouchRouter` 19/0, `MapHint` 4/0.

**Accepted by the lead** (both deviations are better than the plan):
1. **Portrait with the live map card: INSPECT goes below SETTINGS, not beside it.** Beside it would cover the kill bar
   on every portrait phone, as measured on the real HUD.
2. **The map column's right edge isn't widened.** INSPECT is hidden whenever the map is open, and widening the column
   pushed the stage title onto the player list.

**Still owed:** a real PC viewport capture. Studio was in the background, so C made a geometry schematic
(`C_preview/pc_row_geometry.png`; touch layouts are in `C_preview/touch_sheet_*.jpg`).

### D: the server (done 2026-10-10; details in [D_NOTES.md](D_NOTES.md))

| Script | Checksum before → after |
|---|---|
| `ServerScriptService.Server.Services.WeaponService` | 1186887363 → **2619581007** |
| `WeaponService.InspectRules` (new, pure) | new → **2867326987** |
| `ServerStorage.Tests.Weapons["InspectServer.spec"]` (new, Edit mode) | new → **452348914** |
| `ServerStorage.Tests.Weapons.Integration["InspectLive.spec"]` (new, Play mode) | new → **2905388570** |

**BeginInspect.** It's checked after the existing sequence, equipped-gun and clock checks. It is then refused in
these cases:
- controls locked;
- dead;
- can't fire (or no root);
- reloading;
- zoomed;
- less than 0.47 s since the last start (MinSpacing 0.5 minus the usual 0.03 s timing slack).

An accepted start writes `InspectEndsAt = arrival + 3.0`.

**What clears it:**
- EndInspect, for any gun and any clock;
- a fire request for the gun in hand, even one that is then refused;
- BeginPrimary, EndPrimary, Secondary and BeginZoom;
- a reload start;
- a slot switch or equip;
- `ResetCombatant`;
- every respawn;
- a Heartbeat step, on expiry, death, a can't-fire state, a lost character or a controls lock.

**Refusals and tests:**
- Refusals report `Weapon.Inspect`. It is in the Noise class: Low for reloading, zoomed and spacing; Info for the
  lock, death and can't-fire races.
- Specs: `Weapons/InspectServer` 24/0, `Weapons/` 231/0/10, `Damage/NoClientDamage` 3/0, `UIKit/Contracts` 9/0.
- RemoteFuzz is unchanged: no new remote, and the RequestWeaponAction template is still refused at the sequence
  check.
- **Not yet run:** `Weapons/Integration/InspectLive` (Play mode, about 12 s). The lead runs it in a playtest.

**Lead notes on D's requests:**
- Forwarded D's requests to B: ClientTime at the press, RestartSpacing between any two sends, a pending auto-reload
  counts as reloading, EndInspect on every cancel.
- Forwarded D's requests to A: clamp elapsed to [0, Duration], and treat nil as the end.
- **Not done here:** `Documentation/SECURITY.md` should list the new `Weapon.Inspect` category. That document lives
  with the game's source (InkSync), not on this machine or in the place, so it's for whoever keeps those docs.
- The QA `NoFalsePositive` spec would count `Weapon.Inspect` reports if someone pressed V during its run. Automated
  runs never press V.
