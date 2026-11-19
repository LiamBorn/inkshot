# Kill banner under the player leaderboard (WIP place, 2026-10-06)

User request: "scale up the Double Kill notification, revenge, and etc Frame. Then make sure its right underneath the
player leaderboard."

This was a template-only change to `StarterGui.UI.GameplayHUDScreen.Screen`. HudCallouts reads these places at
runtime, so no game script changed. Design px below are 1920 × 1080.

| Part | Before | After |
|---|---|---|
| `KillBanner` (Double Splat, Revenge, …) | 0.68 of Figma (402 × 134), under the crosshair (y 699–833) | **0.85 of Figma (502 × 167)**, centred **4 px under the leaderboard** (`Top.Roster` ends at y 280.7): x 708.8–1211.2, y 284.7–452.1 |
| `Countdown` (last 10 s) | above the crosshair, centred (960, 377) | below the crosshair, centred (960, 745) |
| `Callout` (1 Minute / 30 Seconds Left!) | Figma size, x 1092–1678, y 325–444 | 0.8 of its size, right of the banner and level with it: x 1215.2–1684, y 320.8–416 |

- **Why 0.85:** it's the biggest size that fits between the leaderboard and the crosshair's ink tank (top at
  y 457). At the full Figma size the banner would cover the top of the ink tank.
- **Why the other two moved:**
  - The countdown's spot was exactly where the banner now sits.
  - Left at its place, the call-out would overlap the bigger banner.
  - The first try put the call-out beside the crosshair (`step1_pc_callout_by_crosshair.jpg`), but there it hid
    the aim area. Beside the banner it stays up top and ends before the PC "Settings K" key.
- **Unchanged:**
  - The banner's animation (pop-in wobble, 1.55 s hold), its outlines and shadows, which scaled with it (×1.25).
  - The call-out's slide-in from the right (its outlines ×0.8).
- **Anchors:** every GuiObject is still anchored at 0.5, 0.5.
- **Old places:** each part's old rect is in its `PrevRect` attribute.
- **Undo:** one ChangeHistory step per edit (three edits in all).

## No overlaps

Checked in design px against the HUD:
- crosshair reticle and ink tank;
- loadout, health bar, kill feed, mode label, killstreak;
- top bar, leaderboard, goal label;
- the PC key list, the Reload key, the special pill, the map card;
- and the three parts against each other.

Result: none. The toast slot under the leaderboard is never used while the special pill exists, so the banner can
cover it.

On touch:
- the countdown clears the "Special Ability Ready!" pill above the loadout row;
- the touch buttons sit at the bottom corners, so nothing collides.

## Tests

`Tests.Hud.HudPolish.spec`: 4084946281 → **1080121826**. `code/HudPolish.spec.patch`; `code/received`, `code/new`.
- The layout test checks the crosshair's visible parts (`Reticle`, `InkTank`) instead of its whole 200 px box. The
  box's empty top margin is where the banner's bottom sits.
- New checks:
  - the banner is 0.85 × 591 × 197, centred under the leaderboard with a 0–8 px gap;
  - the countdown is below the reticle;
  - the call-out is right of the banner and level with it.
- The call-out slide test reads its resting x from the template (`DX + DW / 2`), not Figma's 1092 + 293.
- **Full suite: 3249 passed, 0 failed, 88 skipped** (also after the last tweak). The Hud filter: 160 passed.

## Captures

- `before_touch_playtest.jpg`: the old banner under the crosshair, touch layout.
- `step1_pc_callout_by_crosshair.jpg`: the banner in its new place, but with the call-out still in the first
  (rejected) spot.
- **Not captured:** the final layout. Studio's game view stopped drawing during that playtest (1 × 1 viewport,
  0 frames), and the user chose to skip the screenshots.

## Re-apply

`make_move.lua` (Edit mode) moves all three parts from the Gameplay Polishing places to these. It refuses to run if
they have moved.

## The time call-outs come first (user request, 2026-10-07)

> "Make the '30 Seconds Left' and '1 Minute Left' go in front of the 'Double Splat' frame. The 30 seconds, and 1
> minute is more important it should be at the top! It'll only replace it when there is 1 minute & 30 seconds left"

- **Template:** `Callout` moved into the kill banner's slot under the leaderboard:
  - centred on the banner: x 667–1253, y 308.9–427.9;
  - back at its Figma size (586 × 119), with its outlines back to Figma values (×1.25);
  - `ZIndex` 5, so it's in front of the banner (4).
  - The old rect is in `PrevRect`.
- **`MatchHud.Screens.HudCallouts`** 742340411 → **3645641534** (`code/HudCallouts.patch`):
  - When "1 Minute Left!" or "30 Seconds Left!" fires, it takes the slot. The banner line showing shrinks away at
    once, and a line that had popped in less than ~0.9 s earlier shows again afterwards.
  - No banner line starts until the call-out has gone (about 3.3 s). Lines waiting behind it don't go stale
    meanwhile, so a Double Splat during the call-out still shows right after it.
  - Outside the two marks nothing changes: the banner shows as before.
- **`Tests.Hud.HudPolish.spec`** 1080121826 → **2072471326** (`code/HudPolish.spec.v3.patch`):
  - The layout test lets the banner and the call-out share their slot, and checks the call-out is centred on the
    banner, at Figma size, in front.
  - A new test covers the hand-over:
    - a banner cut at the 1 minute mark;
    - a feat waiting behind the call-out for longer than the usual 3 s, then showing;
    - a line that just popped in at the 30 s mark, shown again after the call-out.
- **Tests:**
  - Hud filter: 162 passed, 0 failed.
  - Full suite: 3250 passed, 1 failed. The failure was `Lobby/LobbySpawnShine`, a tween-timing spec, while
    Studio was slow (the run took 115 s instead of about 40). The Lobby specs re-ran clean: 137 passed, 0 failed.
- **Playtest** (real round clock):
  - `callout_1min_in_slot.jpg`: "1 Minute Left!" in the slot, with a Double Splat waiting behind it. It showed
    right after the call-out went. The "Crit!/Kill!/34" texts are the preview's fake hit popups.
  - `callout_30s_replaces_banner.jpg`: a Double Splat was showing when the clock crossed 0:30. "30 Seconds Left!"
    came in front, and the banner was gone 0.2 s later.
- **Preview gotcha:** the DevBridge `Polish { TimeCallout }` command calls `Reset()` first, which also clears the
  banner. To see the hand-over, use `Scene { Name = "Round", Remaining = 34.6 }` and a `Polish { Banner }` once the
  scene's own "1 Minute Left!" has gone.
