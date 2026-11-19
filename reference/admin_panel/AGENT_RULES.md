# Rules for build agents (admin panel)

Read [PLAN.md](PLAN.md) and [CONTRACT.md](CONTRACT.md) first. You own only the scripts that CONTRACT.md §1 gives your area; never edit anything else. If another script needs a change, write it up in your report instead.

## Studio (WIP place)

- **Connection.** `studio_id` is `9a725158-b942-4b7a-8952-46ac39d810d5`. Load the Roblox Studio MCP tools with ToolSearch (`select:` + the names you need).
- **Shared Studio.** Other sessions share this Studio and start playtests.
  - Never start or stop play.
  - Never send keyboard or mouse input.
  - Never take screen captures in Play mode.
  - If `get_studio_state` says Play, do local work and check again later.
- **Reading.**
  - `script_read` gives real line numbers; `script_grep` skips blank lines.
  - Instances named `X.spec` can't be opened by path. Use `script_grep`, or `execute_luau` returning `.Source`.
  - A day-old snapshot of every script is in `reference/aim_zoom/code/mirror/` for fast local grep. Always re-read the live script before editing.
- **Writing (Edit mode only).**
  1. Keep a local copy of every script you create or change in `reference/admin_panel/code/<your area>/`.
  2. Read the live source and record its checksum: (h*31+byte) mod 2^32.
  3. Push with `ScriptEditorService:UpdateSourceAsync`. For big sources, serve the file with `python3 -m http.server <your port>` and `HttpService:GetAsync` it.
  4. Read the source back and check the checksum.

  Never overwrite a script whose checksum changed since you read it; re-read and merge instead.
- **Ports.** shared 8811, server 8812, client 8813, movement 8814, wave 2 8815 to 8817.
- **New scripts.**
  - Outside `ServerStorage.Tests`: `Instance.new` plus `UpdateSourceAsync`, with an existence check in the same `execute_luau` call.
  - In `ServerStorage.Tests`: create the script with `multi_edit` under a plain name, then rename it to `X.spec`.
- **Edit-mode requires.** Go through `loadstring(game.ServerStorage.DevTools.FreshRequire.Source)().new():Require(module)`.

## Tests

- **Run only your filtered specs.**

  ```lua
  local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
  return F.new():Require(game.ServerStorage.DevTools.TestRunner).RunDetailed({ Filter = "Admin/…" })
  ```

  Print the first line of `result.Report`, then `result.Failures`.
- **Never run the full suite.** The integrator does that.
- **Spec style.** A spec returns `function(t)`, using `t.describe` / `t.it` / `t.expect`. Swap effects with `SetEffects`, and restore them in `afterEach`.
- **Timing checks.** Tween-timing checks must skip themselves when Studio isn't drawing. Probe first: tween a NumberValue for 0.05 s and check it moved.

## Code rules (from the game's specs)

- **Code.** Strict Luau, and a header comment saying the owner, "admin panel 2026-10-08", and the CONTRACT section.
- **Loader units.** `Name` equals the module name. Nothing yields in require, Init or Start. Modules must be requireable in Edit mode with no side effects.
- **Three protected services.** No admin code, not even comments, in DamageService, RespawnService or SpawnService or their children. Call their public functions instead.
- **Logs.** Info only in normal use, because warnings fail the QA log capture. Use `warn("[Admin] …")` only for real bugs.
- **Command names.** Never register `GiveCurrency` or `QaNoSuchCommand`, and look commands up by exact name only.

## Report back

Report in under 400 words:
- the scripts you created or changed, with their final checksums;
- the local copy paths;
- the specs you ran and their results;
- what's left, and any change you need from another owner.
