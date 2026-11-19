--!strict
--[[
	ArgType Confirm: the yes / no last prompt of a `Confirm = true` command.
	Owner: shared helper, admin panel 2026-10-08. CONTRACT.md §5.

	Wire: a boolean. Parse accepts only `true` (false = "Cancelled"; anything else is refused).
	Suggest: yes (true), no (false). Encode also takes "yes" / "y" / "true" and "no" / "n" / "false".
]]

local Support = require(script.Parent.Support)

local YES: { [string]: boolean } = { yes = true, y = true, ["true"] = true, confirm = true }
local NO: { [string]: boolean } = { no = true, n = true, ["false"] = true, cancel = true }

local Confirm: Support.ArgType = {
	Prompt = "confirm",
	Rest = false,
	Suggest = function(_text: string, _def: any, _env: any): { Support.Row }
		return {
			{ Label = "yes", Value = true, Aliases = { "y", "confirm" } },
			{ Label = "no", Value = false, Aliases = { "n", "cancel" } },
		}
	end,
	Encode = function(value: any, _def: any, _slots: number?): (any, string?)
		if type(value) == "boolean" then
			return value
		end
		if type(value) == "string" then
			local word = string.lower(Support.trim(value))
			if YES[word] then
				return true
			elseif NO[word] then
				return false
			end
		end
		return nil, "Pick yes or no"
	end,
	Parse = function(raw: any, _def: any, _env: any): (boolean, any)
		if raw == true then
			return true, true
		end
		if raw == false then
			return false, "Cancelled"
		end
		return false, "Pick yes or no"
	end,
}

return table.freeze(Confirm)
