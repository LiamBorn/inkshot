--!strict
--[[
	DisplaySettingsController — the display settings that need a running system (2026-11-02, FinalSettings systems;
	reference/final_settings/build/systems/CHANGES.md). Each follows SettingsController.Changed live:
	  * Shadows: off forces Lighting.GlobalShadows false on this client; on gives back the place's own value (Shadows).
	  * UiScale (0.8 - 1.2): every HUD / menu screen that UiScreens binds is drawn k times larger or smaller, part by
	    part, on top of today's viewport fit (UiScaler). The SETTINGS screen takes a new value once it has closed (its
	    own slider would move under the pointer). k = 1 creates and connects nothing (today's look). A screen with the
	    attribute UiScaleSelf = true folds the setting into its own layout and is left alone (2026-11-02, for the
	    LobbyHUD build; UiScaler.scalesItself, listed in State.SelfScaled).
	  * ShowFps: a small "60 FPS" counter at the top left, under the Roblox top bar (FpsCounter; plan D18). It counts
	    frames only while shown; nothing exists until it is first turned on. (2026-11-02, LobbyHUD plan ★ D17) It is the
	    in-match counter: hidden while the player is in the lobby (Deployed = false, or the LobbyScreen showing), whose
	    status line shows the frame rate; it follows the player in and out live (FpsCounter.LobbyHidden = false: as
	    before).
	HitSounds and MuteInBackground live in AudioController; Particles in FXController (Quality.capParams) and
	ProjectileRenderer (Quality.capTier).
	API: :GetState() -> { Shadows, ShadowsForced, GlobalShadows, UiScale, Screens, Widgets, SelfScaled, PendingSettings,
	ShowFps, InLobby, Fps }
	Studio only: DisplaySettingsController.DevBridge (BindableFunction): "State", "Rescan".
	Owner: FinalSettings systems session (2026-11-02).
]]

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Maid = require(ReplicatedStorage.Shared.Utilities.Maid)

local SettingsController = require(script.Parent.SettingsController)
local UiScreens = require(script.Parent.UiScreens)

local FpsCounter = require(script.FpsCounter)
local Shadows = require(script.Shadows)
local UiScaler = require(script.UiScaler)

-- The screen that hosts the UI Scale slider takes a new scale CLOSE_SETTLE s after it hides (its fold + fade).
local SETTINGS_SCREEN = "SettingsScreen"
local CLOSE_SETTLE = 0.4
-- effect layers, not HUD or menus
local SKIP_SCREENS: { [string]: boolean } = { InkSplatterScreen = true }
-- (2026-11-02, D17) the lobby HUD: its status line shows the frame rate, so the FPS pill stays away while it shows
local LOBBY_SCREEN = (Keys.UiScreens :: any).LobbyScreen or "LobbyScreen"

local DisplaySettingsController = {
	Name = "DisplaySettingsController",
	Dependencies = { "SettingsController", "UiScreens" },
}

local maid = Maid.new()
local shadows: Shadows.Keeper? = nil
local counter: FpsCounter.Counter? = nil
local counterClock: RBXScriptConnection? = nil
local attachments: { [string]: UiScaler.Attachment } = {}
local scale = 1
local pendingSettings = false

-- A setting's value, or nil when SettingsController does not know the key.
local function settingValue(key: string): any
	local settings = SettingsController :: any
	local ok, value = pcall(settings.GetValue, settings, key)
	return if ok then value else nil
end

local function applyShadows()
	local keeper = shadows
	if keeper ~= nil then
		keeper:Set(settingValue("Shadows") ~= false)
	end
end

local function scaleScreen(name: string)
	if SKIP_SCREENS[name] then
		return
	end
	local gui = UiScreens:Get(name)
	if gui == nil then
		return
	end
	if name == SETTINGS_SCREEN then
		if UiScreens:IsShown(name) then
			pendingSettings = true
			return
		end
		pendingSettings = false
	end
	local attachment = attachments[name]
	if attachment ~= nil and attachment.Gui ~= gui then
		attachment:Destroy()
		attachments[name] = nil
		attachment = nil
	end
	if attachment ~= nil then
		attachment:SetScale(scale)
	elseif scale ~= 1 then
		attachments[name] = UiScaler.attach(gui, scale)
	end
end

local function applyScale()
	local value = settingValue("UiScale")
	scale = if type(value) == "number" and value == value and value > 0 then value else 1
	for _, name in UiScreens:GetNames() do
		scaleScreen(name)
	end
	local current = counter
	if current ~= nil then
		current:SetScale(scale)
	end
end

-- (2026-11-02, LobbyHUD plan ★ D17) In the lobby: waiting there (the Player attribute Deployed = false, as LobbyController
-- and AudioController read it) or the lobby HUD on screen.
local function inLobby(): boolean
	local player = Players.LocalPlayer
	if player ~= nil and player:GetAttribute(Keys.PlayerAttributes.Deployed) == false then
		return true
	end
	return UiScreens:IsShown(LOBBY_SCREEN)
end

local function applyFps()
	local shown = FpsCounter.wanted(settingValue("ShowFps") == true, inLobby())
	if shown and counter == nil then
		local player = Players.LocalPlayer
		local playerGui = if player ~= nil then player:FindFirstChildOfClass("PlayerGui") else nil
		if playerGui == nil then
			return
		end
		counter = FpsCounter.new(playerGui, { Scale = scale })
	end
	local current = counter
	if current == nil then
		return
	end
	current:SetShown(shown)
	if shown and counterClock == nil then
		local clock: RBXScriptSignal = (RunService :: any).PreRender or RunService.RenderStepped
		counterClock = clock:Connect(function(dt: number)
			current:Step(dt)
		end)
	elseif not shown and counterClock ~= nil then
		(counterClock :: RBXScriptConnection):Disconnect()
		counterClock = nil
	end
end

function DisplaySettingsController:GetState(): { [string]: any }
	local screens: { string } = {}
	local widgets = 0
	for name, attachment in attachments do
		local count = #attachment:GetWidgets()
		if count > 0 then
			table.insert(screens, name)
			widgets += count
		end
	end
	table.sort(screens)
	-- (2026-11-02) the bound screens that scale themselves (UiScaleSelf): UiScaler leaves them alone
	local selfScaled: { string } = {}
	for _, name in UiScreens:GetNames() do
		local gui = UiScreens:Get(name)
		if gui ~= nil and UiScaler.scalesItself(gui) then
			table.insert(selfScaled, name)
		end
	end
	table.sort(selfScaled)
	local keeper = shadows
	local current = counter
	return {
		Shadows = settingValue("Shadows"),
		ShadowsForced = if keeper ~= nil then keeper:IsForced() else false,
		GlobalShadows = Lighting.GlobalShadows,
		UiScale = scale,
		Screens = screens,
		Widgets = widgets,
		SelfScaled = selfScaled,
		PendingSettings = pendingSettings,
		ShowFps = settingValue("ShowFps"),
		InLobby = inLobby(),
		Fps = if current ~= nil and current:IsShown() then current:GetText() else nil,
	}
end

local function installDevBridge()
	if not RunService:IsStudio() then
		return
	end
	local existing = script:FindFirstChild(Keys.Instances.DevBridge)
	if existing then
		existing:Destroy()
	end
	local bridge = Instance.new("BindableFunction")
	bridge.Name = Keys.Instances.DevBridge
	bridge.OnInvoke = function(command: string): any
		if command == "State" then
			return DisplaySettingsController:GetState()
		elseif command == "Rescan" then
			applyShadows()
			applyScale()
			applyFps()
			return DisplaySettingsController:GetState()
		end
		error("DisplaySettingsController.DevBridge: unknown command " .. tostring(command), 2)
	end
	bridge.Parent = script
	maid:Add(bridge)
end

function DisplaySettingsController:Init() end

function DisplaySettingsController:Start()
	shadows = Shadows.new()
	applyShadows()
	applyScale()
	applyFps()
	maid:Add((SettingsController :: any).Changed:Connect(function(key: string)
		if key == "Shadows" then
			applyShadows()
		elseif key == "UiScale" then
			applyScale()
		elseif key == "ShowFps" then
			applyFps()
		end
	end))
	-- screens bind over the first seconds (and late ones later): each takes the current scale
	maid:Add(UiScreens.Bound:Connect(function(name: string)
		scaleScreen(name)
	end))
	-- (2026-11-02, D17) the FPS pill leaves while the lobby HUD shows and comes back when it goes
	maid:Add(UiScreens.Shown:Connect(function(name: string)
		if name == LOBBY_SCREEN then
			applyFps()
		end
	end))
	maid:Add(UiScreens.Hidden:Connect(function(name: string)
		if name == LOBBY_SCREEN then
			applyFps()
		end
		if name ~= SETTINGS_SCREEN or not pendingSettings then
			return
		end
		task.delay(CLOSE_SETTLE, function()
			if pendingSettings and not UiScreens:IsShown(SETTINGS_SCREEN) then
				scaleScreen(SETTINGS_SCREEN)
			end
		end)
	end))
	-- the counter needs PlayerGui; it is there after the boot, but a slow join may still be building it
	local player = Players.LocalPlayer
	if player ~= nil then
		-- (2026-11-02, D17) the FPS pill follows the player into a round and back to the lobby
		maid:Add(player:GetAttributeChangedSignal(Keys.PlayerAttributes.Deployed):Connect(applyFps))
	end
	if counter == nil and player ~= nil and player:FindFirstChildOfClass("PlayerGui") == nil then
		task.spawn(function()
			if player:WaitForChild("PlayerGui", 30) ~= nil then
				applyFps()
			end
		end)
	end
	maid:Add(function()
		if counterClock ~= nil then
			(counterClock :: RBXScriptConnection):Disconnect()
			counterClock = nil
		end
		local current = counter
		counter = nil
		if current ~= nil then
			current:Destroy()
		end
		for name, attachment in attachments do
			attachment:Destroy()
			attachments[name] = nil
		end
		local keeper = shadows
		shadows = nil
		if keeper ~= nil then
			keeper:Destroy()
		end
	end)
	installDevBridge()
end

function DisplaySettingsController:Stop()
	maid:Cleanup()
end

return DisplaySettingsController
