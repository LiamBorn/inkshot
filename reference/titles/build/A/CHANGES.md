# Titles build, helper A (data + server + admin), 2026-10-12

Area A of `../CONTRACT.md` (§1 A, §2, §6). Everything is live in WIP (Edit mode, no playtest started).
Local copies: `before/` (live sources as read), `after/` (as pushed). Checksums: `h = (h * 31 + byte) % 2^32`
(`tools/cks.py`). `tools/serve.py` = the port 8861 file server used for the pushes.

## Scripts (old -> new checksum)

| Script | Old | New | What |
|---|---|---|---|
| `ReplicatedStorage.Shared.Config.TitleConfig` **new** | - | 1838528262 | CONTRACT §2 exactly: `List` (24, plan order), `ById`, `None = ""`, `DeveloperId`, `IsTitle`; plus `Slot = "Title"` and `Prices` (by rarity). Deep-frozen. Developer = Set 1, Standard, DevOnly, SortOrder 24 |
| `ReplicatedStorage.Shared.Types.Keys` | 1002039838 | 3540500733 | `CombatantAttributes.TitleId`, `PlayerAttributes.TitleId` (no spec pins key counts) |
| `ReplicatedStorage.Shared.Config.ItemCatalog` | 649920550 | 3183984921 | every title = Cosmetic, Slot "Title", Hidden, not StartOwned, UnlockLevel 1, SortOrder 100+n, `DevOnly` (new optional CatalogItem field). Price = TitleConfig price, **except Developer: 1e9 (`TITLE_NEVER_FREE`)** (see note 1). ShopKeys / CatalogKeys / Arsenal / loadouts unchanged |
| `ServerScriptService.Server.Services.InventoryService.Ownership` | 209989832 | 486157130 | `isAutoUnlocked` false for titles (so pendingUnlocks / applyUnlocks / SyncUnlocks never grant one); `purchase` refuses titles (NotForSale); `Ownership.isTitle` / `isAutoUnlocked` exposed |
| `ReplicatedStorage.Shared.Types.Player` | 1055200239 | 1281717076 | `ProfileView.EquippedTitle: string?` |
| `ServerScriptService.Server.Services.DataService.Migrations` | 3355783956 | 2372180134 | `CurrentVersion` 7, `Steps[6] = v6ToV7` (adds `EquippedTitle = ""` when not a string; pure) |
| `ServerScriptService.Server.Services.DataService.ProfileSchema` | 1758441117 | 3097568400 | v7: `EquippedTitle` in ProfileData / KNOWN_FIELDS / `new` ("") / `reconcile` (kept only if a known title in OwnedCosmetics, else "": unknown, unowned, not-granted Developer dropped) / `validate` ("" or an owned title) / `toView` |
| `ServerScriptService.Server.Services.TitleService` **new** | - | 2499745025 | Loader unit (deps DataService, InventoryService, CharacterService); CONTRACT §2 API + `Owns`, `Refresh`, `GetCore`; `Developers = {2353469988, 68666864}`; `Changed` |
| `...TitleService.TitleCore` **new** | - | 28086993 | the rules (load-time developer rules, equip / grant / give-and-equip, bot titles, publishing to the Player attribute and the player's records) |
| `...AdminService.Commands.title` **new** | - | 1763075600 | `title <id|none> [players=me]`, alias givetitle, Data, Order 435; Developer guard (reopens arg 1) + Run check; bots record-only; Studio store note |
| `ServerStorage.Tests.Data.Fixtures.ProfileV7` **new** | - | 4286826656 | golden v7 = ProfileV6 + FrostGlint, GoldVolt owned, FrostGlint worn |
| `ServerStorage.Tests.Data.Migrations.spec` | 3529485251 | 3327208613 | pins 6 -> 7, golden v6 now migrates, new "v6 -> v7 (titles)" block (6 tests), Quests repair tests on ProfileV7 |
| `ServerStorage.Tests.Data.ProfileSchema.spec` | 410646027 | 366029470 | v7 default, 2 validate cases, view EquippedTitle (+1 test) |
| `ServerStorage.Tests.Data.RecentMatches.spec` | 2642507028 | 3990927817 | pins 6 -> 7 |
| `ServerStorage.Tests.Data.Integration.DataFlow.spec` | 3232091920 | 795463573 | (playtest only) schema >= 7, view EquippedTitle "" or owned, Player TitleId matches within 5 s |
| `ServerStorage.Tests.Titles` (Folder) **new** | | | |
| `ServerStorage.Tests.Titles.Data.spec` **new** | - | 4229311078 | 14 tests: TitleConfig, catalog cosmetics, ownership exclusion (Ownership + Arsenal.owns parity), no grant at any level, not sold, Keys |
| `ServerStorage.Tests.Titles.Service.spec` **new** | - | 3787242361 | 12 tests: developer rules, read-only profiles, grant / equip / give-and-equip, records and attributes, SetBotTitle, unit API |
| `ServerStorage.Tests.Admin.Title.spec` **new** | - | 3561177873 | 13 tests incl. an isolated `AdminService.new` pipeline |

## Results (Edit mode, FreshRequire TestRunner)

Titles/Data 14 / Titles/Service 12 / Admin/Title 13: all pass.
Data/ 263 passed, 2 skipped (playtest-only). Admin/ 377 passed, 1 skipped. Core/Contracts 10, Core/Loader 18,
Foundation/Structure 3, Menus/LoadoutModel 16 (client parity with Ownership), Quests/QuestService 33 (+1 skipped),
Match/NoRewards 5: all pass. TitleService Init + Start + Stop run once on a FreshRequire copy: no error, no yield.

## Notes

1. **Developer catalog price.** A Price-0 cosmetic is a free level unlock in two legacy rules outside my area:
   `InventoryService.Arsenal.owns` (what `InventoryService:Owns` uses) and the client `LoadoutModel.owns`
   (Menus/LoadoutModel.spec checks it equals `Ownership.owns` for every item). With Price 0 the Developer title would
   read as owned by everyone there and that parity spec would fail. So the catalog prices it 1e9 (never free, never
   sold: Ownership refuses to sell titles). TitleConfig keeps `Price = 0` as the contract says.
2. **Who writes TitleId:** only TitleService. The player's records get it when a record appears (ChildAdded on
   ReplicatedStorage.Combatants) and on every change. CharacterService was not touched.
3. **Developer rules run on every profile load** (and `TitleService:Refresh`): developers get Developer granted and worn
   when nothing is worn; anyone else loses it (OwnedCosmetics and EquippedTitle). Reconcile itself only checks
   ownership (it doesn't know who the developers are).
4. **Schema v7 is live.** Studio profiles saved from the next playtest on are v7. Rolling back = restore Migrations,
   ProfileSchema and Types.Player together (a v6 server reads v7 profiles as Future, read-only).

## Open items / for others

- `resetdata` (admin) copies `ProfileSchema.new` (EquippedTitle "", no titles) but nothing republishes the TitleId
  attributes until the next load. Owner of resetdata: call `TitleService:Refresh(player)` after the reset.
- `give <player> Developer` (ArgTypes.Item lists every cosmetic) can add the Developer cosmetic to a non-developer's
  profile. It can't be worn (Equip refuses) and the next load removes it. Shared admin owner: skip `DevOnly` items in
  ArgTypes.Item, or skip Slot "Title" items in `give` (titles have their own command).
- Not playtested. First live checks: `\` -> `title FrostGlint` (your TAB row), `title GoldVolt <bot>`, a developer
  joining with nothing worn gets Developer, `DevBridge:Invoke("RunTests", { Filter = "Data/Integration" })`.
