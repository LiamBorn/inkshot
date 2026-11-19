# audit-server — CHANGES (2026-11-12; window 1 21:11–21:35Z, window 2 22:25–22:29Z; window 3 03:41–03:46Z on 11-13 = shared #3)

Session "Audit fixes: server (match, meta, data)". Records: `before/` (exact live copies taken before the first edit),
`after/` (live now), `specs/` (the 12 new Audit/Server specs), `tools/hunks/` + `tools/make_batch.py` +
`tools/make_batch_f.py` (every hunk, exact strings, `⇥` = tab), `rollback/` (see Rollback), `pulled_2112/` (the 7 old
specs pulled at 21:22Z for batch F). Checksum = `h = (h * 31 + byte) % 4294967296` over the whole Source.

## Modular (MODULAR.md, 11-13): LIVE in WIP (hold 04:22:51–04:27:22Z; not published)

**Result.** All items are done; nothing was skipped. One exception: shared#47c is kept (display content). Details:
- **M** went live at 04:25Z: 22 scripts plus RankedStoreNames and Modular.spec. **M2** went live at 04:26Z: 6 scripts
  plus RigAccess and ModularPhases.spec.
- Every live checksum equalled the after column below. `after/` holds those copies, checked against the live byte
  count and checksum the push reported.
- Precheck: all 27 bases matched live. A live grep of 1966 scripts found no hook callers outside the five services
  and no readers of the moved ranked names (only DataConfig, ShopView and `deps.KeyPrefix` matched).
- Specs (the lead's trimmed list): 406 passed, 0 failed, 6 skipped.
  - Audit/Server 65; Weapons/InspectServer 28; Weapons/OriginLead 12; Bombs/GrenadeCooldown 8;
    Squid/SquidValidation 20; Movement/MovementValidator 24; Weapons/AdminWeaponPowers 22; Specials 49 (2 skipped);
    Ranked 92 (1); Avatars 86 (1).
  - Weapons/Integration WeaponLive and ArsenalLive skip in Edit mode (1 each).
- Told after the push: audit-lobby-ui (CrateConfig live), audit-hud-ui (part 2 live; the FinalLayout switch waits
  for weapon inspect's sign-off), audit-gameplay (the phase copies), the lead.

`tools/make_batch_m.py` builds two all-or-none batches. Each job was checked offline against its base and had to match
exactly once. Staged copies are in `staged_m/` and `staged_m2/`; the batch files are `batch_M_modular.lua` and
`batch_M2_modular.lua` in the scratchpad.
- **M:** 22 scripts plus 2 new modules.
- **M2:** 6 scripts plus 2 new modules, on top of M. Its gates are live since audit-gameplay's window at 04:0xZ:
  - MatchPhases 533048212 with `IsUnderway`;
  - Types.Keys 2950668167 with `PlayerAttributes.CanPickR15`.
Behaviour stays the same everywhere except three changes, all intended:
- a missing Environment method logs at Error, once per method;
- the spec hooks error outside Studio;
- a new player attribute, CanPickR15.

| Item | Change | Script: before → after (staged) |
|---|---|---|
| server_match#35 | MatchMachine reads `RewardPolicy.UnrewardedSources` (was a hand copy). Environment logs a missing service method with `log:Error` (Log.Error never throws; once per method, as before) | MatchMachine 1032605901 → 3185657689; Environment 422017988 → 278586903 |
| "constants twice on the server" L1 | the admin command groups: `Registry.GroupOrder` (ordered, frozen); Commands/help reads it | Registry 4243201420 → 2447883943; help 3181671621 → 1161418200 |
| L2 | the spawn strategies: `SpawnModel.Strategies`; ModeValidator reads it | SpawnModel 3093415079 → 3666920510; ModeValidator 2677990758 → 2432767971 |
| L3 | the never-retried DataStore codes plus the test: `DataService.Util.isRetryable`; ProfileManager and ItemExists use it | Util 2010015523 → 2637467274; ProfileManager 1926227575 → 876009871; ItemExists 3572817788 → 3076865927 |
| L4 | the 8 legacy accessory properties: `AssetVetting.LegacyAccessoryProperties`; AvatarPool reads it | AssetVetting 3676858133 → 1699766199; AvatarPool 1393478389 → 941170802 |
| phase set (4 copies; M2) | {Loading, Intro, Playing, FinalPhase} → `MatchPhases.IsUnderway` (audit-gameplay's). RotationMachine's JOINABLE_PHASES (no Loading) is not a copy and stays | MatchmakingService 2843789877 → 4031160517; MatchPlaceReceiver 315304997 → 2873451427; LeaveRules 2430131284 → 1996098212; RotationMachine 155810052 → 1153202481 |
| server_match#39 | `player:GetAttribute(Keys.PlayerAttributes.CombatantId)` | MatchmakingService 3799202166 → 2843789877 |
| server_match#54 | 18 spec hooks start with `assert(RunService:IsStudio(), …)`: Bomb 5, Special 5, Bot `_SetGoal`, Weapon 6 (with `_SetAmmo` and `SetLatencyOverride`), Projectile `_SetDamageSink`. RefillAmmo and Infinite Ink (keepLoaded) call a new local `setAmmo`; ClearLock does recordFor + setLock itself. Left free because live code calls them: Projectile `_CancelInFlight`, Special `_AdminRefill`, BotService's admin / DevBridge setters | BombService 2017927102 → 589835225; SpecialService 1317581927 → 1036217288; BotService 3324594245 → 118444804; WeaponService 189163559 → 4197083377; ProjectileService 120805634 → 865124768 |
| client_ui_meta#34 (audit-lobby-ui's ask) | every crate gets `Icon` and `Rarity` (type and builder too). audit-lobby-ui switches its copies after the live checksum | CrateConfig 3158166577 → 633672226 |
| shared#47 (a) | the ranked DataStore names and key prefixes leave the replicated RankedConfig for the new server-only `RankedService.RankedStoreNames` (604 B, 4146766165; same values) | RankedConfig 1214300178 → 792681990; RankedService 1619415198 → 1333800167; Ranked.Structure.spec 1465725309 → 3027427469 |
| shared#47 (b; M2) | new server-only `AvatarService.RigAccess` (1368 B, 421727377): its own list plus AvatarConfig's ids. AvatarService builds bodies with it and publishes `CanPickR15` at join and on every IsAdmin change. **Held (lead, 04:1xZ):** FinalLayout's switch to the attribute (weapon inspect's file) waits for that build's sign-off and my "part 2 live"; audit-hud-ui has it prepared (2633557442 → 1595043086). Until then the R15 list stays client-readable in AvatarConfig (empty today; one comment added) | AvatarService 1281278839 → 56148068; AvatarConfig 3597220761 → 1569252104 |
| shared#47 (c) | LoadingScreen.V2 `V2.Devs`: **kept** (audit-gameplay). It is display content: the screen shows a dev's avatar to every player, and nothing compares the viewer with those ids | — |
| shared#46 (audit-gameplay's offer) | MovementValidator `export type Form = RigContract.Form` | MovementValidator 2327316905 → 4141288668 |
| specs | `Audit/Server/Modular.spec` (7766 B, 2793304000) pins M; `Audit/Server/ModularPhases.spec` (3140 B, 2764937569) pins M2 | new |

**Rollback:** `rollback/` has been rebuilt from the live after-copies (`make_rollback.py --modular --rules`, 11-13
05:5xZ): 142 jobs in 11 parts. They cover everything through Modular, rules R1–R3 and decisions D1–D6, and every
reverse returns the original byte for byte. A module this session created and a later decision edited
(RankedStoreNames, PurchaseLog.spec) goes back to its created text. Run `rollback_1..11.lua`, then `rollback_run.lua`;
it is still all or none. The new modules (RankedStoreNames, RigAccess, ShutdownNotice, RequestMeter, RobloxEvents,
Commands/budgets, Roles, RankedProfile) and the specs stay (no deletions); the run lists them.

## Rules + scale (RULES_AND_SCALE.md, 11-13): DONE (every item live, or confirmed / left with a reason)

| Item | Status | Records |
|---|---|---|
| Guard spec "server-only numbers stay on the server" | **LIVE** (hold R1, 04:32:09–04:33:07Z). New `Audit/Server/ServerOnly.spec` (3791 B, 100721762), 3 passed / 0 failed. It checks: no SecurityConfig anywhere under ReplicatedStorage; ValidationConfig / RankedStoreNames / RigAccess not in Shared.Config and present under their server service; no ValidationConfig field back in its Shared home (SpeedWindow and IntervalTolerance are allowed aliases); MeleeConfig.Server and NetworkConfig.MaxMuzzleOffset gone; the ranked store names out of RankedConfig | `specs/ServerOnly.spec.lua`, `tools/r_specs.py`, `tools/make_batch_r.py` |
| server_match#54 pinned by a spec | **LIVE** (hold R1). New `Audit/Server/HooksStudioOnly.spec` (2792 B, 1324275147), 2 passed / 0 failed. It reads the five services' Source (skipped where Source can't be read): every hook's first line is the Studio-only assert, and RefillAmmo / Infinite Ink / ClearLock call no hook. The change itself is Modular M | `specs/HooksStudioOnly.spec.lua` |
| Update day (+ decision 11) | **LIVE** (hold R2, 04:36:35–04:37:24Z). Bootstrap 4134311914 → 1802670811: `BindToClose(function(reason)` sends the admin banner (Notify "AdminAnnouncement") on DeveloperUpdate / DeveloperShutdown, wrapped in pcall, before `Loader.Stop`; DataService:Stop still flushes the saves. New `AdminService/ShutdownNotice` (1625 B, 1780619920) and `Audit/Server/ShutdownNotice.spec` (2471 B, 3190593197), 3 / 0. The spec confirms this Studio's Enum.CloseReason holds both names (the docs list Unknown, RobloxMaintenance, DeveloperShutdown, DeveloperUpdate, ServerEmpty, OutOfMemory, Moderation). Banner texts: "Server restarting for an update. Your progress is being saved." / "Server shutting down. …"; From "INKSHOT". **For the user:** no soft-shutdown teleport (not built). Live check owed: a real update day | `staged_r2/`, `tools/make_batch_r.py` |
| Knowing what happens + Budgets | **LIVE** (hold R3, 04:46:16–04:49:31Z). New server-only `AnalyticsService/RobloxEvents` (4987 B, 1750367605): Roblox AnalyticsService custom events QueueTime / MatchFill / TeleportFailed / Kick / SaveFailed. Ids, playlists, categories and numbers only; pcall'd; Studio only counts. New `AnalyticsService/RequestMeter` (4031 B, 3126910449): DataStore reads / writes and MemoryStore calls per minute, against the published limits (DataStore per server 60 + 40 × players read and write; MemoryStore per experience 1000 + 120 × users). New read-only admin command `budgets` (Tools, 1177 B, 2699029726). Hooks: QueueService:MarkFound 1635677037 → 3091900543 (one QueueTime per search; a requeue keeps EnqueuedAt); MatchPlaceReceiver → 3342543914 (MatchFill at match start); MatchmakingService → 1309310803 (retry, give-up, queue and solo launch failures); kicks in SecurityService 1199852354 → 565121721, AdminService 116010789 → 393807492 (Kick; Ban is counted only), ProfileManager 876009871 → 3047731580 (DataLoad; also SaveFailed for Failed / LockLost / other kinds) and TeleportWatch 1961897988 → 3324853829 (LobbyReturnFailed); SocialKit/Deployment 351702083 → 2741363491 (every map call is counted through a forwarding wrapper, Studio mock too); RobloxDataStore 2861625264 → 4160976360. New `Audit/Server/Telemetry.spec` (4601 B, 1417294584) 6 / 0; pins Admin/Catalog 7 / 0, Social/SocialKit 10 / 0. Not counted: the boot-failure kick in Bootstrap, and custom-lobby / reconnect teleports (they bypass TeleportWatch, server_match#37) | `tools/draft_r3_telemetry.py`, `staged_r3/` |
| Teleports retry + report | **Already so; failures are counted now (R3).** TeleportAdapter retries a failed TeleportAsync 3 times (1 s, 2 s). TeleportWatch retries queue / solo teleports up to 3 times (1 s after Failure, 5 s after Flooded) and shows "Teleport failed, retrying..." then "Couldn't join, searching again". Return to lobby and party trips retry every 5 s, with the rejoin kick at 60 s. **Left as is:** custom-lobby and reconnect teleports still bypass the watch (server_match#37). Routing them through it changes two flows that only a live 2-player test can check; listed for a later window | — |
| One queue per playlist? | **Confirmed, no change.** Live mode is LobbyAndMatch (QueueConfig:393): one MemoryStore sorted map `Queue_<QueueId>` per playlist (MemoryStoreQueuePool:3/146, sorted by EnqueuedAt), plus a Leases map (one matchmaker per playlist) and a Tickets map shared by all; Arcade playlists also get `OpenMatches_<QueueId>`. **Skill bands: none** for normal playlists (MatchFormer: oldest first, widening, then bots). Ranked uses rating windows that widen with wait (start 75, +4/s, max 600, anyone after 300 s) and stays closed | — |

## Overnight decisions (DECISIONS_OVERNIGHT.md rows 1–8, 11; the user's blanket permission, 11-13 03:47Z): rows 1, 2, 3, 5, 6, 7, 8, 11 LIVE; 4 docs only (why below)

| Row | Status | What changed (script: before → after) |
|---|---|---|
| 2: short / failed rounds (server_match#13) | **LIVE** (hold D5, 04:57:12–04:59:14Z) | `RewardPolicy` 3524495212 → 170759545 gets the switches `PayFailedMatches = false` and `MinRewardSeconds = 30`, plus `isFailedMatch` (a Draw with Winner.Reason "Error", per MatchMachine's contract), which `isNoRewardsMatch` checks first. ProgressionService and the quest / mission gates therefore skip failed matches. `Rewards` 4287882999 → 3760280503: a whole round under 30 s of play pays no base; partial rounds keep the config floor. One in-hold fix: the first version also overrode the config floor for partial rounds, which Data/Rewards "reads the floor from the config" caught. `MatchMachine` 3185657689 → 2327077559: Top-3 plate splats are 0 for a failed match. **Reversal, behind its switch:** Chat 49's "a whole round is never floored". `Data/Rewards.spec` 3219843833 → 2011154889 now pins the new rule (12 s pays no base, 30 s pays it all). New `Audit/Server/RoundRewards.spec` (1934 B, 2309742631) 3 / 0; Data/Rewards 27 / 0; Data/Progression 12 / 0. **Watch in the full suite:** specs that pay a whole round of a match shorter than 30 s |
| 3: friend ids on bots (server_meta#14) | **LIVE** (hold D4, 04:53:37–04:55:01Z) | `AvatarConfig.HideFriendIds = true` (1569252104 → 4043449333). `AvatarService` 56148068 → 1284030805: when a bot wears a friend's look, its AvatarUserId record attribute stays unset, so clients show the placeholder headshot (every reader already falls back to it). GetLook keeps the id server-side. The template's Source "Friend" still replicates; it does not say whose look it is. Specs: Avatars/Integration/AvatarService 1905139 → 482666493 and Identity/Integration/IdentityLive 3211987664 → 2316834311 read the id from GetLook (both run only in a playtest) |
| 4: reserved-server API (server_match#7) | **Docs checked; new path NOT built** | The Creator Hub (read 11-13) marks `ReserveServer` and `ReserveServerAsync` Deprecated ("should not be used for new work"); `TeleportToPrivateServer` too. The recommended path is `TeleportAsync` with `TeleportOptions.ReservedServerId` (a `HttpService:GenerateGUID` id). Today's flow still works. Why it isn't built: our match records, reconnect and open matches are keyed by the destination's `game.PrivateServerId` and use access codes. The docs don't say what PrivateServerId a ReservedServerId server sees, so a switch could not be tested here. Plan: carry the id in TeleportData and key records by it, behind `QueueConfig.Matchmaking.ReserveFlow`, then switch only after a live 2-server test |
| 7: custom lobbies vs the rotation (server_match#10) | **LIVE** (hold D4) | `MatchmakingService` 1309310803 → 512187599: the rotation refuses custom-lobby actions only for in-server launches. With reserved-server launches, only a player still deployed in this server's round is refused Create / Join / Start ("InRound", like a queue search). Rotation/Integration/RotationLive pins the deployed case (it runs only in a playtest) |
| 8 (data): #19 shutdown saves, #22 backups, #20, #23 | **#19 and #22 LIVE** (hold D4) | `DataConfig` 967757140 → 310223938 gets `ShutdownRetry = { Attempts = 2, BaseDelay = 1, MaxDelay = 1, BudgetWait = 2 }` and `MigrationBackupKeepDays = 30`. `ProfileManager` 3047731580 → 904748877: `_call` takes an optional policy (shutdown saves use it, about 6 s worst case instead of about 65 s); `_haveBudget` takes a max wait; new `ProfileManager.expireBackup` drops a MigrationBackup older than 30 days on save and stamps one with no time. New `Audit/Server/DataSafety.spec` (3243 B, 2335680740) 3 / 0; Data/SaveRetry 10 / 0, Data/SessionLock 13 / 0. **#20 (one shared item-exists key): note only.** Sharding needs every old server gone first, and each shard must start from the old key's serial counts. **#23 (gift tokens hold the receiver's UserId): note for the erasure runbook.** A GDPR request for user X must also search other players' GiftTokens / PendingGift `RecipientUserId` |
| 11: update day | **LIVE** (rules + scale hold R2) | See "Rules + scale". The soft-shutdown teleport is not built (a decision for the user) |
| 1: purchase log (server_meta#5) | **LIVE** (hold D1, ~05:02–05:08:20Z): **profile schema v14** | Changes:<br>• `Migrations` 3968465937 → 855977529: a version-only step `v13ToV14`.<br>• `ProfileSchema` 2324689596 → 4028509899: a server-only `PurchaseLog` of rows { At, PurchaseId, ProductId, Robux, Kind, Id, Grant }, capped at MaxReceipts (200). Reconcile makes a missing log {} with no repair and drops unreadable rows; validate checks it strictly; `toView` never carries it.<br>• `StoreService.Store` 1610236438 → 3574222327: new `Store.logPurchase`, called inside the buyer's own update on every grant path (bundle buy / gift, coin pack, gem pack / deal, pack / deal gift token or refund), with Robux = the receipt's CurrencySpent. A recipient's "gift:" receipt gets no row. Store is a Shop v2 peer file; it was edited from its live checksum.<br>• `resetdata` 1623158429 → 535046508: keeps the log.<br>• Specs moved 13 → 14: Migrations.spec (plus a v13 → v14 block), ProfileSchema, RecentMatches, WearSkin, Shop/StorePacks; `Audit/Server/ResetData` (PAID + PurchaseLog).<br>• New `Audit/Server/PurchaseLog.spec` (11569 B, 204537816).<br>Results: PurchaseLog 7 / 0, ResetData 5 / 0, Data/Migrations 71 / 0, Data/ProfileSchema 21 / 0, RecentMatches 10 / 0, WearSkin 12 / 0, Shop/StorePacks 15 / 0.<br>**After publishing:** a server still on v13 refuses migrated profiles ("Please rejoin"), as with every bump |
| 5: admin roles (server_meta#13) | **LIVE** (hold D2, 05:10:29–05:13:23Z) | Changes:<br>• `AdminConfig` 2105177806 → 2002461787: `Members` (both developers are **Owner** = every command, exactly as before), `DefaultRole = "Helper"`, `Roles` (Owner All; Moderator: Movement / Players / Match / Tools / ViewData / Kick / Ban / Economy; Helper: Tools / ViewData; these contents are placeholders for the user to adjust), `Capabilities` per command (an unlisted one needs its Group), `EconomyDaily` (Coins 100k, Xp 100k, Crates 50, Items 50, Levels 20, Quests 20).<br>• New pure `AdminService/Roles` (12918 B, 1346014724).<br>• `Dispatcher` 4292099644 → 3144155916: the role check right after the admin-list check, confirm also for non-Owner Economy commands, and the daily cost taken right before Run and given back on failure.<br>• `AdminService` 393807492 → 2591803507: roles from AdminConfig; a catalog per role (Owners get the same cached table); spec runtimes with their own Admins make everyone Owner.<br>• Daily totals are per server, in memory (no profile field).<br>• New `Audit/Server/AdminRoles.spec` (13076 B, 3766341617).<br>Results: 8 / 0; Admin/AdminService 34 / 0, Hooks 11 / 0, FailClosed 3 / 0, Admins 7 / 0. Not tested with a non-Owner client |
| 6: profile-backed ranked record (server_match#2 + shared#38, the proper fix) | **LIVE** (hold D6, 05:45:03–05:52:01Z): **profile schema v15**; ranked **stays closed** | Changes:<br>• `Migrations` 855977529 → 342142409: a version-only step `v14ToV15`.<br>• `ProfileSchema` 4028509899 → 3476784778: a server-only `Ranked` field (the RankedService/RankedRecord record), absent until the first ranked match. Reconcile keeps it absent with no repair, normalises a stored record with RankedRecord.reconcile and drops anything else; validate checks it strictly; `toView` never carries it.<br>• `resetdata` 1300992856 (from 535046508): keeps it (earned rank, rating, abandon lockouts).<br>• `RankedConfig` 792681990 → 3419598432: `Storage.UseProfile = true`. `UseDataStores` **stays false**, so every server keeps the in-memory sandbox and live servers still refuse ranked (QueueRules + the join filter), exactly as before.<br>• `RankedStoreNames` 4146766165 → 1440599412: `ProfileInboxPrefix = "RankedInbox_"`. `RankedStore` 3303593289 → 3058749146: Kind "Profile".<br>• New `RankedService/RankedProfile` (14940 B, 3828463226): `storeKind` (Mock / Profile / DataStore), the "Profile" store backend (the loaded, saveable profile's Ranked through DataService:Update; it errors, never returns nil, when that profile is not loaded here) and the ranked inbox (key `RankedInbox_<UserId>` in the profile store, like GiftInbox: one entry per MatchId, at most 50; claimed with RankedRecord.applyMatch, whose MatchId check is kept; the profile is saved before the entries are removed; an unreadable or newer inbox is never overwritten).<br>• `RankedService` 1333800167 → 2708879468: `createStore` asks storeKind; a result for a player whose profile is not loaded here goes to their inbox; loading a record claims the inbox first; DataService.ProfileLoaded loads the record; the ladder stays in memory (no OrderedDataStore). All of it is dormant while UseDataStores is false.<br>• Specs moved 14 → 15: Migrations.spec (plus a v14 → v15 block), ProfileSchema, RecentMatches, WearSkin, Shop/StorePacks, Audit/Server/PurchaseLog, Audit/Server/ResetData (Ranked listed as kept).<br>• New `Audit/Server/RankedProfile.spec` (16337 B, 3143972444).<br>Results (12 pinned runs, 166 / 0): RankedProfile 7 / 0, Data/Migrations 73 / 0, Data/ProfileSchema 21 / 0, Data/SingleStore 3 / 0, Audit/Server/RankedQueue 3 / 0, Ranked/Storage 6 / 0, Ranked/Structure 4 / 0, ResetData 5 / 0, RecentMatches 10 / 0, WearSkin 12 / 0, Shop/StorePacks 15 / 0, PurchaseLog 7 / 0.<br>**After publishing:** a server still on v14 refuses v15 profiles ("Please rejoin"), as with every bump. **To open ranked later:** set `RankedConfig.Storage.UseDataStores = true` (UseProfile is already on) only after a live 2-player test: a ranked match, a leave mid-match (the inbox path) and a rejoin on another server |
| 8 (movement): server_match #19 #22 #23 | **LIVE** (hold D3, ~05:15–05:18:13Z); each fix behind its own switch, all **ON in WIP** | Changes:<br>• `MovementValidator` 4141288668 → 2660607478:<br>&nbsp;&nbsp;– #19: a spawn remembers its point; inside the spawn grace, a move past the budget for the whole time since the spawn is a Medium Movement.Teleport and is pulled back to that point. Scripted states, exemptions and a jump-pad arc that fits the budget move the point along; GrantGrace drops it.<br>&nbsp;&nbsp;– #22: the second flight report without touching the ground pulls back to the last grounded position. Bots are never pulled back.<br>• `SecurityService.ValidationConfig` 4233862557 → 269411899: `Movement.GracePullBack` and `Movement.FlightPullBack` = true.<br>• #23: `RespawnModel` 2500724111 → 297805611 (switch `CANCEL_ABANDONED_SPAWNS = true`), `RespawnService.Adapter` 3782382376 → 796275705 and `CharacterService` 279581594 → 2064793918 (new `CharacterService:CancelSpawn`). A spawn flight abandoned by a death cancels its spawn: a player's late character is removed instead of attached, and they stay Dead until the scheduled respawn.<br>• New `Audit/Server/MovementPullBacks.spec` (12721 B, 2145092419).<br>Results: 9 / 0; Movement/MovementValidator 24 / 0, LagStalls 10 / 0, Squid/SquidValidation 20 / 0, Damage/RespawnModel 28 / 0, Audit/Server/MatchRules 6 / 0.<br>**Final playtest bot duel:** look for "from the spawn point: pulled back" on honest spawns (a possible false positive if a client's first replicated position isn't the server's spawn point). The removal side of #23 needs a live check |

## Dead specs (DEAD_SPECS.md "audit-server", 11-13): 11 candidates, all false positives, no spec changed

Every flagged name is made at runtime, by the code under test or by the spec itself. No case was repointed or deleted,
and no live check was weakened. Only one line needed Studio (lock 06:10:28–06:10:59Z, read-only; the non-Archivable
edit helper was reinstalled after the 05:59Z restart). No spec was run, because none changed.

| Spec :: flagged names | Outcome |
|---|---|
| Match.MapManager :: Piece1, TemplateStash | Runtime. `makeMap` names its parts "Piece" .. index, and MapManager makes the TemplateStash folder under the fake stash |
| Match.Integration.MapsAndTeams :: Baseplate, TemplateStash | **Checked in Studio; live, no change.** The saved place still has `Workspace.SpawnLocation` (the only SpawnLocation anywhere), so in a playtest MapManager moves it into a new `ServerStorage.TemplateStash` on the first load. A draft that removed "the stash exists" was dropped unpushed. There is no Baseplate anywhere, so the two `Workspace.Baseplate` toBeNil checks pass and stay as guards |
| Match.Integration.MatchFollowupsLive :: ActiveMap | Runtime (MapService's `Keys.Instances.ActiveMap`) |
| Damage.Integration.SpawnFlow :: TemplateStash | Runtime (see MapsAndTeams). Its "away from the template SpawnLocation" check sits behind `if stash ~= nil` and runs, because the template exists |
| Modes.CaptureTheFlag.Integration.CaptureTheFlagLive :: ActiveMap, ObjectiveRuntime | Runtime (MapService; ObjectiveService's `RUNTIME_FOLDER = "ObjectiveRuntime"`, confirmed in the live source) |
| Avatars.TemplateBuilder :: UpperTorso, HumanoidRootPart | Runtime (`Mannequin.build()`, whose live source names UpperTorso). An Edit-mode spec, green in the lead's suite |
| Avatars.AvatarRigR6 :: Left Arm | Built by the spec (`part("Left Arm", …)`) |
| Weapons.Integration.WeaponDiagnostics / WeaponLive / Archetypes.Integration.ArchetypesLive :: HumanoidRootPart | Runtime (live characters; each read is behind `if character ~= nil`) |
| Admin.NameTags :: DisplayName, UserName | Runtime (labels built by `AdminController.NameTags`, confirmed in the live source). An Edit-mode spec, green in the lead's suite |

Seven of these are playtest-only integration specs (the MapsAndTeams, MatchFollowupsLive, SpawnFlow, CaptureTheFlagLive and
three Weapons specs). The Edit-mode suite skips them, so their names were checked against the code that makes them,
not by running them.

## Lows (the per-finding table's OPEN Lows, 11-13): LIVE in WIP (3 lock windows, not published)

The lead's order, most valuable first. Eight offline drafting agents (L1–L8), each with its own files, then this session
read every diff before anything reached Studio. Review changes:
- L2: "only roll forward" accepts at most one period ahead, so a corrupt far-future week or day is still redrawn.
- L6: CharacterService keeps only the #24 rename; the per-load spawn token is out (live check).
- L7: the CustomLobbyCore caller hunk was added, plus its pin.
- L8: the slosher carry is out (live check). ModeRegistry got its own sanity bounds instead of the custom-lobby caps,
  since the rotation's limit has been 500 and 250 before, so the ChaosMatch spec edit was dropped too.
- In window 3, LowsGameplay.spec's HitHistory duration was moved to the server-only ValidationConfig (shared#3), one
  spec hunk.

Before the push, a read-only window (06:38:19–06:38:38Z) confirmed all 50 target files byte-identical to the local
copies, and both `Async` names on Player. Window 2 also scanned every script for the old names: the only other caller is
the client's PartyController (a follow-up), and no spec fake broke.

| Window | Batches | Spec runs (only the new guard specs + the specs that pin the edited code) |
|---|---|---|
| 1, 07:16:55–07:24:41Z | L1–L4 | 21 runs, 314 passed / 0 failed |
| 2, 07:26:04–07:32:03Z | L5–L7 | 15 runs, 361 / 0 |
| 3, 07:32:30–07:35:28Z | L8 | 7 runs, 87 / 0 (LowsGameplay first failed to load; fixed in the window) |

**Counts:**
- 53 script edits (47 code / config, 6 existing specs), plus 8 new guard specs with 73 tests.
- 25 findings LIVE: match #24 #29 #31 #33 #36 #41 #42 #44 #48 #52; meta #15 #17 #18 #32 #33 #34 #35 #39 #40 #43 #44 #49
  #50 #51 #52. Five of them are LIVE in part.
- Left: match #50 (every part), and match #7 #17 #25 as the lead said.
- Parts left (each says why in its row): #36 code expiry, #42 slosher globs, meta #40 daily auto-pay, meta #50 `bots`
  setting, meta #52 build lanes.

**Rollback:** `rollback/` now has 168 jobs in 14 parts, and the drafts are in `make_rollback.py`'s LIVE_DRAFTS. There is
also an in-window undo per batch: `tools/make_undo.py` writes `undo_L*.lua` to the scratchpad, never needed.

| Batch | Scripts (before → after) |
|---|---|
| L1 (money / ownership) | MissionsService.MissionsCore 2527589990 → 1501042853; InventoryService.Inventory 1932886506 → 4272111688; CrateService.CrateCore 945445507 → 1656282736; ConsumableService.ConsumableCore 278652095 → 2903801168; ProgressionService.RewardPolicy 170759545 → 3368404551; ProgressionService.Progression 2014574951 → 2628811643; InventoryService.Arsenal 4145338034 → 3712205008; spec Inventory.ConsumableService.spec 3425040780 → 3781615503; spec Data.RecentMatches.spec 1538724889 → 817145645; spec Security.MatchSource.spec 953452992 → 1009199771; spec Quests.QuestService.spec 613516744 → 2547463963; spec Data.Integration.DataFlow.spec 1645118924 → 2728905877; new `Audit/Server/LowsMoney` 347932008 |
| L2 (data retry / periods) | DataService.Util 2637467274 → 209360269; DataService.DataConfig 310223938 → 2757981315; DataService.ProfileManager 904748877 → 903393488; DataService.ItemExists 3076865927 → 490113495; QuestService.QuestTracker 1954365814 → 2922133254; Shared.Missions.MissionsRules 2914574301 → 3739079822; new `Audit/Server/LowsData` 337747777 |
| L3 (admin, leaks, shutdown) | QuestService 3080298527 → 2687453065; AdminDashboardService 1519994362 → 1179085354; AdminService 2591803507 → 1193790881; DataService 3177268435 → 178972332; AdminService.Commands.shutdown 1967563374 → 3491863918; LobbyPlateService 3361127007 → 106908402; new `Audit/Server/LowsAdmin` 2547944334 |
| L4 (avatar leaks) | AvatarService 1284030805 → 2838181057; AvatarService.FriendSource 1908617572 → 2389079537; AvatarService.AssetVetting 1699766199 → 236673353; Shared.Config.AvatarConfig 4043449333 → 4159887531; new `Audit/Server/LowsAvatar` 2059974911 |
| L5 (match teardown) | MatchService.MatchMachine 2327077559 → 270200021; BombService 589835225 → 2756854562; SpecialService 1036217288 → 103664036; SpecialService.Motion 1983704246 → 1636542585; RotationService.RotationMachine 1153202481 → 3476541350; new `Audit/Server/LowsMatch` 4000913496 |
| L6 (social, Async names) | CharacterService 2064793918 → 3608892005; RotationService.FriendLinks 3917054695 → 3981375102; PartyService 1025691737 → 1613913884; PartyService.PartyCore 1310755652 → 3759084752; PartyService.SocialKit.PartyTrips 627601837 → 3433660171; spec Rotation.FriendLinks.spec 2395833846 → 1957821475; new `Audit/Server/LowsSocial` 951815183 |
| L7 (queue, codes, super jump) | MatchmakingService.CodeRegistry 2426359592 → 4020054566; MatchmakingService.Launcher 3608397026 → 774996181; QueueService.QueueCore 2075977571 → 774010967; QueueService.MemoryStoreQueuePool 1428289800 → 1265989616; MatchmakingService.OpenMatches 2124076309 → 3407574016; SuperJumpService.SuperJumpModel 3114318120 → 2107395774; SuperJumpService.Adapter 612294267 → 2254571987; MatchmakingService.CustomLobbyCore 1581908337 → 1772644289; new `Audit/Server/LowsQueue` 3662101209 |
| L8 (modes, weapons) | ObjectiveService 3752636716 → 1293427938; ModeService.ModeRegistry 4194477908 → 3812304760; Modes.DuelMode 1926994628 → 2885242842; TeamService.TeamManager 1318726813 → 1976217376; WeaponService 4197083377 → 2114639296; WeaponService.Archetypes.Roller 748772731 → 2123185326; new `Audit/Server/LowsGameplay` 2756010577 |

**Live checks owed (playtest / live):**
- The CharacterService Async load: every spawn.
- `IsFriendsWithAsync`.
- The flag drop cooldown and the resolved-Charge echo.
- The bomb snapshot loop and a special whose Start throws.
- Recovery after a step error, which now respawns everyone on a fresh lobby map under the default policy.
- OpenMatches paging on a real MemoryStore.
- A friend avatar failing and coming back.
- The admin `shutdown` save request on a real server.

**Follow-ups (not mine):**
- The client PartyController still calls `IsFriendsWith`.
- The client has no message for the new party refusal `TargetLoading`.

## Round 4 (ROUND4.md "audit-server", 11-13 afternoon): items 1–5 LIVE in WIP (not published); 6 + 7 run in the lead's final-pass loop (11-14 00:xxZ)

**Items 6 + 7 (first try, not run):** Studio was not running when the check playtest window opened (14:57Z). The Mac
slept 14:17–14:56Z and RobloxStudio had quit. Both locks were taken at 14:56:36Z and released at 14:57:25Z with no Play
started. The probe is ready in `playtest_r4/` (README: steps and expected results). It covers, in one Play of
about 5 minutes:
- #25 flag cost, measured with PerfProbe;
- the drop-request cooldown;
- a special whose Start throws;
- recovery after a step error;
- the spawn Async load;
- a SplatPayout smoke test.

**Items 6 + 7, results (the lead ran the probe in its final-pass loop as a real Script in the Play server; reported 11-14
~00:4xZ; full results in the lead's final-pass notes):**
- **#25 flag cost: closed with these numbers, no weld.** No carrier: 19.62 µs mean per call (359 calls in 6 s). One
  flag carried: 22.36 µs (361 calls). The difference is negligible.
- **Drop-request cooldown:** Carried at 0.00 s, Dropped at 1.78 s. The first request (0.12 s after the pickup) was
  refused, and the second (1.72 s) dropped the flag: the cooldown works as built.
- **A special whose Start throws:** TidalSlam on Bot 12. SubmitUse answered true / false / StartFailed. Afterwards no
  special was active, charge was 1.00 (refunded), state 1, the bot not anchored, and Start was restored.
- **SplatPayout to the killer's client:** Role Killer, Lines [Splat "Eliminated" 5], KillerStreak 1, FirstSplat true,
  Total 5.
- **Spawn Async load:** 2 spawns, with no LoadCharacter failure in the logs.
- **Recovery after a step error: not exercised live.** The probe's own guard skipped it ("the environment cannot change
  while a match is running": Studio's rotation round was already playing), so it stays covered by its spec only.

The lead's seven items. Each pick is a row R4-n in DECISIONS_OVERNIGHT.md. Every draft was checked offline
(`tools/check_draft.py`: each hunk matches once, the after text compiles) and had an in-window undo
(`tools/make_undo.py` → `undo_R4*.lua` in the scratchpad, never needed).

| Window | Batches | Spec runs (the new specs + the specs that pin the edited code) |
|---|---|---|
| A, 13:23:15–13:33:05Z | R4E, R4A, R4C, R4D | 22 runs, 442 passed / 0 failed; all 14 touched scripts compile |
| B, 13:43:57–13:50:50Z | R4B, R4F | 10 runs, 153 / 0; all 6 touched scripts compile; the rollback's 2 hand jobs dry-run OK |

| Batch | Item | Scripts (before → after) |
|---|---|---|
| R4E | 4: "TEST BUNDLE" → "KOI SKIN BUNDLE" | Shared.Config.BundleCatalog 238763190 → 4125122377 (DisplayName only; the Id `TestBundle` stays); spec Lobby.WeaponsModel.spec 3415055618 → 2065361253; spec Lobby.WeaponsFinalModel.spec 2164916106 → 4261987687 (audit-lobby-ui's specs, edited with the lead's OK; checksums sent to audit-lobby-ui 13:3xZ) |
| R4A | 1: server_match #17 | RankedService 2708879468 → 1038178322; new RankedService.RankedStop 1860654421; new `Audit/Server/RankedStop` 265903666 (10 tests) |
| R4C | 3: client_ui_hud #13, server half | MatchService.MatchMachine 270200021 → 3537311669; new `Audit/Server/SplatPayout` 3791573361 (10 tests). The Remotes entry and its types are audit-gameplay's (Shared.Networking.Remotes 1139142280, Types.Net 1966845973, its spec Audit/Gameplay/SplatPayoutSchema) |
| R4D | 5: #36 and meta #40 | MatchmakingService.CodeRegistry 4020054566 → 504848874; MatchmakingService.CustomLobbyCore 1772644289 → 1243559097; MatchmakingService 512187599 → 3888897653; Shared.Config.MissionsConfig 2386452760 → 1490306824; MissionsService.MissionsCore 1501042853 → 61437808; new `Audit/Server/CodesAndAutoPay` 1748538310 (9 tests) |
| R4B | 2: server_match #7 | Shared.Config.QueueConfig 2804924372 → 2743267598 (`Matchmaking.ReserveFlow = "AccessCode"`); MatchmakingService.TeleportAdapter 860749836 → 4197673162; MatchmakingService.Launcher 774996181 → 57581931; MatchmakingService.MatchPlaceReceiver 3342543914 → 4199742282; new `Audit/Server/ReserveFlow` 1892581124 (17 tests) |
| R4F | 2: #7, the lobby's own keys | MatchmakingService 3888897653 → 3842270745 (Admit, OnStarted and the registry Close use the record's ReservedServerId when it has one, else the PrivateServerId as before) |

Window A spec runs, one by one:
- R4E: Lobby/WeaponsModel 50/0, Lobby/WeaponsFinalModel 37/0, Shop/ShopController 40/0, Shop/ShopFinal 34/0,
  Lobby/LoadoutModel 61/0, Audit/Lobby/LaunchCheck 5/0 (its two "test" name errors are gone).
- R4A: Audit/Server/RankedStop 10/0, Ranked/Storage 6/0, Ranked/Structure 4/0, Ranked/MatchResolution 14/0,
  Audit/Server/RankedProfile 7/0, Data/SingleStore 3/0.
- R4C: Audit/Server/SplatPayout 10/0, Match/MatchContext 25/0, Data/KillRewards 7/0, Audit/Server/LowsMatch 7/0 (plus its
  designed skip, taken because a `Bots` container already existed in Edit).
- R4D: Audit/Server/CodesAndAutoPay 9/0, Social/MemoryStore 22/0, Social/CustomLobbyCore 34/0, Audit/Server/LowsQueue
  10/0, Missions/MissionsService 21/0, Missions/MissionsRules 26/0.

Window B spec runs: Audit/Server/ReserveFlow 17/0, Social/Teleport 32/0, Social/StudioTrip 12/0, Social/TeleportWatch
9/0, Social/MatchVote 28/0, Social/OpenMatches 16/0, MatchEnd/MatchServerLobby 16/0, Audit/Server/ReceiverRequeue 4/0,
Audit/Server/CodesAndAutoPay 9/0, Audit/Server/LowsQueue 10/0 (the last two re-run because MatchmakingService changed again).
R4B is 60 KB, so it went in as three chunks into a non-Archivable scratch value. Each chunk's checksum and the whole
file's (4075142680) were checked before it ran. Studio's HTTP allowlist refuses localhost, so a file fetch was not an option.

What each does:
- **1, server_match #17 (R4A).** `RankedService:Stop()` no longer voids the running ranked match for everyone.
  - Its rated players who are gone are rated as abandons: whether they left with the reconnect grace still running, or
    it already ran out. This is `RankedStop.abandonsAtStop`, the same outcome as a grace that runs out
    (`ResultResolver.abandonSummary`), with the remake rule judged at the moment they left.
  - For the players still in the server the match is void, as before.
  - Every result write (a first try or a retry) now runs as a tracked thread. Stop waits for the ones in flight for at
    most `RankedStop.WriteDeadline` = 6 s, because BindToClose's ~30 s is shared with DataService's saves, which run
    after it. Then it logs anything still running or lost.
  - Ranked stays closed: no ranked config was touched.
  - Behaviour note for the user: on an update-day shutdown, a player who had already left a running ranked match now gets
    the abandon a grace that ran out would give them. Before this, the shutdown voided it.
- **3, client_ui_hud #13 (R4C).** This is a follow-up event: the frozen CombatantEliminated is unchanged.
  - Right after it counts a splat, MatchMachine sends `SplatPayout` to each earner's own client, with
    `{ VictimId, ServerTime, Role, Lines, Total, KillerStreak?, FirstSplat?, MatchId }`.
  - The killer's lines are `KillRewards.forSplat(head hit, the server's streak after the splat, the mode)`. Each counted
    assister then gets `forAssist`. These are the payout's own rates and rules.
  - Nothing is sent in a round the payout skips, to bots, to admin-powers players, or when the Total is 0.
  - The send is protected, so the mode still hears of the splat if it fails.
  - It arrives before CombatantEliminated. The client pairs the two by VictimId + ServerTime (told to audit-hud-ui).
- **4 (R4E).** The player-facing name is now "KOI SKIN BUNDLE". `ShopCatalog.Featured.Title` is
  `upper(bundle.DisplayName)`, so one line fixes both LaunchCheck errors.
  - This reverses the 10-08 S10 placeholder name.
  - audit-lobby-ui measured the fit: the card title shrinks 4%, the toasts fit. So there is no "KOI BUNDLE" fallback.
- **2, server_match #7 (R4B + R4F).** The `TeleportAsync` + `ReservedServerId` path now exists behind
  `QueueConfig.Matchmaking.ReserveFlow`, default **"AccessCode"**: today's flow, unchanged, which is also the rollback.
  - "ReservedServerId" makes no reservation call. The lobby makes one GUID, which stands where the access code stood
    (tickets, reconnect records, open-match entries) and keys the match record. Every teleport there sets
    `TeleportOptions.ReservedServerId` and carries the GUID in a copy of the TeleportData.
  - The match server reads its record under its PrivateServerId as before. In the new flow only, it also looks under an
    arrival's TeleportData key, but takes a record only when it was written under that very key, names that player and
    is claimed for this JobId (UpdateAsync). A spoofed key cannot pull another match's record.
  - Its arcade entry and next match follow that key. MatchmakingService's Admit / OnStarted / Close use the record's
    ReservedServerId when it has one (R4F).
  - Specs: real() with a fake TeleportService, the mock adapter, MockMemoryStore.
  - OWED before anyone flips the switch: the live two-server test (lobby → match → late join → reconnect → next match),
    restarting every server either way.
- **5, #36 (R4D).** A custom-lobby code's claim in the shared MemoryStore map now lives `CodeRegistry.CLAIM_TTL` = 1200 s
  (it was 43200 = 12 h).
  - While the lobby lives, its claim is renewed every `CODE_REFRESH` = 300 s, on MatchmakingService's tick
    (`CustomLobbyCore:RefreshCodes`, spawned).
  - A lobby is never renamed. A "Taken" claim is logged and the code is kept. An "Error" is retried after `CODE_RETRY` =
    15 s, not every tick, to spare the experience-wide MemoryStore budget.
  - A close that lands while a renewal is in flight releases the claim again.
  - `MatchmakingService:Stop` releases every living lobby's claim (`ReleaseCodes`, spawned).
- **5, meta #40 (R4D).** New switch `MissionsConfig.AutoPayAtRollover`, default **false**: a finished daily left
  unclaimed is still lost at the 00:00 UTC rollover, as today.
  - false is the user's own D3 pick ("pays when CLAIMED, never at completion"), and the audit calls auto-pay a product
    choice, so it is listed for the user.
  - true makes the rollover's one profile write first pay each finished, unclaimed daily exactly what its claim would
    (coins up to CurrencyMax, gems through Gems.add, Xp.Daily), once.

**Rollback:** `rollback/` was rebuilt: 174 jobs in 16 parts (it was 168 in 14 before round 4).
- R4E, R4A, R4C, R4D, R4B and R4F are in `make_rollback.py`'s LIVE_DRAFTS, each reverse checked against the original byte
  for byte.
- Two hand jobs cover the Lobby spec lines, since there are no local copies of those specs. They are gated on the live
  after-checksums, and the dry-run asserts the before-checksums (3415055618 / 2164916106). Both were dry-run against
  the live specs in window B: OK.
- New modules stay (no deletions): RankedService.RankedStop is listed as kept.

**Record fix (13:4xZ):** the Lows table above showed 27 "before" checksums equal to their after values. The table had
been built after after/ was refreshed. They are now corrected from the undo batches' real pairs. The code and the
rollback were never affected: the rollback checks each reverse against the original text, not this table.

### Round 4 resumed (11-13 evening): Remove Ranked, the 75 product ids, shared #16 #33 #32 #23: LIVE in WIP (not published)

Asked by the lead after the pause (21:0xZ; ROUND4.md "Added 13:5xZ" + its resume message). Window C: studio 46e3ce5c,
lock 22:36:17–22:47:39Z (11 min), Edit only. Pre-check: all 24 bases at their drafted checksums, all 15 round-4 (A / B)
after-checksums still live after the 13:59Z disconnect, no script walks ServerScriptService.Server's children (so a new
module there surprises nothing).

| Batch | Script | before → after | Notes |
|---|---|---|---|
| R5A | RankedConfig | 3419598432 → 1827029298 | `Enabled = false` (Remove Ranked) |
| R5A | QueueConfig | 2743267598 → 2152188868 | ranked playlists' `Queueable = RankedConfig.Enabled ~= false` (RankedTurfWar, RankedTeamDeathmatch, DevRanked) |
| R5A | MatchmakingService.QueueRules | 3736841389 → 1714155867 | ranked refused everywhere while removed ("PlaylistUnavailable", after the rotation rules); `Context.RankedEnabled` |
| R5A | RankedService | 1038178322 → 3283511288 | dormant: no store, no hooks, no loops, Stop returns; CanQueue / GetStatus RankedUnavailable; LoadRecordAsync nil |
| R5A | Tests.Ranked.Structure.spec | 3027427469 → 285651987 | Queueable follows the switch |
| R5A | Tests.Social.Structure.spec | 3977902898 → 411258024 | DevRanked follows the switch |
| R5A | Tests.Audit.Server.RankedQueue.spec | 1030655645 → 3638128862 | `RankedEnabled = true` where it pins the storage rule |
| R5A | Tests.Ranked.Integration.RankedFlow.spec | 2298132988 → 3874459062 | skips while ranked is removed |
| R5A | NEW Tests.Audit.Server.RemoveRanked.spec | 206197214 | 6 tests |
| R5B | ShopCatalog | 2063095439 → 3409985849 | PACK / PACK_GIFT / DEAL_GIFT ids, DEAL_PRODUCT_IDS 48 lines |
| R5B | BundleCatalog | 4125122377 → 1444949806 | TestBundle ProductId 3730873410, GiftProductId 3730873447 |
| R5B | Tests.Shop.ShopGems.spec | 419541658 → 634791785 | 0-id tests on `setup({ NoPackProducts = true })` (the real catalog with the packs' ids at 0); StoreCatalog's live answer now "sold" |
| R5B | NEW Tests.Audit.Server.ProductIds.spec | 1536500004 | 4 tests |
| R5C | SecurityService.ValidationConfig | 269411899 → 2555863884 | `SubWeapon.MinThrowArrival = 0.1` |
| R5C | BombService | 2756854562 → 2291232961 | arrival spacing after the cooldown check; `:_SetMinThrowArrival` |
| R5C | NEW Tests.Audit.Server.ThrowArrival.spec | 1680456594 | 5 tests |
| R5D | QueueConfig | 2152188868 → 2503762813 | `Custom.KeepJoinAttemptsOnLeave`, `Party.KeepInviteBudgetOnLeave` = true |
| R5D | MatchmakingService.CustomLobbyCore | 1243559097 → 813239223 | no reset on leave; full buckets of leavers dropped |
| R5D | PartyService.PartyCore | 3759084752 → 1181115556 | same for the invite bucket |
| R5D | NEW Tests.Audit.Server.LimitsOnRejoin.spec | 3369282746 | 7 tests |
| R5E | Bootstrap | 1802670811 → 1251568182 | BindToClose runs ShutdownChain (pcall; falls back to Loader.Stop) |
| R5E | NEW ServerScriptService.Server.ShutdownChain | 1017060289 | the save floor (Config.Style "SaveFloor", BeforeSave 4, Deadline 29) |
| R5E | NEW Tests.Audit.Server.ShutdownChain.spec | 3143115507 | 6 tests |
| R5F | WeaponService | 2114639296 → 404289208 | isImplemented: `ArchetypeRegistry.Exists` |
| R5F | Modes.GunGameMode | 1380399236 → 737136175 | defaultAvailable: `ArchetypeRegistry.Exists(definition.Archetype)` |
| R5G | Tests.Rotation.MatchServerBoot.spec | 3566278108 → 1450401198 | a source-text check still looked for R4F's old `registry:Close(queueId, privateServerId)`; now `registry:Close(queueId, key)` (found by this window's run: it failed since window B) |

Every result compiled and kept `--!strict` (the edit helper checks both). Totals: 19 script edits (18 scripts; QueueConfig
twice) + 6 new modules (ShutdownChain + 5 specs).

**Spec runs (filtered, Edit):** run 1, 32 filters: 529 passed / 1 failed / 1 skipped (the failure: Rotation/MatchServerBoot,
fixed by R5G, then 6/0). Run 2, the UI sessions' specs (14 filters): 321 / 2 / 1; the two failures are audit-hud-ui's
Menus/RankedPanel (it picks a ranked playlist by `Queueable`: none now), told to audit-hud-ui for its gate window. Per
filter (run 1): RemoveRanked 6/0, RankedQueue 3/0, Ranked/ 78/0 (1 skip: RankedFlow, removed), Social/Structure 9/0,
Social/QueueRules 7/0, Social/QueueCore 30/0, Social/MatchFormer 26/0, Audit/Server/RankedStop 10/0, RankedProfile 7/0,
Admin/MatchCommands 38/0, ProductIds 4/0, Shop/ShopCatalog 19/0, Shop/ShopGems 14/0, Shop/StorePacks 15/0,
Shop/ShopGifts 12/0, Data/BundleCatalog 8/0, Data/StoreService 22/0, PurchaseLog 7/0, ThrowArrival 5/0,
Bombs/GrenadeCooldown 8/0, Bombs/ThrowAndBlast 12/0, LimitsOnRejoin 7/0, Social/CustomLobbyCore 34/0, Social/PartyCore
89/0, CodesAndAutoPay 9/0, LowsQueue 10/0, ShutdownChain 6/0, ShutdownNotice 3/0, Core/Loader 18/0, Weapons/WeaponConfig
5/0, Weapons/Archetypes/ArchetypeConfig 3/0. Run 2: Lobby/Gamemodes 48/0, Lobby/Matchmaking 32/0, Audit/Lobby/LaunchCheck
5/0, Shop/ShopController 40/0, Shop/ShopPage 45/0, Lobby/BundleCard 13/0, Lobby/WeaponsModel 50/0, Lobby/WeaponsFinalModel
37/0, GunGame 14/0, Audit/Server/ServerOnly 3/0, Audit/Server/Modular 12/0, Menus/PlaylistQueue 11/0, Menus/QueueReasons
10/0, Menus/RankedPanel 1/2.

**LaunchCheck** (fresh copies, SkipAssetScan): "OK (0 errors, 12 warnings)". The 124 product-id errors and the
ranked-storage error are gone; the warnings are 11 rollback folders and Drafts (78 screens, 20,491 instances).

**The 75 products against Roblox** (MarketplaceService:GetProductInfo, InfoType.Product): 75 ok, 0 bad. Every Name and
UserBasePriceInRobux equals products.tsv. PriceInRobux is the viewer's own price (149 → 120, about 80%), not compared.

**What each item does**
- **Remove Ranked (the user: "Remove Ranked").** One switch, `RankedConfig.Enabled = false`; every server-side ranked
  surface obeys it and the code stays dormant (deleting it is a separate step, only if the user asks).
  - QueueConfig reads it at require time: the three ranked playlists are not queueable, so QueueCore refuses a ranked
    search ("NotQueueable"), MatchFormer never forms one, and every list built from the shared config drops them
    (PlaylistModel's PLAY list, MatchmakingModel, RankedController's list, Gamemodes' card lock).
  - OpenMatches: unchanged. It only serves playlists MatchFormer.Forms offers (Queueable and not Ranked).
  - QueueRules refuses ranked anywhere while removed, Studio included, after the rotation rules (their answers stay first).
  - RankedService: Init opens no store (no sandbox, DataStore or profile read) and hooks nothing (no join filter, match,
    player or profile events); Start runs no loops; Stop returns at once. No RankedStatus / RankedLeaderboard is ever sent.
  - Saved ranked records (profile v15 `Ranked`) are untouched: no migration, nothing deleted.
  - Effect on R4A (#17): the shutdown path stays in the code but has nothing to do while ranked is off (no active match,
    no writes in flight). Effect on v15: none (the field stays, reconcile keeps it).
  - Client gates (the UI sessions, told 22:4xZ): Gamemodes RANKED section (audit-lobby-ui, + a LaunchCheck rule),
    RankedController (audit-gameplay), old menus (audit-hud-ui).
- **Product ids.** The 75 Developer Products created 2026-11-13. Live servers now sell and gift every pack, deal and the
  Koi bundle (no SOON). In Studio, the buy buttons open Roblox's test-purchase prompt instead of the simulated purchase.
  The 0-id code paths stay for products added later.
- **shared #16.** A player's throw must also ARRIVE `ValidationConfig.SubWeapon.MinThrowArrival` (0.1 s) after their last
  accepted one by the server's clock ("Rate", Bomb.Rate Low, no ink). Checked after the live-match grenade cooldown, so
  inside a match nothing changes. 0 = the old ClientTime-only check. Bots are not checked (their times are the server's).
- **shared #33.** CustomLobbyCore / PartyCore no longer reset a leaver's bucket; buckets refill by time, and a leaver's
  bucket is dropped once full again (checked at every leave). Switches `QueueConfig.Custom.KeepJoinAttemptsOnLeave`,
  `QueueConfig.Party.KeepInviteBudgetOnLeave` (true; false = the old reset).
- **shared #32.** Confirmed: DataService has no BindToClose of its own; its Stop saves after every unit that depends on
  it, on purpose (QuestService writes the pending damage and leaver counts into the profiles in its Stop). So not "all
  in parallel": ShutdownChain keeps the order and calls; a Stop before DataService still running 4 s into the shutdown is
  left running beside the saves (logged), so the saves start by 4 s (+ their 25 s = 29 s). Quick Stops (all today)
  behave exactly as Loader.Stop. `ShutdownChain.Config.Style = "Sequential"` = the old chain.
- **shared #23.** WeaponService and GunGameMode ask `ArchetypeRegistry.Exists` (audit-gameplay's): the server never
  requires client archetype code. No other server code uses the registry (AdminService / BotService / MatchService ask
  WeaponService:IsImplemented).

**Found while checking (no change):**
- server_match #45 (audit-gameplay's question): `TargetPosition` is only in SpecialService's two request schemas
  (validated, never read), Shared.Types.Net and Tests.QA.Integration.RemoteFuzz.spec (live scan, 2,027 scripts).
- server_match #53: the server's raycasts already use `Enum.RaycastFilterType.Exclude` / `Include` (no Blacklist /
  Whitelist anywhere), and RaycastParams has no `IncludeInstances` / `ExcludeInstances` in this engine (checked in
  Studio). Nothing to change; round 5 closes it.
- The bot "Movement.Flight" warnings (the lead's FYI): log noise only. Bots get no jump-pad launch grant
  (MovementValidationService.notePads runs for players), and MovementValidator's Flight rule still reports for
  server-driven bots (only the pull-back is skipped); the report has no player, so nothing is kicked or distrusted. A
  fix (skip Flight judging for ServerDriven tracks) is small; listed, not built.

**Records:** before/ gained Social.Structure.spec, RankedFlow.spec, ShopCatalog, GunGameMode, MatchServerBoot.spec and
RankedQueue.spec (as created); after/ holds every after text above. **Rollback** rebuilt: 180 jobs in 17 parts (R5A–R5G in
LIVE_DRAFTS, each reverse checked against the original byte for byte). Per-draft undo batches: scratchpad
undo_R5A..G.lua (a new spec is overwritten with a skip, never deleted; ShutdownChain stays, unused once Bootstrap is back).
Copied to rollback/undo/ (23:4xZ) so they outlive this session's scratchpad.

### Shared #37 (11-13 night): the server-only modules left ReplicatedStorage: LIVE in WIP (not published)

The user (21:2xZ, through the lead): "Yes, move them". Window D: studio 46e3ce5c, lock 23:25:15–23:34:17Z (9 min), Edit
only, after the client ranked gates (audit-gameplay 22:5xZ, audit-hud-ui 23:1xZ) and testingmap's checks. One all-or-none
batch (tools/make_batch_37.py; scratchpad batch_37.lua 45,636 B, 1813812462): every splice dry-ran to its after-checksum
and every module and destination was checked before anything changed.

| Module (was `ReplicatedStorage.Shared.…`) | Now | Its own source |
|---|---|---|
| Config.BotNames | ServerScriptService.Server.Bots.BotNames | 1 require made absolute: 3798740645 → 3240841102 |
| Config.GunGameConfig | Server.Modes.GunGameMode.GunGameConfig (a child of its mode: Modes holds only modes) | unchanged |
| Maps.MapValidator + its 9 rule modules | ServerStorage.DevTools.MapValidator (only tools and specs read it) | the 9 rules' requires made absolute (BaseFieldRules, Context, GeometryRules, GrateRules, PaintRules, SpawnRules, StructureRules, SymmetryRules, VolumeRules) |
| Maps.MapReachability | ServerStorage.DevTools.MapReachability | 3 requires: 4094247855 → 194362247 |
| Missions.MissionsDraw / MissionsRules / MissionsStore | Server.Services.MissionsService.* | Draw 1556350176 → 3873546796, Rules 3739079822 → 1410300245 (requires made absolute; Rules still requires Draw / Store beside it); Store unchanged |
| Modes.Awards | Server.Services.ModeService.Awards | unchanged |
| Objectives.FlagConfig / FlagRules | Server.Services.ObjectiveService.* | unchanged |
| Ranked.Glicko2 / PartyRules / Penalty / Placement / Search / Season / TeamRating | Server.Services.RankedService.* | PartyRules 2509405032 → 95164130, Placement 1821733462 → 2028300444 (`Tiers` stays in Shared: the client reads it); the rest unchanged |
| Weapons.Archetypes.Common.BotUse | ServerScriptService.Server.Bots.BotUse | 3 requires: 1711836763 → 2362628524 |

- **61 readers re-pointed** (one require line each, mostly; none of them a client script): server 20 (Bots: BotIdentity,
  BotWeapon, UtilityAI; Modes: CaptureTheFlag, Duel, FreeForAll, GunGame, TeamDeathmatch, TurfWar; DataService.ProfileSchema
  3476784778 → 1991424106; MissionsService.MissionsCore 61437808 → 79944721; ObjectiveService + FlagSetup, FlagVisual,
  Participants; RankedService 3283511288 → 3000415445 + RankedFormer, RankedRecord, ResultResolver;
  RotationService.MapSupport), DevTools 5 (MapBuilders MapCheck, SpecArena, StarterArena, TidewaterPlaza; Perf.StressBots),
  specs 36. Every before → after pair is in the batch's output and in r5/after37/.
- **Tests.Maps.TidewaterPlaza.spec 1608043993 → 3016501230**: testingmap's rollback.lua (line 132) gates on this
  checksum; they said no action is needed from me, told again with the new value.
  **Tests.Paint.TidewaterPlaza.spec 703326131 → 994113641**: it looked the validator up under Shared.Maps and silently
  skipped its cross-check when it was missing; it now looks in ServerStorage.DevTools.
- **Removed:** the emptied `ReplicatedStorage.Shared.Objectives` folder (no stub; the lead OK'd this one deletion).
  Shared.Ranked keeps Tiers; Shared.Missions keeps MissionsDay / MissionsTrack / MissionsView (client readers).
- **New spec** Tests.Audit.Server.ServerOnlyMoves.spec (4,127 B, 1609986874): none of them left in ReplicatedStorage, each
  loads at its new place, Server.Modes holds modes only.
- **Specs** (27 filters, fresh copies, Edit): 561 passed / 0 failed / 6 skipped (play-mode-only cases and RankedFlow,
  ranked removed). ServerOnlyMoves 3/0, Maps/ 116/0, Objectives/ 27/0, Ranked/ 78/0, Missions/ 57/0, Modes/GunGame 14/0,
  Modes/CaptureTheFlag 10/0, Identity/BotNames 13/0, Bots/BotWeapon 14/0, Bots/UtilityAI 12/0, Bots/BotBrainTactics 9/0,
  Weapons/WeaponRange 7/0, ArchetypeConfig 3/0, Match/FlagBases 2/0, Movement/LagStalls 10/0, Grates/GrateMaps 7/0,
  MatchEnd/Top3Spots 31/0, Paint/TidewaterPlaza 2/0, QA/Scenario/ModeEdges 0/0 (1 skip), Data/ProfileSchema 21/0,
  Data/Migrations 73/0, CodesAndAutoPay 9/0, LowsData 10/0, Audit/Server/ServerOnly 6/0, Audit/Server/Modular 12/0,
  Match/ModeRegistry 9/0, Audit/Lobby/LaunchCheck 6/0. All 89 touched scripts compile.
- **LaunchCheck** (SkipAssetScan): "OK (0 errors, 12 warnings)": the 11 rollback folders and Drafts (78 screens, now
  20,916 instances: not mine).
- **Records:** r5/pulled37/ = the before texts (live 22:46Z, after window C); r5/after37/ = the after texts under their
  live paths (89 files, each checked). after/ keeps the pre-move texts on purpose: the main rollback reverses from them.
- **Rollback:** rollback/undo/undo_37.lua (52,299 B, 739597471; upload parts undo_37_up1..4 + undo_37_run.lua): every
  after-checksum first, then the folder back, the readers back, the modules moved back, their own requires back, and
  ServerOnlyMoves.spec turned into a skip (no deletions). **Order: any round 5 undo first, then undo_37, then the main
  rollback** (its gates are the pre-move texts).

## Round 5 (ROUND5.md "audit-server", 11-13 night): LIVE in WIP (not published)

The user (22:2xZ, through the lead): "keep going through the list". Window E: studio 46e3ce5c, lock 23:39:19–23:55:32Z
(16 min: the spec run took the last minute past the 15; noted in the lock file), Edit only, after round 4 and #37. Pre-check:
all 23 bases at their drafted checksums, the 7 new spec names free. Eight batches (tools/draft_r6a..h.py; scratchpad
batch_R6A..H), each dry-run on every job before it applied. Every result compiled and kept `--!strict`.

| Batch | Item | Script | before → after |
|---|---|---|---|
| R6A | server_meta #53 | AvatarService | 2838181057 → 2284858945 |
| R6A | server_meta #53 | AvatarService.AvatarPool | 941170802 → 3603545897 |
| R6A | server_meta #53 | AvatarService.TemplateBuilder | 1174263028 → 4259705553 |
| R6A | server_meta #53 | AvatarService.AssetVetting | 236673353 → 128394162 |
| R6A | server_meta #53 | StoreService | 429278419 → 2637259238 |
| R6A | server_meta #55 | DataService | 178972332 → 3640503002 |
| R6A | server_meta #55 | DataService.ProfileSchema | 1991424106 → 2726941604 |
| R6A | server_meta #55 | CrateService | 2091525502 → 903765179 |
| R6A | server_meta #55 | AdminService.Commands.resetdata | 1300992856 → 1658182359 |
| R6A | server_meta #55 | Shared.Config.CrateConfig | 633672226 → 2791116758 |
| R6A | server_meta #55 | Shared.Config.ShopCatalog | 3409985849 → 1543888602 |
| R6B | server_match #43 | SecurityService.ValidationConfig | 2555863884 → 1439841537 |
| R6B | server_match #43 | ProjectileService | 865124768 → 2161329783 |
| R6B | | NEW Tests.Audit.Server.ProjectileCap.spec | 4136845757 (3 tests) |
| R6C | server_match #30 | SuperJumpService.SuperJumpModel | 2107395774 → 2452920460 |
| R6C | | NEW Tests.Audit.Server.SuperJumpCooldown.spec | 1623073502 (4) |
| R6D | server_match #34 | Shared.Config.MatchConfig | 1667121803 → 426803917 |
| R6D | server_match #34 | MatchService.MatchMachine | 3537311669 → 2291508799 |
| R6D | | NEW Tests.Audit.Server.QuitResults.spec | 2072209832 (3) |
| R6E | server_match #20 | DamageService.DamageModel | 637474744 → 851573451 |
| R6E | | NEW Tests.Audit.Server.LeaveKillCredit.spec | 135935182 (3) |
| R6F | shared #43 | Shared.Config.MissionsConfig | 1490306824 → 2136537396 |
| R6F | shared #43 | MissionsService.MissionsCore | 79944721 → 3560214518 |
| R6F | | NEW Tests.Audit.Server.SeasonTiers.spec | 622277824 (5) |
| R6G | server_meta #41 | SecurityService.SecurityConfig | 3778025639 → 3214780504 |
| R6G | server_meta #41 | SecurityService | 565121721 → 3107277560 |
| R6G | | NEW Tests.Audit.Server.KickRecord.spec | 4094125007 (5) |
| R6H | server_match #14 | Shared.Config.MatchConfig | 426803917 → 4154318922 |
| R6H | server_match #14 | MatchService.MatchMachine | 2291508799 → 1565827525 |
| R6H | server_match #14 | MatchService | 1119049915 → 481128614 |
| R6H | server_match #14 | ShutdownChain | 1017060289 → 1327057262 |
| R6H | | NEW Tests.Audit.Server.SettleAtShutdown.spec | 2182124785, fixed in the window → 1978717989 (6) |

**What each item does**
- **Same behaviour (R6A).** server_meta #53: the current names, same arguments and results, every call already in a pcall:
  `GetHumanoidDescriptionFromUserIdAsync` (AvatarService, AvatarPool), `CreateHumanoidModelFromDescriptionAsync`
  (TemplateBuilder), `GetProductInfoAsync` (AssetVetting, StoreService's prices; checked in Studio that all three
  exist). Log and error texts unchanged. server_meta #55, stale headers: DataService (profile v15; the shutdown save runs
  through ShutdownChain), ProfileSchema (v15), CrateService and CrateConfig (players open crates from the Inventory and
  buy two in the Shop), resetdata (what a reset keeps), ShopCatalog (Shop v2 sells crates: StoreService asks
  PolicyService first). server_match #53 closed with nothing to change: the raycasts already use Exclude / Include, and
  the properties the audit names don't exist on RaycastParams here.
- **server_match #43, the per-owner projectile cap (R6B; ON, far above normal play).**
  `ValidationConfig.Weapon.MaxActiveProjectilesPerOwner = 128`. The busiest weapon keeps about 30 rounds in the air (the
  roller's 9-drop flicks). Past the cap, a Spawn returns 0 and spawns nothing; it is counted in GetStats().Capped and
  warned at most once a second per owner. Pierce stays unused (header note: a hook that asks for it must re-test the rest
  of the step's segment first).
- **Rule options, every default OFF = today's behaviour:**
  - #30 `SuperJumpModel` JUMP_COOLDOWN = 0: seconds after a landing before the same combatant may super jump again
    (CheckJumper "Cooldown"); a cancelled jump starts none.
  - #34 `MatchConfig.QuitResultsRow = false`: on, a QUIT MATCH quitter gets the same Left row a disconnect gets; what it
    pays is ProgressionService's rule for Left rows (nothing today: it pays players still on the server).
  - #20 `DamageModel` LEAVE_KILL_CREDIT = false: on, a combatant lost without an elimination while a recent attacker
    could still damage it (SeaDeath.KillCreditWindow) is an Environment elimination credited to that attacker. Never
    during a match's reset (combat tracking off). Turn on only after a live check.
  - shared #43 `MissionsConfig.PayTiersAtNewSeason = false` (+ `PastTracks`): on, the write that starts a new season
    first pays each tier the old track reached but never claimed, exactly what its claim pays. The old season's list
    comes from `PastTracks[season]` (the config holds only the current one). A season not kept there pays nothing
    (logged), and a track from a later season (an older server) is never paid. Claim is untouched: `_payTier` mirrors its
    tier rules, and the SeasonTiers spec compares a claimed tier with a season-paid one.
  - server_meta #41 `SecurityConfig.Actions.Kick.Record = false`: on, each REAL kick also writes a small record in its own
    DataStore ("InkwaveKicks", key = UserId: Total + the newest 20 { At, Category }). Studio never kicks, so it never
    records. No ban: nothing reads it to refuse a join. **Not in the profile as ROUND5.md put it:** ProfileSchema's rule
    since 11-06 is "a new top-level field = a version bump + a step" for every profile. That can't sit behind a
    default-off switch, and a code rollback would refuse the bumped profiles. If the user turns it on, a data-deletion
    request must also erase this key.
  - #14 `MatchConfig.SettleAtShutdown = false`: on, ShutdownChain (SaveFloor) first runs each unit's SettleForShutdown,
    before any Stop. Each runs in its own thread for up to SettleBudget 2 s, counted inside BeforeSave 4 s.
    MatchService's ends a match in Playing / FinalPhase at once and steps straight to Results (MatchMachine:SettleNow), so
    MatchEnded fires before the saves. A round that never started is not settled (EndMatch there would pay a full
    share); one already judged has paid.
    - Not in MatchService:Stop: Stops run in reverse boot order, so the reward services would already be stopped.
    - What it can't do: ProgressionService pays only players still on the server, and DataService saves and releases
      each profile at PlayerRemoving. Players the engine removes before BindToClose keep their Left row, which pays
      nothing (as today). That order is the engine's: hence the live check before turning it on.
- **Closed:** server_match #18 and #51, "Ranked removed (the user, 13 Nov); revisit only if ranked returns".
- **Parked, with the reason:**
  - server_match #46 (bot grenade cooldown / throw re-solve), #47 (bot ray and table budget) and #49 (paint-per-splat
    overhead): measure first, a perf pass with numbers.
  - #50 (the fall guard, the shared pendingSpawns, bot movement checks): the spawn token change needs a live check.
  - server_match #37 (custom-lobby / reconnect teleports bypass TeleportWatch): a live two-player test first.
  - server_meta #20 (one shared exists key for all servers): sharding needs every old server gone (a publish boundary).
  - server_meta #21 (Update's copies and full view per change): unmeasured.

**Specs** (26 filters, fresh copies, Edit): 1,793 passed / 0 failed / 15 skipped, after one spec fix in the window.
SettleAtShutdown's first version expected the wrong killer (the harness's `Eliminate` takes the victim first); fixed and
rerun 6/0. Per filter:
- New specs: ProjectileCap 3/0, SuperJumpCooldown 4/0, QuitResults 3/0, LeaveKillCredit 3/0, SeasonTiers 5/0,
  KickRecord 5/0, SettleAtShutdown 6/0.
- Audit/Server: ShutdownChain 6/0, ShutdownNotice 3/0, CodesAndAutoPay 9/0, LowsData 10/0, ProductIds 4/0,
  ServerOnlyMoves 3/0.
- Touched areas: Missions/ 57/0, Security/ 79/0, Damage/ 211/0, SuperJump/ 132/0, Match/ 308/0, MatchEnd/ 281/0,
  Projectile 14/0, Avatar 130/0, Data/StoreService 22/0, Data/ProfileSchema 21/0, Shop/ 247/0, Crate 209/0,
  Core/Loader 18/0.

**LaunchCheck:** OK (0 errors, 12 warnings: 11 rollback folders + Drafts).

**Records:** r5/after6/ holds the 30 after texts (each checked against the live sum). after/ keeps the main rollback's
view on purpose.

**Rollback:** rollback/undo/undo_R6H … undo_R6A. Run R6H first and go back to R6A (R6H sits on R6D's MatchConfig /
MatchMachine), then undo_37, then the main rollback. Each one dry-runs on the after-checksums and turns its new spec into a
skip (no deletions).

**Found while checking (not built):** MissionsRules.prepare replaces any track whose Season differs from this server's
config, a NEWER one included. A player who moves from an updated server to an old one right after a season bump loses that
season's progress there. Recommended: only roll forward, like the day fix (server_meta#40 Lows). It is a behaviour change,
so it is listed, not built.

**Owed before any of these switches goes on** (all off): a live check for SettleAtShutdown (a test server shut down
mid-match) and LEAVE_KILL_CREDIT (a leave mid-fight; a fall below the destroy height). Kick.Record carries the
data-deletion duty. PayTiersAtNewSeason needs the old Track copied into PastTracks first. QuitResultsRow and JUMP_COOLDOWN
are design picks.

### R5-17 + server_match #45's server half (window F, 00:14:12–00:17:04Z): LIVE in WIP (not published)

Asked by the lead (23:5xZ, under the user's standing "take the recommended fix") and by audit-gameplay (#45). Window F came
after audit-gameplay's round 5 window (released 00:13:58Z). Pre-check: all three bases live at their drafted checksums, the
new spec name free.

| Batch | Item | Script | before → after |
|---|---|---|---|
| R7A | R5-17 | MissionsService.MissionsRules | 1410300245 → 24782510 |
| R7A | | NEW Tests.Audit.Server.SeasonForward.spec | 3619458033 (4 tests) |
| R7B | server_match #45 | SpecialService | 103664036 → 641484895 |
| R7B | server_match #45 | Tests.QA.Integration.RemoteFuzz.spec | 3152063161 → 3750607423 |

- **R5-17, only roll forward (no switch: a data-loss fix, no look change).** On update day, an old server no longer
  replaces a track of a NEWER season (a player who came from an updated server); it keeps it as it is and writes nothing for
  it. A missing, broken or earlier-season track is still replaced by a fresh one (the normal bump). What keeping it makes
  possible is closed too:
  - its tiers (another season's list) are not claimable on the older server ("Error");
  - the XP a daily / special claim adds there is the plain sum, never capped down by the older server's lower top.

  R6F's season pay already never pays a later season's track.
- **server_match #45, the server half** (audit-gameplay's item and its exact hunks; it pushed the Types.Net half in its own
  window). SpecialService's validateUse / validateAction no longer accept TargetPosition (nothing reads it, no client sends
  it), and RemoteFuzz drops its two TargetPosition cases in the same batch. Pushed here because SpecialService is gated in
  my main rollback: R7B's undo runs before it.
- **Specs** (9 filters, Edit): 155 passed / 0 failed / 3 skipped. SeasonForward 4/0, SeasonTiers 5/0, CodesAndAutoPay 9/0,
  LowsData 10/0, Missions/ 57/0, Specials/ 46/0 (2 skips), ServerOnlyMoves 3/0, Data/ProfileSchema 21/0.
  QA/Integration/RemoteFuzz skips in Edit mode (it runs only in a playtest): **the lead's playtest suite covers it.**
- **LaunchCheck:** OK (0 errors, 12 warnings).
- **Records:** r5/after7/ (the after texts); rollback/undo/undo_R7A.lua, undo_R7B.lua. **Rollback order now:** undo_R7B,
  undo_R7A, then undo_R6H … undo_R6A, then undo_37, then the main rollback.
- **Left on purpose:** shared #20's other half, MatchmakingService:1553 validating MatchLoadedIn with
  SocialSchemas.LeaveQueue. It is naming only and not worth a window (told audit-gameplay, which noted it).

### R7C: the one-DataStore rule and the kick record (window G, 00:50:45–00:51:51Z, Studio f5befaa2): LIVE in WIP

The lead's full suite (00:29–00:32Z, a restarted Studio) failed Data/SingleStore ("opens DataStores only in the profile
store adapter and the switched-off ranked store") on "SecurityService: GetDataStore x1": R6G's kick record store. The
rule stays. The store was already opened lazily (in realRecordKick only, after a real kick while Kick.Record is on), so
the fix names it as the rule's one switch-gated exception, the lead's preferred route. No behaviour change.

| Script | before → after |
|---|---|
| Tests.Data.SingleStore.spec | 1241996077 → 1524745888 |
| SecurityService | 3107277560 → 904683663 (comment) |
| DataService | 3640503002 → 2123652451 (header comment) |

- **Data/SingleStore.spec:** SecurityService may call GetDataStore, exactly once. A new case checks that
  `SecurityConfig.Actions.Kick.Record` is false and that the call sits behind the `kickPolicy.Record == true` gate (as
  the ranked case checks UseDataStores). The test name now says "...the switched-off ranked and kick record stores".
- **Comments:** SecurityService's realRecordKick and DataService's "ONE DataStore" header say the same. Decision row R5-14
  says so too.
- **Studio restart:** the restart wiped my non-archivable EditLib, so it was reinstalled (3956 B, 3250574656, the same
  text). A pre-check confirmed R7A, R7B and R6H's afters live on the new Studio.
- **Specs:** Data/SingleStore 4/0, Audit/Server/KickRecord 5/0, Security/ 79/0 (3 skips), Audit/Server/ShutdownChain 6/0.
  LaunchCheck OK (0 errors, 2 warnings).
- **Records:** r5/after7/ (the three after texts); rollback/undo/undo_R7C.lua, which now runs first.

## Round 6 (ROUND6.md "audit-server", 11-14 night): LIVE in WIP (not published)

The user (01:0xZ, through the lead): "look at the plan and continue with what needs to be done open up multiple
chats/worktrees to keep going". Studio f5befaa2, two holds:
- **Measurement playtest** (both locks, 01:14:57–01:17:34Z): one Play of the running Studio rotation round (8 bots, the
  Studio player in the lobby). The probe `playtest_r6/r6_probe_server.lua` ran as a temp, non-Archivable server Script
  (live modules). It was read-only apart from 200 no-op updates on the Studio player's own profile (mock store).
  Numbers: `playtest_r6/RESULTS.md`.
- **Window E8** (.studio_lock 01:23:02–01:28:26Z, Edit only): three batches (tools/draft_r8a..c.py; scratchpad
  batch_R8A..C), each dry-run on every job before it applied. Pre-check (r6/w8_precheck.lua): the EditLib live (3956 B,
  3250574656), 10 of 11 bases at their drafted checksums, both new spec names free. The 11th, the RequestOpenCrate spec,
  was live at my own batch F text (3688294393), not the original R8A was drafted on (349843195). R8A's two spec hunks were
  dry-run on the live text, then applied. Push order R8B, R8C, R8A. Every result compiled and kept `--!strict`.

| Batch | Item | Script | before → after |
|---|---|---|---|
| R8A | client_ui_meta #32 | CrateService.CrateCore | 1656282736 → 400624631 |
| R8A | client_ui_meta #32 | CrateService | 903765179 → 2158420350 (header) |
| R8A | client_ui_meta #32 | Tests.Inventory.RequestOpenCrate.spec | 3688294393 → 3767057619 |
| R8B | server_match #46 | Shared.Config.BotConfig | 585552970 → 1707721788 |
| R8B | server_match #46 | Bots.BotActions | 2583505220 → 842943935 |
| R8B | server_match #46 | Bots.BotBrain | 147722990 → 1353820217 |
| R8B | server_match #46 | BotService | 118444804 → 1685925386 |
| R8B | | NEW Tests.Audit.Server.BotQuirks.spec | 1759896333 (5 tests) |
| R8C | server_match #37 | Shared.Config.QueueConfig | 2503762813 → 721448806 |
| R8C | server_match #37 | MatchmakingService.TeleportWatch | 3324853829 → 1897053706 |
| R8C | server_match #37 | MatchmakingService.Launcher | 57581931 → 3664150446 |
| R8C | server_match #37 | MatchmakingService | 3842270745 → 674761718 |
| R8C | | NEW Tests.Audit.Server.TeleportWatchAll.spec | 2395361461 (6) |

**What each item does**
- **client_ui_meta #32, the server half (R8A; no switch: an added field, no look change).** A successful
  RequestOpenCrate answer (Notify "CrateResult", Data = result) now carries `Balance`: the opener's coins after the open,
  duplicate refunds included, read from the profile after the open's one write. Every other field and every refusal is
  unchanged. audit-lobby-ui's coin chip reads it instead of a client-side sum (their client half; told after the window).
  The spec pins the answer's keys (Balance added) and checks Balance equals the stored coins.
- **server_match #46, the bot quirks (R8B), switch `BotConfig.QuirkFixes = false` (today's bots exactly).** On:
  - (a) a bot plans and solves no grenade throw while the server's throw cooldown runs. BotActions.BombLocked reads
    BombService:GetGrenadeLockedUntil on the server clock, the same source BombService refuses "Cooldown" with.
  - (b) Turf War bots skip spawn-protected enemies, as the tactic modes already did.
  - (c) a Turf War bot standing inside the zone its paths may not enter can path out of it, as the tactic modes already
    could.

  BotService copies the switch into the world view every tick, so BotBrain stays pure. Not done: the late `Deployment`
  require stays lazy in its pcall. At the top it would make every BotService load depend on PartyService.SocialKit, for a
  check that runs once at boot.
- **server_match #37, every matchmaking teleport through TeleportWatch (R8C), switch
  `QueueConfig.Matchmaking.WatchAllTeleports = false` (today).** On:
  - a custom-lobby teleport, once sent, is tracked (TeleportWatch:Track, new), so a late TeleportInitFailed is retried.
    An immediate failure still answers "TeleportFailed", and the custom lobby handles it as today.
  - the reconnect teleport goes through watch:Send ("ToMatch", Deadline = OpenMatchAdmitTtl, 45 s).
  - every "ToLobby" send on a match server starts one give-up timer per player. A player still there 60 s later
    (LobbyGiveUp) gets today's final give-up (the rejoin kick), even when no failure was reported.

  The watch's callbacks are harmless for these players: SetJoining and ClearFound act only on a found record, and there
  is no QueueId to requeue. A teleport slower than 60 s would be cut, so the switch waits for the live two-player test.

**Closed with numbers** (the measurement playtest; rows R6-1..R6-3, R6-7):
- **server_match #47 (bot work per server step):** with 8 bots, BotService costs 1.70 ms per server frame, the largest
  server cost (next: MovementValidation 0.45, Projectile 0.35). Its tick averages 3.24 ms (p95 5.35) against the 4 ms
  budget and goes over on 22% of ticks, where optional work is deferred by design. Navigation is about 40%: paths 0.46,
  requests 0.50, look-ahead 0.21, ink 0.10 ms per tick. The parts the audit names are each small. No change; a 10v10
  profile is owed before launch (19 bots).
- **server_match #49 (paint):** the per-splat pcall + closure + require costs 0.88 µs more than a cached call. At 121
  splats/s that is 0.002 ms per frame, and only while base-field zones exist. turfCells is cleared at every match reset
  (ResetMatchStats). The unused SecurityService dependency only orders boot. LoadMap's unload-then-clone only fails for a
  non-Archivable template, on its first load. No change.
- **server_meta #21 (profile updates):** on the 18 KB Studio profile an update costs 1.5 ms (validate about 1.1 ms, each
  copy 0.2 ms). At the designed write rate (quest damage every 2 s while a player deals damage, the rest per event or at
  match end) that is about 1–2% of a core at 10 players. No change; revisit if profiles grow.
- **shared #8 (the "-30 %" badge):** the Shop has no per-player price to read (StoreService caches one server-side price
  per product). The config's 799 is the product's real base price (checked 11-13 for all 75), so the badge is right at
  the base price. A player with a lower per-viewer price sees R$ 799 and pays their own, lower price at the prompt. A
  Creator Hub price change must also change ShopCatalog's FEATURED_PRICE. No change.

**Specs** (14 filters, Edit, after the three batches): 877 passed / 0 failed / 20 skipped.
- New: Audit/Server/BotQuirks 5/0, Audit/Server/TeleportWatchAll 6/0.
- Touched areas: Inventory/RequestOpenCrate 14/0, Crates/CrateService 33/0, Inventory/CrateHandoff 7/0, Bots/ 115/0
  (8 skips), Bombs/ 31/0 (1), Social/ 454/0 (7), Lobby/Matchmaking 32/0, Rotation/ 128/0 (4), MatchEnd/MatchServerLobby
  16/0, Audit/Server ReserveFlow 17/0, LowsQueue 10/0, CodesAndAutoPay 9/0.

**LaunchCheck:** OK (0 errors, 2 warnings).

**Records:** r6/after8/ holds the 13 after texts, each checked against the live sum. The spec's was rebuilt offline from
the window's own before text plus R8A's two hunks (3767057619). r6/before8/ holds that before text (3688294393). Decision
rows R6-1..R6-7 are in DECISIONS_OVERNIGHT.md under "## Round 6". after/ keeps the main rollback's view on purpose.

**Rollback:** rollback/undo/undo_R8A.lua (3,038 B), undo_R8B.lua (6,333 B), undo_R8C.lua (11,948 B). Each dry-runs on
the after-checksums, then applies; R8B and R8C turn their new spec into a skip (no deletions). Checked offline: all 11
reverse jobs give the originals byte for byte. **Rollback order now:** undo_R8A, undo_R8B, undo_R8C (no shared files),
then undo_R7C, undo_R7B, undo_R7A, then undo_R6H … undo_R6A, then undo_37, then the main rollback. undo_R8A must run
before undo_R6A (CrateService sits on R6A's text). It gives the spec back at 3688294393, the main rollback's gate.

**Owed before either switch goes on** (both off):
- WatchAllTeleports: the live two-player test: a custom lobby into a match, a reconnect into a running match, a match end
  back to the lobby.
- QuirkFixes: a bot playtest in Turf War and one tactic mode (it changes how bots play).

Also owed: a 10v10 bot profile before launch (#47). audit-lobby-ui's client half of #32 is LIVE in WIP since 01:43Z
(InventoryController 1772393615 → 4190780433, CrateController → 615736559, CrateOpenScreen 426073869 → 2124096705: the
summary's coin chip counts to Balance, no Balance = today's sum; spec Audit/Lobby/CoinBalance 3/0; their row R6-10).

### The lead's respawn report (11-14 02:0xZ): closed, not a server bug (R6-15)

The lead asked whether a splat at a match's start (Intro / Prematch) can hold the respawn until the round's own spawn. In
its 00:4xZ Studio trip, the trip's 2nd match had a bot splat and the death screens up until about +24 s. Read-only: code,
the Studio session log (`~/Library/Logs/Roblox/…20261114T002548Z_Studio_1001c_last.log`) and the lead's own timeline.
- **The match:** FreeForAll on TestingMap (the vote's pick; "next match … here … (match 2 on this server)"), Playing from
  00:43:07.1Z. FFA respawns 3 s + AutoGrace 5 = 8 s after a splat (TDM 10 s; 10.5 s is only the default Respawn.Time).
- **The timeline:** the lead saw the splat at 00:43:49.5Z (countdown "3", "Splatted by Ink Burst Rifle"). The server loaded
  the new character at 00:43:57.8Z (+8.3 s, on time). The next load, 00:44:15.9Z, was a third life's respawn, also about
  8 s after its splat. The lead's snapshot "19.8 s after splat" (00:44:09.7Z: SplattedScreen + EquipScreen) caught that
  second death, so two deaths read as one.
- **The log:** no ClientArea hold (≥ 0.25 s is logged), no failed or timed-out spawn, no respawn-tick error in that match.
- **The code:** combat runs only in Playing / FinalPhase (MatchPhases.LIVE: WeaponService refuses fire while controls are
  locked, bots idle). Respawns are on for all of Playing; only Loading, Intro, Ended, an abort and Duel's own rounds turn
  them off. Intro spawns every roster member, and the rotation's lobby hold is off during a trip. The one designed wait: a
  splat in a match's last seconds waits through Ended / Results for the reset spawn.
- **Left for the client side:** if the death screens are ever seen over a living character, that is audit-hud-ui's to look at.
  A re-test can poll SplattedScreen / EquipScreen against the character's presence through one respawn.

## Round 8 (ROUND8.md "A. audit-server", 11-14 night): items 3 + 4 LIVE in WIP behind switches (OFF); 1 + 2 measured

The user (02:2xZ, through the lead): "do everything that is left. You have my permission on what needs to be done". Studio
f5befaa2, two holds:
- **Bot playtest** (both locks, 02:38:38–02:46:11Z, one Play): the probe `playtest_r8/r8_probe_server.lua` forced rounds on
  TestingMap through RotationService (NoRewards; the Studio player in the lobby). Numbers: `playtest_r8/RESULTS.md`.
- **Window 9** (.studio_lock 03:02:28–03:11:25Z, Edit only): R9C and R9D. Pre-check: all 11 bases at their drafted
  checksums (pulled live 02:27Z into `r8/pull`), both spec names free. Each batch dry-ran every job, then applied; the
  edit helper checks each result compiles and keeps `--!strict`. Both were drafted offline by forks of this session and
  reviewed here.

| Batch | Item | Script | before → after |
|---|---|---|---|
| R9C | Regions | Shared.Config.QueueConfig | 721448806 → 1926689505 |
| R9C | Regions | QueueService.QueueTypes | 159992462 → 33204946 |
| R9C | Regions | QueueService.QueueCore | 774010967 → 3627777166 |
| R9C | Regions | QueueService.LocalQueuePool | 322243326 → 2290910845 |
| R9C | Regions | QueueService.MemoryStoreQueuePool | 1265989616 → 1282922268 |
| R9C | Regions | QueueService | 3091900543 → 290633106 |
| R9C | Regions | MatchmakingService.MatchFormer | 2768900372 → 2804974217 |
| R9C | Regions | MatchmakingService | 674761718 → 2982552905 |
| R9C | | NEW Tests.Audit.Server.RegionFirst.spec | 3059701769 (7 tests) |
| R9D | server_match #50 | SecurityService.ValidationConfig | 1439841537 → 2184587333 |
| R9D | server_match #50 | MovementValidationService.MovementValidator | 2660607478 → 1500353453 |
| R9D | server_match #50 | MovementValidationService | 3271643116 → 3512266855 |
| R9D | | NEW Tests.Audit.Server.NoclipCheck.spec | 456031202 (8) |

**A1, the server budget (row R8-3): measured, over in Studio, no code change.** Team Deathmatch 10 v 10 (20 bots), 56 s at
30 fps:
- The per-frame step is mean 10.04 ms, p50 7.82, p95 30.27, with 68% of frames over 5 ms. That is about 301 ms a second,
  about 5.0 ms a frame on a 60 Hz server, with spikes on the bot-tick frames.
- Per service, ms a frame: BotService 5.43, ProjectileService 1.58, MovementValidationService 1.36 (no human was in the
  round: all bots), SpecialService 0.68, DamageService 0.42.
- The bot tick averaged 11.4 ms against its 4 ms budget, 99% of ticks over. Per tick: bodies 4.40, requests 1.83, brains
  1.58, look-ahead 0.98, paths 0.86.
- Why no fix this round: I checked the candidates and none removes ~5 ms unnoticed.
  - Movement validation is not plain overhead for bots: their ground sample feeds enemy-ink damage, the validator keeps
    the base fence's history and the ink demotions.
  - ProjectileService's cost is the shared simulator's raycasts.
  - Requests are the bots' own shots and throws through the server paths.
  - Splitting the bot tick over two frames cuts the spikes, not the total, and cannot be checked in Studio (30 fps).
- The cost is 20 simulated bots at today's fidelity: the user's 10 v 10 pick. Options for the user, after the live load
  test: fewer bots on TestingMap, a lighter bot body step, the two-frame split, a bot fast path in movement validation.

**A2, QuirkFixes (row R8-4): left OFF.**
- In Team Deathmatch nothing to fix showed: 11 grenades, 0 refused for the cooldown; 0 of 2,700 samples aiming at a
  spawn-protected enemy. Its (b) and (c) only change Turf War, which players cannot reach (not in the rotation or the
  Gamemode Selector).
- Forcing Turf War through `RotationService:SetTestOverrides({ Maps = … TurfWar … })` kept adding bots (356 in 60 s, 2 fps):
  Play was stopped at once. A test-override artifact, recorded so nobody uses that path.
- R9B (the ON batch, `tools/draft_r9b_quirkson.py`, undo_R9B) is prepared and NOT pushed.

**A3, region-first matching (R9C, row R8-5): built, switch `QueueConfig.Matchmaking.RegionFirst` = false (today).** On:
- QueueService looks each player's country up once in the background (LocalizationService:GetCountryRegionForPlayerAsync,
  pcall) and maps it to a bucket (`RegionCountries`: NA, SA, EU with the Middle East and Africa, AS, OC; not listed =
  unknown, fits any).
- QueueCore.Join puts the leader's bucket on the search through a RegionOf hook that never yields. Both pools carry it;
  the MemoryStore pool drops a malformed one and the search still counts.
- MatchFormer.Form forms one region at a time, the oldest search's region first, until the oldest search has waited
  `RegionWidenAfter` (6 s, below RealPlayerWait 12 s, so a far real opponent still comes before bots); then any region.
- Arcade drop-ins (OpenMatches.placeLate) and the solo pass ignore regions.

Off: no country is read, searches carry no region, and Form takes today's path (the solo pass's call is unchanged).

**A4, the noclip check (R9D, row R8-6): built, switch `ValidationConfig.Movement.NoclipCheck` = false (today).** On:
- A continuous client move (at most `NoclipMaxGap` 0.25 s after the last movement) whose straight path passes THROUGH
  solid geometry is reported as Movement.Teleport (Medium) and pulled back like a teleport. That keeps today's scoring
  and kick rules.
- "Through" is MovementValidator.ThroughWall: the exit face roughly opposite the entry face (`NoclipOppositeDot` -0.7), or
  the path ending `NoclipMinDepth` 0.1 inside. It uses the squid collider's raycast at the squid ball's height, so grates,
  rails, characters and non-colliding parts never count.
- Never judged: bots, grace windows, exemptions, scripted states, stall catch-ups. Cost: one raycast per judged sample, a
  second only after a hit.
- Known gap: a slow walk-through whose first inside sample is shallower than 0.1 studs. The fall guard and the spawn
  token stay as they are.

**Specs** (12 filters, Edit, after both batches): 836 passed / 0 failed / 14 skipped.
- New: RegionFirst 7/0, NoclipCheck 8/0.
- Touched areas: Social/ 454/0 (7), Lobby/Matchmaking 32/0, Audit/Server LowsQueue 10/0, ReserveFlow 17/0,
  TeleportWatchAll 6/0, MovementPullBacks 9/0; Movement/ 128/0 (1), Security/ 79/0 (3), Admin/Movement 20/0, Squid/ 66/0 (3).

**LaunchCheck:** OK (0 errors, 2 warnings).

**Bootstrap (round 8 C):** soft-shutdown asked for one line in the BindToClose part: `chain.run` also gets `Reason =
reason`. With its switch off (SoftShutdown.Config.Enabled = false) nothing else changes. I reviewed it against my R5E text
(1251568182: OLD matches once, `reason` is the callback's own parameter, ShutdownChain.spec's "chain.run, report" check
still matches) and said OK. soft-shutdown applied it (window 2, 02:59:04–03:02:19Z): Bootstrap 1251568182 → 4253898972
(9,476 B, only the agreed line). Its own ShutdownChain hunks (window 1, 02:46–02:53Z) keep my R6H text (SettleForShutdown,
SettleBudget, Result.Settled untouched): ShutdownChain 1327057262 → 317716224 (10,241 B). New: ServerScriptService.Server.SoftShutdown
1246740078 and Tests.Audit.Server["SoftShutdown.spec"] 802965594 (9/0); with SoftShutdown.Config.Enabled = false ShutdownChain
never calls it. My specs that read Bootstrap's source pass on it (ShutdownChain 6/0, SettleAtShutdown 6/0, ShutdownNotice
3/0, Social/ServerRole 7/0; TeleportWatchAll 6/0, Social/TeleportWatch 9/0, ReserveFlow 17/0, its runs). Its rollback,
reference/audit_cleanup/soft_shutdown/rollback.lua, restores exactly Bootstrap 1251568182 and ShutdownChain 1327057262: it
runs BEFORE my undo_R6H / undo_R5E / rollback_run.lua.

**Records:** r8/after9/ holds the 13 after texts (each the live sum); r8/before9c/ and r8/before9d/ hold the bases.

**Rollback:** rollback/undo/undo_R9C.lua (16,140 B) and undo_R9D.lua. Both are checked offline: all 11 reverse jobs give
back the 02:27Z live texts byte for byte; each new spec becomes a skip. **Rollback order now:** undo_R9D and undo_R9C
first (R9C sits on R8C's MatchmakingService and QueueConfig; R9D on R6B's ValidationConfig), then undo_R8A/B/C, R7C, R7B,
R7A, then soft_shutdown/rollback.lua (it gives back Bootstrap and ShutdownChain as R6H / R5E left them), then R6H … R6A,
undo_37, then the main rollback.

**Owed** (all switches off):
- RegionFirst: the live two-region test.
- NoclipCheck: a live look for false pulls (moving parts, special walls) on both maps.
- The budget: the live load test (a real 60 Hz server), then the user's pick among the options above.
- QuirkFixes: an A/B if Turf War comes back.

**Dead code scan (round 8 B, FYI):** nothing of mine was removed; no checksum or rollback gate changed. On its lists for
the user (reference/audit_cleanup/dead_code/REPORT.md):
- List A: WeaponService.Archetypes.Dualies (no weapon uses it since 10-03; three specs still read it).
- List B, hand-run tools kept: DevTools.MapBuilders.MapCheck / MapPreview and Tests.Bots.Support.SpawnZoneProbe.

### Round 8b (the lead's follow-up, 03:1xZ): the two bot optimizations, built, A/B'd; the fast path ON

The lead (under the user's "do everything that is left"): build the two-frame bot tick split and the bot fast path in
movement validation, each behind its own switch with specs, and A/B them in one 10v10 TestingMap playtest with R8-3's setup.
A switch goes ON only if it clearly cuts the cost and nothing visible changes. Both were drafted offline by forks of this
session and reviewed here.

Window 10 (both locks, 03:24:23–03:38:52Z). Pushes 03:25–03:27Z, specs, then the A/B Play (03:32:17Z):

| Batch | Item | Script | before → after |
|---|---|---|---|
| R9E | tick split | ServerScriptService.Server.Services.BotService | 1685925386 → 4277292034 |
| R9E | tick split | ServerScriptService.Server.Bots.Scheduler | 1447572299 → 4257848856 |
| R9E | | NEW Tests.Audit.Server.BotTickSplit.spec | 2376400549 (5 tests) |
| R9F | fast path | SecurityService.ValidationConfig | 2184587333 → 82580827 |
| R9F | fast path | MovementValidationService.MovementValidator | 1500353453 → 781887539 |
| R9F | fast path | MovementValidationService | 3512266855 → 3976943804 |
| R9F | | NEW Tests.Audit.Server.BotValidationFastPath.spec | 289610013 (7) |
| R9G | round 8 C note | AdminService.ShutdownNotice | 1780619920 → 1651502287 (header comment) |

- **R9E, the split** (constant `SPLIT_TICK` in BotService, false; `BotService:SetTickOptions({ SplitFrames })` for an A/B).
  - With it on, a due tick runs the bots at even loop positions at once and the rest at the top of the next frame, with the
    tick's dt and context. Then come the shared path search, the nav ink step and EndTick.
  - One CPU budget covers both halves: new `Scheduler.PauseTick` / `ResumeTick` / `IsPaused`.
  - With it off, the tick is today's; the per-bot step and the tick's end moved into `stepAgent` / `finishTick`, same logic.
- **R9F, the fast path** (`ValidationConfig.Movement.BotFastPath`; `MovementValidationService:SetBotFastPath` for an A/B).
  - A bot's sample stops right after the base fence. The ground sample (enemy-ink damage, ink refill), the ink support and
    its demotions, the fence and the position history run as before.
  - Skipped for bots: the speed, teleport, stall, flight and spawn-grace checks. They judge client-owned motion; a bot's
    reports go nowhere, and the service never pulls a bot back.
- **R9G**: ShutdownNotice's header said "No soft-shutdown teleport: that is a decision for the user". Now: built behind
  SoftShutdown.Config.Enabled (off), as soft-shutdown noted. Comment only.

Specs (13 filters, Edit, after the pushes): 481 passed / 1 failed / 16 skipped.
- New: BotTickSplit 5/0, BotValidationFastPath 7/0.
- Touched areas: NoclipCheck 8/0, BotQuirks 5/0, ShutdownNotice 3/0, MovementPullBacks 9/0, Bots/ 115/0 (8), Bombs/ 31/0
  (1), Movement/ 128/0 (1), Security/ 79/0 (3), Squid/ 66/0 (3), Admin/Movement 20/0.
- The one failure: Audit/Server/ShutdownChain 5/1, its real-time case "a slow Stop before the saves ...": DataService's Stop
  must start within 0.35 s, and the run came right after the heavy Bots/ specs. None of these batches touch ShutdownChain
  (soft-shutdown's window ran it 6/0 after its own change); see the rerun below.
- LaunchCheck OK (0 errors, 2 warnings).

**The A/B** (playtest_r8/RESULTS.md, "Round 8b A/B"): one forced TDM round, 20 bots, four 50 s blocks in the same round
(R8-3's block length; the fifth "off again" block was dropped to fit the 15-minute hold).

| Block | fps | step mean / p50 / p95 (ms) | ms/s of server work | BotService ms/frame | MovementValidation ms/frame |
|---|---|---|---|---|---|
| Off (today) | 19.8 | 13.24 / 9.20 / 32.36 | 262 | 7.57 | 1.42 |
| Split on | 8.4 | 11.92 / 4.02 / 44.30 | 100 | 6.12 | 0.84 |
| Fast path on | 19.5 | 7.73 / 3.96 / 26.72 | 151 | 4.68 | 0.62 |
| Both on | 4.5 | 20.01 / 14.87 / 45.29 | 90 | 10.61 | 1.36 |

- **The split: left OFF (row R8-8).**
  - Both blocks with it on collapsed Studio's frame rate (8.4 and 4.5 fps, against 19.5–19.8 with it off).
  - Bots then ticked 4–6 times a second and moved in bigger steps (20–32 studs per tick, against about 18): a visible change.
  - The lost time is outside what PerfProbe measures (most likely the engine's physics or replication of half-stepped bot
    bodies; not isolated).
  - The code stays dormant behind the off switch; undo_R9E removes it if wanted.
- **The fast path: turned ON (R9H, row R8-9).**
  - MovementValidation fell from 1.42 to 0.62 ms a frame (−56%) at the same frame rate: about 16 ms of server work a second,
    roughly 0.27 ms a frame at 60 Hz.
  - Visible: bot movement per tick was the same (17.6 vs 17.8 studs). Kills, deaths and pathing stayed in range (StuckHops
    20 vs 21, SearchFails 2 vs 2), and the base fence never fired either way. The bot movement reports (sent to nobody) fell
    from 6 to 0.
  - Enemy-ink damage on bots read 0 in every block, off included: the probe's counter missed it. The fast path cannot change
    it by construction (the ground sample is taken before the validator), and the spec pins the demotions and corrections.
  - The other block-to-block differences (BotService, SpecialService) are bot-activity drift: the fast path does not touch
    those services.

Window 11 (.studio_lock 03:41:14–03:46:46Z, Edit only): the fast path ON, and one old spec that pinned the old bot behaviour.

| Batch | Script | before → after |
|---|---|---|
| R9H | SecurityService.ValidationConfig (`BotFastPath = true`) | 82580827 → 3864009005 |
| R9H | Tests.Audit.Server.BotValidationFastPath.spec (pins true) | 289610013 → 15794396 |
| R9I | Tests.Audit.Server.MovementPullBacks.spec | 2145092419 → 2641977662 |

- **R9I:** MovementPullBacks' case "OFF, and bots: the hover is reported" pinned the validator's flight check on a bot.
  With the fast path on, that check is skipped by design. The case now sets the fast path off for the "before" behaviour
  and pins the fast path's: no report, no pull-back.
- **Specs** with the fast path on: ShutdownChain 6/0 twice (the window 10 failure was the timing case under load),
  BotValidationFastPath 7/0, NoclipCheck 8/0, MovementPullBacks 9/0 (after R9I; 8/1 before it), Movement/ 128/0 (1),
  Security/ 79/0 (3), Squid/ 66/0 (3), Admin/Movement 20/0, Bots/ 115/0 (8). LaunchCheck OK (0 errors, 2 warnings).

**Records:** r8/after9b/ holds R9E / R9F / R9G's 8 after texts, r8/after9h/ R9H's 2, r8/after9i/ R9I's 1 (each the live sum).
The bases are in r8/before9e/ and r8/before9f/; the rest are in after/, pull/, r6/after8/ and r8/after9/.

**Rollback:** undo_R9I, undo_R9H, undo_R9G, undo_R9F, undo_R9E (all checked offline: every reverse job gives back its
base byte for byte; the new specs become skips). **Rollback order now:**
1. undo_R9I, undo_R9H, undo_R9G.
2. undo_R9F, then undo_R9D (R9F sits on R9D's three texts); undo_R9C.
3. undo_R9E (it sits on R8B's BotService), then undo_R8A/B/C.
4. R7C, R7B, R7A.
5. soft_shutdown/rollback.lua, then R6H … R6A.
6. undo_37, then the main rollback.

Turning the fast path back off alone: undo_R9H (ValidationConfig back to false, the spec back to pinning it), or
`MovementValidationService:SetBotFastPath(false)` at runtime.

**Owed:** the user's live load test is still the real check of the budget: Studio runs the client and server in one process,
at 20–30 fps here.

## Report

- **Live in WIP (not published):** both server Highs, the three data Highs (from 12:4x–13:0xZ), D2, D3 with the
  durable admin audit (#11), D4 (server-only SecurityConfig + two kinds of evidence for a kick), D5 server side (crate
  odds per skin, PolicyService on opening) and 17 Medium/Low fixes. That is 72 existing scripts (65 code / spec scripts
  edited by batches H, A–E; 7 old specs by batch F), plus 1 new module and 12 new specs. Every push dry-ran all its jobs
  first, then asserted each after-checksum. The table below has every script's original and live checksum.
- **Window 2 (22:25–22:29Z), batch G LIVE:** the StoreService Lows server_meta #25–#31 and client_ui_hud #9 (MatchId on
  RewardGranted; Net checks server→client payloads for shape / size only). 8 scripts, every one checksum-gated; one
  follow-up hunk in the window: the per-player gift-lookup gap counts only real user ids (0 and negative Studio ids
  cost no lookup; an old spec sends three unknown ids in a row). Specs run (only the ones G touches, the lead's memory
  rule): Shop/ShopGems 14/0, Shop/ShopGifts 12/0, Data/StoreService 22/0, Data/Progression 12/0. Also one read-only
  pass for shared #3: 60 live files pulled (`pulled_w2/`) and every script grepped (1951) for the moved field paths.
- **New module:** `ServerScriptService.Server.Services.SecurityService.SecurityConfig` 3778025639 (19168 bytes), built
  from the Shared copy (1549596653) + its hunks before any reader moved. Reader scan at 21:1xZ: 777 scripts under
  ReplicatedStorage, ReplicatedFirst, StarterPlayer, StarterGui, StarterPack, Workspace, Lighting, SoundService, Teams,
  Chat, TextChatService. The only hit was `Shared.Config.SecurityConfig` itself (weapon-inspect's
  `ServerStorage.WeaponInspect_Rollback` StringValue backup also holds that require: a stored copy, not a reader; leave
  it).
- **Specs:** `ServerStorage.Tests.Audit.Server`, 12 specs, **53 passed, 0 failed**. Filtered runs after the pushes, all
  0 failed: Weapons/InspectServer 28, Security 79 (3 skipped), Admin 470 (1 skipped), Data/SessionLock 13,
  Social/MatchVote 28, Social/Teleport 32, Social/CustomLobbyCore 34, Ranked 78 (1), Weapons/Archetypes 54 (2),
  Crates 164, Movement 128 (1), Quest 124 (1), Inventory/ConsumableService 25, Inventory/RequestOpenCrate 14, Bot 150
  (15), Match 308 (4). The first runs found 13 old assertions that pinned the old behaviour (Admin 7, Data/SessionLock 3,
  Inventory 2, + the Boosts line found while fixing): batch F updated them. Data (371 passed) also had one failure that
  is not this session's: `Data/ItemRarity` "the live match HUD's WeaponName name gradients" (HUD gradient colours; the
  lead forwarded it to audit-hud-ui).
- **Window 3 (11-13, 03:41–03:46Z), shared #3 LIVE:** see the per-finding table. Next: the "Modular, fast, tested"
  section (MODULAR.md) items, prepared offline; their Studio window comes after the lead's final playtest.
- **Not done / waiting:** server_meta #5 (purchase log, not approved), server_match #13 (user's list), shared #3 (field
  landed in window 3), the open Lows listed below, and the live checks at the end.
- **Incident (fixed in the window):** the spec batches added one extra trailing newline (a builder slip). The first
  write (UnknownIds.spec) caught it at once (its checksum assert), was rewritten byte-exact, and the other 11 were sent
  fixed. Nothing else was affected.

### High findings

| Finding | Outcome |
|---|---|
| server_meta #1 unknown ids dropped on load | LIVE. Unknown crate / consumable / boost / passive ids and an owned unknown worn title are kept (shape + range checked, capped: 64 crate kinds, 64 consumable kinds, 16 boost kinds, 16 passive weapons; known ids first). The owner view lists known ids only. Specs `Audit/Server/UnknownIds`, updated ProfileSchema / Migrations / ConsumableService specs. |
| server_meta #2 resetdata wipes paid fields | LIVE. Keeps Gems, Currency, Crates, Consumables, Boosts, CrateLog, account fields, receipts, gifts and crate-skin copies; resets only the named progress fields; backup first (`DataService:BackupProfile`, newest 3 under `<key>_Backup`), refuses if the backup fails; save in pcall; never another admin. Spec `Audit/Server/ResetData`. |
| server_match #1 re-queue after leaving a match | LIVE (A). `sentBack` / `onTrip` cleared when a player arrives and when they leave. Spec `Audit/Server/ReceiverRequeue`. |
| server_match #2 ranked results not saved | LIVE (A). A live server refuses ranked while `RankedConfig.Storage.UseDataStores` is false (QueueRules `PlaylistUnavailable`; RankedService join filter outside Studio); the switch is unchanged. Spec `Audit/Server/RankedQueue`. |
| client_ui_lobby #5 #6, client_ui_meta #2 (server side) | CONFIRMED, no change: see the per-finding table. |
| audit fix 10 vote choices / SpecArena | LIVE (A). Arcade vote maps come only from the playlist `MapPool` or `RotationConfig.Maps`; SpecArena holds carry `SpecHeldAt` and release themselves after `HoldMax` 1800 s. Spec `Audit/Server/VoteMaps`. |

### Every script changed (original → live now)

Batches: H = data Highs (12:4x–13:0xZ), A = Highs, B = D2, C = D3 + #11 + D5, D = D4, E = Mediums / Lows,
F = old specs that pinned the old behaviour, G = StoreService Lows + client_ui_hud #9 (window 2), S3 = shared #3 (window 3). A script in several batches chains through them in that order.

| Script | Batches | Original (bytes) | Live now (bytes) |
|---|---|---|---|
| DataService.ProfileSchema | H G | 1594820641 (74141) | 2324689596 (80155) |
| DataService.DataConfig | H C | 3982673935 (5888) | 967757140 (7625) |
| DataService.ProfileManager | H C | 3007234181 (33404) | 1926227575 (38647) |
| DataService | H C E | 1886136737 (18282) | 3177268435 (20423) |
| AdminService.Commands.resetdata | H | 3195053156 (7297) | 1623158429 (10593) |
| Tests.Admin.DataCommands.spec | H | 802662591 (32127) | 1543507257 (32758) |
| Tests.Data.ProfileSchema.spec | H | 1698924782 (24482) | 1408504738 (24968) |
| Tests.Data.Migrations.spec | H | 4289509922 (69413) | 975341186 (70450) |
| MatchmakingService.MatchPlaceReceiver | A E | 191619274 (67093) | 315304997 (67845) |
| MatchmakingService.QueueRules | A | 940976036 (3322) | 3736841389 (4261) |
| RankedService | A | 701102858 (52297) | 1619415198 (52732) |
| MatchmakingService.MatchVote | A E | 1179794522 (40104) | 2045323892 (42362) |
| DevTools.MapBuilders.SpecArena | A | 3594315847 (14389) | 2787940284 (16086) |
| Tests.Social.MatchVote.spec | A | 3958399818 (34223) | 2387793504 (34254) |
| WeaponService | B D S3 | 833221792 (109169) | 189163559 (109790) |
| WeaponService.Archetypes.Charger | B | 2621387327 (10058) | 506000596 (10207) |
| WeaponService.Archetypes.Roller | B D | 2418261698 (15045) | 748772731 (15272) |
| WeaponService.Archetypes.Splatling | B | 2143612495 (7600) | 1511205842 (7734) |
| Tests.Security.WeaponTiming.spec | B D | 3919646211 (11252) | 3364019628 (11654) |
| Tests.Weapons.Archetypes.Charger.spec | B | 2266541073 (10759) | 1513454322 (10900) |
| Tests.Weapons.Archetypes.Roller.spec | B | 2250436272 (13380) | 3335064441 (13521) |
| Tests.Weapons.Archetypes.Splatling.spec | B | 2607736795 (7129) | 3100249029 (7196) |
| AdminService.Powers | C | 1589911653 (10427) | 3923907311 (12065) |
| AdminService.Actions | C D | 4099405130 (21686) | 2662408759 (22809) |
| AdminService | C | 1332876533 (30426) | 116010789 (37776) |
| AdminService.Audit | C | 2697525693 (2055) | 2526072154 (3820) |
| AdminService.Commands.craterig | C | 2523677951 (2689) | 609828982 (3008) |
| AdminService.Commands.quest | C | 3373022537 (4926) | 780851194 (4987) |
| QuestService.QuestTracker | C E | 3204099614 (27979) | 1954365814 (28427) |
| CrateService | C | 3122023772 (15783) | 2091525502 (17618) |
| Shared.Config.CrateConfig | C | 464130085 (12987) | 3158166577 (14534) |
| CrateService.CrateRoll | C | 486588979 (3479) | 341378648 (4400) |
| CrateService.CrateCore | C | 3428518961 (29865) | 945445507 (30759) |
| Tests.Crates.CrateAdmin.spec | C | 2268361435 (16244) | 4261463941 (16660) |
| Tests.Data.AdminRewards.spec | C | 3538775974 (9093) | 3676812022 (9103) |
| SecurityService.SuspicionModel | D | 602418934 (15685) | 3929427202 (17543) |
| MatchmakingService.CustomLobbyCore | D E | 2769897597 (34240) | 1581908337 (35299) |
| MovementValidationService.MovementValidator | D E S3 | 742459240 (57066) | 2327316905 (58156) |
| MovementValidationService | D S3 | 582165002 (30108) | 3271643116 (30313) |
| PartyService.PartyCore | D | 1268223734 (43007) | 1310755652 (43084) |
| SecurityService | D | 1759997662 (23717) | 1199852354 (23794) |
| SpecialService.InkTempest | D S3 | 2334826899 (12335) | 3133651293 (12534) |
| SpecialService.TidalSlam | D | 299418163 (7127) | 70641067 (7204) |
| Tests.Admin.Actions.spec | D | 3697438395 (19387) | 2931942345 (19464) |
| Tests.Admin.FrozenState.spec | D | 1311448547 (14858) | 1173638779 (14935) |
| Tests.Admin.MovementExempt.spec | D | 3563343306 (8806) | 4280534684 (8883) |
| Tests.Data.KeyBindsStorage.spec | D | 3444134044 (6016) | 4016963680 (6093) |
| Tests.Movement.LagStalls.spec | D S3 | 1481246864 (12135) | 1212669970 (12334) |
| Tests.Movement.MovementValidator.spec | D S3 | 1403967436 (22685) | 1095685937 (22919) |
| Tests.Security.InviteFlood.spec | D | 2497148660 (2357) | 3629997228 (2434) |
| Tests.Security.MatchSource.spec | D | 550944032 (4677) | 953452992 (4754) |
| Tests.Security.SuspicionModel.spec | D | 2435324020 (27571) | 3435156350 (28403) |
| Tests.Social.CustomLobbyCore.spec | D | 2018093947 (23354) | 2181520389 (23412) |
| Tests.Weapons.InspectServer.spec | D | 3639605736 (25508) | 35413256 (25585) |
| MatchService.MatchMachine | E | 2639422485 (144248) | 1032605901 (144542) |
| BotService | E | 4177584493 (61342) | 3324594245 (61977) |
| MatchmakingService.MatchReconnect | E | 3177349269 (3837) | 1917953974 (4224) |
| Tests.Social.Teleport.spec | E | 2729925417 (34230) | 271478674 (34404) |
| RankedService.ResultResolver | E | 2365902931 (6770) | 2682823554 (7825) |
| Tests.Ranked.MatchResolution.spec | E | 1635669927 (10026) | 213944365 (11500) |
| ModeService | E | 477089332 (2548) | 2976193056 (2910) |
| Shared.Config.MatchConfig | E | 3266982362 (8261) | 1667121803 (8377) |
| ServerScriptService.Server.Bootstrap | E | 545651548 (7553) | 4134311914 (8160) |
| MatchmakingService.Launcher | E | 2838620696 (6942) | 3608397026 (7427) |
| InventoryService.Inventory | E | 3738243974 (45733) | 1932886506 (45891) |
| Tests.Admin.AdminService.spec | F | 852759431 (29761) | 1281915627 (30271) |
| Tests.Admin.FailClosed.spec | F | 3359634606 (5944) | 3049238714 (6117) |
| Tests.Admin.ForgedRequests.spec | F | 336547903 (9316) | 1741158019 (9695) |
| Tests.Admin.Hooks.spec | F | 1152390972 (7139) | 3431242924 (7212) |
| Tests.Data.SessionLock.spec | F | 2197632050 (12326) | 3840451429 (12690) |
| Tests.Inventory.ConsumableService.spec | F | 4020132461 (29927) | 3425040780 (30361) |
| Tests.Inventory.RequestOpenCrate.spec | F | 349843195 (17801) | 3688294393 (17910) |
| StoreService.Store | G | 2443086012 (100881) | 1610236438 (102915) |
| StoreService | G | 3607318585 (18597) | 429278419 (21621) |
| ProgressionService.Progression | G | 1039850368 (16556) | 2014574951 (16753) |
| Tests.Data.Progression.spec | G | 3017035837 (10832) | 3401183320 (10955) |
| Tests.Shop.ShopGems.spec | G | 2997328397 (18734) | 419541658 (19766) |
| Tests.Shop.ShopGifts.spec | G | 659578472 (23725) | 2652855017 (25553) |
| Tests.Data.StoreService.spec | G | 654748789 (31502) | 3837715935 (32861) |
| Shared.Config.PlayerConfig | S3 | 3477228132 (25315) | 1124539814 (21807) |
| Shared.Config.WeaponConfig | S3 | 3410578458 (37893) | 3620812282 (36340) |
| Shared.Config.SubWeaponConfig | S3 | 1428042823 (7736) | 583646947 (6925) |
| Shared.Config.MeleeConfig | S3 | 2089555961 (4915) | 1350547659 (4534) |
| Shared.Config.NetworkConfig | S3 | 2400211596 (2009) | 1557888354 (1919) |
| WeaponService.FireValidator | S3 | 3556186968 (8675) | 1165027515 (8794) |
| WeaponService.Archetypes.Common.ServerKit | S3 | 1242989006 (7958) | 659644845 (8090) |
| WeaponService.Melee | S3 | 2023153279 (12437) | 2035700380 (12612) |
| ProjectileService | S3 | 3109374271 (28309) | 120805634 (28441) |
| BombService | S3 | 2674920433 (31374) | 2017927102 (31509) |
| Tests.Bombs.GrenadeCooldown.spec | S3 | 3526204195 (9979) | 1262121198 (10130) |
| Tests.Movement.Integration.Validation.spec | S3 | 2130732829 (4527) | 1144913685 (4649) |
| Tests.Movement.Slide.spec | S3 | 644457553 (20084) | 842732122 (20219) |
| Tests.QA.Probe.ThreeHitSplat.spec | S3 | 2884664408 (9048) | 1257722025 (9169) |
| Tests.Security.Integration.SpecialAndLobbyExploits.spec | S3 | 1820820491 (6559) | 703725249 (6632) |
| Tests.Squid.Integration.SquidLive.spec | S3 | 184433234 (12526) | 1715569563 (12683) |
| Tests.Squid.SquidValidation.spec | S3 | 3041719616 (30587) | 723184887 (30744) |
| Tests.Weapons.Archetypes.ArchetypeConfig.spec | S3 | 2738864582 (6485) | 4051162140 (6659) |
| Tests.Weapons.FireValidator.spec | S3 | 3604044814 (12459) | 1914066437 (12580) |
| Tests.Weapons.Integration.WeaponLive.spec | S3 | 281078548 (29373) | 143957289 (29494) |
| Tests.Weapons.OriginLead.spec | S3 | 768379972 (16053) | 1931432494 (16228) |
| Tests.Weapons.ShotGeometry.spec | S3 | 1201415438 (6411) | 1880449410 (6502) |
| Tests.Weapons.WeaponConfig.spec | S3 | 1094952719 (4848) | 4096627468 (4998) |

New (not in the table): `SecurityService.SecurityConfig` 3778025639 (19168), `SecurityService.ValidationConfig` 4233862557
(8695, shared #3) and these specs (FutureClientTime.spec is 4241244325 since shared #3):

| Spec (ServerStorage.Tests.Audit.Server) | Checksum (bytes) | Covers |
|---|---|---|
| UnknownIds.spec | 4073312831 (4852) | server_meta#1 |
| ResetData.spec | 2595804747 (10487) | server_meta#2 #12 |
| ProfileLoad.spec | 4027179585 (5744) | server_meta#3 #4 |
| ReceiverRequeue.spec | 2313855603 (8187) | server_match#1 #3 #40 |
| RankedQueue.spec | 1030655645 (2659) | server_match#2, shared#38 |
| VoteMaps.spec | 258888211 (6070) | fix 10 |
| FutureClientTime.spec | 3728434658 (4998) | D2: server_match#4 #5 |
| AdminTools.spec | 3655748312 (6090) | D3: server_meta#8 #9 #10 |
| QuestReroll.spec | 3163822833 (2725) | server_meta#13 (payout bug) |
| CrateOdds.spec | 2100285846 (5417) | D5: server_meta#6, shared#6 |
| AdminAudit.spec | 956020382 (6494) | D3: server_meta#11 |
| MatchRules.spec | 94828746 (7976) | server_match#8 #9 #12 #21 #26 |

### Per-finding outcomes

LIVE = fixed and live in WIP (batch); CONFIRMED = the server already checks it, no change; W2 = in window 2;
OPEN = a real Low not done yet (reason); LIVE CHECK = needs a live check before changing; DESIGN = needs an owner /
user pick; NOTE = note only (by design, self-only, perf not measured, style / header: skip per the contract).

**server_match**

| # | Sev | Outcome |
|---|---|---|
| 1 | High | LIVE (A), see above |
| 2 | High | LIVE (A), see above; the proper fix (the profile-backed record, schema v15) LIVE in D6, ranked still closed |
| 3 | Med | LIVE (E): match end forgets only this match's reconnect records (`ForgetAsync(userIds, matchId)`); Teleport.spec records carry the match id |
| 4 | Med | LIVE (B, D2): charge / spin-up / wind-up judged at `min(ClientTime, now)`; spec FutureClientTime |
| 5 | Med | LIVE (B, D2): WeaponService clamps ClientTime before `Arsenal.CheckFire` / `Fire` |
| 6 | Med | NOTE: documented arrival budget, log only (owner pick in D2) |
| 7 | Med | LEFT (decision 4, docs checked): the TeleportAsync + ReservedServerId path needs a live 2-server test; plan in "Overnight decisions" |
| 8 | Med | LIVE (E): one room per player per 5 s with MemoryStore codes (`CreateCooldown`); spec MatchRules |
| 9 | Med | LIVE (E): no kick while a room is Starting (`MatchInProgress`); the launch teleports only players still present |
| 10 | Med | LIVE (D4, decision 7): refused only for in-server launches; with reserved-server launches only a player deployed in this server's round is refused ("InRound") |
| 11 | Med | LIVE (E): the delayed bot backfill re-counts participants against capacity |
| 12 | Med | LIVE (E): kills / assists / streak only for a victim on the roster; spec MatchRules |
| 13 | Med | LIVE (D5, decision 2): a failed match pays nothing; a whole round under `MinRewardSeconds` (30) pays no base; spec RoundRewards |
| 14 | Med | DESIGN: a running match dropped at server close (no results) |
| 15 | Med | LIVE (E): loss forgiveness only for teammates outside the abandoner's party; MatchResolution.spec |
| 16 | Med | LIVE (E): flagged players are rated with no gain and a full loss; MatchResolution.spec |
| 17 | Med | OPEN: Stop voids a ranked match without waiting for writes (only once ranked storage is on; ranked is refused live) |
| 18 | Med | DESIGN: ranked forms matches in-server only (revisit when ranked opens) |
| 19 | Med | LIVE (D3, decision 8): a spawn-grace teleport is pulled back to the spawn point (`Movement.GracePullBack`); spec MovementPullBacks; bot-duel live check owed |
| 20 | Med | DESIGN: no credit when a character is lost without an elimination |
| 21 | Med | LIVE (E): a non-finite position is a teleport, pulled back; spec MatchRules |
| 22 | Med | LIVE (D3): the second flight report without touching the ground pulls back to the last grounded position (`Movement.FlightPullBack`); bots never |
| 23 | Med | LIVE (D3): an abandoned spawn flight cancels its spawn (`CANCEL_ABANDONED_SPAWNS`, `CharacterService:CancelSpawn`); the removal side needs a live check |
| 24 | Med | LIVE (L6): `LoadCharacterWithHumanoidDescriptionAsync` (CharacterService), `IsFriendsWithAsync` (FriendLinks, PartyService); both names confirmed on Player in this Studio (ReflectionService, 06:38Z); Rotation/FriendLinks.spec fakes carry the Async name; spec LowsSocial. Client follow-up: PartyController still calls `IsFriendsWith` |
| 25 | Med | OPEN: flag CFrame every Heartbeat (changes how the carried flag looks; cost not measured) |
| 26 | Med | LIVE (E): the Dummy test mode is unregistered on live servers; fallback Turf War (shared #40); spec MatchRules |
| 27 | Med | DESIGN: bot names (owner pick: skip) |
| 28 | Low | NOTE: Locked states are server-owned (downgraded by the audit) |
| 29 | Low | LIVE (L7): CheckNow before the charge (players only); landing grace when a flight is ended from outside; a failing IsTrusted is logged (once per 30 s, still trusted). The SetState result: checked, not real; spec LowsQueue |
| 30 | Low | DESIGN: no super-jump cooldown, invulnerable flights (may be intended) |
| 31 | Low | LIVE (L5): Deploy's AddParticipant protected ("Failed", flag cleared); Enable owes the first round at once and rolls back through Disable when its setup fails; spec LowsMatch |
| 32 | Low | NOTE: honest refusals reported to SecurityService; since D4 one rule's reports alone stop at Ignore |
| 33 | Low | LIVE (L5): one protected `_teardownMatch` for a match end and recovery (recovery now resets paint, turns friendly fire off and loads the lobby map, then `_finishReset`); LeaveMatch's `_busy` section in xpcall; spec LowsMatch |
| 34 | Low | DESIGN: QUIT MATCH gets no results row or reward |
| 35 | Low | NOTE: Debug-level skip; hand-copied source list |
| 36 | Low | LIVE (L7): `CodeRegistry.ClaimAsync` Claimed / Taken / Error, CustomLobbyCore renames only on Taken; the match record write tried 3 times. LEFT: a shorter code expiry / release at shutdown (no clean hook; lobbies have no maximum lifetime); spec LowsQueue |
| 37 | Low | LIVE CHECK: custom / reconnect teleports bypass TeleportWatch |
| 38 | Low | NOTE: a forged Return only affects the forger |
| 39 | Low | NOTE: minor bookkeeping |
| 40 | Low | LIVE (E): ballots only from the match's players (`NotInMatch`); spec ReceiverRequeue |
| 41 | Low | LIVE (L7): Sweep forgets solo cooldowns that ran out; a claim retry takes our own claim as ours and a failed call's possible write is released; OpenMatches.List pages up to 1000; spec LowsQueue |
| 42 | Low | LIVE (L8) in part: only the resolved Charge is echoed; the tank ink comes back when Resolve fails; Roller rolling waits for the slot switch (SlotReadyAt). LEFT: a slosher's queued globs over a slot switch (needs a live check); spec LowsGameplay |
| 43 | Low | NOTE: no pierce hook today (projectile cap open) |
| 44 | Low | LIVE (L5): bombs stepped from a snapshot, dead ones removed after the loop; SpecialService runs the cancel guard when Start throws; Motion rebuilds its exclude list per move; spec LowsMatch (Motion; bombs / specials only show in a playtest) |
| 45 | Low | NOTE: unused `TargetPosition` field |
| 46 | Low | NOTE: bot tuning |
| 47 | Low | NOTE: performance, not measured |
| 48 | Low | LIVE (L8): DropFlag requests refused for 1.5 s after a pickup (Info); ResolveSettings sanity bounds (a whole ScoreLimit up to 10000, at most 64 restricted weapons; custom lobbies clamp tighter first); the duel intermission ends at IntermissionMax; free-for-all slots reused past 255; spec LowsGameplay |
| 49 | Low | NOTE: performance / clean-up |
| 50 | Low | LEFT (L6 review): the fall guard is a designed respawn; the per-load `pendingSpawns` token needs a live check of overlapping character loads (dropped before the push); skipping bots' checks would drop the base-field fence (belongs in MovementValidator); noclip is a new feature |
| 51 | Low | NOTE: ranked is refused live; revisit when it opens |
| 52 | Low | LIVE (L6): a cooldown per party and target that a decline also starts; an unloaded profile refuses invites (TargetLoading; a Roblox-invite arrival still not loaded after 10 s is not seated); inviting parties updated when the invited player leaves; trip reads / writes tried 3 times; spec LowsSocial |
| 53 | Low | NOTE: superseded RaycastParams form still works |
| 54 | Low | LIVE (Modular M + R1): every test hook asserts Studio first; spec HooksStudioOnly |

**server_meta**

| # | Sev | Outcome |
|---|---|---|
| 1 | High | LIVE (H), see above |
| 2 | High | LIVE (H), see above |
| 3 | Med | LIVE (H): a healthy lock (heartbeat younger than `LockStealAge` 120 s) is never stolen; StillSaving kick; spec ProfileLoad, SessionLock.spec (F) |
| 4 | Med | LIVE (H): a load that throws releases the lock and fails like any failed load; spec ProfileLoad |
| 5 | Med | LIVE (D1, decision 1): server-only `PurchaseLog` (schema v14) written on every grant path; spec PurchaseLog |
| 6 | Med | LIVE (C, D5): `CrateConfig.finalOdds`, the roll draws those rows, paid crate types refused where paid random items are restricted (PolicyService, fail closed); spec CrateOdds |
| 7 | Med | LIVE (D, D4): Kick needs two evidence categories unless one is certain; SuspicionModel.spec |
| 8 | Med | LIVE (C, D3): round-changing commands refused in ranked; powers / freezes / flights end when a ranked match starts; spec AdminTools |
| 9 | Med | LIVE (C, D3): a non-admin with a power earns nothing; theirs end when the last admin leaves; AdminRewards.spec |
| 10 | Med | LIVE (C, D3): `craterig` Studio only (command and `CrateService:Rig`); CrateAdmin.spec |
| 11 | Med | LIVE (C, D3): audit written to the profile store in batches and at shutdown, refused attempts recorded; spec AdminAudit, Admin specs (F) |
| 12 | Med | LIVE (H): resetdata backup, admin guard, pcall save; spec ResetData |
| 13 | Med | LIVE (C): complete-then-reroll paid once only (a paid quest is never rerolled); spec QuestReroll. Roles, daily Economy caps and non-Owner confirms LIVE in D2 (decision 5); spec AdminRoles |
| 14 | Med | LIVE (D4, decision 3): `AvatarConfig.HideFriendIds`; a bot wearing a friend's look carries no AvatarUserId (GetLook keeps it server-side) |
| 15 | Low | LIVE (L3): DataService:Stop fires ProfileReleasing for every loaded profile (once per player); QuestService:Stop credits the running match's leavers itself (it stops first, so the fire alone reached nobody); spec LowsAdmin |
| 16 | Low | LIVE (E): autosave tick in pcall |
| 17 | Low | LIVE (L2): the Saving / _writing / _reading flags always clear (the requests run in pcall; a throw is a failed request); spec LowsData |
| 18 | Low | LIVE (L2): never retried + 107, 403, 509, 511-513; the backoff jittered (DataConfig.RetryJitter 0.5, only with the real wait, never above the cap); spec LowsData |
| 19 | Low | LIVE (D4, decision 8): shutdown saves use `DataConfig.ShutdownRetry` (about 6 s worst case); spec DataSafety |
| 20 | Low | NOTE: one shared serial key (scaling); decision 8: sharding needs every old server gone first |
| 21 | Low | NOTE: Update deep copies (performance) |
| 22 | Low | LIVE (D4, decision 8): a `MigrationBackup` older than `MigrationBackupKeepDays` (30) is dropped on save; spec DataSafety |
| 23 | Low | NOTE: gift tokens hold another UserId (short-lived); decision 8: a note for the erasure runbook |
| 24 | Low | LIVE (E): SettingsChanged only when the update went through |
| 25 | Low | LIVE (G): an owned bundle's purchase becomes a gift token up to `MaxGiftTokensStored` (60); beyond it NotProcessedYet, never granted as nothing; Data/StoreService.spec |
| 26 | Low | LIVE (G): a paid gift receipt fits up to `MaxGiftTokensStored` (prompts still stop at 50; schema validate / reconcile use 60); ShopGifts.spec |
| 27 | Low | LIVE (G): a receipt that arrives between Init and Start waits for Start (10 s at most); after Stop it goes back to Roblox |
| 28 | Low | LIVE (G): failed name lookups remembered 60 s, the name cache starts over at 500, one lookup of a recipient outside the server per player every 3 s (TryAgain); "the answer shows whether a user owns a bundle" stays (the gift UX); ShopGifts.spec, Data/StoreService.spec |
| 29 | Low | LIVE (G): a coin / gem pack that would pass the balance cap is refused before its prompt (`BalanceFull`); a receipt still clamps; ShopGems.spec |
| 30 | Low | LIVE (G): undelivered gifts are retried every 120 s in the session (RetryTokensAsync, quiet) |
| 31 | Low | LIVE (G): the policy is written only for a player still in the server; after a failed read it is read again at 60 s and 300 s, and an opening answer re-sends the catalog |
| 32 | Low | LIVE (L1): Give takes 1..MaxGive per call (crates, consumables); Inventory/ConsumableService.spec moved to the cap; spec LowsMoney |
| 33 | Low | LIVE (L1): the purchase lock is released on every path (the locked section in pcall, the raise passed on); spec LowsMoney |
| 34 | Low | LIVE (L1): InventoryService:Owns answers a cosmetic with Ownership.owns (a title only when granted; latent today, every title is priced); spec LowsMoney |
| 35 | Low | LIVE (L1): only `RewardPolicy.RewardedSources` (Queue) pay, an unknown or missing source never; results without a valid MatchId pay nothing; Security/MatchSource, Data/RecentMatches, Quests/QuestService, Data/Integration/DataFlow specs moved; spec LowsMoney |
| 36 | Low | LIVE (E): the spawn-loadout cache is cleared when the selected loadout is saved |
| 37 | Low | NOTE: self-only (a client blocks its own Shop NEW badge) |
| 38 | Low | NOTE: bounded by the 2 s save tick |
| 39 | Low | LIVE (L1): a tier's item / crate is checked before it is marked (unknown or no room: refused, nothing changed); the answer says what was really added; spec LowsMoney |
| 40 | Low | LIVE (L2): the quest week and the mission day only roll forward (a stored period at most one ahead is kept). LEFT: paying finished but unclaimed dailies at rollover (product choice); spec LowsData |
| 41 | Low | DESIGN: a kick is the only consequence (no ban / record) |
| 42 | Low | NOTE: analytics ring buffer |
| 43 | Low | LIVE (L3): per-player watches disconnected on leave (QuestService, AdminDashboardService); spec LowsAdmin |
| 44 | Low | LIVE (L3): the walker collision loop runs again in Start; spec LowsAdmin |
| 45 | Low | NOTE: Stop leaves Init's installs (no effect on a live server) |
| 46 | Low | PARTLY LIVE (C, D3): freezes / flights end when the last admin leaves or a ranked match starts; one admin leaving while others stay keeps the freeze (owner pick) |
| 47 | Low | NOTE: the attributes replicate for the HUD |
| 48 | Low | LIVE (D2, decision 5): roles + confirms for non-Owner Economy commands |
| 49 | Low | LIVE (L3): broadcasts filtered with `Enum.TextFilterContext.PublicChat`; the audit and `logs` keep `[message]` / `[reason]`, never the typed text (other args stay); spec LowsAdmin |
| 50 | Low | LIVE (L3): `shutdown` asks DataService:RequestSave for everyone after the warning (the 10 s countdown unchanged). LEFT: a real admin setting for `bots` (design); spec LowsAdmin |
| 51 | Low | LIVE (L4): the description cache cleared on leave and filled only for present players; friend lists of humans gone longer than CacheSeconds dropped; a failed friend retried after FailedRetryAfter (120 s); spec LowsAvatar |
| 52 | Low | LIVE (L4) in part: publish in pcall; 1 s between build attempts; a "Missing" answer expires after 600 s. LEFT: staged / swap builds beside the lanes (a lane design pick; Chat 44 order); spec LowsAvatar |
| 53 | Low | NOTE: older method names still work |
| 54 | Low | NOTE: style (skip per the contract) |
| 55 | Low | NOTE: stale header comments (skip per the contract) |

**shared and client findings (server side)**

| Finding | Outcome |
|---|---|
| shared #2 | LIVE (D, D4): SecurityConfig is server-only; the lead removes the Shared copy (nothing reads it) |
| shared #3 | LIVE (S3, window 3, 11-13 03:4xZ): the new server module `SecurityService.ValidationConfig` (4233862557) holds the moved Movement / Squid / Weapon / SubWeapon / Melee / Network tolerances (59 fields, their comments with them); 30 files repointed or slimmed (5 Shared configs, 9 server readers, 16 specs), agreed with audit-gameplay (replayed offline). Stays in Shared ("client needs it"): Movement.Validation.SpeedWindow, Framework.Validation.IntervalTolerance, SlideConfig.Server, NetworkConfig MaxVectorMagnitude / MaxStringLength / MaxSequenceJump / MaxClientTimeSkew / MaxLagCompensation. Pre-check: a full-place grep (1952 scripts) found only the kept readers. Specs it touches: 169 passed, 0 failed (5 Play-mode integration specs skipped in Edit) |
| shared #6 | LIVE (C, D5) server side; the client display is audit-lobby-ui's (it has the checksum and a real row) |
| shared #7 | NOTE: the test bundle and product ids are the user's (owed before launch) |
| shared #8 | DESIGN / client: featured price badge |
| shared #9 | LIVE (E): a failed boot kicks current and future players on live servers |
| shared #17 | LIVE (E): the paid reroll's salt is an unseeded server random |
| shared #36 | LIVE (C, D3): `craterig` Studio only |
| shared #38 | LIVE (A) via server_match #2 |
| shared #40 | LIVE (E) via server_match #26 (the Gun Game ladder: owner pick) |
| shared #43 | DESIGN: unclaimed track tiers at a season reset |
| client_gameplay #4 | LIVE (B, D2) for ClientTime; the rest CONFIRMED (origin against history, active-slot weapon, rate / ammo / ink from server state, charge capped by the server clock) |
| client_gameplay #5 | CONFIRMED: server exemptions come from AdminService.Powers / the admin list, never the replicated attributes; D3 also ends powers at ranked start and when the last admin leaves |
| client_gameplay #6 | CONFIRMED: every client remote declares a rate limit (Net token bucket); state requests checked (Seq, state rules, swim needs friendly ink); slide server cooldown; bomb rate, cooldown and origin against history |
| client_gameplay #7 | CONFIRMED: rate limits; MapReady compared with the active map (MapReadyRules); settings / key binds validated field by field on Update |
| client_ui_lobby #5 | CONFIRMED (QueueCore / QueueRules / RankedService checks) + LIVE: ranked refused live while its storage is memory-only |
| client_ui_lobby #6 | CONFIRMED: `PartyFrom` honoured only with a live server-side GameInvite record |
| client_ui_lobby #11 | CONFIRMED: Kick / Promote / Invite / queue start leader checks on the server |
| client_ui_meta #2 | CONFIRMED: announce / shutdown / kick / ban text filtered on the server (FilterStringAsync; a filter failure refuses); context / audit text: server_meta #49, LIVE (L3) |
| client_ui_meta #3 | LIVE (C, D3): rigging Studio only |

### Cross-owner

- Weapon inspect: OK'd the one require line in `Tests.Weapons.InspectServer.spec`; conditions met (server module
  first; Weapons/InspectServer 28 / 0 after); it confirmed 35413256 live at 21:36Z. Its own rollback gates on the old
  checksum, so mine (which restores it) runs first.
- audit-lobby-ui: has CrateConfig 3158166577, a real `finalOdds` row, and the new refusal reasons (`CreateCooldown`,
  `MatchInProgress`, `Restricted` + its message, `NotInMatch`).
- audit-hud-ui (through the lead, 22:2xZ): client_ui_hud #9 `MatchId` on RewardGranted: LIVE (G, window 2)
  (ProgressionService.Progression; Data/Progression.spec's exact payloads; Net checks server→client payloads for shape and
  size only). client_ui_hud #13 (the kill's coin lines + `KillerStreak` / `FirstSplat` on CombatantEliminated):
  OPEN. DamageService builds and fires that (frozen) event before MatchMachine counts the streak, and per-kill coins
  exist only in the match-end Rewards maths: it needs DamageService asking MatchMachine, or a MatchMachine follow-up
  remote (a new Shared Remotes entry). The killer's live streak is already the replicated combatant attribute "Streak"
  (FinalGameplayHUD D11). The Data/ItemRarity gradient failure went to audit-hud-ui through the lead.
- audit-gameplay: OK'd the shared #3 hunks (replayed offline: 30 files + the module, 59 moved fields). Rollback order
  recorded with the lead and weapon-inspect: audit-server first (it restores the Shared fields), then weapon-inspect (its
  stored WeaponService_before reads NetworkConfig.MaxMuzzleOffset / Framework.Validation at require).

### For the lead to remove

- `ReplicatedStorage.Shared.Config.SecurityConfig` (1549596653): nothing reads it now (lead: next window, backup first).
  Note: my rollback needs it back (it refuses to run without it).

### Rollback

`rollback/rollback_1.lua` … `rollback_11.lua` (run in order; 11 parts since D6, see the note under Modular) then `rollback/rollback_run.lua`, one execute_luau each.
Parts 1–5 only store the reverse jobs (non-Archivable StringValues under `ServerStorage.DevTools.AuditServerRollback`;
part 1 also installs the edit helper); `rollback_run.lua` checks every live checksum is the after-checksum above and
that the Shared SecurityConfig exists again, dry-runs all 142 jobs (since D6; batches G and S3 included; MeleeConfig / NetworkConfig
(pure deletions) go back through context-diff hunks), then applies them all (all or none) and drops the
job store. Built by `tools/make_rollback.py`, which checks locally that every reverse hunk matches once and gives the
original text byte for byte. It keeps (no deletions) the server SecurityConfig and the 12 Audit/Server specs (they
fail once rolled back): the lead removes them if a rollback is ever run. The Shared SecurityConfig was removed by the
lead (backup `lead/backup/scripts`, 1549596653): restore it first. A profile holding 51–60 gift tokens when rolled
back would lose the tokens past 50 on its next load (the old reconcile cap): check `GiftTokens` counts first.
WeaponService (back to 833221792, weapon-inspect's gate value) is only ever restored inside this one all-or-none run, together
with the Shared SecurityConfig readers and (once shared #3 lands) the Shared configs' moved fields; never alone. Then, and only
then, weapon-inspect's own rollback may run (its stored WeaponService_before must never be restored by hand).

### Interpretation choices (lead answered 13:5xZ)

- resetdata keeps Currency and every crate-skin copy; KeyBinds reset: YES.
- D3 Studio-only = `craterig` only: YES (`crate` stays live; every crate grant is in the durable audit log, Source
  `admin:<UserId>`).
- Ranked lock fails open if MatchService can't be asked: OK, with a warning (at most once a minute).
- D5 paid crates = ShopCatalog crates (NeonArcade, CosmicVault): YES.

### Playtest observations the lead passed on (code read, no change; 15:0xZ)

- Duels join → 4v4 TDM in Studio: StudioTrip runs one trip at a time on an in-memory mock (fresh per Play); likely an
  earlier trip still active in that Play session.
- `fillink 1` rewrites only the turf-ownership grid; what shows is the client redraw.
- `pausetimer on` holds MatchMachine's clock; a rotation round's HUD may count RotationService's RoundEndsAt. Both
  commands are ranked-locked by D3.

### Live checks I can't do from Edit mode

- Two servers: the lock / still-saving kick (server_meta #3) and the re-queue after leaving a match (server_match #1).
- PolicyService answer for a restricted account (D5); the audit flush to the store on a live server and at shutdown.
- A failed boot kicking players (shared #9); the Dummy mode absent on a live server (server_match #26).
- server_match #19 #22 #23 #37 (listed LIVE CHECK above).
