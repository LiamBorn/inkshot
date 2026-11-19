--!strict
-- Audit/Server (2026-11-12) D3 / server_meta#8 #9 #10: admin test tools. Every round-changing command (groups Movement,
-- Players, Match; an announcement excepted) is refused while a ranked match runs; Powers.ClearAll turns every power off
-- (the non-admins' and bots' only, when asked); a non-admin given a power earns nothing for the round; crate rigging
-- never runs outside Studio.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Admin = ServerScriptService.Server.Services.AdminService
local AdminService = require(Admin) :: any
local Powers = require(Admin.Powers) :: any
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local ADMIN, PLAYER = 1001, 2001
local QUIET = { Debug = function() end, Info = function() end, Warn = function() end, Error = function() end }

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

-- An isolated runtime with three test commands (Players, Match "announce", Data) and a MatchService whose running
-- match is ranked while `ranked.On` is true.
local function harness(): any
	local ranked = { On = false }
	local admin = fakePlayer(ADMIN, "Boss")
	local function command(name: string, group: string): any
		return {
			Name = name,
			Group = group,
			Description = "test command " .. name,
			Args = {},
			Run = function(ctx: any): any
				return ctx.Ok("ran %s", name)
			end,
		}
	end
	local runtime = AdminService.new({
		Admins = { ADMIN },
		Commands = { command("poke", "Players"), command("announce", "Match"), command("look", "Data") },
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
					return { Ranked = ranked.On }
				end,
			},
		},
		Actions = false,
		Logger = QUIET,
		Warn = function(_message: string) end,
		Effects = {
			IsStudio = function(): boolean
				return true
			end,
			Now = function(): number
				return 5000
			end,
			Fire = function(_target: any, _payload: any) end,
			FireAll = function(_payload: any) end,
			GetEnv = function(caller: any): { [string]: any }
				return { Caller = caller, Players = { admin }, Teams = {}, Bots = {} }
			end,
		},
	})
	return { Runtime = runtime, Ranked = ranked, Admin = admin }
end

return function(t: TestKit.Context)
	t.beforeEach(function()
		Powers._Reset()
	end)
	t.afterEach(function()
		Powers._Reset()
	end)

	t.describe("a ranked match (server_meta#8)", function()
		t.it("refuses every round-changing command while it runs; an announcement and data tools still work", function()
			local h = harness()
			t.expect(h.Runtime:Dispatch(h.Admin, "poke", {}).Ok).toBe(true)
			h.Ranked.On = true
			local refused = h.Runtime:Dispatch(h.Admin, "poke", {})
			t.expect(refused.Ok).toBe(false)
			t.expect(refused.Text).toContain("ranked")
			t.expect(h.Runtime:Dispatch(h.Admin, "announce", {}).Ok).toBe(true)
			t.expect(h.Runtime:Dispatch(h.Admin, "look", {}).Ok).toBe(true)
			h.Ranked.On = false
			t.expect(h.Runtime:Dispatch(h.Admin, "poke", {}).Ok).toBe(true)
		end)
	end)

	t.describe("powers (server_meta#8 #9)", function()
		t.it("ClearAll turns every power off; exceptAdmins keeps the admins' and clears the bots'", function()
			local admin = fakePlayer(ADMIN, "Boss")
			admin:SetAttribute("IsAdmin", true)
			local guest = fakePlayer(PLAYER, "Guest")
			Powers.SetForPlayer(admin, "OneShot", true)
			Powers.SetForPlayer(guest, "InfInk", true)
			Powers.SetForPlayer(guest, "Speed", 2)
			Powers.SetForCombatant(77, "BigInk", true) -- a bot
			t.expect(Powers.ClearAll(true)).toBe(3)
			t.expect(Powers.ForPlayer(guest)).toEqual({})
			t.expect(guest:GetAttribute("AdminInfInk")).toBeNil()
			t.expect(Powers.Has(77, "BigInk")).toBe(false)
			t.expect(Powers.ForPlayer(admin)).toEqual({ OneShot = true })
			t.expect(Powers.ClearAll(false)).toBe(1) -- a ranked match starts: the admin's go too
			t.expect(Powers.ForPlayer(admin)).toEqual({})
		end)

		t.it("a non-admin who had a power on in the round earns nothing for it", function()
			local guest = fakePlayer(PLAYER, "Guest")
			t.expect(Powers.UsedThisRound(guest)).toBe(false)
			Powers.SetForPlayer(guest, "OneShot", true)
			t.expect(Powers.UsedThisRound(guest)).toBe(true)
			Powers.SetForPlayer(guest, "OneShot", false)
			t.expect(Powers.UsedThisRound(guest)).toBe(true) -- on at some point this round
			Powers.ResetRound()
			t.expect(Powers.UsedThisRound(guest)).toBe(false)
		end)
	end)

	t.describe("crate rigging (server_meta#10)", function()
		t.it("craterig refuses outside Studio before it reaches CrateService", function()
			local def = require(Admin.Commands.craterig) :: any
			local rigs = 0
			local ctx: any = {
				Caller = fakePlayer(ADMIN, "Boss"),
				IsStudio = false,
				Services = {
					CrateService = {
						Rig = function(): (boolean, string?)
							rigs += 1
							return true, nil
						end,
					},
				},
				Log = function() end,
			}
			function ctx.Fail(fmt: string, ...: any): any
				return { Ok = false, Text = string.format(fmt, ...) }
			end
			function ctx.Ok(fmt: string, ...: any): any
				return { Ok = true, Text = string.format(fmt, ...) }
			end
			local result = def.Run(ctx, "Legendary", 3)
			t.expect(result.Ok).toBe(false)
			t.expect(rigs).toBe(0)
		end)
	end)
end
