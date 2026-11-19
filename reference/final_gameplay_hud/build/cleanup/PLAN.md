# Old gameplay HUD cleanup: plan (2026-10-27/28)

The user (2026-10-27): "Look at the entire Gameplay HUD and delete and remove anything that isn't part of the new HUD
1. Remove all the old Gameplay UI 2. Remove all the old Gameplay UI Scripts". Side session of the FinalGameplayHUD
lead. **DONE 2026-10-28 00:58Z with the lead's OK** (A-D as listed, borderline 1 removed, borderline 2 kept, the quest
banner's CoverParts fixed): the record is CHANGES.md.

**Keep (the new HUD):** `StarterGui.UI.GameplayHUDScreen` (Version FinalV2, Design Final, Layout GameplayHUDNew,
1,074 descendants) and every module the live code reaches (below). The live template is not touched, not even its
notes (`TrythisNote`, `CardsNote`, `FinalNote`, `PolishNote` name rollbacks that this cleanup removes: stale after it).

## 1. Backups (done before any deletion)

- The brief's `AutoSaves/116196356143708_AutoRecovery_7.rbxl` (23:44Z) **no longer exists**: Studio saved it at
  23:45:11Z and removed it when WIP reopened (23:47Z, `CheckForAutoRecoveryFileTask` at 23:48:01Z; the AutoSaves
  folder changed at 23:47Z). Copied instead:
  - `backup/116196356143708_AutoRecovery_6_2026-10-23.rbxl`: the newest surviving full place (2026-10-23 12:52Z). It
    holds every candidate below except `GameplayHUDScreen_FinalV1` and `NewPolishedHUDScreen_Import` (both 10-27).
  - `backup/templates/<Name>.rbxm`: **each candidate and borderline item, serialized from the live place**
    (SerializationService, read-only), 30 files. Every file was checked: bytes and `(h*31+byte) % 2^32` checksum equal
    Studio's, and `tools/rbxl_dump.js` reads back the same instance count (`backup/templates/manifest.json`).
    Restore one: drag the .rbxm into `StarterGui.UI.Drafts` in Studio (or Insert from File).
  - The place's cloud version history (Team Create saves) also has versions from before the deletion.
- Every deleted or edited script: Source + full path in `backup/scripts/` (written just before the deletion, checksums
  re-read from Studio at that moment).

## 2. How "unused" was decided

- `tools/studio_dump.lua` (read-only) dumped the live tree + all 1,601 script sources; `tools/require_graph.py` builds
  the require graph from the real entry points: the client / server Bootstraps, the Loader units (every direct
  ModuleScript child of `Client.Controllers`, `Client.Rendering`, `Server.Services`), ReplicatedFirst, and the
  LocalScripts of the live ScreenGuis. Edges: static `require(path)`, local aliases, `pcall(require, x)`,
  `optionalModule(parent, {names})`, `requireSibling({..})`, and (conservatively) any path chain in live code that lands
  on a ModuleScript (so `optional(script:FindFirstChild("Trythis"))` counts).
- Result for MatchHud: **every match-HUD module is reached** (GameplayNew, HudMotion, HudKeycaps, AbilityBar,
  InkWarning, FeedModel, KillBarModel, Trythis, Cards, Final.*, CrosshairRig...). The only unreached modules under
  MatchHud are dispatched by name (map vote V1/V2 + its models, Top3Screen / Top5PlayersScreenV1, CrosshairPreview from
  Settings): other screens, out of scope, kept.
- `tools/mentions.py` lists every script that names each candidate, with comments stripped: **no live game script
  names any candidate in code**; game-code mentions are header comments only. The code mentions are specs and the dev
  tool `HudV1Template` (§3D).
- Run time: `UiTemplateService` copies `StarterGui.UI` to `ReplicatedStorage.UITemplates` without Drafts, so no client
  ever sees Drafts; nothing binds a draft.

## 3. Remove (needs the lead's OK)

### A. Parked match-HUD templates (Drafts, 14)
| Drafts item | Instances | What it is | Rollback that stops working |
|---|---|---|---|
| GameplayHUDScreen_FinalV1 | 1,044 | 10-21 Final HUD, parked 10-27 by the polish swap | `final_gameplay_hud/build/polish/rollback.lua` (+ `polish/swap.lua`) |
| GameplayHUDScreen_TrythisCards | 1,641 | 10-19 Trythis + gun cards, parked 10-21 | `final_gameplay_hud/build/lead/rollback.lua`; `gameplay_hud_trythis/build/weapons/swap.lua` |
| GameplayHUDScreen_TrythisPlates | 1,549 | 10-19 Trythis with the plate gun row | `gameplay_hud_trythis/build/weapons/rollback.lua` |
| GameplayHUDScreen_HUDNew | 1,261 | 10-16 GameplayHUDNew | `gameplay_hud_trythis/build/lead/rollback.lua`; `gameplay_hud_new/build/lead/code/swap.lua` |
| GameplayHUDScreen_GameplayNew | 965 | 10-14 GameplayNew | `gameplay_hud_new/build/lead/code/rollback.lua`; `gameplay_new_live/code/swap.lua` |
| GameplayHUDScreen_PreGameplayNew | 874 | V1 (10-11 redesign) HUD, parked 10-14; `HudV1Template` returns it | `gameplay_new_live/code/rollback.lua` |
| GameplayHUDScreen_PreRedesign | 800 | HUD before the 10-11 redesign | `hud_redesign/code/template/rollback.lua` |
| GameplayHUDScreen_PrePolishing2 | 675 | before GameplayPolishing2.0 (10-08) | none |
| GameplayHUDScreen_PreIcons | 662 | 10-07, before the ability icons | none |
| GameplayHUDScreen_Group356_PrePolish | 536 | Group 356 before polish (10-05/06) | none |
| GameplayHUDScreen_Group356_BigTop | 535 | Group 356 variant | none |
| GameplayHUDScreen_Group353 | 426 | Group 353 HUD (10-04/05) | none |
| GameplayHUDScreen_Group307 | 527 | HUD before 10-04 | none |
| GameplayHUDScreen_PictureHpBar | 18 | `Screen.Player` before fix7 (10-18) | `gameplay_hud_new/build/lead/code/fix7_rollback.lua` |

### B. Figma imports of the match HUD (Drafts, 9)
| Drafts item | Instances | Import of |
|---|---|---|
| FinalGameplayHUDScreen_Import | 365 | FinalGameplayHUD 1059:1884 (10-21); FinalCoins.spec uses it only as a 3rd fallback source |
| NewPolishedHUDScreen_Import | 33 | 10-27 polish (XP Feed + NewCrossHair); named in comments only |
| GameplayHUDNewScreen_Import | 809 | GameplayHUDNew 965:1066 (10-16); HudRedesignCallouts.spec fallback |
| GameplayHUDTrythisScreen_Import | 565 | Trythis 1059:1884 (10-19) |
| GameplayHUDWeaponSlotsScreen_Import | 99 | WeaponSlots 1098:2766 (10-19) |
| GameplayNewScreen_Import | 527 | GameplayNew 753:492 (10-14) |
| GameplayPolishing20Screen | 76 | GameplayPolishing2.0 (10-08) |
| GameplayPolishingScreen | 90 | Gameplay Polishing (10-06) |
| GameplayPolishingScreen2 | 115 | Gameplay Polishing 538:2173 (10-07) |

### C. Old HUD parts kept as backups (4)
| Item | Instances | What it is | Rollback that stops working |
|---|---|---|---|
| Drafts.Backups.EnemyHealthbar_Video | 11 | 10-07 enemy bar restyle | `enemybar_video/restore_figma.lua` (+ code/new copy) |
| Drafts.Backups.EnemyHealthbar_Figma | 12 | Figma enemy bar before that | same |
| Drafts.Backups.WeaponPanel_Single | 12 | GameplayPolishing2.0 weapon plate | none |
| Drafts.HudRedesignBackups (folder: Controls_Pills) | 119 | 10-11 redesign key-column pills | none (HudRedesignAim.spec names it in a comment) |
`Drafts.Backups` itself stays: it also holds `QuestBannerGlow` (the quest banner, another screen).

### D. Scripts
- `ServerStorage.DevTools.HudV1Template` (1,203 B): dead dev tool; it only hands 10 specs the parked
  `GameplayHUDScreen_PreGameplayNew`. With A removed it returns the live template unchanged.
- The `Scaler` LocalScript inside each removed template (22; they never run: Drafts never reach a PlayerGui).
- Specs (§4). No live game module is deleted: the graph reaches all of them.

## 4. Specs

Baseline before the deletion (`specs/baseline/`, per-case lists): Hud/ 676/0/4, CrossPlatform/ 92/0/1,
UIKit/ 131/0/1, Lobby/ 497/0/0, Quests/ 88/0/1, SuperJump/ 133/0/2, "Gameplay" 150/0/2.

Specs that read the candidates in code (comments excluded):
- `HudV1Template` users (10): CrosshairRig, HudCues, HudOverlays, HudPolish, HudRedesignAim, HudRedesignCallouts,
  HudRedesignTop, HudScreens, Quests/QuestBurst, Quests/QuestToast.
- `_TrythisCards`: TouchLayout, FinalHud, GameplayHUDCards, GameplayHUDNew, HudCues, HudRedesignCallouts, StripFeed,
  SuperJump/Map/MapHint. `_TrythisPlates`: GameplayHUDCards. `_HUDNew`: GameplayHUDNew, HudCues, HudRedesignCallouts,
  StripFeed. `_GameplayNew`: GameplayNew, GameplayHUDNew, HudCues. `_FinalV1`: TouchLayout.
  `GameplayHUDNewScreen_Import`: HudRedesignCallouts. `FinalGameplayHUDScreen_Import`: FinalCoins.
Plan: delete, re-run the same filters, then per case: a case that only ran on a removed template is removed; a case
that also covers live code is pointed at the live template; template lookups lose their Drafts branches
(e.g. TouchLayout `hudTemplates()`), `V1(x)` becomes `x` and `HudV1Template` goes. A spec whose cases all ran on
removed templates is deleted (expected: `Hud/GameplayNew.spec`, the GameplayNew binder on `_GameplayNew`).
Each edited spec: before/after checksums in CHANGES.md, pushed with a checksum guard.

## 5. Borderline: NOT removed unless the lead says so
| Drafts item | Instances | Why it's borderline |
|---|---|---|
| CombatTextScreen_Group317, CombatTextScreen_PreMotion | 26, 80 | old versions of CombatTextScreen (damage numbers + "+5p" feed), a separate in-match screen; no code or spec reads them. Recommend remove too (old gameplay UI). |
| StageMapScreen_Group311, StageMapScreen_Teleporting | 129, 129 | stage-map (M) rollbacks; HudScreens.spec + MapHint.spec test them. Recommend keep (Super Jump map, not the HUD). |
| LeaderboardQuestsScreen_Import | 514 | the Tab leaderboard import; QuestPanel.spec reads it. Recommend keep. |

## 6. Old-design code that stays (required by live code)
Kept per the brief; sizes and what stripping each would take go in the final report: MatchHud's GameplayNew binder
(50.5 KB, bound only on Layout "GameplayNew"), HudMotion / HudKeycaps (10-11 redesign; HudKeycaps draws Final's key
hints through Trythis "MapAndKeys"), CrosshairRig's per-class "Rig" / "Classic" styles, Final.Coins' orange coin line
(Style "Goo"), GameplayHUDNew's HUDNew / Trythis designs, GameplayScreen's V1 paths, AbilityBar / InkWarning (V1).

## 7. Deletion procedure (after the OK)
Take the Studio lock; re-read each target (path, class, instance count = manifest) and each script's checksum; one
`ChangeHistoryService` recording around all `:Destroy()` calls; check nothing else under Drafts / the live template
changed; run the filters; fix specs; write CHANGES.md; release the lock.
