--!strict
--[[
	Slide — the GameplayNew Slide's rules (C / LB / SLIDE; reference/gameplay_new/PLAN.md D8, 2026-10-14), pure: the
	client (MovementController) and the server (MovementValidationService) decide with the same numbers
	(Shared/Config/SlideConfig), and Tests/Movement/Slide.spec drives them without a character.

	  * WhyNotStart(facts): nil when a slide may start: enabled, a live driven character, kid form, on the ground (not
	    on enemy ink unless AllowOnEnemyInk), moving (move input >= MinMoveInput), controls free, no dodge roll, no
	    squid input, not admin-flying, no server-owned state, no slide running and the cooldown over. Else the reason.
	  * SpeedScale(elapsed): the run top speed's multiplier while it runs: PeakScale at the start, back to 1 at
	    Duration (1 + (PeakScale - 1) * (1 - t / Duration) ^ DecayPower); 1 outside. StartVelocity: the speed it
	    starts with along the move input.
	  * WhyEnd(facts): nil while it goes on, else why it stops: squid input, a jump, the air (off a ledge), enemy ink,
	    a dodge roll, locked controls, a server-owned state (death, super jump, specials), admin fly, pulling back
	    against it, or Duration. Firing never ends it.
	  * StepDip(dip, active, dt): the camera dip (studs), easing to CameraDip while it runs and back to 0 after.
	  * Server: validateRequest (RequestSlide's payload: an empty table, Types/Net.ClientReady), WhyNotGrant (the
	    server state is a kid one and ServerCooldown has passed since the last grant), GrantSpeed / GrantSeconds (the
	    envelope MovementValidator.GrantSlide raises for the burst plus the replication lag).
	Rollback: IsEnabled() reads the attribute Enabled on the SlideConfig module (false = off on both sides).
	Owner: slide session (GameplayNew build, 2026-10-14; reference/gameplay_new_live/slide/CHANGES.md).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local SlideConfig = require(ReplicatedStorage.Shared.Config.SlideConfig)
local Schema = require(ReplicatedStorage.Shared.Networking.Schema)

local Id = CharacterState.Id
local CONFIG = SlideConfig
local RUN_SPEED = PlayerConfig.Movement.Run.TopSpeed
local SPEED_WINDOW = PlayerConfig.Movement.Validation.SpeedWindow
local CONFIG_MODULE: Instance? = ReplicatedStorage.Shared.Config:FindFirstChild("SlideConfig")

export type StartFacts = {
	HasCharacter: boolean,
	Passive: boolean, -- the driver is passive (dead, scripted)
	ServerOwned: boolean, -- the server owns the state (Dead, SuperJump*, SpecialLocked, DodgeRoll, ...)
	Locked: boolean, -- a control lock holds (match phase, menus, specials)
	Flying: boolean, -- admin fly
	Form: string, -- "Kid" | "Squid"
	Grounded: boolean,
	State: number, -- the predicted locomotion state
	Rolling: boolean, -- a dodge roll owns the motor
	WantSquid: boolean, -- squid input this step
	MoveMagnitude: number, -- 0..1
	Active: boolean, -- a slide is running
	Now: number,
	ReadyAt: number, -- the cooldown ends then
}

export type StepFacts = {
	Elapsed: number, -- seconds since the slide started
	Passive: boolean,
	ServerOwned: boolean,
	Locked: boolean,
	Flying: boolean,
	WantSquid: boolean,
	Jumped: boolean, -- a jump press this step
	Grounded: boolean,
	State: number,
	Rolling: boolean,
	Reversed: boolean, -- the move input points back against the slide
}

local Slide = {}
Slide.Config = CONFIG
Slide.EnabledAttribute = "Enabled"

-- Live rollback switch: the SlideConfig module's Enabled attribute, else SlideConfig.Enabled.
function Slide.IsEnabled(): boolean
	local module = CONFIG_MODULE
	local value = if module ~= nil then module:GetAttribute(Slide.EnabledAttribute) else nil
	if type(value) == "boolean" then
		return value
	end
	return CONFIG.Enabled
end

-- The locomotion states a slide may start from (the client's predicted state).
function Slide.StartState(state: number): boolean
	return state == Id.KidGround or (CONFIG.AllowOnEnemyInk and state == Id.KidEnemyInk)
end

-- nil when a slide may start now, else the reason it may not.
function Slide.WhyNotStart(facts: StartFacts, enabled: boolean?): string?
	if not (if enabled ~= nil then enabled else Slide.IsEnabled()) then
		return "Disabled"
	elseif not facts.HasCharacter then
		return "NoCharacter"
	elseif facts.Active then
		return "Sliding"
	elseif not (facts.Now >= facts.ReadyAt) then
		return "Cooldown"
	elseif facts.Passive then
		return "Passive"
	elseif facts.ServerOwned then
		return "ServerState"
	elseif facts.Locked then
		return "Locked"
	elseif facts.Flying then
		return "Flying"
	elseif facts.Form ~= "Kid" then
		return "Form"
	elseif facts.WantSquid then
		return "Squid"
	elseif not facts.Grounded then
		return "Air"
	elseif facts.Rolling then
		return "Roll"
	elseif facts.State == Id.KidEnemyInk and not CONFIG.AllowOnEnemyInk then
		return "EnemyInk"
	elseif not Slide.StartState(facts.State) then
		return "State"
	elseif not (facts.MoveMagnitude >= CONFIG.MinMoveInput) then
		return "Still"
	end
	return nil
end

-- The run top speed's multiplier `elapsed` seconds into a slide (1 before it, at and after Duration, or for NaN).
function Slide.SpeedScale(elapsed: number): number
	if not (elapsed >= 0) or elapsed >= CONFIG.Duration then
		return 1
	end
	local u = elapsed / CONFIG.Duration
	return 1 + (CONFIG.PeakScale - 1) * (1 - u) ^ CONFIG.DecayPower
end

-- The horizontal velocity a slide starts with along `direction` (flat), x `speedScale` (admin speed; nil = 1).
function Slide.StartVelocity(direction: Vector3, speedScale: number?): Vector3
	local flat = Vector3.new(direction.X, 0, direction.Z)
	if not (flat.Magnitude > 1e-3 and flat.Magnitude < math.huge) then
		return Vector3.zero
	end
	local scale = if speedScale ~= nil and speedScale > 0 and speedScale < math.huge then speedScale else 1
	return flat.Unit * (RUN_SPEED * scale * CONFIG.PeakScale)
end

-- nil while the slide goes on, else why it ends (checked at the start of every movement step).
function Slide.WhyEnd(facts: StepFacts): string?
	if facts.Passive then
		return "Passive"
	elseif facts.ServerOwned then
		return "ServerState"
	elseif facts.Locked then
		return "Locked"
	elseif facts.Flying then
		return "Flying"
	elseif facts.WantSquid then
		return "Squid"
	elseif facts.Jumped then
		return "Jump"
	elseif not facts.Grounded then
		return "Air"
	elseif facts.Rolling then
		return "Roll"
	elseif facts.State == Id.KidEnemyInk and not CONFIG.AllowOnEnemyInk then
		return "EnemyInk"
	elseif facts.Reversed then
		return "Reverse"
	elseif not (facts.Elapsed < CONFIG.Duration) then
		return "Done"
	end
	return nil
end

-- Whether the move input `move` (flat) pulls back against the slide's `direction` (both flat; ends it).
function Slide.IsReversed(direction: Vector3, move: Vector3): boolean
	local flat = Vector3.new(move.X, 0, move.Z)
	if flat.Magnitude < CONFIG.MinMoveInput or direction.Magnitude < 1e-3 then
		return false
	end
	return flat.Unit:Dot(direction.Unit) < 0
end

-- The camera dip (studs) after `dt` more seconds: toward CameraDip while `active`, back to 0 after.
function Slide.StepDip(dip: number, active: boolean, dt: number): number
	local depth = CONFIG.CameraDip
	local current = if dip == dip then math.clamp(dip, 0, depth) else 0
	if not (dt > 0) then
		return current
	end
	if active then
		return math.min(depth, current + depth / math.max(CONFIG.DipIn, 1e-3) * dt)
	end
	return math.max(0, current - depth / math.max(CONFIG.DipOut, 1e-3) * dt)
end

--------------------------------------------------------------------------------------------------
-- Server
--------------------------------------------------------------------------------------------------

-- RequestSlide's payload: an empty table (Types/Net.ClientReady); anything else is a Schema violation.
Slide.validateRequest = Schema.table({
	ClientVersion = Schema.optional(Schema.string({ maxLength = 32 })),
})

-- The server states a granted slide may come from: kid ones (KidAir too: the replicated state trails a landing).
function Slide.GrantState(state: number): boolean
	return state == Id.KidGround or state == Id.KidAir or (CONFIG.AllowOnEnemyInk and state == Id.KidEnemyInk)
end

-- nil when the server grants a slide now, else why not (`lastGrant`: the combatant's previous grant, nil = none).
function Slide.WhyNotGrant(state: number, lastGrant: number?, now: number, enabled: boolean?): string?
	if not (if enabled ~= nil then enabled else Slide.IsEnabled()) then
		return "Disabled"
	elseif lastGrant ~= nil and now - lastGrant < CONFIG.Server.Cooldown and now >= lastGrant then
		return "Cooldown"
	elseif not Slide.GrantState(state) then
		return "State"
	end
	return nil
end

-- The horizontal speed (studs/s) a granted slide may reach: the burst's peak.
function Slide.GrantSpeed(): number
	return RUN_SPEED * CONFIG.PeakScale
end

-- How long a grant lasts: the burst, the speed windows that still see it, and the replication lag.
function Slide.GrantSeconds(): number
	return CONFIG.Duration + SPEED_WINDOW + CONFIG.Server.LagSlack
end

return Slide
