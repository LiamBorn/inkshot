# Admin Dashboard build: contract for helpers (2026-10-14)

Plan: `reference/admin_dashboard/PLAN.md` (read §4, §5, §11). The user said **"go with the recommendations"**: every
★ decision in PLAN §11 is chosen. Do not re-ask them.

## 1. Rules for every helper (shared Studio!)

- Studio: WIP, `studio_id = 83455a0d-3272-4550-a3b7-b347f563ba7d`. Load the tools first with ToolSearch
  `select:mcp__Roblox_Studio__execute_luau,mcp__Roblox_Studio__script_read,mcp__Roblox_Studio__script_grep,mcp__Roblox_Studio__multi_edit,mcp__Roblox_Studio__get_studio_state,mcp__Roblox_Studio__search_game_tree,mcp__Roblox_Studio__inspect_instance`.
- Read `/Users/liamsantos/.claude/projects/-Users-liamsantos-Roblox-Splatoon/memory/wip-place-codebase.md` first (test
  runner, FreshRequire, MCP sandbox limits). The mirror at `reference/weapons_redesign/code/mirror` is from
  2026-10-13 and may be stale: **always `script_read` the live script before editing it.**
- Edit existing scripts **only** with `multi_edit` exact-string hunks. Whole-file pushes only for scripts you
  created. Keep `before/` and `after/` copies plus checksums `(h*31+byte) mod 2^32` in
  `reference/admin_dashboard/build/agents/<your area>/`, and a `CHANGES.md` there (script, before → after sum, what).
- **Never start or stop a playtest.** If `get_studio_state` shows Play, wait (it may be the user's or a peer's).
- Run **filtered** specs only (`RunDetailed({ Filter = "..." })` through FreshRequire, in a `task.spawn` that writes
  the summary to an attribute if it may run long). Never the full suite (the coordinator runs it).
- New specs: create with `multi_edit` under a plain name in the right `ServerStorage.Tests.<Folder>`, then rename to
  `X.spec` with execute_luau (execute_luau can't parent into Tests).
- **Another Claude session (the Equip frame go-live) is editing** `WeaponService`, `InventoryService`,
  `Shared.Networking.Remotes`, `RequestSchemas`, `EquipController` (+ Equip*), `StarterGui.UI.EquipScreen`.
  Don't touch those, except the weapons helper's WeaponService hunks **after** the coordinator says "WeaponService
  clear".
- Don't write memory files. Don't edit files owned by another helper (§4). If you need a change there, message
  `main` (SendMessage) with the exact hunk.
- Every hook must be a no-op for anyone without the power: one `Powers` lookup, nothing else changes.
- End with a short report: files changed (before → after checksums), specs + results, and **live checks owed**.

## 2. The Powers store (already pushed, checksum 1050429017)

`ServerScriptService.Server.Services.AdminService.Powers` (local copy: `build/code/server/Powers.lua`). Pure; requires
only Players. Server hooks require it directly:

```lua
local Powers = require(game:GetService("ServerScriptService").Server.Services.AdminService.Powers)
Powers.Has(combatantId, "InfInk")      -- Flag powers: InfInk Explosive AutoAim OneShot FastRespawn InfSpecial BigInk God
Powers.Scale(combatantId, "Speed")     -- Scale powers (1 when off): Speed 0.5-3, Jump 1-4, FireRate 1-3
Powers.Text(combatantId, "Weapon")     -- Text: Weapon (weapon id), Spectate (UserId string)
Powers.SetForPlayer(player, name, v) / Powers.SetForCombatant(id, name, v) / Powers.ForgetCombatant(id)
Powers.Changed:Connect(function(player?, combatantId?, name, value) end)   -- also re-fires every power on a new combatant
Powers.UsedThisRound(player), Powers.ResetRound(), Powers.Start()
```

**Player attributes** (written by Powers, read by clients): `Admin` .. name, i.e. `AdminInfInk`, `AdminExplosive`,
`AdminSpeed` (number, nil = 1), `AdminJump`, `AdminFireRate`, `AdminAutoAim`, `AdminOneShot`, `AdminFastRespawn`,
`AdminInfSpecial`, `AdminBigInk`, `AdminGod`, `AdminWeapon` (id), `AdminSpectate` (UserId string). Existing:
`AdminFly`, `AdminFrozen`, `AdminNameTags`, `IsAdmin`. **ReplicatedStorage attributes** (match tools):
`MatchClockPaused` (bool), `BotsFrozen` (bool), `RotationOff` (bool).

## 3. APIs helpers add for each other (names are fixed; code against them, feature-detect if absent)

| API | Owner | Used by |
|---|---|---|
| `MatchService:PauseClock() / :ResumeClock() / :IsClockPaused()` (sets RS `MatchClockPaused`) | match | commands |
| `BotService:SetFrozen(on) / :IsFrozen()` (sets RS `BotsFrozen`) | match | commands |
| `TurfGridService:FillOwners(teamId) -> cells` (replicated like a normal paint) | match | commands |
| `RotationService:SetEnabled(on) / :IsEnabled()` (sets RS `RotationOff`) | match | commands |
| `WeaponService:AdminBlast(ownerId, centre: Vector3)` | weapons | WeaponService itself |
| `AdminService.PowerEffects` (God modifier, movement exemptions, Weapon re-equip, bot cleanup) | commands | — |

## 4. Who owns what

| Helper | Files (edit / create) |
|---|---|
| **commands** | `AdminService` (Start: `Powers.Start()` + PowerEffects), new `AdminService.PowerEffects`, `AdminService.Commands.*` (new + god / fly / weapon changes), `Shared.Types.Keys` (attribute keys), `Shared.Admin.*` if an ArgType needs a tweak, specs in `Tests.Admin` |
| **weapons** | `CharacterService` (+ CombatantStore), `PaintService`, `DamageService`, `WeaponService` (after "clear"), `BombService` if needed, client `WeaponController` (+ ArsenalPredictor) and the ink gauge reader; specs in `Tests.Weapons` / `Tests.Damage` / `Tests.Paint` / `Tests.Character` |
| **movement** | `Shared.Movement.*` (CharacterDriver, KidMovement, SquidMovement, MovementCore if needed), client `MovementController`, `LobbyController.LobbyWalk` (speed only, LobbyController is at 199 locals: no new top-level locals there), `CameraController` (+ AimSolver) and a new spectate module; specs in `Tests.Movement` / `Tests.Camera` |
| **match** | `RespawnService`, `SpecialService`, `MatchService` (+ MatchMachine), `BotService`, `TurfGridService`, `RotationService` (+ RotationMachine), `ProgressionService` / the rewards path; specs in their folders |
| **coordinator** (me) | Figma, the import, the dashboard client (`AdminDashboardController`), `AdminController` (`:Run`), lobby / match HUD entry points, full suite, playtests |

## 5. Command list (commands helper)

All in `AdminService/Commands`, one module each, `Name` = module name. `state` = Choice `on | off | toggle`
(default `toggle`; toggle = off only when every target already has it). Players default `me`.

| Command | Args | Effect | Bots |
|---|---|---|---|
| `infink` `explosive` `oneshot` `bigink` `infspecial` `fastrespawn` | `[players] [state]` | Powers flag | yes (SetForCombatant) |
| `autoaim` | `[players] [state]` | Powers flag | no |
| `speed` | `[players] [x: 0.5-3]` (default 1) | Powers scale | no |
| `jump` | `[players] [x: 1-4]` | Powers scale | no |
| `firerate` | `[players] [x: 1-3]` | Powers scale | no |
| `god` (changed) | `[players] [state]` | as today + Powers `God` (attribute `AdminGod`) | yes |
| `fly` (changed) | `[players] [state]` | as today with an explicit state | no |
| `weapon` (changed) | `players weapon [until: spawn \| changed]` | `spawn` = today (this life); `changed` = Powers `Weapon` (re-equipped on every spawn); a **lobby** target always gets `changed` (armed for the deploy) | spawn only |
| `unweapon` | `[players]` | clears Powers `Weapon`; re-equips their loadout if alive | — |
| `spectate` | `[player]` (none = off) | Powers `Spectate` = target UserId on the caller | — |
| `pausetimer` `freezebots` `rotation` | `[state]` | the match APIs (§3) | — |
| `fillink` | `team` | `TurfGridService:FillOwners` | — |
| `shutdown` | `[message] confirm` | Notify AdminAnnouncement + 10 s countdown, then kick everyone with the message (Studio: dry run) | — |

Result texts, short and plain: `"Infinite Ink on: you"`, `"Speed 2.00x: you"`; a lobby target adds
`" · starts when you deploy"`. Refusals say why (`"Bots can't use Auto Aim"`).
