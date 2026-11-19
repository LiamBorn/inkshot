--!strict
--[[
	BotIdentity — realistic usernames for bots (Chat 36; Documentation/WAVE_H.md §4.6, user request
	2026-10-03). Bots must look like real players: their DisplayName (combatant record, so nameplates,
	kill feed, scoreboard and results) is a made-up Roblox-style username such as Matt0860, carlos,
	olilyo151, ninjabruh, Chloe516, CAMPS_Star08, potatoPotato442, Moon_og or ava_og.

	  * Seeded generator: a pattern picked by weight (Shared/Config/BotNames.Patterns) and filled from
	    the word lists. Deterministic for a given seed (specs).
	  * Roblox username rules (IsValidUsername): 3-20 characters, letters and digits, at most one
	    underscore and never at either end.
	  * No profanity (IsClean): BotNames.Deny / DenyDigits.
	  * Unique (case-insensitive): never a name this server already gave a bot, never the Name or
	    DisplayName of a player who is (or was, at an earlier pick) in the server, never the
	    DisplayName of a combatant record (NextName reads them live).
	The avatar a bot wears comes from AvatarService and has nothing to do with its name: a bot's name
	never belongs to the person whose avatar it wears.

	API
	  BotIdentity.NextName(): string                          -- the server's generator (BotService)
	  BotIdentity.new(seed: number?, lists: Lists?): Generator
	      generator:Next(isTaken: IsTaken?): string   :Reserve(name)   :IsIssued(name)   :Count()
	  BotIdentity.generate(rng, isTaken?, lists?): string     -- one valid, clean, free name
	  BotIdentity.compose(rng, kind, lists?): string          -- a raw candidate of one pattern kind
	  BotIdentity.IsValidUsername(name): (boolean, string?)   -- reason: Type | Length | Characters | Underscores | UnderscoreEnd
	  BotIdentity.IsClean(name, lists?): boolean
	  BotIdentity.Key(name): string                           -- comparison key (lowercase)
	  BotIdentity.CollidesWith(name, player): boolean         -- equals the player's Name or DisplayName
	Owner: Chat 36. Pure apart from NextName (Players + ReplicatedStorage.Combatants reads).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BotNames = require(game:GetService("ServerScriptService").Server.Bots.BotNames) -- (audit 2026-11-13, round 4: shared#37) server only
local Keys = require(ReplicatedStorage.Shared.Types.Keys)

export type Pattern = { Kind: string, Weight: number }

export type Lists = {
	MinLength: number,
	MaxLength: number,
	MaxAttempts: number,
	Patterns: { Pattern },
	LowercaseNameShare: number,
	Digits: { Two: number, Three: number, YearShare: number, YearMin: number, YearMax: number },
	FirstNames: { string },
	Nicknames: { string },
	Syllables: { string },
	Nouns: { string },
	GamerWords: { string },
	Adjectives: { string },
	CapsWords: { string },
	Prefixes: { string },
	Deny: { string },
	DenyDigits: { string },
}

-- Receives a comparison key (BotIdentity.Key); true = the name is not available.
export type IsTaken = (key: string) -> boolean

export type Generator = {
	Next: (self: Generator, isTaken: IsTaken?) -> string,
	Reserve: (self: Generator, name: string) -> (),
	IsIssued: (self: Generator, name: string) -> boolean,
	Count: (self: Generator) -> number,
}

local DEFAULT_LISTS: Lists = BotNames :: any

-- Digits read as letters by the profanity check (0 = o, 1 = i, ...).
local LEET: { [string]: string } = { ["0"] = "o", ["1"] = "i", ["3"] = "e", ["4"] = "a", ["5"] = "s", ["7"] = "t", ["8"] = "b", ["9"] = "g" }

local BotIdentity = {}

--------------------------------------------------------------------------------------------------
-- Rules
--------------------------------------------------------------------------------------------------

function BotIdentity.Key(name: string): string
	return string.lower(name)
end

-- Roblox username rules: 3-20 characters, A-Z a-z 0-9 and at most one underscore, not at the ends.
function BotIdentity.IsValidUsername(name: any): (boolean, string?)
	if type(name) ~= "string" then
		return false, "Type"
	end
	local length = #name
	if length < DEFAULT_LISTS.MinLength or length > DEFAULT_LISTS.MaxLength then
		return false, "Length"
	end
	if string.find(name, "[^A-Za-z0-9_]") ~= nil then
		return false, "Characters"
	end
	local _, underscores = string.gsub(name, "_", "")
	if underscores > 1 then
		return false, "Underscores"
	end
	if string.sub(name, 1, 1) == "_" or string.sub(name, -1) == "_" then
		return false, "UnderscoreEnd"
	end
	return true, nil
end

-- False when the name contains a denied word (lowercase, underscores removed; checked with the
-- digits dropped, read as letters and as they are) or a denied digit sequence.
function BotIdentity.IsClean(name: string, lists: Lists?): boolean
	local source = lists or DEFAULT_LISTS
	local plain = string.lower((string.gsub(name, "_", "")))
	local letters = string.gsub(plain, "%d", "")
	local leet = string.gsub(plain, "%d", LEET)
	for _, bad in source.Deny do
		if string.find(plain, bad, 1, true) or string.find(letters, bad, 1, true) or string.find(leet, bad, 1, true) then
			return false
		end
	end
	for _, bad in source.DenyDigits do
		if string.find(plain, bad, 1, true) then
			return false
		end
	end
	return true
end

function BotIdentity.CollidesWith(name: string, player: Player): boolean
	local key = BotIdentity.Key(name)
	return key == BotIdentity.Key(player.Name) or key == BotIdentity.Key(player.DisplayName)
end

--------------------------------------------------------------------------------------------------
-- Patterns
--------------------------------------------------------------------------------------------------

local function pick(rng: Random, list: { string }): string
	return list[rng:NextInteger(1, #list)]
end

local function chance(rng: Random, share: number): boolean
	return rng:NextNumber() < share
end

local function capital(word: string): string
	return string.upper(string.sub(word, 1, 1)) .. string.sub(word, 2)
end

-- A first name, capitalised (Chloe) or not (carlos).
local function firstName(rng: Random, lists: Lists): string
	local name = pick(rng, lists.FirstNames)
	return if chance(rng, lists.LowercaseNameShare) then name else capital(name)
end

-- 2, 3 or 4 digits (08, 516, 0860, or a birth year like 2011).
local function digits(rng: Random, lists: Lists): string
	local rules = lists.Digits
	local roll = rng:NextNumber()
	if roll < rules.Two then
		return string.format("%02d", rng:NextInteger(0, 99))
	elseif roll < rules.Two + rules.Three then
		return string.format("%03d", rng:NextInteger(0, 999))
	elseif chance(rng, rules.YearShare) then
		return tostring(rng:NextInteger(rules.YearMin, rules.YearMax))
	end
	return string.format("%04d", rng:NextInteger(0, 9999))
end

-- A listed nickname (lilbean) or a made-up one from 2-3 syllables (o + li + lyo = olilyo).
local function nickname(rng: Random, lists: Lists): string
	if chance(rng, 0.5) then
		return pick(rng, lists.Nicknames)
	end
	local parts: { string } = {}
	for index = 1, rng:NextInteger(2, 3) do
		parts[index] = pick(rng, lists.Syllables)
	end
	return table.concat(parts)
end

local function nounOrAdjective(rng: Random, lists: Lists): string
	return if chance(rng, 0.5) then pick(rng, lists.Adjectives) else pick(rng, lists.Nouns)
end

local function nounOrGamer(rng: Random, lists: Lists): string
	return if chance(rng, 0.6) then pick(rng, lists.Nouns) else pick(rng, lists.GamerWords)
end

local COMPOSERS: { [string]: (rng: Random, lists: Lists) -> string } = {
	-- Matt0860, Chloe516, carlos22
	NameDigits = function(rng: Random, lists: Lists): string
		return firstName(rng, lists) .. digits(rng, lists)
	end,
	-- carlos, ava, Jayden, olilyo
	PlainName = function(rng: Random, lists: Lists): string
		if chance(rng, 0.75) then
			local name = pick(rng, lists.FirstNames)
			return if chance(rng, 0.8) then name else capital(name)
		end
		return nickname(rng, lists)
	end,
	-- olilyo151, lilbean32
	NickDigits = function(rng: Random, lists: Lists): string
		return nickname(rng, lists) .. digits(rng, lists)
	end,
	-- ninjabruh, epicpanda, toastcat
	WordWord = function(rng: Random, lists: Lists): string
		local roll = rng:NextNumber()
		if roll < 0.4 then
			return pick(rng, lists.Adjectives) .. pick(rng, lists.Nouns)
		elseif roll < 0.7 then
			return pick(rng, lists.Nouns) .. pick(rng, lists.GamerWords)
		end
		return pick(rng, lists.Nouns) .. pick(rng, lists.Nouns)
	end,
	-- Moon_og, ava_og
	WordOg = function(rng: Random, lists: Lists): string
		if chance(rng, 0.5) then
			local noun = pick(rng, lists.Nouns)
			return (if chance(rng, 0.6) then capital(noun) else noun) .. "_og"
		end
		local name = pick(rng, lists.FirstNames)
		return (if chance(rng, 0.6) then name else capital(name)) .. "_og"
	end,
	-- potatoPotato442, frostWolf2011, coolDude77
	CamelDigits = function(rng: Random, lists: Lists): string
		local first = nounOrAdjective(rng, lists)
		local second = if chance(rng, 0.25) then first else nounOrGamer(rng, lists)
		return first .. capital(second) .. digits(rng, lists)
	end,
	-- CAMPS_Star08, TTV_Wolf22
	CapsWordDigits = function(rng: Random, lists: Lists): string
		local word = if chance(rng, 0.6) then pick(rng, lists.Nouns) else pick(rng, lists.FirstNames)
		return pick(rng, lists.CapsWords) .. "_" .. capital(word) .. string.format("%02d", rng:NextInteger(0, 99))
	end,
	-- ShadowFox, IcyDragon77
	PascalPair = function(rng: Random, lists: Lists): string
		local name = capital(nounOrAdjective(rng, lists)) .. capital(nounOrGamer(rng, lists))
		return if chance(rng, 0.35) then name .. digits(rng, lists) else name
	end,
	-- pizza_cat, Shadow_Fox
	WordUnderWord = function(rng: Random, lists: Lists): string
		local a, b = nounOrAdjective(rng, lists), nounOrGamer(rng, lists)
		if chance(rng, 0.5) then
			return a .. "_" .. b
		end
		return capital(a) .. "_" .. capital(b)
	end,
	-- MiaBunny, jakegamer, LeoPlayz12
	NameWord = function(rng: Random, lists: Lists): string
		local name = pick(rng, lists.FirstNames)
		local word = if chance(rng, 0.5) then pick(rng, lists.GamerWords) else pick(rng, lists.Nouns)
		local joined = if chance(rng, 0.5) then name .. word else capital(name) .. capital(word)
		return if chance(rng, 0.3) then joined .. digits(rng, lists) else joined
	end,
	-- xXShadowXx (one underscore at most: never xX_Name_Xx)
	XxStyle = function(rng: Random, lists: Lists): string
		local word = if chance(rng, 0.6) then pick(rng, lists.Nouns) else pick(rng, lists.FirstNames)
		return "xX" .. capital(word) .. "Xx"
	end,
	-- iCookie, ItsMoon, notzoe, TheRealJake, MrPotato
	PrefixWord = function(rng: Random, lists: Lists): string
		local prefix = pick(rng, lists.Prefixes)
		local roll = rng:NextNumber()
		local word = if roll < 0.5 then pick(rng, lists.FirstNames) elseif roll < 0.8 then pick(rng, lists.Nouns) else nickname(rng, lists)
		local style = rng:NextNumber()
		local joined = if style < 0.6
			then prefix .. capital(word)
			elseif style < 0.9 then capital(prefix) .. capital(word)
			else string.lower(prefix) .. word
		return if chance(rng, 0.25) then joined .. digits(rng, lists) else joined
	end,
}

-- The pattern kinds BotNames may name (specs check the config against it).
BotIdentity.Kinds = table.freeze((function(): { string }
	local kinds: { string } = {}
	for kind in COMPOSERS do
		table.insert(kinds, kind)
	end
	table.sort(kinds)
	return kinds
end)())

-- One raw candidate of a pattern kind (may still break a rule or be taken; generate() filters).
function BotIdentity.compose(rng: Random, kind: string, lists: Lists?): string
	local composer = COMPOSERS[kind]
	if composer == nil then
		error("BotIdentity.compose: unknown pattern kind " .. tostring(kind), 2)
	end
	return composer(rng, lists or DEFAULT_LISTS)
end

local function pickKind(rng: Random, lists: Lists, total: number): string
	local roll = rng:NextNumber() * total
	for _, pattern in lists.Patterns do
		roll -= pattern.Weight
		if roll < 0 then
			return pattern.Kind
		end
	end
	return lists.Patterns[#lists.Patterns].Kind
end

local function acceptable(candidate: string, isTaken: IsTaken?, lists: Lists): boolean
	local length = #candidate
	if length < lists.MinLength or length > lists.MaxLength or not BotIdentity.IsValidUsername(candidate) then
		return false
	end
	if not BotIdentity.IsClean(candidate, lists) then
		return false
	end
	return isTaken == nil or not isTaken(BotIdentity.Key(candidate))
end

-- A valid, clean name that `isTaken` accepts. Falls back to a capitalised first name + a counter
-- after MaxAttempts random candidates.
function BotIdentity.generate(rng: Random, isTaken: IsTaken?, lists: Lists?): string
	local source = lists or DEFAULT_LISTS
	local total = 0
	for _, pattern in source.Patterns do
		total += pattern.Weight
	end
	if total > 0 then
		for _ = 1, source.MaxAttempts do
			local candidate = BotIdentity.compose(rng, pickKind(rng, source, total), source)
			if acceptable(candidate, isTaken, source) then
				return candidate
			end
		end
	end
	for _ = 1, 64 do
		local base = capital(pick(rng, source.FirstNames))
		for counter = 100, 999 do
			local candidate = base .. tostring(counter)
			if acceptable(candidate, isTaken, source) then
				return candidate
			end
		end
	end
	error("BotIdentity.generate: no free name", 2)
end

--------------------------------------------------------------------------------------------------
-- Generators
--------------------------------------------------------------------------------------------------

-- A name source that never repeats itself (case-insensitive). Seeded = deterministic.
function BotIdentity.new(seed: number?, lists: Lists?): Generator
	local rng = if seed ~= nil then Random.new(seed) else Random.new()
	local issued: { [string]: boolean } = {}
	local count = 0
	local generator = {} :: Generator

	function generator.Next(_self: Generator, isTaken: IsTaken?): string
		local name = BotIdentity.generate(rng, function(key: string): boolean
			return issued[key] == true or (isTaken ~= nil and isTaken(key))
		end, lists)
		issued[BotIdentity.Key(name)] = true
		count += 1
		return name
	end

	function generator.Reserve(_self: Generator, name: string)
		issued[BotIdentity.Key(name)] = true
	end

	function generator.IsIssued(_self: Generator, name: string): boolean
		return issued[BotIdentity.Key(name)] == true
	end

	function generator.Count(_self: Generator): number
		return count
	end

	return generator
end

-- The server's generator (created on first use) and every human name seen at a pick this session:
-- a bot never takes the name of a player who is here, or who was here when an earlier bot was named
-- (leavers keep their results row).
local serverGenerator: Generator? = nil
local seenHumans: { [string]: boolean } = {}

local function liveTaken(): IsTaken
	for _, player in Players:GetPlayers() do
		seenHumans[BotIdentity.Key(player.Name)] = true
		seenHumans[BotIdentity.Key(player.DisplayName)] = true
	end
	local recordNames: { [string]: boolean } = {}
	local folder = ReplicatedStorage:FindFirstChild(Keys.Instances.CombatantsFolder)
	if folder ~= nil then
		for _, record in folder:GetChildren() do
			local name = record:GetAttribute(Keys.CombatantAttributes.DisplayName)
			if type(name) == "string" then
				recordNames[BotIdentity.Key(name)] = true
			end
		end
	end
	return function(key: string): boolean
		return seenHumans[key] == true or recordNames[key] == true
	end
end

-- The next bot name of this server: unique among bots, players (Name and DisplayName) and records.
function BotIdentity.NextName(): string
	local generator = serverGenerator
	if generator == nil then
		generator = BotIdentity.new(nil)
		serverGenerator = generator
	end
	return (generator :: Generator):Next(liveTaken())
end

return table.freeze(BotIdentity)
