--!strict
--[[
	SettingsController — the local player's settings (Types/Player.PlayerSettings): defaults and
	ranges from Shared/Config/SettingsConfig, validation/clamping, a change signal and persistence
	through DataService (Chat 20).

	Public API (CONTRACTS §7):
		Changed: Signal<(key: string, value: any)>   fires once per key whose value actually changed
		:Get(): PlayerSettings                       a copy; mutate it freely
		:GetValue(key): any                          errors on unknown keys
		:Set(key, value)                             validates, clamps numbers into range, fires Changed,
		                                             then persists (debounced RequestSaveSettings)
		:Flush(): boolean                            (audit 2026-11-12) sends a pending debounced save now
		:ApplyProfileSettings(settings)              lenient bulk apply (invalid/missing fields keep their
		                                             value); fires Changed per changed key

	Persistence: every PlayerDataSync from the server applies the profile's Settings, except keys the
	player changed locally that have not been sent yet (they win and are sent). Local edits are sent
	as one full RequestSaveSettings (known keys only) SAVE_DEBOUNCE seconds after the last change, and
	only once the profile has arrived (DataService ignores saves before the profile is loaded).
	(audit 2026-11-12, client_gameplay#37) For SENT_GRACE s after a save, a sync that still carries an older value of a
	key that save sent is ignored for that key (a sync the server sent before it handled the save); the server's own
	value for it is taken once it matches what was sent or the grace is over.
	Owner: Chat 02.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CoreTypes = require(ReplicatedStorage.Shared.Types.Core)
local Maid = require(ReplicatedStorage.Shared.Utilities.Maid)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local PlayerTypes = require(ReplicatedStorage.Shared.Types.Player)
local SettingsSchema = require(script.SettingsSchema)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)

type PlayerSettings = PlayerTypes.PlayerSettings

-- RequestSaveSettings is rate limited to 1/s (burst 3): one save per second of editing is plenty.
local SAVE_DEBOUNCE = 1
-- (audit 2026-11-12, client_gameplay#37) how long a sent value outranks a differing value in a sync
local SENT_GRACE = 3

local current: { [string]: any } = SettingsSchema.defaults() :: any
local unsent: { [string]: boolean } = {} -- local edits not yet sent to the server
local sent: { [string]: { Value: any, At: number } } = {} -- (audit 2026-11-12) local edits sent, not yet echoed back
local hasProfile = false
local connected = false
local saveThread: thread? = nil
local maid = Maid.new()

local SettingsController = {
	Name = "SettingsController",
	Dependencies = {} :: { string },
	Changed = Signal.new() :: CoreTypes.Signal<string, any>,
}

local function store(key: string, value: any): boolean
	if current[key] == value then
		return false
	end
	current[key] = value
	SettingsController.Changed:Fire(key, value)
	return true
end

local function flushSave()
	saveThread = nil
	if not connected or not hasProfile or next(unsent) == nil then
		return
	end
	local t = os.clock()
	for key in unsent do
		sent[key] = { Value = current[key], At = t }
	end
	table.clear(unsent)
	local payload: { [string]: any } = {}
	for _, key in SettingsSchema.Keys do
		payload[key] = current[key]
	end
	Net.Client.Fire("RequestSaveSettings", payload)
end

local function scheduleSave()
	if saveThread ~= nil or not connected or not hasProfile then
		return
	end
	saveThread = task.delay(SAVE_DEBOUNCE, flushSave)
end

local function onPlayerDataSync(view: any)
	if type(view) ~= "table" or type(view.Settings) ~= "table" then
		return
	end
	hasProfile = true
	local incoming: { [string]: any } = {}
	local t = os.clock()
	for key, value in view.Settings do
		if type(key) == "string" and not unsent[key] then
			local mine = sent[key]
			if mine ~= nil then
				if value ~= mine.Value and t - mine.At < SENT_GRACE then
					continue -- (audit 2026-11-12) a sync from before our save: our value stays
				end
				sent[key] = nil
			end
			incoming[key] = value
		end
	end
	SettingsController:ApplyProfileSettings(incoming :: any)
	if next(unsent) ~= nil then
		scheduleSave()
	end
end

function SettingsController:Init()
	maid:Add(Net.Client.On("PlayerDataSync", onPlayerDataSync))
	maid:Add(function()
		local pending = saveThread
		saveThread = nil
		if pending ~= nil then
			task.cancel(pending)
		end
	end)
	connected = true
end

function SettingsController:Start() end

function SettingsController:Get(): PlayerSettings
	return table.clone(current) :: any
end

function SettingsController:GetValue(key: string): any
	if not SettingsSchema.isKey(key) then
		error(string.format("SettingsController:GetValue: unknown setting %s", tostring(key)), 2)
	end
	return current[key]
end

function SettingsController:Set(key: string, value: any)
	if type(key) ~= "string" then
		error(string.format("SettingsController:Set: key must be a string (got %s)", typeof(key)), 2)
	end
	local ok, sanitized, reason = SettingsSchema.sanitizeValue(key, value)
	if not ok then
		error(string.format("SettingsController:Set: %s: %s (got %s)", key, tostring(reason), tostring(value)), 2)
	end
	if store(key, sanitized) then
		unsent[key] = true
		scheduleSave()
	end
end

function SettingsController:ApplyProfileSettings(settings: PlayerSettings)
	if type(settings) ~= "table" then
		error(string.format("SettingsController:ApplyProfileSettings: settings must be a table (got %s)", typeof(settings)), 2)
	end
	local incoming = settings :: any
	for _, key in SettingsSchema.Keys do
		local value = incoming[key]
		if value ~= nil then
			local ok, sanitized = SettingsSchema.sanitizeValue(key, value)
			if ok then
				unsent[key] = nil
				store(key, sanitized)
			end
		end
	end
end

-- (audit 2026-11-12, client_ui_hud#24 / client_gameplay#52) Sends a pending debounced save now (the Settings panel's
-- SAVE, before a leave). true = a RequestSaveSettings went out.
function SettingsController:Flush(): boolean
	local pending = saveThread
	if pending ~= nil then
		saveThread = nil
		task.cancel(pending)
	end
	if not connected or not hasProfile or next(unsent) == nil then
		return false
	end
	flushSave()
	return true
end

return SettingsController
