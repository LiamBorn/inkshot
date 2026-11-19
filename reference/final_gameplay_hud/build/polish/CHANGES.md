# 10-27 polish build: XP Feed + NewCrossHair (lead record)

> "Studio is open, go with the recommendations and make it live 1. make sure to import it from figma first into studio
> 2. Make sure its scaled for all devices Mobile, Console, and PC" — then "open multiple chats/worktrees to speed this up"

Plan: `reference/final_gameplay_hud/PLAN.md` §16 (XP1-XP9, H1-H11), decisions **D31-D42 all ★** (built as recommended).
Contract: `CONTRACT.md`. Pieces: `import/` (lead), `crosshair/` and `xpfeed/` (two background helpers), `devicecheck/`
(chat "Polish HUD device checks"), `playtest/` (chat "Polish HUD live playtest prep").

## Status
- [x] Figma import into Drafts (`import/README.md`): `StarterGui.UI.Drafts.NewPolishedHUDScreen_Import`, 11 sizes,
      0.00 px, every picture uploaded; the two icons Figma doesn't draw (D35) drawn on the import page and kept in Figma
      (frame `1348:38`).
- [x] Template draft `StarterGui.UI.Drafts.GameplayHUDScreen_FinalV2` (`template_v2.lua` 6905 / 2633203780):
      Version FinalV2, `Screen.XPFeed` (+ `Templates.Line`), Crosshair `CrosshairStyle = "New"`, CoinFeed `Style = "XP"`.
- [x] NewCrossHair code (crosshair piece, `crosshair/CHANGES.md`), XP Feed code (xpfeed piece, `xpfeed/CHANGES.md`),
      every pushed file re-checked by the lead in Studio (checksums below).
- [x] Found on the way and fixed: `Final.Goo` Fx dropped every droplet stepped in its spray's own frame (the Points
      splats' S2 spray never showed in game).
- [x] Device checks (`devicecheck/REPORT.md`, chat "Polish HUD device checks"): 11 sizes measured, nothing overlaps at
      rest. Two findings fixed by the lead before the swap (`lead/apply_fix.lua` 2928 / 840222264, 23:0xZ):
      - **P1** an ability's ×1.3 ready stamp overlapped the newest XP line by 3.4-3.7 design px → the feed's newest line
        8 px higher (template `Screen.XPFeed` y 800.04 → **792.04**, `DesignBottom` 817.8 → **809.8**);
      - **P3** on 4:3 / 16:10 touch screens the feed rose less than the touch ability row → `Final.XPFeed` turns
        `TouchDY` by the Screen's height (`dy = TouchDY × (screenH / 1080) / k`), so it rides up with
        `TouchAbilities` (0.5, 0.79) on every shape.
      P4 (8 px words on an 844 × 390 phone) kept: the whole Final HUD runs at the phone's height scale (D29).
- [x] **Swapped live 2026-10-27 23:04Z** (`swap.lua` 2110 / 1455801020): the old live template (Version FinalV1) →
      `StarterGui.UI.Drafts.GameplayHUDScreen_FinalV1`; `Drafts.GameplayHUDScreen_FinalV2` → `UI.GameplayHUDScreen`
      (Version FinalV2, Crosshair New, CoinFeed Style XP, XPFeed DesignBottom 809.8). Rollback `rollback.lua`
      2111 / 617995039.
- [x] Full suite after the swap (23:05-23:08Z, Studio not drawing: the Mac screen was locked): **6774 passed, 9 failed,
      95 skipped**. Two failures were the swap's, a measuring artifact, and are fixed (CrossPlatform/TouchLayout, below);
      one is the known TestingMap validation; six are motion-timing specs that need Studio drawing (Lobby/LobbyDrips,
      Lobby/LobbySpawnShine ×2, UIKit/UiFx ×2, UIKit/UiFxOoze: a sweep that never starts, a scale that never settles;
      none touches the HUD). Re-run with Studio drawing (23:14-23:15Z): LobbyDrips 2/0, LobbySpawnShine 4/0, UiFx
      36/0, UiFxOoze 10/0. So the suite is clean apart from the known TestingMap validation.
- [~] Live playtest (`playtest/STEPS.md`; captures in `captures/`). Mostly done, 4 checks left.
      - **23:16-23:22Z, cut short by the Mac locking:** E0 pre-flight passed (FinalV2 live, Crosshair New, CoinFeed XP,
        every checksum as above, no leftovers), and the TDM join worked. Then Studio drew 0 frames, so MatchHud.Step
        stopped (`HudAllowed` stuck false, the lobby's rotation kept, no NewCrossHair) and every capture timed out.
      - **23:31-23:45Z, Team Deathmatch on the match server** (the client's `_G` keeps the snippets' helpers between
        calls, so each block went in short; the runner loaded over HTTP). Seen live:
        - **H1** the first land, frozen at 0.155: ring drawing, lines flying in from ×1.6 in order (`polish_01_land`);
        - the HUD = the FinalV2 copy: XP Feed built from the template (bottom 809.8), the ink arc at its drawn offset
          (+19.9, +3.1), `HudAllowed` true, no HUD errors;
        - **H2** bloom after 5 shots: K 1.062, dot ×1.25, ring ×1.03, lines at (±188, ±59); back to rest after
          (`polish_02_bloom`);
        - **H5** the splat diamond: red, lines at (±52, ±52) framing the ring and the arc, ring ×1.15, 1 team-ink burst,
          8 droplets (`polish_03_diamond`; the scripted 30 body hit splatted a 1-HP bot);
        - **H4** headshot: gold, dot popped (`polish_04_gold`);
        - **XP lines** "[+5 Coins] Kill" then "[+3 Coins] Assist" (a teammate splatted the bot I hit), newest at 809.8,
          the older 35.5 up; 3 coins flying from the line to the currency pill (`polish_05_kill_assist`,
          `polish_07_coins`);
        - **streak run** (2 head-hit splats → Dominating): the 5th line pushed the oldest out, leaving 4 (Headshot 3 /
          Kill 5 / Headshot 3 / Dominating 5) at 703.3 / 738.8 / 774.3 / 809.8. Dominating and Headshot caught mid
          count-up in gold (0.96 / 0.45), crown icon, ink blot under the newest; coins to the pill, which counted up in
          gold 137,186 → 137,202 (`polish_10_dominating`, `polish_11_stack`);
        - **H7** aiming: K 0.5, lines at (±88, ±28), ring ×0.85; released back to rest (`polish_14_aim`).
      - **Not seen live:** the white body-hit pinch (that hit was a splat); a line mid-leave (XP6, the lines had gone
        by the freeze); the assist badge pop. Fixed spec timings cover all three (Hud/CrosshairNew,
        Hud/FinalXPFeed).
      - **23:44:42Z Studio lost its Team Create connection** ("Lost connection to the game server", 277). It saved
        `~/Library/Application Support/Roblox/RobloxStudio/AutoSaves/116196356143708_AutoRecovery_7.rbxl`, stopped Play
        and closed the place, mid weapon-switch check. Lock released 23:47Z.
      - **After the reconnect (23:51Z, new studio id `87a4f889-…`):** all 9 pushed scripts / specs match their
        checksums, the live template is still FinalV2 (Crosshair New, CoinFeed XP, XPFeed y 792.04 / bottom 809.8),
        FinalV1 is parked, and there are no leftovers.
      - **00:03-00:10Z, the last checks, all passed** (the user unlocked the Mac; captures `polish_16`-`polish_19`):
        - **H3** switch to the pistol: lines at its rest 0.85 (±150, ±48); back to the rifle at 1.0. The shrink frames
          weren't caught (that call timed out).
        - **H8** Ink Form: tilt 20 → the ink arc 20 (`ArcTilt` = `Tilt`), the rest dimmed to 0.30, K 1.08. Strafing the
          other way snapped both to −20, and popping out eased upright. With ink spent the arc shows at full strength,
          tilted with the crosshair (`polish_17b_squid_arc`).
        - **XP9** touch: Phone true, MaxLines 2, DY −98.8 (TouchDY × screenH / 1080 / k on this 16:9+ viewport); only
          the newest 2 lines (Kill 711.0, Headshot 675.5), the pill raised (`polish_19_touch`).
        - **Gamepad**: DY 0, MaxLines 4, the PC spot, 4 lines Kill / Dominating / Headshot / Kill. The match's FINISH!
          splash covered that capture; the device check's `console_gamepad.jpg` shows the pad layout.
        - Cleanup: Device back to nil, no keys or buttons held, runner removed, Play stopped, lock released 00:10Z.
      - Side effect: the Studio test profile (`InkwaveProfiles_Studio`) gained coins (137,183 → 137,326) and XP from the
        scripted splats. Live profiles are untouched.
- [x] Device captures (the device check session, 23:53-00:00Z): pc rest / splat / squid / gamepad, console splat /
      squid / gamepad, tablet splat / squid / touch, ultrawide splat / squid, phone gamepad, plus the 5 phone poses
      retaken on the final code (18), in `devicecheck/captures/`. **Post-fix measurements** (real binders, studio
      `87a4f889-…`, `devicecheck/REPORT.md`):
      - P1 fixed: the ready stamp clears the newest XP line by +4.6 desktop / +4.3 touch design px at 16:9+ (was
        −3.4 / −3.7); tablet 42, iPad 4:3 58, Steam Deck 22.
      - P3 fixed: the touch rise matches the ability row on every shape (tablet 55.3 vs desktop 53.6, was 22.1; Deck
        ready-touch 22.0, was 2.2).
      - At rest, the newest line clears the ability art by 15.1-18.0 design px (was 7-10), and by 8.6 during its ×1.6
        entrance (was 0.6). Touch: nearest control ≥ 250, touch + Ink Form tilt ≥ 22.4, XP vs crosshair parts ≥ 48.9.
        At 11 sizes nothing overlaps (the only negatives are box-level template estimates; the real parts are clear).
      - Watch live: the G grenade icon came up blank in 2 of 18 previews (pc_rest, ultrawide_splat), likely
        GameplayHUDNew's WeaponIcon model loading late on a fresh bind (not polish code). It drew normally in every
        live playtest capture.
- [ ] (User, 2026-10-27, during the playtest) "delete and remove anything that isn't part of the new HUD": a separate
      session, "Remove old Gameplay HUD UI and scripts" (`local_53232155-…`), lists the old gameplay-HUD templates /
      imports / dead scripts with evidence, backs them up and sends the list to the lead before deleting. Its record
      is `reference/final_gameplay_hud/build/cleanup/CHANGES.md`. Deleting `Drafts.GameplayHUDScreen_FinalV1` ends
      this build's template rollback (`rollback.lua`).
- [ ] The device captures (tablet / console / PC / ultrawide; the phone ones are done; `devicecheck/REPORT.md` §4):
      also need Studio drawing.

## Decisions → what's live
| # | ★ pick | Live in WIP |
|---|---|---|
| D31 | The XP Feed replaces the coin line; the bottom-left kill feed stays | CoinFeed `Style = "XP"`: Final.Coins draws no orange line; `Final.XPFeed` draws the lines; the kill feed is unchanged |
| D32 | Raised so its newest line clears the ability icons | Raised 68 px (60 + the device check's 8): newest line centre y 809.8 design px |
| D33 | Newest at the bottom, older lines step up | `LineStep` 35.5, a spring 900/48, a new line 0.1 s after the step (`Clear`) |
| D34 | Today's payouts | +5 Kill, +3 Headshot, +5 Dominating, +3 Assist (from KillRewards) |
| D35 | A crown and a skull with a + badge | Drawn in Figma beside the frame (`1348:38`), uploaded: `Icon_Dominating`, `Icon_Assist` |
| D36 | Gold while counting, then white | The count-up (≈0.25 s) colours the number gold (RichText, the shadow copy too), then the drawn white |
| D37 | A blot of your ink + 4 droplets, no drips | `Blot` + `BlotRim` under each icon, tinted to the team ink; the droplets from Final.Goo |
| D38 | NewCrossHair on every gun | `CrosshairStyle = "New"`: every class, with per-class rest (pistol 0.85, SMG 1.1, shotgun 1.3) and kick; sniper charge / RPG re-arm fill the ring |
| D39 | The lines move and flash on hits | Pinch on a hit (white), gold + dot ×1.7 on a headshot, the red splat diamond (±52 px, clear of the ink arc) + team-ink burst |
| D40 | Aiming: lines in to half, ring ×0.85 | `Weapon:IsZoomed()` → K = rest × 0.5 (never under 0.45), ring ×0.85 |
| D41 | Today's squid rule; the ink arc turns with it | Ink Form dims to 30 %, lines out a little, 20° tilt toward the swim; the arc at its drawn spot turns with it at full strength |
| D42 | Switches | `CrosshairStyle` "New" / "Rig" / "Classic"; CoinFeed `Style` "XP" / "Goo"; whole-template rollback `rollback.lua` |

## Code (bytes checksum, `(h*31+byte) % 2^32`; before = `before/`, after = the pieces' `after/` + `after/Goo.lua`)
| Script | Before | After | By |
|---|---|---|---|
| `MatchHud.Screens.CrosshairRig` | 80150 2054044846 | 112704 1398296116 | crosshair |
| `Shared.Config.CrosshairConfig` | 15610 3619421187 | 22341 3293813074 | crosshair |
| `GameplayHUDNew.Final` | 35060 2937090382 | 36534 998270947 | xpfeed |
| `GameplayHUDNew.Final.Coins` | 83189 568390642 | 87389 3433801882 | xpfeed |
| `GameplayHUDNew.Final.XPFeed` (new) | — | 45383 3879322386 → **46080 2744563112** | xpfeed, then lead (P1 / P3, `lead/XPFeed.lua`) |
| `GameplayHUDNew.Final.Goo` | 21356 4041382628 | 21686 255739928 | lead (droplet fix) |
| `Tests.Hud.CrosshairNew.spec` (new) | — | 42647 358391063 | crosshair |
| `Tests.Hud.CrosshairRig.spec` | 76728 808432163 | 76951 3387523851 | crosshair |
| `Tests.Hud.FinalXPFeed.spec` (new) | — | 49567 1457021290 → **49946 3696720952** | xpfeed, then lead (bottom 809.8; XP9 expects the height-scaled touch rise, `lead/FinalXPFeed.spec.lua`) |
| `Tests.Hud.FinalCoins.spec` | 50205 3184657767 | 50460 3560883563 | xpfeed |
| `Tests.Hud.FinalHud.spec` | 29625 58613765 | 29866 1613716566 | xpfeed |
| `Tests.CrossPlatform.TouchLayout.spec` | 54044 2167746541 | 56118 2249742761 | lead (`lead/edit_touchlayout.py`: the rig at its drawn size; + the parked FinalV1) |

## Checks
- Specs before the swap (lead run, 2026-10-27 22:47-22:49Z): FinalXPFeed 18/0, FinalCoins 26/0, FinalHud 7/0,
  FinalAnnounce 28/0, FinalRoster 20/0, GameplayHUDNew 18/0, CrosshairNew 17/0, CrosshairRig 43/0, HudPolish 22/0,
  CrosshairSettings 19/0 (218 passed, 0 failed). The Goo fix checked in Edit mode: 12 droplets sprayed and stepped in the
  same frame → 12 kept, 12 visible 0.1 s later, 0 left after 1.5 s.
- After the P1 / P3 fix (23:01-23:03Z): FinalHud 7/0; FinalXPFeed first 16/2 (the spec still had the old bottom 782.3
  and a flat touch DY), then 18/0 once the spec followed (`lead/FinalXPFeed.spec.lua`).
- **CrossPlatform/TouchLayout after the swap** (2 failures, "INSPECT / Melee / BoardButton / EmoteButton / Slide x
  Crosshair" on phones and portrait screens): the spec measures each HUD part with `HudGeometry.bounds`, which leaves
  UIScales out. CrosshairRig draws in a 200 px root that its `RigScale` (the Crosshair box's px / 200) shrinks to the box.
  The per-class rig stayed inside that root, so it never showed; NewCrossHair's spread lines sit past it (±177 rig px ×
  the rest, ±245 with the round store's shotgun at 1.3), so unscaled they measured 491 px wide on a 667 × 375 phone. As
  the game draws them they stay within ±85 px of the centre there. Fix (spec only, no game code): `drawnRig` sizes the
  copy's rig root to the box's width (Scale 1 + a width-dominant square constraint; every NewCrossHair part is in Scale
  of the root, the per-class rig's ten Offset parts can only measure larger); `hudTemplates` also checks the parked
  FinalV1 rollback. Re-run: **25 passed, 0 failed**.

## Rollback
- Everything: `rollback.lua` (UI.GameplayHUDScreen ↔ Drafts.GameplayHUDScreen_FinalV1); no code change needed (the
  parked FinalV1 has no XPFeed, no CoinFeed Style and CrosshairStyle "Rig", so the binders draw today's HUD).
- One part live: the crosshair box's `CrosshairStyle = "Rig"` (or `NewStyle = false` on the CrosshairRig module);
  CoinFeed `Style = "Goo"` (or absent) brings the orange line back.

**2026-10-28: most of this rollback is gone.** The user asked for all the old Gameplay UI and its scripts to be
removed (record `build/cleanup/STRIP.md`):
- **Template cleanup:** the parked `Drafts.GameplayHUDScreen_FinalV1` is now an `.rbxm` in `build/cleanup/backup/`.
  Put it back in Drafts before running `rollback.lua`.
- **Stage 3 (pushed 03:17Z):**
  - removed the orange coin line's code (`Final.Coins` 87389 / 3433801882 → 46748 / 4111127110);
  - removed the per-class crosshair rig's drawing (`CrosshairRig` 106957 / 2431458379 → 94142 / 751885590).
- So `CrosshairStyle = "Rig"` and `NewStyle = false` now draw NewCrossHair, and CoinFeed `Style` "Goo" / absent acts
  like "XP": pill + flying coins, no orange line.
- A FinalV1 rollback now shows FinalV1's layout with NewCrossHair and **no coin lines at all**, because FinalV1 has no
  XPFeed.
- `CrosshairStyle = "Classic"` (GameplayScreen's old Reticle + InkTank) was left for the cleanup's GameplayScreen stage.
- The live template's PolishNote, CoinFeed.StyleNote and Crosshair.CrosshairNote say this too (updated 03:19Z).
