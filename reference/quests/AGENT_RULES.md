# Helper rules (weekly quests build, 2026-10-10)

Read [CONTRACT.md](CONTRACT.md) first, then the plan's relevant sections ([PLAN.md](PLAN.md)).

**Studio**
- Studio id: `401afcae-dd33-4621-8fc0-ee7eea2946fd` (WIP, placeId 116196356143708). It may change after a
  reconnect: call `list_roblox_studios` if a call fails.
- Edit mode only. **Never start or stop a playtest**: the user and other sessions test in this Studio. The lead
  runs playtests.
- Other sessions edit this place at the same time (the UI tweening session owns the leaderboard screen). Touch only
  the scripts CONTRACT.md §7 gives you.

**Editing scripts**
- Before editing an existing script, read its live source (`script_read`, or `code/mirror/` as a starting point) and
  record its checksum: `h = (h * 31 + byte) % 2^32` over the bytes (`code/cks.py` does it locally).
- Keep a copy of every script you change: `reference/quests/code/<helper>/before/<Name>.lua` and
  `.../after/<Name>.lua`.
- Push big sources through the lead's bridge: put the file in `reference/quests/code/new/` and in execute_luau run
  `HttpService:GetAsync("http://127.0.0.1:8841/<file>", true)`, check its checksum, check the live script's
  checksum is still the one you read (else stop and re-read), then
  `ScriptEditorService:UpdateSourceAsync(script, function() return src end)`. Small edits can use `multi_edit`.
- New ModuleScripts outside ServerStorage.Tests: create them in execute_luau. **Specs**: execute_luau can't parent
  into ServerStorage.Tests. Create the spec with `multi_edit` under a plain name (`ServerStorage.Tests.Quests.X`
  with a placeholder), set its source in execute_luau, then rename it to `X.spec`.
- Never name an instance "Name". Strict Luau (`--!strict`), header comment with the owner line
  "weekly quests build, <server|client> helper, 2026-10-10", matching the surrounding style.
- LobbyController's top level is at 199 of Luau's 200 locals.

**Tests**
- `local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)(); return F.new():Require(game.ServerStorage.DevTools.TestRunner).RunDetailed({ Filter = "X" })`
  Print only the report's first line and the failures. In Edit mode, require game modules through FreshRequire.
- Run your own specs plus every existing spec area you touched (e.g. `Data/`, `AudioFX/`, `Hud/`, `Lobby/`).
  Don't run the full suite (the lead does it; it takes 45–110 s and can time out MCP).
- Tween / timing specs need Studio to be drawing; if a tween probe doesn't move, skip the timing check, don't fail.

**Hand-back**
- Write `reference/quests/<SERVER|CLIENT>_NOTES.md`: what you built, every script with its old → new checksum, the
  specs and their results, anything left open, and anything that needs the lead.
- Your final message: a short summary pointing at that file.
