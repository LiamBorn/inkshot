# studio/: the game's scripts

Every script in the WIP Roblox place (placeId 116196356143708), one file per script.
CoreGui is left out because it holds Roblox's own scripts.

**Current copy:** Studio's auto-recovery save from **2026-11-18 09:02** (2,024 scripts, 33.7 MB).
Edits made in Studio after that time are not in it yet. Live Studio had 2,055 scripts on 2026-11-19.

## Layout

- `<Service>/<Folder>/<Name>.<kind>.lua`, where kind is `server`, `client` or `module` (Rojo-style suffixes).
- A script with script children keeps its file next to a folder of the same name.
- Unsafe filename characters become `_`. Same-name siblings get `~2`, `~3`, and so on.
- `manifest.tsv` lists every script: Studio path, class, run context, enabled, bytes and file.

## Refreshing from live Studio

1. Studio: Assistant Settings → MCP Permissions → Connect to the internet → add `127.0.0.1:8897` to the HTTP domain allow list.
2. `python3 -I tools/studio-export/serve.py 8897 <dumpDir>`
3. Run `tools/studio-export/export.lua` in Studio (Edit) through the Studio MCP `execute_luau`.
4. `python3 -I tools/studio-export/unpack.py <dumpDir>/live studio`, then commit and push.

These files are a copy. Editing them does not change the game.
