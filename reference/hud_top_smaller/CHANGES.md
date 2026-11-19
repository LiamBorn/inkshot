# Smaller top bar and kill bar on the match HUD (WIP place, 2026-10-05)

User request: "Make the top information on the gameplay HUD smaller. 1. Top Bar (Timer, and Score) 2. Kill Bar
(All the players kills). If you can make them smaller, see 2nd image of how big it should be." The second image
was another game's HUD.

## Measured (relative to the screen)

| | before | reference | after |
|---|---|---|---|
| Score / timer bar | 46 % wide, 17 % tall | ≈ 37 % wide, 6.5 % tall (flat boxes) | 27 % wide, 10 % tall |
| Kill bar | 66 % wide, rows to 34 % of the height | ≈ 49 % wide, to ≈ 21 % | 45 % wide, to 23 % |
| Score / timer numbers | 50 / 55 px | ≈ 50 px | 42 / 46 px |
| Kill counts / ranks | 32 / 24 px | ≈ 32 px | 28 / 21 px |

The reference's numbers are as big as ours were; its boxes are much tighter than our splats. So the splats and
cards shrink a lot, and the numbers and faces shrink less.

## What changed (`shrink_top.lua`, on `StarterGui.UI.GameplayHUDScreen`)

- **Top.TopBar** (the score splats and the timer): × 0.60 about the top centre. The numbers grow × 1.4 inside
  their splats, so they end at × 0.84.
- **Top.Roster** (the kill bar): × 0.68, centred, its top at y 124, just under the bar.
  - Ranks and kill counts grow × 1.3 inside the cards (× 0.88 net).
  - The faces (Well / Weapon / Dead) grow × 1.35 (× 0.92 net).
- **Top.GoalLabel and ModeLabel** ("FIRST TO 100!", "TEAM DEATHMATCH"): moved in beside the smaller bar, with
  the same 14 px gap and the same height on it. Their text size is unchanged.
- **ToastSlot** (added): the place of the call-outs ("1 MINUTE LEFT!"), right under the smaller kill bar.
  The screen had none any more, so the call-outs fell back to a third of the way down.
- **Outlines and shadows**: they follow the size change (BaseThickness / BaseOffset / BaseSpread × the net
  factor). The design-rect attributes (DX / DY / DW / DH) are updated too.
- **Marker**: the screen's attribute `TopScale` records the factors. The script refuses to run twice.

No code changed. GameplayScreen reads the same parts and moves the kill bar cards by their authored positions
inside Top.Roster, so their reorder / pop tweens scale with the bar.

## Roll back

The screen as it was is `StarterGui.UI.Drafts.GameplayHUDScreen_Group356_BigTop`:
- move the live `GameplayHUDScreen` out (or delete it);
- move the backup up and rename it `GameplayHUDScreen`.

## Verified

- **Tests** (after the change):
  - Hud: 142 passed.
  - CrossPlatform: 78 passed. This includes TouchLayout.spec, which places the touch MAP column from the
    moved mode label.
  - SuperJump: 77 passed.
  - UIKit: 83 passed.
  - **Full suite: 3203 passed, 0 failed, 88 skipped.**
- **Live**: the user started a Team Deathmatch playtest right after the change, and it showed the new layout
  (`after_live_match.jpg`, 1920×1080).
  - The score / timer strip (45 / 6:32 / 47) is at the top centre, with "FIRST TO 100!" and
    "TEAM DEATHMATCH" beside it.
  - The ten kill-bar cards show faces, X marks and kill counts. They end about a quarter of the way down.
  - The kill feed stays at the top right.

## Second pass: "just a little bit more bigger" (same evening)

`resize_top.lua` rebuilt the live screen from the backup (the HUD before any resize), then applied larger
factors. It replaces the first pass; it doesn't stack on it. Re-run it with other factors whenever needed.

| | first pass | now |
|---|---|---|
| Top bar (splats) | × 0.60: 27 % wide, 10 % tall | **× 0.68**: 31 % wide (x 661–1257), 11 % tall (to y 131) |
| Score / timer numbers | × 0.84 (42 / 46 px) | **× 0.90** (45 / 50 px) |
| Kill bar | × 0.68: 45 % wide, to y 252 | **× 0.77**: 51 % wide (x 473–1448), to y 283 (26 %) |
| Ranks / kill counts | × 0.88 (21 / 28 px) | **× 0.94** (23 / 30 px) |
| Faces | × 0.92 | **× 0.97** |

- **Labels**: they moved with the bar's edges (GoalLabel ends at x 647, ModeLabel starts at x 1271), and the
  kill bar starts 7 px under the bar (y 139).
- **ToastSlot**: now at y 296.
- **TopScale**: "bar 0.68 (numbers 0.90), kill bar 0.77 (text 0.94, faces 0.97)".

**Verified**:
- Tests: Hud 142, CrossPlatform 78, SuperJump 77 and UIKit 83 passed. **Full suite: 3203 passed, 0 failed,
  88 skipped.**
- Template preview: `after_v2_template.jpg`. The splats are white there because the game paints them in the
  team inks.
