# Device check: XP Feed + NewCrossHair (10-27 polish)

2026-10-27, devicecheck session for the polish lead. Read-only: I edited no script, spec or template, and started or
stopped no playtest. Everything I made in Studio was non-Archivable and is gone: StarterGui holds only `UI`, and
`_G.DeviceCheck` is cleared.

**Final run (19:5x, after the lead's P1 + P3 fix and the live swap at 23:04Z).** Studio `87a4f889-…`. Template:
`UI.GameplayHUDScreen` (Version FinalV2; XPFeed y 792.04 / 1080, DesignBottom 809.8). Code:

| Script | Bytes / checksum |
|---|---|
| MatchHud.Screens.CrosshairRig | 112704 / 1398296116 |
| GameplayHUDNew.Final | 36534 / 998270947 |
| Final.XPFeed | **46080 / 2744563112** (the touch raise × screenH/1080/k) |
| Final.Coins | 87389 / 3433801882 |
| Final.Goo | 21686 / 255739928 |

The interim run (18:2x-18:4x) was on mid-push code (CrosshairRig 110234, XPFeed 45376) and the FinalV2 draft. Its
numbers appear below only as "before".

**Files here:**
- `probe.lua`: the 11-size layout probe (step 1). Its interim raw output is in `probe_out.txt`.
- `preview_driver.lua`: the real-binder preview (step 2). Paste it once, then `_G.DeviceCheck.Run{ Device, Pose }`;
  `.Batch` / `.Measure` / `.XP` / `.Close` are also there.
- `captures/`: 18 JPGs.

Both scripts find FinalV2 in Drafts or live.

## Verdict

- **Nothing overlaps on any shape, at rest or while things move.** I checked 11 sizes with the probe, and 5 devices ×
  6 poses plus 22 extra checks on the real binders.
- **P1 is fixed.** When the special or grenade comes off cooldown, the ×1.3 icon stamp now clears the newest XP line by
  **+4.6 design px** (desktop) and **+4.3** (touch) on 16:9 and wider screens. Before the fix it overlapped by 3.4 / 3.7.
- **P3 is fixed.** The touch XP Feed now rises exactly with the ability row on every shape. Touch and desktop gaps match:
  tablet 42.0 / 42.3, iPad 4:3 57.6 / 58.0, Steam Deck 22.0 / 22.3. Before, Steam Deck touch had only 2.2.
- **P2 now has slack.** At rest the newest line clears the ability art by 15.1-18.0 design px (was 7.1-10). During its
  entrance stamp it clears by 8.4-8.6 (was 0.3-0.6).
- **P4 stays, as the lead decided (D29).** On an 844 × 390 phone the XP text is 8 px, in proportion with the rest of the HUD.
- **Still open, outside the polish:** the pre-existing touch issues O1-O3. Plus one thing to watch in the live playtest:
  the grenade icon came up blank in 2 of the 18 previews.

## 1. Layout probe (`probe.lua`, Edit mode, 11 sizes), after the fix

How it works:
- It copies the live FinalV2 `Screen` at the import checker's 11 sizes, in an off-screen box (the box = the device's safe area).
- XP lines are placed the way `Final.XPFeed` places them: centre x 945.65, the newest line at DesignBottom (809.8),
  35.5 px steps up, in the feed's own scale.
- Each line is checked as three parts: the Icon (37 × 36), the Blot (its alpha box), the Words box. Line widths tried:
  the template's 257.28, and the real centred widths of the widest (228.5) and narrowest (157.0) lines.
- The ability icons are measured by their art (EditableImage alpha > 20), not their oversized image boxes.
- "Entrance" adds a line's entrance extremes: the icon ×1.6, the blot ×1.12, and the exit's 10 px rise.
- "Ready ×1.3" stamps the X and G icons as GameplayHUDNew does; Z is SOON and never stamps.
- **Touch:**
  - the abilities move to (0.5, 0.79) and the cards to (0.5, 0.925);
  - the pill rises 120/1080;
  - Minimap and KillFeed go to their TouchPosition;
  - the controls come from `MobileController.TouchLayout.compute`;
  - the XP raise is TouchDY × the screen height (what the binder now does).

The gaps below are in **design px** (screen px = design × k); a negative gap is an overlap.

| Size | k | Abilities box | Ability art, rest | Ability art, XP entrance | Ready ×1.3 (template estimate) | Crosshair box | Pill | Gun cards | Touch: ability art | Touch: XP entrance | Touch: crosshair box (entrance) | Touch: cards | Touch: nearest control |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| iPhone SE 667×375 | 0.347 | 54.2 | 17.9 | 8.6 | −0.4 | 43.3 | 587.6 | 204.6 | 17.6 | 8.3 | −2.1 | 200.0 | BOMB 250.3 |
| iPhone 15 safe 734×372 | 0.344 | 54.2 | 17.9 | 8.6 | −0.4 | 43.3 | 678.2 | 277.8 | 17.6 | 8.4 | −2.1 | 200.0 | BOMB 288.4 |
| Android 20:9 844×390 | 0.361 | 54.2 | 17.9 | 8.6 | −0.4 | 43.3 | 767.2 | 349.6 | 17.6 | 8.4 | −2.1 | 200.0 | BOMB 348.3 |
| iPad 4:3 1024×768 | 0.533 | 107.6 | 71.3 | 62.0 | 53.0 | 127.3 | 587.2 | 212.6 | 71.0 | 61.7 | 49.0 | 269.0 | BOMB 276.9 |
| iPad Air 1180×820 | 0.615 | 91.9 | 55.6 | 46.3 | 37.3 | 102.6 | 587.2 | 204.3 | 55.3 | 46.0 | 34.0 | 248.7 | BOMB 282.2 |
| Console 720p 1280×720 | 0.667 | 54.2 | 17.9 | 8.6 | −0.4 | 43.3 | 587.2 | 204.3 | 17.6 | 8.4 | −2.1 | 200.0 | BOMB 314.2 |
| Steam Deck 1280×800 | 0.667 | 72.0 | 35.7 | 26.4 | 17.4 | 71.3 | 587.2 | 204.3 | 35.4 | 26.1 | 14.9 | 223.0 | BOMB 321.8 |
| PC 1080p 1920×1080 | 1.000 | 54.2 | 17.9 | 8.6 | −0.4 | 43.3 | 587.2 | 204.3 | 17.6 | 8.4 | −2.1 | 200.0 | SETTINGS 453.6 |
| 21:9 2560×1080 | 1.000 | 54.2 | 17.9 | 8.6 | −0.4 | 43.3 | 863.4 | 427.2 | 17.6 | 8.4 | −2.1 | 200.0 | SETTINGS 703.1 |
| Ultrawide 3440×1440 | 1.333 | 54.2 | 17.9 | 8.6 | −0.4 | 43.3 | 872.0 | 434.2 | 17.6 | 8.4 | −2.1 | 200.0 | SETTINGS 711.8 |
| 4K 3840×2160 | 2.000 | 54.2 | 17.9 | 8.6 | −0.4 | 43.3 | 587.2 | 204.3 | 17.6 | 8.4 | −2.1 | 200.0 | SETTINGS 453.6 |

Before the fix, at 16:9: ability art at rest 9.9, XP entrance 0.6, touch ability art 9.6 (iPad 4:3 27.4, Steam Deck
15.5 as the binder did it then).

Three columns are box-level estimates, not overlaps on the real binders:
- **Ready ×1.3 (−0.4):** it assumes the template line, whose blot sits 31 px further left than on a real, centred line.
  The real-binder measurement in section 2 is **+4.6** (desktop) / **+4.3** (touch).
- **Touch crosshair box (−2.1):** a line at its entrance, plus the 10 px exit rise, against the empty bottom of the
  200 × 200 Crosshair box. The real NewCrossHair parts end at y 608.6; on the real binders the touch lines stay
  48.9-88.1 design px from them (22.4 with the squid tilt).
- **SpecialPrompt:** its touch box overlaps the touch stack, but that pill is never shown on a Design = "Final" HUD, so
  it is left out.

## 2. Edit-mode preview with the real binders (`preview_driver.lua`), after the fix

**How it ran:**
- Each run uses a non-Archivable copy of the live FinalV2. Its `Screen` and `Overlays` frames are set to the device's
  shape, fitted into the 1464 × 721 viewport. The HUD is all Scale, so the layout is the device's own; only pixel size
  changes.
- It binds the real `GameplayScreen` (CrosshairRig "New") and `GameplayHUDNew` (Final > XPFeed) through FreshRequire.
- The data is a fake 8 v 8 TDM Store: lime, Ink AK / Pistol / Grenade, Tidal Slam.
- A fixed 60 Hz clock is stepped through each pose.
- Gaps are measured on the real parts (each `Line_n`'s Icon / Blot / BlotRim / Words.Shade / Text) against the ability
  art and every drawn NewCrossHair part, in design px.

| Device (drawn at) | Splat: XP vs ability art | Touch: XP vs ability art / crosshair / nearest control | Gamepad: XP vs ability art | Crosshair parts at rest (design box) |
|---|---|---|---|---|
| phone 844×390 (×1.00) | 16.2 (was 8.2) | 17.3 (was 9.3) / 61.7 / 360.9 BOMB | 17.6 (was 9.6) | ±189.5 × ±68.5 |
| tablet 1180×820 (×0.83) | 53.6 | **55.3** (was 22.1) / 88.1 / 312.9 | 55.6 | same |
| console 1280×720 (×0.95) | 15.1 (was 7.1) | 17.3 / 67.8 / 332.4 | 17.5 | same |
| pc 1920×1080 (×0.63) | 15.1 (was 7.1) | 17.3 / 67.8 / 530.1 | 17.5 | same |
| ultrawide 2560×1080 (×0.56) | 16.2 (was 8.2) | 17.7 / 65.6 / 848.0 | 18.0 | same |

The NewCrossHair, by pose (`Inspect().New`). It is the same on every device and is centred:

| Pose | What it showed |
|---|---|
| rest | K 1.000, ring at 48 %; the arc hidden while idle |
| fire | K 1.114, dot ×1.25, ring ×1.03; the arc shows; parts ±209.6 × ±75 |
| splat | Diamond 1, ring ×1.11 at 100 %, ink burst + 8 droplets |
| Ink Form | alpha 0.3, K 1.134, tilted 20° (±222.8 × ±140.8); the ink arc at full strength, turned with it |

The XP Feed by pose: newest at the bottom; a phone keeps 2 lines (DY −98.8 at 16:9); 4 lines elsewhere. The splat
shows Kill / Headshot / Dominating (widths 171 / 232 / 249). The gamepad pose shows Kill / Headshot / Assist with pad
hints.

**P1 and P3 checks, after the fix** (design px):

| Check | phone | tablet 1180×820 | iPad 4:3 | Steam Deck 16:10 | console / PC / ultrawide |
|---|---|---|---|---|---|
| Special + grenade off cooldown with three lines up (first ready frame): desktop / touch | **4.6 / 4.3** (was −3.4 / −3.7) | 42.3 / 42.0 (was 32.4 / 8.8) | 58.0 / 57.6 (was 47.3 / 14.0) | 22.3 / **22.0** (was 13.4 / 2.2) | **4.6 / 4.3** |
| Touch + Ink Form, two lines up, the tilted parts vs the lines: swim right / left | 55.1 / 22.4 | 57.2 / 52.4 | 72.4 / 60.0 | 59.8 / 33.3 | — |

Text size from the XP Feed's own `TextPx` (`math.round(21.5 × k)`): phone 844×390 = **8 px**, tablet = 13, console
720p = 14, PC / 21:9 = 22, 4K = 43.

## 3. Problems found

**P1. An ability's ready stamp overlapped the newest XP line. FIXED by the lead**
- Before: when the special (X) or grenade (G) came off cooldown with XP lines up, GameplayHUDNew's ×1.3 icon stamp
  overlapped the newest line by −3.4 design px (desktop) / −3.7 (touch) on 16:9 and wider.
- The lead's fix: DesignBottom 817.8 → 809.8 and XPFeed y 800.04 → 792.04.
- Now: **+4.6 / +4.3** at 16:9 and wider. Tablets are 42-58 clear, Steam Deck 22.

**P2. No slack between the newest line and the ability art. Resolved by the same 8 px**
- Rest: 15.1-18.0 design px at 16:9 and wider (was 7.1-10).
- A line's own ×1.6 icon entrance: 8.4-8.6 (was 0.3-0.6).

**P3. On 4:3 / 16:10 touch the XP Feed rose less than the ability row. FIXED by the lead**
- The fix: `Final.XPFeed` now converts the touch raise from the screen height, `TouchDY × (screenH / 1080) / k`.
- The feed now rises exactly with the ability row: touch and desktop gaps are equal on every shape (tablet 55.3 touch,
  was 22.1; Steam Deck ready stamp 22.0, was 2.2).
- 16:9 and wider are unchanged.

**P4. Phone legibility. The lead kept it (D29: proportional by design)**
- On an 844 × 390 phone the XP words are 8 px and the icons about 13 px.
- NewCrossHair on the phone: the ring is 21 px across with a 0.7 px stroke at 48 %, the lines are 6.4 × 1.8 px, the dot is 3 px.

**To watch in the live playtest: a blank grenade icon** (GameplayHUDNew's G slot, not polish code)
- In 2 of the 18 previews (`pc_rest.jpg`, `ultrawide_splat.jpg`) the G ability showed only its "Ink Grenade" label,
  with no grenade model picture. The other 16 show it.
- Most likely the WeaponIcon model picture loading late in a freshly bound preview. Worth a glance at match start live.

**Not from the polish: the touch layout before it** (by eye, in `phone_touch.jpg` / `tablet_touch.jpg`; for the user as follow-ups)
- **O1.** The Version label ("v1140 (BETA) • ms") sits under the touch gun cards at `TouchSlots`. It has no touch spot;
  the plan's phone still moved it under the HP bar.
- **O2.** The move stick's resting ring touches the HP bar's top edge on the 844 × 390 phone. On the 1180 × 820 tablet
  it crosses the HP bar: the stick scale is 0.72 there, so its 250-unit ring reaches y ≈ 766 of 820.
- **O3.** On phones the touch ability row (0.79) sits right on the gun-card row (0.925): the held card's top touches the plates.

**Preview artefacts, not bugs:**
- the clock caught mid-roll (`phone_fire.jpg`, `*_gamepad.jpg`, `tablet_touch.jpg`);
- the pill shows 0 / 6 (the fake store has no balance);
- XP droplets (XP2) still falling over the ability icons in the splat captures;
- the touch-control circles in the touch captures are my overlay, drawn from `TouchLayout.compute` at their real spots.

## 4. Captures (`captures/`, all on the final code and the live FinalV2, 19:57-19:59)

The label above each box names the device, its real size, the pose and the drawn scale.

| Device | rest | fire | splat | Ink Form | touch | gamepad |
|---|---|---|---|---|---|---|
| phone 844×390 (×1.00) | phone_rest | phone_fire | phone_splat | phone_squid | phone_touch | phone_gamepad |
| tablet 1180×820 (×0.83) | — | — | tablet_splat | tablet_squid | tablet_touch | — |
| console 1280×720 (×0.95) | — | — | console_splat | console_squid | — | console_gamepad |
| pc 1920×1080 (×0.63) | pc_rest | — | pc_splat | pc_squid | — | pc_gamepad |
| ultrawide 2560×1080 (×0.56) | — | — | ultrawide_splat | ultrawide_squid | — | — |

That is the lead's 13 captures plus the 5 other phone poses, retaken on the final code: 18 files. "—" poses were
measured (section 2) but not captured.
