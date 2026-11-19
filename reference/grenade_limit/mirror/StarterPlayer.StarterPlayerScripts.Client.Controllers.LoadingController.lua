--!strict
--[[
	LoadingController — the client's side of the join's loading screen (ReplicatedFirst.LoadingScreen, feature-detected;
	reference/loading_screen/PLAN.md §4, §5). The screen watches Join and Boot itself; this reports the rest:
	  Save      the first PlayerDataSync (listened in Init, so the first view is not missed)
	  Lobby     the lobby can show: LobbyController has presented its flow (its first StateChanged), or, without the
	            rotation lobby, UiScreens is ready
	  Pictures  the UI preload's first wave: (Loaded + Failed) / Queued from UiScreens:InspectPreload()
	  Tips      the device's own: Onboarding's control tips (keys for keyboard, Xbox / PlayStation pads, touch) and the
	            lobby's keys
	  Music     AudioController:HoldMusic(true) while the screen holds the lobby; faded back in over 1 s at Revealing
	  Sounds    the outro's hits (LoadingScreen.Beat): the burst and the zoom's ink shot play AudioConfig cues (the intro
	            plays before any controller runs: silent, like the reference)
	Without the module, or once its screen is gone, nothing here runs. Nothing yields in require, Init or Start.
	Owner: loading screen build, 2026-10-10.
]]

local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Glyphs = require(ReplicatedStorage.Shared.Input.Glyphs)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local RotationConfig = require(ReplicatedStorage.Shared.Config.RotationConfig)

local AudioController = require(script.Parent.AudioController)
local InputController = require(script.Parent.InputController)
local LobbyController = require(script.Parent.LobbyController)
local UiScreens = require(script.Parent.UiScreens)

local LoadingController = {
	Name = "LoadingController",
	Dependencies = { "AudioController", "InputController", "LobbyController", "UiScreens" } :: { string },
}

local log = Log.new("LoadingController")

local POLL = 0.2
local MUSIC_FADE = 1.0
local SOUNDS: { [string]: string } = { Burst = "SpecialReady", Zoom = "ShootCharger" } -- outro beat -> AudioConfig cue

local loading: any = nil -- the LoadingScreen module while its screen is up
local connections: { any } = {}
local lobbyPresented = false

-- The join's loading screen, when it is up.
local function findLoading(): any
	local module = ReplicatedFirst:FindFirstChild("LoadingScreen")
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, result = pcall(require, module)
	if not ok or type(result) ~= "table" or type(result.IsActive) ~= "function" or not result.IsActive() then
		return nil
	end
	return result
end

local function holdMusic(held: boolean, fade: number)
	local hold = (AudioController :: any).HoldMusic
	if type(hold) == "function" then
		local ok, err = pcall(hold, AudioController, held, fade)
		if not ok then
			log:Warn("HoldMusic failed: %s", tostring(err))
		end
	end
end

-- The device's own tips: Onboarding's control tips plus the lobby's keys.
function LoadingController.deviceTips(device: string, style: Glyphs.PadStyle?): { string }
	local list: { string } = {}
	local okO, Onboarding = pcall(require, (script.Parent :: any).UIController.Menus.Model.Onboarding)
	if okO and type(Onboarding) == "table" then
		for _, tip in Onboarding.tips(device, style) do
			table.insert(list, Onboarding.plain(tip))
		end
	end
	local okR, InputRouting = pcall(require, (script.Parent :: any).LobbyController.InputRouting)
	if okR and type(InputRouting) == "table" then
		if device == "Touch" then
			table.insert(list, "Tap SPAWN in the lobby to jump into a match.")
		else
			table.insert(list, "Press [" .. InputRouting.keyText("Deploy", device, style) .. "] in the lobby to jump into a match.")
			table.insert(list, "Press [" .. InputRouting.keyText("Settings", device, style) .. "] to open the settings.")
		end
	end
	if device == "KeyboardMouse" then
		table.insert(list, "Hold [Tab] to see the leaderboard and your weekly quests.")
	end
	return list
end

local function sendTips()
	if loading == nil then
		return
	end
	local okD, device = pcall(function(): any
		return InputController:GetDevice()
	end)
	local style = Glyphs.DetectPadStyle(function(key: Enum.KeyCode): string
		return UserInputService:GetStringForKeyCode(key)
	end)
	local tips = LoadingController.deviceTips(if okD and type(device) == "string" then device else "KeyboardMouse", style)
	if #tips > 0 then
		loading.SetTips(tips)
	end
end

local function lobbyReady(): boolean
	if RotationConfig.Enabled == true then
		return lobbyPresented
	end
	return UiScreens:IsReady()
end

local function pollPictures()
	local inspect = (UiScreens :: any).InspectPreload
	if type(inspect) ~= "function" then
		return
	end
	local ok, info = pcall(inspect, UiScreens)
	if not ok or type(info) ~= "table" then
		return
	end
	local queued = tonumber(info.Queued) or 0
	local settled = (tonumber(info.Loaded) or 0) + (tonumber(info.Failed) or 0)
	if info.Done == true or (queued > 0 and settled >= queued) then
		loading.Finish("Pictures")
	elseif queued > 0 then
		loading.Report("Pictures", settled / queued)
	end
end

local function cleanup()
	for _, connection in connections do
		pcall(function()
			connection:Disconnect()
		end)
	end
	table.clear(connections)
	loading = nil
end

function LoadingController:Init()
	loading = findLoading()
	if loading == nil then
		return
	end
	-- the lobby track would start under the screen (AudioController plays it while not deployed): hold it
	holdMusic(true, 0)
	local ok, connection = pcall(Net.Client.On, "PlayerDataSync", function()
		if loading ~= nil then
			loading.Finish("Save")
		end
	end)
	if ok then
		table.insert(connections, connection)
	else
		log:Warn("cannot listen to PlayerDataSync: %s", tostring(connection))
	end
	table.insert(connections, LobbyController.StateChanged:Connect(function()
		lobbyPresented = true
	end))
end

function LoadingController:Start()
	local screen = loading
	if screen == nil then
		return
	end
	table.insert(connections, screen.Revealing:Connect(function()
		holdMusic(false, MUSIC_FADE)
	end))
	table.insert(connections, screen.Done:Connect(function()
		holdMusic(false, MUSIC_FADE)
		cleanup()
	end))
	if screen.Beat ~= nil then
		table.insert(connections, screen.Beat:Connect(function(beat: string)
			local cue = SOUNDS[beat]
			if cue ~= nil and AudioController:HasCue(cue) then
				AudioController:Play(cue)
			end
		end))
	end
	table.insert(connections, InputController.DeviceChanged:Connect(sendTips))
	sendTips()
	task.spawn(function()
		while loading ~= nil and not loading.IsDone() do
			if lobbyReady() then
				loading.Finish("Lobby")
			end
			pollPictures()
			task.wait(POLL)
		end
		holdMusic(false, MUSIC_FADE)
	end)
end

function LoadingController:Inspect(): { [string]: any }
	return {
		Active = loading ~= nil,
		LobbyPresented = lobbyPresented,
		Screen = if loading ~= nil then loading.Inspect() else nil,
	}
end

return LoadingController
