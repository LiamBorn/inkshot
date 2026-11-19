--!strict
--[[
	Admin panel 2026-10-08 (movement helper, CONTRACT §6): AdminService.Actions instances over fake services
	(Actions.new): the teleport recipe (cancel the Super Jump / special, grace, stream, zero velocity,
	pivot to feet + feet offset with the yaw), FeetOf / BesideOf, fly (attribute + SetExempt, hand-back
	grace, cleared on death / respawn / despawn / leaving the round), freeze / unfreeze (CheckNow,
	AdminLocked, Motion, attribute, KidAir + HandBackGrace), the bots' settle exemption after a teleport or
	an unfreeze (AdminSettle, ended by the Delay callback) and CombatantOf. Plain-table fake players;
	the characters sit in a temporary, non-Archivable Workspace folder (Edit mode: nothing simulates).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local SecurityConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.SecurityConfig) -- (audit 2026-11-12, D4) server only
local CharacterRig = require(ReplicatedStorage.Shared.Movement.CharacterRig)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local Actions = require(ServerScriptService.Server.Services.AdminService.Actions)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Id = CharacterState.Id
local FEET = CharacterRig.GetFeetOffset()
local HAND_BACK = SecurityConfig.Validation.Movement.HandBackGrace
local FLY = Keys.PlayerAttributes.AdminFly
local FROZEN = Keys.PlayerAttributes.AdminFrozen

type World = {
	Folder: Folder,
	Log: { string },
	Services: any,
	States: { [number]: number },
	Models: { [number]: Model },
	Combatants: { [number]: any },
	Jumping: { [number]: boolean },
	Specials: { [number]: string },
	Grace: { [number]: number },
	Exempt: { [number]: boolean },
	Delayed: { () -> () }, -- Services.Delay callbacks, run by hand
	Block: number?, -- CastBody answer
	Add: (id: number, player: any?, feet: Vector3, yaw: number?) -> Model,
}

local function fakePlayer(userId: number, name: string): any
	local attributes: { [string]: any } = {}
	return {
		UserId = userId,
		Name = name,
		DisplayName = name,
		Attributes = attributes,
		SetAttribute = function(_self: any, key: string, value: any)
			attributes[key] = value
		end,
		GetAttribute = function(_self: any, key: string): any
			return attributes[key]
		end,
	}
end

local function newWorld(): World
	local log: { string } = {}
	local states: { [number]: number } = {}
	local models: { [number]: Model } = {}
	local combatants: { [number]: any } = {}
	local world: World = nil :: any
	local folder = Instance.new("Folder")
	folder.Name = "AdminActionsSpec"
	folder.Archivable = false
	folder.Parent = Workspace

	local characters: any = {
		StateChanged = Signal.new(),
		CharacterSpawned = Signal.new(),
		CharacterRemoving = Signal.new(),
		CombatantRemoving = Signal.new(),
	}
	function characters.GetCombatant(_self: any, id: number): any
		return combatants[id]
	end
	function characters.GetCombatantByPlayer(_self: any, player: any): any
		for _, combatant in combatants do
			if combatant.Player == player then
				return combatant
			end
		end
		return nil
	end
	function characters.GetCharacter(_self: any, id: number): Model?
		return models[id]
	end
	function characters.GetRootPart(_self: any, id: number): BasePart?
		local model = models[id]
		return if model ~= nil then model.PrimaryPart else nil
	end
	function characters.GetState(_self: any, id: number): number
		return states[id] or Id.None
	end
	function characters.SetState(_self: any, id: number, state: number, reason: string): boolean
		local old = states[id] or Id.None
		if not CharacterState.CanTransition(old, state) then
			return false
		end
		states[id] = state
		table.insert(log, string.format("SetState %d %s %s", id, CharacterState.GetName(state), reason))
		characters.StateChanged:Fire(combatants[id], state, old)
		return true
	end

	local grace: { [number]: number } = {}
	local exempt: { [number]: boolean } = {}
	local movement: any = {}
	function movement.GrantGrace(_self: any, id: number, seconds: number)
		grace[id] = math.max(grace[id] or 0, seconds)
		table.insert(log, string.format("Grace %d %.2f", id, seconds))
	end
	function movement.SetExempt(_self: any, id: number, on: boolean, reason: string?)
		exempt[id] = on or nil
		table.insert(log, string.format("Exempt %d %s %s", id, tostring(on), tostring(reason)))
	end
	function movement.CheckNow(_self: any, id: number): boolean
		table.insert(log, string.format("CheckNow %d", id))
		return true
	end

	local jumping: { [number]: boolean } = {}
	local superJump: any = {}
	function superJump.IsJumping(_self: any, id: number): boolean
		return jumping[id] == true
	end
	function superJump.Cancel(_self: any, id: number, reason: string)
		jumping[id] = nil
		table.insert(log, string.format("CancelJump %d %s", id, reason))
	end

	local specials: { [number]: string } = {}
	local special: any = {}
	function special.GetActive(_self: any, id: number): string?
		return specials[id]
	end
	function special.Cancel(_self: any, id: number, reason: string?)
		specials[id] = nil
		table.insert(log, string.format("CancelSpecial %d %s", id, tostring(reason)))
	end

	local motion: any = {}
	function motion.Begin(root: BasePart, _player: any): any
		root.Anchored = true
		table.insert(log, "MotionBegin " .. root.Parent.Name)
		return { Root = root, Released = false }
	end
	function motion.End(handle: any, velocity: Vector3?)
		handle.Released = true
		handle.Root.Anchored = false
		table.insert(log, string.format("MotionEnd %s %s", handle.Root.Parent.Name, tostring(velocity)))
	end

	local rotation: any = { DeployedChanged = Signal.new() }
	local delayed: { () -> () } = {}

	world = {
		Folder = folder,
		Log = log,
		States = states,
		Models = models,
		Combatants = combatants,
		Jumping = jumping,
		Specials = specials,
		Grace = grace,
		Exempt = exempt,
		Delayed = delayed,
		Block = nil,
		Services = {
			CharacterService = characters,
			MovementValidationService = movement,
			SuperJumpService = superJump,
			SpecialService = special,
			RotationService = rotation,
			Motion = motion,
			RequestStream = function(player: any, position: Vector3)
				table.insert(log, string.format("Stream %s %.1f,%.1f,%.1f", player.Name, position.X, position.Y, position.Z))
			end,
			CastBody = function(_origin: Vector3, _direction: Vector3): number?
				return world.Block
			end,
			Ping = function(_player: any): number
				return 0.05
			end,
			Delay = function(_seconds: number, callback: () -> ())
				table.insert(delayed, callback)
			end,
		},
		Add = function(id: number, player: any?, feet: Vector3, yaw: number?): Model
			local model = Instance.new("Model")
			model.Name = "C" .. id
			local root = Instance.new("Part")
			root.Name = CharacterRig.RootName
			root.Anchored = false
			root.CFrame = CFrame.new(feet + Vector3.new(0, FEET, 0)) * CFrame.Angles(0, yaw or 0, 0)
			root.Parent = model
			model.PrimaryPart = root
			model.Parent = folder
			models[id] = model
			combatants[id] = { Id = id, Player = player }
			states[id] = Id.KidGround
			return model
		end,
	}
	return world
end

local function indexOf(log: { string }, prefix: string): number?
	for index, line in log do
		if string.sub(line, 1, #prefix) == prefix then
			return index
		end
	end
	return nil
end

local function near(a: Vector3, b: Vector3, epsilon: number?): boolean
	return (a - b).Magnitude <= (epsilon or 1e-3)
end

return function(t: TestKit.Context)
	local world: World = nil :: any
	local actions: any = nil
	local liam: any = nil
	local guest: any = nil

	t.beforeEach(function()
		world = newWorld()
		actions = Actions.new(world.Services)
		liam = fakePlayer(2353469988, "LiamBorn")
		guest = fakePlayer(1001, "Guest")
		world.Add(1, liam, Vector3.new(0, 10, 0), 0)
		world.Add(2, guest, Vector3.new(50, 10, 0), math.rad(90))
		world.Add(3, nil, Vector3.new(-40, 10, 20), 0) -- a bot
	end)

	t.afterEach(function()
		actions.Reset()
		world.Folder:Destroy()
	end)

	local function bot(id: number): any
		return { Kind = "Bot", CombatantId = id, Name = "Bot" .. id }
	end

	local function rootOf(id: number): BasePart
		return world.Models[id].PrimaryPart :: BasePart
	end

	t.describe("CombatantOf, FeetOf, BesideOf", function()
		t.it("maps players, targets and bots to combatants", function()
			t.expect(actions.CombatantOf(liam)).toBe(1)
			t.expect(actions.CombatantOf({ Kind = "Player", Player = guest, UserId = 1001, Name = "Guest" })).toBe(2)
			t.expect(actions.CombatantOf(bot(3))).toBe(3)
			t.expect(actions.CombatantOf(bot(1))).toBeNil() -- a player's combatant is not a bot
			t.expect(actions.CombatantOf(fakePlayer(5, "Lobby"))).toBeNil()
			t.expect(actions.CombatantOf("nobody")).toBeNil()
		end)

		t.it("FeetOf is the feet with the body's yaw; BesideOf is 2.5 studs behind, facing the same way", function()
			local feet = actions.FeetOf(guest) :: CFrame
			t.expect(near(feet.Position, Vector3.new(50, 10, 0))).toBe(true)
			local beside = actions.BesideOf(guest) :: CFrame
			t.expect(near(beside.Position, feet.Position - feet.LookVector * 2.5)).toBe(true)
			t.expect(beside.LookVector:Dot(feet.LookVector)).toBeCloseTo(1, 1e-4)
			t.expect(actions.FeetOf(fakePlayer(5, "Lobby"))).toBeNil()
		end)

		t.it("spreads a group in rows and keeps spots on this side of a wall", function()
			local feet = actions.FeetOf(liam) :: CFrame
			local spots: { Vector3 } = {}
			for index = 1, 7 do
				table.insert(spots, (actions.BesideOf(liam, index, 7) :: CFrame).Position)
			end
			for a = 1, #spots do
				for b = a + 1, #spots do
					t.expect((spots[a] - spots[b]).Magnitude).toBeGreaterThan(3)
				end
				t.expect((spots[a] - feet.Position):Dot(feet.LookVector)).toBeLessThan(-2)
			end
			world.Block = 1
			local blocked = actions.BesideOf(liam) :: CFrame
			t.expect((blocked.Position - feet.Position).Magnitude).toBeLessThan(1)
		end)
	end)

	t.describe("Teleport", function()
		t.it("follows the recipe and lands the feet on the destination", function()
			world.Jumping[2] = true
			world.Specials[2] = "TidalSlam"
			rootOf(2).AssemblyLinearVelocity = Vector3.new(30, 0, 0)
			local destination = CFrame.new(10, 20, 30) * CFrame.Angles(0, math.rad(45), 0)
			local ok, why = actions.Teleport(guest, destination)
			t.expect(ok).toBe(true)
			t.expect(why).toBeNil()
			local log = world.Log
			local jump = indexOf(log, "CancelJump 2") :: number
			local special = indexOf(log, "CancelSpecial 2") :: number
			local grace = indexOf(log, "Grace 2 1.50") :: number
			local stream = indexOf(log, "Stream Guest 10.0,20.0,30.0") :: number
			t.expect(jump).never.toBeNil()
			t.expect(special).never.toBeNil()
			t.expect(grace).never.toBeNil()
			t.expect(stream).never.toBeNil()
			t.expect(jump < grace and special < grace and grace < stream).toBe(true)
			local root = rootOf(2)
			t.expect(near(root.Position, Vector3.new(10, 20 + FEET, 30))).toBe(true)
			t.expect(root.CFrame.LookVector:Dot(destination.LookVector)).toBeCloseTo(1, 1e-4)
			t.expect(near(root.AssemblyLinearVelocity, Vector3.zero)).toBe(true)
		end)

		t.it("keeps the body upright and never streams for bots", function()
			local tilted = CFrame.new(0, 5, 0) * CFrame.Angles(math.rad(40), math.rad(30), math.rad(20))
			t.expect((actions.Teleport(bot(3), tilted))).toBe(true)
			t.expect(rootOf(3).CFrame.UpVector:Dot(Vector3.yAxis)).toBeCloseTo(1, 1e-4)
			t.expect(indexOf(world.Log, "Stream")).toBeNil()
		end)

		t.it("gives bots the players' grace plus a settle exemption that ends by itself", function()
			t.expect((actions.Teleport(bot(3), CFrame.new(5, 10, 5)))).toBe(true)
			t.expect(indexOf(world.Log, "Grace 3 1.50")).never.toBeNil()
			t.expect(world.Exempt[3]).toBe(true)
			t.expect(indexOf(world.Log, "Exempt 3 true AdminSettle")).never.toBeNil()
			-- Players keep the grace recipe only (their pull-back still protects the server).
			t.expect((actions.Teleport(guest, CFrame.new(0, 10, 0)))).toBe(true)
			t.expect(indexOf(world.Log, "Grace 2 1.50")).never.toBeNil()
			t.expect(indexOf(world.Log, "Exempt 2")).toBeNil()
			-- The latest settle wins: an earlier one's callback leaves a newer one running.
			t.expect((actions.Teleport(bot(3), CFrame.new(6, 10, 5)))).toBe(true)
			t.expect(#world.Delayed).toBe(2)
			world.Delayed[1]()
			t.expect(world.Exempt[3]).toBe(true)
			world.Delayed[2]()
			t.expect(world.Exempt[3]).toBeNil()
			t.expect(indexOf(world.Log, "Exempt 3 false AdminSettle")).never.toBeNil()
		end)

		t.it("refuses lobby players, splatted players and bad destinations", function()
			local ok, why = actions.Teleport(fakePlayer(5, "Lobby"), CFrame.new())
			t.expect(ok).toBe(false)
			t.expect(why).toBe("Lobby isn't in the round")
			world.States[2] = Id.Dead
			ok, why = actions.Teleport(guest, CFrame.new())
			t.expect(ok).toBe(false)
			t.expect(why).toBe("Guest is splatted")
			ok, why = actions.Teleport(liam, CFrame.new(0 / 0, 0, 0))
			t.expect(ok).toBe(false)
			t.expect(why).toBe("Bad destination")
			t.expect(#world.Log).toBe(0)
		end)
	end)

	t.describe("fly", function()
		t.it("sets the attribute and the exemption, and hands back with grace", function()
			local ok = actions.SetFly(liam, true)
			t.expect(ok).toBe(true)
			t.expect(liam:GetAttribute(FLY)).toBe(true)
			t.expect(world.Exempt[1]).toBe(true)
			t.expect(actions.IsFlying(liam)).toBe(true)
			t.expect(indexOf(world.Log, "Exempt 1 true AdminFly")).never.toBeNil()
			t.expect((actions.SetFly(liam, true))).toBe(true) -- idempotent
			actions.SetFly(liam, false)
			t.expect(liam:GetAttribute(FLY)).toBeNil()
			t.expect(world.Exempt[1]).toBeNil()
			t.expect(actions.IsFlying(liam)).toBe(false)
			t.expect(world.Grace[1]).toBeCloseTo(HAND_BACK + 0.1, 1e-6) -- + the round trip
		end)

		t.it("refuses bots and players outside the round", function()
			local ok, why = actions.SetFly(bot(3), true)
			t.expect(ok).toBe(false)
			t.expect(why).toBe("Bot3 is a bot: bots can't fly")
			ok, why = actions.SetFly(fakePlayer(5, "Lobby"), true)
			t.expect(ok).toBe(false)
			t.expect(why).toBe("Lobby isn't in the round")
		end)

		t.it("ends on death, respawn, despawn and leaving the round", function()
			local characters = world.Services.CharacterService
			local function check(trigger: () -> ())
				actions.SetFly(liam, true)
				t.expect(actions.IsFlying(liam)).toBe(true)
				trigger()
				t.expect(actions.IsFlying(liam)).toBe(false)
				t.expect(liam:GetAttribute(FLY)).toBeNil()
				t.expect(world.Exempt[1]).toBeNil()
				world.States[1] = Id.KidGround
			end
			check(function()
				characters:SetState(1, Id.Dead, "Splatted")
			end)
			check(function()
				characters.CharacterSpawned:Fire(world.Combatants[1], world.Models[1])
			end)
			check(function()
				characters.CharacterRemoving:Fire(world.Combatants[1], world.Models[1])
			end)
			check(function()
				world.Services.RotationService.DeployedChanged:Fire(liam, false)
			end)
			check(function()
				characters.CombatantRemoving:Fire(world.Combatants[1])
			end)
		end)
	end)

	t.describe("freeze", function()
		t.it("locks with AdminLocked + Motion and unfreezes to KidAir with HandBackGrace", function()
			world.Jumping[2] = true
			local ok = actions.Freeze(guest)
			t.expect(ok).toBe(true)
			local log = world.Log
			local check = indexOf(log, "CheckNow 2") :: number
			local lock = indexOf(log, "SetState 2 AdminLocked AdminFreeze") :: number
			local begin = indexOf(log, "MotionBegin C2") :: number
			t.expect(check).never.toBeNil()
			t.expect(lock).never.toBeNil()
			t.expect(begin).never.toBeNil()
			t.expect(check < lock and lock < begin).toBe(true)
			t.expect(indexOf(log, "CancelJump 2")).never.toBeNil()
			t.expect(rootOf(2).Anchored).toBe(true)
			t.expect(guest:GetAttribute(FROZEN)).toBe(true)
			t.expect(actions.IsFrozen(guest)).toBe(true)

			ok = actions.Unfreeze(guest)
			t.expect(ok).toBe(true)
			local finish = indexOf(log, "MotionEnd C2 0, 0, 0") :: number
			local air = indexOf(log, "SetState 2 KidAir AdminUnfreeze") :: number
			t.expect(finish).never.toBeNil()
			t.expect(air).never.toBeNil()
			t.expect(finish < air).toBe(true)
			t.expect(world.Grace[2]).toBeCloseTo(HAND_BACK, 1e-6)
			t.expect(world.Exempt[2]).toBeNil() -- no settle exemption for players
			t.expect(rootOf(2).Anchored).toBe(false)
			t.expect(guest:GetAttribute(FROZEN)).toBeNil()
			t.expect(actions.IsFrozen(guest)).toBe(false)
		end)

		t.it("freezes bots, refuses to unfreeze someone who isn't frozen", function()
			t.expect((actions.Freeze(bot(3)))).toBe(true)
			t.expect(world.States[3]).toBe(Id.AdminLocked)
			local ok, why = actions.Unfreeze(liam)
			t.expect(ok).toBe(false)
			t.expect(why).toBe("LiamBorn isn't frozen")
		end)

		t.it("unfreezing a bot grants HandBackGrace and the settle exemption", function()
			t.expect((actions.Freeze(bot(3)))).toBe(true)
			t.expect(world.Exempt[3]).toBeNil() -- frozen: AdminLocked itself is exempt (Locked profile)
			t.expect((actions.Unfreeze(bot(3)))).toBe(true)
			t.expect(world.States[3]).toBe(Id.KidAir)
			t.expect(world.Grace[3]).toBeCloseTo(HAND_BACK, 1e-6)
			t.expect(world.Exempt[3]).toBe(true)
			world.Delayed[#world.Delayed]()
			t.expect(world.Exempt[3]).toBeNil()
		end)

		t.it("stops fly first and blocks fly while frozen", function()
			actions.SetFly(liam, true)
			t.expect((actions.Freeze(liam))).toBe(true)
			t.expect(actions.IsFlying(liam)).toBe(false)
			t.expect(liam:GetAttribute(FLY)).toBeNil()
			local ok, why = actions.SetFly(liam, true)
			t.expect(ok).toBe(false)
			t.expect(why).toBe("LiamBorn is frozen")
		end)

		t.it("releases the body on death and when another system ends the lock", function()
			local characters = world.Services.CharacterService
			actions.Freeze(guest)
			characters:SetState(2, Id.Dead, "Splatted")
			t.expect(actions.IsFrozen(guest)).toBe(false)
			t.expect(rootOf(2).Anchored).toBe(false)
			t.expect(guest:GetAttribute(FROZEN)).toBeNil()
			t.expect(indexOf(world.Log, "SetState 2 KidAir")).toBeNil() -- no hand-back for the dead

			actions.Freeze(bot(3))
			characters:SetState(3, Id.KidGround, "Other")
			t.expect(actions.IsFrozen(bot(3))).toBe(false)
			t.expect(rootOf(3).Anchored).toBe(false)
		end)

		t.it("refuses a state that can't be locked (it reports instead of erroring)", function()
			world.States[2] = Id.Respawning
			local ok, why = actions.Freeze(guest)
			t.expect(ok).toBe(false)
			t.expect(why).toBe("Guest is splatted")
			world.States[2] = Id.SuperJumpTravel -- Cancel not reached by the fake: SetState refuses
			ok, why = actions.Freeze(guest)
			t.expect(ok).toBe(false)
			t.expect(why).toBe("Couldn't freeze Guest right now")
			t.expect(guest:GetAttribute(FROZEN)).toBeNil()
		end)

		t.it("freezes mid-roll and never uses SpecialLocked", function()
			world.States[2] = Id.DodgeRoll
			t.expect((actions.Freeze(guest))).toBe(true)
			t.expect(world.States[2]).toBe(Id.AdminLocked)
			t.expect(indexOf(world.Log, "SetState 2 SpecialLocked")).toBeNil()
			-- A special's own exit can't end the hold: AdminLocked only goes back to kid ground / air.
			t.expect(world.Services.CharacterService:SetState(2, Id.SpecialLocked, "TidalSlam")).toBe(false)
			t.expect(actions.IsFrozen(guest)).toBe(true)
		end)
	end)
end
