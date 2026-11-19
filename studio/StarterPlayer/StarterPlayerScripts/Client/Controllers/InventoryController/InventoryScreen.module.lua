--!strict
--[[
	InventoryController.InventoryScreen — picks the Inventory binder for the screen it is handed (2026-10-14,
	reference/inventory_v2/build/CHANGES.md; Min added 2026-10-29, reference/lobby_minimal/build/inventory/CHANGES.md):
	  * the Lobby Minimal Inventory (the ScreenGui has a "Minimal" frame and Shared.Config.MinimalStyle.isMinimal())
	    -> InventoryScreenMin, which hides gui.Screen while bound
	  * the Figma Inventory (797:159; its screen has Screen.Board.Popup) -> InventoryScreenV2
	  * the temp frame (2026-10-13; parked as StarterGui.UI.Drafts.InventoryScreen_Temp) -> InventoryScreenV1, rollback
	  * (2026-11-04, FinalInventory build, reference/final_inventory/build/lead/CHANGES.md) the Figma FInalInventory look:
	    the ScreenGui has a "Final" frame and the attribute Look = "Final" -> InventoryScreenFinal (checked first; it hides
	    gui.Screen and gui.Minimal while bound, so UiScreens.showsMinimal is false and the SPAWN wipe plays). Rollback of
	    Final = remove the Look attribute (the Lobby Minimal Inventory binds again); the Final frame stays, hidden.
	  * (2026-11-11, FinalInventory PAGES build, reference/final_inventory_v2/build/lead/CHANGES.md) the user's reworked
	    FInalInventory with pages: the ScreenGui has a "Pages" frame and Look = "Pages" -> InventoryScreenPages (checked
	    before Final; it hides Screen, Minimal and Final while bound). Rollback = Look = "Final" (the 11-05 look binds
	    again); the Pages frame stays, hidden.
	Rollback of Min = MinimalStyle attribute LobbyStyle = "Current" (V2 binds again); of V2 = put the temp frame back
	(reference/inventory_v2/build/rollback.lua). No code changes either way. Every binder shares the API
	InventoryController uses: bind(gui, actions) -> binder.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local InventoryScreen = {}

InventoryScreen.RuntimeAttribute = "InventoryRuntime"

-- MinimalStyle.isMinimal(), false while the module is missing or broken
local function minimalOn(): boolean
	local shared = ReplicatedStorage:FindFirstChild("Shared")
	local config = if shared ~= nil then shared:FindFirstChild("Config") else nil
	local module = if config ~= nil then config:FindFirstChild("MinimalStyle") else nil
	if module == nil or not module:IsA("ModuleScript") then
		return false
	end
	local ok, on = pcall(function(): any
		return (require :: any)(module).isMinimal()
	end)
	return ok and on == true
end
InventoryScreen.minimalOn = minimalOn

-- "Tabs" for the INVENTORY tabs look (2026-11-17), "Pages" for the FInalInventory pages look (2026-11-11), "Final" for the FInalInventory look, "Min" for the Lobby Minimal
-- frame, "V2" for the Figma Inventory, "V1" for the temp frame (anything else goes to V1, which names what it misses).
function InventoryScreen.designOf(gui: Instance?): string
	-- (2026-11-17, INVENTORY tabs build, reference/inventory_v3/build/CHANGES.md) the user's NewInkShot INVENTORY with tabs
	-- (Figma 2214:1093): the ScreenGui has a "Tabs" frame and Look = "Tabs" -> InventoryScreenTabs (checked first; it hides
	-- Screen, Minimal, Final and Pages while bound). Rollback = reference/inventory_v3/build/lead/rollback.lua (Look =
	-- "Pages" with the parked Pages frame back). A missing Tabs frame or binder falls back to Pages, then Final.
	if gui ~= nil and gui:GetAttribute("Look") == "Tabs" then
		local holder = script.Parent
		if gui:FindFirstChild("Tabs") ~= nil and holder ~= nil and holder:FindFirstChild("InventoryScreenTabs") ~= nil then
			return "Tabs"
		end
		if gui:FindFirstChild("Pages") ~= nil and holder ~= nil and holder:FindFirstChild("InventoryScreenPages") ~= nil then
			return "Pages"
		end
		if gui:FindFirstChild("Final") ~= nil then
			return "Final"
		end
	end
	if gui ~= nil and gui:GetAttribute("Look") == "Pages" then
		local holder = script.Parent
		if gui:FindFirstChild("Pages") ~= nil and holder ~= nil and holder:FindFirstChild("InventoryScreenPages") ~= nil then
			return "Pages"
		end
		if gui:FindFirstChild("Final") ~= nil then
			return "Final" -- the Pages frame or binder is missing: the 11-05 look, not the Lobby Minimal one
		end
	end
	if gui ~= nil and gui:GetAttribute("Look") == "Final" and gui:FindFirstChild("Final") ~= nil then
		return "Final"
	end
	if gui ~= nil and gui:FindFirstChild("Minimal") ~= nil and minimalOn() then
		return "Min"
	end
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
