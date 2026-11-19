--!strict
--[[
	ForgedRequests (server helper, admin panel 2026-10-08; PLAN §7 / §7b): forged DebugCommand payloads
	change nothing and are refused or reported. The request goes the way SecurityService sends it:
	DebugCommands.validateRequest (the Net schema), then a DebugCommands registry built like
	SecurityService:Init builds it (AllowInStudio, IsAdmin = the admin list), then AdminService.
	  * a Studio playtester who isn't listed reaches the handler and gets "You're not an admin";
	  * on a live server a non-admin is NotAuthorized before any handler (SecurityService reports that);
	  * an admin's forged names (case, alias, prefix, probes) are unknown, bad shapes fail the schema,
	    and bad args are refused by the server parse, so nothing runs.
	Nothing touches a service, an action or an effect, and refusals are never audited.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Services = ServerScriptService.Server.Services
local AdminService = require(Services.AdminService) :: any
local DebugCommands = require(Services.SecurityService.DebugCommands) :: any
local SecurityService = require(Services.SecurityService) :: any
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local QUIET = { Info = function(...: any) end }
local ADMIN = 2353469988
local GUEST = 4242

local function sharedModule(name: string): any
	local folder = ReplicatedStorage.Shared:FindFirstChild("Admin")
	local module = if folder then folder:FindFirstChild(name) else nil
	if module == nil then
		return nil
	end
	local ok, value = pcall(require, module)
	return if ok then value else nil
end

local function fakePlayer(userId: number): any
	local attributes: { [string]: any } = { Deployed = true }
	return {
		Name = "Fake" .. userId,
		DisplayName = "Fake" .. userId,
		UserId = userId,
		GetAttribute = function(_self: any, key: string): any
			return attributes[key]
		end,
		SetAttribute = function(_self: any, key: string, value: any)
			attributes[key] = value
		end,
	}
end

return function(t: TestKit.Context)
	local ArgTypes = sharedModule("ArgTypes")
	local ArgWalk = sharedModule("ArgWalk")
	local commandsFolder = Services.AdminService:FindFirstChild("Commands")

	type World = {
		Deliver: (player: any, payload: any) -> string,
		Replies: { any },
		Touched: { string },
		Runtime: any,
		SetStudio: (on: boolean) -> (),
		Admin: any,
		Guest: any,
	}

	local function world(): World
		local studio = true
		local replies: { any } = {}
		local touched: { string } = {}
		local admin = fakePlayer(ADMIN)
		local guest = fakePlayer(GUEST)
		local tripwire = setmetatable({}, {
			__index = function(_, key: any): any
				table.insert(touched, tostring(key))
				return nil
			end,
		})
		local function effect(name: string): (...any) -> any
			return function(...: any): any
				table.insert(touched, "effect " .. name)
				return nil
			end
		end
		local registry: any = nil
		local runtime = AdminService.new({
			ArgTypes = ArgTypes,
			ArgWalk = ArgWalk,
			Services = tripwire :: any,
			Actions = tripwire,
			Logger = QUIET,
			Warn = function(message: string)
				table.insert(touched, "warn " .. message)
			end,
			Effects = {
				IsStudio = function(): boolean
					return studio
				end,
				Fire = function(_player: any, payload: any)
					table.insert(replies, payload)
				end,
				FireAll = effect("FireAll"),
				Kick = effect("Kick"),
				Ban = effect("Ban"),
				Unban = effect("Unban"),
				FilterBroadcast = effect("FilterBroadcast"),
				FilterForUser = effect("FilterForUser"),
				GetUserIdFromName = effect("GetUserIdFromName"),
				GetEnv = function(caller: any): { [string]: any }
					return {
						Caller = caller,
						Players = { admin, guest },
						Teams = {},
						Bots = {},
						IsDeployed = function(): boolean
							return true
						end,
					}
				end,
			},
		})
		for _, child in (if commandsFolder then commandsFolder:GetChildren() else {}) do
			runtime:AddCommand(child)
		end
		-- The registry SecurityService:Init builds, with AdminService's authoriser.
		registry = DebugCommands.new({
			IsStudio = function(): boolean
				return studio
			end,
			AllowInStudio = true,
			AdminUserIds = {},
			IsAdmin = function(player: any): boolean
				return runtime.Admins:IsPlayer(player)
			end,
		})
		runtime:Attach(function(name: string, handler: any): any
			return registry:Register(name, handler)
		end)

		local w: any = {
			Replies = replies,
			Touched = touched,
			Runtime = runtime,
			Admin = admin,
			Guest = guest,
		}
		function w.Deliver(player: any, payload: any): string
			if not (DebugCommands.validateRequest(payload)) then
				return "Malformed"
			end
			local accepted, reason = registry:Handle(player, payload)
			return if accepted then "Accepted" else tostring(reason)
		end
		function w.SetStudio(on: boolean)
			studio = on
		end
		return w :: World
	end

	local NAMES = { "Admin.catalog", "Admin.heal", "Admin.help", "Admin.admins", "Admin.logs", "Admin.kick", "Admin.ban", "Admin.bring" }
	-- (admin dashboard 2026-10-14) the power and match-tool commands the dashboard fires, and the changed god / fly / weapon
	for _, name in {
		"infink", "explosive", "oneshot", "bigink", "infspecial", "fastrespawn", "autoaim", "speed", "jump", "firerate",
		"god", "fly", "weapon", "unweapon", "spectate", "pausetimer", "freezebots", "rotation", "fillink", "shutdown",
	} do
		table.insert(NAMES, "Admin." .. name)
	end

	t.it("refuses a Studio playtester who isn't on the list, with no report and no effect", function()
		local w = world()
		for _, name in NAMES do
			for _, args in { {}, { "all" }, { "u:" .. ADMIN, "reason", true }, { 1, 2, 3 } } do
				local before = #w.Replies
				local outcome = w.Deliver(w.Guest, { Command = name, Args = args })
				if outcome == "Accepted" then
					t.expect(#w.Replies).toBe(before + 1)
					t.expect(w.Replies[#w.Replies].Text).toBe("You're not an admin")
				else
					t.expect(outcome).toBe("UnknownCommand") -- e.g. a command another helper hasn't pushed
				end
			end
		end
		t.expect(w.Guest:GetAttribute("IsAdmin")).toBeNil()
		t.expect(w.Touched).toEqual({})
		-- (audit 2026-11-12, D3 / server_meta#11) every attempt that reached the admin check is audited as refused: none ran
		for _, entry in w.Runtime:GetAudit():List() do
			t.expect(entry.Refused).toBe(true)
			t.expect(entry.Ok).toBe(false)
		end
	end)

	t.it("rejects a non-admin on a live server before any handler (SecurityService reports NotAuthorized)", function()
		local w = world()
		w.SetStudio(false)
		for _, name in NAMES do
			t.expect(w.Deliver(w.Guest, { Command = name, Args = { "all" } })).toBe("NotAuthorized")
		end
		t.expect(w.Deliver(w.Guest, { Command = "Admin.nope" })).toBe("NotAuthorized") -- before UnknownCommand
		t.expect(#w.Replies).toBe(0)
		t.expect(w.Deliver(w.Admin, { Command = "Admin.help" })).toBe("Accepted")
	end)

	t.it("never lets an admin reach a command by a forged name", function()
		local w = world()
		w.SetStudio(false)
		for _, name in { "Admin.HEAL", "Admin.hp", "Admin.cmds", "Admin.", "heal", "admin.heal", " Admin.heal", "Admin.heal ", "GiveCurrency", "QaNoSuchCommand" } do
			t.expect(w.Deliver(w.Admin, { Command = name })).toBe("UnknownCommand")
		end
		t.expect(#w.Replies).toBe(0)
	end)

	t.it("drops bad shapes at the schema", function()
		local w = world()
		for _, payload in {
			{ Command = "Admin.heal", Args = { {} } },
			{ Command = "Admin.heal", Args = { string.rep("x", 65) } },
			{ Command = "Admin.heal", Args = { 0 / 0 } },
			{ Command = "Admin.heal", Args = { 1, 2, 3, 4, 5, 6, 7, 8, 9 } },
			{ Command = "Admin.heal", Caller = ADMIN },
			{ Command = "Admin.heal", RunAs = "u:" .. ADMIN },
			{ Command = string.rep("A", 65) },
		} do
			t.expect(w.Deliver(w.Admin, payload)).toBe("Malformed")
		end
	end)

	if ArgTypes == nil or ArgWalk == nil then
		t.skip("refuses an admin's bad args before anything runs (needs Shared.Admin.ArgTypes / ArgWalk)", function() end)
	else
		t.it("refuses an admin's bad args before anything runs", function()
			local w = world()
			w.SetStudio(false)
			local cases: { { any } } = {
				{ "Admin.heal", { "u:999" } }, -- not in this server
				{ "Admin.heal", { "me", "extra" } }, -- too many
				{ "Admin.heal", { 5 } }, -- wrong type
				{ "Admin.heal", { "b:1" } }, -- no such bot
				{ "Admin.logs", { 0 } }, -- below Min
				{ "Admin.logs", { 1000 } }, -- above Max
				{ "Admin.logs", { "five" } },
				{ "Admin.catalog", { "x" } },
				{ "Admin.admins", { "x" } },
			}
			for _, case in cases do
				local before = #w.Replies
				t.expect(w.Deliver(w.Admin, { Command = case[1], Args = case[2] })).toBe("Accepted")
				t.expect(#w.Replies).toBe(before + 1)
				local reply = w.Replies[#w.Replies]
				if reply.Data.Ok ~= false then
					t.fail(string.format("%s %s was not refused", case[1], table.concat(case[2] :: { any }, " ")))
				end
			end
			t.expect(w.Touched).toEqual({})
			-- (audit 2026-11-12, D3 / server_meta#11) the refused attempts are audited as refused: none ran
			for _, entry in w.Runtime:GetAudit():List() do
				t.expect(entry.Refused).toBe(true)
				t.expect(entry.Ok).toBe(false)
			end
		end)
	end

	t.it("SecurityService:SetDebugAuthorizer takes a function or nil only", function()
		t.expect(function()
			SecurityService:SetDebugAuthorizer(5 :: any)
		end).toThrow("authorizer")
		SecurityService:SetDebugAuthorizer(function(): boolean
			return false
		end)
		SecurityService:SetDebugAuthorizer(nil)
		SecurityService:SetEffects({
			IsAdmin = function(): boolean
				return false
			end,
		})
		SecurityService:SetEffects(nil)
	end)
end
