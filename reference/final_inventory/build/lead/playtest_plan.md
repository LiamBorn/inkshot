# FinalInventory — lead's swap, suite and live playtest steps

Prepared 2026-11-05 ~00:15Z while Studio was paged out. studio_id: re-check with `list_roblox_studios` first.

## 0. Before (Edit)
1. Every session's pushes verified by checksum (lead CHANGES table): InventoryScreenFinal, InventoryFinalStandIn,
   InventoryInk, InventoryFx, InventoryLayout, InventoryPad, InventoryModel, InventoryMotion, dispatcher; specs
   InventoryFinal / InventoryModelFinal / InventoryMotionFinal / InventoryInk / InventoryFx / InventoryLayout / InventoryPad.
2. Filtered runs (task.spawn → attribute `InvLeadRun` on ServerStorage.DevTools): "Inventory", "Crates", "UIKit", "Lobby".
3. `swap.lua` inline (copies Drafts.InventoryScreen_Final.Final into UI.InventoryScreen, Look = "Final").
4. Filtered runs again (Inventory / UIKit / Lobby / Crates) + tell inv-specs to run its retarget checks.
5. Full suite: take `reference/admin_dashboard/build/.playtest_lock`, message the Weapons / Missions / Shop leads
   ("Detailed Inventory plan with weapons", "Missions page design plan", "Detailed Shop Plan with videos"), run in
   task.spawn writing `InvLeadFull`; read it next call (or the log's `TESTS PASSED/FAILED` line without a filter).

## 1. Live playtest (Client unless noted)
- `start_stop_play(true)`; wait for PlayerGui `LoadingDoneAt`; count RenderStepped frames (Studio must draw).
- Close the join bundle card: `LobbyController.DevBridge:Invoke("Press", { Screen = "MonetizationPackScreen", Path =
  "Screen.Bundle.CloseBtn" })`.
- `InventoryController.DevBridge:Invoke("State")` → `Binder.Design == "Final"`, history `bound:InventoryScreen`; note the
  profile's Crates / Consumables.
- Give test items with the admin bar (tell the user after): `AdminController.DevBridge` `Open`, `Type "crate <me>
  KoiCrate 7"`, `Run`, `Close` (+ StreetPaint 1, NeonArcade 3 as needed).
- Open: the INVENTORY tab (LobbyScreen hotbar) or `LobbyController.DevBridge:Invoke("Open", "Inventory")`; ONE tool batch:
  [execute_luau wait until the screen shows + 1.0 s, screen_capture] → the SPAWN wipe + M1.
- Hover: `user_mouse_input` moveTo `LocalPlayer.PlayerGui.InventoryScreen.Final.Board.Grid.Card_KoiCrate` → capture (M2).
- Click it (hold ~120 ms) → capture ~0.5 s later (M5 pop-up, I1 flash, x1 x5 x7).
- Hover Open2 → capture (M6 turn + halftone, no ink); click ContentsBtn → capture (M7 rows); again → back.
- Open x1 (`Press { Path = "Final.Board.Popup.Open1" }`) → CrateOpenScreen → Done → back with the pop-up on Koi x6
  (M10): log State every 0.25 s for 12 s in one call; capture the return.
- X close (M8), tap outside (D32), BACK / Backspace (M13): Backspace closes the pop-up first (D23).
- A stack runs out: Street Paint x1 → Open x1 → Done → the card leaves, the rest slide, corners follow (M11).
- Consumables: XP Boost pop-up → Desc + USE amounts; use x1 → Feedback "Used".
- Gamepad: `user_keyboard_input` ButtonA / DPad* / ButtonX / ButtonB (pad ring, X = CONTENTS, B closes the pop-up first).
- Phone: `InputController:SetAttribute("DevHardware", "Phone")` (Studio only) → reopen the Inventory → capture the strip
  layout, scroll, the pop-up ×1.14.
- Logs: get_console_output (Client + Server), keywords Inventory / CrateService / ConsumableService.
- `start_stop_play(false)`; release `.playtest_lock`; message the other leads; tell the user what the test profile spent.
