# Weekly quests: what changed (WIP place, 2026-10-10)

User request: "Execute this plan" ([PLAN.md](PLAN.md)). Every §12 decision is the recommendation, except two the
user gave the UI tweening session: **TAB is keyboard only** and the board shows **only in rounds**.

Built by the lead plus two helpers on the [CONTRACT.md](CONTRACT.md) interfaces. Full helper reports, with every
detail and the playtest helpers:
- [SERVER_NOTES.md](SERVER_NOTES.md): data, QuestService, signals, admin commands;
- [CLIENT_NOTES.md](CLIENT_NOTES.md): the quests panel, the eruption, the call-out, the lobby coin hold.

The TAB board itself (StarterGui.UI.LeaderboardQuestsScreen, Keys, ScreenPolicy, InputConfig, MatchHud's
LeaderboardScreen binder) was made live by the UI tweening session: `reference/leaderboard_live/CHANGES.md`.

## What a player gets

- **3 quests a week** (Easy 250, Medium 500, Hard 1,000 coins), drawn per player from 27 templates (~90 quests),
  never two of one category, guns only from the ones they own, mode quests only for modes in the rotation, and
  not last week's templates. New quests every **Monday 00:00 UTC**.
- **Hold TAB in a round:** the board shows the Quests panel on its left: text, progress bar and count, reward,
  "New quests every week", the countdown ("6D 23H 59M / Till reset"), and a done look (lime bar, "Done!", check).
- **Finishing a quest pays at once.** About 50 coins erupt from the player in three waves, rain down with gold
  splats and pour back into them. A "QUEST COMPLETE!" call-out shows the quest and "+500 Coins" counting up.
  Everyone in the round sees the eruption on that player. If you're splatted it waits for the respawn; at the
  round end it waits for the show and plays in the lobby from your lobby avatar, while the lobby coin counter
  counts up.
- **Counting is server-only.** Real, deployed players, live phases only. Custom, test, NoRewards and Dummy rounds
  count nothing. Splats on bots count. No client→server remote was added.

## Scripts

Checksums are `(h * 31 + byte) mod 2^32`. "–" = new.

**Lead (shared):**

| Script | Old | New |
|---|---|---|
| `ReplicatedStorage.Shared.Config.QuestConfig` | – | 675480229 |
| `ReplicatedStorage.Shared.Config.QuestCatalog` | – | 335427660 |
| `ReplicatedStorage.Shared.Quests.QuestWeek` | – | 4251646784 |
| `ReplicatedStorage.Shared.Quests.QuestDraw` | – | 2213383849 |
| `ReplicatedStorage.Shared.Quests.QuestMatch` | – | 1158161881 |
| `ServerStorage.Tests.Quests.QuestRules.spec` | – | 2151298075 |

**Server helper:**

| Script | Old | New |
|---|---|---|
| `…DataService.Migrations` (schema 6, step v5→v6) | 3206413282 | 3355783956 |
| `…DataService.ProfileSchema` (the `Quests` field) | 3573625768 | 1758441117 |
| `ReplicatedStorage.Shared.Types.Player` (`ProfileView.Quests`) | 1990717108 | 2196381239 |
| `…Services.DataService` (`ProfileReleasing` signal) | 388338565 | 3072254915 |
| `…Services.ProgressionService` (`Granted` signal) | 2828110352 | 2860075566 |
| `…Services.MovementValidationService` (`Launched` signal) | 1453936231 | 516631113 |
| `ServerScriptService.Server.Bootstrap` (DevBridge "Quests") | 2339383294 | 1869170949 |
| `…Services.QuestService` | – | 2697512708 |
| `…QuestService.QuestTracker` | – | 355752142 |
| `…QuestService.QuestFeats` | – | 820725323 |
| `…QuestService.QuestGate` | – | 1757998420 |
| `…AdminService.Commands.quests` / `quest` / `questweek` | – | 4014110120 / 3373022537 / 2831398081 |
| `Tests.Data.Fixtures.ProfileV6` | – | 3589405209 |
| `Tests.Data.Migrations.spec` | 1459978941 | 3529485251 |
| `Tests.Data.ProfileSchema.spec` | 1889248825 | 410646027 |
| `Tests.Data.RecentMatches.spec` | 4058173713 | 2642507028 |
| `Tests.Data.Integration.DataFlow.spec` | 2966579783 | 3232091920 |
| `Tests.Quests.QuestService.spec` | – | 259887569 |
| `Tests.Quests.QuestServiceLive.spec` | – | 1800027409 |
| `Tests.Admin.QuestCommands.spec` | – | 2580884303 |

**Client helper:**

| Script | Old | New |
|---|---|---|
| `Client.Controllers.QuestController` | – | 4078719856 |
| `…QuestController.QuestPanel` | – | 4185004762 (helper 4046113721 + lead playtest fixes) |
| `…QuestController.QuestEvents` | – | 3928094170 (helper 973761430 + `extend`) |
| `…FXController.QuestBurst` | – | 1287451158 (helper 2183742987 + the queued hold) |
| `…FXController` (Notify handler, `QuestBurst`, DevBridge) | 2487433968 | 3855807858 |
| `…UIController.MatchHud.Screens.HudCallouts` (QuestComplete call-out) | 3802280771 | 1789713235 |
| `…LobbyController.ProfileAdapter` (coin hold) | 125508214 | 4189807695 |
| `…LobbyController` (re-applies the hold when it ends) | 2654213998 | 1153712393 |
| `Tests.Quests.QuestPanel.spec` | – | 3748589286 |
| `Tests.Quests.QuestBurst.spec` | – | 216768262 (helper 3440054223; hold-change count 2 → 3) |
| `Tests.Quests.QuestPlaytestFixes.spec` (lead) | – | 2356372011 |

Local copies: `code/new/` (pushed sources), `code/server/` and `code/client/` (before / after), `code/mirror/` (all
scripts before the build, 2026-10-10 13:40).

## Tests

- **Quests/**: 77 passed, 0 failed, 1 skipped (the playtest-only QuestServiceLive). QuestRules 19, QuestService
  33, QuestPanel 9, QuestBurst 13, QuestPlaytestFixes 3.
- After the playtest fixes, with Studio drawing: **Lobby/ 165 / 0, Hud/ 197 / 0, AudioFX/ 163 / 0**. So the six
  tween-timing failures below were only Studio not drawing.
- **Admin/QuestCommands** 13 passed; helper area runs: Data/ 256, Admin/ 364, AudioFX/ 163, Hud/ 197, Movement/ 85,
  Foundation/ 230, Core/ 47: all green.
- **Full suite** (lead, 2026-10-10, Edit mode): **4217 passed, 7 failed, 91 skipped** (74 s). None of the failures are quest code:
  - `Maps/TidewaterPlaza > TestingMap validates`: already failing before this build (the UI tweening session's
    run had the same single failure);
  - 6 tween-timing specs (`Lobby/LobbyDrips`, `Lobby/LobbySpawnShine` ×2, `UIKit/UiFx` ×2, `UIKit/UiFxOoze`):
    Studio wasn't drawing (a 0.05 s tween probe stayed at 0 after 0.4 s). They're the known no-drawing failures;
    re-run them with Studio in front.

## Playtest (2026-10-10, user-approved)

Round 1 (TeamDeathmatch on TestArena, the user's Studio profile LiamBorn):
- Boot: QuestService and QuestController loaded; the profile migrated v5 → v6; 18 screens bound; no errors.
- The draw: "Splat 10 enemies with the Ink AK" (250), "Win 3 rounds" (500), "Deal 15,000 damage" (1,000).
- **Real counting:** 3 credited Ink AK splats on enemy bots (a temporary server Script calling
  `DamageService:ApplyDamage` with `WeaponId = "InkAK"`) moved the AK quest to 3/10 and the damage quest to 469.
- **TAB panel:** subtitle, 3 rows, "3/10", "0/3", "469/15,000", the rewards and "1D 04H 27M / Till reset" all
  correct (`playtest_tab_panel.jpg`). Two look bugs → fixed below.
- **Completion in a round** (DevBridge `Quests` Complete slot 1): paid once (Paid, DoneAt), the call-out "QUEST
  COMPLETE!" + quest text + "+250 Coins" (`playtest_callout.jpg`), the eruption spawned 25 coins and collected all
  25. Play-mode captures show the 3D view black, so the coins were checked through the eruption's state.
- **Completion during the round-end show** (slot 3, 1,000 coins, after `SetTimeRemaining(4)`): the coins went up by
  exactly 1,000 (5,472 → 6,472), the panel showed "Done!" and the eruption waited and played in the lobby (60 coins,
  all collected). **But** the lobby counter showed 6,472 during the show: its 6 s hold had run out → fixed below.
- An extra 500-coin eruption came from a DevBridge call of mine (a preview; pays nothing).

Fixes by the lead:
1. **Subtitle clipped** ("lew quests every week"): the imported box started 7 px left of the panel. QuestPanel now
   puts its left edge at `SubtitleLeft` 0.04 of the panel, left-aligned; Destroy restores the template.
2. **Short quest texts drew bigger** ("Win 3 rounds" filled its box): QuestPanel caps each quest text's
   UITextSizeConstraint at `TextSizeRatio` 0.36 of its box height (19 at 1080p), so every row reads the same size.
3. **Lobby counter hold expired** before a queued eruption: the hold now lasts `HoldQueuedSeconds` 90 while queued
   and `HoldSeconds` 6 from the eruption's start (`QuestEvents.extend`).

Round 2 confirmed fixes 1 and 2 in game (subtitle 12 px inside the panel, all three texts capped at 19). Then the
playtest was stopped from Studio, probably by the user. Fix 3 is covered by `QuestPlaytestFixes.spec`, not yet
seen live.

Still not seen live: a quest completed while splatted, someone else's eruption, and the lobby counter counting up.

## Rollback

1. **Client:** push `code/client/before/*.lua` back over FXController, HudCallouts, ProfileAdapter and
   LobbyController (check the "New" checksums first), then delete QuestController, FXController.QuestBurst and the
   two client specs. Restore FXController **before** deleting QuestBurst (it requires it).
2. **Server:** `QuestConfig.Enabled = false` stops all counting, drawing and paying without touching data. A full
   rollback restores `code/server/before/*` and deletes QuestService, the three admin commands and the new specs.
   **Studio profiles already save as schema 6**: Migrations, ProfileSchema and Types.Player must go back
   together, and a v6 profile can't load in v5 code.
3. **Shared:** delete `Shared.Quests`, `QuestConfig`, `QuestCatalog` and `Tests.Quests` last.

## Known limits

- A quest can be earned again after admin tools reset it (`resetdata`, `quest … reroll`, `questweek`).
- Progress counted live in a round stays if an admin later ends that round with NoRewards.
- For up to 6 s after a quest pays in the lobby, the shop sees the pre-payment balance (the counter hold).
- Leavers count only turf and score, and only with 2+ minutes in the round.
- The Swim quest is disabled (no server counter).
