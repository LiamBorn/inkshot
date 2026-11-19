# Rules for title build agents (2026-10-12)

Read `reference/titles/build/CONTRACT.md` first, then `reference/titles/PLAN.md` (§3–§5, §3b) and the memory note on
the WIP place if your prompt quotes it. You own only the scripts CONTRACT.md §1 gives your area.

## Studio (WIP place, shared)
- `studio_id` = `30197fc2-5f6a-40d3-b272-5ce0ac2ab8d6`. Load the Roblox Studio MCP tools with ToolSearch
  (`select:mcp__Roblox_Studio__execute_luau,mcp__Roblox_Studio__script_read,mcp__Roblox_Studio__script_grep,mcp__Roblox_Studio__multi_edit,mcp__Roblox_Studio__get_studio_state,mcp__Roblox_Studio__inspect_instance,mcp__Roblox_Studio__search_game_tree,mcp__Roblox_Studio__screen_capture,mcp__Roblox_Studio__get_console_output`).
- Other agents edit this Studio at the same time. **Never start or stop play, never send keyboard/mouse input.**
  If `get_studio_state` says Play, do local work and check again later.
- Reading: `script_read` (real line numbers), `script_grep` (skips blank lines). Instances named `X.spec` can't be
  opened by path: use `execute_luau` returning `.Source`. A day-old snapshot of every script:
  `reference/quest_toast_live/code/mirror/` (fast local grep). Always re-read the live script before editing.
- Writing (Edit mode only):
  - Existing scripts you own an edit in: `multi_edit` with exact strings (small hunks).
  - New scripts: create with `execute_luau` (Instance.new + `ScriptEditorService:UpdateSourceAsync`, existence check
    in the same call) or `multi_edit` with className. Big sources: serve your local file with
    `python3 -m http.server <your port>` from your build folder and `HttpService:GetAsync` it in Studio.
  - Checksum (h*31+byte) mod 2^32: record it before and after; never overwrite a script whose checksum changed since
    you read it.
  - Keep a local copy of every script you create or change in `reference/titles/build/<area>/` and a CHANGES.md.
- New specs in `ServerStorage.Tests`: create under a plain name with `multi_edit`, then rename to `X.spec`
  (execute_luau can't parent into Tests). Put title specs in `ServerStorage.Tests.Titles` (create the folder if missing).
- Edit-mode requires go through FreshRequire:
  `local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)(); local m = F.new():Require(module)`.
- Edit-mode previews (screen_capture): build into a non-Archivable Folder in StarterGui named after you
  (e.g. `TitlesPreview_B1`), capture, then delete it. Tween/RenderStepped don't advance while Studio isn't drawing:
  drive previews from a fixed clock you step yourself.

## Tests
- Run only your filtered specs:
  `local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)(); return F.new():Require(game.ServerStorage.DevTools.TestRunner).RunDetailed({ Filter = "Titles/…" })`
  Print the first line of `result.Report` and `result.Failures`. **Never run the full suite** (the coordinator does).
- Spec style: a spec returns `function(t)` with `t.describe` / `t.it` / `t.expect` (copy the style of a nearby spec).

## Code rules
- Strict Luau (`--!strict`), header comment with the owner ("titles build, helper <X>, 2026-10-12") and the CONTRACT section.
- Loader units: `Name` equals the module name, nothing yields in require / Init / Start, no side effects on require.
- Never touch DamageService, RespawnService or SpawnService (not even comments). New client→server remotes need a
  RemoteFuzz TEMPLATES entry and must go through MatchService-style request rules (avoid new remotes; none needed here).
- Logs: Info only in normal use (warnings fail the QA log capture); `warn("[Titles] …")` only for real bugs.
- Performance: no per-frame Instance creation, no TweenService per particle, pooled objects, one RenderStepped.

## Report back (under 450 words)
Scripts created/changed with final checksums, local copy paths, specs run and results, what's left, and anything you
need from another owner.
