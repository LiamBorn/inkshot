--!strict
--[[
	AdminService (server helper, admin panel 2026-10-08; CONTRACT §4): the request pipeline on an
	isolated runtime (AdminService.new) with fake effects, fake players and fake arg types. Replies
	are captured from the Fire effect. Covers: non-admin refusal, kick / ban never hitting an admin,
	bad args, defaults, confirm, spans, Studio dry runs, errors, audit, catalog push / pull, the
	IsAdmin attribute, registration names, and the four server commands (help, admins, logs, heal)
	with the real shared ArgTypes (skipped while they are missing).
	Follow-up (client request): AdminResult Data.Arg names the refused prompt, and a skipped optional
	Span text (kick-shaped { "u:2", true }) takes its Default.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local AdminService = require(ServerScriptService.Server.Services.AdminService) :: any
local Guards = require(ServerScriptService.Server.Services.AdminService.Guards) :: any
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local ADMIN = 2353469988
local OTHER_ADMIN = 68666864
local PLAYER = 1001

local QUIET = { Info = function(...: any) end }
-- ctx.CallerId asks CharacterService: a stub keeps the specs off the real (uninitialised) one.
local NO_SERVICES = { CharacterService = { GetCombatantByPlayer = function(): any
	return nil
end } }

local function sharedModule(name: string): any
	local folder = ReplicatedStorage.Shared:FindFirstChild("Admin")
	local module = if folder then folder:FindFirstChild(name) else nil
	if module == nil then
		return nil
	end
	local ok, value = pcall(require, module)
	return if ok then value else nil
end

local ArgWalk = sharedModule("ArgWalk")
local ArgTypes = sharedModule("ArgTypes")

local function fakePlayer(userId: number, name: string?, deployed: boolean?): any
	local attributes: { [string]: any } = { Deployed = deployed ~= false }
	local label = name or ("Fake" .. userId)
	return {
		Name = label,
		DisplayName = label,
		UserId = userId,
		GetAttribute = function(_self: any, key: string): any
			return attributes[key]
		end,
		SetAttribute = function(_self: any, key: string, value: any)
			attributes[key] = value
		end,
	}
end

-- Fake arg types: Word (string), Count (number, Options.Max), Who (comma-separated "u:<id>" or "me"),
-- Text (string; Span joins slots).
local FakeTypes = {
	Word = {
		Parse = function(raw: any, _def: any, _env: any): (boolean, any)
			if type(raw) ~= "string" or raw == "" then
				return false, "Pick a word"
			end
			return true, raw
		end,
	},
	Count = {
		Parse = function(raw: any, def: any, _env: any): (boolean, any)
			if type(raw) ~= "number" then
				return false, "Pick a number"
			end
			local options = def.Options or {}
			if options.Max ~= nil and raw > options.Max then
				return false, "Too big"
			end
			return true, math.floor(raw)
		end,
	},
	Who = {
		Parse = function(raw: any, _def: any, env: any): (boolean, any)
			if type(raw) ~= "string" then
				return false, "Pick players"
			end
			local targets = {}
			for _, token in string.split(raw, ",") do
				local player: any = nil
				if token == "me" then
					player = env.Caller
				else
					local id = tonumber(string.match(token, "^u:(%d+)$"))
					for _, candidate in env.Players do
						if candidate.UserId == id then
							player = candidate
						end
					end
				end
				if player == nil then
					return false, "That player isn't in this server"
				end
				table.insert(targets, { Kind = "Player", Player = player, UserId = player.UserId, Name = player.Name })
			end
			return true, targets
		end,
	},
	Text = {
		Parse = function(raw: any, _def: any, _env: any): (boolean, any)
			if type(raw) ~= "string" then
				return false, "Type some text"
			end
			return true, raw
		end,
	},
}

type Harness = {
	Runtime: any,
	Sent: { { Player: any, Payload: any } },
	Warnings: { string },
	Players: { any },
	Studio: boolean,
	Admin: any,
	Player: any,
}

local function harness(commands: { any }, options: { [string]: any }?): Harness
	local opts = options or {}
	local admin = fakePlayer(ADMIN, "LiamBorn")
	local other = fakePlayer(OTHER_ADMIN, "Night")
	local player = fakePlayer(PLAYER, "Guest")
	local h: any = {
		Sent = {},
		Warnings = {},
		Players = { admin, other, player },
		Studio = opts.Studio == true,
		Admin = admin,
		Player = player,
	}
	h.Runtime = AdminService.new({
		Admins = opts.Admins or { ADMIN, OTHER_ADMIN },
		Commands = commands,
		ArgTypes = opts.ArgTypes or FakeTypes,
		ArgWalk = ArgWalk,
		Services = opts.Services or NO_SERVICES,
		Actions = false,
		Logger = QUIET,
		Warn = function(message: string)
			table.insert(h.Warnings, message)
		end,
		Effects = {
			IsStudio = function(): boolean
				return h.Studio
			end,
			Now = function(): number
				return 5000
			end,
			Fire = function(target: any, payload: any)
				table.insert(h.Sent, { Player = target, Payload = payload })
			end,
			FireAll = function(_payload: any) end,
			GetEnv = function(caller: any): { [string]: any }
				return {
					Caller = caller,
					Players = h.Players,
					Teams = {},
					Bots = {},
					IsDeployed = function(p: any): boolean
						return p:GetAttribute("Deployed") == true
					end,
					TeamOf = function(_p: any): number?
						return nil
					end,
				}
			end,
		},
	})
	return h :: Harness
end

local function lastReply(h: Harness): any
	local entry = h.Sent[#h.Sent]
	return if entry then entry.Payload else nil
end

local function counter(name: string, args: { any }?, extra: { [string]: any }?): ({ [string]: any }, { calls: number, last: { any }?, ctx: any })
	local seen: any = { calls = 0 }
	local def: { [string]: any } = {
		Name = name,
		Group = "Tools",
		Description = "test command " .. name,
		Args = args or {},
		Run = function(ctx: any, ...: any): any
			seen.calls += 1
			seen.last = table.pack(...)
			seen.ctx = ctx
			return ctx.Ok("ran %s", name)
		end,
	}
	for key, value in extra or {} do
		def[key] = value
	end
	return def, seen
end

return function(t: TestKit.Context)
	if ArgWalk == nil then
		t.skip("AdminService pipeline (needs ReplicatedStorage.Shared.Admin.ArgWalk)", function() end)
		return
	end

	t.describe("admin check", function()
		t.it("refuses a player who isn't on the list, in Studio too, without running anything", function()
			local def, seen = counter("ping")
			local h = harness({ def }, { Studio = true })
			local result = h.Runtime:Dispatch(h.Player, "ping", {})
			t.expect(result.Ok).toBe(false)
			t.expect(result.Text).toBe("You're not an admin")
			t.expect(seen.calls).toBe(0)
			local reply = lastReply(h)
			t.expect(reply.Kind).toBe("AdminResult")
			t.expect(reply.Data.Ok).toBe(false)
			t.expect(reply.Data.Command).toBe("ping")
			-- (audit 2026-11-12, D3 / server_meta#11) the refused attempt is audited, marked Refused: nothing ran
			local audited = h.Runtime:GetAudit():List()
			t.expect(#audited).toBe(1)
			t.expect(audited[1].Refused).toBe(true)
			t.expect(audited[1].Ok).toBe(false)
		end)

		t.it("runs for a listed admin and replies Ok", function()
			local def, seen = counter("ping")
			local h = harness({ def })
			local result = h.Runtime:Dispatch(h.Admin, "ping", {})
			t.expect(result.Ok).toBe(true)
			t.expect(result.Text).toBe("ran ping")
			t.expect(seen.calls).toBe(1)
			t.expect(seen.ctx.Caller).toBe(h.Admin)
			t.expect(lastReply(h).Data.Ok).toBe(true)
		end)

		t.it("looks commands up by exact name only", function()
			local def, seen = counter("ping", nil, { Aliases = { "pong" } })
			local h = harness({ def })
			t.expect(h.Runtime:Dispatch(h.Admin, "pong", {}).Text).toBe("Unknown command")
			t.expect(h.Runtime:Dispatch(h.Admin, "PING", {}).Text).toBe("Unknown command")
			t.expect(h.Runtime:Dispatch(h.Admin, "Admin.ping", {}).Text).toBe("Unknown command")
			t.expect(seen.calls).toBe(0)
		end)
	end)

	t.describe("arguments", function()
		t.it("refuses {} and {1, 2, 3} for a command with one required arg", function()
			local def, seen = counter("say", { { Name = "word", Type = "Word" } })
			local h = harness({ def })
			t.expect(h.Runtime:Dispatch(h.Admin, "say", {}).Text).toBe("Missing word")
			t.expect(h.Runtime:Dispatch(h.Admin, "say", { 1, 2, 3 }).Text).toBe("Too many arguments")
			t.expect(h.Runtime:Dispatch(h.Admin, "say", { 1 }).Text).toBe("Pick a word")
			t.expect(seen.calls).toBe(0)
			t.expect(h.Runtime:Dispatch(h.Admin, "say", { "hi" }).Ok).toBe(true)
			t.expect(seen.last and seen.last[1]).toBe("hi")
		end)

		t.it("fills a missing optional arg with its Default (parsed like a wire value), \"\" included", function()
			local def, seen = counter("count", {
				{ Name = "word", Type = "Word" },
				{ Name = "n", Type = "Count", Optional = true, Default = 3.7 },
			})
			local h = harness({ def })
			t.expect(h.Runtime:Dispatch(h.Admin, "count", { "a" }).Ok).toBe(true)
			t.expect(seen.last and seen.last[2]).toBe(3)
			t.expect(h.Runtime:Dispatch(h.Admin, "count", { "a", "" }).Ok).toBe(true)
			t.expect(seen.last and seen.last[2]).toBe(3)
			t.expect(h.Runtime:Dispatch(h.Admin, "count", { "a", 9 }).Ok).toBe(true)
			t.expect(seen.last and seen.last[2]).toBe(9)
		end)

		t.it("refuses non-list args and more than 8 slots", function()
			local def = counter("free", { { Name = "word", Type = "Word", Optional = true } })
			local h = harness({ def })
			t.expect(h.Runtime:Dispatch(h.Admin, "free", { Command = "x" } :: any).Text).toBe("Bad arguments")
			t.expect(h.Runtime:Dispatch(h.Admin, "free", { 1, 2, 3, 4, 5, 6, 7, 8, 9 }).Text).toBe("Too many arguments")
		end)

		t.it("activates When args from the wire values and checks their count", function()
			local def, seen = counter("give", {
				{ Name = "what", Type = "Word" },
				{ Name = "amount", Type = "Count", When = { Arg = "what", Is = { "coins" } } },
			})
			local h = harness({ def })
			t.expect(h.Runtime:Dispatch(h.Admin, "give", { "coins" }).Text).toBe("Missing amount")
			t.expect(h.Runtime:Dispatch(h.Admin, "give", { "coins", 5 }).Ok).toBe(true)
			t.expect(seen.last and seen.last[2]).toBe(5)
			t.expect(h.Runtime:Dispatch(h.Admin, "give", { "hat", 5 }).Text).toBe("Too many arguments")
			t.expect(h.Runtime:Dispatch(h.Admin, "give", { "hat" }).Ok).toBe(true)
		end)

		t.it("joins a Span text over the remaining slots", function()
			local def, seen = counter("announce", { { Name = "text", Type = "Text", Options = { Span = true } } })
			local h = harness({ def })
			t.expect(h.Runtime:Dispatch(h.Admin, "announce", { "hello ", "wor", "ld" }).Ok).toBe(true)
			t.expect(seen.last and seen.last[1]).toBe("hello world")
			t.expect(h.Runtime:Dispatch(h.Admin, "announce", { "hello", 5 }).Text).toBe("Too many arguments")
		end)

		t.it("needs the confirm flag last for Confirm commands", function()
			local def, seen = counter("wipe", { { Name = "word", Type = "Word" } }, { Confirm = true })
			local h = harness({ def })
			t.expect(h.Runtime:Dispatch(h.Admin, "wipe", { "x" }).Text).toBe("Confirm to run wipe")
			t.expect(h.Runtime:Dispatch(h.Admin, "wipe", { "x", false }).Text).toBe("Confirm to run wipe")
			t.expect(h.Runtime:Dispatch(h.Admin, "wipe", { "x", "true" }).Text).toBe("Confirm to run wipe")
			t.expect(h.Runtime:Dispatch(h.Admin, "wipe", { true }).Text).toBe("Missing word")
			t.expect(seen.calls).toBe(0)
			t.expect(h.Runtime:Dispatch(h.Admin, "wipe", { "x", true }).Ok).toBe(true)
			t.expect(seen.ctx.Raw).toEqual({ "x" })
		end)

		t.it("re-checks Needs = \"Body\" on the parsed targets", function()
			local def, seen = counter("poke", { { Name = "who", Type = "Who", Needs = "Body" } })
			local h = harness({ def })
			h.Player:SetAttribute("Deployed", false)
			t.expect(h.Runtime:Dispatch(h.Admin, "poke", { "u:" .. PLAYER }).Text).toBe("Guest isn't in the round")
			h.Admin:SetAttribute("Deployed", false)
			t.expect(h.Runtime:Dispatch(h.Admin, "poke", { "me" }).Text).toBe("You aren't in the round")
			t.expect(seen.calls).toBe(0)
		end)
	end)

	t.describe("refused prompt (Data.Arg)", function()
		local function argOf(h: Harness): any
			return lastReply(h).Data.Arg
		end

		t.it("names the active arg a parse failure, a missing arg or a bodiless target is about", function()
			local say = counter("say", { { Name = "word", Type = "Word" } })
			local give = counter("give", {
				{ Name = "what", Type = "Word" },
				{ Name = "amount", Type = "Count", When = { Arg = "what", Is = { "coins" } } },
			})
			local poke = counter("poke", { { Name = "word", Type = "Word" }, { Name = "who", Type = "Who", Needs = "Body" } })
			local h = harness({ say, give, poke })
			t.expect(h.Runtime:Dispatch(h.Admin, "say", { 1 }).Arg).toBe(1)
			t.expect(argOf(h)).toBe(1)
			t.expect(h.Runtime:Dispatch(h.Admin, "say", {}).Arg).toBe(1)
			t.expect(argOf(h)).toBe(1)
			t.expect(h.Runtime:Dispatch(h.Admin, "give", { "coins" }).Text).toBe("Missing amount")
			t.expect(argOf(h)).toBe(2)
			t.expect(h.Runtime:Dispatch(h.Admin, "give", { "coins", "lots" }).Text).toBe("Pick a number")
			t.expect(argOf(h)).toBe(2)
			t.expect(h.Runtime:Dispatch(h.Admin, "poke", { "x", "u:999" }).Text).toBe("That player isn't in this server")
			t.expect(argOf(h)).toBe(2)
			h.Player:SetAttribute("Deployed", false)
			t.expect(h.Runtime:Dispatch(h.Admin, "poke", { "x", "u:" .. PLAYER }).Text).toBe("Guest isn't in the round")
			t.expect(argOf(h)).toBe(2)
		end)

		t.it("names the arg a guard or the kick / ban rule returns", function()
			local aim = counter("aim", { { Name = "word", Type = "Word" }, { Name = "who", Type = "Who" } }, {
				Guards = { Guards.NotSelf(2) },
			})
			local kick = counter("kick", { { Name = "word", Type = "Word" }, { Name = "player", Type = "Who" } })
			local h = harness({ aim, kick })
			t.expect(h.Runtime:Dispatch(h.Admin, "aim", { "x", "me" }).Text).toBe("You can't target yourself")
			t.expect(argOf(h)).toBe(2)
			t.expect(h.Runtime:Dispatch(h.Admin, "kick", { "x", "u:" .. OTHER_ADMIN }).Text).toBe("You can't kick an admin")
			t.expect(argOf(h)).toBe(2)
		end)

		t.it("leaves Arg out when no single arg is at fault", function()
			local say, seen = counter("say", { { Name = "word", Type = "Word" } })
			local wipe = counter("wipe", nil, { Confirm = true })
			local here = counter("here", nil, { Guards = { Guards.HasBody() } })
			local stray = counter("stray", { { Name = "word", Type = "Word" } }, {
				Guards = {
					function(): (string?, number?)
						return "nope", 7 -- not an active arg
					end,
				},
			})
			local h = harness({ say, wipe, here, stray })
			t.expect(h.Runtime:Dispatch(h.Admin, "say", { "a", "b" }).Text).toBe("Too many arguments")
			t.expect(argOf(h)).toBeNil()
			t.expect(h.Runtime:Dispatch(h.Admin, "wipe", {}).Text).toBe("Confirm to run wipe")
			t.expect(argOf(h)).toBeNil()
			t.expect(h.Runtime:Dispatch(h.Player, "say", { 1 }).Text).toBe("You're not an admin")
			t.expect(argOf(h)).toBeNil()
			h.Admin:SetAttribute("Deployed", false)
			t.expect(h.Runtime:Dispatch(h.Admin, "here", {}).Text).toBe("You need to be in the round")
			t.expect(argOf(h)).toBeNil()
			t.expect(h.Runtime:Dispatch(h.Admin, "stray", { "a" }).Text).toBe("nope")
			t.expect(argOf(h)).toBeNil()
			t.expect(h.Runtime:Dispatch(h.Admin, "say", { "a" }).Ok).toBe(true)
			t.expect(argOf(h)).toBeNil()
			t.expect(seen.calls).toBe(1)
		end)
	end)

	t.describe("skipped optional Span text", function()
		-- Shaped like kick: player, [reason (Span, Default)], confirm.
		local function eject(): ({ [string]: any }, any)
			return counter("eject", {
				{ Name = "player", Type = "Who" },
				{ Name = "reason", Type = "Text", Optional = true, Default = "No reason given", Options = { Span = true } },
			}, { Confirm = true })
		end

		t.it("takes the Default when no strings are sent for it ({ player, true })", function()
			local def, seen = eject()
			local h = harness({ def })
			local result = h.Runtime:Dispatch(h.Admin, "eject", { "u:" .. PLAYER, true })
			t.expect(result.Ok).toBe(true)
			t.expect(seen.last and seen.last[1][1].UserId).toBe(PLAYER)
			t.expect(seen.last and seen.last[2]).toBe("No reason given")
			t.expect(seen.ctx.Raw).toEqual({ "u:" .. PLAYER })
		end)

		t.it('takes the Default for "", and joins a given reason over its slots', function()
			local def, seen = eject()
			local h = harness({ def })
			t.expect(h.Runtime:Dispatch(h.Admin, "eject", { "u:" .. PLAYER, "", true }).Ok).toBe(true)
			t.expect(seen.last and seen.last[2]).toBe("No reason given")
			t.expect(h.Runtime:Dispatch(h.Admin, "eject", { "u:" .. PLAYER, "bad ", "manners", true }).Ok).toBe(true)
			t.expect(seen.last and seen.last[2]).toBe("bad manners")
			t.expect(seen.calls).toBe(2)
		end)

		t.it("still needs the confirm flag and refuses junk after the reason", function()
			local def, seen = eject()
			local h = harness({ def })
			t.expect(h.Runtime:Dispatch(h.Admin, "eject", { "u:" .. PLAYER }).Text).toBe("Confirm to run eject")
			t.expect(h.Runtime:Dispatch(h.Admin, "eject", { "u:" .. PLAYER, "x", 5, true }).Text).toBe("Too many arguments")
			t.expect(h.Runtime:Dispatch(h.Admin, "eject", { true }).Text).toBe("Missing player")
			t.expect(lastReply(h).Data.Arg).toBe(1)
			t.expect(seen.calls).toBe(0)
		end)
	end)

	t.describe("target rule", function()
		t.it("never lets kick or ban hit another admin, even without a guard", function()
			local kick, kicked = counter("kick", { { Name = "player", Type = "Who" } })
			local ban, banned = counter("ban", { { Name = "player", Type = "Who" } })
			local h = harness({ kick, ban })
			t.expect(h.Runtime:Dispatch(h.Admin, "kick", { "u:" .. OTHER_ADMIN }).Text).toBe("You can't kick an admin")
			t.expect(h.Runtime:Dispatch(h.Admin, "ban", { "u:" .. PLAYER .. ",u:" .. OTHER_ADMIN }).Text).toBe("You can't ban an admin")
			t.expect(kicked.calls + banned.calls).toBe(0)
			t.expect(h.Runtime:Dispatch(h.Admin, "kick", { "u:" .. PLAYER }).Ok).toBe(true)
			t.expect(kicked.calls).toBe(1)
		end)
	end)

	t.describe("running", function()
		t.it("gives Studio dry runs ctx.DryRun only in Studio", function()
			local def, seen = counter("risky", nil, { StudioDryRun = true })
			local h = harness({ def }, { Studio = true })
			h.Runtime:Dispatch(h.Admin, "risky", {})
			t.expect(seen.ctx.DryRun).toBe(true)
			t.expect(seen.ctx.IsStudio).toBe(true)
			h.Studio = false
			h.Runtime:Dispatch(h.Admin, "risky", {})
			t.expect(seen.ctx.DryRun).toBe(false)
			local entries = h.Runtime:GetAudit():List()
			t.expect(entries[1].DryRun).toBe(false)
			t.expect(entries[2].DryRun).toBe(true)
		end)

		t.it("answers \"Something went wrong\" when Run throws, and reports it", function()
			local h = harness({
				{
					Name = "boom",
					Group = "Tools",
					Description = "throws",
					Run = function(_ctx: any): any
						error("kaboom")
					end,
				},
			})
			local result = h.Runtime:Dispatch(h.Admin, "boom", {})
			t.expect(result.Ok).toBe(false)
			t.expect(result.Text).toBe("Something went wrong")
			t.expect(#h.Warnings).toBe(1)
			t.expect(string.find(h.Warnings[1], "kaboom", 1, true) ~= nil).toBe(true)
			t.expect(string.find(lastReply(h).Text, "kaboom", 1, true)).toBeNil()
		end)

		t.it("normalises what Run returns and caps result lines", function()
			local h = harness({
				{ Name = "nothing", Group = "Tools", Description = "returns nil", Run = function(_ctx: any): any
					return nil
				end },
				{ Name = "many", Group = "Tools", Description = "many lines", Run = function(ctx: any): any
					local lines = {}
					for index = 1, 20 do
						table.insert(lines, "line " .. index)
					end
					return ctx.Lines("lots", lines)
				end },
			})
			t.expect(h.Runtime:Dispatch(h.Admin, "nothing", {}).Text).toBe("Done")
			local result = h.Runtime:Dispatch(h.Admin, "many", {})
			t.expect(#(result.Lines :: { string })).toBe(8)
			t.expect((result.Lines :: { string })[8]).toBe("... 13 more")
			t.expect(#lastReply(h).Data.Lines).toBe(8)
		end)

		t.it("audits every command that ran: who, what, args and result", function()
			local def = counter("say", { { Name = "word", Type = "Word" } })
			local h = harness({ def })
			h.Runtime:Dispatch(h.Admin, "say", { "hi" })
			h.Runtime:Dispatch(h.Admin, "say", {}) -- refused before Run: (audit 2026-11-12, server_meta#11) audited as Refused
			t.expect(#h.Runtime:GetAudit():List()).toBe(2)
			local entries: { any } = {}
			for _, entry in h.Runtime:GetAudit():List() do
				if entry.Refused == true then
					t.expect(entry.Ok).toBe(false)
					t.expect(entry.Command).toBe("say")
				else
					table.insert(entries, entry)
				end
			end
			t.expect(#entries).toBe(1)
			t.expect(entries[1].UserId).toBe(ADMIN)
			t.expect(entries[1].Name).toBe("LiamBorn")
			t.expect(entries[1].Command).toBe("say")
			t.expect(entries[1].Args).toEqual({ "hi" })
			t.expect(entries[1].Ok).toBe(true)
			t.expect(entries[1].At).toBe(5000)
		end)

		t.it("builds ctx per CONTRACT §4.5", function()
			local def, seen = counter("look", { { Name = "who", Type = "Who" } })
			local h = harness({ def })
			h.Runtime:Dispatch(h.Admin, "look", { "me" })
			local ctx = seen.ctx
			for _, key in { "Caller", "Command", "Args", "Ok", "Fail", "Lines", "Describe", "Services", "Admins", "Audit", "Log", "Effects", "Env", "Limits", "Catalog", "CombatantOf" } do
				t.expect(ctx[key]).never.toBeNil()
			end
			t.expect(ctx.Command.Name).toBe("look")
			t.expect(ctx.Describe(ctx.Args[1])).toBe("you")
			t.expect(ctx.Describe({ { Kind = "Player", Player = h.Player, UserId = PLAYER, Name = "Guest" } })).toBe("Guest")
			local everyone = {}
			for _, p in h.Players do
				table.insert(everyone, { Kind = "Player", Player = p, UserId = p.UserId, Name = p.Name })
			end
			t.expect(ctx.Describe(everyone)).toBe("everyone")
			t.expect(ctx.Describe({ everyone[1], everyone[3] })).toBe("2 players")
			t.expect(ctx.Fail("no %d", 5).Ok).toBe(false)
			t.expect(ctx.Ok("bad %d", "format").Ok).toBe(true) -- a bad format never throws
		end)
	end)

	t.describe("catalog and registration", function()
		t.it("builds the catalog by Order then Name, with no functions", function()
			local a = counter("zeta", nil, { Order = 5 })
			local b = counter("alpha", nil, { Order = 5 })
			local c = counter("first", nil, { Order = 1 })
			local d = counter("later")
			local h = harness({ a, b, c, d })
			local catalog = h.Runtime:GetCatalog()
			t.expect(catalog.Version).toBe(1)
			local names = {}
			for _, entry in catalog.Commands do
				table.insert(names, entry.Name)
				t.expect(entry.Run).toBeNil()
				t.expect(entry.Guards).toBeNil()
			end
			t.expect(names).toEqual({ "first", "alpha", "zeta", "later" })
			t.expect(catalog.Commands[4].Order).toBe(1000)
		end)

		t.it("sends the catalog to admins only, and answers the pull", function()
			local h = harness({ (counter("ping")) })
			t.expect(h.Runtime:SendCatalog(h.Player)).toBe(false)
			t.expect(#h.Sent).toBe(0)
			t.expect(h.Runtime:SendCatalog(h.Admin)).toBe(true)
			t.expect(lastReply(h).Kind).toBe("AdminCatalog")
			t.expect(lastReply(h).Data.Commands[1].Name).toBe("ping")
			h.Runtime:HandleCatalog(h.Player, {})
			t.expect(lastReply(h).Kind).toBe("AdminResult")
			t.expect(lastReply(h).Text).toBe("You're not an admin")
			h.Runtime:HandleCatalog(h.Admin, {})
			t.expect(lastReply(h).Kind).toBe("AdminCatalog")
		end)

		t.it("sets IsAdmin only for admins and pushes their catalog", function()
			local h = harness({ (counter("ping")) })
			h.Runtime:MarkPlayer(h.Player)
			t.expect(h.Player:GetAttribute("IsAdmin")).toBeNil()
			t.expect(#h.Sent).toBe(0)
			h.Runtime:MarkPlayer(h.Admin)
			t.expect(h.Admin:GetAttribute("IsAdmin")).toBe(true)
			t.expect(lastReply(h).Kind).toBe("AdminCatalog")
		end)

		t.it("registers Admin.<Name> and Admin.catalog with the sink, and late commands too", function()
			local names: { string } = {}
			local h = harness({ (counter("ping")) })
			h.Runtime:Attach(function(name: string, _handler: any): any
				table.insert(names, name)
				return function() end
			end)
			t.expect(h.Runtime:AddCommand((counter("late")))).toBe(true)
			table.sort(names)
			t.expect(names).toEqual({ "Admin.catalog", "Admin.late", "Admin.ping" })
		end)

		t.it("refuses invalid or clashing definitions", function()
			local h = harness({ (counter("ping", nil, { Aliases = { "pong" } })) })
			t.expect((h.Runtime:AddCommand((counter("pong"))))).toBe(false)
			t.expect((h.Runtime:AddCommand((counter("ping"))))).toBe(false)
			t.expect((h.Runtime:AddCommand((counter("catalog"))))).toBe(false)
			t.expect((h.Runtime:AddCommand((counter("Bad"))))).toBe(false)
			t.expect((h.Runtime:AddCommand((counter("x", { { Name = "a", Type = "Nope" } }))))).toBe(false)
			t.expect((h.Runtime:AddCommand({ Name = "norun", Group = "Tools", Description = "x" }))).toBe(false)
			t.expect((h.Runtime:AddCommand((counter("fn", nil, { Extra = { f = function() end } }))))).toBe(false)
		end)

		t.it("freezes stored definitions", function()
			local def = counter("ping")
			local h = harness({ def })
			local stored = h.Runtime:GetCommand("ping")
			t.expect(table.isfrozen(stored)).toBe(true)
			t.expect(stored).never.toBe(def)
		end)
	end)

	t.describe("effects", function()
		t.it("accepts the CONTRACT keys and refuses unknown ones", function()
			local h = harness({})
			t.expect(function()
				h.Runtime:SetEffects({ Explode = function() end })
			end).toThrow("unknown effect")
			for _, key in { "IsStudio", "Now", "Kick", "Ban", "Unban", "FilterBroadcast", "FilterForUser", "GetUserIdFromName", "Fire", "FireAll", "GetEnv" } do
				h.Runtime:SetEffects({ [key] = function() end })
			end
			h.Runtime:SetEffects(nil)
			t.expect(type(h.Runtime:GetEffects().Fire)).toBe("function")
		end)
	end)

	t.describe("server commands (real ArgTypes)", function()
		local ready = ArgTypes ~= nil and ArgTypes.Players ~= nil and ArgTypes.Number ~= nil and ArgTypes.Text ~= nil
		if not ready then
			t.skip("help / admins / logs / heal (needs Shared.Admin.ArgTypes Players, Number and Text)", function() end)
			return
		end
		local Commands = ServerScriptService.Server.Services.AdminService.Commands

		local function live(services: { [string]: any }?): Harness
			local h = harness({}, { ArgTypes = ArgTypes, Services = services })
			for _, name in { "help", "admins", "logs", "heal" } do
				local ok, problem = h.Runtime:AddCommand(Commands[name])
				if not ok then
					error(problem)
				end
			end
			return h
		end

		t.it("heal resets health and fills ink for living targets, and skips splatted ones", function()
			local calls: { string } = {}
			local alive: { [number]: boolean } = { [11] = true, [12] = false }
			local h = live({
				CharacterService = {
					GetCombatantByPlayer = function(_self: any, player: any): any
						return if player.UserId == ADMIN then { Id = 11 } elseif player.UserId == PLAYER then { Id = 12 } else nil
					end,
					AddInk = function(_self: any, id: number, amount: number)
						table.insert(calls, string.format("ink %d %d", id, amount))
					end,
				},
				DamageService = {
					IsAlive = function(_self: any, id: number): boolean
						return alive[id] == true
					end,
					ResetHealth = function(_self: any, id: number)
						table.insert(calls, "reset " .. id)
					end,
				},
			})
			local result = h.Runtime:Dispatch(h.Admin, "heal", {})
			t.expect(result.Ok).toBe(true)
			t.expect(result.Text).toBe("Healed you")
			t.expect(calls).toEqual({ "reset 11", "ink 11 100" })
			local splatted = h.Runtime:Dispatch(h.Admin, "heal", { "u:" .. PLAYER })
			t.expect(splatted.Ok).toBe(false)
			t.expect(#calls).toBe(2)
			h.Player:SetAttribute("Deployed", false)
			t.expect(h.Runtime:Dispatch(h.Admin, "heal", { "u:" .. PLAYER }).Ok).toBe(false)
		end)

		t.it("help lists the commands by group and explains one", function()
			local h = live()
			local all = h.Runtime:Dispatch(h.Admin, "help", {})
			t.expect(all.Ok).toBe(true)
			t.expect(all.Lines).toContain("Players: heal")
			t.expect(all.Lines).toContain("Tools: admins, help, logs")
			local one = h.Runtime:Dispatch(h.Admin, "help", { "hp" })
			t.expect(one.Text).toBe("heal (Players)")
			t.expect(h.Runtime:Dispatch(h.Admin, "help", { "nope" }).Ok).toBe(false)
		end)

		t.it("a kick-shaped command with the real Player and Text types takes the reason's Default when it is skipped", function()
			local h = live()
			local seen: any = {}
			t.expect(h.Runtime:AddCommand({
				Name = "eject",
				Group = "Moderation",
				Description = "kick-shaped",
				Confirm = true,
				Args = {
					{ Name = "player", Type = "Player" },
					{ Name = "reason", Type = "Text", Optional = true, Default = "No reason given", Options = { Span = true } },
				},
				Run = function(ctx: any, target: any, reason: string): any
					seen.target = target
					seen.reason = reason
					return ctx.Ok("ejected")
				end,
			})).toBe(true)
			t.expect(h.Runtime:Dispatch(h.Admin, "eject", { "u:" .. PLAYER, true }).Ok).toBe(true)
			t.expect(seen.target.UserId).toBe(PLAYER)
			t.expect(seen.reason).toBe("No reason given")
			local long = string.rep("a", 64)
			t.expect(h.Runtime:Dispatch(h.Admin, "eject", { "u:" .. PLAYER, long, "bc", true }).Ok).toBe(true)
			t.expect(seen.reason).toBe(long .. "bc")
			local bad = h.Runtime:Dispatch(h.Admin, "eject", { "u:999", true })
			t.expect(bad.Ok).toBe(false)
			t.expect(lastReply(h).Data.Arg).toBe(1)
		end)

		t.it("admins lists the admin UserIds and who is here", function()
			local h = live()
			local result = h.Runtime:Dispatch(h.Admin, "admins", {})
			t.expect(result.Text).toBe("2 admins, 2 in this server")
			t.expect(result.Lines).toEqual({ "LiamBorn (2353469988), in this server", "Night (68666864), in this server" })
		end)

		t.it("logs shows the newest admin actions first", function()
			local h = live()
			t.expect(h.Runtime:Dispatch(h.Admin, "logs", {}).Text).toBe("No admin actions on this server yet")
			h.Runtime:Dispatch(h.Admin, "admins", {})
			h.Runtime:Dispatch(h.Admin, "help", { "heal" })
			local result = h.Runtime:Dispatch(h.Admin, "logs", { 2 })
			t.expect(result.Ok).toBe(true)
			t.expect((result.Lines :: { string })[1]).toBe("0s ago LiamBorn: help heal, ok")
			t.expect((result.Lines :: { string })[2]).toBe("0s ago LiamBorn: admins, ok")
		end)
	end)
end
