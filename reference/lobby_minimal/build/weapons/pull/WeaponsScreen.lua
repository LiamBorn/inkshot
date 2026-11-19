--!strict
--[[
	WeaponsScreen dispatcher (InkShot Loadout build, 2026-10-15; reference/loadout_inkshot/build/lead/CHANGES.md).
	LobbyController calls WeaponsScreen.new(gui, ctx, actions) as before. A template carrying Version = "LoadoutV2"
	(the Figma InkShot Loadout, StarterGui.UI.WeaponsScreen since the swap) binds WeaponsScreenV2; any other template
	binds WeaponsScreenV1 (the 2026-10-13 temporary frame's binder, source unchanged). Rollback = swap the templates
	back (build/lead/rollback.lua); no code change. V2 is required lazily, so V1 keeps working even if V2 or its
	helpers (LoadoutModel, LoadoutStage) fail to load.
]]

local V1 = require(script.Parent.WeaponsScreenV1)

export type Actions = V1.Actions & { Preview: ((itemId: string, skinId: string?) -> ())? }
export type View = V1.View
export type Binder = V1.Binder

local WeaponsScreen = {}
WeaponsScreen.Tabs = V1.Tabs
WeaponsScreen.SkinsPerPage = V1.SkinsPerPage
WeaponsScreen.ConfirmWindow = V1.ConfirmWindow
WeaponsScreen.V2Version = "LoadoutV2"

function WeaponsScreen.isV2(gui: ScreenGui): boolean
	return gui:GetAttribute("Version") == WeaponsScreen.V2Version
end

function WeaponsScreen.new(gui: ScreenGui, ctx: any, actions: any): Binder
	if WeaponsScreen.isV2(gui) then
		local V2 = require(script.Parent.WeaponsScreenV2) :: any
		return V2.new(gui, ctx, actions) :: any
	end
	return V1.new(gui, ctx, actions)
end

return table.freeze(WeaponsScreen)
