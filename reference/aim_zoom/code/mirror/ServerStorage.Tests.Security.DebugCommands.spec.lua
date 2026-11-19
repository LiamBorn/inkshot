--!strict
--[[
	DebugCommands (Chat 24): the DebugCommand remote's schema, authorisation (Studio / allow-listed
	admins only) and registry. Pure module: fake players, no remotes.
]]

local ServerScriptService = game:GetService("ServerScriptService")

local DebugCommands = require(ServerScriptService.Server.Services.SecurityService.DebugCommands)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local function fakePlayer(userId: number): Player
	return ({ Name = "Fake" .. userId, UserId = userId } :: any) :: Player
end

return function(t: TestKit.Context)
	t.describe("schema", function()
		local validate = DebugCommands.validateRequest

		t.it("accepts a command with up to 8 primitive arguments", function()
			t.expect((validate({ Command = "StartMatch" }))).toBe(true)
			t.expect((validate({ Command = "Give", Args = { 1, "a", true, -2.5 } :: { any } }))).toBe(true)
			t.expect((validate({ Command = "X", Args = {} }))).toBe(true)
		end)

		t.it("rejects missing, empty or long commands, bad arguments and extra keys", function()
			local bad: { any } = {
				{},
				{ Command = "" },
				{ Command = string.rep("a", 65) },
				{ Command = 5 },
				{ Command = "X", Args = { {} } },
				{ Command = "X", Args = { 0 / 0 } },
				{ Command = "X", Args = { math.huge } },
				{ Command = "X", Args = { string.rep("b", 65) } },
				{ Command = "X", Args = { 1, 2, 3, 4, 5, 6, 7, 8, 9 } },
				{ Command = "X", Args = { [1] = 1, [3] = 3 } },
				{ Command = "X", Extra = true },
			}
			for index, payload in bad do
				if (validate(payload)) then
					t.fail("payload " .. index .. " passed the schema")
				end
			end
		end)
	end)

	t.describe("registry", function()
		local function registry(studio: boolean, admins: { number }?): DebugCommands.Registry
			return DebugCommands.new({
				IsStudio = function(): boolean
					return studio
				end,
				AllowInStudio = true,
				AdminUserIds = admins or {},
			})
		end

		t.it("authorises Studio sessions and allow-listed admins only", function()
			t.expect(registry(true):IsAuthorized(fakePlayer(1))).toBe(true)
			t.expect(registry(false):IsAuthorized(fakePlayer(1))).toBe(false)
			t.expect(registry(false, { 7 }):IsAuthorized(fakePlayer(7))).toBe(true)
			t.expect(registry(false, { 7 }):IsAuthorized(fakePlayer(8))).toBe(false)
		end)

		t.it("rejects unauthorised players before looking at the command, and unknown commands", function()
			local live = registry(false)
			local ran = 0
			live:Register("Ping", function()
				ran += 1
			end)
			t.expect(select(2, live:Handle(fakePlayer(1), { Command = "Ping" }))).toBe("NotAuthorized")
			local studio = registry(true)
			t.expect(select(2, studio:Handle(fakePlayer(1), { Command = "Nope" }))).toBe("UnknownCommand")
			t.expect(ran).toBe(0)
		end)

		t.it("runs a registered handler with a copy of the arguments, and unregisters it", function()
			local studio = registry(true)
			local seen: { any } = {}
			local unregister = studio:Register("Echo", function(_player: Player, args: { any })
				seen = args
			end)
			local args: { any } = { 1, "two" }
			t.expect((studio:Handle(fakePlayer(1), { Command = "Echo", Args = args }))).toBe(true)
			t.expect(seen[2]).toBe("two")
			args[2] = "changed"
			t.expect(seen[2]).toBe("two")
			t.expect(studio:Has("Echo")).toBe(true)
			unregister()
			t.expect(studio:Has("Echo")).toBe(false)
			t.expect(select(2, studio:Handle(fakePlayer(1), { Command = "Echo" }))).toBe("UnknownCommand")
		end)

		t.it("refuses duplicate names and bad handlers", function()
			local studio = registry(true)
			studio:Register("A", function() end)
			t.expect(function()
				studio:Register("A", function() end)
			end).toThrow("already registered")
			t.expect(function()
				studio:Register("", function() end)
			end).toThrow("name")
			t.expect(function()
				studio:Register("B", 5 :: any)
			end).toThrow("handler")
		end)
	end)
end
