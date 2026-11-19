--!strict
--[[
	FakeWorld — a scriptable SuperJumpModel.Environment for the SuperJump unit specs: combatants with
	teams, states (CharacterState.CanTransition enforced, StateChanged delivered synchronously like
	CharacterService), feet positions, a controllable clock, a probe result, and logs of every effect
	(poses, scripted begin/end, paint, grace, events).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local NetTypes = require(ReplicatedStorage.Shared.Types.Net)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)

local SuperJumpFolder = ServerScriptService.Server.Services.SuperJumpService
local SuperJumpModel = require(SuperJumpFolder.SuperJumpModel)

type SuperJumpEvent = NetTypes.SuperJumpEvent

export type FakeCombatant = {
	Id: number,
	TeamId: number,
	State: number,
	Feet: Vector3?,
	Yaw: number,
	Modifiers: { [string]: number },
}

export type Pose = { Feet: Vector3, Velocity: Vector3, Yaw: number, Collide: boolean, Time: number }
export type Ended = { Feet: Vector3?, Velocity: Vector3, Time: number }
export type EventEntry = { Event: SuperJumpEvent, OnlyTo: number? }

export type World = {
	Env: SuperJumpModel.Environment,
	Model: SuperJumpModel.Model,
	Landed: { { Id: number, Position: Vector3 } },
	Time: number,
	Combatants: { [number]: FakeCombatant },
	Events: { EventEntry },
	Poses: { [number]: { Pose } },
	Begun: { [number]: number },
	Ended: { [number]: { Ended } },
	Paints: { { Id: number, Center: Vector3, Radius: number } },
	WeaponResets: { number },
	Graces: { { Id: number, Seconds: number } },
	StateLog: { { Id: number, State: number, Reason: string } },
	SpawnPoints: { [number]: Vector3 }, -- by TeamId
	Ground: { Hit: boolean, Y: number, NormalY: number, Clear: boolean },
	ControlsLocked: boolean,
	PlansAllowed: boolean,
	NoBody: { [number]: boolean }, -- BeginScripted fails for these
	Add: (self: World, id: number, teamId: number, state: number, feet: Vector3?) -> FakeCombatant,
	Remove: (self: World, id: number) -> (),
	Advance: (self: World, seconds: number, step: number?) -> (),
	ForceState: (self: World, id: number, state: number) -> boolean,
	EventsOf: (self: World, id: number, phase: string?) -> { EventEntry },
	LastPose: (self: World, id: number) -> Pose?,
}

local FakeWorld = {}

function FakeWorld.new(): World
	local world: World
	local env: SuperJumpModel.Environment = {
		Now = function(): number
			return world.Time
		end,
		GetCombatant = function(id: number): any
			local c = world.Combatants[id]
			if c == nil then
				return nil
			end
			return {
				Id = c.Id,
				Kind = "Bot",
				Player = nil,
				Name = "Fake" .. c.Id,
				DisplayName = "Fake" .. c.Id,
				TeamId = c.TeamId,
				PaintOwnerId = c.TeamId,
				Character = nil,
				Record = nil,
			}
		end,
		GetCombatants = function(): { any }
			local ids = {}
			for id in world.Combatants do
				table.insert(ids, id)
			end
			table.sort(ids)
			local list = {}
			for _, id in ids do
				table.insert(list, (world.Env.GetCombatant(id)))
			end
			return list
		end,
		GetState = function(id: number): number
			local c = world.Combatants[id]
			return if c then c.State else CharacterState.Id.None
		end,
		SetState = function(id: number, state: number, reason: string): boolean
			local c = world.Combatants[id]
			if c == nil then
				return false
			end
			if c.State == state then
				return true
			end
			if not CharacterState.CanTransition(c.State, state) then
				return false
			end
			c.State = state
			if state == CharacterState.Id.Dead or state == CharacterState.Id.None then
				table.clear(c.Modifiers)
			end
			table.insert(world.StateLog, { Id = id, State = state, Reason = reason })
			world.Model:OnStateChanged(id, state) -- CharacterService.StateChanged is synchronous
			return true
		end,
		AddModifier = function(id: number, name: string, duration: number)
			local c = world.Combatants[id]
			if c ~= nil then
				c.Modifiers[name] = duration
			end
		end,
		RemoveModifier = function(id: number, name: string)
			local c = world.Combatants[id]
			if c ~= nil then
				c.Modifiers[name] = nil
			end
		end,
		GetFeet = function(id: number): Vector3?
			local c = world.Combatants[id]
			return if c then c.Feet else nil
		end,
		GetYaw = function(id: number): number?
			local c = world.Combatants[id]
			return if c then c.Yaw else nil
		end,
		AreTeammates = function(a: number, b: number): boolean
			local ca, cb = world.Combatants[a], world.Combatants[b]
			return ca ~= nil and cb ~= nil and ca.TeamId ~= 0 and ca.TeamId == cb.TeamId
		end,
		GetSpawnPoint = function(id: number): Vector3?
			local c = world.Combatants[id]
			return if c then world.SpawnPoints[c.TeamId] else nil
		end,
		ProbeGround = function(origin: Vector3, length: number): any
			local ground = world.Ground
			if not ground.Hit or origin.Y - ground.Y > length or origin.Y < ground.Y then
				return nil
			end
			local normal = Vector3.new(math.sqrt(math.max(0, 1 - ground.NormalY * ground.NormalY)), ground.NormalY, 0)
			return { Position = Vector3.new(origin.X, ground.Y, origin.Z), Normal = normal }
		end,
		IsSpotClear = function(_center: Vector3, _radius: number): boolean
			return world.Ground.Clear
		end,
		IsControlsLocked = function(): boolean
			return world.ControlsLocked
		end,
		AllowsRespawnPlans = function(): boolean
			return world.PlansAllowed
		end,
		BeginScripted = function(id: number): boolean
			if world.NoBody[id] or world.Combatants[id] == nil then
				return false
			end
			world.Begun[id] = (world.Begun[id] or 0) + 1
			return true
		end,
		Pose = function(id: number, feet: Vector3, velocity: Vector3, yaw: number, collide: boolean)
			local list = world.Poses[id]
			if list == nil then
				list = {}
				world.Poses[id] = list
			end
			table.insert(list, { Feet = feet, Velocity = velocity, Yaw = yaw, Collide = collide, Time = world.Time })
			local c = world.Combatants[id]
			if c ~= nil then
				c.Feet = feet
			end
		end,
		EndScripted = function(id: number, feet: Vector3?, velocity: Vector3, _yaw: number?)
			local list = world.Ended[id]
			if list == nil then
				list = {}
				world.Ended[id] = list
			end
			table.insert(list, { Feet = feet, Velocity = velocity, Time = world.Time })
			local c = world.Combatants[id]
			if c ~= nil and feet ~= nil then
				c.Feet = feet
			end
		end,
		Paint = function(id: number, center: Vector3, radius: number)
			table.insert(world.Paints, { Id = id, Center = center, Radius = radius })
		end,
		ResetWeapon = function(id: number)
			table.insert(world.WeaponResets, id)
		end,
		GrantGrace = function(id: number, seconds: number)
			table.insert(world.Graces, { Id = id, Seconds = seconds })
		end,
		Emit = function(event: SuperJumpEvent, onlyTo: number?)
			table.insert(world.Events, { Event = event, OnlyTo = onlyTo })
		end,
	}

	local landedSignal = Signal.new()
	local eventSignal = Signal.new()
	world = {
		Env = env,
		Model = nil :: any,
		Landed = {},
		Time = 100,
		Combatants = {},
		Events = {},
		Poses = {},
		Begun = {},
		Ended = {},
		Paints = {},
		WeaponResets = {},
		Graces = {},
		StateLog = {},
		SpawnPoints = { [1] = Vector3.new(0, 1, -84), [2] = Vector3.new(0, 1, 84) },
		Ground = { Hit = true, Y = 0, NormalY = 1, Clear = true },
		ControlsLocked = false,
		PlansAllowed = false,
		NoBody = {},
		Add = function(self: World, id: number, teamId: number, state: number, feet: Vector3?): FakeCombatant
			local c: FakeCombatant = { Id = id, TeamId = teamId, State = state, Feet = feet, Yaw = 0, Modifiers = {} }
			self.Combatants[id] = c
			return c
		end,
		Remove = function(self: World, id: number)
			self.Model:OnCombatantRemoving(id)
			self.Combatants[id] = nil
		end,
		Advance = function(self: World, seconds: number, step: number?)
			local dt = step or 1 / 60
			local target = self.Time + seconds
			while self.Time < target - 1e-9 do
				self.Time = math.min(target, self.Time + dt)
				self.Model:Step()
			end
		end,
		ForceState = function(self: World, id: number, state: number): boolean
			return self.Env.SetState(id, state, "Test")
		end,
		EventsOf = function(self: World, id: number, phase: string?): { EventEntry }
			local found = {}
			for _, entry in self.Events do
				if entry.Event.CombatantId == id and (phase == nil or entry.Event.Phase == phase) then
					table.insert(found, entry)
				end
			end
			return found
		end,
		LastPose = function(self: World, id: number): Pose?
			local list = self.Poses[id]
			return if list then list[#list] else nil
		end,
	}
	landedSignal:Connect(function(id: number, position: Vector3)
		table.insert(world.Landed, { Id = id, Position = position })
	end)
	world.Model = SuperJumpModel.new(env, { Landed = landedSignal :: any, JumpEvent = eventSignal :: any })
	return world
end

return FakeWorld
