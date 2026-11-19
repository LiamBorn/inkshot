--!strict
--[[
	InventoryController — the Inventory screen (2026-10-13, reference/inventory/build/CONTRACT.md). STUB: helper C2 replaces
	this source; helper C1 adds the children InventoryScreen / InventoryModel / Motion. Nothing yields in require/Init/Start.
]]
local InventoryController = {
	Name = "InventoryController",
	Dependencies = {} :: { string },
}
function InventoryController:Init() end
function InventoryController:Start() end
return InventoryController
