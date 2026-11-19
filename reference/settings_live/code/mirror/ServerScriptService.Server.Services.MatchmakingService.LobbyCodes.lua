--!strict
--[[
	LobbyCodes — custom lobby room codes: generation, normalisation and validation.

	Codes are QueueConfig.Custom.CodeLength (5) characters from the 28-character alphabet
	BCEFGHJKLMNPQRTUVXYZ23456789 (no O/0, I/1, W/A/S/D; INKWAVE session.js), i.e. 28^5 ≈ 17.2 M codes.
	Generation draws with the given Random and retries on collisions; players may type codes in
	lower case or with spaces/dashes, Normalize() canonicalises them.
	Owner: Chat 21.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)

local LobbyCodes = {}

local MAX_INPUT_LENGTH = 32

export type Options = {
	Alphabet: string?,
	Length: number?,
	Attempts: number?,
}

local function resolve(options: Options?): (string, number, number)
	local custom = QueueConfig.Custom
	local alphabet = if options and options.Alphabet then options.Alphabet else custom.CodeAlphabet
	local length = if options and options.Length then options.Length else custom.CodeLength
	local attempts = if options and options.Attempts then options.Attempts else custom.CodeAttempts
	return alphabet, length, attempts
end

--[[
	Draws codes until `isTaken(code)` is false. Returns nil after `Attempts` collisions (only
	possible when the code space is nearly exhausted).
]]
function LobbyCodes.Generate(rng: Random, isTaken: (code: string) -> boolean, options: Options?): string?
	local alphabet, length, attempts = resolve(options)
	local size = #alphabet
	for _ = 1, attempts do
		local characters = table.create(length)
		for index = 1, length do
			local pick = rng:NextInteger(1, size)
			characters[index] = string.sub(alphabet, pick, pick)
		end
		local code = table.concat(characters)
		if not isTaken(code) then
			return code
		end
	end
	return nil
end

function LobbyCodes.IsValid(code: any, options: Options?): boolean
	local alphabet, length = resolve(options)
	if type(code) ~= "string" or #code ~= length then
		return false
	end
	for index = 1, length do
		if string.find(alphabet, string.sub(code, index, index), 1, true) == nil then
			return false
		end
	end
	return true
end

-- Upper-cases and strips spaces/dashes; returns the canonical code or nil if it cannot be one.
function LobbyCodes.Normalize(input: any, options: Options?): string?
	if type(input) ~= "string" or #input == 0 or #input > MAX_INPUT_LENGTH then
		return nil
	end
	local code = string.upper((string.gsub(input, "[%s%-]", "")))
	if LobbyCodes.IsValid(code, options) then
		return code
	end
	return nil
end

return LobbyCodes
