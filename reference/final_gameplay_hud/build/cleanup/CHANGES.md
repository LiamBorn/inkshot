# Old gameplay HUD cleanup: CHANGES (2026-10-28)

The user (2026-10-27): "Look at the entire Gameplay HUD and delete and remove anything that isn't part of the new HUD
1. Remove all the old Gameplay UI 2. Remove all the old Gameplay UI Scripts". Done in WIP by the side session of the
FinalGameplayHUD polish lead, with the lead's OK and conditions (PLAN.md is the plan and the evidence). All times UTC.

**Result:** 29 old match-HUD items (14,452 instances) are gone from `StarterGui.UI.Drafts`, together with the dev tool
`HudV1Template`, the spec `Hud/HudRedesignTop`, and the 24 Scaler scripts inside the removed templates. 18 specs were
pointed at the live template, and the quest banner covers the Final HUD again. The live HUD is byte-for-byte unchanged
(§6). Specs are green, with Studio drawing (§5). No live game module was edited or deleted.

| When | Step |
|---|---|
| 00:16 | Read-only dump of the live place (1,601 scripts) for the require graph (`tools/studio_dump.lua`) |
| 00:19 | Backup: 30 Drafts items serialized to `backup/templates/*.rbxm`, each verified |
| 00:23-00:47 | Baseline spec runs; spec patches checked read-only from a seeded FreshRequire loader (`specs/patchpreview*`) |
| 00:53 | The plate row's name look captured from TrythisPlates (kept as spec constants, §3) |
| 00:58:00 | Deletion, one execute_luau call: its scripts saved to `backup/scripts/predelete` first |
| 00:58:26 | 18 specs pushed (checksum-guarded); HudRedesignTop.spec and HudV1Template saved, then deleted |
| ~00:58:40 | `UI.QuestCompletedScreen.CoverParts` set to Final's parts (§4) |
| 00:59-01:00 | The baseline filters re-run (Studio drawing) |
| ~01:00 | The live HUD re-read: identical to the 00:57 read (§6) |

## 1. Removed from StarterGui.UI.Drafts (29 items, 14,452 instances)
Instances include the item itself. Each item is backed up as `backup/templates/<Name>.rbxm`.

| Item | Inst. | What it was |
|---|---|---|
| GameplayHUDScreen_FinalV1 | 1,044 | the 10-21 Final HUD, parked by the 10-27 polish |
| GameplayHUDScreen_TrythisCards | 1,641 | the 10-19 Trythis HUD with the gun cards |
| GameplayHUDScreen_TrythisPlates | 1,549 | the 10-19 Trythis HUD with the plate gun row |
| GameplayHUDScreen_HUDNew | 1,261 | the 10-16 GameplayHUDNew HUD |
| GameplayHUDScreen_GameplayNew | 965 | the 10-14 GameplayNew HUD |
| GameplayHUDScreen_PreGameplayNew | 874 | the V1 (10-11 redesign) HUD; `HudV1Template` handed it to 10 specs |
| GameplayHUDScreen_PreRedesign | 800 | the HUD before the 10-11 redesign |
| GameplayHUDScreen_PrePolishing2 | 675 | before GameplayPolishing2.0 (10-08) |
| GameplayHUDScreen_PreIcons | 662 | 10-07, before the ability icons |
| GameplayHUDScreen_Group356_PrePolish | 536 | Group 356 before polish |
| GameplayHUDScreen_Group356_BigTop | 535 | Group 356 variant |
| GameplayHUDScreen_Group353 | 426 | Group 353 HUD |
| GameplayHUDScreen_Group307 | 527 | the HUD before 10-04 |
| GameplayHUDScreen_PictureHpBar | 18 | `Screen.Player` before fix7 (10-18) |
| FinalGameplayHUDScreen_Import | 365 | Figma FinalGameplayHUD import (10-21) |
| NewPolishedHUDScreen_Import | 33 | Figma polish import, XP Feed + NewCrossHair (10-27) |
| GameplayHUDNewScreen_Import | 809 | Figma GameplayHUDNew import (10-16) |
| GameplayHUDTrythisScreen_Import | 565 | Figma Trythis import (10-19) |
| GameplayHUDWeaponSlotsScreen_Import | 99 | Figma WeaponSlots import (10-19) |
| GameplayNewScreen_Import | 527 | Figma GameplayNew import (10-14) |
| GameplayPolishing20Screen | 76 | Figma GameplayPolishing2.0 import (10-08) |
| GameplayPolishingScreen | 90 | Figma Gameplay Polishing import (10-06) |
| GameplayPolishingScreen2 | 115 | Figma Gameplay Polishing 538:2173 import (10-07) |
| HudRedesignBackups (folder) | 119 | the 10-11 redesign's key-column pills (Controls_Pills) |
| Backups.EnemyHealthbar_Video | 11 | the 10-07 enemy bar restyle |
| Backups.EnemyHealthbar_Figma | 12 | the Figma enemy bar before it |
| Backups.WeaponPanel_Single | 12 | the GameplayPolishing2.0 weapon plate |
| CombatTextScreen_Group317 | 26 | an old combat-text screen (borderline 1: the lead said remove) |
| CombatTextScreen_PreMotion | 80 | the combat-text screen before the 10-11 feed motion (borderline 1) |

Kept on purpose: `Drafts.Backups` (it still holds `QuestBannerGlow`, the quest banner's), `StageMapScreen_Group311`,
`StageMapScreen_Teleporting` and `LeaderboardQuestsScreen_Import` (borderline 2: other screens with their own specs and
rollbacks), and every non-HUD draft. Drafts went from 69 children / 26,727 descendants to 43 / 12,275. Run-time effect:
none. `UiTemplateService` never copies Drafts to clients, and no live script names any removed item in code (PLAN.md §2).

## 2. Scripts removed
| Script | Bytes / checksum | Why |
|---|---|---|
| `ServerStorage.DevTools.HudV1Template` | 1203 / 4080057848 | dev tool. It only handed 10 specs the parked V1 template; the specs now read the live one. |
| `ServerStorage.Tests.Hud.HudRedesignTop.spec` | 23848 / 2920723687 | all 7 cases drew V1 parts (top bar, kill bar, V1 feed rows). They fail on the live template, so it is a removed-template-only spec. |
| 24 `Scaler` LocalScripts | 77,694 bytes in all | inside the removed templates (22 + the 2 CombatText ones); they never ran (Drafts never reach a PlayerGui) |

Each was saved (Source, full path, checksum) seconds before its `:Destroy()`: `backup/scripts/predelete/`.
**No live game module was deleted.** The require graph (PLAN.md §2) reaches every match-HUD module. The old-design code
that MatchHud still requires is listed in §8 for the user to decide on.

## 3. Specs edited (18), pushed with a checksum guard
Before = the live source at 00:16 (equal to the checksum checked at push time). Cases = passing cases before → after.

| Spec | Before | After | Cases | What changed |
|---|---|---|---|---|
| Hud/CrosshairRig | 76951 / 3387523851 | 76802 / 3104507336 | 43 → 43 | `V1(...)` dropped: now runs on the live template (every case passes there) |
| Hud/HudOverlays | 16176 / 3682043426 | 16031 / 188149929 | 11 → 11 | same |
| Quests/QuestBurst | 26992 / 807392281 | 26847 / 1997687098 | 13 → 13 | same |
| Hud/HudCues | 35226 / 2202436858 | 32957 / 497038177 | 18 → 18 | V1 + the 5 Drafts lookups dropped; "finds every cap" checks the live (Final) caps |
| Hud/HudPolish | 67455 / 1648279615 | 36782 / 1638871726 | 22 → 13 | 9 V1-only cases out (ring countdown, time call-outs, special pill, V1 damage arrow x2, map-card keys, HealthBar hit effect, polish layout). Gooey border retargeted: the live border's 17 + 17 images (V1: 8 + 8). Teammate bars retargeted: the V1 HealthBar shading comparison dropped (EnemyBars keeps that shading as its own HEALTH_SHADE). |
| Hud/HudRedesignAim | 30240 / 2507334992 | 13801 / 2348184429 | 11 → 4 | 7 V1-only cases out (HealthBar HP number / low-health edges, weapon plate, Grenade shortcut, key pills, V1 match-start poses) |
| Hud/HudScreens | 120373 / 3869195657 | 58436 / 1925153419 | 43 → 25 | 17 V1 GameplayScreen cases + the V1 AbilityBar describe out; "5 pills for 8 s" kept for the live layout (its other-layouts half dropped) |
| Hud/HudRedesignCallouts | 56599 / 3254730662 | 22383 / 615527023 | 18 → 7 | the V1 kit describes (call-outs, AbilityBar, Redesign gate) and the 3 team call-out cases (they ran only on the parked Trythis template; Final shows team lines on its announcement plate) out. The GameplayHUDNew countdown / damage arc / points-feed cases run on the live template. |
| Hud/GameplayHUDNew | 58652 / 1246283268 | 24141 / 299196756 | 18 → 8 | template() = the live template. 4 HUDNew-design cases out (its own parts, layout, round, coin lines) plus 6 Trythis-template cases; "leaves nothing behind" kept; both pure-helper cases kept |
| Hud/GameplayNew | 13641 / 1230486176 | 3440 / 3866778287 | 6 → 2 | the 4 cases that drew a round on the parked GameplayNew template out. "Binds nothing" now also checks the live HUD; pure helpers kept. |
| Hud/GameplayHUDCards | 66352 / 2294984709 | 89213 / 3463873989 | 20 → 20 | live card template only; the rollback-binds-plates half out. **Kept coverage:** the name's look is checked against the plate row's look + 525 x 36.25 px size, captured from TrythisPlates before it went (`PLATE_NAME_LOOK`, 440 lines; `specs/plate_name_look.json`). |
| Hud/FinalHud | 29866 / 1613716566 | 28616 / 2511184764 | 7 → 6 | live Final template only; "the Trythis template binds no Final parts" out |
| Hud/StripFeed | 63147 / 332716689 | 60187 / 765683789 | 26 → 24 | the HUDNew-template pills case and the Trythis-template case out; the Final case reads the live template only |
| Hud/FinalCoins | 50460 / 3560883563 | 50182 / 2169371569 | 26 → 26 | realTree = the live Final template (the Final draft / import fallbacks were never reached) |
| Hud/CrosshairNew | 42647 / 358391063 | 42009 / 121796793 | 16 → 16 | the "FinalV2 draft" case, which always skipped (that draft is the live template), out |
| CrossPlatform/TouchLayout | 56118 / 2249742761 | 55173 / 3507539614 | 25 → 25 | `hudTemplates()` = the live template only (the parked Trythis / FinalV1 checks went) |
| SuperJump/Map/MapHint | 17745 / 3689093451 | 17266 / 2947626917 | 4 → 4 | `hudTemplates()` = the live template only (the Group 311 stage-map backup stays) |
| Quests/QuestToast | 18582 / 482613744 | 18994 / 2718647677 | 11 → 11 | V1 dropped; the 4 cover cases run on the live FinalV2 template and expect Timer, PointsL, PointsR, Top10 (§4) |

69 cases were removed. Each one only drew a removed template (V1, HUDNew, Trythis or GameplayNew designs), checked a
removed rollback, or was a skip for a draft that no longer exists. 7 cases were retitled: `specs/removed_cases.json`
lists the old names. The lead's coverage rule: where a spec read a removed draft only as reference geometry, the numbers
were kept as constants. The only such check was GameplayHUDCards' plate-row look. CrosshairNew's import picture spots and
FinalCoins' import sizes were already constants in those specs. Before / after copies: `specs/before`, `specs/after`;
edits: `tools/spec_edits/*.py` + `tools/patch_specs.py`.

## 4. Quest banner: covers the Final HUD again (the lead's call)
Found during the spec work. `UI.QuestCompletedScreen.CoverParts` named only V1 / GameplayNew / Trythis parts, so since
the 10-21 Final swap the "Quest Completed" banner covered nothing on the live HUD. QuestToast.spec only passed because it
used the parked V1 template.
- Old: `Top.TopBar, Top.Roster, Top.Score, Top.Clock, Top.GameInfo, Top.Ally, Top.Enemy, AllyPoints, EnemyPoints, Leading`
- New: `Timer, PointsL, PointsR, Top10`. Mapped by role: score bar / score pill / points splats → PointsL + PointsR;
  clock + mode → Timer; roster / kill bar / team rows → Top10. Leading! has no Final part. No TagCounter, because the
  old list had no top-right counter.
- The old list is kept as the screen's `CoverPartsPreFinal` attribute. Rollback: `tools/rollback_coverparts.lua`.
- On Final none of the four has a UIScale of its own, and Final's binders pose them by Position / Size. So the banner
  shrinks each with its own `QuestCover` UIScale. It never falls back to `Visible`, which Final sets every frame.
- Proof: Quests/ 88 / 0 / 1. QuestToast's cover cases on the live FinalV2 template assert that CoverParts resolves to
  exactly Timer, PointsL, PointsR, Top10; that the banner covers 4 parts, all shrunk below 0.01; and that each is put
  back without a trace.
- Not seen live in a match yet (no playtest in this task).

## 5. Spec results (the baseline filters), before / after
Both runs had Studio drawing: a 0.05 s tween finished, viewport 1464 x 721.

| Filter | Before (00:23) | After (01:00) | Difference |
|---|---|---|---|
| Hud/ | 676 / 0 / 4 | 607 / 0 / 3 | 69 removed cases (§3); 1 skip gone (CrosshairNew's FinalV2-draft skip) |
| CrossPlatform/ | 92 / 0 / 1 | 92 / 0 / 1 | none |
| UIKit/ | 131 / 0 / 1 | 131 / 0 / 1 | none |
| Lobby/ | 497 / 0 / 0 | 497 / 0 / 0 | none |
| Quests/ | 88 / 0 / 1 | 88 / 0 / 1 | none (the 4 cover cases now on FinalV2) |
| SuperJump/ | 133 / 0 / 2 | 133 / 0 / 2 | none |
| "Gameplay" (substring) | 150 / 0 / 2 | 95 / 0 / 1 | the same removed cases, counted by their names |

Passed / failed / skipped. **No failures.** Case-level check: 1,625 passing names before, 1,556 after. The 69 missing
ones are exactly the planned removals, and the 7 retitled cases pass under their new names. A collect-only pass loads
every spec in these folders without an error (1,626 → 1,556 cases; skips 9 → 8). The remaining skips are the playtest-only
specs and CrossPlatform/Coverage's "(GameplayNew) 4 is the Special" case, which already skipped before. Reports:
`specs/baseline/`, `specs/afterrun/`, `specs/*_cases.json`.

## 6. The live HUD is untouched
Read before (00:57) and after (01:00) in the same way: `proof/live_before.txt`, `proof/live_after.txt`. Identical.
- `UI.GameplayHUDScreen`: Version FinalV2, Design Final, Layout GameplayHUDNew, 1,074 descendants; Crosshair
  CrosshairStyle New; CoinFeed Style XP; XPFeed DesignBottom 809.8 (template attribute and the module's default).
- Checksums unchanged: CrosshairRig 112704 / 1398296116, Final 36534 / 998270947, Final.Coins 87389 / 3433801882,
  Final.XPFeed 46080 / 2744563112, Final.Goo 21686 / 255739928, plus MatchHud 152025 / 2108705947, GameplayScreen
  228640 / 2929813250, GameplayHUDNew 93357 / 3962750928, Trythis 68414 / 860023408, Cards 48273 / 2471435761,
  Final.Roster 64130 / 3298905133, Final.Announce 95662 / 959604348, HudCallouts 105690 / 3942307649, QuestToast
  34113 / 574308555.
- The only live object that changed is `UI.QuestCompletedScreen`: two attributes (§4).

## 7. Rollbacks that stop working (revive by inserting the .rbxm into Drafts first: backup/README.md)
| Rollback | Needs |
|---|---|
| `final_gameplay_hud/build/polish/rollback.lua` (+ `polish/swap.lua`) | GameplayHUDScreen_FinalV1 |
| `final_gameplay_hud/build/lead/rollback.lua` (+ `lead/swap.lua`) | GameplayHUDScreen_TrythisCards |
| `gameplay_hud_trythis/build/weapons/rollback.lua` (+ `swap.lua`) | GameplayHUDScreen_TrythisPlates / _TrythisCards |
| `gameplay_hud_trythis/build/lead/rollback.lua` (+ `swap.lua`) | GameplayHUDScreen_HUDNew |
| `gameplay_hud_new/build/lead/code/rollback.lua` (+ `swap.lua`) | GameplayHUDScreen_GameplayNew / _HUDNew |
| `gameplay_hud_new/build/lead/code/fix7_rollback.lua` | GameplayHUDScreen_PictureHpBar |
| `gameplay_new_live/code/rollback.lua` (+ `swap.lua`) | GameplayHUDScreen_PreGameplayNew / _GameplayNew |
| `hud_redesign/code/template/rollback.lua` | GameplayHUDScreen_PreRedesign |
| `enemybar_video/restore_figma.lua` (+ `code/new/restore_figma.lua`) | Backups.EnemyHealthbar_Video / _Figma |

The attribute switches inside live modules still work, because no code changed: CrosshairStyle "Rig" / "Classic",
CrosshairRig NewStyle = false, GaugeStyle "Pill", CoinFeed Style "Goo", CombatTextScreen PointsFeedOnHudNew. Some
live-template notes name removed rollbacks: TrythisNote, CardsNote, FinalNote and PolishNote on
`UI.GameplayHUDScreen`. They are stale now. Left as they are because the live template must not be touched; change
them only if the user wants.

(2026-10-28, the staged strip: STRIP.md) Most of those switches went with the code they chose: GaugeStyle "Pill" in
stage 1, CoinFeed Style "Goo" and CrosshairStyle "Rig" / NewStyle = false in stage 3 ("Rig" and no style now draw
NewCrossHair, no Style the XP Feed's coins). A rollback template revived from its .rbxm draws less than it did:
STRIP.md lists what each stage took from which template.

(2026-10-29, stages 5-7) What a revived rollback template no longer gets (nothing errors or half-draws):
| Rollback (template) | Stage 5 (Trythis top bar) | Stage 6 (StripFeed top-right rows) | Stage 7 (HudCallouts old looks) |
|---|---|---|---|
| `polish/rollback.lua` (FinalV1) | nothing | nothing (it has FeedAnchor BottomLeft) | nothing |
| `lead/rollback.lua` (TrythisCards), `gameplay_hud_trythis/build/weapons/rollback.lua` / `swap.lua` (TrythisPlates / TrythisCards) | the clock, score pills, meter + tick, player cards, Leading! badges (hidden at bind; the round map + key hints stay) | the kill feed draws bottom left (x 41, y 802-961, over the lower part of their round map) instead of top right | the kill banner (feats) and the pill (notifications move to the toast line; no special "Press F") |
| `gameplay_hud_trythis/build/lead/rollback.lua` (HUDNew) | - | - (no strip feed) | as the Trythis row |
| `gameplay_hud_new/build/lead/code/rollback.lua`, `gameplay_new_live/code/rollback.lua` (GameplayNew / PreGameplayNew) | - | - | everything HudCallouts drew: "1 MINUTE LEFT!" and notifications on the toast line; no countdown, no 30 s call-out, no feats |
| `hud_redesign/code/template/rollback.lua` (PreRedesign) | - | - | as GameplayNew |

Switches that stop doing anything: KillFeed `FeedAnchor` / `LeadInset` (stage 6: every strip feed is the bottom-left
one; FinalHud.spec still checks the template's FeedAnchor), the ScreenGui's `MotionStyle` "Goo" and `Redesign` in
HudCallouts (stage 7; GameplayScreen / MatchHud still read them), Countdown `RingTint = false` now means no countdown.

(2026-10-29, stage 8a: GameplayScreen's V1 top, pill feed and KeyBar landing) What a revived rollback template no longer
gets (nothing errors or half-draws: parts nothing draws any more are hidden at bind; the goal line and the toast stay):
| Rollback (template) | Stage 8a |
|---|---|
| `polish/rollback.lua` (FinalV1) | the V1 KeyBar landing (as FinalV2) |
| `lead/rollback.lua`, `gameplay_hud_trythis/build/weapons/rollback.lua` / `swap.lua` (TrythisCards / TrythisPlates) | nothing (their KeyBar landing was already skipped by the Trythis check) |
| `gameplay_hud_trythis/build/lead/rollback.lua` (HUDNew) | the pill feed (it gets the strip feed bottom left) and the KeyBar landing |
| `gameplay_hud_new/build/lead/code/rollback.lua`, `gameplay_new_live/code/rollback.lua` (GameplayNew / PreGameplayNew) | GameplayNew: the pill feed (-> strip), the KeyBar landing. PreGameplayNew: also the score boxes + timer and the top-10 cards (Top.TopBar / Top.Roster hidden), the KeyBar's Grenade / Leaderboard shortcuts (hidden) |
| `hud_redesign/code/template/rollback.lua` (PreRedesign) | the score boxes, timer and kill bar (hidden), the pills (-> strip), the KeyBar shortcuts (hidden) |
| `gameplay_hud_new/build/lead/code/fix7_rollback.lua` (PictureHpBar) | nothing |

Switches that stop doing anything (8a): the ScreenGui's `TeamColors` (it tinted the score plates / cards), KillFeed's
`FeedStyle` (every KillFeed is a strip feed; FinalHud.spec still asserts it on the template) and `FeedColors`, Kill1's
`FeedStyle = "Polishing2"`, `MotionStyle = "Goo"` in GameplayScreen (only the InkFx layer still depends on "Splat").

(2026-10-30, stage 8b: GameplayScreen's bottom row and key column) What a revived rollback template no longer gets
(nothing errors; the five gone frames and the Actions row's Scoreboard / Quick Melee hints are hidden at bind):
| Rollback (template) | Stage 8b |
|---|---|
| `polish/rollback.lua` (FinalV1), `lead/rollback.lua`, `gameplay_hud_trythis/build/weapons/rollback.lua` / `swap.lua` (TrythisCards / TrythisPlates), `gameplay_hud_trythis/build/lead/rollback.lua` (HUDNew), `fix7_rollback.lua` (PictureHpBar) | nothing (none of the parts) |
| `gameplay_hud_new/build/lead/code/rollback.lua`, `gameplay_new_live/code/rollback.lua` (GameplayNew / PreGameplayNew) | GameplayNew: its Controls column (the "Lobby [L]" row and AdminDashboard's "Admin ]" match row cloned into it); L still works. PreGameplayNew: also the weapon slots, the root HealthBar (**no HP bar at all**), the gun plate |
| `hud_redesign/code/template/rollback.lua` (PreRedesign) | as PreGameplayNew (slots, HP bar, gun plate, Controls column) |
The 10-04..10-08 templates without a rollback script lose the loadout, the HP bar, the Controls column and (356, PreIcons)
the killstreak meter; their Actions row keeps Reload (+ Map, now with its authored key text). Switches: none new.

## 8. Old-design code that MatchHud still requires (not stripped; the user decides)
Full analysis, with line ranges, call sites and specs: `report/OLD_BRANCHES.md` (written by a read-only helper against
the pre-cleanup dump; module sizes and line numbers are unchanged). Spot-checked in the code: GameplayNew's bind at
MatchHud.lua:923-930, GameplayScreen's "Trythis"-only KeyBar checks at :4586 / :4803, the Settings preview's per-class
rig in CrosshairPreview.lua.

| Code | Size | On FinalV2 | What stripping takes |
|---|---|---|---|
| Screens/GameplayNew (10-14 binder) | 50,515 B, 1,412 lines, all old | never bound (MatchHud binds it only for Layout "GameplayNew") | delete the module. MatchHud: the require (:162), the bind branch (:923-930), `gameplayNewCooldowns` (:765-783), "GameplayNew" in the board-hook test (:932). Keep `gameplayNewActions`: `hudNewActions` builds on it. Specs: Hud/GameplayNew (delete), GameplayHUDNew (the require + one assert), MapHint (uses `GameplayNew.TouchSlots`; GameplayHUDNew.TouchSlots exists), HudKeycaps' GameplayNew cap rows. Effort S, risk none. |
| Screens/AbilityBar (V1 ability bar) | 26,748 B, 722 lines | binds 0 slots: no Ability1Btn-3Btn on FinalV2. It only toggles `Abilities.Visible`, which GameplayHUDNew already does. | delete the module + its MatchHud wiring (:154, :292, :669-671, :950-952, :2123-2126, :3060-3082, :3398). Its HudMotion `punch` / `Shine` users go with it. Effort S. |
| HudMotion (10-11 redesign) | 14,449 B, 402 lines; ≈4.4 KB old | live: the presence timeline, Intro / Reland, stamp curves | keep. Prune `Shine` (:300-399), `punch` (:264-270) and the intro keys for missing parts (:63-86) after GameplayScreen, AbilityBar and HudCallouts lose their old paths. Specs: Hud/HudMotion (:207, :240). |
| HudKeycaps (10-11 redesign) | 21,929 B, 563 lines; ≈20 lines old | live: draws Final's key hints (Trythis MapAndKeys) | keep. Drop the cap rows for parts FinalV2 lacks. |
| GameplayHUDNew non-Final designs | 93,357 B; ≈36 KB / ≈1,000 lines old | Final uses the Final branch + Cards + Trythis MapAndKeys | strip the HUDNew base (no Design), the plate gun row (no SlotStyle "Cards") and the CoinFeed Line1/Line2 coin lines. That also ends the per-frame CoinFeed.Visible flip with Final.Coins. Effort M. |
| Trythis full design | 68,414 B; ≈33 KB / ≈910 lines old | MapAndKeys only (round map + key hints) | strip the Design "Trythis" top bar; keep the map, the keys and `strokeText` (Final uses it). Effort M. |
| CrosshairRig "Rig" / "Classic" | 112,704 B; per-class Rig ≈11 KB / 280 lines, pill gauge ≈3.7 KB / 69 lines | matches draw "New". **The Settings crosshair preview still draws the per-class rig** (CrosshairPreview.lua). | the pill gauge (GaugeStyle "Pill") can go now. "Rig" can only go after the preview moves to "New" and the polish rollback (FinalV1 / NewStyle = false) is retired. "Classic" = GameplayScreen's old vertical ink tank path. Effort M. |
| Final.Coins orange "Goo" line | 87,389 B; ≈33 KB / ≈870 lines old | Style "XP" (Final.XPFeed shows the lines) | strip after the polish is signed off (it is the polish rollback: CoinFeed Style "Goo"). Hud/FinalCoins covers it. Effort M. |
| GameplayScreen V1 paths | 228,640 B; ≈130 KB / ≈3,450 lines old | live: crosshair rig hookup, kill feed (StripFeed), border, damage, HP bridge | strip in stages (top bar, kill bar, pill feed, loadout, HP bar, weapon panel, key column, card minimap). Effort L. **Careful:** hidden V1 parts inside the live template still feed live code (see §9). |
| Also old-only | CombatTextScreen "+5p" feed ≈44 KB (off on every GameplayHUDNew layout since 10-16); DamageArcs ink crescent ≈6 KB; HudCallouts old looks ≈26 KB; StripFeed top-right rows ≈15 KB; FeedLook pill looks ≈5.6 KB | | see the report; suggested order there: GameplayNew → AbilityBar → DamageArcs crescent → points feed → (after polish sign-off) Goo line + pill gauge → HUDNew / Trythis / StripFeed → HudCallouts → GameplayScreen |

About 420 KB of the ≈1.3 MB in these modules only runs for old designs on FinalV2.

(2026-10-29) Stages 1-7 of the staged strip (§11) have taken out every row above except GameplayScreen's V1 paths
(stage 8, next), CrosshairRig's "Classic" (GameplayScreen's old ink tank: stage 8), HudMotion / HudKeycaps pruning, the
FeedLook pill looks (go with GameplayScreen's pills) and the CombatTextScreen "+5p" feed (parked: the lead's).
(22:25Z; checked 23:28Z) Stage 8a took GameplayScreen's V1 top bar / timer / scores, top-10 kill bar, 10-11 redesign top (the mode label's
landing stays), pill feed with FeedLook's pill-only helpers, ShowPoints, the never-shown reload bar and the V1 KeyBar
landing; GameplayScreen is 154,232 B (3,638 lines) now. (10-30 00:44Z; checked 00:53Z) Stage 8b took its bottom row
(Loadout / SpecialBtn / HealthBar / Killstreak / WeaponPanel), the Controls key column with MatchHud's `SetLobby`, and the
BombEvent hook; GameplayScreen is 103,992 B (2,289 lines). The toast stays (the user). Of the rows above, GameplayScreen's
V1 paths are done except the CrosshairStyle "Classic" ink tank / bubbles / ammo group and the card minimap (MapStyle not
"Round"), which no stage has taken yet.

## 9. Findings for the user / lead (nothing changed for these)
1. **Hidden V1 parts in the live template still feed live code.** Keep them if the template is ever trimmed:
   - `Crosshair.InkTank.Fill`: GameplayScreen computes the ink share on it before feeding the rig's arc.
   - `Crosshair.Points.Label` and `Actions.ReloadKey.Keycap`: InkWarning copies them for NO INK / RELOAD.
   - `ModeLabel`: MobileController measures it to place the touch buttons.

   The live template also still carries `CoinFeedOld` (19 instances).
2. **GameplayScreen's KeyBar checks name only Design "Trythis", not "Final".** So on FinalV2 the key-hint bar also gets
   the old V1 KeyBar landing (match start and every respawn) on top of its own hint motion. This is the helper's reading
   of the code; it has not been seen live. (2026-10-29) The user: "Drop it" (asked "Drop the old V1 landing animation
   from the key hints?"): it went in strip stage 8a (22:25Z; §11, STRIP.md).
3. **The Settings crosshair preview shows the old per-class shapes**, while matches draw NewCrossHair for every gun.
4. The live template's TrythisNote / CardsNote / FinalNote / PolishNote name rollbacks that are gone (§7).
5. (2026-10-30, seen in the 8b playtest; old code, unchanged) **On touch the round map's "M" key cap most likely stays on
   screen.** GameplayScreen hides it once per device change (`mapKeyText` is "" on touch: the card itself is the MAP
   button), but Trythis sets it Visible every frame (`setVisible(self._mapCap, ct > 0)`), and Trythis wins. Seen under the
   HUD's device override (K22a: MapKeyCap true on touch), not on a phone.

## 10. Tools (build/cleanup/tools)
`studio_dump.lua` + `unpack_dump.py` (read-only dump of the place), `rbxl_dump.js` (reads a .rbxl/.rbxm with Node's
zstd), `require_graph.py` (entry points + require / path edges), `mentions.py` (code vs comment mentions),
`patch_specs.py` + `spec_edits/` (exact edits on the before copies), `push_specs.lua` (checksum-guarded push + the two
deletions), `delete_templates.lua` (the deletion), `capture_plate_look.lua`, `rollback_coverparts.lua`, `serve.py`
(the local file server; port 8897 during the task).

## 11. The staged strip of the old code (2026-10-28 / 29: STRIP.md)
The user (via the lead, 10-28): strip the old code in stages, specs and a quick playtest after each; (10-29) "Yes,
continue". Every stage: checksum-guarded push of the helper-written after copies (`strip/<stage>/`), the 8 filters with
Studio drawing, the live template re-read (FinalV2, 1,076 descendants: unchanged by every stage), a quick TDM playtest
under the shared lock. **No stage changed what players see on the live HUD.**

| Stage | What went | Scripts (after sums: STRIP.md) | Hud/ after | Playtest |
|---|---|---|---|---|
| 1 (10-28, 01:51Z) | GameplayNew + AbilityBar modules and their MatchHud wiring, the pill gauge; the Settings preview draws NewCrossHair | see STRIP.md | 605 / 0 / 3 | passed |
| 2 (02:42Z) | the DamageArcs ink crescent | see STRIP.md | 610 / 0 / 3 | passed |
| 3 (21:00Z) | Final.Coins' orange "Goo" line, CrosshairRig's per-class "Rig" | see STRIP.md | 597 / 0 / 3 | passed |
| 4 (23:42Z) | GameplayHUDNew's non-Final designs | see STRIP.md | 599 / 0 / 3 | passed |
| 5 (10-29, 12:09Z) | Trythis' full top bar (clock, score pills, meter, player cards, Leading! badges); the round map, key hints and `strokeText` kept | Trythis 32267 / 3206988191, GameplayHUDNew 56404 / 1388029802, GameplayHUDNew.spec 34316 / 231787056, TouchLayout.spec 54493 / 1584677543 | 604 / 0 / 3 | 4 hints, round map, map rule, XP lines; 0 errors |
| 6 (12:15Z) | StripFeed's 10-19 top-right rows, the LeadInset spring, the FeedAnchor choice, the Barlow switch | StripFeed 62109 / 3442996267, StripFeed.spec 49204 / 1115574945 | 598 / 0 / 3 | rows bottom left at x 41 / y 933.2, the Mine gold strip, FredokaOne; 0 errors |
| 7 (12:20Z) | HudCallouts' kill banner drawing, SpecialPrompt pill, classic + 10-11 looks, Label call-out, `:TeamCallout` | HudCallouts 60864 / 3305414927, HudPolish.spec 34843 / 2055906318, HudRedesignCallouts.spec 27256 / 3762360260, QuestBurst.spec 26556 / 891649413, FinalAnnounce.spec 76104 / 2615235951 | 599 / 0 / 3 | GO! / 30 s call-outs, Double / Triple Splat on Final.Announce's stack, KillBanner + SpecialPrompt never shown; 0 errors |
| 8a (22:25Z) | GameplayScreen's V1 top bar / timer / scores, top-10 kill bar, 10-11 redesign top (the mode label's landing kept), pill feed + FeedLook's pill-only helpers, ShowPoints, the never-shown reload bar, the V1 KeyBar landing (the user's "Drop it") and the KeyBar Grenade / Leaderboard shortcuts; `HudCallouts.inkName` | GameplayScreen 154232 / 822327928, FeedLook 4498 / 3910915711, HudCallouts 59396 / 1704153579, HudScreens.spec 71707 / 1002468619, StripFeed.spec 49516 / 3225868264, HudRedesignCallouts.spec 26584 / 1069940852, HudRedesignAim.spec 16042 / 3665044788 | 599 / 0 / 3 | (23:24-23:28Z) the key hints: no UIScale or turn on the KeyBar at the intro or the respawn, the 4 hints rise in at the intro (Lobby first) and stay put at the respawn; feed rows bottom left, call-outs + feat on the stack, XP lines; 0 errors |
| 8b (10-30, 00:44Z) | GameplayScreen's bottom row (Loadout slots + their switch click, SpecialBtn, HealthBar, Killstreak, WeaponPanel), the Controls key column with MatchHud's `SetLobby` / `options.Lobby` / `options.SwitchSlot`, the Actions row's Map key text, MatchHud's BombEvent hook + `grenadeThrown`; the toast kept (the user: "Keep it") | GameplayScreen 103992 / 2707631293, MatchHud 148321 / 1640088117, HudRedesignAim.spec 21713 / 2740450077, HudCues.spec 32772 / 467642061 | 601 / 0 / 3 | (00:46-00:53Z) the device round trip (Reload key R / "" / X), the gun cards on 2 / 3 / 1, a 150 hit (HP bar 0.25 and back, the low-health edges), RELOAD with its key, the L key leaving the match (back to the lobby); 0 errors |

Hud/ also moved between stages with the lead's own spec work (605 -> 609 before stage 2, 599 -> 603 before stage 5,
599 -> 600 before stage 8a). Stage 8a's first specs ran with the Mac screen locked (Studio not drawing): Hud/ matched the
drawn results case for case, but 3 UIKit/ and 3 Lobby/ motion cases (button / ooze / drip tweens, the SPAWN shine) failed
undrawn, with the old code too (a reverse A/B). Re-run drawn at 23:16-23:24Z, all 8 filters are as after stage 7 (Lobby/
497 / 0 / 0 on a second run: its one real-time shine miss ran just as the user started a Play).
After stage 7 the other filters are as at the start: CrossPlatform/ 92 / 0 / 1, UIKit/ 131 / 0 / 1, Lobby/ 497 / 0 / 0,
Quests/ 88 / 0 / 1, SuperJump/ 133 / 0 / 2, "Settings" 149 / 0 / 0, Menus/ 170 / 0 / 2.

Still old (not stripped):
- **GameplayScreen's V1 paths:** stage 8a done (pushed 22:25Z, drawn specs + playtest 23:28Z) and stage 8b done
  (10-30: pushed 00:44Z, drawn specs + playtest 00:53Z), keeping the hidden V1 parts that feed live code (§9.1). Left in
  GameplayScreen: the CrosshairStyle "Classic" ink tank / bubbles / ammo group and the card minimap (no stage yet). (2026-10-29) The user, asked "Drop the old V1 landing animation from the key hints?", answered "Drop it":
  the V1 KeyBar landing (§9.2) went in 8a. **The toast stays**
  with MatchHud's `SetToast` (2026-10-29, the user: "Keep it", asked whether the old templates' notification line should
  go): the rollback templates keep their GO! / OVERTIME! line.
- The CombatTextScreen "+5p" points feed: parked (CombatTextScreen and its specs are the lead's).
- HudMotion's `punch` / `Shine` / intro keys and HudKeycaps' extra cap rows: after stage 8.
- Stage 7 left two on purpose; the lead decided (2026-10-29): `HudCallouts.inkName` (no game caller since 10-28) went in
  stage 8a with its spec case; the quest call-out (QuestToast's fallback, the Quest Completed banner's backup) stays.
- The live template's old parts: a template stage after stage 8 (the lead, 2026-10-29), .rbxm backup first. Candidates:
  `Screen.SpecialPrompt` (now shown by nothing), CoinFeedOld (19 instances), the stale TrythisNote / CardsNote /
  FinalNote / PolishNote attributes, and (since 8a) `KillFeed.Kill1` / `Kill2` (50 instances; read by nothing but
  HudScreens.spec's CombatText case, which needs an edit if they go) and KillFeed's `FeedStyle`; (since 8b)
  `Actions.ScoreboardKey` / `QuickMeleeKey` (only RETIRED_PARTS hides them; keep `Actions` and `Actions.ReloadKey`). If the
  template stage touches Screen.Top10, keep its YouHighlight / YouOnLast attributes (the lead). `Screen.KillBanner` must stay (Final.Announce reads its look at bind), and so must
  the four hidden parts in §9.1. If Final.Announce ever fails to bind, the viewer's feats now show nowhere (before: the
  old banner).
