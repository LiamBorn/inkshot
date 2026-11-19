# Audit bug fix & clean-up: contract (2026-11-12)

The user asked for "a massive bug fix & clean up" from the InkShot code audit (12 Nov 2026,
https://claude.ai/artifact/QymFTnFzm5DzCx7NKFpuvr) and for parallel sessions. This file is the shared rulebook.
Read it in full before your first Studio call, and re-read "Decisions" when the lead messages you.

- Place: WIP (placeId 116196356143708), Studio id `e52500d5-39c4-4122-acd1-ea211d074ba1` since ~13:07Z on 11-13 (Studio was closed and reopened then; before: `a07c2427-…` from 05:58Z, `92e99a15-…` from 03:29Z, `1402ce96-…`, `058846e6-…` from
  13:05Z (was `000d6366-…`; it changes after every Studio restart: `list_roblox_studios`). Team Create / cloud edit: every edit saves as made. Not published; never publish.
- The audit's 379 findings, one file per area, full text: `reference/audit_cleanup/findings/<area>.md`
  (ids look like `server_match#1`; `INDEX.tsv` = one line each). The main page's text: `reference/audit_cleanup/PLAN.txt`.
  Line numbers are from the audit's read of 12 Nov: always re-read the live source before editing.
- Memory to read first: `wip-place-codebase.md` (layout, spec runner, MCP limits, DevBridge traps) and
  `owner-picks-in-plans.md` in `~/.claude/projects/-Users-liamsantos-Roblox-Splatoon/memory/`. Do not write memory.

## Sessions (message each other by these exact titles with SendMessage)

- audit-server = "Audit fixes: server (match, meta, data)"
- audit-gameplay = "Audit fixes: shared + client gameplay"
- audit-hud-ui = "Audit fixes: HUD, menus + UI kit"
- audit-lobby-ui = "Audit fixes: lobby, party, shop UI"
- lead = "Bug fix and cleanup"
- testingmap = "TestingMap overlap fixes" (round 4 only; see ROUND4.md)

## Who owns what (edit ONLY your own scripts; ask the owner for anything else)

| Session (name) | Findings | Owns (Studio paths) |
|---|---|---|
| **audit-server** | `server_match` (54), `server_meta` (55), shared #2 #3 #6 #7 #8 #9 #17 #36 #38 #40 #43, and the server side of the client findings that say "server must check" (client_gameplay #4 #5 #6 #7, client_ui_lobby #5 #6 #11, client_ui_meta #2 #3) | `ServerScriptService.Server` (all), `ServerStorage.DevTools.TestRunner` / spec-arena builder, and these Shared configs: `RankedConfig`, `QueueConfig`, `SecurityConfig`, `CrateConfig`, `ShopCatalog`, `BundleCatalog`, `MatchConfig`, `GunGameConfig`, `AdminDashboardConfig`, `BotNames`, `AvatarConfig`, `Shared.Quests.*`, `Shared.Missions.*`, `Shared.Admin.*` |
| **audit-gameplay** | `shared` (the rest), `client_gameplay` (71) | `ReplicatedStorage.Shared` (everything not listed for audit-server), `ReplicatedFirst` (LoadingScreen, LoadingBoot), `Client.Bootstrap`, `Client.Rendering.*`, and the controllers `MatchTripController`, `MapController`, `WeaponController`, `MovementController`, `CameraController`, `CharacterVisualController`, `FXController`, `PaintController`, `InputController`, `KeyBindsController`, `SettingsController`, `MobileController`, `SubSpecialController`, `AudioController`, `DisplaySettingsController`, `LoadingController`, `DiagnosticsController`, `BaseFieldController`, `CharacterController`, `RankedController` |
| **audit-hud-ui** | `client_ui_hud` (64) and the UI-kit part of `client_ui_meta` (#1 #8 #15 #17 #18 #23 #25 #30 #38 #40) | `UIController` (MatchHud and every binder under it, `Menus` incl. `SettingsFinal`), the shared UI kit under `Client.UI`: `SplatWipe`, `InkSplatter`, `GooWipe`, `UiFx`, `UiScreens` (+ `Transitions`, `ScreenPolicy`), `TeleportScreen`, `UiPreload`, `MinimalKit`, `Fade`, `SoonBubble` |
| **audit-lobby-ui** | `client_ui_lobby` (46) and the screen part of `client_ui_meta` (every id not listed for audit-hud-ui, except #7) | `LobbyController` (all children: Showroom, LobbyWalk, Screens.*, GiftPicker, LateScreens…), the LobbyScreen binders, `PartyController`, `MatchmakingController`, `GamemodesController`, `ShopController`, `InventoryController`, `EquipController`, `PassController`, `QuestController`, `TitleController` + `Client.UI.Titles`, `CrateController` + `Client.Crates`, `EmoteController`, `AdminController`, `AdminDashboardController` |
| **lead** ("Bug fix and cleanup") | the "Can be removed" list, client_ui_meta #7 (Drafts), the 20 specs that point at missing things, decisions, verification | instance removals (backup first), `StarterGui.UI.Drafts`, loose Workspace / SoundService / ServerStorage leftovers, the full suite, every playtest |

Specs: put new ones under `ServerStorage.Tests.Audit.<Server|Gameplay|Hud|Lobby>` (create the folder if missing,
`Archivable = true`) so `Filter = "Audit/Server"` etc. runs just yours. You may also edit existing specs for the code you
own (a fix that changes a pinned behaviour needs its spec updated; say so in CHANGES.md).

Cross-owner needs (a fix that must touch another owner's script, e.g. a UiFx destroy function for a lobby leak):
message the owner with the exact hunk and why; the owner applies it and replies with the new checksum.

## Other builds in the same Studio (peers; do NOT stop or disturb them)

- **Weapon inspect** (session "Weapon inspection animations plan", busy): third-person inspect live check running now;
  it holds the place-wide playtest lock `reference/admin_dashboard/build/.playtest_lock` (owner file says until when).
  Its files: `Shared.Config.InspectConfig`, `Shared.Config.CameraConfig`, `Shared.Characters.InspectMotion`,
  `PuppetAnimator`, `KidPoser`, `CharacterVisualController` (+ Puppet, FpsViewModel, ViewMotion, ViewFeel),
  `WeaponController` (Inspect*), `CameraController` (+ FollowRig, ThirdFrame, FirstPerson, CameraEffects),
  `UIController.MatchHud` + `GameplayHUDNew`/`Trythis`/`HudKeycaps`/`KeyHints`, `UIController.Menus` (+ SettingsFinal, FinalLayout),
  `Shared.Characters.InspectShow`, `WeaponController.InspectThird` / `InspectGate` / `InspectVignette`, the server's
  inspect rules (`InspectRules`, the BeginInspect / HoldInspect / ResumeInspect path) and its specs
  (`Tests.Weapons.InspectThird` / `InspectGate` / `InspectServer`, `Integration/InspectLive`,
  `Tests.Characters.InspectShow`, `Tests.InputCamera.FpsViewModel` / `FpsShowWall`). Its checksums changed this
  morning: re-read before any edit.
- **Shop v2, FinalInventory pages, Update List**: their sessions were ARCHIVED at the user's request (13:30Z, to free
  memory). Their files no longer need a peer message: re-read the live source, keep hunks minimal, and record the
  before/after checksums in your CHANGES.md (their rollback scripts gate on them).
- **LobbyHUD Missions Panel** (the user's session "LobbyHUD design plan with animations", busy since ~21:00Z): edits the
  LobbyScreen binder `HudPolished`, adds `HudMissions`, swaps `UI.LobbyScreen` with a Drafts copy, and playtests (it took
  `.playtest_lock` at 21:49:50Z). Hands off HudPolished / HudCorner / HudMissions / UI.LobbyScreen.
- **Camera view setting** (its session is gone): `LobbyController.Showroom.Range` edits need no peer OK; record the
  checksums (its `reference/camera_view_setting/build/rollback.lua` gates on them).
- **First-person polish**, **Third-person polish**, **Camera view setting** (idle, LIVE in WIP, checks owed): `WeaponController`,
  `CameraController` (+ children), `CharacterVisualController` (+ children), `Shared.Weapons.Recoil`, `RecoilConfig`,
  `ViewFeelConfig`, `CharacterVisualConfig`, `CameraConfig`, `Shared.Characters.Gait`, `Shared.Movement.Facing`, `SettingsConfig`.
- **Shop v2** (3 idle sessions): `LobbyController.Screens.ShopPage` (+ ShopLayout, ShopInk), `ShopController`, `StoreService`, `GiftPicker`.
- **FinalInventory pages** (idle): `InventoryController` (+ `InventoryScreenPages`, `InventoryMotion`, `Flow`, `InventoryModel`).
- **Update List** (idle): `UpdateListController`, `Shared.Config.UpdateLog`.

Rule for peer files: do those findings LAST. Re-read the live source right before the edit (never edit from an older
copy), keep the hunk minimal, and message the peer session (by its title) with the script, the hunk and the before/after
checksums, because their rollback scripts gate on checksums. For the weapon-inspect files, ask first and wait for its OK.

## Shared-Studio rules (they have cost builds before)

1. **Edits:** existing scripts only with exact-string edits: `multi_edit` (one script per call), or from `execute_luau`
   a plain single-match `string.find(src, old, 1, true)` replace on `.Source` asserted unique (needed for names with a
   dot, e.g. `X.spec`, which `multi_edit` / `script_read` / `inspect_instance` cannot address). Whole-file writes only
   for scripts you created. Studio HTTP to this Mac is blocked: there is no pull/push server; type the hunks.
2. **Checksums:** before your first edit of a script, read its `.Source` and checksum it
   (`h = (h * 31 + byte) % 4294967296` over every byte), save an exact copy under `<your folder>/before/`. After your last
   edit, save `after/` and record both checksums in CHANGES.md. Right before any edit, confirm the live checksum still
   equals your last known one (a peer may have changed the file); if not, re-read and redo the hunk.
3. **Locks:** before a spec run or any `execute_luau` that blocks Studio for more than a few seconds, take the build lock
   `mkdir reference/audit_cleanup/.studio_lock` (fails if held: wait 15 s, retry) and write `owner` inside (who, what,
   until when); `rm -r` it when done, at once. While `reference/admin_dashboard/build/.playtest_lock` exists AND Studio
   is in Play mode, do not call Edit-mode tools (they fail); read-only `script_read` / `script_grep` still work. Never
   start or stop a playtest (the lead runs every playtest). Never run the full suite (the lead does).
3b. **No `script_grep`** (12:59Z): on this paged-out Studio it hangs the Assistant plugin's main thread ("Assistant is
   not responding" dialogs at 12:53 / 12:56Z). Use `script_read` of known paths, your local copies, or one
   `execute_luau` scan in `task.spawn` with `task.wait()` every ~40 scripts, result written to an attribute, under the lock.
4. **Spec runs:** filtered only, inside `task.spawn`, writing the summary to an attribute; return at once and read the
   attribute in a later short call (long calls answer "Target is not reachable" while they still run):
   `local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)(); local r = F.new():Require(game.ServerStorage.DevTools.TestRunner).RunDetailed({ Filter = "X" })`.
   Keep only the report's first line and the failures. Timing specs fail when Studio is not drawing: say so, don't "fix" them.
5. **No removals:** do not delete instances or whole scripts. List dead modules / dead code you find in CHANGES.md under
   "For the lead to remove". Dead code INSIDE a script you own may go when it is part of a fix.
6. **Scope:** fix the finding, nothing more. Behaviour-preserving, no refactors, no renames, no visual changes, no new UI
   elements or effects. If a fix seems to need new UI (a button, a toast), use an existing notice path or list it under
   "Needs the user". Long files are fine; do not split them.
7. **Records:** `reference/audit_cleanup/<your session name>/` with `CHANGES.md`, `before/`, `after/`, `specs/` and a
   `rollback.lua` that restores every script you changed from `before/` (gated on your after-checksums, all or none).
   If you need before copies INSIDE the place (big scripts), put them only under the one batch folder
   `ServerStorage.AuditRollback.<Server|Gameplay|Hud|Lobby>` (Archivable), never a new top-level folder: the lead
   removes the whole folder once the user accepts the batch.

## Owner picks the audit would undo (keep them; the findings below are SKIP unless the lead says otherwise)

- Reduce Motion is ignored game-wide by the user's choice (2026-10-12; `FullMotion`, `HonorReducedMotion = false`):
  skip client_ui_hud #12 and client_ui_meta #9.
- The crate pop-up's CONTENTS odds list was removed at the user's request on 2026-11-11 ("Remove this pop up frame
  where it shows what consists within a crate"): do not add crate odds/contents back (client_ui_meta #6) until decided.
- Bots look like real players (2026-10-03): skip server_match #27; server_meta #14 is a decision.
- The 1 s shot arrival budget is the 2026-10-12 live-audit fix for network hiccups: server_match #6 = log only, no change.
- The ranked panel's look (client_gameplay #38) is design work: skip.
- UI rules the user set: not-yet-usable buttons are hidden (pop in when ready), never greyed out; button splats sit at
  a bar's LEFT end, only on click, in the button's own colour; the Lobby button is one press with a 5 s combat lock.

## Decisions (the user's answers, 2026-11-12 12:30Z; these are now approved work)

- D1 Clean-up helper = the team's own `Shared.Utilities.Maid` (the user's pick over Janitor / Trove). The lead adds
  Janitor-style named slots to it (`maid:Set(key, task)` cleans the task already under that key; `maid:Remove(key)`),
  plus its type in `Shared.Types.Core` and its spec: those two scripts are the lead's for now. Until the lead says
  "Maid slots pushed", use plain `maid:Add`. Use Maid for every leak fix that needs a clean-up list.
- D2 Shot clock clamp = YES (audit-server): server_match #4 #5, `math.min(ClientTime, time)` in the three Validate
  hooks and for `Arsenal.CheckFire`; specs that send a future time. server_match #6 stays log-only.
- D3 Admin test tools Studio-only = YES (audit-server): `craterig` and the test-grant paths refused outside Studio;
  all powers cleared when a ranked match starts, and on non-admins (and frozen players) when the last admin leaves;
  no rewards for a player who had a power on in the round (server_meta #9); audit log flushed to a DataStore key in
  batches and at shutdown, refused attempts recorded (server_meta #11). client_ui_meta #3: audit-lobby-ui hides the
  dashboard's "Rig Next Crate" row outside Studio; the server refusal is the real guard. NOT approved (open list):
  roles / capabilities per command, typed confirms, daily caps (server_meta #13); but #13's quest complete-then-reroll
  repeat payout is a bug: fix it.
- D4 Anti-cheat numbers server-only = YES (audit-server): `SecurityConfig` moves under ServerScriptService (confirm no
  client / Shared reader first; the 11 server readers change one path each); the server-only tolerance blocks of
  `PlayerConfig` / `NetworkConfig` / `WeaponConfig` (shared #3) move to a server-side module after confirming no client
  or Shared code reads each field. Those three configs are audit-gameplay's: agree the hunks with it, and check what
  `BalanceConfig.Apply` writes into them (shared #5). A kick needs two evidence categories unless the category is a
  certain one (server_meta #7).
- D5 Crate odds per skin = YES; the user knowingly brings back odds on the crate pop-up that was trimmed on 11-11.
  audit-server: `CrateConfig.finalOdds(crateId)` per skin (tier % / skins in that tier, sums to 100), `CrateRoll`
  picks from the same list, the Store catalog carries it to clients, and a PolicyService rule on OPENING (fail closed
  for paid crate types when paid random items are restricted; propose a better rule if the code suggests one).
  audit-lobby-ui: each skin's chance plus the duplicate refund on the gem-buy confirm (Shop v2 `ShopPage`: tell its
  session), and the crate pop-up's odds through the EXISTING `Contents` switch / CONTENTS button parked on 11-11
  (memory `final-inventory-pages-plan.md`: `Contents = true`), listing per-skin odds from `finalOdds`. No new design.
  Spec: the shown odds add up to 100 and equal the roll's table.
- D6 Player data = keep the custom code and fix its four risky spots (server_meta #1 #2 #3 #4). ProfileStore: no.
- Lead's interpretation calls (13:58Z, to list for the user): resetdata keeps Currency and crate-skin copies (coin packs
  are Robux products); D3 Studio-only = `craterig` only, `crate` stays a live grant like `give` but every grant is
  logged; the ranked admin lock fails open (with a warning) while ranked can't be queued live; D5 "paid crate types" =
  the ShopCatalog crates (NeonArcade, CosmicVault), earned crates (StreetPaint, Koi) open as before.
- Removals (lead only, after backups): SpecArena, DsSpecsCheck, the old VFX pack, LogoBackup, staging / empty folders,
  the 37 stray sounds, DevTools leftovers, `PartyUI_Rollback` + `PartyUI_Rollback_R2`. Every other rollback folder
  stays (Weapon Inspect incl. `_Third2` / `_Wall`, FPS / TPS polish, Update List, Avatar R6). Drafts stay.
- Not in this batch (the user's job or a later decision): product ids and the TEST BUNDLE (shared #7), the reserved-server
  API move (server_match #7), ranked storage in the profile (do only the short-term "not queueable while storage is off"),
  friend-avatar user ids on bots (server_meta #14), Reduce Motion (stays ignored), the target weapon line-up.

## Playtest queue and frozen files (updated by the lead)

- 11-13 15:0xZ PAUSED by the user ("pause with what your doing, wait till later"). Everyone idle: no pushes, playtests,
  locks or Studio polling until the lead messages "resume". Studio is offline anyway: since 13:59Z a Fortinet firewall on
  the user's network intercepts TLS for www.roblox.com / create.roblox.com (Team Create disconnected 13:59:22Z), and the
  Mac slept 14:17-14:56Z. Resume order: audit-lobby-ui's interrupted perf window (30 staged scripts) -> testingmap's owed checks on the 6 moved
  copies (verify_pairs, before.json dump, rehearsal, script scan, turf accounting) -> audit-server
  (RankedConfig.Enabled = false + the 75 product ids from products/fill_ids_plan.md, one window) -> the client ranked
  gates (audit-lobby-ui Gamemodes + LaunchCheck, audit-gameplay RankedController, audit-hud-ui old menus) -> the lead's
  final pass (lead/final_pass_r4.md + audit-server's playtest_r4 probe for its items 6 + 7).
  Found later (11-13, the progress page, `progress/status.tsv`): four findings were handed between chats and never picked
  up: shared #16 (bomb throw spacing trusts client times), #32 (shutdown runs every service Stop in turn), #33 (join-code
  and invite limiters reset on rejoin) -> audit-server's window; shared #37 (server-only modules in ReplicatedStorage) ->
  the lead, a restructure that needs the user's OK first. Also: the Remove Ranked server switch is designed, not built,
  and audit-lobby-ui's Gamemodes part is only planned (r4/CHANGES_R4.md); audit-gameplay + audit-hud-ui have drafts.

- 11-13 21:0xZ RESUMED by the user ("continue where u left off"). roblox.com certificates are normal again (Sectigo /
  Amazon, no Fortinet); WIP open in Edit, NEW studio id d15df2d4-3fd3-4fd7-b01c-a0f98ab0474f; no locks held. Studio
  windows in this order, each session telling the next one "your window" when it has released both locks:
  1 audit-lobby-ui (perf batches R4_1..6 + specs + after capture + rollback check) -> 2 testingmap (owed checks) ->
  3 audit-server (Remove Ranked switch + the 75 product ids + shared #16 #32 #33 + shared #23's Exists swap) ->
  4 the client ranked gates, FCFS once audit-server says the switch is live (audit-gameplay RankedController,
  audit-hud-ui old menus, audit-lobby-ui Gamemodes + LaunchCheck rule) -> 5 the lead's final pass
  (lead/final_pass_r4.md + audit-server's playtest_r4 probe). Offline drafting may start at once for everyone.
  shared #37 waits for the user's OK. A RobloxStudioInstaller was preparing an update at 21:05Z: if Studio asks to
  restart, stop, release your locks and tell the lead.
- 11-13 21:1xZ a PEER build shares Studio: "Gamemode Selector plan with animations" (local_3e389a87-…, plus up to 3
  sessions of its own) builds the user's new Gamemode Selector (reference/gamemode_selector/PLAN.md). It uses THIS
  .studio_lock queue (same rules) and asks the lead before any playtest. It creates NEW instances only for now
  (Drafts.GamemodesScreen_Selector, GamemodesController.GamemodesSelector / GamemodesMotion / GamemodesLayout,
  Tests.Lobby GamemodeSelector*.spec); at its swap it hunks audit-lobby-ui's GamemodesController / LobbyFlow /
  maybe MatchmakingController / MatchingBar, on top of the live sources, AFTER audit-lobby-ui's perf batches and Remove
  Ranked Gamemodes hunks are live. Its checksums go to reference/gamemode_selector/build/CHECKSUMS.tsv (the lead's
  [AUDSUM] pass accounts for them). Studio memory is tight (swap 10.4 / 11.3 GB): one heavy job at a time.
- 11-13 21:2xZ the user approved shared #37 ("Yes, move them"): audit-server moves the server-only modules out of
  ReplicatedStorage (Config.BotNames, Config.GunGameConfig, Weapons.Archetypes.Common.BotUse, Ranked.* except Tiers,
  Objectives.*, Modes.Awards, Missions.MissionsStore / MissionsRules / MissionsDraw, Maps.MapValidator + children,
  Maps.MapReachability) next to their server readers (tests / dev-tools-only ones to ServerStorage.DevTools), after a
  full reference scan (any client reader = stays), in its own window AFTER the client ranked gates and testingmap's
  checks; those Shared modules are audit-server's for the move; Tests.Maps["TidewaterPlaza.spec"] returns to
  audit-server once testingmap is done.
- 11-13 22:0xZ audit-lobby-ui's perf window LIVE (30 scripts, 975 specs / 0 failed; after capture taken in a degraded
  Studio, so a fair re-capture goes in the lead's final pass on a fresh Studio). The Gamemode Selector build then hunked
  LobbyController, GamemodesController and MatchmakingController on top of those after-checksums: ROLLBACK ORDER = the
  Gamemode Selector's rollback FIRST, then audit-lobby-ui's (all-or-none, gated on its after-checksums).
  Studio degraded (8 GB Mac, swap 8.2 / 9.2 GB, Studio Lua heap 4.1 GB, 13 fps idle): the lead restarts Studio when the
  peer releases the lock (~22:15Z), then hands testingmap its window with the new studio id. No Studio calls meanwhile.
- 11-13 22:14Z Studio RESTARTED by the lead (lock 22:07:29-22:14:16Z; quit 22:08:49Z, reopened through the installer =
  Studio updated). NEW studio id 46e3ce5c-53af-4819-9b73-a81f2cce391e. Checked after the reopen: 2,026 scripts, the
  Gamemode Selector's four after-checksums match. testingmap has its window; everyone has the new id.

- 11-13 12:5xZ the user ACCEPTED the peer builds ("Yes, all accepted" to: "Are the weapon inspect, polish, Update List
  and R6 builds accepted, so their rollbacks can go?"). So: weapon inspect, first-person polish, third-person polish
  (+ camera view setting), Update List and Avatars R6 are no longer peer builds. Their files need no peer OK any more
  (still re-read the live source right before every edit, keep hunks minimal, record before / after checksums). The
  lead removes their 10 in-place rollback folders (WeaponInspect_Rollback, _Hud, _Settings, _Third, _Third2, _Wall,
  FpsPolish_Rollback, TpsPolish_Rollback, UpdateList_Rollback, AvatarR6_Rollback) after a backup and a labelled
  Version History save; their rollback.lua files no longer apply. The cross-session rollback order loses its
  weapon-inspect steps. `ServerStorage.AuditRollback` stays until the user accepts this audit batch. The user's LobbyHUD
  Missions Panel files (HudPolished / HudCorner / HudMissions / UI.LobbyScreen) were NOT part of this: still hands off.

- 11-13 12:33Z ROUND 4 ("what's left"): the user asked for the rest of the plan to be found and worked on in parallel
  chats. Every session's list and this round's rules are in `ROUND4.md` (read it first). Changes from the rules below:
  a short measurement / check playtest is now allowed for any session under BOTH locks (`.studio_lock` and
  `.playtest_lock`, at most 15 min, stop Play and release at once); a fifth session, **testingmap** ("TestingMap
  overlap fixes"), owns `ServerStorage.Maps.TestingMap` and `Tests.Maps["TidewaterPlaza.spec"]` for this round.
  State at the start: full suite 8880 passed / 2 failed (the UiFx real-time button specs, Studio in the background) /
  95 skipped; the [AUDSUM] checksum pass found every session's after-copy LIVE (server 196, gameplay 34, hud 41,
  lobby 57, lead 3; the 10 later edits at their recorded checksums).

- 11-13 03:46Z shared #3 is LIVE (D4 done). OVERNIGHT LOCK PROTOCOL for the Modular / rules / scale windows (no lead
  hand-offs needed): when your batch is ready, try `mkdir reference/audit_cleanup/.studio_lock` every 10–20 s (write
  the owner file: who, what, until when); hold it at most 15 min per window; release with `rm -r` the moment you're done;
  after releasing, wait 2 min before trying again so the others get a turn. Never take .playtest_lock or start Play.
  When ALL your Modular + rules/scale items are live (or skipped with a reason), message the lead
  "<name>: all done" with your counts; the lead then runs the full suite and the final playtest.

- 11-13 03:47Z, the user (going to bed): "after these are done keep going through the list", then: "Weapons and
  Abilities: just skip it, we'll do it later on". So the Target weapons and abilities line-up is OUT of this run; the
  run ends with the full suite, the final playtest and the write-up. The user also gave blanket permission: where we'd
  ask, we pick the recommended option (DECISIONS_OVERNIGHT.md). Work runs unattended overnight: the
  Mac stays on (lead's caffeinate until ~12:45Z), Studio stays open; never quit Studio or start a playtest yourself.

- 11-13 03:46Z, the user: the final playtest runs LAST, after "Modular, fast, tested" (MODULAR.md) and "Team rules +
  matchmaking prep" (RULES_AND_SCALE.md) are live; the weapon line-up is a separate project later. Studio order now:
  audit-server window 3 (shared #3) → audit-lobby-ui (BalanceFull) → Modular / rules / scale windows one at a time in the
  order the lead announces → lead: full suite + stale specs → lead: final playtest.

- 11-13 03:29Z: the lead restarted Studio (new id 92e99a15-…, swap 14.4 → 8.7 GB); every after-copy verified LIVE
  (server 80, gameplay 34, hud 34, lobby 41, lead 3). Queue: the user's LobbyHUD session (on-screen check, ~10 min)
  → audit-server window 3 (shared #3 move) → audit-lobby-ui (BalanceFull line) → lead: final playtest, full suite.

- 22:26Z MEMORY: Studio holds 14 GB (13 GB swapped) and swap files cut the disk to 13 GB free. After audit-server's
  window 2 and audit-lobby-ui's D5 (minimal spec runs only), ALL Studio work pauses until the user restarts Studio.
  Then: audit-server window 3 (shared #3 move) → lead: final playtest (Studio in front), then the full suite.

- 21:35Z: audit-server's first window is done (batches A–F live). Queue now: audit-lobby-ui (batch H) → audit-hud-ui
  (second batch) → audit-gameplay (Medium batch) → lead (~5 min: verify + remove the old Shared.Config.SecurityConfig)
  → audit-server 2 (StoreService Lows) → audit-lobby-ui 2 (D5 odds) → lead: final playtest, then the full suite.

- 14:27Z the Mac slept on battery and Studio closed (recovery copy at 14:39Z shows every push up to then). When the
  user reopens WIP the lead sends "Studio back" with the new id and takes the lock first (~3 min: re-verify every
  reported push against the live place). Then the lock goes in this ORDER, each window about 15 min, each session
  re-checking its own live checksums first: 1. audit-server (match-flow Highs, fix 10, D2–D5), 2. audit-lobby-ui
  (its interrupted batch), 3. audit-hud-ui (second batch), 4. audit-gameplay (Medium batch + TestingMap check).
  Lock waiters: only take the lock when the session before you in this order has released it (or said it passes).

- 13:38Z: the polish builds' playtests and the lead's baseline playtest are DONE; weapon inspect sent "done" (its files
  still need its OK per hunk, but nothing is frozen by playtests). Lock order now: audit-hud-ui (13:38Z, ~15–20 min),
  then the LEAD (~15 min: backups, labelled save, removals), then everyone as usual, one at a time.

### Earlier (kept for the record)

- 12:33Z "First-person FPS polish" playtest (~5 min, holds `.playtest_lock` + our `.studio_lock`), then
  "Third-person shooter polish" (~10–15 min), then the LEAD's baseline playtest (PerfProbe "before" numbers for
  audit-hud-ui). Edit-mode calls fail while Studio is in Play: read, prepare hunks, wait.
- `UIController.MatchHud` and the match-HUD binders stay frozen until the weapon-inspect session says its queued
  playtests are done (~13:15Z); the lead forwards that "done".
- A fix that spans several scripts lands all at once in one Edit window: never leave the place half-changed when a
  playtest may start (check `.playtest_lock` first).

## Definition of done (per finding)

Each finding ends as one of: **fixed** (with the spec that would fail without the fix, where a spec is practical),
**already fixed / not a bug** (say what you checked), **skip** (owner pick / decision / needs a device or a real
server), or **for the lead** (removal, cross-owner). High first, then Medium, then Low; Lows that are only style,
headers or "long file" notes are "skip: note only". Every changed script keeps `--!strict` and compiles
(`loadstring` check before the edit lands). Your filtered specs pass, plus the existing specs of every script you touched.

## Report to the lead (SendMessage to "Bug fix and cleanup", and at the top of your CHANGES.md)

Counts (fixed / skip / for the lead), each High finding's outcome in one line, every script changed with before → after
checksum, specs added and their results, cross-owner requests, and the live checks you could not do from Edit mode.
Message the lead when you finish each severity tier, when blocked, and before any edit to a peer's file.

- 11-14 00:57Z ROUND 4 + 5 DONE. The lead's final pass: Studio restarted (new id f5befaa2-27c0-4fe1-844c-a13b7132aa41), 10 accepted rollback folders removed after a backup (v1731), full suite 9,244 / 0 / 95, [AUDSUM] 1,971 scripts all explained (lead/compare_final.txt), one full playtest + audit-server's probe. Progress page republished (338 of 379 done, 0 in progress). Every chat idle; nothing published. Next steps are the user's (RELEASE_CHECKLIST.md).
- 11-14 ~02:2xZ ROUNDS 7 + 8 (ROUND7.md, ROUND8.md; the user: "do everything that is left. You have my permission on
  what needs to be done"). New chats (shared folder, no worktrees, same lock queue): "Plan the target weapons and
  abilities line-up" (local_ff3719a8-..., read-only in Studio, plan only), "Dead code scan" (local_690c617e-...,
  lead-type removals, backup first), "Soft shutdown on update day" (local_7d645090-..., owns ShutdownChain + a new
  SoftShutdown module this round; Bootstrap hunks via audit-server), "Own particle textures" (local_2c4608bb-...,
  owns the shared #41 ShotVfxConfig lines this round; audit-gameplay reviews). Existing chats: audit-server (10v10
  budget, QuirkFixes A/B, region-first matching, noclip check), audit-gameplay (UpdateLog sample number, texture
  review), audit-hud-ui (leave queue first, round 7 phone items, then hud #10), audit-lobby-ui (round 7 phone items).
  The lead's final pass runs after everyone reports.
