--!strict
--[[
	FirstPerson — the CameraView setting's first-person view (2026-10-10, user request: "change it from 3rd person
	to 1st person" in SETTINGS > Camera), pure: the one world query goes through the injected Cast
	(CollisionProbe.Cast), like FollowRig, so specs drive it against FakeWorld.

	Per Follow-mode step (CameraController):
	* wanted: CameraView "First" in the kid form. Squid form, swimming, super-jump flights and the boom
	  modifiers listed in CameraConfig.FirstPerson.ThirdPersonBoomKeys (the gun inspect) keep the third person;
	  (2026-11-03, user request: "when a player is in Squid mode, it stays in 1st person") with
	  CameraConfig.FirstPerson.SquidFirstPerson squid form, swimming and wall swimming stay first person too: the eye
	  drops to eyeHeight(profile) (SquidEyeHeight dry, SubmergedEyeHeight in ink) on the vertical spring, and steps(profile)
	  turns the head bob off for a squid (no steps); flights and the boom modifiers still keep the third person;
	* blend: 0 (third person) .. 1 (first person), damped at BlendRate and snapped at the ends. The rendered pose
	  is the third-person pose lerped to the eye by easeInOutCubic(blend), so the switch (and every squid dive)
	  eases instead of cutting;
	* eye: feet + EyeHeight, EyeForward in front of the head centre, on critically damped springs (Omega) with
	  full velocity feed-forward (no lag at a steady speed, steps and landings smoothed), snapped on teleports
	  (SnapDistance), and kept Clearance studs short of anything between the body and the eye (low ceilings);
	* orientation: exactly the aim (yaw, pitch) plus the visual recoil kick, as in the third person.
	(2026-10-10, user reference video "look like the video": a wide, lively FPS view) On top:
	* fov: the FieldOfView setting + FovExtra horizontal degrees (82 -> 112 by default since 2026-11-05, 120 before; at
	  most FovMaxHorizontal); (2026-11-05) lookScale(blend): turning is LookScale x faster in first person,
	  eased in with the blend (CameraController draws it);
	* lean: the view rolls into a strafe (LeanStrafe degrees at full speed) and into a turn (LeanTurn degrees at
	  LeanTurnRate rad/s of yaw), at most LeanMax, damped at LeanRate; the aim (LookVector) never changes;
	* head bob: while running on the ground the eye dips at each step (BobHeight), sways (BobSide) and rolls a little
	  (BobRoll), BobFrequency cycles per stud, full at BobSpeed. (2026-10-11) Its phase and strength are the stride
	  clock of the first-person gun (CameraController:GetFirstPersonStride -> ViewGun), so both step together.
	The local puppet is hidden while blend >= HideAt (CharacterVisualController reads
	CameraController:GetFirstPersonBlend()).
	(2026-10-11, user request: "The setting 1st Person or 3rd Person should only be visible while in Studio but Not
	inside the game") allowedView: with CameraConfig.FirstPerson.StudioOnly, outside Studio the view is always "Third"
	whatever the saved CameraView (the saved value itself is kept, so Studio testing keeps it).
	(2026-11-06, user bug: "Remove the 3rd person entirely from the gameplay, it'll now only be 1st person";
	reference/bugfix_2026-11-06/fp_only/CHANGES.md) forced(): CameraConfig.FirstPerson.ForceInMatch. While forced,
	allowedView answers "First" whatever was saved (and before the StudioOnly rule), formAllows lets squid form in
	whatever SquidFirstPerson says, and wanted keeps the third person only for the boom keys in ForcedThirdPersonKeys
	("Emote" while an emote plays, by the user's 2026-11-06 pick; "Lobby") and, when that list has "Flight", Super Jump
	flights. allowedView / formAllows / wanted take an optional
	`forced` (nil = the config) so specs can drive both rules.
	(2026-11-10, user: "add to the settings to allow the player to be able to switch from 1st person to 3rd person";
	reference/camera_view_setting/build/CHANGES.md) choice(): CameraConfig.FirstPerson.MatchViewChoice (with ForceInMatch).
	While forced, allowedView takes the MatchView setting (`matchView`): "Third" when the player picked 3RD PERSON and the
	choice is on (`choice` nil = the config), "First" otherwise (the default, and a missing or unknown value). A third
	person view then plays exactly like the pre-11-06 one (wanted is false for it); 1ST PERSON keeps every forced rule.
	Owner: settings live build (2026-10-10; reference/settings_live/CHANGES.md).
	(2026-11-11, first-person polish; the user: "Polishing Squid animation when moving around the different slats of
	ink"; reference/fps_polish/CHANGES.md; numbers and switches: Shared/Config/ViewFeelConfig)
	* stepHeight: the eye's height above the feet, instead of eyeHeight(profile) straight. A squid crossing patches of
	  ink flips between "Submerged" (1.0) and "Squid" (1.7) at every gap, and the eye popped up and down 0.7 studs each
	  time (0.4 studs of flutter at 4 Hz over 3-stud gaps). Now, squid form staying squid form: out of the ink nothing
	  moves for SquidEye.SurfaceHold, then the eye rises slowly (RiseOmega); into the ink it plunges quickly with a
	  small dip under and back (DiveOmega / DiveZeta). The kid, and every change to or from the kid, is as before.
	* swimKick: the swim's wider field of view (FollowRig's AutoKick) holds for SquidEye.FovHold across such a gap.
	* stepFeel: the head bob x HeadBob.Scale (RIVALS has none; the first-person gun carries the steps now). The stride
	  clock (Phase / Bob) is unchanged.
	Switches: ViewFeelConfig Parts SquidEye / HeadBob (or the attributes of those names on that module).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CameraConfig = require(ReplicatedStorage.Shared.Config.CameraConfig)
local CameraMath = require(script.Parent.CameraMath)
local CollisionProbe = require(script.Parent.CollisionProbe)
local MathUtil = require(ReplicatedStorage.Shared.Utilities.MathUtil)
local Spring = require(ReplicatedStorage.Shared.Utilities.Spring)

type Cast = CollisionProbe.Cast

local FIRST = CameraConfig.FirstPerson
-- (2026-11-11, first-person polish) the squid eye and the head bob's scale
local FEEL_SCRIPT = ReplicatedStorage.Shared.Config.ViewFeelConfig
local FEEL = require(FEEL_SCRIPT) :: any
local SQUID_EYE = FEEL.SquidEye

-- (2026-11-11) A ViewFeelConfig part's switch: the module's attribute of that name (and Enabled), else its table.
local function feelPart(name: string): boolean
	local ok, master, live = pcall(function(): (any, any)
		return FEEL_SCRIPT:GetAttribute("Enabled"), FEEL_SCRIPT:GetAttribute(name)
	end)
	if not ok then
		master, live = nil, nil
	end
	local enabled = if type(master) == "boolean" then master else FEEL.Enabled == true
	if not enabled then
		return false
	end
	return if type(live) == "boolean" then live else FEEL.Parts[name] == true
end

export type State = {
	Blend: number, -- 0 = third person, 1 = first person
	Ready: boolean, -- false: the next StepEye snaps to the body
	X: number,
	VX: number,
	Y: number,
	VY: number,
	Z: number,
	VZ: number,
	Eye: Vector3, -- last eye position (after the clearance test)
	-- (2026-10-10, reference video) the lean and head bob
	Roll: number, -- radians, + = the view tilts left (counter-clockwise)
	LastYaw: number?,
	Phase: number, -- head bob phase (radians)
	Bob: number, -- 0..1 head bob strength
	-- (2026-11-11, first-person polish) the eye's height above the feet on its own spring (stepHeight), the profile it
	-- was last stepped for, seconds out of the ink, and the swim's field-of-view kick held across a gap (swimKick)
	Height: number?,
	HeightV: number,
	HeightProfile: string?,
	Surface: number,
	SwimKick: number,
	SwimKickT: number,
}

export type Feel = {
	Roll: number, -- radians about the view axis
	Offset: Vector3, -- head bob, in the view's frame (X right, Y up)
}

local FirstPerson = {}

FirstPerson.View = table.freeze({ Third = "Third", First = "First" })

function FirstPerson.new(): State
	return {
		Blend = 0,
		Ready = false,
		X = 0,
		VX = 0,
		Y = 0,
		VY = 0,
		Z = 0,
		VZ = 0,
		Eye = Vector3.zero,
		Roll = 0,
		LastYaw = nil,
		Phase = 0,
		Bob = 0,
		Height = nil,
		HeightV = 0,
		HeightProfile = nil,
		Surface = 0,
		SwimKick = 0,
		SwimKickT = 0,
	}
end

-- (2026-11-06) True while every match is first person only (CameraConfig.FirstPerson.ForceInMatch).
function FirstPerson.forced(): boolean
	return FIRST.ForceInMatch == true
end

-- (2026-11-10) True while players may pick third person for matches in SETTINGS (CameraConfig.FirstPerson.MatchViewChoice,
-- with ForceInMatch).
function FirstPerson.choice(): boolean
	return FirstPerson.forced() and FIRST.MatchViewChoice == true
end

local function forcedOr(forced: boolean?): boolean
	if forced == nil then
		return FirstPerson.forced()
	end
	return forced == true
end

-- (2026-10-11, user request) The CameraView the camera may use: "Third" outside Studio while
-- CameraConfig.FirstPerson.StudioOnly is on (the setting's saved value is untouched), `view` otherwise.
-- (2026-11-06) "First" whatever was saved while forced (`forced` nil = CameraConfig.FirstPerson.ForceInMatch).
-- (2026-11-10) While forced, "Third" when `matchView` (the MatchView setting) is "Third" and the choice is on (`choice`
-- nil = CameraConfig.FirstPerson.MatchViewChoice); the saved CameraView (`view`) is still ignored.
function FirstPerson.allowedView(view: any, studio: boolean, forced: boolean?, matchView: any?, choice: boolean?): any
	if forcedOr(forced) then
		local allowed = if choice == nil then FIRST.MatchViewChoice == true else choice == true
		if allowed and matchView == FirstPerson.View.Third then
			return FirstPerson.View.Third
		end
		return FirstPerson.View.First
	end
	if FIRST.StudioOnly == true and studio ~= true then
		return FirstPerson.View.Third
	end
	return view
end

-- (2026-11-03) The camera form profiles a squid can be in (CameraController:SetFormProfile).
local SQUID_PROFILES: { [string]: boolean } = { Squid = true, Submerged = true }

-- True when first person may show in this camera form profile: the kid form, and (2026-11-03, SquidFirstPerson) squid
-- form / swimming / wall swimming. (2026-11-06) While forced, squid form always.
function FirstPerson.formAllows(profile: string, forced: boolean?): boolean
	local squid = FIRST.SquidFirstPerson == true or forcedOr(forced)
	return profile == "Kid" or (squid and SQUID_PROFILES[profile] == true)
end

-- (2026-11-03) The eye's height above the feet for a camera form profile: the kid's eyes, a dry squid's, a swimmer's.
function FirstPerson.eyeHeight(profile: string): number
	if profile == "Squid" then
		return FIRST.SquidEyeHeight
	elseif profile == "Submerged" then
		return FIRST.SubmergedEyeHeight
	end
	return FIRST.EyeHeight
end

-- (2026-11-03) True when the head bob runs in this profile: only the kid takes steps.
function FirstPerson.steps(profile: string): boolean
	return profile == "Kid"
end

-- True when the view should be first person now. `boomModifiers` = CameraController's keyed boom deltas.
-- (2026-11-06) While forced, only ForcedThirdPersonKeys keep the third person ("Flight" in it = Super Jump flights).
function FirstPerson.wanted(view: any, profile: string, flight: boolean, boomModifiers: { [string]: number }, forced: boolean?): boolean
	local force = forcedOr(forced)
	if view ~= FirstPerson.View.First or not FirstPerson.formAllows(profile, force) then
		return false
	end
	local keys: { string } = if force then (FIRST.ForcedThirdPersonKeys or {}) :: { string } else FIRST.ThirdPersonBoomKeys
	if flight and (not force or table.find(keys, "Flight") ~= nil) then
		return false
	end
	for _, key in keys do
		if boomModifiers[key] ~= nil then
			return false
		end
	end
	return true
end

-- Damps the blend toward 1 (wanted) or 0; returns it.
function FirstPerson.stepBlend(state: State, dt: number, wanted: boolean): number
	local target = if wanted then 1 else 0
	local blend = MathUtil.damp(state.Blend, target, FIRST.BlendRate, dt)
	if math.abs(blend - target) < FIRST.SnapBlend then
		blend = target
	end
	state.Blend = blend
	return blend
end

-- The next StepEye starts on the body (new subject, respawn, leaving first person).
function FirstPerson.reset(state: State)
	state.Ready = false
	state.Roll = 0
	state.LastYaw = nil
	state.Bob = 0
	state.Height, state.HeightV, state.HeightProfile = nil, 0, nil -- (2026-11-11) the next stepHeight starts on its profile
	state.Surface = 0
	state.SwimKickT = 0
end

-- (2026-11-05, user: the first-person camera "a bit slow ... speed it up a little to match Rivals") The look-speed
-- multiplier at `blend`: 1 in third person .. CameraConfig.FirstPerson.LookScale in first person; nil when it is 1 (so
-- CameraController's "FirstPerson" look-scale key clears).
function FirstPerson.lookScale(blend: number): number?
	local full = FIRST.LookScale or 1
	if full == 1 or not (blend > 0) then
		return nil
	end
	return 1 + (full - 1) * math.clamp(blend, 0, 1)
end

-- (2026-10-10, reference video) The horizontal FOV in first person: the setting + FovExtra, eased in with `blend`.
function FirstPerson.fov(horizontalSetting: number, blend: number): number
	local wide = math.min(horizontalSetting + FIRST.FovExtra, math.max(FIRST.FovMaxHorizontal, horizontalSetting))
	return horizontalSetting + (wide - horizontalSetting) * math.clamp(blend, 0, 1)
end

local function wrap(angle: number): number
	return (angle + math.pi) % (2 * math.pi) - math.pi
end

--[[
	(2026-10-10, reference video) The lean and head bob this frame. `velocity` = the body's velocity, `yaw` = the aim
	yaw (CameraMath: + = turned left), `grounded` = on the ground.
]]
function FirstPerson.stepFeel(state: State, dt: number, velocity: Vector3, yaw: number, grounded: boolean): Feel
	local step = if dt > 0 then dt else 0
	local right = CameraMath.right(yaw)
	local lateral = velocity.X * right.X + velocity.Z * right.Z -- + = moving right
	local yawRate = 0
	local last = state.LastYaw
	if last ~= nil and step > 0 then
		yawRate = wrap(yaw - last) / step -- + = turning left
	end
	state.LastYaw = yaw
	-- into the strafe (right -> the view tilts right, clockwise) and into the turn (left -> tilts left)
	local strafe = -math.clamp(lateral / FIRST.BobSpeed, -1, 1) * FIRST.LeanStrafe
	local turn = math.clamp(yawRate / FIRST.LeanTurnRate, -1, 1) * FIRST.LeanTurn
	local target = math.rad(math.clamp(strafe + turn, -FIRST.LeanMax, FIRST.LeanMax))
	state.Roll = MathUtil.damp(state.Roll, target, FIRST.LeanRate, step)

	local speed = Vector2.new(velocity.X, velocity.Z).Magnitude
	local moving = if grounded then math.clamp(speed / FIRST.BobSpeed, 0, 1) else 0
	state.Bob = MathUtil.damp(state.Bob, moving, FIRST.BobRate, step)
	state.Phase = (state.Phase + speed * step * FIRST.BobFrequency * math.pi) % (2 * math.pi) -- half a cycle per step
	local s = math.sin(state.Phase)
	-- (2026-10-11, walk anim polish) the dip is s^2, not |s|: |s| turned the eye round a hard corner at the top of
	-- every step (a jolt three times a second at a run); s^2 is round at both ends
	-- (2026-11-11, first-person polish) x HeadBob.Scale: the gun carries the steps now (the stride clock is untouched)
	local bob = state.Bob * (if feelPart("HeadBob") then FEEL.HeadBob.Scale else 1)
	local offset = Vector3.new(s * FIRST.BobSide, -s * s * FIRST.BobHeight, 0) * bob
	return { Roll = state.Roll + math.rad(s * FIRST.BobRoll) * bob, Offset = offset }
end

--[[
	(2026-11-11, first-person polish) The eye's height above the feet this frame for camera form `profile`: stepEye's
	`height`. The kid, the first frame and every change to or from the kid give the profile's height at once (stepEye's
	own vertical spring eases it, as before). Squid form staying squid form moves on its own spring: into the ink a
	quick plunge with a small dip under (DiveOmega / DiveZeta); out of it nothing for SurfaceHold (a gap between two
	patches of ink), then a slow rise (RiseOmega). Off (ViewFeelConfig SquidEye): eyeHeight(profile).
]]
function FirstPerson.stepHeight(state: State, dt: number, profile: string): number
	local target = FirstPerson.eyeHeight(profile)
	local last = state.HeightProfile
	local height = state.Height
	state.HeightProfile = profile
	if
		height == nil
		or last == nil
		or not (dt > 0)
		or SQUID_PROFILES[profile] ~= true
		or SQUID_PROFILES[last] ~= true
		or not feelPart("SquidEye")
	then
		-- (2026-11-12, on-screen pass) a squid that starts out of the ink has not just left it: no surface hold for it (the
		-- hold sank the eye 0.66 studs under the dry squid's height for a second after every form change on bare floor)
		state.Height, state.HeightV, state.Surface = target, 0, if profile == "Submerged" then 0 else math.huge
		return target
	end
	if profile == "Submerged" then
		state.Surface = 0
		state.Height, state.HeightV = Spring.stepDamped(height, state.HeightV, target, SQUID_EYE.DiveOmega, SQUID_EYE.DiveZeta, dt)
	else
		state.Surface += dt
		if state.Surface < SQUID_EYE.SurfaceHold then
			-- still as good as in the ink: a plunge under way finishes, nothing rises
			local low = FirstPerson.eyeHeight("Submerged")
			state.Height, state.HeightV = Spring.stepDamped(height, state.HeightV, low, SQUID_EYE.DiveOmega, SQUID_EYE.DiveZeta, dt)
		else
			state.Height, state.HeightV = Spring.step(height, state.HeightV, target, SQUID_EYE.RiseOmega, dt)
		end
	end
	return state.Height :: number
end

-- (2026-11-11, first-person polish) The follow rig's automatic field-of-view kick for this frame, with the swim's
-- kick held for SquidEye.FovHold after the squid leaves the ink (so the view does not pump in and out over gaps).
function FirstPerson.swimKick(state: State, dt: number, profile: string, autoKick: number): number
	if profile == "Submerged" then
		state.SwimKick, state.SwimKickT = autoKick, SQUID_EYE.FovHold
		return autoKick
	end
	if profile == "Squid" and state.SwimKickT > 0 and feelPart("SquidEye") then
		state.SwimKickT -= if dt > 0 then dt else 0
		return math.max(autoKick, state.SwimKick)
	end
	state.SwimKickT = 0
	return autoKick
end

--[[
	The eye this frame. `anchor` = a point inside the body's collider (root centre, free space), `feet` = feet
	position, `velocity` = the body's velocity, `yaw` = the aim yaw (CameraMath convention). (2026-11-03) `height` = the
	eye's height above the feet (eyeHeight(profile); nil = the kid's EyeHeight): a change eases on the vertical spring.
]]
function FirstPerson.stepEye(state: State, dt: number, anchor: Vector3, feet: Vector3, velocity: Vector3, yaw: number, cast: Cast, height: number?): Vector3
	local base = feet + Vector3.yAxis * (height or FIRST.EyeHeight) + CameraMath.forward(yaw, 0) * FIRST.EyeForward
	local current = Vector3.new(state.X, state.Y, state.Z)
	if not state.Ready or (base - current).Magnitude > FIRST.SnapDistance or not (dt > 0) then
		state.X, state.Y, state.Z = base.X, base.Y, base.Z
		state.VX, state.VY, state.VZ = 0, 0, 0
		state.Ready = true
	else
		-- Lead = the critically damped lag (2 / omega) less half a step: the target is the body at the END of the
		-- step and Spring.step holds it for the whole step, which alone would put the eye half a step ahead.
		local omega, vertical = FIRST.Omega, FIRST.VerticalOmega
		local lead = FIRST.FeedForward * 2 / omega - dt / 2
		local leadY = FIRST.FeedForward * 2 / vertical - dt / 2
		state.X, state.VX = Spring.step(state.X, state.VX, base.X + velocity.X * lead, omega, dt)
		state.Y, state.VY = Spring.step(state.Y, state.VY, base.Y + velocity.Y * leadY, vertical, dt)
		state.Z, state.VZ = Spring.step(state.Z, state.VZ, base.Z + velocity.Z * lead, omega, dt)
	end
	local eye = Vector3.new(state.X, state.Y, state.Z)
	-- Nothing between the body and the eye: under a low ceiling (or a wall the springs leaned into) the eye
	-- stays Clearance short of it.
	local offset = eye - anchor
	local length = offset.Magnitude
	if length > 1e-3 then
		local hit = cast(anchor, offset)
		if hit ~= nil then
			eye = anchor + offset * (math.max(0, hit - FIRST.Clearance) / length)
		end
	end
	state.Eye = eye
	return eye
end

-- The rendered pose: the third-person pose eased toward the first-person one by `blend`; `feel` (the lean and head
-- bob, stepFeel) is optional.
function FirstPerson.compose(third: CFrame, eye: Vector3, yaw: number, pitch: number, recoilKick: number, blend: number, feel: Feel?): CFrame
	if blend <= 0 then
		return third
	end
	local view = CFrame.fromOrientation(pitch + recoilKick, yaw, 0)
	local first = CFrame.new(eye) * view
	if feel ~= nil then
		first = CFrame.new(eye + view:VectorToWorldSpace(feel.Offset)) * view * CFrame.Angles(0, 0, feel.Roll)
	end
	if blend >= 1 then
		return first
	end
	return third:Lerp(first, CameraMath.easeInOutCubic(blend))
end

-- True when the local puppet should be hidden at this blend.
function FirstPerson.hidesBody(blend: number): boolean
	return blend >= FIRST.HideAt
end

return table.freeze(FirstPerson)
