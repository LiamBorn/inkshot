--!strict
--[[
	Admin/PowerCommands (commands helper, admin dashboard 2026-10-14; reference/admin_dashboard/build/CONTRACT.md §5,
	PLAN §5.2): the admin power and match-tool commands, new (infink, explosive, oneshot, bigink, infspecial,
	fastrespawn, autoaim, speed, jump, firerate, unweapon, spectate, pausetimer, freezebots, rotation, fillink,
	shutdown) and changed (god, fly, weapon). Run against a fake ctx whose Services only record what they were asked,
	then the typed (wire) forms through an isolated AdminService runtime, including the old forms of god / fly / weapon.
	The session store is the real AdminService.Powers module, used with fake players (UserIds 9000000000xx, beyond
	real accounts) and fake bot ids (9900xx); every test forgets them. Nothing real is equipped, paused, frozen,
	painted or kicked. Edit mode, pure (Powers.Changed is deferred: the one test that counts events waits a frame).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local AdminFolder = ServerScriptService.Server.Services.AdminService
local Commands = AdminFolder.Commands
local Powers = require(AdminFolder.Powers) :: any
local PowerEffects = require(AdminFolder.PowerEffects) :: any -- (review fix 2026-10-14) one-life lobby weapons
local AdminService = require(AdminFolder) :: any

local ADMIN_ID = 900000000001
local ALICE_ID = 900000000002
local LOBBY_ID = 900000000003
local BOT_ID = 990021
local GONE_BOT_ID = 990099
local QUIET = { Info = function(...: any) end }

local FLAGS = {
	{ Name = "infink", Power = "InfInk", Label = "Infinite Ink", Bots = true },
	{ Name = "explosive", Power = "Explosive", Label = "Explosives", Bots = true },
	{ Name = "oneshot", Power = "OneShot", Label = "One-Shot Splats", Bots = true },
	{ Name = "bigink", Power = "BigInk", Label = "Big Ink", Bots = true },
	{ Name = "infspecial", Power = "InfSpecial", Label = "Infinite Special", Bots = true },
	{ Name = "fastrespawn", Power = "FastRespawn", Label = "Instant Respawn", Bots = true },
	{ Name = "autoaim", Power = "AutoAim", Label = "Auto Aim", Bots = false },
	{ Name = "god", Power = "God", Label = "God mode", Bots = true },
}
local SCALES = {
	{ Name = "speed", Power = "Speed", Label = "Speed", Min = 0.5, Max = 3 },
	{ Name = "jump", Power = "Jump", Label = "Super Jump", Min = 1, Max = 4 },
	{ Name = "firerate", Power = "FireRate", Label = "Rapid Fire", Min = 1, Max = 3 },
}

local function command(name: string): any
	local module = Commands:FindFirstChild(name)
	assert(module ~= nil and module:IsA("ModuleScript"), "AdminService.Commands." .. name .. " is missing")
	return (require :: any)(module)
end

local function sharedModule(name: string): any
	local folder = ReplicatedStorage.Shared:FindFirstChild("Admin")
	local module = if folder then folder:FindFirstChild(name) else nil
	return if module ~= nil then (require :: any)(module) else nil
end

-- A fake player (a plain table, as Powers, the ArgTypes and the commands read it).
local function fakePlayer(name: string, userId: number, deployed: boolean, combatantId: number?): any
	local attributes: { [string]: any } = { Deployed = deployed, CombatantId = combatantId }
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
	The fake world: the three players (admin and Alice deployed with combatants 11 / 12, Lobby in the lobby), one bot,
	every service call in order, and switches for the match helper's APIs (Has* = false: the API is missing).
]]
local function newWorld(): any
	local world: any = {
		Calls = {},
		Admin = fakePlayer("Admin", ADMIN_ID, true, 11),
		Alice = fakePlayer("Alice", ALICE_ID, true, 12),
		Lobby = fakePlayer("Lobby", LOBBY_ID, false, nil),
		ByUserId = { [ADMIN_ID] = 11, [ALICE_ID] = 12 },
		Combatants = { [11] = { Alive = true }, [12] = { Alive = true }, [BOT_ID] = { Alive = true } },
		Flying = {},
		Implemented = { InkAK = true, InkSniper = true },
		Slots = {},
		SpawnLoadout = { Index = 1, Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade" },
		HasClock = true,
		ClockPaused = false,
		ClockReason = nil :: string?,
		HasBots = true,
		BotsFrozen = false,
		HasRotation = true,
		RoundsEnabled = true,
		Suspended = false,
		HasFill = true,
		FillResult = 12 :: any,
		FilterOk = true,
		Scheduled = {},
		Joins = {},
		Fired = {},
		Kicked = {},
	}
	local function record(method: string, ...: any)
		table.insert(world.Calls, { Method = method, Args = table.pack(...) })
	end
	function world.calls(method: string): { any }
		local out = {}
		for _, call in world.Calls do
			if call.Method == method then
				table.insert(out, call.Args)
			end
		end
		return out
	end

	local services: any = {}
	services.CharacterService = {
		GetCombatantByPlayer = function(_self: any, player: any): any
			local id = world.ByUserId[player.UserId]
			return if id ~= nil then { Id = id, Player = player } else nil
		end,
		GetCombatant = function(_self: any, id: number): any
			return if world.Combatants[id] ~= nil then { Id = id } else nil
		end,
	}
	services.DamageService = {
		IsAlive = function(_self: any, id: number): boolean
			local combatant = world.Combatants[id]
			return combatant ~= nil and combatant.Alive
		end,
	}
	services.WeaponService = {
		IsImplemented = function(_self: any, weaponId: string): boolean
			return world.Implemented[weaponId] == true
		end,
		Equip = function(_self: any, id: number, loadout: any): boolean
			record("Equip", id, loadout)
			world.Slots[id] = { Primary = loadout.WeaponId }
			return true
		end,
		GetLoadout = function(_self: any, id: number): any
			local slots = world.Slots[id]
			return if slots ~= nil then { WeaponId = slots.Primary } else nil
		end,
		GetSlots = function(_self: any, id: number): any
			return world.Slots[id]
		end,
		EquipSlots = function(_self: any, id: number, slots: any): boolean
			record("EquipSlots", id, slots)
			world.Slots[id] = { Primary = slots.Primary, Secondary = slots.Secondary, Utility = slots.Utility }
			return true
		end,
	}
	services.InventoryService = {
		GetLoadout = function(_self: any, _player: any): any
			return world.SpawnLoadout
		end,
		GetSpawnLoadout = function(_self: any, player: any): any
			record("GetSpawnLoadout", player)
			return world.SpawnLoadout
		end,
	}
	services.ModeService = {
		Get = function(_self: any, _modeId: string): any
			return { WeaponRules = { Mode = "Loadout" } }
		end,
	}
	services.MatchService = setmetatable({}, {
		__index = function(_, key: string): any
			if not world.HasClock then
				return nil
			end
			if key == "IsClockPaused" then
				return function(): boolean
					return world.ClockPaused
				end
			elseif key == "PauseClock" or key == "ResumeClock" then
				return function(): (boolean, string?)
					record(key)
					if world.ClockReason ~= nil then
						return false, world.ClockReason
					end
					world.ClockPaused = key == "PauseClock"
					return true, nil
				end
			end
			return nil
		end,
	})
	services.BotService = setmetatable({}, {
		__index = function(_, key: string): any
			if not world.HasBots then
				return nil
			end
			if key == "IsFrozen" then
				return function(): boolean
					return world.BotsFrozen
				end
			elseif key == "SetFrozen" then
				return function(_self: any, on: boolean)
					record("SetFrozen", on)
					world.BotsFrozen = on
				end
			end
			return nil
		end,
	})
	services.RotationService = setmetatable({}, {
		__index = function(_, key: string): any
			if key == "SetEnabled" then
				return function()
					record("SetEnabled") -- must never be called: it aborts the running round
				end
			end
			if not world.HasRotation then
				return nil
			end
			if key == "AreRoundsEnabled" then
				return function(): boolean
					return world.RoundsEnabled
				end
			elseif key == "SetRoundsEnabled" then
				return function(_self: any, on: boolean): boolean
					record("SetRoundsEnabled", on)
					world.RoundsEnabled = on
					return true
				end
			elseif key == "IsSuspendedForTests" then
				return function(): boolean
					return world.Suspended
				end
			end
			return nil
		end,
	})
	services.TurfGridService = setmetatable({}, {
		__index = function(_, key: string): any
			if key == "FillOwners" and world.HasFill then
				return function(_self: any, teamId: number): any
					record("FillOwners", teamId)
					return world.FillResult
				end
			end
			return nil
		end,
	})
	services.ShutdownClock = {
		Delay = function(seconds: number, fn: () -> ())
			table.insert(world.Scheduled, { Seconds = seconds, Fn = fn })
		end,
		OnJoin = function(fn: any)
			table.insert(world.Joins, fn)
		end,
		Players = function(): { any }
			return {} -- never the real players (Team Create lists collaborators in Edit mode)
		end,
	}
	world.Services = setmetatable(services, {
		__index = function(_, name: any): any
			error("the command asked for a service the spec did not fake: " .. tostring(name), 2)
		end,
	})

	world.Actions = {
		CombatantOf = function(value: any): number?
			if type(value) == "table" and value.Kind == "Bot" then
				return if world.Combatants[value.CombatantId] ~= nil then value.CombatantId else nil
			end
			local player = if type(value) == "table" and value.Kind == "Player" then value.Player else value
			return world.ByUserId[player.UserId]
		end,
		IsFlying = function(value: any): boolean
			return world.Flying[world.Actions.CombatantOf(value) or 0] == true
		end,
		SetFly = function(value: any, on: boolean): (boolean, string?)
			local id = world.Actions.CombatantOf(value)
			record("SetFly", id, on)
			if id ~= nil then
				world.Flying[id] = on or nil
			end
			return true, nil
		end,
	}

	world.Effects = {
		FilterBroadcast = function(text: string, _fromUserId: number): (boolean, string)
			record("FilterBroadcast", text)
			if not world.FilterOk then
				return false, "Couldn't filter the text"
			end
			return true, text
		end,
		FireAll = function(payload: any)
			table.insert(world.Fired, payload)
		end,
		Kick = function(player: any, message: string)
			table.insert(world.Kicked, { Player = player, Message = message })
		end,
	}
	world.Teams = { { Id = 1, Name = "Tangerine" }, { Id = 2, Name = "Blueberry" } }
	return world
end

local function format(fmt: string, ...: any): string
	if select("#", ...) == 0 then
		return fmt
	end
	return string.format(fmt, ...)
end

-- The fake ctx (CONTRACT §4.5) over the fake world.
local function fakeCtx(world: any, caller: any?, options: { [string]: any }?): any
	local who = caller or world.Admin
	local ctx: any = {
		Caller = who,
		IsStudio = if options and options.Studio ~= nil then options.Studio else false,
		DryRun = if options and options.DryRun ~= nil then options.DryRun else false,
		Services = world.Services,
		Actions = world.Actions,
		Effects = world.Effects,
		Env = { Players = { world.Admin, world.Alice, world.Lobby }, Teams = world.Teams },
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
			table.insert(names, if target.Kind == "Player" and target.Player == who then "you" else target.Name)
		end
		return table.concat(names, ", ")
	end
	function ctx.CombatantOf(target: any): number?
		return world.Actions.CombatantOf(target)
	end
	function ctx.Log() end
	return ctx
end

-- Forget every fake the world wrote into the session store.
local function forget(world: any?)
	if world ~= nil then
		Powers.ForgetPlayer(world.Admin)
		Powers.ForgetPlayer(world.Alice)
		Powers.ForgetPlayer(world.Lobby)
		-- (review fix 2026-10-14) one-life lobby weapons
		PowerEffects.clearOneLife(world.Admin)
		PowerEffects.clearOneLife(world.Alice)
		PowerEffects.clearOneLife(world.Lobby)
	end
	Powers.ForgetCombatant(BOT_ID)
	Powers.ForgetCombatant(GONE_BOT_ID)
end

return function(t: TestKit.Context)
	local current: any = nil
	local function world(): any
		current = newWorld()
		return current
	end
	local function cleanup()
		forget(current)
		current = nil
	end

	t.describe("definitions", function()
		t.it("give every flag power [players = me] [state = on | off | toggle], bots only where planned", function()
			for _, flag in FLAGS do
				local def = command(flag.Name)
				t.expect(def.Name).toBe(flag.Name)
				local players, state = def.Args[1], def.Args[2]
				t.expect(players.Type).toBe("Players")
				t.expect(players.Optional).toBe(true)
				t.expect(players.Default).toBe("me")
				t.expect(players.Needs).toBeNil() -- a lobby player gets it at the deploy
				t.expect(players.Options ~= nil and players.Options.Bots == true).toBe(flag.Bots)
				t.expect(state.Type).toBe("Choice")
				t.expect(state.Default).toBe("toggle")
				t.expect(state.Options.Choices).toEqual({ "on", "off", "toggle" })
				t.expect(#def.Args).toBe(2)
			end
		end)

		t.it("give every scale power [players = me] [multiplier = 1] in its range, players only", function()
			for _, scale in SCALES do
				local def = command(scale.Name)
				t.expect(def.Args[1].Options).toBeNil()
				local multiplier = def.Args[2]
				t.expect(multiplier.Type).toBe("Number")
				t.expect(multiplier.Default).toBe(1)
				t.expect(multiplier.Options.Min).toBe(scale.Min)
				t.expect(multiplier.Options.Max).toBe(scale.Max)
			end
		end)

		t.it("give fly / weapon / unweapon / spectate / the match tools / shutdown the planned prompts", function()
			local fly = command("fly")
			t.expect(fly.Args[2].Name).toBe("state")
			t.expect(fly.Args[2].Default).toBe("toggle")
			local weapon = command("weapon")
			t.expect(weapon.Args[1].Options.Bots).toBe(true)
			t.expect(weapon.Args[2].Type).toBe("Weapon")
			t.expect(weapon.Args[3].Name).toBe("until")
			t.expect(weapon.Args[3].Default).toBe("spawn")
			t.expect(weapon.Args[3].Options.Choices).toEqual({ "spawn", "changed" })
			t.expect(command("unweapon").Args[1].Default).toBe("me")
			local spectate = command("spectate")
			t.expect(spectate.Args[1].Type).toBe("Player")
			t.expect(spectate.Args[1].Optional).toBe(true)
			t.expect(spectate.Args[1].Default).toBeNil()
			t.expect(spectate.Args[1].Needs).toBe("Body")
			for _, name in { "pausetimer", "freezebots", "rotation" } do
				local def = command(name)
				t.expect(def.Group).toBe("Match")
				t.expect(#def.Args).toBe(1)
				t.expect(def.Args[1].Options.Choices).toEqual({ "on", "off", "toggle" })
			end
			t.expect(command("fillink").Args[1].Type).toBe("Team")
			local shutdown = command("shutdown")
			t.expect(shutdown.Confirm).toBe(true)
			t.expect(shutdown.StudioDryRun).toBe(true)
			t.expect(shutdown.Group).toBe("Moderation")
			t.expect(shutdown.Args[1].Optional).toBe(true)
			t.expect(shutdown.Args[1].Options.Span).toBe(true)
		end)
	end)

	t.describe("flag powers", function()
		t.afterEach(cleanup)

		t.it("switch on, off and toggle, with the Player attribute", function()
			local w = world()
			local infink = command("infink")
			local on = infink.Run(fakeCtx(w), { playerTarget(w.Alice) }, "on")
			t.expect(on).toEqual({ Ok = true, Text = "Infinite Ink on: Alice" })
			t.expect(w.Alice:GetAttribute("AdminInfInk")).toBe(true)
			t.expect(Powers.ForPlayer(w.Alice).InfInk).toBe(true)
			t.expect(infink.Run(fakeCtx(w), { playerTarget(w.Alice) }, "on").Text).toBe("Infinite Ink on: Alice")
			local toggled = infink.Run(fakeCtx(w), { playerTarget(w.Alice) }, "toggle")
			t.expect(toggled.Text).toBe("Infinite Ink off: Alice")
			t.expect(w.Alice:GetAttribute("AdminInfInk")).toBeNil()
			t.expect(infink.Run(fakeCtx(w), { playerTarget(w.Alice) }, nil).Text).toBe("Infinite Ink on: Alice")
			t.expect(infink.Run(fakeCtx(w), { playerTarget(w.Alice) }, "off").Text).toBe("Infinite Ink off: Alice")
			t.expect(Powers.ForPlayer(w.Alice).InfInk).toBeNil()
		end)

		t.it("toggle turns everyone on unless all of them already have it", function()
			local w = world()
			local oneshot = command("oneshot")
			oneshot.Run(fakeCtx(w), { playerTarget(w.Alice) }, "on")
			local mixed = oneshot.Run(fakeCtx(w), { playerTarget(w.Admin), playerTarget(w.Alice) }, "toggle")
			t.expect(mixed.Text).toBe("One-Shot Splats on: you, Alice")
			t.expect(w.Admin:GetAttribute("AdminOneShot")).toBe(true)
			local off = oneshot.Run(fakeCtx(w), { playerTarget(w.Admin), playerTarget(w.Alice) }, "toggle")
			t.expect(off.Text).toBe("One-Shot Splats off: you, Alice")
			t.expect(w.Alice:GetAttribute("AdminOneShot")).toBeNil()
		end)

		t.it("each one writes its own attribute (Admin .. power)", function()
			local w = world()
			for _, flag in FLAGS do
				local def = command(flag.Name)
				t.expect(def.Run(fakeCtx(w), { playerTarget(w.Admin) }, "on").Ok).toBe(true)
				t.expect(w.Admin:GetAttribute("Admin" .. flag.Power)).toBe(true)
				def.Run(fakeCtx(w), { playerTarget(w.Admin) }, "off")
				t.expect(w.Admin:GetAttribute("Admin" .. flag.Power)).toBeNil()
			end
		end)

		t.it("arm a lobby target: set now, with ' · starts when you deploy'", function()
			local w = world()
			local mine = command("bigink").Run(fakeCtx(w, w.Lobby), { playerTarget(w.Lobby) }, "on")
			t.expect(mine.Text).toBe("Big Ink on: you · starts when you deploy")
			t.expect(w.Lobby:GetAttribute("AdminBigInk")).toBe(true)
			local theirs = command("infspecial").Run(fakeCtx(w), { playerTarget(w.Lobby) }, "on")
			t.expect(theirs.Text).toBe("Infinite Special on: Lobby · starts when they deploy")
			local some = command("explosive").Run(fakeCtx(w), { playerTarget(w.Admin), playerTarget(w.Lobby) }, "on")
			t.expect(some.Text).toBe("Explosives on: you, Lobby · starts at deploy for Lobby")
			local off = command("bigink").Run(fakeCtx(w, w.Lobby), { playerTarget(w.Lobby) }, "off")
			t.expect(off.Text).toBe("Big Ink off: you") -- nothing to wait for
		end)

		t.it("put the server-side ones on a bot's combatant", function()
			local w = world()
			local result = command("infink").Run(fakeCtx(w), { botTarget(BOT_ID, "Bot21") }, "on")
			t.expect(result.Text).toBe("Infinite Ink on: Bot21")
			t.expect(Powers.Get(BOT_ID, "InfInk")).toBe(true)
			t.expect(Powers.Has(BOT_ID, "InfInk")).toBe(true)
			command("infink").Run(fakeCtx(w), { botTarget(BOT_ID, "Bot21") }, "toggle")
			t.expect(Powers.Has(BOT_ID, "InfInk")).toBe(false)
			command("god").Run(fakeCtx(w), { botTarget(BOT_ID, "Bot21") }, "on")
			t.expect(Powers.Has(BOT_ID, "God")).toBe(true)
		end)

		t.it("refuse a bot for the client-side ones, and skip one that left the round", function()
			local w = world()
			local autoaim = command("autoaim")
			local refused = autoaim.Run(fakeCtx(w), { botTarget(BOT_ID, "Bot21") }, "on")
			t.expect(refused).toEqual({ Ok = false, Text = "Bots can't use Auto Aim" })
			t.expect(Powers.Has(BOT_ID, "AutoAim")).toBe(false)
			local mixed = autoaim.Run(fakeCtx(w), { playerTarget(w.Admin), botTarget(BOT_ID, "Bot21") }, "on")
			t.expect(mixed.Text).toBe("Auto Aim on: you (1 skipped: Bots can't use Auto Aim)")
			t.expect(w.Admin:GetAttribute("AdminAutoAim")).toBe(true)
			local gone = command("infink").Run(fakeCtx(w), { botTarget(GONE_BOT_ID, "Bot99") }, "on")
			t.expect(gone).toEqual({ Ok = false, Text = "Bot99 left the round" })
		end)

		t.it("never write a target that already has the wanted state (no Changed event)", function()
			local w = world()
			local events = 0
			local connection = Powers.Changed:Connect(function(player: any)
				if type(player) == "table" and player.UserId == ALICE_ID then
					events += 1
				end
			end)
			local fastrespawn = command("fastrespawn")
			fastrespawn.Run(fakeCtx(w), { playerTarget(w.Alice) }, "on")
			fastrespawn.Run(fakeCtx(w), { playerTarget(w.Alice) }, "on")
			fastrespawn.Run(fakeCtx(w), { playerTarget(w.Admin), playerTarget(w.Alice) }, "on")
			task.wait() -- Powers.Changed is a deferred BindableEvent
			connection:Disconnect()
			t.expect(events).toBe(1)
		end)
	end)

	t.describe("scale powers", function()
		t.afterEach(cleanup)

		t.it("set the multiplier and the attribute; 1 clears it", function()
			local w = world()
			local speed = command("speed")
			t.expect(speed.Run(fakeCtx(w), { playerTarget(w.Admin) }, 2).Text).toBe("Speed 2.00x: you")
			t.expect(w.Admin:GetAttribute("AdminSpeed")).toBe(2)
			t.expect(Powers.Scale(nil, "Speed")).toBe(1)
			t.expect(Powers.ForPlayer(w.Admin).Speed).toBe(2)
			t.expect(speed.Run(fakeCtx(w), { playerTarget(w.Admin) }, 1).Text).toBe("Speed 1.00x: you")
			t.expect(w.Admin:GetAttribute("AdminSpeed")).toBeNil()
			t.expect(command("jump").Run(fakeCtx(w), { playerTarget(w.Admin) }, 3).Text).toBe("Super Jump 3.00x: you")
			t.expect(w.Admin:GetAttribute("AdminJump")).toBe(3)
			t.expect(command("firerate").Run(fakeCtx(w), { playerTarget(w.Admin) }, 1.5).Text).toBe("Rapid Fire 1.50x: you")
			t.expect(w.Admin:GetAttribute("AdminFireRate")).toBe(1.5)
			t.expect(command("firerate").Run(fakeCtx(w), { playerTarget(w.Admin) }, nil).Text).toBe("Rapid Fire 1.00x: you")
			t.expect(w.Admin:GetAttribute("AdminFireRate")).toBeNil()
		end)

		t.it("arm a lobby target and refuse bots", function()
			local w = world()
			local armed = command("speed").Run(fakeCtx(w, w.Lobby), { playerTarget(w.Lobby) }, 2.5)
			t.expect(armed.Text).toBe("Speed 2.50x: you · starts when you deploy")
			t.expect(w.Lobby:GetAttribute("AdminSpeed")).toBe(2.5)
			local bot = command("jump").Run(fakeCtx(w), { botTarget(BOT_ID, "Bot21") }, 2)
			t.expect(bot).toEqual({ Ok = false, Text = "Bots can't use Super Jump" })
		end)
	end)

	t.describe("god", function()
		t.afterEach(cleanup)

		t.it("sets the God power (attribute AdminGod) and touches no service itself", function()
			local w = world()
			local god = command("god")
			local on = god.Run(fakeCtx(w), { playerTarget(w.Alice) }, "on")
			t.expect(on.Text).toBe("God mode on for Alice (the sea and kill volumes still splat)")
			t.expect(w.Alice:GetAttribute("AdminGod")).toBe(true)
			local off = god.Run(fakeCtx(w), { playerTarget(w.Alice) }, "off")
			t.expect(off.Text).toBe("God mode off for Alice")
			t.expect(w.Alice:GetAttribute("AdminGod")).toBeNil()
			t.expect(#w.Calls).toBe(0)
		end)

		t.it("arms a lobby player instead of refusing (before 2026-10-14: 'No character yet')", function()
			local w = world()
			local result = command("god").Run(fakeCtx(w, w.Lobby), { playerTarget(w.Lobby) }, nil)
			t.expect(result.Ok).toBe(true)
			t.expect(result.Text).toContain("· starts when you deploy")
			t.expect(w.Lobby:GetAttribute("AdminGod")).toBe(true)
		end)
	end)

	t.describe("fly", function()
		t.afterEach(cleanup)

		t.it("on / off set everyone listed; toggle (the default) is the old switch", function()
			local w = world()
			local fly = command("fly")
			w.Flying[11] = true
			local on = fly.Run(fakeCtx(w), { playerTarget(w.Admin) }, "on")
			t.expect(on.Ok).toBe(true)
			t.expect(on.Text).toContain("Flying")
			t.expect(w.calls("SetFly")[1]).toEqual({ 11, true, n = 2 })
			local off = fly.Run(fakeCtx(w), { playerTarget(w.Admin), playerTarget(w.Alice) }, "off")
			t.expect(off.Text).toContain("Landed")
			t.expect(w.Flying[11]).toBeNil()
			local toggled = fly.Run(fakeCtx(w), { playerTarget(w.Admin) }, nil)
			t.expect(toggled.Text).toContain("Flying")
			t.expect(w.Flying[11]).toBe(true)
		end)
	end)

	t.describe("weapon", function()
		t.afterEach(cleanup)

		t.it("until spawn (the default, the old behaviour): equips now and sets no power", function()
			local w = world()
			local result = command("weapon").Run(fakeCtx(w), { playerTarget(w.Alice) }, "InkSniper", nil)
			t.expect(result.Ok).toBe(true)
			t.expect(result.Text).toContain("Gave Alice the ")
			t.expect(result.Text).toContain(" until their next spawn")
			t.expect(w.calls("Equip")[1][2]).toEqual({ WeaponId = "InkSniper", SubWeaponId = "", SpecialId = "" })
			t.expect(w.Alice:GetAttribute("AdminWeapon")).toBeNil()
		end)

		t.it("until changed: equips now and keeps the Weapon power (attribute AdminWeapon)", function()
			local w = world()
			local result = command("weapon").Run(fakeCtx(w), { playerTarget(w.Alice) }, "InkSniper", "changed")
			t.expect(result.Ok).toBe(true)
			t.expect(result.Text).toContain("until changed")
			t.expect(#w.calls("Equip")).toBe(1)
			t.expect(w.Alice:GetAttribute("AdminWeapon")).toBe("InkSniper")
			t.expect(Powers.ForPlayer(w.Alice).Weapon).toBe("InkSniper")
		end)

		-- (review fix 2026-10-14, FINDINGS #4) "spawn" arms a lobby target for one life; only "changed" keeps it
		t.it("a lobby target is armed for the deploy: one life with 'spawn', until changed with 'changed' (no equip now)", function()
			local w = world()
			local result = command("weapon").Run(fakeCtx(w, w.Lobby), { playerTarget(w.Lobby) }, "InkAK", "spawn")
			t.expect(result.Ok).toBe(true)
			t.expect(result.Text).toContain("for one life · starts when you deploy")
			t.expect(#w.calls("Equip")).toBe(0)
			t.expect(w.Lobby:GetAttribute("AdminWeapon")).toBe("InkAK")
			t.expect(PowerEffects.oneLifeOf(w.Lobby)).toBe("InkAK")
			local kept = command("weapon").Run(fakeCtx(w, w.Lobby), { playerTarget(w.Lobby) }, "InkSniper", "changed")
			t.expect(kept.Text).toContain("until changed · starts when you deploy")
			t.expect(PowerEffects.oneLifeOf(w.Lobby)).toBeNil()
			t.expect(w.Lobby:GetAttribute("AdminWeapon")).toBe("InkSniper")
		end)

		-- (review fix 2026-10-14, FINDINGS #11)
		t.it("'spawn' on a player holding a 'changed' gun ends that power; 'changed' writes the power after the equip", function()
			local w = world()
			command("weapon").Run(fakeCtx(w), { playerTarget(w.Alice) }, "InkSniper", "changed")
			t.expect(Powers.ForPlayer(w.Alice).Weapon).toBe("InkSniper")
			local result = command("weapon").Run(fakeCtx(w), { playerTarget(w.Alice) }, "InkAK", "spawn")
			t.expect(result.Text).toContain("until their next spawn")
			t.expect(Powers.ForPlayer(w.Alice).Weapon).toBeNil()
			t.expect(w.Alice:GetAttribute("AdminWeapon")).toBeNil()
			t.expect(#w.calls("Equip")).toBe(2)
		end)

		t.it("a bot gets it until its next spawn only, and the answer says so", function()
			local w = world()
			local result = command("weapon").Run(fakeCtx(w), { botTarget(BOT_ID, "Bot21") }, "InkSniper", "changed")
			t.expect(result.Ok).toBe(true)
			t.expect(result.Text).toContain("until their next spawn")
			t.expect(result.Lines).toEqual({ "Bot21 is a bot: until its next spawn" })
			t.expect(w.calls("Equip")[1][1]).toBe(BOT_ID)
			t.expect(Powers.Get(BOT_ID, "Weapon")).toBeNil()
		end)

		t.it("refuses a weapon that can't be equipped before writing anything", function()
			local w = world()
			local result = command("weapon").Run(fakeCtx(w), { playerTarget(w.Lobby) }, "InkMystery", "changed")
			t.expect(result.Ok).toBe(false)
			t.expect(w.Lobby:GetAttribute("AdminWeapon")).toBeNil()
		end)
	end)

	t.describe("unweapon", function()
		t.afterEach(cleanup)

		t.it("clears the power and re-equips a living player's own loadout now", function()
			local w = world()
			command("weapon").Run(fakeCtx(w), { playerTarget(w.Alice) }, "InkSniper", "changed")
			local result = command("unweapon").Run(fakeCtx(w), { playerTarget(w.Alice) })
			t.expect(result).toEqual({ Ok = true, Text = "Back to their own loadout: Alice" })
			t.expect(w.Alice:GetAttribute("AdminWeapon")).toBeNil()
			local equip = w.calls("EquipSlots")
			t.expect(#equip).toBe(1)
			t.expect(equip[1][1]).toBe(12)
			t.expect(equip[1][2]).toBe(w.SpawnLoadout)
		end)

		t.it("does nothing to a player who already carries their loadout", function()
			local w = world()
			w.Slots[11] = { Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade" }
			local result = command("unweapon").Run(fakeCtx(w), { playerTarget(w.Admin) })
			t.expect(result.Text).toBe("Back to their own loadout: you")
			t.expect(#w.calls("EquipSlots")).toBe(0)
		end)

		t.it("clears a lobby or splatted player's power for their next spawn", function()
			local w = world()
			command("weapon").Run(fakeCtx(w), { playerTarget(w.Lobby) }, "InkSniper", "changed")
			w.Combatants[12].Alive = false
			local result = command("unweapon").Run(fakeCtx(w), { playerTarget(w.Lobby), playerTarget(w.Alice) })
			t.expect(result.Text).toBe("Admin weapon cleared: Lobby, Alice (their own loadout at the next spawn)")
			t.expect(w.Lobby:GetAttribute("AdminWeapon")).toBeNil()
			t.expect(#w.calls("EquipSlots")).toBe(0)
		end)
	end)

	t.describe("spectate", function()
		t.afterEach(cleanup)

		t.it("sets AdminSpectate on the caller to the target's UserId; no player turns it off", function()
			local w = world()
			local spectate = command("spectate")
			local on = spectate.Run(fakeCtx(w), playerTarget(w.Alice))
			t.expect(on).toEqual({ Ok = true, Text = "Spectating Alice" })
			t.expect(w.Admin:GetAttribute("AdminSpectate")).toBe(string.format("%d", ALICE_ID))
			t.expect(w.Alice:GetAttribute("AdminSpectate")).toBeNil()
			local off = spectate.Run(fakeCtx(w), nil)
			t.expect(off).toEqual({ Ok = true, Text = "Spectate off" })
			t.expect(w.Admin:GetAttribute("AdminSpectate")).toBeNil()
		end)

		t.it("works from the lobby and refuses yourself or a player with no combatant", function()
			local w = world()
			local spectate = command("spectate")
			t.expect(spectate.Run(fakeCtx(w, w.Lobby), playerTarget(w.Alice)).Ok).toBe(true)
			t.expect(w.Lobby:GetAttribute("AdminSpectate")).toBe(string.format("%d", ALICE_ID))
			t.expect(spectate.Run(fakeCtx(w), playerTarget(w.Admin))).toEqual({ Ok = false, Text = "You can't spectate yourself" })
			t.expect(spectate.Run(fakeCtx(w), playerTarget(w.Lobby))).toEqual({ Ok = false, Text = "Lobby isn't in the round" })
		end)
	end)

	t.describe("match tools", function()
		t.afterEach(cleanup)

		t.it("answer 'Not available yet' while the match helper's API is missing", function()
			local w = world()
			w.HasClock, w.HasBots, w.HasRotation, w.HasFill = false, false, false, false
			for _, case in { { "pausetimer", "on" }, { "freezebots", "on" }, { "rotation", "off" }, { "fillink", 1 } } do
				local result = command(case[1]).Run(fakeCtx(w), case[2])
				t.expect(result.Ok).toBe(false)
				t.expect(result.Text).toContain("Not available yet")
			end
			t.expect(#w.calls("SetEnabled")).toBe(0)
		end)

		t.it("pausetimer pauses, resumes, says 'already' and turns refusals into plain text", function()
			local w = world()
			local pause = command("pausetimer")
			t.expect(pause.Run(fakeCtx(w), nil).Text).toBe("Match clock paused")
			t.expect(w.ClockPaused).toBe(true)
			t.expect(pause.Run(fakeCtx(w), "on").Text).toBe("The match clock is already paused")
			t.expect(#w.calls("PauseClock")).toBe(1)
			t.expect(pause.Run(fakeCtx(w), "off").Text).toBe("Match clock running again")
			w.ClockReason = "NotLive"
			t.expect(pause.Run(fakeCtx(w), "on")).toEqual({ Ok = false, Text = "The clock only pauses while the round is being played" })
			w.ClockReason = "Overtime"
			t.expect(pause.Run(fakeCtx(w), "on").Text).toBe("Overtime can't be paused")
			w.ClockReason = "AlreadyPaused"
			t.expect(pause.Run(fakeCtx(w), "on").Ok).toBe(true)
		end)

		t.it("freezebots and rotation switch through their APIs (never RotationService:SetEnabled)", function()
			local w = world()
			t.expect(command("freezebots").Run(fakeCtx(w), "on").Text).toBe("Bots frozen")
			t.expect(w.calls("SetFrozen")[1]).toEqual({ true, n = 1 })
			t.expect(command("freezebots").Run(fakeCtx(w), nil).Text).toBe("Bots moving again")
			t.expect(command("freezebots").Run(fakeCtx(w), "off").Text).toBe("Bots are already moving")
			t.expect(command("rotation").Run(fakeCtx(w), nil).Text).toBe("Round rotation off: no new round starts after this one")
			t.expect(w.calls("SetRoundsEnabled")[1]).toEqual({ false, n = 1 })
			t.expect(command("rotation").Run(fakeCtx(w), "on").Text).toBe("Round rotation on")
			w.Suspended = true
			t.expect(command("rotation").Run(fakeCtx(w), "off").Ok).toBe(false)
			t.expect(#w.calls("SetEnabled")).toBe(0)
		end)

		t.it("fillink fills with the team's ink and refuses when nothing was filled", function()
			local w = world()
			local result = command("fillink").Run(fakeCtx(w), 2)
			t.expect(result).toEqual({ Ok = true, Text = "Filled the map with Blueberry ink (12 cells)" })
			t.expect(w.calls("FillOwners")[1]).toEqual({ 2, n = 1 })
			w.FillResult = 0
			t.expect(command("fillink").Run(fakeCtx(w), 1).Text).toBe("No cells changed: no map is running, or it is all Tangerine ink already")
			w.FillResult = false
			t.expect(command("fillink").Run(fakeCtx(w), 1).Ok).toBe(false)
		end)
	end)

	t.describe("shutdown", function()
		t.afterEach(cleanup)

		t.it("only reports in Studio (dry run)", function()
			local w = world()
			local result = command("shutdown").Run(fakeCtx(w, nil, { Studio = true, DryRun = true }), nil)
			t.expect(result.Ok).toBe(true)
			t.expect(result.Text).toContain("Studio dry run")
			t.expect(#w.Fired + #w.Scheduled + #w.Kicked).toBe(0)
		end)

		t.it("warns everyone, then kicks every player with the filtered message 10 s later, once", function()
			local w = world()
			local shutdown = command("shutdown")
			local result = shutdown.Run(fakeCtx(w), "Update time")
			t.expect(result).toEqual({ Ok = true, Text = "Closing the server in 10 s: everyone was warned" })
			t.expect(#w.Fired).toBe(1)
			local payload = w.Fired[1]
			t.expect(payload.Kind).toBe("AdminAnnouncement")
			t.expect(payload.Text).toBe("Server closing in 10 s: Update time")
			t.expect(payload.Data.Shutdown).toBe(true)
			t.expect(payload.Data.Seconds).toBe(10)
			t.expect(#w.Scheduled).toBe(1)
			t.expect(w.Scheduled[1].Seconds).toBe(10)
			t.expect(#w.Kicked).toBe(0)
			w.Scheduled[1].Fn()
			t.expect(#w.Kicked).toBe(3)
			t.expect(w.Kicked[1].Message).toBe("Update time")
			t.expect(#w.Joins).toBe(1) -- latecomers are kicked too
			t.expect(shutdown.Run(fakeCtx(w), "again")).toEqual({ Ok = false, Text = "The server is already closing" })
		end)

		t.it("keeps the server up when the filter fails", function()
			local w = world()
			w.FilterOk = false
			local result = command("shutdown").Run(fakeCtx(w), nil)
			t.expect(result.Ok).toBe(false)
			t.expect(#w.Fired + #w.Scheduled).toBe(0)
		end)
	end)

	t.describe("typed forms (an isolated AdminService runtime)", function()
		t.afterEach(cleanup)

		local function runtimeFor(w: any): any
			local ArgTypes = sharedModule("ArgTypes")
			local ArgWalk = sharedModule("ArgWalk")
			local ItemCatalog = (require :: any)(ReplicatedStorage.Shared.Config.ItemCatalog)
			local modules = {}
			for _, child in Commands:GetChildren() do
				table.insert(modules, child)
			end
			return AdminService.new({
				Admins = { ADMIN_ID },
				ArgTypes = ArgTypes,
				ArgWalk = ArgWalk,
				Services = w.Services,
				Actions = w.Actions,
				Logger = QUIET,
				Warn = function(message: string)
					error(message)
				end,
				Commands = modules,
				Effects = {
					IsStudio = function(): boolean
						return true
					end,
					Fire = function() end,
					FireAll = w.Effects.FireAll,
					Kick = w.Effects.Kick,
					FilterBroadcast = w.Effects.FilterBroadcast,
					GetEnv = function(caller: any): { [string]: any }
						return {
							Caller = caller,
							Players = { w.Admin, w.Alice, w.Lobby },
							Teams = w.Teams,
							Bots = { { Id = BOT_ID, Name = "Bot21", TeamId = 2 } },
							IsDeployed = function(player: any): boolean
								return player:GetAttribute("Deployed") ~= false
							end,
							TeamOf = function(): number
								return 1
							end,
							ItemCatalog = ItemCatalog,
						}
					end,
				},
			})
		end

		t.it("run the powers with no args (me, toggle) and with explicit ones", function()
			local w = world()
			local runtime = runtimeFor(w)
			local first = runtime:Dispatch(w.Admin, "infink", {})
			t.expect(first.Ok).toBe(true)
			t.expect(first.Text).toBe("Infinite Ink on: you")
			t.expect(w.Admin:GetAttribute("AdminInfInk")).toBe(true)
			t.expect(runtime:Dispatch(w.Admin, "infink", { "me", "off" }).Text).toBe("Infinite Ink off: you")
			t.expect(runtime:Dispatch(w.Admin, "infink", { "b:" .. BOT_ID, "on" }).Ok).toBe(true)
			t.expect(Powers.Has(BOT_ID, "InfInk")).toBe(true)
			t.expect(runtime:Dispatch(w.Admin, "speed", { "me", 2 }).Text).toBe("Speed 2.00x: you")
			t.expect(runtime:Dispatch(w.Admin, "speed", {}).Text).toBe("Speed 1.00x: you") -- the default 1
			t.expect(runtime:Dispatch(w.Admin, "bigink", { "u:" .. LOBBY_ID, "on" }).Text).toContain("starts when they deploy")
		end)

		t.it("refuse out-of-range multipliers and bots on the client-side powers, at the right prompt", function()
			local w = world()
			local runtime = runtimeFor(w)
			local tooFast = runtime:Dispatch(w.Admin, "speed", { "me", 5 })
			t.expect(tooFast.Ok).toBe(false)
			t.expect(tooFast.Text).toContain("0.5")
			t.expect(tooFast.Arg).toBe(2)
			local bot = runtime:Dispatch(w.Admin, "autoaim", { "b:" .. BOT_ID })
			t.expect(bot.Ok).toBe(false)
			t.expect(bot.Arg).toBe(1)
			t.expect(runtime:Dispatch(w.Admin, "infink", { "me", "maybe" }).Arg).toBe(2)
		end)

		t.it("keep the old forms of god, fly and weapon working", function()
			local w = world()
			local runtime = runtimeFor(w)
			t.expect(runtime:Dispatch(w.Admin, "god", {}).Text).toContain("God mode on for you")
			t.expect(runtime:Dispatch(w.Admin, "god", { "me" }).Text).toBe("God mode off for you")
			t.expect(runtime:Dispatch(w.Admin, "god", { "me", "on" }).Ok).toBe(true)
			t.expect(w.Admin:GetAttribute("AdminGod")).toBe(true)
			t.expect(runtime:Dispatch(w.Admin, "fly", {}).Text).toContain("Flying")
			t.expect(runtime:Dispatch(w.Admin, "fly", { "me", "on" }).Text).toContain("Flying")
			t.expect(runtime:Dispatch(w.Admin, "fly", { "me" }).Text).toContain("Landed")
			local old = runtime:Dispatch(w.Admin, "weapon", { "u:" .. ALICE_ID, "InkSniper" })
			t.expect(old.Ok).toBe(true)
			t.expect(old.Text).toContain("until their next spawn")
			t.expect(w.Alice:GetAttribute("AdminWeapon")).toBeNil()
			t.expect(runtime:Dispatch(w.Admin, "weapon", { "me", "InkSniper", "changed" }).Text).toContain("until changed")
			t.expect(w.Admin:GetAttribute("AdminWeapon")).toBe("InkSniper")
			t.expect(runtime:Dispatch(w.Admin, "unweapon", {}).Ok).toBe(true)
			t.expect(w.Admin:GetAttribute("AdminWeapon")).toBeNil()
		end)

		t.it("run spectate, the match tools and shutdown (confirm, Studio dry run)", function()
			local w = world()
			local runtime = runtimeFor(w)
			t.expect(runtime:Dispatch(w.Admin, "spectate", { "u:" .. ALICE_ID }).Text).toBe("Spectating Alice")
			t.expect(runtime:Dispatch(w.Admin, "spectate", { "u:" .. LOBBY_ID }).Ok).toBe(false) -- not in the round
			t.expect(runtime:Dispatch(w.Admin, "spectate", {}).Text).toBe("Spectate off")
			t.expect(runtime:Dispatch(w.Admin, "pausetimer", { "on" }).Text).toBe("Match clock paused")
			t.expect(runtime:Dispatch(w.Admin, "freezebots", {}).Text).toBe("Bots frozen")
			t.expect(runtime:Dispatch(w.Admin, "rotation", { "off" }).Ok).toBe(true)
			t.expect(runtime:Dispatch(w.Admin, "fillink", { 2 }).Text).toContain("Blueberry")
			t.expect(runtime:Dispatch(w.Admin, "fillink", { 7 }).Ok).toBe(false) -- not a team of this match
			t.expect(runtime:Dispatch(w.Admin, "shutdown", {}).Text).toBe("Confirm to run shutdown")
			local dry = runtime:Dispatch(w.Admin, "shutdown", { "Bye", true })
			t.expect(dry.Ok).toBe(true)
			t.expect(dry.Text).toContain("Studio dry run")
			t.expect(#w.Fired + #w.Scheduled + #w.Kicked).toBe(0)
		end)

		t.it("refuse a non-admin before anything runs", function()
			local w = world()
			local runtime = runtimeFor(w)
			local result = runtime:Dispatch(w.Alice, "infink", {})
			t.expect(result.Ok).toBe(false)
			t.expect(result.Text).toBe("You're not an admin")
			t.expect(w.Alice:GetAttribute("AdminInfInk")).toBeNil()
		end)
	end)
end
