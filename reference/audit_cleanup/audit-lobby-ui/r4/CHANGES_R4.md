## Round 4 (2026-11-13 afternoon; `../ROUND4.md`, the "audit-lobby-ui" list)

### 1. Party: `IsFriendsWithAsync` + the `TargetLoading` line (LIVE 12:47Z, window A)
- `PartyController` (round `tools/partyctl_r4w.py`, 1100401365 (30612) → 2612422567 (31050)): the friends check asks
  `IsFriendsWithAsync`; the deprecated `IsFriendsWith` only if the Async call fails (the file's own
  GetFriendsOnlineAsync pattern). Same round: the step's PerfProbe label.
- `PartyController.PartyModel` (`tools/partymodel_r4_1.py`, 4134162449 (10646) → 2076338749 (10824)):
  `Refusals.TargetLoading = "%s is still loading in: invite again in a moment"` (was the fallback "Couldn't invite %s"),
  shown through the party toast's existing News path (no new UI). Decision row R4-2 / R4-3.
- Spec Audit/Lobby/PartyLines (new, 3834083168): the line with the name, the fallback for unknown codes, Async first.
  Runs: Audit/Lobby/PartyLines 2 / 0, Social/PartyClientR2 16 / 0, Social/PartyModel 13 / 0.

### 3. TEST BUNDLE → KOI SKIN BUNDLE (audit-server's item 4): fits (checked in the measurement playtest, 12:54Z)
Measured on the live screens (viewport 1464 × 640): the showroom bundle card's Title (TextScaled, box 207 × 31) needs
216 px for "KOI SKIN BUNDLE" → shrinks to 0.96 ("TEST BUNDLE" 180 px fits); the Weapons screen's toast "Comes with the
KOI SKIN BUNDLE (Shop)" needs 378 of 652 px → fits; the gift toast "@<20-char buyer> sent you KOI SKIN BUNDLE!" scales
0.51 (today 0.54: the buyer's name drives it); the live Weapons cards have no LockName line. So no "KOI BUNDLE"
fallback (decision row R4-5). Sent to audit-server 12:55Z with the two Lobby specs that pin the catalog name:
`Tests.Lobby["WeaponsModel.spec"]` line 661 ("GET IT IN THE TEST BUNDLE", live 3415055618) and
`Tests.Lobby["WeaponsFinalModel.spec"]` lines 411 / 418 ("TEST BUNDLE", live 2164916106); the Shop specs use their
own fakes (unaffected). audit-server (≈13:0xZ): "KOI SKIN BUNDLE" it is; it edits both specs in the same window as the
BundleCatalog line, checksum-gated on those two values, and sends the new checksums (neither spec is in my rollback).
LIVE 13:30Z (audit-server): BundleCatalog 238763190 → 4125122377; Tests.Lobby["WeaponsModel.spec"] 3415055618 →
2065361253 ("GET IT IN THE KOI SKIN BUNDLE"); Tests.Lobby["WeaponsFinalModel.spec"] 2164916106 → 4261987687 (the test
name and SourceText "KOI SKIN BUNDLE"). Its runs: Lobby/WeaponsModel 50 / 0, Lobby/WeaponsFinalModel 37 / 0,
Shop/ShopController 40 / 0, Shop/ShopFinal 34 / 0, Lobby/LoadoutModel 61 / 0, Audit/Lobby/LaunchCheck 5 / 0 (the two
"TEST BUNDLE" errors gone). Later edits of those two specs build on the new checksums.

### 2. Perf pass (lobby #29 #31 #32 #33 #38 #40; meta #13 #14 #21 #28)
How it was measured: PerfProbe labels on the 15 lobby steps (round `tools/*_r4w.py`, window A, LIVE 12:47Z: off unless
a capture runs), then a short lobby playtest under both locks (12:48:28–12:54:19Z): DiagnosticsController DevBridge
Begin / Finish, 20 s idle, then each screen opened through LobbyController's flow (DevBridge Open <route>) for 10 s.
Studio was in the background, so render-step labels ran ~15 / s: for those the per-call number is the per-frame cost.
Numbers: `r4/perf_before_idle.txt` (before) and `r4/perf_after.txt` (after).

Drafted in parallel (8 offline helpers on disjoint files, brief `r4/BRIEF.md`, dry runs `tools/hunkcheck.py`; every
hunk reviewed here, applied with `tools/hunks.py`; 30 hunk files `tools/pf_*.py`, batches `push/batch_R4_1..6.lua`):

| finding | what changed (look and behaviour identical) | scripts (hunk file) |
|---|---|---|
| meta#13 Pass (the biggest always-on cost) | PassController stepped the coming-soon Minimal frame's MinimalKit motion every frame (a few hundred writes) also while not on screen: it now rests after 2 s with nothing moving and wakes on bind / hide / press / any pointer, selection or activation signal of its buttons; the shared MinimalBlur stays exactly as its step would leave it | PassController (pf_passctl) |
| meta#14 Missions | the ink layer is caught up once instead of stepped every frame while nothing is live; the timer text only when the whole second changes; counters / "n/target" formatted only on change | Missions (pf_missions) |
| meta#13 Quest / Equip | the per-frame step closures made once (same pcalls) | QuestController (pf_questctl), EquipController (pf_equipctl) |
| meta#13 / #28 admin | `powersOn()` kept until a player attribute changes (was ~15 GetAttribute per frame); the badge / row parts found once (re-found when they leave); the close button's and toasts' labels collected once and again after a descendant comes or goes (were GetDescendants every frame) | AdminDashboardController (pf_adminctl), HudEntry (pf_hudentry), DashView (pf_dashview) |
| meta#13 Shop / Inventory / UpdateList (hidden) | not changed: Shop's once-a-second rebuild keeps the hotbar badge and purchase targets current and its binder writes are signature-guarded (skipping while hidden would let the binder animate a deal change at the next open); Inventory 0.006 and UpdateList 0.002 ms per frame hidden | - |
| meta#14 Equip | the loadout screen writes a slot / card / glow / countdown part only when a value it is made of changed (per-part last-input tables, cleared by every Open, drawSlot and placeCards); the caption's labels kept | EquipViewV5 (pf_equipv5) |
| meta#14 Inventory | a card's writes are skipped when every input of them is unchanged and no force pass runs; wells / pager / buttons / pop-up positions the same way; one shine step per card (the pcall only while a band can change). Caveat: a UIScale added to Templates.Card.Count.Splat would need this guard revisited | InventoryScreenPages (pf_invpages) |
| meta#21 titles | the layout cache capped (512) and a measure already running for the same name shared; one gradient per flush (the same maths, reused by a layer's letters); a resting per-letter layer whose inputs equal its last pass is skipped (gated by a look-identity snapshot, see the window); switches `TitleRender.LiteSimple` / `RowWordLabels` OFF = today's look (decision rows) | TitleText (pf_titletext), TitleRender (pf_titlerender) |
| lobby#29 | LobbyController's settings-menu check made once (a field: the chunk is near Luau's 200 locals); the rest of its step carries timers and sends and stays | LobbyController (pf_lobbyctl) |
| lobby#31 | Gamemodes (the live binder is GamemodesMinimal): the 7 reveal groups re-apply only when their alpha changes, parts found once, writes on change; Party cards skip the tag when its inputs are unchanged, the thumb on change; the invite toast's anchor reads trimmed; matchmaking's gear button and party-line parts kept, writes on change; `table.pack` gone from the controllers' `call()` | GamemodesMinimal (pf_gmminimal), GamemodesController (pf_gamemodes), PartyScreen (pf_partyscreen), PartyToast (pf_partytoast), MatchmakingController (pf_mmctl), MatchingBar (pf_matchingbar) |
| lobby#32 | Test Range: module look-ups kept per build, one RaycastParams per build / hall, the frame body made once; its HUD keeps found parts and writes FAVORITE / the 24 charge dots on change, skips the counter texts under the hidden board; dummies placed only when they move; the grey room's two closures made once | Showroom.Range (pf_range), Range.Hud (pf_rangehud), Range.Dummies (pf_rangedummies), Showroom (pf_showroom) |
| lobby#33 | Weapons: no key tables / closures per card, stat and kills / coins strings formatted on change, the stage step closure made once (the 0.5 s forced repaint stays: UiScreens' fade restore relies on it); WeaponsMotion: no per-entry closures, ink splats' Size / Rotation / Visible on change; LoadoutStage: tables refilled, writes on change, the tint clone's colours only when the flash changes; LobbyWalk: no per-walker closure, the camera's start distance only where it is used (the per-walker raycast stays: streaming can change its answer) | WeaponsScreenFinal (pf_weaponsfinal), WeaponsMotion (pf_weaponsmotion), LoadoutStage (pf_loadoutstage), LobbyWalk (pf_lobbywalk), WeaponsScreenMin (pf_weaponsmin) |
| lobby#38 | Shop page: the waiting GEM / COIN PACKS cards' entrance curves memoized (pure), the page's own card parts written on change, 17 prices' no-op look calls skipped, the gift rows' transparencies on change; ShopLayout's InView walk trimmed; ShopInk droplets' Visible / Rotation on change | ShopPage (pf_shoppage), ShopLayout (pf_shoplayout), ShopInk (pf_shopink) |
| lobby#40 | closed: the box measure and the three input connections belong to LobbyView's pedestal view, which the live lobby (the plate: LobbyWalk) never binds (no LobbyView label in the capture); the deploy flag part was fixed 11-12 | - |

Window C (13:50:52Z →, studio e52500d5 since the 13:07Z restart): pre-check 32 / 32 bases at their expected checksums
(window A's pushes survived the restart; SoonMinimal 3898701489 and MinimalKit 3124902407 = the autosave the Pass proof
read). Titles gate: `push/r4_titlesnap.lua` (FreshRequire, Inferno / Glitch / TidalWave × 2 names × Full / Lite, t = 0..6 s,
every 10th frame: every label / stroke / gradient property hashed) twice on the live code = identical (deterministic),
then `push/r4_titlesnap_clone.lua` on a detached clone of UI.Titles with the two hunk files applied = **identical to the
live code's** (12 renders × 19 frames): the TitleText / TitleRender changes draw exactly what today's code draws.
Test Range before-capture (both locks 13:54:48–13:57:32Z): Weapons → TEST (RoomOpen true), Showroom.Range 1.736 ms per
rendered frame. Then my session was cut off (~13:59Z, back 14:56Z): the Studio lock stayed held until 14:56:34Z (told the
lead); at 14:57Z no Studio was connected to the MCP (a RobloxStudio process ran). The 30 perf scripts are staged, not
pushed; rollback.lua (69 scripts) is rebuilt and checked offline.

Window D (RESUMED by the lead 21:0xZ; studio d15df2d4, the place reachable again): pre-check 32 / 32 at base (21:10Z,
nothing changed while Studio was offline); `tools/alu_helpers.lua` reinstalled; the 6 batches staged in Studio memory
BEFORE the lock (`_G.R4S[1..6]`, long strings, each checked against its local file: 3425738760 / 3894286135 / 3756764411 /
299077251 / 2058345106 / 2838554234; no place change), so the hold only ran them. Lock 21:24:44-21:36:22Z (Edit only):
- 29 of 30 LIVE at their after-checksums (the base table above; each push: base gate, unique hunks, after gate, compile,
  `--!strict`, UpdateSourceAsync, live re-read).
- **WeaponsScreenFinal refused by the compile gate**, nothing written: "Out of local registers when trying to allocate
  followFocus: exceeded limit 200" (pf_weaponsfinal's nine new locals sit in the bind function, already near Luau's 200
  registers; the offline dry run cannot see that). Reworked as `tools/pf_weaponsfinal2.py` (built by
  `tools/mk_pf_weaponsfinal2.py`): the same nine changes, its new state (the kills / coins memo, the tab bases, the stage
  step) in ONE local table `held` = one register. Base 1110887420 (151253) -> 3738170033 (154521), batch
  `push/batch_R4_3b.lua` (735474948), LIVE ~21:32Z. after/ updated (the refused version kept as
  `dead/...WeaponsScreenFinal.after_pf1_refused.lua`); `tools/rollback_order.txt` now names pf_weaponsfinal2;
  rollback.lua rebuilt (69 scripts, 302197 bytes; old one in `dead/rollback_69_before_wsf2.lua`), push/rollback_check.lua
  regenerated (69 rows).
- Specs, 40 filters, **975 tests, 0 failed**: Equip/EquipViewV5 40, Equip/EquipPrematch 5, Equip/EquipControllerV4 10,
  Quests/QuestPanel 9, Quests/QuestToast 11, Admin/DashboardView 10, Admin/DashboardModel 16, Lobby/PassScreen 22,
  Lobby/SoonMinimal 9, Lobby/Missions 62, Audit/Lobby/MissionsBackJob 2, Lobby/Gamemodes 48, Lobby/MatchingBar 30,
  Lobby/Match 62, Social/PartyClientR2 16, Social/PartyLayout 8, Social/PartyModel 13, Audit/Lobby/PartyCards 4,
  Audit/Lobby/PartyLines 2, Lobby/LoadoutStage 21, Lobby/LobbyPlate 23, Lobby/LobbyCamera 15, Audit/Lobby/WalkerRetry 5,
  Titles/Overhead 9, Inventory/InventoryPages 52, Inventory/InventoryController 46, Shop/ShopPage 45, Shop/ShopLayout 20,
  Shop/ShopInk 37, Shop/ShopController 40, Audit/Lobby/ShopWheel 4, Lobby/TestRange 23, Audit/Lobby/RangeGuards 6,
  Lobby/FiringRangeHud 9, Lobby/Showroom 63, Titles/Render 16, Titles/Looks 19, Titles/RenderPainter 6; then, on the
  new WeaponsScreenFinal, Lobby/WeaponsScreen 100 and Lobby/WeaponsFinalModel 37.
- Lesson: `_G.ALU.runMany` started straight from execute_luau runs its first spec before the call returns (task.spawn
  resumes at once), so the MCP call times out while Studio keeps working; start it with `task.defer`. A timed-out push
  call can still have run: re-read the live checksum before deciding anything (the WSF one had landed).
- At 21:36:27Z the peer build "Gamemode Selector plan with animations" took .studio_lock (new GamemodesMotion /
  GamemodesLayout modules + a LobbyFlow hunk; CONTRACT 21:1xZ: it hunks this session's Gamemodes files only after the
  perf batches and Remove Ranked are live). The after capture waits for both locks.

After capture (both locks 21:41:29-22:00:25Z: 19 min, 4 over the 15-minute cap, told the lead; Play 21:42-21:59Z):
`r4/perf_after.txt`. Rollback check after it: **69 / 69 at after** (push/rollback_check.lua). testingmap told "your
window" 22:00Z.

| capture | label (the screen's own step) | before (12:49Z / 13:56Z) | after (21:43-21:50Z) | ShopController (code unchanged) before -> after | fps before -> after |
|---|---|---|---|---|---|
| lobby idle | PassController (ms/frame) | 0.158 | **0.065** | 0.014 -> 0.695 | 58.9 -> 13.4 |
| lobby idle | AdminDashboardController (ms/frame) | 0.046 | 0.841 | | |
| lobby idle | TitleController (ms/call) | 0.232 | 0.969 | | |
| lobby idle | LobbyController (ms/call) | 0.034 | 0.225 | | |
| lobby idle | EquipController (ms/frame) | 0.027 | 0.091 | | |
| Weapons | LobbyController (ms/call) | 0.892 | 2.504 | 0.044 -> 0.215 | 52.9 -> 29.5 |
| Shop | LobbyController (ms/call) | 1.092 | 16.653 | 0.036 -> 2.191 | 56.5 -> 6.1 |
| Inventory | InventoryController (ms/call) | 0.955 | 3.706 | 0.018 -> 0.452 | 57.5 -> 10.2 |
| Pass | PassController (ms/frame) | 0.456 | 0.439 | 0.068 -> 0.540 | 55.8 -> 23.6 |
| Party | PartyController (ms/call) | 0.184 | 0.455 | 0.017 -> 0.665 | 58.4 -> 7.8 |
| Gamemodes | GamemodesController (ms/call) | 0.795 | 1.514 | 0.020 -> 1.008 | 58.4 -> 8.8 |
| Update List | UpdateListController (ms/call; not changed) | 0.288 | 0.426 | 0.026 -> 0.447 | 56.9 -> 24.0 |
| Test Range | Showroom.Range (ms/call) | 1.736 | 2.445 | 0.155 -> 1.507 | 24.6 -> 13.3 |

**These two columns cannot be compared one to one.** The after capture ran in a degraded Studio: about 9 GB in use, a
4.1 GB Lua heap, the machine swapping (CONTRACT: swap 10.4 / 11.3 GB), 13 fps idle against 59. Code this pass did not
touch slowed 10-60× (ShopController; UpdateListController's own step 1.5×), and the means are carried by GC / swap
pauses (frame max 1.4-2.1 s in Shop, Party and Gamemodes). The one clean signal is PassController: 0.158 -> 0.065 ms a
frame at idle even in this slow run, the coming-soon frame no longer stepping off screen (meta#13, the biggest
always-on cost before). Owed: one re-capture in a FRESH Studio (right after a restart, nothing else running) with the
same two scripts (TAG "after2"), to put fair numbers next to the before column. Behaviour and look are covered by the
975 green tests and the Titles look-identity gate.

### PAUSED (the user, 15:0xZ: "pause what you're doing until studio is opened again")
No locks held, nothing running. Resume only on the lead's "resume" message (not when Studio comes back by itself):
1. Pre-check (`push/r4_precheck.lua`, new studio id), reinstall `tools/alu_helpers.lua`.
2. One window: `push/batch_R4_1..6.lua` (30 perf scripts; batch 6 = Titles, gate already passed), the covering specs,
   the after capture (`push/r4_measure_after.lua` + `push/r4_measure_range.lua` with TAG "after"), `push/rollback_check.lua`
   (69 scripts), then CHANGES.md + "round 4 done" to the lead.
3. Remove Ranked (the lead, ~15:00Z, ROUND4.md "Added 13:5xZ"): drafting not started beyond the reading. Plan:
   GamemodesModel drops the Ranked section / RankedCard when `RankedConfig.Enabled == false` (nil = today);
   GamemodesMinimal hides a saved frame's leftovers (Sec_Ranked, Row_RankedCard, Tab_3); the InkShot binder
   (GamemodesController.GamemodesScreen, pull it) hides its RankedCard; the two Gamemodes specs' Ranked cases follow the
   switch; LaunchCheck: the storage rule passes while Enabled = false and a new error fires if a ranked playlist is still
   queueable. audit-server's answer (tentative while paused; it confirms on resume): the static flag. QueueConfig's
   ranked playlist builder sets `Queueable = RankedConfig.Enabled ~= false` at require time, so with Enabled = false
   RankedTurfWar, RankedTeamDeathmatch and DevRanked read `Queueable == false`, and QueueRules, the lists and
   OpenMatches refuse or skip them through that one flag. LaunchCheck rule: with `RankedConfig.Enabled == false`, any
   `QueueConfig.Playlists` entry with `Ranked == true and Queueable ~= false` is an error. If the server paths turn out
   not to honour Queueable, audit-server names the shared function before anything lands.
Cause (the lead, 15:0xZ): since 13:59Z a Fortinet firewall on the user's network intercepts TLS for www.roblox.com /
create.roblox.com (certificates from "FG-5KET021900018"); Studio rejects them, Team Create disconnected at 13:59:22Z and
the MCP lost the place. No Studio restart, no workaround; the 6 batches stay staged and this session's window is first
once the lead says Studio is back.
Pause confirmed (the lead, 15:0xZ, passing on the user's "pause with what your doing, wait till later"): push nothing,
no playtests, no locks, no lock grabber or Studio poller. Checked 15:04:03Z: no `.studio_lock`, no `.playtest_lock`, no
grabber or poller process, no queued notifications. The 30 perf scripts (`push/batch_R4_1..6.lua`) and the Remove Ranked
work stay staged; this session's window is first when the lead sends "resume".
