# Team scores spread out from the clock (WIP place, 2026-10-08)

User request (with a playtest screenshot): "Spread out the score board a little bit more. What I mean by the
scoreboard is the team points from the clock."

Template only (`StarterGui.UI.GameplayHUDScreen.Screen`). GameplayScreen reads these parts at runtime and never
positions them (its wiggle and score pop only turn and scale them), so no script changed. Design px are 1920 × 1080.

| Part | Before (x) | After (x) |
|---|---|---|
| `Top.GoalLabel` ("FIRST TO 10!") | 325.5 – 647.5 | **301.5 – 623.5** (−24) |
| `Top.TopBar.LimeScore` (your team) | 661.5 – 842.7 | **637.5 – 818.7** (−24) |
| `Top.TopBar.Timer` (the clock) | 849.8 – 1068.1 | unchanged |
| `Top.TopBar.MagentaScore` (the other team) | 1075.6 – 1256.8 | **1099.6 – 1280.8** (+24) |
| `ModeLabel` ("CAPTURE THE FLAG") | 1270.8 – 1686.8 | **1294.8 – 1710.8** (+24) |

- **Gap:** the gap between each score splat and the clock grows from ~7 px to **31 px**.
- **Labels:** they keep their 14 px gap to the splats.
- **Overlaps:** none with the kill feed, controls, minimap, kill banner, call-out or kill bar (`Top.Roster`).
- **Touch:** everything stays inside the touch layout's top-bar zone (±420 px from the centre).
- **Attributes:**
  - Each moved part's `DX` attribute (and its children's) moved with it.
  - Each moved part keeps its old position in `PrevPosition`.
  - `Screen.ScoreSpread` = 24 records the shift.
- **Anchors:** every GuiObject is still anchored at 0.5, 0.5.
- **Undo:** ChangeHistory didn't open a recording for this edit (`TryBeginRecording` returned nil), so there is no
  undo step. To roll back, set each part's `Position` back to its `PrevPosition`, and its `DX` back by 24 px.

## Re-apply / tune

`make_spread.lua` (Edit mode) does the move with `SHIFT = 24`. It refuses to run once the parts have moved. For a
different spread, roll back first, then change `SHIFT`.

## Verified

- **Tests:** Hud **191 passed**, 0 failed. CrossPlatform **80 passed** (TouchLayout reads ModeLabel). SuperJump
  **94 passed** (MapHint reads ModeLabel).
- **Not seen in game yet:** Edit-mode captures don't draw the HUD template. The next match playtest shows it.
