--!strict
--[[
	SettingsSchema — client-side validation of Types/Player.PlayerSettings over the shared
	Shared/Config/SettingsConfig (the single source of defaults and ranges, also used by the server's
	DataService). Pure functions; unit-tested by Tests/InputCamera/Settings.spec.
	Owner: Chat 02 (private helper of SettingsController).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MathUtil = require(ReplicatedStorage.Shared.Utilities.MathUtil)
local PlayerTypes = require(ReplicatedStorage.Shared.Types.Player)
local SettingsConfig = require(ReplicatedStorage.Shared.Config.SettingsConfig)

type PlayerSettings = PlayerTypes.PlayerSettings

export type FieldSpec = SettingsConfig.FieldSpec

local VERSION_KEY = "Version"

local FIELDS: { [string]: FieldSpec } = SettingsConfig.Fields

-- Every PlayerSettings key (the fields plus the read-only Version), sorted.
local KEYS: { string } = { VERSION_KEY }
for key in FIELDS do
	table.insert(KEYS, key)
end
table.sort(KEYS)

local SettingsSchema = {
	Version = SettingsConfig.Version,
	Fields = FIELDS,
	Keys = table.freeze(KEYS),
}

-- A fresh, fully populated settings table with every default.
function SettingsSchema.defaults(): PlayerSettings
	local settings: { [string]: any } = { [VERSION_KEY] = SettingsConfig.Version }
	for key, spec in FIELDS do
		settings[key] = spec.Default
	end
	return settings :: any
end

function SettingsSchema.isKey(key: any): boolean
	return type(key) == "string" and (key == VERSION_KEY or FIELDS[key] ~= nil)
end

--[[
	Validates one value for `key`. Returns (true, sanitizedValue) with numbers clamped into range,
	or (false, nil, reason) for unknown or read-only keys, wrong types, non-finite numbers and unknown
	enum values (the same rules as the server's DataService/SettingsSchema).
]]
function SettingsSchema.sanitizeValue(key: string, value: any): (boolean, any, string?)
	if key == VERSION_KEY then
		return false, nil, "read-only setting"
	end
	local spec = FIELDS[key]
	if spec == nil then
		return false, nil, "unknown setting"
	end
	if spec.Kind == "number" then
		if not MathUtil.isFinite(value) then
			return false, nil, "expected a finite number"
		end
		return true, MathUtil.clamp(value, spec.Min or -math.huge, spec.Max or math.huge), nil
	elseif spec.Kind == "boolean" then
		if type(value) ~= "boolean" then
			return false, nil, "expected a boolean"
		end
		return true, value, nil
	end
	local values: { string } = spec.Values or {}
	if type(value) ~= "string" or table.find(values, value) == nil then
		return false, nil, "expected one of " .. table.concat(values, ", ")
	end
	return true, value, nil
end

return SettingsSchema
