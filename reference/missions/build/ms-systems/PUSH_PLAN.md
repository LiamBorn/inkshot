# ms-systems push plan: DONE 2026-11-05 ~03:52 UTC, every row verified live (see CHANGES.md)

(Written 2026-11-04 ~19:00 while waiting for the lead's "Studio go".)

Already in Studio (verified by checksum): MissionsConfig, Shared.Missions.* (6), ProfileSchema 73790 / 2096706258,
MissionsController 14594 / 839180535, Services.MissionsService 17782 / 3831125635 + MissionsCore 26630 / 2527589990.

Push in this order. Before each: the live sum must equal "before"; after each: the live sum must equal "after" and the
source must compile (`loadstring`). Edits are the exact-string hunks in `patches/<name>.json` (multi_edit, one call each).

| # | Script | before (live) | after | patch |
|---|---|---|---|---|
| 1 | ServerScriptService.Server.Services.QuestService.QuestTracker | 26864 / 1273504625 | 27979 / 3204099614 | QuestTracker.json |
| 2 | ServerScriptService.Server.Services.QuestService | 27822 / 2849562403 | 28506 / 3080298527 | QuestService.json |
| 3 | ReplicatedStorage.Shared.Networking.RequestSchemas | 8277 / 4125118540 (Shop) | 9690 / 2564921544 | RequestSchemas.json (rebased on the Shop's) |
| 4 | ReplicatedStorage.Shared.Networking.Remotes | 14526 / 3366987199 | 15464 / 3635151554 | Remotes.json |
| 5 | ReplicatedStorage.Shared.Types.Net | 25187 / 3956711361 (Shop) | 27045 / 731171658 | TypesNet.json |
| 6 | ServerStorage.Tests.UIKit.Contracts.spec | 18973 / 111155307 | 20727 / 3339461220 | Contracts.json |
| 7 | ServerStorage.Tests.QA.Integration.RemoteFuzz.spec | 24973 / 733388993 (Shop) | 25555 / 2288196285 | RemoteFuzz.json |
| 8 | StarterPlayer…Controllers.QuestController.QuestToast | 34113 / 574308555 | 35064 / 225728625 | QuestToast.json |
| 9 | ServerScriptService.Server.Bootstrap | 6856 / 3522959849 | 7553 / 545651548 | Bootstrap.json |

New scripts (multi_edit create; specs as a plain name, then renamed to `X.spec`):

| Script | bytes / sum | local |
|---|---|---|
| ServerScriptService.Server.Services.AdminService.Commands.missions | 5967 / 2116763534 | code/…Commands.missions.lua |
| ServerStorage.Tests.Missions.MissionsRules.spec | 22705 / 2824657089 | code/ServerStorage.Tests.Missions.MissionsRules.spec.lua |
| ServerStorage.Tests.Missions.MissionsService.spec | 24823 / 2774889839 | code/ServerStorage.Tests.Missions.MissionsService.spec.lua |
| ServerStorage.Tests.Missions.MissionsController.spec | 10096 / 3393775857 | code/ServerStorage.Tests.Missions.MissionsController.spec.lua |

Then run (filtered, never the full suite): `Missions`, `UIKit/Contracts`, `QA/Integration/RemoteFuzz` (skips in Edit),
`Admin/Catalog`, `Quests/QuestService` (the tracker hook), `Shop/StorePacks` and `StoreService` (the Shop's request
schema), `Damage/NoClientDamage`. Send the new sums of RequestSchemas / Types.Net / RemoteFuzz to "Detailed Shop Plan with
videos" and the lead.

Pre-Shop copies of RequestSchemas / Types.Net / RemoteFuzz (my first patches) are in `before_preshop/`, `after_preshop/`
(never pushed).

## Fix 2: admin `missions xp` (2026-11-05). DONE ~12:25 UTC: both rows pushed and read back. Missions 114/0, Missions/MissionsService 21/0, Admin/Catalog 7/0

The bug and the fix are described in CHANGES.md "Fix 2". Both scripts are mine. Run each snippet as one execute_luau
call. Each one checks the "before" sum itself and prints `STOP: …` instead of writing if anything moved.

| # | Script | before (live) | after | snippet |
|---|---|---|---|---|
| F2.1 | ServerScriptService.Server.Services.AdminService.Commands.missions | 5967 / 2116763534 | 6580 / 2958186424 | `push/fix2_missions_cmd.luau` |
| F2.2 | ServerStorage.Tests.Missions["MissionsService.spec"] | 24823 / 2774889839 | 30997 / 834692189 | `push/fix2_MissionsServiceSpec.luau` |

Expected output: `applied=true live 6580 / 2958186424`, then `applied=true live 30997 / 834692189`. After that, run the
filtered specs, one at a time: `Missions` (82 / 0 expected) and `Admin/Catalog` (7 / 0). Live re-check (the lead's):
`missions me xp 100` from the admin bar and the AdminPanel, plus `newday`.
