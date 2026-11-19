--!strict
--[[
	Hooks (server helper, admin panel 2026-10-08; CONTRACT §4.3 step 7 / 9, PLAN §7b): BeforeRun hooks
	run in priority order (ties in registration order), the first string refuses and stops the rest
	and the command, AfterRun hooks see ctx.Result, unregister works, and no hook may yield (a
	yielding or failing hook refuses). The built-in admin check (-100) runs before custom hooks.
]]

local ServerScriptService = game:GetService("ServerScriptService")

local AdminServiceFolder = ServerScriptService.Server.Services.AdminService
local AdminService = require(AdminServiceFolder) :: any
local Hooks = require(AdminServiceFolder.Hooks) :: any
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local QUIET = { Info = function(...: any) end }
local ADMIN = 2353469988

local function fakePlayer(userId: number): any
	return {
		Name = "Fake" .. userId,
		UserId = userId,
		GetAttribute = function(): any
			return nil
		end,
	}
end

return function(t: TestKit.Context)
	t.describe("HookSet", function()
		t.it("runs BeforeRun hooks by priority, then registration order, and stops at the first refusal", function()
			local set = Hooks.new(function() end)
			local order: { string } = {}
			set:Register("BeforeRun", function(): string?
				table.insert(order, "b0")
				return nil
			end)
			set:Register("BeforeRun", function(): string?
				table.insert(order, "a-5")
				return nil
			end, -5)
			set:Register("BeforeRun", function(): string?
				table.insert(order, "c0")
				return "stop here"
			end, 0)
			set:Register("BeforeRun", function(): string?
				table.insert(order, "d10")
				return nil
			end, 10)
			t.expect(set:RunBefore({})).toBe("stop here")
			t.expect(order).toEqual({ "a-5", "b0", "c0" })
		end)

		t.it("passes a hook's arg index through with its refusal", function()
			local set = Hooks.new(function() end)
			set:Register("BeforeRun", function(): (string?, number?)
				return "bad arg", 2
			end)
			local reason, index = set:RunBefore({})
			t.expect(reason).toBe("bad arg")
			t.expect(index).toBe(2)
			local other = Hooks.new(function() end)
			other:Register("BeforeRun", function(): (string?, number?)
				return "no index"
			end)
			t.expect(select(2, other:RunBefore({}))).toBeNil()
		end)

		t.it("unregisters", function()
			local set = Hooks.new(function() end)
			local unregister = set:Register("BeforeRun", function(): string?
				return "no"
			end)
			t.expect(set:Count("BeforeRun")).toBe(1)
			unregister()
			t.expect(set:Count("BeforeRun")).toBe(0)
			t.expect(set:RunBefore({})).toBeNil()
		end)

		t.it("refuses when a hook yields or errors, and reports it", function()
			local reports: { string } = {}
			local set = Hooks.new(function(message: string)
				table.insert(reports, message)
			end)
			local resumed = false
			local unregister = set:Register("BeforeRun", function(): string?
				task.wait()
				resumed = true
				return nil
			end)
			t.expect(set:RunBefore({})).toBe("A hook yielded")
			unregister()
			set:Register("BeforeRun", function(): string?
				error("broken")
			end)
			t.expect(set:RunBefore({})).toBe("Something went wrong")
			t.expect(#reports).toBe(2)
			task.wait()
			task.wait()
			t.expect(resumed).toBe(false) -- the yielded hook was cancelled
		end)

		t.it("refuses bad registrations", function()
			local set = Hooks.new(function() end)
			t.expect(function()
				set:Register("Whenever" :: any, function() end)
			end).toThrow("kind")
			t.expect(function()
				set:Register("BeforeRun", 5 :: any)
			end).toThrow("function")
			t.expect(function()
				set:Register("BeforeRun", function() end, "high" :: any)
			end).toThrow("priority")
		end)

		t.it("callNoYield reports ok, error and yield", function()
			t.expect((Hooks.callNoYield(function(): number
				return 1
			end))).toBe("ok")
			t.expect(select(2, Hooks.callNoYield(function(a: number, b: number): number
				return a + b
			end, 2, 3))).toBe(5)
			t.expect((Hooks.callNoYield(function()
				error("x")
			end))).toBe("error")
			t.expect((Hooks.callNoYield(function()
				task.wait()
			end))).toBe("yield")
		end)
	end)

	t.describe("in the pipeline", function()
		local function build(): (any, { calls: number }, { any })
			local seen = { calls = 0 }
			local replies: { any } = {}
			local runtime = AdminService.new({
				Admins = { ADMIN },
				Commands = {
					{
						Name = "ping",
						Group = "Tools",
						Description = "ping",
						Run = function(ctx: any): any
							seen.calls += 1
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
					Fire = function(_player: any, payload: any)
						table.insert(replies, payload)
					end,
					GetEnv = function(): { [string]: any }
						return { Players = {} }
					end,
				},
			})
			return runtime, seen, replies
		end

		t.it("has the built-in hooks: admin check, target rule and ranked lock (BeforeRun), audit (AfterRun)", function()
			local runtime = build()
			t.expect(runtime.Hooks:Count("BeforeRun")).toBe(3) -- (audit 2026-11-12, D3 / server_meta#8) + the ranked lock
			t.expect(runtime.Hooks:Count("AfterRun")).toBe(1)
		end)

		t.it("a refusing hook stops the command and becomes the reply", function()
			local runtime, seen, replies = build()
			local unregister = runtime:RegisterHook("BeforeRun", function(ctx: any): string?
				return if ctx.Command.Name == "ping" then "Pings are off" else nil
			end)
			t.expect(runtime:Dispatch(fakePlayer(ADMIN), "ping", {}).Text).toBe("Pings are off")
			t.expect(seen.calls).toBe(0)
			t.expect(replies[#replies].Text).toBe("Pings are off")
			unregister()
			t.expect(runtime:Dispatch(fakePlayer(ADMIN), "ping", {}).Text).toBe("pong")
			t.expect(seen.calls).toBe(1)
		end)

		t.it("custom hooks never see non-admins: the admin check comes first", function()
			local runtime, seen = build()
			local asked = 0
			runtime:RegisterHook("BeforeRun", function(): string?
				asked += 1
				return nil
			end, -1000)
			runtime:Dispatch(fakePlayer(5), "ping", {})
			t.expect(asked).toBe(0)
			t.expect(seen.calls).toBe(0)
			runtime:Dispatch(fakePlayer(ADMIN), "ping", {})
			t.expect(asked).toBe(1)
		end)

		t.it("a yielding hook refuses the command", function()
			local runtime, seen = build()
			runtime:RegisterHook("BeforeRun", function(): string?
				task.wait()
				return nil
			end)
			t.expect(runtime:Dispatch(fakePlayer(ADMIN), "ping", {}).Text).toBe("A hook yielded")
			t.expect(seen.calls).toBe(0)
		end)

		t.it("AfterRun hooks see the result, and their answers change nothing", function()
			local runtime = build()
			local results: { any } = {}
			runtime:RegisterHook("AfterRun", function(ctx: any): string?
				table.insert(results, ctx.Result)
				return "ignored"
			end, 50)
			local result = runtime:Dispatch(fakePlayer(ADMIN), "ping", {})
			t.expect(result.Ok).toBe(true)
			t.expect(results[1].Text).toBe("pong")
			t.expect(runtime:GetAudit():Count()).toBe(1)
		end)
	end)
end
