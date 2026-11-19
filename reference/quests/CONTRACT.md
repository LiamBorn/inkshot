# Weekly quests: build contract (2026-10-10)

The interfaces every part of the build agrees on. The plan is [PLAN.md](PLAN.md). The helper rules are
[AGENT_RULES.md](AGENT_RULES.md). Decisions: the plan's recommendations (§12), **except** what the user told the
UI tweening session: the TAB board is keyboard only and shows only in rounds (deployed, HUD allowed).

## 1. Already in Studio (lead, do not edit)

| Instance | What |
|---|---|
| `ReplicatedStorage.Shared.Config.QuestConfig` | tiers, rewards (Easy 250 / Medium 500 / Hard 1000 coins), week anchor, `MinRoundSeconds` 120, `CountBotVictims`, `ChainWindow` 4.5, `DamageFlushSeconds` 2, `SafetyTickSeconds` 60, `MaxTextLength` 48, `Burst` {PiecesPerCoin 0.1, MinPieces 24, MaxPieces 60, Gap 1.2, MaxConcurrent 2, ViewDistance 220} |
| `ReplicatedStorage.Shared.Config.QuestCatalog` | 27 templates (`Templates`, sorted `Ids`) and `Sources` (Live / RoundEnd) |
| `ReplicatedStorage.Shared.Quests.QuestWeek` | `weekOf(unix)`, `startsAt(week)`, `resetsAt(week)`, `timeLeftText(seconds)` |
| `ReplicatedStorage.Shared.Quests.QuestDraw` | `draw(userId, week, context)`, `replace(slots, i, userId, week, context)`, `possible(slot, context)`, `render`, `weapons`, `commas`, `validateCatalog` |
| `ReplicatedStorage.Shared.Quests.QuestMatch` | `amount(slot, event)`, `advance(slot, event, roundValue?) -> (progress, roundValue)`, `done(slot)`, `scope(slot)` |
| `ServerStorage.Tests.Quests.QuestRules.spec` | 19 tests, all passing |

Local copies: `reference/quests/code/new/`. Fresh script mirror (2026-10-10 13:40): `reference/quests/code/mirror/`.

## 2. Saved data (server helper)

Schema **v6** (live is v5). One new profile field:

```lua
Quests = {
	Week = 2961,          -- the week the slots belong to; 0 = never drawn
	Slots = {             -- 0..QuestConfig.SlotsPerWeek entries, QuestDraw.Slot shape:
		{ Template = "SplatsWith", Tier = "Medium", Variant = { Weapon = "InkPistol" },
		  Text = "Splat 25 enemies with the Ink Pistol", Target = 25, Progress = 7,
		  Reward = { Kind = "Coins", Amount = 500 }, DoneAt = 0, Paid = false },
	},
	LastWeek = { "Assists", "Splats", "Wins" }, -- template ids of the previous week's draw
}
```

- Migration step v5 → v6 adds `Quests = { Week = 0, Slots = {}, LastWeek = {} }` (pure, no config).
- `validate`: at most `SlotsPerWeek` slots (3) and at most 3 LastWeek ids; whole numbers; Target ≥ 1;
  Progress 0..Target; `Reward.Kind` a short string; Amount 0..CurrencyMax; Text ≤ 80 chars; Template / Tier short
  strings; `Variant.Weapon` nil or a short string; DoneAt ≥ 0; Paid boolean.
- **Client view** (`ProfileView.Quests`, through `PlayerDataSync`):

```lua
Quests = {
	Enabled = true,       -- QuestConfig.Enabled
	Week = 2961,
	ResetsAt = 1791763200, -- unix (QuestWeek.resetsAt(Week)); the client counts down with workspace:GetServerTimeNow()
	Slots = { { Tier = "Medium", Text = "...", Target = 25, Progress = 7,
	            Reward = { Kind = "Coins", Amount = 500 }, Done = false } },
}
```

## 3. QuestService (server helper)

`ServerScriptService.Server.Services.QuestService` (auto-discovered unit; `Dependencies` as needed).

Public API (used by the admin commands, DevBridge and specs):

```lua
QuestService.Completed: Signal<(Player, number, Slot)>   -- fired once per paid completion (slot index, stored copy)
QuestService:GetQuests(player) -> { Week, ResetsAt, Slots, LastWeek }?   -- a copy
QuestService:Feed(player, event: QuestMatch.QuestEvent) -> ()            -- count one event now (tests, admin)
QuestService:SetProgress(player, index, progress) -> (boolean, string?)  -- clamps; reaching the target completes + pays
QuestService:Complete(player, index) -> (boolean, string?)
QuestService:Reroll(player, index) -> (boolean, string?)                 -- QuestDraw.replace, progress 0
QuestService:Redraw(player) -> (boolean, string?)                        -- a fresh draw for the current week (dev / admin)
QuestService:SetClock(fn: (() -> number)?)                               -- tests; nil = os.time
```

Rules (PLAN.md §4.3–4.5):
- Draw on `DataService.ProfileLoaded` when `Quests.Week ~= current week` (LastWeek = the old slots' templates). Swap
  impossible slots (`QuestDraw.possible` false) with `QuestDraw.replace`. Context: owned item ids from the profile's
  Inventory, `Modes` / `JumpPads` from `RotationConfig.Maps` (a map has pads when JumpPadConfig / the map says so;
  read how `JumpPads` finds them).
- Reset while online: `task.delay` to `QuestWeek.resetsAt`, plus a `SafetyTickSeconds` loop.
- Count only real players; only while `MatchService`'s phase is Playing / FinalPhase (overtime included) and the
  player is deployed in the round; never in rounds that `RewardPolicy` skips (NoRewards, Custom, Test sources).
- Live sources from `DamageService.Eliminated` (Splat with WeaponId / SubWeaponId / Headshot / Distance; Assist for
  each AssistIds player; Dominating via `KillRewards` streak rule; DoubleSplat within `ChainWindow`; Revenge),
  `DamageService.Damaged` (Damage, summed, flushed every `DamageFlushSeconds`; only HP removed from an enemy),
  `SpecialService.Activated`, `SuperJumpService.Landed`, `ObjectiveService.ObjectiveEvent` (FlagCaptured),
  `MovementValidationService.Launched` (new signal, JumpPad). Splats on bots count while `CountBotVictims`.
- Round-end sources on `MatchService.MatchEnded` from the player's result row (deployed at the end and
  `PlayedSeconds ≥ MinRoundSeconds`): RoundPlayed, Win (+ModeId), PositiveRound, Turf (TurfPoints), Score (row
  Score / Showcase), TopFive and Mvp (Showcase), Coins (from `ProgressionService.Granted`, new signal). Leavers:
  `ParticipantLeft` → count from what's known, before DataService's leave save.
- Round scope: a per-player, per-slot round value in memory, reset on `MatchStarted`.
- Every write goes through `DataService:Update`. **Completion**: in the same Update, Progress = Target, DoneAt = now,
  Paid = true, `Currency = clamp(floor(Currency + Amount), 0, ProgressionConfig.CurrencyMax)`; then
  `DataService:RequestSave(player)`, `Completed:Fire`, and the Notify below. Never pay a slot that is already Paid.

## 4. The message (server → every client)

```lua
Net.Server.FireAll("Notify", {
	Kind = "QuestComplete",
	Text = slot.Text,
	Data = {
		UserId = player.UserId,
		CombatantId = <the player's CombatantId attribute, or nil in the lobby>,
		Slot = index, Tier = slot.Tier, Week = week,
		Reward = { Kind = "Coins", Amount = 500 },
	},
})
```

Clients ignore unknown Notify kinds, so nothing else needs to change. No new remote, no client→server request.

## 5. New server signals (server helper)

- `ProgressionService.Granted: Signal<(Player, { MatchId: string, Currency: number, Xp: number })>` after a match
  grant succeeds (not dry runs).
- `MovementValidationService.Launched: Signal<(number)>` (CombatantId) where a jump pad launch is granted.

## 6. Client (client helper)

- **`Client.Controllers.QuestController`** (new unit): fills `LeaderboardQuestsScreen.Screen.Quests` (the UI
  tweening session owns the rest of that screen, its visibility and the TAB key) from `PlayerDataSync`'s
  `Quests`:
  - `Panel.Subtitle` "New quests every week" (Q10);
  - `Panel.Timer` "<QuestWeek.timeLeftText>\nTill reset", ticking each second while the screen is visible;
  - `Panel.QuestN`: `Description` (Shadow + Text), `Progress.Bar.Fill` width = progress / target (spring),
    `Progress.Bar.Count` "7/25" with commas, `Reward` "500 Coins", `Coin` / `Sunburst` by reward kind;
  - done look in code (no Figma design): full lime bar, "Done!" count, the band and reward dimmed;
  - fewer than 3 slots or `Enabled = false`: hide the unused rows / the whole panel.
  - The screen arrives late (UiScreens binds screens after boot and the peer is making it live now): bind
    whenever it appears (UiScreens.Bound / WaitFor without a deadline), never error if it never does.
- **`FXController.QuestBurst`** (new module) + a public `FXController:QuestBurst(data)` and the Notify
  `QuestComplete` handler: the eruption of PLAN.md §5 from the player's character (its own CoinDrop copy; at most
  `Burst.MaxPieces`, `MaxConcurrent` at once, `Gap` apart); owner: coins pour back into their own character with
  pickup ticks; others: only the pop, coins pour into the owner, skipped beyond `ViewDistance`; owner splatted →
  after the respawn; round-end show → after it; lobby → from the LobbyView puppet once the main lobby screen shows.
- **`MatchHud.Screens.HudCallouts`**: a `QuestComplete` call-out for the owner: "QUEST COMPLETE!", the quest text,
  "+500 Coins" counting up with the coins.
- **`LobbyController.ProfileAdapter`**: the lobby coin counter shows `Currency − pending quest coins` until the
  eruption lands (or ~6 s at most). LobbyController's top level is at 199 of 200 locals: put state in a table or a
  module.

## 7. File ownership

| Owner | Scripts |
|---|---|
| lead | Shared.Config.QuestConfig / QuestCatalog, Shared.Quests.*, Tests.Quests.QuestRules.spec, CHANGES.md, playtests |
| server helper | DataService.ProfileSchema, DataService.Migrations, Types.Player (ProfileView.Quests), Tests.Data.* (fixtures + version pins), Services.QuestService (+ children), ProgressionService (Granted only), MovementValidationService (Launched only), AdminService.Commands.quests / quest / questweek (+ their spec), server DevBridge "Quests" helpers, Tests.Quests.QuestService* |
| client helper | Controllers.QuestController (+ children), FXController (QuestBurst hook only) + FXController.QuestBurst, FXConfig (a QuestBurst block if needed), MatchHud.Screens.HudCallouts, LobbyController.ProfileAdapter, Tests.Quests.QuestPanel* / QuestBurst* |
| UI tweening session (peer) | StarterGui.UI.LeaderboardQuestsScreen (except filling Screen.Quests), Keys.UiScreens, ScreenPolicy, the screen-count specs, InputConfig, MatchHud.Screens.LeaderboardScreen, GameplayScreen |

Anything else: ask the lead first.
