--!strict
-- Admin/ArgTypes (shared helper, admin panel 2026-10-08; CONTRACT.md §2, §5): AdminProtocol, and each
-- ArgType's Suggest / Encode / Parse against fake envs: player keywords and ids, bots, Needs = "Body",
-- target limits, number clamps, durations, Text spans on UTF-8 boundaries, items, catalogs, confirm.
-- Pure, Edit mode.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AdminProtocol = require(ReplicatedStorage.Shared.Admin.AdminProtocol)
local ArgTypes = require(ReplicatedStorage.Shared.Admin.ArgTypes)
local ArgWalk = require(ReplicatedStorage.Shared.Admin.ArgWalk)
local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local ModeCatalog = require(ReplicatedStorage.Shared.Modes.ModeCatalog)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local TYPE_NAMES =
	{ "Player", "Players", "Number", "Duration", "Text", "Choice", "Item", "Weapon", "Map", "Mode", "Team", "User", "Confirm" }

local ME = { UserId = 101, Name = "liam_admin", DisplayName = "LiamBorn" }
local ANA = { UserId = 202, Name = "ana", DisplayName = "Ana" }
local BOB = { UserId = 303, Name = "bob", DisplayName = "Bob" } -- in the lobby
local TEAMS = { { Id = 2, Name = "Cobalt" }, { Id = 1, Name = "Tangerine" } }
local BOTS = { { Id = 9002, Name = "Squiddo", TeamId = 1 }, { Id = 9001, Name = "Inkbot", TeamId = 2 } }
local DEPLOYED = { [101] = true, [202] = true }
local TEAM_OF = { [101] = 1, [202] = 2 }

local FAKE_ITEMS = {
	Items = {
		InkAK = { Id = "InkAK", Kind = "Weapon", DisplayName = "Ink AK", SortOrder = 1, Hidden = false, Arsenal = {} },
		InkGrenade = { Id = "InkGrenade", Kind = "SubWeapon", DisplayName = "Ink Grenade", SortOrder = 1, Hidden = false, Arsenal = {} },
		SwellRoller = { Id = "SwellRoller", Kind = "Weapon", DisplayName = "Swell Roller", SortOrder = 3, Hidden = true },
		OldBomb = { Id = "OldBomb", Kind = "SubWeapon", DisplayName = "Old Bomb", SortOrder = 2, Hidden = false },
		TidalSlam = { Id = "TidalSlam", Kind = "Special", DisplayName = "Tidal Slam", SortOrder = 1, Hidden = false },
		BucketHat = { Id = "BucketHat", Kind = "Cosmetic", DisplayName = "Bucket Hat", SortOrder = 3, Hidden = false },
	},
	Skins = { InkAK_Koi = { Id = "InkAK_Koi", ItemId = "InkAK", DisplayName = "Koi", SortOrder = 1 } },
	Arsenal = { "InkAK", "InkGrenade" },
}

local MAPS = {
	{ Id = "TestArena", DisplayName = "Test Arena", SupportedModes = { "*" }, IsTestMap = true },
	{ Id = "Tidewater", DisplayName = "Tidewater Plaza", SupportedModes = { "*" }, IsTestMap = false },
}

-- Marks an env key to remove in makeEnv overrides (a nil value would not be iterated).
local NONE = table.freeze({})

local function makeEnv(overrides: { [string]: any }?): any
	local env: { [string]: any } = {
		Caller = ME,
		Players = { ME, ANA, BOB },
		Teams = TEAMS,
		Bots = BOTS,
		IsDeployed = function(player: any): boolean
			return DEPLOYED[player.UserId] == true
		end,
		TeamOf = function(player: any): number?
			return TEAM_OF[player.UserId]
		end,
		IsAdmin = function(userId: number): boolean
			return userId == 101
		end,
		ItemCatalog = FAKE_ITEMS,
		MapInfo = MAPS,
		ModeCatalog = ModeCatalog,
	}
	for key, value in overrides or {} do
		env[key] = if value == NONE then nil else value
	end
	return env
end

local function labels(rows: { any }): { string }
	local out: { string } = {}
	for _, row in rows do
		table.insert(out, row.Label)
	end
	return out
end

local function rowFor(rows: { any }, label: string): any
	for _, row in rows do
		if row.Label == label then
			return row
		end
	end
	return nil
end

local function targetNames(targets: any): { string }
	local out: { string } = {}
	for _, target in targets do
		table.insert(out, target.Name)
	end
	return out
end

-- A wire value the DebugCommand schema accepts (strings ≤ 64 bytes and valid UTF-8).
local function fitsWire(value: any): boolean
	local kind = type(value)
	if kind == "string" then
		return #value <= AdminProtocol.MaxArgBytes and utf8.len(value) ~= nil
	elseif kind == "number" then
		return value == value and value ~= math.huge and value ~= -math.huge
	elseif kind == "boolean" then
		return true
	end
	return false
end

return function(t: TestKit.Context)
	t.describe("AdminProtocol", function()
		t.it("holds the contract constants, deep-frozen", function()
			t.expect(AdminProtocol.Version).toBe(1)
			t.expect(AdminProtocol.CommandPrefix).toBe("Admin.")
			t.expect(AdminProtocol.CatalogCommand).toBe("Admin.catalog")
			t.expect(AdminProtocol.Notify).toEqual({ Catalog = "AdminCatalog", Result = "AdminResult", Announcement = "AdminAnnouncement" })
			t.expect(AdminProtocol.MaxArgs).toBe(8)
			t.expect(AdminProtocol.MaxArgBytes).toBe(64)
			t.expect(AdminProtocol.MaxTargets).toBe(50)
			t.expect(table.isfrozen(AdminProtocol)).toBe(true)
			t.expect(table.isfrozen(AdminProtocol.Notify)).toBe(true)
			t.expect(table.isfrozen(AdminProtocol.Attributes)).toBe(true)
		end)

		t.it("uses the Keys.PlayerAttributes strings", function()
			local attributes = Keys.PlayerAttributes :: any
			t.expect(AdminProtocol.Attributes.IsAdmin).toBe(attributes.IsAdmin)
			t.expect(AdminProtocol.Attributes.Fly).toBe(attributes.AdminFly)
			t.expect(AdminProtocol.Attributes.Frozen).toBe(attributes.AdminFrozen)
		end)
	end)

	t.describe("registry", function()
		t.it("has exactly the thirteen types, each complete and frozen", function()
			local count = 0
			for name in ArgTypes do
				count += 1
				t.expect(table.find(TYPE_NAMES, name) ~= nil).toBe(true)
			end
			t.expect(count).toBe(#TYPE_NAMES)
			t.expect(table.isfrozen(ArgTypes)).toBe(true)
			for _, name in TYPE_NAMES do
				local argType = (ArgTypes :: any)[name]
				t.expect(type(argType.Prompt)).toBe("string")
				t.expect(argType.Rest).toBe(name == "Text")
				t.expect(type(argType.Suggest)).toBe("function")
				t.expect(type(argType.Encode)).toBe("function")
				t.expect(type(argType.Parse)).toBe("function")
				t.expect(table.isfrozen(argType)).toBe(true)
			end
		end)

		t.it("refuses wrong Luau types in every Parse", function()
			local env = makeEnv()
			local defs: { [string]: any } = { Choice = { Options = { Choices = { "a" } } } }
			for _, name in TYPE_NAMES do
				local argType = (ArgTypes :: any)[name]
				local okNil, reasonNil = argType.Parse(nil, defs[name] or {}, env)
				if okNil ~= false or type(reasonNil) ~= "string" then
					t.fail(name .. ".Parse accepted nil")
				end
				for _, raw in { {}, function() end, Vector3.zero } :: { any } do
					local ok, reason = argType.Parse(raw, defs[name] or {}, env)
					if ok ~= false or type(reason) ~= "string" then
						t.fail(string.format("%s.Parse accepted a %s", name, typeof(raw)))
					end
				end
			end
		end)

		t.it("never reaches into services (pure modules)", function()
			local ok, sources = pcall(function(): { [string]: string }
				local admin = ReplicatedStorage.Shared.Admin
				local list: { [string]: string } = {}
				for _, name in { "AdminProtocol", "ArgWalk", "ArgTypes" } do
					local root = admin:FindFirstChild(name) :: Instance
					local modules = root:GetDescendants()
					table.insert(modules, root)
					for _, module in modules do
						if module:IsA("ModuleScript") then
							list[module:GetFullName()] = (module :: any).Source
						end
					end
				end
				return list
			end)
			if not ok then
				return -- Source is not readable here
			end
			for path, source in sources :: { [string]: string } do
				for _, forbidden in { "GetService", "game:", "game.", "workspace", "Instance.new", "task.wait" } do
					if string.find(source, forbidden, 1, true) then
						t.fail(path .. " uses " .. forbidden)
					end
				end
			end
		end)
	end)

	t.describe("Player", function()
		local Player = ArgTypes.Player

		t.it("parses me and u: ids to one Target", function()
			local env = makeEnv()
			local ok, me = Player.Parse("me", {}, env)
			t.expect(ok).toBe(true)
			t.expect(me).toEqual({ Kind = "Player", Player = ME, UserId = 101, Name = "LiamBorn" })
			local okAna, ana = Player.Parse("u:202", {}, env)
			t.expect(okAna).toBe(true)
			t.expect(ana.Player).toBe(ANA)
			t.expect((Player.Parse("u:999", {}, env))).toBe(false)
		end)

		t.it("refuses lists, keywords, malformed ids and bots without Options.Bots", function()
			local env = makeEnv()
			for _, raw in { "all", "others", "u:202,u:101", "u:0202", "u:", "202", "", "b:9001", "team:1" } do
				t.expect((Player.Parse(raw, {}, env))).toBe(false)
			end
			local ok, bot = Player.Parse("b:9001", { Options = { Bots = true } }, env)
			t.expect(ok).toBe(true)
			t.expect(bot).toEqual({ Kind = "Bot", CombatantId = 9001, Name = "Inkbot" })
			t.expect((Player.Parse("b:1234", { Options = { Bots = true } }, env))).toBe(false)
		end)

		t.it("refuses lobby players and a lobby caller for Needs = Body", function()
			local body = { Needs = "Body" }
			local ok, reason = Player.Parse("u:303", body, makeEnv())
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("Bob isn't in the round")
			t.expect((Player.Parse("u:303", {}, makeEnv()))).toBe(true)
			t.expect((Player.Parse("me", body, makeEnv({ Caller = BOB })))).toBe(false)
			t.expect((Player.Parse("me", body, makeEnv({ IsDeployed = NONE })))).toBe(false) -- fails closed
		end)

		t.it("suggests me, then players deployed first (lobby Dim for Needs = Body), then bots", function()
			local env = makeEnv({ Caller = NONE, LocalPlayer = ME })
			local rows = Player.Suggest("", { Needs = "Body" }, env)
			t.expect(labels(rows)).toEqual({ "me", "Ana", "LiamBorn", "Bob" })
			t.expect(rowFor(rows, "Bob").Dim).toBe(true)
			t.expect(rowFor(rows, "Ana").Dim).toBeNil()
			t.expect(rowFor(rows, "LiamBorn").Value).toBe("u:101")
			t.expect(rowFor(rows, "LiamBorn").Aliases).toEqual({ "liam_admin" })
			t.expect(rowFor(Player.Suggest("", {}, env), "Bob").Dim).toBeNil()
			local withBots = Player.Suggest("", { Options = { Bots = true } }, env)
			t.expect(labels(withBots)).toEqual({ "me", "Ana", "LiamBorn", "Bob", "Inkbot", "Squiddo" })
			t.expect(rowFor(withBots, "Inkbot").Value).toBe("b:9001")
		end)

		t.it("encodes tokens, players and targets", function()
			t.expect(Player.Encode("ME", {})).toBe("me")
			t.expect(Player.Encode("u:202", {})).toBe("u:202")
			t.expect(Player.Encode(ANA, {})).toBe("u:202")
			t.expect(Player.Encode({ Kind = "Bot", CombatantId = 9001, Name = "Inkbot" }, { Options = { Bots = true } })).toBe("b:9001")
			t.expect((Player.Encode("b:9001", {}))).toBeNil()
			t.expect((Player.Encode("ana", {}))).toBeNil()
		end)
	end)

	t.describe("Players", function()
		local Players = ArgTypes.Players

		t.it("resolves me, all, others and team keywords", function()
			local env = makeEnv()
			local _, me = Players.Parse("me", {}, env)
			t.expect(targetNames(me)).toEqual({ "LiamBorn" })
			local _, all = Players.Parse("all", {}, env)
			t.expect(targetNames(all)).toEqual({ "LiamBorn", "Ana", "Bob" }) -- players only, never bots
			local _, others = Players.Parse("others", {}, env)
			t.expect(targetNames(others)).toEqual({ "Ana", "Bob" })
			local _, team = Players.Parse("team:1", {}, env)
			t.expect(targetNames(team)).toEqual({ "LiamBorn" })
			local _, teamBots = Players.Parse("team:1", { Options = { Bots = true } }, env)
			t.expect(targetNames(teamBots)).toEqual({ "LiamBorn", "Squiddo" })
			t.expect((Players.Parse("team:7", {}, env))).toBe(false)
			t.expect((Players.Parse("team:x", {}, env))).toBe(false)
		end)

		t.it("allows bots only with Options.Bots", function()
			local env = makeEnv()
			local ok, reason = Players.Parse("bots", {}, env)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("Bots can't be picked here")
			t.expect((Players.Parse("u:202,b:9001", {}, env))).toBe(false)
			local okBots, bots = Players.Parse("bots", { Options = { Bots = true } }, env)
			t.expect(okBots).toBe(true)
			t.expect(targetNames(bots)).toEqual({ "Squiddo", "Inkbot" })
			local _, mixed = Players.Parse("u:202,b:9001", { Options = { Bots = true } }, env)
			t.expect(mixed[2]).toEqual({ Kind = "Bot", CombatantId = 9001, Name = "Inkbot" })
		end)

		t.it("parses id lists strictly, once per id", function()
			local env = makeEnv()
			local ok, list = Players.Parse("u:303,u:202,u:303", {}, env)
			t.expect(ok).toBe(true)
			t.expect(targetNames(list)).toEqual({ "Bob", "Ana" })
			for _, raw in { "u:202,", ",u:202", "u:202,x", "u:202,u:999", "ME", "All", "", " me" } do
				t.expect((Players.Parse(raw, {}, env))).toBe(false)
			end
			t.expect((Players.Parse(string.rep("u:1,", 17), {}, env))).toBe(false) -- longer than 64 bytes
		end)

		t.it("skips lobby players for keywords and refuses named ones for Needs = Body", function()
			local body = { Needs = "Body" }
			local env = makeEnv()
			local _, all = Players.Parse("all", body, env)
			t.expect(targetNames(all)).toEqual({ "LiamBorn", "Ana" })
			local ok, reason = Players.Parse("u:202,u:303", body, env)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("Bob isn't in the round")
			local okMe, why = Players.Parse("me", body, makeEnv({ Caller = BOB }))
			t.expect(okMe).toBe(false)
			t.expect(why).toBe("You aren't in the round")
			local okOthers, whyOthers = Players.Parse("others", body, makeEnv({ Players = { ME, BOB } }))
			t.expect(okOthers).toBe(false)
			t.expect(whyOthers).toBe("Nobody else is in the round")
		end)

		t.it("refuses empty results and more than MaxTargets", function()
			local alone = makeEnv({ Players = { ME }, Bots = {} })
			local ok, reason = Players.Parse("others", {}, alone)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("There are no other players")
			t.expect((Players.Parse("bots", { Options = { Bots = true } }, alone))).toBe(false)
			t.expect((Players.Parse("team:2", {}, alone))).toBe(false)
			local crowd: { any } = {}
			for index = 1, AdminProtocol.MaxTargets + 1 do
				table.insert(crowd, { UserId = 1000 + index, Name = "p" .. index, DisplayName = "P" .. index })
			end
			t.expect((Players.Parse("all", {}, makeEnv({ Players = crowd })))).toBe(false)
			table.remove(crowd)
			local okFifty, fifty = Players.Parse("all", {}, makeEnv({ Players = crowd }))
			t.expect(okFifty).toBe(true)
			t.expect(#fifty).toBe(AdminProtocol.MaxTargets)
		end)

		t.it("suggests me, all, others, teams, bots, players (deployed first), then each bot", function()
			local env = makeEnv({ Caller = NONE, LocalPlayer = ME })
			local rows = Players.Suggest("", { Needs = "Body", Options = { Bots = true } }, env)
			t.expect(labels(rows)).toEqual({
				"me", "all", "others", "Tangerine", "Cobalt", "bots", "Ana", "LiamBorn", "Bob", "Inkbot", "Squiddo",
			})
			t.expect(rowFor(rows, "Tangerine").Value).toBe("team:1")
			t.expect(rowFor(rows, "Bob").Dim).toBe(true)
			t.expect(rowFor(rows, "others").Dim).toBeNil()
			local plain = Players.Suggest("", {}, env)
			t.expect(labels(plain)).toEqual({ "me", "all", "others", "Tangerine", "Cobalt", "Ana", "LiamBorn", "Bob" })
			t.expect(rowFor(plain, "Bob").Dim).toBeNil()
			local alone = Players.Suggest("", {}, makeEnv({ Caller = NONE, LocalPlayer = ME, Players = { ME } }))
			t.expect(rowFor(alone, "others").Dim).toBe(true)
			t.expect(rowFor(alone, "others").Reason).toBe("There are no other players")
		end)

		t.it("encodes keywords, tokens and target lists within 64 bytes", function()
			t.expect(Players.Encode("ALL", {})).toBe("all")
			t.expect(Players.Encode("team:2", {})).toBe("team:2")
			t.expect(Players.Encode({ ME, ANA }, {})).toBe("u:101,u:202")
			t.expect(Players.Encode({ "u:202", "u:202", "u:303" }, {})).toBe("u:202,u:303")
			t.expect((Players.Encode("bots", {}))).toBeNil()
			t.expect(Players.Encode("bots", { Options = { Bots = true } })).toBe("bots")
			local many: { any } = {}
			for index = 1, 20 do
				table.insert(many, { UserId = 1000000 + index })
			end
			t.expect((Players.Encode(many, {}))).toBeNil()
			t.expect((Players.Encode({}, {}))).toBeNil()
		end)
	end)

	t.describe("Number", function()
		local NumberType = ArgTypes.Number

		t.it("parses finite numbers within Min / Max, flooring with Integer", function()
			local level = { Options = { Min = 1, Max = 100, Integer = true } }
			t.expect(select(2, NumberType.Parse(50, level, {}))).toBe(50)
			t.expect(select(2, NumberType.Parse(99.9, level, {}))).toBe(99)
			t.expect(select(2, NumberType.Parse(100.5, level, {}))).toBe(100)
			for _, raw in { 0, 101, -5, 0 / 0, math.huge, -math.huge, "50", true } do
				t.expect((NumberType.Parse(raw, level, {}))).toBe(false)
			end
			local ok, reason = NumberType.Parse(101, level, {})
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("Pick a number from 1 to 100")
			t.expect(select(2, NumberType.Parse(-2.5, {}, {}))).toBe(-2.5)
		end)

		t.it("suggests the typed number first, then the presets in range", function()
			local coins = { Options = { Min = 1, Max = 1000000, Integer = true } }
			t.expect(labels(NumberType.Suggest("", coins, {}))).toEqual({ "100", "1,000", "10,000" })
			local rows = NumberType.Suggest("2k", coins, {})
			t.expect(labels(rows)).toEqual({ "2,000", "100", "1,000", "10,000" })
			t.expect(rows[1].Value).toBe(2000)
			t.expect(labels(NumberType.Suggest("", { Options = { Min = 1, Max = 100 } }, {}))).toEqual({ "100" })
			local out = NumberType.Suggest("5000", { Options = { Max = 100 } }, {})
			t.expect(out[1].Dim).toBe(true)
			t.expect(labels(NumberType.Suggest("", { Options = { Presets = { 5, 50 } } }, {}))).toEqual({ "5", "50" })
			t.expect(labels(NumberType.Suggest("abc", { Options = { Presets = {} } }, {}))).toEqual({})
		end)

		t.it("encodes numbers and typed text", function()
			t.expect(NumberType.Encode("1,500", {})).toBe(1500)
			t.expect(NumberType.Encode("1.5m", {})).toBe(1500000)
			t.expect(NumberType.Encode(3.7, { Options = { Integer = true } })).toBe(3)
			t.expect((NumberType.Encode("abc", {}))).toBeNil()
			t.expect((NumberType.Encode(0 / 0, {}))).toBeNil()
		end)
	end)

	t.describe("Duration", function()
		local Duration = ArgTypes.Duration

		t.it("encodes 10m, 1h, 1d, 7d, 30d and forever to seconds (-1 = forever)", function()
			local expected = { ["10m"] = 600, ["1h"] = 3600, ["1d"] = 86400, ["7d"] = 604800, ["30d"] = 2592000, forever = -1 }
			for token, seconds in expected do
				t.expect(Duration.Encode(token, {})).toBe(seconds)
			end
			t.expect(Duration.Encode("2 hours", {})).toBe(7200)
			t.expect(Duration.Encode("Permanent", {})).toBe(-1)
			t.expect(Duration.Encode(3600, {})).toBe(3600)
			for _, bad in { "abc", "0m", "5y", "", -3 } do
				t.expect((Duration.Encode(bad, {}))).toBeNil()
			end
		end)

		t.it("parses whole seconds in range and forever", function()
			t.expect(select(2, Duration.Parse(600, {}, {}))).toBe(600)
			t.expect(select(2, Duration.Parse(-1, {}, {}))).toBe(-1)
			for _, raw in { 0, -5, 1.5, 59, 400 * 86400, "600", true } do
				t.expect((Duration.Parse(raw, {}, {}))).toBe(false)
			end
			t.expect((Duration.Parse(-1, { Options = { Forever = false } }, {}))).toBe(false)
			t.expect((Duration.Parse(30, { Options = { Min = 10 } }, {}))).toBe(true)
		end)

		t.it("suggests the six presets, with a typed custom duration first", function()
			t.expect(labels(Duration.Suggest("", {}, {}))).toEqual({ "10m", "1h", "1d", "7d", "30d", "forever" })
			local rows = Duration.Suggest("2h", {}, {})
			t.expect(labels(rows)).toEqual({ "2h", "10m", "1h", "1d", "7d", "30d", "forever" })
			t.expect(Duration.Encode(rows[1].Value, {})).toBe(7200)
			t.expect(labels(Duration.Suggest("1h", {}, {}))).toEqual({ "10m", "1h", "1d", "7d", "30d", "forever" })
			t.expect(labels(Duration.Suggest("", { Options = { Forever = false } }, {}))).toEqual({ "10m", "1h", "1d", "7d", "30d" })
		end)
	end)

	t.describe("Text", function()
		local Text = ArgTypes.Text
		local SPAN = { Options = { Span = true } }

		t.it("parses trimmed, non-blank, valid text within its limits", function()
			t.expect(select(2, Text.Parse("  being rude  ", {}, {}))).toBe("being rude")
			for _, raw in { "", "   ", string.rep("a", 65), "bad\255utf8", "two\nlines", "tab\there", 5 } do
				t.expect((Text.Parse(raw, {}, {}))).toBe(false)
			end
			t.expect((Text.Parse(string.rep("a", 200), SPAN, {}))).toBe(true)
			t.expect((Text.Parse(string.rep("a", 401), SPAN, {}))).toBe(false)
			t.expect((Text.Parse(string.rep("a", 11), { Options = { MaxLength = 10 } }, {}))).toBe(false)
			t.expect((Text.Parse(string.rep("é", 10), { Options = { MaxLength = 10 } }, {}))).toBe(true) -- characters, not bytes
		end)

		t.it("encodes plain text as one string and refuses over-long text", function()
			t.expect(Text.Encode(" hi ", {})).toBe("hi")
			t.expect((Text.Encode(string.rep("a", 65), {}))).toBeNil()
			t.expect((Text.Encode("", {}))).toBeNil()
		end)

		t.it("spans long text over slots split on UTF-8 boundaries, and joins back exactly", function()
			local text = string.rep("é", 50) .. " and " .. string.rep("🦑", 20) .. "!"
			local chunks = Text.Encode(text, SPAN)
			t.expect(type(chunks)).toBe("table")
			t.expect(#chunks).toBe(3) -- 186 bytes; cuts back off to character starts
			for _, chunk in chunks do
				t.expect(fitsWire(chunk)).toBe(true)
			end
			t.expect(table.concat(chunks)).toBe(text)
			-- The dispatcher's join: raw strings from the span slot on, stopping at the Confirm boolean.
			local raw: { any } = { "u:202" }
			for _, chunk in chunks do
				table.insert(raw, chunk)
			end
			table.insert(raw, true)
			local joined, last = ArgWalk.span(raw, 2)
			t.expect(last).toBe(#raw - 1)
			t.expect(select(2, Text.Parse(joined, SPAN, {}))).toBe(text)
			t.expect(Text.Encode("short", SPAN)).toEqual({ "short" })
			t.expect((Text.Encode(text, SPAN, 2))).toBeNil()
			t.expect(#Text.Encode(text, SPAN, 3)).toBe(3)
		end)

		t.it("suggests the typed text, Dim when Parse would refuse it", function()
			t.expect(Text.Suggest("", {}, {})).toEqual({})
			t.expect(Text.Suggest(" hello ", {}, {})).toEqual({ { Label = "hello", Value = "hello" } })
			t.expect(Text.Suggest(string.rep("a", 65), {}, {})[1].Dim).toBe(true)
		end)
	end)

	t.describe("Choice", function()
		local Choice = ArgTypes.Choice
		local DEF = { Options = { Choices = { "on", "off" } } }

		t.it("parses only the exact choices and encodes case-insensitively", function()
			t.expect(select(2, Choice.Parse("off", DEF, {}))).toBe("off")
			for _, raw in { "ON", "maybe", "", 1 } do
				t.expect((Choice.Parse(raw, DEF, {}))).toBe(false)
			end
			t.expect((Choice.Parse("on", {}, {}))).toBe(false)
			t.expect(Choice.Encode(" ON ", DEF)).toBe("on")
			t.expect((Choice.Encode("maybe", DEF))).toBeNil()
			t.expect(labels(Choice.Suggest("", DEF, {}))).toEqual({ "on", "off" })
		end)
	end)

	t.describe("Item", function()
		local Item = ArgTypes.Item

		t.it("parses coins, xp, items and skins; refuses specials and unknown ids", function()
			local env = makeEnv()
			t.expect(select(2, Item.Parse("coins", {}, env)).Kind).toBe("Coins")
			t.expect(select(2, Item.Parse("xp", {}, env)).Kind).toBe("Xp")
			t.expect(select(2, Item.Parse("coins", {}, env)).Id).toBeNil()
			t.expect(select(2, Item.Parse("InkAK", {}, env))).toEqual({ Kind = "Item", Id = "InkAK", Name = "Ink AK" })
			t.expect(select(2, Item.Parse("InkAK_Koi", {}, env))).toEqual({ Kind = "Item", Id = "InkAK", SkinId = "InkAK_Koi", Name = "Koi" })
			for _, id in { "SwellRoller", "BucketHat", "InkGrenade" } do
				t.expect((Item.Parse(id, {}, env))).toBe(true)
			end
			local ok, reason = Item.Parse("TidalSlam", {}, env)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("Specials unlock by level and can't be given")
			for _, raw in { "OldBomb", "Nope", "Coins", "Default", "", 5 } do
				t.expect((Item.Parse(raw, {}, env))).toBe(false)
			end
		end)

		t.it("suggests coins, xp, the arsenal, other weapons, skins, then cosmetics", function()
			local rows = Item.Suggest("", {}, makeEnv())
			t.expect(labels(rows)).toEqual({ "coins", "xp", "InkAK", "InkGrenade", "SwellRoller", "InkAK_Koi", "BucketHat" })
			t.expect(rowFor(rows, "InkAK").Aliases).toEqual({ "Ink AK" })
		end)

		t.it("works without a catalog on the client and refuses ids on a server without one", function()
			local env = makeEnv({ ItemCatalog = NONE })
			t.expect(labels(Item.Suggest("InkAK", {}, env))).toEqual({ "coins", "xp", "InkAK" })
			t.expect(labels(Item.Suggest("XP", {}, env))).toEqual({ "coins", "xp" })
			t.expect((Item.Parse("coins", {}, env))).toBe(true)
			t.expect((Item.Parse("InkAK", {}, env))).toBe(false)
			t.expect(Item.Encode("COINS", {})).toBe("coins")
			t.expect(Item.Encode("InkAK", {})).toBe("InkAK")
		end)

		t.it("matches the live ItemCatalog: every suggestion parses, specials never appear", function()
			local env = makeEnv({ ItemCatalog = ItemCatalog })
			for _, row in Item.Suggest("", {}, env) do
				local ok, value = Item.Parse(row.Value, {}, env)
				if not ok then
					t.fail("suggested item does not parse: " .. tostring(row.Value) .. " (" .. tostring(value) .. ")")
				end
			end
			for id, item in ItemCatalog.Items :: any do
				if item.Kind == "Special" then
					t.expect(rowFor(Item.Suggest("", {}, env), id)).toBeNil()
					t.expect((Item.Parse(id, {}, env))).toBe(false)
				end
			end
			for skinId, skin in ItemCatalog.Skins :: any do
				local ok, value = Item.Parse(skinId, {}, env)
				t.expect(ok).toBe(true)
				t.expect(value.Id).toBe(skin.ItemId)
				t.expect(value.SkinId).toBe(skinId)
			end
		end)
	end)

	t.describe("Weapon, Map, Mode, Team", function()
		t.it("Weapon: catalog weapons only, Hidden last", function()
			local env = makeEnv()
			t.expect(labels(ArgTypes.Weapon.Suggest("", {}, env))).toEqual({ "InkAK", "SwellRoller" })
			t.expect(select(2, ArgTypes.Weapon.Parse("InkAK", {}, env))).toBe("InkAK")
			for _, raw in { "InkGrenade", "TidalSlam", "Nope", "" } do
				t.expect((ArgTypes.Weapon.Parse(raw, {}, env))).toBe(false)
			end
			local live = makeEnv({ ItemCatalog = ItemCatalog })
			for _, row in ArgTypes.Weapon.Suggest("", {}, live) do
				t.expect((ArgTypes.Weapon.Parse(row.Value, {}, live))).toBe(true)
			end
		end)

		t.it("Map: env.MapInfo as a list or keyed by id, test maps last", function()
			local env = makeEnv()
			t.expect(labels(ArgTypes.Map.Suggest("", {}, env))).toEqual({ "Tidewater", "TestArena" })
			t.expect(select(2, ArgTypes.Map.Parse("Tidewater", {}, env))).toBe("Tidewater")
			t.expect((ArgTypes.Map.Parse("Atlantis", {}, env))).toBe(false)
			local keyed = makeEnv({ MapInfo = { Tidewater = { DisplayName = "Tidewater Plaza", IsTestMap = false } } })
			t.expect((ArgTypes.Map.Parse("Tidewater", {}, keyed))).toBe(true)
			local unknown = makeEnv({ MapInfo = NONE })
			t.expect(labels(ArgTypes.Map.Suggest("Tide", {}, unknown))).toEqual({ "Tide" })
			t.expect((ArgTypes.Map.Parse("Tidewater", {}, unknown))).toBe(false)
		end)

		t.it("Mode: the ModeCatalog module or a list, Hidden modes last", function()
			local env = makeEnv()
			local rows = ArgTypes.Mode.Suggest("", {}, env)
			t.expect(rows[1].Label).toBe("TurfWar")
			t.expect(rows[#rows].Label).toBe("Dummy")
			t.expect(select(2, ArgTypes.Mode.Parse("TurfWar", {}, env))).toBe("TurfWar")
			t.expect((ArgTypes.Mode.Parse("Nope", {}, env))).toBe(false)
			local list = makeEnv({ ModeCatalog = { { Id = "Duel", DisplayName = "Duels", SortOrder = 1, Hidden = false } } })
			t.expect(labels(ArgTypes.Mode.Suggest("", {}, list))).toEqual({ "Duel" })
			t.expect((ArgTypes.Mode.Parse("Duel", {}, list))).toBe(true)
		end)

		t.it("Team: numeric ids from env.Teams", function()
			local env = makeEnv()
			local rows = ArgTypes.Team.Suggest("", {}, env)
			t.expect(labels(rows)).toEqual({ "Tangerine", "Cobalt" })
			t.expect(rows[1].Value).toBe(1)
			t.expect(select(2, ArgTypes.Team.Parse(2, {}, env))).toBe(2)
			for _, raw in { 3, "1", 1.5, 0 / 0 } do
				t.expect((ArgTypes.Team.Parse(raw, {}, env))).toBe(false)
			end
			t.expect(ArgTypes.Team.Encode("2", {})).toBe(2)
			t.expect((ArgTypes.Team.Encode("Cobalt", {}))).toBeNil()
		end)
	end)

	t.describe("User and Confirm", function()
		t.it("User: usernames or UserIds, strictly", function()
			local User = ArgTypes.User
			for _, raw in { "Roblox", "liam_admin", "123456", " Builderman " } do
				t.expect((User.Parse(raw, {}, {}))).toBe(true)
			end
			t.expect(select(2, User.Parse(" Builderman ", {}, {}))).toBe("Builderman")
			for _, raw in { "ab", "a__b", "_abc", "abc_", "has space", string.rep("a", 21), string.rep("1", 23), "", 5 } do
				t.expect((User.Parse(raw, {}, {}))).toBe(false)
			end
			t.expect(User.Suggest("Roblox", {}, {})).toEqual({ { Label = "Roblox", Value = "Roblox" } })
			t.expect(User.Suggest("a b", {}, {})[1].Dim).toBe(true)
			t.expect(User.Suggest("", {}, {})).toEqual({})
		end)

		t.it("Confirm: only true parses", function()
			local Confirm = ArgTypes.Confirm
			t.expect(select(2, Confirm.Parse(true, {}, {}))).toBe(true)
			local ok, reason = Confirm.Parse(false, {}, {})
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("Cancelled")
			for _, raw in { "true", "yes", 1 } :: { any } do
				t.expect((Confirm.Parse(raw, {}, {}))).toBe(false)
			end
			t.expect((Confirm.Parse(nil, {}, {}))).toBe(false)
			t.expect(labels(Confirm.Suggest("", {}, {}))).toEqual({ "yes", "no" })
			t.expect(Confirm.Encode("Yes", {})).toBe(true)
			t.expect(Confirm.Encode("n", {})).toBe(false)
			t.expect((Confirm.Encode("maybe", {}))).toBeNil()
		end)
	end)

	t.describe("wire limits", function()
		t.it("every suggested value encodes to a DebugCommand-safe wire value that parses back", function()
			local env = makeEnv()
			local defs: { [string]: any } = {
				Player = { Options = { Bots = true } },
				Players = { Options = { Bots = true } },
				Number = { Options = { Min = 1, Max = 1000000, Integer = true } },
				Duration = {},
				Text = { Options = { Span = true } },
				Choice = { Options = { Choices = { "on", "off" } } },
				Item = {},
				Weapon = {},
				Map = {},
				Mode = {},
				Team = {},
				User = {},
				Confirm = {},
			}
			local typed: { [string]: string } = { Number = "2500", Duration = "3d", Text = string.rep("ink ", 40), User = "Roblox" }
			for _, name in TYPE_NAMES do
				local argType = (ArgTypes :: any)[name]
				local def = defs[name]
				for _, row in argType.Suggest(typed[name] or "", def, env) do
					if row.Dim then
						continue
					end
					t.expect(type(row.Label)).toBe("string")
					local wire, why = argType.Encode(row.Value, def)
					if wire == nil then
						t.fail(string.format("%s could not encode %s: %s", name, tostring(row.Value), tostring(why)))
						continue
					end
					local pieces = if type(wire) == "table" then wire else { wire }
					for _, piece in pieces do
						if not fitsWire(piece) then
							t.fail(string.format("%s encoded %s to an unsafe wire value", name, tostring(row.Value)))
						end
					end
					local raw = if type(wire) == "table" then table.concat(wire) else wire
					local ok, value = argType.Parse(raw, def, env)
					-- Confirm's "no" is a valid wire value that Parse refuses on purpose.
					if not ok and not (name == "Confirm" and raw == false) then
						t.fail(string.format("%s did not parse its own %s: %s", name, tostring(raw), tostring(value)))
					end
				end
			end
		end)
	end)
end
