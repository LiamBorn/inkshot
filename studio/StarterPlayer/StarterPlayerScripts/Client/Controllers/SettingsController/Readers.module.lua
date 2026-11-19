--!strict
--[[
	SettingsController.Readers — nil-safe reads of the local player's settings for the systems that follow the NewInkShot
	Settings rows (2026-11-18, NewInkShot Settings build, systems helper; reference/settings_newinkshot/build/systems/
	CHANGES.md). GameplayScreen, InspectVignette, ScreenFx, EnemyBars, CombatTextScreen, MatchHud, LobbyWalk and
	TitleController ask here, so each of them:
	  * follows the player's real settings only in a running client (SettingsController: GetValue + Changed);
	  * reads the field's SettingsConfig default (today's game) in Edit mode (specs, previews), on the server, or when
	    SettingsController can't be loaded;
	  * reads `fallback` (today's game too) for a key SettingsConfig doesn't have (the fields rolled back);
	  * can be pinned by a spec or a preview: Readers.override(key, value) (nil unpins; clearOverrides() unpins all).

		Readers.value(key, fallback): any              the setting now
		Readers.flag(key, fallback): boolean           a boolean setting (anything else reads as `fallback`)
		Readers.changed(key, callback) -> { Disconnect }   callback(value) after the setting changes (the live
		                                               SettingsController's Changed, and overrides)
		Readers.vignetteScale(): number                1, or REDUCED_VIGNETTE_SCALE while ReducedVignettes is on
		Readers.REDUCED_VIGNETTE_SCALE                 0.4: REDUCED VIGNETTES draws every screen-edge vignette at 40 % of
		                                               its opacity (InspectVignette, the low-health edges, the enemy-ink
		                                               border, ScreenFx's kill-confirm edge flash)
		Readers.override(key, value?)   Readers.clearOverrides()   Readers.overrides(): { [key]: value } (specs)
	A private helper of SettingsController (the Loader only boots Controllers' direct children). Requiring has no side
	effects; nothing yields.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local SettingsConfig = require(ReplicatedStorage.Shared.Config.SettingsConfig)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)

export type Connection = { Disconnect: (self: any) -> () }

local Readers = {}

-- REDUCED VIGNETTES: the share of each screen-edge vignette's opacity left while the setting is on (1 = today's look)
Readers.REDUCED_VIGNETTE_SCALE = 0.4

local pinned: { [string]: any } = {}
local pinChanged = Signal.new()
local controller: any = nil
local looked = false

-- The client's SettingsController in a running game (nil in Edit mode, on the server, or when it can't be loaded).
local function live(): any
	if looked then
		return controller
	end
	if not RunService:IsRunning() or not RunService:IsClient() then
		return nil
	end
	looked = true
	local parent = script.Parent
	if parent ~= nil and parent:IsA("ModuleScript") then
		local ok, found = pcall(function(): any
			return require(parent :: any)
		end)
		if ok and type(found) == "table" and type(found.GetValue) == "function" then
			controller = found
		end
	end
	return controller
end

local function fieldOf(key: string): any
	local fields: any = SettingsConfig.Fields
	local spec = if type(fields) == "table" then fields[key] else nil
	return if type(spec) == "table" then spec else nil
end

-- The setting `key` now: a pinned value, else the live player's, else its SettingsConfig default; `fallback` when
-- SettingsConfig has no such field.
function Readers.value(key: string, fallback: any): any
	local value = pinned[key]
	if value ~= nil then
		return value
	end
	local spec = fieldOf(key)
	if spec == nil then
		return fallback
	end
	local settings = live()
	if settings ~= nil then
		local ok, current = pcall(settings.GetValue, settings, key)
		if ok and current ~= nil then
			return current
		end
	end
	return if spec.Default ~= nil then spec.Default else fallback
end

-- A boolean setting; anything that isn't a boolean reads as `fallback`.
function Readers.flag(key: string, fallback: boolean): boolean
	local value = Readers.value(key, fallback)
	return if type(value) == "boolean" then value else fallback
end

-- REDUCED VIGNETTES: the factor every screen-edge vignette's opacity is drawn with.
function Readers.vignetteScale(): number
	return if Readers.flag("ReducedVignettes", false) then Readers.REDUCED_VIGNETTE_SCALE else 1
end

-- (specs, previews) Pins `key` to `value` for every reader of this module (nil unpins it).
function Readers.override(key: string, value: any)
	if pinned[key] == value then
		return
	end
	pinned[key] = value
	pinChanged:Fire(key)
end

function Readers.clearOverrides()
	for key in table.clone(pinned) do
		Readers.override(key, nil)
	end
end

function Readers.overrides(): { [string]: any }
	return table.clone(pinned)
end

-- callback(value) after `key` changes: a pin, or the live player's setting (while no pin holds it).
function Readers.changed(key: string, callback: (value: any) -> ()): Connection
	local connections: { any } = {}
	table.insert(connections, pinChanged:Connect(function(changedKey: string)
		if changedKey == key then
			callback(Readers.value(key, nil))
		end
	end))
	local settings = live()
	local signal = if settings ~= nil then settings.Changed else nil
	if signal ~= nil then
		local ok, connection = pcall(function(): any
			return signal:Connect(function(changedKey: any)
				if changedKey == key and pinned[key] == nil then
					callback(Readers.value(key, nil))
				end
			end)
		end)
		if ok and connection ~= nil then
			table.insert(connections, connection)
		end
	end
	return {
		Disconnect = function(_self: any)
			for _, connection in connections do
				pcall(function()
					connection:Disconnect()
				end)
			end
			table.clear(connections)
		end,
	}
end

return table.freeze(Readers)
