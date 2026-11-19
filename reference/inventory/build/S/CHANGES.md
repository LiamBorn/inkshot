# Inventory build, helper S (server), 2026-10-13

WIP place, Edit mode, studio `a27e8ea9-90ae-4b1d-999c-7adee1ee2a46`. Contract: `../CONTRACT.md` ("Server contract").
Checksum = (h*31+byte) mod 2^32 (`cs.py`). Every "before" equalled the live source right before the edit.

Folder:
- `pull/`: read-only pulls of the live scripts at the start (checksums in `tmp/pull_checksums.txt`).
- `before/` / `after/`: the live sources right before / after my edits (after = also the new modules).
- `new/`: working copies served to Studio by `server.py` (port 8897; GET `/<file>`, POST `/save/<dir>/<file>`).
- `staged/`: the HOLD-file hunks (see "Staged"). `stage.py` re-applies them to any base folder; `mkhunks.py` turns
  a before/after pair into multi_edit hunks; `shadow_runner.lua` runs specs with the staged sources swapped in
  without touching the live scripts.

## LIVE now (allowed before GO)

### New modules

| Script | Checksum |
|---|---|
| `ReplicatedStorage.Shared.Config.ConsumableConfig` | 1600074305 |
| `ServerScriptService.Server.Services.ConsumableService` (unit) | 1079489107 |
| `ConsumableService.ConsumableCore` (rules over injected deps) | 278652095 |
| `AdminService.Commands.item` (aliases giveitem, consumable; Data, Order 436) | 3670136042 |
| `ServerStorage.Tests.Inventory.RequestOpenCrate.spec` | 349843195 |
| `ServerStorage.Tests.Inventory.ConsumableService.spec` | 3999717828 |

ConsumableConfig: the contract's three items + `Icon` (coordinator, 2026-10-13: XpBoost rbxassetid://101572024976062,
CoinBoost rbxassetid://76431255525009, QuestReroll rbxassetid://135136708363230), `Id`, `List` (Order), `IsItem`,
`boostOf`, `BoostKinds {"Xp","Coins"}`, `MaxOwned 999`, `MaxGive 100`, `MaxBoostMinutes 600`, `Multiplier 2`,
`QuestRewards {XpBoost, CoinBoost, QuestReroll}`, `XpBoostLabel "XP Boost"`, pure helpers `untilOf`, `isActive`,
`multiplierOf`, `remaining`, `extend(until, now, minutes)` (max(now, until) + minutes*60, capped at now + 600 min,
never shorter than `until`).

ConsumableService: `:Give`, `:Count`, `:Use(p, id, slot?) -> (ok, UseResult)`, `:BoostActive`, `:Multiplier`,
`:State`, `:GetCore`. Dependencies DataService, QuestService, SecurityService. Registers `RequestUseItem` only when
`Remotes.RequestUseItem` exists (validator = RequestSchemas' or the same shape locally). Studio DevBridge: State, Give,
Use, Boosts.

### Edited (crate-only + quest/progression scripts; none touched by the Weapons session today)

| Script | Before | After | What |
|---|---|---|---|
| `Shared.Config.CrateConfig` | 470645144 | 741579088 | `MenuLead = 1.6` + header note |
| `Services.CrateService` | 2759541980 | 2368472031 | requires Remotes / RequestSchemas / Schema / SecurityService; Dependencies + SecurityService; Report dep; registers `RequestOpenCrate` (guarded, `task.spawn` → `HandleOpenRequest`); `:Open(p, id, n, options?)` returns a 3rd value (reason); DevBridge Open takes Lead, new "Request" |
| `CrateService.CrateCore` | 2775978560 | 993069572 | `Reasons`, `ResultKind "CrateResult"`, `Category "Crates.Open"`, `MaxLead 5`, `OpenOptions`; `Open(..., options)` -> (false, msg, reason); `_broadcast` lead; `HandleOpenRequest` (Notify CrateResult) |
| `Services.QuestService` | 2697512708 | 770079634 | `:RerollWith(player, index, pay)`; OnCompleted gets the item, Notify Data.Item |
| `QuestService.QuestTracker` | 355752142 | 1273504625 | `_pay` gives `QuestRewards[i]` into `profile.Consumables` (only when the table exists = v10); Completion.Item; `notifyPayload(..., item?)`; `RerollWith` / `_reroll` (unfinished only, pay in the same write, clock-salted draw) |
| `ProgressionService.Progression` | 3343764549 | 1039850368 | 2× XP / coins from `profile.Boosts` inside the grant's Update (`ConsumableConfig.multiplierOf`, x1 without Boosts); "XP Boost" RewardGranted line; report XpBoost / CoinBoost; dry runs read the view's Boosts |
| `Tests.Crates.CrateService.spec` | 1344040159 | 4110297392 | "the unit" test: one request of its own (RequestOpenCrate), SecurityService dependency |

Why Progression and not Rewards: Rewards was edited by the Weapons session today (sanitizeWeaponKills), so it is
not touched; Progression._grant is the one place match XP and coins (kill bonuses included) are paid, and reading
the boosts inside its Update keeps it atomic.

## Payloads as built

- `Notify { Kind = "CrateResult", Text = <refusal line or "">, Data = { Ok, Reason?, CrateId?, Count?, SessionId?, StartAt?, End? } }`
  to the opener, sent right AFTER the CrateShow broadcast. Reason: Unknown | NotInLobby | BadCount | NotEnough | Busy |
  Error. StartAt / End are server time (`workspace:GetServerTimeNow()`), StartAt = answer time + MenuLead (1.6),
  End = StartAt + `CrateMath.duration(count, best, crateId)` (= the busy lock's end; the results strip leaves End + 2).
- `Notify { Kind = "UseItemResult", Text = <refusal line or "">, Data = { Ok, Reason?, ItemId?, Until?, Slot? } }` to the
  player. Reason: Unknown | NotLoaded | NotEnough | Capped | NoSlot | QuestDone | NoQuests | Error. Until = the boost's
  new end in unix seconds (os.time base, same as ProfileView.Boosts). A refusal spends nothing.
- `Notify QuestComplete` Data gains `Item = <item id>` when the completion gave one (from v10 on).
- `ProfileView.Consumables { [ItemId] = count }`, `ProfileView.Boosts { Xp?, Coins? }` (unix seconds) — staged (v10).

## Staged, waiting for "GO shared"

`stage.py` (anchors checked against the pulls of 2026-10-13 ~19:10; all matched). Base checksums the hunks were made on:

| Script | Base | Staged after | Edits |
|---|---|---|---|
| `Shared.Networking.Remotes` | 1684902059 | 338617751 | RequestOpenCrate (CrateService, 2, 0.67), RequestUseItem (ConsumableService, 3, 1) |
| `Shared.Types.Net` | 434084916 | 862682707 | OpenCrateRequest, UseItemRequest, CrateResult, UseItemResult |
| `Shared.Networking.RequestSchemas` | 3280893730 | 2736166793 | requires CrateConfig / QuestConfig; the two validators |
| `Shared.Types.Player` | 4019197455 | 2768959873 | ProfileView.Consumables / Boosts |
| `DataService.ProfileSchema` | 2353987935 | 1721146561 | v10: types, bounds (MaxConsumablesOwned, MaxBoostUntil 2^32), KNOWN_FIELDS, new(), reconcile, validate, toView |
| `DataService.Migrations` | 969482045 | 140254619 | CurrentVersion 10, v9ToV10 (additive), Steps[9] |
| `Tests.UIKit.Contracts.spec` | 1952938274 | 1430797090 | REQUESTS + 2, validators 10 -> 12, accepts / rejects |
| `Tests.QA.Integration.RemoteFuzz.spec` | 1922906485 | 1233951887 | two TEMPLATES (two invalid fields each) |
| `Tests.Data.ProfileSchema.spec` | 1725235080 | 489384525 | v10 defaults, 7 reject cases, view + reconcile test |
| `Tests.Data.RecentMatches.spec` | 1309878864 | 130712996 | chain ends at v10 |
| `Tests.Data.Migrations.spec` | 613203873 | 1764018668 | 9 -> 10 pins, golden v10 uses, new describe "v9 -> v10 (the Inventory)" (6 tests) |
| `Tests.Data.Fixtures.ProfileV10` (new) | — | 2838857012 | ProfileV9 + Consumables / Boosts |

Shadow run (staged sources swapped in, live untouched; Data, Inventory, Crates, Quests, Titles, Admin, Core,
UIKit/Contracts, NoClientDamage, NoRewards): 1102 passed, 1 failed, 4 skipped. The one failure is UIKit/Contracts
"Keys ... 20 screens": Keys.UiScreens is 19 right now (a peer's in-progress Keys edit, checksum 2335212834), not mine.

The UIKit/Contracts screen-count line (live line 232, `t.expect(screens).toBe(20)`) belongs to the coordinator; no
staged hunk touches it (coordinator, 2026-10-13: keep to Remotes, Types.Net, RequestSchemas, ProfileSchema, Migrations +
fixture, Types.Player, Contracts.spec validator / remote counts, RemoteFuzz, Data specs).

GO procedure: restart `python3 server.py` if it isn't running, re-pull the 11 files into `tmp/` (POST /save/tmp/...), `python3 stage.py tmp` (fails loudly on a moved anchor), apply each
`.hunks.json` with multi_edit (checksum before = the new pull), create the fixture (plain name then rename), re-read,
checksums, run Filters Inventory / Crates / Data / UIKit/Contracts / Security / Quests.

## Specs (Edit mode, Filtered)

- Inventory/: 34 passed, 0 failed, 5 skipped (the 5 = the shared-hunk checks: remotes, validators, ProfileSchema v10).
- Crates: 131 / 0 / 0. Quests: 91 / 0 / 1. Data/Progression 12 / 0. Data/Rewards 27 / 0. Match/NoRewards 5 / 0.
  Admin/QuestCommands 13 / 0. Data/KillRewards 7 / 0. Core/ 47 / 0. Damage/NoClientDamage 3 / 0. Admin/Catalog 7 / 0.
  Admin/AdminService 34 / 0. Social/Structure 8 / 0. UIKit/Contracts 9 / 0 (before the peer's Keys change).
  QA/Integration/RemoteFuzz: skipped in Edit mode (needs a playtest).

## Notes for the client

- Boost times are unix seconds (server `os.time()`); compare with `workspace:GetServerTimeNow()`.
- CrateResult End is absolute server time; MenuLead 1.6 s is already inside StartAt.
- Before v10 lands: Use answers Error (no consumable data), quests give no item, boosts never apply.
- QuestReroll: send Slot 1..3 (tier order Easy, Medium, Hard); a finished slot answers QuestDone.
- A boost at the 600-min cap answers Capped (nothing spent); below the cap it is clamped.

## Rollback

Delete ConsumableConfig, ConsumableService, Commands.item, Tests.Inventory; restore the 7 `before/` copies.

## GO shared: APPLIED (2026-10-13, later)

The coordinator sent "GO shared" (the Weapons session's hand-off: 19 screens, 10 validators, schema v9). I re-pulled the
files into `tmp/` (= `before/` now). Every base equalled my staging pull except UIKit/Contracts.spec (2235828095: the
peer's screen-count line 20 -> 19 plus comment), so `python3 stage.py tmp` re-made its hunks and every anchor matched.
Applied with multi_edit (the `.spec` files renamed to `<Name>_specINV` for the edit, then back). At the coordinator's
request I also set the screen-count line in Contracts.spec to `toBe(20)`, since InventoryScreen is live and Keys.UiScreens
has 20 entries. Comment: "+ InventoryScreen".

| Script | Before | After |
|---|---|---|
| `Shared.Networking.Remotes` | 1684902059 | 338617751 |
| `Shared.Types.Net` | 434084916 | 862682707 |
| `Shared.Networking.RequestSchemas` | 3280893730 | 2736166793 |
| `Shared.Types.Player` | 4019197455 | 2768959873 |
| `DataService.ProfileSchema` | 2353987935 | 1721146561 |
| `DataService.Migrations` | 969482045 | 140254619 |
| `Tests.Data.Fixtures.ProfileV10` (new) | — | 2838857012 |
| `Tests.UIKit.Contracts.spec` | 2235828095 | 2773941465 (with the screen count at 20) |
| `Tests.QA.Integration.RemoteFuzz.spec` | 1922906485 | 1233951887 |
| `Tests.Data.ProfileSchema.spec` | 1725235080 | 489384525 |
| `Tests.Data.RecentMatches.spec` | 1309878864 | 130712996 |
| `Tests.Data.Migrations.spec` | 613203873 | 1764018668 |

Filters after GO: Inventory/ 100 / 0 / 0 (the client helpers' specs included; my 5 contract checks run now),
Crates 131 / 0 / 0, Data 388 / 0 / 2, UIKit/Contracts 9 / 0 / 0, Security 83 / 0 / 3, Damage/NoClientDamage 3 / 0,
Quests 92 / 0 / 1, Core/ 47 / 0. QA/Integration/RemoteFuzz skips in Edit mode (it needs a playtest).
