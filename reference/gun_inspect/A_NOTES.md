# Gun inspect, stream A: the motion and the characters (2026-10-10)

The stream A agent stopped on an API spend limit at about 19:43, while writing its spec additions. It had already
staged every source in `code/new/A_*`, but had pushed only a first draft of InspectMotion. **The lead reviewed,
pushed and tested the staged work at about 22:35** and wrote these notes. The sources are the agent's; the lead
changed only two spec tolerances (below).

## What changed (live in Studio)

| Script | Checksum before → after |
|---|---|
| `ReplicatedStorage.Shared.Characters.InspectMotion` (new, pure) | (A's draft 4212991346) → **3565945116** |
| `ReplicatedStorage.Shared.Characters.KidPoser` | 232467622 → **2278229204** (only the `InspectGun: CFrame` field in Params, default identity) |
| `ReplicatedStorage.Shared.Characters.PuppetAnimator` | 3037975920 → **3449266405** |
| `StarterPlayer…Controllers.CharacterVisualController` | 1914349572 → **4197992615** |
| `ServerStorage.Tests.Characters["InspectMotion.spec"]` (new) | → **1893800072** (A's 2586087995 + the lead fix) |
| `ServerStorage.Tests.Characters["PuppetAnimator.spec"]` | 2391569370 → 1562336940 (A) → **3055201545** (lead fix) |

Copies:
- before: `code/A/before/`;
- after: `code/new/A_*`, and `code/new/lead_*` for the two specs.

`CharacterVisualController.Puppet` and `Puppet.spec` are unchanged; A copied them but didn't need to change them.

### InspectMotion

- Showroom-style keys, a smoothstep sampler and a blend, laid on `InspectConfig.Beats` over 3.0 s.
- **The keys** were solved by A's preview tool against the real match camera (boom 9, pivot 7.4, the
  over-the-shoulder slide):
  - the arm goes up beside the head (AimPitch 1.0–1.2);
  - the first side is the gun's right side, barrel at about 10 o'clock;
  - the flip rolls the gun 214° in 0.15 s;
  - the second side is the left side and the top, with the barrel rising from about 9:30 to 10:30;
  - one full roll (0 → 360°) over the whole inspect.
- `PivotAt = 1`: the gun turns about the grip, so the hand keeps holding it. Turning about the gun's centre would have
  let the handle drift 0.6–0.9 studs off the hand.
- Per-gun lift (I5 = A): the sniper and RPG lift ×1.6; every other gun ×1.
- No whole-body turn. The chest twists through the aim pose instead.

### PuppetAnimator

- **Actions.** "Inspect" `{ Elapsed? }` and "InspectEnd" `{ Snap? }`, on a timed `_inspectT` with its own hold.
  `_aimHeld` (zoom and charge) is never touched.
- **B's three requests, all met:**
  - "Inspect" called near the running clock only sets the clock, so a hold at t can be re-sent every frame. A
    restart, a seek or a late start glides from the pose on screen over 0.3 s.
  - "InspectEnd" is a no-op when nothing plays.
  - `GetInspect()` returns (playing, elapsed).
- **What ends it:**
  - "Fire", "Flick" and "AimStart" snap;
  - "ThrowWindup", "Dodge", "SpecialLeap" and "SpecialSlam" fade over `CancelBlend`;
  - losing the ability to fire fades, except death, which snaps;
  - a hidden kid snaps.
- **The output.** While it plays, `AimBlend` = max(the current blend, Weight), and the aim blends toward the motion's
  angles. `Kid.InspectGun` holds the gun's turn.

### CharacterVisualController

- **Live characters turn their held gun** with the showroom's `applyGunPose`, which gained a `pivotAt` argument. It
  runs on the bulk-move entries each live puppet's Step wrote. It's skipped while `SetLiveHidden`, and on LOD-skipped
  frames, where the parts keep their last turn.
- **Other players** (D's requests, both met):
  - `InspectEndsAt` is played from `Duration − (InspectEndsAt − now)`, clamped to [0, Duration];
  - nil, or a time at or past the end, sends "InspectEnd", which is a no-op once the motion has finished by itself;
  - the local character ignores its own record;
  - `onBind` applies it too, so a character bound part-way through sees the rest of the inspect.
- **API.** `CharacterVisualController:GetInspect(id) -> { Active, Elapsed }?`, and DevBridge `"Inspect"`.
- The showroom's display puppets are unaffected: ShowroomRoom passes 39/0.

## Specs

| Filter | Result |
|---|---|
| `Characters/InspectMotion` | **14 / 0** |
| `Characters/Puppet` (includes PuppetAnimator) | **58 / 0** |
| `Characters/WeaponModels` | 2 / 0 |
| `ShowroomRoom` | 39 / 0 |

CharacterVisualController requires cleanly in Edit mode.

**The lead's two spec fixes** (both from the first run, which A never got to do):
1. **InspectMotion.spec `turnBetween`.** It now measures the angle with atan2 of the rotation's sine and cosine
   parts. `ToAxisAngle`'s acos has float32 noise of about 0.03° near zero, which failed two "< 0.001°" checks (blend
   at w = 1, and a lift-only change).
2. **PuppetAnimator.spec "a restart glides…".** The threshold is now `AimBlend > 0.6` (was 0.75). On a restart the
   arm dips to about 0.70 while it re-lifts; the test's point is that it never drops to the carry pose.

## The look (`A_preview/`)

Edit-mode captures from the real match camera: boom 9, the push-in's FOV of 49.7° vertical, pitch −5.7°. They use the
user's own avatar, ink tank and each gun, on a lavender and yellow stage in the reference's colours.
- `sheet_match_camera.jpg`: the plain hold, then the AK at 0.30, 1.00, 1.55, 2.00 and 2.70 s, the sniper at 2.00 s
  and the pistol at 2.00 s.
- The single frames are next to it.

**A's tool's measurements** (AK; the other guns are similar):

| Time | Gun visible | On screen | Clipping | Hand gap |
|---|---|---|---|---|
| 0.30 s | 70 % | 100 % | none (head or torso) | 0.10 stud |
| 1.00 s | 72 % | | | |
| 1.55 s | 68 % | | | |
| 2.00 s | 81 % | | | |
| 2.70 s | 59 % | | | |

The side facing the camera is +1.00 before the flip and −0.92 after it.

**Honest read:** the second side (2.00 s) reads best, with the whole gun side-on over the right shoulder. On the first
side (0.30–1.00 s) part of the gun sits behind the ink tank. If the user wants the first side clearer, the next tuning
step is more lift and a wider swing to the right on the FirstSide and Flip keys.

The preview tool is `code/new/A_DEVTOOL_InspectPreview.lua`. It's never installed: load it with `loadstring` over the
bridge, then call `Tool.run({ Live = true, Keep = true })`. It needs `ServerStorage.A_InspectPreview_Template`, which
held the user's avatar model and was removed after the captures. Rebuild it from the avatar if needed.

## Rollback

Push the `code/A/before/` sources back over the live scripts, checking the *after* checksums first, in this order:
1. CharacterVisualController;
2. PuppetAnimator;
3. KidPoser.

Then delete `InspectMotion` and `InspectMotion.spec`, and restore `PuppetAnimator.spec`.

WeaponController (stream B) calls `PlayAction("Inspect")` through `pcall`, so it keeps working against the old
animator, which ignores the action.

## Open points

- First-side readability (above).
- **Not yet seen live:**
  - a moving character;
  - another player's view (needs the 2-player test);
  - LOD at distance.
