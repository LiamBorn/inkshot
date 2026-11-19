# Lead final pass, round 4 (after every chat reports "round 4 done")

1. Take `.studio_lock` (+ `.playtest_lock` for step 6). Studio id: `list_roblox_studios` (e52500d5-… since ~13:07Z).
2. Rollback folders of the accepted builds (the user 12:5xZ "Yes, all accepted"):
   `tools/scan_rollback_refs.lua` (must show no live reader) → `tools/pull_rollbacks.lua` (backup to the log, tag AUDBK2)
   → `python3 reference/tps_polish/tools/unpull.py AUDBK2 lead/backup2/scripts` (checksums verified) + manifest
   (`grep -a "[AUDMF2]"`) → save_place with notes "Before removing accepted builds' rollback folders (2026-11-13)"
   → `tools/remove_rollbacks.lua` (10 folders; AuditRollback stays).
3. Product ids: audit-server fills them from `products/fill_ids_plan.md`; check LaunchCheck = only the 2 ranked errors.
4. Full suite with Studio in FRONT (osascript activate) → expect 0 failed (UiFx real-time specs included).
5. [AUDSUM] pass + `lead/tools/compare_sums.py` (add testingmap's records by hand: map parts, not scripts).
6. One full loop, Studio in front, console open: boot → lobby (Shop page: the KOI SKIN BUNDLE name and real prices,
   Pass / Missions, Inventory, Party screen icon) → Quick TDM vs bots → kills (coin feed from SplatPayout) → death +
   respawn wipe → Settings in a match → LOBBY mid-round → queue again → match end → results → vote → next match;
   FFA on TestingMap (no flicker, paint on floors). Zero script errors; list failed assets.
7. Records: lead/CHANGES.md "Round 4", DECISIONS_OVERNIGHT rows, RELEASE_CHECKLIST.md state, results page, memory.

## Added after the resume (11-13 21:0xZ-22:3xZ)
8. Fresh Studio first (restart if swap is high), then: audit-lobby-ui's perf AFTER capture again (its 22:00Z capture ran
   in a degraded Studio: 13 fps idle, so its numbers can't be compared with the before ones): r4_measure_after +
   r4_measure_range with TAG "after2", both locks; record both sets in audit-lobby-ui's CHANGES (it gave the lead this).
9. client_ui_hud #52 in the loop: arrow keys to RESET, press Enter once: SURE? shows, nothing resets, LOBBY not sent.
10. RBX_ANIMSAVES (the plan's "check first" row): list its KeyframeSequences and find whether the squid animation the
    game plays is a published AnimationId (then the save is only an editor copy) or exists only here (then tell the
    user to export / publish it first). Read only; nothing removed.
11. ROUND5.md items land before steps 4-6 (suite, AUDSUM, loop), so one suite covers everything. compare_sums needs the
    Gamemode Selector's reference/gamemode_selector/build/CHECKSUMS.tsv added to the known after-copies.
12. Rollback order across builds: the Gamemode Selector's rollback_hunks.lua runs BEFORE audit-lobby-ui's rollback.lua.
13. The Gamemode Selector build (peer) lands its swap before ~00:45Z (UI.GamemodesScreen = the new selector; today's
    parked as Drafts.GamemodesScreen_Minimal) and makes no Studio calls during the lead's window (agreed 22:4xZ).
    In the loop: PLAY / the GAMEMODES tab open the new selector and a card click queues at once (CTF / TDM / FFA);
    recipe: GamemodesController.DevBridge:Invoke("Press", "TeamDeathmatchCard"). Tell the peer when the window starts
    and ends. If its swap slipped, run the loop on whatever is live and say which screen was tested.
14. compare_sums: audit-server's after copies now live in after/ (pre-move texts) AND r5/after37/ (89 files at their
    live paths after the shared #37 move, 23:25-23:34Z). Modules that moved show MISSING at their old after/ path:
    expected, if r5/after37/ has them at the new path. Add r5/after37 (and each session's round 5 after folder) to
    the comparison before reading the result.
15. Consolidated rollback order (write it into lead/CHANGES.md "Round 4 + 5"): the Gamemode Selector's
    rollback_hunks.lua -> audit-lobby-ui rollback.lua; audit-server: round 5 undos -> rollback/undo/undo_37.lua ->
    rollback_run.lua; testingmap's rollback.lua gates on Tests.Maps.TidewaterPlaza.spec = 1608043993, which the #37
    move changed to 3016501230: run audit-server's undo_37 first (or update that gate); audit-gameplay
    rollback_round5 -> rollback_round4 -> modular -> rollback.lua; audit-hud-ui rollback.lua (50).
16. In the loop: no ranked log lines or errors from the dormant RankedService; LaunchCheck OK (0 errors, 12 warnings).
17. The Gamemode Selector's optional checks in the loop (its sessions idle, no Studio calls during the pass):
    (1) open it from PLAY (or LobbyController.DevBridge:Invoke("Action", "Deploy")); GamemodesController.DevBridge:
    Invoke("State") shows Design "GamemodeSelector"; it comes up after the SPAWN wipe; one screen_capture of it open;
    (2) GamemodesController.DevBridge:Invoke("Press", "TeamDeathmatchCard") -> SEARCHING on the card, MatchmakingController
    state Searching; (3) Backspace / B closes it back to the lobby; (4) forward any console error / warning naming
    GamemodesSelector, SelectorKit, SelectorFly, GamemodesLayout or GamemodesMotion. Its rollback if badly wrong:
    reference/gamemode_selector/build/lead/rollback.lua (templates only). Message it "final pass done" + suite counts.
