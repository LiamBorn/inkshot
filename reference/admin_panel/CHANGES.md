# Admin panel: what the build changed in the WIP place

Built 2026-10-08 by seven helpers (shared, server, client, movement, players, match, data) plus the integrator. Every change below exists **only in Studio**. An InkSync or Rojo sync can overwrite it, so this file is the list for putting it back.

Checksum = (h*31 + byte) mod 2^32 over the whole source, as in AGENT_RULES.md. Locally:

```sh
python3 -c "import sys,functools;print(functools.reduce(lambda h,b:(h*31+b)%4294967296,open(sys.argv[1],'rb').read(),0))" FILE.lua
```

Paths in the "Local copy" columns are relative to `reference/admin_panel/code/`. I re-computed every local copy on 2026-10-08. Each one matches the latest checksum in its helper's notes.

**¹ No helper note.** The client, players and data helpers left files but no CHANGES.md. Their checksums (marked ¹) were computed from the local copy. Check one against the live script before you trust it.

---

## 1. How to re-apply after a sync

1. Read the live script and compute its checksum.
2. Compare it with the table:
   - **= After:** nothing to do.
   - **= Before:** the sync reverted it. Push the local copy.
   - **Neither:** someone else changed it. Re-apply the hunk by hand (below), then record the new checksum here.
3. Push with `ScriptEditorService:UpdateSourceAsync`. For big files, serve `code/` with `python3 -m http.server <port>` and `HttpService:GetAsync` it.
4. Read the source back and check the checksum.
5. Run the specs listed for that area (§4).

**Getting a hunk.** Every changed script has its pre-change source in `code/<area>/original/` (server wave 1 also in `code/server/before_arg/`). `diff code/<area>/original/<path>.lua code/<area>/<name>.lua` gives the exact hunk. The players helper also saved its hunks as files in `code/players/patches/`.

**New scripts lost in a sync.** Re-create them as in AGENT_RULES.md:
- Outside `ServerStorage.Tests`: `Instance.new` + `UpdateSourceAsync`, with an existence check in the same call.
- Specs: `multi_edit` under a plain name, then rename to `X.spec`.

---

## 2. Changed existing scripts

| Script | Area | Before → After | What was added | Re-apply from |
|---|---|---|---|---|
| `ReplicatedStorage.Shared.Types.Keys` | integrator | 1231777821 → 302542065 | `PlayerAttributes.IsAdmin`, `AdminFly`, `AdminFrozen`, after `LoadoutIndex` | No copy; add the three keys by hand (`code/integrator/CHANGES.md`) |
| `ServerScriptService.Server.Services.SecurityService` | server | 629262435 → 1759997662 | `SetDebugAuthorizer(fn?)`; `IsAdmin` effect passed to DebugCommands | `server/SecurityService.lua` |
| `ServerScriptService.Server.Services.SecurityService.DebugCommands` | server | 3626974413 → 1414882044 | Optional `IsAdmin` option in `IsAuthorized` | `server/SecurityService.DebugCommands.lua` |
| `ServerScriptService.Server.Services.MovementValidationService` | movement | 220874824 → 77863490 | `SetExempt(id, on, reason?)`, `IsExempt(id)` | `movement/MovementValidationService.lua` |
| `ServerScriptService.Server.Services.MovementValidationService.MovementValidator` | movement | 800713795 → 68654279 | Per-track exemption reasons; off = `Reset(position, HandBackGrace)` | `movement/MovementValidator.lua` |
| `ReplicatedStorage.Shared.Movement.CharacterDriver` | movement | 1190167933 → 1942029028 | `StepFly`, `FlyDirection`, `FlyVelocity`, `Flying` | `movement/CharacterDriver.lua` |
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.MovementController` | movement | 1594327867 → 2245066880 | `AdminFly` attribute → fly; `IsFlying()`; DevBridge `FlyOn` / `Flying` | `movement/MovementController.lua` |
| `ServerScriptService.Server.Services.MatchService.MatchMachine` | match | 3469204837 → 2855020791 | `EndMatch(reason, options?)`, `IsTransitioning`, `SkipPhase(after?)`, `SetTimeRemaining` | `match/MatchMachine.lua` |
| `ServerScriptService.Server.Services.MatchService` | match | 3127633931 → 2013292961 | Wrappers for the four methods above | `match/MatchService.lua` |
| `ServerScriptService.Server.Services.RotationService.RotationMachine` | match | 1804660994 → 3152508810 | Pinned next round (`_pick`); `SetNextRound`, `GetNextRound`, `SkipVote`, `StartNextRound` | `match/RotationMachine.lua` |
| `ServerScriptService.Server.Services.RotationService` | match | 258688470 → 2798926787 | Those wrappers plus `GetTestOverrides`, `IsSuspendedForTests` | `match/RotationService.lua` |
| `ServerScriptService.Server.Services.SpecialService` | players | 4226599771 → 527461885 ¹ | `ClearLock(id)` | Hunk `players/patches/SpecialService.ClearLock.lua`: insert after `_SetLockedUntil` (original line 896). Whole file: `players/SpecialService.lua` |
| `ServerScriptService.Server.Services.WeaponService` | players | 3778058341 → 1186887363 ¹ | `RefillAmmo(id) -> boolean` | Hunk `players/patches/WeaponService.RefillAmmo.lua`: insert after `_SetAmmo` (original line 844). Whole file: `players/WeaponService.lua` |

All engine changes are additions only. The match changes are described in CONTRACT.md §8.

---

## 3. New scripts

### Shared: `ReplicatedStorage.Shared.Admin` (new Folder), shared helper

| Script | Checksum | Local copy |
|---|---|---|
| `….Admin.AdminProtocol` | 4230015760 | `shared/AdminProtocol.lua` |
| `….Admin.ArgWalk` | 212465928 | `shared/ArgWalk.lua` |
| `….Admin.ArgTypes` | 2102014462 | `shared/ArgTypes.lua` |
| `….Admin.ArgTypes.Support` (helpers, not a type) | 2288923400 | `shared/ArgTypes/Support.lua` |
| `….ArgTypes.Player` / `Players` | 3553481713 / 4239082780 | `shared/ArgTypes/<Type>.lua` |
| `….ArgTypes.Number` / `Duration` / `Text` | 3347352495 / 1674827818 / 1566852227 | 〃 |
| `….ArgTypes.Choice` / `Item` / `Weapon` | 2545047396 / 1374285413 / 1410127017 | 〃 |
| `….ArgTypes.Map` / `Mode` / `Team` | 682141163 / 2726533188 / 2449779878 | 〃 |
| `….ArgTypes.User` / `Confirm` | 3866136458 / 2455378151 | 〃 |

### Server: `ServerScriptService.Server.Services.AdminService` (Loader unit), server helper

| Script | Checksum | Local copy |
|---|---|---|
| `AdminService` | 1379162431 (was 1485172931) | `server/AdminService/AdminService.lua` |
| `.AdminConfig` | 2105177806 | `server/AdminService/AdminConfig.lua` |
| `.Admins` | 117826501 | `server/AdminService/Admins.lua` |
| `.Audit` | 2697525693 | `server/AdminService/Audit.lua` |
| `.Context` | 1868238650 (was 2920353714) | `server/AdminService/Context.lua` |
| `.Dispatcher` | 4292099644 (was 3252796073) | `server/AdminService/Dispatcher.lua` |
| `.Guards` | 571672544 (was 4159461398) | `server/AdminService/Guards.lua` |
| `.Hooks` | 1626870581 (was 134555656) | `server/AdminService/Hooks.lua` |
| `.Registry` | 4243201420 | `server/AdminService/Registry.lua` |
| `.Commands` | Folder | — |

The "was" numbers are from the server helper's first table. Its follow-up (the `Data.Arg` change) replaced them. The pre-follow-up sources are in `server/before_arg/`.

### Movement, movement helper

| Script | Checksum | Local copy |
|---|---|---|
| `ReplicatedStorage.Shared.Config.FlyConfig` | 3429123813 | `movement/FlyConfig.lua` |
| `ServerScriptService.Server.Services.AdminService.Actions` | 4075798284 | `movement/Actions.lua` |

### Client, client helper ¹

| Script | Checksum | Local copy |
|---|---|---|
| `ReplicatedStorage.Shared.Config.AdminUiConfig` | 3384348083 ¹ | `client/AdminUiConfig.lua` |
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.AdminController` (Loader unit) | 3035667127 ¹ | `client/AdminController.lua` |
| `….AdminController.PanelModel` | 2946564230 ¹ | `client/PanelModel.lua` |
| `….AdminController.PanelView` | 2510543684 ¹ | `client/PanelView.lua` |
| `….AdminController.Banner` | 1583855566 ¹ | `client/Banner.lua` |

`AdminController.DevBridge` is not a script. AdminController creates it as a BindableFunction at run time, in Studio only.

### Commands: `ServerScriptService.Server.Services.AdminService.Commands.<name>` (33 built, 1 in progress)

| Area | Command: checksum | Local copies |
|---|---|---|
| server | `help` 3181671621, `admins` 1272170597, `logs` 1872392633, `heal` 2089083080 | `server/AdminService/Commands/` |
| movement | `to` 2053434753, `bring` 3713442662, `tp` 1089954037, `fly` 691127557, `freeze` 4273552462, `unfreeze` 129647042 | `movement/Commands/` |
| players ¹ | `kill` 2680133878, `respawn` 2815663981, `god` 3926193309, `refill` 1342860566, `charge` 1178050104, `weapon` 2072845657, `team` 2632849622 | `players/Commands/` |
| match | `startround` 863574698, `endround` 2675126968, `skip` 2851569978, `time` 871136528, `map` 3377150060, `mode` 2175339091, `bots` 3563468188, `clearink` 3363768560, `announce` 2810050531 | `match/Commands/` |
| data ¹ | `give` 4219465791, `setlevel` 795900682, `stats` 1222905300, `resetdata` 2751345560, `kick` 438756770, `ban` 4271835939, `unban` 1838267434 | `data/<name>.lua` |
| **in progress** | `nametags`: no checksum yet. On / off / toggle, for "me" or "everyone". "me" lets the calling admin see name tags above everyone, through walls. "everyone" turns on normal name tags for all players, hidden by walls. The game had no name tags before. | Add its row, local copy and spec here when its helper reports. |

**Done 2026-10-08: `freeze` has its own state, `CharacterState.Id.AdminLocked` (15).** Frozen-state helper, for the integrator. Local copies in `code/frozen/`; pre-change sources in `code/frozen/original/`. Live copies were checked against these checksums before each push.

| Script | Before → After | Change | Local copy |
|---|---|---|---|
| `ReplicatedStorage.Shared.Types.CharacterState` | 1770603066 → 995970798 | `AdminLocked = 15` (MaxId 15; ids 0–14 unchanged): Kid, Alive, Locked profile, no action flags; free locomotion / DodgeRoll → AdminLocked → KidGround / KidAir (+ Dead / None) | `frozen/CharacterState.lua` |
| `…CharacterService.CombatantStore` | 955232802 → 2882859604 | `QUIET_HOLDS`: a client request during AdminLocked gets the `ServerOwned` correction with no report | `frozen/CombatantStore.lua` |
| `…AdminService.Actions` | 4075798284 → 4099405130 | Freeze / Unfreeze use AdminLocked; bot targets moved by `Teleport` or released by `Unfreeze` get a 1.5 s `AdminSettle` exemption (`Services.Delay`) | `frozen/Actions.lua` |
| `…AdminService.Commands.freeze` | 4273552462 → 4203488036 | Header comment only | `frozen/freeze.lua` |
| `Tests.Core["CharacterState.spec"]` | 3189005125 → 2563573937 | AdminLocked ids / flags / transitions (19 pass) | `frozen/specs/CharacterState.spec.lua` |
| `Tests.Security["StateOwnership.spec"]` | 1660228233 → 4148999020 | Quiet-hold case (9 pass) | `frozen/specs/StateOwnership.spec.lua` |
| `Tests.Admin["Actions.spec"]` | 2986988182 → 3697438395 | AdminLocked; mid-roll freeze; bot settle on teleport / unfreeze (17 pass) | `frozen/specs/Actions.spec.lua` |
| `Tests.Admin.Integration["AdminLive.spec"]` | 718553397 → 3648937974 | Live-check Target fix merged; AdminLocked; no `Character.ServerOwned` report; header says how to run it (not via RunTests) | `frozen/specs/AdminLive.spec.lua` |
| `Tests.Admin["FrozenState.spec"]` | new, 1311448547 | Real freeze / unfreeze commands + Actions over a real CombatantStore: AdminLocked, refused actions, no reports, ink refill, neutral pose, clearing (9 pass) | `frozen/specs/FrozenState.spec.lua` |

`unfreeze` and `Tests.Admin["MovementCommands.spec"]` are unchanged (neither refers to a state).

---

## 4. Specs added or changed

Results are Edit-mode runs as passed / failed / skipped. "n cases" means there is no result note: that is the number of `t.it` cases in the local copy.

### `ServerStorage.Tests.Admin`

| Spec | Area | Checksum | Last result |
|---|---|---|---|
| `ArgWalk.spec` | shared | 2631026788 | 12 / 0 / 0 |
| `ArgTypes.spec` | shared | 919572454 | 39 / 0 / 0 |
| `Admins.spec` | server | 3526226129 | 7 / 0 / 0 |
| `AdminService.spec` | server | 852759431 (was 2360052174) | 34 / 0 / 0 (was 27) |
| `Catalog.spec` | server | 3340265033 | 7 / 0 / 0 (match helper's run, after its 9 commands) |
| `FailClosed.spec` | server | 3359634606 | 3 / 0 / 0 |
| `Hooks.spec` | server | 1152390972 (was 876680146) | 11 / 0 / 0 (was 10) |
| `Guards.spec` | server | 1013093157 (was 2689040224) | 10 / 0 / 0 (was 9) |
| `ForgedRequests.spec` | server | 813008030 | 6 / 0 / 0 |
| `Actions.spec` | movement | 2986988182 | 14 pass |
| `MovementCommands.spec` | movement | 2110566672 | 10 pass |
| `MovementExempt.spec` | movement | 3563343306 | 10 pass |
| `FlyDriver.spec` | movement | 3182584932 | 8 pass |
| `Integration["AdminLive.spec"]` | movement | 718553397 | Play only; skips in Edit mode |
| `MatchCommands.spec` | match | 1803163346 | 32 pass |
| `PlayerCommands.spec` | players | 3836190663 ¹ | 23 cases |
| `DataCommands.spec` | data | 802662591 ¹ | 32 cases |
| `ModerationCommands.spec` | data | 1227158458 ¹ | 28 cases |
| `AdminController.spec` | client | 3850250567 ¹ | 9 cases |
| `PanelModel.spec` | client | 4187907485 ¹ | 13 cases |
| `PanelView.spec` | client | 1486328137 ¹ | 9 cases (tween timing is checked only while Studio draws) |

**Last whole-folder run: `Admin/` 317 / 0 / 1.** The server helper ran it after every helper had pushed. 317 is exactly the sum of all the specs above, the "n cases" ones included, and the 1 skip is AdminLive. So the specs without a note passed there.

### Other folders

| Spec | Area | Checksum | Last result |
|---|---|---|---|
| `Tests.Match["AdminControls.spec"]` (new) | match | 1535300237 | 17 pass |
| `Tests.Rotation["AdminRound.spec"]` (new) | match | 1372543043 | 15 pass |
| `Tests.Specials["ClearLock.spec"]` (new) | players | 2613495120 ¹ | 4 cases; skips in a running game |
| `Tests.Weapons["RefillAmmo.spec"]` (new) | players | 1643835092 ¹ | 3 cases; skips in a running game |
| `Tests.Security["DebugCommands.spec"]` (changed) | server | 3104550584 → 1975155859 | 10 / 0 / 0 (4 new tests) |
| `Tests.Security.Integration["ExploitSimulations.spec"]` (changed) | server | 4019821670 → 998090150 | Skips outside Play; its debug-commands test now also sets `IsAdmin = false` |

**Regression runs after the engine pushes** (Edit mode; same counts as before unless shown):
- **Match helper:**
  - Match/ 267 → 284 / 0 / 4; Rotation/ 68 → 83 / 0 / 4; Modes/ 114 / 0 / 6;
  - Security/MatchSource 5/0, Data/Progression 12/0, Ranked/MatchResolution 13/0.
- **Movement helper:** Movement 95/0/1, Squid 71/0/3, Character 192/0/2, Security 67/0/3, Bots 114/0/10.
- **Server helper:** Security/SecurityService 10/0/0, Core/Contracts 10/0/0, Damage/NoClientDamage 3/0/0, Data/SingleStore 3/0/0.
- **Integrator:** Keys 4/0.
- **Players helper:** no note on the Weapons/ and Specials/ folder runs.

---

## 5. Known risks and open items

| # | Item | Area | Notes |
|---|---|---|---|
| 1 | `freeze` reused the SpecialLocked state: **fixed 2026-10-08** | frozen-state helper | Now `AdminLocked` (§3): neutral pose, normal kid ink refill, no Low report for requests in flight. Still Locked-profile: no enemy-ink damage and no health regen while frozen (DamageModel skips Locked states), the same as before. Needs a live look at the pose. |
| 2 | RankedService rates admin-ended matches | match | `NoRewards` (Source "Test") stops only ProgressionService's rewards. A ranked match ended by `endround` is still rated. |
| 3 | `give xp` pays no level-up coins | data | On purpose: an admin grant gives exactly what was typed. Progression's normal XP grant pays coins on level-up. |
| 4 | Removed copies still count in `ItemExists` | data | Copies that `resetdata` removes (the only command that removes any) still count there. Open: decide whether that matters. |
| 5 | Placement under the HUD needs a live check | client | The column follows `GameplayHUDScreen` `Screen.Top.TopBar` / `Screen.Top.Roster` + 12 px (~290 px at 1080p). Only checked in Edit mode. |
| 6 | `ban` / `unban` need a published server | data | Studio refuses BanAsync / UnbanAsync (dry run). Test on a published private server (PLAN §9 M5). |
| 7 | Live playtest still pending | all | `Integration/AdminLive.spec` (Play) hasn't been run, and nobody has used the bar in a running game yet. Two wave-1 playtests did boot AdminService cleanly (no warnings). |
| 8 | `nametags` command in progress | (another helper) | The 34th command (§3). It isn't covered by the 317-test `Admin/` run. Re-run `Admin/` when it lands. |
| 9 | Checksums marked ¹ | client, players, data | Computed from local copies, not read from Studio. Confirm before the next re-apply. |
