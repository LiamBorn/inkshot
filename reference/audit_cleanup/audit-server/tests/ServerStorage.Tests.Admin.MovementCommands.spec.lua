--!strict
--[[
	Admin panel 2026-10-08 (movement helper, CONTRACT §4.2 / §6): the movement commands to (goto),
	bring (tphere), tp, fly, freeze and unfreeze. Definitions (names, aliases, group, prompts, Needs =
	"Body", plain data apart from Run) and Run against a fake ctx whose Actions record every call:
	who moves where, group spreading, skipping yourself / the destination, the fly group toggle, bots,
	partial failures and refusals.
]]

local ServerScriptService = game:GetService("ServerScriptService")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local COMMANDS = ServerScriptService.Server.Services.AdminService.Commands
local NAMES = { "to", "bring", "tp", "fly", "freeze", "unfreeze" }

type Call = { Name: string, Target: any, Spot: any?, On: boolean? }

local function load(name: string): any
	local module = COMMANDS:FindFirstChild(name)
	assert(module ~= nil and module:IsA("ModuleScript"), "missing command module " .. name)
	return (require :: any)(module)
end

local function target(kind: string, id: number, name: string): any
	if kind == "Bot" then
		return { Kind = "Bot", CombatantId = id, Name = name }
	end
	return { Kind = "Player", Player = { UserId = id, Name = name }, UserId = id, Name = name }
end

-- A fake ctx: the caller is combatant 1 ("me"); `bodies` lists combatants in the round.
local function newCtx(callerInRound: boolean?): (any, { Call }, { [number]: boolean }, { [number]: string })
	local calls: { Call } = {}
	local flying: { [number]: boolean } = {}
	local refuse: { [number]: string } = {}
	local caller = { UserId = 1, Name = "LiamBorn", Kind = nil }
	local function idOf(value: any): number?
		if value == caller then
			return if callerInRound == false then nil else 1
		end
		return if value.Kind == "Bot" then value.CombatantId else value.UserId
	end
	local actions = {
		CombatantOf = idOf,
		FeetOf = function(value: any): CFrame?
			local id = idOf(value)
			return if id ~= nil then CFrame.new(id * 10, 0, 0) else nil
		end,
		BesideOf = function(value: any, index: number?, count: number?): CFrame?
			local id = idOf(value)
			return if id ~= nil then CFrame.new(id * 10, index or 1, count or 1) else nil
		end,
		Teleport = function(value: any, spot: CFrame): (boolean, string?)
			table.insert(calls, { Name = "Teleport", Target = value, Spot = spot })
			local id = idOf(value)
			if id ~= nil and refuse[id] ~= nil then
				return false, refuse[id]
			end
			return true, nil
		end,
		IsFlying = function(value: any): boolean
			return flying[idOf(value) or 0] == true
		end,
		SetFly = function(value: any, on: boolean): (boolean, string?)
			table.insert(calls, { Name = "SetFly", Target = value, On = on })
			local id = idOf(value) :: number
			if refuse[id] ~= nil then
				return false, refuse[id]
			end
			flying[id] = on or nil
			return true, nil
		end,
		Freeze = function(value: any): (boolean, string?)
			table.insert(calls, { Name = "Freeze", Target = value })
			local id = idOf(value) :: number
			if refuse[id] ~= nil then
				return false, refuse[id]
			end
			return true, nil
		end,
		Unfreeze = function(value: any): (boolean, string?)
			table.insert(calls, { Name = "Unfreeze", Target = value })
			local id = idOf(value) :: number
			if refuse[id] ~= nil then
				return false, refuse[id]
			end
			return true, nil
		end,
	}
	local ctx = {
		Caller = caller,
		Actions = actions,
		Ok = function(fmt: string, ...: any): any
			return { Ok = true, Text = string.format(fmt, ...) }
		end,
		Fail = function(fmt: string, ...: any): any
			return { Ok = false, Text = string.format(fmt, ...) }
		end,
		Describe = function(targets: { any }): string
			local names: { string } = {}
			for _, value in targets do
				table.insert(names, if idOf(value) == 1 then "you" else tostring(value.Name))
			end
			return table.concat(names, "+")
		end,
	}
	return ctx, calls, flying, refuse
end

local ME = { Kind = "Player", Player = nil, UserId = 1, Name = "LiamBorn" }

return function(t: TestKit.Context)
	t.describe("definitions", function()
		t.it("are valid movement commands with plain-data prompts", function()
			local aliases: { [string]: string } = { to = "goto", bring = "tphere" }
			for _, name in NAMES do
				local command = load(name)
				t.expect(command.Name).toBe(name)
				t.expect(command.Group).toBe("Movement")
				t.expect(type(command.Description)).toBe("string")
				t.expect(type(command.Run)).toBe("function")
				t.expect(#("Admin." .. name) <= 64).toBe(true)
				if aliases[name] ~= nil then
					t.expect(command.Aliases).toContain(aliases[name])
				end
				t.expect(#command.Args >= 1 and #command.Args <= 8).toBe(true)
				for _, arg in command.Args do
					if name == "fly" and arg.Name == "state" then
						-- (admin dashboard 2026-10-14) fly's on | off | toggle switch; it defaults to the old toggle
						t.expect(arg.Type).toBe("Choice")
						t.expect(arg.Default).toBe("toggle")
						continue
					end
					t.expect(arg.Type == "Player" or arg.Type == "Players").toBe(true)
					t.expect(arg.Needs).toBe("Body")
					for _, value in arg do
						t.expect(type(value) ~= "function").toBe(true)
					end
				end
			end
		end)

		t.it("fly defaults to me; only fly hides bots", function()
			local fly = load("fly")
			t.expect(fly.Args[1].Optional).toBe(true)
			t.expect(fly.Args[1].Default).toBe("me")
			t.expect(fly.Args[1].Options == nil or fly.Args[1].Options.Bots ~= true).toBe(true)
			for _, name in { "to", "bring", "tp", "freeze", "unfreeze" } do
				for _, arg in load(name).Args do
					t.expect(arg.Options and arg.Options.Bots).toBe(true)
				end
			end
		end)
	end)

	t.describe("to", function()
		t.it("teleports you beside the target", function()
			local ctx, calls = newCtx()
			local result = load("to").Run(ctx, target("Player", 2, "Guest"))
			t.expect(result.Ok).toBe(true)
			t.expect(result.Text).toBe("Teleported you to Guest")
			t.expect(#calls).toBe(1)
			t.expect(calls[1].Target).toBe(ctx.Caller)
			t.expect(calls[1].Spot).toBe(CFrame.new(20, 1, 1))
		end)

		t.it("refuses yourself, a caller in the lobby and a failed teleport", function()
			local ctx, calls, _, refuse = newCtx()
			t.expect(load("to").Run(ctx, ME).Text).toBe("You're already there")
			local lobby = newCtx(false)
			t.expect(load("to").Run(lobby, target("Bot", 7, "Bot7")).Text).toBe("You aren't in the round")
			refuse[1] = "LiamBorn is splatted"
			local result = load("to").Run(ctx, target("Bot", 7, "Bot7"))
			t.expect(result.Ok).toBe(false)
			t.expect(result.Text).toBe("LiamBorn is splatted")
			t.expect(#calls).toBe(1)
		end)
	end)

	t.describe("bring", function()
		t.it("spreads the others behind you and skips you", function()
			local ctx, calls = newCtx()
			local result = load("bring").Run(ctx, { ME, target("Player", 2, "Guest"), target("Bot", 7, "Bot7") })
			t.expect(result.Ok).toBe(true)
			t.expect(result.Text).toBe("Brought Guest+Bot7 to you")
			t.expect(#calls).toBe(2)
			t.expect(calls[1].Spot).toBe(CFrame.new(10, 1, 2))
			t.expect(calls[2].Spot).toBe(CFrame.new(10, 2, 2))
		end)

		t.it("reports partial failures and refuses an empty list", function()
			local ctx, _, _, refuse = newCtx()
			refuse[2] = "Guest is splatted"
			local result = load("bring").Run(ctx, { target("Player", 2, "Guest"), target("Bot", 7, "Bot7") })
			t.expect(result.Ok).toBe(true)
			t.expect(result.Text).toBe("Brought Bot7 to you (1 skipped: Guest is splatted)")
			t.expect(load("bring").Run(ctx, { ME }).Text).toBe("Pick someone other than yourself")
			result = load("bring").Run(ctx, { target("Player", 2, "Guest") })
			t.expect(result.Ok).toBe(false)
			t.expect(result.Text).toBe("Guest is splatted")
		end)
	end)

	t.describe("tp", function()
		t.it("moves the first list beside the destination, skipping it", function()
			local ctx, calls = newCtx()
			local destination = target("Player", 3, "Dest")
			local result = load("tp").Run(ctx, { target("Player", 2, "Guest"), destination, ME }, destination)
			t.expect(result.Ok).toBe(true)
			t.expect(result.Text).toBe("Teleported Guest+you to Dest")
			t.expect(#calls).toBe(2)
			t.expect(calls[1].Spot).toBe(CFrame.new(30, 1, 2))
			t.expect(calls[2].Target).toBe(ME)
			t.expect(load("tp").Run(ctx, { destination }, destination).Text).toBe("Pick someone other than Dest")
		end)
	end)

	t.describe("fly", function()
		t.it("turns the group on unless all fly, then lands them", function()
			local ctx, calls, flying = newCtx()
			local guest = target("Player", 2, "Guest")
			flying[2] = true
			local result = load("fly").Run(ctx, { ME, guest })
			t.expect(result.Ok).toBe(true)
			t.expect(result.Text).toBe("Flying: you+Guest (Space up, Ctrl down, Shift faster)")
			t.expect(calls[1].On).toBe(true)
			t.expect(calls[2].On).toBe(true)
			result = load("fly").Run(ctx, { ME, guest })
			t.expect(result.Text).toBe("Landed: you+Guest")
			t.expect(calls[3].On).toBe(false)
		end)

		t.it("skips bots", function()
			local ctx, calls = newCtx()
			local result = load("fly").Run(ctx, { ME, target("Bot", 7, "Bot7") })
			t.expect(result.Text).toBe("Flying: you (Space up, Ctrl down, Shift faster) (1 skipped: Bot7 is a bot: bots can't fly)")
			t.expect(#calls).toBe(1)
			result = load("fly").Run(ctx, { target("Bot", 7, "Bot7") })
			t.expect(result.Ok).toBe(false)
			t.expect(result.Text).toBe("Bot7 is a bot: bots can't fly")
		end)
	end)

	t.describe("freeze / unfreeze", function()
		t.it("freezes and unfreezes each target and reports the skipped ones", function()
			local ctx, calls, _, refuse = newCtx()
			local result = load("freeze").Run(ctx, { target("Player", 2, "Guest"), target("Bot", 7, "Bot7") })
			t.expect(result.Text).toBe("Froze Guest+Bot7")
			t.expect(#calls).toBe(2)
			refuse[7] = "Bot7 isn't frozen"
			result = load("unfreeze").Run(ctx, { target("Player", 2, "Guest"), target("Bot", 7, "Bot7") })
			t.expect(result.Ok).toBe(true)
			t.expect(result.Text).toBe("Unfroze Guest (1 skipped: Bot7 isn't frozen)")
			result = load("unfreeze").Run(ctx, { target("Bot", 7, "Bot7") })
			t.expect(result.Ok).toBe(false)
			t.expect(result.Text).toBe("Bot7 isn't frozen")
		end)
	end)
end
