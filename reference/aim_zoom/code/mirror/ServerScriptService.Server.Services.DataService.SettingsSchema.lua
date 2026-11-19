--!strict
--[[
	DataService/SettingsSchema — persisted Types/Player.PlayerSettings: defaults, ranges, request
	sanitising (RequestSaveSettings) and repair of stored values.

	Defaults and ranges follow INKWAVE (53b9aa3 DEFAULT_SETTINGS and the settings menu:
	sensitivity 0.2-3, FOV 65-100 default 82, master 0.8 / music 0.6 / sfx 0.85, shake 1, aim assist
	on). Requests: wrong types, NaN/inf or unknown enum values reject the whole request; numbers
	outside their range are clamped; missing fields keep their current value; unknown keys are
	ignored. The server always stamps its own Version.
	Owner: Chat 20. Defaults and ranges live in Shared/Config/SettingsConfig (shared with the client).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MathUtil = require(ReplicatedStorage.Shared.Utilities.MathUtil)
local PlayerTypes = require(ReplicatedStorage.Shared.Types.Player)
local Schema = require(ReplicatedStorage.Shared.Networking.Schema)
local SettingsConfig = require(ReplicatedStorage.Shared.Config.SettingsConfig)

type PlayerSettings = PlayerTypes.PlayerSettings

export type FieldSpec = SettingsConfig.FieldSpec

local SettingsSchema = {}

SettingsSchema.Version = SettingsConfig.Version

local FIELDS: { [string]: FieldSpec } = SettingsConfig.Fields

SettingsSchema.Fields = FIELDS

--[[
	Net validator for RequestSaveSettings (Net.Server.SetValidator), derived from FIELDS: every field
	optional (partial saves allowed), numbers finite, enums known, unknown keys rejected. Ranges are
	not enforced here: out-of-range numbers are clamped by `sanitize`, as the brief requires.
]]
local requestShape: { [string]: Schema.Validator } = {
	Version = Schema.optional(Schema.number({ integer = true, min = 0, max = 1000000 })),
}
for key, spec in FIELDS do
	if spec.Kind == "number" then
		requestShape[key] = Schema.optional(Schema.number())
	elseif spec.Kind == "boolean" then
		requestShape[key] = Schema.optional(Schema.boolean())
	else
		requestShape[key] = Schema.optional(Schema.string({ oneOf = spec.Values, maxLength = 16 }))
	end
end
SettingsSchema.validateRequest = Schema.table(requestShape)

local function clampNumber(spec: FieldSpec, value: number): number
	local low = spec.Min or -math.huge
	local high = spec.Max or math.huge
	return math.clamp(value, low, high)
end

-- Returns (ok, normalisedValue, reason). Numbers are clamped; anything else must match exactly.
local function normalise(spec: FieldSpec, value: any): (boolean, any, string?)
	if spec.Kind == "number" then
		if not MathUtil.isFinite(value) then
			return false, nil, if type(value) == "number" then "non-finite number" else "expected a number"
		end
		return true, clampNumber(spec, value), nil
	elseif spec.Kind == "boolean" then
		if type(value) ~= "boolean" then
			return false, nil, "expected a boolean"
		end
		return true, value, nil
	else
		local values: { string } = spec.Values or {}
		if type(value) ~= "string" or table.find(values, value) == nil then
			return false, nil, "unknown value"
		end
		return true, value, nil
	end
end

-- A fresh default settings table.
function SettingsSchema.defaults(): PlayerSettings
	local result: { [string]: any } = { Version = SettingsSchema.Version }
	for key, spec in FIELDS do
		result[key] = spec.Default
	end
	return (result :: any) :: PlayerSettings
end

--[[
	Repairs stored settings: every known field that is missing or invalid gets its default, numbers are
	clamped, unknown fields are dropped. Returns the repaired copy and the list of repaired keys.
]]
function SettingsSchema.reconcile(stored: any): (PlayerSettings, { string })
	local repaired: { string } = {}
	local source: { [string]: any } = if type(stored) == "table" then stored else {}
	if type(stored) ~= "table" then
		table.insert(repaired, "Settings")
	end
	local result: { [string]: any } = { Version = SettingsSchema.Version }
	for key, spec in FIELDS do
		local value = source[key]
		local ok, normalised = normalise(spec, value)
		if ok then
			result[key] = normalised
			if normalised ~= value then
				table.insert(repaired, key)
			end
		else
			result[key] = spec.Default
			if value ~= nil then
				table.insert(repaired, key)
			end
		end
	end
	table.sort(repaired)
	return (result :: any) :: PlayerSettings, repaired
end

--[[
	Validates a client RequestSaveSettings payload against the player's current settings.
	Returns the new settings (a fresh table) or nil and a reason. Never trusts the payload's Version.
]]
function SettingsSchema.sanitize(payload: any, current: PlayerSettings): (PlayerSettings?, string?)
	if type(payload) ~= "table" then
		return nil, "payload is not a table"
	end
	local base, _ = SettingsSchema.reconcile(current)
	local result = (base :: any) :: { [string]: any }
	for key, spec in FIELDS do
		local value = payload[key]
		if value ~= nil then
			local ok, normalised, reason = normalise(spec, value)
			if not ok then
				return nil, string.format("%s: %s", key, reason or "invalid")
			end
			result[key] = normalised
		end
	end
	result.Version = SettingsSchema.Version
	return (result :: any) :: PlayerSettings, nil
end

-- True when every known field is present and valid (used by profile validation).
function SettingsSchema.isValid(settings: any): (boolean, string?)
	if type(settings) ~= "table" then
		return false, "Settings is not a table"
	end
	for key, spec in FIELDS do
		local ok, normalised, reason = normalise(spec, settings[key])
		if not ok then
			return false, string.format("Settings.%s: %s", key, reason or "invalid")
		end
		if normalised ~= settings[key] then
			return false, string.format("Settings.%s: out of range", key)
		end
	end
	if settings.Version ~= SettingsSchema.Version then
		return false, "Settings.Version mismatch"
	end
	return true, nil
end

return SettingsSchema
