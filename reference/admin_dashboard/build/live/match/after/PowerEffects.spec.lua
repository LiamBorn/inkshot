--!strict
--[[
	Admin/PowerEffects (commands helper, admin dashboard 2026-10-14; reference/admin_dashboard/build/CONTRACT.md §2-§3):
	AdminService.PowerEffects over fake services. God's Invulnerable modifier (on / off, back after a respawn, back when
	something removes it while alive, never while splatted); the Speed / Jump movement exemptions (set, cleared only when
	this module set them, re-applied on a respawn); the Weapon re-equip (at once when alive, skipped when already held,
	on every respawn, nothing when cleared); bots forgotten when their combatant leaves (players keep theirs); nothing at
	all for a combatant without powers; the live instance ignoring fake players; the Powers.Changed / Respawned wiring
	with Start and Stop (Changed is deferred: those tests wait a frame); equipWeapon / equipOwnLoadout and the mode rule.
	Fake players use UserIds 9000000001xx and bots 9900xx (beyond real ones); every test forgets them. Edit mode, pure.
	(review fix 2026-10-14; reference/admin_dashboard/build/live/review/FINDINGS.md) Speed / Jump exempt only an admin
	(or a bot) speeding up; the Weapon re-equip follows the mode's weapon rule; one-life lobby weapons; a leaver stops
	the admins watching them; the last admin leaving releases the paused clock, frozen bots and rounds-off.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local AdminFolder = ServerScriptService.Server.Services.AdminService
local Powers = require(AdminFolder.Powers) :: any
local PowerEffects = require(AdminFolder.PowerEffects) :: any

local INVULNERABLE = "Invulnerable"
local ALICE_ID = 900000000101
local BOB_ID = 900000000102 -- (review fix 2026-10-14) a second player
local CAROL_ID = 900000000103 -- (review fix 2026-10-14) a third player
local BOT_ID = 990031

local function fakePlayer(name: string, userId: number, combatantId: number?): any
	local attributes: { [string]: any } = { Deployed = combatantId ~= nil, CombatantId = combatantId }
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

-- The fake world: Alice's combatant 12 and a bot, the services PowerEffects uses, every call in order.
local function newWorld(): any
	local world: any = { Calls = {}, Slots = {} }
	world.Alice = fakePlayer("Alice", ALICE_ID, 12)
	world.Combatants = {
		[12] = { Id = 12, Player = world.Alice, Alive = true, Modifiers = {} },
		[BOT_ID] = { Id = BOT_ID, Player = nil, Alive = true, Modifiers = {} },
	}
	world.Loadout = { Index = 1, Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade" }
	world.Implemented = { InkAK = true, InkSniper = true }
	world.ModeRules = { Mode = "Loadout" } :: any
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

	local CharacterService: any = { ModifierChanged = Signal.new(), CombatantRemoving = Signal.new() }
	function CharacterService.GetCombatant(_self: any, id: number): any
		return world.Combatants[id]
	end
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

	local DamageService: any = {}
	function DamageService.IsAlive(_self: any, id: number): boolean
		local combatant = world.Combatants[id]
		return combatant ~= nil and combatant.Alive
	end

	local RespawnService: any = { Respawned = Signal.new() }

	local MovementValidationService: any = {}
	function MovementValidationService.SetExempt(_self: any, id: number, on: boolean, reason: string)
		record("SetExempt", id, on, reason)
	end

	local WeaponService: any = {}
	function WeaponService.IsImplemented(_self: any, weaponId: string): boolean
		return world.Implemented[weaponId] == true
	end
	function WeaponService.Equip(_self: any, id: number, loadout: any): boolean
		record("Equip", id, loadout)
		world.Slots[id] = { Primary = loadout.WeaponId }
		return true
	end
	function WeaponService.GetLoadout(_self: any, id: number): any
		local slots = world.Slots[id]
		return if slots ~= nil then { WeaponId = slots.Primary } else nil
	end
	function WeaponService.GetSlots(_self: any, id: number): any
		return world.Slots[id]
	end
	function WeaponService.EquipSlots(_self: any, id: number, slots: any): boolean
		record("EquipSlots", id, slots)
		world.Slots[id] = { Primary = slots.Primary, Secondary = slots.Secondary, Utility = slots.Utility }
		return true
	end

	-- (review fix 2026-10-14) the server-wide match tools the last admin leaving releases
	world.Paused, world.Frozen, world.RoundsOn = false, false, true
	local MatchService: any = {}
	function MatchService.IsClockPaused(_self: any): boolean
		return world.Paused
	end
	function MatchService.ResumeClock(_self: any): (boolean, string?)
		record("ResumeClock")
		world.Paused = false
		return true, nil
	end
	local BotService: any = {}
	function BotService.IsFrozen(_self: any): boolean
		return world.Frozen
	end
	function BotService.SetFrozen(_self: any, on: boolean)
		record("SetFrozen", on)
		world.Frozen = on
	end
	local RotationService: any = {}
	function RotationService.AreRoundsEnabled(_self: any): boolean
		return world.RoundsOn
	end
	function RotationService.SetRoundsEnabled(_self: any, on: boolean)
		record("SetRoundsEnabled", on)
		world.RoundsOn = on
	end
	world.Players = { world.Alice } -- (review fix 2026-10-14) GetPlayers
	world.Attributes = {} :: { [string]: any } -- (review fix 2026-10-14) ReadAttribute: outside a match

	local InventoryService: any = {}
	function InventoryService.GetLoadout(_self: any, _player: any): any
		record("GetLoadout")
		return world.Loadout
	end
	function InventoryService.GetSpawnLoadout(_self: any, _player: any): any
		record("GetSpawnLoadout")
		return world.Loadout
	end

	local ModeService: any = {}
	function ModeService.Get(_self: any, _modeId: string): any
		return { WeaponRules = world.ModeRules }
	end

	world.Services = setmetatable({
		CharacterService = CharacterService,
		DamageService = DamageService,
		RespawnService = RespawnService,
		MovementValidationService = MovementValidationService,
		WeaponService = WeaponService,
		InventoryService = InventoryService,
		ModeService = ModeService,
		MatchService = MatchService,
		BotService = BotService,
		RotationService = RotationService,
	}, {
		__index = function(_, name: any): any
			error("PowerEffects asked for a service the spec did not fake: " .. tostring(name), 2)
		end,
	})

	-- A splat: dead, then the character's modifiers are cleared.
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
	-- A spawn: a new character (modifiers cleared), their own loadout back (WeaponService), alive, then Respawned.
	function world.respawn(id: number)
		world.die(id)
		world.Slots[id] = { Primary = world.Loadout.Primary, Secondary = world.Loadout.Secondary, Utility = world.Loadout.Utility }
		world.Combatants[id].Alive = true
		RespawnService.Respawned:Fire(world.Combatants[id])
	end
	return world
end

return function(t: TestKit.Context)
	local instances: { any } = {}
	local current: any = nil

	-- A PowerEffects instance over a new fake world, wired like the live one.
	local function setup(live: boolean?): (any, any)
		local world = newWorld()
		current = world
		local effects = PowerEffects.new({
			Services = world.Services,
			Live = live,
			GetPlayers = function(): { any }
				return world.Players
			end,
			ReadAttribute = function(name: string): any
				return world.Attributes[name]
			end,
			-- (live check 2026-10-14) a spawn's Weapon re-check runs at once unless the test queues it (world.Queue)
			Defer = function(fn: () -> ())
				if world.Queue ~= nil then
					table.insert(world.Queue, fn)
				else
					fn()
				end
			end,
		})
		effects:Start()
		table.insert(instances, effects)
		return world, effects
	end

	local function cleanup()
		for _, effects in instances do
			effects:Stop()
		end
		table.clear(instances)
		if current ~= nil then
			for _, player in current.Players do
				Powers.ForgetPlayer(player)
				PowerEffects.clearOneLife(player)
			end
			Powers.ForgetPlayer(current.Alice)
			PowerEffects.clearOneLife(current.Alice)
		end
		Powers.ForgetCombatant(BOT_ID)
		current = nil
	end

	t.describe("God", function()
		t.afterEach(cleanup)

		t.it("puts the Invulnerable modifier on with the power and takes it off without it", function()
			local world, effects = setup()
			Powers.SetForPlayer(world.Alice, "God", true)
			effects:Apply(world.Alice, 12, "God", true)
			t.expect(world.Combatants[12].Modifiers[INVULNERABLE]).toBe(math.huge)
			t.expect(world.calls("AddModifier")[1]).toEqual({ 12, INVULNERABLE, math.huge, n = 3 })
			Powers.SetForPlayer(world.Alice, "God", false)
			effects:Apply(world.Alice, 12, "God", nil)
			t.expect(world.Combatants[12].Modifiers[INVULNERABLE]).toBeNil()
			t.expect(world.calls("RemoveModifier")[1]).toEqual({ 12, INVULNERABLE, n = 2 })
		end)

		t.it("comes back after a death and respawn, never while splatted, and not once it is off", function()
			local world, effects = setup()
			Powers.SetForPlayer(world.Alice, "God", true)
			effects:Apply(world.Alice, 12, "God", true)
			world.die(12)
			t.expect(world.Combatants[12].Modifiers[INVULNERABLE]).toBeNil() -- not while splatted
			world.respawn(12)
			t.expect(world.Combatants[12].Modifiers[INVULNERABLE]).toBe(math.huge)
			Powers.SetForPlayer(world.Alice, "God", false)
			effects:Apply(world.Alice, 12, "God", nil)
			world.respawn(12)
			t.expect(world.Combatants[12].Modifiers[INVULNERABLE]).toBeNil()
		end)

		t.it("is put back when something else removes it while alive (a Super Jump cut short)", function()
			local world, effects = setup()
			Powers.SetForPlayer(world.Alice, "God", true)
			effects:Apply(world.Alice, 12, "God", true)
			world.Services.CharacterService:RemoveModifier(12, INVULNERABLE)
			t.expect(world.Combatants[12].Modifiers[INVULNERABLE]).toBe(math.huge)
		end)

		t.it("works on a bot's combatant, and a bot that leaves is forgotten (a player keeps theirs)", function()
			local world, effects = setup()
			Powers.SetForCombatant(BOT_ID, "God", true)
			effects:Apply(nil, BOT_ID, "God", true)
			t.expect(world.Combatants[BOT_ID].Modifiers[INVULNERABLE]).toBe(math.huge)
			world.respawn(BOT_ID)
			t.expect(world.Combatants[BOT_ID].Modifiers[INVULNERABLE]).toBe(math.huge)
			world.Services.CharacterService.CombatantRemoving:Fire(world.Combatants[BOT_ID])
			t.expect(Powers.Get(BOT_ID, "God")).toBeNil()
			Powers.SetForPlayer(world.Alice, "God", true)
			world.Services.CharacterService.CombatantRemoving:Fire(world.Combatants[12])
			t.expect(Powers.ForPlayer(world.Alice).God).toBe(true)
		end)

		t.it("does nothing for a lobby player (no combatant yet)", function()
			local world, effects = setup()
			effects:Apply(world.Alice, nil, "God", true)
			t.expect(#world.Calls).toBe(0)
		end)
	end)

	t.describe("Speed and Jump", function()
		t.afterEach(cleanup)

		t.it("exempt an admin's combatant from the movement checks while above 1, and clear only their own exemption", function()
			local world, effects = setup()
			world.Alice:SetAttribute("IsAdmin", true)
			effects:Apply(world.Alice, 12, "Jump", nil) -- never set: no call
			t.expect(#world.calls("SetExempt")).toBe(0)
			effects:Apply(world.Alice, 12, "Speed", 2)
			t.expect(world.calls("SetExempt")[1]).toEqual({ 12, true, "AdminSpeed", n = 3 })
			t.expect(effects:Inspect().Exempt[12]).toEqual({ "AdminSpeed" })
			effects:Apply(world.Alice, 12, "Speed", nil)
			t.expect(world.calls("SetExempt")[2]).toEqual({ 12, false, "AdminSpeed", n = 3 })
			t.expect(effects:Inspect().Exempt[12]).toBeNil()
		end)

		t.it("re-apply the exemption on every respawn", function()
			local world, effects = setup()
			world.Alice:SetAttribute("IsAdmin", true)
			Powers.SetForPlayer(world.Alice, "Jump", 3)
			world.respawn(12)
			t.expect(world.calls("SetExempt")).toEqual({ { 12, true, "AdminJump", n = 3 } })
		end)

		-- (review fix 2026-10-14, FINDINGS #3)
		t.it("never exempt a non-admin player or a slow-down; a bot speeding up is exempt", function()
			local world, effects = setup()
			effects:Apply(world.Alice, 12, "Speed", 2) -- Alice is not an admin
			Powers.SetForPlayer(world.Alice, "Jump", 4)
			world.respawn(12)
			t.expect(#world.calls("SetExempt")).toBe(0)
			world.Alice:SetAttribute("IsAdmin", true)
			effects:Apply(world.Alice, 12, "Speed", 0.5) -- an admin slowing down
			t.expect(#world.calls("SetExempt")).toBe(0)
			effects:Apply(nil, BOT_ID, "Speed", 1.5)
			t.expect(world.calls("SetExempt")).toEqual({ { BOT_ID, true, "AdminSpeed", n = 3 } })
		end)

		t.it("an admin going from fast to slow loses the exemption", function()
			local world, effects = setup()
			world.Alice:SetAttribute("IsAdmin", true)
			effects:Apply(world.Alice, 12, "Speed", 3)
			effects:Apply(world.Alice, 12, "Speed", 0.5)
			t.expect(world.calls("SetExempt")).toEqual({ { 12, true, "AdminSpeed", n = 3 }, { 12, false, "AdminSpeed", n = 3 } })
			t.expect(effects:Inspect().Exempt[12]).toBeNil()
			t.expect(PowerEffects.mayExempt(nil, 1)).toBe(false)
			t.expect(PowerEffects.mayExempt(world.Alice, 1.25)).toBe(true)
		end)
	end)

	t.describe("Weapon", function()
		t.afterEach(cleanup)

		t.it("is equipped at once when alive, skipped when already held, not while splatted", function()
			local world, effects = setup()
			effects:Apply(world.Alice, 12, "Weapon", "InkSniper")
			t.expect(#world.calls("Equip")).toBe(1)
			t.expect(world.calls("Equip")[1][2]).toEqual({ WeaponId = "InkSniper", SubWeaponId = "", SpecialId = "" })
			effects:Apply(world.Alice, 12, "Weapon", "InkSniper")
			t.expect(#world.calls("Equip")).toBe(1) -- already the primary
			world.die(12)
			effects:Apply(world.Alice, 12, "Weapon", "InkAK")
			t.expect(#world.calls("Equip")).toBe(1)
		end)

		t.it("is equipped again on every respawn (after the spawn's own loadout), and clearing does nothing here", function()
			local world, effects = setup()
			Powers.SetForPlayer(world.Alice, "Weapon", "InkSniper")
			world.respawn(12)
			t.expect(#world.calls("Equip")).toBe(1)
			t.expect(world.Slots[12].Primary).toBe("InkSniper")
			world.respawn(12)
			t.expect(#world.calls("Equip")).toBe(2)
			Powers.SetForPlayer(world.Alice, "Weapon", nil)
			effects:Apply(world.Alice, 12, "Weapon", nil)
			t.expect(#world.calls("EquipSlots")).toBe(0) -- the unweapon command re-equips the loadout
		end)

		-- (review fix 2026-10-14, FINDINGS #11)
		t.it("is not re-equipped where the mode picks the weapons (Gun Game, fixed weapons)", function()
			local world, effects = setup()
			world.Attributes = { MatchPhase = "Playing", ModeId = "GunGame" }
			world.ModeRules = { Mode = "Progression" }
			Powers.SetForPlayer(world.Alice, "Weapon", "InkSniper")
			world.respawn(12)
			effects:Apply(world.Alice, 12, "Weapon", "InkSniper")
			t.expect(#world.calls("Equip")).toBe(0)
			world.ModeRules = { Mode = "Loadout" }
			world.respawn(12)
			t.expect(#world.calls("Equip")).toBe(1)
		end)

		-- (review fix 2026-10-14, FINDINGS #4)
		t.it("a one-life weapon is equipped at the deploy's spawn and ends with that life", function()
			local world, _effects = setup()
			world.Alice:SetAttribute("Deployed", false)
			PowerEffects.armOneLife(world.Alice, "InkSniper")
			t.expect(world.Alice:GetAttribute("AdminWeapon")).toBe("InkSniper")
			world.respawn(12) -- a spawn that lands in the lobby: not their life yet
			t.expect(PowerEffects.oneLifeOf(world.Alice)).toBe("InkSniper")
			world.Alice:SetAttribute("Deployed", true)
			world.respawn(12) -- the deploy
			t.expect(world.Slots[12].Primary).toBe("InkSniper")
			t.expect(PowerEffects.oneLifeOf(world.Alice)).toBeNil()
			t.expect(Powers.ForPlayer(world.Alice).Weapon).toBeNil()
			local equips = #world.calls("Equip")
			world.respawn(12) -- the life after: their own loadout
			t.expect(#world.calls("Equip")).toBe(equips)
			t.expect(world.Slots[12].Primary).toBe("InkAK")
		end)

		-- (live check 2026-10-14, RESULTS.md §9) measured live: Respawned fires with the old gun still held, then
		-- WeaponService's own spawn equip puts the Equip frame's slots on: the deferred re-check equips the gun again
		t.it("is equipped again after the spawn's own equip when that comes after Respawned", function()
			local world, effects = setup()
			world.Queue = {}
			Powers.SetForPlayer(world.Alice, "Weapon", "InkSniper")
			effects:Apply(world.Alice, 12, "Weapon", "InkSniper")
			t.expect(world.Slots[12].Primary).toBe("InkSniper")
			world.die(12)
			world.Combatants[12].Alive = true
			world.Services.RespawnService.Respawned:Fire(world.Combatants[12]) -- the old Sniper is still held: skipped
			t.expect(#world.calls("Equip")).toBe(1)
			world.Slots[12] = { Primary = "InkBurstRifle", Secondary = "InkPistol", Utility = "InkGrenade" } -- the spawn equip
			t.expect(#world.Queue).toBe(1)
			for _, fn in world.Queue do
				fn()
			end
			t.expect(#world.calls("Equip")).toBe(2)
			t.expect(world.Slots[12].Primary).toBe("InkSniper")
		end)

		t.it("a one-life weapon outlasts the spawn's own equip and ends after the re-check", function()
			local world, _effects = setup()
			world.Queue = {}
			PowerEffects.armOneLife(world.Alice, "InkSniper")
			world.Alice:SetAttribute("Deployed", true)
			world.Slots[12] = { Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade" }
			world.Services.RespawnService.Respawned:Fire(world.Combatants[12]) -- the deploy: equipped at once
			t.expect(world.Slots[12].Primary).toBe("InkSniper")
			t.expect(Powers.ForPlayer(world.Alice).Weapon).toBe("InkSniper") -- not used up before the re-check
			world.Slots[12] = { Primary = "InkBurstRifle", Secondary = "InkPistol", Utility = "InkGrenade" } -- the spawn equip
			for _, fn in world.Queue do
				fn()
			end
			t.expect(world.Slots[12].Primary).toBe("InkSniper")
			t.expect(PowerEffects.oneLifeOf(world.Alice)).toBeNil()
			t.expect(Powers.ForPlayer(world.Alice).Weapon).toBeNil()
		end)
	end)

	-- (review fix 2026-10-14, FINDINGS #1 and #10)
	t.describe("a player leaving", function()
		t.afterEach(cleanup)

		t.it("the last admin leaving releases the paused clock, frozen bots and rounds-off", function()
			local world, effects = setup()
			world.Alice:SetAttribute("IsAdmin", true)
			world.Paused, world.Frozen, world.RoundsOn = true, true, false
			t.expect(effects:PlayerLeft(world.Alice)).toEqual({ "clock resumed", "bots moving", "rounds on" })
			t.expect(world.calls("SetFrozen")).toEqual({ { false, n = 1 } })
			t.expect(world.calls("SetRoundsEnabled")).toEqual({ { true, n = 1 } })
			t.expect(#world.calls("ResumeClock")).toBe(1)
			t.expect(effects:PlayerLeft(world.Alice)).toEqual({}) -- already normal: nothing to call
			t.expect(#world.calls("ResumeClock")).toBe(1)
		end)

		t.it("nothing is released while another admin stays, or when a non-admin leaves", function()
			local world, effects = setup()
			local bob = fakePlayer("Bob", BOB_ID, nil)
			local carol = fakePlayer("Carol", CAROL_ID, nil)
			world.Players = { world.Alice, bob, carol }
			world.Alice:SetAttribute("IsAdmin", true)
			bob:SetAttribute("IsAdmin", true)
			world.Paused, world.Frozen, world.RoundsOn = true, true, false
			t.expect(effects:PlayerLeft(carol)).toEqual({})
			t.expect(effects:PlayerLeft(world.Alice)).toEqual({}) -- Bob is still here
			t.expect(world.Paused).toBe(true)
			t.expect(world.Frozen).toBe(true)
			t.expect(world.RoundsOn).toBe(false)
		end)

		t.it("admins watching the leaver stop spectating; others keep theirs", function()
			local world, effects = setup()
			local bob = fakePlayer("Bob", BOB_ID, nil)
			local carol = fakePlayer("Carol", CAROL_ID, nil)
			world.Players = { world.Alice, bob, carol }
			Powers.SetForPlayer(bob, "Spectate", string.format("%d", ALICE_ID))
			Powers.SetForPlayer(carol, "Spectate", string.format("%d", BOB_ID))
			effects:PlayerLeft(world.Alice)
			t.expect(Powers.ForPlayer(bob).Spectate).toBeNil()
			t.expect(bob:GetAttribute("AdminSpectate")).toBeNil()
			t.expect(Powers.ForPlayer(carol).Spectate).toBe(string.format("%d", BOB_ID))
		end)

		t.it("a leaver's one-life weapon is forgotten", function()
			local world, effects = setup()
			PowerEffects.armOneLife(world.Alice, "InkSniper")
			effects:PlayerLeft(world.Alice)
			t.expect(PowerEffects.oneLifeOf(world.Alice)).toBeNil()
		end)
	end)

	t.describe("no powers", function()
		t.afterEach(cleanup)

		t.it("a respawn, a removed modifier or another power changes nothing", function()
			local world, effects = setup()
			world.respawn(12)
			world.respawn(BOT_ID)
			world.Combatants[12].Modifiers[INVULNERABLE] = 1
			world.Services.CharacterService:RemoveModifier(12, INVULNERABLE)
			effects:Apply(world.Alice, 12, "InfInk", true)
			effects:Apply(nil, BOT_ID, "OneShot", true)
			local methods = {}
			for _, call in world.Calls do
				table.insert(methods, call.Method)
			end
			t.expect(methods).toEqual({ "RemoveModifier" }) -- the spec's own call
		end)

		t.it("the live instance ignores a player that isn't a real Player (a spec's fake)", function()
			local world = newWorld()
			current = world
			local live = PowerEffects.new({ Services = world.Services, Live = true })
			live:Apply(world.Alice, 12, "God", true)
			live:Apply(world.Alice, 12, "Speed", 2)
			t.expect(#world.Calls).toBe(0)
		end)
	end)

	t.describe("wiring", function()
		t.afterEach(cleanup)

		t.it("follows Powers.Changed and Respawned after Start, and nothing after Stop", function()
			local world, effects = setup()
			Powers.SetForPlayer(world.Alice, "God", true)
			task.wait() -- Powers.Changed is a deferred BindableEvent
			t.expect(world.Combatants[12].Modifiers[INVULNERABLE]).toBe(math.huge)
			t.expect(effects:Inspect().Started).toBe(true)
			effects:Stop()
			Powers.SetForPlayer(world.Alice, "God", nil)
			task.wait()
			t.expect(world.Combatants[12].Modifiers[INVULNERABLE]).toBe(math.huge) -- stopped: not removed
			world.die(12)
			world.Combatants[12].Alive = true
			world.Services.RespawnService.Respawned:Fire(world.Combatants[12])
			t.expect(world.Combatants[12].Modifiers[INVULNERABLE]).toBeNil()
		end)
	end)

	t.describe("equip helpers", function()
		t.afterEach(cleanup)

		t.it("equipWeapon refuses a weapon that can't be equipped", function()
			local world = newWorld()
			local ok, why = PowerEffects.equipWeapon(world.Services, 12, "InkMystery")
			t.expect(ok).toBe(false)
			t.expect(why).toBe("can't be equipped yet")
			t.expect(#world.calls("Equip")).toBe(0)
		end)

		t.it("equipOwnLoadout equips what the next spawn would, unless they carry it or the mode picks the weapons", function()
			local world = newWorld()
			local outside = function(_name: string): any
				return nil -- no match phase: outside a match
			end
			local ok = PowerEffects.equipOwnLoadout(world.Services, 12, world.Alice, outside)
			t.expect(ok).toBe(true)
			t.expect(world.calls("EquipSlots")[1][2]).toBe(world.Loadout)
			t.expect(#world.calls("GetSpawnLoadout")).toBe(1)
			t.expect(PowerEffects.equipOwnLoadout(world.Services, 12, world.Alice, outside)).toBe(true)
			t.expect(#world.calls("EquipSlots")).toBe(1) -- already carried

			local inGunGame = function(name: string): any
				return if name == "MatchPhase" then "Playing" elseif name == "ModeId" then "GunGame" else nil
			end
			world.ModeRules = { Mode = "Progression" }
			world.Slots[12] = { Primary = "InkSniper" }
			local allowed, why = PowerEffects.equipOwnLoadout(world.Services, 12, world.Alice, inGunGame)
			t.expect(allowed).toBe(false)
			t.expect(why).toBe("this mode picks the weapons")
			world.ModeRules = { Mode = "Loadout" }
			t.expect(PowerEffects.ownLoadoutsAllowed(world.Services, inGunGame)).toBe(true)
			world.ModeRules = { Mode = "Loadout", AllowedWeapons = { "InkAK" } }
			t.expect(PowerEffects.ownLoadoutsAllowed(world.Services, inGunGame)).toBe(false)
		end)

		t.it("equipOwnLoadout falls back to the selected loadout without GetSpawnLoadout", function()
			local world = newWorld()
			world.Services.InventoryService.GetSpawnLoadout = nil
			world.Slots[12] = { Primary = "InkSniper" }
			t.expect(PowerEffects.equipOwnLoadout(world.Services, 12, world.Alice, function(): any
				return nil
			end)).toBe(true)
			t.expect(#world.calls("GetLoadout")).toBe(1)
			t.expect(#world.calls("EquipSlots")).toBe(1)
		end)
	end)
end
