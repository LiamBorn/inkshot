--!strict
--[[
	Immutable — deep-freeze helper for configuration and contract tables.

	Frozen tables raise an error on write, so accidental runtime mutation of shared config is caught
	immediately instead of silently desynchronising server and client.
	Owner: Chat 00 (Core).
]]

local Immutable = {}

--[[
	Freezes `value` and every table reachable through its values (keys are not traversed).
	Already-frozen tables are skipped, so shared sub-tables and cycles are safe.
	Returns `value` for convenient `return Immutable.deepFreeze({ ... })`.
]]
function Immutable.deepFreeze<T>(value: T): T
	if type(value) == "table" and not table.isfrozen(value :: any) then
		table.freeze(value :: any)
		for _, child in value :: any do
			Immutable.deepFreeze(child)
		end
	end
	return value
end

return Immutable
