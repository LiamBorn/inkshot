--!strict
--[[
	SettingsBinding — binds the SETTINGS rows to a settings source (SettingsController in the game,
	a fake in specs). The UI never writes settings itself: every edit goes through
	source:Set(key, value) (validation, clamping, Changed, debounced RequestSaveSettings — the
	existing save path), and the rows follow source.Changed, so a PlayerDataSync from the server or
	another screen updates the menu live.

	Values are snapped to the row's step before they are sent (a slider never sends 0.8734). A Set
	that raises (unknown key, wrong type) is caught and reported through the returned boolean.
	(2026-10-11, additive) ResetGroup(groupId, shown?) resets only the rows `shown` accepts: the screens pass
	SettingsLayout.isRowShown, so a reset never touches a row the player cannot see (Aim assist on mouse and
	keyboard, Camera view outside Studio).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CoreTypes = require(ReplicatedStorage.Shared.Types.Core)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local SettingsLayout = require(script.Parent.SettingsLayout)

type Row = SettingsLayout.Row
type Group = SettingsLayout.Group

export type Source = {
	GetValue: (self: any, key: string) -> any,
	Set: (self: any, key: string, value: any) -> (),
	Changed: CoreTypes.Signal<string, any>,
}

export type Binding = {
	Groups: { Group },
	RowChanged: CoreTypes.Signal<string, any>,
	Value: (self: Binding, key: string) -> any,
	Text: (self: Binding, key: string) -> string,
	SetValue: (self: Binding, key: string, value: any) -> boolean,
	SetFraction: (self: Binding, key: string, fraction: number) -> boolean,
	Nudge: (self: Binding, key: string, direction: number) -> boolean,
	Toggle: (self: Binding, key: string) -> boolean,
	Cycle: (self: Binding, key: string, direction: number) -> boolean,
	ResetGroup: (self: Binding, groupId: string, shown: ((row: Row) -> boolean)?) -> number,
	IsDefault: (self: Binding, key: string) -> boolean,
	Refresh: (self: Binding) -> (),
	Flush: (self: Binding) -> boolean, -- (2026-11-12, audit client_ui_hud#24)
	Destroy: (self: Binding) -> (),
	_source: Source,
	_rows: { [string]: Row },
	_values: { [string]: any },
	_connection: CoreTypes.Connection?,
}

local SettingsBinding = {}

local function read(source: Source, key: string): (boolean, any)
	return pcall(function()
		return source:GetValue(key)
	end)
end

local function sanitize(row: Row, value: any): (boolean, any)
	if row.Kind == "Slider" then
		if type(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then
			return false, nil
		end
		return true, SettingsLayout.snap(row, value)
	elseif row.Kind == "Toggle" then
		if type(value) ~= "boolean" then
			return false, nil
		end
		return true, value
	end
	local values = row.Values or {}
	if type(value) ~= "string" or table.find(values, value) == nil then
		return false, nil
	end
	return true, value
end

local function setValue(self: Binding, key: string, value: any): boolean
	local row = self._rows[key]
	if row == nil then
		return false
	end
	local ok, clean = sanitize(row, value)
	if not ok then
		return false
	end
	local source = self._source
	local sent = pcall(function()
		source:Set(key, clean)
	end)
	if not sent then
		return false
	end
	-- Read back what the source kept (it may clamp further); Changed normally did this already.
	local readOk, stored = read(source, key)
	local current = if readOk then stored else clean
	if self._values[key] ~= current then
		self._values[key] = current
		self.RowChanged:Fire(key, current)
	end
	return true
end

function SettingsBinding.new(source: Source, groups: { Group }?): Binding
	local rows: { [string]: Row } = {}
	local values: { [string]: any } = {}
	local useGroups = groups or SettingsLayout.Groups
	for _, group in useGroups do
		for _, row in group.Rows do
			rows[row.Key] = row
			local ok, value = read(source, row.Key)
			values[row.Key] = if ok and value ~= nil then value else row.Default
		end
	end

	local binding: Binding
	binding = {
		Groups = useGroups,
		RowChanged = Signal.new() :: CoreTypes.Signal<string, any>,
		Value = function(self: Binding, key: string): any
			return self._values[key]
		end,
		Text = function(self: Binding, key: string): string
			local row = self._rows[key]
			if row == nil then
				return ""
			end
			return SettingsLayout.format(row, self._values[key])
		end,
		SetValue = setValue,
		SetFraction = function(self: Binding, key: string, fraction: number): boolean
			local row = self._rows[key]
			if row == nil or row.Kind ~= "Slider" then
				return false
			end
			return setValue(self, key, SettingsLayout.valueAt(row, fraction))
		end,
		Nudge = function(self: Binding, key: string, direction: number): boolean
			local row = self._rows[key]
			if row == nil then
				return false
			end
			if row.Kind == "Slider" then
				local current = self._values[key]
				return setValue(self, key, SettingsLayout.nudge(row, if type(current) == "number" then current else row.Default, direction))
			elseif row.Kind == "Choice" then
				return setValue(self, key, SettingsLayout.cycle(row, tostring(self._values[key]), direction))
			end
			return setValue(self, key, not (self._values[key] == true))
		end,
		Toggle = function(self: Binding, key: string): boolean
			local row = self._rows[key]
			if row == nil or row.Kind ~= "Toggle" then
				return false
			end
			return setValue(self, key, not (self._values[key] == true))
		end,
		Cycle = function(self: Binding, key: string, direction: number): boolean
			local row = self._rows[key]
			if row == nil or row.Kind ~= "Choice" then
				return false
			end
			return setValue(self, key, SettingsLayout.cycle(row, tostring(self._values[key]), direction))
		end,
		ResetGroup = function(self: Binding, groupId: string, shown: ((row: Row) -> boolean)?): number
			local count = 0
			for _, group in self.Groups do
				if group.Id == groupId then
					for _, row in group.Rows do
						if shown ~= nil and not shown(row) then
							continue -- (2026-10-11) a row the screen does not list keeps its value
						end
						if self._values[row.Key] ~= row.Default and setValue(self, row.Key, row.Default) then
							count += 1
						end
					end
				end
			end
			return count
		end,
		IsDefault = function(self: Binding, key: string): boolean
			local row = self._rows[key]
			return row ~= nil and self._values[key] == row.Default
		end,
		Refresh = function(self: Binding)
			for key in self._rows do
				local ok, value = read(self._source, key)
				if ok and value ~= nil and self._values[key] ~= value then
					self._values[key] = value
					self.RowChanged:Fire(key, value)
				end
			end
		end,
		-- (2026-11-12, audit client_ui_hud#24) asks the source (SettingsController) to send its pending save now, when it has
		-- Flush; true = a save went out (it otherwise goes 1 s after the last change)
		Flush = function(self: Binding): boolean
			local source: any = self._source
			local flush = if type(source) == "table" then source.Flush else nil
			if type(flush) ~= "function" then
				return false
			end
			local ok, sent = pcall(flush, source)
			return ok and sent == true
		end,
		Destroy = function(self: Binding)
			local connection = self._connection
			self._connection = nil
			if connection ~= nil then
				connection:Disconnect()
			end
			self.RowChanged:Destroy()
		end,
		_source = source,
		_rows = rows,
		_values = values,
		_connection = nil,
	}

	binding._connection = source.Changed:Connect(function(key: string, value: any)
		if rows[key] ~= nil and values[key] ~= value then
			values[key] = value
			binding.RowChanged:Fire(key, value)
		end
	end)
	return binding
end

return table.freeze(SettingsBinding)
