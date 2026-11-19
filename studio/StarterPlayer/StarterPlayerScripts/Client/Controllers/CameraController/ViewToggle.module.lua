--!strict
--[[
	ViewToggle — the first / third person key (2026-11-03, FPS template port; user: "Users will be able to switch from
	3rd person to 1st person shooting"; reference/fps_template/CHANGES.md).

	The KeyBinds row "CameraView" (default P, rebindable on SETTINGS > CONTROLS) flips the CameraView setting
	(SettingsController:Set, saved with the profile like the SETTINGS row) while playing: InputController context
	"Gameplay", the press not taken by a text box or the Roblox menu. CameraController/FirstPerson eases between the
	views; Super Jumps, emotes and the lobby still show the third person whatever the setting (squid form, swimming and
	wall swimming stay first person since 2026-11-03: CameraConfig.FirstPerson.SquidFirstPerson).
	Pads and touch screens switch it in SETTINGS > CONTROLS > CAMERA VIEW (no free pad button; no new HUD button).
	Pure part: ViewToggle.nextView(view), ViewToggle.wants(input, processed, context, matches) for specs.
	(2026-11-06, user bug: "Remove the 3rd person entirely from the gameplay"; reference/bugfix_2026-11-06/fp_only)
	ViewToggle.locked(): while CameraConfig.FirstPerson.ForceInMatch the key does nothing (matches are first person
	only; the setting is not written, and SETTINGS no longer lists the row or the key).
	Owner: FPS template port (2026-11-03).
]]

local UserInputService = game:GetService("UserInputService")

local CameraConfig = require(game:GetService("ReplicatedStorage").Shared.Config.CameraConfig)

local ViewToggle = {}

ViewToggle.Action = "CameraView" -- the KeyBinds row id

export type Options = {
	GetView: (() -> any)?, -- default: SettingsController:GetValue of the CameraView setting
	SetView: ((view: string) -> ())?, -- default: SettingsController:Set (saved with the profile)
	GetContext: (() -> string)?, -- default: InputController:GetContext()
	Matches: ((input: InputObject) -> boolean)?, -- default: KeyBinds.Matches("CameraView", input)
	Toggled: ((view: string) -> ())?, -- after a switch (DevBridges / logs)
}

local SETTING = "CameraView"

-- The controllers, reached at run time (CameraController's own Dependencies load them first).
local function controller(name: string): any
	return require((script.Parent :: Instance).Parent:FindFirstChild(name) :: ModuleScript) :: any
end

local function defaultGetView(): any
	return controller("SettingsController"):GetValue(SETTING)
end

local function defaultSetView(view: string)
	controller("SettingsController"):Set(SETTING, view)
end

local function defaultGetContext(): string
	return controller("InputController"):GetContext()
end

-- The other view: "Third" <-> "First" (anything else counts as third person).
function ViewToggle.nextView(view: any): string
	return if view == "First" then "Third" else "First"
end

-- (2026-11-06) True while the key is off: every match is first person (CameraConfig.FirstPerson.ForceInMatch).
function ViewToggle.locked(): boolean
	return CameraConfig.FirstPerson.ForceInMatch == true
end

-- True when a key press should switch the view.
function ViewToggle.wants(processed: boolean, context: string, matches: boolean): boolean
	return not processed and matches and context == "Gameplay"
end

local function defaultMatches(input: InputObject): boolean
	local ok, keyBinds = pcall(function(): any
		return require(game:GetService("ReplicatedStorage").Shared.Input.KeyBinds) :: any
	end)
	if ok and type(keyBinds) == "table" and keyBinds.ById ~= nil and keyBinds.ById[ViewToggle.Action] ~= nil then
		return keyBinds.Matches(ViewToggle.Action, input)
	end
	return input.KeyCode == Enum.KeyCode.P
end

-- Listens for the key; returns the cleanup.
function ViewToggle.start(options: Options?): () -> ()
	local given: Options = options or {}
	local matches = given.Matches or defaultMatches
	local getView = given.GetView or defaultGetView
	local setView = given.SetView or defaultSetView
	local getContext = given.GetContext or defaultGetContext
	local connection = UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if input.UserInputType ~= Enum.UserInputType.Keyboard and input.UserInputType.Name:sub(1, 11) ~= "MouseButton" then
			return
		end
		if ViewToggle.locked() or not ViewToggle.wants(processed, getContext(), matches(input)) then
			return
		end
		local view = ViewToggle.nextView(getView())
		setView(view)
		local options = given
		local toggled = options.Toggled
		if toggled ~= nil then
			toggled(view)
		end
	end)
	return function()
		connection:Disconnect()
	end
end

return table.freeze(ViewToggle)
