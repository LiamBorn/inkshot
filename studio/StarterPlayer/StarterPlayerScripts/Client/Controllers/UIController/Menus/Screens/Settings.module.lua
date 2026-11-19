--!strict
--[[
	Settings — the SETTINGS screen (MenuTypes.Screen) of the menu facade (Menus: UIController:OpenMenu("Settings"),
	the lobby's K / gamepad Start / settings buttons, the match HUD's Settings key and touch SETTINGS button).

	(2026-10-10, user request: "make this live, replace the current Settings Frame ... with the one that you just
	imported") It draws the designer's StarterGui.UI.SettingsScreen (Figma "Settings", 577:146) through
	SettingsDesigner once UiScreens has bound that screen. Until then, and wherever it is not bound (specs, a
	missing or broken template), the code-built SettingsClassic (Chats 27-33) stands in. The swap happens at a
	Show, so an open during the boot never sticks with the old panel; a template SettingsDesigner cannot bind is
	reported once and the classic screen stays for the session.
	`Gui` is the designer ScreenGui while it is in use (Menus counts selections inside it as the menu's own).
	Owner: settings live build (2026-10-10; reference/settings_live/CHANGES.md).
	(2026-10-15, InkShot Settings build) A template with the attribute Design = "InkShot" (Figma InkShotSettings1-4) is
	bound by SettingsInkShot instead of SettingsDesigner; everything else (fallback, upgrade, routes) is unchanged.
	(2026-11-02, FinalSettings build; reference/final_settings/build/coordinator/CHANGES.md) A template with Design = "Final"
	(Figma FinalSettings, four pages) is bound by SettingsFinal. It is required only when such a template is bound, inside
	the same pcall as the build, so a broken SettingsFinal leaves the classic screen standing instead of the facade.
	Rollback: put the InkShot template back (build/coordinator/rollback.lua); no code change.
	(2026-11-19, NewInkShot Settings build; reference/settings_newinkshot/build/lead/CHANGES.md) A template with Design = "Tabs"
	(Figma NewInkShot, five top tabs) is bound by SettingsTabs, required lazily like SettingsFinal; Back goes to it first (an open
	dropdown / palette closes before the screen). Rollback: the Final template back (build/lead/rollback.lua); no code change.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local MenuTypes = require(script.Parent.Parent.MenuTypes)
local SettingsClassic = require(script.Parent.SettingsClassic)
-- (2026-11-12, audit client_ui_hud#50) SettingsDesigner / SettingsInkShot (rollback designs) are required in tryDesigner,
-- only for a template of their design, like SettingsFinal

type App = MenuTypes.App
type Screen = MenuTypes.Screen

local SCREEN_NAME: string = (Keys.UiScreens :: any).SettingsScreen or "SettingsScreen"

export type Settings = MenuTypes.Screen & {
	Gui: ScreenGui?,
	_app: App,
	_parent: Frame,
	_inner: Screen,
	_designer: boolean,
	_designerFailed: boolean,
	_size: Vector2?,
	_compact: boolean,
}

local Settings = {}

-- UiScreens and its bound SettingsScreen (nil without a local player or before UiScreens bound it).
local function bound(): (ScreenGui?, any)
	if Players.LocalPlayer == nil then
		return nil, nil
	end
	local controllers = script.Parent.Parent.Parent.Parent -- Screens < Menus < UIController < Controllers
	local module = controllers:FindFirstChild("UiScreens")
	if module == nil or not module:IsA("ModuleScript") then
		return nil, nil
	end
	local ok, screens = pcall(function(): any
		return (require :: any)(module)
	end)
	if not ok or type(screens) ~= "table" or type(screens.Get) ~= "function" then
		return nil, nil
	end
	local okGet, gui = pcall(function(): any
		return screens:Get(SCREEN_NAME)
	end)
	if okGet and typeof(gui) == "Instance" and gui:IsA("ScreenGui") then
		return gui, screens
	end
	return nil, nil
end

-- The designer screen, or nil (with the reason) when it is not bound or cannot bind.
local function tryDesigner(app: App, parent: Frame): (Screen?, ScreenGui?, string?)
	local gui, screens = bound()
	if gui == nil then
		return nil, nil, nil
	end
	-- (2026-10-15) the template says which design it is: "InkShot" -> SettingsInkShot, anything else -> SettingsDesigner
	-- (2026-11-02) and "Final" -> SettingsFinal (required here, lazily)
	local design = gui:GetAttribute("Design")
	local ok, built = pcall(function(): any
		if design == "Final" then
			local final: any = (require :: any)(script.Parent.SettingsFinal)
			return final.new(app, parent, gui, screens)
		end
		if design == "Tabs" then -- (2026-11-19) the NewInkShot Settings (five top tabs)
			local tabs: any = (require :: any)(script.Parent.SettingsTabs)
			return tabs.new(app, parent, gui, screens)
		end
		local builder: any = if design == "InkShot"
			then (require :: any)(script.Parent.SettingsInkShot).new
			else (require :: any)(script.Parent.SettingsDesigner).new
		return builder(app, parent, gui, screens)
	end)
	if not ok then
		return nil, nil, tostring(built)
	end
	return built :: any, gui, nil
end

function Settings.new(app: App, parent: Frame): Settings
	local inner, gui, problem = tryDesigner(app, parent)
	if problem ~= nil then
		warn("[Menus] the designer SETTINGS screen could not bind, using the classic one: " .. problem)
	end
	local screen: Screen = if inner ~= nil then inner else SettingsClassic.new(app, parent) :: any
	local self: Settings = {
		Id = "Settings",
		Root = screen.Root,
		Gui = gui,
		Show = Settings.Show,
		Hide = Settings.Hide,
		Layout = Settings.Layout,
		Step = Settings.Step,
		DefaultFocus = Settings.DefaultFocus,
		HandleBack = Settings.HandleBack, -- (2026-11-19) only the Tabs design takes it (the others close at once, as before)
		HandleAdjust = Settings.HandleAdjust,
		HandleTab = Settings.HandleTab,
		Destroy = Settings.Destroy,
		_app = app,
		_parent = parent,
		_inner = screen,
		_designer = inner ~= nil,
		_designerFailed = problem ~= nil,
		_size = nil,
		_compact = false,
	} :: any
	return self
end

-- The classic stand-in hands over to the designer screen as soon as UiScreens has bound it.
local function upgrade(self: Settings)
	if self._designer or self._designerFailed then
		return
	end
	local inner, gui, problem = tryDesigner(self._app, self._parent)
	if problem ~= nil then
		self._designerFailed = true
		warn("[Menus] the designer SETTINGS screen could not bind, keeping the classic one: " .. problem)
		return
	end
	if inner == nil then
		return -- not bound yet: the next Show tries again
	end
	local old = self._inner
	pcall(function()
		old:Hide()
	end)
	old:Destroy()
	self._inner = inner
	self._designer = true
	self.Root = inner.Root
	self.Gui = gui
	local size = self._size
	if size ~= nil then
		inner:Layout(size, self._compact)
	end
end

function Settings.Show(self: Settings)
	upgrade(self)
	self._inner:Show()
end

function Settings.Hide(self: Settings)
	self._inner:Hide()
end

function Settings.Layout(self: Settings, size: Vector2, compact: boolean)
	self._size = size
	self._compact = compact
	self._inner:Layout(size, compact)
end

function Settings.Step(self: Settings, dt: number, now: number)
	self._inner:Step(dt, now)
end

function Settings.DefaultFocus(self: Settings): GuiObject?
	return self._inner:DefaultFocus()
end

function Settings.HandleAdjust(self: Settings, object: GuiObject, direction: number): boolean
	local handle = self._inner.HandleAdjust
	return handle ~= nil and handle(self._inner, object, direction)
end

-- (2026-11-19) Back reaches the Tabs screen first: an open dropdown / palette closes before the screen does. The other designs
-- never had Back forwarded, so for them this stays false and the facade closes the screen as it always did.
function Settings.HandleBack(self: Settings): boolean
	if not self._designer or self.Gui == nil or self.Gui:GetAttribute("Design") ~= "Tabs" then
		return false
	end
	local handle = (self._inner :: any).HandleBack
	return handle ~= nil and handle(self._inner) == true
end

function Settings.HandleTab(self: Settings, direction: number): boolean
	local handle = self._inner.HandleTab
	return handle ~= nil and handle(self._inner, direction)
end

function Settings.Destroy(self: Settings)
	self._inner:Destroy()
end

-- Specs / tools: "Designer", "InkShot" (2026-10-15), "Final" (2026-11-02), "Tabs" (2026-11-19) or "Classic".
function Settings.Kind(self: Settings): string
	if self._designer and self.Gui ~= nil and self.Gui:GetAttribute("Design") == "Tabs" then
		return "Tabs"
	end
	if self._designer and self.Gui ~= nil and self.Gui:GetAttribute("Design") == "InkShot" then
		return "InkShot"
	end
	if self._designer and self.Gui ~= nil and self.Gui:GetAttribute("Design") == "Final" then
		return "Final"
	end
	return if self._designer then "Designer" else "Classic"
end

return Settings
