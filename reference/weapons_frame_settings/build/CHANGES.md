# Weapons Frame & Settings re-skin: build folder (2026-11-07)

The record is **`reference/final_gameplay_hud/build/weapons_frame/CHANGES.md`** (what is live, sizes, motion, code
checksums, tests, playtests, rollback). This folder holds the files it names:

- `template_frames.lua`, `template_fix1.lua`: the FinalV3 template (built in Drafts, then the KeyBar re-laid into the old box)
- `swap.lua` / `rollback.lua`: make it live / put the FinalV2 template back (no code change either way)
- `pull/` = `before/`: the sources as they were (exact local mirrors found by checksum); `code/`: the pushed sources,
  the `multi_edit` hunks (`mkhunks.py`) and the dotted-name spec splice (`mksplice.py`)
- `preview_dump.lua` + `check/redraw.py`: an Edit-mode bind of the real binders, redrawn locally (Studio couldn't draw)
- `captures/`: the live playtest captures (`live_sheet.jpg`)
