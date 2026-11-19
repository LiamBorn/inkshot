# How to add an admin command

**A command is one ModuleScript** in `ServerScriptService.Server.Services.AdminService.Commands`, named exactly like its `Name`. Nothing else changes:
- AdminService registers it as the debug command `Admin.<name>`. It also picks up modules added later.
- Admins get it in their catalog.
- The panel lists it, walks its prompts and shows its answer. No client code is needed.

**Sources.** This recipe is the build as it stands (2026-10-08). For details, see [CONTRACT.md](CONTRACT.md) §4.2 (definition), §4.7 (pipeline, ctx, Effects) and §5 (arg types). Real examples are in `code/*/Commands/` and `code/data/`.

## 1. Minimal example

```lua
--!strict
--[[
	Commands/ping: checks that the admin bar reaches the server.
	Owner: <area>, <date>. Contract: reference/admin_panel/CONTRACT.md §4.2.
]]

return {
	Name = "ping",
	Group = "Tools",
	Description = "Check that the admin bar reaches the server",
	Run = function(ctx: any): any
		return ctx.Ok("Pong, %s", ctx.Caller.Name)
	end,
}
```

## 2. With an argument (the shape of the real `heal`)

```lua
--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local Guards = require(script.Parent.Parent.Guards)

return {
	Name = "ink",
	Group = "Players",
	Description = "Fill the ink tank",
	Order = 140,
	Args = {
		{ Name = "players", Type = "Players", Optional = true, Default = "me", Needs = "Body", Options = { Bots = true } },
	},
	Guards = { Guards.MaxTargets(1, 50) },
	Run = function(ctx: any, targets: { any }): any
		for _, target in targets do
			local id = ctx.CombatantOf(target)
			if id ~= nil then
				ctx.Services.CharacterService:AddInk(id, PlayerConfig.Ink.Max)
			end
		end
		return ctx.Ok("Ink filled: %s", ctx.Describe(targets))
	end,
}
```

- `Run` gets one parsed value per *active* arg, in order. `ink` + Enter fills your own tank (Default `"me"`); `ink` + Tab asks who.
- A Target is `{ Kind = "Player", Player, UserId, Name }` or `{ Kind = "Bot", CombatantId, Name }`. `ctx.CombatantOf(target)` gives its CombatantId.

## 3. Command fields

| Field | Needed | Rules |
|---|---|---|
| `Name` | yes | Lowercase letters, digits and `_`, starting with a letter. Must equal the module name. `"Admin." .. Name` ≤ 64 bytes. Not `catalog`, `givecurrency` or `qanosuchcommand`. |
| `Aliases` | no | Same rule. Names and aliases are unique across all commands. Only the panel matches aliases; the server takes exact names only. |
| `Group` | yes | `Movement`, `Players`, `Match`, `Data`, `Moderation` or `Tools`. |
| `Description` | yes | One line, 1–120 bytes. `help` shows it. |
| `Order` | no | List position when the input is empty (default 1000, then Name). In use: Movement 10–60, Players 100–135, Match 200–280, Data 400–430, Moderation 500–520, Tools 900–920. |
| `Confirm` | no | `true` adds a yes / no last prompt (§6). |
| `StudioDryRun` | no | `true`: in Studio `ctx.DryRun` is true and Run must only report (§6). |
| `Args` | no | A list of ArgDefs (below). At most 8 slots, the confirm flag included. |
| `Guards` | no | A list of guard functions (§5). |
| `Run` | yes | `Run(ctx, ...values)`. It may yield. An error answers "Something went wrong" and warns `[Admin]`. |

Apart from `Run` and `Guards`, everything must be plain data (no functions, Instances or cycles), because it travels to the client in the catalog.

**What `Run` returns**
- `ctx.Ok(fmt, ...)` or `ctx.Fail(fmt, ...)`;
- `ctx.Lines(text, { lines }, ok?)` for a multi-line answer;
- `nil` (Ok "Done") or a string (Ok with that text).

The text is cut at 200 bytes and the lines at 8.

**ArgDef fields**

| Field | Rules |
|---|---|
| `Name` | The prompt label, unique in the command. |
| `Type` | A key of `ArgTypes` (§4). |
| `Optional`, `Default` | No required arg after an optional one, unless it has a `When`. `Default` is a *wire* value, parsed like a sent one (`"me"` → the caller). An optional arg sent as `""` takes its Default. |
| `Needs = "Body"` | The target must be deployed in the round. The panel dims lobby players, and the server re-checks after parsing. |
| `When = { Arg = "item", Is = { "coins", "xp" } }` | The prompt appears only when that *earlier* arg's wire value is in `Is` (from `give`). |
| `Options` | Per type (§4). |

## 4. Arg types

| Type | Options | `Run` receives |
|---|---|---|
| `Player` | `Bots` | one Target |
| `Players` | `Bots` | `{ Target }`, 1–50 (keywords `me`, `all`, `others`, `bots`, `team:<id>`) |
| `Number` | `Min`, `Max`, `Integer`, `Presets` | number |
| `Duration` | `Min` (60 s), `Max` (365 d), `Forever` (true), `Presets` | seconds, −1 = forever |
| `Text` | `MaxLength` (64, or 400 with Span), `Span` (last arg only: takes the remaining slots) | trimmed, non-blank string. **Not filtered:** the command filters it. |
| `Choice` | `Choices` (required) | the exact choice |
| `Item` | — | `{ Kind = "Coins" \| "Xp" \| "Item", Id?, SkinId?, Name }` |
| `Weapon`, `Map`, `Mode` | — | id string |
| `Team` | — | numeric TeamId |
| `User` | — | a username or UserId string; resolve it with `ctx.Effects.GetUserIdFromName` |
| `Confirm` | — | Don't list it in `Args`; set `Confirm = true` instead. |

A new type is one module in `ReplicatedStorage.Shared.Admin.ArgTypes`, plus its key in `ArgTypes` and cases in `ArgTypes.spec`. That is the shared area's code.

## 5. Guards

Built-ins live in `AdminService.Guards` (`require(script.Parent.Parent.Guards)`). `i` is the arg's position among the active args.

| Guard | Refuses when |
|---|---|
| `MaxTargets(i, n)` | no target, or more than `n` |
| `MaxTextLength(i, n)` | the text is longer than `n` characters |
| `NonEmptyText(i)` | the text is blank |
| `NotSelf(i)` | a target is the caller |
| `HasBody(i?)` | a target (the caller when `i` is nil) isn't in the round |
| `NotAdmin(i)` | a target is on the admin list |

**Custom guards.** A custom guard is any function `fn(ctx) -> (reason?, argIndex?)`, for example `roundGuard` in `endround`.
- Return a reason to refuse.
- Also return the arg index, and the panel reopens that prompt.
- It must not yield and only reads `ctx`.

**Order.** The BeforeRun hooks run first (the admin list, then "kick / ban never hit an admin"), then `Guards` in list order. That built-in hook covers only commands named `kick` and `ban`. Any other command that must never hit an admin has to add `Guards.NotAdmin` itself.

## 6. Confirm and StudioDryRun

- **`Confirm = true`.** Use it for anything hard to undo (`kick`, `ban`, `resetdata`, `endround`).
  - The panel adds a yes / no last prompt and sends `true` as the last wire arg.
  - The server refuses without it ("Confirm to run …").
  - It uses one of the 8 slots.
- **`StudioDryRun = true`.** Use it for anything that must never happen from Studio (`kick`, `ban`, `unban`).
  - In Studio, `ctx.DryRun` is true. `Run` must return something like `ctx.Ok("Studio dry run: would kick %s", name)` and do nothing.
  - The audit line says "(dry run)". The default Kick / Ban / Unban effects also refuse in Studio, as a second line of defence.

## 7. Reaching the game

| Need | Use | Why |
|---|---|---|
| A game service | `ctx.Services.<Name>` | Loaded lazily; specs swap in fakes |
| Teleport, fly, freeze | `ctx.Actions` (CONTRACT §6) | Never a bare CFrame write: it gets pulled back and flagged |
| Kick, ban, filter, remotes | `ctx.Effects.Kick`, `.Ban`, `.Unban`, `.FilterBroadcast`, `.FilterForUser`, `.FireAll` … | Specs replace every effect |
| Logging | `ctx.Log(fmt, ...)` (Info) | A warning fails the QA log capture |

- Filter any text other players will see, and refuse if the filter fails.
- Never add code to DamageService, RespawnService or SpawnService; call their public functions.
- Data commands floor and clamp values themselves (`DataService:Update` doesn't), and never fire RewardGranted.

## 8. Pushing it with the checksum guard

Edit mode only, in the shared Studio (AGENT_RULES.md): never start or stop play. If `get_studio_state` says Play, wait.

**Step 1: compute the local checksum.**

```sh
python3 -c "import sys,functools;print(functools.reduce(lambda h,b:(h*31+b)%4294967296,open(sys.argv[1],'rb').read(),0))" ping.lua
```

**Step 2: serve the folder.** Run `python3 -m http.server <port>` on a free port (the helpers used 8811–8817).

**Step 3: create the module.** Do it in one `execute_luau` call, so the existence check and the create happen together:

```lua
local HttpService = game:GetService("HttpService")
local ScriptEditorService = game:GetService("ScriptEditorService")
local function checksum(s: string): number
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end
local NAME, EXPECT = "ping", 0 -- 0 = the checksum from step 1
local folder = game.ServerScriptService.Server.Services.AdminService.Commands
if folder:FindFirstChild(NAME) then
	return "already exists: read it, compare checksums, merge"
end
local source = HttpService:GetAsync("http://localhost:<port>/ping.lua")
assert(checksum(source) == EXPECT, "the download doesn't match the local file")
local module = Instance.new("ModuleScript")
module.Name = NAME
module.Parent = folder
ScriptEditorService:UpdateSourceAsync(module, function() return source end)
return checksum(module.Source) == EXPECT
```

**Changing an existing command.** First read the live source. Its checksum must match the one in [CHANGES.md](CHANGES.md) (or your last read). If it doesn't, someone changed it: re-read and merge, never overwrite. Then push and read back the same way.

**Afterwards:**
- Keep the local copy in `reference/admin_panel/code/<area>/Commands/`.
- Add the command and its checksum to CHANGES.md §3, because InkSync / Rojo can overwrite Studio-only scripts.

## 9. Specs that validate it

Run them filtered, never the full suite:

```lua
local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
return F.new():Require(game.ServerStorage.DevTools.TestRunner).RunDetailed({ Filter = "Admin/Catalog" })
```

| Spec | Checks your command for |
|---|---|
| `Admin/Catalog` | It loads without yielding. `Name` equals the module name. The definition is valid (`Registry.validate`, `ArgWalk.validate`). Arg types are known. Names and aliases are unique. ≤ 8 slots. The catalog is plain data. The folder holds only command ModuleScripts, so put helpers inside the module. |
| `Admin/FailClosed` | With an empty admin list it is refused, like every command. |
| `Admin/ForgedRequests` | Forged names and bad shapes never reach it. |
| Your own `Admin/<Area>Commands.spec` | `Run` against a fake `ctx` with fake Services and Effects. Copy `PlayerCommands.spec` or `DataCommands.spec`. Never write the real profile store, kick, ban, end a real round or fire real remotes. |

**Finally:**
- Run the whole `Admin/` filter. It was 317 / 0 / 1 before your command.
- Start a new playtest to see the command in the panel.
