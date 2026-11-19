--!strict
--[[
	ArgType Choice: one of the command's fixed options.
	Owner: shared helper, admin panel 2026-10-08. CONTRACT.md §5.

	Options: Choices ({ string }, required). Wire: the choice string. Parsed: the same string.
	Encode matches case-insensitively and sends the exact spelling; Parse accepts the exact spelling only.
]]

local Support = require(script.Parent.Support)

local function choices(def: any): { string }
	local list = Support.options(def).Choices
	local out: { string } = {}
	if type(list) == "table" then
		for _, choice in list do
			if type(choice) == "string" then
				table.insert(out, choice)
			end
		end
	end
	return out
end

local function pickText(list: { string }): string
	return "Pick one of: " .. table.concat(list, ", ")
end

local Choice: Support.ArgType = {
	Prompt = "choice",
	Rest = false,
	Suggest = function(_text: string, def: any, _env: any): { Support.Row }
		local rows: { Support.Row } = {}
		for _, choice in choices(def) do
			table.insert(rows, { Label = choice, Value = choice })
		end
		return rows
	end,
	Encode = function(value: any, def: any, _slots: number?): (any, string?)
		local list = choices(def)
		if type(value) == "string" then
			local wanted = string.lower(Support.trim(value))
			for _, choice in list do
				if string.lower(choice) == wanted then
					return choice
				end
			end
		end
		return nil, pickText(list)
	end,
	Parse = function(raw: any, def: any, _env: any): (boolean, any)
		local list = choices(def)
		if #list == 0 then
			return false, "This prompt has no choices"
		end
		if type(raw) == "string" and table.find(list, raw) ~= nil then
			return true, raw
		end
		return false, pickText(list)
	end,
}

return table.freeze(Choice)
