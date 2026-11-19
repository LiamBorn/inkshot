# Inventory build — helper C1 (presentation), 2026-10-13

Scope: CONTRACT.md "C1". Three NEW ModuleScripts under
`StarterPlayer.StarterPlayerScripts.Client.Controllers.InventoryController` plus three NEW specs in
`ServerStorage.Tests.Inventory`. No existing script, template, LobbyController or shared file was edited.

## Modules (local copies in `code/`, pushed whole; checksum = (h*31+byte) mod 2^32, `../S/cs.py`)

| Studio | Local | Checksum |
|---|---|---|
| InventoryController.InventoryModel | code/InventoryModel.lua | 3151197045 |
| InventoryController.Motion | code/Motion.lua | 3637022302 |
| InventoryController.InventoryScreen | code/InventoryScreen.lua | 393091925 |

## Specs (local copies in `specs/`; created with multi_edit under a plain name, renamed to `X.spec`)

| Studio | Checksum | Tests |
|---|---|---|
| Tests.Inventory.InventoryModel.spec | 337537865 | 13 |
| Tests.Inventory.InventoryMotion.spec | 197156351 | 12 |
| Tests.Inventory.InventoryScreen.spec | 22225333 | 11 |

`RunDetailed({ Filter = "Inventory" })` (helper S's and C2's specs included): 117 passed, 0 failed, 5 skipped.

## What each module does
- **InventoryModel** (pure): items (crates NEW first then Value desc; consumables by Order, kept while a boost runs
  even at 0), tab filter + set key (rebuild trigger), grid layout in Panel.Grid design px (the preview's numbers:
  tiles 206x232, gap 24, 7 cols, rows 262, sections 52, "All" = 1 row each, a single kind = 2 rows, overflow scrolls),
  odds rows, contents rows (best tier first, per-skin % = tier % / skins, OWNED + refund), locks (NEED k MORE /
  OPENING / NONE LEFT), clock (m:ss, h:mm:ss), boost status, all card texts, looks (CRATE_LOOK / CONSUMABLE_LOOK).
  ConsumableConfig is required lazily; the FALLBACK table is the contract's (same icon ids).
- **Motion** (pure, InkSplat): entrance delays, landings, tab-switch dry, hover in/out, press, wobble (NEW, locked
  shake), shines, punches, pop-up pose, card part landings (2x), odds fill, throw, card shake, view spring, rows-in,
  USE stamp, status fill, coin tick, spray / burst settings.
- **InventoryScreen** (binder): API as in the contract plus `SetTab(tab)`, `CycleTab(dir)` and `Clock()`.

## Decisions / deviations (tell the coordinator)
- Tile drips (the template's Ooze Drip1/Drip2) are hidden at rest and shown only while the tile is hovered /
  selected, as the preview draws them; they are coloured like the tile's bottom gradient.
- The pop-up card does not turn on its land (Panel's 4°): a rotated card would stop clipping its showcase rays.
- Kit "alpha" on landings is approximated by Visible (alpha reaches 1 within 0.16 s); real fades are used for the
  footer, wells, odds/refund lines, the closing card (group fade), the dying grid page and the USE stamp.
- Grid scrolling is native (no 0.25 s eased wheel step).
- Locked OPEN / USE buttons stay enabled (so a press can shake) and play UiError instead of UiClick.
- Every OPEN also locks while a request is out (until Throw / Feedback, or 4 s).
- `actions.Seen(id)` is called on every card open (not only NEW items).
- BackBtn closes an open card first, then calls actions.Back. Esc / gamepad B in the controller should do the same
  (`if binder:IsCardOpen() then binder:CloseCard() else Back`).
- No Lighting blur (PLAN §2 "BlurEffect 0 -> 12"): not in C1's scope (shared Lighting); the template's Backdrop dims.

## Preview for captures
`preview_edit.lua` (checksum 1815161960): Edit-mode scenes Rest / Hover / Entrance / Card / Locked / Contents /
Consumable / Used / Crates / Empty / Clear in a non-Archivable `StarterGui.C1_InventoryPreview`.
