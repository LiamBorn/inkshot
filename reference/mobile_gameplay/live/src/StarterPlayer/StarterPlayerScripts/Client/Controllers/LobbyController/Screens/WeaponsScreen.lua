--!strict
--[[
	WeaponsScreen dispatcher (InkShot Loadout build, 2026-10-15; reference/loadout_inkshot/build/lead/CHANGES.md).
	LobbyController calls WeaponsScreen.new(gui, ctx, actions) as before. A template carrying Version = "LoadoutV2"
	(the Figma InkShot Loadout, StarterGui.UI.WeaponsScreen since the swap) binds WeaponsScreenV2; any other template
	binds WeaponsScreenV1 (the 2026-10-13 temporary frame's binder, source unchanged). Rollback = swap the templates
	back (build/lead/rollback.lua); no code change. V2 is required lazily, so V1 keeps working even if V2 or its
	helpers (LoadoutModel, LoadoutStage) fail to load.
	(2026-10-30, Lobby Minimal, lm-weapons; reference/lobby_minimal/build/weapons/CHANGES.md) When
	Shared.Config.MinimalStyle.isMinimal() (attribute LobbyStyle ~= "Current") and the ScreenGui holds a `Minimal`
	frame, WeaponsScreenMin binds it (and hides `Screen`); otherwise the `Minimal` frame is hidden and the old route
	above binds unchanged. A minimal binder that fails to load or bind falls back to that route too (warned once).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local V1 = require(script.Parent.WeaponsScreenV1)

export type Actions = V1.Actions & {
	Preview: ((itemId: string, skinId: string?) -> ())?,
	WearSkin: ((itemId: string, skinId: string) -> ())?, -- (2026-10-30, Lobby Minimal W3) RequestWearSkin
}
export type View = V1.View
export type Binder = V1.Binder

local WeaponsScreen = {}
WeaponsScreen.Tabs = V1.Tabs
WeaponsScreen.SkinsPerPage = V1.SkinsPerPage
WeaponsScreen.ConfirmWindow = V1.ConfirmWindow
WeaponsScreen.V2Version = "LoadoutV2"
WeaponsScreen.MinimalFrame = "Minimal"

function WeaponsScreen.isV2(gui: ScreenGui): boolean
	return gui:GetAttribute("Version") == WeaponsScreen.V2Version
end

-- the minimal look is on (MinimalStyle) and this ScreenGui has its frame
function WeaponsScreen.isMinimal(gui: ScreenGui): boolean
	if gui:FindFirstChild(WeaponsScreen.MinimalFrame) == nil then
		return false
	end
	local ok, on = pcall(function()
		local style = require(ReplicatedStorage.Shared.Config.MinimalStyle) :: any
		return style.isMinimal()
	end)
	return ok and on == true
end

local function oldRoute(gui: ScreenGui, ctx: any, actions: any): Binder
	local mini = gui:FindFirstChild(WeaponsScreen.MinimalFrame)
	if mini ~= nil and mini:IsA("GuiObject") then
		mini.Visible = false
	end
	local screen = gui:FindFirstChild("Screen")
	if screen ~= nil and screen:IsA("GuiObject") then
		screen.Visible = true
	end
	if WeaponsScreen.isV2(gui) then
		local V2 = require(script.Parent.WeaponsScreenV2) :: any
		return V2.new(gui, ctx, actions) :: any
	end
	return V1.new(gui, ctx, actions)
end

function WeaponsScreen.new(gui: ScreenGui, ctx: any, actions: any): Binder
	if WeaponsScreen.isMinimal(gui) then
		local ok, binder = pcall(function()
			local Min = require(script.Parent.WeaponsScreenMin) :: any
			return Min.new(gui, ctx, actions)
		end)
		if ok and binder ~= nil then
			return binder :: any
		end
		warn("[WeaponsScreen] the minimal Weapons screen failed to bind, using the previous design: " .. tostring(binder))
	end
	return oldRoute(gui, ctx, actions)
end

return table.freeze(WeaponsScreen)
