--!strict
--[[
	FakeClient — a WeaponClient.Context stand-in for the Chat 12 archetype specs (Edit mode, no
	services): a controllable clock, predicted ink, CharacterState, emerge delay, aim solution, move
	input, dodge roll starter and a recording renderer.

		local h = FakeClient.new(ArchetypeModule, "InkAK" | definition, overrides?)   -- a WeaponConfig id or
			-- a definition table (Support/ArchetypeFixtures: weapons that left WeaponConfig)
		FakeClient.Run(h, seconds, dt?) -> { ShotSpec }     -- 60 Hz frames by default
		h.Weapon:BeginPrimary() / :EndPrimary() / :HandleJumpPressed()
		h.Renderer.Spawned / .Bursts / .Beams / .Lasers / .Impacts / .Explosions (Ink RPG fireballs)
	Owner: Chat 12.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)

local FakeClient = {}

FakeClient.FRAME = 1 / 60
FakeClient.COMBATANT = 5

export type Harness = {
	Now: number,
	Ink: number,
	State: number,
	EmergedAt: number,
	Locked: boolean,
	Seq: number,
	ActionSeq: number,
	DodgeSeq: number,
	EmptyClicks: number,
	Move: Vector3,
	Feet: Vector3,
	Aim: { Origin: Vector3, Direction: Vector3, AimPoint: Vector3 }?,
	RollResult: boolean,
	RollCalls: { { Direction: Vector3, Distance: number, Duration: number } },
	Cues: { { Cue: string, Position: Vector3? } },
	LocalImpacts: { any },
	Renderer: any,
	Context: any,
	Weapon: any,
}

local function newRenderer(): any
	local renderer = {
		Spawned = {},
		Impacts = {},
		Bursts = {},
		Beams = {},
		Lasers = {},
		Explosions = {},
	}
	function renderer.Spawn(self: any, kind: string, origin: Vector3, velocity: Vector3, data: any): number
		table.insert(self.Spawned, { Kind = kind, Origin = origin, Velocity = velocity, Data = data or {} })
		return #self.Spawned
	end
	function renderer.PlayImpact(self: any, position: Vector3, normal: Vector3, color: Color3, size: number)
		table.insert(self.Impacts, { Position = position, Normal = normal, Color = color, Size = size })
	end
	function renderer.PlayBurst(self: any, position: Vector3, color: Color3, radius: number)
		table.insert(self.Bursts, { Position = position, Color = color, Radius = radius })
	end
	function renderer.PlayExplosion(self: any, position: Vector3, color: Color3, radius: number)
		table.insert(self.Explosions, { Position = position, Color = color, Radius = radius })
	end
	function renderer.PlayBeam(self: any, from: Vector3, to: Vector3, color: Color3, width: number)
		table.insert(self.Beams, { From = from, To = to, Color = color, Width = width })
	end
	function renderer.SetLaser(self: any, key: string, provider: any, color: Color3?, ttl: number?)
		self.Lasers[key] = if provider ~= nil then { Provider = provider, Color = color, Ttl = ttl } else nil
	end
	return renderer
end

function FakeClient.new(module: any, weapon: string | { [string]: any }, overrides: { [string]: any }?): Harness
	local harness: Harness = {
		Now = 100,
		Ink = 100,
		State = CharacterState.Id.KidGround,
		EmergedAt = 0,
		Locked = false,
		Seq = 0,
		ActionSeq = 0,
		DodgeSeq = 0,
		EmptyClicks = 0,
		Move = Vector3.zero,
		Feet = Vector3.new(0, 0, 0),
		Aim = {
			Origin = Vector3.new(1, 4.2, -2),
			Direction = Vector3.new(0, 0, -1),
			AimPoint = Vector3.new(1, 4.2, -40),
		},
		RollResult = true,
		RollCalls = {},
		Cues = {},
		LocalImpacts = {},
		Renderer = newRenderer(),
		Context = nil,
		Weapon = nil,
	}
	local context = {
		Now = function(): number
			return harness.Now
		end,
		GetCombatantId = function(): number?
			return FakeClient.COMBATANT
		end,
		NextSeq = function(): number
			harness.Seq += 1
			return harness.Seq
		end,
		NextActionSeq = function(): number
			harness.ActionSeq += 1
			return harness.ActionSeq
		end,
		GetState = function(): number
			return harness.State
		end,
		IsMovementReady = function(): boolean
			return CharacterState.GetInfo(harness.State).CanFire
				and not harness.Locked
				and harness.Now - harness.EmergedAt >= PlayerConfig.Movement.EmergeDelay
		end,
		GetInk = function(): number
			return harness.Ink
		end,
		SpendInk = function(amount: number)
			harness.Ink -= amount
		end,
		IsControlsLocked = function(): boolean
			return harness.Locked
		end,
		GetAimSolution = function()
			return harness.Aim
		end,
		GetCrosshairTarget = function(): number?
			return nil
		end,
		GetInkColor = function(): Color3
			return Color3.new(1, 0, 1)
		end,
		GetHitTargets = function()
			return {}
		end,
		Renderer = harness.Renderer,
		OnEmptyClick = function()
			harness.EmptyClicks += 1
		end,
		GetFeet = function(): Vector3?
			return harness.Feet
		end,
		GetMoveInput = function(): Vector3
			return harness.Move
		end,
		NextDodgeSeq = function(): number
			harness.DodgeSeq += 1
			return harness.DodgeSeq
		end,
		StartDodgeRoll = function(direction: Vector3, distance: number, duration: number): boolean
			table.insert(harness.RollCalls, { Direction = direction, Distance = distance, Duration = duration })
			return harness.RollResult
		end,
		PlayCue = function(cue: string, position: Vector3?)
			table.insert(harness.Cues, { Cue = cue, Position = position })
		end,
		OnLocalImpact = function(impact: any)
			table.insert(harness.LocalImpacts, impact)
		end,
	}
	if overrides ~= nil then
		for key, value in overrides do
			(context :: any)[key] = value
		end
	end
	harness.Context = context
	local definition = if type(weapon) == "table" then weapon else WeaponData.Require(weapon)
	local client = module.new(definition, context :: any)
	client:Equip()
	harness.Weapon = client
	return harness
end

-- Advances one frame and returns the shots that left.
function FakeClient.Step(harness: Harness, dt: number?): { any }
	local step = dt or FakeClient.FRAME
	harness.Now += step
	return harness.Weapon:Predict(step)
end

-- Advances `seconds` in frames of `dt` (default 60 Hz) and returns every shot.
function FakeClient.Run(harness: Harness, seconds: number, dt: number?): { any }
	local step = dt or FakeClient.FRAME
	local shots = {}
	local frames = math.floor(seconds / step + 1e-9)
	for _ = 1, frames do
		for _, shot in FakeClient.Step(harness, step) do
			table.insert(shots, shot)
		end
	end
	return shots
end

return FakeClient
