# Skin crates build, helper B (server + admin), 2026-10-12

## What's in this folder
The local copies are the exact live sources (their checksums match the table below).
- `CrateService*.lua`: the unit and its children.
- `Commands.*.lua`: the three admin commands.
- `specs/`: the four specs.
- `live/`: read-only pulls of other owners' scripts, used as reference. They were never edited.

No existing script was edited, so there is no `before/`.

## Scripts (all new, WIP place)
| Script | Checksum |
|---|---|
| `ServerScriptService.Server.Services.CrateService` (loader unit) | 1219638615 |
| `CrateService.CrateCore` (rules over injected deps) | 2166148997 |
| `CrateService.CrateRoll` (pure rolls) | 486588979 |
| `CrateService.CratePlacement` (slot floor points on the plate) | 2096809461 |
| `AdminService.Commands.crate` (alias givecrate, Data, 437) | 3717996151 |
| `AdminService.Commands.opencrate` (alias unbox, 438) | 2028780023 |
| `AdminService.Commands.craterig` (alias forcerarity, 439) | 2523677951 |
| `ServerStorage.Tests.Crates.CrateRoll.spec` | 552497136 |
| `ServerStorage.Tests.Crates.CratePlacement.spec` | 3866781448 |
| `ServerStorage.Tests.Crates.CrateService.spec` | 2694314935 |
| `ServerStorage.Tests.Crates.CrateAdmin.spec` | 1756857164 |

## The broadcast actually sent
Each opening sends `Net.Server.FireAll("Notify", { Kind = "CrateShow", Text = "", Data })`, with this `Data`:

```lua
Data = { SessionId = <GUID>, UserId, DisplayName, CrateId, StartAt = GetServerTimeNow() + 0.35,
  Place = "Plate" | "Pedestal", Origin = Vector3 (Plate) | nil, Yaw = number (0 for Pedestal),
  Best = 1..6, Refund = total coins,
  Items = { -- drop order: Items[k].Slot = CrateMath.dropOrder(count)[k]
    { Slot, SkinId, ItemId, Rarity, Pos = Vector3 (Plate) | nil, Seed = 1..2147483646, Dupe = bool, Refund = refundOf | 0 } } }
```

When Best is 5 or higher, it also sends one `CrateFeed`:
- Text is "<DisplayName> unboxed Ink AK | Wildstyle".
- Data is `{ UserId, SkinId, Rarity, CrateId }`, describing the first best item.

Late join: the server sends `Net.Server.Fire("Notify", player, <same payload>)`.

## Deviations from CONTRACT and extra details
- **Check order in `Open`.** Order: known crate → `Deployed ~= true` → count is an integer from 1 to MaxOpen → profile loaded and has `Crates` → owns `count` → not busy. Busy also covers an opening that is still saving.
- **`Give`** also returns a third value, `added`. The count is clamped to MaxOwned, and nothing is saved when `added` is 0.
- **CrateLog rows** are `{ At, CrateId, SkinId, Rarity, Dupe, Refund }`. This follows A's v8 rule (no other fields allowed); the PLAN had no Refund.
- **Duplicate rule.** A crate is a duplicate when it is already in the profile, appeared earlier in the same opening, or was not granted. Duplicates are decided inside `apply`, so the refund and the grant always agree.
- **Missing base weapon.** When the rolled skin's base weapon is missing, the weapon is granted first (same as StoreService).
- **Feed.** Only one CrateFeed is sent per opening, not one per Legendary.
- **Late join.** Joiners are covered by `CharacterService.ClientReady`. Returning players are covered by `Deployed` turning false, but only once their client is ready. Each session is sent at most once per lobby stay. Pedestal shows replay only to their opener.
- **Placement.** Spots are pulled toward the opener first, then swung around them (up to 180°). Crates keep at least 3.5 studs from each other and from the opener.
  - If no spot fits on the opener's floor level (for example 10 crates opened on the ledge), any floor level is allowed.
  - If still nothing fits, the slot uses the most-pulled spot.
  - Cost: at most about 11 ms for 10 crates on the real plate.
- **DevBridge `FakeShow`.**
  - Its session is kept for late join (marked `Fake`).
  - It is not a busy lock.
  - It sends the feed unless `NoFeed` is set.
  - `UserId = 0` means a Pedestal preview opened by "Preview".
  - For every command, `UserId` defaults to the first player.
- **craterig choices** are the tiers that some crate has skins of (Common to Legendary today). A Mythic rig falls back to the best tier below it.

## Specs (Edit mode)
- Crates/CrateRoll: 9/0. This includes 100k seeded rolls per crate, within 5 sd per tier and per skin.
- Crates/CratePlacement: 11/0. This includes the real PlateBuilder plate, built far away and then destroyed.
- Crates/CrateService: 29/0. This includes running through the real Inventory and ProfileManager on schema v8.
- Crates/CrateAdmin: 13/0.
- Admin/: 376/1/1. The one failure was Admin/PanelView's tween timing, which passed alone (9/0) and is the known Studio-drawing flake.
- Social/Structure 8/0, Core/Loader 18/0, Core/Contracts 10/0.

## Not done / owed
No playtest was run (rule: never start play), so none of the following has been seen live:
- the boot line;
- DevBridge;
- a real `Open` → broadcast → clients;
- the late-join replay;
- placement on the live plate with a real walker.

Suggested live check: `crate me CosmicVault 10`, then `opencrate CosmicVault 10` in the lobby. Then call `CrateService.DevBridge:Invoke("State")`.
