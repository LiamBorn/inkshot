# FAVORITE server half (2026-11-08)

Built in the WIP place (Edit mode), not published. No profile schema change: `Favorites` already existed.

## The contract

- **Remote:** `RequestSetFavorite`, client to server, reliable, owner `InventoryService`, rate limit burst 4 at 1/s (same as `RequestWearSkin`).
- **Payload:** `SetFavoriteRequest = { ItemId: string, On: boolean }`, a closed table (`RequestSchemas.Validators.RequestSetFavorite`).
- **Answer:** Notify kind `"SetFavoriteResult"`, data `{ Ok: boolean, ItemId: string?, On: boolean?, Reason: string? }`.
- **Reasons, in check order:** `NotLoaded`, `Malformed`, `UnknownItem`, `NotOwned`, `Full`, plus `UpdateFailed` when the profile write fails (WearSkin has the same one).
- **Written:** `On = true` adds the instance id of the gun's own copy (`Arsenal.findCopy(profile, ItemId, nil)`, never a skin copy); `On = false` removes it. Max `DataConfig.MaxFavorites` (50).

Same as `RequestWearSkin`:

- `NotLoaded` sends no Notify at all.
- A refusal re-syncs (PlayerDataSync) and answers; only `UnknownItem` is also reported to security (Low, category `Inventory.SetFavorite`).
- A real change answers, then PlayerDataSync follows from the profile update.
- A no-op success (already on / already off) answers `Ok = true` and writes nothing, so **no PlayerDataSync follows it**.

Decisions the brief left open:

- `On = false` on a gun the player does not own is refused `NotOwned` (WearSkin's "Default" on an unowned gun is too).
- Specials and hidden guns are refused `UnknownItem`: the same `ItemCatalog.SlotOf` check as WearSkin, and specials have no owned copy to point at.
- `ItemId` / `On` in the answer are only echoed when they are a string / boolean.

## Scripts (bytes, checksum = `(h*31+byte) % 2^32` over `.Source`)

| Script | Before bytes | Before checksum | After bytes | After checksum |
|---|---|---|---|---|
| ReplicatedStorage.Shared.Networking.Remotes | 15464 | 3635151554 | 15942 | 1006037970 |
| ReplicatedStorage.Shared.Networking.RequestSchemas | 9690 | 2564921544 | 9998 | 1864181740 |
| ReplicatedStorage.Shared.Types.Net | 27866 | 1291265400 | 28169 | 3050882256 |
| ServerScriptService.Server.Services.InventoryService.Inventory | 41712 | 3623518911 | 45733 | 3738243974 |
| ServerScriptService.Server.Services.InventoryService | 15818 | 890988467 | 16321 | 2732733958 |
| ServerStorage.Tests.UIKit.Contracts.spec | 24114 | 1738948486 | 24347 | 2033960219 |
| ServerStorage.Tests.QA.Integration.RemoteFuzz.spec | 25555 | 2288196285 | 25953 | 2067545648 |
| ServerStorage.Tests.Data.SetFavorite.spec (new) | - | - | 15212 | 1539178996 |

`Types.Net` was not in the brief's list. It holds the `SetFavoriteRequest` type because `Remotes` says every payload type lives there under the same name; the addition is one comment and one type.

No public `InventoryService:SetFavorite` wrapper was added: the brief asked only for the remote.

## What changed in each

- **Remotes:** the `RequestSetFavorite` c2s entry after `RequestWearSkin`.
- **RequestSchemas:** header note; the closed `{ ItemId = id(), On = Schema.boolean() }` validator.
- **Types.Net:** `export type SetFavoriteRequest`.
- **Inventory:** header note; `require` of `DataService.DataConfig`; `FavoriteCategory`, `FavoriteNotify`; local `planFavorite`, `Inventory.SetFavorite`, `Inventory.HandleSetFavoriteRequest` (a new section before `Forget`).
- **InventoryService:** header note; `SetValidator` + `Net.Server.On` after RequestWearSkin's.
- **Contracts.spec:** `REQUESTS` entry; count 16 to 17, comment extended.
- **RemoteFuzz.spec:** `TEMPLATES` entry. Two independent invalid fields (unknown gun, `On = "not-a-bool"`), like RequestSaveSettings' template.

No other spec hard-codes the number of remotes or validators (checked every spec that loops over `Remotes` or `RequestSchemas.Validators`; the rest are lower bounds or computed). `ServerStorage.PartyUI_Rollback*` still holds older parked copies with 16; those are not live.

## Spec results (Edit mode, filtered)

| Filter | Passed | Failed | Skipped |
|---|---|---|---|
| Data/SetFavorite and SetFavorite | 10 | 0 | 0 |
| WearSkin | 16 | 0 | 0 |
| UIKit/Contracts | 12 | 0 | 0 |
| QA/Integration/RemoteFuzz | 0 | 0 | 1 (needs a playtest) |
| Data/Inventory | 10 | 0 | 0 |
| Damage/NoClientDamage | 3 | 0 | 0 |
| Core/Contracts | 10 | 0 | 0 |
| Foundation/Net | 34 | 0 | 0 |

`Data/SetFavorite` also runs the client's `ProfileAdapter.fromView` on the owner's view (on and off map back to the gun's item id), a reload through the MockDataStore, and the real `Net._createServer` pipeline (Schema drops, RateLimit at burst 4).

Because RemoteFuzz cannot run in Edit, its mutations were replayed once for this remote through the real Net pipeline, validator and handler (not added to the place): 52 messages, 0 raised, 0 unreported, Favorites unchanged. Its first check was run by source text too: all 46 c2s remotes have a template.

## Not verified

- Nothing was playtested: no client fired the remote, RemoteFuzz did not run live, and `InventoryService:Init` registering the handler at boot was checked by reading the source and compiling it, not by booting.
- A real DataStore save (specs use the mock store).

## Files here

- `before/`, `after/`: exact copies of each script, checked by checksum against Studio (`Types.Net.lua` etc.).
- `reapply_edits.py`: the exact-string edits as data. It rebuilt `after/` from `before/`. If an InkSync overwrites Studio, these are the hunks to put back, plus `after/SetFavorite.spec.lua`.

Rollback: restore each script from `before/` and delete `ServerStorage.Tests.Data.SetFavorite.spec`. Any favourites saved meanwhile stay valid in the profile.
