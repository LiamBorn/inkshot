# Old HUD code strip: STRIP (2026-10-28)

The user (via the polish lead, 2026-10-28): "have the cleanup session strip the old code in stages, starting with the
safe part (delete the GameplayNew and AbilityBar scripts and their MatchHud wiring, the pill gauge), and make the
Settings crosshair preview show NewCrossHair. Specs and a quick playtest after each stage." The map is
`report/OLD_BRANCHES.md`; the earlier template cleanup is `CHANGES.md`. Every stage keeps its before / after copies in
`strip/<stage>/` (`before/`, `after/`, `edits/*.py` applied by `tools/patch_stage.py`, Studio snippets made by
`tools/gen_stage_lua.py`: `preview.lua` read-only seeded spec run, `push.lua` checksum-guarded push + deletions,
`run.lua` the real filters). Checksums are `(h*31+byte) % 2^32`. All times UTC.

The lead's rules for every stage: the filters (Hud, CrossPlatform, UIKit, Lobby, Quests, SuperJump, Settings) green with
Studio drawing; the live template unchanged (Version FinalV2, 1,074 descendants; 1,076 from stage 2 on, the lead's
baseline after its own template work); a quick playtest under the lock (TDM:
the HUD binds with Design Final / NewOn / XPFeed, no Inspect().Errors; the crosshair draws and blooms; 2 scripted splats
give XP lines + coins; the ability row cools down and comes back; the Settings preview); a short report. Stop and ask
before any step that changes what players see on the live HUD, touches the hidden V1 parts live code reads
(Crosshair.InkTank.Fill, Crosshair.Points.Label, Actions.ReloadKey.Keycap, ModeLabel) or fails specs unexplained.

## Stage 1: GameplayNew + AbilityBar out, the pill gauge out, the Settings preview draws NewCrossHair (DONE 01:51Z)

Pushed 01:43Z (checksum-guarded, `strip/stage1/push.lua`); the crosshair half was written by a helper on local copies
(`strip/stage1/CROSSHAIR_NOTES.md`: every change by line, the settings table, the spec changes), compiled and checked here.

### Deleted (each script's Source saved in `strip/stage1/predelete/` right before its Destroy)
| Script | Bytes / checksum | Why it could go |
|---|---|---|
| `MatchHud.Screens.GameplayNew` | 50515 / 3339071816 | the 10-14 binder: MatchHud bound it only on Layout "GameplayNew", which no template has |
| `MatchHud.Screens.AbilityBar` | 26748 / 611992985 | the V1 ability slots: on FinalV2 it built 0 slots (no Ability1Btn-3Btn); its only write, Abilities.Visible on a hidden HUD, GameplayHUDNew undid a frame later |
| `Tests.Hud.GameplayNew.spec` | 3440 / 3866778287 | its module is gone |

### Edited (before = live at 00:16 / my 00:58 push, re-checked at push time)
| Script | Before | After | What |
|---|---|---|---|
| `UIController.MatchHud` | 152025 / 2108705947 | 149188 / 2831466986 | GameplayNew: the require, the Layout "GameplayNew" bind branch, `gameplayNewCooldowns`, "GameplayNew" in the board-hook test. AbilityBar: the require, the slot field, its 2 Reset calls, `AbilityBar.new`, its Step block, `Inspect().Abilities`. Kept: the `screens.GameplayNew` SLOT (it holds the GameplayHUDNew binder since 10-16; Inspect().GameplayNew reads it) and `gameplayNewActions` (hudNewActions builds on it). |
| `MatchHud.HudKeycaps` | 21929 / 2607741112 | 21478 / 601634423 | 19 caps -> 13: the GameplayNew-only caps (Controls.EmoteBtn / SettingsBtn / SlideBtn / InspectBtn, KeyBar.ReloadBtn) and AbilityBar's Special cap out; the Slide fallback key out (no cap uses it). Kept: KeyBar.BoardBtn (the live Trythis key hints reuse it) and KeyBar.MeleeBtn (GameplayHUDNew's, a later stage). |
| `MatchHud.Screens.CrosshairRig` | 112704 / 1398296116 | 106957 / 2431458379 | the pill gauge (drop + bar) out: its parts, drawing, `gaugeStyle` / `applyGaugeStyle`, the module's GaugeStyle = "Pill" switch. Every box now draws the ink arc (GaugeStyle is no longer read); Inspect().Gauge.Style is always "Arc". Arc bubbles bit-identical. |
| `Shared.Config.CrosshairConfig` | 22341 / 3293813074 | 21424 / 1652560242 | the `Gauge` table, the pill's soft edges, Bubbles.DropShare / DropRise / Drift out; the low pulse rate moved to `Arc.Low.PulseRate` (9, unchanged) |
| `MatchHud.Screens.CrosshairPreview` | 9413 / 379652745 | 12822 / 841985850 | draws what the live template's `Screen.Crosshair` CrosshairStyle says (read via ScreenCloner.FindTemplates when made): "New" = NewCrossHair; "Rig" / none / "Classic" = the per-class rig; no template found = "New". SetStyle resets the rig first (on NewCrossHair the class only sets the lines' rest spread). |
| `Tests.Hud.CrosshairRig.spec` | 76802 / 3104507336 | 72198 / 314213626 | 2 pill-only cases out (the gauge's spot, pill bubbles under the squid tilt); 3 rewritten for the arc-only rig (GaugeStyle switch, bubble rise, GameplayScreen gauge); pill lines out of 5 more |
| `Tests.Hud.CrosshairSettings.spec` | 29437 / 2360355356 | 38208 / 191261911 | preview cases on NewCrossHair (a detached templates folder); + "follows the template's CrosshairStyle"; SetStyle split into a NewCrossHair and a per-class case |
| `Tests.Hud.HudCues.spec` | 32957 / 497038177 | 33052 / 1785517116 | `#HudKeycaps.Caps` 19 -> 13 |
| `Tests.Hud.GameplayHUDNew.spec` | 24141 / 299196756 | 24034 / 4064944273 | the GameplayNew require + its existence assert out |
| `Tests.SuperJump.Map.MapHint.spec` | 17266 / 2947626917 | 17213 / 3718660490 | the plate-row branch uses GameplayHUDNew.TouchSlots (GameplayNew.TouchSlots before) |
| `Tests.CrossPlatform.TouchLayout.spec` | 55173 / 3507539614 | 54820 / 3409609922 | the dead Layout "GameplayNew" branch out |

HudMotion is unchanged: `Shine` / `punch` still have users (GameplayScreen's old shines, HudCallouts' old countdown);
they go with those stages.

### Specs (Studio drawing: tween probe 1.00, viewport 1464 x 721)
| Filter | Before stage 1 (cleanup, 01:00) | Seeded preview (01:42) | After the push (01:44) |
|---|---|---|---|
| Hud/ | 607 / 0 / 3 | 605 / 0 / 3 | 605 / 0 / 3 |
| CrossPlatform/ | 92 / 0 / 1 | 92 / 0 / 1 | 92 / 0 / 1 |
| UIKit/ | 131 / 0 / 1 | 131 / 0 / 1 | 129 / 2 / 1, re-run alone 131 / 0 / 1 |
| Lobby/ | 497 / 0 / 0 | 497 / 0 / 0 | 497 / 0 / 0 |
| Quests/ | 88 / 0 / 1 | 88 / 0 / 1 | 88 / 0 / 1 |
| SuperJump/ | 133 / 0 / 2 | 133 / 0 / 2 | 133 / 0 / 2 |
| "Settings" | (not run) | 151 / 0 / 0 | 151 / 0 / 0 |
| Menus/ | (not run) | 170 / 0 / 2 | 170 / 0 / 2 |

The two UIKit failures (UiFx Button, UiFxOoze: tween-timing specs) came in the run whose MCP call timed out (Studio
busy); stage 1 touches nothing they use, and alone they pass (131 / 0 / 1). Hud/ 607 -> 605: 2 pill-only CrosshairRig
cases and the deleted GameplayNew.spec's 2 out, CrosshairSettings +2; the other differences are renamed describes.

### The live template: unchanged
After the push: `UI.GameplayHUDScreen` Version FinalV2, Design Final, 1,074 descendants, Crosshair New, CoinFeed XP.

### Playtest (01:45-01:51Z, TDM on TidewaterPlaza via the Gamemodes card, `strip/playtest/kit.lua`)
- Boot: drawing (7 frames in 0.5 s), no stuck mouse buttons. Joined TDM in 9 s: ServerRole Match, HUD Visible /
  HudAllowed, Source Live.
- HUD: Design Final; Final children XPFeed (XP), Roster, Announce, Coins (XP); XPFeed Built Template, Bottom 809.8,
  MaxLines 4; Crosshair NewOn true, Gauge.Style "Arc"; MatchHud Inspect().Abilities gone; Inspect().Errors 0.
- Crosshair: the pistol's NewCrossHair bloomed (K 0.85 -> 0.906) and settled back to 0.85.
- 4 scripted splats (S1 + S2): XP lines Kill x4, Headshot x4, Dominating; coins 137,542 -> 137,579 (Earned 37).
- Ability row: the Special (Ink Tempest) used with a full charge: X locked after 0.6 s, counted 10 -> 1, back at
  10.7 s. (The G slot holds the Ink RPG, which the server never throttles: no cooldown to see there.)
- Settings (InkMenu Open "Settings", CROSSHAIR tab clicked): the preview's holder says CrosshairStyle = New and draws
  NewRing, NewDot and the four NewLines (`strip/stage1/captures/stage1_settings_preview.jpg`).
- Console: no script errors (only 3 asset loads that fail in every run); the match ran on through its end, results,
  the vote and the next round. Studio test profile: level 17 -> 18 (Studio playtests write to the Studio profile).
- Cleaned up (runner, PT_ attributes), Play stopped, lock released 01:51:10Z.

### For the user
1. **Settings options that do (almost) nothing on the live crosshair (NewCrossHair):** Bar Thickness, Stroke and
   Stroke Transparency only change the small ticks shown while the InkSniper charges or the InkRPG re-arms; the ring,
   dot and lines have their edge baked into the pictures. Dot Thickness, Bar Length and Red / Green / Blue work (Bar
   Length scales each whole line picture, so lines also get thicker). Their info texts describe the old rig. Proof
   lines: CROSSHAIR_NOTES.md "Point 3".
2. **The preview at match size touches its box:** NewCrossHair spans +-192.7 px of the Preview box's 197.8 px
   half-width (the capture shows the lines at the box's corners); the x1.25 pop on a slider change and Bar Length 11+
   push the lines past the box. Fix if wanted: SettingsInkShot passes `Scale = 0.75` (the preview stops being exactly
   match size). Not changed.
3. **Confirmed live: the old V1 KeyBar landing runs on the Final HUD.** `Screen.KeyBar` carries GameplayScreen's
   `HudMotion` pose UIScale (its "Trythis"-only checks don't cover "Final"), so the key hints get the V1 intro / re-land
   pose on top of Trythis's own hint motion. To fix in the GameplayScreen stage (it changes what players see: the lead
   is asked first).

## Stage 2: the DamageArcs ink crescent out (pushed 02:20Z; DONE 02:42Z)

Written by a helper on local copies (`strip/stage2/NOTES.md`: every change by line, the no-Indicator decision, the
check of every backed-up template); compiled, A/B-run and pushed here (`strip/stage2/push.lua`, checksum-guarded).

### Edited (before = live, re-checked at push time)
| Script | Before | After | What |
|---|---|---|---|
| `MatchHud.Screens.DamageArcs` | 25507 / 1420304607 | 19196 / 698360684 | the 10-04 ink crescent out (drawn only when the template had no `IncomingShot.Indicator`): its beads, gradient tint, dark rim, gloss and drips in a CanvasGroup (`pieces` / `boxOf` / `circle` / `buildSlot`, the `OUTLINE` / `WHITE` colours, 12 crescent-only `Geometry` fields, the CanvasGroup and gradient branches in `Step`). The arrow is unchanged write for write (the helper checked the simplified placement over 2M random angles, radii and jelly states, float32 UDim2 rounding included: 0 mismatches). Without an Indicator the layer now stays empty (it drew the crescent); `OnDamage` / `Step` / `SetVisible` / `Clear` / `Inspect` / `Destroy` stay safe. Public API and Inspect fields unchanged. |
| `Tests.Hud.HudOverlays.spec` | 16031 / 188149929 | 18575 / 899804326 | 11 -> 12 cases: the two crescent cases now draw the live template's arrow (a detached copy of `Screen.IncomingShot.Indicator`): one arrow per source, turned toward it, on the ring at 67.5 px, fading away; the layer square and scale-based with Max copies at the design size. + "(2026-10-28) draws nothing without an Indicator, and stays safe to step, inspect and destroy". |
| `Tests.Hud.HudPolish.spec` | 36782 / 1638871726 | 36591 / 1102540955 | the two requires the 10-28 template cleanup left unused (`DamageArcModel`, `DamageArcs`) out; the header no longer lists the damage arrow |

Checked, unchanged: MatchHud (it already passes `Ui.image(root, "IncomingShot.Indicator")`), Models/DamageArcModel,
HudRedesignCallouts.spec, GameplayHUDNew.spec, HudScreens.spec (the lead's; only reads the IncomingShot rect).
Who loses something: only a template without `IncomingShot.Indicator` (no damage arcs instead of the crescent). The
live FinalV2 has it, and so does every template a CHANGES.md §7 rollback swaps in (FinalV1, TrythisCards / Plates,
HUDNew, GameplayNew, PreGameplayNew, PreRedesign, PrePolishing2, PreIcons); only the pre-10-06 Group307 / 353 / 356
backups lack it (no rollback script).

### Specs
A/B before the push (02:18-02:19Z, Studio not drawing: the Mac was locked), each filter on the live code and again
with the after files seeded:
| Filter | Live code | Seeded | Difference |
|---|---|---|---|
| Hud/ | 609 / 0 / 3 | 610 / 0 / 3 | only HudOverlays: the 2 renamed crescent cases + the new no-Indicator case |
| UIKit/UiPreload | 6 / 0 / 0 | 6 / 0 / 0 | none |
| CrossPlatform/TouchLayout | 25 / 0 / 0 | 25 / 0 / 0 | none |

(Hud/ was 605 after stage 1: the 4 new cases are the lead's, FinalXPFeed XP10 x2 and HudScreens' CombatTextScreen Ink
look x2.)

After the push, Studio drawing (lock 02:29Z; drawing probe tween 1.00 after 0.04 s, viewport 1464 x 721):
| Filter | After the push |
|---|---|
| Hud/ | 610 / 0 / 3 |
| CrossPlatform/ | 92 / 0 / 1 |
| UIKit/ | 131 / 0 / 1 (re-run alone, 02:34Z) |
| Lobby/ | 497 / 0 / 0 (re-run alone, 02:34Z) |
| Quests/ | 88 / 0 / 1 |
| SuperJump/ | 133 / 0 / 2 |
| "Settings" | 151 / 0 / 0 |
| Menus/ | 170 / 0 / 2 |

The first run went in twice: the MCP call answered "Target is not reachable" but had started, and so did the retry
(`strip/stage2/run/` holds the second run's reports). The two overlapping runs (02:29-02:32Z) both had Hud/ 610 / 0 / 3;
their only failures were animation timing cases (UiFx Button + UiFxOoze, LobbyDrips, LobbySpawnShine x2; the
overlapping run doubled the load), and UIKit/ + Lobby/ alone (`strip/stage2/rerun/`) pass. After the double run: the
live modules' attributes are as before (CrosshairRig keeps only UseSettings = true, no NewStyle left behind), and one
non-Archivable spec folder, `Workspace.HudPolishTeamSpec` (HudPolish.spec's teammate-bar scene, 3 parts), was in
Workspace: removed (its case destroys it at its end; which run left it is unknown).

### The live template: unchanged
After the push (02:29Z): `UI.GameplayHUDScreen` Version FinalV2, Design Final, Layout GameplayHUDNew, 1,076
descendants, Crosshair CrosshairStyle New, CoinFeed Style XP, `Screen.IncomingShot.Indicator` an ImageLabel
(rbxassetid://102899816913544).

### Playtest (02:35-02:42Z, TDM on TidewaterPlaza via the Gamemodes card, `strip/playtest/kit.lua`)
- Boot: drawing (8 frames in 0.5 s), no stuck mouse buttons. Joined TDM in 13 s: ServerRole Match, HUD Visible /
  HudAllowed, Source Live, Errors 0.
- HUD: Design Final, FinalV2; Final children XPFeed (XP), Roster, Announce, Coins; XPFeed Built Template, Bottom 809.8,
  MaxLines 4; Crosshair NewOn true, Gauge.Style "Arc"; Arcs: Indicator rbxassetid://102899816913544, RingRadius 67.5,
  JellyPop true, Tinted true, Count 0.
- Crosshair: the pistol's NewCrossHair bloomed (K 0.85 -> 0.90) and settled back to 0.85. (The round started on the
  InkSniper, whose trigger charges instead: switched to slot 2 first.)
- 6 scripted splats (S1 + S2): XP lines Kill x4, Headshot x4, Dominating, Assist (10 lines); coins 138,799 -> 138,839
  (Earned 40), the pill counting up; 0 errors.
- Ability row (S5 + K5b): the Special (Ink Tempest) at a full charge: X locked after 0.53 s, counted 10 -> 1, back at
  10.46 s.
- Settings (InkMenu Open "Settings", CROSSHAIR tab clicked): the preview draws NewRing, NewDot and the four NewLines
  (`strip/stage2/captures/stage2_settings_preview.jpg`).
- **The damage arrow (new for this stage):** S3 (the nearest enemy bot hits the player 15 + 15 through DamageService,
  the base zones off for the two hits only and back after: ZonesBack 2):
  - match 1: bot 16 hit at +2 s (HP 200 -> 185): the arrow showed 1.73 s into the watch, one copy (`Arc1`, 199 x 50 px,
    transparency 0.35, rotated -13 degrees toward the bot), tinted in the attacker's ink (#18d48c), Tracking true, 7
    pooled slots in `Screen.DamageArcs`, 0 errors (`strip/stage2/captures/stage2_damage_arrow.jpg`: the green arrow
    over the crosshair).
  - a second try landed in the match-end window (team 1 reached the 30 score limit at about 02:39Z; the puppets are
    hidden from match end until the next round, so nothing can be located and no arc is drawn: expected).
  - match 2 (the next TDM round): bot 25 hit twice (15 + 15): ONE arrow for the one source (c25), seen 0.16 s after the
    first hit, in the attacker's purple (#8a3cff), -14 degrees, transparency 0.48 at the pop, 0.98 as it faded, gone 6.65 s
    after the last hit (Linger 6 s + Fade 0.55 s); 0 errors.
- Console: no script errors (only the 3 asset loads that fail in every run); the first match ran to its score limit,
  results, the vote and the next round. Studio test profile: Win +1416 XP, +263 currency (level 18; Studio playtests
  write to the Studio profile).
- Cleaned up (runner, PT_ scripts and attributes, the timer label), Play stopped, lock released 02:42:10Z.

## Stage 3: Final.Coins' orange "Goo" line + CrosshairRig's per-class "Rig" out (pushed 03:17Z; drawn specs pass 12:40Z; DONE 21:00Z)

The lead's OK (2026-10-28, both with conditions): the orange coin line goes (FinalV2's XP Feed already replaced it; the
pill, the flying coins and their XP Feed hookup stay; Final.Goo / Final.XPFeed / CombatTextScreen / HudScreens.spec
hands-off; FinalXPFeed.spec editable under its 53921 / 647938414 guard with the 3 XP10 cases untouched), and only
CrosshairRig's per-class drawing goes (NewStyle = false goes, the preview draws NewCrossHair; GameplayScreen's Classic
fallback + Crosshair.InkTank stay for the GameplayScreen stage; everything NewCrossHair shares with the old rig stays:
the Ink Form tilt of the crosshair and the arc, the arc's ink share and low pulse, bloom and landing bursts, the headshot
gold flash, the sniper / RPG ticks, the Settings fields that work on NewCrossHair). Before copies: a fresh read-only
dump of the place (`dump/stage3/`, 02:27Z, 1,821 scripts, taken from a Play session's Server datamodel: its sources are
the Edit place's at Play start; every known checksum matched). Two helpers wrote the pieces in parallel on local copies
(`strip/stage3/NOTES_COINS.md`, `strip/stage3/NOTES_RIG.md`: every change by line, the decisions, the greps, the case
lists, the risks); compiled, A/B-run and pushed here.

### Edited (before = live, re-checked in Studio at 03:15Z; pushed 03:17Z with `strip/stage3/push.lua`, which also refused to
### write if CrosshairRig had NewStyle = false)
| Script | Before | After | What |
|---|---|---|---|
| `GameplayHUDNew.Final.Coins` | 87389 / 3433801882 | 46748 / 4111127110 | the orange line out (the plate Unit, Bonus1-4, Hist1-2, their motion, words and shades, the Final.Goo plate hookup): every template now gets what Style = "XP" got. Kept: the currency pill (B1-B5), the flying coins (M5) timed like the XP lines and leaving from SetCoinOrigin, the API (`OnEvent` now a no-op, `OnReward`'s event ignored), every Inspect field a kit or snippet reads. The template's CoinFeed parts stay in the template, hidden at bind (and the box at every Step, against GameplayHUDNew's map rule). |
| `Shared.Config.CrosshairConfig` | 21424 / 1652560242 | 21228 / 2892894915 | `Styles` keeps what the Sim and NewCrossHair read (Kind, Kick, PerDeg, Max, Explosive's UnloadedAlpha / ArmTime, Radius for Inspect().Arms); the per-class sizes, labels, 13 swing-in / hit-tick Motion keys and Look.Navy.SniperWidth out |
| `MatchHud.Screens.CrosshairRig` | 106957 / 2431458379 | 94142 / 751885590 | the six per-class drawings (156 Frames made at bind), the hit-marker ticks, the switch swing-in, the root's pose / kick / ready-pop scale and `newStyleOn` (+ the NewStyle kill switch) out; every box draws NewCrossHair ("New", "Rig" or none), write for write as the live "New" box did (62 functions byte-identical: drawNew, drawArc, drawBubbles, spawnBurst, the Sim, lookFrom / readSettings / liveSettings...). Inspect: `New` never nil, `New.On` always true, `Arc.Offset` the bind's ArcOffset |
| `MatchHud.Screens.CrosshairPreview` | 12822 / 841985850 | 10224 / 1814354628 | always NewCrossHair: the stage-1 template read (matchStyle, FallbackStyle, Templates, the holder's attribute, Inspect's CrosshairStyle / FromTemplate) out; SetStyle still resets the rig |
| `Tests.Hud.FinalCoins.spec` | 50182 / 2169371569 | 33795 / 3311065880 | 26 -> 15 cases: 12 orange-line cases out, 1 added (a template without Style "XP"), the rest retargeted onto the pill, the flying coins and the hidden box |
| `Tests.Hud.FinalXPFeed.spec` | 53921 / 647938414 | 54325 / 3729876794 | 20 cases: the Goo-style case retargeted (and renamed), the XP case checks `Bonuses == nil`; the lead's 3 XP10 cases byte-identical (streakPose 843 / 443635404, XP2 KillStreak = false 2400 / 1509381871, the streak binding case 2831 / 1006602135) |
| `Tests.Hud.CrosshairRig.spec` | 72198 / 314213626 | 73558 / 104128562 | the look / D23, Stroke Transparency, SoftEdge and HitTint cases on the charge ticks; D22's gold on NewRing / NewDot / NewLineTL; pose and ready pop on the ring; the arc cases at the drawn spot |
| `Tests.Hud.CrosshairNew.spec` | 42009 / 121796793 | 41707 / 78469837 | the switch case: NewStyle = false (set on the live module and restored) and CrosshairStyle both ignored; the Rig halves of the arc-spot, hit-tick and live-template cases out |
| `Tests.Hud.CrosshairSettings.spec` | 38208 / 191261911 | 32517 / 1430823507 | 21 -> 19 cases ("follows the template's CrosshairStyle" and "SetStyle on the per-class rig" out); the settings cases on the dot, the lines, the colour and the ticks' width / stroke |

Not changed (checked): Final, GameplayHUDNew, FinalHud.spec, GameplayScreen (it builds the rig for anything but
"Classic"), TouchLayout.spec (the drawnRig box is unchanged), HudPolish.spec, HudRedesignAim.spec.

### Specs
Live vs new before the push (03:14-03:17Z, the lead's lock handed over while the screen was locked: Studio not
drawing), each filter on the live code and again with the after files seeded (`strip/stage3/ab/`):
| Filter | Live code | Seeded | Difference |
|---|---|---|---|
| Hud/ | 610 / 0 / 3 | 596 / 1 / 3, then 597 / 0 / 3 | -13 cases: FinalCoins -11 and CrosshairSettings -2, the rest renamed / retargeted (case lists in the notes) |
| CrossPlatform/ | 92 / 0 / 1 | 92 / 0 / 1 | none (TouchLayout's drawnRig box unchanged) |
| "Settings" | 151 / 0 / 0 | 148 / 1 / 0, then 149 / 0 / 0 | CrosshairSettings -2 |
| Menus/ | 170 / 0 / 2 | 170 / 0 / 2 | none |

The one failure was a new CrosshairSettings check, the 3x dot at 57 px within 0.001: it measures 57.0017 (the dot's
pop tail after the 0.6 s settle; the drawing it checks is unchanged). Loosened to 0.01 px like the spec's other dot
checks (CrosshairSettings.spec 32483 / 1421157203 -> 32517 / 1430823507); re-run seeded: 19 / 0 / 0
(`strip/stage3/ab2/`).

After the push, Studio drawing (lock 12:37Z, after the lead's hit-marker check; the 9 pushed scripts re-checked at their
after sums first; drawing probe tween 1.00 after 0.06 s, viewport 1464 x 721; one run, 12:37:50-12:40:17Z,
`strip/stage3/run/`):
| Filter | After the push |
|---|---|
| Hud/ | 597 / 0 / 3 |
| CrossPlatform/ | 92 / 0 / 1 |
| UIKit/ | 131 / 0 / 1 |
| Lobby/ | 497 / 0 / 0 |
| Quests/ | 88 / 0 / 1 |
| SuperJump/ | 133 / 0 / 2 |
| "Settings" | 149 / 0 / 0 |
| Menus/ | 170 / 0 / 2 |

The MCP call answered "Target is not reachable" but the run had started (no retry: waited for `run/done.txt`).

### The live template: unchanged
After the push (03:17:44Z) and again after the drawn run (12:40:30Z): `UI.GameplayHUDScreen` Version FinalV2, Design
Final, Layout GameplayHUDNew, 1,076 descendants, Crosshair CrosshairStyle New, CoinFeed Style XP,
`Screen.IncomingShot.Indicator` an ImageLabel; CrosshairRig only UseSettings = true (no NewStyle); no spec leftovers in
Workspace / ServerScriptService / ReplicatedStorage / StarterGui, no PT_ attributes.

### Playtest
PASSED on the third try (20:44-21:00Z, the user's go: "Studio is yours"). New in the kit for this stage: K12 (the
headshot's gold flash on NewCrossHair and the dot x1.7, frame by frame after S1's head hit) and K13a-c (Ink Form:
LeftShift + D, the 20 degree tilt with the arc turned, frozen for a capture; the snap across on A; upright again).

First try (12:40:45Z): boot drawing (5 frames in 0.5 s), Gamemodes card -> TDM on TidewaterPlaza, deployed in 11.3 s
(ServerRole Match, HUD Visible / HudAllowed, Source Live, 0 errors). Then the Play was stopped from Studio itself at
12:42:02Z and a new Play started at 12:42:20Z, not by this session (the Studio log shows Studio brought to the front
3.5 s before the stop and 2 s before the start: someone at the Mac). Nothing more was run; lock released 12:43:36Z and
the lead told.

Second try (20:33-20:37Z, after Studio was quit at 12:47Z and reopened at 20:30Z; new studio id `2995d2bd-…`). Before
it, with the lock (20:31:59Z): all 19 scripts stages 1-3 pushed read back at their after sums (stage 4's 3 at their
before sums), stage 1's 3 deleted scripts still gone, and the template as above (FinalV2, 1,076, New, XP, Indicator,
0 PT_ attributes; CrosshairRig only UseSettings = true).
- Boot drawing (28 frames in 0.5 s, viewport 1464 x 721); Gamemodes card -> TDM on TidewaterPlaza (Match). K1 + K2's
  call came back "Target is not reachable", but it had run (`_G.STRIP` there, Deployed, HUD Visible / HudAllowed,
  Source Live). C4: Design Final, Final children XPFeed / Roster / Announce / Coins, template FinalV2 / CrosshairStyle
  New / CoinFeed XP, NewCrossHair on (InkSniper), XPFeed built from the template, 0 errors.
- S0 + S1 + S2 in one call was a kit mistake: Streak publishes its PT_Plan at once and overwrote Hits', so K12 found
  no plan. Streak itself ran (2 head splats, streak 1 -> 5).
- S1 alone, then K12: **the headshot's gold flash shows.** At the head hit the tint went "head" 1.00 -> 0.73 -> 0.59
  -> 0.43 -> 0 over 0.2 s, and the crosshair colour went to `ffd23f` (gold) and back to `ffffff`. **The dot did not
  pop:** the peak `New.Dot` was 1.007, where 1.7 was expected. Stage 3 did not change it: the dot code (`bump(ht,
  H.HeadDotTime, H.HeadDot)`), `Hit`'s HeadAt stamp and CrosshairConfig's Hit (HeadDot 1.7, HeadDotTime 0.22) are
  byte-identical before and after. CrosshairNew.spec's headshot case (Hit "head", dot ~1.7) passed in the drawn
  Hud/ run. The same window had someone playing the session by hand (below), so the dot is owed a re-check in a
  quiet run.
- Then Play was stopped from Studio at 20:37:08Z, before K13 (Ink Form tilt), K4, K3, K6, K10 and K5b. Studio was the
  front app from 20:35:20Z until 2 s after the stop. The server logged 8 InkSniper shots and movement checks from the
  player that this session never sent (the kit fires nothing until K3), so someone at the Mac was playing the
  session. No Studio writes were made in Edit (read-only checks only); the Play objects went with the Play. Lock
  released 20:39:19Z.

Third try (lock 20:44:41Z; Play 20:44:56-20:59:57Z; Studio in the background all along: 13-15 frames a second).
- Boot (LoadingDoneAt 22.6 s; 3 frames in the first 0.5 s, then 15 a second); Gamemodes card -> TDM on TidewaterPlaza
  (the C2 call came back "not reachable" but had run: the server showed Match / Playing / Deployed). K1 + K2: HUD
  Visible / HudAllowed, Source Live, 0 errors. C4 as in the second try (Final, FinalV2, New, XP, NewCrossHair on the
  InkSniper).
- **Headshot (K12): passes.** Hits alone this time. The HUD's Inspect costs ~0.37 s a call in a background Studio, too
  slow for a 0.22 s pop, so the check read the drawn part instead (`GameplayHUDScreen.Screen.Crosshair.CrosshairRig.NewDot`,
  every frame): 0.11 s after the head hit the dot and the lines turned gold (`ffd23f`) and the dot measured **x1.465**
  its rest size (95 -> 139; 16 frames in 1.2 s, so the x1.7 peak falls between frames); back to x1 at +0.26 s, the gold
  faded to white by +0.56 s. The second try's 1.007 was the Inspect sampling, not the code.
- **Ink Form tilt (K13a-c): passes.** LeftShift + D: Squid, Tilt +20, the arc's Tilt +20, NewLineTL Rotation 20, the
  parts dimmed to alpha 0.31 (frozen for `Stage3_InkForm_TiltRight`); D -> A: across to -20 in 0.13 s, the arc with it;
  keys up: no squid, Tilt 0, alpha 1, 0 errors.
- The TDM round then ended (team 1 30 - 15, score limit) and the server voted the next ones (FreeForAll twice, then
  CaptureTheFlag). In FFA every combatant has TeamId 0, so the runner found no enemy: `R.pick` now counts everyone else
  as hostile when the player's TeamId is 0 (`strip/playtest/PT_PolishRunner.lua`, a test-tool fix). The rest ran in FFA.
- **XP lines + coins (K4): pass.** 3 scripted splats (the first a headshot): XP lines Kill, Headshot, Kill, Dominating,
  Kill; the pill 139,981 -> 140,254 (Earned 23), up to 7 coins in flight; the template's CoinFeed stayed hidden (stage
  3's rule); 0 errors. (The logged texts read "[+0 Coins]", once "[+2 Coins]": K4 logs a line's text the first frame
  it sees it, and the number counts up from 0 to the line's Amount (5 / 3 / 5, `XPFeed.wordsFor`): not a bug.)
- **Damage arrow (K10/K11): passes.** One copy (`Arc1`, 199 x 50 px, the Indicator image, tinted `ff4150`) 2.0 s into the
  watch, gone after the second hit's linger; both 15 hits landed (bots 29 and 30). FFA bots then splatted the player;
  the capture of the moment shows the death screen's red, not the arrow.
- **Bloom (K3): passes.** The pistol (slot 2) bloomed K 0.85 -> 0.906 and settled at 0.85.
- **Settings preview (K6/K7): passes.** The InkMenu bridge's Press on the CROSSHAIR tab returned false this time (Settings
  was open over the death screen); a mouse click on `CrosshairTabBtn` opened it. The preview's rig
  (`SettingsScreen...Preview.CrosshairPreview.CrosshairRig`) draws NewRing, NewDot and the four NewLines
  (`Stage3_SettingsCrosshairTab`); closed after.
- **Ability row (K5b): passes.** The Special (Ink Tempest) at a full charge: X locked after 0.54 s, counted 10 -> 1, back
  at 10.46 s.
- Cleanup: client (`_G.STRIP`, PT_Timer, PT_TiltSign) and server (runner, PT_Run*, PT_Plan / PT_Result, PT_Special);
  Play stopped 20:59:57Z.
- **Console, for the lead:** a burst of server "Script timeout: exhausted allowed execution time" errors at the first
  TDM match's Results -> Resetting (Signal :87, MatchService :224 / MatchMachine :1407, PerfProbe :74, AnalyticsService,
  LobbyPlateService, DamageService, SuperJumpService, SpecialService, BombService, InventoryService, RotationService),
  and one profile save that took 69 s. The Studio log shows Studio's own main thread hanging repeatedly from 20:46:23Z
  (StudioHangMonitor "Hang In Progress ... MainThreadHangs" at 20:46:47, 20:47:44, 20:51:11, 20:51:29; HangMonitor
  timeouts to 20:53:46), with Studio in the background the whole run. The timeouts land inside those hangs, and so do
  this run's "not reachable" and timed-out tool calls. Stages 1 and 2 (Studio drawing faster) had none. None of the
  stack frames is a stage 3 file, and stage 3 only changed client HUD code, a shared config, and specs.

### For the user / the lead
1. **Two rollbacks are gone (the lead notes them in build/polish/CHANGES.md):** CoinFeed Style absent / "Goo" or the
   FinalV1 template now shows no coin lines (the pill and the flying coins only), and CrosshairStyle "Rig" / NewStyle =
   false now draw NewCrossHair. Only "Classic" keeps another crosshair (the old reticle, until the GameplayScreen stage).
2. **Stale template notes (the template is the lead's):** CoinFeed.StyleNote, the ScreenGui's PolishNote, the Crosshair's
   CrosshairNote.
3. **Stale Settings info texts (another screen):** Bar Thickness, Bar Length, Stroke, Stroke Transparency
   (InkShotLayout :139-140, :146-147; SettingsLayout :160-161, :165-166; SettingsConfig :14-15) still describe the old
   rig. Bar Thickness / Stroke / Stroke Transparency now only change the sniper's and the rocket's charge ticks.
4. **Not applied, comment-only:** Final :18-20, :483-484, GameplayHUDNew :1719 (the coin line); GameplayScreen :79-83,
   :1160, :2993, :5181, :5192, TouchLayout.spec :300-305, HudPolish.spec :182-186 + its unused CrosshairConfig require
   (the rig). They go with the GameplayScreen stage or a later tidy-up.

## Stage 4: GameplayHUDNew's non-Final designs out (pushed 21:00Z; drawn specs pass 21:02Z; DONE 23:42Z)

Written by a helper on local copies (`strip/stage4/NOTES.md`: the audit's list checked item by item, every change by
line, the decisions, what each old template now gets, the greps, the cases, the risks); compiled and A/B-run here
(04:02-04:04Z, the lead's lock handed over while the screen was locked; read-only, nothing pushed).

### Edited (before = live at 04:02Z)
| Script | Before | After | What |
|---|---|---|---|
| `MatchHud.Screens.GameplayHUDNew` | 93357 / 3962750928 | 55292 / 2992124561 | (2,569 -> 1,428 lines) the 10-16 HUDNew top (clock, roster cards, Points splats, Leading!), its KeyBar rows (+ KEY_FALLBACK's Emote / Drop / Melee / Menu), the CoinFeed Line1 / Line2 coin lines (HUDNew and both Trythis templates), the plate gun row, the picture HP bar's Crop path and tint, `flagLine` / `FlagRest`, and what only they used (helpers, 40 fields, Inspect's ClockColor / Points / Coins / BoardOpen / own Time / Cards / Keys / Leading / CardCount / KeyCount; Trythis still sets those when bound). CoinFeed is out of the map rule (the per-frame Visible flip of finding 4: Final.Coins keeps it hidden from bind, 0 writes a frame). On Final: 43 top-level functions byte-identical, the 8 changed ones (new, Step, OnReward, stepPlayer, stepSlots, Reset, Inspect, Destroy) traced write for write; the Trythis.new / Final.new calls byte-identical. |
| `UIController.MatchHud` | 149188 / 2831466986 | 148374 / 2521374069 | the non-Final flag call-out (GameplayHUDNew.flagLine, D20: Final returns earlier, so it never ran there) and the Emote / Melee click actions (their only buttons were the HUDNew key rows; the live KeyBar has Lobby / Grenade / Board / Settings). The CombatTextScreen wiring is byte-identical (all 25 lines; 7 of the 9 functions that touch it unchanged, the other two changed 23+ lines away; the lead checked the diff, `strip/stage4/MatchHud.diff`). |
| `Tests.Hud.GameplayHUDNew.spec` | 24034 / 4064944273 | 28926 / 3175282322 | 8 -> 10 cases: + "the open map hides the HP bar, gun row, abilities, version and kill feed; the coin feed stays hidden, never written" (counts CoinFeed's Visible changes through 90 Steps: 0), + "a template without Design (the 10-16 HUDNew) binds safely" (GameplayScreen beside a no-Design copy through a map cycle); "pure helpers" renamed (the 6 removed helpers checked nil); 2 cases now Cards-only |

Not changed (checked): GameplayHUDCards, TouchLayout, MapHint, HudCues, FinalHud specs; Trythis, Cards, Final.

What an old template gets now (decided: hide what nothing draws, once at bind, no errors, nothing half-drawn):
| Template | Gets | Hidden at bind |
|---|---|---|
| HUDNew (no Design, plates) | HP bar, abilities, version line, map rule; GameplayScreen's parts as before | Top.Score / Ally / Enemy, AllyPoints, EnemyPoints, Leading, the 4 KeyBar rows, CoinFeed, GunSlots |
| TrythisCards | as before minus the coin lines; CTF flag banners show the server's toast | CoinFeed |
| TrythisPlates | as TrythisCards, without a gun row | CoinFeed, GunSlots |
| FinalV1 / FinalV2 | unchanged | nothing |
The live template has none of the hidden parts (checked in Studio 04:02Z: no AllyPoints / EnemyPoints / Leading / Top,
no CoinFeed.Line1 / Line2, no Player.Fill.Crop; GunSlots SlotStyle Cards).

**Rollbacks that now give less (revive by inserting the .rbxm into Drafts first: backup/README.md, CHANGES.md §7):**
| Rollback (template) | What it no longer gets |
|---|---|
| `gameplay_hud_trythis/build/lead/rollback.lua`, `gameplay_hud_new/build/lead/code/rollback.lua` (GameplayHUDScreen_HUDNew) | the top bar (clock, roster cards, Points splats, Leading!), the coin lines, the key rows, the plate gun row |
| `gameplay_hud_trythis/build/weapons/rollback.lua` (GameplayHUDScreen_TrythisPlates) | the plate gun row, the coin lines |
| `final_gameplay_hud/build/lead/rollback.lua`, `gameplay_hud_trythis/build/weapons/swap.lua` (GameplayHUDScreen_TrythisCards) | the coin lines; CTF flag banners become toasts |
| `gameplay_hud_new/build/lead/code/fix7_rollback.lua` (GameplayHUDScreen_PictureHpBar) | the cropped picture fill: it drains squashed |

### Specs (A/B, read-only, Studio not drawing)
| Filter | Live code (stages 1-3) | Seeded with stage 4 | Difference |
|---|---|---|---|
| Hud/ | 597 / 0 / 3 | 599 / 0 / 3 | GameplayHUDNew.spec +2, 1 renamed |
| CrossPlatform/ | 92 / 0 / 1 | 92 / 0 / 1 | none |
| SuperJump/ | 133 / 0 / 2 | 133 / 0 / 2 | none |
| Quests/ | 88 / 0 / 1 | 88 / 0 / 1 | none |

### Push (21:00Z, `strip/stage4/push.lua`, the lock taken 20:44:40Z for stage 3's playtest and kept)
The guard re-read all 3 scripts at their before sums first (the 20:31Z re-check after Studio's reopen had them there
too); each after file fetched, compared and compiled; then UpdateSourceAsync. Read back: GameplayHUDNew.spec 28926 /
3175282322, GameplayHUDNew 55292 / 2992124561, MatchHud 148374 / 2521374069, all ok. Nothing deleted.

### Specs after the push, Studio drawing (one run, 21:00-21:02:22Z, `strip/stage4/run/`)
Drawing probe: tween 1.00 after 0.03 s, viewport 1464 x 721. The run.lua call came back "not reachable" but had
started (as stage 3's did); the results were read from the files, nothing re-run.
| Filter | Passed / failed / skipped | vs stage 3's run |
|---|---|---|
| Hud/ | 599 / 0 / 3 | +2: GameplayHUDNew.spec's 2 new cases (10 cases in all, every one ok, the renamed helper case too) |
| CrossPlatform/ | 92 / 0 / 1 | same |
| UIKit/ | 131 / 0 / 1 | same |
| Lobby/ | 497 / 0 / 0 | same |
| Quests/ | 88 / 0 / 1 | same |
| SuperJump/ | 133 / 0 / 2 | same |
| "Settings" | 149 / 0 / 0 | same |
| Menus/ | 170 / 0 / 2 | same |
The seeded A/B run above predicted exactly these numbers.

### The live template: unchanged
After the drawn run (21:03Z): `UI.GameplayHUDScreen` Version FinalV2, Design Final, Layout GameplayHUDNew, 1,076
descendants, Crosshair CrosshairStyle New, CoinFeed Style XP, `Screen.IncomingShot.Indicator` an ImageLabel, GunSlots
SlotStyle Cards, 0 PT_ attributes; CrosshairRig only UseSettings = true; no spec or playtest leftovers in Workspace /
ServerScriptService / ReplicatedStorage / StarterGui.

### Playtest (23:38:31-23:42:06Z, TDM on TidewaterPlaza via the Gamemodes card; kit K14-K17 + S6)
The Mac locked at ~21:03Z (Studio doesn't draw) and the lock was kept until the unlock; Studio was then reopened under a
new id (WIP `32e6d9ca-…`). Before Play: all 19 scripts stages 1-4 changed read back at their after sums, stage 1's 3
deletes still gone, the template as above. Studio in the background: 15 frames a second, viewport 1464 x 640.
- Boot (LoadingDoneAt 15.9 s); TDM joined, HUD up 12 s later in the Intro: Match, Source Live, 0 errors.
- **The HUD binds on Final:** Design Final, SlotStyle Cards, SlotCount 3, AbilityCount 3, the version line
  "v0 (BETA) • US • 5ms", Hp Fraction 1 / Width 1 / Native; Final children XPFeed / Roster / Announce / Coins;
  NewCrossHair on the InkSniper.
- **The map rule (K14):** closed: Player, GunSlots, Abilities, Version, KillFeed shown, CoinFeed hidden. M: the
  StageMapScreen open, the 5 parts hidden, CoinFeed hidden (`Stage4_MapOpen`). M again: the 5 parts back, CoinFeed still
  hidden. 0 errors.
- **The HP bar (K15):** S3's two 15 hits (200 -> 185 -> 178.1, regen between): `Screen.Player.Fill` and Inspect's Hp
  went down to 0.891 (= 178.1 / 200), then refilled to 1.
- **The gun cards (K16):** Two: Held 2, "Ink Pistol" Common, Slot2 85 px and the others 68 px; One: Held 1, "Ink Sniper"
  Epic, Slot1 85 px. The WeaponName label shown.
- **OnReward (K4):** 3 scripted splats (the first a headshot): XP lines Kill, Headshot, Kill, Kill, Dominating; the pill
  140,415 -> 140,438 (Earned 23), up to 7 coins in flight; CoinFeed hidden; 0 errors.
- **Reset (S6 + K17):** splatted 2.1 s into the watch, back with the HUD at 12.1 s: the 5 parts shown, CoinFeed hidden, Hp
  full, 3 cards with the sniper held, 0 errors.
- Console: no script errors (only the asset loads that fail in every run); the Studio log has no main-thread hang this
  session. Cleaned up (client and server, PT_Run6 too), Play stopped 23:42:06Z, lock released 23:42:08Z, the lead told.

### For later stages
Now without an in-game caller: `HudCallouts:TeamCallout`, `InputController:PressEmote`, `FlagCarry.Hint`, HudKeycaps'
MeleeBtn / EmoteBtn / MenuBtn cap rows, MatchHud's Inspect / Reload / Slide clicks (dead since stage 1). Comment-only
hunks not applied: `strip/stage4/NOTES.md` "Optional hunks".

## Stage 5: Trythis' full top bar out (pushed 02:31Z, 2026-10-29; drawn specs pass 12:05Z; DONE 12:09Z)

The user (via the lead, 10-29): "Yes, continue" (the remaining stages, one at a time, specs + a quick playtest each). A
fresh read-only dump of live Studio (02:20Z, `dump/live1029`, `tools/studio_dump_1029.lua`) matched the local view
(`dump/view0151`: the 10-28 02:27Z dump + stages 3-4's after copies) for every file this stage touches; only the lead's
CombatTextScreen (81632 / 3385503964) and Hud/HudScreens.spec (71847 / 143902306) had changed. Written by a helper on
local copies (`strip/stage5/NOTES.md`: the audit's §15 list item by item, every change by line, the decisions, greps,
cases, risks).

### Edited (before = live at 02:20Z, re-checked by the push guard)
| Script | Before | After | What |
|---|---|---|---|
| `MatchHud.Screens.GameplayHUDNew.Trythis` | 68414 / 860023408 | 32267 / 3206988191 | (1,889 -> 876 lines) the Trythis top bar: clock pill, score pills, meter + tick, the player cards, the Leading / LeadingR badges, their pure helpers (land / dry / share / leadSide / fillSpan / clockSplit / rosterScale ...), records, binders, steps, Reset bits and the top bar's Inspect fields; 24 functions out, 33 byte-identical (stepMap, stepKeys, `_press`, `Refused`, `strokeText`, the motion helpers). `new` always binds the map + hints (MapAndKeys no longer read); Inspect keeps CardCount / BadgeCount at 0 (FinalHud.spec reads them) |
| `MatchHud.Screens.GameplayHUDNew` | 55292 / 2992124561 | 56404 / 1388029802 | a Design = "Trythis" template's top bar + badges (Top.TimerPill / AllyScore / EnemyScore / Meter / Tick / Ally / Enemy, Leading, LeadingR) join stage 4's bind-time hide list (`elseif not designFinal`: Final makes stage 4's exact lookups); Inspect stops copying Time / Cards / Leading; the Trythis.new call byte-identical |
| `Tests.Hud.GameplayHUDNew.spec` | 28926 / 3175282322 | 34316 / 231787056 | 10 -> 11 cases: the Trythis pure case retargeted + renamed (the removed helpers checked nil), + "a Design = "Trythis" template binds safely" (GameplayScreen beside a Trythis copy through a map cycle: the 9 parts stay hidden, the hints fire, the map flies out and back, no warnings, nothing left behind) |
| `Tests.CrossPlatform.TouchLayout.spec` | 54820 / 3409609922 | 54493 / 1584677543 | the dead RosterScale undo out; no case changes |

Not changed (checked): FinalHud.spec (its MapAndKeys case reads CardCount 0 / BadgeCount 0 / HintCount 4 / MapRound true:
the same on Final), StripFeed.spec (its two "Trythis parts" describes test hooks that stay), FinalAnnounce.spec (never
loads Trythis; its Design = "Trythis" copy feeds HudCallouts: stage 7), HudCues, MapHint; GameplayScreen's Design =
"Trythis" KeyBar checks stay (the V1 KeyBar landing on Final: the user decides, the lead 02:3xZ: keep it for now).

What a Design = "Trythis" template gets now: Trythis' round map + the 4 key hints (as on Final); its top bar and badges
hidden once at bind. Rollbacks that now give less: `final_gameplay_hud/build/lead/rollback.lua` (TrythisCards) and
`gameplay_hud_trythis/build/weapons/rollback.lua` / `swap.lua` (TrythisPlates / TrythisCards) come up without the Trythis
clock, score pills, meter, player cards and Leading! badges.

### Specs (A/B, read-only, 02:28-02:30Z, the Mac's screen locked: Studio not drawing)
| Filter | Live code | Seeded with stage 5 | Difference |
|---|---|---|---|
| Hud/ | 603 / 0 / 3 | 604 / 0 / 3 | GameplayHUDNew.spec +1 (the Trythis-template case), 1 renamed (the pure helpers) |
| CrossPlatform/ | 92 / 0 / 1 | 92 / 0 / 1 | none |
| SuperJump/ | 133 / 0 / 2 | 133 / 0 / 2 | none |
Every other case: the same name, the same result (`strip/stage5/ab/`).

### Push (02:31:04Z, `strip/stage5/push.lua`, the lock taken 02:27:16Z)
The guard re-read all 4 scripts at their before sums, fetched + compared + compiled each after file, then
UpdateSourceAsync. Read back: TouchLayout.spec 54493 / 1584677543, GameplayHUDNew.spec 34316 / 231787056, Trythis 32267 /
3206988191, GameplayHUDNew 56404 / 1388029802, all ok. Nothing deleted.

### Interim specs after the push, Studio NOT drawing (02:31-02:32:34Z, the screen locked; `strip/stage5/run_locked/`)
Drawing probe: tween 0.00 after 0.41 s, viewport 1464 x 640. The run.lua call came back "not reachable" but had started
(read from the files, nothing re-run). Hud/ 604 / 0 / 3 (the A/B's number), CrossPlatform/ 92 / 0 / 1, Quests/ 88 / 0 / 1,
SuperJump/ 133 / 0 / 2, "Settings" 149 / 0 / 0, Menus/ 170 / 0 / 2. UIKit/ 128 / 3 / 1 and Lobby/ 494 / 3 / 0: the 6 are
tween-timed looks that need Studio drawing (UiFx button hover / reduced-motion fade, UiFxOoze, LobbyDrips, LobbySpawnShine
x2); none of them loads a stage 5 file. The official run is the drawn one after the unlock.

### Specs after the push, Studio drawing (one run, 12:04-12:05:51Z, `strip/stage5/run/`)
The screen unlocked at 12:03:31Z (the lock kept since 02:27:16Z). Before the run, every file stages 5-7 touch read back
at the expected sums (stage 5's 4 at their after sums; stages 6-7's 7 still at their before sums; the lead's
CombatTextScreen 81632 / 3385503964 and HudScreens.spec 71847 / 143902306 as given). Drawing probe: tween 1.00 after
0.02 s, viewport 1464 x 640. The run.lua call came back "not reachable" but had started (read from the files, nothing
re-run).
| Filter | Passed / failed / skipped | vs stage 4's run |
|---|---|---|
| Hud/ | 604 / 0 / 3 | +1: GameplayHUDNew.spec's Trythis-template case (11 cases, all ok) |
| CrossPlatform/ | 92 / 0 / 1 | same |
| UIKit/ | 131 / 0 / 1 | same (the 3 tween-timed failures of the locked run pass when drawing) |
| Lobby/ | 497 / 0 / 0 | same (likewise the 3) |
| Quests/ | 88 / 0 / 1 | same |
| SuperJump/ | 133 / 0 / 2 | same |
| "Settings" | 149 / 0 / 0 | same |
| Menus/ | 170 / 0 / 2 | same |
The A/B run predicted exactly these numbers.

### The live template: unchanged
Before and after the drawn run: `UI.GameplayHUDScreen` Version FinalV2, Design Final, Layout GameplayHUDNew, Redesign
true, 1,076 descendants, Crosshair CrosshairStyle New, CoinFeed Style XP, GunSlots SlotStyle Cards, KillFeed FeedStyle
Strip / FeedAnchor BottomLeft, 0 PT_ names.

### Playtest (~12:06:40-12:09Z, TDM on TidewaterPlaza via the Gamemodes card; kit K18 + K14 + K4)
Screen lock checked first (unlocked). Studio in the background: viewport 1464 x 640, drawing.
- Boot (LoadingDoneAt 13.8 s); TDM joined via the card, the HUD up 4.6 s later (Match, Source Live, 0 errors); C4:
  Design Final, Version FinalV2, NewCrossHair on the InkSniper, Final children XPFeed / Roster / Announce / Coins.
- **The round map + hints (K18):** Design Final, KeyCount 4, HintCount 4, MapRound true, CardCount 0, BadgeCount 0; the
  caps K / TAB / G / L, all 4 buttons and the KeyBar shown; Minimap shown; no `Screen.Top` (Final has none); 0 errors.
- **G:** with this loadout the G slot holds the InkRPG (Arsenal InkSniper / InkPistol / InkRPG, no sub weapon), so G
  switched to it (ActiveSlot 3, SwitchRequests 1) and Grenade stayed Cooling false / Progress 1: the RPG has no
  cooldown (Trythis :666). Back to slot 1 with One.
- **M (K18 + K14):** Map Open true, StageMapScreen shown, Minimap and KeyBar hidden, Player / GunSlots / Abilities /
  Version / KillFeed hidden, CoinFeed hidden. **M again:** Map Open false, Minimap + KeyBar + the 4 buttons back, the 5
  parts back, CoinFeed still hidden. 0 errors.
- **OnReward (S1 + S2 + K4):** XP lines Kill, Headshot, Kill, Headshot, Kill, Headshot, Dominating, Kill, Headshot; the
  pill 140,751 -> 140,788 (Earned 37); streak 0 -> 4; 0 errors.
- The round then hit its score limit (team 1 30 vs 10 splats): the MVP show drew over the HUD as normal.
- Console: no script errors (only the asset load that fails in every run). Cleaned up (client and server), Play stopped
  ~12:09Z; the lock kept for stage 6.

## Stage 6: StripFeed's top-right rows out (pushed 12:11Z, 2026-10-29; drawn specs pass 12:12Z; DONE 12:15Z)

Written by a helper on local copies (`strip/stage6/NOTES.md`: the audit's §12 list item by item, every change by line,
the decisions, the templates read from the 30 backups). The before copies equal the 02:20Z live dump.

### Edited (before = live, re-checked by the push guard)
| Script | Before | After | What |
|---|---|---|---|
| `MatchHud.Screens.GameplayScreen.StripFeed` | 85296 / 3507300964 | 62109 / 3442996267 | (2,139 -> 1,572 lines) the 10-19 top-right rows: their place (Right / Top / RowStep ...), killLayout / eventLayout / rowTop, gunWidth, drawRow and stepRow (Layout / Step now call drawLeftRow / stepLeftRow), the LeadInset spring, the FeedAnchor choice (anchorOf, `_left` and its 9 branches), their looks (Looks / Names / inkLook), wipe / glow / shine, rowTopOf, and the Barlow font switch (SetFont, the D16 load check). Every strip feed is the bottom-left one, write for write as the live feed; Inspect drops Inset / InsetTarget (Anchor stays "BottomLeft") |
| `Tests.Hud.StripFeed.spec` | 60187 / 765683789 | 49204 / 1115574945 | 24 -> 18 cases: 6 top-right / Barlow cases out (their bottom-left twins stay), 3 renamed (the FredokaOne widths; the gradient windows; "(2026-10-29) without FeedAnchor (or with another value) the strip feed is the bottom-left one ..."), 4 changed under the same name; stage 5's two describes byte-identical |

Not changed (checked): GameplayScreen and FeedLook (stage 8's: the calls keep their signatures; FeedLook's `iconColor`
still feeds the pills), FinalHud.spec (reads LeftFrame + the template's attributes only), FeedModel.spec, the lead's
HudScreens.spec (the feed counts + the Kill1 / Kill2 rects only), TouchLayout / FinalXPFeed / KillFeed specs.

What a template without FeedAnchor = "BottomLeft" gets now: the bottom-left rows at the live spot (x 41, the newest row y
933.2-961.5, five rows up to y 802), whatever KillFeed's own place; FeedAnchor and LeadInset are no longer read (the live
KillFeed's FeedAnchor = "BottomLeft" is now read by no game code; FinalHud.spec still checks it on the template). Of the 30 backups only TrythisCards and TrythisPlates have a
strip feed without the anchor: rolled back to, their rows draw bottom left over the lower part of their round map
(instead of top right under the old top bar). Templates without FeedStyle never build a StripFeed (GameplayScreen's
pills: stage 8).

### Specs (A/B, read-only, 02:27-02:28Z, not drawing)
Hud/ 603 / 0 / 3 live -> 597 / 0 / 3 seeded (StripFeed.spec 24 -> 18), CrossPlatform/ 92 / 0 / 1 both; every other case
the same name and result (`strip/stage6/ab/`).

### Push (12:11Z, `strip/stage6/push.lua`, the lock held since 02:27:16Z)
The guard re-read both scripts at their before sums, fetched + compared + compiled each after file, then
UpdateSourceAsync. Read back: StripFeed.spec 49204 / 1115574945, StripFeed 62109 / 3442996267, both ok. Nothing deleted.

### Specs after the push, Studio drawing (one run, 12:11-12:12:29Z, `strip/stage6/run/`)
Drawing probe: tween 1.00 after 0.01 s, viewport 1464 x 640 ("not reachable" again; read from the files).
| Filter | Passed / failed / skipped | vs stage 5's run |
|---|---|---|
| Hud/ | 598 / 0 / 3 | -6: StripFeed.spec's 6 removed cases (18 cases, all ok) |
| CrossPlatform/ | 92 / 0 / 1 | same |
| UIKit/ | 131 / 0 / 1 | same |
| Lobby/ | 497 / 0 / 0 | same |
| Quests/ | 88 / 0 / 1 | same |
| SuperJump/ | 133 / 0 / 2 | same |
| "Settings" | 149 / 0 / 0 | same |
| Menus/ | 170 / 0 / 2 | same |
As the A/B predicted (603 -> 597 there, before stage 5's +1).

### The live template: unchanged
After the drawn run (12:12Z): as after stage 5 (FinalV2, Design Final, Layout GameplayHUDNew, 1,076 descendants,
CrosshairStyle New, CoinFeed XP, SlotStyle Cards, KillFeed Strip / BottomLeft, 0 PT_ names).

### Playtest (~12:13-12:15:14Z, TDM on TidewaterPlaza via the Gamemodes card; kit K19 + a splat-row sampler + K4)
Screen lock checked first (unlocked). Boot (LoadingDoneAt 12.2 s); TDM joined via the card, the HUD up 11.3 s later
(Match, Live, Design Final, 0 errors).
- **K19:** Anchor "BottomLeft", Font FredokaOne, no Inset / InsetTarget, Frame x 41 / y 857.5 / 380 x 104, Scale 0.593,
  KillFeed shown. Its first sample caught 3 "... INK TEMPEST READY" event rows at the end of their exit (Leaving, x 18.8
  = 41 - the 22.2 px ExitSlide), tops 933.2 / 900.4 / 867.5.
- **A fresh splat (S1's head-hit splat, sampled until a kill row that isn't leaving):** 5 rows at x 41: the newest
  "Liam » Lily38" Look Mine (the gold strip) with the », top 933.216 / bottom 961.478 (the spec's numbers), then two
  Normal kill rows and two event rows, each 32.844 up. 0 errors.
- **S2 + XP lines:** Headshot, Kill, Kill, Headshot, Dominating; both of the player's splats drew a Mine row at x 41 / y
  933.2 / slot 0; the pill 141,023 -> 141,044; 0 errors. A capture shows the dark strip rows over the HP bar, bottom left.
- Console: no script errors (only asset loads: 203785492's type, and 81504106 not found). Cleaned up, Play stopped
  12:15:14Z; the lock kept for stage 7.

## Stage 7: HudCallouts' old looks out (pushed 12:16Z, 2026-10-29; drawn specs pass 12:17Z; DONE 12:20Z)

Written by a helper on local copies (`strip/stage7/NOTES.md`: the audit's §19 list item by item, every change by line,
9 decisions, greps, a template-by-template table, risks, the playtest's K20). Before copies = the 02:20Z live dump;
MatchHud (stage 4's after) verified, not written.

### Edited (before = live, re-checked by the push guard)
| Script | Before | After | What |
|---|---|---|---|
| `MatchHud.Screens.HudCallouts` | 105690 / 3942307649 | 60864 / 3305414927 | (2,458 -> 1,385 lines) the kill banner's own drawing (its Final fallback too), the SpecialPrompt pill (GO! / OVERTIME! / toasts / "Press F" + shine), the classic (10-06) and 10-11 redesign looks, the Label call-out, `:TeamCallout` (no caller since stage 4) with its team word / slime blob / droplets; RedGradient, HudShine and Blob are no longer made at bind. `Redesign` and `MotionStyle` no longer read here. Kept: the countdown (ring tint), the one-line call-out (Team + Rest), feats handed to Final.Announce's stack, the quest call-out, `inkName`, `SpotBanner` (always false). Inspect loses Banner / BannerQueue / Prompt / PromptQueue / Redesign / PromptShine / CalloutTeam / CalloutInk |
| `Tests.Hud.HudPolish.spec` | 36591 / 1102540955 | 34843 / 2055906318 | 13 -> 12 cases: the kill banner case out (Final.Announce's stack case covers what is left of it) |
| `Tests.Hud.HudRedesignCallouts.spec` | 22383 / 615527023 | 27256 / 3762360260 | 7 -> 9 cases: RingTint case renamed ("RingTint = false: no countdown at all"), + "on the live template the bind makes no red gradient, pill shine or slime blob", + "an older template (a Label call-out, no ring tint, no Redesign) binds" (both fail on the before code) |
| `Tests.Quests.QuestBurst.spec` | 26847 / 1997687098 | 26556 / 891649413 | 13 cases: the HUD call-out case loses its kill-banner lines (same name) |
| `Tests.Hud.FinalAnnounce.spec` | 75359 / 2514852693 | 76104 / 2615235951 | 28 cases: its two HudCallouts describes (4 cases retargeted + renamed, 1 line in a 5th) |

Not changed (checked): MatchHud (every call reaches kept code, same signatures), QuestToast.spec, TouchLayout.spec,
FinalHud.spec (template parts only), Final.Announce (hands-off; its comments still describe the old banner / pill),
GameplayScreen, GameplayHUDNew, HudMotion (no longer required by HudCallouts; still used elsewhere).

What older templates get now (the rollbacks; nothing errors or half-draws, all four parts hidden at bind as before):
| Template | Before | Now |
|---|---|---|
| FinalV1 / FinalV2 | countdown, one-line call-out, feats to the stack | unchanged |
| TrythisCards / TrythisPlates, HUDNew | the same + the kill banner (feats) + the pill (GO!, OVERTIME!, toasts, "Press F") | countdown + call-out as before; notifications on the toast line; no feats, no special prompt |
| GameplayNew, PreGameplayNew | the 10-11 redesign countdown + Label call-out, pill, banner | nothing drawn here: "1 MINUTE LEFT!" and notifications on the toast line; no countdown, no 30 s call-out, no feats |
| PreRedesign, PrePolishing2, PreIcons | the 10-06 classic looks | as GameplayNew |

Flags (no live change): if Final.Announce ever fails to bind, the viewer's feats now show nowhere (before: the old
banner); `Screen.SpecialPrompt` is now shown by nothing (removable with GameplayScreen's entry: the lead's template);
`Screen.KillBanner` must stay (Final.Announce reads its look at bind); the quest call-out and `inkName` left for the user.

### Specs (A/B, read-only, 03:09-03:10Z, not drawing; live = stage 5 pushed)
Hud/ 604 / 0 / 3 -> 605 / 0 / 3 (HudPolish -1, HudRedesignCallouts +2, 5 renamed), Quests/ 88 / 0 / 1 and CrossPlatform/
92 / 0 / 1 both; every other case the same name and result (`strip/stage7/ab/`).

### Push (12:16Z, `strip/stage7/push.lua`)
The guard re-read all 5 scripts at their before sums (HudRedesignCallouts.spec's points-feed case is the CombatText
session's: still at its before sum), fetched + compared + compiled each after file, then UpdateSourceAsync. Read back:
FinalAnnounce.spec 76104 / 2615235951, HudPolish.spec 34843 / 2055906318, HudRedesignCallouts.spec 27256 / 3762360260,
QuestBurst.spec 26556 / 891649413, HudCallouts 60864 / 3305414927, all ok. Nothing deleted.

### Specs after the push, Studio drawing (one run, 12:16-12:17:43Z, `strip/stage7/run/`)
Drawing probe: tween 1.00 after 0.05 s, viewport 1464 x 640 ("not reachable" again; read from the files).
| Filter | Passed / failed / skipped | vs stage 6's run |
|---|---|---|
| Hud/ | 599 / 0 / 3 | +1: HudPolish 12, HudRedesignCallouts 9, FinalAnnounce 28 (all ok) |
| CrossPlatform/ | 92 / 0 / 1 | same |
| UIKit/ | 131 / 0 / 1 | same |
| Lobby/ | 497 / 0 / 0 | same |
| Quests/ | 88 / 0 / 1 | same (QuestBurst 13, all ok) |
| SuperJump/ | 133 / 0 / 2 | same |
| "Settings" | 149 / 0 / 0 | same |
| Menus/ | 170 / 0 / 2 | same |
As the A/B predicted.

### The live template: unchanged
After the drawn run (12:18Z): as after stage 5, with `Screen.KillBanner` and `Screen.SpecialPrompt` still in it.

### Playtest (~12:18-12:20Z, TDM on TidewaterPlaza via the Gamemodes card; kit K20 + S2 feats)
Screen lock checked first (unlocked). Boot (LoadingDoneAt 13.3 s); TDM joined via the card, the HUD up 10.9 s later
(Match, Live, Design Final, 0 errors).
- **K20** (Polish view: Final true, Look "HudNew" in every snap): the round's own GO! had already played when sampling
  began (the Callout's Rest still read "GO!", hidden); DevBridge Callout Go: "GO!" in the Callout, shown, SpotCallout
  true; 3.4 s later hidden, SpotCallout false; Polish TimeCallout 30: "30 Seconds Left!" shown; Polish Banner
  "Revenge": the line "Revenge" on Final.Announce's stack (LaneA). KillBanner and SpecialPrompt hidden, SpotBanner false
  and AnnounceStack true in every snap. 0 errors.
- **Real feats (S2: 3 head-hit splats 1.2 s apart):** the stack read "Double Splat" (3.3 s), "Triple Splat" (4.6 s), then
  "LIAM TOOK 1ST!"; KillBanner, SpecialPrompt and SpotBanner never shown / true in 9 s of sampling; the special's
  readiness drew on Announce's own LaneB ("Tidal Slam ready!", X). 0 errors. A capture shows the Final HUD with no
  banner or pill.
- Console: no script errors (asset loads only; one DataStore 502 on the first profile load, retried and loaded).
  Cleaned up, Play stopped ~12:20Z.

### After stages 5-7 (12:20Z)
Read back in Edit: all 11 scripts stages 5-7 changed at their after sums; the lead's CombatTextScreen and HudScreens.spec
unchanged; the template 1,076 descendants, FinalV2, 0 PT_; no PT_ / Spec leftovers in Workspace / ServerScriptService /
ReplicatedStorage / StarterGui. Lock released 12:20:36Z.

## Stage 8: GameplayScreen's V1 paths (8a DONE 2026-10-29 23:28Z; 8b pushed 10-30 00:44Z, drawn specs pass 00:45Z, playtest passed, DONE 00:53Z; no 8c)
Sub-stage 8a (written by a helper on local copies from `dump/view1222`, the 12:22Z view: `strip/stage8a/`) takes the
V1 parts whose template frames are already gone (top bar, kill bar, redesign top, the pill feed + FeedLook's pill looks,
loadout / panel / key column, ShowPoints). It keeps every path that feeds the hidden V1 parts live code still reads
(Crosshair.InkTank.Fill, Crosshair.Points.Label, Actions.ReloadKey.Keycap, ModeLabel).

**The user's pick (2026-10-29), via the lead:** asked "Drop the old V1 landing animation from the key hints?", the user
answered "Drop it". So 8a also removes GameplayScreen's V1 "KeyBar" landing (on FinalV2 it played on the key hints at
match start and every respawn, on top of Trythis' own hint motion) and the Design "Trythis"-only KeyBar checks that only
skipped it. This replaces the lead's earlier "keep the V1 KeyBar landing until the user decides" (02:3xZ). It is the one
change players will see in 8a.

**The lead (2026-10-29, ~12:27Z), after re-checking stages 5-7 in Studio at 12:26Z (all 11 scripts at the after sums):**
- Go ahead with stage 8, no wait. HudScreens.spec is this session's for 8a (71847 / 143902306, pulled fresh); its
  Ink-look cases (shoulder spot, inset, running total, splat pin) stay as they are (they test CombatTextScreen).
- `HudCallouts.inkName` (no game caller) goes in stage 8 with its spec lines. The quest call-out stays (the Quest
  Completed banner's backup, not an old look); the lead tells the user.
- After stage 8, a template stage (the user's "Remove all the old Gameplay UI" covers old parts inside the live
  template): first an .rbxm backup as on 10-28, then the lock; specs + a playtest after. Candidates: Screen.SpecialPrompt
  (once nothing reads it), CoinFeedOld (19 instances), the stale TrythisNote / CardsNote / FinalNote / PolishNote
  attributes (rewrite to what's true or remove). Keep Screen.KillBanner (Final.Announce reads its look) and the four
  hidden parts that feed live code.

**The lead (2026-10-29, ~12:30Z): editing the announcement bars (the user's request: roomier bars, no dots).** Hands-off
until the lead reports done: `GameplayHUDNew.Final.Announce` (95662 / 959604348), `Tests.Hud.FinalAnnounce.spec` (76104 /
2615235951, stage 7's after) and the template's `Screen.Announce.LaneA` (rebaked with Announce.bake). The lead takes the
playtest lock for the live check. So 8a writes no hunk in those files (any it needs waits, listed in its NOTES), its
Studio A/B and push wait for the lead's done, and the template's 1,076-descendant check is re-baselined after the rebake.

**Studio dropped (the lead, 2026-10-29):** Team Create lost its connection and Studio closed the WIP place at 12:52:30Z
(an Auto Recovery copy saved); the lead released the lock and asked the user to reopen WIP. The lead's Announce /
FinalAnnounce.spec push and LaneA rebake landed 12:46-12:47Z, before the drop. After the reopen, before any stage 8a
step: re-read the 11 stage 5-7 scripts at their after sums and re-compare the 769 UIController / Tests / DevTools
scripts with `dump/view1222` (the lead's Announce files expected to differ), and keep off Announce, FinalAnnounce.spec
and Screen.Announce until the lead has checked them.

### 8a written (local only, ~14:05Z; `strip/stage8a/NOTES.md`), waiting for WIP to reopen
The helper split stage 8: **8a** (no MatchHud edit) takes the top bar / timer / scores, the top-10 kill bar, the 10-11
redesign top (the mode label's landing stays: live), the pill kill feed + FeedLook's pill-only helpers, ShowPoints, the
always-hidden reload bar, the V1 KeyBar landing with both Design "Trythis"-only checks (the user's "Drop it") and the KeyBar
Grenade / Leaderboard shortcuts, and `HudCallouts.inkName` (the quest call-out stays). **8b** (later): the bottom row
(Loadout / SpecialBtn / HealthBar / Killstreak / WeaponPanel), the Controls key column with MatchHud's `SetLobby`, the
BombEvent hook, and the toast with MatchHud's `SetToast` (keep both or drop both: the lead's / user's call).
| Script | Before | After |
|---|---|---|
| `MatchHud.Screens.GameplayScreen` | 228640 / 2929813250 | 154232 / 822327928 (5,610 -> 3,638 lines) |
| `GameplayScreen.FeedLook` | 12272 / 1280727841 | 4498 / 3910915711 |
| `MatchHud.Screens.HudCallouts` | 60864 / 3305414927 | 59396 / 1704153579 |
| `Tests.Hud.HudScreens.spec` | 71847 / 143902306 | 71707 / 1002468619 (5 hunks; the Ink-look cases byte-identical) |
| `Tests.Hud.StripFeed.spec` | 49204 / 1115574945 | 49516 / 3225868264 |
| `Tests.Hud.HudRedesignCallouts.spec` | 27256 / 3762360260 | 26584 / 1069940852 |
| `Tests.Hud.HudRedesignAim.spec` | 13801 / 2348184429 | 16042 / 3665044788 |
Checked here: `tools/patch_stage.py stage8a` reproduces after/ byte for byte; GameplayScreen's InkTank / ReloadKey /
SetGauge / rigCall / strip-feed / OnElimination / OnFeedEvent / LowHealthEdge / Minimap / Keycap code lines are all still
there (the ModeLabel lookup moved into the kept mode-label landing). Predicted: Hud/ 599 / 0 / 3 -> 598 / 0 / 3, the rest
unchanged. FinalAnnounce.spec / Final.Announce need nothing. Playtest blocks K21a / K21b are in the kit.

**WIP reopened (22:18Z):** studio id `57931115-4569-4563-9aa3-70f0214a567e`. The lead's announce session holds the playtest
lock 22:17:30Z to ~22:42:30Z (verifying the Announce push + LaneA rebake, then a TDM playtest); 8a holds its push until
the lead says the lock is free. Ready for then (all read-only, Edit DataModel): `strip/stage8a/recheck.lua` (stages 5-7
after sums, the 7 PUSH before sums, the template's attributes / count, the FinalV2 parts 8a's NOTES assume),
`strip/stage8a/check_all.lua` (the 769-script sums to `dump/check_reopen.txt`) + `strip/stage8a/compare_view.py`
(vs `dump/view1222`), then `strip/stage8a/ab.lua`.

### 8a: re-check after the reopen (22:22-22:24Z, read-only, Edit; lock taken 22:22:32Z after the lead released it)
`strip/stage8a/recheck.lua`: stages 5-7's scripts all at their after sums (FinalAnnounce.spec is now 80923 / 3617656225:
the lead's edits, the sum the lead gave); the 7 PUSH scripts at their before sums; the template 1,076 descendants (the
LaneA rebake kept the count), Version FinalV2, Design Final, Layout GameplayHUDNew, Redesign true, no MotionStyle,
AmmoCount false, 0 PT_; CrosshairStyle New, CoinFeed XP, SlotStyle Cards, KillFeed Strip / BottomLeft, KillBanner +
SpecialPrompt there. 8a's assumptions hold: no `Screen.Top` / Loadout / HealthBar / Controls / WeaponPanel / Killstreak /
root InkTank / ReloadBar; KeyBar = BoardBtn, GrenadeBtn, LobbyBtn, SettingsBtn + UIAspectRatioConstraint with no UIScale
under it; KillFeed = Kill1, Kill2; Crosshair = AmmoSlot, InkTank, Points, Reticle; Actions = QuickMeleeKey, ReloadKey,
ScoreboardKey; ModeLabel.Mode, ToastSlot, Minimap MapStyle Round; the 4 hidden parts that feed live code all there.
`strip/stage8a/check_all.lua` (769 scripts -> `dump/check_reopen.txt`) vs `dump/view1222` (`compare_view.py`): 767 the
same; the 2 that differ are the lead's Final.Announce (98949 / 2587967966) and FinalAnnounce.spec (80923 / 3617656225);
none gone, none new.

### Studio not drawing (the Mac screen was locked the whole time)
Probe: tween 0.00 after 0.41 s, 0 RenderStepped in 0.5 s, Heartbeat ~40 / s. The live Hud/ run undrawn (600 / 0 / 3)
differs from stage 7's drawn run only in the lead's two FinalAnnounce cases (one renamed, one added); every other case
has the same result, so Hud/ needs no drawing.

### Specs (A/B, read-only, 22:24-22:25Z, not drawing; `strip/stage8a/ab/`)
| Filter | Live (before 8a) | Seeded (8a) |
|---|---|---|
| Hud/ | 600 / 0 / 3 | 599 / 0 / 3 |
| CrossPlatform/ | 92 / 0 / 1 | 92 / 0 / 1 |
| SuperJump/ | 133 / 0 / 2 | 133 / 0 / 2 |
| Quests/ | 88 / 0 / 1 | 88 / 0 / 1 |
Hud/'s case diff, as NOTES predicted: + HudRedesignAim "(2026-10-29) a match start lands the mode label; the key bar gets
no V1 landing, at match start or on a respawn"; - HudRedesignCallouts "inkName: ..."; - HudScreens "(2026-10-08) centres
a pill's killer, gun and victim as one group; ..."; HudScreens "(2026-10-16) on a GameplayHUDNew layout the feed keeps 5
pills for 8 s" renamed "(2026-10-29) a KillFeed without FeedStyle gets the strip feed: 5 rows for 8 s, no pills";
StripFeed "... Design = Trythis: no KeyBar pose" renamed "... (2026-10-29) no KeyBar pose on any template". All ok.

### Push (22:25Z, `strip/stage8a/push.lua`)
The guard re-read all 7 scripts at their before sums, fetched + compared + compiled each after file, then
UpdateSourceAsync. Read back: all 7 at their after sums (the table above). Nothing deleted.

### Specs after the push, NOT drawing (one run, 22:25-22:26:58Z, `strip/stage8a/run/`)
Drawing probe: tween 0.00 after 0.41 s, viewport 1464 x 640 ("not reachable" again; read from the files).
| Filter | Passed / failed / skipped | vs stage 7's drawn run |
|---|---|---|
| Hud/ | 599 / 0 / 3 | the A/B's seeded run case for case (8a -1 net, the lead's FinalAnnounce +1) |
| CrossPlatform/ | 92 / 0 / 1 | same |
| UIKit/ | 128 / 3 / 1 | 3 motion cases fail undrawn (below) |
| Lobby/ | 494 / 3 / 0 | 3 motion cases fail undrawn (below) |
| Quests/ | 88 / 0 / 1 | same |
| SuperJump/ | 133 / 0 / 2 | same |
| "Settings" | 149 / 0 / 0 | same |
| Menus/ | 170 / 0 / 2 | same |
The 6 failures each wait for a tween / render-stepped motion to settle: UiFx "Button (detached, reduced motion)" x2 (a
fade still on; a hover scale 1.1 vs 1), UiFxOoze "rests on the authored shape, oozes while hovered and comes back when
left" (1.33 vs 1), LobbyDrips "the bound lobby shows the droplets at rest and drips only the hovered plate" (1.33 vs 1),
LobbySpawnShine x2 (the sweep stuck at -1). **Not 8a:** the reverse A/B (`strip/stage8a/ab_before.lua` ->
`ab_before/`, 22:27-22:28Z: the 8a code live vs the BEFORE copies seeded, same moment) fails the same 3 + 3 cases with
the pre-8a code; no UIKit, LobbyDrips or LobbySpawnShine spec names GameplayScreen, HudCallouts or FeedLook; both filters
passed drawn after stage 7 (131 / 0 / 1, 497 / 0 / 0). Owed: UIKit/ + Lobby/ re-run with Studio drawing.

### The live template: unchanged
After the runs (22:28Z): 1,076 descendants, FinalV2 / Final, 0 PT_, KillBanner + SpecialPrompt still there, KeyBar the
same 4 buttons; the 7 scripts at their after sums; the lead's Final.Announce / FinalAnnounce.spec / CombatTextScreen at
the lead's sums; no PT_ / Spec leftovers. Lock released 22:29:08Z.

### Owed at the next screen unlock (under the lock)
A playtest client draws 0 frames while the screen is locked (the match HUD never shows; the lead's note), so: re-run
UIKit/ + Lobby/ drawn, then a TDM playtest via the Gamemodes card: C1, K1, **K21a right after K1**, C2, K2, K21b after
the intro (expect SeenScales / ScalesNow {}, Rotation {0, 0}, cues Intro then Reland, the 4 hints visible ~1 s after the
intro cue with RiseY > 0, HintCount 4, Keys K / TAB / G / L, 0 errors), S6 + K17 then K21b with STOP = true (the hints
stay put on the respawn), K19b / K20 / K4 basics, K9 / S9, stop Play.

### 8a drawn re-run (23:16-23:24Z, `strip/stage8a/run_drawn/`; lock taken 23:15:56Z after the lead released it)
Screen unlocked, Studio in Edit. Drawing probe: tween 1.00 after 0.02 s, viewport 1464 x 721.
| Filter | Passed / failed / skipped | vs stage 7's drawn run |
|---|---|---|
| Hud/ | 599 / 0 / 3 | the undrawn 22:25Z run case for case |
| CrossPlatform/ | 92 / 0 / 1 | same |
| UIKit/ | 131 / 0 / 1 | same, case for case (the 3 undrawn misses pass) |
| Lobby/ | 496 / 1 / 0, then **497 / 0 / 0** on a re-run (23:24Z, `lobby_rerun.txt`) | same |
| Quests/ | 88 / 0 / 1 | same |
| SuperJump/ | 133 / 0 / 2 | same |
| "Settings" | 149 / 0 / 0 | same |
| Menus/ | 170 / 0 / 2 | same |
The one Lobby/ miss was LobbySpawnShine's "UiFx.Shine: Mask shapes the band, Sweep / Easing time a pass, ..." (a real-time
sample of a 1 s shine on a detached ImageLabel: -1 where > 0.9 was expected). It requires only TestKit, ScreenCloner, UiFx
and LobbyScreen, and it ran at ~23:17:10Z, the moment the user started a Play of their own (Studio stalls while a Play
starts). That Play (~23:17:15-23:23Z, not a session's: the lead confirmed) was left alone; the re-run after it passed all
497.

### 8a playtest (23:24-23:28Z, TDM on TidewaterPlaza via the Gamemodes card; kit K21a / K21b + K20, K19b, K4, S6 + K17)
Screen unlocked. Boot (LoadingDoneAt 12.3 s, drawing); K1, then **K21a** before the join; TDM joined via the card, the HUD
up 16.0 s later (Live, Intro, 0 errors).
- **K21b after the intro:** SeenScales {} and ScalesNow {} (no UIScale on Screen.KeyBar at any frame), Rotation {0, 0};
  cues Intro:Covered / Intro:Uncovered; the 4 hints shown 0.8-1.0 s after the uncover cue, Lobby first (31.999 s, then
  Grenade 32.126, Settings / Board 32.195), each risen 0.774 (Y scale 1.274 -> 0.5); HintCount 4, Keys K / TAB / G / L;
  0 errors. **No V1 KeyBar landing; Trythis' own hint rise intact.**
- **K20:** GO! and "30 Seconds Left!" shown then hidden (SpotCallout true / false), the "Revenge" feat on Final.Announce's
  stack; KillBanner, SpecialPrompt and SpotBanner never shown / true; 0 errors (as stage 7).
- **K19b:** kill rows at once (bots' splats): "miniWolf71 » splatfrost" at x 41, top 933.2 / bottom 961.5 (slot 0),
  BottomLeft, FredokaOne, frame 41 / 857.5 / 380 x 104, plus event rows; 0 errors (as stage 6).
- **S1 + K4:** the body 30, head 40 and head-hit splat landed (Kills 1); XP lines "[+3 Coins] Headshot", "[+5 Coins] Kill",
  Earned 11, Style XP; 0 errors.
- Capture: the Final HUD as before (round map, top-10 roster, scores, streak, the strip feed bottom left, HP 200 / 200,
  ability + gun cards, the 4 key hints bottom right), no V1 top bar.
- **S6 + K17 + K21b (STOP):** splatted at 2.1 s, back at 12.3 s (Player, GunSlots, Abilities, KillFeed shown; HP 1; 3
  slots); the hints' Y range was reset just before S6: the "Reland" cue came (167.3 s) and the hints stayed at Y 0.5 (RiseY
  0, no move at the respawn); still no UIScale, Rotation {0, 0}; 0 errors.
- Console: no script errors (asset loads only). K9 / S9, Play stopped ~23:28Z.

### After 8a (23:28Z)
Read back in Edit: the 7 scripts at their after sums; the template 1,076 descendants, FinalV2 / Final, 0 PT_; no PT_ / Spec
leftovers. Lock released 23:28:50Z. 8a's owed items are all done.

### 8b in prep (local only, from 23:31Z)
Base: `dump/view2330` (`view1222` + 8a's 7 after copies + the lead's 4 roster / announce copies; all 769 UIController /
Tests / DevTools scripts byte-identical with live at 23:30Z, `dump/check_2330.txt`). The lead's roster change (23:28Z:
Final.Roster 66674 / 70161924, FinalRoster.spec 45636 / 3071720391, Screen.Top10 rebaked with YouHighlight / YouOnLast
false; Final.Announce / FinalAnnounce.spec back at 98949 / 80923; template still 1,076) moved Hud/ to 600 / 0 / 3: 8b's
baseline. A helper writes 8b (GameplayScreen's bottom row, Controls key column + MatchHud's SetLobby, the BombEvent
hook, the hidden-only Actions entries) with the toast kept, and 8c (the toast + MatchHud's SetToast) on top of it,
decision-gated: the user / lead has not chosen keep or drop yet. If the template stage touches Top10, keep its
YouHighlight / YouOnLast attributes (the lead).
**The toast (2026-10-29, ~23:40Z):** the user's answer, relayed by the lead word for word: "Keep it". Stage 8c (drop the
toast + MatchHud's SetToast) is skipped: the toast and SetToast stay, so the rollback templates keep their GO! /
OVERTIME! / "1 MINUTE LEFT!" line. 8b goes ahead with the toast kept.

### 8b written (a helper, local, 23:31Z-00:25Z; `strip/stage8b/NOTES.md`), one change by the coordinator
GameplayScreen's bottom row and key column: the Loadout slots (+ the SwitchSlot click and touch row), the SpecialBtn, the
HealthBar (+ its pose, HP number, heal shine, pour), Killstreak, the WeaponPanel (+ switch, shine, slide), the Controls
column (key caps, R1 pills, the Inspect / Lobby rows, `:SetLobby`, the Inspect cap bump) and the Actions row's Map key
text; MatchHud's `options.SwitchSlot` / `options.Lobby`, the per-frame `SetLobby` call and the BombEvent hook with
`MatchHud.grenadeThrown`. The five gone frames join RETIRED_PARTS (hidden at bind where a template still has them). Kept:
the low-health edges + scrims, `:SetInspecting` (the crosshair's squid tilt reads it), ReloadKey's key per device, the
toast + `SetToast` (the user: "Keep it"). **The coordinator's change:** the Scoreboard / Quick Melee hints went into
RETIRED_PARTS too (the helper had dropped their hide), so FinalV2's bind keeps its 2 writes and old templates without a
KeyBar show no stale hints.
| Script | Before | After |
|---|---|---|
| `MatchHud.Screens.GameplayScreen` | 154232 / 822327928 (3,638 lines) | 103992 / 2707631293 (2,289 lines) |
| `UIController.MatchHud` | 148374 / 2521374069 | 148321 / 1640088117 (the CombatTextScreen wiring byte-identical: `MatchHud.diff`, `MatchHud_wiring.txt`) |
| `Tests.Hud.HudRedesignAim.spec` | 16042 / 3665044788 | 21713 / 2740450077 (+2 cases: the low-health edges; a template with the V1 bottom row binds safely) |
| `Tests.Hud.HudCues.spec` | 33052 / 1785517116 | 32772 / 467642061 (-1: "knows the viewer's own grenade leaving the hand") |
Checked here (00:38-00:41Z): after/ reproduces; the kept names are all still there; the 4 before copies and the copies
the proofs read outside the 23:30Z check (MobileController, InputController, HudEntry, InkWarning + its model) equal
live; FinalV2's template has Actions.Visible = false itself. Lock taken 00:41:27Z.

### 8b specs (A/B, read-only, 00:42-00:43Z, drawing; `strip/stage8b/ab/`)
Hud/ 600 / 0 / 3 -> 601 / 0 / 3 (+2 HudRedesignAim, -1 HudCues, as predicted); CrossPlatform/ 92 / 0 / 1, SuperJump/
133 / 0 / 2, Quests/ 88 / 0 / 1 both; every other case the same name and result.

### 8b push (00:44Z, `strip/stage8b/push.lua`)
The guard re-read all 4 at their before sums, fetched + compared + compiled each after file, then UpdateSourceAsync (all 4
in one call). Read back: all 4 at their after sums. Nothing deleted.

### 8b specs after the push, Studio drawing (one run, 00:44-00:45:41Z, `strip/stage8b/run/`)
Drawing probe: tween 1.00 after 0.03 s, viewport 1464 x 721 ("not reachable"; read from the files).
| Filter | Passed / failed / skipped | vs 8a's drawn runs |
|---|---|---|
| Hud/ | 601 / 0 / 3 | the A/B's seeded run case for case |
| CrossPlatform/ | 92 / 0 / 1 | same, case for case |
| UIKit/ | 131 / 0 / 1 | same, case for case |
| Lobby/ | 497 / 0 / 0 | same as the 23:24Z re-run, case for case |
| Quests/ | 88 / 0 / 1 | same |
| SuperJump/ | 133 / 0 / 2 | same |
| "Settings" | 149 / 0 / 0 | same |
| Menus/ | 170 / 0 / 2 | same |

### 8b playtest (00:46-00:53Z, TDM on TidewaterPlaza via the Gamemodes card; kit K22a-g + S7)
Screen unlocked. Boot (LoadingDoneAt 13.5 s, drawing); TDM joined via the card, the HUD up 20.2 s later (Live, Match,
Playing, 0 errors: the new GameplayScreen and MatchHud bind together).
- **K22a:** bound, rig, strip feed, MapKey "M"; no V1 fields left in the Inspect; no Loadout / HealthBar / Controls /
  WeaponPanel / Killstreak; Actions hidden, ScoreboardKey / QuickMeleeKey hidden (RETIRED_PARTS), ReloadKey shown inside;
  the device round trip: Reload key "R" / "" (touch) / "X" (pad) / "R", KeyBar hidden on touch, the kill feed, special
  prompt and map card at their touch spots and back; 0 errors. (MapKeyCap stayed true on touch: Trythis re-shows it every
  frame, unchanged code; see the finding in 8b's NOTES.)
- **K22b (2 / 3 / 1):** the held card and the rig's gun follow each key (Ink Pistol, Ink RPG, Ink Sniper; the held card
  144 px), no GameplayScreen Items; 0 errors.
- **S7 + K22e:** a 150 body hit, 200 -> 50 HP: Final's HP bar to 0.25 at 2.1 s, back to 1 by 6.7 s; the low-health edges
  shown 2.10-3.57 s (deepest band 0.352), hidden above 30 %; base zones back (2); 0 errors.
- **K22f:** "RELOAD" with the key cap "R" at 2.2 s (5 presses): InkWarning's copies of the hidden Points.Label /
  ReloadKey.Keycap work; 0 errors.
- **K22c:** not armed (ServerRole Match, QuitCombatLock 0: no combat lock on a match server), as the helper said.
- Capture: the Final HUD as before (strip feed rows bottom left, HP 200 / 200, gun + ability cards, key hints, round map,
  roster, scores), no V1 bottom row.
- **The Lobby key:** the first L press (and a click on the L hint) came just as the TDM round ended on the score limit
  (team 2 30 splats: the console) and was ignored (PressLobby only acts while the round HUD shows: by design). In the
  next round (FFA, same match server) a read-only listener saw L arrive (processed false), the model sent its request
  (Sent 1) and the player left: "combatant 4 quit", "Studio trip ... ends (Quit): back to the lobby", Deployed false. The
  press path itself (`_hookLobbyKey`, `PressLobby`, hudNewActions' Lobby) is byte-identical in 8b's MatchHud diff.
- Console: no script errors (asset loads only). K9 / S9, Play stopped ~00:52Z.

### After 8b (00:53Z)
Read back in Edit: the 4 scripts at their after sums; the lead's Final.Roster / Final.Announce at the lead's sums; the
template 1,076 descendants, FinalV2 / Final, 0 PT_; no PT_ / Spec leftovers. Lock released 00:53:23Z. Stage 8 is done
(8c skipped: the toast stays).
