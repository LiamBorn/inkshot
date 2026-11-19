# audit-hud-ui — "Audit fixes: HUD, menus + UI kit" (2026-11-12)

Findings: `findings/client_ui_hud.md` (all 64) + the UI-kit part of `findings/client_ui_meta.md` (#1 #8 #15 #17 #18 #23 #25 #30 #38 #40).
Place WIP, Studio `000d6366-cb1b-407e-8abc-cffbc4fd3af8` (first landing), `1402ce96-fd24-4559-9535-1f99d0f00095` (after the
14:27Z sleep; second landing 21:58Z). Every push is checksum-gated (live = the expected before-sum),
compile-checked (`loadstring`) and verified after (live sum = pushed text's sum). Checksum = (h*31+byte) mod 2^32.

## Report (to the lead; kept current)

**Round 6 item 0, the LEAVE QUEUE (11-14 02:14-02:34Z; R6-16; section "Round 6").** The real cause (lead + audit-server): a
tiny leave window (FFA: lock 5 s, respawn cover ~+7 s). LIVE, default ON: `SplattedScreenV2.LeaveQueue` (a press inside
the lock queues; out 0.2 s after it; one InCombat retry; 2nd press / SPAWN cancel; error cue under a cover; RespawnFlow
holds its timer cover meanwhile) + `LobbyBack`. SplattedScreenV2 3954081616, MatchHud 28609225, RespawnFlow 1207854493;
LeaveTiming v2 1785989650 7/0; DeathLeave.spec 4151978499 + SplattedScreenV2.spec 3915526575 pin the switch off (9/0,
31/0); DeathFlow 25/0, SplattedParts 8/0, SplatPayout 6/0, InspectPill 13/0. Rollback 54 (dry run 54/0). Acceptance
playtest on the trip (FFA): L at +3.9 s -> sent at the lock's end + 0.2 s -> lobby.

**Round 6 (11-14 01:1x-01:56Z; section at the end).** Item 0 (the user's mid-round leave): not reproduced on the client
in three playtests (L / pad Y leave after the lock with the loadout open); no code change; pinned by spec
Audit/Hud/LeaveTiming 2/0 (R6-12). #33 vote cool-down behind `MapVotingScreenV2.VoteCooldown` (off; R6-13), #23 device
settle behind `SettingsFinal.SettleDevice` (off; R6-14); specs VoteCooldown 2/0 and DeviceSettle 3/0 (both failed
before); Hud/MapVotingScreenV2 21/0, Menus/SettingsFinal 31/0, Menus/SettingsInMatch 8/0, Hud/DeathLeave 9/0.
Rollback 51 (dry run 51/0).

**Remove Ranked + round 5 (11-13 22:51-22:55Z, one window; sections at the end).** Remove Ranked LIVE in the old menus
(RankedModel, PlaylistModel, Room, RankedPanel.spec; all on audit-server's RankedConfig.Enabled = false; new spec
Audit/Hud/RankedOff, fail-before shown); runs RankedOff 2/0, Menus/RankedPanel 3/0, PlaylistQueue 11/0, QueueReasons
10/0, MenusSmoke 13/0. Round 5 #62 LIVE behind `GameplayHUDNew.SameGPress` (false = today; R5-1, recommend ON): the
Ink RPG's G press is never refused by the game (it picks the RPG's slot), so ON makes the slot tap / hint click do the
same, and a refused grenade click on the hint the slot's refusal; spec Audit/Hud/GPress (fail-before shown); runs GPress
2/0, Hud/GameplayHUDNew 11/0, FinalHud 6/0, InspectPill 13/0, GameplayShowcase 15/0. Rollback 50 (dry run 50/0).
**23:11Z R5-1 taken (the lead: the user's standing permission, recommended option):** SameGPress ON, GameplayHUDNew
2847309414 -> 816128839 (+ the GPress spec's default line, 3976515962 -> 3596262909); with it on: GPress 2/0,
GameplayHUDNew 11/0, FinalHud 6/0, InspectPill 13/0, GameplayShowcase 15/0; rollback dry run 50/0. Undo: SameGPress = false.

**Round 4 (11-13 12:42-13:41Z; section at the end).** LIVE: #9 (ResultsScreen counts the reward by MatchId), #13 payout half
(Final.Coins) + server values (MatchHud / Bindings read SplatPayout; switch MatchHud.ServerPayout), #36 (one leave
budget: QuitModel / LobbyLeave), shared#47 client (FinalLayout reads CanPickR15). Closed: custom-room reasons (no message
path; Room screen not live), #63 (measured 12.5 us median per frame: no guards). 7 scripts, 4 new specs (ResultsReward,
CoinPayout, LeaveBudget, SplatPayout), every fail-before shown; rollback 46 (dry run 46/0).

**Skips re-read (11-13 06:51Z; section at the end).** 31 skips: 1 fixed now (#39: V1's weapon disc leaked rebuilt parts
into UI.Fade; fail-before shown), 1 done earlier (#61), 1 peer (#36), 8 decision, 7 device / live check, 12 note-only,
1 latent refactor (#10). Plus the lead-approved StageMapScreen dead-lift removal. Runs: SplattedParts 8/0, SplattedScreen
33/0, MapDiorama 31/0, HudScreens 37/0. Rollback 40 copies (dry run 40/0).

**Dead specs (11-13 06:18Z; section at the end).** 41 lines / 78 names: 2 dead `Drafts.GameplayHUDScreen_Final` lookups
fixed (Hud/FinalRoster 21/0/0, Hud/FinalAnnounce 29/0/0 after), 5 rollback-path fallbacks kept, the other 71 made at
runtime / by the spec / absence checks. Rollback now 38 copies (dry run 38/0).

**Final (22:05Z).** Scope 74 findings: client_ui_hud 64 + the UI-kit ids of client_ui_meta (#1 #8 #15 #17 #18 #23 #25 #30 #38
#40). Nothing published, no playtest started, no instance deleted, no full suite run.

- **Counts:** 37 fixed (hud 33, kit 4) · 5 not a bug (hud #8 #9 #15 #35; kit #40) · 31 skip (hud 26 incl. #12 = the
  user's Reduce Motion pick and the look-change / device / note-only Lows; kit 5) · 1 cross-owner for the lead (hud #13).
- **Highs:** client_ui_meta#1 SplatWipe droplet leak — FIXED 12:33Z (a spray per layer, dropped with it; SplatWipeLeak:
  240 -> 12 frames). client_ui_hud#1 per-frame HUD work — FIXED 13:43Z with no look change (PerfProbe before: lobby
  2.541 ms/frame, match 3.210 ms/frame; the "after" pair is the lead's capture, owed).
- **Scripts:** 33 scripts changed (15 at 13:43Z, 18 at 21:58Z; MatchHud in both) + 2 existing specs edited (pinned the old
  #5 / #58 behaviour); every before -> after checksum is in the table below. Rollback: rollback.lua restores all 34
  (dry run 22:00Z: 34 restorable, 0 problems); `before/` / `after/` hold the same 34 texts.
- **Specs:** `ServerStorage.Tests.Audit.Hud` (5 specs, 16 cases): fail-before shown for every fix a spec can reach; live
  16/0. Second landing, live: Hud/InspectPill 13/0, Menus/ 305/0/2 (SettingsLobby + SettingsFinal), MatchEnd/RoundEndShow
  9/0, MatchEnd/MatchEndShow 49/0, Hud/DeathFlow 25/0, Quests/QuestToast 11/0, Quests/QuestBurst 13/0,
  CrossPlatform/TouchLayout 25/0. Against the drafts also Hud/ 664 and MatchEnd/ 280 passing besides the 2 pinned cases.
  UIKit/: 3 frame-timed failures with Studio not stepping frames (same on the code without my drafts): re-run in front.
- **Cross-owner:** #24 SAVE flush — COMPLETE since audit-gameplay's push at ~22:0xZ: our side (SettingsBinding:Flush; SAVE
  calls both Flushes, existence-checked, pcall) + its `SettingsController:Flush(): boolean` (1723198352 -> 1397022980) and
  `KeyBindsController:Flush(): boolean` (3892378412 -> 1067045808); checked 22:22Z against its exact after-copies (sums and
  signatures) and that Menus' binding wraps the controller itself. Its runs after the push: Menus/ 305/0.
  #9 (MatchId on RewardGranted, robustness only) and #13 (KillerStreak / FirstSplat on CombatantEliminated): audit-server's
  queue, FOR THE LEAD if not done. Data/ItemRarity "WeaponName name gradients": pre-audit, routed (section below).
- **Live checks owed (not possible from Edit mode):** the lead's after PerfProbe pair (hud-lobby, hud-match) + a Droplet
  count (<= 12) for the Highs; Settings opens in a playtest (#16: the menus mount before the HUD now); a fast menu
  open-close fades the blur out (#53); a quest call-out waits while the HUD is hidden and an early win shows no "0" (#20,
  #21); the death cam hands the camera to the lobby cleanly (#58); UIKit/ and Lobby/LobbyDrips with Studio in front.
- **For the lead to remove:** the 8 old menu screens + the 2 Settings rollback designs are only required on first open
  now; the lead's call (22:06Z): they STAY (the user kept "check first" leftovers). `DsSpecsCheck` is already gone.
- **Lead (22:06Z):** #24 waits on audit-gameplay's Flush (in its batch); #9 / #13 sent to audit-server; ItemRarity is the
  lead's; the lead re-runs UIKit/ + Lobby/LobbyDrips with Studio in front and does the live checks (#16 #53 #20 #21 #58),
  the after-PerfProbe pair and the Droplet count in the final playtest.

## Tools (this folder)

- `tools/pull.lua` (also kept as `_G.HudAudit.pull` in the Studio session): prints sources to the Studio log in escaped
  chunks; `tools/unpull.py <TAG> <outdir>` rebuilds them locally and checks bytes + checksum (Studio HTTP to this Mac
  is blocked). From reference/tps_polish/tools.
- `tools/studio_editlib.lua` (`_G.HudAudit.E`): anchor-based edits on a live Source, gated on the expected checksum,
  compile-checked, committed with ScriptEditorService:UpdateSourceAsync; drafts in ServerStorage.DevTools.HudAuditDrafts
  (non-Archivable) for spec runs against unlanded code (`_G.HudAudit.loader(true)` / `_G.HudAudit.run(filters, key, true)`).
- `before/` = exact copies taken right before the first edit of each script, `after/` = exact copies after the last edit,
  `live/` = read-only snapshots, `specs/` = local copies of the specs added under `ServerStorage.Tests.Audit.Hud`.
- (second landing) `tools/rbxl_sums.js` / `tools/rbxl_gradients.js`: read-only readers of a binary .rbxl (Studio's
  AutoRecovery) for script checksums / sources (`DUMP_DIR=`) and UIGradient colours, used while Studio was closed.
  `tools/sim_drafts.py`: the offline twin of the edit helper (same anchor rules) that built `drafts2/` (after texts +
  `.diff` per script) from `base2/` (the 14:39Z autosave's sources); `tools/window2_*.lua` + `window2_expected.txt`: the
  window's calls and the predicted checksums (all matched). `tools/lockwait2.sh`: the queue-aware lock waiter.

## Scripts changed (before -> after checksum)

| Script (under StarterPlayerScripts.Client) | before | after | findings | landed |
|---|---|---|---|---|
| `UI.SplatWipe` | 787736137 | 3761300131 | meta#1 (12:33Z: 787736137 -> 3176759212), meta#17 | 12:33Z + 13:43Z |
| `UI.GooWipe` | 3007284266 | 1400289182 | meta#17 | 13:43Z |
| `UI.UiFx` | 3393644005 | 1964745552 | meta#23 | 13:43Z |
| `Controllers.UiScreens.Transitions` | 3673904656 | 388085746 | meta#15 | 13:43Z |
| `Controllers.UIController.MatchHud` (peer: weapon inspect until 11-13 12:5xZ) | 3525177792 | 28609225 | hud#1 #2 #14 (13:43Z: -> 2661234697), #56 (21:58Z: -> 2382187764), #13, round 6 item 0: LeaveLockAt, the row's reason, HoldTimer | 13:43Z + 21:58Z + 11-13 13:39Z + 11-14 02:15Z |
| `...MatchHud.KeyHints` (peer) | 3584299131 | 2241947580 | hud#1 | 13:43Z |
| `...MatchHud.Store` | 4243656760 | 1225878044 | hud#1 #14 #22 #59 | 13:43Z |
| `...MatchHud.Screens.EnemyBars` | 1299929134 | 1277633519 | hud#1 #3 #14 #40 | 13:43Z |
| `...MatchHud.Screens.LeaderboardScreen` | 1704969727 | 4275691200 | hud#1 #22 | 13:43Z |
| `...MatchHud.Screens.GameplayHUDNew` (peer until 11-13 12:5xZ) | 3942381390 | 816128839 | hud#1 #18 #19 (13:43Z: -> 957657885), #62 (22:54Z: -> 2847309414, SameGPress off; 23:11Z: ON, R5-1 taken) | 13:43Z + 11-13 22:54Z + 23:11Z (round 5) |
| `...GameplayHUDNew.Trythis` (peer until 11-13 12:5xZ) | 1152125194 | 188653275 | hud#1 (13:43Z: -> 413383518), #62 (the G hint's PressG) | 13:43Z + 11-13 22:54Z (round 5) |
| `...GameplayHUDNew.Cards` | 495241782 | 1570574898 | hud#1 | 13:43Z |
| `...GameplayHUDNew.Final.Announce` | 1286145070 | 262679946 | hud#1 | 13:43Z |
| `...GameplayHUDNew.Final.XPFeed` | 386893762 | 1312951406 | hud#1 | 13:43Z |
| `...GameplayHUDNew.Final.Roster` | 70161924 | 4175451668 | hud#1 | 13:43Z |
| `Controllers.UIController` | 706408053 | 1477301537 | hud#16 #60 | 21:58Z |
| `...UIController.Menus` (peer: weapon inspect) | 2582331186 | 1164436075 | hud#17 #37 | 21:58Z |
| `...Menus.Kit` | 3374785699 | 550532642 | hud#38 | 21:58Z |
| `...Menus.Model.SettingsBinding` | 3570412299 | 3605038387 | hud#24 | 21:58Z |
| `...Menus.Screens.SettingsFinal` (peer: weapon inspect) | 197109708 | 2682798292 | hud#24 #30 #47 #48 #49, #23 (11-14: SettleDevice, off; was 558203659) | 21:58Z + 11-14 01:55Z (round 6) |
| `...Menus.Screens.Settings` | 1241045375 | 826277414 | hud#50 | 21:58Z |
| `...Menus.Overlays.Backdrop` | 2153388128 | 707862241 | hud#53 | 21:58Z |
| `...MatchHud.RoundEnd` | 4125858973 | 1583348558 | hud#5 #6 | 21:58Z |
| `...MatchHud.MatchEndShow` | 1035844326 | 1888169900 | hud#7 | 21:58Z |
| `...MatchHud.DeathCam` | 979873056 | 3375694466 | hud#58 | 21:58Z |
| `...MatchHud.Screens.HudCallouts` | 3334792030 | 1312382161 | hud#20 #21 | 21:58Z |
| `...MatchHud.Screens.SplattedScreenV2` | 969125808 | 3954081616 | hud#11, round 6 item 0: LeaveQueue + LobbyBack (ON) | 21:58Z + 11-14 02:15Z |
| `...MatchHud.Screens.CombatTextScreen` | 1261053753 | 1382609662 | hud#41 | 21:58Z |
| `...MatchHud.Screens.GameplayScreen` | 2707631293 | 90158967 | hud#4 #42 #56 | 21:58Z |
| `...MatchHud.Screens.SplattedScreen` (dispatcher) | 490879802 | 458091324 | hud#32 | 21:58Z |
| `...MatchHud.Screens.MapVotingScreen` (dispatcher) | 4091063874 | 2657939980 | hud#32 | 21:58Z |
| `...MatchHud.Screens.Top5PlayersScreen` (dispatcher) | 3315166568 | 3800795180 | hud#32 | 21:58Z |
| `ServerStorage.Tests.MatchEnd.RoundEndShow.spec` (pinned the old #5 behaviour) | 336569274 | 2341913782 | hud#5 | 21:58Z |
| `ServerStorage.Tests.Hud.DeathFlow.spec` (pinned the old #58 behaviour) | 1888112126 | 3986778921 | hud#58 | 21:58Z |
| `ServerStorage.Tests.Hud.FinalRoster.spec` (dead `Drafts.GameplayHUDScreen_Final` fallback dropped) | 3071720391 | 2695670187 | dead specs | 11-13 06:18Z |
| `ServerStorage.Tests.Hud.FinalAnnounce.spec` (the same, 2 lookups + the skip label) | 346327284 | 3057624805 | dead specs | 11-13 06:18Z |
| `...MatchHud.Screens.SplattedScreenV1` (Modular #61 at 04:1xZ: -> 2467352241; then #39) | 1200720383 | 3538146153 | hud#61, hud#39 | 11-13 04:1xZ + 06:49Z |
| `...MatchHud.Screens.StageMapScreen` (the dead HUD-obstacle lift removed; lead OK) | 1132907470 | 306643393 | lead (dead code) | 11-13 06:50Z |
| `ServerStorage.Tests.SuperJump.Map.MapDiorama.spec` (its barLift case went with it) | 1282708157 | 1845589864 | lead (dead code) | 11-13 06:50Z |
| `...MatchHud.Screens.ResultsScreen` (the reward counted by MatchId) | 2748684679 | 1146465780 | hud#9 | 11-13 12:44Z (round 4) |
| `...MatchHud.Screens.GameplayHUDNew.Final.Coins` (a payout zeroes the coins on their way) | 4111127110 | 3714271942 | hud#13 | 11-13 13:02Z (round 4) |
| `...Menus.Model.QuitModel` (owns the RequestLeaveMatch bucket rules) | 435344653 | 1614245368 | hud#36 | 11-13 13:03Z (round 4) |
| `...MatchHud.Models.LobbyLeave` (uses QuitModel's numbers + rules) | 2138916268 | 3625644646 | hud#36 | 11-13 13:03Z (round 4) |
| `...Menus.Model.FinalLayout` (AVATAR TYPE row = the server's CanPickR15) | 2633557442 | 1595043086 | shared#47 (client) | 11-13 13:03Z (round 4) |
| `...MatchHud.Bindings` (listens to SplatPayout) | 3139822592 | 3996713588 | hud#13 | 11-13 13:39Z (round 4) |
| `...Menus.Model.RankedModel` (no RANKED column while RankedConfig.Enabled = false) | 1636726417 | 1641992925 | Remove Ranked | 11-13 22:53Z (round 4) |
| `...Menus.Model.PlaylistModel` (no ranked PLAY card while ranked is off) | 970732858 | 3061061593 | Remove Ranked | 11-13 22:53Z (round 4) |
| `...Menus.Screens.Room` (the note drops "ranked play" while ranked is off) | 310201497 | 77730858 | Remove Ranked | 11-13 22:53Z (round 4) |
| `ServerStorage.Tests.Menus.RankedPanel.spec` (column case follows the switch; ranked-id fallback) | 4293137038 | 4224254616 | Remove Ranked | 11-13 22:53Z (round 4) |
| `...MatchHud.Screens.MapVotingScreenV2` (VoteCooldown, ON since 01:59Z) | 4244628179 | 412913608 | hud#33 (01:55Z: -> 3356102630, off; 01:59Z: ON, R6-13 taken) | 11-14 01:55Z + 01:59Z (round 6) |
| `...MatchHud.RespawnFlow` (HoldTimer: the timer cover waits while a leave is queued or out) | 2131018033 | 1207854493 | round 6 item 0 | 11-14 02:15Z |
| `ServerStorage.Tests.Hud.DeathLeave.spec` (2 cases pin LeaveQueue off) | 2360517928 | 4151978499 | round 6 item 0 | 11-14 02:24Z |
| `ServerStorage.Tests.Hud.SplattedScreenV2.spec` (1 case pins LeaveQueue off) | 3773995351 | 3915526575 | round 6 item 0 | 11-14 02:24Z |

Second landing (21:58Z): every draft built offline first (tools/sim_drafts.py on the 14:39Z autosave's sources, each
diff reviewed), then in Studio at exactly the predicted checksums; all 18 + the 2 spec edits landed with no mismatch.
Rollback dry run after it: 34 restorable, 0 problems (rollback.lua; `before/` and `after/` hold the same 34 texts).
Weapon inspect checked (22:04Z, read-only): Menus_before / SettingsFinal_before / MatchHud_before are its 11-10 after-versions
byte for byte and its marker lines are untouched; its rollback order is this rollback.lua FIRST, then its own
(reference/weapon_inspect/build/hud + build/settings). So keep `ServerStorage.AuditRollback.Hud` (all 34 copies) in place
until the audit batch is signed off: removing it breaks both rollbacks.

The weapon-inspect build's 11-10 rollbacks (reference/weapon_inspect/build/hud, build/settings) gate on its own checksums and
will now refuse for MatchHud / KeyHints / GameplayHUDNew / Trythis: my hunks sit on top of its 11-10 build (its inspect pill,
_hookInspect / SetInspecting / InspectRefused / PressLobby and Footer.Lobby lines are untouched). Rollback for my changes:
rollback.lua (dry run 13:44Z: 15 restorable, 0 problems).

## Specs added (`ServerStorage.Tests.Audit.Hud`, filter `Audit/Hud`)

| Spec | cases | result |
|---|---|---|
| `SplatWipeLeak.spec` (4448 B, 2492352379) | 2 | before the fix: 1 passed, 1 FAILED ("expected: 240 to be 12"); after: 2 passed |
| `HudFrameWork.spec` (7013 B, 3573922154) | 4 | old code: 2 FAILED (Announce scans "expected: 10 to be 1"; CTF board "expected: 2 to be 1"); after: 4 passed |
| `HudLifecycle.spec` (4077 B, 1665241513) | 4 | old code: 4 FAILED (#2 "5 to be 6", #14 leaver kept, EnemyBars:Reset missing, #59 "false to be true"); after: 4 passed |
| `KitFixes.spec` (5939 B, 3154225753) | 4 | old code: 2 FAILED (MaxHold nil; no-art signals ""); the #15 / #23 cases are frame-timed and also pass on the old code (they pin the behaviour); after: 4 passed |
| `MenusFixes.spec` (2397 B, 3172318262; 21:49Z) | 2 | #24 SettingsBinding:Flush (old code: no Flush), #38 a destroyed Kit button is not activatable (old code: `Kit.activate` true, fired 1); after: 2 passed |
| `RankedOff.spec` (2023 B, 1416485337; 11-13 22:52Z) | 2 | with ranked off, before the gates: 1 passed, 1 FAILED (the RANKED column: "expected: true to be false"); after: 2 passed. (Round 4's ResultsReward / CoinPayout / LeaveBudget / SplatPayout are in the Round 4 section) |
| `GPress.spec` (8508 B, 3596262909 since 23:11Z: pins the ON default; 8490 B, 3976515962 at 22:53Z) | 2 | old code: 2 FAILED (no SameGPress: "nil to be false"; with the switch on, the G slot and hint still refused the cooling RPG: "" to be "Grenade Grenade"); after: 2 passed |
| `LeaveTiming.spec` (v2 since 02:15Z: 16995 B, 1785989650, 7 cases: the queue, FFA / TDM timings, cancel, SPAWN, the error cue, the one InCombat retry, held dead + LobbyBack; old code 1/6; now 7/0. v1 at 01:50Z: 10357 B, 1433845710) | 2 | pins round 6 item 0 (no client bug found): IN COMBAT inside the lock, after it one press = one request with the loadout open (L / Y and the card's click); 2/0 |
| `VoteCooldown.spec` (5759 B, 3896968348 since 01:59Z: pins the ON default; 5702 B, 11433934 at 01:54Z) | 2 | old code: 2 FAILED (no switch); after: 2/0 |
| `DeviceSettle.spec` (5262 B, 2833726206; 11-14 01:54Z) | 3 | old code: 3 FAILED (a flicker rebuilt twice; a pending change rebuilt after Destroy); after: 3/0 |

Second batch, runs against the 18 drafts (21:49-21:57Z, draft loader): Audit/Hud 16/0, Menus/ 305/0/2 skipped, Quests/QuestBurst
13/0, Quests/QuestToast 11/0, CrossPlatform/TouchLayout 25/0, Social/StudioTrip 12/0, SuperJump/Map/MapHint 4/0,
Lobby/Matchmaking "lobby wiring" 1/0 (it reads Menus' source), MatchEnd/ 280/1 and Hud/ 664/1/3: the 1 + 1 failures are
exactly the two pinned cases the landing edits (RoundEndShow:416 "index nil with 'Finished'": Show is nil now; DeathFlow:309
got "Target:nil"). UIKit/ 142/3/1: the 3 are real-time animation checks (UiFx Button reduced-motion fade, hover settle
1.1 vs 1, UiFxOoze back to 1) and fail the same on the live code without drafts: Studio was not stepping frames in Edit
(probe 21:57Z: RenderStepped 0, Heartbeat 0, a 0.2 s tween at 0.00 over 4.7 s); UIKit/ was 145/0/1 at 13:44Z with Studio
drawing. Batch 2 does not touch UiFx; re-run UIKit/ with Studio in front.
After landing (live, 21:59-22:01Z): Audit/Hud 16/0, Hud/InspectPill 13/0, Menus/ 305/0/2 (SettingsLobby, SettingsFinal
in it), MatchEnd/RoundEndShow 9/0, MatchEnd/MatchEndShow 49/0, Hud/DeathFlow 25/0, Quests/QuestToast 11/0,
Quests/QuestBurst 13/0, CrossPlatform/TouchLayout 25/0. Lock released 22:01:18Z.

Spec runs against the 15 drafts before landing (13:40Z, helpers' draft loader): Audit/Hud 10/0, UIKit/ 145/0/1 skipped,
Hud/InspectPill 13/0, Menus/SettingsLobby 32/0, Hud/ 659/0/3 skipped, MatchEnd/ 281/0, Audit/Hud/KitFixes 4/0.
After landing (live, 13:44Z): Audit/Hud 14/0, Hud/InspectPill 13/0, Menus/SettingsLobby 32/0, UIKit/ 145/0/1 skipped.

## Per finding

### client_ui_meta#1 [High] SplatWipe leaves 12 droplet frames per wipe — FIXED
- Cause confirmed: `prepare()` made `InkSplat.Spray.new(layer)` every `Play`; `finish` only `Clear()`ed that spray into
  its own pool and dropped it, so each wipe's droplets (6 per spray x 2 sprays on the High tier) stayed in
  `Screen.SplatWipe.SplatDroplets` for the session.
- Fix: one spray per layer, kept in a strong-keyed module table (`sprays` / `sprayFor(layer)`), dropped on the layer's
  `Destroying` (the same pattern as `InkSplatter`'s per-screen `views`). `finish` still `Clear()`s it (droplets back in
  the pool, hidden). No look change: the same droplets, reused.
- Spec `Audit/Hud/SplatWipeLeak`: 20 whole wipes on one cloned InkSplatterScreen (High tier forced), then 10 wipes cancelled
  / cut short with droplets in the air: the Droplet count and the screen's descendant count stay at the first wipe's
  (12). Failed on the old code exactly as the audit measured (240 after 20 wipes). A new screen gets its own spray.
- Also run: `UIKit/SplatWipe` 9/0, `UIKit/OpenWipe` 10/0, `UIKit/InkSplat` 19/0.
- Live check owed (lead's playtest): count `Droplet` under `PlayerGui.InkSplatterScreen.Screen.SplatWipe.SplatDroplets`
  after several respawns / menu opens: should stay at 12 (or fewer on Medium / Low graphics).

### client_ui_hud#1 [High] per-frame HUD work — FIXED (landed 13:43Z; PerfProbe before: lobby 2.541 ms/frame, match 3.210 ms/frame; after: the lead's next capture)
Biggest first, every change behaviour-preserving (no look change). What each draft does:
- `MatchHud.Screens.LeaderboardScreen` + `MatchHud.Store` (also #22): the hidden board built a key string with
  `string.format` every frame, and in Capture the Flag its key included `store.Version`, which moves on every HP / ink
  attribute: the closed board was rebuilt many times a second in a fight. Now the five key parts are compared one by
  one (no string), and CTF uses a new `Store.ScoresVersion` (bumped by `OnScores`, a new match's score clear and `Clear`)
  for the captures column. Non-CTF rebuilds are unchanged.
- `MatchHud.Screens.EnemyBars` (also #3): one line-of-sight ray per combatant per `EnemyBars.RayPeriod` = 0.1 s (10 Hz)
  instead of every frame (a bar can show / hide up to 0.1 s late at a wall's edge, as the lead asked); the ray filter is
  set once per map instead of a new `{ map }` table per ray; `Hide` (called by MatchHud every frame while the HUD is
  away) now returns at once after the first call: it wrote `Adornee = nil` on every pooled bar every frame.
- `GameplayHUDNew.Final.Announce` (+ `MatchHud.Store.StreakVersion`): the streak / "TOOK 1ST" scans ran every frame
  over `store:Participants()` (a new sorted list per call, a pcall per entry). They now run when `store.RosterVersion`
  moved (kills / deaths / presence), when the Store's `Streak` attribute moved (it is no roster field, so the Store got
  its own `StreakVersion`: a streak arriving a frame after its kill is still seen), or after a `CombatantEliminated`
  event / a reset (KillFeats' client streaks move with the events: the event reaches Announce before KillFeats updates,
  so the next frame's scan sees it). Same announcements, same frame.
- `GameplayHUDNew.Final.XPFeed`: each XP line rebuilt its RichText twice a frame (~20 gsubs per build) for as long as
  it showed. Now only when its number, gold colour or punch size changes; the per-frame `{ Text, Shade, Glint }` table
  is gone.
- `GameplayHUDNew.Final.Roster`: the top-10 view key (`string.format` every frame) is compared part by part.
- `GameplayHUDNew.Cards`: `gunBox` (a new 5-number table + 2 GetAttribute) ran twice per card per frame; now twice a
  frame, above the card loop.
- `MatchHud.KeyHints` (peer file): `KeyHints.text` answers are cached per device + action until the keys can change:
  `KeyBinds.Changed` (rebinding), the KeyBinds `Enabled` switch (checked per call), a gamepad connected / disconnected
  (pad style), and at most `KeyHints.CacheSeconds` = 0.5 s in any case. Touch is never cached. (~20 calls a frame, each
  a GetAttribute, a table.clone of the rebound keys and a Glyphs lookup.) `KeyBar.LastPill` / `InspectConfig.Style`
  are not cached (they are not read here).
- `MatchHud.Screens.GameplayHUDNew` (peer file): `config(name)` (3 FindFirstChild + `pcall(require)`, 2-3 times a frame)
  keeps each config module after its first successful require (require caches the same table anyway).
- `GameplayHUDNew.Trythis` (peer file): `held()` (per key hint per frame) no longer builds its fallback key table and
  a closure per key on every call.
- `MatchHud` (peer file): `stepScreen` calls `pcall(body)` directly (no wrapper closure per screen per frame).
Checked and left alone (note only): `CrosshairRig.crop` already returns early unless the crop ends moved (the
gradients are rebuilt only while the ink gauge moves, which the look needs); `DamageArcs.Clear` while hidden writes
nothing (its slots check `Visible` first); `CombatTextScreen.Step` while idle only walks its small number / shard pools
(no writes) and must keep `stepLayout`'s zoom smoothing current.

## Verdicts that need no code (read 12:30-13:10Z; line numbers from those reads)

### UI kit (client_ui_meta)
Fixed in the 13:43Z landing (table above; spec KitFixes):
- **#15 [Medium] Transitions fade parked looks every step — FIXED.** A hidden root child's subtree is gated: the per-frame
  steps skip it while hidden and follow it once shown; Play's first frame and the end still write every authored part.
- **#17 [Medium] a SplatWipe cover nobody releases / silent no-art wipes — FIXED.** `SplatWipe.MaxHold = 20` s opens a
  cover nobody releases; with no wipe art, SplatWipe and GooWipe still fire Covered then Done(true), deferred.
- **#23 [Medium] UiFx.Shine sweeps forever after its overlay goes — FIXED.** The sweep tween is cancelled on the
  overlay's Destroying (a second Shine on the same target, or the target destroyed).

Verdicts with no code:
- **#8 [Medium] safe insets — SKIP for the kit / for audit-lobby-ui.** No kit module reads or writes `ScreenInsets` /
  `IgnoreGuiInset` (ScreenCloner.CloneScreen keeps each template's values; no kit module creates a ScreenGui). Needs a
  notched-phone check. For the lobby owner: PassScreen (`None` + Missions phone buttons 14 px from the edge), the
  code-built CrateController.CrateOverlay (sets IgnoreGuiInset, no ScreenInsets), IC.InventoryLayout (fixed 240 x 64
  top-bar box instead of GuiService.TopbarInset). InkSplatterScreen is `None` + ClipToDeviceSafeArea (a notch check).
- **#18 [Medium] TeleportScreen — SKIP (other owner + design).** A failed teleport is reported by the server
  (TeleportWatch retries 3 times, then Searching with Reason "TeleportFailed" -> MatchmakingController
  `TeleportScreen.SetPhase("Failed")`). A client TeleportInitFailed listener would fight the server's retries; a
  watchdog's timeout / outcome is a matchmaking decision; re-snapshotting only on a text change would freeze the dots and
  the bar (a look change). Its per-frame work only runs while the teleport screen is up.
- **#25 [Medium] UiScreens.WaitFor / early Show — SKIP.** The 0.1 s poll only runs until the screens are bound; queuing an
  early `Show` would break callers like MatchmakingController (`screenUp = ok and result ~= false`; a queued Show would
  come up later and never be hidden).
- **#30 [Low] MinimalKit — SKIP.** Each sub-item is either a look change (measuring text instead of byte length changes
  chip / tab / hint widths; skipping `fader:Apply` at rest stops it undoing other writes such as fxButton's Ring) or
  needs every binder checked (`m:each` functions die with the binder's Motion; growth only with re-registering binders).
- **#38 [Low] ScreenPolicy — SKIP: note only.** All 27 bound templates have a rule; the GamemodesScreen / CrateOverlay
  45 clash is a design call (free orders 58-68, or <= 35 in the Menu layer); the 20 s TEMPLATE_WAIT only happens on a
  server without UiTemplateService.
- **#40 [Low] UiPreload / UiFx — NOT A BUG (UiFx) / SKIP: note only (UiPreload).** UiFx drip tweens (~364, ~408) are
  created, connected and played once and only cancelled, so `Completed` fires at most once (`Once` changes nothing).
  UiPreload keeps two connections per combatant record until Stop: bounded by one server's records, reset by teleports.
  (Titles / ShopController / UpdateListController parts belong to other owners.)
- **lobby#34 (asked by audit-lobby-ui) — ALREADY EXISTS.** `UiFx.Button` handles have `handle:Destroy()` (~1328-1358),
  also run by the button's Destroying (~1274-1276). Sent the lobby session what it releases and the two cautions
  (same handle per button; never destroy handles of template buttons that stay in a screen). 13:40Z: audit-lobby-ui
  closed lobby#34 as not a bug (its binders disconnect only their own Activated / StateChanged connections).

### Menus / Settings (client_ui_hud)
- **#23 [Medium] device switch rebuilds every row — SKIP (design / rows owner).** Confirmed (`L.Key = "Board|" .. device`,
  `_relayout`, `DeviceChanged -> _relayout(false)`), but the rows really differ per device (AIM MODE vs AIM ASSIST,
  Mouse vs Gamepad sensitivity, per-device descriptions, key caps vs fixed pad glyphs). A fix needs a FinalRows
  "refresh for device" API or a debounce (a behaviour change).
- **#24 [Medium] SAVE does not flush — CROSS-OWNER, in progress.** SettingsController / KeyBindsController (audit-gameplay)
  add `Flush(): boolean` (their next window; expected SettingsController 1723198352 -> 1397022980, KeyBindsController
  3892378412 -> 1067045808). My side: SettingsFinal's SAVE calls both, existence-checked, before the toast.
- **#25 [Medium] gamepad cannot reach the lower bind rows — SKIP (needs the user: a design pick + pad check).** Confirmed by
  reading: on a pad the bind rows are out of `_chain`, `DefaultFocus` and the pad RESET; the list scrolls only through
  `_scrollIntoView` on selection, the mouse wheel or touch scrolling. Options: right-stick scrolling (a Thumbstick2
  binding in `_bindPad`) or bind rows as read-only focus stops.
- **#26 [Medium] phone footer buttons ~109 x 34 pt — SKIP (look change).** 141.6 x 44.5 canvas px at PHONE_K 1.3 with 8 px
  gaps (BACK 127.7 x 40 pt); any fix resizes the final art or adds hidden hit areas (new UI). Needs the user.
- **#10 [Medium], SettingsFinal part — SKIP (latent, not small).** Nothing calls it live (UIController has no Destroy). A
  Destroy that allows a second `new` on the same gui must also put back `List.Prototypes`, move `Rail.SelectedSplat`
  out of SplatClip, re-parent the touch-detached UIAspectRatioConstraint, remove the TitleOut / SubtitleOut copies and
  the RESET copy named Lobby, destroy Scroller / EdgeTop / EdgeBottom / FinalScale / Toast / FocusRing / Glyph* /
  InkLayer / SplatClip and keep + destroy the UiFx.Button handles, then clear SettingsBound (~30 lines + a rebuild test).
- **#45 [Low] portrait — SKIP.** No script sets ScreenOrientation; Roblox's default (LandscapeSensor) applies.
- **#46 [Low] double safe margin on phones — SKIP (look change).** Confirmed (`safe = 57` canvas px on each side on a
  DeviceSafeInsets gui).
- **#51 [Low] facade drops HandleBack — SKIP: note only.** SettingsFinal and SettingsInkShot set `HandleBack = nil`.
- **#52 [Low] Enter on two paths — SKIP (needs a playtest).** Test: arrow-key to RESET, press Enter once: it must read
  SURE? and not reset.
- **#54 / #55 / #64 [Low] — SKIP: note only.** Old screens' texts / fallbacks that cannot show in settings-only mode;
  Catalog's fallback weapon names (SwellRoller, TidebucketSlosher, GyreSplatling) go with a roster clean-up;
  SettingsInkShot is the `Design = "InkShot"` rollback screen (the owner decides whether it stays).
- **#39 [Low] UI.Fade's shared base table — FIXED 11-13 06:49Z (the leak; the per-root refactor not done).** Callers
  checked offline: SplattedScreenV2, HudCallouts and JudgeScreen forget what they capture (on Destroy; JudgeScreen also
  un-captures its rebuilt Percent numbers); the one caller that destroys captured parts mid-session was SplattedScreenV1's
  weapon disc: each new pictogram (Icons.set) and each dropped model view (WeaponIcon.Clear on a special kill) left the
  old parts in Fade's strong table. V1's applyInfo now puts the disc back to its authored transparency and forgets it
  BEFORE the rebuilds, then re-captures as before (2467352241 -> 3538146153). Spec Audit/Hud/SplattedParts "V1 forgets the
  weapon disc's rebuilt parts" (old V1: "P1 1" to be "P1 0.25"); V1's golden fingerprints unchanged. Was, 12:30Z: SKIP: note only. Read (71 lines): the strong
  keys are deliberate (its header: weak Instance keys lose entries) and `Fade.forget` exists for destroyed subtrees;
  `apply` walks `GetDescendants()` per call and writes every captured property (no change check). A per-root list would
  change `recapture` (an instance recaptured after `capture` is faded today because `apply` re-walks the tree), so the fix
  needs its callers checked (a script search, not allowed while Studio is overloaded). Worth doing with the callers in hand.

## Fixed with #1 in the 13:43Z landing (details)

- **#2 [Medium] error counts never reset — FIXED.** `noteMatch` clears `self._errors` (one table for stepScreen, hudFeedback
  and _gameplayCall): a screen or hook that errors 5 times is off for the rest of that match only. Per-match, not "reset
  after a good call" (that would warn forever for an intermittent error). Spec HudLifecycle (old code: "5 to be 6").
- **#3 [Medium] hidden HUD still writes every frame — FIXED (the part that writes).** `EnemyBars.Hide` returns at once after
  its first call (it wrote `Adornee = nil` on every pooled bar every frame). Checked, no change needed: `DamageArcs.Clear`
  while clear writes nothing (slots check Visible first); `CombatTextScreen.Step` while idle walks two short pools with no
  writes and must keep the feed's zoom smoothing current.
- **#14 [Medium] Store entries / EnemyBars memory grow all session — FIXED.** Combatant ids are never reused (CombatantStore
  `_nextId`), so it was growth, not stale bars. A new MatchId drops the entries whose record went (`Present == false`);
  within a match a leaver is still named; a change to nil prunes nothing. `EnemyBars:Reset()` (new) clears its
  per-combatant tables (incl. the #1 ray cache) and MatchHud's `noteMatch` calls it. Spec HudLifecycle (2 cases).
- **#18 [Medium] Z refusal with nothing on screen — FIXED.** The Z handler also needs `self._gui.Enabled` (MatchHud only
  stops stepping the HUD, `_visible` stays true). "Z hard-coded": not a bug (Ability 2 is SOON and unbound in KeyBinds;
  KeyHints shows a fixed Z). No practical spec (raw UserInputService input).
- **#19 [Medium] weak-keyed authored transparencies — FIXED.** `BASE` is a strong table; `Destroy` forgets this HUD's
  parts. No practical spec (a garbage collection cannot be forced).
- **#22 [Medium] hidden CTF board rebuilt on every store change — FIXED** (see #1: Store.ScoresVersion + part-by-part
  key). Spec HudFrameWork (old code: "2 to be 1").
- **#40 [Low] EnemyBars pools hold dead BillboardGuis — FIXED.** Step starts both pools over when the bars' folder was
  destroyed from outside (newBar makes a new folder).
- **#59 [Low] end-time changes not reported — FIXED (end times).** `SetMatchAttribute` returns true for a new PhaseEndsAt /
  MatchEndsAt. The RosterVersion-per-rotation-message half: SKIP (its readers were not all checked; a rebuild per
  rotation message is harmless). Spec HudLifecycle (old code: "false to be true").

## Fixed in the second landing (21:58Z; checksums in the table above)

- **#4 [Medium] GameplayScreen drives hidden classic parts — FIXED (partial).** On a crosshair-rig screen the hidden
  vertical ink tank's Fill is no longer resized / tinted every frame (the eased share still feeds the rig's gauge).
  Mode label: not a bug (its text is written only on a mode change; HUDNew hides the frame only if visible). Hidden
  reticle: SKIP (HudRedesignAim.spec pins HudBloom / HudFlash on the live rig template).
- **#5 [Medium] no results board after a hide mid-show — FIXED (latent).** A re-show after the show was left falls
  through to the settled board (with LOBBY); the show's cue list goes too. Pinned spec updated:
  MatchEnd/RoundEndShow.spec ("Show.Finished" -> "Show" nil: the settled board stands in).
- **#6 [Medium] a new sequence without `_interrupt` — FIXED (latent).** `_interrupt()` before a sequence of another key
  replaces the current one (`_stepResults`, `_stepEnding`); the normal Ending -> Results step only adds a "Hidden" note.
- **#7 [Medium] line-up / Top 3 with no stage keeps the MVP shot — FIXED.** Both early returns undo the MVP shot as
  `enterJudge` does (`leaveMvpShot`: its puppet parked, the live puppets back, the camera to Overview while the show holds
  it as Scripted).
- **#8 [Medium] FOV not restored — NOT A BUG.** CameraController writes FieldOfView every frame in Follow, Spectate and
  Overview; Scripted owners set their own (LobbyWalk, LobbyView, MapController).
- **#11 [Medium] death-screen border wave while hidden — FIXED (partial).** `stepWave` only while the death screen's gui
  is Enabled (MatchHud's map / menu gate turns it off): ~500 strip writes a frame nobody sees. 30 Hz / fewer strips:
  SKIP (look change; measure on a phone first).
- **#16 [Medium] HUD build failure takes the menus down — FIXED.** `_build` mounts the menus first (pcall + warn), their
  results hooks read the HUD once it exists. No practical spec (needs a live client): check Settings opens in a playtest.
- **#17 [Medium] old menu loop work in settings-only mode — FIXED (part).** No per-frame Tick table in settings-only mode
  (dispatchSettingsOnly ignores Tick); the 8 old screens are required on first open. The loop itself and the 6 models
  stay (live code uses them: quit timeouts, status toasts, LoadoutModel / QueueModel steps).
- **#20 [Medium] quest call-out runs out unseen — FIXED.** It starts only while the HUD shows (`self._visible`).
- **#21 [Medium] "0" burst when the round stops being live — FIXED.** Burst only from the last second shown, or at 0
  while the round still runs (OVERTIME too).
- **#24 [Medium] SAVE does not flush — FIXED (both halves live).** SettingsBinding:Flush (new) + SAVE calls it and
  KeyBindsController:Flush (existence-checked, pcall) before the toast; audit-gameplay's SettingsController:Flush /
  KeyBindsController:Flush (cancel the debounced save, send at once; true only when a save went out) went live ~22:0xZ.
  Spec MenusFixes (binding level); a real save needs a live client (the lead's playtest).
- **#30 [Medium] whole-tree search per slider nudge — FIXED.** AudioController / CrosshairPreview found once at bind and
  passed as ctx.Audio / ctx.CrosshairPreview (FinalRows' optional fields).
- **#32 [Low] silent V1 fallbacks — FIXED.** The three dispatchers warn once.
- **#37 [Low] onLobby without the settings-only guard — FIXED.**
- **#38 [Low] Kit activators never released — FIXED.** Button.Destroy drops its entry. Spec MenusFixes (old code: true).
- **#41 [Low] Classic numbers one top bar too low — FIXED.** The Classic rollback look subtracts the gui inset like Ink /
  Pop. No practical spec (the inset comes from GuiService).
- **#42 [Low] rig / HitInk dropped after one error — FIXED.** A debug Inspect never drops them; other calls only on the
  5th error (as `_stripCall`).
- **#47 [Low] FinalBridge in the live client — FIXED.** Installed only in Studio (specs / recipes still have it).
- **#48 [Low] rows cloned twice — FIXED.** The prototype itself goes to the builders (both clone it, checked).
- **#49 [Low] a row's Step error swallowed — FIXED.** Warn once per row.
- **#50 [Low] rollback designs required eagerly — FIXED.** SettingsDesigner / SettingsInkShot required in tryDesigner.
- **#53 [Low] blur snaps off on a fast open-close — FIXED (Backdrop).** Only a Completed fade switches the blur off; a fade
  cancelled by the next Set no longer does (closing within 0.25 s of opening now fades the blur out as designed).
  Transition part: note only (old menu).
- **#56 [Low] MatchHud writes GameplayScreen's private `_device` — FIXED.** `GameplayScreen:RefreshKeys()` (new).
- **#58 [Low] stale spectate target — FIXED.** DeathCam clears its target when another mode takes the camera. Pinned spec
  updated: Hud/DeathFlow.spec (the last call is now "Target:nil"; the mode stays the new owner's).
- **#60 [Low] Dependencies — FIXED (declarative).** MovementController and EquipController added (no cycle; the Loader's
  topological order, alphabetical ties, is unchanged: both already started before UIController, checked offline). The
  "EquipController could overwrite RespawnNow" worry: not a bug (set to nil once at require time; `_build` sets it).

## Skipped / other owners (client_ui_hud, beyond the Menus list above)

- **#9 [Medium] reward vs results — NOT A BUG today, CROSS-OWNER for robustness.** MatchMachine fires MatchResults before
  the MatchEnded handler pays, so this round's reward cannot arrive first. Robust fix = MatchId on RewardGranted:
  audit-server queued the payload side after its Mediums (14:00Z: may end as cross-owner for the lead); audit-gameplay told
  to skip the optional type fields until then; then ResultsScreen compares ids. FOR THE LEAD if not done.
- **#10 [Medium] incomplete Destroy paths — SKIP (latent, a refactor).** Nothing destroys or rebuilds MatchHud in the live
  flow (UIController never does; the DevBridge uses SetSource). MatchHud.Destroy already leaves the show (`_roundEnd:Reset`
  -> `_interrupt` -> show:Leave). CombatTextScreen / StageMapScreen have no Destroy; ResultsScreen / JudgingMeterScreen
  only disconnect / flag; a full fix = new Destroy methods + runtime-part tracking in four binders.
- **#12 [Medium] Reduce Motion — SKIP (owner pick 2026-10-12: ignored game-wide, FullMotion).**
- **#13 [Medium] client-side coin estimate / First Splat — CROSS-OWNER.** The only client guess in the coin feed is the
  streak (KillRewards.forSplat with KillFeats' count); "First Splat" is a banner. Needs `KillerStreak` / `FirstSplat` on
  CombatantEliminated (audit-server queued it after its Mediums; FOR THE LEAD if not done). The "coins in flight on top of the
  payout" part cannot happen (Coins.trackBalance runs only while the HUD shows; RewardGranted arrives with it hidden).
- **#15 [Medium] watched folders by name — NOT A BUG.** The server never re-creates Combatants / Teams / PaintOwners
  (CharacterService:Init creates Combatants once; TeamManager reconciles in place; TeamManager.Destroy has no live caller).
- **#27 / #28 [Medium] death-screen buttons in a `None` gui / HUD top row vs the top bar — SKIP (needs a device check).**
  Moving the card or the top row is a layout change; check on a notched phone / a phone profile with the top bar first.
- **#29 [Medium] Enum.Font / RenderStepped — SKIP: note only.** Works today; measuring with FontFace needs
  GetTextBoundsAsync (yields, not per frame); moving MatchHud to PreRender changes the HUD's frame order (live check).
- **#31 [Low] sequential screen waits — SKIP.** The `_ready` gate is deliberate (no showing an unbound screen); the delay
  only happens while UiScreens is still binding; DeathFlow pins the bind order.
- **#33 / #34 [Low] vote cool-down / Esc — SKIP.** The server rate-limits (its number is the server session's); Esc
  needs a live PC check and the old X was dropped (D15), so a remedy would be new UI.
- **#35 [Low] vote blur — NOT A BUG.** MatchHud steps the vote only while `rotation.Vote ~= nil` and the binder's
  Heartbeat watchdog lifts the blur and unbinds Back when it goes; the `view == nil` branch already unbinds the keys.
- **#36 [Low] two leave budgets — SKIP.** Sharing one would add state to two pure models + spec rework for a rare case
  ("Leaving..." for up to 6 s).
- **#43 / #44 [Low] HudCallouts <-> Announce inbox; lane B required — SKIP.** A refactor; the inbox is bounded in practice
  (timestamps, WaitMax 12 s, Reset clears it); the live template has LaneB.
- **#57 [Low] key caps that bind late — SKIP.** Every cap on the live template exists at bind; a retry would search the 7
  retired cap paths forever.
- **#61 [Low] SplattedScreenV2 copies V1 — SKIP: note only (refactor).**
- **#62 [Low] Ink RPG refusal exception — SKIP (a feedback decision).** Removing it adds a shake + error sound to presses that
  are silent today; first confirm G with the RPG fires it.
- **#63 [Low] StageMapScreen hover / bar work — SKIP.** Resetting the hover would wipe a gamepad selection's hover; the
  no-bar return writes `_barText` that Inspect / specs read; ~16 writes need per-property guards: measure first.
  (11-13: re-read, still SKIP — the hover reset needs a pad check, the writes a measurement. The bar's dead HUD lift was
  removed separately, see "Skips re-read".)

## For the lead to remove (seen, not touched)

- `ServerStorage.DsSpecsCheck.Hud.DeathFlow.spec` (a stale copy outside Tests; it will keep the old #58 expectation).
  Already gone in the 14:39Z autosave (AutoRecovery_10): nothing to remove unless it is back.

## Routed to the lead (not this session's)

- **Data/ItemRarity "the live match HUD's WeaponName name gradients" fails (21:3xZ, audit-server's run) — pre-audit, not
  mine.** The case reads only the template `StarterGui.UI.GameplayHUDScreen` › `WeaponName.<tier>.Text.Text.UIGradient`
  and ItemRarity (no HUD code). The template's gradients are the same in the 11-11 07:00 autosave (before the audit) and
  the 11-12 14:39Z one: Common `0 E9E9E9 | 0.5 4D4D4D | 1 E9E9E9`, Uncommon 01F511 / 44BE5A, Rare 0192F5 / 4467BE, Epic
  BC01F5 / 7844BE, Legendary F58F01 / C58C3C (also in Drafts.GameplayHUDScreen_FinalV3 and the GameplayShowcase
  import); only the parked Drafts.GameplayHUDScreen_FinalV2 keeps ItemRarity's Figma set (FFFFFF / 9C9C9C / E0E0E0 …).
  So it has failed since the 11-07 card look (FinalV3) / the 11-09 GameplayShowcase template. Fix = the user's pick:
  the spec follows the HUD's own name gradients, or the template is recoloured to ItemRarity's (a HUD look change: not
  done here). Read with `tools/rbxl_gradients.js` (read-only .rbxl reader).
- The old menu screens / models behind settings-only mode (Home, Play, Room, Locker, Profile, Credits, HowToPlay, Pause;
  SettingsInkShot / SettingsDesigner rollback designs) are now required lazily; the lead decided 22:06Z they stay.

## Modular (2026-11-13; brief reference/audit_cleanup/MODULAR.md) — DONE (LIVE / deferred / not built)

**Status (04:32Z, "audit-hud-ui: all done").** Live: #61 (SplattedScreenParts + V1 + V2; hold 1 04:15:37-04:19:38Z) and the
Format / Keys adoptions (HudCallouts, QueueModel, EnemyBars; hold 2 04:27:22-04:32:08Z), each at its predicted checksum.
Deferred by the lead to weapon inspect's sign-off (its files, its rollback gates on their checksums): #36 (QuitModel /
LobbyLeave, PART 9 + spec LeaveBudget ready) and the shared#47 client switch (FinalLayout, PART 11 ready; audit-server's
part 2 is live). Not built: the PendingRequest kit helper (the brief's condition is not met). Rules / scale: no items for
this session. Live after hold 2: Hud/ 672/0/3 skipped, Menus/ 305/0/2, Quests/QuestBurst 13/0, Quests/QuestToast 11/0
(Audit/Hud 23/0 inside Hud/). Rollback dry run: 36 restorable, 0 problems (34 + V1 + QueueModel; V2 / HudCallouts /
EnemyBars keep their first before-copies; the new SplattedScreenParts has none: after a rollback it stays, unused, for the
lead to delete). One slip: hold 2's lock waiter started 28 s after hold 1's release, not 2 min (fairness rule); it took
nothing (audit-lobby-ui had the lock) and its next try came after their release.


Status: every hunk built and checked offline (no Studio); lands in this session's Studio window after the lead's final
playtest. Bases = the live sources (the 14:39Z autosave, plus this session's 21:58Z landing for V2): V1 1200720383,
V2 3726308401, QuitModel 435344653, LobbyLeave 2138916268. Built by `tools/gen_modular.py` (from `base3/` into
`drafts3/`, with a `.diff` per script); the Studio payload `tools/modular_drafts.lua` is generated from the same data
(PART 8 = #61, PART 9 = #36), predicted sums in `tools/modular_expected.txt`, window calls `tools/window3_*.lua`.

- **client_ui_hud#61 [Low] SplattedScreenV2 copies ~375 lines of V1 — FIXED, LIVE 11-13 04:19Z (Studio 92e99a15, hold 1 04:15:37-04:19:38Z).** Every artefact landed at its predicted checksum: SplattedScreenParts created 19352 B 2104615396 (Archivable), V2 3726308401 -> 1204899497, V1 1200720383 -> 2467352241; spec SplattedParts 9441 B 1891066670 -> filled 9696 B 3248843294. Golden master captured on the OLD code (each case drawn twice, identical): V1 Group310 1256264144, V1 Deathscreen 216809444, V1 DeathscreenGoo 571742546, V2 Final 3576260334, V2 Jelly 216809444 (the jelly card kept V1's Deathscreen border and drips: same drawing; not the "no frame" hash 244501393). Old code: 7 failed (dropFall identity; setFlood: a float32 tolerance, fixed to 1e-5; the 5 captures). Drafts: SplattedParts 7/0, Hud/SplattedScreen (V1 + V2 binders) 64/0. Live after landing: 7/0 and 64/0. Rollback copies: SplattedScreenV1_before new; V2's copy keeps its first before (969125808). Was prepared as: New module
  `MatchHud/Screens/SplattedScreenParts` (19352 B, 2104615396): V2's copied helpers verbatim (uiScale, setTexts,
  guiChild / imageChild / textChild, panel, hashUnit, splitDrip, collectDrips, makeFalls, placeDrip, placeFall, fade,
  setFlood, resetSplat, fallingCount, paint; built in Studio from the live V2's text between its two "copied" markers,
  so nothing is retyped) + `dropFall` (moved from V1, which keeps `DeathScreenModule.dropFall = Parts.dropFall`) + the
  numbers both files carried (DesignW / DesignH, OffScreen, BaseShade, SplatHitValley, SplatGlassAt / Count,
  SplatCardDropsAt, ReadyGreen, ReadySound, PressTime, PendingTimeout; the drip / feather / drop numbers only the helpers
  use live there unexported). Behaviour: identical. The 13 helpers V1 and V2 had byte-identical move as they are; the 4
  with V2 marks are V1-safe supersets (collectDrips adds Column / Ride = 0, which V1 never reads; placeDrip / placeFall
  add an optional `ride` that V1 never passes: `+ 0`); setFlood's only difference (V2's InkShot goo feather) became a
  parameter, each binder passing its own layouts (V1 { Deathscreen }, V2 { Deathscreen, InkShot }). V1 1200720383 ->
  2467352241 (79374 B), V2 3726308401 -> 1204899497 (117273 B). Checked offline: no name the move removes is still used,
  every helper a binder calls is bound once, no binding is unused, no name collision, no early use, the module has no
  free names. Spec `Audit/Hud/SplattedParts` (9441 B, 1891066670): V1.dropFall is the shared one; setFlood's layouts;
  and a golden master: V1 on Group 310 / Deathscreen / Deathscreen Goo and V2 on Final / jelly, stepped at 30 Hz to 7 s,
  every drip / part / let-go drop, the flood scale and the four flood panels with their feathers fingerprinted at 10
  frames, twice (deterministic); the fingerprints are captured on the OLD code in the window (then `EXPECTED` is filled
  by editSpec) and must not change with the new code. Plus the binders' own Hud/SplattedScreen (V1, 36 cases) and
  Hud/SplattedScreenV2 (29) and all of Hud/ against the drafts. After a rollback (rollback.lua) the new module stays
  unused: the lead deletes it.
- **client_ui_hud#36 [Low] two client copies of the RequestLeaveMatch budget — PREPARED, LANDS LATER (lead, 11-13 04:0xZ: QuitModel / LobbyLeave are weapon inspect's files and its rollback gates on their checksums, so it waits for that build's sign-off, as gameplay's view-gun dedupe; PART 9 + spec LeaveBudget are ready, unchanged).** Both copies
  already read the numbers from the Remotes declaration; what was twice: the reading (+ fallbacks 2 / 0.2, margin 0.25)
  and the bucket rules. Now QuitModel owns both (budgetAt / trySpend / refund, on any holder with Tokens / TokensAt) and
  LobbyLeave aliases its numbers and calls its rules (LobbyLeave no longer requires Remotes). No behaviour change: each
  button keeps its own Tokens. QuitModel 435344653 -> 1614245368 (10796 B; peer file: weapon inspect's 11-10 LOBBY
  button, OK asked), LobbyLeave 2138916268 -> 3625644646 (5938 B). Spec `Audit/Hud/LeaveBudget` (3538 B, 2930422498):
  the numbers; the rules (old code: no trySpend); both buttons answer the same press timeline identically. No Remotes
  accessor needed (one reader, QuitModel, reads the declaration directly).
  **Option for the lead (not prepared): ONE shared bucket** (the finding's "Why": two quick L presses then the Settings
  LOBBY button sends a request the server drops, "LEAVING..." until the 6 s timeout). It changes that behaviour and
  needs the shared budget handed to both buttons from UIController (MatchHud options + the menus' app + SettingsFinal +
  MenuTypes; QuitModel is frozen, so no module field): ~7 files, 4 of them weapon inspect's, for a rare case.
  Recommendation: leave it (the dedupe above is the modular part). Lead (04:0xZ): agreed, left out.
- **PendingRequest kit helper — NOT BUILT (the brief's condition is not met).** No 2+ kit / HUD screens carry a
  Maid-style "request + task.delay timeout" pattern: the HUD's pending states are frame-stepped (`now` passed in) and of
  two kinds: 2 s "one press per request" guards of 2-3 lines (SplattedScreenV1 / V2 RESPAWN NOW, MapVotingScreenV2's
  vote) and the RequestLeaveMatch state machines (LobbyLeave / QuitModel, deduped under #36; Menus' quit timeout). The
  lobby's task.delay uses (ShopPage, StoreButtons, PartyController, EquipController) are animation / clean-up timers,
  not pending requests. audit-lobby-ui told; if its Inventory / Equip / Crate / Shop screens repeat one request pattern,
  the kit owner builds the helper then.
- **Adopt audit-gameplay's `Shared.Utilities.Format` (1644278647) + the lead's optional literal — LIVE 11-13 04:3xZ (hold 2
  from 04:27:22Z; lead OK 04:1xZ).** Drafts at the predicted sums; against them: Quests/QuestBurst 13/0, QuestToast 11/0,
  Menus/ 305/0/2, Audit/Hud 23/0; landed with no mismatch (HudCallouts / QueueModel / EnemyBars below). Was prepared as: No behaviour change: HudCallouts' `commas` was Format.commas byte for byte (now
  `local commas = Format.commas`; 1312382161 -> 3733859118), QueueModel.clock was Format.clock byte for byte (now
  `QueueModel.clock = Format.clock`, its API kept; 1322035185 -> 652687982), EnemyBars reads the map's name from
  `Keys.Instances.ActiveMap` ("ActiveMap") instead of the literal (1277633519 -> 3335408309). PART 10 of
  tools/modular_drafts.lua; checked with tools/balance.py (a first draft left a dangling `end`: caught offline).
- **shared#47 client side: FinalLayout reads the server's `Keys.PlayerAttributes.CanPickR15` — PREPARED, DEFERRED
  (lead 04:1xZ).** FinalLayout's rigRowAllowed() decides the Settings AVATAR TYPE row with RigChoice.canPickR15 on the
  client; with the allow-list server-only it must read the yes / no AvatarService sets (audit-server's part 2). FinalLayout
  is weapon inspect's 11-10 file, so it waits for that build's sign-off (as #36), and goes only after audit-server's
  part 2 is live (before it, the row would hide for admins). The allow-list is empty today (admins only), so it stays
  client-readable meanwhile at no cost. Ready: PART 11 in tools/gen_modular.py (FinalLayout 2633557442 -> 1595043086,
  the RigChoice require swapped for Keys; nothing else in the menus listens to IsAdmin for that row). audit-server's part 2
  is LIVE (04:26Z: AvatarService 1281278839 -> 56148068 publishes CanPickR15 at join and on every IsAdmin change; new
  server-only AvatarService.RigAccess 421727377; AvatarConfig 3597220761 -> 1569252104, a comment only, the lists stay
  client-readable), so the switch now waits only for weapon inspect's sign-off.

## Dead specs (2026-11-13; reference/audit_cleanup/DEAD_SPECS.md "audit-hud-ui (41)") — DONE

The lead's naive scan listed 41 spec lines / 78 names in this area (a FindFirstChild / WaitForChild name found nowhere in
the place and not made by the spec). Triaged offline: every candidate spec is byte-identical to the 14:39Z autosave
(checked live 06:1xZ on Studio a07c2427; my SplattedParts.spec = its local copy 3248843294), so the reading was done on
those sources (dead_specs/autosave10, dead_specs/triage.py -> triage_out.txt), with the live StarterGui.UI / Drafts tree read
once (read-only) and every rollback.lua / swap.lua under reference/ grepped for the names it parks screens under.

**Counts (names):** 2 dead -> fixed (2 specs edited) · 5 rollback paths -> kept · 59 made at runtime by the code under test
· 4 made by the spec itself · 8 deliberate absence checks (`toBeNil`: a removed thing must stay gone) -> no change.

- **Fixed: `Drafts.GameplayHUDScreen_Final` (Hud/FinalRoster, Hud/FinalAnnounce).** That import went live on 10-21; the
  only rollback that parks a screen under that name (final_gameplay_hud/build/lead/rollback.lua) needs a live FinalV1 and
  `Drafts.GameplayHUDScreen_TrythisCards`, and the polish rollback needs `Drafts.GameplayHUDScreen_FinalV1`: none exists, so
  the name can never come back. The rollbacks that can still run (gameplay_showcase -> FinalV3 live, V4 parked as
  `_Showcase`; weapons_frame_settings -> FinalV2 live) all leave a Design = Final HUD live, which both specs already find.
  So the dead lookups were deleted, not repointed (a repoint would be just as unreachable); nothing a case checks changed.
  FinalRoster: finalTemplate() = the live Design = Final HUD, the t.fail text without the draft. FinalAnnounce:
  hudTemplate() = the parked FinalV3, else the live GameplayHUDNew (the draft branch gone); the "Announce on the Final
  template" lookup = Drafts.GameplayHUDScreen_FinalV3 or the live Design = Final (the `or ..._Final` gone; skip label
  says FinalV3); 2 stale comments. Landed 06:18Z at the predicted sums (FinalRoster 3071720391 -> 2695670187,
  FinalAnnounce 346327284 -> 3057624805; dry run first, then checksum-gated exact swaps + compile check). Run (only these
  two, Verbose): **Hud/FinalRoster 21/0/0, Hud/FinalAnnounce 29/0/0**; the Final-template cases ran (FinalRoster's
  Top10 case on the live FinalV4; FinalAnnounce's 7 HudCallouts / Announce cases on the parked FinalV3, which has a
  baked Screen.Announce). Lock window 06:18:17-06:19:02Z (the lead's placeholder playtest lock said Edit work goes on).
  Rollback copies: ServerStorage.AuditRollback.Hud now 38 (+ FinalRoster.spec_before, FinalAnnounce.spec_before);
  `before/` / `after/` hold the two texts (dead_specs/before, dead_specs/after too).
- **Kept (rollback paths, not dead):** each is the name that design's own rollback.lua parks the live screen under, and
  every spec looks at the live screen first, so the fallback only matters after a rollback, where it is exactly right:
  `SettingsScreen_Final` (Menus/FinalRows, Menus/SettingsFinal; final_settings/build/coordinator/rollback.lua),
  `SplattedScreen_Final` (Hud/DeathLeave; deathscreen_final/build/lead/rollback.lua), `MapVotingScreen_V2`
  (Hud/MapVotingScreenV2; map_voting/build/lead/rollback.lua + rollback_all.lua), `Top5PlayersScreen_Top3`
  (MatchEnd/Top3Screen; top3_show/build/screen/rollback.lua).
- **Extra pass the naive scan cannot see** (draft names handed to a helper such as `draft("X")`, in UI / Menus / UIKit /
  Hud / MatchEnd / Loading / Audit.Hud): only `SplattedScreen_Final` in Hud/SplattedScreenV2 and my Audit/Hud/SplattedParts
  (the DeathScreenFinal rollback path again: kept) and `LobbyScreen_Old` in UIKit/Contracts (a ScreenGui the case builds).
  No other dead draft name in this area.

Per line (RT = made at runtime by the code under test; SP = made by the spec; AB = absence check; R = rollback path):

| Spec | Names -> outcome (where it is made / why) |
|---|---|
| UI/JudgeScreen | InkJudge RT (Widgets.JudgeScreen GUI_NAME) |
| Menus/RankedPanel | Queue RT (RankedController.RankedPanel `buttons.Name = "Queue"`) |
| Menus/SettingsInkShot | InkShotBridge RT (Menus.Screens.SettingsInkShot) |
| Menus/FinalRows | SettingsScreen_Final R |
| Menus/SettingsFinal | SettingsScreen_Final R; FinalBridge RT (SettingsFinal) |
| Menus/SettingsLobby | FinalBridge RT |
| UIKit/Contracts | RequestStubService AB (gone since Chat 39) |
| UIKit/InkSplatter | UiFxSplatScale, UiFxBackdrop RT (UI.InkSplatter) |
| UIKit/UiFx | UiFxShine RT (UI.UiFx) |
| UIKit/UiScreens | UiScreensPop RT (UiScreens.Transitions) |
| UIKit/GooWipe | GooPanelTop RT (UI.GooWipe) |
| UIKit/SplatWipe | WipeScale RT (UI.SplatWipe) |
| UIKit/Integration/UiTemplatesLive | UITemplateDrafts RT (UiTemplateService parks Drafts there at server start); RequestStubService AB |
| Hud/HudData | Events RT (MatchHud.Bindings / Preview) |
| Hud/HudScreens | Number1, Number3 RT (CombatTextScreen `"Number" ..`); Segment1 RT (StageMapScreen `"Segment" ..`); FeedWipe RT (CombatTextScreen); FeedSlam AB |
| Hud/SplattedScreen | EnterScale RT (SplattedScreenV1 / V2) |
| Hud/HudPolish | HitInkBorder, InkDrops RT (GameplayScreen.HitInk); EnemyHealthbars RT (EnemyBars) |
| Hud/Leaderboard | Team2, Player11, Player12 RT (LeaderboardScreen `"Team" ..` / `"Player" ..`; Player12 checked gone after a leave) |
| Hud/CrosshairNew | Sweep, ArcTrack RT (CrosshairRig); Rifle1 AB (the old per-class parts) |
| Hud/HudRedesignAim | HudFlash, Ammo RT (GameplayScreen; Ammo = copyText(..., "Ammo", crosshair)); ReloadBar AB; Loadout, HealthBar, Controls SP (the V1-row case builds them) |
| Hud/HudRedesignCallouts | PolishScale, CountdownBurst RT (HudCallouts) |
| Hud/HudMotion | HudShine RT (MatchHud.HudMotion) |
| Hud/HudCues | Events RT |
| Hud/CrosshairRig | Crop, ArcFill RT (CrosshairRig); GaugeFill AB (the old gauge parts) |
| Hud/FinalXPFeed | Line_ RT (XPFeed `"Line_" .. n`) |
| Hud/CrosshairSettings | NewRingBoost, NewLine, NewRing, NewDot, NewLineTR RT (CrosshairRig, `"NewLine" .. key`) |
| Hud/SplattedScreenV2 | TileR RT (SplattedScreenV2 border tiles `"TileR" .. r .. "C" .. c`) |
| Hud/StripFeed | WeaponView AB (the strip's gun is no WeaponIcon view); Events RT |
| Hud/MinimapRound | Round RT (MapController.MinimapView `Name = "Round"`) |
| Hud/GameplayHUDCards | CardPose RT (GameplayHUDNew.Cards); Numbers AB |
| Hud/FinalAnnounce | GameplayHUDScreen_Final DEAD -> FIXED |
| Hud/FinalCoins | CoinFeedFinal RT (Final.Coins) |
| Hud/FinalRoster | GameplayHUDScreen_Final DEAD -> FIXED; YouMark, RosterFx, Card_1..Card_11 RT (Final.Roster, `"Card_" .. id`) |
| Hud/DeathLeave | SplattedScreen_Final R; Events RT |
| Hud/MapVotingScreenV2 | MapVotingScreen_V2 R; Voter_101 (`"Voter_" .. id`), MapVoteBlur RT (MapVotingScreenV2) |
| Hud/InspectPill | TrythisPose RT (GameplayHUDNew.Trythis) |
| MatchEnd/Top3Screen | Top5PlayersScreen_Top3 R |
| MatchEnd/Top3Spots | Open SP (`spotPart(folder, "Open", ...)`) |
| Loading/LoadingArrival | TeleportMeta RT (ReplicatedFirst.LoadingScreen.V2 stamps a TeleportMeta StringValue) |
| Audit/Hud/KitFixes | UiFxShine RT |
| Audit/Hud/SplattedParts | FloodScale RT (both binders `uiScale(frame, "FloodScale")` on the border at bind) |

Rollback dry run after it (read-only, 06:2xZ): 38 restorable, 0 problems.

**Lead's follow-up (06:2xZ, from audit-gameplay's pass): MatchHud.Screens.StageMapScreen :863 — NOTED, not changed (not a
one-line removal). REMOVED 06:50Z after the lead's OK (06:3xZ): see "Skips re-read" below.** `hudObstacles` looks for the HUD's `Loadout` / `HealthBar` so the Super Jump map's key bar lifts
clear of them. Dead in every state: the live FinalV4 has neither; a template that still has them gets them hidden at bind
(GameplayScreen RETIRED_PARTS, 10-29 stage 8b), so the `part.Visible` check never passes; and the Final HUD hides its own
bottom parts under the open map (GameplayHUDNew.Step: player, slots, abilities, version, kill feed, status), so there is
nothing new to avoid either. The lift is therefore always 0. But the lookup is the only input of a whole feature:
hudObstacles (:846-868), the call + the `shown` part of the placement key (:890, :895), the lift block (:924-950),
`_barLift` (:108, :493, Inspect BarLift :1099), BAR_HUD_GAP (:154) and the public pure `StageMapScreen.barLift`
(:870-884), pinned by SuperJump/Map/MapDiorama "moves the bar up just clear of the HUD's health bar and loadout"
(:2000-2013). Removing it properly is ~6 hunks here plus deleting that spec case: a behaviour-neutral refactor (out of
this pass's rules), left for a cleanup pass. Line numbers from the 14:39Z autosave (StageMapScreen 1132907470).
Files: dead_specs/ (triage.py + triage_out.txt, live_check.lua, edits.py + plan.json, land_dry.lua / land.lua,
run_specs.lua, before/, after/). Not done here: nothing deleted, no other spec touched, no group or full-suite run.

## Skips re-read (2026-11-13 06:3xZ; lead: "keep going down the list") — DONE

Every finding marked skip (31: client_ui_hud 26 + the kit's 5) re-read against the lead's bar: a real code bug, not
note-only / decision / device / peer file, fixable and spec'able without a live check.

**Counts per reason (31):**
- **Fixed now: 1** — #39 (see its entry: SplattedScreenV1's weapon disc left its rebuilt parts in UI.Fade's table).
- **Done earlier: 1** — #61 (Modular, live 04:19Z).
- **Peer file: 1** — #36 (prepared; waits for weapon inspect's sign-off).
- **Decision / look / design (the user's or another owner's call): 8** — #12 (the user's Reduce Motion pick), #23 (a
  rows behaviour change), #26 and #46 (phone look), #62 (refusal feedback), #33 (a client vote cool-down = what a press
  in it does), kit #18 (matchmaking's teleport outcome), kit #30 (MinimalKit widths / fader).
- **Device or live check needed: 7** — #25 (pad + a design pick), #27 / #28 (notched phone, top bar), #34 (Esc on the
  live PC client; a remedy is new UI), #52 (Enter on two paths: a playtest), #63 (pad hover; measure the writes),
  kit #8 (notched phone).
- **Note only / not a bug in practice: 12** — #29, #31, #43, #44, #45, #51, #54, #55, #57, #64, kit #25, kit #38.
- **Latent refactor, no live caller: 1** — #10 (Destroy paths; MatchHud / SettingsFinal are peer files too).
Partial skips inside fixed items (#4 the hidden reticle, #11 the 30 Hz wave, #59 the RosterVersion half, #53 the old
menu's transition, #17 the menus loop) re-read too: none passes the bar (spec-pinned, look, harmless, old screen, used).

**Plus, lead OK 06:3xZ: StageMapScreen's dead HUD-obstacle lift removed (behaviour-neutral).** `hudObstacles` (the
only reader of the retired Loadout / HealthBar), the public pure `StageMapScreen.barLift`, BAR_HUD_GAP, `_barLift` and
Inspect's BarLift are gone; the bar sits at its home (`bar.Position = home`, the value the lift always gave: 0 lift);
the placement key drops the always-empty obstacle names and keeps the bar parent's size (the title re-fit after the
pop-in still happens when it did). MapDiorama's "moves the bar up just clear of the HUD's health bar and loadout" case
went with it (a 2-line note in its place). StageMapScreen 1132907470 -> 306643393, MapDiorama.spec 1282708157 ->
1845589864.

**Window 06:48:50-06:51:05Z** (lock waited behind audit-lobby-ui's; Edit only), each step checksum-gated at the predicted
sums: A) Audit/Hud/SplattedParts.spec gets the #39 case (3248843294 -> 1251380673; own spec, no rollback copy) — run on
the OLD V1: **7 passed, 1 failed** ("P1 1" to be "P1 0.25": the destroyed pictogram part still held); B) V1 fix ->
**Audit/Hud/SplattedParts 8/0/0** (the golden fingerprints too) and **Hud/SplattedScreen 33/0/0**; C) StageMapScreen +
MapDiorama.spec -> **SuperJump/Map/MapDiorama 31/0/0** (one case fewer) and **Hud/HudScreens 37/0/0**. Rollback copies
38 -> 40 (+ StageMapScreen, MapDiorama.spec; V1's copy stays its pre-audit original), dry run 40/0. Two MCP calls that
started a run in the same call dropped ("Target is not reachable": task.spawn runs the specs before returning); the runs
finished and their results were read from the attributes. Files: skips2/ (edits2.py, plan.json, before/, after/,
payloads); before/ and after/ updated.

## Round 4 (2026-11-13 afternoon; reference/audit_cleanup/ROUND4.md "audit-hud-ui") — DONE (#9, #13 both halves, #36, shared#47 LIVE; room reasons and #63 closed with reasons; Remove Ranked LIVE 22:53Z)

Rules this round: records here, every pick a row in DECISIONS_OVERNIGHT.md "Round 4", look / feel only behind a switch
(default = today), short measurement playtests under BOTH locks. Studio a07c2427. Bases checked live before each push.

1. **Custom-room refusal reasons (`CreateCooldown`, `MatchInProgress`, `NotInMatch`) — CLOSED, no change (no existing
   message path; no new UI allowed).** Read on the live sources (audit-server's after/ copies):
   - Room actions: MatchmakingService's `RequestCustomLobbyAction` handler calls `HandleAction` and drops its answer, and
     `CustomLobbyCore._reject` only reports (security) and re-sends the room state ("refused like any lobby rejection:
     reported (Info) and the player's lobby state re-sent", Chat 44). No refusal reason of ANY kind reaches a client
     (the older RoomFull / NotHost / InvalidCode … have no client text either).
   - The only UI that sends room actions is the old Menus Room screen, and settings-only mode (RotationConfig.Enabled =
     true, the live setting) never shows it: custom rooms are not reachable in the live game.
   - `NotInMatch` (MatchVote) does travel, on the existing vote answer (Notify MapVote { Ok = false, Reason }): the vote
     screen answers every refusal the same way (the refused splat flies back + the error cue; no reason has text). That
     is its existing feedback; a readable line would be new UI.
   What it would take if custom rooms come back: a server reply carrying Ok / Reason (audit-server: a Notify kind or a
   CustomLobbyUpdated field) + a reason -> text table shown through Menus' existing `toast(..., "Error")`.
2. **client_ui_hud #13 (client side).**
   - **Payout half — LIVE 13:02Z.** Final.Coins' trackBalance: when a payout is seen (store.Reward changes to a
     reward), every coin still flying to the pill and every line still waiting to leave gets Amount 0: they finish
     their flight (3 coins each, as before) but add nothing, so the pill never counts the round's coins on top of the
     profile that already holds them. Final.Coins 4111127110 -> 3714271942 (rollback copy). New spec Audit/Hud/CoinPayout
     (3366 B, 2659956273): on the OLD code 0 / 1 ("expected: 8 to be 0": the 8 in-flight coins counted again); after
     **1/0/0**; Hud/FinalCoins (its payout-fold case D18) **15/0/0**.
   - **Server values — LIVE 13:39Z** (after audit-gameplay's Remotes / Types.Net 13:06Z and audit-server's MatchMachine
     270200021 -> 3537311669). Schema agreed by audit-gameplay + audit-server 13:0xZ: a
     follow-up s2c event `SplatPayout` { VictimId, ServerTime (the elimination's own), Role "Killer" | "Assist", Lines,
     Total, KillerStreak?, FirstSplat?, MatchId (always set) }, sent only to the earner; it reaches the client BEFORE
     CombatantEliminated (MatchMachine sends it inside DamageService's Eliminated signal: audit-server 13:2xZ); nothing
     for bots, a Total of 0, or a round RewardPolicy skips (NoRewards / Custom / Test / failed / admin-power). Client
     (round4/edits_r4c.py, at the live bases: MatchHud 2382187764 -> 1988730972, Bindings 3139822592 -> 3996713588, spec
     SplatPayout 7420 B 1917438059): Bindings listens to it (validator: VictimId, Lines, Role). On a live HUD the points
     feed / coin feed come from its Lines at once (MatchHud.payoutReward rebuilds KillRewards' shapes); the killer's
     banners come when the payout's half and the elimination's half meet (VictimId @ ServerTime, either order), in the
     usual order (streak, then first): the payout's KillerStreak / FirstSplat decide, a field it leaves out keeps the
     client's line; a half left alone for MatchHud.PayoutGrace (0.5 s) shows what it has (no payout: the client's
     KillFeats lines, and no coins). Previews keep the estimate; switch `MatchHud.ServerPayout` (true; false = the
     estimate everywhere). Landed 13:39Z at the predicted sums (the landing checked Remotes.SplatPayout first): MatchHud
     2382187764 -> 1988730972, Bindings 3139822592 -> 3996713588 (rollback copies; Bindings' is new). New spec
     Audit/Hud/SplatPayout (7420 B, 1917438059): on the OLD MatchHud 1 / 5 (only the rollback/preview case, today's
     behaviour, passed); after **6/0/0**; Hud/HudCues **17/0**, Hud/HudData **20/0**, Hud/DeathFlow **25/0**,
     Hud/InspectPill **13/0**. Window 13:38:12-13:41:26Z; rollback dry run 46/0. Not seen in a live match yet (audit-server
     smokes its half in its check playtest; the client half wants one look: the points feed and a First Splat banner).
3. **client_ui_hud #9 — LIVE 12:44Z.** `ResultsScreen.GetXp`: when the reward (RewardGranted, MatchId since audit-server's
   window 2: Progression sets `payload.MatchId = results.MatchId`) and the results both carry a MatchId, the reward counts
   exactly when they match, whichever arrived first; otherwise the old rule (a reward that came after the results,
   NoteResults). The store keeps the whole payload (`store.Reward = payload`), so no store change. ResultsScreen
   2748684679 -> 1146465780 (rollback copy, AuditRollback.Hud 41). New spec Audit/Hud/ResultsReward (2218 B,
   4076061397): on the OLD code 1 passed / 2 failed ("false to be true": a reward before its results; "true to be
   false": another match's reward); after: **3/0/0**; Hud/RoundEnd (its id-less reward case keeps the old rule) **7/0/0**.
4. **#63 StageMapScreen per-frame writes — CLOSED, no guards (measured: they cost ~nothing).**
   - In-match attempt (12:42-12:46Z, both locks, bot duel via MatchmakingController Join + server Skip): no numbers. The
     map never opened in MatchHud's sense (the StageMapScreen gui stayed disabled: MatchHud opens it from
     InputController:IsDown("Map"), and holding the virtual action for 7.5 s did not enable it in that duel), and the
     first probe script stopped updating after ~8 s (likely a respawn reset). Play stopped, both locks released at once.
   - Measured instead in Edit (13:01Z, read-only, the same binder code on a detached clone of the live InkShot
     template, 600 frames at 60 Hz): steady state (frames 61-600) **mean 22.6 us, median 12.5 us, p95 22.8 us** per
     Step, the entrance's first frame 24.5 ms once (its setup). _stepInkShot (the ~16 writes) is inside that (~10 us
     steady). 12.5-23 us is about 0.1% of a 60 fps frame: guards would save a few us. Same-value property writes are not
     re-applied by the engine. Note: the bar text is still built on the live InkShot template that has no key bar
     (part of #63's "work for a bar the template no longer has"), inside the same few us.
5. **client_ui_hud #36 — LIVE 13:03Z (unblocked 12:5xZ: the user accepted the weapon-inspect builds).** QuitModel owns
   the RequestLeaveMatch budget: its numbers from the Remotes declaration (as before) and ONE copy of the rules
   (`budgetAt` / `trySpend` / `refund`); LobbyLeave's Burst / PerSecond / Margin are QuitModel's and its Press spends
   through `QuitModel.trySpend`; each button keeps its own Tokens. No behaviour change (the spec's both-buttons case passes
   on old and new code alike). QuitModel 435344653 -> 1614245368, LobbyLeave 2138916268 -> 3625644646 (bases unchanged
   since the Modular prep). New spec Audit/Hud/LeaveBudget (3538 B, 2930422498): OLD 2 / 1 ("attempt to call a nil
   value": no shared rules); after **3/0/0**; Menus/QuitMatch **11/0**, Menus/SettingsLobby **32/0**,
   MatchEnd/MatchServerLobbyKey **5/0**, Hud/LobbyLeave **4/0**.
6. **shared#47 client side (FinalLayout's AVATAR TYPE row) — LIVE 13:03Z.** `rigRowAllowed` reads the server's replicated
   yes / no (`Keys.PlayerAttributes.CanPickR15`, published by audit-server's AvatarService since 04:26Z; checked present
   before landing) instead of RigChoice on the client. FinalLayout 2633557442 -> 1595043086. Menus/SettingsFinal
   **31/0** (its row expectation already follows the empty allow-list).

Window 13:00:47-13:05:28Z (lock after testingmap's): the #63 benchmark, then #13's payout half, then #36 + shared#47 (all
checks before any write). Rollback copies 41 -> 45 (dry run 45/0). The specs Audit/Hud/CoinPayout and LeaveBudget are
own new specs (no rollback copy).

### Round 4, added 13:5xZ: "Remove Ranked" (the user) — LIVE 22:53Z (audit-server's switch live 22:38Z)

ROUND4.md: every ranked line in the HUD / menus / results is hidden while `RankedConfig.Enabled = false` (audit-server adds
the switch; nil = today). Found (read on the 14:39Z autosave + this session's after/ copies):
- **Live game: none in this area.** The match HUD, the results / match-end screens (ResultsScreen, RoundEnd,
  MatchEndShow, Top 3) and Settings (SettingsFinal / FinalLayout / FinalRows) have no ranked line; every "ranked" hit
  there is leaderboard ordering (KillBarModel, LeaderboardScreen, Roster, Preview).
- **The old Menus (dormant: settings-only mode, RotationConfig.Enabled = true) do:** the PLAY screen's RANKED column
  (built when `RankedModel.hasPlaylists(RankedController)`), ranked PLAY cards (PlaylistModel lists QueueConfig playlists
  with Ranked = true from the client's own config) and the Room screen's note ("rooms never count for ranked play").
Drafted (round4/edits_r4e.py; payloads round4/w8_rankedspec.lua + w8_rankedland.lua), all on `(RankedConfig :: any).Enabled
== false`: RankedModel.hasPlaylists false (no RANKED column) 1636726417 -> 1641992925; PlaylistModel.list / get skip ranked
playlists 970732858 -> 3061061593; Room's note without the ranked clause 310201497 -> 77730858; Menus/RankedPanel.spec's
column case follows the switch (and its ranked-id helper also finds an unqueueable ranked playlist) 4293137038 ->
4224254616; new spec Audit/Hud/RankedOff (2023 B, 1416485337) pins both values. Plan: spec first (fail-before once the
switch is false), then the four, then Audit/Hud/RankedOff, Menus/RankedPanel, PlaylistQueue, QueueReasons, MenusSmoke.
Watch: a new ranked refusal reason in RankedConfig.Reasons needs a PlaylistModel text (Menus/QueueReasons checks them).
Studio offline since 13:59Z (a firewall intercepts Roblox's TLS; the lead: pause, don't restart Studio).

**Landed 11-13 22:51-22:55Z** (studio 46e3ce5c, lock 22:51:20Z; audit-server: `RankedConfig.Enabled = false` live 22:38Z,
the ranked playlists RankedTurfWar / RankedTeamDeathmatch / DevRanked now Queueable = false). Before the window (no lock,
read-only): the four bases re-checked on the new Studio, both payloads dry-run (every swap unique, predicted sums, compile)
and both spec texts compile-checked; the spec payload's gate reads RankedConfig through FreshRequire (a plain require
can return a cached copy in the plugin context).
- Spec first: Audit/Hud/RankedOff created (2023 B, 1416485337); before the gates **1 passed, 1 FAILED** ("the RANKED
  column: only while ranked is on": expected true to be false; the lists case already passed: audit-server made the
  ranked playlists unqueueable).
- Landed, every check before any write: RankedModel 1636726417 -> 1641992925, PlaylistModel 970732858 -> 3061061593,
  Room 310201497 -> 77730858, Menus/RankedPanel.spec 4293137038 -> 4224254616 (all four at the predicted sums); four new
  rollback copies (50 now).
- Runs after: Audit/Hud/RankedOff 2/0, Menus/RankedPanel 3/0 (audit-server's 22:46Z run after its switch: 1/2, both from
  the spec's ranked-id helper finding no queueable ranked playlist: fixed by the edit's fallback), Menus/PlaylistQueue
  11/0, Menus/QueueReasons 10/0 (no new RankedConfig.Reasons value: no PlaylistModel text needed), Menus/MenusSmoke 13/0.

## Round 5 (2026-11-13 evening; reference/audit_cleanup/ROUND5.md "audit-hud-ui") — DONE (#62 LIVE behind a switch, ON since 23:11Z)

### client_ui_hud#62 [Low] Ink RPG refusal feedback — LIVE behind `GameplayHUDNew.SameGPress` (ON since 23:11Z; false = the old answers; R5-1)

Read first (11-13 22:3xZ): with the Ink RPG on G there is no throwable, so a G press picks the RPG's slot
(SubSpecialController: `IsPhysicalPress("SubWeapon")` -> `WeaponController:SelectSlot(UTILITY_SLOT)`; a HUD tap counts as a
physical press); `Arsenal.Switch` and WeaponService's switch check no cooldown: the RPG's cooldown (GrenadeLockedUntil,
written by WeaponService since 11-03) only stops its shots (`Arsenal.CheckFire` "Cooldown"). So the key hook's InkRPG
exception is RIGHT (that press is never refused), and the audit's literal fix ("drop the exception") would shake + buzz on a
press that still switches weapons. The real mismatches: a tap on the G slot (and a click on the G hint) refuses the RPG
while it cools although the G key switches to it; and a refused grenade click on the G hint only shakes the hint, silently
(Trythis.Refused), where the slot's refusal is a red shake + the error sound + the hint.
Built (round5/edits_r5.py; payloads round5/w9_*.lua; landed 22:53-22:54Z): `GameplayHUDNew.SameGPress = false`;
`GameplayHUDNew:PressG(now)` = the G slot's tap rule (refused while locked, else the Grenade action; with the switch on the
RPG is never refused); the Trythis context gets `PressG` (true = handled) and the G hint's click uses it while the switch is
on, so its refusal is the parent's `Refused("G")`. With the switch off every path is byte-for-byte today's (the slot tap
goes through PressG with the same rule; the hint's PressG returns false). GameplayHUDNew 957657885 -> 2847309414, Trythis
413383518 -> 188653275 (both at the predicted sums; their rollback copies' AfterSum moved). Spec Audit/Hud/GPress: old code
2 FAILED, after 2/0; Hud/GameplayHUDNew 11/0, Hud/FinalHud 6/0, Hud/InspectPill 13/0, Hud/GameplayShowcase 15/0.
For the user: R5-1 (recommend ON). Not checked on a device: the error sound itself (the spec reads the slot's refusal stamp).
**23:11Z: ON** (the lead: the user's standing permission takes the recommended option). Window 23:10:58-23:12:03Z, gated on
both bases: GameplayHUDNew 2847309414 -> 816128839 (`SameGPress = true` + its comment: false = the old answers; its
rollback copy's AfterSum moved), my spec Audit/Hud/GPress 3976515962 -> 3596262909 (pins the ON default; its OFF case
still runs through withSwitch(false)). Runs with it on: GPress 2/0, Hud/GameplayHUDNew 11/0, FinalHud 6/0, InspectPill
13/0, GameplayShowcase 15/0. Rollback dry run 50/0. Undo: `GameplayHUDNew.SameGPress = false`. Still the user's: hearing
the error sound on a device.

### Stay (ROUND5 item 2; reasons unchanged from "Skips re-read" / Round 4)
#10 (no live teardown path; latent refactor), #23 (a rows behaviour change: a design pick), #25 (pad + a design pick),
#26 / #46 (phone look), #27 / #28 (notched phone, top bar), #33 (a client vote cool-down = what a press does: a pick),
#34 (Esc on the live PC client; a remedy is new UI), client_ui_meta #8 (notched phone), #30 (MinimalKit widths / fader: a
look pick). #52 (Enter on RESET): the lead's final loop checks it with keyboard input.

## Round 6 (2026-11-14 night; reference/audit_cleanup/ROUND6.md "audit-hud-ui") — DONE

### Item 0 (FIRST: the user's "Yes, fix it"): a splatted player could not leave mid-round — NOT REPRODUCED on the client
The lead's 14 Nov run: L at +0.6 s refused (IN COMBAT), L at +5.8 s and +20 s did nothing with the respawn loadout open.
Read first: the loadout (EquipController V5, EquipScreen Popup over the death card) binds neither L nor pad Y (its V5 list
drops S / Y), its EquipBackdropDim is an inactive frame at DisplayOrder -10 (under every screen), and it shows only while
SplattedScreen shows, so `_hudAllowed` is true under it; RespawnFlow keeps CanRespawnNow for the whole Dead phase; the
automatic respawn is at +10.5 s (Respawn.Time 5.5 = READY + RespawnNow.AutoGrace 5), so after a 5 s lock a 5 s window.
(CORRECTED 11-14 02:3xZ, audit-server R6-15: 5.5 s is only the default Respawn.Time; modes override it: FFA 3 + 5 = 8 s,
TDM 5 + 5 = 10 s, so the window after the lock is ~2 s in FFA, ~4-5 s in TDM. The lead's "+20 s held dead" was two deaths
read as one; no server hold. My LeaveTiming spec's TDM row still says 5.5 / 10.5: its assertions hold for 10 s too (the queued
leave goes out at +5.2 s); relabel in my next window.)
Three short playtests on studio f5befaa2, both locks (01:17-01:23Z, 01:28-01:34Z, 01:38-01:43Z; round6/playtest/NOTES.md):
- Quick TDM via the Studio trip, loadout open: L arrives unprocessed, every PressDeathLobby gate true, the leave goes
  (leave:send, leave:key, lobby:left). On the trip the CLIENT's ServerRole reads "Match" (the server's: "Lobby"), so
  MatchHud.isMatchServer() is true and no client lock applies (by design); the LOBBY is lit at once.
- The lobby-server lock path (the client's ServerRole set to "Lobby", QuitCombatLock 5), loadout open: L at +1.56 / +2.58 /
  +4.93 s = IN COMBAT, nothing sent; L at +5.83 s = leave:send, LEAVING, cover, Left, leave:swap, lobby.
- Pad Y at +1.07 s with the loadout open: sunk by MatchHud's 3075 binding (processed true), leave sent.
No code change. Pinned: spec Audit/Hud/LeaveTiming (lock end with the loadout open; L / Y through PressDeathLobby and the
card's click; one press = one request), 2/0; Hud/DeathLeave 9/0. The lead's "still splatted at +20 s" is past the automatic
respawn: likely server side; asked for that run's key line and History (R6-12).
**Follow-up (the lead 02:0xZ: their run was the trip's SECOND match, respawned only at ~+24 s; "a cheap guard for a silently
dropped press"):** found in code: once a respawn is under way the card marks LOBBY gone for the rest of that death
(SplattedScreenV2 `_lobbyGoneAt`: a SPAWN press, or RespawnFlow's cover). When that respawn does not come (the timer's
cover gives up after RespawnFlow.TimerWait 3 s while the server holds the player; a refused RESPAWN NOW) RespawnFlow goes
back to Dead, but `_lobbyGoneAt` stays: LOBBY gone, TryLeave ignores L / Y / clicks without a sound until the real respawn:
the lead's "+20 s, L does nothing". STAGED (round6/edits_r6c.py, after_c/): `SplattedScreenV2.LobbyBack` (default true: the
user's "fix it"; false = before): LOBBY comes back (pops in) once no respawn is under way and no leave is out.
SplattedScreenV2 1204899497 -> 464156305; LeaveTiming.spec 1433845710 -> 618052872 (+ the held-dead case, both switch
values). The server side (held past RespawnAt) passed to audit-server, who found NO hold (R6-15): the lead's +20 s read
caught a second death; the trip's 2nd match was FFA (respawn 3 + 5 = 8 s).
**The real cause and the fix (the lead 02:1xZ; LIVE 02:15Z; R6-16).** The leave window is tiny: FFA lock 5 s, respawn cover
~+7 s (TDM ~4-5 s). An early press got IN COMBAT and was gone, a press under the cover was silent. Built in my files (no Equip
change): `SplattedScreenV2.LeaveQueue` (default true; false = before): a LOBBY / L / Y press inside the lock QUEUES the leave
(LOBBY keeps its look; its key line counts "LEAVING IN n" in the IN COMBAT slot; no new UI), which goes out by itself 0.2 s
after the lock (one request through LobbyLeave, so the rate budget holds); a server "InCombat" (the trip: no client lock)
queues ONE retry for `DeathInfo.LeaveLockAt` (MatchHud: diedAt + QuitCombatLock) + 0.2; a 2nd press cancels (UiBack), SPAWN
respawns and cancels; a press while a respawn is under way plays UiError (no more silence); the card's `HoldsRespawn` goes to
RespawnFlow as `HoldTimer` (MatchHud), so the timer cover waits while a leave is queued or out. `LobbyBack` (default true)
kept. Landed gated in one window (02:14-02:22Z): SplattedScreenV2 1204899497 -> 3954081616, MatchHud 1988730972 -> 28609225,
RespawnFlow 2131018033 -> 1207854493 (new rollback copy); LeaveTiming v2 failed 6/7 on the old code, 7/0 after. Three older
cases pinned the pre-queue IN COMBAT, so they now run with the switch off inside a pcall that restores it (02:23-02:27Z):
Hud/DeathLeave.spec 2360517928 -> 4151978499 (9/0), Hud/SplattedScreenV2.spec 3773995351 -> 3915526575 (31/0). Also green:
Hud/DeathFlow 25/0, Audit/Hud/SplattedParts 8/0, Audit/Hud/SplatPayout 6/0, Hud/InspectPill 13/0. Rollback 54 (dry run 54/0).
**Acceptance playtest (02:27-02:34Z, both locks; round6/playtest/NOTES.md):** Quick FFA via the trip (TestingMap), the client
lock emulated as a lobby server has it (ServerRole "Lobby", QuitCombatLock 5), a weapon splat at server ...465.93: L at
+3.9 s (LOBBY Locked) queued; the leave went out at the lock's end + 0.2 s (...471.1; LEAVING, the leave cover), Left, the
lobby; the FFA respawn due at ...473.93 never pre-empted it.

### client_ui_hud#33 [Low] vote changes with no client cool-down — LIVE behind `MapVotingScreenV2.VoteCooldown` (ON since 01:59Z; R6-13)
A client copy of the server's RequestMapVote budget (Remotes RateLimit: burst 5, 2 / s; QuitModel.trySpend's rule, 0.25 s
of refill kept in hand: 4 changes at one instant, then about one per 0.5 s). With the switch on, a change press with no
request left does nothing (nothing sent, no Confirm, no Error, the cards stay); own-card hops and the locked UiError are
as before. MapVotingScreenV2 4244628179 -> 3356102630 (new rollback copy). Spec Audit/Hud/VoteCooldown (old code 2 failed;
2/0); Hud/MapVotingScreenV2 21/0.
**01:59Z: ON** (the lead: the user's standing permission takes the recommended option; window 01:58-02:00:07Z, gated):
MapVotingScreenV2 3356102630 -> 412913608 (`VoteCooldown = true`; false = the old answers), my spec 11433934 -> 3896968348
(pins the ON default; its OFF case still runs with the switch forced off). With it on: VoteCooldown 2/0, Hud/MapVotingScreenV2
21/0; rollback dry run 51/0. Undo: `MapVotingScreenV2.VoteCooldown = false`.

### client_ui_hud#23 [Medium] a device switch rebuilds every Settings row — LIVE behind `SettingsFinal.SettleDevice` (off; R6-14)
With the switch on, DeviceChanged lays the rows out only after the device has stayed changed for `SettingsFinal.DeviceSettle`
(0.5 s; the last change wins, nothing after Destroy); `_relayout` rebuilds only when the layout key changes, so a flicker
that ends on the same device rebuilds nothing and a real switch rebuilds once. SettingsFinal 558203659 -> 2682798292 (its
copy's AfterSum moved). Spec Audit/Hud/DeviceSettle (old code 3 failed; 3/0); Menus/SettingsFinal 31/0, Menus/SettingsInMatch 8/0.

### Stay (ROUND6: nothing else for this session). Rollback: 51 copies (+ MapVotingScreenV2), dry run 51/0.

## Round 7 (2026-11-14 night; reference/audit_cleanup/ROUND7.md "audit-hud-ui": phone / touch layout) — DONE (03:58Z)
The lead's go 03:0xZ (its final pass now runs once, at the very end). Every layout change behind a switch whose DEFAULT IS
OFF (the look is the user's design); nothing a player sees changed. Records: round7/ (probe_w15.txt: the measurements;
edits_r7a.py / edits_r7b.py: the swaps; gen_w18.py: the gated payload; the specs; the pictures below).

**Measured (read-only window 1, 03:19-03:24Z; check playtest window 2, both locks 03:38:56-03:41Z):** every StarterGui.UI
screen is IgnoreGuiInset; all DeviceSafeInsets except InkSplatterScreen, SplattedScreen and PassScreen (None). Studio's
device emulator cannot be driven from a script (StudioDeviceEmulatorService is nil here), so phones are checked from the
templates' numbers (specs) and the pictures are drawn from those numbers (Studio's capture tool returns images only to the
chat; audit-lobby-ui found the same). Roblox's top bar in Play on PC: GuiService.TopbarInset (208, 0)-(1464, 58), nothing at
the right of the band (its HealthBar and the fullscreen title bar sit off screen).

### client_ui_hud#26 [Medium] phone footer buttons under the tap size — LIVE behind `SettingsFinal.PhoneTap` (OFF; R7-1)
Today on a phone: LOBBY / RESET / SAVE 109 x 34 pt, 6.2 pt apart; BACK 128 x 40 pt. ON: all four at least `PhoneTapPt` 44 pt
tall (each art's width grows with its height: 140 x 44 pt; BACK 140 x 44), `PhoneGapPt` 8 pt apart; on a very small phone
RESET and SAVE narrow so both fit (with LOBBY the three share the row as before); the list's clip ends above the taller footer
(today's 10.5 px gap). A tablet and PC / console are unchanged. Known: on a 568 x 320 phone (iPhone SE 1st gen) BACK already
touches the last rail tab today (5.6 px); ON makes it 10.9 px.
### client_ui_hud#46 [Low] a second 44 pt margin on phones — LIVE behind `SettingsFinal.PhoneEdge` (OFF; R7-2)
The Settings ScreenGui is DeviceSafeInsets (checked), and the phone layout adds 44 pt (57 canvas px) on each side on top.
ON: a fixed `PhoneEdgePt` 12 pt margin; the rail and BACK move 32 pt out, the panel and its rows get 64 pt wider (iPhone 15).
Both: SettingsFinal 2682798292 -> 209820269 (copy's AfterSum moved); a switch that is on gets its own layout key (rows
rebuilt once); off = today's key and boxes. Spec Audit/Hud/PhoneLayout 6/0 (the maths for 5 phones, a tablet, the board,
and the live path on a template copy).

### client_ui_hud#27 [Medium] death screen buttons in a None gui — checked, no change (R7-3)
The card sits in a centred 16:9 board (UIAspectRatioConstraint FitWithinMaxSize); its buttons end 67.8 / 1080 of the board's
height above its bottom edge: 24.7 pt on an iPhone 15, 23.6 pt on an iPhone X (the home bar takes 21 pt), and the notch strips
fall outside the board. Spec Audit/Hud/SafeScreens pins it for 8 phone / tablet profiles (a template change that moves the
card lower or wider fails it).
### client_ui_meta#8, the kit part: the splat screen — checked, no change (R7-4)
InkSplatterScreen (SplatWipe, GooWipe, InkSplatter's layer) is a cover: None + IgnoreGuiInset is right (a safe-area cover
would leave the notch strips and the home bar showing), and nothing in it can be pressed. SafeScreens pins that too (4/0).

### client_ui_hud#28 [Medium] the HUD top row vs Roblox's top bar — LIVE behind `GameplayHUDNew.TopBarClear` (OFF; R7-5)
Roblox's buttons take only the band's top-left (208 x 58 px; on a phone from the left safe edge). The clock, the Points and
the status row sit in the band's free middle / right: clear. A FULL top-10 roster's box (x 160-574, y 38-103 on an iPhone 15)
reaches the buttons' corner; a 6-entry roster (3 v 3) is centred and clear. ON: when the HUD binds, each `TopRow` part whose
box reaches Roblox's buttons starts `TopBarGap` 4 px under the band (on an iPhone 15 the roster moves 25 pt down; nothing
else moves; on PC nothing moves); pure helpers `layoutBox`, `topBarPush`, `clearTopBar`. ServerStatus keeps its home's
offsets in its phone placement (today's template has none: no change), so a pushed status row would stay pushed.
GameplayHUDNew 816128839 -> 2611754077 (copy's AfterSum moved), ServerStatus 991531194 -> 3578945920 (new rollback copy).
Spec Audit/Hud/TopBar 5/0.

**Landing (window 3, 03:51:54-03:58:52Z, gated):** the MCP call timed out but everything landed at the predicted checksums
(read back); rollback 55 copies. Runs: PhoneLayout 6/0, SafeScreens 4/0, TopBar 5/0, DeviceSettle 3/0, Menus/SettingsFinal
31/0, Menus/SettingsLobby 32/0, Menus/SettingsInMatch 8/0, Hud/GameplayHUDNew 11/0, Hud/GameplayShowcase 15/0, Hud/FinalHud
6/0, CrossPlatform/TouchLayout 25/0 (146 passed, 0 failed).
**Pictures for the user (round7/, drawn from the code's numbers on an iPhone 15 in landscape, OFF vs ON):**
r7_settings_PhoneTap.png, r7_settings_PhoneEdge.png, r7_settings_both.png, r7_hud_TopBarClear.png; the checks:
r7_death_card_check.png, r7_splat_screen_check.png. **Owed (the user):** a look on a real phone (or Studio's device
emulator, Test > Device) with each switch on; the phone's real top bar (the unibar's width can differ from PC's).

## Round 8 (2026-11-14 night; reference/audit_cleanup/ROUND8.md section F) — DONE (04:34Z)
### client_ui_hud#10 [Medium] HUD / Settings teardown — LIVE (teardown paths only: nothing changes while a screen is bound; R8-11)
**Leak probe first (round8/w16_leak.lua, read-only, 03:23Z; round8/leak_w16.txt):** each binder bound twice on ONE
script-free template copy (bind, step, Destroy, bind again, step). Before: GameplayScreen left 24 parts (a rebind 22 more),
CombatTextScreen had no Destroy (40 left, a rebind 32 more), ResultsScreen left 725 + its LOBBY UiFx handle (a rebind 626
more), StageMapScreen had no Destroy (7 left), JudgingMeterScreen left 11 scales and kept both markers lifted out of their
fills (with every part faded out by its Reset, a rebind took the faded values as authored: it drew nothing), the death
screen (V2) left 112 + 2 handles (a rebind 98 more), SettingsFinal left 37, kept the row prototypes out of the List and the
SettingsBound attribute (a rebind threw "already bound" and fell back to the classic settings); MatchHud:Destroy reached
neither CombatText nor the StageMap nor the MatchEndShow (none had a Destroy) and its bind pass kept waiting after Destroy.
**Built (three gated windows, 04:00-04:34Z):**
- `Client.UI.UiRestore` (new, UI kit): capture a template at bind (parents, names, look and layout), mark what the bind made,
  restore at Destroy (parents first, then the marked parts go, then the values). 3068645382, then 3065394834 (window C: the
  parent-first order: Settings lifts its template's SelectedSplat into a runtime SplatClip).
- MatchHud 28609225 -> 2728395085: `_bindThread` (task.cancel at Destroy); Destroy also reaches CombatText, the StageMap and
  the MatchEndShow.
- MatchEndShow 1888169900 -> 1411969839: `Destroy` (Leave's stage teardown + a flag; twice is fine).
- StageMapScreen 306643393 -> 10018151: `Destroy`; the close well's 5 handlers kept and ended; the rim, drips, Pose / fit
  scales, bar segments and prototypes go.
- CombatTextScreen 1382609662 -> 1293118163: `Destroy`; RUNTIME marks (CombatTextRuntime) on numbers, shards, pool rows, PopHit,
  FeedWipes; `ownScale` marks scales it adds; the feed's droplet layer and spray go.
- ResultsScreen 1146465780 -> 2000824335 -> 2085331563: marks on its row / header / badge copies and scales (and the UiFxScale
  UiFx adds to LOBBY at bind); Destroy ends the LOBBY handle, puts every fade group at its authored transparency and the
  authored rows at their homes (place, size, visibility, highlight).
- JudgingMeterScreen 2315566671 -> 1549430475 (new rollback copy): the fills' and markers' authored places recorded at bind;
  Destroy puts the fade groups back (authored transparency), the markers back into their fills' halves, the moved parts home,
  and removes its JudgeMeter scales.
- SettingsFinal 209820269 -> 687002191: UiRestore around the bind (SettingsRuntime marks); Destroy restores the template (the
  prototypes back in the List) and clears SettingsBound.
- SplattedScreenV2 3954081616 -> 2880858769: UiRestore around the view's build (SplattedScreenParts' drips, falls, flood panels
  marked DeathRuntime); Destroy also ends SPAWN's / LOBBY's UiFx handles and the jelly's shine.
- GameplayScreen 90158967 -> 632580712: GameplayRuntime marks (Goal / Toast / Ammo copies, the InkFx it made, the tank's
  bubbles, the reticle flash, its scales); Destroy removes only its own (the gui is shared with GameplayHUDNew).
- Tests.Hud.FinalHud.spec 2473840241 -> 2759651855 (new rollback copy): its "nothing it built is left behind" count (every
  *Runtime attribute) now runs after BOTH HUD binders its rig bound are destroyed (GameplayScreen's parts are marked now).
**Spec Audit/Hud/Teardown (new, 3511224610):** the probe as assertions: for each binder, Destroy leaves the copy as it was
(nothing left, nothing gone, no live UiFx handle, no attribute) and a rebind builds the same (Results, the judging meter and
Settings also inspect the same); MatchHud's Destroy reaches the three and its bind pass stops; the three new Destroys exist.
Window B: 7/2 (Results' UiFxScale; Settings' SelectedSplat lost with the clip) -> window C: 9/0.
**Runs:** window A: Hud/HudScreens 37/0, ResultsBoard 6/0, ResultsColumns 2/0, ResultsTimeline 17/0, RoundEnd 7/0,
MatchEnd/JudgingMeterScreen 14/0, MatchEndShow 32/0, MatchEndShowcase 17/0, RoundEndShow 9/0, Hud/HudRedesignCallouts 8/0,
Audit/Hud/HudLifecycle 4/0, LeaveTiming 7/0, Hud/DeathLeave 9/0. Window B (all green but the two above + FinalHud's count):
Menus/SettingsFinal 31/0, SettingsLobby 32/0, SettingsInMatch 8/0, DeviceSettle 3/0, PhoneLayout 6/0, Hud/SplattedScreenV2
31/0, Hud/SplattedScreen 33/0, DeathFlow 25/0, DeathLeave 9/0, SplattedParts 8/0, LeaveTiming 7/0, HudScreens 37/0,
CrosshairNew 16/0, HudPolish 12/0, CrossPlatform/TouchLayout 25/0, SafeScreens 4/0. Window C: Teardown 9/0, FinalHud 6/0,
HudScreens 37/0, ResultsBoard 6/0, ResultsTimeline 17/0, RoundEnd 7/0, SettingsLobby 32/0, SplattedScreenV2 31/0;
Menus/SettingsFinal 30/1 under load (its RESET case waits a real 0.6 s for rows that reset 40 ms apart; the run took 30 s
instead of 7-11), then 31/0 on its own (with SettingsInMatch 8/0, DeviceSettle 3/0). Rollback 58 copies.
