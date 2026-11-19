# Skin crates build — helper A (catalog + skins + data), 2026-10-12

WIP place, Edit mode. `before/` = live sources right before my edits, `after/` = live sources after (checksums
(h*31+byte) mod 2^32 below match the files). Titles had handed these files over (their checksums = my "before").

## Scripts

| Script | Before | After | What |
|---|---|---|---|
| `ReplicatedStorage.Shared.Config.ItemCatalog` | 3183984921 | 3858489924 | 36 crate skins generated from `CrateConfig.Skins` (`{ ItemId, DisplayName = Name, SortOrder, Rarity, Crate = CrateId }`, no Price, not Premium); `CatalogSkin.Crate` / `SkinEntry.Crate`; build asserts (no id collision; a crate skin is neither premium nor priced); `ShopKeys` leaves crate skins out; `CatalogKeys` lists them; new `ItemCatalog.IsCrateSkin(key)` |
| `ServerScriptService.Server.Services.DataService.Migrations` | 2372180134 | 3122641254 | `CurrentVersion = 8`; new `Steps[7]` = `v7ToV8` (adds `Crates = {}`, `CrateLog = {}` when missing; pure, additive) |
| `ServerScriptService.Server.Services.DataService.ProfileSchema` | 3097568400 | 1578435779 | v8 fields `Crates`, `CrateLog` (KNOWN_FIELDS, `new`, `reconcile`, `validate`), `CrateLogEntry` type, `ProfileSchema.MaxCratesOwned` (= CrateConfig.MaxOwned 999) / `MaxCrateLog` (= CrateConfig.LogSize 50), view `ProfileView.Crates` (a copy of the counts; the log stays server-only) |
| `ReplicatedStorage.Shared.Types.Player` | 1281717076 | 3864055257 | `ProfileView.Crates: { [string]: number }?` |
| `ServerStorage.Tests.Data.Fixtures.ProfileV8` | new | 1789945769 | golden v8 profile (ProfileV7 + crates of each kind, 3 log entries incl. a dupe refund, 2 crate skin copies) |
| `ServerStorage.Tests.Crates` (Folder) + `CrateConfig.spec` | new | 2552998473 | 9 tests: crates / odds sum 100 / tiers with odds have skins and vice versa / no Mythic odds / refundOf = floor(Value/2) / limits + frozen / skin ids / every crate skin in ItemCatalog with Crate = its crate, not premium, not in ShopKeys, in CatalogKeys / WeaponSkins look with no SkinLook.problems matching CrateConfig.Look / distinct looks per gun |
| `Tests.Data.ItemCatalog.spec` | 3077503782 | 1860866037 | exact pins: all 38 skins (Koi + 36 crate rows), `SkinsOf` per gun, `CatalogKeys` (45 keys); new describe "crate skins" (generated from CrateConfig, no price/value, not in shop, NotForSale, never free: validateSlots SkinNotOwned / canUseSkin / repairLoadout) |
| `Tests.Data.Migrations.spec` | 3327208613 | 2873340614 | chain ends at v8 everywhere; current golden = ProfileV8; new describe "v7 -> v8 (skin crates)" (step, additive, load v7, golden v8 untouched + view, reconcile repairs, strict validate) |
| `Tests.Data.ProfileSchema.spec` | 366029470 | 3453115957 | v8 defaults, 3 crate reject cases, view `Crates` (+ CrateLog not in the view), "(v8) shows the unopened crates as a copy" |
| `Tests.Data.Shop.spec` | 4036195094 | 1733127970 | every catalog skin is premium **or a crate skin**, Price 0, not in ShopKeys |
| `Tests.Data.RecentMatches.spec` | 3990927817 | 183768498 | v1 chain ends at v8 (2 pins) |
| `Tests.Weapons.SkinLook.spec` | 1360306760 | 2178226153 | catalog-skin count pinned to `2 + #CrateConfig.Skins` (was `>= 2`) |

`InventoryService.Ownership` (486157130) **unchanged**: it only rules on `ItemCatalog.Items` (crate skins are not items),
and the skin paths in `InventoryService.Arsenal` already need a copy (`ownsSkin`), refuse Price 0 (`purchasePlan`
NotForSale) and never auto-grant skins (`missingGrants` = starter items only).

## WeaponSkins looks (instances, not scripts)

`ReplicatedStorage.WeaponSkins.<SkinId>` × 36, built by `build_weapon_skins.lua` (re-runnable: `HttpService:GetAsync`
it from `python3 -m http.server 8872` in this folder, `loadstring(src)()()`). Folder attributes `ItemId`, `Crate`,
`CratePlaceholder = true`; Configurations `Ivory` / `Dark` with `Color`, `Material`, `TextureID = ""`, plus
`Reflectance = 0.15` on Foil / Metal parts. Re-runs refresh only folders with `CratePlaceholder = true`, so a real look
authored later (drop the attribute) is never overwritten. Result: 36 created, 0 SkinLook.problems.

## Data contract for helper B (CrateService)

- `profile.Crates : { [CrateId]: integer }` — keys must be `CrateConfig.IsCrate` ids; counts whole, `0..ProfileSchema.MaxCratesOwned` (999). A 0 entry is valid (may stay after the last opening). validate refuses unknown ids / fractions / negatives / > 999.
- `profile.CrateLog : { CrateLogEntry }` — array, **oldest first**, at most `ProfileSchema.MaxCrateLog` (50): append with `table.insert(log, e)`, then `while #log > ProfileSchema.MaxCrateLog do table.remove(log, 1) end`. Entry = exactly `{ At: number (finite >= 0, unix s), CrateId: string, SkinId: string, Rarity: string, Dupe: boolean, Refund: integer 0..CurrencyMax }` (short strings ≤ 64; any extra field fails validate; CrateId need not be a live crate so history survives).
- reconcile on load: unknown crate ids dropped, negative / NaN → 0, fractions floored, > 999 clamped; unreadable log entries dropped (bad At → now, bad Refund → 0), log trimmed to the newest 50.
- View: `ProfileView.Crates` (copy of the counts). Crate skins are normal skin copies (`Inventory.Items[...] = { ItemId, SkinId, Serial, AcquiredAt }`), granted through `InventoryService:GrantCopiesAsync` (dupes not granted again).

## Not changed / notes

- `AdminService.Commands.resetdata` untouched: it copies every non-KEEP field from `ProfileSchema.new`, so a reset
  empties `Crates` / `CrateLog` automatically, and it keeps only **premium** skin copies, so crate skin copies are
  wiped by a reset. If crate skins should survive a reset (once crates are bought), resetdata's `isPremium` needs a
  crate-skin case — lead's call.
- Crate skins are worth 0 in net worth (Value = Price = 0), like the premium Koi skins.

## Specs run (filters, all green)

Data/ 274/0/2 · Admin/ 377/0/1 · Crates/ 9/0 · Weapons/SkinLook 9/0 · Weapons/WeaponConfig 5/0 · Titles/ 62/0 ·
Security/ 68/0/3 · Quests/ 88/0/1 · Menus/ 146/0/2 · Lobby/LoadoutData 13 · Lobby/ShopModel 17 · Lobby/LobbyScreens 10 ·
Lobby/ShowcaseHud 12 · Modes/GunGame/GunGameRules 13 · Specials/SpecialGauge 11.
