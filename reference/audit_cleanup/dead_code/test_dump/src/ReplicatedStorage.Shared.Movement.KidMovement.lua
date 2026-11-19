--!strict
--[[
	KidMovement — the kid-form locomotion states for MovementCore (Reference/INKWAVE_Movement.md
	§3.1-§3.5, §3.9, §13.3): KidGround (run profile, weapon move speed, hard-landing slowdown),
	KidEnemyInk (enemy-ink caps, x0.72 jump) and KidAir (air steering with a minimum target speed).

	Squid states live in their own module (Chat 06) and are merged into MovementCore's handler table
	next to these; nothing here needs to change for them.
	(admin dashboard 2026-10-14) StepInput.SpeedScale (admin speed) scales the ground top speed (weapon or run) in
	GroundModel.StepGround and the air steering target here (air accel / decel x max(1, scale)); nil = unchanged.
	Owner: Chat 03.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local GroundModel = require(script.Parent.GroundModel)
local Types = require(script.Parent.MovementTypes)

type Motor = Types.Motor
type StepInput = Types.StepInput
type StateHandler = Types.StateHandler
type StateId = Types.StateId

local Id = CharacterState.Id
local MOVEMENT = PlayerConfig.Movement
local RUN: GroundModel.GroundProfile = MOVEMENT.Run
local AIR = MOVEMENT.Air
local HARD = MOVEMENT.HardLanding
local ENEMY = PlayerConfig.EnemyInk

local KidMovement = {}

-- Kid top speed: the weapon's move speed (or the run speed), slowed by a hard landing.
function KidMovement.TopSpeed(motor: Motor, input: StepInput): number
	local top = input.MoveSpeed or RUN.TopSpeed
	if motor.HardLand > 0 then
		top *= 1 - HARD.SlowFactor * motor.HardLand
	end
	return top
end

local function jumpVelocity(_motor: Motor): number?
	return MOVEMENT.JumpVelocity
end

KidMovement.Handlers = {
	[Id.KidGround] = {
		Gravity = true,
		Horizontal = function(motor: Motor, move: Vector3, input: StepInput, dt: number)
			GroundModel.StepGround(motor, move, RUN, KidMovement.TopSpeed(motor, input), false, dt, GroundModel.SpeedScale(input))
		end,
		JumpVelocity = jumpVelocity,
	},
	[Id.KidEnemyInk] = {
		Gravity = true,
		Horizontal = function(motor: Motor, move: Vector3, input: StepInput, dt: number)
			GroundModel.StepGround(motor, move, RUN, KidMovement.TopSpeed(motor, input), true, dt, GroundModel.SpeedScale(input))
		end,
		JumpVelocity = function(_motor: Motor): number?
			return MOVEMENT.JumpVelocity * ENEMY.JumpMultiplier
		end,
	},
	[Id.KidAir] = {
		Gravity = true,
		Horizontal = function(motor: Motor, move: Vector3, input: StepInput, dt: number)
			-- You can always steer at KidMinTargetSpeed in the air, even while charging (INKWAVE §3.2).
			-- (admin dashboard 2026-10-14) x the admin speed scale (accel / decel x max(1, scale))
			local scale = GroundModel.SpeedScale(input)
			local boost = math.max(1, scale)
			local target = math.max(input.MoveSpeed or RUN.TopSpeed, AIR.KidMinTargetSpeed) * scale
			GroundModel.StepAir(motor, move, AIR.KidAccel * boost, AIR.KidDecel * boost, target, dt)
		end,
		JumpVelocity = jumpVelocity, -- only reachable through coyote time
	},
} :: { [StateId]: StateHandler }

-- Kid locomotion state after the move (Q7: ink relation sampled after the step, not before).
function KidMovement.Classify(motor: Motor): StateId
	if motor.Grounded then
		return if motor.GroundRelation == "Hostile" then Id.KidEnemyInk else Id.KidGround
	end
	return Id.KidAir
end

return KidMovement
