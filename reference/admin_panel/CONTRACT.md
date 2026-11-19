# Admin panel: build contract

This is the shared interface that every build agent codes against, so their pieces fit without waiting on each other. It implements [PLAN.md](PLAN.md) with the decisions of 2026-10-08:
- one role, Admin, with every command;
- only listed UserIds are admins; Studio grants nothing;
- `kick` / `ban` never target another admin;
- `endround` pays no rewards.

If you must change something here, edit this file, say so in your report, and keep the change backwards compatible.

## 1. Where things live

| Path | Owner | What |
|---|---|---|
| `ReplicatedStorage.Shared.Types.Keys` → `PlayerAttributes` | integrator (done 2026-10-08, checksum 302542065) | `IsAdmin`, `AdminFly`, `AdminFrozen` (all booleans, written only by the server) |
| `ReplicatedStorage.Shared.Admin` (Folder) | shared | `AdminProtocol`, `ArgTypes` (+ one child per type, plus the `Support` helper child), `ArgWalk` |
| `ReplicatedStorage.Shared.Config.AdminUiConfig` | client | Look and tween numbers (PLAN §2, §4) |
| `ReplicatedStorage.Shared.Config.FlyConfig` | movement | Fly speeds and keys |
| `ServerScriptService.Server.Services.AdminService` (Loader unit) | server | Framework (§4) |
| `…AdminService.Actions` | movement | Server movement helpers (§6) |
| `…AdminService.Commands.<name>` | server: `help`, `admins`, `logs`, `heal`; movement: `to`, `bring`, `tp`, `fly`, `freeze`, `unfreeze`; wave 2: the rest | One module per command (§5) |
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.AdminController` (Loader unit) | client | `\` key, panel, banner, results (§7) |
| `SecurityService` + `SecurityService.DebugCommands` | server | Optional admin authoriser (§3) |
| `MovementValidationService`, `Shared.Movement.CharacterDriver`, `MovementController` | movement | `SetExempt`, fly mode (§6) |
| `ServerStorage.Tests.Admin.*` | each owner, one spec file per module | Specs |

If the Foundation/Structure spec forbids a new `ReplicatedStorage.Shared.Admin` folder, the shared agent picks the nearest allowed home, updates this table, and reports it.

## 2. AdminProtocol (shared constants)

```lua
-- ReplicatedStorage.Shared.Admin.AdminProtocol (frozen with Immutable.deepFreeze)
return {
	Version = 1,
	CommandPrefix = "Admin.",          -- DebugCommand.Command = CommandPrefix .. name
	CatalogCommand = "Admin.catalog",  -- internal: the client asks for its catalog
	Notify = { Catalog = "AdminCatalog", Result = "AdminResult", Announcement = "AdminAnnouncement" },
	Attributes = { IsAdmin = "IsAdmin", Fly = "AdminFly", Frozen = "AdminFrozen" }, -- same strings as Keys.PlayerAttributes
	MaxArgs = 8, MaxArgBytes = 64,     -- DebugCommand schema
	MaxTargets = 50,
}
```

## 3. Transport and authorisation

**Client → server.** `Net.Client.Fire("DebugCommand", { Command = "Admin.<name>", Args = { encoded... } })`.
- Args are positional, one per active argument (§4.3), each produced by `ArgType.Encode`.
- Trailing optional args may be left out; the server fills their `Default`.
- The client sends nothing unless `LocalPlayer:GetAttribute("IsAdmin") == true`. A non-admin sending DebugCommand is reported as exploit evidence.
- The client keeps one command in flight, with a 3 s timeout.

**Catalog pull.** After `IsAdmin` turns true, the client fires `{ Command = "Admin.catalog" }`. The server answers with `Notify` `AdminCatalog` (§4.4). The server also pushes the catalog once right after setting `IsAdmin`.

**Authoriser.**
- `SecurityService:SetDebugAuthorizer(fn: ((Player) -> boolean)?)` stores a synchronous callback.
- SecurityService's `Effects` gets a new key, `IsAdmin(player) -> boolean`. Its default calls the stored authoriser, or returns false when none is set. Specs override it with `SetEffects`.
- `DebugCommands.new` accepts an optional `IsAdmin` option. `IsAuthorized` becomes `(AllowInStudio and IsStudio()) or AdminUserIds[userId] or IsAdmin(player)`.
- Keep the order NotAuthorized → UnknownCommand.
- `AdminService:Init` calls `SetDebugAuthorizer(function(p) return Admins:Is(p.UserId) end)`.
- In Studio, `AllowInStudio` still lets every player reach the handler. AdminService then refuses anyone off the list with an `AdminResult` (`Ok = false`, "You're not an admin") and does not report it.

## 4. Server framework (AdminService)

### 4.1 Config and the admin list
- `AdminConfig` returns `{ Admins = { 2353469988, 68666864 }, Limits = { MaxCoins = 1e6, MaxXp = 1e6, ResultLines = 8, AuditSize = 200 } }`, frozen.
  - The two admin UserIds were given by the user on 2026-10-08. Nobody else is an admin.
- `Admins.new(userIds) -> { Is: (self, userId) -> boolean, List: (self) -> { number } }`. It is pure, and an empty list means nobody.
- On `PlayerAdded`, and for players already in the server, the server sets `player:SetAttribute("IsAdmin", true)` for admins. It never sets it for anyone else.

### 4.2 Command definition (server module, never replicated)

```lua
return {
	Name = "bring",                    -- lowercase, unique; "Admin." .. Name ≤ 64 bytes
	Aliases = { "tphere" },            -- client-side matching only
	Group = "Movement",                -- Movement | Players | Match | Data | Moderation | Tools
	Description = "Teleport players next to you",
	Order = 20,                        -- list position when the input is empty (lower first; default 1000, then name)
	Confirm = false,                   -- true: the client adds a yes/no last prompt; the server needs Args[#active + 1] == true
	StudioDryRun = false,              -- true: in Studio, Run receives ctx.DryRun = true and must not act
	Args = {
		{ Name = "players", Type = "Players", Needs = "Body", Options = { Bots = true } },
	},
	Guards = { Guards.MaxTargets(1, 50) }, -- server only
	Run = function(ctx, targets) ... return ctx.Ok("Brought %s to you", ctx.Describe(targets)) end,
}
```

ArgDef fields:
- `Name`: the prompt label.
- `Type`: an ArgTypes key.
- `Optional`, `Default`.
- `Needs = "Body"`.
- `When = { Arg = "<earlier arg Name>", Is = { values } }`.
- `Options`: a type-specific table.

### 4.3 Request pipeline (Dispatcher)
1. Look up the handler by exact name; unknown names are left to the registry.
2. Check the caller is an admin (list lookup). If not, refuse.
3. `ArgWalk.active(def.Args, values)` gives the active args, adding them one at a time and evaluating each `When` against the values parsed so far.
4. Check the count: too many → refuse; missing required → refuse; missing optional → Default.
5. `ArgTypes[Type].Parse(raw, argDef, env)` for each arg. The first failure refuses with its reason.
6. If `Confirm` is set, the next arg must be `true`.
7. Run the `BeforeRun` hooks in priority order (the built-in admin check is at -100), then `Guards` in order. The first string returned refuses.
8. `Run(ctx, ...values)`, inside `pcall`. An error gives "Something went wrong" to the client plus `warn("[Admin] …")`.
9. Run the `AfterRun` hooks; the audit entry is a built-in AfterRun hook.
10. Reply with `Notify` `AdminResult`.

Hook and effect APIs:
- `AdminService:RegisterHook("BeforeRun" | "AfterRun", fn(ctx) -> string?, priority?) -> unregister`. Hooks must not yield.
- `AdminService:SetEffects(effects?)`. Effects keys: `IsStudio`, `Now`, `Kick`, `Ban`, `Unban`, `FilterBroadcast`, `FilterForUser`, `GetUserIdFromName`, `Fire` (Notify sender), `FireAll`. `nil` restores the defaults.

### 4.4 Notify payloads (server → client)
- **Catalog:** `{ Kind = "AdminCatalog", Data = { Version = 1, Commands = { CatalogEntry } } }`. A `CatalogEntry` is the command definition minus `Run` and `Guards`, ordered by `Order` then `Name`. Plain data only.
- **Result:** `{ Kind = "AdminResult", Text = string, Data = { Command = name, Ok = boolean, Lines = { string }? } }`.
- **Announcement:** `{ Kind = "AdminAnnouncement", Text = filteredText, Data = { From = displayName } }`, sent with `FireAll`.

### 4.5 ctx (passed to hooks, guards and Run)
- `Caller: Player`, `CallerId: number?` (the CombatantId), `Command` (the definition), `Args` (parsed values), `IsStudio`, `DryRun`.
- `Ok(fmt, ...)`, `Fail(fmt, ...)`, `Lines(text, { lines })`. Each returns a result table.
- `Describe(targets) -> string`: "you", "LiamBorn", "everyone", "3 players".
- `Services`: a table of required service modules, which specs can swap.
- `Actions`: §6.
- `Admins`, `Audit`, `Log(fmt, ...)` at Info level.

### 4.6 Built-in guards (`AdminService.Guards`)
Each returns `fn(ctx) -> string?`:
- `MaxTargets(i, n)`
- `MaxTextLength(i, n)`
- `NonEmptyText(i)`
- `NotSelf(i)`
- `HasBody(i?)`: the caller when `i` is nil.
- `NotAdmin(i)`: refuses when any target is on the admin list.

### 4.7 As built (server helper, 2026-10-08; additive, backwards compatible)

**Pipeline details**
- Confirm commands: the last wire arg must be `true` (so `Args[#active + 1]` when every active arg is sent); it is taken off before the walk, so trailing optional args may still be left out.
- An optional arg sent as `""` counts as missing and takes its `Default`. `Default` is a wire value, parsed like a sent one (`"me"` → the caller).
- A last Text arg with `Options.Span` takes the remaining string slots (`ArgWalk.span`); a non-string after it refuses ("Too many arguments").
- `Needs = "Body"` is re-checked on the parsed targets after `Parse`.
- Built-in BeforeRun hooks: the admin list at -100, then at -90 `kick` / `ban` refuse any Player target on the admin list (whatever their Guards say). The built-in AfterRun audit hook is at -100 and logs one Info line.
- Hooks, guards and `Parse` run without yielding; a yield or an error refuses ("A hook yielded" / "Something went wrong") and warns `[Admin]`.
- **`Data.Arg`** (client request, 2026-10-08): a refusal about one arg adds `Data.Arg`, the 1-based active-arg index, to the AdminResult so the panel reopens that prompt. That covers a missing required arg, a `Parse` failure, a `Needs = "Body"` target, and a guard or BeforeRun hook that returns the index as a second value (`return reason, i`). All built-in guards do that except caller-only `HasBody()`, and so does the kick/ban rule. It is left out when no single arg is at fault: too many args, confirm, the admin check, bugs, or an index past the active args.
- A skipped optional Span Text sends no strings at all (kick `{ "u:2", true }`). Its slot is then missing, so it takes its `Default`.
- Refusals before `Run` are logged at Info and not audited. Result `Text` is cut at 200 bytes and `Lines` at `Limits.ResultLines` (the last line becomes "... N more").

**Effects** (`AdminService:SetEffects`; every value must be a function; unknown keys raise)

| Key | Signature | Default |
|---|---|---|
| `IsStudio` | `() -> boolean` | `RunService:IsStudio()` |
| `Now` | `() -> number` | `os.time()` (audit `At`) |
| `Kick` | `(player, message) -> ()` | `player:Kick(message)`; Studio only logs |
| `Ban` | `(config) -> (ok, problem?)` | `pcall(Players.BanAsync, config)`; Studio refuses |
| `Unban` | `(config) -> (ok, problem?)` | `pcall(Players.UnbanAsync, config)`; Studio refuses |
| `FilterBroadcast` | `(text, fromUserId) -> (ok, filtered or problem)` | `TextService:FilterStringAsync` + `GetNonChatStringForBroadcastAsync` |
| `FilterForUser` | `(text, fromUserId, toUserId) -> (ok, filtered or problem)` | `… GetNonChatStringForUserAsync` |
| `GetUserIdFromName` | `(name) -> number?` | `Players:GetUserIdFromNameAsync` in pcall |
| `Fire` | `(player, payload) -> ()` | `Net.Server.Fire("Notify", player, payload)` |
| `FireAll` | `(payload) -> ()` | `Net.Server.FireAll("Notify", payload)` |
| `GetEnv` (new) | `(caller) -> env` | the §5 server env: `Players`, `Teams`, `Bots` (from `ReplicatedStorage.Teams` / `Combatants`), `IsDeployed` (`Deployed` attribute), `TeamOf`, `ItemCatalog`, `MapInfo` (MapService records), `ModeCatalog`. `Caller` and `IsAdmin` are always set by AdminService. |

**ctx additions** (on top of §4.5)
- `Raw`: the wire args as received (confirm flag removed).
- `Effects`: the current effects table (wave 2: `ctx.Effects.Kick`, `.Ban`, `.FilterBroadcast`, `.FireAll` …).
- `Env`: the server env used for parsing. `Limits`: `AdminConfig.Limits`. `Catalog()`: the catalog data.
- `CombatantOf(target) -> number?`: `Actions.CombatantOf` when it exists, else CharacterService, else the `CombatantId` attribute.
- `Lines(text, lines, ok?)`: `ok = false` makes a refused multi-line result.
- `Result`: set for the AfterRun hooks.
- `ctx.Actions` is nil while `AdminService.Actions` doesn't exist (a command using it then answers "Something went wrong").

**AdminService API** (the live unit delegates to one runtime; specs build their own)
- `AdminService.new(options?) -> runtime` with options `Admins`, `Commands` (definitions or ModuleScripts), `Effects`, `Services`, `Actions` (`false` = none), `ArgTypes`, `ArgWalk`, `Limits`, `Register(name, handler)` (the debug command sink), `Warn(message)`, `Logger`.
- Runtime / unit methods: `RegisterHook`, `SetEffects`, `GetEffects`, `SetServices`, `SetActions`, `Dispatch(player, name, args) -> Result` (name without the prefix; it replies), `SendCatalog(player)`, `HandleCatalog(player, args)`, `GetCatalog()`, `IsAdmin(userId)`, `GetAudit()` (`List(count?)` newest first, `Count()`), `GetCommand(name)`, `AddCommand(def | module) -> (ok, problem?)`, `RemoveCommand(name)`, `Attach(sink)`, `MarkPlayer(player)`.
- `Registry.validate(def, argTypes?, maxArgs?, prefix?)` is what `Catalog.spec` runs on every module: lowercase `Name` equal to the module name, Group from the six, a one-line Description ≤ 120 bytes, ≤ 8 slots with the confirm flag, no required arg after an `Optional` one, functions only in `Run` / `Guards`.

## 5. Argument types (shared)

The module is `ReplicatedStorage.Shared.Admin.ArgTypes`, returning `{ [TypeName]: ArgType }`. Each ArgType:

```lua
{
	Prompt = "player",                                   -- default prompt label
	Rest = false,                                        -- true: consumes the rest of the typed line (Text)
	Suggest = function(text: string, def, env): { Row }, -- client
	Encode = function(value, def): string | number | boolean, -- client, fits the wire limits
	Parse = function(raw, def, env): (boolean, any),     -- server: ok, value | reason text
}
-- Row = { Label: string, Value: any, Dim: boolean? }   (Dim = shown but not usable, e.g. a lobby player for Needs = "Body")
```

**Client env:** `{ LocalPlayer, Players: { Player }, Teams: { {Id, Name} }, Bots: { {Id, Name, TeamId} }, IsDeployed: (Player) -> boolean, Catalog }`.

**Server env:** `{ Caller, Players: { Player }, Teams, Bots, IsDeployed, IsAdmin: (userId) -> boolean, ItemCatalog, MapInfo, ModeCatalog }`.

| Type | Wire value | Parsed value |
|---|---|---|
| `Player` | `"u:<UserId>"`, `"b:<CombatantId>"` (with `Options.Bots`), or `"me"` | one Target |
| `Players` | `"me"`, `"all"`, `"others"`, `"bots"`, `"team:<TeamId>"`, or `u:`/`b:` ids joined by commas (≤ 64 bytes) | `{ Target }` (1..`MaxTargets`) |
| `Number` | number | number within `Options.Min`/`Max`; `Options.Integer` floors |
| `Duration` | number of seconds, −1 = forever | number |
| `Text` | string ≤ 64 bytes; `Options.Span = true` lets it take the remaining slots, joined | string (not filtered; commands filter) |
| `Choice` | string from `Options.Choices` | string |
| `Item` | `"coins"`, `"xp"`, or an ItemCatalog id (weapon / skin / cosmetic; specials are refused) | `{ Kind = "Coins" \| "Xp" \| "Item", Id = string? }` |
| `Weapon`, `Map`, `Mode`, `Team` | id | id |
| `User` | name or numeric id string | string (resolved later by the command) |
| `Confirm` | boolean | must be `true` |

A Target is `{ Kind = "Player", Player = Player, UserId = number, Name = string } | { Kind = "Bot", CombatantId = number, Name = string }`.

`ArgWalk.active(args, values) -> { ArgDef }`, used by both sides.

**Clarifications (shared helper, 2026-10-08; all backwards compatible; details in `code/shared/READY.md`)**
- **Text `Options.Span`** is allowed only on a command's last arg.
  - `Encode(value, def, slots?)` returns a *list* of strings: the trimmed text cut into chunks of at most 64 bytes, never inside a UTF-8 character (each chunk is valid UTF-8). The client appends them to `Args` in order. A text that needs more chunks than `slots` is refused.
  - The dispatcher joins `raw[i], raw[i+1], …` while they are strings, with no separator (`ArgWalk.span(raw, i)`), and calls `Parse` once with the joined text. A non-string, such as the Confirm `true`, ends the span. The joined slots don't count as "too many args".
- **`Encode`** returns `(wire?, reason?)`: `nil` plus a reason when the value can't be sent.
- **`Row`** may also carry `Aliases: { string }?` (extra words for the fuzzy match) and `Reason: string?` (why a Dim row can't be taken). `Suggest` returns every candidate in base order. Ranking by the typed text is PanelModel's job. Number, Duration, Text and User also add a row for the typed text.
- **`ArgWalk.active`:** `values[i]` belongs to the i-th *active* arg; wire or parsed values both work. A `When` whose referenced value is missing uses that arg's `Default`, else the arg is inactive. Also `ArgWalk.span` and `ArgWalk.validate(args, types?)`.
- **Players keywords:**
  - `all` is every player, never bots. `bots` is every bot (only with `Options.Bots`).
  - `team:<id>` is the players whose `env.TeamOf(player)` is `id`, plus that team's bots (with `Options.Bots`).
  - With `Needs = "Body"`, keywords skip lobby players, and a lobby player named explicitly (`me`, an id) refuses.
- **Env additions:**
  - `TeamOf: (Player) -> number?` on both sides; team keywords need it.
  - On the client, `ItemCatalog` / `ModeCatalog` / `MapInfo` are optional. Without them, Item / Weapon / Map / Mode suggest the typed text.
  - `MapInfo` is a list, or an id-keyed table, of `MapService:GetMapInfo` records. `ModeCatalog` is the module or a list of its entries.
  - A missing `IsDeployed` means nobody is deployed (fails closed).
- **Parsed values:**
  - `Item` also gives `Name`, plus `SkinId` for a skin (then `Id` is the skin's base item).
  - `Team` is sent and parsed as the numeric TeamId.
  - `Text` refuses blank text, so an optional reason left empty should be left out.

## 6. Movement pieces (movement agent)
- **`MovementValidationService:SetExempt(id: number, on: boolean, reason: string?)`**
  - While on: no Speed / Rise / Teleport / Flight reports and no pull-back.
  - When it turns off: the history resets to the current position and `HandBackGrace` applies.
- **Fly**
  - The server sets the Player attribute `AdminFly`. MovementController watches it and flies:
    - AntiGravity stays on and MovementCore is skipped;
    - WASD moves along the camera in 3D;
    - Space goes up, LeftControl goes down, LeftShift goes faster;
    - squid form is blocked.
  - Tuning lives in `Shared.Config.FlyConfig`.
- **`AdminService.Actions`**
  - `Teleport(target, cframe) -> (boolean, string?)` (PLAN §6 recipe).
  - `FeetOf(target) -> CFrame?`, `BesideOf(target) -> CFrame?`.
  - `SetFly(target, on)` handles the attribute plus `SetExempt`, and clears both on death, respawn or leaving the round.
  - `IsFlying(target)`.
  - `Freeze(target)` / `Unfreeze(target)` use the dedicated state `CharacterState.Id.AdminLocked` (15, 2026-10-08) + `SpecialService.Motion`, plus the `AdminFrozen` attribute.
    - AdminLocked: server-owned kid hold, Locked profile (passive driver, exempt from movement checks), no fire / bomb / special / Super Jump, neutral pose, normal kid ink refill. Entered from free locomotion or DodgeRoll; left only to KidGround / KidAir, Dead or None.
    - Client requests during it are corrected (`ServerOwned`) without a security report (CombatantStore quiet hold).
    - Bot targets that `Teleport` moves or `Unfreeze` releases also get a 1.5 s `SetExempt(id, true, "AdminSettle")`, ended by a delay.
  - `CombatantOf(target) -> number?`.

## 7. Client (client agent)
- **`AdminController`**
  - Dependencies: InputController only (as built 2026-10-08). It doesn't need MovementController: MovementController watches the `AdminFly` attribute itself (§6).
  - Watches `IsAdmin`, pulls the catalog, and binds `\` through `UserInputService.InputBegan`. It ignores the key when `gameProcessed` is true, unless its own TextBox has focus.
  - Owns the ScreenGui `AdminPanel` (DisplayOrder 90) and the announcement banner. The banner is shown to everyone, not just admins.
- **`PanelModel`** is pure. It holds the input text, tokens, the active prompt (via `ArgWalk`), rows (via `ArgType.Suggest` plus fuzzy ranking: prefix, then word start, then substring; aliases count), the highlight, and history. It produces `{ Command, Args }` for sending.
- **`PanelView`** builds and animates the GUI to PLAN §2 and §4.
  - **Measured text size (as built):** the bubble and the rows use Builder Sans **26 px**, not PLAN's 20. The reference's letters are 1.4× what Builder Sans draws at 20 ("Kick" 38×15 px against 27×11, from an Edit-mode capture next to `reference.png`). Result lines scale the same way: 21 px, not 17. All values live in `AdminUiConfig`.
  - **Position:** the bubble top sits 196 px below the safe area. While `GameplayHUDScreen` shows, the column starts 12 px under the HUD's score bar and kill bar instead (~290 px at 1080p), clamped to 8..420.
- **`DevBridge`** (Studio only) answers `Open`, `Close`, `Type <text>`, `Key <Up|Down|Tab|Enter|Backspace|Escape>`, `State`, and `Catalog <table>` (inject a fake catalog).

## 8. Match and rotation APIs (match helper, as built 2026-10-08)

Additions only; every existing call behaves as before. Rows marked **extra** go beyond what WAVE2.md asked for. The match helper added them for the round commands. Local copies and before/after checksums: `code/match/CHANGES.md` and [CHANGES.md](CHANGES.md).

**`MatchService`** (wrappers over `MatchMachine`)

| API | Returns | Notes |
|---|---|---|
| `EndMatch(reason, options?)` | `boolean` | `options = { Winner?: TeamId, NoRewards?: boolean }`, nil = the old plain end. `Winner` (team modes only) replaces DetermineWinner's pick. `NoRewards` tags the match Source "Test", so ProgressionService grants nothing. Both apply only when this call ends the match. Raises on malformed options or an impossible Winner. |
| **extra** `SkipPhase(after?)` | `boolean` | Ends the current timed phase now, or `after` seconds from now (never later than its own timer), the way its timer would: Loading → Intro → Playing, Ended → Results → Resetting → idle. False for Playing / FinalPhase (they run on the match clock), untimed phases (Waiting, an idle Lobby, overtime) and inside a transition. Raises unless `after` is nil or a finite number ≥ 0. |
| **extra** `SetTimeRemaining(seconds, options?)` | `(true, nil)` or `(false, reason)` | `options = { NoRewards?: boolean }`. Sets the regulation time left (Playing / FinalPhase). It switches Playing ↔ FinalPhase as needed, re-arms the one-minute call-out, restarts the 10..1 countdown and replicates MatchEndsAt / PhaseEndsAt. Reasons: `NotRunning`, `Busy`, `NoMatch`, `NotLive`, `Overtime`. Raises unless 0 < seconds ≤ `MatchConfig.MaxMatchDuration`. The `time` command passes `NoRewards = true` when it shortens the round. |
| **extra** `IsTransitioning()` | `boolean` | True while a phase transition runs (StartMatch / AbortMatch / AddParticipant raise then). Round commands refuse and say "try again in a moment". |

**`RotationService`** (wrappers over `RotationMachine`)

| API | Returns | Notes |
|---|---|---|
| `StartNextRound()` | `(true, nil)` or `(false, reason)` | Closes the running round (an open vote locks, humans go back to the lobby, its bots leave), abandons its match (no results, no rewards) and starts the next one at once. Reasons: `Disabled`, `Busy`, `AbortFailed`, `Retrying`. Not from inside a MatchService handler. |
| `SetNextRound(mapId?, modeId?)` | `(true, nil)` or `(false, reason)` | Pins the next round. Both arguments are optional: `mapId` nil means any rotation map that hosts `modeId`, a nil `modeId` keeps the map only (the `map` command does this), and both nil clears the pin. Checked with `GetCandidates` / `MapService:SupportsMode`. Reasons: `Disabled`, `UnknownMap`, `MapCannotHostMode`, `UnknownMode`. `Describe().Pick` shows the pin; `Disable` clears it. |
| `SkipVote()` | `(true, "Opened" \| "Locked")` or `(false, reason)` | On the results screen it opens the map vote at once; during the vote it locks it. Reasons: `Disabled`, `NotVoting`. |
| **extra** `GetNextRound()` | `{ MapId?, ModeId?, Pinned: boolean }?` | The pinned or chosen next round, or nil. |
| **extra** `GetTestOverrides()` | `TestOverrides` | A copy of the current overrides. `SetTestOverrides` replaces them all, so `bots` merges `MinTeamSize` into this copy first. |
| **extra** `IsSuspendedForTests()` | `boolean` | True while `SuspendForTests` holds the rotation paused (a DevBridge "RunTests" run). It is a counter, released even when the suspend or restore fails. Round commands refuse while it is true. |

Internals: `RotationMachine` takes two optional env entries, `SkipMatchPhase(after?)` (→ `MatchService:SkipPhase`) and `IsMatchBusy()` (→ `MatchService:IsTransitioning`). Specs: `Tests.Match["AdminControls.spec"]`, `Tests.Rotation["AdminRound.spec"]`, `Tests.Admin["MatchCommands.spec"]`.
