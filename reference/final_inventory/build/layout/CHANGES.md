# FinalInventory build — inv-layout record

2026-11-04. Contract: `../CONTRACT.md` §4.4 / §4.5. API with every field: `API.md`. Owner of
`InventoryController.InventoryLayout`, `InventoryController.InventoryPad` and their specs
`ServerStorage.Tests.Inventory.InventoryLayout.spec`, `ServerStorage.Tests.Inventory.InventoryPad.spec`.
User request (2026-11-04): "Look at the entire plan and implement it into Studio ... make sure its scaled for all devices
Mobile, Console, and PC ... Make sure all the features that are from the plan are working with Studio."

## Pushed (Studio = local copy, checksum `(h*31+byte) mod 2^32`)

| Script | Before | After | Local copy |
|---|---|---|---|
| `IC.InventoryLayout` | new | **23527 / 2144883957** (23:0x Z) | `InventoryLayout.lua` |
| `IC.InventoryPad` | new | **27966 / 2683230419** (23:06 Z) | `InventoryPad.lua` |
| `Tests.Inventory.InventoryLayout.spec` | new | **42592 / 250583395** (2026-11-05 03:50Z, pushed by inv-specs; first run 34 passed, 0 failed) | `InventoryLayout.spec.lua` (= `tools/layout_spec_head.lua` + `tools/fixture.lua` + `tools/layout_spec_body.lua`) |
| `Tests.Inventory.InventoryPad.spec` | new | **18653 / 1797341039** (2026-11-05 03:50Z, pushed by inv-specs; first run 21 passed, 0 failed) | `InventoryPad.spec.lua` |

## Running the two specs

(2026-11-05 03:50Z, inv-specs took the two specs over: both pushed and run, InventoryLayout 34 / 0, InventoryPad 21 / 0;
record in `../specs/CHANGES.md`.)

Studio dropped off the MCP bridge twice (23:25Z and 00:05Z) while I held the lock, so the specs never reached Studio.
- Create each under a plain name with `multi_edit` (e.g. `ServerStorage.Tests.Inventory.InventoryLayoutSpecNew`),
  check length + checksum against the table above, rename to `InventoryLayout.spec` / `InventoryPad.spec`.
- TestRunner labels are the path without `.spec`, so filter with `"Inventory/InventoryLayout >"` and
  `"Inventory/InventoryPad >"` (the `" >"` keeps other names out). Run in `task.spawn` and write the summary to an
  attribute, as usual: the pad spec yields once (`task.wait()` in "keeps the blank when something swaps its own ring
  in", so the deferred SelectionImageObject watcher can fire).
- What they need: `IC.InventoryLayout` + `IC.InventoryPad` (both in), and `IC.InventoryMotion` (the pad reads
  `T.Ring`: the ring assertions expect 0.12 s Cubic Out = 0.875 at half time, the fade Quad Out = 0.75 at half time, 8 px
  pad). No template, no ScreenGui: the pad spec builds offset-sized frames unparented (Edit measures them, checked).
- The layout spec makes several thousand number checks against `tools/fixture.lua` (the preview's numbers); a failure
  reads `"<case> n=<n> <box>.<field> = <got>"` vs the expected value, so it says which box and which screen.
- If one fails, the cause can be the spec or the module: neither spec has run, though the module numbers were checked
  against the preview's stills (overlays) and the pad passed a smoke test in Studio.

## What they do

- **InventoryLayout** (pure): `mode(viewport, device)` → PC / Wide / Console / Tablet / Phone; `geometry(mode, n,
  viewport)` → every box the binder places (canvas, scale, Wide pins, cards, grid + scroll, the three corner splats on
  the corner cards (D31), the pop-up, BACK, coins / gems, the empty state, text sizes, 44 pt tap size);
  `popupRow` (rowLayout), `reflow` (M11), `cardBox`, `scrollFor`, `clampScroll`, `bar`, `hitBox`, `pinned`, `udim`.
- **InventoryPad**: the D17 graph through NextSelection links ("stay" = a link to itself), the pop-up row, X = CONTENTS at
  CAS priority 3101 (running client only), blank SelectionImageObjects kept against UiFx's deferred ring, the focus
  ring's fade + 0.12 s Cubic Out glide (InventoryMotion.T.Ring), Step-driven.

## Numbers: the preview's (checked)

- `tools/gen_fixture.mjs` slices BOARD, touchGeom, rowLayout, OFF + spots out of `preview/finalinventory.js` itself and
  writes `tools/fixture.lua` (9 screens x n = 0..12 + 18 rows), which `InventoryLayout.spec` checks box by box.
- `tools/overlay_stills.py` draws the module's boxes (dumped from the staged module in Studio, `tools/geo_dump.json`)
  over `page/stills/rest_*.jpg`: `overlays/*_overlay.jpg`. All seven line up: PC (the board at 100 %), ultrawide (BACK +
  top bar on the left edge, coins / gems on the right), TV (x0.92 and the B glyph), tablet and phone at rest and with
  the Koi pop-up open (Box, CONTENTS, x1 x5 x7).
- Smoke test in Studio (FreshRequire, Edit): the pad on a console board puts the ring on Card_1 at (252, 197) 286 x 351
  (card + 8 px), alpha 1 after 0.2 s; the pop-up focuses Open1, X calls OnContents, closing returns to Card_1.

## Push notes (2026-11-04)

- Staged each module as `ServerStorage.InvStage.layout_<Name>` (multi_edit), checked length + checksum + `loadstring`,
  created the ModuleScript under InventoryController, `UpdateSourceAsync`, re-checked, destroyed the stage.
- The InventoryLayout apply call came back "Connection closed" and the InventoryPad stage "Target is not reachable", yet
  both had run: always read the state back (checksums) before repeating a write.
- `Players.LocalPlayer` is the Studio user in Edit mode here (not nil), so the pad gates its CAS binding on
  `RunService:IsRunning() and RunService:IsClient()`.

## Deliberate differences from the preview (each noted in the code)

- **The touch canvas follows the screen's aspect:** tablet H 800 / phone H 507 with W = H x aspect (min 1067 / 900), so
  it fills any phone or tablet; at the reference screens (4:3, 844 x 390) it is exactly the preview's 1067 x 800 /
  1097 x 507. The preview only ever drew those two.
- **The phone strip fits the cards you have:** the preview floors the strip at 4 cards, so 1-3 cards on a narrow phone
  would scroll for nothing; and a scroll under 12 px is snapped to none (4 cards on 1097 px would scroll 9 px with a
  full-width bar). Identical to the preview from 5 cards on.
- **Past 10 stacks (D14) the board / tablet grid scrolls by rows** (two rows show); the preview never drew more than 7.

## Not covered / limits

- Text is >= 14 pt on phones >= 390 pt tall (the plan's 844 x 390 reference); a 360 pt phone shows the 18.2 px subtitles
  at 12.9 pt (the same rule as the live Lobby Minimal kit: the canvas is 507 tall).
