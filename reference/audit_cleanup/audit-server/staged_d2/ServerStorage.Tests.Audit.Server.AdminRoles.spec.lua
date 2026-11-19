--!strict
-- Audit/Server (2026-11-13) decision 5 / server_meta#13: admin roles. Each command needs a capability (AdminConfig
-- Capabilities, else its Group). Both developers are Owner: every command exactly as before (no confirm added, no daily
-- total, the one cached catalog). A role that isn't Owner runs only its capabilities' commands, confirms its Economy
-- commands and has daily totals on them (this server's memory, per admin, from UTC midnight); a failed run spends
-- nothing. A runtime given its own Admins and no Roles (the other specs) makes every admin an Owner.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Admin = ServerScriptService.Server.Services.AdminService
local AdminConfig = require(Admin.AdminConfig) :: any
local AdminService = require(Admin) :: any
local Registry = require(Admin.Registry) :: any
local Roles = require(Admin.Roles) :: any
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local OWNER, OTHER_OWNER = 2353469988, 68666864
local MOD, HELPER = 3001, 3002
local DAY = 86400
local QUIET = { Debug = function() end, Info = function() end, Warn = function() end, Error = function() end }

-- A small role config: a Moderator with Tools + Economy (2 quest changes a day); any other admin a Helper (Tools).
local ROLES = {
	Members = { [OWNER] = "Owner", [MOD] = "Moderator" },
	DefaultRole = "Helper",
	Roles = {
		Owner = { All = true },
		Moderator = { Can = { "Tools", "Economy" } },
		Helper = { Can = { "Tools" } },
	},
	Capabilities = { questweek = "Economy" },
	EconomyDaily = { Quests = 2 },
}

local function sharedModule(name: string): any
	local folder = ReplicatedStorage.Shared:FindFirstChild("Admin")
	local module = if folder then folder:FindFirstChild(name) else nil
	if module == nil then
		return nil
	end
	local ok, value = pcall(require, module)
	return if ok then value else nil
end

local function fakePlayer(userId: number, name: string): any
	local attributes: { [string]: any } = { Deployed = true }
	return {
		Name = name,
		DisplayName = name,
		UserId = userId,
		GetAttribute = function(_self: any, key: string): any
			return attributes[key]
		end,
		SetAttribute = function(_self: any, key: string, value: any)
			attributes[key] = value
		end,
	}
end

local function command(name: string, group: string, run: ((ctx: any) -> any)?): any
	return {
		Name = name,
		Group = group,
		Description = "test command " .. name,
		Args = {},
		Run = run or function(ctx: any): any
			return ctx.Ok("ran %s", name)
		end,
	}
end

-- An isolated runtime. admins and roles nil: the live AdminConfig (its Admins and its roles), as the live server builds it.
local function harness(commands: { any }, admins: { number }?, roles: any?): any
	local h: any = { Clock = 20000 * DAY + 3600, Sent = {} }
	h.Runtime = AdminService.new({
		Admins = admins,
		Roles = roles,
		Commands = commands,
		ArgTypes = sharedModule("ArgTypes"),
		ArgWalk = sharedModule("ArgWalk"),
		Services = {
			CharacterService = {
				GetCombatantByPlayer = function(): any
					return nil
				end,
			},
			MatchService = {
				GetMatchSettings = function(_self: any): any
					return { Ranked = false }
				end,
			},
		},
		Actions = false,
		Logger = QUIET,
		Warn = function(_message: string) end,
		Effects = {
			IsStudio = function(): boolean
				return false
			end,
			Now = function(): number
				return h.Clock
			end,
			Fire = function(target: any, payload: any)
				table.insert(h.Sent, { Player = target, Payload = payload })
			end,
			FireAll = function(_payload: any) end,
			GetEnv = function(caller: any): { [string]: any }
				return { Caller = caller, Players = { caller }, Teams = {}, Bots = {} }
			end,
		},
	})
	return h
end

local function lastPayload(h: any): any
	local entry = h.Sent[#h.Sent]
	return if entry then entry.Payload else nil
end

local function byName(catalog: any): { [string]: any }
	local out: { [string]: any } = {}
	for _, entry in catalog.Commands do
		out[entry.Name] = entry
	end
	return out
end

return function(t: TestKit.Context)
	t.describe("AdminConfig roles", function()
		t.it("both developers are Owner, every role named exists, and the admin list is unchanged", function()
			t.expect(AdminConfig.Admins).toEqual({ OWNER, OTHER_OWNER })
			t.expect(AdminConfig.Members[OWNER]).toBe("Owner")
			t.expect(AdminConfig.Members[OTHER_OWNER]).toBe("Owner")
			t.expect(AdminConfig.Roles.Owner.All).toBe(true)
			t.expect(AdminConfig.Roles[AdminConfig.DefaultRole]).never.toBeNil()
			for _, role in AdminConfig.Members do
				t.expect(AdminConfig.Roles[role]).never.toBeNil()
			end
			for _, kind in Roles.Kinds do
				t.expect(type(AdminConfig.EconomyDaily[kind])).toBe("number")
			end
			t.expect(table.isfrozen(AdminConfig.Members)).toBe(true)
		end)

		t.it("classes the economy and read-only data commands; an unlisted command needs its Group", function()
			for _, name in { "give", "setlevel", "crate", "item", "title", "quest", "questweek", "missions", "opencrate", "craterig" } do
				t.expect(Roles.capabilityOf({ Name = name, Group = "Data" }, AdminConfig)).toBe("Economy")
			end
			t.expect(Roles.capabilityOf({ Name = "stats", Group = "Data" }, AdminConfig)).toBe("ViewData")
			t.expect(Roles.capabilityOf({ Name = "quests", Group = "Data" }, AdminConfig)).toBe("ViewData")
			t.expect(Roles.capabilityOf({ Name = "somethingnew", Group = "Data" }, AdminConfig)).toBe("Data")
			t.expect(Roles.capabilityOf({ Name = "heal", Group = "Players" }, AdminConfig)).toBe("Players")
		end)
	end)

	t.describe("an Owner: nothing changes", function()
		t.it("every real command: an Owner can run it, with no confirm added and no daily total", function()
			local roles = Roles.new(AdminConfig)
			local owner = fakePlayer(OWNER, "Boss")
			local targets = { { Kind = "Player", Player = owner, UserId = OWNER, Name = "Boss" } }
			local count = 0
			for _, module in Admin.Commands:GetChildren() do
				local def = if module:IsA("ModuleScript") then Registry.loadModule(module) else nil
				if type(def) == "table" then
					count += 1
					t.expect(roles:Can(owner, def)).toBe(true)
					t.expect(roles:NeedsConfirm(owner, def)).toBe(false)
					local refusal, taken = roles:Take(owner, def, { targets, { Kind = "Coins" }, 1e9 })
					t.expect(refusal).toBeNil()
					t.expect(taken).toBeNil()
				end
			end
			t.expect(count).toBeGreaterThanOrEqual(10)
			t.expect(roles:Spent(owner)).toEqual({})
		end)

		t.it("the live config: the one cached catalog, Economy commands with no confirm flag and no total", function()
			local h = harness({ command("questweek", "Data"), command("ping", "Tools") })
			local owner = fakePlayer(OWNER, "Boss")
			t.expect(h.Runtime:SendCatalog(owner)).toBe(true)
			t.expect(lastPayload(h).Data).toBe(h.Runtime:GetCatalog()) -- the same cached table, not a copy
			t.expect(byName(h.Runtime:GetCatalog()).questweek.Confirm).toBe(false)
			for _ = 1, 30 do
				t.expect(h.Runtime:Dispatch(owner, "questweek", {}).Ok).toBe(true)
			end
			t.expect(h.Runtime:Dispatch(owner, "questweek", { true }).Text).toBe("Too many arguments") -- no confirm slot, as before
			t.expect(h.Runtime.Roles:Spent(owner)).toEqual({})
		end)
	end)

	t.describe("a role that isn't Owner", function()
		t.it("an admin missing from Members gets DefaultRole: only its commands run, and its catalog lists only those", function()
			local h = harness({ command("questweek", "Data"), command("ping", "Tools"), command("poke", "Players") }, { OWNER, MOD, HELPER }, ROLES)
			local helper = fakePlayer(HELPER, "Help")
			t.expect(h.Runtime.Roles:RoleOf(helper)).toBe("Helper")
			t.expect(h.Runtime:Dispatch(helper, "ping", {}).Ok).toBe(true)
			local refused = h.Runtime:Dispatch(helper, "poke", {})
			t.expect(refused.Ok).toBe(false)
			t.expect(refused.Text).toBe("Your role (Helper) can't run poke")
			t.expect(h.Runtime:Dispatch(helper, "questweek", { true }).Text).toBe("Your role (Helper) can't run questweek")
			t.expect(h.Runtime:GetAudit():List(1)[1].Refused).toBe(true)
			t.expect(h.Runtime:SendCatalog(helper)).toBe(true)
			local names: { string } = {}
			for _, entry in lastPayload(h).Data.Commands do
				table.insert(names, entry.Name)
			end
			t.expect(names).toEqual({ "ping" })
		end)

		t.it("an Economy command asks to confirm and has a daily total per admin; a failed run spends nothing", function()
			local failing = { On = false }
			local h = harness({
				command("questweek", "Data", function(ctx: any): any
					return if failing.On then ctx.Fail("no quests") else ctx.Ok("drawn")
				end),
				command("ping", "Tools"),
			}, { OWNER, MOD, HELPER }, ROLES)
			local mod = fakePlayer(MOD, "Mod")
			local owner = fakePlayer(OWNER, "Boss")
			t.expect(h.Runtime:Dispatch(mod, "questweek", {}).Text).toBe("Confirm to run questweek")
			t.expect(h.Runtime:Dispatch(mod, "ping", {}).Ok).toBe(true) -- not Economy: no confirm
			-- the catalog: a copy with Confirm on the Economy command; the cached one is untouched
			t.expect(h.Runtime:SendCatalog(mod)).toBe(true)
			local mine = lastPayload(h).Data
			t.expect(mine).never.toBe(h.Runtime:GetCatalog())
			t.expect(byName(mine).questweek.Confirm).toBe(true)
			t.expect(byName(mine).ping.Confirm).toBe(false)
			t.expect(byName(h.Runtime:GetCatalog()).questweek.Confirm).toBe(false)
			-- the daily total (2 quest changes); a failed run gives its cost back
			t.expect(h.Runtime:Dispatch(mod, "questweek", { true }).Ok).toBe(true)
			failing.On = true
			t.expect(h.Runtime:Dispatch(mod, "questweek", { true }).Ok).toBe(false)
			failing.On = false
			t.expect(h.Runtime.Roles:Spent(mod)).toEqual({ Quests = 1 })
			t.expect(h.Runtime:Dispatch(mod, "questweek", { true }).Ok).toBe(true)
			local over = h.Runtime:Dispatch(mod, "questweek", { true })
			t.expect(over.Ok).toBe(false)
			t.expect(over.Text).toContain("daily limit")
			t.expect(h.Runtime.Roles:Spent(mod)).toEqual({ Quests = 2 })
			-- an Owner is never counted and needs no confirm
			t.expect(h.Runtime:Dispatch(owner, "questweek", {}).Ok).toBe(true)
			-- the next UTC day starts from zero
			h.Clock += DAY
			t.expect(h.Runtime:Dispatch(mod, "questweek", { true }).Ok).toBe(true)
			t.expect(h.Runtime.Roles:Spent(mod)).toEqual({ Quests = 1 })
		end)
	end)

	t.describe("Roles", function()
		t.it("counts what each economy command hands out: players only, all = every kind", function()
			local a = { Kind = "Player", Player = {}, UserId = 1, Name = "A" }
			local b = { Kind = "Player", Player = {}, UserId = 2, Name = "B" }
			local bot = { Kind = "Bot", CombatantId = 9, Name = "Bot" }
			t.expect(Roles.cost({ Name = "give" }, { { a, b, bot }, { Kind = "Coins" }, 1000 })).toEqual({ Coins = 2000 })
			t.expect(Roles.cost({ Name = "give" }, { a, { Kind = "Xp" }, 50 })).toEqual({ Xp = 50 })
			t.expect(Roles.cost({ Name = "give" }, { { a, b }, { Kind = "Item", Id = "x" } })).toEqual({ Items = 2 })
			t.expect(Roles.cost({ Name = "setlevel" }, { { a, b, bot }, 50 })).toEqual({ Levels = 2 })
			t.expect(Roles.cost({ Name = "title" }, { "none", { a } })).toBeNil()
			t.expect(Roles.cost({ Name = "title" }, { "Champion", { a, bot } })).toEqual({ Items = 1 })
			t.expect(Roles.cost({ Name = "quest" }, { a, 1, "complete" })).toEqual({ Quests = 1 })
			t.expect(Roles.cost({ Name = "missions" }, { a, "xp", 500 })).toEqual({ Quests = 1, Xp = 500 })
			t.expect(Roles.cost({ Name = "missions" }, { a, "newday" })).toEqual({ Quests = 1 })
			t.expect(Roles.cost({ Name = "stats" }, { a })).toBeNil()
			t.expect(Roles.cost({ Name = "opencrate" }, { "x", 5 })).toBeNil()
			local crate = require(Admin.Commands.crate) :: any
			local choices = crate.Args[2].Options.Choices
			t.expect(Roles.cost(crate, { { a }, "all", 2 })).toEqual({ Crates = 2 * (#choices - 1) })
			t.expect(Roles.cost(crate, { { a, b }, choices[1], 3 })).toEqual({ Crates = 6 })
		end)

		t.it("no role config makes every admin an Owner; an unknown role or a missing limit allows nothing", function()
			local open = Roles.new(nil)
			local someone = fakePlayer(4242, "Someone")
			local give = { Name = "give", Group = "Data" }
			t.expect(open:IsOwner(someone)).toBe(true)
			t.expect(open:Can(someone, give)).toBe(true)
			t.expect(open:NeedsConfirm(someone, give)).toBe(false)
			local closed = Roles.new({ Members = { [5] = "Typo" }, Roles = { Owner = { All = true } } })
			t.expect(closed:IsOwner(fakePlayer(5, "T"))).toBe(false)
			t.expect(closed:Can(fakePlayer(5, "T"), { Name = "ping", Group = "Tools" })).toBe(false)
			t.expect(closed:Can(fakePlayer(6, "U"), { Name = "ping", Group = "Tools" })).toBe(false) -- no DefaultRole
			local unlimited = Roles.new({ Members = { [7] = "M" }, Roles = { M = { Can = { "Economy" } } }, Capabilities = { setlevel = "Economy" } })
			local refusal = unlimited:Take(fakePlayer(7, "M"), { Name = "setlevel", Group = "Data" }, { { { Kind = "Player", Name = "A" } }, 5 })
			t.expect(refusal).toContain("daily limit") -- no EconomyDaily number for Levels: none allowed
		end)
	end)
end
