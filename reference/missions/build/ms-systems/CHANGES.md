# ms-systems — Missions build: systems (daily, claim, track) — CHANGES

Session "Missions build: systems (daily, claim, track)" (ms-systems), 2026-11-04. Lead: "Missions page design plan".
Contract: `reference/missions/build/CONTRACT.md` §3–§6. Plan: `reference/missions/PLAN.md` §4, D2 D3 D4 D5 D7 D8 D17 D18.
Checksums are `(h * 31 + byte) mod 2^32` over the UTF-8 source, with the byte count.
Local copies: `before/` (live sources as pulled), `after/` (patched), `code/` (my new scripts), `patches/` (the exact-string
edits as JSON, applied with `tools/patch.py`), `tools/extract.py` (turns a JSON pull into files, checking sums).

## New scripts (mine)

| Studio path | Bytes | Sum | What |
|---|---|---|---|
| ReplicatedStorage.Shared.Config.MissionsConfig | 5636 | 2386452760 | numbers: 6 a day at Easy, 250 coins + 10 gems, specials 500 / 1000 + 25, XP 50 / 100, 19 tiers × 200 XP, tier rewards, messages |
| ReplicatedStorage.Shared.Missions (Folder) | | | |
| …Missions.MissionsDay | 1768 | 2233444994 | UTC day index, ResetsAt (00:00 UTC) |
| …Missions.MissionsDraw | 13476 | 1556350176 | the 6-slot daily draw (QuestCatalog at Easy, seeded per player + day, no duplicate template, category spread, yesterday avoided), RESET redraw, top-up, swap, catalog check |
| …Missions.MissionsRules | 11912 | 2914574301 | prepare (first draw / rollover / season), counting (QuestMatch), claim checks, mark, RESET rules |
| …Missions.MissionsStore | 11805 | 3751680310 | the stored field: reconcile (repair, never wipe) + strict validate |
| …Missions.MissionsTrack | 8906 | 577975506 | XP → tiers, reward names, claimable, the track view, config check |
| …Missions.MissionsView | 8567 | 452033345 | ProfileView.Missions (CONTRACT §3), claimableCount, row, sample (MS.DATA) |
| ServerScriptService.Server.Services.MissionsService | 17782 | 3831125635 | the unit: draw on load + 00:00 UTC timer + safety tick, QuestService.Events → Feed, the two request handlers, DevCommand |
| …MissionsService.MissionsCore | 26630 | 2527589990 | the writes over injected deps: Ensure, Feed, Claim (one Update), Reset, Notify answers, admin tools |
| StarterPlayer.StarterPlayerScripts.Client.Controllers.MissionsController | 16067 | 2064279189 | CONTRACT §5 client API + DevBridge; MissionComplete → the Quest Completed banner with "Claim it in Missions". **Changed by the lead 2026-11-05** (user: "Hide it"): no banner while Missions is open (env `MissionsOpen`, Stats.BannersHidden; Completed still fires). It was 14594 / 839180535. Record: `build/CHANGES.md` "Banner hidden while Missions is open" |
| ServerScriptService.Server.Services.AdminService.Commands.missions | 6580 | 2958186424 | admin `missions` (Data, Order 446): complete n / set n v / xp v / newday / resetuse. Fix 2: Run maps the active args per action (v1 5967 / 2116763534 is in `code_v1/`) |
| ServerStorage.Tests.Missions (Folder) | | | created with execute_luau (a Folder can be parented into Tests; scripts can't) |
| …Tests.Missions["MissionsRules.spec"] | 22705 | 2824657089 | the pure Shared/Missions modules + the two validators |
| …Tests.Missions["MissionsService.spec"] | 30997 | 834692189 | MissionsCore on Data.Support (claims, specials, RESET, tiers, Notify, admin tools, ProfileView, the QuestTracker hook + "weekly payout exactly as before"). Fix 2 adds the admin command run the AdminService way (v1 24823 / 2774889839 is in `code_v1/`) |
| …Tests.Missions["MissionsController.spec"] | 11309 | 3128045840 | the client controller on a fake env + the QuestToast Claim line. History: first push 10096 / 3393775857 (kept in `code_v1/`); fix 1 below → 10182 / 3076861993; **the lead's banner change 2026-11-05** → 11309 / 3128045840 (fake env `Open`, one new case; Missions/MissionsController 10 / 0) |

The specs were created by multi_edit as `MissionsRulesSpec` / `MissionsServiceSpec` / `MissionsControllerSpec`, then
renamed to `X.spec` after the sum and compile checks.

## Edits to shared scripts (exact strings)

All pushed 2026-11-05 ~03:45–03:52 UTC (Studio 5ba61b59-…, after the lead's "Studio go"), in PUSH_PLAN.md order. Each
"before" was re-checked live right before its write, and each "after" + `loadstring` compile right after it. The three
files the Shop had pushed first (RequestSchemas, Types.Net, RemoteFuzz.spec) were patched on top of the Shop's versions,
and every Shop line is kept.

| # | Script | Before | After | Edit |
|---|---|---|---|---|
| | ServerScriptService.Server.Services.DataService.ProfileSchema | 71733 / 1876010779 | 73790 / 2096706258 | field `Missions`, additive at v12 like Gems: header, requires, type, KNOWN_FIELDS, reconcile (+ result), validate, toView `extended.Missions` |
| 1 | ServerScriptService.Server.Services.QuestService.QuestTracker | 26864 / 1273504625 | 27979 / 3204099614 | `deps.OnEvents?` / `_onEvents`; Feed hands every counted batch to it first (pcall'd, warns on error) |
| 2 | ServerScriptService.Server.Services.QuestService | 27822 / 2849562403 | 28506 / 3080298527 | `QuestService.Events` Signal<(Player, { QuestEvent })>, fired from the tracker's OnEvents |
| 3 | ReplicatedStorage.Shared.Networking.RequestSchemas | 8277 / 4125118540 (Shop's) | 9690 / 2564921544 | MissionsConfig require, `claimMission` (Kind oneOf + Slot per kind), `RequestMissionsReset = { Day }` |
| 4 | ReplicatedStorage.Shared.Networking.Remotes | 14526 / 3366987199 | 15464 / 3635151554 | c2s `RequestClaimMission` (8 / 4) and `RequestMissionsReset` (2 / 0.5), owner MissionsService |
| 5 | ReplicatedStorage.Shared.Types.Net | 25187 / 3956711361 (Shop's) | 27045 / 731171658 | ClaimMissionRequest, MissionsResetRequest, MissionClaimResult, MissionsResetResult, MissionComplete |
| 6 | ServerStorage.Tests.UIKit["Contracts.spec"] | 18973 / 111155307 | 20727 / 3339461220 | REQUESTS entries, count 14 → 16, accepts / rejects |
| 7 | ServerStorage.Tests.QA.Integration["RemoteFuzz.spec"] | 24973 / 733388993 (Shop's) | 25555 / 2288196285 | templates: Claim {Kind "QaNoSuchKind", Slot 99}, Reset {Day 1} |
| 8 | StarterPlayer…Controllers.QuestController.QuestToast | 34113 / 574308555 | 35064 / 225728625 | `Claim` item flag → subtitle "Claim it in Missions" (ClaimFormat attribute), Inspect.Claim |
| 9 | ServerScriptService.Server.Bootstrap | 6856 / 3522959849 | 7553 / 545651548 | DevBridge `"Missions"` → MissionsService:DevCommand |

Dotted names (`Contracts.spec`, `RemoteFuzz.spec`, `MissionsController.spec`) defeat multi_edit's path. They were edited
with `tools/ses_edit.py`, which builds an ASCII-only Luau snippet. The snippet refuses unless the live sum is the expected
"before", applies the same exact-string edits (each found exactly once), checks the result's sum and compile, then writes
through `ScriptEditorService:UpdateSourceAsync`, which only writes if the source is unchanged. No rename of a script I
didn't create.

Fix 1 (MissionsController.spec, mine): the first run failed one case ("expected: 1 to be 2"). The controller does fire
`Changed(nil)`, but `table.insert(env.Views, nil)` adds nothing. The spec now records `false` for a nil view
(`patches/MissionsControllerSpec_fix1.json`), 10096 / 3393775857 → 10182 / 3076861993.

## Fix 2 (2026-11-05): admin `missions <player> xp <n>` always failed. PUSHED ~12:25 UTC and verified (see the end of this section)

The lead's live playtest (admin bar, Studio log 12:13:31Z and 12:14:35Z) showed "LiamBorn ran missions me xp 100: failed,
Pick an amount of XP from 1 to 100000". The AdminPanel's xp failed the same way.

- **Cause:** AdminService hands Run only the ACTIVE args, in order. Its Dispatcher runs `ArgWalk.active(def.Args, wire)`,
  then `pcall(def.Run, ctx, table.unpack(parsed, 1, #active))`. `slot` is active for complete / set and `amount` for
  set / xp. So `xp 100` arrived as `(target, "xp", 100)`: the amount landed in the `slot` parameter and `value` was nil.
  complete / set / newday / resetuse were never affected, and the lead confirmed them live. No spec ran the command,
  so nothing caught it. Admin/Catalog only validates the definition.
- **Fix (Commands.missions):** Run now takes `(ctx, target, action, first, second)` and maps them per action:
  complete / set → slot = first, value = second; xp → value = first, or second when a caller passes the inactive slot
  as nil. A header note was added. The Args definition (catalog, panel prompts) is unchanged.
- **Spec (MissionsService.spec, mine):** a new describe block, "admin command `missions`, run the way AdminService runs
  it". It holds 3 cases that drive Run through the real `Shared.Admin.ArgWalk`, as the Dispatcher does:
  - xp 100 → `(target, "xp", 100)` adds 100 track XP, and the result line shows tier / claimable;
  - complete 3 / set 4 5 / resetuse / newday each get their values in the right places;
  - refusals (xp 0, xp 100001, set without a progress, complete without a slot) write nothing.

  One header bullet was added too.

| Script | Before | After (live, read back) | Patch | Push snippet |
|---|---|---|---|---|
| ServerScriptService.Server.Services.AdminService.Commands.missions | 5967 / 2116763534 | 6580 / 2958186424 | `patches/missions_cmd_fix2.json` | `push/fix2_missions_cmd.luau` |
| ServerStorage.Tests.Missions["MissionsService.spec"] | 24823 / 2774889839 | 30997 / 834692189 | `patches/MissionsServiceSpec_fix2.json` | `push/fix2_MissionsServiceSpec.luau` |

The v1 sources are kept in `code_v1/`, and `code/` holds the fixed ones. Each push snippet is an ASCII-only Luau snippet
from `tools/ses_edit.py`. It refuses unless the live sum is the "before", applies the exact strings (each once), checks
the "after" sum and a `loadstring` compile, then writes through `ScriptEditorService:UpdateSourceAsync`. The result
should print `applied=true live <after>`. No local Luau runtime exists, so the first compile and run happen in Studio.
**Pushed** 2026-11-05 ~12:25 UTC under the lead's playtest lock (Studio 5bfbe2fc-…, Edit), after the lead's "Studio go".
A read-only check right before showed both "before" sums live, plus Shared.Admin.ArgWalk at 5675 / 212465928 (the copy
read for this fix). Each snippet printed `applied=true live 6580 / 2958186424` and `applied=true live 30997 / 834692189`.

Filtered runs (Edit mode, one at a time, no Play, no full suite):
- `Missions` **114 / 0 / 0** (12:26:47Z, read from Studio's log after the call dropped with "Target is not reachable",
  like the first Missions run on 11-04). The filter now also matches other sessions' specs, Lobby.MissionsInk /
  MissionsRouting / MissionsScreen, so the count is above 82.
- `Missions/MissionsService` **21 / 0 / 0** (18 before, plus the 3 new cases).
- `Admin/Catalog` **7 / 0 / 0**.

## Spec runs

- Data/ProfileSchema 21 / 0 / 0, Data/Migrations 67 / 0 / 0 after the ProfileSchema edit.
- After the push (2026-11-05, Edit mode, one filtered run at a time; passed / failed / skipped):
  - Missions 78 / 1 / 0 (fix 1 above), then **79 / 0 / 0**
  - UIKit/Contracts 10 / 0 / 0
  - Damage/NoClientDamage 3 / 0 / 0
  - Quests/QuestService 33 / 0 / 1
  - Admin/Catalog 7 / 0 / 0
  - Shop/StorePacks 15 / 0 / 0
  - Data/StoreService 21 / 0 / 0
  - Core/Contracts 10 / 0 / 0 and Foundation/Net 34 / 0 / 0, extra runs: both specs check every remote
  - QA/Integration/RemoteFuzz 0 / 0 / 1: it only runs in a playtest, so that run is owed with the lead's suite
- After fix 2 (2026-11-05 ~12:26 UTC, Studio 5bfbe2fc-…): Missions 114 / 0 / 0 (the filter now also matches the Lobby
  Missions* specs), Missions/MissionsService 21 / 0 / 0, Admin/Catalog 7 / 0 / 0
- The full suite was not run (the CONTRACT forbids it for build sessions).

## Live checks owed (playtests are the lead's)

1. Boot: the Loader boots `Services.MissionsService` (Dependencies DataService, QuestService) and the client boots
   `Controllers.MissionsController` with no boot error. Studio profiles then carry `Missions` (6 daily slots, today's Day).
2. A real match counts dailies through `QuestService.Events`. A finished one shows the Quest Completed banner with "Claim
   it in Missions" and pays nothing.
3. CLAIM through the screen (ms-screen's binder): coins + gems + 50 XP in one write, a second click refused
   AlreadyClaimed, and the PASS badge count follows.
4. RESET once a UTC day (`{ Day }`): AlreadyUsed on the second try, and Stale after midnight on an old screen.
5. Weekly3 after the 3 weekly quests, Daily3 after 3 daily claims, tier claims (XP boost, Fresh Ink title, Street
   Paint / Koi crates; Tidal Wave → 500 coins when already owned).
6. Rollover: DevBridge `Missions {Action = "Clock", Offset = …}` past 00:00 UTC draws a new day mid-session.
7. QA/Integration/RemoteFuzz in a playtest: both templates refused, and nothing paid or reset.
8. The admin `missions` command from the AdminPanel (complete / set / xp / newday / resetuse). Lead's playtest
   2026-11-05: complete / set / resetuse PASSED from the admin bar and newday was run (Day 20762). **xp FAILED**. Fix 2
   (above) was pushed ~12:25 UTC, so `missions me xp 100` from the admin bar and the panel is owed live again.

Seen in Studio's log (2026-11-05): `ApplicationState … IsCloudEdit=true`, so WIP is a cloud-edit (Team Create) place
and edits are saved as made.

## Decisions taken here (the contract left them to ms-systems)

- **RESET payload `{ Day }`** instead of `{}`: the UTC day the client's view shows (MissionsController fills it). A RESET sent
  after midnight on a stale screen is refused `Stale` instead of resetting the fresh day, and RemoteFuzz's template
  (`Day = 1`) can never reset the Studio player.
- **Tier 16 title = Tidal Wave** (`TidalWave`, Epic): the plan's "INK MASTER" is not a live title (Shared/Config/TitleConfig
  has 24 titles). Change `MissionsConfig.Track.Rewards[16].ItemId` once a real INK MASTER title exists.
- **Tiers 1–12** (my call, same kinds as 13–19): 100 coins, 5 gems, XP boost, 150 coins, quest reroll, 10 gems, 200 coins,
  coin boost, 10 gems, title Fresh Ink, 250 coins, Street Paint crate.
- **Kinds**: rows use `Coins | Gems | Item | Crate | Title` (Crate is its own kind, as CONTRACT §3's Next sample).
- **Unclaimed dailies are forfeited at 00:00 UTC** (a new day draws 6 new rows); the track XP stays.
- **Daily draw** excludes `Scope = "Round"` templates (none have an Easy target today).
- **A duplicate title** pays `DuplicateTitleCoins` (500).
