--!strict
-- (2026-11-04, FinalInventory build, inv-layout; reference/final_inventory/build/layout/CHANGES.md)
-- InventoryController.InventoryLayout, the FinalInventory screen's geometry for every device (PLAN.md §6), against the
-- preview engine's own numbers (FIXTURE / ROWS below are generated from preview/finalinventory.js by
-- build/layout/tools/gen_fixture.mjs): the mode per device and screen; the canvases and scales (PC 16:9 at 100 %, Wide edge
-- pins, Console x0.92, Tablet / Phone canvases that fill the screen); every card, corner splat (D31), pop-up, BACK,
-- coin / gem and empty-state box for n = 0..12; the grid's scroll (two rows on the board / tablet, the phone row with
-- soft ends) and nothing it holds clipped; text >= 14 pt and taps >= 44 pt on touch; the pop-up's button row (rowLayout:
-- 64 after CONTENTS, 24 between, centred on Box x 304; a consumable's Desc in CONTENTS' slot); the M11 reflow; the helpers.

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local IC = StarterPlayer.StarterPlayerScripts.Client.Controllers.InventoryController
local InventoryLayout = require(IC.InventoryLayout) :: any

