# Rules for the code-map reading helpers (fp-code-map session, 2026-10-20)

Project: INKWAVE, a Splatoon-style Roblox shooter (Studio place "WIP"). A lead session is planning a
first-person rework (smooth FP camera like a cartoon water-gun game + RIVALS-style fast movement, per-gun
FP animations for running and firing ink, per-gun crosshairs, a 1st/3rd person switch). This is a PLAN job.
Your job: write the FACTUAL map of today's code for one area, so the plan's numbers and hooks are real.

## Hard rules
- READ-ONLY on everything. The ONLY file you may create is your own part file named in your prompt,
  under `reference/fp_rework/code_map/parts/`. Never edit any other file. No memory writes.
- Roblox Studio is NOT connected. Do not call any Roblox Studio tool. No servers, no Chrome.
- Facts only. If you infer something, mark it "(inferred)". If unsure, put it in the Unverified list.

## Where the code is (local mirrors of the Studio scripts)
Scripts are saved as `<dotted instance path>.lua`, e.g.
`StarterPlayer.StarterPlayerScripts.Client.Controllers.CameraController.FirstPerson.lua`, or as short names
(`ViewGun.lua`, `after_WeaponController.lua`) inside `before/ after/ new/ pull/ received/ live_after/` folders.
- Newest FULL mirror: `reference/weapons_redesign/code/mirror/` (2026-10-13 20:24, 1345 scripts).
  Older full mirrors: equip_frame/code/mirror (10-13 17:57), quest_toast_live (10-11), walk_anim (10-11),
  settings_live (10-10), gun_inspect/code/mirror (10-10).
- Later PARTIAL copies (folder → date): admin_dashboard/build (10-14), gameplay_new/code_map/src (10-14,
  names use `__` instead of `.`), gameplay_new_live/{slide,melee,input,emote,code} (10-14),
  equip_frame_v2/build (10-14), settings_inkshot/build (10-15), gameplay_hud_new/build (10-16),
  teleport_inkshot/build (10-16..17), loadout_select/build (10-17), deathscreen_inkshot (10-17),
  remove_test_arena (10-18), lobby_camera/{before,code/mirror,code/new} (10-18; code/new = what was pushed),
  lobby_hud_new (10-19), gameplay_hud_trythis/build (10-19..20).
- Rule for "newest copy": for each script run e.g. `find reference -iname "*FirstPerson*.lua" -not -path "*fp_rework*"`,
  list with dates (`ls -lt`), and take the newest copy that reflects the live code: an `after/`, `new/`
  (when the folder's CHANGES.md says it was pushed), `live_after/` or `mirror/` copy; a `before/` or `pull/`
  copy dated LATER than every after-copy is also the live state on its date (it was pulled from Studio then).
  If two candidates differ (size / `md5 -q`), say which you used and why. Cite every fact as
  `(src: <relative path under reference/>, <date>)` — once per file/table is enough, not every line.
- Docs: every feature folder has `CHANGES.md` / `PLAN.md` / `NOTES.md`. Memory notes (read-only background):
  `~/.claude/projects/-Users-liamsantos-Roblox-Splatoon/memory/*.md`.
  Existing code maps you can lean on (verify against code): `reference/gameplay_new/code_map/MAP.md` (10-14),
  `reference/settings_inkshot/code_map/MAP.md` (10-15), `reference/gameplay_hud_new/code_map/MAP.md` (10-16),
  `reference/gameplay_hud_trythis/code_map/MAP.md` (10-19), `reference/tester_build/audit/DIGEST.md` (10-18).

## Output format (your part file)
Markdown, dense, tables welcome. For each script: its place path (e.g. `StarterPlayer…Controllers.CameraController.FirstPerson`),
the copy used + date, key functions (name + line number in that copy), the real numbers (with units),
how it connects to the rest, and **"Plugs in here:"** lines saying exactly where a first-person / fast-movement /
per-gun-animation / crosshair feature would hook in (file → function → what to add) with a risk word
(low / medium / high) and why. End with `### Unverified` (things that may have changed after the copy date, or
that you could not confirm) and `### Risks` (for an FP + fast-movement rework). Aim for completeness over prose.
When done, reply with a 10–15 line summary (the most important numbers and hooks).
