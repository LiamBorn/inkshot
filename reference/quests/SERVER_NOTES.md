# Weekly quests: server helper notes (2026-10-10)

Server side of the weekly quests build (CONTRACT.md §2, §3, §4, §5, §7 "server helper"). Everything is live in WIP
(Edit mode only; no playtest was started). Before / after copies: `code/server/before/`, `code/server/after/`
(admin commands in `code/server/after/commands/`). Checksums: `h = (h * 31 + byte) % 2^32` (`code/cks.py`).

## Read this first (outside the contract or different from it)

1. **DataService got a small hook (not in my §7 list; the task allowed it).** `DataService.ProfileReleasing:
   Signal<(Player)>` fires in DataService's PlayerRemoving handler, right before `task.spawn(ReleaseAsync)`.
   Why: `ReleaseAsync` sets `profile.Releasing` immediately and every later `Update` answers "Released".
   `MatchService.ParticipantLeft` (disconnect) comes from CharacterService's own PlayerRemoving handler, and the
   engine doesn't guarantee which handler runs first. So a leaver's last quest write could be lost. QuestService
   now writes a leaver's pending damage and round stats in `ProfileReleasing` and also in `ParticipantLeft`,
   whichever comes first. It counts each match and combatant once. Three lines plus the header note.
2. **Leavers count Turf and Score only.** CONTRACT §3 says "Leavers: ParticipantLeft → count from what's known".
   QuestConfig's comment says turf and round score need the player deployed at the end. The fix I chose: a
   leaver with at least `MinRoundSeconds` of play in the round adds its Turf (TurfPoints so far) and its round
   Score (MatchScore over its stats so far, plus the flags QuestService saw it capture). It never gets
   RoundPlayed, Win, PositiveRound, TopFive, Mvp or Coins (leavers aren't paid). MatchService doesn't expose a
   leaver's PlayedSeconds, so QuestService measures it from the player's `Deployed` attribute (reset when play
   starts) and caps it at `LeaveInfo.Elapsed`.
3. **Impossible quests include removed or disabled templates.** PLAN §10 says "a removed template's quest stays
   until the reset". CONTRACT §3 says to swap what `QuestDraw.possible` rejects, and `possible` rejects unknown and
   disabled templates. I followed the contract: such a quest can never move, so it's swapped (if unpaid) on the
   next load or safety tick.
4. **Catalog grammar (lead's file, not changed):** `Wins` Easy reads "Win 1 rounds". `CtfWins` and `TdmWins`
   Easy read "Win 1 Capture the Flag rounds" and "Win 1 Team Deathmatch rounds".
5. `questweek <player>` = `QuestService:Redraw`: "a fresh draw for this week" behaves like the reset. The current
   templates become LastWeek, so the draw avoids them, and three new quests start at 0. Because the seed is per
   (user, week), drawing again without that avoid list would return the same quests.

## Scripts (old → new checksum)

| Script | Old | New | What |
|---|---|---|---|
| `ServerScriptService.Server.Services.DataService.Migrations` | 3206413282 | 3355783956 | `CurrentVersion` 6, `Steps[5] = v5ToV6` (adds `Quests = { Week = 0, Slots = {}, LastWeek = {} }` if missing; pure; same pattern as v4ToV5) |
| `…DataService.ProfileSchema` | 3573625768 | 1758441117 | v6: `QuestSlot` / `QuestsData` types, `Quests` in `ProfileData`, `KNOWN_FIELDS`, `new`, `reconcile` (repairs slot by slot, never wipes), `validate` (CONTRACT §2), `toView` → `ProfileView.Quests`; `MaxQuestSlots` (= SlotsPerWeek), `QuestTextLength` 80 |
| `ReplicatedStorage.Shared.Types.Player` | 1990717108 | 2196381239 | `QuestSlotView`, `QuestsView`, `ProfileView.Quests: QuestsView?` |
| `…Services.DataService` | 388338565 | 3072254915 | `ProfileReleasing` signal (item 1 above) |
| `…Services.ProgressionService` | 2828110352 | 2860075566 | `Granted: Signal<(Player, { MatchId, Currency, Xp })>`, fired per report after a real grant (not dry runs, not duplicates) |
| `…Services.MovementValidationService` | 1453936231 | 516631113 | `Launched: Signal<(CombatantId)>`, fired in `notePads` where `GrantLaunch` is called, at most once per launch (take-off frames that touch the pad again within half the pad's flight time are the same launch); `launchedAt` is cleared on CombatantRemoving |
| `ServerScriptService.Server.Bootstrap` | 2339383294 | 1869170949 | DevBridge `"Quests"` command → `QuestService:DevCommand` (Studio only) |
| `…Services.QuestService` **new** | – | 2697512708 | the service (wiring, gates, reset timer, safety tick, damage flush loop, leavers, Notify) |
| `…Services.QuestService.QuestTracker` **new** | – | 355752142 | the rules over profiles: draw / swap / fill / settle, Feed, pay, Round scope, damage batching, round end, admin calls, Notify payload |
| `…Services.QuestService.QuestFeats` **new** | – | 820725323 | splats → events (Splat, DoubleSplat, Dominating, Revenge, Assist), flag captures |
| `…Services.QuestService.QuestGate` **new** | – | 1757998420 | which rounds, players and result rows count; result row → round-end info |
| `…AdminService.Commands.quests` **new** | – | 4014110120 | `quests <player>` (Order 440) |
| `…AdminService.Commands.quest` **new** | – | 3373022537 | `quest <player> <slot 1-3> <set\|complete\|reroll> [progress]` (Order 445) |
| `…AdminService.Commands.questweek` **new** | – | 2831398081 | `questweek <player>` (Order 450) |
| `ServerStorage.Tests.Data.Fixtures.ProfileV6` **new** | – | 3589405209 | golden v6 = ProfileV5 + Quests in use (paid, started, fresh slot; LastWeek) |
| `ServerStorage.Tests.Data.Migrations.spec` | 1459978941 | 3529485251 | version pins 5 → 6, golden v5 now migrates, new "v5 -> v6" block (7 tests) |
| `ServerStorage.Tests.Data.ProfileSchema.spec` | 1889248825 | 410646027 | v6 default, view `Quests`, new view test |
| `ServerStorage.Tests.Data.RecentMatches.spec` | 4058173713 | 2642507028 | version pins 5 → 6 |
| `ServerStorage.Tests.Data.Integration.DataFlow.spec` | 2966579783 | 3232091920 | (playtest only) view has `Quests`, schema ≥ 6 |
| `ServerStorage.Tests.Quests.QuestService.spec` **new** | – | 259887569 | 33 tests (below) |
| `ServerStorage.Tests.Quests.QuestServiceLive.spec` **new** | – | 1800027409 | playtest-only and read-only: booted, quests drawn this week, in the view; skipped in Edit |
| `ServerStorage.Tests.Admin.QuestCommands.spec` **new** | – | 2580884303 | 13 tests, including an isolated `AdminService.new` pipeline |

No spec pins the admin command count (Catalog.spec checks every module's shape). There are 37 commands now.
No new remote, so RemoteFuzz, RequestSchemas, Core/Contracts and NoClientDamage are unchanged.

## How it works (short)

- **Data (v6):** `reconcile` keeps a slot only if it's fully valid after light repairs: unknown fields dropped,
  Progress floored and clamped to 0..Target, a bad DoneAt set to 0. A slot with an unreadable identity, target,
  reward or `Paid` flag is dropped: never paid twice, never guessed. LastWeek is deduplicated to at most 3. A
  non-table `Quests` becomes the empty default. Nothing else in the profile changes. `validate` follows CONTRACT
  §2: at most 3 slots and 3 unique LastWeek ids, whole numbers, Target ≥ 1, Progress 0..Target, Reward Kind a short
  string and Amount 0..CurrencyMax, Text ≤ 80, Variant `{ Weapon? }`, DoneAt ≥ 0, Paid boolean, no unknown
  fields. The view's `ResetsAt` is `QuestWeek.resetsAt(Week)`, or 0 while Week is 0.
- **Every write is one `DataService:Update`** that first "prepares" the quests:
  - a new week draws (`QuestDraw.draw`, LastWeek = the old slots' templates);
  - otherwise unpaid impossible slots are swapped (`QuestDraw.replace`), tiers missing after a reconcile drop are
    drawn again (tier order kept), and a done-but-unpaid payable slot is paid.

  So a week that turns mid-round counts later events on the new quests.
- **Completion:** Progress = Target, DoneAt = now, Paid = true and Currency (floored, clamped to CurrencyMax), all
  in the same Update. Then `RequestSave`, `Completed:Fire(player, index, slotCopy)` and
  `Net.Server.FireAll("Notify", { Kind = "QuestComplete", Text, Data = { UserId, CombatantId, Slot, Tier, Week,
  Reward } })`. `CombatantId` is set while the player is in the match (`IsInMatch`) or `Deployed`, else nil. A
  Paid slot never pays again.
- **Writes are skipped** when no unpaid slot counts an event; QuestService keeps a cached copy of each player's
  quests to know this.
- **Gates (QuestGate):**
  - Live events count only in Playing / FinalPhase of a round that isn't NoRewards, isn't Custom or Test, and
    isn't the Dummy mode.
  - The player must be real (Kind "Player"), deployed (`MatchService:IsInMatch`) and loaded.
  - Bot victims count while `CountBotVictims` (this applies to splats, assists and damage).
  - Results count only by the payout's rules (RewardPolicy).
- **Timing:**
  - Weekly reset: `task.delay` to `resetsAt + 1`, plus `ensureAll` every `SafetyTickSeconds`.
  - Damage is flushed every `DamageFlushSeconds` as whole HP; the fraction waits for the next flush. A player's
    damage is also flushed on leave, and everyone's on `Stop`.
  - Round values reset on `MatchStarted`.
- **Draw context:** owned item ids are every inventory copy's ItemId. Modes come from `RotationConfig.Maps`
  (TDM, CTF). `JumpPads` is true when a rotation map in `ServerStorage.Maps` has pads (`JumpPads.Collect`);
  TestingMap has 6.
- **DevBridge (Studio):** `DevBridge:Invoke("Quests", { Action = "Get" | "Ensure" | "Feed" | "Set" | "Complete" |
  "Reroll" | "Redraw", UserId?, Slot?, Value?, Event? })`. For example `{ Action = "Complete", Slot = 1 }` pays a
  quest and fires the Notify, which is handy for checking the eruption in a playtest.

## Specs and results (Edit mode, FreshRequire TestRunner)

| Filter | Result |
|---|---|
| `Data/` | PASSED 256, 0 failed, 2 skipped (the playtest-only integration specs) |
| `Quests/` | PASSED 74, 0 failed, 1 skipped: QuestRules 19 + QuestService 33 + the client helper's QuestPanel / QuestBurst; QuestServiceLive skipped in Edit |
| `Admin/` | PASSED 364, 0 failed, 1 skipped. One earlier run had `Admin/AdminController` "pulls the catalog once IsAdmin turns true" fail once; it passed alone twice and in the next full `Admin/` run. It's a client-controller timing flake, not touched by this build |
| `Movement/` | PASSED 85, 0 failed, 1 skipped |
| `Foundation/` | PASSED 230, 0 failed, 1 skipped |
| `Core/` | PASSED 47 |
| `Social/Structure`, `Damage/NoClientDamage` | PASSED 8 / 3 |

`QuestService.spec` (Data.Support ProfileManager + MockDataStore + fake clock) covers:
- **Draw:** a new week draws (the same as `QuestDraw.draw`); the same week keeps its quests with no write; the
  next week draws and avoids last week; a reset while online redraws on the next write or Ensure; an impossible
  unpaid quest is swapped while a paid one stays; a dropped tier is drawn again; a done-but-unpaid quest is paid
  on load, once; Disabled does nothing.
- **Payout:** a completion pays exactly once in the Paid write, with RequestSave, Completed, and the CONTRACT §4
  Notify payload compared field by field. Two finishing events, in two writes or in one, pay once. One splat that
  finishes two quests pays both. Coins clamp at CurrencyMax.
- **Counting:** weapon, head-hit, grenade and distance filters; no write when nothing counts.
- **Round scope:** the best round is kept (splats and round score).
- **Damage batching:** nothing is written until the flush; whole HP only; the fraction waits.
- **Round end:** MinRoundSeconds (119 → nothing, 120 → counted); wins only in the quest's mode; a leaver counts
  Turf and Score only; top 5, MVP, positive rounds and coins (too short, or left → none); `QuestGate.roundInfo`
  reads Win, Showcase Top / Mvp / Score and the MatchScore fallback with CTF captures.
- **Gates:** phases, NoRewards, Custom, Test, Dummy, Enabled; bots are never quest owners; bot victims follow
  `CountBotVictims`.
- **Feats:** credits, assists, double splat once per chain (ended by being splatted), Dominating at KillRewards'
  streak, revenge once, non-counting victims still move streaks.
- **Admin calls:** set (clamped) completes and pays, AlreadyDone, NoQuest, BadArgs; reroll keeps the tier and
  starts at 0; redraw avoids the current quests; NotLoaded.
- **API:** QuestService exposes the CONTRACT §3 API.

## Open items / for the lead

- **Not playtested:** QuestService has never booted in a running server. `Init` and `Start` were run once through
  FreshRequire in Edit mode: neither errors or yields, and `Stop` is clean. First playtest checks:
  1. `DevBridge:Invoke("RunTests", { Filter = "Quests/QuestServiceLive" })`
  2. `DevBridge:Invoke("Quests", { Action = "Get" })` → three quests for this week
  3. `{ Action = "Complete", Slot = 1 }` → +coins, Notify, eruption
  4. a real splat in a rotation round moves a quest

  PLAN §9's play-mode `QuestLive` mutating spec (a real credited splat, a real payout) is not written; it needs
  a live round.
- **Schema v6 is live in Studio.** Studio profiles saved from now on are v6. Rolling back means restoring
  Migrations, ProfileSchema and Types.Player together. A v5 server reads v6 profiles as Future, which is
  read-only and never saved, until v6 is back.
- `resetdata` (admin) resets `Quests` to the empty default (Week 0) because it copies `ProfileSchema.new`. The
  player gets a fresh draw within 60 s (safety tick) or on their next counted event, and can earn that week's
  quests again. That fits a full reset, which also sets coins to 0. `quest … reroll` and `questweek` can likewise
  let a quest be paid again; both are admin tools.
- If an admin `endround` with NoRewards (or a `time` with NoRewards) changes a round at its end, quest progress
  already counted live in that round stays. Round-end sources are skipped, as the payout skips them.
- Jump pad launches: a feet path that enters a pad's launch column from above (walking off a deck) is sanctioned
  as a launch by the validator, so it counts too.
- `Shared.Types.Net` was not touched; `Notify.Kind` is a plain string.
