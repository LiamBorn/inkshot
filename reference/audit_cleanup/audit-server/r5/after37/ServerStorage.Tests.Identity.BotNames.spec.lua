--!strict
-- Tests for Server/Bots/BotIdentity + Shared/Config/BotNames (Chat 36, WAVE_H §4.6): bots get
-- realistic Roblox-style usernames (Matt0860, carlos, olilyo151, ninjabruh, Chloe516, CAMPS_Star08,
-- potatoPotato442, Moon_og, ava_og) that follow Roblox's username rules, never repeat in a server,
-- never equal a present player's Name / DisplayName and never contain profanity. Deterministic: seeded
-- generators, no Players or records involved (except NextName, which reads none in Edit mode).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local BotNames = require(ServerScriptService.Server.Bots.BotNames) -- (audit 2026-11-13, round 4: shared#37) server only
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local BotIdentity = require(ServerScriptService.Server.Bots.BotIdentity)

type Lists = BotIdentity.Lists

local USER_EXAMPLES = { "Matt0860", "carlos", "olilyo151", "ninjabruh", "Chloe516", "CAMPS_Star08", "potatoPotato442", "Moon_og", "ava_og" }

-- The config with some fields replaced (custom word lists for the filter / fallback cases).
local function withLists(overrides: { [string]: any }): Lists
	local copy: { [string]: any } = {}
	for key, value in BotNames :: any do
		copy[key] = value
	end
	for key, value in overrides do
		copy[key] = value
	end
	return copy :: any
end

local function names(seed: number, count: number): { string }
	local generator = BotIdentity.new(seed)
	local list: { string } = {}
	for index = 1, count do
		list[index] = generator:Next()
	end
	return list
end

local function share(list: { string }, predicate: (string) -> boolean): number
	local hits = 0
	for _, name in list do
		if predicate(name) then
			hits += 1
		end
	end
	return hits / #list
end

-- The shape every pattern kind produces (Lua patterns over the whole name).
local SHAPES: { [string]: string } = {
	NameDigits = "^%a+%d+$",
	PlainName = "^%a+$",
	NickDigits = "^%l+%d+$",
	WordWord = "^%l+$",
	WordOg = "^%a+_og$",
	CamelDigits = "^%l+%u%l*%d+$",
	CapsWordDigits = "^%u+_%u%l+%d%d$",
	PascalPair = "^%u%l+%u%l+%d*$",
	WordUnderWord = "^%a+_%a+$",
	NameWord = "^%a+%d*$",
	XxStyle = "^xX%u%l+Xx$",
	PrefixWord = "^%a+%d*$",
}

return function(t: TestKit.Context)
	t.describe("BotIdentity rules", function()
		t.it("validates Roblox usernames: 3-20 letters/digits, one underscore at most, never at the ends", function()
			for _, name in USER_EXAMPLES do
				t.expect((BotIdentity.IsValidUsername(name))).toBe(true)
			end
			t.expect((BotIdentity.IsValidUsername("abc"))).toBe(true)
			t.expect((BotIdentity.IsValidUsername("a1234567890123456789"))).toBe(true) -- 20
			local cases: { [string]: string } = {
				ab = "Length",
				a12345678901234567890 = "Length",
				_abc = "UnderscoreEnd",
				abc_ = "UnderscoreEnd",
				a_b_c = "Underscores",
			}
			for name, reason in cases do
				local ok, why = BotIdentity.IsValidUsername(name)
				t.expect(ok).toBe(false)
				t.expect(why).toBe(reason)
			end
			for name, reason in { ["ab c"] = "Characters", ["abc!"] = "Characters", ["äbcd"] = "Characters" } do
				local ok, why = BotIdentity.IsValidUsername(name)
				t.expect(ok).toBe(false)
				t.expect(why).toBe(reason)
			end
			local okNumber, whyNumber = BotIdentity.IsValidUsername(42)
			t.expect(okNumber).toBe(false)
			t.expect(whyNumber).toBe("Type")
		end)

		t.it("rejects profanity (also in leetspeak, across underscores) and denied numbers; the examples are clean", function()
			for _, name in USER_EXAMPLES do
				t.expect(BotIdentity.IsClean(name)).toBe(true)
			end
			for _, name in { "FuckYou", "sh1tlord", "b1tch99", "Bit_ch7", "xXnaziXx", "cat69", "Kid420", "Wolf1488", "dumbass12" } do
				t.expect(BotIdentity.IsClean(name)).toBe(false)
			end
		end)

		t.it("compares names without case; a player's Name or DisplayName collides", function()
			t.expect(BotIdentity.Key("CaRLos")).toBe("carlos")
			local player = { Name = "Carlos_2010", DisplayName = "CARLOS" } :: any
			t.expect(BotIdentity.CollidesWith("carlos", player)).toBe(true)
			t.expect(BotIdentity.CollidesWith("carlos_2010", player)).toBe(true)
			t.expect(BotIdentity.CollidesWith("carlos22", player)).toBe(false)
		end)
	end)

	t.describe("BotIdentity generator", function()
		t.it("every generated name follows the username rules and is clean", function()
			for _, name in names(1, 5000) do
				local ok, why = BotIdentity.IsValidUsername(name)
				if not ok then
					t.fail(string.format("%q breaks the username rules (%s)", name, tostring(why)))
				end
				if not BotIdentity.IsClean(name) then
					t.fail(string.format("%q is not clean", name))
				end
			end
		end)

		t.it("never repeats a name in a server (case-insensitive)", function()
			local seen: { [string]: string } = {}
			for _, name in names(2, 3000) do
				local key = BotIdentity.Key(name)
				if seen[key] ~= nil then
					t.fail(string.format("%q repeats %q", name, seen[key]))
				end
				seen[key] = name
			end
		end)

		t.it("is deterministic for a seed", function()
			t.expect(names(36, 100)).toEqual(names(36, 100))
			t.expect(names(36, 20)).never.toEqual(names(37, 20))
		end)

		t.it("never takes a present player's name or display name (any case)", function()
			-- the first names a seeded generator would give, written as players' names in other cases
			local taken: { [string]: boolean } = {}
			for index, name in names(5, 40) do
				local written = if index % 2 == 0 then string.upper(name) else name
				taken[BotIdentity.Key(written)] = true
			end
			local generator = BotIdentity.new(5)
			for _ = 1, 400 do
				local name = generator:Next(function(key: string): boolean
					return taken[key] == true
				end)
				t.expect(taken[BotIdentity.Key(name)]).toBeNil()
			end
			-- a plain-name-only world: "carlos" is a player (as "CARLOS"), so the bot is never carlos
			local lists = withLists({ Patterns = { { Kind = "PlainName", Weight = 1 } }, FirstNames = { "carlos", "ava" } })
			local plain = BotIdentity.new(9, lists)
			for _ = 1, 30 do
				local name = plain:Next(function(key: string): boolean
					return key == BotIdentity.Key("CARLOS")
				end)
				t.expect(BotIdentity.Key(name)).never.toBe("carlos")
			end
		end)

		t.it("Reserve / IsIssued: names reserved by hand are never generated", function()
			local generator = BotIdentity.new(11)
			local first = BotIdentity.new(11):Next()
			generator:Reserve(string.upper(first))
			t.expect(generator:IsIssued(first)).toBe(true)
			t.expect(generator:Next()).never.toBe(first)
			t.expect(generator:Count()).toBe(1)
		end)

		t.it("looks like real usernames: a mix of the user's example styles", function()
			local list = names(7, 3000)
			local total = 0
			for _, name in list do
				total += #name
			end
			local average = total / #list
			t.expect(average).toBeGreaterThan(6)
			t.expect(average).toBeLessThan(13)
			-- Matt0860 / Chloe516 / olilyo151: names ending in digits are the most common style
			t.expect(share(list, function(name: string): boolean
				return string.match(name, "%d$") ~= nil
			end)).toBeGreaterThan(0.35)
			-- carlos / ninjabruh: all lowercase letters
			t.expect(share(list, function(name: string): boolean
				return string.match(name, "^%l+$") ~= nil
			end)).toBeGreaterThan(0.08)
			-- Moon_og / ava_og
			t.expect(share(list, function(name: string): boolean
				return string.match(name, "_og$") ~= nil
			end)).toBeGreaterThan(0.02)
			-- potatoPotato442
			t.expect(share(list, function(name: string): boolean
				return string.match(name, "^%l+%u%l*%d+$") ~= nil
			end)).toBeGreaterThan(0.04)
			-- CAMPS_Star08
			t.expect(share(list, function(name: string): boolean
				return string.match(name, "^%u%u+_%u%l+%d%d$") ~= nil
			end)).toBeGreaterThan(0.01)
			-- the xX style stays occasional (not cringe-heavy)
			t.expect(share(list, function(name: string): boolean
				return string.match(name, "^xX") ~= nil
			end)).toBeLessThan(0.03)
			-- underscores are a minority
			t.expect(share(list, function(name: string): boolean
				return string.find(name, "_", 1, true) ~= nil
			end)).toBeLessThan(0.25)
		end)

		t.it("every pattern kind in the config exists and produces its shape", function()
			local configured: { [string]: boolean } = {}
			for _, pattern in BotNames.Patterns do
				configured[pattern.Kind] = true
				t.expect(table.find(BotIdentity.Kinds, pattern.Kind)).never.toBeNil()
				t.expect(pattern.Weight).toBeGreaterThan(0)
			end
			for _, kind in BotIdentity.Kinds do
				t.expect(configured[kind]).toBe(true)
				local shape = SHAPES[kind]
				t.expect(shape).never.toBeNil()
				local rng = Random.new(#kind)
				local valid = 0
				for _ = 1, 200 do
					local name = BotIdentity.compose(rng, kind)
					if string.match(name, shape) == nil then
						t.fail(string.format("%s produced %q (shape %s)", kind, name, shape))
					end
					if BotIdentity.IsValidUsername(name) and BotIdentity.IsClean(name) then
						valid += 1
					end
				end
				t.expect(valid).toBeGreaterThan(150) -- most raw candidates are usable as they are
			end
			t.expect(function()
				BotIdentity.compose(Random.new(1), "NoSuchKind")
			end).toThrow("unknown pattern kind")
		end)

		t.it("filters accidental combinations of clean words", function()
			-- gr + ape = grape, which contains a denied word: never produced
			local lists = withLists({
				Patterns = { { Kind = "WordWord", Weight = 1 } },
				Adjectives = { "gr" },
				Nouns = { "gr", "ape" },
				GamerWords = { "ape" },
			})
			local rng = Random.new(3)
			for _ = 1, 300 do
				local name = BotIdentity.generate(rng, nil, lists)
				t.expect((string.find(name, "rape", 1, true))).toBeNil()
			end
		end)

		t.it("falls back to a first name + counter when every random candidate is taken", function()
			local lists = withLists({ Patterns = { { Kind = "PlainName", Weight = 1 } }, FirstNames = { "zed" } })
			local name = BotIdentity.generate(Random.new(4), function(key: string): boolean
				return string.match(key, "^zed%d%d%d$") == nil
			end, lists)
			t.expect(name).toBe("Zed100")
		end)

		t.it("NextName gives the server valid, unique names", function()
			local seen: { [string]: boolean } = {}
			for _ = 1, 60 do
				local name = BotIdentity.NextName()
				t.expect((BotIdentity.IsValidUsername(name))).toBe(true)
				t.expect(seen[BotIdentity.Key(name)]).toBeNil()
				seen[BotIdentity.Key(name)] = true
			end
		end)
	end)
end
