# FinalInventory pages — lead's integration, swap, suites and live playtest

Prepared 2026-11-11 ~23:00Z while the three sessions build. studio_id: re-check with `list_roblox_studios` first.

## 0. Before (Edit)
1. Verify every session's reported push by checksum in Studio (paths + bytes + checksums from their reports):
   inv2-import → `Drafts.InventoryScreen_PagesImport`, `Drafts.InventoryScreen_Pages` (node count, every ImageLabel has
   an image, the `Templates.Card` Body_/Sel_ attributes); inv2-binder → `IC.InventoryScreenPages`,
   `IC.InventoryPagesStandIn`, `InventoryPages.spec`; inv2-data → `IC.Flow`, `IC.InventoryModel` (Pages section), `IC`
   (actions), Remotes / RequestSchemas / Types.Net / TitleService entries, specs.
2. Filtered runs (task.spawn → `ServerStorage.DevTools` attribute `InvPagesLeadRun`): "Inventory", "Crates", "Titles",
   "UIKit", "Lobby", "QA/Integration/RemoteFuzz", "Core/Contracts", "Data/WearSkin". Announce to the Shop v2 lead
   ("Splatoon Page InkShot frame") and the Update List lead ("Updatelist frame UI plan") before the long ones.
3. Edit preview of the template with the binder (a temporary non-Archivable copy in StarterGui, `SetViewport` 1920 ×
   1080, step a fixed clock, `screen_capture`, delete) → `build/captures/`.
4. `swap.lua` with `DRY = true`, then for real (Look = "Pages"). Filtered runs again.

## 1. Live playtest (take `reference/admin_dashboard/build/.playtest_lock`; tell the other leads first)
- `start_stop_play(true)`; wait for PlayerGui `LoadingDoneAt`; Studio must draw (RenderStepped frames > 0).
- Close the join bundle card if it shows (`LobbyController.DevBridge:Invoke("Press", { Screen = "MonetizationPackScreen",
  Path = "Screen.Bundle.CloseBtn" })`); the Update List may auto-open on join now (Update List build): close it.
- Helpers: paste `reference/final_inventory/build/lead/playtest_client.lua` (PT.inv / PT.lobby / PT.S / PT.watch).
- `PT.inv("State")` → Binder.Design == "Pages"; the real profile first (whatever it owns), then
  `PT.inv("FakeData", <fake_full.lua table>)` → 80 things, "1/6".
- Open from the INVENTORY tab (`PT.lobby("Open", "Inventory")`): the SPAWN wipe + M1 (capture ~1.0 s after).
- Hover a card (`user_mouse_input` moveTo the card) → the Selected look pops (capture at +0.12 s and at rest).
- Pages: click ›, Q / E, the wheel (one notch, two quick notches = one page), ‹ on page 1 → page 6 (wrap); the count
  rolls; arrows light. Capture mid-slide (edge fades, no hard cut).
- Pop-ups: Koi crate (x1 x5 x7 centred, no CONTENTS), XP Boost (Desc + USE), a skin (INSPECT + EQUIP / EQUIPPED: EQUIP an
  unworn one → EQUIPPED, the old one's subtitle back), a title (PREVIEW, EQUIP → RequestEquipTitle → EquippedTitle
  changes; check the overhead title in the lobby after).
- Real opening: `FakeData nil`, give a Koi crate if needed (admin bar `crate <me> KoiCrate 1`, tell the user), open x1 →
  today's crate frame → Done → back on the pop-up (M10), the new skin first after the boosts.
- Gamepad: `user_keyboard_input` DPadRight past the last column → page turn with the ring riding; RB / LB; A on a skin →
  ring on EQUIP; X → INSPECT (the showroom opens); B closes the pop-up first, then the screen.
- Phone: `InputController:SetAttribute("DevHardware", "Phone")` → reopen → one row of 5, swipe (`_drag` / `_release`
  hooks if touch input can't be driven), the pager × 0.78. Tablet the same ("Tablet").
- Logs: `get_console_output` (Client + Server), keywords Inventory / Title / WearSkin.
- `start_stop_play(false)`; release the lock; message the other leads; tell the user what the test profile spent.
