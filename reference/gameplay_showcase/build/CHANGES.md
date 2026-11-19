# GameplayShowcase on the match HUD (2026-11-09)

> "Look "GameplayShowcase" and reimport & implement 1. Weapon Cards 2. Key Hints 3. Announcement/Notification 4. Server Status.
> After these are imported and implemented 1. Tween, Animate, and add effects to these frames listed above 2. Make sure its scaled
> correctly for all devices (Mobile, Console, and PC). If im missing anything from the current Gameplay please include it"

Status: **BUILT, LIVE IN WIP (Studio), playtested live on 2026-11-10 (PC, pad, touch, and the touch fix), not published.**
2026-11-10 follow-up: the band giggles as it pops up (see "Giggle" below), made a bit bigger the same evening, live in WIP, playtested, not published.

Figma: Splatoon UI > InkShot > **GameplayShowcase** `1785:38` (the frame that was "Weapons Frame & Settings" on 11-07, since edited).
Import record: `reference/gameplay_showcase_figma_export/README.md`. Faithful import: `Drafts.GameplayShowcaseScreen_Import`.

## What's live

`StarterGui.UI.GameplayHUDScreen` is **Version FinalV4**: a copy of the live FinalV3 with the pieces below. FinalV3 is parked as
**`Drafts.GameplayHUDScreen_FinalV3`** (the rollback).

| Piece | New look | What drives it |
|---|---|---|
| **Weapon cards** (`GunSlots.Slot1-3`, both faces) | sunburst + checker overlay (`Texture`), the tier-tinted corner accent (`CornerBand`, `CornerTri`), four soft `Sparkle`s; Common also gets the darker rays (`TextureShade`) | `GameplayHUDNew.Cards` (a Frames face that carries `CornerBand`) |
| **Weapon name** | unchanged since 11-07: the Figma's tier gradients, same box | `GameplayHUDNew` |
| **Key hints** (`KeyBar`) | the 11-07 pills (all four live hints: K Settings, TAB Leaderboard, G Grenade, L Lobby); new `Splat` behind each | `GameplayHUDNew.Trythis` |
| **Announcement / notification** (`Announce.LaneA`, `Look = "Splat"`) | the Figma's lime band with a splat on each end, white 55 px words with a 5 px black outline, tilted -4.24° | `Final.Announce` (`Announce.Splat`, `bakeSplat`, `layoutSplatRow`, `stepSplat`) |
| **Server status** (`Screen.ServerStatus`, new) | region, pin, ping, FPS, version, top right, above the kill counter | new module `GameplayHUDNew.ServerStatus` |

### Also moved / included ("if I'm missing anything")
- The **kill counter** (`TagCounter`) moved down to the frame's spot (y 94-167, was 49-122), so the status row fits above it, as drawn. Its x is unchanged.
- The old bottom line ("v12544 (BETA) • United States • 31ms") is hidden on FinalV4: its info is all in the new row, the **(BETA)** tag included (`VersionSuffix`).
- **Every notification wears the band.** Time and notification call-outs ("1 MINUTE LEFT!", "30 SECONDS LEFT!", "GO!", "OVERTIME!", toasts) used the older text call-out; on the Splat band `HudCallouts` hands them to the announcement stack as rows (Feat "Notice"; the same words again are shown longer). Quest call-outs keep their own (the Quest banner shows those anyway).
- Kill-feat lines are shown in capitals on the band, as drawn (DOUBLE SPLAT). Coloured names (your ink, the gold 1ST) still work.

### Kept on purpose
- The cards keep the size and spot you asked for on 11-07 (115 px idle, 144 px held, right edge x 1883, bottom y 1016). The Figma draws them at 110 / 120.
- The key row keeps its 11-07 box and all four hints. The design shows S for Settings: the live key stays K (S is a movement key).
- The top 10 row stays (not in the mock). The band sits just under it (centre y 335), not at the mock's y 287, where it would cover the row.
- Region: `ServerRegion` if a server sets it, else your country's name (the lobby's rule, D9: a real city needs a geo-IP service you'd have to pick).

## Motion
Everything from before is unchanged (cards W1-W9, name, hints H1-H6, the stack's landing / stamp / stacking / drying). New:

**Cards** (`stepFaceFx`): X1 selected: the rays flash (x2.8, 0.5 s), the corner accent grows out of the corner (outBack, 0.28 s), the sparkles burst (x2.2, 0.45 s). X2 held: the rays swell gently (+35 %, 2.6 s) and sparkles twinkle; other cards' sparkles twinkle faintly. X3 a finished reload flashes the rays.

**Key hints**: H7 hover: a lit rim (UiFx's own x1.04 grow stays). H8 a press (click, tap or the key): the pill dips and springs (x1.08) and an ink splat lands behind its left end in the pill's colour (0.16 s in, 0.35 s hold, 0.25 s dry), your left-end, on-click rule.

**Band** (`stepSplat`), on top of the landing: the ends burst in one after the other with a twist (x0.25 -> 1), the band flashes white as it hits (0.22 s), a shine runs along it (0.55 s), the ends breathe while it holds and shrink first when it dries, a chain (Double -> Triple) bursts them again. (2026-11-10) It giggles as it hits (see "Giggle"). A second row is x0.6, 0.643 rows lower; two rows end near y 474, clear of the crosshair.

**Server status**: S1 the HUD's Mode beat: items slide in from the right one by one and pop; the pin drops in with a bounce. S2 a value crossing a level: colour eases, pop x1.18. S3 in the red: a pulse (x1.06, 1.2 Hz). Colours as the lobby's row: FPS green >= 50, yellow 30-49, red < 30; ping grey < 150, yellow < 250, red.

## Devices
- **PC / console:** everything in its aspect-locked section, as the HUD's other parts. On a pad: the 11-07 behaviour (MENU, B, d-pad badges); the status row is whole.
- **Phone:** status row = ping + FPS only, x1.5 from its top right corner. Key row and weapon name stay hidden, cards at the touch spot (as before). The band and top-right items scale with the screen.
- Right edges stay together on every shape: the status row's box is the kill counter's box, the row grows left out of it.
- Import check: 11 sizes (iPhone SE ... 4K), 0 off screen, 0 new overlaps, 0.00 px off Figma.

## Code (bytes / (h*31+byte) mod 2^32)

| Script | before | after |
|---|---|---|
| `MatchHud.Screens.GameplayHUDNew` | 59541 / 2595525958 | 60820 / 212325839 |
| `...GameplayHUDNew.Cards` | 52008 / 2478167560 | 58737 / 495241782 |
| `...GameplayHUDNew.Trythis` | 40888 / 977541910 | 43878 / 1644431933 |
| `...GameplayHUDNew.ServerStatus` (new) | none | 18617 / 991531194 |
| `...GameplayHUDNew.Final.Announce` | 98949 / 2587967966 | 114683 / 3985839286; giggle (11-10): 117264 / 3975145262; bigger giggle (11-10): 117333 / 1286145070 |
| `MatchHud.Screens.HudCallouts` | 59396 / 1704153579 | 60002 / 3334792030 |
| `Tests.Hud.GameplayShowcase.spec` (new) | none | 26958 / 886872211; giggle (11-10): 30291 / 2769494439 |
| `Tests.Hud.FinalAnnounce.spec` | 80923 / 3617656225 | 81573 / 346327284 |
| `Tests.Hud.FinalHud.spec` | 28849 / 989576775 | 29085 / 821680334 |
| `Tests.Hud.GameplayHUDNew.spec` | 34563 / 2172078157 | 34986 / 3411158567 |
| `Tests.Hud.WeaponsFrameSettings.spec` | 22847 / 1823032240 | 23080 / 3226538794 |

Pushed by exact `multi_edit` hunks (`code/*.hunks.json`, made by `tools/edit_*.py` on `pull/`); HTTP into Studio is still blocked. Specs by a checksum-checked splice.

## Art
`reference/gameplay_showcase_figma_export/uploads.json` + the ids in `Announce.Splat.Art` and `template_showcase` (below). New pictures: card overlays `TexSqB`, `TexHdB` (art alpha x4 so they can flash; shown at 0.75), `TexSqShadeB`, `TexHdShadeB`; corner `R10 R11 R32 R33`; `Sparkle`; band `Panel1000`; `SplatLeft`, `SplatRight`.

## Template
`template_showcase.lua` (run once in Edit: a clone of FinalV3, then the parts above; `Announce.bakeSplat(screen)` for the lane); `swap.lua` made it live.

## Tests (Edit)
| Filter | after |
|---|---|
| Hud/GameplayShowcase | 13 / 0 (11-10, with the giggle: 15 / 0) |
| Hud/ | 634 / 0 / 3 (with a level Edit camera; see "Live check"); 11-10 with the giggle: 636 / 0 / 3 |
| CrossPlatform/ | 92 / 0 / 1 |
| InputCamera/ | 223 / 0 / 0 |
| UIKit/ | 145 / 0 / 1 (11-10 again: 145 / 0 / 1; CrossPlatform/ 92 / 0 / 1) |

Off-screen preview (the real binders, Edit, redrawn locally because Studio can't draw while the Mac is locked): `check/*.png`, `tools/redraw.py`.

## Rollback
Run `rollback.lua` in Edit: it swaps `Drafts.GameplayHUDScreen_FinalV3` back live. No code change needed: without `ServerStatus`, `CornerBand` or `Look` the binders draw the 11-07 HUD (specs cover it). `swap.lua` redoes it.

## Live check (TDM vs bots on Tidewater, Studio trip, Role Match, 2026-11-10)
Run 1 and 2, PC window (1464 x 640):
- **Cards:** the sunburst, checker and tier-tinted corner accent on every card, the 3D guns on top, sizes as before (85 / 68 px in this window). A switch measured live: the rays flashed from 0.75 down to 0.454, sparkle 1 from 0.72 to 0.148, the accent grew from 0.223 and overshot to 0.584 of the card, resting at 0.558.
- **Status row:** "United States (pin) 3ms 15 FPS Version 0 (BETA)" above the kill counter, right edges together; FPS red at 15 and yellow at 32-42 (Studio's frame rate); hidden while the map is held open, back after it.
- **Band:** DOUBLE SPLAT landing (a shine crossing it), XXNOODLEXX TOOK 1ST!, a real "BROOKE_OG IS ON A 5 SPLAT STREAK" (name in pink, the 5 in gold), two stacked rows clear of the crosshair, "1 MINUTE LEFT!" on the band (the old Callout stayed hidden).
- **Key pills:** G pressed: the pill sprang to x1.08, the splat landed and dried (visible 12 frames at Studio's frame rate, transparency 0 -> 0.89). Hover: rim lit (#A0A1A4), on top of UiFx's x1.04. In a first-person match the mouse is locked, so hover and clicks only happen with a free cursor; keys and taps are the normal way.
- **Pad** (`Device Gamepad`): MENU Settings, B Grenade, d-pad badges, the whole status row. **Touch** (`Device Touch`): cards bottom centre, no key row, no name, status = "3ms 15 FPS" x1.5.
- Script errors in the run's log: 0.
- Found live and fixed: on touch the moved kill counter sat on the kill feed's top row: the feed's `TouchPosition` moved 45 px down with it (old value kept in `TouchPositionV3`). The network then dropped (11:32:52Z), Team Create disconnected and Studio closed the place.
- **Run 4 (21:1xZ, after the user reopened WIP):** every pushed script matched its checksum and the template was still FinalV4 with the feed move, so nothing was lost in the disconnect. Touch: the kill counter ends 38.8 px (in a 640 px tall window) above the kill feed's box, the same gap as before the counter moved; status row "3ms 15 FPS" above the counter (`captures/live_touch_after_fix.jpg`).
- Run while Studio's editor camera was looking straight down, the 2 CombatTextScreen "Pop look" specs fail (they read the Edit camera); with a level camera Hud/ is 634 / 0 / 3.

Captures: `captures/live_cards_status.jpg`, `live_band_landing.jpg`, `live_band_stack.jpg`, `live_streak_line.jpg`, `live_time_callout.jpg`, `live_gamepad.jpg`, `live_touch_before_fix.jpg`, `live_touch_after_fix.jpg`, off-screen `check/*.png`.

## Giggle (2026-11-10)
> "With the Notification/Announcement Frame add a little giggle tween animation to it when it pops up to make it look a
> little bit better"

- **What it does:** as a band row hits (the moment it reaches its biggest size), it wobbles quickly left and right and
  settles. Each wobble is smaller than the last, it swells a little (up to x1.05) at each tilt, and it is still again 0.75 s
  later. It runs on top of the existing landing, bursts, flash and shine.
  - Numbers: `Announce.Splat.Giggle` = Length 0.75 s, Hz 5, Turn 7.5° either way, Grow 0.08, Ease 0.05 s (first
    built with Turn 4.5° / Grow 0.05; see "Bigger giggle" below).
  - Curve: `Announce.giggle(t)` = Turn * sin(2π·Hz·t) * (1 - t/Length)² (eased in over 0.05 s). A long row turns less, as
    its landing does.
- **When:** every band row: kill / streak / first / flag lines and the time and notification call-outs. A chain take-over
  (DOUBLE -> TRIPLE SPLAT) giggles it again, starting with the ends' new burst. No giggle under reduced motion (the
  game-wide FullMotion rule still applies) and none on the old slash look.
- **Switch:** `Screen.Announce` attribute `Giggle` (set true on the live template). False turns it off; missing = on.
  The full HUD rollback (`rollback.lua`) is unchanged.
- **Code:** `Final.Announce` 114683 / 3985839286 -> 117264 / 3975145262, 15 `multi_edit` hunks
  (`giggle/edit_giggle.py`, `giggle/code/Announce.lua.hunks.json`; `giggle/before/` = the 11-09 source). Changes:
  - `Announce.Splat.Giggle`, `Announce.giggle`, the `Giggle` switch;
  - `drawRow` adds the turn to the row's rotation and the swell to its PlateScale;
  - `Inspect()` reports `Giggle` and each row's `Giggle` degrees;
  - `bakeSplat` sets the attribute.
- **Spec:** `GameplayShowcase.spec` 26958 / 886872211 -> 30291 / 2769494439 (`giggle/edit_spec.py`, `giggle/specs/splice.lua`).
  Two new cases:
  - the curve: none before the hit, after it or reduced; each wobble smaller, never past Turn, never below x1;
  - a row on the FinalV4 template next to one with `Giggle = false`, stepped together: a still row before the hit, both
    ways after it, the same tilt and size once it is over, again on a chain take-over, the switched-off row never
    giggling.
- **Tests:** Hud/GameplayShowcase 15 / 0, Hud/ 636 / 0 / 3 (level Edit camera), UIKit/ 145 / 0 / 1, CrossPlatform/ 92 / 0 / 1.
- **Live check** (TDM vs bots, Studio trip, 2026-11-10 ~21:30Z):
  - TRIPLE SPLAT tilt, frame by frame: -22.2° (landing) ... -6.9° (hit) -> -3.2 -> -6.4 -> -7.2 -> -2.7 -> -5.0 -> -5.1
    -> -3.5 -> -4.6 -> -4.2 -> rest -4.24°, the size peaking at x1.133.
  - "1 MINUTE LEFT!" giggled the same way.
  - 0 client and 0 server errors.
  - Studio ran at ~14 fps (its own frame rate, as in the earlier runs), so it showed about 3 frames per wobble there; at
    60 fps it is smooth. Capture: `captures/live_giggle_band.jpg` (the band after its giggle; a still can't show the
    wobble).

### Bigger giggle (2026-11-10, evening)
> "Make the giggle a bit bigger"

- **Change:** `Announce.Splat.Giggle` Turn 4.5° -> 7.5° and Grow 0.05 -> 0.08 (about 1.65x). Length, speed (5 Hz) and
  ease are unchanged, so it still settles in the same 0.75 s. One `multi_edit` hunk; the old numbers are in the line
  comments. `Final.Announce` 117264 / 3975145262 -> 117333 / 1286145070 (`giggle/bigger/`: before + after copies).
- **To go back:** put Turn 4.5 / Grow 0.05 back in `Announce.Splat.Giggle` (or set `Giggle = false` for none at all).
- **Specs** need no change (they read Turn / Grow from the module): Hud/GameplayShowcase 15 / 0. Hud/ 634 / 2 / 3: the
  2 failures are the paused weapon-inspect build's, not this change. The live KeyBar now shows `V Inspect`
  (`InspectBtn`, `LastPill = Inspect`, `reference/weapon_inspect/build/hud/CHANGES.md`) where the FinalHud and
  GameplayHUDNew "4 key hints" specs still expect `LobbyBtn` shown.
- **Live check** (TDM vs bots, Studio trip, ~01:35Z 11-11): TRIPLE SPLAT tilt -22.2° (landing) ... -6.9° (hit) ->
  +0.2 -> -8.8 -> -6.7 -> -1.4 -> -6.0 -> -5.0 -> -3.1 -> -4.7 -> -4.2 -> rest -4.24° by 1.1 s; size peak x1.161
  (was x1.133). About ±4.5° on screen at Studio's 14 fps (was about ±3°). The band stays clear of the top 10 and the
  screen edges at its widest tilt. 0 script errors on client and server. Capture: `captures/live_giggle_bigger.jpg`
  (mid-wobble).

## Not done / open
- Not published.
- City name in the status row needs a geo-IP service (D9).
