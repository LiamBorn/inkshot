--!strict
--[[
	InventoryController.InventoryScreen — picks the Inventory binder for the screen it is handed (2026-10-14,
	reference/inventory_v2/build/CHANGES.md):
	  * the Figma Inventory (797:159; its screen has Screen.Board.Popup) -> InventoryScreenV2, LIVE
	  * the temp frame (2026-10-13; parked as StarterGui.UI.Drafts.InventoryScreen_Temp) -> InventoryScreenV1, rollback
	Rollback = put the temp frame back as StarterGui.UI.InventoryScreen (reference/inventory_v2/build/rollback.lua);
	no code changes. Both binders share the API InventoryController uses: bind(gui, actions) -> binder.
]]

local InventoryScreen = {}

InventoryScreen.RuntimeAttribute = "InventoryRuntime"

-- "V2" for the Figma Inventory, "V1" for the temp frame (anything else goes to V1, which names what it misses).
function InventoryScreen.designOf(gui: Instance?): string
	local screen = if gui ~= nil then gui:FindFirstChild("Screen") else nil
	local board = if screen ~= nil then screen:FindFirstChild("Board") else nil
	return if board ~= nil and board:FindFirstChild("Popup") ~= nil then "V2" else "V1"
end

function InventoryScreen.moduleFor(gui: Instance?): ModuleScript
	local name = "InventoryScreen" .. InventoryScreen.designOf(gui)
	local module = script.Parent:FindFirstChild(name)
	assert(module ~= nil and module:IsA("ModuleScript"), "InventoryScreen: the binder " .. name .. " is missing")
	return module
end

function InventoryScreen.bind(gui: ScreenGui, actions: any): any
	local Binder = require(InventoryScreen.moduleFor(gui)) :: any
	return Binder.bind(gui, actions)
end

return table.freeze(InventoryScreen)
