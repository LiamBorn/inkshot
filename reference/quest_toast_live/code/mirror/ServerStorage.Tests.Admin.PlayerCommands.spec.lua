--!strict
--[[
	Admin/PlayerCommands (players helper, admin panel 2026-10-08; CONTRACT.md §4.2, §4.5, §5; PLAN §6
	Players): kill, respawn, god, refill, charge, weapon and team, each Run called with a fake ctx whose
	Services are fakes that only record what they were asked. Nothing real is splatted, spawned, deployed,
	equipped or moved. Edit mode or Play, pure.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local AdminServiceFolder = ServerScriptService.Server.Services:FindFirstChild("AdminService")
local Commands = if AdminServiceFolder ~= nil then AdminServiceFolder:FindFirstChild("Commands") else nil

local DEPLOYED = Keys.PlayerAttributes.Deployed
local INVULNERABLE = "Invulnerable"

local function command(name: string): any
	local module = if Commands ~= nil then Commands:FindFirstChild(name) else nil
	assert(module ~= nil and module:IsA("ModuleScript"), "AdminService.Commands." .. name .. " is missing")
	return (require :: any)(module)
end

type Call = { Method: string, Args: { any } }

-- A fake player (a plain table, as the ArgTypes and the commands read it).
local function fakePlayer(name: string, userId: number, deployed: boolean?): any
	local attributes: { [string]: any } = { [DEPLOYED] = deployed }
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

local function playerTarget(player: any): any
	return { Kind = "Player", Player = player, UserId = player.UserId, Name = player.Name }
end

local function botTarget(id: number, name: string): any
	return { Kind = "Bot", CombatantId = id, Name = name }
end

--[[
	The fake world: combatants by id ({ Alive, Modifiers, Team }), the players' ids by UserId, and every
	service call in order. Services is strict: a command that reaches for a service the spec did not fake
	fails the test instead of touching a real one.
]]
local function newWorld(): any
	local world: any = {
		Calls = {} :: { Call },
		Combatants = {} :: { [number]: any },
		ByUserId = {} :: { [number]: number },
		Implemented = { InkAK = true, InkSniper = true },
		DeployResult = { true, nil } :: { any },
		TeamType = "Teams",
		TeamCount = 2,
	}
	local function record(method: string, ...: any)
		table.insert(world.Calls, { Method = method, Args = table.pack(...) })
	end
	function world.add(id: number, alive: boolean?, team: number?): any
		local combatant = { Id = id, Alive = alive ~= false, Modifiers = {}, Team = team or 1, Charge = 0, LockedUntil = 123 }
		world.Combatants[id] = combatant
		return combatant
	end
	function world.addPlayer(player: any, id: number, alive: boolean?, team: number?): any
		world.ByUserId[player.UserId] = id
		return world.add(id, alive, team)
	end
	function world.calls(method: string): { { any } }
		local out = {}
		for _, call in world.Calls do
			if call.Method == method then
				table.insert(out, call.Args)
			end
		end
		return out
	end
	function world.methods(): { string }
		local out = {}
		for _, call in world.Calls do
			table.insert(out, call.Method)
		end
		return out
	end

	local CharacterService: any = {
		ModifierChanged = Signal.new(),
		CombatantRemoving = Signal.new(),
	}
	function CharacterService.AddModifier(_self: any, id: number, name: string, duration: number)
		record("AddModifier", id, name, duration)
		local combatant = world.Combatants[id]
		if combatant ~= nil and combatant.Modifiers[name] == nil then
			combatant.Modifiers[name] = duration
			CharacterService.ModifierChanged:Fire(combatant, name, true)
		end
	end
	function CharacterService.RemoveModifier(_self: any, id: number, name: string)
		record("RemoveModifier", id, name)
		local combatant = world.Combatants[id]
		if combatant ~= nil and combatant.Modifiers[name] ~= nil then
			combatant.Modifiers[name] = nil
			CharacterService.ModifierChanged:Fire(combatant, name, false)
		end
	end
	function CharacterService.HasModifier(_self: any, id: number, name: string): boolean
		local combatant = world.Combatants[id]
		return combatant ~= nil and combatant.Modifiers[name] ~= nil
	end
	function CharacterService.AddInk(_self: any, id: number, amount: number)
		record("AddInk", id, amount)
	end
	function CharacterService.GetCombatantByPlayer(_self: any, player: any): any
		local id = world.ByUserId[player.UserId]
		return if id ~= nil then world.Combatants[id] else nil
	end

	local DamageService: any = {}
	function DamageService.IsAlive(_self: any, id: number): boolean
		local combatant = world.Combatants[id]
		return combatant ~= nil and combatant.Alive
	end
	function DamageService.ResetHealth(_self: any, id: number)
		record("ResetHealth", id)
	end
	function DamageService.Kill(_self: any, ...: any)
		record("Kill", ...)
		local combatant = world.Combatants[(...)]
		if combatant ~= nil then
			combatant.Alive = false
		end
	end

	local RespawnService: any = { Respawned = Signal.new() }
	function RespawnService.SpawnNow(_self: any, id: number)
		record("SpawnNow", id)
	end
	-- What a real spawn does to a combatant: a new character (modifiers cleared), alive, then Respawned.
	function world.respawn(id: number)
		local combatant = world.Combatants[id]
		local names = {}
		for name in combatant.Modifiers do
			table.insert(names, name)
		end
		table.clear(combatant.Modifiers)
		for _, name in names do
			CharacterService.ModifierChanged:Fire(combatant, name, false)
		end
		combatant.Alive = true
		RespawnService.Respawned:Fire(combatant)
	end
	function world.die(id: number)
		local combatant = world.Combatants[id]
		combatant.Alive = false
		local names = {}
		for name in combatant.Modifiers do
			table.insert(names, name)
		end
		table.clear(combatant.Modifiers)
		for _, name in names do
			CharacterService.ModifierChanged:Fire(combatant, name, false)
		end
	end

	local RotationService: any = {}
	function RotationService.Deploy(_self: any, player: any): (boolean, string?)
		record("Deploy", player)
		return world.DeployResult[1], world.DeployResult[2]
	end

	local WeaponService: any = {}
	function WeaponService.IsImplemented(_self: any, weaponId: string): boolean
		record("IsImplemented", weaponId)
		return world.Implemented[weaponId] == true
	end
	function WeaponService.Equip(_self: any, id: number, loadout: any): boolean
		record("Equip", id, loadout)
		return true
	end
	function WeaponService.RefillAmmo(_self: any, id: number): boolean
		record("RefillAmmo", id)
		return true
	end

	local SpecialService: any = {}
	function SpecialService.SetCharge(_self: any, id: number, fraction: number)
		record("SetCharge", id, fraction)
		world.Combatants[id].Charge = fraction
	end
	function SpecialService.ClearLock(_self: any, id: number)
		record("ClearLock", id)
		world.Combatants[id].LockedUntil = nil
	end
	function SpecialService.IsReady(_self: any, id: number): boolean
		return world.Combatants[id].Charge >= 1
	end
	function SpecialService.GetLockedUntil(_self: any, id: number): number?
		return world.Combatants[id].LockedUntil
	end

	local TeamService: any = {}
	function TeamService.GetConfiguration(_self: any): any
		return { TeamType = world.TeamType, TeamCount = world.TeamCount, PaletteId = "Spec" }
	end
	function TeamService.GetTeam(_self: any, id: number): number
		return world.Combatants[id].Team
	end
	function TeamService.SetTeam(_self: any, id: number, teamId: number)
		record("SetTeam", id, teamId)
		world.Combatants[id].Team = teamId
	end
	function TeamService.GetTeamDisplayName(_self: any, teamId: number): string
		return if teamId == 1 then "Tangerine" elseif teamId == 2 then "Blueberry" else ""
	end

	local services = {
		CharacterService = CharacterService,
		DamageService = DamageService,
		RespawnService = RespawnService,
		RotationService = RotationService,
		WeaponService = WeaponService,
		SpecialService = SpecialService,
		TeamService = TeamService,
	}
	world.Services = setmetatable(services, {
		__index = function(_, name: any): any
			error("the command asked for a service the spec did not fake: " .. tostring(name), 2)
		end,
	})
	return world
end

local function format(fmt: string, ...: any): string
	if select("#", ...) == 0 then
		return fmt
	end
	return string.format(fmt, ...)
end

-- The fake ctx (CONTRACT §4.5): Ok / Fail / Lines results, Describe, CombatantOf, the fake Services.
local function fakeCtx(world: any, caller: any): any
	local ctx: any = {
		Caller = caller,
		IsStudio = true,
		DryRun = false,
		Services = world.Services,
		Args = {},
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
	function ctx.Describe(targets: { any }): string
		local names = {}
		for _, target in targets do
			table.insert(names, if target.Kind == "Player" and target.Player == caller then "you" else target.Name)
		end
		return table.concat(names, ", ")
	end
	function ctx.CombatantOf(target: any): number?
		if target.Kind == "Bot" then
			return target.CombatantId
		end
		return world.ByUserId[target.Player.UserId]
	end
	function ctx.Log() end
	return ctx
end

return function(t: TestKit.Context)
	if Commands == nil then
		t.skip("player commands (AdminService.Commands is missing)", function() end)
		return
	end

	local admin = fakePlayer("Admin", 2353469988, true)
	local alice = fakePlayer("Alice", 101, true)
	local lobby = fakePlayer("Lobby", 102, false)

	t.describe("definitions", function()
		t.it("are the Players commands with the planned prompts", function()
			local kill = command("kill")
			t.expect(kill.Name).toBe("kill")
			t.expect(kill.Group).toBe("Players")
			t.expect(kill.Aliases).toContain("splat")
			t.expect(kill.Args[1].Type).toBe("Players")
			t.expect(kill.Args[1].Needs).toBe("Body")
			t.expect(kill.Args[1].Options.Bots).toBe(true)

			local respawn = command("respawn")
			t.expect(respawn.Args[1].Needs).toBeNil() -- lobby players must reach Run to be deployed
			t.expect(respawn.Args[1].Optional).toBe(true)
			t.expect(respawn.Args[1].Default).toBe("me")
			t.expect(respawn.Args[1].Options.Bots).toBe(true)

			for _, name in { "god", "refill", "charge" } do
				local def = command(name)
				t.expect(def.Group).toBe("Players")
				t.expect(def.Args[1].Default).toBe("me")
			end
			t.expect(command("refill").Args[1].Needs).toBe("Body")
			t.expect(command("charge").Args[1].Needs).toBe("Body")
			t.expect(command("weapon").Args[2].Type).toBe("Weapon")
			t.expect(command("team").Args[2].Type).toBe("Team")
		end)
	end)

	t.describe("kill", function()
		t.it("clears the combat history, then splats with no killer", function()
			local world = newWorld()
			world.addPlayer(alice, 11)
			world.add(50)
			local result = command("kill").Run(fakeCtx(world, admin), { playerTarget(alice), botTarget(50, "Bot50") })
			t.expect(result.Ok).toBe(true)
			t.expect(world.methods()).toEqual({ "ResetHealth", "Kill", "ResetHealth", "Kill" })
			for _, args in world.calls("Kill") do
				t.expect(args[2]).toBe("System")
				t.expect(args[3]).toBeNil() -- no attacker: nobody gets the splat
				t.expect(args.n).toBe(2)
			end
			t.expect(world.Combatants[11].Alive).toBe(false)
		end)

		t.it("skips targets that are already splatted, and refuses when all are", function()
			local world = newWorld()
			world.addPlayer(alice, 11, false)
			world.add(50)
			local result = command("kill").Run(fakeCtx(world, admin), { playerTarget(alice), botTarget(50, "Bot50") })
			t.expect(result.Ok).toBe(true)
			t.expect(result.Text).toContain("Alice")
			t.expect(#world.calls("Kill")).toBe(1)
			local again = command("kill").Run(fakeCtx(world, admin), { playerTarget(alice) })
			t.expect(again.Ok).toBe(false)
			t.expect(#world.calls("Kill")).toBe(1)
		end)
	end)

	t.describe("respawn", function()
		t.it("respawns deployed players and bots with SpawnNow", function()
			local world = newWorld()
			world.addPlayer(alice, 11)
			world.add(50)
			local result = command("respawn").Run(fakeCtx(world, admin), { playerTarget(alice), botTarget(50, "Bot50") })
			t.expect(result.Ok).toBe(true)
			t.expect(world.calls("SpawnNow")).toEqual({ { 11, n = 1 }, { 50, n = 1 } })
			t.expect(#world.calls("Deploy")).toBe(0)
		end)

		t.it("deploys a lobby player and never calls SpawnNow for them", function()
			local world = newWorld()
			world.addPlayer(lobby, 12)
			local result = command("respawn").Run(fakeCtx(world, admin), { playerTarget(lobby) })
			t.expect(result.Ok).toBe(true)
			t.expect(result.Text).toContain("lobby")
			t.expect(#world.calls("Deploy")).toBe(1)
			t.expect(world.calls("Deploy")[1][1]).toBe(lobby)
			t.expect(#world.calls("SpawnNow")).toBe(0)
		end)

		t.it("reports a refused deploy, still without SpawnNow", function()
			local world = newWorld()
			world.addPlayer(lobby, 12)
			world.DeployResult = { false, "RoundOver" }
			local result = command("respawn").Run(fakeCtx(world, admin), { playerTarget(lobby) })
			t.expect(result.Ok).toBe(false)
			t.expect(result.Text).toContain("round is over")
			t.expect(#world.calls("SpawnNow")).toBe(0)
		end)

		t.it("refuses with one line per target when nobody could be respawned", function()
			local world = newWorld()
			local other = fakePlayer("Other", 103, false)
			world.addPlayer(lobby, 12)
			world.addPlayer(other, 13)
			world.DeployResult = { false, "NoTeam" }
			local result = command("respawn").Run(fakeCtx(world, admin), { playerTarget(lobby), playerTarget(other) })
			t.expect(result.Ok).toBe(false)
			t.expect(#result.Lines).toBe(2)
			t.expect(result.Lines[2]).toContain("no team has room")
			t.expect(#world.calls("SpawnNow")).toBe(0)
		end)

		t.it("mixes both and lists what could not be done", function()
			local world = newWorld()
			world.addPlayer(admin, 10)
			world.addPlayer(lobby, 12)
			world.DeployResult = { false, "Loading" }
			local result = command("respawn").Run(fakeCtx(world, admin), { playerTarget(admin), playerTarget(lobby) })
			t.expect(result.Ok).toBe(true)
			t.expect(result.Text).toContain("you")
			t.expect(#result.Lines).toBe(1)
			t.expect(world.calls("SpawnNow")).toEqual({ { 10, n = 1 } })
		end)
	end)

	t.describe("god", function()
		t.it("toggles Invulnerable forever and says forced splats still happen", function()
			local world = newWorld()
			world.addPlayer(alice, 11)
			local god = command("god")
			local on = god.Run(fakeCtx(world, admin), { playerTarget(alice) })
			t.expect(on.Ok).toBe(true)
			t.expect(on.Text).toContain("sea")
			t.expect(on.Text).toContain("kill volumes")
			t.expect(world.calls("AddModifier")[1]).toEqual({ 11, INVULNERABLE, math.huge, n = 3 })
			local off = god.Run(fakeCtx(world, admin), { playerTarget(alice) })
			t.expect(off.Ok).toBe(true)
			t.expect(off.Text).toContain("mode off")
			t.expect(world.calls("RemoveModifier")[1]).toEqual({ 11, INVULNERABLE, n = 2 })
			t.expect(world.Combatants[11].Modifiers[INVULNERABLE]).toBeNil()
		end)

		t.it("puts it back after a death and respawn, but not once it is off", function()
			local world = newWorld()
			world.addPlayer(alice, 11)
			local god = command("god")
			god.Run(fakeCtx(world, admin), { playerTarget(alice) })
			world.die(11)
			t.expect(world.Combatants[11].Modifiers[INVULNERABLE]).toBeNil() -- not re-added while splatted
			world.respawn(11)
			t.expect(world.Combatants[11].Modifiers[INVULNERABLE]).toBe(math.huge)
			god.Run(fakeCtx(world, admin), { playerTarget(alice) })
			world.respawn(11)
			t.expect(world.Combatants[11].Modifiers[INVULNERABLE]).toBeNil()
		end)

		t.it("puts it back when something else removes it while alive (a Super Jump cut short)", function()
			local world = newWorld()
			world.addPlayer(alice, 11)
			command("god").Run(fakeCtx(world, admin), { playerTarget(alice) })
			world.Services.CharacterService:RemoveModifier(11, INVULNERABLE)
			t.expect(world.Combatants[11].Modifiers[INVULNERABLE]).toBe(math.huge)
		end)

		t.it("forgets a combatant that leaves", function()
			local world = newWorld()
			world.addPlayer(alice, 11)
			local god = command("god")
			god.Run(fakeCtx(world, admin), { playerTarget(alice) })
			world.Services.CharacterService.CombatantRemoving:Fire(world.Combatants[11])
			world.respawn(11)
			t.expect(world.Combatants[11].Modifiers[INVULNERABLE]).toBeNil()
			-- forgotten: the next god turns it on again instead of off
			local again = god.Run(fakeCtx(world, admin), { playerTarget(alice) })
			t.expect(again.Text).toContain("mode on")
			t.expect(world.Combatants[11].Modifiers[INVULNERABLE]).toBe(math.huge)
		end)

		t.it("turns it on for everyone unless all of them already have it", function()
			local world = newWorld()
			world.addPlayer(admin, 10)
			world.addPlayer(alice, 11)
			local god = command("god")
			god.Run(fakeCtx(world, admin), { playerTarget(alice) })
			local mixed = god.Run(fakeCtx(world, admin), { playerTarget(admin), playerTarget(alice) })
			t.expect(mixed.Text).toContain("mode on")
			t.expect(world.Combatants[10].Modifiers[INVULNERABLE]).toBe(math.huge)
			t.expect(world.Combatants[11].Modifiers[INVULNERABLE]).toBe(math.huge)
		end)

		t.it("keeps separate state per service set (a spec's fakes never reach the live services)", function()
			local first = newWorld()
			first.addPlayer(alice, 11)
			local second = newWorld()
			second.addPlayer(alice, 11)
			local god = command("god")
			god.Run(fakeCtx(first, admin), { playerTarget(alice) })
			local other = god.Run(fakeCtx(second, admin), { playerTarget(alice) })
			t.expect(other.Text).toContain("mode on")
		end)
	end)

	t.describe("refill", function()
		t.it("fills the ink tank and every magazine", function()
			local world = newWorld()
			world.addPlayer(alice, 11)
			local result = command("refill").Run(fakeCtx(world, admin), { playerTarget(alice) })
			t.expect(result.Ok).toBe(true)
			t.expect(world.calls("AddInk")).toEqual({ { 11, PlayerConfig.Ink.Max, n = 2 } })
			t.expect(world.calls("RefillAmmo")).toEqual({ { 11, n = 1 } })
		end)

		t.it("skips splatted targets", function()
			local world = newWorld()
			world.addPlayer(alice, 11, false)
			local result = command("refill").Run(fakeCtx(world, admin), { playerTarget(alice) })
			t.expect(result.Ok).toBe(false)
			t.expect(#world.Calls).toBe(0)
		end)
	end)

	t.describe("charge", function()
		t.it("gives a full gauge with the lock lifted: a full, usable special", function()
			local world = newWorld()
			world.addPlayer(alice, 11)
			local result = command("charge").Run(fakeCtx(world, admin), { playerTarget(alice) })
			t.expect(result.Ok).toBe(true)
			t.expect(world.calls("SetCharge")).toEqual({ { 11, 1, n = 2 } })
			t.expect(world.calls("ClearLock")).toEqual({ { 11, n = 1 } })
			t.expect(world.Services.SpecialService:IsReady(11)).toBe(true)
			t.expect(world.Services.SpecialService:GetLockedUntil(11)).toBeNil()
		end)
	end)

	t.describe("weapon", function()
		t.it("refuses a weapon that can't be equipped, before touching anyone", function()
			local world = newWorld()
			world.addPlayer(alice, 11)
			local result = command("weapon").Run(fakeCtx(world, admin), { playerTarget(alice) }, "InkMystery")
			t.expect(result.Ok).toBe(false)
			t.expect(#world.calls("Equip")).toBe(0)
		end)

		t.it("equips the weapon with an empty sub and special until the next spawn", function()
			local world = newWorld()
			world.addPlayer(alice, 11)
			local result = command("weapon").Run(fakeCtx(world, admin), { playerTarget(alice) }, "InkSniper")
			t.expect(result.Ok).toBe(true)
			t.expect(result.Text).toContain("next spawn")
			local equip = world.calls("Equip")
			t.expect(#equip).toBe(1)
			t.expect(equip[1][1]).toBe(11)
			t.expect(equip[1][2]).toEqual({ WeaponId = "InkSniper", SubWeaponId = "", SpecialId = "" })
		end)

		t.it("skips a lobby player (the deploy would bring their loadout back)", function()
			local world = newWorld()
			world.addPlayer(lobby, 12)
			local result = command("weapon").Run(fakeCtx(world, admin), { playerTarget(lobby) }, "InkSniper")
			t.expect(result.Ok).toBe(false)
			t.expect(#world.calls("Equip")).toBe(0)
		end)
	end)

	t.describe("team", function()
		t.it("refuses in free-for-all with a clear message", function()
			local world = newWorld()
			world.addPlayer(alice, 11)
			world.TeamType = "FreeForAll"
			world.TeamCount = 0
			local result = command("team").Run(fakeCtx(world, admin), { playerTarget(alice) }, 2)
			t.expect(result.Ok).toBe(false)
			t.expect(result.Text).toContain("free-for-all")
			t.expect(#world.Calls).toBe(0)
		end)

		t.it("moves a deployed player and respawns them; a lobby player is left alone", function()
			local world = newWorld()
			world.addPlayer(alice, 11, true, 1)
			world.addPlayer(lobby, 12, true, 1)
			local result = command("team").Run(fakeCtx(world, admin), { playerTarget(alice), playerTarget(lobby) }, 2)
			t.expect(result.Ok).toBe(true)
			t.expect(result.Text).toContain("Blueberry")
			t.expect(world.calls("SetTeam")).toEqual({ { 11, 2, n = 2 } })
			t.expect(world.calls("SpawnNow")).toEqual({ { 11, n = 1 } })
			t.expect(world.methods()).toEqual({ "SetTeam", "SpawnNow" })
			t.expect(#result.Lines).toBe(1)
		end)

		t.it("refuses team 0, a team past the count and a team they're already on", function()
			local world = newWorld()
			world.addPlayer(alice, 11, true, 2)
			local team = command("team")
			t.expect(team.Run(fakeCtx(world, admin), { playerTarget(alice) }, 0).Ok).toBe(false)
			t.expect(team.Run(fakeCtx(world, admin), { playerTarget(alice) }, 3).Ok).toBe(false)
			local already = team.Run(fakeCtx(world, admin), { playerTarget(alice) }, 2)
			t.expect(already.Ok).toBe(false)
			t.expect(already.Text).toContain("already")
			t.expect(#world.Calls).toBe(0)
		end)
	end)
end
