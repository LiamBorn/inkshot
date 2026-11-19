# INKWAVE admin panel: plan

## Build status (2026-10-08)

- **Built.** The 33 commands of §6, the server framework, the shared arg types, the panel and the engine additions are in the WIP place. The build followed [CONTRACT.md](CONTRACT.md), whose §4.7, §5, §7 and §8 record what was built where it differs from this plan.
- **In progress** (other helpers, started 2026-10-08):
  - a 34th command, `nametags` (on / off / toggle, for me / everyone). "me" shows the calling admin name tags above everyone, through walls; "everyone" turns on normal name tags for all players, hidden by walls. The game had none before.
  - `freeze` moves to its own server-owned "admin frozen" character state instead of reusing SpecialLocked.
- **Tested in Edit mode.** `Admin/` ran 317 passed, 0 failed, 1 skipped (the Play-only AdminLive), and the engine spec folders the helpers re-ran show no regressions.
- **Live check pending.** Still to do:
  - AdminLive and the bar in a running game;
  - the in-match position under the HUD;
  - `ban` / `unban` on a published server.
- **Where things are.** Every changed script, its checksums and the open risks are in [CHANGES.md](CHANGES.md); how to add a command is in [HOW_TO_ADD_A_COMMAND.md](HOW_TO_ADD_A_COMMAND.md). The status line below dates from before the build.

Status: plan only; nothing is built yet. Written 2026-10-08 for the WIP place (116196356143708).

Sources:
- the reference screenshot (`reference.png` in this folder);
- a read-only survey of the WIP scripts. Line numbers are `script_read` lines from that day. `script_grep` numbers skip blank lines and run lower.

---

## 1. In short

- **Open.** Press `\`. A small chat-style input bubble appears at the top centre, and the command list drops down under it, looking like the reference:
  - a narrow dark see-through column with centred white names;
  - the best match on a white row in bold black.
- **Pick.**
  - Type to filter.
  - `↑` / `↓` or the mouse move the white row.
  - `Tab`, `Space` or a click takes it.
- **Prompts.** The command then asks for what it needs, one prompt at a time, each with its own list (players, amounts, weapons, maps…). `Enter` runs it once everything required is filled.
  - Example: `give` → *player* → *what* (coins / xp / a weapon / a skin) → *amount* (only for coins and xp).
- **Result.** The server's answer appears under the bubble like a chat line (green dot = done, red = refused), then fades.
- **Safe.**
  - Everything runs on the server, through the developer-command remote the game already has, and is checked against a list of admin UserIds.
  - Players who aren't admins never see the bar.
  - A non-admin who fakes a request is flagged by the anti-exploit system, as today.
- **Easy to extend.** A new command is one ModuleScript in `AdminService/Commands`. The panel gets its name, prompts and suggestion lists from the server automatically.

---

## 2. Look (measured from the reference)

```
              ( give LiamBorn ‹what› )        <- input bubble: black, 40 % see-through, grey text
            ┌──────────────────────────┐
            │██████████ coins █████████│      <- selected row: white bar, bold black text
            │            xp            │
            │        InkSniper         │      <- other rows: centred white text
            │          InkRPG          │         on black, 40 % see-through
            └──────────────────────────┘
```

The reference is a 464×603 crop of a video frame at about the scale of 1080p. The sizes below are in 1920×1080 design pixels and scale with `UiScale.Attach`, like the other screens.

| Part | Spec | Measured in the reference |
|---|---|---|
| Input bubble | Pill, height 30, 10 px side padding, min width 30 (a circle when short). Black, BackgroundTransparency 0.4. Width follows the text. | ~30×27 dark see-through circle around "fly" |
| Bubble text | Builder Sans Medium 26, white. Typed text TextTransparency 0.15; the command so far 0.45; the next-prompt hint 0.65. | grey "fly" |
| Gap | 10 between the bubble and the list | ~11 |
| List | Rounded rectangle, corner 12. Black, BackgroundTransparency 0.4. Width = widest visible name + 48 (min 132, max 420). | 131 wide, ~12 px corners, black at ~60 % opacity |
| Rows | 36 tall, centred white text, Builder Sans Medium 26, no stroke | rows 35.6 px apart, cap height ~15 px |
| Selected row | Full-width white bar; text #111111 Builder Sans Bold 26. Takes the list's rounded corners when it is the top or bottom row. | 128×34 white bar, bold black, rounded top corners |
| Length | Up to 10 rows, then the list scrolls (no visible scrollbar) | 13+ rows, no scrollbar |
| Result line | Same black pill. Builder Sans Medium 21 (17 scaled like the rows), 8 px status dot (#3EE07A ok, #FF5A5A refused). | not in the reference |
| Position | Centred horizontally. In a match, the column starts 12 px under the match HUD's score bar and kill bar: about 290 px below the safe area at 1080p. Everywhere else (lobby, menus) the bubble top is 196 px below the safe area. | top-centre, under that game's top HUD |

**Text size (as built).** This plan first said 20 (17 for results); the build uses 26 (21 for results). The reference's letters are 1.4× the size Builder Sans draws at 20 ("Kick" measures 38×15 px against 27×11 in an Edit-mode capture next to `reference.png`).

How it's built:
- A code-built ScreenGui `AdminPanel` with these settings:
  - DisplayOrder 90: above the transition layers (70/71) so it stays visible through fades, and below DebugOverlay (1000).
  - `ResetOnSpawn = false`, `ScreenInsets = CoreUISafeInsets`.
  - DesignWidth/DesignHeight 1920×1080 with `UiScale.Attach`.
- The list is a CanvasGroup with a ScrollingFrame inside. The CanvasGroup clips the white row to the rounded corners exactly as in the reference, and its GroupTransparency drives the fades.
- Builder Sans is already the game's body font (`UIController.Theme`), so the look matches the reference with no new assets.
- In the reference, a dark purple diamond sits behind the top rows. It is part of that game's world, not the panel, so it is not copied.

---

## 3. How it feels

**Opening and closing**
- `\` opens the bar when no other text box (such as Roblox chat on `/`) has focus.
- `\` again, `Esc`, or a click outside closes it. Unsent text is kept until the next run.
- Key binding:
  - Bound with `UserInputService.InputBegan` in the new AdminController, and only after the server has confirmed the player is an admin.
  - It is **not** an InputConfig action, because keyboard-only actions break the Glyphs and CrossPlatform/Coverage specs.
  - Nothing in the game uses `\` today.
- While the bar is open, `InputController:SetCursorFree("AdminPanel", true)` frees the cursor. Game controls already ignore keys while a text box has focus.
- Phones and tablets: a small round admin button (top-right, admins only) opens the bar, and rows are tappable. Gamepad support is left out of v1.

**Keys while open**

| Key | Does |
|---|---|
| typing | Filters the current list: prefix matches first, then word starts, then anywhere. Aliases count. |
| `↑` `↓`, mouse hover, wheel | Move the white row, or scroll |
| `Tab`, `Space`, click | Take the highlighted row and go to the next prompt |
| `Enter` | Take it and run, if nothing required is left; otherwise the same as Tab |
| `Backspace` on an empty prompt | Go back one prompt, with its value ready to edit |
| `Ctrl+↑` / `Ctrl+↓` | Previous / next command from this session's history (last 20) |
| `Esc` or `\` | Close |

**Prompts**
- The bubble shows the command so far in grey and the next prompt's name, dimmer: `give LiamBorn ‹what›`.
- Each prompt has its own list, in the same column:
  - **player / players:** `me`, `all`, `others`, each team, `bots` (where allowed), then everyone by display name. For commands that need a body in the world, players in the round come first and lobby players are dimmed.
  - **amounts:** presets (100 / 1,000 / 10,000) plus whatever number is typed.
  - **weapons, skins, items, maps, modes, teams, durations:** from the game's own catalogs.
  - **free text** (kick reason, announcement): the typed text itself.
  - **confirm** (kick, ban, resetdata, endround): `yes` / `no`.
- Prompts can depend on earlier answers: `give … coins` asks for an amount, `give … InkSniper` doesn't.
- Optional prompts have defaults: `fly` + Enter flies yourself; `fly` + Tab asks who.
- Everything can also be typed on one line: `give liam coins 500` + Enter.

**Results**
- After a successful run the bar closes, like sending a chat message, and the answer appears where the bubble was.
  - It is a pill with a green dot that holds for 3.5 s.
  - Up to 4 pills stack, newest on top.
  - Multi-line answers (`stats`, `logs`, `admins`, `help`) show as a short list in the same style, up to 8 lines, for 8 s.
- If the server refuses (the player left, isn't in the round, not an admin…), the bar stays open:
  - the bubble shakes;
  - a red-dot line appears under the list;
  - the prompt that failed reopens.
- Only one command is in flight at a time (3 s timeout). That also keeps under the remote's rate limit (burst 10, 5 per second).

---

## 4. Tweens

All tweens go through `UiFx.Tween`, which applies them instantly when `UiFx.IsReducedMotion()` is on. Durations live in `AdminUiConfig.Tweens`. The panel does **not** go through `UiScreens` / `Transitions`, because those restore transparencies at the end of a fade and would fight these tweens.

| Moment | What moves | Time, easing |
|---|---|---|
| Open | Bubble UIScale 0.85→1 (Back Out) and fades in. List height 0→fit (Quint Out) and GroupTransparency 1→0. Rows fade in 15 ms apart (first 10 only). | 0.18 s bubble, 0.22 s list |
| Filter | List height follows the row count. New rows slide up 6 px and fade in. | 0.12 s Quad Out |
| Highlight moves | The white bar slides to the new row; text colours swap (white ↔ #111) | 0.10 s Quad Out |
| Auto-scroll | CanvasPosition follows the highlight | 0.12 s Quad Out |
| Bubble width | Follows the text | 0.08 s Quad Out |
| Next prompt | The taken row pops (UIScale 1→1.06→1). Old rows slide up 6 px and fade; new rows slide in from 6 px below. | 0.12 s |
| Run | Bubble flashes (background 0.4→0.1→0.4). List collapses, bar fades out. Result pill drops 6 px and fades in. | 0.15 s |
| Refused | Bubble shakes (x ±6, ±4, ±2 px) | 0.25 s |
| Close | Reverse of open | 0.14 s Quad In |
| Result leaves | Fades out after its hold time | 0.3 s |

---

## 5. How it's built

### 5.1 Big picture

```
 Client (admin)                                   Server
 ──────────────                                   ──────
 AdminController ── DebugCommand ───────────────▶ SecurityService
   panel model + view   {Command = "Admin.give",     schema, rate limit,
   "\" key, fly mode     Args = {"12345", "coins", 500}}   "is this an admin?"
        ▲                                                │
        │                                           AdminService
        │                                             ├ is the caller on the admin list?
        └──────────── Notify ◀────────────────────────├ parse + resolve the args
              Kind "AdminCatalog"      (on join)      ├ run Commands/give
                   "AdminResult"       (per command)  └ audit log
                   "AdminAnnouncement" (to everyone)
```

**Transport:** the existing `DebugCommand` remote (`Remotes:76`).
- Owner SecurityService, burst 10 / 5 per second.
- Schema: `Command` ≤ 64 bytes; `Args` ≤ 8 strings (≤ 64 bytes each), numbers or booleans.
- Handlers are registered with `SecurityService:RegisterDebugCommand(name, fn(player, args))`. Nothing is registered today.
- Each handler runs in its own thread under pcall, so it may yield.

**Replies:** the existing `Notify` remote (`{Kind, Text?, Data?}`, `Types.Net:290-294`), using three new Kinds.
- StoreService ("StoreResult") and MatchService ("LeftMatch") already answer requests this way.
- No spec checks Notify Kinds.
- The match HUD and the lobby ignore Kinds they don't know, so only AdminController reacts to these.

**Catalog:** when a player joins, AdminService checks their UserId against the admin list. If it's there, the server sends `Notify {Kind = "AdminCatalog"}` with every command: names, aliases, descriptions and prompts, never the code. The client only enables `\` after it arrives, so regular players never get the list.

### 5.2 Scripts to add or change

**New**

| Where | Script | Job |
|---|---|---|
| ServerScriptService.Server.Services | `AdminService` (Loader unit, booted automatically) | Admin check, catalog, dispatcher, audit log, Studio dry runs. Dependencies: SecurityService, DataService, InventoryService, CharacterService, MovementValidationService, DamageService, RespawnService, MatchService, RotationService, TeamService, BotService, WeaponService, SpecialService, SuperJumpService, PaintService, TurfGridService |
| …AdminService | `AdminConfig` | The admin UserId list and limits. Server-only, unlike SecurityConfig, which replicates to every client. |
| …AdminService | `Admins` | Pure check: is this UserId on the list? Nothing else counts, not even Studio |
| …AdminService | `Actions` | Helpers that commands share: Teleport, SetFly, Freeze/Unfreeze, Targets, Describe |
| …AdminService | `Commands/<name>` | One module per command (§5.3) |
| ReplicatedStorage.Shared.Admin | `ArgTypes/<Type>` | One module per argument type: suggestions on the client, parsing on the server (§5.4) |
| ReplicatedStorage.Shared.Admin | `CommandLine`, `Fuzzy` | Tokenizer and prompt walker, plus the match ranking. Shared by client and server. |
| ReplicatedStorage.Shared.Config | `AdminUiConfig` | Look and tween numbers (§2, §4) |
| StarterPlayerScripts.Client.Controllers | `AdminController` (Loader unit) | The `\` key, the Notify listener, sending commands, the announcement banner, the fly-mode toggle. Dependencies: InputController, MovementController. |
| …AdminController | `PanelModel` | Pure state machine: input, prompts, suggestions, highlight, history |
| …AdminController | `PanelView` | Builds and animates the ScreenGui |
| …AdminController | `DevBridge` (Studio only) | `Open`, `Type`, `Key`, `State`, `Run`, so playtests can drive the panel. VirtualInput can't send every key. |

**Changed**

| Script | Change |
|---|---|
| `SecurityService` + `SecurityService.DebugCommands` | Optional `IsAdmin(player)` authoriser: a new Effects key plus `SetDebugAuthorizer(fn?)`, so the admin list comes from AdminService and specs can switch it off. The option stays optional, and the order NotAuthorized → UnknownCommand is unchanged. |
| `MovementValidationService` | `SetExempt(id, on)` for fly. Alternative with no change: a `GrantGrace(id, 1)` loop every 0.5 s. |
| `Shared.Movement.CharacterDriver` + `MovementController` | Fly mode: keep the AntiGravity force on, skip MovementCore, steer along the camera |
| `MatchService` / `MatchMachine` | `EndMatch(reason, {Winner?, NoRewards?})`, `SkipPhase()`, `SetTimeRemaining(seconds)` |
| `RotationService` | `StartNextRound()`, `SetNextRound(mapId, modeId)`, `SkipVote()` |
| `SpecialService`, `WeaponService` | Public `ClearLock(id)` and `RefillAmmo(id)`, wrapping today's spec-only `_SetLockedUntil` and `_SetAmmo` |
| `Types.Keys` | Attributes `AdminFly` and `AdminFrozen`. Keys is a frozen contract, so these go through the integrator. |
| Tests | `ExploitSimulations` (switch the authoriser off), `DebugCommands.spec` (new option); new Admin specs (§8) |

### 5.3 Adding a command: one module

```lua
--!strict
-- Commands/bring: teleport players next to you.
return {
	Name = "bring",
	Aliases = { "tphere" },
	Group = "Movement",
	Description = "Teleport players next to you",
	Args = {
		{ Name = "players", Type = "Players", Needs = "Body" },
	},
	Run = function(ctx, targets)
		for _, target in targets do
			ctx.Actions.Teleport(target, ctx.Actions.BesideOf(ctx.Caller))
		end
		return ctx.Ok("Brought %s to you", ctx.Describe(targets))
	end,
}
```

**Command fields**
- `Name`: lowercase and unique. It is registered as `"Admin." .. Name`, so it must stay within the 64-byte limit.
- `Aliases`.
- `Group`: Movement / Players / Match / Data / Moderation / Tools.
- `Description`: one line, shown by `help`.
- No rank field: every admin can run every command.
- `Args`.
- `Run(ctx, ...)`: may yield; returns `ctx.Ok(...)` or `ctx.Fail(...)`.
- Optional `Confirm = true` adds a yes/no last prompt.
- Optional `StudioDryRun = true` makes Studio only report what would happen.
- Optional `Guards` add per-command checks (§7b).

**Arg fields**
- `Name`: the prompt label.
- `Type`.
- `Optional` and `Default`.
- `Needs = "Body"`: the target must be deployed in the round.
- `When = { Arg = "item", Is = { "coins", "xp" } }`: a conditional prompt. It is data, not a function, so it can travel to the client in the catalog.
- Type options such as `Min`, `Max`, `Presets`, `Choices`, `Bots = true`.

**`ctx`**
- `Caller`, `IsStudio`.
- `Ok(fmt, ...)`, `Fail(fmt, ...)`, `Lines({...})` for multi-line answers.
- `Describe(targets)`: "LiamBorn", "everyone", "3 players".
- `Actions` (Teleport, BesideOf, SetFly, Freeze, Unfreeze, CombatantOf).
- `Services`: a lazy table of the game's services.
- `Log`.

AdminService loads every module in `Commands` at Init, validates it (a spec also does), registers it, and builds the catalog from the same tables minus `Run`. **Nothing else needs touching**: the panel lists the command, walks its prompts and shows its result.

### 5.4 Argument types (shared, `ReplicatedStorage.Shared.Admin.ArgTypes`)

Each type is one module with four parts:
- `Prompt`: the default label.
- `Suggest(text, def, env) -> rows`, used on the client.
- `Encode(value) -> wire value`, used on the client.
- `Parse(raw, def, env) -> (ok, value | reason)`, used on the server.

`env` gives the client-side or server-side lookups. New types are rare; v1 ships these:

| Type | Suggests | Sent as | Server checks / resolves |
|---|---|---|---|
| `Player` | Players, deployed first | UserId | A Player in this server |
| `Players` | me, all, others, each team, bots, players | A short token: `me`, `all`, `others`, `bots`, `team:2`, or user/bot ids joined by commas (≤ 64 bytes) | A list of targets (Player and/or combatant) |
| `Number` | Presets plus the typed number | number | Min / Max / Integer |
| `Duration` | 10m, 1h, 1d, 7d, 30d, forever | Seconds (−1 = forever) | Range |
| `Text` | The typed text | String. Long text may span the remaining arg slots (split on UTF-8 boundaries, ≤ 64 bytes each). | TextService filtering |
| `Choice` | Fixed options from the command | String | Must be one of them |
| `Item`, `Weapon`, `Skin` | coins / xp (Item only), then ItemCatalog weapons, skins, cosmetics | Id | Must exist and be grantable (specials aren't) |
| `Map`, `Mode`, `Team` | MapInfo / ModeCatalog / ReplicatedStorage.Teams | Id | Must exist (and the map must support the mode) |
| `User` | The typed name or id | String | `Players:GetUserIdFromNameAsync` |
| `Confirm` | yes / no | Boolean | Must be true |

### 5.5 Who is an admin (decided 2026-10-08)

There is one role, Admin, and an admin can run every command. The only way to become one is a UserId in this list.

```lua
-- AdminService.AdminConfig (server only)
return {
	Admins = {
		2353469988,
		68666864,
	},
}
```

- **Nothing else makes an admin:** no group roles, and no Studio rule. A Studio playtester who isn't on the list gets no command bar, even though `SecurityConfig.DebugCommands.AllowInStudio` still lets the remote through in Studio. AdminService refuses anyone off the list.
- **Closed by default:** an empty list refuses every command, on live servers and in Studio.
- **The check** is a synchronous table lookup, so it works with the plain-table fake players the specs use.
- **Target rule:** `kick` and `ban` can never target another admin.
- **Changing the list:** the list lives in a server-only script, so a change takes effect on servers started after the update. Running servers keep their copy.
- **`SecurityConfig.DebugCommands.AdminUserIds` stays empty.** SecurityConfig sits in ReplicatedStorage, so any list there is visible to every client.

---

## 6. Starter commands (v1)

All 33 commands are open to every admin.

### Movement (the target must be deployed in the round)

| Command | Prompts | What it does | Built on |
|---|---|---|---|
| `fly` | [players = me] | Toggles flight: WASD along the camera, Space up, Ctrl down, Shift faster. Run it again to land. | New fly mode in CharacterDriver/MovementController, switched by the `AdminFly` Player attribute. Server: `MovementValidationService:SetExempt`; cleared on death, respawn or leaving the round. |
| `bring` | players | Teleports them next to you | `Actions.Teleport` (below) |
| `to` (`goto`) | player | Teleports you next to them | `Actions.Teleport` |
| `tp` | players, player | Teleports the first to the second | `Actions.Teleport` |
| `freeze` / `unfreeze` | players | Locks / unlocks their movement and firing | `CheckNow` → `SetState(SpecialLocked)` + `SpecialService.Motion.Begin`. Unfreeze: `Motion.End` → `SetState(KidAir)` + `GrantGrace(id, 0.3)`. |

`Actions.Teleport(target, cframe)` follows the pattern of the tested `Place` command (Tests/Squid/Playtest Command.spec):
1. Cancel any Super Jump or special (`SuperJumpService:Cancel`, `SpecialService:Cancel`).
2. `MovementValidationService:GrantGrace(id, 1.5)`.
3. `player:RequestStreamAroundAsync(position)`.
4. Zero the velocity, then `model:PivotTo(feet + CharacterRig.GetFeetOffset())`, 2.5 studs behind the destination and facing the same way.

A bare `CFrame` write gets pulled back and is recorded as Movement.Teleport evidence.

### Players

| Command | Prompts | What it does | Built on |
|---|---|---|---|
| `kill` (`splat`) | players | Splats them. It counts as a death and nobody gets the kill. In Gun Game the victim is demoted; in Duel it can end the round. | `DamageService:ResetHealth(id)` (so there are no assists), then `DamageService:Kill(id, "System")` |
| `respawn` | [players = me] | Respawns them at their spawn. Lobby players are deployed into the round. | `RespawnService:SpawnNow(id)` / `RotationService:Deploy(player)` |
| `heal` | [players = me] | Full health and ink | `DamageService:ResetHealth`, `CharacterService:AddInk(id, PlayerConfig.Ink.Max)` |
| `god` | [players = me] | Toggles "can't be splatted by players". The sea and kill volumes still kill. Lasts through respawns. | `CharacterService:AddModifier(id, "Invulnerable", math.huge)`, re-applied on `RespawnService.Respawned` |
| `refill` | [players = me] | Full ink and magazines | `AddInk` + new `WeaponService:RefillAmmo` |
| `charge` | [players = me] | Fills the special gauge and lifts the 5 s special lock | `SpecialService:SetCharge(id, 1)` + new `ClearLock` |
| `weapon` | players, weapon | Swaps their gun until their next spawn; saved loadouts are untouched | `WeaponService:IsImplemented`, then `Equip(id, {WeaponId, SubWeaponId = "", SpecialId = ""})` |
| `team` | players, team | Moves them to a team and respawns them | `TeamService:SetTeam` + `RespawnService:SpawnNow` |

### Match and server

| Command | Prompts | What it does | Built on |
|---|---|---|---|
| `startround` | — | Starts a new round now. The current one ends with no rewards. | New `RotationService:StartNextRound()` while the rotation runs; otherwise `MatchService:StartMatch` |
| `endround` | [winner], confirm | Ends the round now and shows results. **Rewards are skipped**, so ending early can't farm XP or coins (EndMatch during Loading or Intro pays everyone a full share today). | `EndMatch` with the new `{Winner, NoRewards}` options |
| `skip` | — | Skips the current phase: intro, results or map vote | New `MatchService:SkipPhase()` + `RotationService:SkipVote()` |
| `time` | seconds | Sets the round timer | New `MatchService:SetTimeRemaining` (moves `RegulationEndsAt`, then `_replicateState`) |
| `map` / `mode` | map / mode | Picks the next round's map or mode | New `RotationService:SetNextRound(mapId, modeId)`, checked with `MapService:SupportsMode` |
| `bots` | per team | How many players per team bots fill up to | Rotation on: merged `SetTestOverrides{MinTeamSize}`. Rotation off: `BotService:FillTeams`. |
| `clearink` | — | Wipes all ink and resets the turf count | `TurfGridService:ResetPaint()` + `PaintService:ResetMatchStats()` |
| `announce` | text | Banner for everyone, in the lobby and in matches | TextService filter → `Net.Server.FireAll("Notify", {Kind = "AdminAnnouncement"})` → AdminController banner, same style as the panel. The lobby ignores normal Toasts, so the panel draws its own banner. |

Round commands are refused while a phase transition is running (`StartMatch` and `AbortMatch` raise then) and while tests have the rotation suspended.

### Data (player profiles)

| Command | Prompts | What it does | Built on |
|---|---|---|---|
| `give` | players, item, [amount] | Gives coins, XP, a weapon, a skin or a cosmetic | Coins: `DataService:Update` (`Currency`, floored and clamped to `CurrencyMax`). XP: `Rewards.applyXp` + `InventoryService:SyncUnlocks` on level-up. Items: `InventoryService:GrantItem(player, id, "admin:<userId>", skinId)`. |
| `setlevel` | players, level | Sets the level (1–100) | `DataService:Update` (Level, Xp = 0, TotalXp ≥ `Rewards.totalXpToReach`) + `SyncUnlocks` |
| `stats` (`viewdata`) | player | Coins, level, XP, K/D, matches, item count | `DataService:GetProfileData` / `GetView` |
| `resetdata` | player, confirm | Resets progress but keeps Robux purchases (Receipts, GiftTokens, premium copies) | `DataService:Update` from `ProfileSchema.new` + `SyncUnlocks` + `SaveAsync` |

- `DataService:Update` validates strictly and doesn't clamp, so commands floor and clamp values themselves.
- Every successful update fires PlayerDataSync, so the lobby coin counter, profile and shop update live.
- Admin grants must **not** fire RewardGranted, because the match history would show them as a match reward.
- In Studio, these commands write the Studio profile store (`InkwaveProfiles_Studio`), and the result line says so.

### Moderation and tools

| Command | Prompts | What it does | Built on |
|---|---|---|---|
| `kick` | player, [reason], confirm | Disconnects them with the reason; never another admin | `player:Kick(filtered reason)`. Studio: dry run. |
| `ban` | player, duration, [reason], confirm | Bans them in every server; 1h / 1d / 7d / 30d / forever; never another admin | `Players:BanAsync{UserIds, Duration, DisplayReason, PrivateReason, ApplyToUniverse = true}`. Studio: dry run. Test it on a published server. |
| `unban` | user | Lifts a ban | `Players:UnbanAsync{UserIds, ApplyToUniverse = true}` |
| `logs` | [count] | Last admin actions on this server | AdminService audit buffer (last 200) |
| `admins` | — | Who is an admin here | The admin list |
| `help` (`cmds`) | [command] | What a command does and its prompts | Catalog |

There is no ban DataStore: Tests/Data/SingleStore allows only the existing stores. Roblox's ban API needs none.

### Later (v2) ideas

| Idea | What it needs |
|---|---|
| `take` | Remove coins or items; needs a new `InventoryService:RevokeItem` |
| `fillink <team>` | Paint the whole map; needs a new `TurfGridService:FillOwners` |
| `infink` | New modifier checked in `TryConsumeInk` |
| `noclip`, `speed`, `spectate` | — |
| `rotation on/off` | — |
| `shutdown` | Restart message before kicking everyone |
| Offline `stats` / `give` / `ban` | An `AdminInbox_<id>` key, following the GiftInbox pattern |

---

## 7. Rules the code must follow (security and tests)

**Transport**
- Commands go only through `SecurityService:RegisterDebugCommand`, called from `AdminService:Init`.
- Names are `"Admin.<name>"`, matched exactly, with no fallback.
- Never register `GiveCurrency` or `QaNoSuchCommand`; the RemoteFuzz and ExploitSimulations specs probe those.
- Every command checks its Args strictly; `{}` and `{1, 2, 3}` must be refused.

**Authorisation**
- Only the UserId list in AdminConfig makes an admin. Studio grants nothing: AdminService refuses anyone off the list there too.
- The check is synchronous and denies by default.
- It works with plain-table fake players.
- It goes through an injectable authoriser that ExploitSimulations switches off.
- Non-admin use on live servers is still reported as High `Security.DebugCommand`.

**The server re-checks everything**
- the admin list on every call;
- targets by UserId;
- arguments through the shared ArgTypes, plus limits;
- `kick` and `ban` never target another admin.

**Code boundaries**
- No admin code inside DamageService, RespawnService or SpawnService or their child modules, not even in comments (NoClientDamage scans their source). Call their public APIs from AdminService.
- Teleports and fly go through `GrantGrace` / `SetExempt`, never a bare CFrame write. Otherwise the admin collects Movement.Teleport/Flight evidence and the NoFalsePositive playtest spec fails.
- Text other players see (announcements, kick and ban reasons) goes through TextService filtering.

**Studio safety**
- `kick`, `ban` and `unban` only report what they would do.
- Round commands refuse while tests have the rotation suspended.
- Data commands say they wrote the Studio store.

**Logging**
- Normal use logs at Info only, because the QA log capture fails on warnings.
- A command that throws is a bug: the dispatcher catches it, answers "Something went wrong", and warns as `[Admin]`.
- Every admin action gets an Info line plus an audit entry (who, what, args, result).

**Modules**
- They can be required in Edit mode with no side effects.
- Nothing yields in require, Init or Start.
- `Name` equals the module name.

**Shared-Studio process**
- The code lives only in Studio. Keep copies and a CHANGES.md in `reference/admin_panel/` (InkSync/Rojo can overwrite Studio-only edits).
- Tell other sessions which scripts you'll edit, and check each script's checksum before every push.

---

## 7b. Exploit protection taken from Cmdr

[Cmdr](https://github.com/evaera/Cmdr) can't be driven by exploiters for two reasons:
- the server re-checks every request;
- it refuses commands by default.

The admin panel copies all ten of its protections and closes three gaps that Cmdr leaves open.

Sources: commit `abd8564` (2026-09-30), read from a local clone:
- `Cmdr/init.luau`, `Shared/Dispatcher.luau`, `Shared/Command.luau`, `BuiltInGuards`;
- the docs on security, permissions, hooks and guards (`docs/53-security.md`, `06-permissions.md`, `05-hooks.md`, `51-guards.md`).

| Protection | How Cmdr does it | Our version |
|---|---|---|
| The server re-checks every argument | The client sends raw text, capped at 10,000 characters. The server re-parses it with the registered types before any hook or command code runs (`Dispatcher:EvaluateAndRun`). | The client sends `{Command, Args}`: at most 8 args of 64 bytes each. AdminService re-parses every arg with the shared ArgTypes before anything runs. The client's parse only drives the list. |
| Closed by default | On live servers, every command with server code is refused ("Command blocked for security as no BeforeRun hook is configured") until a permission hook exists | Every command is refused, on live servers and in Studio, while the admin UserId list is empty. Nothing else (no group, no Studio rule) makes someone an admin. |
| Permission hooks on the server | `BeforeRun` hooks run in priority order, and the first returned string stops the command. Hooks must not yield: permissions are preloaded, and missing data means deny. | `AdminService:RegisterHook("BeforeRun", fn, priority)` runs the admin-list check, then the target rule (`kick` / `ban` never hit another admin). Synchronous, cached data only. |
| Per-command guards, re-run on the server | `Guards = { MaxArrayLength(1, 50), NonEmptyString(3), MaxStringLength(3, 400) }` on `ban`, plus `NotEquals` and `HasCharacter` | An optional `Guards` field on each command module, with built-ins `MaxTargets`, `MaxTextLength`, `NonEmptyText`, `NotSelf`, `HasBody` |
| Command code never reaches clients | `*Server` modules stay on the server. The server library asserts `IsServer` and warns if it sits outside ServerScriptService / ServerStorage. | Command modules live under ServerScriptService, and AdminService asserts `IsServer`. The catalog goes only to admins; Cmdr replicates its definitions to everyone. |
| The caller comes from the remote | `OnServerInvoke(player, text)`; a client may only evaluate commands as `LocalPlayer` | `ctx.Caller` is the remote's `player`. No argument can name the caller or "run as" someone else. |
| Data gathered on the client is untrusted | `Data` collected on the client is re-verified in a server hook | v1 sends no client data. Anything added later (for example an aim point) is re-checked on the server: range and line of sight. |
| Errors don't leak | `xpcall` writes a traceback to the server log; the client sees "An error occurred while running this command" | The dispatcher catches errors. The client sees "Something went wrong" and the details are warned as `[Admin]`. |
| Output is one-way | `CmdrEvent` has no server listener, so clients can't inject output | `Notify` is server-to-client only; Net reports any client that fires it (`Net.Direction`) |
| Shared text is filtered | `announce` runs `FilterStringAsync` + `GetNonChatStringForBroadcastAsync` and refuses if filtering fails | The same for `announce`. Kick and ban reasons are filtered too, and a filter failure refuses the command. |

**Other rules carried over from Cmdr**
- **Hiding commands is cosmetic.** Cmdr's `BeforeCommandRegister` only tidies the menu. Our catalog filter does the same job, so the server re-checks the admin list on every call.
- **Streaming.** Under `StreamingEnabled` (on in this game) a client can't see every character. Client-side checks such as `HasBody` therefore let the command through, and the server decides.
- **Logging.** Every action is logged after it runs, like Cmdr's `AfterRun` hook: an Info line plus an audit entry with the caller, the command, its args and the result.
- **Bans** follow Cmdr's `ban`: `pcall(Players.BanAsync)`, at most 50 targets, a display reason of at most 400 characters and a private reason of at most 1,000.
- **Frozen definitions.** Command definitions and AdminConfig are frozen with `Immutable.deepFreeze`, as `Remotes` is. This matches Cmdr's read-only API object.
- **Changing the list.** The list lives in a server-only script, so adding or removing a UserId takes effect on servers started after the update. Running servers keep their copy.

**Three gaps Cmdr leaves open, closed here**
- **Spam.** Cmdr treats rate limits and denial of service as out of scope. DebugCommand already limits each player to a burst of 10 and 5 per second, and the panel keeps one command in flight.
- **No exploit evidence.** Cmdr just refuses the command. Here, a non-admin sending DebugCommand is reported as a High `Security.DebugCommand` violation, which moves them toward Throttle, Ignore and Kick on live servers.
- **A text parser to attack.** Cmdr parses free text on the server (`&&` chains, `$variables`, escape sequences). Ours takes fixed, typed arguments only, so there's no command language to inject into.

**Tests that prove it** (added to §8)
- `FailClosed.spec`: with an empty admin list, every command is refused, on a live-server setup and in Studio.
- `Hooks.spec`: hooks run in priority order, the first refusal stops the command, and no hook may yield.
- `Guards.spec`: each built-in guard refuses its bad case on the server, even when the client skipped the check.
- `ForgedRequests.spec`: forged payloads from a player who isn't on the list, a Studio playtester included, change nothing and are refused or reported.

---

## 8. Tests and checks

**New specs (`ServerStorage.Tests.Admin`)**

| Spec | Covers |
|---|---|
| `ArgTypes.spec` | Each type's Suggest and Parse: player keywords, number clamps, durations, confirm |
| `CommandLine.spec` | Tokens, walking the prompts, conditional prompts, defaults, one-line typing |
| `Catalog.spec` | Every Commands module is valid: unique names and aliases, known types, ≤ 8 args, `"Admin."..Name` ≤ 64 bytes, `Run` present, no functions in the catalog |
| `Admins.spec` | Only listed UserIds are admins; Studio and group membership grant nothing; default deny; fake players |
| `AdminService.spec` | Dispatch with fake effects: non-admin refusal, `kick` / `ban` never hitting an admin, bad args, Studio dry runs, replies captured from `Net.Server.Fire` |
| `PanelModel.spec` | Filter order, highlight wrap, take/back, give's conditional amount, history |
| `PanelView.spec` | Edit-mode build: row height and width rules, selected-row colours. Skips tween timing when Studio isn't drawing. |
| `Integration/AdminLive.spec` (Play) | bring / to / tp / fly / freeze on the Studio player and a bot in a DEV round. Checks: no Movement.Teleport/Flight reports, and `kill` gives no killer credit. |

**Updated specs**
- `Security/Integration/ExploitSimulations` (~L804-812): also set the authoriser to "not admin".
- `Security/DebugCommands`: cover the new optional option.
- Match / Rotation specs: the new APIs (SkipPhase, SetTimeRemaining, SetNextRound, EndMatch options).

**At every milestone**
- Run the filtered specs.
- Run the full suite in `task.spawn`, with the summary written to an attribute.
- Edit-mode visual check against `reference.png` at 1080p and phone size.
- A playtest driven through the DevBridges.

---

## 9. Build order

| Step | Delivers | Done when |
|---|---|---|
| **M1 Server core** | AdminConfig (the admin UserId list), the admin check, the authoriser hook (+ spec updates), AdminService (registry, dispatcher, catalog and results via Notify, audit), ArgTypes, CommandLine. First commands: `help`, `heal`, `to`. | Specs green. In a Studio playtest a listed admin gets the catalog and an unlisted player doesn't; `to` works through a DevBridge call. |
| **M2 Panel** | AdminController, PanelModel, PanelView, the `\` key, prompts, results feed, tweens, DevBridge, announcement banner | Edit-mode capture matches the reference look. Typing, picking and prompts work in a playtest. |
| **M3 Movement and players** | Fly (driver + server exemption), `bring` / `tp`, `freeze`, `kill` / `respawn` / `god` / `refill` / `charge` / `weapon` / `team` | AdminLive.spec green; no movement evidence on the admin |
| **M4 Match and data** | The new Match/Rotation APIs, `startround` / `endround` / `skip` / `time` / `map` / `mode` / `bots` / `clearink` / `announce`, then `give` / `setlevel` / `stats` / `resetdata` | Round commands behave with the rotation on and off. The coin counter updates live. |
| **M5 Moderation** | `kick` / `ban` / `unban` / `logs` / `admins`, Studio dry runs | Ban and unban verified on a published private server |
| **M6 Polish** | Mobile admin button, history, any v2 commands you want | — |

---

## 10. Decisions (answered 2026-10-08)

1. **One role.** Admin, with every command. There are no Moderator or Owner ranks and no group roles.
2. **Only the UserId list makes an admin.** A player gets the command bar once their UserId is in `AdminConfig`. Studio grants nothing, so a playtester who isn't on the list gets no bar.
3. **Position.** Under the match HUD's score bar, so the scores stay visible.
4. **Rewards (Claude's call).** `endround` pays no rewards, so ending a round early can't farm XP or coins.
   - The trade-off: rewards, kill coins included, are paid at match end, so nobody earns anything from a round an admin cuts short.
