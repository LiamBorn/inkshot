# Studio sharing rules for the InkShot Settings build (2026-10-15)

Several Claude sessions share ONE Roblox Studio: the WIP place, `studio_id = 535378d6-3053-426a-8fdb-d7402318a699`
(re-check with `list_roblox_studios`; the id changes when Studio restarts). Another project's session (the InkShot
**Loadout** build) may be working in the same Studio at the same time.

Load the Studio tools with one ToolSearch:
`select:mcp__Roblox_Studio__list_roblox_studios,mcp__Roblox_Studio__get_studio_state,mcp__Roblox_Studio__execute_luau,mcp__Roblox_Studio__script_read,mcp__Roblox_Studio__script_grep,mcp__Roblox_Studio__search_game_tree,mcp__Roblox_Studio__inspect_instance,mcp__Roblox_Studio__multi_edit,mcp__Roblox_Studio__get_console_output`

1. **Read first:** `/Users/liamsantos/.claude/projects/-Users-liamsantos-Roblox-Splatoon/memory/wip-place-codebase.md`
   (TestRunner command, FreshRequire, MCP limits, names with dots, checksums) and `CONTRACT.md` here.
2. **Edits:** existing scripts ONLY through `multi_edit` exact-string hunks, so two sessions never overwrite each
   other. Whole-source pushes (ScriptEditorService:UpdateSourceAsync) only for scripts YOU created, or for a spec
   (names with dots can't be multi_edited) after re-reading its current source in the same call and replacing
   exact strings in it. Keep `before/` and `after/` copies with checksums `(h*31+byte) mod 2^32`.
3. **Files you don't own:** don't edit them. Write the hunk you need in your CHANGES.md and send it to the
   coordinator (SendMessage to the coordinator's session id, given in your brief).
   Hot shared files: `CameraController`, `WeaponController`, `InputController`, `InputProcessor`, `InputBindings`,
   `MatchHud`, `GameplayScreen`, `GameplayNew`, `AudioController`, `Menus`. Before editing one, re-read the exact
   lines you replace.
4. **No playtests.** Never call `start_stop_play`. The coordinator runs every playtest. If `get_studio_state` shows
   Play, wait (poll every 60 s) and don't edit.
5. **Specs:** run filtered specs only (never the whole suite):
   `local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)(); local r = F.new():Require(game.ServerStorage.DevTools.TestRunner).RunDetailed({ Filter = "X" })`
   Long runs: start them inside `task.spawn` and write the summary + failures to an attribute on
   `game.ServerStorage.DevTools` named `<YourSession>_Result`, then read it in a later call. New specs:
   create the ModuleScript with `multi_edit` under a plain name, then rename it to `<Name>.spec` with execute_luau.
6. **Studio not drawing** (viewport 1×1): tween specs fail for that reason only; say so, don't "fix" them.
7. **Rollback switch:** every runtime change sits behind an `Enabled`-style attribute or config flag that restores
   today's behaviour when off.
8. **Memory:** don't write to the memory folder. The coordinator does.
9. **Finish** with `CHANGES.md` in your folder and a short report: what changed (paths + checksums), specs run and
   their results, the API you expose (if any), and live checks owed (things only a playtest can prove).
