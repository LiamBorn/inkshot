--!strict
--[[
	SlideConfig — the GameplayNew Slide (C / LB / SLIDE; reference/gameplay_new/PLAN.md D8, 2026-10-14).

	A kid on the ground that is moving slides: Duration seconds that start at PeakScale x the run top speed and
	decay back to it (Shared/Movement/Slide.SpeedScale), along the move input. The camera dips CameraDip studs, the
	screen gets a short speed-line burst and the feet kick up a little of the player's ink. Squid input, a jump,
	leaving the ground or death end it early; firing is allowed while sliding. Cooldown from one start to the next.
	The server (MovementValidationService, RequestSlide) grants the burst's speed envelope (MovementValidator.GrantSlide)
	with its own cooldown, so the movement checks never flag it.

	Rollback: the attribute Enabled on this ModuleScript (false = no slide starts, the server grants none; nil = the
	Enabled value below). Read live by Slide.IsEnabled on both sides.
	Owner: slide session (GameplayNew build, 2026-10-14; reference/gameplay_new_live/slide/CHANGES.md).
]]

local Immutable = require(script.Parent.Parent.Core.Immutable)

export type SlideConfig = {
	Enabled: boolean,
	Duration: number,
	PeakScale: number,
	DecayPower: number,
	Cooldown: number,
	MinMoveInput: number,
	AllowOnEnemyInk: boolean,
	Steer: boolean,
	FallbackKey: Enum.KeyCode,
	CameraDip: number,
	DipIn: number,
	DipOut: number,
	Server: { Cooldown: number, LagSlack: number },
	Fx: { SpeedLineBurst: number, InkKick: boolean, InkKickScale: number },
	Pose: { Crouch: number, Lean: number, Rate: number },
}

local config: SlideConfig = {
	-- The default when the module has no Enabled attribute (the attribute always wins).
	Enabled = true,

	-- The burst: Duration seconds from PeakScale x the run top speed (PlayerConfig Movement.Run.TopSpeed 26.4 -> 42.24 since
	-- 2026-11-05; 24 -> 38.4 before;
	-- studs/s) back to the run speed: scale = 1 + (PeakScale - 1) * (1 - t / Duration) ^ DecayPower (1 = linear).
	Duration = 0.45,
	PeakScale = 1.6,
	DecayPower = 1,
	-- Seconds from one slide's start to the next one (the HUD's C cap cools down this long).
	Cooldown = 1.6,
	-- A slide needs the move input at least this long (0..1 stick / WASD); it slides along it.
	MinMoveInput = 0.2,
	-- false: no slide on enemy ink, and running onto it ends one (the enemy-ink slowdown stays a penalty).
	AllowOnEnemyInk = false,
	-- true: the move input steers the slide (the run turn rate); pulling back against it ends the slide.
	Steer = true,
	-- The key MovementController binds itself only while InputController.SlidePressed does not exist yet.
	FallbackKey = Enum.KeyCode.C,

	-- The camera dips this many studs (CameraController:SetSubjectFeetOffset), easing down over DipIn seconds and
	-- back up over DipOut after the slide (the camera's own pivot springs smooth it further).
	CameraDip = 1,
	DipIn = 0.08,
	DipOut = 0.25,

	-- Server side (MovementValidationService RequestSlide -> MovementValidator.GrantSlide).
	Server = {
		-- Seconds between granted slides (the client's Cooldown minus the request jitter).
		Cooldown = 1.3,
		-- The grant lasts Duration + PlayerConfig Movement.Validation.SpeedWindow + this (the replicated motion
		-- trails the request a little; the speed windows look back SpeedWindow).
		LagSlack = 0.3,
	},

	-- FXController (local player only): the speed-line burst's strength (SpeedLines:Burst; the squid whoosh is 0.4),
	-- and an ink kick at the feet in the player's ink (the JumpSplash recipe at this scale).
	Fx = {
		SpeedLineBurst = 0.6,
		InkKick = true,
		InkKickScale = 0.8,
	},

	-- PuppetAnimator "Slide" { Active }: the low skid while sliding (the local player's own puppet): the legs stop
	-- striding, Crouch (0..1 of the landing crouch's pelvis drop) bends the knees, Lean (radians, < 0 = back) tilts
	-- the body; Rate blends it in and out (per second).
	Pose = {
		Crouch = 1,
		Lean = -0.12,
		Rate = 18,
	},
}

-- (2026-11-03, weapon balance; reference/weapon_balance) Shared.Config.BalanceConfig overrides the numbers above while
-- this module loads: one file for every weapon and ability. Its attribute Enabled = false restores these numbers.
local balanceConfig = if script.Parent ~= nil then script.Parent:FindFirstChild("BalanceConfig") else nil
local balanceApply = if balanceConfig ~= nil then balanceConfig:FindFirstChild("Apply") else nil
if balanceApply ~= nil then -- (a copy of this module outside the Config folder keeps its own numbers)
	(require :: any)(balanceApply).apply("SlideConfig", config)
end
return Immutable.deepFreeze(config)
