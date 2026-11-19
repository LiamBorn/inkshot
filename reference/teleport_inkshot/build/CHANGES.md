# Teleporting (InkShot) go-live: WIP place, 2026-10-16: BUILT + LIVE in WIP (Studio; not published)

User: "Now make this plan live. 1. Go with all recommendations 2. Open up multiple chats/worktrees" (teammate card
removed earlier at the user's request). Plan: `../PLAN.md`. Shared rules for the parallel sessions: `RULES.md`.

## Coordinator (this session): template, binder, spec, swap

- **Template:** `template_inkshot.lua` built `Drafts.StageMapScreen_InkShot` from the live Teleporting template:
  - same `MapName`, `Description`, `Marker1` and `Weapons` (identical Figma values in 994:3551);
  - removed `SuperJumpBar`, `Marker2` and `Marker3`;
  - added `Close` (ImageButton 100×100 at Figma (1718, 103): `Well` = the marker's well, `X` FredokaOne with a 4 px
    stroke, `Badge` = the marker's key cap at 0.31, and a `Pose` UIScale);
  - added `Version` (FredokaOne, black at 38 %, centred at y 1027);
  - attribute `Version = "TeleportingInkShot"`;
  - anchors off: 0.
  - Figma was only read; no Build copy was needed, because every part keeps its live name.
- **Swap:** `swap.lua` (1357 bytes, sum 3178128792) moved the InkShot template live as `StarterGui.UI.StageMapScreen`
  and parked the old one as `Drafts.StageMapScreen_Teleporting`. To undo, run **`rollback.lua`** (1164 bytes, sum
  2282796214).
- **Binder:** `UIController.MatchHud.Screens.StageMapScreen` got a third design branch. Inspect reports it as
  `Design = "TeleportingInkShot"` when `Screen.Close` exists:
  - the X: pops in, has an ink rim, a −8° tilt and two ooze drips on hover, and squashes when pressed;
  - the badge shows the key that closes the map: M, the pad's map key, or nothing on touch;
  - the version line uses `LoadoutModel.version` once a second;
  - the title stamps in (InkSplat Stamp) and the description slides up.

  The old designs bind as before; with no key bar the bar layout is simply skipped.

| Script | Before (bytes, sum) | After (bytes, sum) |
|---|---|---|
| `MatchHud.Screens.StageMapScreen` | 35923, 2740261560 | 45242, 1132907470 |
| `Tests.Hud.HudScreens.spec` | 104951, 3450830363 | 109791, 2176089655 |

- **Spec changes:**
  - two new InkShot tests: parts and badge per device and the respawn line, then the entrance, hover and press;
  - the old bar test now runs on `Drafts.StageMapScreen_Teleporting`.
- **Specs run:** Hud 392 / 0 / 3, UIKit 129 / 0 / 1, SuperJump/Map 51 / 0 / 0.
- Copies: `before/`, `after/`.

## Parallel sessions (records in their own folders)
- camera-input → `camera-input/CHANGES.md`
- mapview-motion → `mapview-motion/CHANGES.md`
- incombat-server → `incombat/CHANGES.md`

## What the three parallel sessions built (details in their CHANGES.md)

- **camera-input:**
  - **Look-to** on `MapCamera.Look`: 11° turn, 5° tilt, 17 % slide, 4 % zoom, spring k 42 / c 12.
  - **55° pitch**, plus a 3° settle at the end of the crane.
  - **Tap M / View latches** the map open; a hold of 0.3 s or more peeks.
  - The X, a tap and View close it, and so do **damage** and the jump's **launch**.
  - **Touch drag** swings the stage.
  - The **OS arrow is hidden** while the map is open (D6).
  - The hint texts now read "tap to open, hold to peek".
  - Rollbacks: `MapCamera` attribute `LookStyle = "Lean"`; `InputConfig` attribute `MapLatch = false`.
- **mapview-motion** (`MapView` + new `MarkerMotion` / `MarkerFx`, `TargetPins`):
  - marker drop with ink splats, idle bob, hover ring and ground ring;
  - the ink arc with marching dots and a landing ring;
  - the ring cursor with a streak, which locks onto wells and the X;
  - the well floods over the 0.75 s charge;
  - refused shake with a toast, respawn burst, red in-combat pulse, close pop-off.
  - Rollback: `MapView` attribute `Motion = "Classic"`.
- **incombat-server:** `InCombat` on every combatant record. It is true for 4 s after dealing or taking weapon or
  ability damage, and clears on a splat, respawn, quit or match end. `DamageService:IsInCombat`.

## Tests

- **Full suite** (16:55): 5942 passed, 7 failed, 93 skipped.
  - TestingMap validation: known.
  - The other six are the GameplayHUDNew build running at the same time (Special moved to X, crosshair back layer,
    feed pill colour, HudCues, HudText, HudRedesignAim). None touch the map; the owner was told.
- **Teleporting specs:** Hud 392 / 0, UIKit 129 / 0, SuperJump/Map 67 / 0, InputCamera 195 / 0, CrossPlatform 92 / 0,
  Damage 224 / 0, Damage/InCombat 25 / 0.

## Live playtest (Test Arena TDM 5 v 5 with bots, 17:00-17:12)

| Check | Result |
|---|---|
| Tap M | Opens and stays open (2.5 s after the key went up). StageMapScreen design `TeleportingInkShot`, badge M, version `v0 (BETA) • United States • 1ms` (Studio PlaceVersion 0), mouse arrow hidden. |
| Look-to | The stage turned and slid toward the cursor. The ring cursor shows. |
| Markers | Every teammate has a marker (1-4 + Base 0, leader lines when crowded). In combat: red pulse (Toasted_Main, DuckPearl). Splatted: grey with a countdown (OtterMaster). Hover: a locked dashed ring. |
| X click | Closes the map; the camera drops back. |
| Hold M about 3 s | Peek: open while held, closed on release. A tap latches it; another tap closes it. |
| Pick (DevBridge Select 1) | Pending → Charge (state 10) at 0.48 s → flight (11) at 1.0 s → the map closes at 1.39 s → landed at 2.2 s. The flood is cleared on the next open. |
| Damage while open | A 10 HP hit from an enemy bot (temporary server script, removed) closed the map; `InCombat` went true. |

Captures: `captures/live_open_testarena.jpg`, `live_cursor_incombat.jpg`, `live_markers_devbridge.jpg`. The last one
was opened with DevBridge, so the HUD shows: DevBridge Open skips the held-Map gate.

**Found:** two HUD parts stay up over the open map. Both are in GameplayScreen / GameplayNew, which the GameplayHUDNew
session owns; it was asked to fix them.
- The KillFeed sits under the new X.
- The WeaponName ("Ink Sniper") stays visible.

For the playtest only, the client copy of `EquipController` had `Join = false`, so the lobby SPAWN deployed at once.
That copy resets with the playtest; the Edit copy was not changed.

## Not checked live
- Gamepad (View latch, stick cursor, d-pad caps) and touch (drag, MAP card). Specs cover them.
- Tidewater: the bot round was on Test Arena.
- A splatted pick (ON RESPAWN plan), and the X's hover drips on screen. Studio play captures lag 5-8 s.

## Tunable
- The slide is about 130 px at the screen edge, more than the clip's 3.5 %. `MapCamera.Look.Pan` 0.17 → 0.08 matches
  the clip if it feels strong.

## HUD over the open map, fixed by the GameplayHUDNew session (2026-10-16)

The HUD files belong to that session; its record is `reference/gameplay_hud_new/build/lead/CHANGES.md`, under
"Teleporting build request".

- **KillFeed:** `MatchHud.Screens.GameplayHUDNew` (73104 bytes, sum 1264287082) now hides
  `GameplayHUDScreen.Screen.KillFeed` while the map is open and shows it again when the map closes. The map-open
  signal is MapOpen = wanted[StageMapScreen].
- **WeaponName:** the live HUD is now Layout `"GameplayHUDNew"`. Its weapon name is `GunSlots.WeaponName`, which
  already hides with the gun row while the map is open. The "Ink Sniper" in our playtest came from before their swap.
- Still owed: a fresh-join check that the open map shows no HUD parts.

## Motion v2: turns more like the clip, smoother (2026-10-16/17)

User: "make it so that the map ... can turn left, right, up, and down more (Like the video reference). 1. Keep the
current UI 2. Just make the motion of it look better, and smoother."

The full record is `motion_v2/CHANGES.md`, with sections V2, Fix round 1, Polish, Polish fix round 2, Polish 2 and
Polish 2 fix round 1. Measurements: `motion_v2/clip_measurements.md` and `motion_v2/DESIGN.md`. Built by two
workflows of measure, design panel, implement and adversarial verify.

**The clip, measured** (77 frames; dot lattice + feature tracking):
- The left/right motion is a **tray tilt** (bank) about the forward axis: 17.4° per unit of cursor x. There is no yaw.
- Up/down is a tilt of about 13° per unit of y.
- The slide is 4.6 % of the width; there is no zoom and no lag.

**Live now (V2, the default):**
- Bank 17.4°·x, about 15° at the screen edge; tilt 13°·y, about 11°. Knee at 0.7.
- Screen-linear slide 0.09 of the half-width; zoom 0.
- Mouse springs k1024 / c64, lag about 50 ms. A slew of 2.4 units/s makes fast flicks glide (peak about 42°/s; the
  clip's is about 36°/s).
- The pad has its own path that stops with the ring. The DevBridge cursor skips the slew.
- The crane:
  - the look-at framing is kept, with the roll applied once (no twist kick);
  - the up direction is carried continuously (no flip when facing your own base);
  - looking level or up, the view tips down onto the stage early, so it stays framed;
  - a Super Jump launch seeds the short way round, and a launch mid-crane cannot flip the view (seedTurn).
- `lookRoom` keeps the stage on screen at every aspect.

| Script | Before motion v2 | Now (live) |
|---|---|---|
| `MapController` | 62637 / 1183899265 | 71380 / 3648160 |
| `MapController.MapCamera` | 17912 / 2422970010 | 48305 / 786466894 |
| `Tests.SuperJump.Map.MapDiorama.spec` | 34867 / 2598490206 | 105730 / 2646047320 |

**Specs (final):**
- SuperJump/Map 85 / 0, also 85 / 0 with `LookTuning = "V1"` and with `LookStyle = "Lean"`.
- SuperJump 136 / 0 / 2, InputCamera 195 / 0, CrossPlatform 92 / 0 / 1, InspectGate 23 / 0.
- Final verifiers: framing and smoothness, maths and regression, specs and usability. All OK, with minor notes only.

**Rollbacks (next join):** MapCamera attribute `LookTuning = "V1"` gives the first Look-to; `LookStyle = "Lean"` gives
the original lean. Both are bit-identical to the old motion (about 2.1 M comparisons, 0 differences).

**Known trade-offs (minor):**
- Facing away from the stage (about 120-240°), the stage arrives late during the open: the swing is smooth instead of
  a flip.
- Letting go mid-open reverses the swing in one frame (item E, not built).
- A launch 2-7 frames after letting go can still close the long way, smoothly.
- After a fast mouse move, the slew keeps turning the tray for a moment, so a very quick click on a marker can miss
  it (the marker drifts up to about 130-165 px). Normal moves are fine.

**Live check NOT done:** at 01:00 Studio was not drawing (0 frames, viewport 1×1; the window was in the background),
so the playtest was stopped at once. Owed, with Studio in front:
- tray tilt at each edge;
- a flick;
- opening while looking level, up, and toward your own base;
- hover and click right after a fast move;
- a Super Jump launch;
- pad and touch.
