--!strict
--[[
	FailClosed (server helper, admin panel 2026-10-08; PLAN §7b "Closed by default"): with an empty
	admin list every command is refused — every real module in AdminService.Commands plus the
	Admin.catalog pull — on a live-server setup and in Studio, for anyone (the UserIds that are
	admins today included). Nothing runs: no service, action or effect is touched, nothing is audited.
	Through SecurityService's DebugCommands registry (wired like SecurityService does it) a live
	server rejects them as NotAuthorized before any handler.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Services = ServerScriptService.Server.Services
local AdminService = require(Services.AdminService) :: any
local DebugCommands = require(Services.SecurityService.DebugCommands) :: any
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local QUIET = { Info = function(...: any) end }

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

local FORGED_ARGS: { { any } } = {
	{},
	{ "me" },
	{ "all" },
	{ "u:1", 5 },
	{ 1, 2, 3 },
	{ "me", true },
	{ "all", "coins", 1000000, true },
}

return function(t: TestKit.Context)
	local ArgTypes = sharedModule("ArgTypes")
	local ArgWalk = sharedModule("ArgWalk")
	local commandsFolder = Services.AdminService:FindFirstChild("Commands")

	type Setup = { Runtime: any, Handlers: { [string]: any }, Replies: { any }, Touched: { string } }

	local function setup(studio: boolean): Setup
		local touched: { string } = {}
		local replies: { any } = {}
		local handlers: { [string]: any } = {}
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
		local runtime = AdminService.new({
			Admins = {},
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
					return { Caller = caller, Players = { caller }, Teams = {}, Bots = {}, IsDeployed = function(): boolean
						return true
					end }
				end,
			},
			Register = function(name: string, handler: any): any
				handlers[name] = handler
				return function() end
			end,
		})
		for _, child in (if commandsFolder then commandsFolder:GetChildren() else {}) do
			local ok, problem = runtime:AddCommand(child)
			if not ok then
				error(tostring(problem))
			end
		end
		return { Runtime = runtime, Handlers = handlers, Replies = replies, Touched = touched }
	end

	for _, studio in { false, true } do
		local label = if studio then "in Studio" else "on a live server"
		t.it("refuses every command and the catalog pull with an empty list " .. label, function()
			local s = setup(studio)
			local count = 0
			for name in s.Handlers do
				count += 1
				t.expect(string.sub(name, 1, 6)).toBe("Admin.")
			end
			t.expect(s.Handlers["Admin.catalog"]).never.toBeNil()
			t.expect(count).toBeGreaterThanOrEqual(5) -- catalog + help, admins, logs, heal
			for _, userId in { 2353469988, 68666864, 1 } do
				local player = fakePlayer(userId)
				for name, handler in s.Handlers do
					for _, args in FORGED_ARGS do
						local before = #s.Replies
						handler(player, table.clone(args))
						t.expect(#s.Replies).toBe(before + 1)
						local reply = s.Replies[#s.Replies]
						t.expect(reply.Kind).toBe("AdminResult")
						t.expect(reply.Data.Ok).toBe(false)
						if reply.Text ~= "You're not an admin" then
							t.fail(string.format("%s answered %q", name, tostring(reply.Text)))
						end
					end
				end
				t.expect(player:GetAttribute("IsAdmin")).toBeNil()
				s.Runtime:MarkPlayer(player)
				t.expect(player:GetAttribute("IsAdmin")).toBeNil()
				t.expect(s.Runtime:SendCatalog(player)).toBe(false)
			end
			t.expect(s.Touched).toEqual({})
			-- (audit 2026-11-12, D3 / server_meta#11) every attempt is audited as refused: none ran
			for _, entry in s.Runtime:GetAudit():List() do
				t.expect(entry.Refused).toBe(true)
				t.expect(entry.Ok).toBe(false)
			end
		end)
	end

	t.it("lets SecurityService reject them as NotAuthorized on a live server", function()
		local s = setup(false)
		local registry = DebugCommands.new({
			IsStudio = function(): boolean
				return false
			end,
			AllowInStudio = true,
			AdminUserIds = {},
			IsAdmin = function(player: any): boolean
				return s.Runtime.Admins:IsPlayer(player)
			end,
		})
		for name, handler in s.Handlers do
			registry:Register(name, handler)
		end
		for name in s.Handlers do
			local accepted, reason = registry:Handle(fakePlayer(2353469988), { Command = name, Args = {} })
			t.expect(accepted).toBe(false)
			t.expect(reason).toBe("NotAuthorized")
		end
		t.expect(#s.Replies).toBe(0)
	end)
end
