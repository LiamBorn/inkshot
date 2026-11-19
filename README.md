# INKSHOT (Roblox)

Working files for the INKSHOT Roblox game: plans, Lua code snapshots, tools,
Blender models and design references.

## What's here

- `PLAN.md`: the original port plan.
- `docs/`: reviews of the source game.
- `blender/`: gun models and the Tidewater map (`.blend`, FBX/GLB exports, textures, build scripts).
- `reference/<feature>/`: one folder per feature: plans, build and rollback scripts,
  Lua snapshots pulled from Studio, CHANGES notes, preview pages and tools.
- `studio/`: every script in the WIP Roblox place, one file per script (see `studio/README.md` for the date of the copy).
- `tools/studio-export/`: refreshes `studio/` from live Studio.

## What is not here

The game itself (UI, maps, models) lives in the Roblox place. `studio/` is a copy of its scripts,
so editing these files does not change the game.

Left out to keep the repo small (see `.gitignore`); these stay on the Mac only:

- reference videos (`.mp4`, `.mov`), about 10 GB
- video frame grabs and screenshots (`.jpg`, `.png`, except Blender textures), about 8 GB
- Studio dumps, place backups, Blender `.blend1` backups, `node_modules`
- `reference/inkwave/`, a clone of the original web game's own GitHub repo
