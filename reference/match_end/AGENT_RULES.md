# Rules for build helpers (match end)

Read [PLAN.md](PLAN.md) and [CONTRACT.md](CONTRACT.md) first. You own only the scripts CONTRACT.md §1 gives your
area; never edit anything else. If another script needs a change, write it in your report.

## Studio (WIP place)

- **Connection.** `studio_id` is `73ff1d8c-59ae-4e45-a971-e545967bd92a` (it changes when Studio restarts: call
  `list_roblox_studios` if a call says "not connected"). Load the Roblox Studio MCP tools with ToolSearch
  (`select:` + the names you need, all in one call).
- **Shared Studio.** The user and other sessions share this Studio and start playtests.
  - Never start or stop play. Never send keyboard or mouse input. Never take screen captures in Play mode.
  - If `get_studio_state` says Play, do local work and check again later (at most every few minutes; use
    `sleep` in a background Bash only if you have nothing else to do).
  - Edit-mode screen captures: only for your own preview, with the preview gui non-Archivable and removed right
    after.
- **Reading.**
  - A day-old snapshot of every script is in `reference/weapon_showroom/code/mirror/` (2026-10-08) for fast local
    grep. Always re-read the live script before editing it.
  - `script_read` gives real line numbers (also in Play mode); `script_grep` skips blank lines.
  - Instances named `X.spec` can't be opened by path: use `script_grep`, or `execute_luau` returning `.Source`.
- **Writing (Edit mode only).**
  1. Keep a local copy of every script you create or change in `reference/match_end/code/<your area>/`
     (`A`, `B`, `C`, `D`), plus the live source you started from in `code/<area>/before/`.
  2. Read the live source and record its checksum: (h*31+byte) mod 2^32 over the bytes.
  3. Push with `ScriptEditorService:UpdateSourceAsync`. For big sources serve the file with
     `python3 -m http.server <your port>` from your folder and `HttpService:GetAsync("http://127.0.0.1:<port>/…")`
     (use 127.0.0.1, not localhost).
  4. Read the source back and check the checksum.

  Never overwrite a script whose checksum changed since you read it; re-read and merge instead.
- **Ports.** A 8821, B 8822, C 8823, D 8824 (the lead uses 8825).
- **New scripts.**
  - Outside `ServerStorage.Tests`: `Instance.new` plus `UpdateSourceAsync`, with an existence check in the same
    `execute_luau` call.
  - In `ServerStorage.Tests.MatchEnd`: create the script with `multi_edit` under a plain name, then rename it to
    `X.spec` (execute_luau can't parent into Tests). Create the `MatchEnd` folder the same way if it's missing.
- **Edit-mode requires.** Go through `loadstring(game.ServerStorage.DevTools.FreshRequire.Source)().new():Require(module)`.
- **ChangeHistory.** One recording at a time is shared by every session: pcall the body and always finish the
  recording. If `TryBeginRecording` returns nil, go on without it.
- **Templates.** Template edits go into `StarterGui.UI.Drafts.<Screen>` (the lead moves the screens live later).
  Every GuiObject you add: AnchorPoint 0.5, 0.5, scale units, a `Note` attribute saying what it is. Never name a
  child "Name".

## Tests

- **Run only your filtered specs** (Edit mode):

  ```lua
  local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
  return F.new():Require(game.ServerStorage.DevTools.TestRunner).RunDetailed({ Filter = "MatchEnd/…" })
  ```

  Print the first line of `result.Report`, then `result.Failures`. A long run can time the MCP call out: run it
  in `task.spawn` and write the summary to an attribute on `ServerStorage.DevTools`, then read it.
- **Never run the full suite.** The lead does that.
- **Spec style.** A spec returns `function(t)`, using `t.describe` / `t.it` / `t.expect`. Look at an existing
  spec in the same area first (e.g. `Tests.UI` for screens, `Tests.Match` for MatchMachine).
- **Timing checks.** Tween-timing checks must skip when Studio isn't drawing (probe: tween a NumberValue for
  0.05 s and check it moved). Prefer pure time functions you can sample.

## Code rules

- Strict Luau (`--!strict`), a header comment saying the owner ("match end build, helper X, 2026-10-09") and the
  CONTRACT section.
- Nothing yields in require; modules requireable in Edit mode with no side effects.
- No match-end code (not even comments) in DamageService, RespawnService or SpawnService.
- Logs: Info only in normal use (warnings fail the QA log capture); `warn("[MatchEnd] …")` only for real bugs.
- Respect the user's chosen motion: UI curves come from the existing kits (`Client.UI.UiFx`, `Client.UI.InkSplat`,
  `MatchHud.Models.ResultsTimeline` popCurve) where they fit.

## Report back

In under 400 words:
- the scripts and instances you created or changed, with final checksums;
- the local copy paths;
- the specs you ran and their results;
- what's left, and any change you need from another owner (exact API).
