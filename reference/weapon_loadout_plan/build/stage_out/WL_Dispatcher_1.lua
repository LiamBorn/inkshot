local f = game.ServerStorage:FindFirstChild("ImportStage")
if not f then f = Instance.new("Folder"); f.Name = "ImportStage"; f.Archivable = true; f.Parent = game.ServerStorage end
local v = f:FindFirstChild("WL_Dispatcher")
if not v then v = Instance.new("StringValue"); v.Name = "WL_Dispatcher"; v.Archivable = true; v.Parent = f end
v.Value = [====[--!strict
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
	(2026-11-04, FinalWeapons build; reference/final_weapons/build/lead/CHANGES.md) When the ScreenGui holds a `Final`
	frame and its gui attribute Design == "Final", WeaponsScreenFinal binds it (it hides `Minimal` and `Screen` while
	bound, so UiScreens plays the SPAWN wipe). A Final binder that fails to load or bind warns once and falls back to the
	minimal / old route above. Rollback: Design = "Minimal" (no code change); the `Final` frame is hidden on any other route.
	(2026-11-17, Weapon Loadout build; reference/weapon_loadout_plan/build/CHANGES.md) When the gui attribute Design ==
	"Loadout" and the ScreenGui holds Screen.Board.Templates (the Figma WEAPONS frame, NewInkShot 2214:919),
	WeaponsScreenLoadout binds it, before every route above. That template carries no older design, so a Loadout binder
	that fails to load or bind raises (LobbyController contains it: the lobby carries on without the screen). Rollback:
	build/rollback.lua swaps the FinalWeapons template back (Design = "Final"); no code change.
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
WeaponsScreen.FinalFrame = "Final"
WeaponsScreen.FinalDesign = "Final"
WeaponsScreen.LoadoutDesign = "Loadout"

-- (2026-11-17) the Weapon Loadout design is on (gui attribute Design) and this ScreenGui has its template
function WeaponsScreen.isLoadout(gui: ScreenGui): boolean
	if gui:GetAttribute("Design") ~= WeaponsScreen.LoadoutDesign then
		return false
	end
	local screen = gui:FindFirstChild("Screen")
	local board = if screen ~= nil then screen:FindFirstChild("Board") else nil
	return board ~= nil and board:FindFirstChild("Templates") ~= nil
end

-- (2026-11-04) the FinalWeapons design is on (gui attribute Design) and this ScreenGui has its frame
function WeaponsScreen.isFinal(gui: ScreenGui): boolean
	return gui:GetAttribute("Design") == WeaponsScreen.FinalDesign and gui:FindFirstChild(WeaponsScreen.FinalFrame) ~= nil
end

local function hideFinal(gui: ScreenGui)
	local final = gui:FindFirstChild(WeaponsScreen.FinalFrame)
	if final ~= nil and final:IsA("GuiObject") then
		final.Visible = false
	end
end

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
	if WeaponsScreen.isLoadout(gui) then
		local ok, binder = pcall(function()
			local Loadout = require(script.Parent.WeaponsScreenLoadout) :: any
			return Loadout.new(gui, ctx, actions)
		end)
		if ok and binder ~= nil then
			return binder :: any
		end
		error("[WeaponsScreen] the Weapon Loadout screen failed to bind: " .. tostring(binder), 0)
	end
	if WeaponsScreen.isFinal(gui) then
		local ok, binder = pcall(function()
			local Final = require(script.Parent.WeaponsScreenFinal) :: any
			return Final.new(gui, ctx, actions)
		end)
		if ok and binder ~= nil then
			return binder :: any
		end
		warn("[WeaponsScreen] the FinalWeapons screen failed to bind, using the previous design: " .. tostring(binder))
	end
	hideFinal(gui)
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
]====]
return "WL_Dispatcher part 1/1: " .. #v.Value
