# Live-vs-Studio audit, round 2 (2026-11-06)

User: "Now inspect all of the working features within Studio, and make sure it works in the actual game when its
published. I asked this same prompt or something similar a bit ago, can you pull it and try to do the same thing."
That earlier prompt is the 2026-10-12 audit (`reference/live_audit_2026-10-12/FINDINGS.md` + `FIXES.md`); the method
is repeated here on today's build.

## Shared rules for every auditor
- **Read-only.**
  - No edits in Studio: no multi_edit, no UpdateSourceAsync, no instance changes.
  - No playtests, no spec runs.
  - execute_luau (Edit) only to read: Source, attributes, config tables via FreshRequire, `MarketplaceService:GetProductInfo`.
- Studio: WIP (placeId 116196356143708, universe 10768615314), studio_id `2e70ede5-ac95-4bce-b83c-56ca77fb587c`.
  Load the tools with ToolSearch
  `select:mcp__Roblox_Studio__execute_luau,mcp__Roblox_Studio__script_read,mcp__Roblox_Studio__script_grep,mcp__Roblox_Studio__script_search,mcp__Roblox_Studio__inspect_instance,mcp__Roblox_Studio__search_game_tree`.
- The Mac is short on memory (swap ~14.5 / 15 GB), and another session is running specs in Studio.
  - Keep each execute_luau small; never return more than ~30 KB.
  - Never dump whole big scripts; grep, then read line ranges.
- Background (read first):
  - `~/.claude/projects/-Users-liamsantos-Roblox-Splatoon/memory/wip-place-codebase.md`;
  - `live-audit-2026-10-12.md` and `reference/live_audit_2026-10-12/FINDINGS.md` + `FIXES.md` (already found / fixed:
    don't re-report unless it regressed);
  - `bugfix-batch-2026-11-06.md` (today's fixes: Settings key on match servers, ForceInMatch first person, the
    reconnect loop).
- **Why Studio hides live bugs:**
  - Play Solo has zero latency, ~60 fps and instant streaming.
  - `RunService:IsStudio()` branches.
  - `QueueConfig.Deployment.UseMocksInStudio`: mock TeleportAdapter / MemoryStore in Studio.
  - The Studio "trip" runs the match inside the lobby server and keeps the lobby client. Live match servers are
    separate reserved servers with ReplicatedStorage `ServerRole = "Match"`, where LobbyController is OFF.
  - SecurityService enforcement and kicks are off in Studio.
  - DataStore "InkwaveProfiles_Studio"; ranked uses an in-memory sandbox in Studio.
  - The Studio player is the owner / admin.
  - Asset permissions differ (the owner's assets load for the owner).
  - MarketplaceService prompts are test purchases, and product ids may be 0.
- **Output:** write `reference/live_audit_2026-11-06/<area>.md` with these sections:
  1. **Live-only: confirmed**, each with file:line evidence, the live symptom, how to reproduce in Studio, a fix
     sketch, and severity H/M/L;
  2. **Live-only: suspected**;
  3. **Broken everywhere**;
  4. **Needs the user** (Game Settings, product ids, accounts);
  5. **Checked and fine**.

  Return a short summary: the top findings with severity and the file path.
