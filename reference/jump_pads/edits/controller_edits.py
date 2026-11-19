# Edits for StarterPlayer.StarterPlayerScripts.Client.Controllers.MovementController (jump pads 2026-10-09).
EDITS = [
(
"""unchanged) go up / down / faster, squid form is blocked and the state stays KidAir. IsFlying().
	Owner: Chat 03""",
"""unchanged) go up / down / faster, squid form is blocked and the state stays KidAir. IsFlying().
	Jump pads (2026-10-09): a step that starts grounded on a map jump pad (Shared/Movement/JumpPads: the
	ground probe's part is in <map>.Interactables.JumpBoost or tagged JumpPad) launches the character
	straight up through MovementCore.ApplyImpulse in that same step (feet apex JumpPadConfig.LaunchHeight
	above the pad top, run momentum kept), suppresses the hard landing and fires Jumped(false). Not while
	controls are locked, passive or flying; JumpPadConfig.Cooldown between launches. The server sanctions
	the arc (MovementValidationService). DevBridge "State" carries PadLaunches.
	Owner: Chat 03"""),
(
"""local MovementEnvironment = require(ReplicatedStorage.Shared.Movement.MovementEnvironment)
""",
"""local MovementEnvironment = require(ReplicatedStorage.Shared.Movement.MovementEnvironment)
local JumpPads = require(ReplicatedStorage.Shared.Movement.JumpPads)
"""),
(
"""local flyInput: CharacterDriver.FlyInput = { Move = Vector3.zero, Fast = false, AimYaw = nil }
""",
"""local flyInput: CharacterDriver.FlyInput = { Move = Vector3.zero, Fast = false, AimYaw = nil }

-- Jump pads (2026-10-09): the next launch allowed at (os.clock), and the launches this session (DevBridge).
local pad = { ReadyAt = -math.huge, Launches = 0 }
"""),
(
"""local lastTraced = ""
""",
"""-- Jump pads (2026-10-09): grounded on a pad at the start of the step -> launched in this very step (the
-- impulse is applied at the start of the core step: it leaves the ground at once, no coyote jump).
local function tryPadLaunch(current: CharacterDriver.Driver, now: number)
	local motor = current.Motor
	if current.Passive or not motor.Grounded or now < pad.ReadyAt then
		return
	end
	local ground = motor.GroundInstance
	if ground == nil or not JumpPads.IsPad(ground) then
		return
	end
	local launch = JumpPads.Describe(ground :: BasePart).Velocity
	pad.ReadyAt = now + JumpPads.Config.Cooldown
	pad.Launches += 1
	-- The take-off replaces the vertical velocity (ground following may hold a small one); the run momentum stays.
	MovementCore.ApplyImpulse(motor, Vector3.new(launch.X, launch.Y - motor.Velocity.Y, launch.Z))
	if JumpPads.Config.SuppressHardLanding then
		motor.SuppressHardLanding = true
	end
	MovementController.Jumped:Fire(false)
end

local lastTraced = ""
"""),
(
"""		driverInput.Squid = wantSquid

		events = current:Step(dt, driverInput)""",
"""		driverInput.Squid = wantSquid

		if not locked then
			tryPadLaunch(current, now)
		end
		events = current:Step(dt, driverInput)"""),
(
"""		Flying = current ~= nil and current.Flying, -- the last step was a fly step
	}""",
"""		Flying = current ~= nil and current.Flying, -- the last step was a fly step
		PadLaunches = pad.Launches, -- (jump pads 2026-10-09) launches this session
	}"""),
]
