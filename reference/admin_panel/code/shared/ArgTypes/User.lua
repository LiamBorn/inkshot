--!strict
--[[
	ArgType User: any Roblox user by username or UserId, online or not (unban). Resolved later by the
	command (Players:GetUserIdFromNameAsync).
	Owner: shared helper, admin panel 2026-10-08. CONTRACT.md §5.

	Wire / parsed: the trimmed string. Parse accepts a UserId (1-15 digits, no leading zero) or a valid
	username (3-20 letters, digits and underscores; at most one underscore, not first or last).
	Suggest: the typed text (Dim with a Reason when Parse would refuse it).
]]

local Support = require(script.Parent.Support)

local function check(raw: any): (boolean, string)
	if type(raw) ~= "string" then
		return false, "Type a username or a UserId"
	end
	local text = Support.trim(raw)
	if string.match(text, "^[1-9]%d*$") ~= nil and #text <= 15 then
		return true, text
	end
	local length = #text
	local _, underscores = string.gsub(text, "_", "")
	if
		length >= 3
		and length <= 20
		and string.match(text, "^[%w_]+$") ~= nil
		and underscores <= 1
		and string.sub(text, 1, 1) ~= "_"
		and string.sub(text, -1) ~= "_"
	then
		return true, text
	end
	return false, "Type a username or a UserId"
end

local User: Support.ArgType = {
	Prompt = "user",
	Rest = false,
	Suggest = function(text: string, _def: any, _env: any): { Support.Row }
		local typed = if type(text) == "string" then Support.trim(text) else ""
		if typed == "" then
			return {}
		end
		local ok, result = check(typed)
		if ok then
			return { { Label = result, Value = result } }
		end
		return { { Label = typed, Value = typed, Dim = true, Reason = result } }
	end,
	Encode = function(value: any, _def: any, _slots: number?): (any, string?)
		local ok, result = check(value)
		if not ok then
			return nil, result
		end
		return result
	end,
	Parse = function(raw: any, _def: any, _env: any): (boolean, any)
		if not Support.isWireString(raw) then
			return false, "Type a username or a UserId"
		end
		return check(raw)
	end,
}

return table.freeze(User)
