--!strict
--[[
	Admin/ModerationCommands (data helper, wave 2, admin panel 2026-10-08; CONTRACT §4.2 / §4.3 / §4.6 /
	§5, PLAN §6 Moderation, §7b): kick, ban and unban.

	Everything runs against FAKES: a fake ctx and fake effects that only record (Kick, Ban, Unban,
	FilterForUser, GetUserIdFromName). Nothing here kicks, bans or unbans anyone, filters through
	TextService or calls a web API. The "pipeline" tests run the commands through an isolated
	AdminService.new runtime with EVERY effect replaced by a recorder, so the arg types, Span, Default,
	Confirm, the built-in hooks, the Guards and Studio dry runs apply too.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local AdminFolder = ServerScriptService.Server.Services.AdminService
local Commands = AdminFolder.Commands

local NOW = 1760000000
local CALLER = { Name = "Boss", DisplayName = "Boss", UserId = 1001 }
local ADMIN2 = { Name = "Mod", DisplayName = "Mod", UserId = 1002 }
local ALICE = { Name = "Alice", DisplayName = "Alice", UserId = 2001 }
local ADMIN_IDS = { CALLER.UserId, ADMIN2.UserId }
local DEFAULT_REASON = "Removed by an admin"

local function target(player: any): any
	return { Kind = "Player", Player = player, UserId = player.UserId, Name = player.Name }
end

local function format(fmt: string, ...: any): string
	if select("#", ...) == 0 then
		return fmt
	end
	return string.format(fmt, ...)
end

local function sharedModule(name: string): any
	local folder = ReplicatedStorage.Shared:FindFirstChild("Admin")
	local module = if folder then folder:FindFirstChild(name) else nil
	if module == nil then
		return nil
	end
	local ok, value = pcall(require, module)
	return if ok then value else nil
end

local function command(name: string): any
	return require(Commands:FindFirstChild(name) :: any)
end

-- Recording effects. `state` decides the answers: FilterOk, BanOk, UnbanOk, Users (name -> id).
local function newEffects(state: any): any
	state.Kicks = {}
	state.Bans = {}
	state.Unbans = {}
	state.Filters = {}
	state.Lookups = {}
	state.Replies = {}
	return {
		IsStudio = function(): boolean
			return state.Studio == true
		end,
		Now = function(): number
			return NOW
		end,
		Kick = function(player: any, message: string)
			table.insert(state.Kicks, { Player = player, Message = message })
		end,
		Ban = function(config: any): (boolean, string?)
			table.insert(state.Bans, config)
			if state.BanOk == false then
				return false, "HTTP 500"
			end
			return true, nil
		end,
		Unban = function(config: any): (boolean, string?)
			table.insert(state.Unbans, config)
			if state.UnbanOk == false then
				return false, "HTTP 500"
			end
			return true, nil
		end,
		FilterBroadcast = function(text: string): (boolean, string)
			return true, text
		end,
		FilterForUser = function(text: string, fromUserId: number, toUserId: number): (boolean, string)
			table.insert(state.Filters, { Text = text, From = fromUserId, To = toUserId })
			if state.FilterOk == false then
				return false, "Couldn't filter the text"
			end
			if state.FilterThrows then
				error("TextService is down")
			end
			return true, "[f]" .. text
		end,
		GetUserIdFromName = function(name: string): number?
			table.insert(state.Lookups, name)
			return if type(state.Users) == "table" then state.Users[name] else nil
		end,
		Fire = function(player: any, payload: any)
			table.insert(state.Replies, { Player = player, Payload = payload })
		end,
		FireAll = function(payload: any)
			table.insert(state.Replies, { Player = "all", Payload = payload })
		end,
		GetEnv = function(caller: any): any
			return {
				Caller = caller,
				Players = { CALLER, ADMIN2, ALICE },
				Teams = {},
				Bots = {},
				IsDeployed = function(): boolean
					return false
				end,
				TeamOf = function(): number?
					return nil
				end,
				MapInfo = {},
				ModeCatalog = {},
			}
		end,
	}
end

-- A fake ctx (CONTRACT §4.5) over recording effects.
local function newCtx(state: any, fields: { [string]: any }?): any
	local extra = fields or {}
	local okAdmins, Admins = pcall(require, AdminFolder:FindFirstChild("Admins") :: any)
	local ctx: any = {
		Caller = CALLER,
		Args = extra.Args or {},
		IsStudio = extra.DryRun == true,
		DryRun = extra.DryRun == true,
		Services = {},
		Effects = newEffects(state),
		Admins = if okAdmins then (Admins :: any).new(ADMIN_IDS) else nil,
		Limits = { MaxCoins = 1e6, MaxXp = 1e6, ResultLines = 8, AuditSize = 200 },
		Logs = {},
	}
	function ctx.Ok(fmt: string, ...: any): any
		return { Ok = true, Text = format(fmt, ...) }
	end
	function ctx.Fail(fmt: string, ...: any): any
		return { Ok = false, Text = format(fmt, ...) }
	end
	function ctx.Lines(text: string, lines: { string }, ok: boolean?): any
		return { Ok = ok ~= false, Text = text, Lines = lines }
	end
	function ctx.Describe(targets: any): string
		local list = if targets.Kind ~= nil then { targets } else targets
		return if #list == 1 then list[1].Name else string.format("%d players", #list)
	end
	function ctx.Log(fmt: string, ...: any)
		table.insert(ctx.Logs, format(fmt, ...))
	end
	return ctx
end

-- The first refusal of a command's Guards for these parsed args, or nil.
local function guardRefusal(def: any, ctx: any): string?
	for _, guard in def.Guards or {} do
		local answer = guard(ctx)
		if answer ~= nil then
			return answer
		end
	end
	return nil
end

local function noop() end

return function(t: TestKit.Context)
	local ArgTypes = sharedModule("ArgTypes")
	local ArgWalk = sharedModule("ArgWalk")
	local NAMES = { "kick", "ban", "unban" }

	t.describe("definitions", function()
		t.it("are named after their modules, in the Moderation group, dry-run in Studio", function()
			for _, name in NAMES do
				local def = command(name)
				t.expect(def.Name).toBe(name)
				t.expect(def.Group).toBe("Moderation")
				t.expect(def.StudioDryRun).toBe(true)
				t.expect(type(def.Run)).toBe("function")
			end
			t.expect(command("kick").Confirm).toBe(true)
			t.expect(command("ban").Confirm).toBe(true)
			t.expect(command("unban").Confirm == true).toBe(false)
		end)

		t.it("pass the registry and ArgWalk checks", function()
			local okRegistry, Registry = pcall(require, AdminFolder:FindFirstChild("Registry") :: any)
			if not okRegistry or ArgTypes == nil then
				t.fail("needs AdminService.Registry and Shared.Admin.ArgTypes")
			end
			for _, name in NAMES do
				local def = command(name)
				local ok, why = (Registry :: any).validate(def, ArgTypes, 8, "Admin.")
				if not ok then
					t.fail(tostring(why))
				end
				if ArgWalk ~= nil then
					local problem = ArgWalk.validate(def.Args or {}, ArgTypes)
					if problem ~= nil then
						t.fail(name .. ": " .. problem)
					end
				end
			end
		end)

		t.it("ask for the documented args", function()
			local kick = command("kick").Args
			t.expect(kick[1].Type).toBe("Player")
			t.expect(kick[1].Options == nil or kick[1].Options.Bots ~= true).toBe(true)
			t.expect(kick[2].Type).toBe("Text")
			t.expect(kick[2].Optional).toBe(true)
			t.expect(kick[2].Default).toBe(DEFAULT_REASON)
			t.expect(kick[2].Options.Span).toBe(true)
			local ban = command("ban").Args
			t.expect(ban[1].Type).toBe("Player")
			t.expect(ban[2].Type).toBe("Duration")
			t.expect(ban[3].Type).toBe("Text")
			t.expect(ban[3].Optional == true).toBe(false)
			t.expect(ban[3].Options.Span).toBe(true)
			t.expect(command("unban").Args[1].Type).toBe("User")
		end)

		t.it("never call the real APIs themselves (only through ctx.Effects)", function()
			for _, name in NAMES do
				local source = (Commands:FindFirstChild(name) :: any).Source
				for _, call in { "BanAsync%(", "UnbanAsync%(", ":Kick%(", "FilterStringAsync", "GetUserIdFromNameAsync%(", "DataStoreService" } do
					if string.find(source, call) ~= nil then
						t.fail(name .. " calls " .. call)
					end
				end
			end
		end)
	end)

	t.describe("guards", function()
		t.it("kick and ban never target an admin", function()
			for _, name in { "kick", "ban" } do
				local def = command(name)
				local args = if name == "kick" then { target(ADMIN2), "bye" } else { target(ADMIN2), 3600, "bye" }
				local refusal = guardRefusal(def, newCtx({}, { Args = args }))
				t.expect(refusal).never.toBeNil()
				t.expect(refusal :: string).toContain("admin")
				local ok = if name == "kick" then { target(ALICE), "bye" } else { target(ALICE), 3600, "bye" }
				t.expect(guardRefusal(def, newCtx({}, { Args = ok }))).toBeNil()
			end
		end)

		t.it("kick and ban refuse reasons over 400 characters", function()
			for _, name in { "kick", "ban" } do
				local def = command(name)
				local function args(reason: string): { any }
					return if name == "kick" then { target(ALICE), reason } else { target(ALICE), 3600, reason }
				end
				t.expect(guardRefusal(def, newCtx({}, { Args = args(string.rep("a", 401)) }))).never.toBeNil()
				t.expect(guardRefusal(def, newCtx({}, { Args = args(string.rep("a", 400)) }))).toBeNil()
			end
		end)
	end)

	t.describe("kick", function()
		local kick = command("kick")

		t.it("filters the reason for the target, then kicks with the filtered text", function()
			local state: any = {}
			local result = kick.Run(newCtx(state), target(ALICE), "spamming")
			t.expect(result.Ok).toBe(true)
			t.expect(result.Text).toBe("Kicked Alice")
			t.expect(state.Filters).toEqual({ { Text = "spamming", From = CALLER.UserId, To = ALICE.UserId } })
			t.expect(state.Kicks).toEqual({ { Player = ALICE, Message = "[f]spamming" } })
		end)

		t.it("uses the default reason when none is given", function()
			local state: any = {}
			kick.Run(newCtx(state), target(ALICE), nil)
			t.expect(state.Kicks[1].Message).toBe("[f]" .. DEFAULT_REASON)
		end)

		t.it("refuses when the filter fails, and kicks nobody", function()
			local failing: any = { FilterOk = false }
			local result = kick.Run(newCtx(failing), target(ALICE), "spamming")
			t.expect(result.Ok).toBe(false)
			t.expect(result.Text).toContain("filter")
			t.expect(#failing.Kicks).toBe(0)
			local throwing: any = { FilterThrows = true }
			t.expect(kick.Run(newCtx(throwing), target(ALICE), "spamming").Ok).toBe(false)
			t.expect(#throwing.Kicks).toBe(0)
		end)

		t.it("only reports in a Studio dry run", function()
			local state: any = {}
			local result = kick.Run(newCtx(state, { DryRun = true }), target(ALICE), "spamming")
			t.expect(result.Ok).toBe(true)
			t.expect(result.Text).toContain("dry run")
			t.expect(#state.Kicks).toBe(0)
			t.expect(#state.Filters).toBe(0)
		end)

		t.it("never kicks the caller", function()
			local state: any = {}
			t.expect(kick.Run(newCtx(state), target(CALLER), "x").Ok).toBe(false)
			t.expect(#state.Kicks).toBe(0)
		end)
	end)

	t.describe("ban", function()
		local ban = command("ban")

		t.it("bans with the documented BanAsync config", function()
			local state: any = {}
			local result = ban.Run(newCtx(state), target(ALICE), 7 * 86400, "cheating")
			t.expect(result.Ok).toBe(true)
			t.expect(result.Text).toBe("Banned Alice for 7 days")
			t.expect(state.Filters).toEqual({ { Text = "cheating", From = CALLER.UserId, To = ALICE.UserId } })
			t.expect(state.Bans).toEqual({
				{
					UserIds = { ALICE.UserId },
					Duration = 7 * 86400,
					DisplayReason = "[f]cheating",
					PrivateReason = "cheating (admin 1001)",
					ExcludeAltAccounts = false,
					ApplyToUniverse = true,
				},
			})
		end)

		t.it("bans forever with Duration -1", function()
			local state: any = {}
			local result = ban.Run(newCtx(state), target(ALICE), -1, "cheating")
			t.expect(result.Text).toBe("Banned Alice forever")
			t.expect(state.Bans[1].Duration).toBe(-1)
		end)

		t.it("refuses a bad duration and bans nobody", function()
			local state: any = {}
			t.expect(ban.Run(newCtx(state), target(ALICE), 0, "x").Ok).toBe(false)
			t.expect(ban.Run(newCtx(state), target(ALICE), 1.5, "x").Ok).toBe(false)
			t.expect(ban.Run(newCtx(state), target(ALICE), nil, "x").Ok).toBe(false)
			t.expect(#state.Bans).toBe(0)
		end)

		t.it("answers with the problem when BanAsync fails", function()
			local state: any = { BanOk = false }
			local result = ban.Run(newCtx(state), target(ALICE), 3600, "cheating")
			t.expect(result.Ok).toBe(false)
			t.expect(result.Text).toContain("HTTP 500")
		end)

		t.it("refuses when the filter fails, and bans nobody", function()
			local state: any = { FilterOk = false }
			t.expect(ban.Run(newCtx(state), target(ALICE), 3600, "cheating").Ok).toBe(false)
			t.expect(#state.Bans).toBe(0)
		end)

		t.it("only reports in a Studio dry run", function()
			local state: any = {}
			local result = ban.Run(newCtx(state, { DryRun = true }), target(ALICE), 3600, "cheating")
			t.expect(result.Ok).toBe(true)
			t.expect(result.Text).toContain("dry run")
			t.expect(result.Text).toContain("for 1 hour")
			t.expect(#state.Bans).toBe(0)
			t.expect(#state.Filters).toBe(0)
		end)
	end)

	t.describe("unban", function()
		local unban = command("unban")

		t.it("uses a numeric string as the UserId, without a lookup", function()
			local state: any = {}
			local result = unban.Run(newCtx(state), "123456")
			t.expect(result.Ok).toBe(true)
			t.expect(result.Text).toBe("Unbanned 123456")
			t.expect(#state.Lookups).toBe(0)
			t.expect(state.Unbans).toEqual({ { UserIds = { 123456 }, ApplyToUniverse = true } })
		end)

		t.it("looks a username up first", function()
			local state: any = { Users = { Cheater = 777 } }
			local result = unban.Run(newCtx(state), "Cheater")
			t.expect(result.Ok).toBe(true)
			t.expect(result.Text).toBe("Unbanned Cheater (777)")
			t.expect(state.Lookups).toEqual({ "Cheater" })
			t.expect(state.Unbans[1].UserIds).toEqual({ 777 })
		end)

		t.it("refuses an unknown username", function()
			local state: any = { Users = {} }
			local result = unban.Run(newCtx(state), "Nobody_Here")
			t.expect(result.Ok).toBe(false)
			t.expect(#state.Unbans).toBe(0)
		end)

		t.it("answers with the problem when UnbanAsync fails", function()
			local state: any = { UnbanOk = false }
			local result = unban.Run(newCtx(state), "123456")
			t.expect(result.Ok).toBe(false)
			t.expect(result.Text).toContain("HTTP 500")
		end)

		t.it("only reports in a Studio dry run", function()
			local state: any = { Users = { Cheater = 777 } }
			local result = unban.Run(newCtx(state, { DryRun = true }), "Cheater")
			t.expect(result.Ok).toBe(true)
			t.expect(result.Text).toBe("Studio dry run: would unban Cheater (777)")
			t.expect(#state.Unbans).toBe(0)
		end)
	end)

	t.describe("pipeline", function()
		local okAdmin, AdminService = pcall(require, AdminFolder :: any)
		if not okAdmin or type(AdminService) ~= "table" or type((AdminService :: any).new) ~= "function" then
			t.skip("runs through an isolated AdminService.new runtime (needs AdminService.new)", noop)
			return
		end

		-- An isolated runtime: two fake admins and EVERY effect replaced by a recorder.
		local function runtime(state: any): any
			state.Warnings = {}
			return (AdminService :: any).new({
				Admins = ADMIN_IDS,
				Commands = { command("kick"), command("ban"), command("unban") },
				Services = {
					CharacterService = {
						GetCombatantByPlayer = function()
							return nil
						end,
					},
				},
				Actions = false,
				Logger = { Info = noop, Warn = noop },
				Warn = function(message: string)
					table.insert(state.Warnings, message)
				end,
				Effects = newEffects(state),
			})
		end

		t.it("kick takes the default reason when it is left out", function()
			local state: any = {}
			local admin = runtime(state)
			local result = admin:Dispatch(CALLER, "kick", { "u:2001", true })
			t.expect(result.Ok).toBe(true)
			t.expect(state.Kicks).toEqual({ { Player = ALICE, Message = "[f]" .. DEFAULT_REASON } })
			t.expect(#state.Warnings).toBe(0)
		end)

		t.it("kick joins a reason spread over several slots", function()
			local state: any = {}
			local admin = runtime(state)
			local result = admin:Dispatch(CALLER, "kick", { "u:2001", "part one, ", "part two", true })
			t.expect(result.Ok).toBe(true)
			t.expect(state.Filters[1].Text).toBe("part one, part two")
		end)

		t.it("kick and ban refuse an admin target and need the confirmation", function()
			local state: any = {}
			local admin = runtime(state)
			t.expect(admin:Dispatch(CALLER, "kick", { "u:1002", "bye", true }).Ok).toBe(false)
			t.expect(admin:Dispatch(CALLER, "ban", { "u:1002", 3600, "bye", true }).Ok).toBe(false)
			t.expect(admin:Dispatch(CALLER, "kick", { "u:2001", "bye" }).Ok).toBe(false)
			t.expect(admin:Dispatch(CALLER, "ban", { "u:2001", 3600, "bye" }).Ok).toBe(false)
			t.expect(admin:Dispatch(CALLER, "ban", { "u:2001", 3600, true }).Ok).toBe(false)
			t.expect(#state.Kicks).toBe(0)
			t.expect(#state.Bans).toBe(0)
			t.expect(#state.Warnings).toBe(0)
		end)

		t.it("ban sends the config through the dispatcher", function()
			local state: any = {}
			local admin = runtime(state)
			local result = admin:Dispatch(CALLER, "ban", { "u:2001", -1, "cheating", true })
			t.expect(result.Ok).toBe(true)
			t.expect(state.Bans[1].UserIds).toEqual({ ALICE.UserId })
			t.expect(state.Bans[1].Duration).toBe(-1)
			t.expect(state.Bans[1].ApplyToUniverse).toBe(true)
		end)

		t.it("Studio runs are dry: nobody is kicked, banned or unbanned", function()
			local state: any = { Studio = true }
			local admin = runtime(state)
			t.expect(admin:Dispatch(CALLER, "kick", { "u:2001", "x", true }).Text).toContain("dry run")
			t.expect(admin:Dispatch(CALLER, "ban", { "u:2001", 3600, "x", true }).Text).toContain("dry run")
			t.expect(admin:Dispatch(CALLER, "unban", { "123456" }).Text).toContain("dry run")
			t.expect(#state.Kicks).toBe(0)
			t.expect(#state.Bans).toBe(0)
			t.expect(#state.Unbans).toBe(0)
		end)

		t.it("a non-admin is refused", function()
			local state: any = {}
			local admin = runtime(state)
			t.expect(admin:Dispatch(ALICE, "unban", { "123456" }).Ok).toBe(false)
			t.expect(admin:Dispatch(ALICE, "kick", { "u:1001", "x", true }).Ok).toBe(false)
			t.expect(#state.Unbans).toBe(0)
			t.expect(#state.Kicks).toBe(0)
		end)
	end)
end
