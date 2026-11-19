--!strict
--[[
	SquidMovement — the squid-form locomotion states for MovementCore (Reference/INKWAVE_Movement.md
	§4, §6, §7, §13.3), next to KidMovement's kid states:

	  SquidDry           grounded on neutral ground: DrySquid profile (11.6), jump 33.6
	  SquidSwimming      grounded on own ink: Swim profile (47.2), swim jump 37.6 (submerged)
	  SquidEnemyInk      grounded on enemy ink: DrySquid profile with the enemy-ink caps (7.6), jump x0.72
	  SquidAir           airborne: keeps max(SquidMinTargetSpeed, current speed) and steers at
	                     SquidAccel (the "dolphin jump": a swim jump keeps its speed through the air)
	  SquidWallSwimming  attached to an own-inked wall: WallSwim climb model, no gravity, no jump

	The classifier runs AFTER the move with the ink relation sampled at the new ground-probe hit
	(GAMEPLAY Q7): landing in own ink is swimming in that very step, a swim jump is not.
	(admin dashboard 2026-10-14) StepInput.SpeedScale (admin speed) scales the dry / swim / enemy-ink top speeds
	(GroundModel.StepGround), the air minimum target (air accel / decel x max(1, scale)) and the wall climb / side speed
	(WallSwim.StepClimb); nil = unchanged.
	Owner: Chat 06.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local GroundModel = require(script.Parent.GroundModel)
local Types = require(script.Parent.MovementTypes)
local WallSwim = require(script.Parent.WallSwim)

type Motor = Types.Motor
type StepInput = Types.StepInput
type StateHandler = Types.StateHandler
type StateId = Types.StateId

local Id = CharacterState.Id
local MOVEMENT = PlayerConfig.Movement
local DRY: GroundModel.GroundProfile = MOVEMENT.DrySquid
local SWIM: GroundModel.GroundProfile = MOVEMENT.Swim
local AIR = MOVEMENT.Air
local ENEMY = PlayerConfig.EnemyInk

local SquidMovement = {}

local function jumpVelocity(_motor: Motor): number?
	return MOVEMENT.JumpVelocity
end

SquidMovement.Handlers = {
	[Id.SquidDry] = {
		Gravity = true,
		Horizontal = function(motor: Motor, move: Vector3, input: StepInput, dt: number)
			GroundModel.StepGround(motor, move, DRY, DRY.TopSpeed, false, dt, GroundModel.SpeedScale(input))
		end,
		JumpVelocity = jumpVelocity,
	},
	[Id.SquidSwimming] = {
		Gravity = true,
		Horizontal = function(motor: Motor, move: Vector3, input: StepInput, dt: number)
			GroundModel.StepGround(motor, move, SWIM, SWIM.TopSpeed, false, dt, GroundModel.SpeedScale(input))
		end,
		JumpVelocity = function(_motor: Motor): number?
			return MOVEMENT.SwimJumpVelocity
		end,
	},
	[Id.SquidEnemyInk] = {
		Gravity = true,
		Horizontal = function(motor: Motor, move: Vector3, input: StepInput, dt: number)
			GroundModel.StepGround(motor, move, DRY, DRY.TopSpeed, true, dt, GroundModel.SpeedScale(input))
		end,
		JumpVelocity = function(_motor: Motor): number?
			return MOVEMENT.JumpVelocity * ENEMY.JumpMultiplier
		end,
	},
	[Id.SquidAir] = {
		Gravity = true,
		Horizontal = function(motor: Motor, move: Vector3, input: StepInput, dt: number)
			local velocity = motor.Velocity
			local speed = math.sqrt(velocity.X * velocity.X + velocity.Z * velocity.Z)
			-- (admin dashboard 2026-10-14) x the admin speed scale (accel / decel x max(1, scale))
			local scale = GroundModel.SpeedScale(input)
			local boost = math.max(1, scale)
			GroundModel.StepAir(
				motor,
				move,
				AIR.SquidAccel * boost,
				AIR.SquidDecel * boost,
				math.max(AIR.SquidMinTargetSpeed * scale, speed),
				dt
			)
		end,
		JumpVelocity = jumpVelocity, -- only reachable through coyote time
	},
	[Id.SquidWallSwimming] = {
		Gravity = false,
		Horizontal = WallSwim.StepClimb,
		JumpVelocity = function(_motor: Motor): number?
			return nil -- no wall jumps (INKWAVE: jumping is blocked while climbing)
		end,
	},
} :: { [StateId]: StateHandler }

-- Squid locomotion state after the move.
function SquidMovement.Classify(motor: Motor): StateId
	if motor.Climbing then
		return Id.SquidWallSwimming
	end
	if motor.Grounded then
		local relation = motor.GroundRelation
		if relation == "Friendly" then
			return Id.SquidSwimming
		elseif relation == "Hostile" then
			return Id.SquidEnemyInk
		end
		return Id.SquidDry
	end
	return Id.SquidAir
end

return SquidMovement
