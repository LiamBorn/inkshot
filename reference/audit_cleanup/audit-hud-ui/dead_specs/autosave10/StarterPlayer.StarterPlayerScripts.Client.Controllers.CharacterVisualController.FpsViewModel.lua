--!strict
--[[
	FpsViewModel — the first-person arms and gun of Roblox's "FPS System" template, in InkShot's first person
	(2026-11-03, user request: "access the 'Template' game ... pull the FPS system from it and put it within InkShot":
	switch from 3rd to 1st person shooting, the same first-person animations and scripts, and squid (ink) mode still
	works). The rigs are ReplicatedStorage.FPSViewModels.Blaster / .AutoBlaster, the template's view models (place
	17823017290 by Roblox's "Templates", ReplicatedStorage.Blaster.ViewModels): an anchored Root, the blaster parts on
	Motor6Ds (Body, Magazine, ChargingHandle), LeftArm / RightArm, an AnimationController and the Idle / Equip / Shoot /
	Reload animations.

	Ported from the template (ViewModelController, bindSoundsToAnimationEvents, CameraRecoiler, Constants):
	* one rig per gun class (CameraConfig.FirstPerson.ViewModel.Rigs: the pistol on "Blaster", the rifles, shotgun,
	  sniper and RPG on "AutoBlaster"), cloned on this client and parented to the camera while first person shows;
	* the animations as the template plays them: Idle (loop) + Equip on every draw (entering first person, a respawn,
	  leaving squid form, a gun swap), Shoot restarted on every local round (CharacterVisualController PlayAction
	  "Fire" -> OnShot), Reload stopped-Shoot then faded in over ReloadFade and stretched to the reload's length
	  (template: Reload.Length / reloadTime);
	* the animation-marker sounds: "Sound" markers (Equip, MagOut, MagIn, Charger) play the template's samples through
	  the PlayCue option (AudioController: the Weapons bus, so the volume settings apply); the "RandomSound" Shoot marker
	  (the template's laser shots) only with ShotSounds, since InkShot's own ink shot sounds play on every round;
	* the bob: VIEW_MODEL_BOBBING speed / amount / transition on the body's horizontal speed;
	* the camera recoil (CameraRecoil, opt-in): the template's recoilMin / recoilMax kick as a look velocity that
	  stops at RECOIL_STOP_SPEED, plus its 1 degree FOV punch. It moves the real aim, in first person only.
	InkShot glue:
	* the visible gun is the one the local puppet holds (its skin), placed at the rig's animated gun Body: Step returns
	  that Grip and CharacterVisualController moves the held gun's parts there (Puppet.PlaceViewGun) as it did for
	  ViewGun, so muzzle FX and shot trails still leave the visible barrel. GunLook "Template" shows the template's
	  blaster meshes instead and lines the hidden held gun's muzzle up with the template muzzle;
	* FovMatch: the template framed its rig for a 70 degree vertical FOV; the rig is moved toward the eye (rigidly) so
	  the gun covers the same share of the screen at InkShot's wider first-person FOV, aiming FOV kicks included;
	* aiming down sights eases the held gun's Grip to ZoomGrip; the inspect / melee swing (Kid.InspectView) turns the
	  whole rig about the gun's centre; the rig backs off a wall in front of the eye (ViewGun's WallGap / PullMax);
	* guns without a rig (the grenade, specials) return nil: CharacterVisualController keeps ViewGun for them.
	* (2026-11-05, user: "turn the gun to face the same position as the middle of the curser ... totally aligned with the
	  curser when its scoped & when not scoped") AimAtCrosshair: the arsenal guns sit ShotVfxConfig.MuzzleShot.GunYaw
	  (16 degrees) yawed inside their models, so their barrels pointed that far left of the crosshair. aimTurn turns the
	  held gun on its Grip so the barrel runs along the rig's line, square to the view: a line parallel to the view meets
	  the screen centre, so the barrel points at the crosshair at any distance. Aiming down sights centres the barrel
	  line (barrelSide), not the Grip, under the crosshair.
	Not ported (InkShot has its own): the Tool blasters, the server's Blaster validation and damage, laser beams and
	impacts, ShotReplication, the template GUI (ammo, reticle, hit marker), its touch buttons, its aim assist, its
	third-person Tool animations, its haptics.
	Switches (attributes on this module, live; else CameraConfig.FirstPerson.ViewModel): Enabled (false = ViewGun back
	at once), GunLook ("Weapon" | "Template"), Sounds, ShotSounds, CameraRecoil.
	Owner: FPS template port (2026-11-03; reference/fps_template/CHANGES.md).
	(2026-11-10, weapon inspect build; reference/weapon_inspect/PLAN.md, build/lead/CHANGES.md; the user: "animating the
	players humanoid to allow them to be able to turn the gun in all different angles ... make sure all the animations
	are smooth") The SHOWCASE inspect (StepInput.Show: Kid.InspectElapsed / InspectFade / InspectPreset): the gun leads
	(Shared/Characters/InspectShow gives its centre and turn in camera space) and an ARM SOLVER lets each arm block
	follow it: the block's front end stays on its hand point on the gun (the grip; the handguard or under the receiver;
	off the gun at the key's free spot) and the block points back at a shoulder below the screen. The solver moves the
	two arm joints' C0 (the Animator owns Transform) and puts them back when nothing shows. A restart glides from the
	pose on screen (RestartGlide); a snapped end (fire, zoom) hurries back over FastReturn; a blended cancel follows
	Show.Fade. Switches: ArmSolver (false = the rigid turn through StepInput.Inspect) and ArmLook ("Glove" = the avatar's
	skin tone, a dark glove block and a team-ink cuff; "Grey" = the template's arms), attributes on this module, else
	CameraConfig.FirstPerson.ViewModel.
	(2026-11-11, first-person polish; reference/fps_polish/REVIEW.md, CHANGES.md; the user: "Review the entire 1st person
	FPS system w/ camera movement and polish it ... inspiration of Roblox Rivals": the running animation, the shooting
	animation, recoil on every gun) The rig was placed rigidly: the hip spot, the sights, the template's 0.05-stud bob on
	its own clock, a wall pull. ViewFeel (the sibling module; numbers Shared/Config/ViewFeelConfig) now moves it every
	frame: the stride on the eye's own clock, the low carry at a run with the arm blocks following their hand points
	(_carryArms: the Showcase inspect's hand points and shoulders), the turn lag, the body's inertia and the landing dip,
	breathing, and each round's kick (OnShot(kick): Shared/Weapons/Recoil per gun) on top of the template's Shoot. Coming
	out of squid form with the same gun (MarkQuickDraw) it comes up from below in about 0.2 s instead of replaying the
	0.5 s Equip. New StepInput fields are optional (Grounded, Aiming, Stride, StrideK, TopSpeed, Motion) and Options
	IsTriggerDown. Switch: ViewFeelConfig.Enabled / its attribute Enabled = false: every line here does what it did
	before (the template's bob, the Equip on every draw).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CameraConfig = require(ReplicatedStorage.Shared.Config.CameraConfig)
local ShotVfxConfig = require(ReplicatedStorage.Shared.Config.ShotVfxConfig)
local MathUtil = require(ReplicatedStorage.Shared.Utilities.MathUtil)
-- (2026-11-10, weapon inspect build) the Showcase inspect: its motion and its numbers
local InspectConfig = require(ReplicatedStorage.Shared.Config.InspectConfig)
local InspectShow = require(ReplicatedStorage.Shared.Characters.InspectShow)
local ViewFeel = require(script.Parent.ViewFeel) -- (2026-11-11, first-person polish) how the rig moves

local FIRST = CameraConfig.FirstPerson
local GUN = FIRST.Gun
local VIEW = FIRST.ViewModel
local MUZZLE_SHOT = ShotVfxConfig.MuzzleShot -- (2026-11-05) the arsenal guns' measured barrels (GunYaw, Tips)
local TAU = 2 * math.pi
local SHOW = InspectConfig.Showcase -- (2026-11-10, weapon inspect build)

-- (2026-11-10, weapon inspect build) What the animator says about a running Showcase inspect.
export type ShowInput = {
	Elapsed: number, -- seconds into the motion
	Fade: number, -- 0..1 how much of it is on screen (a blended cancel fades it out)
	Preset: string, -- InspectShow.Presets
	Sway: number, -- 0..1 the hold's sway
	SwayT: number, -- seconds held
}

export type StepInput = {
	Camera: CFrame, -- the rendered first-person camera
	Dt: number,
	WeaponId: string?, -- the held model's WeaponModels id (Puppet.WeaponModelId)
	Velocity: Vector3, -- the body's velocity
	Zoomed: boolean, -- aiming down sights
	Clearance: number?, -- free distance in front of the eye along the view (nil = open)
	Length: number, -- the held gun's Grip -> Muzzle along the barrel (studs)
	MuzzleOffset: Vector3?, -- the held gun's Muzzle in its Grip frame (GunLook "Template")
	Inspect: CFrame?, -- Kid.InspectView: the inspect / melee swing in the Grip frame (nil = none)
	Center: Vector3?, -- the held gun's box centre in its Grip frame
	-- (2026-11-10, weapon inspect build) the Showcase inspect (nil = none), the held gun's support point in its Grip
	-- frame (Puppet:GetGunSupport) and the arms' colours for ArmLook "Glove"
	Show: ShowInput?,
	Support: Vector3?,
	SkinColor: Color3?,
	InkColor: Color3?,
	FieldOfView: number, -- the camera's vertical FOV this frame
	ReloadEndsAt: number?, -- the running reload's end (Workspace:GetServerTimeNow clock), nil = none
	Now: number, -- Workspace:GetServerTimeNow()
	-- (2026-11-11, first-person polish) what ViewFeel needs, all optional: on the ground (nil = yes), recent shots / a
	-- held aim 0..1 (the animator's AimBlend), the eye's stride clock (CameraController:GetFirstPersonStride), the run's
	-- top speed (nil = the head bob's BobSpeed) and the VIEW MOTION factor (nil = 1)
	Grounded: boolean?,
	Aiming: number?,
	Stride: number?,
	StrideK: number?,
	TopSpeed: number?,
	Motion: number?,
}

export type Options = {
	Parent: (() -> Instance?)?, -- where a shown rig lives (default: Workspace.CurrentCamera)
	Folder: (() -> Instance?)?, -- the rigs' templates (default: ReplicatedStorage[VIEW.Folder])
	PlayCue: ((cue: string) -> ())?, -- the animation markers' sounds
	AddLook: ((yaw: number, pitch: number) -> ())?, -- CameraRecoil
	SetFovKick: ((degrees: number?) -> ())?, -- CameraRecoil's FOV punch (nil clears it)
	-- the predicted reload's end (WeaponController:GetReloadEndsAt; it runs before the server's ReloadEndsAt arrives)
	GetReloadEndsAt: (() -> number?)?,
	-- build every rig WarmDelay s after new() so their animations are loaded before the first draw (a cold rig's
	-- first Equip played before its animation arrived in the 2026-11-03 playtest)
	Warm: boolean?,
	Random: Random?,
	IsTriggerDown: (() -> boolean)?, -- (2026-11-11, first-person polish) the fire button is down: the carry comes up at once
}

type Rig = {
	Name: string,
	Model: Model,
	Root: BasePart,
	Body: BasePart,
	Muzzle: Attachment?,
	BodyRest: CFrame, -- the gun Body in Root's frame at rest
	Tracks: { [string]: AnimationTrack },
	TemplateParts: { BasePart }, -- the template blaster's parts (hidden with GunLook "Weapon")
	Connections: { RBXScriptConnection },
	Recoil: { Min: Vector2, Max: Vector2 },
	-- (2026-11-10, weapon inspect build) the arm blocks with their joints, and the look they wear
	RightArm: ArmRig?,
	LeftArm: ArmRig?,
	LookKey: string,
}

-- (2026-11-10, weapon inspect build) One arm block of a rig.
type ArmRig = {
	Part: BasePart,
	Joint: Motor6D,
	C0: CFrame, -- the joint's own C0: the arm solver moves the joint and puts this back
	BaseColor: Color3,
	Extras: { BasePart }, -- ArmLook "Glove": the glove block and the cuff
}

-- (2026-11-10, weapon inspect build) The gun's barrel frame at its Grip and the two arm blocks, in camera space.
type ShowState = { Barrel: CFrame, Right: CFrame, Left: CFrame }

export type Switches = {
	Enabled: boolean,
	GunLook: string,
	Sounds: boolean,
	ShotSounds: boolean,
	CameraRecoil: boolean,
}

local FpsViewModel = {}
FpsViewModel.__index = FpsViewModel

export type ViewModel = typeof(setmetatable(
	{} :: {
		_options: Options,
		_rigs: { [string]: Rig },
		_rig: Rig?,
		_shown: boolean,
		_weaponId: string?,
		_reloading: boolean,
		_stride: number,
		_bobbing: number,
		_zoom: number,
		_pull: number,
		_showPull: number, -- (2026-11-12) the Showcase inspect's own wall pull (showReach / showPull)
		_recoil: Vector2,
		_recoilZoom: number,
		_hideHeld: boolean,
		_heldHidden: { BasePart },
		_random: Random,
		_stats: { Draws: number, Shots: number, Reloads: number, Cues: number, Steps: number, QuickDraws: number, Kicks: number },
		_shield: { Rig: Rig, Parts: { BasePart } }?, -- (2026-11-07) the spawn-protection coat on the shown rig (SetShield)
		-- (2026-11-10, weapon inspect build) the Showcase inspect on screen: the last frame's pose, the clock it showed,
		-- a snapped end's way back and a restart's glide
		_showLast: ShowState?,
		_showElapsed: number?,
		_showOut: { From: ShowState, T: number }?,
		_showGlide: { From: ShowState, T: number }?,
		_showSolve: boolean, -- this frame's Showcase pose moves the arms (the arm solver is on and the rig has both)
		-- (2026-11-11, first-person polish) ViewFeel's state and its input table (re-used), and the squid mark: the gun
		-- and the clock (os.clock) until which the next draw of it is a quick one
		_feel: ViewFeel.State,
		_feelInput: ViewFeel.Input,
		_quickId: string?,
		_quickUntil: number,
	},
	FpsViewModel
))

------------------------------------------------------------------------------------------------ pure helpers (specs)

-- The live switches: this module's attributes, else CameraConfig.FirstPerson.ViewModel.
function FpsViewModel.switches(): Switches
	local function read(name: string, fallback: any): any
		local value = script:GetAttribute(name)
		if value == nil then
			return fallback
		end
		return value
	end
	local look = read("GunLook", VIEW.GunLook)
	return {
		Enabled = read("Enabled", VIEW.Enabled) == true,
		GunLook = if look == "Template" then "Template" else "Weapon",
		Sounds = read("Sounds", VIEW.Sounds) == true,
		ShotSounds = read("ShotSounds", VIEW.ShotSounds) == true,
		CameraRecoil = read("CameraRecoil", VIEW.CameraRecoil) == true,
	}
end

-- The rig a held model uses (nil = none: ViewGun keeps it).
function FpsViewModel.rigFor(weaponId: string?): string?
	if weaponId == nil or weaponId == "" then
		return nil
	end
	return VIEW.Rigs[weaponId]
end

-- The held gun's Grip in the rig's gun-Body frame.
function FpsViewModel.gripFor(rigName: string, weaponId: string?): CFrame
	local byWeapon = if weaponId ~= nil then VIEW.GripByWeapon[weaponId] else nil
	return byWeapon or VIEW.Grip[rigName] or CFrame.identity
end

-- How far the rig moves toward the eye so it fills the screen as the template's did at ReferenceFov (vertical
-- degrees): tan(ref / 2) / tan(fov / 2), 1 without FovMatch.
function FpsViewModel.fovScale(fieldOfView: number): number
	if not VIEW.FovMatch or not (fieldOfView > 1) then
		return 1
	end
	local reference = math.tan(math.rad(VIEW.ReferenceFov) / 2)
	local now = math.tan(math.rad(math.clamp(fieldOfView, 1, 179)) / 2)
	return math.clamp(reference / now, VIEW.FovScaleMin, VIEW.FovScaleMax)
end

-- The Root's camera-space position at the hip: the template's VIEW_MODEL_OFFSET, with the gun's rest centre moved
-- `scale` of the way from the eye (a rigid move: the rig keeps its shape).
function FpsViewModel.hipPosition(bodyRest: Vector3, scale: number): Vector3
	return (VIEW.Offset + bodyRest) * scale - bodyRest
end

-- The Root's camera-space position aiming down sights: the held gun's rest Grip at ZoomGrip, moved sideways by
-- `side` (barrelSide, 2026-11-05) so the barrel line, not the Grip, sits under the crosshair.
function FpsViewModel.adsPosition(gripRest: Vector3, side: number?): Vector3
	return VIEW.ZoomGrip - gripRest - Vector3.new(side or 0, 0, 0)
end

-- (2026-11-05) True while the held guns are turned onto the crosshair: this module's AimAtCrosshair attribute, else
-- CameraConfig.FirstPerson.ViewModel.AimAtCrosshair.
function FpsViewModel.aimsAtCrosshair(): boolean
	local value = script:GetAttribute("AimAtCrosshair")
	if value == nil then
		value = VIEW.AimAtCrosshair
	end
	return value == true
end

-- (2026-11-05) The turn, in the held gun's Grip frame, that lays its barrel along the rig's line (the Root's -Z: the
-- view's direction) for the gun's rest Grip `gripRest` in the Root's frame. A known arsenal gun
-- (ShotVfxConfig.MuzzleShot.Tips) has its barrel GunYaw off its Grip's -Z (the meshes sit yawed in their models);
-- anything else is left as it is.
function FpsViewModel.aimTurn(weaponId: string?, gripRest: CFrame): CFrame
	local tips = MUZZLE_SHOT.Tips :: { [string]: Vector3 }
	if weaponId == nil or tips[weaponId] == nil then
		return CFrame.identity
	end
	local barrel = CFrame.Angles(0, MUZZLE_SHOT.GunYaw, 0).LookVector -- the barrel, Grip space
	local want = gripRest:VectorToObjectSpace(Vector3.new(0, 0, -1)) -- the rig's line, Grip space
	local axis = barrel:Cross(want)
	local sine = axis.Magnitude
	if sine < 1e-6 then
		return CFrame.identity
	end
	return CFrame.fromAxisAngle(axis / sine, math.atan2(sine, barrel:Dot(want)))
end

-- (2026-11-05) The barrel line's sideways offset from the Grip in the Root's frame (studs, + = right) for the turned
-- rest Grip `gripRest`: the measured tip's X there (the line runs along the view). 0 for a gun without a tip.
function FpsViewModel.barrelSide(weaponId: string?, gripRest: CFrame): number
	local tip = if weaponId ~= nil then (MUZZLE_SHOT.Tips :: { [string]: Vector3 })[weaponId] else nil
	if tip == nil then
		return 0
	end
	return gripRest:VectorToWorldSpace(tip).X
end

-- (2026-11-10, weapon inspect build) True while the Showcase inspect's arm solver is on: this module's ArmSolver
-- attribute, else CameraConfig.FirstPerson.ViewModel.ArmSolver. Off, the gun still leads through its keys and the
-- arms ride rigidly with the rig (the way every first-person motion was before the solver).
function FpsViewModel.armSolver(): boolean
	local value = script:GetAttribute("ArmSolver")
	if value == nil then
		value = VIEW.ArmSolver
	end
	return value == true
end

-- (2026-11-10, weapon inspect build, decision D12) The arms' look: "Glove" or "Grey" (the ArmLook attribute, else
-- CameraConfig.FirstPerson.ViewModel.ArmLook).
function FpsViewModel.armLook(): string
	local value = script:GetAttribute("ArmLook")
	if value == nil then
		value = VIEW.ArmLook
	end
	return if value == "Glove" then "Glove" else "Grey"
end

-- (2026-11-10, weapon inspect build) How the Showcase inspect's key positions scale at `fieldOfView`: they were set
-- at Showcase.ReferenceFov and move with the field of view the way the hip does (fovScale).
function FpsViewModel.showScale(fieldOfView: number): number
	local reference = FpsViewModel.fovScale(SHOW.ReferenceFov)
	return if reference > 0 then FpsViewModel.fovScale(fieldOfView) / reference else 1
end

-- (2026-11-12, weapon inspect; seen live: with a wall about 3 studs in front of the eye the sniper's Showcase inspect
-- filled the screen) The Showcase pose keeps off a wall in front of the eye by its OWN reach. The hip holds the barrel
-- straight ahead, so its pull (self._pull) is sized for the gun's whole length; the pose holds the gun across the view.
-- Attribute ShowWallPull = "Hip" on this script = the 2026-11-10 behaviour (the pose borrows the hip's pull whole).
function FpsViewModel.showOwnPull(): boolean
	return script:GetAttribute("ShowWallPull") ~= "Hip"
end

-- How far in front of the eye the gun reaches in a Showcase pose (studs): the deeper of its two ends, the muzzle and
-- the box centre mirrored for the back end, plus Showcase.WallGirth for its thickness. `still` = the barrel frame at
-- the Grip in camera space; `center` and `muzzle` are in that frame.
function FpsViewModel.showReach(still: CFrame, center: Vector3, muzzle: Vector3): number
	local front = still:PointToWorldSpace(muzzle)
	local back = still:PointToWorldSpace(center * 2 - muzzle)
	local girth = (SHOW :: any).WallGirth
	return math.max(-front.Z, -back.Z) + (if type(girth) == "number" then girth else 0.15)
end

-- The pull (studs toward the eye) that keeps a pose reaching `reach` studs WallGap short of a wall `clearance` studs
-- in front of the eye (nil = open): 0 .. Showcase.WallPullMax, and never over Gun.PullMax. Past the cap the far end
-- may dip into the wall: a gun pulled further fills the screen.
function FpsViewModel.showPull(reach: number, clearance: number?): number
	if clearance == nil then
		return 0
	end
	local cap = (SHOW :: any).WallPullMax
	local most = if type(cap) == "number" then math.min(cap, GUN.PullMax) else GUN.PullMax
	return math.clamp(reach + GUN.WallGap - clearance, 0, most)
end

-- (2026-11-10, weapon inspect build) An arm block's frame in camera space: its front end at `hand`, the block
-- pointing back at `shoulder`, its top as near `up` as it can be. `length` = the block's length.
function FpsViewModel.armFrame(hand: Vector3, shoulder: Vector3, up: Vector3, length: number): CFrame
	local back = shoulder - hand
	back = if back.Magnitude > 1e-3 then back.Unit else Vector3.zAxis
	local right = up:Cross(back)
	right = if right.Magnitude > 1e-3 then right.Unit else Vector3.xAxis
	local top = back:Cross(right)
	return CFrame.fromMatrix(hand + back * (length / 2), right, top, back)
end

-- The template's bob (ViewModelController:update): stride and strength after `dt` at horizontal `speed`; returns
-- (stride, bobbing, offset).
function FpsViewModel.bob(stride: number, bobbing: number, dt: number, speed: number): (number, number, Vector3)
	local bobbingSpeed = speed * VIEW.BobSpeed
	local target = math.min(bobbingSpeed, 1)
	stride = (stride + bobbingSpeed * dt) % TAU
	bobbing = MathUtil.lerp(bobbing, target, math.min(dt * VIEW.BobTransition, 1))
	local offset = Vector3.new(math.sin(stride), math.sin(stride * 2), 0) * VIEW.BobAmount * bobbing
	return stride, bobbing, offset
end

-- The cue of an animation marker (nil = not played): "Fps" .. rig .. sound ("FpsAutoBlasterMagOut"); the RandomSound
-- Shoot marker picks one of ShotVariants and only plays with ShotSounds.
function FpsViewModel.cueFor(rigName: string, marker: string, param: string, switches: Switches, pick: number?): string?
	if not switches.Sounds then
		return nil
	end
	if marker == "Sound" then
		return "Fps" .. rigName .. param
	elseif marker == "RandomSound" then
		if not switches.ShotSounds then
			return nil
		end
		return "Fps" .. rigName .. param .. tostring(pick or 1)
	end
	return nil
end

-- The Reload track's speed so it lasts `seconds` (the template: Length / reloadTime).
function FpsViewModel.reloadSpeed(length: number, seconds: number): number
	if not (length > 0) then
		return 1
	end
	return length / math.clamp(seconds, VIEW.ReloadMin, VIEW.ReloadMax)
end

local function smoothstep(x: number): number
	local t = math.clamp(x, 0, 1)
	return t * t * (3 - 2 * t)
end

------------------------------------------------------------------------------------------------------- rigs

local function defaultParent(): Instance?
	return Workspace.CurrentCamera
end

local function defaultFolder(): Instance?
	return ReplicatedStorage:FindFirstChild(VIEW.Folder)
end

local function vector2Attribute(model: Instance, name: string, fallback: Vector2): Vector2
	local value = model:GetAttribute(name)
	return if typeof(value) == "Vector2" then value else fallback
end

local function stopAll(rig: Rig, fade: number?)
	for _, track in rig.Tracks do
		track:Stop(fade or 0)
	end
end

-- (2026-11-10, weapon inspect build) An arm block of a rig and the Motor6D that holds it (nil: the rig has none).
local function armOf(model: Model, partName: string, jointName: string): ArmRig?
	local part = model:FindFirstChild(partName)
	local joint = model:FindFirstChild(jointName, true)
	if part == nil or not part:IsA("BasePart") or joint == nil or not joint:IsA("Motor6D") or joint.Part1 ~= part then
		return nil
	end
	return { Part = part, Joint = joint, C0 = joint.C0, BaseColor = part.Color, Extras = {} }
end

-- (2026-11-10, weapon inspect build) The arm solver lets go: the joint is the rig's own again.
local function restArm(arm: ArmRig?)
	if arm ~= nil and arm.Joint.C0 ~= arm.C0 then
		arm.Joint.C0 = arm.C0
	end
end

-- (2026-11-10, weapon inspect build, decision D12) One arm in `look`: "Glove" = the skin tone, a dark glove block round
-- its front end and a team-ink cuff behind it, welded on; "Grey" = the template's block.
local function dressArm(model: Model, arm: ArmRig?, look: string, skin: Color3, ink: Color3)
	if arm == nil then
		return
	end
	for _, extra in arm.Extras do
		extra:Destroy()
	end
	table.clear(arm.Extras)
	if look ~= "Glove" then
		arm.Part.Color = arm.BaseColor
		return
	end
	arm.Part.Color = skin
	local glove = VIEW.Glove
	local front = -arm.Part.Size.Z / 2 -- the arm's front end (its joint) in its own frame
	local function block(name: string, size: Vector3, offset: number, color: Color3)
		local part = Instance.new("Part")
		part.Name = name
		part.Size = size
		part.Color = color
		part.Material = Enum.Material.SmoothPlastic
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.Anchored = false
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Massless = true
		part.CFrame = arm.Part.CFrame * CFrame.new(0, 0, front + offset)
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = arm.Part
		weld.Part1 = part
		weld.Parent = part
		part.Parent = model
		table.insert(arm.Extras, part)
	end
	block("Glove", glove.Size, glove.Offset, glove.Color)
	block("Cuff", glove.CuffSize, glove.CuffOffset, ink)
end

function FpsViewModel.new(options: Options?): ViewModel
	local self = setmetatable({
		_options = options or {},
		_rigs = {},
		_rig = nil,
		_shown = false,
		_weaponId = nil,
		_reloading = false,
		_stride = 0,
		_bobbing = 0,
		_zoom = 0,
		_pull = 0,
		_showPull = 0,
		_recoil = Vector2.zero,
		_recoilZoom = 0,
		_hideHeld = false,
		_heldHidden = {},
		_random = (options and options.Random) or Random.new(),
		_stats = { Draws = 0, Shots = 0, Reloads = 0, Cues = 0, Steps = 0, QuickDraws = 0, Kicks = 0 },
		_shield = nil,
		_showLast = nil,
		_showElapsed = nil,
		_showOut = nil,
		_showGlide = nil,
		_showSolve = false,
		_feel = ViewFeel.new(),
		_feelInput = {
			Dt = 0,
			Camera = CFrame.identity,
			Velocity = Vector3.zero,
			Grounded = true,
			Zoom = 0,
			Aiming = 0,
			TriggerDown = false,
			Reloading = false,
			Calm = false,
			Stride = nil,
			StrideK = nil,
			TopSpeed = FIRST.BobSpeed,
			Grip = Vector3.zero,
			FovScale = 1,
			Motion = 1,
			Solver = false,
		},
		_quickId = nil,
		_quickUntil = 0,
	}, FpsViewModel)
	if options ~= nil and options.Warm == true then
		task.delay(VIEW.WarmDelay, function()
			self:Warm()
		end)
	end
	return self
end

-- Builds every rig CameraConfig.FirstPerson.ViewModel.Rigs names (each once), so their animations load early.
function FpsViewModel.Warm(self: ViewModel)
	local seen: { [string]: boolean } = {}
	for _, rigName in VIEW.Rigs do
		if not seen[rigName] then
			seen[rigName] = true
			pcall(function()
				self:_build(rigName)
			end)
		end
	end
end

-- The cue for a marker, played (protected: a sound never stops the frame).
function FpsViewModel._marker(self: ViewModel, rigName: string, marker: string, param: string)
	local play = self._options.PlayCue
	if play == nil then
		return
	end
	local cue = FpsViewModel.cueFor(rigName, marker, param, FpsViewModel.switches(), self._random:NextInteger(1, VIEW.ShotVariants))
	if cue == nil then
		return
	end
	self._stats.Cues += 1
	pcall(play, cue)
end

-- Builds rig `name` from the templates (once; cached hidden afterwards). nil when the template is missing.
function FpsViewModel._build(self: ViewModel, name: string): Rig?
	local cached = self._rigs[name]
	if cached ~= nil then
		return cached
	end
	local folderOf = self._options.Folder or defaultFolder
	local folder = folderOf()
	local template = if folder ~= nil then folder:FindFirstChild(name) else nil
	if template == nil or not template:IsA("Model") then
		return nil
	end
	local model = template:Clone()
	model.Name = "FpsViewModel_" .. name
	model.Archivable = false
	local root = model:FindFirstChild("Root")
	local blaster = model:FindFirstChild("Blaster")
	local body = if blaster ~= nil then blaster:FindFirstChild("Body") else nil
	local controller = model:FindFirstChildOfClass("AnimationController")
	local animator = if controller ~= nil then controller:FindFirstChildOfClass("Animator") else nil
	local animations = model:FindFirstChild("Animations")
	if root == nil or not root:IsA("BasePart") or body == nil or not body:IsA("BasePart") or animator == nil or animations == nil then
		model:Destroy()
		return nil
	end
	model.PrimaryPart = root
	local templateParts: { BasePart } = {}
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			item.CanCollide = false
			item.CanQuery = false
			item.CanTouch = false
			item.CastShadow = false
			item.Massless = true
			if item:IsDescendantOf(blaster :: Instance) then
				table.insert(templateParts, item)
			end
		end
	end
	root.Anchored = true
	local muzzle = body:FindFirstChild("MuzzleAttachment")
	-- in the DataModel to load the animations (the template parents it to ReplicatedStorage first); no camera yet:
	-- try again later rather than cache a rig without animations
	local parentOf = self._options.Parent or defaultParent
	local parent = parentOf()
	if parent == nil then
		model:Destroy()
		return nil
	end
	model.Parent = parent
	local rig: Rig = {
		Name = name,
		Model = model,
		Root = root,
		Body = body,
		Muzzle = if muzzle ~= nil and muzzle:IsA("Attachment") then muzzle else nil,
		BodyRest = root.CFrame:ToObjectSpace(body.CFrame),
		Tracks = {},
		TemplateParts = templateParts,
		Connections = {},
		Recoil = {
			Min = vector2Attribute(model, "Template_recoilMin", Vector2.zero),
			Max = vector2Attribute(model, "Template_recoilMax", Vector2.zero),
		},
		RightArm = armOf(model, "RightArm", "RightArmJoint"), -- (2026-11-10, weapon inspect build)
		LeftArm = armOf(model, "LeftArm", "LeftArmJoint"),
		LookKey = "",
	}
	for _, animation in animations:GetChildren() do
		if animation:IsA("Animation") then
			local ok, track = pcall(function(): AnimationTrack
				return (animator :: Animator):LoadAnimation(animation)
			end)
			if ok and track ~= nil then
				rig.Tracks[animation.Name] = track
				-- the template's bindSoundsToAnimationEvents
				table.insert(rig.Connections, track:GetMarkerReachedSignal("Sound"):Connect(function(param: string)
					self:_marker(name, "Sound", param)
				end))
				table.insert(rig.Connections, track:GetMarkerReachedSignal("RandomSound"):Connect(function(param: string)
					self:_marker(name, "RandomSound", param)
				end))
			end
		end
	end
	model.Parent = nil
	self._rigs[name] = rig
	return rig
end

-- The template blaster's parts shown (GunLook "Template") or hidden ("Weapon": the held gun is in the hands).
local function showTemplateGun(rig: Rig, shown: boolean)
	local transparency = if shown then 0 else 1
	for _, part in rig.TemplateParts do
		if part.Transparency ~= transparency then
			part.Transparency = transparency
		end
	end
end

-- The template's enable(): in the world, Idle + Equip from the start (a draw).
-- (2026-11-11, first-person polish) `quick`: the same gun, back from squid form: Idle only, and ViewFeel brings it up
-- from below (the 0.5 s Equip, its handle rack and its sound are for a real draw: a respawn, a gun swap).
function FpsViewModel._draw(self: ViewModel, rig: Rig, quick: boolean?)
	local parentOf = self._options.Parent or defaultParent
	rig.Model.Parent = parentOf()
	stopAll(rig)
	local idle = rig.Tracks.Idle
	if idle ~= nil then
		idle:Play()
	end
	local equip = rig.Tracks.Equip
	if equip ~= nil and quick ~= true then
		equip:Play(0)
	end
	ViewFeel.draw(self._feel, quick == true)
	self._reloading = false
	self._stats.Draws += 1
	if quick == true then
		self._stats.QuickDraws += 1
	end
end

-- (2026-11-11, first-person polish) The local player is a squid in first person and held `weaponId` going in
-- (CharacterVisualController, every such frame): drawing that gun again within the next moments is a quick draw.
function FpsViewModel.MarkQuickDraw(self: ViewModel, weaponId: string?)
	if weaponId == nil or weaponId == "" then
		return
	end
	self._quickId = weaponId
	self._quickUntil = os.clock() + 0.6
end

-- The held gun's parts this module hid (GunLook "Template") shown again.
function FpsViewModel._restoreHeld(self: ViewModel)
	local hidden = self._heldHidden
	if #hidden == 0 then
		return
	end
	for _, part in hidden do
		part.LocalTransparencyModifier = 0
	end
	table.clear(hidden)
end

--[[
	After the held gun is placed (parts 1..count, Puppet.PlaceViewGun): with GunLook "Template" its parts are hidden
	(the template's blaster is on screen and the hidden gun only carries the muzzle); otherwise any part this module
	hid is shown again.
]]
function FpsViewModel.ApplyHeldLook(self: ViewModel, parts: { BasePart }, count: number)
	if not (self._shown and self._hideHeld) then
		self:_restoreHeld()
		return
	end
	local hidden = self._heldHidden
	for index = 1, count do
		local part = parts[index]
		if part.LocalTransparencyModifier ~= 1 then
			part.LocalTransparencyModifier = 1
			table.insert(hidden, part)
		end
	end
end

-- The template's disable(): out of the world, every track stopped. Idempotent.
function FpsViewModel.Hide(self: ViewModel)
	local rig = self._rig
	if rig ~= nil and self._shown then
		stopAll(rig)
		rig.Model.Parent = nil
	end
	self:_restoreHeld()
	if rig ~= nil then -- (2026-11-10, weapon inspect build) the arm solver lets go
		restArm(rig.RightArm)
		restArm(rig.LeftArm)
	end
	self._showLast = nil
	self._showElapsed = nil
	self._showOut = nil
	self._showGlide = nil
	if self._shown then
		ViewFeel.reset(self._feel) -- (2026-11-11, first-person polish) the next draw starts at rest
	end
	self._shown = false
	self._weaponId = nil
	self._reloading = false
	self._zoom = 0
	self._pull = 0
	self._showPull = 0
	self._recoil = Vector2.zero
	if self._recoilZoom ~= 0 then
		self._recoilZoom = 0
		local kick = self._options.SetFovKick
		if kick ~= nil then
			pcall(kick, nil)
		end
	end
end

-- True while a rig is drawn in front of the camera.
function FpsViewModel.IsShown(self: ViewModel): boolean
	return self._shown
end

--[[
	(2026-11-07, FFA spawn protection; the user's pick "Roblox force field bubble") While `on`, the shown arms rig wears
	a coat of Roblox's ForceField material, so the local player sees their own protection in first person: a copy of
	each visible rig part (its children dropped), `coat` times its size (default 1.08), tinted `color`, welded to it so
	it follows every animation. A Roblox ForceField instance draws nothing here (the rig is not a Humanoid character;
	checked live). The coat follows a rig swap and leaves with the rig; CharacterVisualController calls this every frame
	(cheap when nothing changed).
]]
function FpsViewModel.SetShield(self: ViewModel, on: boolean, color: Color3?, coat: number?)
	local shield = self._shield
	local rig = if on and self._shown then self._rig else nil
	if shield ~= nil and shield.Rig == rig then
		return
	end
	if shield ~= nil then
		for _, part in shield.Parts do
			part:Destroy()
		end
		self._shield = nil
	end
	if rig == nil then
		return
	end
	local scale = if type(coat) == "number" and coat > 0 then coat else 1.08
	local parts: { BasePart } = {}
	for _, item in rig.Model:GetDescendants() do
		if not item:IsA("BasePart") then
			continue
		end
		local part = item :: BasePart
		if part.Transparency >= 1 or string.sub(part.Name, 1, 11) == "SpawnShield" then
			continue
		end
		local copy = part:Clone()
		if copy == nil then
			continue
		end
		local shell = copy :: BasePart
		for _, child in shell:GetChildren() do
			child:Destroy()
		end
		shell.Name = "SpawnShield_" .. part.Name
		shell.Material = Enum.Material.ForceField
		shell.Color = color or Color3.fromRGB(120, 200, 255)
		shell.Transparency = 0
		shell.Anchored = false
		shell.CanCollide = false
		shell.CanQuery = false
		shell.CanTouch = false
		shell.CastShadow = false
		shell.Massless = true
		shell.Size = part.Size * scale
		shell.CFrame = part.CFrame
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = part
		weld.Part1 = shell
		weld.Parent = shell
		shell.Parent = rig.Model
		table.insert(parts, shell)
	end
	self._shield = { Rig = rig, Parts = parts }
end

-- True when the held gun's parts should be hidden this frame (GunLook "Template").
function FpsViewModel.HidesHeldGun(self: ViewModel): boolean
	return self._shown and self._hideHeld
end

-- A local round (CharacterVisualController PlayAction "Fire"): the template's playShootAnimation + recoil.
-- (2026-11-11, first-person polish) `kick`: the round's recoil (Shared/Weapons/Recoil.shot; nil = none): the gun
-- punches back and its muzzle rises on ViewFeel's spring, by the gun's own numbers, on top of the Shoot animation.
function FpsViewModel.OnShot(self: ViewModel, kick: ViewFeel.Kick?)
	local rig = self._rig
	if rig == nil or not self._shown then
		return
	end
	self._stats.Shots += 1
	local sound = type(kick) == "table"
	if sound then
		for _, field in { "Back", "Up", "Rise", "Side", "Roll", "GunOmega", "GunZeta" } do
			if type((kick :: any)[field]) ~= "number" then
				sound = false
				break
			end
		end
	end
	if sound then
		self._stats.Kicks += 1
	end
	ViewFeel.shot(self._feel, if sound then kick else nil) -- a round without a kick still holds the gun up (the carry)
	local shoot = rig.Tracks.Shoot
	if shoot ~= nil then
		shoot:Play(0)
	end
	local switches = FpsViewModel.switches()
	if switches.GunLook == "Template" and rig.Muzzle ~= nil then
		for _, emitter in rig.Muzzle:GetChildren() do
			if emitter:IsA("ParticleEmitter") then
				emitter:Emit(1)
			end
		end
	end
	if switches.CameraRecoil then
		-- the template's BlasterController:recoil: a random kick between recoilMin and recoilMax (degrees / s)
		local low, high = rig.Recoil.Min, rig.Recoil.Max
		local x = low.X + self._random:NextNumber() * (high.X - low.X)
		local y = low.Y + self._random:NextNumber() * (high.Y - low.Y)
		self._recoil += Vector2.new(math.rad(-x), math.rad(y))
		self._recoilZoom = VIEW.RecoilFovPunch
	end
end

-- The reload, edge-triggered from the step's ReloadEndsAt (the template's playReloadAnimation).
function FpsViewModel._stepReload(self: ViewModel, rig: Rig, endsAt: number?, now: number)
	local reloading = endsAt ~= nil and endsAt > now
	if reloading == self._reloading then
		return
	end
	self._reloading = reloading
	local reload = rig.Tracks.Reload
	if reload == nil then
		return
	end
	if reloading then
		local shoot = rig.Tracks.Shoot
		if shoot ~= nil then
			shoot:Stop()
		end
		self._stats.Reloads += 1
		reload:Play(VIEW.ReloadFade, 1, FpsViewModel.reloadSpeed(reload.Length, (endsAt :: number) - now))
	elseif reload.IsPlaying then
		reload:Stop(VIEW.ReloadFade)
	end
end

-- The template's CameraRecoiler: the kick turns the view and dies away at RecoilStop; the FOV punch at RecoilFovReturn.
function FpsViewModel._stepRecoil(self: ViewModel, dt: number)
	local recoil = self._recoil
	if recoil ~= Vector2.zero then
		local addLook = self._options.AddLook
		if addLook ~= nil then
			pcall(addLook, recoil.X * dt, recoil.Y * dt)
		end
		recoil = recoil:Lerp(Vector2.zero, math.min(dt * VIEW.RecoilStop, 1))
		self._recoil = if recoil.Magnitude < 1e-4 then Vector2.zero else recoil
	end
	if self._recoilZoom ~= 0 then
		local zoom = MathUtil.lerp(self._recoilZoom, 0, math.min(dt * VIEW.RecoilFovReturn, 1))
		if math.abs(zoom) < 0.01 then
			zoom = 0
		end
		self._recoilZoom = zoom
		local kick = self._options.SetFovKick
		if kick ~= nil then
			pcall(kick, if zoom ~= 0 then zoom else nil)
		end
	end
end

-- (2026-11-10, weapon inspect build, decision D12) The shown rig's arms in the live look (re-dressed only when the
-- look or a colour changes).
function FpsViewModel._applyArmLook(self: ViewModel, rig: Rig, skin: Color3?, ink: Color3?)
	local look = FpsViewModel.armLook()
	local glove = VIEW.Glove
	local skinColor: Color3 = skin or glove.Skin
	local inkColor: Color3 = ink or glove.Color
	local key = look .. skinColor:ToHex() .. inkColor:ToHex()
	if rig.LookKey == key then
		return
	end
	rig.LookKey = key
	dressArm(rig.Model, rig.RightArm, look, skinColor, inkColor)
	dressArm(rig.Model, rig.LeftArm, look, skinColor, inkColor)
end

local function blendShow(from: ShowState, to: ShowState, t: number): ShowState
	return { Barrel = from.Barrel:Lerp(to.Barrel, t), Right = from.Right:Lerp(to.Right, t), Left = from.Left:Lerp(to.Left, t) }
end

--[[
	(2026-11-10, weapon inspect build) The Showcase inspect's frame. `root` is the rig's hip place this frame (world),
	`gripRest` the held gun's Grip in the Root's frame, `bob` the walk bob. Returns the rig's place while the inspect (or
	its way back) is on screen, nil when the rig is the template's own this frame. The arms' frames are kept in
	_showLast for _placeArms (the joints are set once the rig stands in its place).
]]
function FpsViewModel._stepShow(self: ViewModel, rig: Rig, input: StepInput, root: CFrame, gripRest: CFrame, bob: Vector3, dt: number): CFrame?
	local show = input.Show
	local right, left = rig.RightArm, rig.LeftArm
	local active = show ~= nil and show.Fade > 0 and InspectShow.Presets[show.Preset] ~= nil
	-- the arm solver: off (the ArmSolver switch, or a rig without both arm blocks) the gun still leads through its keys
	-- and the arms ride rigidly with the rig
	local solve = right ~= nil and left ~= nil and FpsViewModel.armSolver()
	self._showSolve = solve
	if not active and self._showLast == nil then
		self._showElapsed = nil
		self._showPull = 0 -- (2026-11-12) the next inspect starts with no wall pull of its own
		return nil -- the common frame: nothing shows
	end
	if not active and input.Inspect ~= nil then
		-- the melee swing takes the gun at once
		self._showLast, self._showElapsed, self._showOut, self._showGlide = nil, nil, nil, nil
		return nil
	end
	local camera = input.Camera
	local barrel = InspectShow.barrel(input.WeaponId)
	local hipRoot = camera:ToObjectSpace(root)
	local rootInverse = rig.Root.CFrame:Inverse()
	-- an arm block's frame in the Root's frame, as the rig's own animation holds it (the joint's own C0)
	local function restOf(arm: ArmRig?): CFrame
		if arm == nil then
			return CFrame.identity
		end
		local joint = arm.Joint
		local part0 = joint.Part0
		local base = if part0 ~= nil then rootInverse * part0.CFrame else CFrame.identity
		return base * arm.C0 * joint.Transform * joint.C1:Inverse()
	end
	local hip: ShowState = { Barrel = hipRoot * gripRest * barrel, Right = hipRoot * restOf(right), Left = hipRoot * restOf(left) }
	local want = hip
	if active and show ~= nil then
		local weaponId = input.WeaponId
		local gun = if weaponId ~= nil then (SHOW.Guns :: any)[weaponId] else nil
		local center = barrel:PointToObjectSpace(input.Center or Vector3.zero) -- the gun's centre, barrel frame at the Grip
		local scale = FpsViewModel.showScale(input.FieldOfView)
		local pose = InspectShow.sample(
			show.Preset,
			show.Elapsed,
			hip.Barrel:PointToWorldSpace(center),
			scale,
			show.Sway,
			show.SwayT,
			gun ~= nil and gun.Pump == true
		)
		local engage = pose.Engage
		local side = Vector3.new(InspectShow.barrelSide(weaponId), 0, 0)
		-- the gun: its centre at the key's spot (with a share of the walk bob), turned from the way the hip holds it
		local spot = pose.C + Vector3.new(bob.X, bob.Y, 0) * (SHOW.Bob * engage)
		local turn = pose.Rotation * hip.Barrel.Rotation
		-- (2026-11-12) a wall in front of the eye: the pose backs off by its own reach (showReach / showPull), eased like
		-- the hip's pull. It used to borrow the hip's whole pull: `+ Vector3.new(0, 0, self._pull * engage)`.
		local muzzleOffset = input.MuzzleOffset
		local muzzle = if muzzleOffset ~= nil then barrel:PointToObjectSpace(muzzleOffset) else Vector3.new(0, 0, -input.Length)
		local reach = FpsViewModel.showReach(CFrame.new(spot) * turn * CFrame.new(-center), center, muzzle)
		self._showPull = MathUtil.damp(self._showPull, FpsViewModel.showPull(reach, input.Clearance), GUN.PullRate, dt)
		spot += Vector3.new(0, 0, (if FpsViewModel.showOwnPull() then self._showPull else self._pull) * engage)
		local still = CFrame.new(spot) * turn * CFrame.new(-center)
		local spun = still
		local slip = Vector3.zero
		if pose.Spin ~= 0 then
			-- the pistol's finger spin: the gun turns about its trigger guard; the hand slips under the grip meanwhile
			local pivot = side + SHOW.SpinPivot
			spun = still * CFrame.new(pivot) * InspectShow.spinTurn(pose.Spin) * CFrame.new(-pivot)
			local open = math.sqrt(math.sin(math.pi * math.clamp(pose.Spin / 360, 0, 1)))
			slip = Vector3.new(0, -0.3 * open, 0.12 * open)
		end
		local fade = smoothstep(show.Fade)
		local wantRight, wantLeft = hip.Right, hip.Left
		if solve and right ~= nil and left ~= nil then
			-- the arms: each front end on its hand point, the block pointing back at its shoulder
			local up = Vector3.yAxis:Lerp(still.UpVector, SHOW.ArmRoll)
			local handRight = still:PointToWorldSpace(side + SHOW.GripHand + slip)
			local solvedRight = FpsViewModel.armFrame(handRight, SHOW.ShoulderRight * scale, up, right.Part.Size.Z)
			local support = input.Support
			local onGun: Vector3
			if support ~= nil then
				onGun = barrel:PointToObjectSpace(support) - Vector3.new(0, SHOW.SupportDrop, 0)
			else
				onGun = Vector3.new(side.X, center.Y - 0.5, center.Z * 1.2)
			end
			if pose.LeftAt == "Under" then
				onGun = if gun ~= nil and gun.Under ~= nil
					then side + gun.Under
					else Vector3.new(onGun.X, onGun.Y - 0.1, onGun.Z * 0.4)
			end
			onGun += Vector3.new(0, 0, pose.Pump)
			local leftOn = 1 - (1 - pose.Left) * engage
			local handLeft = still:PointToWorldSpace(onGun):Lerp(pose.Free, 1 - smoothstep(leftOn))
			local solvedLeft = FpsViewModel.armFrame(handLeft, SHOW.ShoulderLeft * scale, up, left.Part.Size.Z)
			wantRight = hip.Right:Lerp(solvedRight, fade * engage)
			wantLeft = hip.Left:Lerp(solvedLeft, fade * engage)
		end
		want = { Barrel = hip.Barrel:Lerp(spun, fade), Right = wantRight, Left = wantLeft }
	end
	local last = self._showLast
	local before = self._showElapsed
	self._showElapsed = if active and show ~= nil then show.Elapsed else nil
	if active and show ~= nil then
		self._showOut = nil
		if last ~= nil and before ~= nil and show.Elapsed < before - 0.2 then
			self._showGlide = { From = last, T = 0 } -- a restart: it glides from the pose on screen
		end
	elseif last ~= nil and self._showOut == nil then
		local far = (last.Barrel.Position - hip.Barrel.Position).Magnitude > 0.02
			or (last.Barrel.LookVector - hip.Barrel.LookVector).Magnitude + (last.Barrel.UpVector - hip.Barrel.UpVector).Magnitude > 0.03
		if far then
			self._showOut = { From = last, T = 0 } -- a snapped end (a shot, a zoom): the gun hurries back
			self._showGlide = nil
		end
	end
	local final = want
	local out = self._showOut
	local glide = self._showGlide
	if out ~= nil then
		out.T += dt
		if out.T >= SHOW.FastReturn then
			self._showLast, self._showOut, self._showGlide = nil, nil, nil
			return nil
		end
		final = blendShow(out.From, hip, smoothstep(out.T / SHOW.FastReturn))
	elseif not active then
		self._showLast, self._showGlide = nil, nil -- it ended at the hip (played out, or a blended cancel is over)
		return nil
	elseif glide ~= nil then
		glide.T += dt
		if glide.T >= SHOW.RestartGlide then
			self._showGlide = nil
		else
			final = blendShow(glide.From, want, smoothstep(glide.T / SHOW.RestartGlide))
		end
	end
	self._showLast = final
	return camera * final.Barrel * barrel:Inverse() * gripRest:Inverse()
end

-- (2026-11-10, weapon inspect build) The arm joints for this frame, once the rig stands in its place: the Showcase
-- inspect's arm frames (camera space, _showLast) while it `shows`, the rig's own otherwise.
function FpsViewModel._placeArms(self: ViewModel, rig: Rig, camera: CFrame, shows: boolean)
	local state = self._showLast
	local right, left = rig.RightArm, rig.LeftArm
	if not shows or state == nil or right == nil or left == nil then
		restArm(right)
		restArm(left)
		return
	end
	local function place(arm: ArmRig, frame: CFrame)
		local joint = arm.Joint
		local part0 = joint.Part0
		if part0 ~= nil then
			-- Part1 = Part0 * C0 * Transform * C1^-1 (the Animator keeps writing Transform: only C0 is ours)
			joint.C0 = part0.CFrame:Inverse() * (camera * frame) * joint.C1 * joint.Transform:Inverse()
		end
	end
	place(right, state.Right)
	place(left, state.Left)
end

-- (2026-11-11, first-person polish) How the run carry's spot scales at `fieldOfView`: it was set at
-- ViewFeelConfig.Carry.ReferenceFov and moves with the field of view the way the hip does (fovScale).
function FpsViewModel.carryScale(fieldOfView: number): number
	local reference = FpsViewModel.fovScale(ViewFeel.Config.Carry.ReferenceFov)
	return if reference > 0 then FpsViewModel.fovScale(fieldOfView) / reference else 1
end

--[[
	(2026-11-11, first-person polish) The run carry turns the gun across the body; a rig that turned as one piece would
	swing its two 4-stud arm blocks through the view. So, by `weight` (0..1, ViewFeel's Carry), each arm block's front
	end goes to its hand point on the gun (the grip; the support point under the handguard) and the block points back
	at its shoulder below the screen: the Showcase inspect's hand points, shoulders and armFrame. The joints' C0 are
	written after the rig stands in its place (the Animator owns Transform); _placeArms puts them back on the next
	frame without a carry.
]]
function FpsViewModel._carryArms(self: ViewModel, rig: Rig, input: StepInput, grip: CFrame, weight: number)
	local right, left = rig.RightArm, rig.LeftArm
	if right == nil or left == nil then
		return
	end
	local camera = input.Camera
	local weaponId = input.WeaponId
	local barrel = InspectShow.barrel(weaponId)
	local still = camera:ToObjectSpace(rig.Body.CFrame * grip) * barrel -- the gun's barrel frame at its Grip, camera space
	local scale = FpsViewModel.showScale(input.FieldOfView)
	local side = Vector3.new(InspectShow.barrelSide(weaponId), 0, 0)
	local center = barrel:PointToObjectSpace(input.Center or Vector3.zero)
	local up = Vector3.yAxis:Lerp(still.UpVector, SHOW.ArmRoll)
	local support = input.Support
	local onGun = if support ~= nil
		then barrel:PointToObjectSpace(support) - Vector3.new(0, SHOW.SupportDrop, 0)
		else Vector3.new(side.X, center.Y - 0.5, center.Z * 1.2)
	local k = smoothstep(weight)
	local function place(arm: ArmRig, hand: Vector3, shoulder: Vector3)
		local joint = arm.Joint
		local part0 = joint.Part0
		if part0 == nil then
			return
		end
		-- the block as the rig's own animation holds it, and as the solver wants it (camera space)
		local own = camera:ToObjectSpace(part0.CFrame * arm.C0 * joint.Transform * joint.C1:Inverse())
		local solved = FpsViewModel.armFrame(hand, shoulder * scale, up, arm.Part.Size.Z)
		joint.C0 = part0.CFrame:Inverse() * (camera * own:Lerp(solved, k)) * joint.C1 * joint.Transform:Inverse()
	end
	place(right, still:PointToWorldSpace(side + SHOW.GripHand), SHOW.ShoulderRight)
	place(left, still:PointToWorldSpace(onGun), SHOW.ShoulderLeft)
end

--[[
	One first-person frame (right after the camera is written): draws / swaps the rig for the held gun, runs the
	reload and recoil, places the rig and returns where the held gun's Grip goes. nil = no rig for this gun or the
	module is off: the caller places the gun with ViewGun (and the rig is hidden).
]]
function FpsViewModel.Step(self: ViewModel, input: StepInput): CFrame?
	local switches = FpsViewModel.switches()
	local rigName = if switches.Enabled then FpsViewModel.rigFor(input.WeaponId) else nil
	local rig = if rigName ~= nil then self:_build(rigName) else nil
	if rig == nil then
		self:Hide()
		return nil
	end
	self._stats.Steps += 1
	if self._rig ~= rig then
		self:Hide()
		self._rig = rig
	end
	if not self._shown or input.WeaponId ~= self._weaponId then
		-- entering first person, a respawn, out of squid form, a gun swap: the template's equip
		-- (2026-11-11, first-person polish) out of squid form with the gun it went in with: the quick draw (MarkQuickDraw)
		local quick = not self._shown
			and input.WeaponId ~= nil
			and input.WeaponId == self._quickId
			and os.clock() <= self._quickUntil
			and ViewFeel.part("Draw")
		self:_draw(rig, quick)
		self._quickId = nil
		self._shown = true
		self._weaponId = input.WeaponId
	end
	local dt = if input.Dt > 0 then input.Dt else 0
	local reloadEndsAt = input.ReloadEndsAt
	local predicted = self._options.GetReloadEndsAt
	if predicted ~= nil then
		local ok, value = pcall(predicted)
		if ok and (value == nil or type(value) == "number") then
			reloadEndsAt = value
		end
	end
	self:_stepReload(rig, reloadEndsAt, input.Now)
	if switches.CameraRecoil or self._recoil ~= Vector2.zero or self._recoilZoom ~= 0 then
		self:_stepRecoil(dt)
	end
	local template = switches.GunLook == "Template"
	showTemplateGun(rig, template)
	self._hideHeld = template

	-- where: the template's offset (FOV-matched), eased to the sights while zoomed, the bob, off a wall
	local grip = FpsViewModel.gripFor(rig.Name, input.WeaponId)
	local side = 0
	if not template and FpsViewModel.aimsAtCrosshair() then
		-- (2026-11-05) the barrel turned onto the crosshair at the hip and in the sights, its line centred in the sights
		grip *= FpsViewModel.aimTurn(input.WeaponId, rig.BodyRest * grip)
		side = FpsViewModel.barrelSide(input.WeaponId, rig.BodyRest * grip)
	end
	local gripRest = rig.BodyRest * grip
	local hip = FpsViewModel.hipPosition(rig.BodyRest.Position, FpsViewModel.fovScale(input.FieldOfView))
	self._zoom = MathUtil.damp(self._zoom, if input.Zoomed then 1 else 0, VIEW.ZoomRate, dt)
	local position = hip:Lerp(FpsViewModel.adsPosition(gripRest.Position, side), smoothstep(self._zoom))
	local speed = Vector2.new(input.Velocity.X, input.Velocity.Z).Magnitude
	local bobOffset: Vector3
	self._stride, self._bobbing, bobOffset = FpsViewModel.bob(self._stride, self._bobbing, dt, speed)
	-- (2026-11-11, first-person polish) ViewFeel carries the walk on the eye's own stride clock; the template's bob
	-- (a second clock) stays for ViewFeelConfig.Enabled = false and as the Showcase inspect's walk share
	local feelOn = ViewFeel.enabled()
	if not feelOn then
		position += bobOffset * (1 - VIEW.BobZoomCut * smoothstep(self._zoom))
	end
	local need = -(position.Z + gripRest.Position.Z) + input.Length + GUN.WallGap
	local clearance = input.Clearance
	local wantPull = if clearance ~= nil then math.clamp(need - clearance, 0, GUN.PullMax) else 0
	self._pull = MathUtil.damp(self._pull, wantPull, GUN.PullRate, dt)
	position += Vector3.new(0, 0, self._pull)

	local root = input.Camera * CFrame.new(position)
	-- (2026-11-11, first-person polish) ViewFeel: the Grip moves by Offset and the rig turns about it by Turn
	local carried = 0
	if feelOn then
		local show = input.Show
		local trigger = false
		local isDown = self._options.IsTriggerDown
		if isDown ~= nil then
			local ok, down = pcall(isDown)
			trigger = ok and down == true
		end
		local feelInput = self._feelInput
		feelInput.Dt = dt
		feelInput.Camera = input.Camera
		feelInput.Velocity = input.Velocity
		feelInput.Grounded = input.Grounded ~= false
		feelInput.Zoom = smoothstep(self._zoom)
		feelInput.Aiming = input.Aiming or 0
		feelInput.TriggerDown = trigger
		feelInput.Reloading = self._reloading
		feelInput.Calm = input.Inspect ~= nil or (show ~= nil and show.Fade > 0)
		feelInput.Stride = input.Stride
		feelInput.StrideK = input.StrideK
		feelInput.TopSpeed = input.TopSpeed or FIRST.BobSpeed
		feelInput.Grip = position + gripRest.Position
		feelInput.FovScale = FpsViewModel.carryScale(input.FieldOfView)
		feelInput.Motion = input.Motion or 1
		feelInput.Solver = rig.RightArm ~= nil and rig.LeftArm ~= nil and FpsViewModel.armSolver()
		feelInput.Pose = ViewFeel.Config.Carry.Rigs[rig.Name] -- the pistol rig carries lower and turned less
		local feel = ViewFeel.step(self._feel, feelInput)
		carried = feel.Carry
		root = input.Camera * CFrame.new(position + gripRest.Position + feel.Offset) * feel.Turn * CFrame.new(-gripRest.Position)
	end
	self:_applyArmLook(rig, input.SkinColor, input.InkColor) -- (2026-11-10, weapon inspect build) ArmLook "Glove"
	-- (2026-11-10, weapon inspect build) the Showcase inspect leads with the gun and lets each arm follow its hand point
	-- (_stepShow gives the rig's place; the arm joints are set once the rig stands there)
	local shown = self:_stepShow(rig, input, root, gripRest, bobOffset, dt)
	local inspect = input.Inspect
	if shown ~= nil then
		root = shown
	elseif inspect ~= nil then
		-- the Classic inspect / the melee swing turns the hands and gun about the gun's middle (ViewGun's Inspect, on the rig)
		local center = input.Center or Vector3.zero
		local turn = CFrame.new(inspect.Position + center) * inspect.Rotation * CFrame.new(-center)
		root = root * gripRest * turn * gripRest:Inverse()
	end
	rig.Model:PivotTo(root)
	self:_placeArms(rig, input.Camera, shown ~= nil and self._showSolve)
	if carried > 0 and shown == nil and inspect == nil then
		self:_carryArms(rig, input, grip, carried) -- (2026-11-11, first-person polish) the low carry: the arms follow the gun
	end
	local gripWorld = rig.Body.CFrame * grip
	local muzzle = rig.Muzzle
	local offset = input.MuzzleOffset
	if template and muzzle ~= nil and offset ~= nil then
		-- the hidden held gun's muzzle on the template's, so muzzle FX and trails leave the barrel on screen
		gripWorld = muzzle.WorldCFrame * CFrame.new(offset):Inverse()
	end
	return gripWorld
end

-- For DevBridges / specs.
function FpsViewModel.Inspect(self: ViewModel): { [string]: any }
	local rig = self._rig
	local tracks: { [string]: boolean } = {}
	if rig ~= nil then
		for name, track in rig.Tracks do
			tracks[name] = track.IsPlaying
		end
	end
	return {
		Shown = self._shown,
		Rig = if rig ~= nil then rig.Name else nil,
		WeaponId = self._weaponId,
		Reloading = self._reloading,
		Zoom = self._zoom,
		Pull = self._pull,
		ShowPull = self._showPull, -- (2026-11-12) the Showcase inspect's own wall pull
		Playing = tracks,
		-- (2026-11-10, weapon inspect build)
		Show = self._showLast ~= nil,
		ShowElapsed = self._showElapsed,
		ShowReturning = self._showOut ~= nil,
		ShowGliding = self._showGlide ~= nil,
		ShowSolved = self._showLast ~= nil and self._showSolve,
		ArmSolver = FpsViewModel.armSolver(),
		ArmLook = FpsViewModel.armLook(),
		Feel = ViewFeel.inspect(self._feel), -- (2026-11-11, first-person polish)
		Switches = FpsViewModel.switches(),
		Stats = table.clone(self._stats),
	}
end

function FpsViewModel.Destroy(self: ViewModel)
	self:SetShield(false) -- (2026-11-07)
	self:Hide()
	for _, rig in self._rigs do
		for _, connection in rig.Connections do
			connection:Disconnect()
		end
		stopAll(rig)
		rig.Model:Destroy()
	end
	table.clear(self._rigs)
	self._rig = nil
end

return FpsViewModel
