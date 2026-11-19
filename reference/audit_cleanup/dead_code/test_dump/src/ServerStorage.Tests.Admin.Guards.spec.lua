--!strict
--[[
	Guards (server helper, admin panel 2026-10-08; CONTRACT §4.6, PLAN §7b): each built-in guard
	refuses its bad case on the server, even when the client skipped the check, and lets the good
	case through. Also through the pipeline: a command's Guards run in order after the hooks, and a
	guard that yields or errors refuses.
]]

local ServerScriptService = game:GetService("ServerScriptService")

local AdminServiceFolder = ServerScriptService.Server.Services.AdminService
local AdminService = require(AdminServiceFolder) :: any
local Admins = require(AdminServiceFolder.Admins) :: any
local Guards = require(AdminServiceFolder.Guards) :: any
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local QUIET = { Info = function(...: any) end }
local ADMIN = 2353469988

local function fakePlayer(userId: number, deployed: boolean?): any
	local attributes: { [string]: any } = { Deployed = deployed ~= false }
	return {
		Name = "Fake" .. userId,
		UserId = userId,
		GetAttribute = function(_self: any, key: string): any
			return attributes[key]
		end,
	}
end

local function target(player: any): any
	return { Kind = "Player", Player = player, UserId = player.UserId, Name = player.Name }
end

local function bot(id: number): any
	return { Kind = "Bot", CombatantId = id, Name = "Bot" .. id }
end

local function ctxWith(caller: any, args: { any }): any
	return {
		Caller = caller,
		Args = args,
		Admins = Admins.new({ ADMIN }),
		Env = {
			IsDeployed = function(player: any): boolean
				return player:GetAttribute("Deployed") == true
			end,
		},
	}
end

return function(t: TestKit.Context)
	local me = fakePlayer(ADMIN)
	local guest = fakePlayer(5)
	local lobby = fakePlayer(6, false)

	t.it("MaxTargets(i, n)", function()
		local guard = Guards.MaxTargets(1, 2)
		t.expect(guard(ctxWith(me, { { target(me), target(guest) } }))).toBeNil()
		t.expect(guard(ctxWith(me, { target(guest) }))).toBeNil()
		t.expect(guard(ctxWith(me, { { target(me), target(guest), bot(1) } }))).toBe("Too many targets (3, at most 2)")
		t.expect(guard(ctxWith(me, { {} }))).toBe("Pick at least one target")
		t.expect(guard(ctxWith(me, { "all" }))).toBe("Pick at least one target")
	end)

	t.it("MaxTextLength(i, n) counts characters", function()
		local guard = Guards.MaxTextLength(2, 5)
		t.expect(guard(ctxWith(me, { 1, "hello" }))).toBeNil()
		t.expect(guard(ctxWith(me, { 1, "héllo" }))).toBeNil()
		t.expect(guard(ctxWith(me, { 1, "hello!" }))).toBe("That text is too long (at most 5 characters)")
	end)

	t.it("NonEmptyText(i)", function()
		local guard = Guards.NonEmptyText(1)
		t.expect(guard(ctxWith(me, { "hi" }))).toBeNil()
		t.expect(guard(ctxWith(me, { "   " }))).toBe("The text can't be empty")
		t.expect(guard(ctxWith(me, { "" }))).toBe("The text can't be empty")
		t.expect(guard(ctxWith(me, { nil }))).toBe("The text can't be empty")
		t.expect(guard(ctxWith(me, { 5 }))).toBe("The text can't be empty")
	end)

	t.it("NotSelf(i)", function()
		local guard = Guards.NotSelf(1)
		t.expect(guard(ctxWith(me, { { target(guest), bot(2) } }))).toBeNil()
		t.expect(guard(ctxWith(me, { { target(guest), target(me) } }))).toBe("You can't target yourself")
		t.expect(guard(ctxWith(me, { target(me) }))).toBe("You can't target yourself")
	end)

	t.it("HasBody(i?) checks the targets, or the caller when i is nil", function()
		local guard = Guards.HasBody(1)
		t.expect(guard(ctxWith(me, { { target(guest), bot(3) } }))).toBeNil()
		t.expect(guard(ctxWith(me, { { target(guest), target(lobby) } }))).toBe("Fake6 isn't in the round")
		t.expect(Guards.HasBody()(ctxWith(me, {}))).toBeNil()
		t.expect(Guards.HasBody()(ctxWith(lobby, {}))).toBe("You need to be in the round")
		local noEnv = ctxWith(me, { target(guest) })
		noEnv.Env = nil
		t.expect(guard(noEnv)).toBe("Fake5 isn't in the round") -- no lookup: fail closed
	end)

	t.it("returns the arg index with an arg-bound refusal, and none for the caller", function()
		t.expect(select(2, Guards.MaxTargets(3, 1)(ctxWith(me, { 1, 2, {} })))).toBe(3)
		t.expect(select(2, Guards.MaxTextLength(2, 1)(ctxWith(me, { 1, "ab" })))).toBe(2)
		t.expect(select(2, Guards.NonEmptyText(1)(ctxWith(me, { "" })))).toBe(1)
		t.expect(select(2, Guards.NotSelf(1)(ctxWith(me, { target(me) })))).toBe(1)
		t.expect(select(2, Guards.HasBody(2)(ctxWith(me, { 1, target(lobby) })))).toBe(2)
		t.expect(select(2, Guards.NotAdmin(1)(ctxWith(guest, { target(me) })))).toBe(1)
		t.expect(select("#", Guards.HasBody()(ctxWith(lobby, {})))).toBe(1)
	end)

	t.it("NotAdmin(i) refuses any target on the admin list", function()
		local guard = Guards.NotAdmin(1)
		t.expect(guard(ctxWith(me, { { target(guest), bot(1) } }))).toBeNil()
		t.expect(guard(ctxWith(me, { { target(guest), target(me) } }))).toBe("Fake2353469988 is an admin")
		local disguised = { Kind = "Player", Player = me, Name = "x" } -- no UserId on the target itself
		t.expect(guard(ctxWith(guest, { disguised }))).toBe("x is an admin")
	end)

	t.describe("in the pipeline", function()
		local function build(guards: { any }): (any, { calls: number })
			local seen = { calls = 0 }
			local runtime = AdminService.new({
				Admins = { ADMIN },
				Commands = {
					{
						Name = "guarded",
						Group = "Tools",
						Description = "guarded",
						Guards = guards,
						Run = function(ctx: any): any
							seen.calls += 1
							return ctx.Ok("ran")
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
					Fire = function() end,
					GetEnv = function(): { [string]: any }
						return { Players = {} }
					end,
				},
			})
			return runtime, seen
		end

		t.it("runs the command's guards in order; the first string refuses", function()
			local order: { number } = {}
			local runtime, seen = build({
				function(): string?
					table.insert(order, 1)
					return nil
				end,
				function(): string?
					table.insert(order, 2)
					return "second says no"
				end,
				function(): string?
					table.insert(order, 3)
					return nil
				end,
			})
			t.expect(runtime:Dispatch(me, "guarded", {}).Text).toBe("second says no")
			t.expect(order).toEqual({ 1, 2 })
			t.expect(seen.calls).toBe(0)
		end)

		t.it("refuses when a guard yields or errors", function()
			local yielding, seenYield = build({
				function(): string?
					task.wait()
					return nil
				end,
			})
			t.expect(yielding:Dispatch(me, "guarded", {}).Text).toBe("Something went wrong")
			t.expect(seenYield.calls).toBe(0)
			local failing, seenFail = build({
				function(): string?
					error("bad guard")
				end,
			})
			t.expect(failing:Dispatch(me, "guarded", {}).Text).toBe("Something went wrong")
			t.expect(seenFail.calls).toBe(0)
		end)

		t.it("HasBody() refuses a caller who isn't in the round", function()
			local runtime, seen = build({ Guards.HasBody() })
			local runtimeDeployed = runtime
			runtimeDeployed:SetEffects({
				Fire = function() end,
				GetEnv = function(): { [string]: any }
					return {
						Players = {},
						IsDeployed = function(player: any): boolean
							return player:GetAttribute("Deployed") == true
						end,
					}
				end,
			})
			t.expect(runtime:Dispatch(fakePlayer(ADMIN, false), "guarded", {}).Text).toBe("You need to be in the round")
			t.expect(runtime:Dispatch(fakePlayer(ADMIN, true), "guarded", {}).Text).toBe("ran")
			t.expect(seen.calls).toBe(1)
		end)
	end)
end
