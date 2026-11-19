# Top-10 kill bar spread out (WIP place, 2026-10-08)

User request: "Remove the clipping of the top players kill score. It should be spread out more".

Template only (`StarterGui.UI.GameplayHUDScreen.Screen.Top.Roster`). GameplayScreen takes each card's home (ranks
1–10: LimePlayer1..5, MagentaPlayer1..5) from its authored place, so no scripts changed. Design px are
1920 × 1080.

## Before

- **Cards:** 115.5 px wide, centres 95.5 px apart, so neighbouring splats overlapped by about 20 px. That overlap is
  the clipping.
- **No clip frames:** no frame in the bar clips its contents (`ClipsDescendants` is off everywhere).

## Now

| | Before | After |
|---|---|---|
| Card centres | 95.5 px apart | **107 px apart** |
| Card size | 115.5 × 115.5 | **× 0.92** (106.3 × 106.3), each about its centre |
| The bar | x 472.6 – 1447.4 | **x 425.4 – 1494.6**, still centred at x 960 |

- **Why the cards shrank a little:** the kill feed now starts at y 96, level with the bar, from x 1508. The bar can't
  reach past about x 1495, so at full size the cards could only be 106 px apart, leaving a few pixels of gap. At 0.92
  and 107 px apart, the splat art has clear gaps between neighbours.
- **Scaled with the cards:** the outlines (`BaseThickness`), the text-size limits (`UITextSizeConstraint`) and any
  shadows.
- **Frame and attributes:** the Roster frame widened to the cards' new extent, and every card was recomputed in its
  scale units. DX / DY / DW / DH were recomputed for the bar and every part in it.
- **Kept:** the old values are in `PrevPosition` / `PrevSize`, and `RosterSpread` on the Roster records the change.
- **Anchors:** every GuiObject is still anchored at 0.5, 0.5.
- **Undo:** there is no undo step. ChangeHistory didn't open a recording.
- **Overlaps:**
  - none with the kill feed (13 px), mode label, goal label, minimap or controls;
  - the reported overlap with `Top.TopBar` is its frame's empty bottom margin (its splats end at y 131, the cards'
    top is at y 143.6), the same as before.
- **Re-apply / tune:** `make_spread.lua` (`PITCH`, `SCALE`). It refuses to run twice; roll back from `PrevPosition` /
  `PrevSize` first.

## Verified

- **Tests:** Hud **198 passed**, 0 failed. CrossPlatform **80 passed**.
- **Editor preview:** `preview_spread.jpg`, a non-Archivable copy of the template, removed afterwards. All ten cards
  have clear gaps, the ranks and scores are uncrowded, and #10 ends just before the kill feed.
