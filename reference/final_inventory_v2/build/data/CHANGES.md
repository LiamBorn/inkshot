# inv2-data: data, the title remote and the Inventory's new actions (FinalInventory pages build)

Session "Inventory pages: data, title remote + actions" (inv2-data), 2026-11-11. Contract:
`reference/final_inventory_v2/build/CONTRACT.md` §4.2, §4.3, §4.6. Every change is additive: the 11-05 Final look (the
rollback, `Look = "Final"`) and its binder keep working unchanged.

**Status:** see the table at the bottom (local = written and reviewed here; Studio = pushed and verified by checksum).

## Folders

- `before/` exact copies of the live sources these edits start from (WIP, checked by checksum in Studio 22:49Z: every
  file equal to the 07:00 autosave except UIKit.Contracts.spec, which the Update List build changed; that one is pulled
  live right before its hunk).
- `code/` the files as they are after my edits (the shared networking / spec files are re-based on the live file right
  before their hunks: Shop v2 store systems pushes its RequestGiftCheck hunks first).
- `hunks/` the exact-string `multi_edit` edits for the shared files (`tools/hunks.py before after out.json`: unique,
  at least 80 B of context, checked to reproduce `code/` byte for byte).
- `tools/cks.py` the checksum (`(h * 31 + byte) mod 2^32` over the bytes) + byte count.

## What changed

### Client (InventoryController; mine for this build)

- **`IC.Flow`** — `readView` also returns `Skins` ({ [SkinId] = { SkinId, ItemId, AcquiredAt?, Serial?, Instance? } }),
  `SkinByGun`, `Titles` (the OwnedCosmetics entries that are TitleConfig titles), `EquippedTitle` (nil = none) and `Seen`
  (a set); missing / broken fields = empty tables. `buildState` copies them (+ `options.Seen`, the controller's own
  marks); `merge` (DevBridge FakeData) takes the same fields (Skins as a list or the lead's map form with AcquiredAt;
  Titles / Seen as lists or sets; EquippedTitle "" = none). New pure rules: `cardKey`, `skinCatalog`, `notUsable`,
  `equipPlan`, `equipNotice`, `inspectNotice`, `freshSeen`, `SeenPerRequest` (32).
- **`IC.InventoryModel`** — a marked "Pages" section appended before the final `return` (nothing above it changed):
  `PagesRarity`, `PagesCardRarities`, `RarityColors`, `PagesTitleRank`, `pagesKey`, `pagesCards` (D3 order),
  `pagesSplit` (>= 1 page), `pagesFind`, `pagesRarityLine`, type `PageCard`.
- **`IC` (InventoryController)** — ACTIONS gain `Equip` / `Inspect` / `Shop` / `MarkNew`; methods `RequestEquip`,
  `HandleEquipResult` (Notify WearSkinResult / EquipTitleResult -> `Feedback("Equipped" | "EquipRefused", key, text?)`),
  `InspectItem` (LobbyController:OpenShowroom; the next show within `InspectReturnWindow` = 900 s plays the entrance and
  `binder:OpenCard(key)`), `OpenShop` (OpenAtPacks("Coins") / OpenAtPacks(); refused -> `Feedback("ShopRefused",
  where)`), `MarkNew` (RequestMarkSeen, 32 keys a request, `MarkGap` 1.05 s apart: the remote's rate limit),
  `SetFakeData` (the DevBridge "FakeData" now calls it), `GetActions` (specs). `RequestUse` refuses skins / titles before
  anything is sent. Env gains `Shop` (the ShopController, required at the press). Inspect() gains `Pages`.
  FakeData: EQUIP of a thing only the fake owns is worn locally, MarkNew stays local (no server writes from fakes).

### Server (RequestEquipTitle, §4.6)

- **Remotes** — `RequestEquipTitle = c2s("EquipTitleRequest", "TitleService", 4, 1, ...)` after RequestEmote.
- **RequestSchemas** — `TITLE_ID_LENGTH` (the longest TitleConfig id, 14 today) and
  `Validators.RequestEquipTitle = Schema.table({ TitleId = Schema.string({ minLength = 0, maxLength = TITLE_ID_LENGTH }) })`.
- **Types.Net** — `EquipTitleRequest { TitleId }`, `EquipTitleResult { Ok, Reason?, TitleId? }`.
- **TitleService.TitleCore** — `:EquipRequest(player, payload) -> (ok, why?, data)` (= :Equip; Malformed without a
  string TitleId) and `TitleCore.equipText(reason)`.
- **TitleService** — requires Net + RequestSchemas; `EquipNotify = "EquipTitleResult"`; `TitleService.Notify` (Net
  sender); `TitleService.handleEquip(core, player, payload, notify, resync)` (the rules, testable with fakes) and
  `:HandleEquipRequest`; Start registers `Net.Server.SetValidator` + `Net.Server.On("RequestEquipTitle")`. A success
  saves EquippedTitle (PlayerDataSync follows) and republishes the TitleId attributes (as the admin `title` command).
- **InventoryService.Passives** — `isSeenKey` accepts `"Title:<Id>"` of a TitleConfig title (the server dropped them):
  the one-time shine on title cards is saved like the Weapons screen's `Skin:` keys. ProfileSchema already keeps any
  short Seen key: no schema change.

### Specs

- New `Tests.Inventory.InventoryModelPages.spec`, `Tests.Titles.EquipTitleRemote.spec`.
- `Tests.Inventory.InventoryController.spec`: two describe blocks appended ("InventoryController.Flow pages",
  "InventoryController pages") + a header note; nothing existing changed.
- `Tests.Data.Passives.spec`: `"Title:GoldVolt"` moves from the refused list to the accepted keys (+ "Title:Nope",
  "Title:", "title:GoldVolt" refused).
- Shared (after Shop v2's RequestGiftCheck hunks): `UIKit.Contracts.spec` REQUESTS entry, accepts / rejects lines and
  the client-remote count (19 with both remotes); `QA.Integration.RemoteFuzz.spec` TEMPLATES entry.
- `Core.Contracts.spec`: no change needed (it counts only `> 30` remotes and checks shapes generically).

## Findings for the lead

- **LobbyController: no change needed for INSPECT's return.** `OpenShowroom` opens the try-out room over the shown
  screen (sets RoomFromShop, so no bundle card comes back), and `closeRoom` re-shows `shownScreen` = the lobby flow's
  screen = InventoryScreen (`UiScreens:Show(screen, { Transition = "None" })`). The Inventory is hidden (Reset) while the
  room is up; the controller remembers the skin and, on that show, plays the entrance and calls `binder:OpenCard(key)`.
- **AcquiredAt is not in the profile view** (`ProfileSchema.itemViews` sends Id, ItemId, SkinId, Serial). Skins are
  ordered newest first by the copies' instance numbers ("i<N>", handed out in order = acquisition order); AcquiredAt is
  used when every skin carries one (the lead's FakeData). No server change made.
- **Titles carry no time.** OwnedCosmetics is a list in grant order (TitleCore appends), but no time; per the contract
  titles follow the skins, best rarity first (Developer, Mythic, Legendary, Epic, Rare, Common), then TitleConfig order.
- **RemoteFuzz template differs from the contract's line on purpose:** `{ TitleId = "QaNoSuchTitle" }` alone lets the
  fuzz's `emptyString` mutation send `{ TitleId = "" }` = a VALID request that takes the Studio player's title off
  (persisted). The template carries a second, optional invalid field (`QaExtra`), so every single mutation is refused,
  as the file's header asks of persisted requests.
- **New Feedback kinds** for the binder: `"InspectRefused"` (key, text) and `"ShopRefused"` (where).
- **Data.Passives.spec** asserted `"Title:GoldVolt"` is NOT a seen key; it is updated with the server change.

## Status

Studio id since the 23:46Z restart: `8d7e5f7d-daa4-4bd0-af28-cbbbd5dfb9f4`. Pushes: a stage copy of the live source made
inside Studio (`ServerStorage.InvPagesStage.inv2data_<Name>`), my hunks applied to it with `multi_edit`, then one
`execute_luau` (`tools/gen_luau.py swap`) checks stage == `code/` (bytes + checksum), `loadstring` compiles it, the live
target == `before/`, `ScriptEditorService:UpdateSourceAsync`, re-checks, destroys the stage.

Shared files and dotted-name specs went in as exact-string hunks only: `multi_edit` for the shared modules (after a
no-write Luau check that the hunks apply once, reproduce `code/` byte for byte and compile: `tools/gen_luau.py check`),
and for `X.spec` names (which `multi_edit` can't address) the same check followed by `UpdateSourceAsync` in one call
(`tools/gen_luau.py apply`). Shop v2 store systems was paused by the user ("Pause the Shop") and asked me to go first:
its RequestGiftCheck hunks are rebased on my afters and set the remote count to 19 when it resumes.

| File | Before (bytes / cks) | After (bytes / cks) | State |
|---|---|---|---|
| `IC.Flow` | 19,439 / 2520541423 | 34,606 / 1342432354 | Studio 2026-11-11 23:57Z (staged swap), verified; fresh-require smoke test OK |
| `IC.InventoryModel` | 53,694 / 2867579509 | 64,642 / 1487688645 | Studio 23:58Z (staged swap), verified; pagesCards smoke test OK |
| `IC` (InventoryController) | 54,397 / 285749488 | 69,008 / 3103968657 | Studio 2026-11-12 00:27Z (staged swap), verified |
| `ReplicatedStorage.Shared.Networking.Remotes` | 16,173 / 3043506488 | 16,633 / 784560256 | Studio 00:24Z (multi_edit, 1 hunk), verified |
| `ReplicatedStorage.Shared.Networking.RequestSchemas` | 9,998 / 1864181740 | 10,814 / 944792143 | Studio 00:24Z (multi_edit, 2 hunks), verified |
| `ReplicatedStorage.Shared.Types.Net` | 28,169 / 3050882256 | 29,001 / 3406420310 | Studio 00:24Z (multi_edit, 2 hunks), verified |
| `Tests.UIKit.Contracts.spec` | 24,414 / 1529632871 | 25,274 / 2000352646 | Studio 00:25Z (Luau apply, 4 hunks; count 17 -> 18), verified |
| `Tests.QA.Integration.RemoteFuzz.spec` | 26,048 / 1839076478 | 26,532 / 3977804726 | Studio 00:25Z (Luau apply, 1 hunk), verified |
| `TitleService.TitleCore` | 13,283 / 28086993 | 15,356 / 838423897 | Studio 00:26Z (multi_edit, 2 hunks), verified |
| `TitleService` | 7,491 / 2499745025 | 10,770 / 2216145772 | Studio 00:26Z (multi_edit, 5 hunks), verified |
| `InventoryService.Passives` | 8,824 / 264922278 | 9,496 / 344458292 | Studio 00:26Z (multi_edit, 4 hunks), verified |
| `Tests.Data.Passives.spec` | 14,273 / 3081717018 | 14,546 / 3883859474 | Studio 00:25Z (Luau apply, 2 hunks), verified |
| `Tests.Inventory.InventoryModelPages.spec` | (new) | 16,733 / 1716503855 | Studio 00:28Z (created as `InventoryModelPagesSpec`, renamed), verified |
| `Tests.Titles.EquipTitleRemote.spec` | (new) | 12,247 / 3407281336 | Studio 00:28Z (created as `EquipTitleRemoteSpec`, renamed), verified |
| `Tests.Inventory.InventoryController.spec` | 36,267 / 569352037 | 60,536 / 1120322482 | Studio 00:29Z (Luau apply, 2 hunks), verified |

## Spec runs (Edit mode, filtered, through FreshRequire; the Studio log's `TESTS ...` lines)

| Filter | Result |
|---|---|
| `Inventory` (every Inventory spec: the Final look's and mine) | **397 passed, 0 failed, 0 skipped** (88.5 s) |
| `Titles` (EquipTitleRemote + the 11 title specs) | **94 passed, 0 failed, 0 skipped** (35.4 s) |
| `UIKit/Contracts` (the RequestEquipTitle entry, count 18, accepts / rejects) | **12 passed, 0 failed, 0 skipped** (36.2 s) |
| `Core/Contracts` (no edit needed) | **10 passed, 0 failed, 0 skipped** (23.1 s) |
| `Data/Passives` (the "Title:<Id>" seen keys) | **10 passed, 0 failed, 0 skipped** (17.8 s) |
| `Data/WearSkin` (unchanged, checked) | **12 passed, 0 failed, 0 skipped** (8.1 s) |
| `QA/Integration/RemoteFuzz` | 0 passed, 0 failed, **1 skipped** (it runs only in a playtest: the lead's live run covers the new TEMPLATES entry) |

Run 2026-11-12 ~00:30Z under our `.studio_lock`, one `task.spawn` writing to an attribute on ServerStorage.DevTools
(cleared afterwards). No stage of mine is left in `ServerStorage.InvPagesStage`.

## Later edits on top of mine (not mine; recorded so a rollback knows the base moved)

- 2026-11-12 01:33–01:35Z, "Shop v2 build: store systems" (shop2-server) added RequestGiftCheck on top of my hunks,
  verified by checksum on its side: Remotes 17,087 / 1463727777; RequestSchemas 12,300 / 692512536; Types.Net 32,067 /
  2479315261; UIKit.Contracts.spec 25,510 / 2367758726 (client-remote count 19, both comments); QA.Integration.RemoteFuzz.spec
  26,986 / 3152063161. Their runs: UIKit/Contracts 12/0, Damage 224/0 (3 skipped). Studio restarted at 01:33:04Z: new studio
  id `0303b932-e19f-4d85-a3a6-2bf7cb91a582`. Any further edit to these five: tell Shop v2 store systems first.
- A rollback of my RequestEquipTitle hunks must now be re-based on those live files (my `hunks/` still apply: their
  hunks sit next to the store lines, not on my anchors), and the count line goes 19 -> 18.

## Owed / for the lead

- A playtest check (the lead's): EQUIP a real skin and a real title (the title needs one in OwnedCosmetics: admin `title
  <id>` grants and wears; `title none` takes it off), INSPECT -> close the room -> the pop-up is back on that skin,
  "+" coins / gems -> the Shop's packs, the one-time shine's marks surviving a rejoin, and the RemoteFuzz run (QA).
- TitleService's Start registers the new handler only on the next server start (playtest / live server).
- Rollback: the Final look ignores every new field and action; the server remote is additive (to remove it: revert the
  hunks in `hunks/` in reverse order — TitleService first, then RequestSchemas / Remotes / Types.Net and the specs).
