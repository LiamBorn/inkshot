--!strict
--[[
	ArgType Text: free text (kick / ban reasons, announcements). Rest = true: it takes the rest of the
	typed line. Not filtered here; commands filter it with TextService.
	Owner: shared helper, admin panel 2026-10-08. CONTRACT.md §5.

	Options: Span (see below), MaxLength (characters; default 64, or 400 with Span).
	Without Span the wire value is one string of at most 64 bytes.
	With Options.Span = true (only on a command's LAST arg) the text may fill every remaining arg slot:
	  * Encode(value, def, slots?) returns a LIST of strings: the trimmed text cut into chunks of at most
	    64 bytes, never inside a UTF-8 character (each chunk is valid UTF-8 for the DebugCommand schema).
	    `slots` (optional) is how many arg slots are left; a text needing more chunks is refused.
	    The client appends the chunks to Args in order.
	  * The dispatcher joins the raw strings from the Span arg's slot onward, while they are strings, with
	    no separator (ArgWalk.span), and passes the joined text to Parse. A non-string (the Confirm
	    `true`) ends the span.
	Suggest: one row, the typed text (Dim with a Reason when Parse would refuse it); none while blank.
	Parse: a string (≤ 64 bytes, or ≤ MaxArgs × 64 with Span), valid UTF-8, no control characters,
	not blank, at most MaxLength characters. Parsed: the trimmed text.
]]

local Support = require(script.Parent.Support)

local SPAN_DEFAULT_LENGTH = 400

local function limits(def: any): (boolean, number, number)
	local options = Support.options(def)
	local span = options.Span == true
	local maxBytes = if span then Support.MaxArgs * Support.MaxBytes else Support.MaxBytes
	local default = if span then SPAN_DEFAULT_LENGTH else Support.MaxBytes
	local maxLength = if Support.isInteger(options.MaxLength) and options.MaxLength > 0 then options.MaxLength else default
	return span, maxBytes, maxLength
end

-- (ok, trimmed text | reason)
local function check(raw: any, def: any): (boolean, string)
	local _, maxBytes, maxLength = limits(def)
	if type(raw) ~= "string" then
		return false, "Type some text"
	end
	if #raw > maxBytes then
		return false, string.format("Text is too long (at most %d bytes)", maxBytes)
	end
	local length = utf8.len(raw)
	if length == nil then
		return false, "Text isn't valid UTF-8"
	end
	if string.find(raw, "%c") ~= nil then
		return false, "Text can't contain line breaks or control characters"
	end
	local text = Support.trim(raw)
	if text == "" then
		return false, "Type some text"
	end
	if (utf8.len(text) :: number) > maxLength then
		return false, string.format("Text is too long (at most %d characters)", maxLength)
	end
	return true, text
end

local Text: Support.ArgType = {
	Prompt = "text",
	Rest = true,
	Suggest = function(text: string, def: any, _env: any): { Support.Row }
		local typed = if type(text) == "string" then text else ""
		if Support.trim(typed) == "" then
			return {}
		end
		local ok, result = check(typed, def)
		if ok then
			return { { Label = result, Value = result } }
		end
		return { { Label = Support.trim(typed), Value = Support.trim(typed), Dim = true, Reason = result } }
	end,
	Encode = function(value: any, def: any, slots: number?): (any, string?)
		local ok, result = check(value, def)
		if not ok then
			return nil, result
		end
		local span = limits(def)
		if not span then
			return result
		end
		local chunks = Support.splitUtf8(result, Support.MaxBytes)
		if slots ~= nil and #chunks > slots then
			return nil, string.format("Text is too long for the %d slots left", slots)
		end
		return chunks
	end,
	Parse = function(raw: any, def: any, _env: any): (boolean, any)
		return check(raw, def)
	end,
}

return table.freeze(Text)
