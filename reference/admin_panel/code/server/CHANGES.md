# Server helper changes (admin panel, 2026-10-08)

Local copies of every script the server helper created or changed. Re-apply by pushing these files with
`ScriptEditorService:UpdateSourceAsync` after checking the live checksum ((h*31+byte) mod 2^32) is the
"before" one. `original/` holds the sources before the change.

## Changed

| Script | Before | After | Local copy |
|---|---|---|---|
| `ServerScriptService.Server.Services.SecurityService` | 629262435 | 1759997662 | `SecurityService.lua` |
| `…SecurityService.DebugCommands` | 3626974413 | 1414882044 | `SecurityService.DebugCommands.lua` |
| `ServerStorage.Tests.Security["DebugCommands.spec"]` | 3104550584 | 1975155859 | `DebugCommands.spec.lua` |
| `ServerStorage.Tests.Security.Integration["ExploitSimulations.spec"]` | 4019821670 | 998090150 | `ExploitSimulations.spec.lua` |

- SecurityService: `SetDebugAuthorizer(fn?)`, the `IsAdmin` effect (asks the stored authoriser; false when
  none, on an error or on any answer but `true`), passed to DebugCommands as its `IsAdmin` option.
- DebugCommands: optional `IsAdmin` option; `IsAuthorized = (AllowInStudio and IsStudio()) or listed UserId
  or IsAdmin(player)`. NotAuthorized still comes before UnknownCommand; handlers still run spawned on
  cloned Args; error texts and the closed schema are unchanged.
- DebugCommands.spec: 4 new tests for the option. ExploitSimulations: the "debug commands" test also sets
  `IsAdmin = false` with `IsStudio = false` (the Studio player LiamBorn is an admin).

## New (AdminService, a Loader unit; `ServerScriptService.Server.Services.AdminService`)

| Script | Checksum | Local copy |
|---|---|---|
| `AdminService` | 1485172931 | `AdminService/AdminService.lua` |
| `.AdminConfig` | 2105177806 | `AdminService/AdminConfig.lua` |
| `.Admins` | 117826501 | `AdminService/Admins.lua` |
| `.Audit` | 2697525693 | `AdminService/Audit.lua` |
| `.Context` | 2920353714 | `AdminService/Context.lua` |
| `.Dispatcher` | 3252796073 | `AdminService/Dispatcher.lua` |
| `.Guards` | 4159461398 | `AdminService/Guards.lua` |
| `.Hooks` | 134555656 | `AdminService/Hooks.lua` |
| `.Registry` | 4243201420 | `AdminService/Registry.lua` |
| `.Commands` (Folder) `.help` | 3181671621 | `AdminService/Commands/help.lua` |
| `.Commands.admins` | 1272170597 | `AdminService/Commands/admins.lua` |
| `.Commands.logs` | 1872392633 | `AdminService/Commands/logs.lua` |
| `.Commands.heal` | 2089083080 | `AdminService/Commands/heal.lua` |

Specs in `ServerStorage.Tests.Admin` (created with multi_edit as SrvTmp<Name>, then renamed):

| Spec | Checksum | Result (Edit mode) |
|---|---|---|
| `Admins.spec` | 3526226129 | 7 / 0 / 0 |
| `AdminService.spec` | 2360052174 | 27 / 0 / 0 |
| `Catalog.spec` | 3340265033 | 7 / 0 / 0 (17 command modules) |
| `FailClosed.spec` | 3359634606 | 3 / 0 / 0 |
| `Hooks.spec` | 876680146 | 10 / 0 / 0 |
| `Guards.spec` | 2689040224 | 9 / 0 / 0 |
| `ForgedRequests.spec` | 813008030 | 6 / 0 / 0 |

Also green: Security/DebugCommands 10/0/0, Security/SecurityService 10/0/0, Core/Contracts 10/0/0,
Damage/NoClientDamage 3/0/0, Data/SingleStore 3/0/0; ExploitSimulations skips outside Play.
Two foreign playtests booted the server with AdminService: "[Admin] 10 admin commands registered",
"[Admin] LiamBorn is an admin", no warnings, Loader booted 32 units.

The as-built ctx / Effects / runtime API are in CONTRACT.md §4.7.

## Follow-up (client request, 2026-10-08): Data.Arg and skipped Span text

- **Data.Arg.** Arg-specific refusals carry `Result.Arg`, which AdminService sends as AdminResult
  `Data.Arg`: the 1-based active-arg index of the prompt the panel reopens. This covers a missing
  required arg, a parse failure, a Needs = "Body" target and a guard or hook that returns its index
  as a second value. Every built-in guard except caller-only `HasBody()` does that, and so does the
  kick/ban rule. Arg is left out for too many args, confirm, the admin check, bugs and indexes past
  the active args.
- **Skipped optional Span text.** A kick-shaped request `{ "u:2", true }` already took the Default:
  the confirm flag comes off first and the missing slot falls back to Default. New specs cover it with
  fake and real types.

| Script | Before | After | Local copy (pre-change copies in `before_arg/`) |
|---|---|---|---|
| `AdminService` | 1485172931 | 1379162431 | `AdminService/AdminService.lua` |
| `.Dispatcher` | 3252796073 | 4292099644 | `AdminService/Dispatcher.lua` |
| `.Hooks` | 134555656 | 1626870581 | `AdminService/Hooks.lua` |
| `.Guards` | 4159461398 | 571672544 | `AdminService/Guards.lua` |
| `.Context` | 2920353714 | 1868238650 | `AdminService/Context.lua` |
| `Tests.Admin["AdminService.spec"]` | 2360052174 | 852759431 | `specs/AdminService.spec.lua` (34 / 0 / 0) |
| `Tests.Admin["Guards.spec"]` | 2689040224 | 1013093157 | `specs/Guards.spec.lua` (10 / 0 / 0) |
| `Tests.Admin["Hooks.spec"]` | 876680146 | 1152390972 | `specs/Hooks.spec.lua` (11 / 0 / 0) |

Filter "Admin/": 317 passed, 0 failed, 1 skipped (every helper's specs).
