--!strict
--[[
	Admins (server helper, admin panel 2026-10-08; CONTRACT §4.1, PLAN §5.5): only the UserIds in
	AdminConfig are admins. Studio and group membership grant nothing, the check denies by default,
	and it works with plain-table fake players.
]]

local ServerScriptService = game:GetService("ServerScriptService")

local AdminServiceFolder = ServerScriptService.Server.Services.AdminService
local AdminConfig = require(AdminServiceFolder.AdminConfig) :: any
local Admins = require(AdminServiceFolder.Admins) :: any
local AdminService = require(AdminServiceFolder) :: any
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local QUIET = { Info = function(...: any) end }

local function fakePlayer(userId: any): any
	return {
		Name = "Fake" .. tostring(userId),
		UserId = userId,
		-- a group rank or membership must not matter
		IsInGroup = function(): boolean
			return true
		end,
		GetRankInGroup = function(): number
			return 255
		end,
		GetAttribute = function(): any
			return nil
		end,
	}
end

return function(t: TestKit.Context)
	t.describe("AdminConfig", function()
		t.it("lists exactly the two admins given on 2026-10-08, and is frozen", function()
			t.expect(AdminConfig.Admins).toEqual({ 2353469988, 68666864 })
			t.expect(AdminConfig.Limits.AuditSize).toBe(200)
			t.expect(AdminConfig.Limits.ResultLines).toBe(8)
			t.expect(table.isfrozen(AdminConfig)).toBe(true)
			t.expect(table.isfrozen(AdminConfig.Admins)).toBe(true)
			t.expect(function()
				(AdminConfig.Admins :: any)[3] = 1
			end).toThrow()
		end)
	end)

	t.describe("Admins.new", function()
		t.it("accepts only listed UserIds", function()
			local list = Admins.new({ 7, 9 })
			t.expect(list:Is(7)).toBe(true)
			t.expect(list:Is(9)).toBe(true)
			t.expect(list:Is(8)).toBe(false)
			t.expect(list:Is("7")).toBe(false)
			t.expect(list:Is(nil)).toBe(false)
			t.expect(list:Is(7.5)).toBe(false)
		end)

		t.it("denies everyone when the list is empty or missing", function()
			for _, list in { Admins.new({}), Admins.new(nil) } do
				t.expect(list:Is(2353469988)).toBe(false)
				t.expect(list:IsPlayer(fakePlayer(2353469988))).toBe(false)
				t.expect(list:List()).toEqual({})
			end
		end)

		t.it("works with plain-table fake players and ignores group membership", function()
			local list = Admins.new({ 7 })
			t.expect(list:IsPlayer(fakePlayer(7))).toBe(true)
			t.expect(list:IsPlayer(fakePlayer(8))).toBe(false)
			t.expect(list:IsPlayer(fakePlayer("7"))).toBe(false)
			t.expect(list:IsPlayer({})).toBe(false)
			t.expect(list:IsPlayer(nil)).toBe(false)
		end)

		t.it("ignores bad entries and returns a copy of the list", function()
			local list = Admins.new({ 7, 7, -1, 0, 1.5, "8" :: any, 9 })
			t.expect(list:List()).toEqual({ 7, 9 })
			local copy = list:List()
			copy[1] = 100
			t.expect(list:Is(100)).toBe(false)
		end)
	end)

	t.describe("Studio grants nothing", function()
		t.it("refuses a Studio playtester who isn't listed, and answers a listed one", function()
			for _, studio in { true, false } do
				local replies: { any } = {}
				local runtime = AdminService.new({
					Admins = { 7 },
					Commands = {
						{
							Name = "ping",
							Group = "Tools",
							Description = "ping",
							Run = function(ctx: any): any
								return ctx.Ok("pong")
							end,
						},
					},
					ArgTypes = {},
					ArgWalk = { active = function(): { any }
						return {}
					end },
					Actions = false,
					Services = { CharacterService = { GetCombatantByPlayer = function(): any
						return nil
					end } },
					Logger = QUIET,
					Warn = function() end,
					Effects = {
						IsStudio = function(): boolean
							return studio
						end,
						Fire = function(_player: any, payload: any)
							table.insert(replies, payload)
						end,
						GetEnv = function(): { [string]: any }
							return { Players = {} }
						end,
					},
				})
				t.expect(runtime:Dispatch(fakePlayer(8), "ping", {}).Text).toBe("You're not an admin")
				t.expect(runtime:Dispatch(fakePlayer(7), "ping", {}).Text).toBe("pong")
				t.expect(#replies).toBe(2)
				t.expect(runtime:IsAdmin(7)).toBe(true)
				t.expect(runtime:IsAdmin(8)).toBe(false)
			end
		end)

		t.it("the live runtime uses AdminConfig's list", function()
			t.expect(AdminService:IsAdmin(2353469988)).toBe(true)
			t.expect(AdminService:IsAdmin(68666864)).toBe(true)
			t.expect(AdminService:IsAdmin(1)).toBe(false)
		end)
	end)
end
