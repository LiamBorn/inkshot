# Weapons screen build: helper S (server stream), 2026-10-13

Scope: CONTRACT.md §2 (profile v9 with Passives + Seen, RequestSetPassives, RequestMarkSeen, special kills, specs).
WIP place, Edit mode, studio a27e8ea9-…. `before/` holds the live sources right before my edits (they matched the
13 Oct 17:40 mirror), `after/` the live sources after. Checksums are (h*31+byte) mod 2^32 and match the files.
Existing scripts were changed only with multi_edit hunks. Each spec was renamed to `X_specS` for its edit and then
renamed back. New scripts were pushed whole from `new/` through `server.py` (port 8874).

## Scripts

| Script | Before | After | What changed |
|---|---|---|---|
| `ServerScriptService.Server.Services.DataService.Migrations` | 3122641254 | 969482045 | `CurrentVersion = 9`; new `Steps[8] = v8ToV9`. The step is pure and additive: it adds `Passives = {}`, adds `Seen = {}` when missing, then appends `"Skin:<SkinId>"` for every skin copy whose SkinId is not "Default". Keys are unique, in instance-number order, at most 64 characters. A stored Seen keeps its keys. The step reads only Inventory.Items. Header history updated. |
| `…DataService.ProfileSchema` | 1578435779 | 2353987935 | Changes: v9 fields in the header, `ProfileData`, `KNOWN_FIELDS` and `new`. New constants `MaxPassiveWeapons = 16`, `MaxSeen = PassiveConfig.MaxSeen`, `SeenKeyLength = 64`. `reconcilePassives` keeps PassiveConfig weapons only, that weapon's own ids, in stored order, no duplicates, at most `Slots`, and drops empty lists. It does not check unlocks. `reconcileSeen` keeps unique short strings and the newest MaxSeen. `validatePassives` checks Passives = ≤16 item ids → arrays of ≤ Slots unique short ids, and Seen = an array of ≤ MaxSeen unique strings of 1..64 characters. The view has `Passives` (a deep copy) and `Seen` (a copy). WeaponKills reconcile/validate were already id-agnostic, so special ids are kept. |
| `ReplicatedStorage.Shared.Types.Player` | 3864055257 | 4019197455 | `ProfileView.Passives: { [string]: { string } }?`, `ProfileView.Seen: { string }?` |
| `ReplicatedStorage.Shared.Types.Net` | 915327107 | 434084916 | `SetPassivesRequest`, `MarkSeenRequest` payload types (Remotes convention) |
| `ReplicatedStorage.Shared.Networking.Remotes` | 1761754276 | 1684902059 | `RequestSetPassives = c2s("SetPassivesRequest", "InventoryService", 4, 1, …)`, `RequestMarkSeen = c2s("MarkSeenRequest", "InventoryService", 4, 1, …)` |
| `ReplicatedStorage.Shared.Networking.RequestSchemas` | 3866544383 | 3280893730 | requires PassiveConfig. `RequestSetPassives = { ItemId = id(), Passives = array(id(), max 8) }`: 8, not 2, so a long list reaches the server and gets the answer TooMany. `RequestMarkSeen = { Keys = array(string 1..64, max PassiveConfig.MaxSeenPerRequest = 32) }`. That makes 10 validators. |
| `…InventoryService.Passives` (new ModuleScript) | — | 3606195582 | Pure rules: `plan` (refusals in the contract's order: Malformed, UnknownItem, NotOwned, UnknownPassive, Duplicate, TooMany, Locked), `same`, `apply`, `isSeenKey`, `newSeen`, `addSeen` |
| `…InventoryService.Inventory` | 1458789334 | 250283478 | `SetPassives`, `HandleSetPassivesRequest`, `MarkSeen`, `HandleMarkSeenRequest`; `PassiveCategory = "Inventory.Passives"`, `PassiveNotify = "PassiveResult"` |
| `…InventoryService` | 1858758363 | 782659249 | Registers both validators and handlers in Init. Public `:SetPassives(player, itemId, list) -> (ok, reason?)` and `:MarkSeen(player, keys) -> number`. Header updated. |
| `…MatchService.MatchMachine` | 1052971559 | 31473425 | `killWeaponOf`: `SourceKind == "Special"` → `event.SpecialId` (D11). `mainWeaponOf` still picks only guns and subs. |
| `…ProgressionService.Rewards` | 1186000423 | 4287882999 | `sanitizeWeaponKills` also keeps `item.Kind == "Special"` ids |
| `ServerStorage.Tests.Data.Fixtures.ProfileV9` (new) | — | 2737486634 | The golden v9 profile: ProfileV8 + `WeaponKills.TidalSlam = 2`, `Passives = { InkAK = {QuickMag}, InkRPG = {BigBang} }`, and Seen = the 4 skin keys + 2 passive keys |
| `Tests.Data.Passives.spec` (new) | — | 3081717018 | 10 tests: the config shape the server relies on, the Seen keys, the pure plan/same/apply, the order of refusals, unlocks 10/50/150 per weapon and the empty list, one list per weapon across loadouts and in the view, Notify/report/re-sync, MarkSeen filtering and no-write-when-nothing-new, the 32-per-request limit and the trim to 256, no answer for RequestMarkSeen |
| `Tests.Data.Migrations.spec` | 2873340614 | 613203873 | The chain ends at v9 everywhere. Older goldens now expect `Passives = {}` and `Seen = Koi/V8 skin keys`. The "current golden" reconcile tests use ProfileV9. New describe "v8 -> v9 (weapons screen)" with 7 tests. |
| `Tests.Data.ProfileSchema.spec` | 3453115957 | 1725235080 | v9 defaults, 4 reject cases, view `Passives`/`Seen`, and a new test: "(v9) shows the equipped passives … as copies" |
| `Tests.Data.RecentMatches.spec` | 183768498 | 1309878864 | The v1 chain ends at v9 (2 pins) |
| `Tests.Data.WeaponKills.spec` | 4051197104 | 3051572953 | Special splats count (`{ TidalSlam = 1 }`). Rewards keeps TidalSlam and drops a cosmetic id. New Progression test (D11). |
| `Tests.UIKit.Contracts.spec` | 1425494458 | 1952938274 | REQUESTS += both (Owner InventoryService, Payload SetPassivesRequest / MarkSeenRequest); validator count 8 → 10; accept/reject cases |
| `Tests.QA.Integration.RemoteFuzz.spec` | 2030789996 | 1922906485 | Templates: `RequestSetPassives { ItemId = "QaNoSuchItem", Passives = {"QaNoSuchPassive"} }` (two invalid fields) and `RequestMarkSeen { Keys = {"QaNoSuch:Key"} }` |

Unchanged on purpose:
- `AdminService.Commands.resetdata` (3195053156). It copies every non-KEEP field from `ProfileSchema.new`, so a reset gives `Passives = {}` and `Seen = {}`. Admin specs pass. Side effect: a reset player's kept premium skins show NEW once again. Adding `Seen` to KEEP would avoid that; that is the lead's call.
- `Data/Integration/DataFlow.spec`: it pins `>= 7`, not 9.
- `Shared.Types.Keys` and every client script.

## Contract for the client

- View:
  - `view.Passives = { [ItemId] = { PassiveId, … } }`. A weapon with none equipped is absent, never `{}`.
  - `view.Seen = { key, … }`, oldest first, at most 256.
  - `view.WeaponKills` can now hold special ids (`TidalSlam`, `InkTempest`).
- `RequestSetPassives { ItemId: string, Passives: { string } }` (0–8 ids pass the validator).
  - The answer is Notify `{ Kind = "PassiveResult", Data = { ItemId, Ok, Reason? } }`.
  - Reasons: Malformed, UnknownItem, NotOwned, UnknownPassive, Duplicate, TooMany, Locked, UpdateFailed.
  - There is no Notify when the profile is NotLoaded.
  - On success, PlayerDataSync follows. On a refusal, a resync follows.
- `RequestMarkSeen { Keys: { string } }` (≤ 32 keys of 1–64 characters). There is no answer; PlayerDataSync follows when something was added.

## Specs run (filters only, Edit mode, all green)

Data/Passives 10/0 · Data 379/0/2 · UIKit/Contracts 9/0 · Security 83/0/3 · Match 616/0/15 · MatchEnd 154/0 ·
Progression 24/0 · Core/Contracts 10/0 · Damage/NoClientDamage 3/0 · Admin 432/0/1 · Crates 131/0 · Titles 82/0 ·
Quests 91/0/1. QA/Integration/RemoteFuzz skips in Edit mode (it needs a playtest), so it has not run live yet.

## Rollback

- To roll back the code, restore the `before/` sources and delete `InventoryService.Passives`, `Tests.Data.Passives.spec` and `Fixtures.ProfileV9`.
- **Only do this before any v9 profile is saved live.** A v8 server reads a v9 profile as `Future` (read-only), so players already saved at v9 would lose saving.
- Once v9 has shipped, keep the schema and turn off the client instead. v9 is additive, so unused Passives/Seen are harmless.
- To undo only the special kills (D11), revert the MatchMachine and Rewards hunks and the WeaponKills.spec edits. Special ids already stored in WeaponKills are valid data and can stay.
