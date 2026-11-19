# Missions live playtest checklist (lead)

Run after: all pushes verified by checksum, `swap.lua` (dry run first), filtered suites (Missions, Lobby, UIKit) and the
full suite under `reference/admin_dashboard/build/.playtest_lock`. Tell the Weapons / Inventory / Shop leads first.

Helpers: admin `missions` command (ms-systems), server DevBridge "Missions", client `PassController` DevBridge "Missions",
`MissionsController.DevBridge`. A playtest waits for PlayerGui `LoadingDoneAt` before driving the UI.

## PC (keyboard + mouse)
1. Lobby → PASS tab: Missions opens behind the SPAWN wipe (E1). The background is #FFC85C + the pattern; the board is centred and
   the Reward Panel art reaches the left / top / bottom edges.
2. The data is the server's: 6 daily rows, 2 special rows, the DAILY timer (to 00:00 UTC) and the RESET timer, the coins / gems
   counters = the profile's.
3. CLAIM stays hidden until a mission is done. Complete one (admin / DevBridge): CLAIM pops up (M11) and the chips move.
4. CLAIM click: its splat lands (I5). The server pays coins (+gems) once. CLAIMED dries to #1B1B1B (I11), the icons fly to
   the counters (E6) and count up, the ring advances, and the "N Rewards Claimable!" tag and the PASS badge update.
5. Q / E and clicks switch the REWARDS / CHALLENGES sub tabs (TabSplat I2). REWARDS lists 19 tiers; claim a tier.
6. RESET → SURE? → confirm gives a new daily draw. A second reset the same day is refused (and the old draw stays).
7. Click splats sit at each bar's LEFT end, in the button's own colour, only on click, with no hover ink (CLAIM's selection splat is
   the exception).
8. "+" tiles: shake + "Soon!".
9. BACK / Backspace: the M9 close + ink close (I10); the lobby is back with the camera free.

## Phone emulation (DevHardware = "Phone", see the mobile-gameplay-fix memory)
- The touch layout (1097 × 507 canvas), the list scrolls with momentum and soft edges, taps show the click splat, there is no hover,
  and the 44 pt touch areas work on "+" and the claimable tag.

## Gamepad
- On open, focus is on the first CLAIM (else the first daily card) (D12). ▲ ▼ move through the cards, A claims, ◀ / ▶ go to the
  left column and back, LB / RB switch tabs, X = RESET (twice), B = BACK.

## Console / tablet sizes
- The importer's 11-size probe (ms-import) plus a ×0.92 title-safe check. Reduce Motion ON must change nothing.

## Record
- Results with times, checksums and any fixes go to `reference/missions/build/CHANGES.md`.
