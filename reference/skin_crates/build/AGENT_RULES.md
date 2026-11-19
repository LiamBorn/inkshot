# Rules for skin-crate build agents (2026-10-12)

Read `reference/skin_crates/build/CONTRACT.md` first, then the parts of `reference/skin_crates/PLAN.md` your area
needs, and `/Users/liamsantos/.claude/projects/-Users-liamsantos-Roblox-Splatoon/memory/wip-place-codebase.md`.
You own only the scripts CONTRACT.md §1 gives your area.

## Studio (WIP place, shared with OTHER sessions too)
- `studio_id` = `30197fc2-5f6a-40d3-b272-5ce0ac2ab8d6`. Load the tools with ToolSearch:
  `select:mcp__Roblox_Studio__execute_luau,mcp__Roblox_Studio__script_read,mcp__Roblox_Studio__script_grep,mcp__Roblox_Studio__multi_edit,mcp__Roblox_Studio__get_studio_state,mcp__Roblox_Studio__inspect_instance,mcp__Roblox_Studio__search_game_tree,mcp__Roblox_Studio__screen_capture,mcp__Roblox_Studio__get_console_output`
- **Another session is building Titles at the same time** (owner of TitleConfig, TitleService, TitleController, the
  `title` admin command, title cosmetics in ItemCatalog, schema v7 in ProfileSchema/Migrations, LobbyView/LobbyWalk
  hooks). Never touch their code. In shared files (ItemCatalog, ProfileSchema, Migrations, Types.Player) make only
  small `multi_edit` hunks, re-read the live script right before each edit, and never overwrite a whole file.
- **Never start or stop play, never send keyboard/mouse input.** If `get_studio_state` says Play, do local work and
  check again later (another session may be playtesting).
- Reading: `script_read` (real line numbers), `script_grep` (skips blank lines). Instances named `X.spec` can't be
  opened by path: use `execute_luau` returning `.Source`. Day-old snapshot of every script:
  `reference/quest_toast_live/code/mirror/` (fast local grep) — always re-read live before editing.
- Writing (Edit mode only):
  - Existing scripts: `multi_edit` with exact strings (small hunks).
  - New scripts: `execute_luau` (Instance.new + `ScriptEditorService:UpdateSourceAsync`, existence check in the same
    call) or `multi_edit` with className. Big sources: serve your local folder with
    `python3 -m http.server <your port> --bind 127.0.0.1` (A 8872, B 8873, C1 8874, C2 8875) and
    `HttpService:GetAsync` it.
  - Checksum (h*31+byte) mod 2^32: record before/after; never overwrite a script whose checksum changed since you read it.
  - Keep a local copy of every script you create or change in `reference/skin_crates/build/<area>/` (`before/` copies
    of edited files too) and write `reference/skin_crates/build/<area>/CHANGES.md`.
- New specs: `ServerStorage.Tests.Crates` (create the Folder if missing). Create under a plain name with
  `multi_edit`, then rename to `X.spec` via execute_luau (execute_luau can't parent into Tests).
- Edit-mode requires: `local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)(); local m = F.new():Require(module)`.
- Edit-mode previews (screen_capture): build into a non-Archivable Folder named after you (e.g. `CratesPreview_C1`),
  capture, delete it. Tweens/RenderStepped don't run while Studio isn't drawing: drive previews from a clock you step.

## Tests
- Run only your filtered specs:
  `local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)(); local r = F.new():Require(game.ServerStorage.DevTools.TestRunner).RunDetailed({ Filter = "Crates/…" })`
  Return the first line of `r.Report` and `r.Failures`. If a pinned spec you must update lives elsewhere, run that
  filter too. **Never run the full suite** (the lead does). Long runs: `task.spawn` + write the summary to an attribute.
- Spec style: a spec returns `function(t)` with `t.describe` / `t.it` / `t.expect`; copy a nearby spec.

## Code rules
- Strict Luau (`--!strict`), a header naming the owner ("skin crates build, helper <X>, 2026-10-12") and the CONTRACT section.
- Loader units: `Name` = module name, nothing yields in require / Init / Start, no side effects on require.
- Never touch DamageService, RespawnService or SpawnService (not even comments). No new client→server remotes.
- Logs: Info only in normal use (warnings fail the QA log capture); `warn("[Crates] …")` only for real bugs.
- Performance: no per-frame Instance creation after a show starts (build everything up front or pool it), one PreRender
  step, no TweenService per particle.
- Don't write memory files.

## Report back (under 450 words)
Scripts created/changed with final checksums, local copy paths, specs run + results, what's left, anything you need
from another owner or the lead, and the live checks you could not do.
