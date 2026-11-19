--!strict
--[[
	LobbyController.Screens.WeaponShopScreen — picks the Shop binder for the screen it is handed (Shop build, 2026-11-04;
	reference/shop/build/lead/CHANGES.md, contract reference/shop/build/CONTRACT.md §4.1):
	  * the Final design (gui attribute Version = "ShopFinal": Figma FinalShop 1598:738) -> ShopFinal, LIVE
	  * the previous design (Figma Group 364, parked as StarterGui.UI.Drafts.WeaponShopScreen_Group364) -> WeaponShopScreenV1
	Rollback = put the Group 364 template back as StarterGui.UI.WeaponShopScreen (reference/shop/build/lead/rollback.lua);
	no code changes. V1's fields and types are re-exported unchanged, so LobbyController compiles and runs as before.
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

-- "Final" for the FinalShop template, "V1" for anything else (the Group 364 screen)
function Dispatcher.designOf(gui: Instance?): string
	return if gui ~= nil and gui:GetAttribute("Version") == Dispatcher.FinalVersion then "Final" else "V1"
end

-- A binder that does nothing (the V1 API LobbyController calls), for a Final Shop that failed to bind: the lobby carries on
-- and LobbyController.shopFinal() sees the gui's BindError, so the SHOP tab goes back to the coming-soon route.
local function inert(gui: ScreenGui): any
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
		return { Design = "Final", BindError = gui:GetAttribute("BindError") }
	end
	return binder
end

function Dispatcher.new(gui: ScreenGui, ctx: Context, actions: Actions): Binder
	if Dispatcher.designOf(gui) == "Final" then
		local ok, result = pcall(function(): any
			local module = script.Parent:FindFirstChild("ShopFinal")
			assert(module ~= nil and module:IsA("ModuleScript"), "the binder ShopFinal is missing")
			local Final = require(module) :: any
			return Final.new(gui, ctx, actions)
		end)
		if ok and result ~= nil then
			gui:SetAttribute("BindError", nil)
			return result :: any
		end
		local problem = if ok then "ShopFinal.new returned nothing" else tostring(result)
		gui:SetAttribute("BindError", string.sub(problem, 1, 200))
		warn("[WeaponShopScreen] the Final Shop failed to bind (SHOP falls back to coming soon): " .. problem)
		return inert(gui) :: any
	end
	return V1.new(gui, ctx, actions)
end

return Dispatcher
