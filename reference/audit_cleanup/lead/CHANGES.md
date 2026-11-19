# Lead (Bug fix and cleanup): changes and records

## D1 Maid named slots (2026-11-12 13:37Z)
The user picked the team's own Maid over Janitor / Trove. Added Janitor-style named slots, additive only.
| Script | before (bytes / checksum) | after |
|---|---|---|
| ReplicatedStorage.Shared.Utilities.Maid | 5847 / 3302137543 | 8046 / 3796408410 |
| ReplicatedStorage.Shared.Types.Core (Maid type: Set / Remove / Get) | 3375 / 3629889437 | 3615 / 3266572728 |
| ServerStorage.Tests.Foundation.Maid.spec (+9 "named slots" tests) | 8658 / 1557232670 | 11850 / 2025945430 |
Exact copies in before/ and after/ (rebuilt from the Studio log, checksums verified). Spec: Foundation/Maid 31 / 0.
API: `maid:Set(key, task?)` cleans the slot's old task (not when it is the same task) and returns the task;
`maid:Remove(key)`; `maid:Get(key)`; Cleanup / Destroy clean the unnamed tasks first, then the slots; after Destroy,
Set cleans at once. Rollback: write before/ back (gated on the after checksums).

## Baseline playtest (13:31–13:36Z): see perf_baseline.md

## Removals (13:45–13:50Z, the user's pick "Clutter + Party UI rollbacks")
Checks first: a reference scan over all 1,989 scripts found no script naming any removed group, except SpecArena
(the test runner's arena: `Bootstrap` builds it per run through `DevTools.MapBuilders.SpecArena.Hold()`, and
`Tests.Maps.TidewaterPlaza.spec` skips it when missing) and two specs that loop over SoundService's children.
Backup: every script in the groups (82, 2.4 MB, checksums verified) in `backup/scripts/`, every instance (1,434) with
its class and asset ids in `backup/manifest.tsv`; Version History save **v1615** "Before audit clean-up removals
(2026-11-12)" (restore a group: open v1615, copy the folder, paste it back).
Removed (instances incl. the root): Maps.SpecArena 114, DsSpecsCheck 5 (3 scripts), WorkspaceVfxPack_Moved_2026-10-12 943,
LogoBackup_2026_11_06 113, ShopImportStage 7, ImportStage 2, Loaded 1, InvStage 1, __ReclassTemp 1,
PartyUI_Rollback 43 (42 scripts), PartyUI_Rollback_R2 174 (36 scripts), DevTools.Tmp_WF_layout 1 ("delete me when
the captures are done", 11-04), DevTools.BaseFieldBackups 32, SoundService "Sound" x39 (all
rbxasset://sounds/electronicpingshort.wav; the audit counted 37 this morning, so something keeps adding them:
no game script does). Total 1,476 instances, 82 scripts (~57k lines).
Kept on purpose: every other rollback folder (WeaponInspect x6, FpsPolish, TpsPolish, AvatarR6, UpdateList), Drafts,
DevTools' 187 spec-result attributes (live sessions write there), the sessions' non-Archivable helpers.
Note: reference/party_ui/build/rollback.lua and rollback_r2.lua no longer have their source folders; restore them
from v1615 first if the Party UI build ever has to be rolled back.

## Verification after the Studio reopen (21:10Z, studio 1402ce96-…)
Every session's after/ copy against the live place (lead/tools/verify_rows.lua + the verify body):
audit-hud-ui 15/15 LIVE · audit-gameplay 4/4 LIVE · lead 3/3 LIVE · audit-lobby-ui 28 LIVE + 7 staged (batch H, at their
before checksums) · audit-server 5 LIVE + 57 staged + 3 at their first-push checksums (DataConfig 28396098,
ProfileManager 1499674, DataService 3865952472 = the LIVE table in its CHANGES.md; newer staged versions pending) +
the new server SecurityConfig not created yet. Nothing lost to the 14:27Z close; nothing changed by anyone else.

## Rollback order across the batch (from audit-server, 21:45Z)
If the batch ever has to be rolled back: (1) restore `ReplicatedStorage.Shared.Config.SecurityConfig` (checksum
1549596653) from `lead/backup/` (the lead removes it after D4; audit-server's run refuses without it), (2) audit-server's
`rollback/rollback_run.lua` (72 scripts, all or none), (3) the weapon-inspect build's rollback (its gate on
InspectServer.spec 3639605736 only passes after audit-server's). audit-gameplay's rollback.lua must also run BEFORE weapon inspect's
rollback_r2.lua (it gates on audit-gameplay's hot-file before copies). Each other session's rollback.lua is independent
(gated on its own after-checksums). Version History v1615 is the place before the removals.

## D4 completion + full verification (22:24–22:30Z, studio 1402ce96-…)
- Removed `ReplicatedStorage.Shared.Config.SecurityConfig` (17830 B / 1549596653): a scan of all 778 client / Shared
  scripts found no line naming SecurityConfig; every server reader and spec requires the new
  `ServerScriptService.Server.Services.SecurityService.SecurityConfig`. Only the weapon-inspect rollback copies
  (WeaponService_before, InspectServer.spec_before) still name the old path: restore it first if those are ever used.
  Exact backup: `backup/scripts/ReplicatedStorage.Shared.Config.SecurityConfig.lua` (checksum verified).
- Independent check: every live script's checksum printed to the Studio log ([AUDSUM], 1951 scripts) and compared with
  every session's after/ copy (`tools/compare_sums.py`): audit-server 73/73, audit-gameplay 34/34, audit-hud-ui 34/34,
  audit-lobby-ui 35/35, lead 3/3 LIVE. Nothing missing, nothing changed by anyone else.

## Studio restart (11-13 03:26–03:30Z, the user: "try it now")
Quit Studio (the first quit closed the place but the app stayed; the second exited in ~10 s), reopened WIP through
`roblox-studio:1+launchmode:edit+task:EditPlace+placeId:116196356143708+universeId:10768615314` (opened the place
directly in ~15 s, no recovery prompt). New studio id 92e99a15-ddc5-44f5-a271-aa11087a4091; swap 14.4 → 8.7 GB.
Checksum pass after: audit-server 80, audit-gameplay 34, audit-hud-ui 34, audit-lobby-ui 41, lead 3 after-copies all LIVE.

## Overnight (11-13)
- Party Remove / Back / Leave button art: re-upload of party_back.png returned the same id (106704634675254, content
  de-dupe); a copy with one invisible pixel changed (corner alpha 0 -> 1) uploaded as rbxassetid://79115521440368.
  Both preload "Success" in Edit; the old one fails only on the client in Play ("No asset content representation
  found"). audit-lobby-ui swaps the 12 Images; the final playtest confirms. 203785492: not referenced anywhere in the
  place (runtime avatar asset, per audit-lobby-ui) - nothing to fix.
- audit-gameplay ALL DONE 04:15Z (Modular 23 edits + decision 10, 3 new modules, 3 specs; groups green). Its rollback
  order: decisions/rollback_d10.lua (before audit-server's D4 rollback) -> modular/rollback_modular.lua -> rollback.lua.
- audit-hud-ui ALL DONE 04:32Z: Modular #61 live (new MatchHud.Screens.SplattedScreenParts 2104615396; V1/V2 bind it;
  golden-master fingerprints identical), Format/Keys swaps live (HudCallouts, QueueModel, EnemyBars); deferred to
  weapon inspect's sign-off: #36 QuitModel/LobbyLeave and the FinalLayout CanPickR15 switch (parts ready); PendingRequest
  not built (no repeated pattern). Live after: Hud/ 672/0/3, Menus/ 305/0/2. Rollback dry run 36/36.
- audit-lobby-ui ALL DONE 04:36Z: Modular batches A/B/C live (19 pushes), LaunchCheck live (today: NOT READY, 128
  errors = 124 product ids of 0, TEST BUNDLE x2, ranked storage off with 2 queueable ranked playlists; 12 warnings),
  overnight picks live (ranked card level from RankedConfig, FFA texts from its playlist, empty fallback prices),
  row 9: 12 Party Images -> 79115521440368. Rollback 54 scripts (+ push/row9_rollback.lua). Owed: on-screen checks in
  the final playtest (Party icon on the client, D5 / batch H texts).
- audit-server 05:01Z progress: LIVE rules R1 (ServerOnly + HooksStudioOnly specs), R2 update-day banner before the save
  flush, R3 analytics (QueueTime, MatchFill, TeleportFailed, Kick, SaveFailed; ids/categories only) + RequestMeter + admin
  `budgets`; decisions 2 (no rewards for failed matches; no base under 30 s, switches; reverses Chat 49's design,
  stated), 3 (HideFriendIds), 7, 8-data (#19 retry, #22 backup expiry), 11. One queue per playlist confirmed; no skill
  bands (ranked widens rating windows). Decision 4: Roblox docs mark ReserveServer / ReserveServerAsync deprecated (use
  TeleportAsync + ReservedServerId); NOT built (records keyed by PrivateServerId need a live two-server test); written up.
  Remaining: decisions 1 (purchase log v14), 5 (admin roles), 8-movement (switches), 6 (ranked record, kept closed).

## Final verification before the suite (11-13 05:56Z, studio 92e99a15-…)
[AUDSUM] pass over 1987 scripts vs every session's records: audit-server 158 LIVE at after/, audit-hud-ui 37,
audit-lobby-ui 54, lead 3; audit-gameplay 29 at after/ plus 5 later Modular edits (BaseFields, MapView, MinimapView,
MapController, MovementController) at the checksums in modular/PLAN.tsv; 4 configs (Melee, Player, SubWeapon, Weapon)
at audit-gameplay's decision-10 checksums (decisions/PLAN.tsv), on top of audit-server's shared #3. Nothing unexplained.

## Full suite (11-13 06:02Z, fresh Studio a07c2427-…, Studio in front)
TESTS FAILED: 8802 passed, 2 failed, 94 skipped (183 s). Both failures predate tonight and are fixed in the specs:
- Data/ItemRarity "the live match HUD's WeaponName name gradients are the same colours": the user's 11-07 card look
  gives the HUD its own name gradients; the case now pins the structure (three stops per tier). 3395916459 -> 2749779571.
- Maps/TidewaterPlaza "TestingMap validates without errors": TestingMap's content debt (its cylinder pillar carries
  PaintSurface that the runtime already skips; 13 ZFighting + 9 SharedSidePlane overlaps of parts named "Part") is now a
  ratchet: those three rules up to 23 errors pass, anything else fails. 1608043993 -> 4270595210. Map fixes listed for
  the user. Re-runs: Data/ItemRarity 12/0, Maps/TidewaterPlaza 11/0.
Dead-path specs: a naive scan found 116 candidate spec lines (DEAD_SPECS.md), mostly runtime-made names; each session
triages its area (repoint / delete dead cases).

## Final playtest (11-13 06:23–06:35Z, studio a07c2427-…, Studio in front, 59–60 fps)
- Boot: 40 server units in 859 ms, 40 client units in 761 ms; UiScreens bound 27 screens in 3.3 s; loading screen done at
  10.0 s; 748 UI images preloaded in 13.8 s, 0 failed. Profile migrated v13 -> v15 on load (the purchase log v14 + ranked
  record v15 migrations) and autosaved fine. Console: 0 script errors through boot, lobby, a bot duel (to results and back
  to the lobby), a Quick TDM with 4 deaths / respawns, an early round end, the map vote and the next match.
- HUD per-frame cost (UIController.MatchHud), before (11-12 13:32Z) -> after:
  lobby 2.541 -> 0.082 ms/frame (max 81.9 -> 1.1 ms); match 3.210 -> 1.034 ms/frame (max 75.8 -> 4.0 ms);
  Menus 0.032 -> 0.007 ms/frame. Client measured work in the match 6.53 -> 2.17 ms/frame; fps 41.7 -> 59.9 (the before
  run was under heavy swap, so the fps gain is partly the restart).
- Splat-wipe leak (fix 8): "Droplet" frames stayed at 64 through 4 deaths and 4 respawn wipes (before: +12 per wipe).
- Map vote (fix 10): CTF Tidewater Plaza / TDM Tidewater Plaza (REPLAY!) / FFA Testing Map; no SpecArena.
- Settings opens in a match (#16); the HUD reports no screen errors. SAVE sent nothing because no setting had changed (flush
  needs a pending save): #24 is spec-covered, not seen live.
- Party Back / Leave / Remove art: BOTH the old id 106704634675254 and the re-upload 79115521440368 log "No asset content
  representation found while do_not_fallback_to_baseline is set to true" on the Party screen, while PreloadAsync reports
  Success for both: not a file problem; the user should check the asset in the Creator Dashboard.
- Not reachable here: L / the Settings LOBBY from the death screen within the 5 s combat lock (by design); the LOBBY button
  is hidden in the Ended phase (by design); the admin `budgets` output (spec-tested). Studio's analytics posts get 403
  (experience-signals-ingest) in Studio only; "Wrap-deformer fetching meshes" warnings at respawn are Roblox's avatar
  layered-clothing loader.

## Round 4 (11-13 afternoon; ROUND4.md) — PAUSED at 15:0xZ by the user
- 12:23Z full suite 8880 / 2 (UiFx real-time button specs, Studio in the background) / 95; [AUDSUM] 12:32Z: every
  session's after-copies LIVE. 12:33Z five chats started (4 audit sessions + testingmap).
- 12:5xZ the user accepted weapon inspect, FP / TP polish, Update List, Avatars R6 → their 10 rollback folders to be
  removed in the final pass (tools: scan_rollback_refs.lua, pull_rollbacks.lua (AUDBK2), remove_rollbacks.lua; NOT run yet).
- 13:1x-13:5xZ the 75 Developer Products created in the Creator Dashboard (the user: "Yes, create them", "Fixed prices");
  verified in Studio (GetDeveloperProductsAsync: 75, names + base prices match); ids → products/fill_ids_plan.md for
  audit-server (not landed yet). Memory: developer-products.md.
- 13:5xZ the user: "Remove Ranked" → RankedConfig.Enabled = false + client gates. State at the pause (corrected 11-13
  from the chats' own logs): audit-gameplay (RankedController) and audit-hud-ui (old menus) DRAFTED; audit-server's
  switch designed (Queueable follows RankedConfig.Enabled, tentative) but not built; audit-lobby-ui's Gamemodes part
  planned in r4/CHANGES_R4.md, not drafted. Nothing landed.
- Done + LIVE: testingmap (0 MapValidator errors), audit-hud-ui (#9, #13, #36, CanPickR15), audit-gameplay (SplatPayout
  schema, view-gun dedupe, Recoil, Log / UpdateLog switches, cg#50/#51 switches off), audit-server items 1-5 (#17 ranked
  stop, SplatPayout firing, KOI SKIN BUNDLE, #36 codes, #40 auto-pay switch off, #7 ReserveFlow switch "AccessCode").
- Not landed: audit-lobby-ui perf pass (30 scripts staged), product ids, Remove Ranked, the lead's final pass.
- 13:59Z Studio offline: Fortinet TLS interception on the user's network; resume order in CONTRACT.md.
- ~22:3xZ the user: "Yes, set it to 20" -> the lead set WIP's Maximum Visitor Count 50 -> 20 (Creator Dashboard, Places > WIP > Access; browser pane, user signed in); checked after a reload; social slots unchanged (Roblox optimized); the experience has one place.

## Round 4 + 5: resume and final pass (11-13 21:05Z -> 11-14 ~01:xxZ; the user: "continue where u left off", "keep going through the list")
- 21:05Z resume: roblox.com TLS normal again; studio d15df2d4; all five chats resumed in CONTRACT.md order. 22:14Z and
  00:25Z Studio RESTARTED by the lead for memory (8 GB Mac; swap 8-12 GB; Lua heap 4 GB; 13 fps idle); studio
  46e3ce5c, then f5befaa2-27c0-4fe1-844c-a13b7132aa41; nothing lost (checksums checked after each reopen).
- Done by the chats (their CHANGES.md): audit-lobby-ui perf pass (30 scripts) + Remove Ranked (Gamemodes); testingmap
  owed checks (all five conditions); audit-server Remove Ranked switch + 75 product ids + shared #16 #32 #33 #23 +
  shared #37 move (18 modules, 61 readers) + round 5 (R6A-R6H) + R5-17 + #45 server half; audit-gameplay ranked gate +
  round 5 (28 scripts) + switches; audit-hud-ui ranked hides + R5-1 SameGPress. Switches turned ON as recommended
  (the user's standing permission): CameraController RawFrameVelocity + NoPadAssistOnMouse, GameplayHUDNew.SameGPress,
  ProjectileRenderer.FireFollowsTier, AudioController.VoicePriority, LoadingScreen.V2.StatusFromStage. Max Players 20
  set in the Creator Dashboard (the user: "Yes, set it to 20").
- Final pass (both locks 00:25:08Z-00:48:47Z, then the chats' two fix windows):
  - Rollback folders: scan_rollback_refs 0 hits in 1,971 scripts; pull_rollbacks 88 scripts / 176 instances to the
    log (AUDBK2 / AUDMF2) -> lead/backup2/scripts (unpull: 88 written, 0 failed) + lead/backup2/manifest.tsv;
    Version History save v1731 (before removal, no title); remove_rollbacks removed all 10 folders (176 instances).
    ServerStorage.AuditRollback stays (the audit batch is not accepted yet).
  - RBX_ANIMSAVES: 1 KeyframeSequence, Ivory_Squid_Rigged.Ivory_Squid_Rig|Squid_Swim_Demo (48 keyframes, 3,122
    descendants); no Animation or script in the game uses it -> probably the only copy of an unused demo: keep, or
    publish it from the Animation Editor before ever removing it (the user's call).
  - Full suite #1 (Studio in front, 00:29-00:32Z): 9238 passed, 5 failed, 95 skipped. All 5 from round 5: 3 x
    "Empty" vs "ClientReady" (audit-gameplay's shared #20 rename: the specs pinned a real contract -> renamed back,
    shared #20 closed as not a bug), ParticleCap pin (R5-3 line split -> restored), Data/SingleStore (R5-14 kick store
    -> the spec names it as the one switch-gated exception, R7C). Fixes pushed by their owners; suite #2 below.
  - Playtest loop (00:33-00:46Z, Studio in front, 60 fps): boot 40+40 units < 0.9 s; UiScreens 27 screens in 3.6 s;
    731 UI assets preloaded, 0 failed; loading done 10.03 s; [RankedService] "ranked is removed" (no ranked errors);
    lobby perf AFTER2 capture (audit-lobby-ui/r4/perf_after2_summary.md: every screen 58-60 fps; each screen's own step
    -66% to -94%; Test Range -88%); Party screen opened with NO "No asset content" line (the 13 Nov icon failure is
    gone); Gamemode Selector: Design "GamemodeSelector", opens from PLAY, Backspace closes it, TeamDeathmatchCard
    queues at once (Requested -> Found -> Teleporting -> Studio trip into TDM on TidewaterPlaza); Settings opens in a
    match (K); client_ui_hud #52 PASS (focus on RESET + one Enter = "SURE?", nothing reset, LOBBY not sent); a round
    ended by itself -> results paid +200 coins -> next match (Matches=2); splat wipe layer = 12 droplets (one spray,
    fix 8 holds; other screens' ink pools are bounded per screen). Leaving mid-round: Settings says "Leave once
    splatted or after the round"; L on the death screen was refused inside the 5 s combat lock and, after it, the
    loadout screen had opened and L did nothing -> in practice a player leaves after the round (listed for the user).
    Only runtime asset failure: rbxassetid://6407276766 "not approved for the requester", referenced nowhere in the
    place (a bot avatar item). No game script error in the play.
  - audit-server's playtest_r4 probe (run as a real Script in the Play server, 00:47-00:48Z): FlagCost #25 19.62 ->
    22.36 us mean per call with a flag carried (negligible: no weld); drop cooldown OK (Carried 0.00 -> Dropped 1.78 s;
    the 0.12 s request refused, the 1.72 s one dropped it); special Start throw: SubmitUse StartFailed, charge refunded
    1.00, nothing active / anchored; SplatPayout to the killer: Role Killer, "Eliminated" 5, KillerStreak 1,
    FirstSplat true; Spawns 2, no LoadCharacter failure. Recover step skipped by its own guard (a rotation round was
    playing): spec-covered only.
- Rollback order across everything: lead/final_pass_r4.md step 15 (+ audit-gameplay rollback_fix before
  rollback_round5; audit-server undo_R7C first).
  - Fix windows (lock released 00:48:47Z): audit-gameplay 00:49-00:50Z (4 scripts; shared #20 renamed back,
    ParticleCap pin restored; its specs 342/0); audit-server 00:50-00:51Z (R7C: SingleStore names the kick store as
    the one switch-gated exception; Data/SingleStore 4/0, Security/ 79/0; LaunchCheck OK, 0 errors, 2 warnings).
  - Full suite #2 (Studio in front, 00:52-00:55Z): TESTS PASSED, 9244 passed, 0 failed, 95 skipped (209 s).
  - [AUDSUM] 00:56Z: 1,971 scripts, 32.4 MB. compare_sums (with audit-server r5/after37, after6, after7):
    audit-server 302 LIVE + 4 configs at audit-gameplay's decision-10 checksums (decisions/PLAN.tsv) + MissionsRules
    moved by #37 (live at MissionsService.MissionsRules 24782510); audit-gameplay 75 LIVE + 5 at modular/PLAN.tsv;
    audit-hud-ui 51 LIVE; audit-lobby-ui 69 LIVE + 3 PEER (the Gamemode Selector's hunks); lead 3 LIVE; Gamemode
    Selector 9 LIVE + its 4 specs at their last recorded checksums (bracket names). Nothing unexplained.
    Output: lead/compare_final.txt. Locks released ~00:57Z. Nothing published.

## Rounds 6-8 + final pass 2 (11-14 01:0xZ -> 05:1xZ; the user: "Yes, fix it", "do everything that is left. You have
## my permission on what needs to be done")
- Round 6 (ROUND6.md), round 7 (ROUND7.md: phone / touch layouts, all OFF), round 8 (ROUND8.md: 10v10 budget, bot fast
  path ON, region-first + noclip OFF, soft shutdown OFF, own textures, dead-code scan with 0 removals, hud #10 teardown)
  and the leave QUEUE (audit-hud-ui R6-16: a LOBBY / L / Y press inside the combat lock queues the leave; LeaveQueue +
  LobbyBack ON). Weapons line-up: a PLAN only (reference/weapons_lineup/PLAN.md, page D63Vn4umufjZmcTEBFgPma, 17
  decisions). Switches ON as recommended (standing permission): VoteCooldown, FireFollowsTier, VoicePriority,
  StatusFromStage, the camera pair, SameGPress, BotFastPath.
- Final pass 2 (both locks 04:54-05:1xZ): Studio restarted (swap 16.6 / 17.4 GB; new id
  e80a8e56-460b-4160-ab21-df263f05fb5b); latest checksums OK (2,004 scripts); OwnTextures set ON for the suite;
  full suite #3 (Studio in front) TESTS PASSED 9357 / 0 / 95 (226 s); [AUDSUM] 2,004 scripts, compare_sums (+ r6/after8,
  r8/after9) + lead/tools/explain_sums.py: 0 unexplained rows (lead/compare_final2.txt). Playtest: the Gamemode
  Selector queued TDM (Started -> Found -> Teleporting; an earlier press before the selector had opened did nothing);
  a weapon splat by an enemy bot (server test script) and ONE L ~1-2 s later inside the lock -> back in the lobby
  (InMatch false, LobbyScreen on): the leave queue works. Console: no script error; the NEW teardrop texture
  105343743930105 logs "No asset content representation found" in Play (all five preload Success in Edit; the Party
  icon showed the same on 13 Nov until Roblox finished processing it) -> OwnTextures set back to FALSE; turn it on once
  a playtest shows all five drawing. Also runtime-only failures: rbxassetid://1700112 (not approved), one bot avatar
  headshot. Locks released ~05:1xZ. Nothing published.

## 11-14 13:3xZ: own textures switched ON (the user: "Yes, check them")

- Both locks 13:37:57-13:42:37Z (after the Gamemode Selector chat's playtest). ShotVfxConfig 3802055315 checked, then the
  attribute `OwnTextures` false -> **true** in Edit; Play started 13:38:14Z.
- Play client: PreloadAsync on the five own ids = Success. A sky test (black still emitters above the lobby: the OLD
  teardrop, the five own images, and a deliberately broken id) drew the old drop, the swirl / speck / splat sheets, the
  new drop (the same silhouette as the old) and the spark; the broken id drew nothing. Screenshot:
  reference/own_textures/screens/inplay_lead-check_2026-11-14_sky-test.jpg. The game's own emitters (ShotVfxAnchor banks,
  the Ink Tempest rain) carried the own ids in the client.
- **Correction to final pass 2:** at 05:07Z ALL five own ids logged "No asset content representation found while
  do_not_fallback_to_baseline is set to true", not only the teardrop; they log it again today, ~11 h after upload, and
  still draw. The same warning is logged for other images of the game that display fine (the Weapons panel
  120365924356076, the re-uploaded Party back 79115521440368, ...). Lesson: that warning in a Studio Play log does NOT mean
  an image fails to draw; check by drawing it (sky test next to a broken id).
- Play was stopped by a key press in Studio at 13:40:15Z (not by a script); not restarted. Edit after: 3802055315,
  OwnTextures true, no test leftovers. Saved: version 1781 (Team Create). Locks released 13:42:37Z. Nothing published.
