# Round 4 perf pass: brief for a drafting helper (2026-11-13)

You draft per-frame performance fixes for ONE group of Roblox Luau client scripts of the InkShot / INKWAVE WIP place. The
code lives only in Roblox Studio; you work on exact local copies. **You have no Studio access: never call any Roblox Studio
tool (execute_luau, script_read, start_stop_play, ...), never touch Blender / Figma / browsers.** The session that started you
reviews your hunks, pushes them into Studio, runs the specs and measures the result. Your job ends with hunk files + a report.

Folder: `/Users/liamsantos/Roblox Splatoon/reference/audit_cleanup/audit-lobby-ui` (below: ROOT).

## What you may write
- Only NEW files `ROOT/tools/pf_<short>.py` (one per script you change) and nothing else. Do not edit any other file: not
  `after/`, `before/`, `r4/pulled/`, `push/`, `CHANGES.md`, not other helpers' `pf_*` files. Do NOT run `tools/hunks.py`
  (it rewrites after/). Validate with the dry run only:
  `python3 tools/hunkcheck.py tools/pf_<short>.py <base copy>` (prints the diff and the new checksum, writes nothing).
- Hunk file format (Python):
  ```
  # one or two comment lines: the audit id and what the round does
  PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.X.Y"   # the script's dot path = the base file name minus .lua
  HUNKS = [
      ("<old exact text>", "<new exact text>"),
  ]
  ```
  Each old string must occur EXACTLY ONCE in the base (hunks apply in order, each on the result of the previous ones).
  Indentation is TABS: write `\t` and `\n` escapes in normal Python strings (no triple-quoted strings with spaces).
  Include enough surrounding lines to make each old string unique; keep hunks small.

## The rules for every change (behaviour and look identical)
The audit wants "write on change / cache at bind"; the look, the timing and the behaviour must stay EXACTLY as today.
Allowed kinds of change, each justified in your report:
1. Hoist a closure, table, `RaycastParams`, `ColorSequence` or other object created every frame to bind / module scope
   when it does not depend on per-frame values (or reuse one table and refill it, when nothing keeps a reference to it).
2. Cache `FindFirstChild` / path / `require` / module look-ups made every frame: resolve once at bind (or lazily once) and
   keep the reference; re-resolve when the cached instance is gone (`.Parent == nil`) if instances can be replaced.
3. Skip a pure recomputation (formatting a string, building a view table, a layout pass) when its inputs are unchanged
   since the last frame (keep the last inputs; compare cheaply).
4. Guard a property write with the last value written ONLY where this module is provably the only writer of that property
   on that instance (UiScale / UiFx / tweens / other binders may also write Size, Position, Text, Visible,
   transparency...: check before guarding, and say who else could write it).
5. Return early from a per-frame function while its screen is hidden ONLY when it provably has no effect while hidden.
Not allowed: anything that changes what is drawn, animation curves or timings, when a request is sent, error handling
(a pcall around something must still catch what it caught), public APIs, removing features or code paths (no removals),
new UI. Keep `--!strict` and the file's style. Mark every hunk's new code with a short comment
`-- (2026-11-13, round 4 perf, audit <id>) <what>`.
Prefer the 3-8 changes that remove the most per-frame work in the screen's Step path (idle screen first, then while it
animates) over many tiny ones. If something is too risky to change safely, leave it and say why.

## Report (your final message, plain text, short)
Per script: the hunk file, base checksum -> after checksum (from hunkcheck), then per hunk one line: what per-frame work
it removes, and why the behaviour and look stay identical (for write guards: who else could write the property). Then the
existing specs that cover the touched code if you can tell from the names (spec ModuleScripts live in Studio under
`ServerStorage.Tests.<Group>.<Name>.spec`, e.g. "Shop/ShopPage", "Lobby/WeaponsScreenFinal"; you cannot read them).
