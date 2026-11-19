--!strict
--[[
	LobbyController.Screens.WeaponShopScreen — picks the Shop binder for the screen it is handed (Shop build, 2026-11-04;
	reference/shop/build/lead/CHANGES.md, contract reference/shop/build/CONTRACT.md §4.1):
	  * the Shop v2 page (gui attribute Version = "ShopPage": the reworked two-screen Figma FinalShop 1598:738,
	    2026-11-11, reference/shop_v2/build/CONTRACT.md §4.1) -> ShopPage
	  * the Final design (Version = "ShopFinal": the 11-05 FinalShop, parked as Drafts.WeaponShopScreen_Final once the page
	    is live) -> ShopFinal
	  * the previous design (Figma Group 364, parked as StarterGui.UI.Drafts.WeaponShopScreen_Group364) -> WeaponShopScreenV1
	Rollback = put the previous template back as StarterGui.UI.WeaponShopScreen (reference/shop_v2/build/lead/rollback.lua,
	reference/shop/build/lead/rollback.lua); no code changes. V1's fields and types are re-exported unchanged, so
	LobbyController compiles and runs as before.
]]

local V1 = require(script.Parent.WeaponShopScreenV1)

export type Context = V1.Context
export type View = V1.View
export type Actions = V1.Actions
export type Binder = V1.Binder

local Dispatcher = {}
for key, value in V1 :: any do
	(Dispatcher :: any)[key] = value
end

Dispatcher.FinalVersion = "ShopFinal"
Dispatcher.PageVersion = "ShopPage" -- (Shop v2, 2026-11-11)

local MODULES: { [string]: string } = { Final = "ShopFinal", Page = "ShopPage" }

-- "Page" for the Shop v2 template, "Final" for the 11-05 FinalShop template, "V1" for anything else (Group 364)
function Dispatcher.designOf(gui: Instance?): string
	local version = if gui ~= nil then gui:GetAttribute("Version") else nil
	if version == Dispatcher.PageVersion then
		return "Page"
	elseif version == Dispatcher.FinalVersion then
		return "Final"
	end
	return "V1"
end

-- A binder that does nothing (the V1 API LobbyController calls), for a Shop that failed to bind: the lobby carries on
-- and LobbyController.shopFinal() sees the gui's BindError, so the SHOP tab goes back to the coming-soon route.
local function inert(gui: ScreenGui, design: string): any
	local function noop() end
	local binder: { [string]: any } = { Gui = gui, Preview = nil }
	for _, name in { "Open", "Refresh", "SelectTab", "CycleTab", "Select", "Step", "Notice", "SetInkColor", "Destroy" } do
		binder[name] = noop
	end
	binder.CycleSkin = function(): boolean
		return false
	end
	binder.GetSelection = function(): any
		return nil
	end
	binder.GetDefault = function(): any
		return nil
	end
	binder.Inspect = function(): { [string]: any }
		return { Design = design, BindError = gui:GetAttribute("BindError") }
	end
	return binder
end

function Dispatcher.new(gui: ScreenGui, ctx: Context, actions: Actions): Binder
	local design = Dispatcher.designOf(gui)
	local moduleName = MODULES[design]
	if moduleName ~= nil then
		local ok, result = pcall(function(): any
			local module = script.Parent:FindFirstChild(moduleName)
			assert(module ~= nil and module:IsA("ModuleScript"), "the binder " .. moduleName .. " is missing")
			local Binder = require(module) :: any
			return Binder.new(gui, ctx, actions)
		end)
		if ok and result ~= nil then
			gui:SetAttribute("BindError", nil)
			return result :: any
		end
		local problem = if ok then moduleName .. ".new returned nothing" else tostring(result)
		gui:SetAttribute("BindError", string.sub(problem, 1, 200))
		warn("[WeaponShopScreen] the " .. design .. " Shop failed to bind (SHOP falls back to coming soon): " .. problem)
		return inert(gui, design) :: any
	end
	return V1.new(gui, ctx, actions)
end

return Dispatcher
